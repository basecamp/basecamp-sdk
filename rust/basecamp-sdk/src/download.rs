//! SPEC §14: the two-hop download. An authenticated GET on the API origin answers a
//! redirect to a signed storage URL, which is then fetched bare.

use std::time::{Duration, Instant};

use bytes::Bytes;
use url::Url;

use crate::client::{AccountClient, header_value};
use crate::deadline::Deadline;
use crate::error::{Error, ErrorCode, parse_retry_after_header};
use crate::executor::{ExecutorRequest, RequestExecutor};
use crate::hooks::{OperationInfo, RequestInfo, RequestResult};
use crate::http::header::USER_AGENT;
use crate::http::{Body, HeaderMap, Request, Response};
use crate::retry::{
    DEFAULT_RETRY_CONFIG, DOWNLOAD_RETRY_ON, backoff_with_jitter, effective_attempts,
};
use crate::security::{origin_of, redact_url, require_secure_endpoint_allowing};
use crate::types::AuthRoutableUrl;

/// What a download answered.
#[derive(Debug, Clone)]
#[non_exhaustive]
pub struct DownloadResult {
    /// The file content.
    pub body: Bytes,
    /// The `Content-Type` the answering host sent.
    pub content_type: String,
    /// The size in bytes, or -1 when unknown.
    pub content_length: i64,
    /// The last segment of the download URL's path as it was given, percent-decoded, or
    /// `download` when it has none. The signed URL hop 1 redirects to names nothing.
    pub filename: String,
}

const REDIRECTS: &[u16] = &[301, 302, 303, 307, 308];

/// What hop 1 ended with: the file itself, or the redirect hop 2 follows.
enum HopOne {
    Downloaded(DownloadResult),
    Redirected(Response<Body>),
}

impl AccountClient {
    /// Downloads an `x-basecamp-auth-routable-url` — an upload's `download_url`, an
    /// attachment's — through the two-hop flow.
    pub async fn download(&self, url: &AuthRoutableUrl) -> Result<DownloadResult, Error> {
        self.download_url(url.as_str()).await
    }

    /// SPEC §14's `downloadURL`: the URL's origin is rewritten to the API origin; hop 1 is an
    /// authenticated GET that never follows redirects, retried on network errors and
    /// `{429, 502, 503, 504}` with `Retry-After` honoured; hop 2 fetches the `Location`
    /// bare — no credentials, no retry, no redirect. Hop-2 errors name only the storage
    /// origin: the signed URL is itself a credential (SPEC §9).
    pub async fn download_url(&self, raw_url: &str) -> Result<DownloadResult, Error> {
        let deadline = self.deadline();
        self.download_within(raw_url, &deadline).await
    }

    async fn download_within(
        &self,
        raw_url: &str,
        deadline: &Deadline,
    ) -> Result<DownloadResult, Error> {
        let given = Url::parse(raw_url)
            .map_err(|_| Error::usage("download URL is not an absolute http(s) URL"))?;
        if !matches!(given.scheme(), "http" | "https") {
            return Err(Error::usage(format!(
                "download URL must be http(s): {}",
                redact_url(&given)
            )));
        }
        let mut url = self.base_url().clone();
        url.set_path(given.path());
        url.set_query(given.query());
        url.set_fragment(None);
        let filename = filename_of(&given);

        let hop_one = match &self.shared().executor {
            Some(executor) => {
                self.download_hop_one_on(executor, &url, &filename, deadline)
                    .await?
            }
            None => self.download_hop_one(&url, &filename, deadline).await?,
        };
        let response = match hop_one {
            HopOne::Downloaded(result) => return Ok(result),
            HopOne::Redirected(response) => response,
        };
        let status = response.status();
        if REDIRECTS.contains(&status.as_u16()) {
            let location = response
                .headers()
                .get("location")
                .and_then(|value| value.to_str().ok())
                .ok_or_else(|| {
                    Error::new(ErrorCode::ApiError, "download redirect carried no Location")
                        .with_status(status.as_u16())
                })?;
            let target = url.join(location).map_err(|_| {
                Error::new(
                    ErrorCode::ApiError,
                    format!(
                        "download redirect Location is not a URL ({})",
                        origin_of(location)
                    ),
                )
                .with_status(status.as_u16())
            })?;
            let from_https = url.scheme() == "https";
            return self
                .download_hop_two(&target, from_https, filename, deadline)
                .await;
        }
        Err(self.download_failure(response, deadline).await)
    }

    /// Hop 1 on a client built with an executor (SPEC §13 "Downloads"): one `execute` of
    /// the API request it is, carrying `User-Agent` alone. A 3xx it returns is hop 2's
    /// to follow; if the executor followed the redirect itself, its answer is the file.
    async fn download_hop_one_on(
        &self,
        executor: &std::sync::Arc<dyn RequestExecutor>,
        url: &Url,
        filename: &str,
        deadline: &Deadline,
    ) -> Result<HopOne, Error> {
        let shown = Url::parse(&redact_url(url)).unwrap_or_else(|_| url.clone());
        let hooks = self.shared().hooks.clone();
        let mut request =
            hop_one_request(url, self.config().max_retries, &self.shared().user_agent)?;
        // Hop 1 is an API read on the client's origin, so it carries the jar's live tokens
        // and records what it earns (SPEC §13 "Read-Your-Writes Tokens"); hop 2 never does.
        let jar = &self.shared().fresh_after;
        jar.attach_to(&mut request.headers);
        let info = RequestInfo {
            method: crate::http::Method::GET,
            url: shown,
            attempt: 1,
        };
        let mut pending = crate::hooks::RequestEnd::start(hooks.as_ref(), &info);
        let started = Instant::now();
        let sent = deadline
            .bound(async {
                executor
                    .execute(request)
                    .await
                    .map_err(crate::executor::map_executor_error)
            })
            .await;
        let duration = started.elapsed();
        let mut from_cache = false;
        let (status, outcome) = match sent {
            Err(error) => (None, Err(projected(&error, url))),
            Ok(answer) => {
                let status = answer.status;
                // SPEC §13 "Revalidated responses": hop one is a GET; read only on a 2xx.
                from_cache = answer.not_modified && status.is_success();
                // SPEC §13 "Capture" and "Support, per origin": only from the API origin.
                // An executor that followed hop 1's redirect itself answers from the
                // storage host, and says so. A resolved 304 replays old headers, so it can
                // advertise support but never withdraw it.
                if answer
                    .url
                    .as_ref()
                    .is_none_or(|answered| crate::security::is_same_origin(answered, url))
                {
                    jar.record(&answer.headers);
                    self.shared()
                        .idempotency
                        .observe(status, &answer.headers, from_cache);
                }
                let outcome = if let Err(error) = crate::executor::final_status(status) {
                    Err(error)
                } else if status.is_success() {
                    let mut response = Response::new(Body::from(answer.body));
                    *response.status_mut() = status;
                    *response.headers_mut() = answer.headers;
                    self.read_download(url, filename.to_string(), response, deadline)
                        .await
                        .map(HopOne::Downloaded)
                } else if REDIRECTS.contains(&status.as_u16()) {
                    let mut response = Response::new(Body::empty());
                    *response.status_mut() = status;
                    *response.headers_mut() = answer.headers;
                    Ok(HopOne::Redirected(response))
                } else {
                    Err(Error::from_response(status, &answer.headers, &answer.body))
                };
                (Some(status), outcome)
            }
        };
        pending.end(&RequestResult {
            status,
            duration,
            error: outcome.as_ref().err(),
            retry_after: outcome.as_ref().err().and_then(Error::retry_after),
            from_cache,
        });
        outcome
    }

    #[allow(clippy::too_many_lines)]
    async fn download_hop_one(
        &self,
        url: &Url,
        filename: &str,
        deadline: &Deadline,
    ) -> Result<HopOne, Error> {
        let config = self.config();
        let attempts = effective_attempts(config.max_retries, u32::MAX);
        let shown = Url::parse(&redact_url(url)).unwrap_or_else(|_| url.clone());
        let hooks = self.shared().hooks.clone();
        let mut attempt = 1;
        let mut refreshed = false;
        // Hop 1 is an API read on the client's origin, so it carries the jar's live tokens
        // and records what it earns (SPEC §13 "Read-Your-Writes Tokens"); hop 2 never does.
        let jar = &self.shared().fresh_after;
        let mut tokens = HeaderMap::new();
        jar.attach_to(&mut tokens);
        loop {
            let generation = self.shared().auth.generation();
            let mut request = Request::builder()
                .method(crate::http::Method::GET)
                .uri(url.as_str())
                .body(Bytes::new())
                .map_err(|error| Error::usage(format!("request could not be built: {error}")))?;
            request
                .headers_mut()
                .insert(USER_AGENT, header_value(&self.shared().user_agent)?);
            request.headers_mut().extend(tokens.clone());
            deadline
                .bound(self.shared().auth.authenticate(&mut request))
                .await?;
            let info = RequestInfo {
                method: crate::http::Method::GET,
                url: shown.clone(),
                attempt,
            };
            let mut pending = crate::hooks::RequestEnd::start(hooks.as_ref(), &info);
            let started = Instant::now();
            let sent = deadline.bound(self.shared().http.send(request)).await;
            let duration = started.elapsed();
            // Hop 1 goes out bare of caller options, so it is never cache-only: every
            // answer is the API origin's, and leaves its token and its word on support.
            if let Ok(response) = &sent {
                jar.record(response.headers());
                self.shared()
                    .idempotency
                    .observe(response.status(), response.headers(), false);
            }

            // What this attempt failed with, if it failed; a status outside the retry set
            // is still a failure to the hooks, it is just not one that is retried. A
            // transport failure is projected to the origin (SPEC §9), keeping only whether
            // it was a timeout or the deadline, which decide what happens next.
            let (status, failure, retry_after) = match &sent {
                Err(error) if error.is_deadline_exceeded() => (
                    None,
                    Some(Error::deadline_exceeded(
                        self.config().operation_deadline.unwrap_or_default(),
                    )),
                    None,
                ),
                Err(error) if error.is_timeout() => (
                    None,
                    Some(Error::network_at(&origin_of(url.as_str())).timed_out()),
                    None,
                ),
                Err(_) => (
                    None,
                    Some(Error::network_at(&origin_of(url.as_str()))),
                    None,
                ),
                Ok(response)
                    if response.status().is_success()
                        || REDIRECTS.contains(&response.status().as_u16()) =>
                {
                    (Some(response.status()), None, None)
                }
                Ok(response) => (
                    Some(response.status()),
                    Some(Error::from_response(
                        response.status(),
                        response.headers(),
                        &[],
                    )),
                    parse_retry_after_header(response.headers(), jiff::Timestamp::now()),
                ),
            };
            let mut ended = |error: Option<&Error>| {
                pending.end(&RequestResult {
                    status,
                    duration,
                    error,
                    retry_after,
                    from_cache: false,
                });
            };

            let Some(cause) = failure else {
                let response = sent.map_err(|_| Error::network_at(&origin_of(url.as_str())))?;
                if REDIRECTS.contains(&response.status().as_u16()) {
                    ended(None);
                    return Ok(HopOne::Redirected(response));
                }
                // A direct answer's body is read inside the attempt — its end is the
                // attempt's end, as the hooks see it — so a connection that breaks while
                // it streams is retried like one that never answered.
                let read = self
                    .read_download(url, filename.to_string(), response, deadline)
                    .await;
                ended(read.as_ref().err());
                match read {
                    Ok(result) => return Ok(HopOne::Downloaded(result)),
                    Err(error)
                        if attempt < attempts
                            && error.code() == ErrorCode::Network
                            && !error.is_timeout()
                            && !error.is_deadline_exceeded() =>
                    {
                        let delay = backoff_with_jitter(
                            &DEFAULT_RETRY_CONFIG,
                            attempt - 1,
                            config.max_jitter,
                        );
                        crate::hooks::guarded(|| hooks.on_retry(&info, attempt + 1, &error, delay));
                        deadline.wait(delay).await?;
                        attempt += 1;
                        continue;
                    }
                    Err(error) => return Err(error),
                }
            };
            ended(Some(&cause));
            if status == Some(crate::http::StatusCode::UNAUTHORIZED) {
                if !refreshed && attempt < attempts && self.shared().auth.refreshable() {
                    refreshed = true;
                    let renewed = match deadline.bound(self.shared().auth.refresh(generation)).await
                    {
                        Ok(renewed) => renewed,
                        Err(cause) if cause.is_deadline_exceeded() => return Err(cause),
                        Err(cause) => {
                            return Err(Error::new(
                                ErrorCode::AuthRequired,
                                "credentials could not be refreshed",
                            )
                            .with_status(401)
                            .with_source(cause));
                        }
                    };
                    if renewed {
                        crate::hooks::guarded(|| {
                            hooks.on_retry(&info, attempt + 1, &cause, Duration::ZERO);
                        });
                        attempt += 1;
                        continue;
                    }
                }
                return Err(self.download_failure(sent?, deadline).await);
            }
            // A timed-out attempt spent its whole per-attempt budget and is not resent
            // (SPEC §14); neither is one the operation deadline cut short.
            let retried = match &sent {
                Err(_) => !cause.is_timeout() && !cause.is_deadline_exceeded(),
                Ok(_) => status.is_some_and(|s| DOWNLOAD_RETRY_ON.contains(&s.as_u16())),
            };
            if retried && attempt < attempts {
                let delay = match retry_after {
                    Some(seconds) => Duration::from_secs(u64::from(seconds)),
                    None => {
                        backoff_with_jitter(&DEFAULT_RETRY_CONFIG, attempt - 1, config.max_jitter)
                    }
                };
                crate::hooks::guarded(|| hooks.on_retry(&info, attempt + 1, &cause, delay));
                deadline.wait(delay).await?;
                attempt += 1;
                continue;
            }
            return match sent {
                Ok(response) => Err(self.download_failure(response, deadline).await),
                Err(_) => Err(cause),
            };
        }
    }

    async fn download_hop_two(
        &self,
        target: &Url,
        from_https: bool,
        filename: String,
        deadline: &Deadline,
    ) -> Result<DownloadResult, Error> {
        let origin = origin_of(target.as_str());
        // A listed development host gets localhost's scheme exemption here (a local
        // `storage.*` host serves plain HTTP), but only after a plain-HTTP hop 1: an https
        // API handing out an http signed URL is a downgrade, and the signature is a
        // credential (SPEC §9). Hop 2 stays bare, unretried, unredirected.
        let development_hosts: &[String] = if from_https {
            &[]
        } else {
            &self.shared().development_http_hosts
        };
        require_secure_endpoint_allowing(target, development_hosts).map_err(|_| {
            Error::usage(format!("download redirect to an insecure origin: {origin}"))
        })?;
        // SPEC §14 "Hop Transports": never the caller's own client or the executor. With
        // nothing to send on, no retry would find a transport: `usage`, before any dial.
        let transport = self.shared().signed_download.clone().ok_or_else(|| {
            Error::usage(
                "no HTTP client for a download's signed second hop: enable the reqwest feature, \
                 name one with ClientBuilder::signed_download_client, or, under a request \
                 executor, have the executor follow the redirect",
            )
        })?;
        let request = Request::builder()
            .method(crate::http::Method::GET)
            .uri(target.as_str())
            .body(Bytes::new())
            .map_err(|error| Error::usage(format!("request could not be built: {error}")))?;
        // The configured timeout bounds each wait in which nothing arrives — until the
        // answer's headers, then between pieces of the body — whatever client carries the
        // hop, and never the hop as a whole: a large file on a slow link that keeps
        // arriving downloads. The operation deadline bounds it from above.
        deadline
            .bound(self.hop_two_on(&*transport, request, target, filename, deadline))
            .await
    }

    async fn hop_two_on(
        &self,
        transport: &dyn crate::http::HttpClient,
        request: Request<Bytes>,
        target: &Url,
        filename: String,
        deadline: &Deadline,
    ) -> Result<DownloadResult, Error> {
        let origin = origin_of(target.as_str());
        let timeout = self.config().timeout;
        // Until the answer's headers: connect, TLS, a proxy's CONNECT and the wait for the
        // storage host to answer share one configured timeout. A transport's own account of
        // a failure may render the signed URL (SPEC §9): only the origin survives.
        let answer = async {
            match tokio::time::timeout(timeout, transport.send(request)).await {
                Ok(Ok(response)) => Ok(response),
                Ok(Err(error)) if error.is_deadline_exceeded() => Err(error),
                Ok(Err(error)) if error.is_timeout() => {
                    Err(hop_two_timed_out(&origin, send_phase(&error)))
                }
                Ok(Err(_)) => Err(Error::network_at(&origin)),
                Err(_) => Err(hop_two_timed_out(&origin, ANSWER_PHASE)),
            }
        };
        let response = deadline.bound(answer).await?;
        let status = response.status();
        if REDIRECTS.contains(&status.as_u16()) {
            return Err(Error::new(
                ErrorCode::ApiError,
                format!("download redirect from {origin} not followed (HTTP {status})"),
            )
            .with_status(status.as_u16()));
        }
        if !status.is_success() {
            return Err(Error::new(
                ErrorCode::ApiError,
                format!("download failed with status {}", status.as_u16()),
            )
            .with_status(status.as_u16()));
        }
        self.read_download_within(target, filename, response, deadline, Some(timeout))
            .await
    }

    async fn read_download(
        &self,
        url: &Url,
        filename: String,
        response: Response<Body>,
        deadline: &Deadline,
    ) -> Result<DownloadResult, Error> {
        self.read_download_within(url, filename, response, deadline, None)
            .await
    }

    /// Reads a download's body; with `idle`, a wait that long for the next piece of it fails
    /// the read as a timed-out network error (hop 2, SPEC §14 "Hop Transports").
    async fn read_download_within(
        &self,
        url: &Url,
        filename: String,
        response: Response<Body>,
        deadline: &Deadline,
        idle: Option<Duration>,
    ) -> Result<DownloadResult, Error> {
        let content_type = response
            .headers()
            .get("content-type")
            .and_then(|value| value.to_str().ok())
            .unwrap_or("application/octet-stream")
            .to_string();
        let declared = response.body().content_length();
        let limit = self.config().max_response_body_bytes;
        let origin = origin_of(url.as_str());
        let body = match idle {
            Some(idle) => {
                deadline
                    .bound(collect_within(response.into_body(), limit, idle, &origin))
                    .await?
            }
            None => deadline
                .bound(
                    response
                        .into_body()
                        .collect(limit, || Error::response_too_large(limit)),
                )
                .await
                .map_err(|error| {
                    // A transport's account of a failing read may render the URL it was
                    // reading (SPEC §9): only the origin survives.
                    if error.code() == ErrorCode::Network && !error.is_deadline_exceeded() {
                        Error::network_at(&origin)
                    } else {
                        error
                    }
                })?,
        };
        let content_length = match declared {
            Some(length) => i64::try_from(length).unwrap_or(-1),
            None => i64::try_from(body.len()).unwrap_or(-1),
        };
        Ok(DownloadResult {
            body,
            content_type,
            content_length,
            filename,
        })
    }

    async fn download_failure(&self, response: Response<Body>, deadline: &Deadline) -> Error {
        let status = response.status();
        let headers = response.headers().clone();
        let read = response
            .into_body()
            .collect(crate::error::MAX_ERROR_BODY_BYTES, || {
                Error::response_too_large(crate::error::MAX_ERROR_BODY_BYTES)
            });
        match deadline.bound(read).await {
            Ok(body) => Error::from_response(status, &headers, &body),
            Err(error) if error.is_deadline_exceeded() => error,
            Err(_) => Error::from_response(status, &headers, &[]),
        }
    }
}

/// SPEC §14's `filename`: the last segment of the given URL's path, percent-decoded, or
/// `download` when there is none — the same rule as Go's and TypeScript's.
fn filename_of(url: &Url) -> String {
    let last = url
        .path_segments()
        .and_then(|mut segments| segments.rfind(|segment| !segment.is_empty()))
        .unwrap_or_default();
    if last.is_empty() || last == "." {
        "download".to_string()
    } else {
        percent_encoding::percent_decode_str(last)
            .decode_utf8()
            .map_or_else(|_| last.to_string(), std::borrow::Cow::into_owned)
    }
}

/// Hop 1's URL may carry a credential in its query (SPEC §9), and an executor's failure can
/// render it in its message, hint or cause. A transport failure is projected to the URL's
/// origin, keeping only whether it timed out; any other failure keeps its record and drops
/// its cause, as the default stack's hop 1 does. So an app executor's own error never
/// reaches a hop-1 caller, nor its hooks: [`Error::executor_error`] is `None` here
/// (SPEC §13, the download's hop 1 keeps its wrapping).
fn projected(error: &Error, url: &Url) -> Error {
    if error.code() == ErrorCode::Network && !error.is_deadline_exceeded() {
        let at = Error::network_at(&origin_of(url.as_str()));
        if error.is_timeout() {
            at.timed_out()
        } else {
            at
        }
    } else {
        error.duplicate()
    }
}

/// What a hop-2 send was doing when its configured timeout ran out.
const ANSWER_PHASE: &str = "timed out waiting for the storage service to answer";

/// What a hop-2 body read was doing when no piece of it came for the configured timeout.
const BODY_PHASE: &str = "stalled reading the file";

/// The phase a transport's own timeout of a hop-2 send names: connecting, when the shipped
/// client says so, else waiting for the answer.
fn send_phase(error: &Error) -> &'static str {
    #[cfg(feature = "reqwest")]
    if error
        .find_source::<reqwest::Error>()
        .is_some_and(reqwest::Error::is_connect)
    {
        return "timed out connecting to the storage service";
    }
    let _ = error;
    ANSWER_PHASE
}

/// A hop-2 timeout: the SDK's network error, timed out and retryable as any is (hop 2 is
/// still never retried), naming the storage host's origin and the phase, and nothing of
/// the signed URL past its origin (SPEC §9).
fn hop_two_timed_out(origin: &str, phase: &str) -> Error {
    Error::network_at(origin).timed_out().with_hint(phase)
}

/// A hop-2 body read whole, up to `limit` bytes, each piece given `idle` to arrive: the
/// bound is on silence, never on the read as a whole. A transport's failure keeps only the
/// origin, and whether it was a timeout (SPEC §9).
/// Yields to the executor once, so an enclosing deadline is polled: tokio's own
/// `yield_now` needs its `rt` feature, which the SDK does not require.
async fn yield_once() {
    let mut yielded = false;
    std::future::poll_fn(|cx| {
        if yielded {
            std::task::Poll::Ready(())
        } else {
            yielded = true;
            cx.waker().wake_by_ref();
            std::task::Poll::Pending
        }
    })
    .await;
}

async fn collect_within(
    mut body: Body,
    limit: usize,
    idle: Duration,
    origin: &str,
) -> Result<Bytes, Error> {
    if body
        .content_length()
        .is_some_and(|length| length > limit as u64)
    {
        return Err(Error::response_too_large(limit));
    }
    let mut collected = bytes::BytesMut::new();
    // Only a piece with bytes in it re-arms the bound: an empty one is no progress.
    // A bound too large to add to the clock is no bound, as `Deadline` reads one.
    let rearm = || tokio::time::Instant::now().checked_add(idle);
    let mut until = rearm();
    loop {
        let next = match until {
            Some(at) => tokio::time::timeout_at(at, body.chunk()).await,
            None => Ok(body.chunk().await),
        };
        let chunk = match next {
            Err(_) => return Err(hop_two_timed_out(origin, BODY_PHASE)),
            Ok(Ok(None)) => return Ok(collected.freeze()),
            Ok(Ok(Some(chunk))) => chunk,
            // The operation deadline, as a transport may report it, stays the deadline, as
            // it renders nothing of the URL.
            Ok(Err(error)) if error.is_deadline_exceeded() => return Err(error),
            Ok(Err(error)) if error.code() != ErrorCode::Network => return Err(error),
            Ok(Err(error)) if error.is_timeout() => {
                return Err(hop_two_timed_out(origin, BODY_PHASE));
            }
            Ok(Err(_)) => return Err(Error::network_at(origin)),
        };
        if chunk.is_empty() {
            // A body forever ready with empty pieces never lets `timeout_at` reach its
            // timer, nor this task yield to an enclosing deadline's: check the bound here,
            // and yield.
            if until.is_some_and(|at| tokio::time::Instant::now() >= at) {
                return Err(hop_two_timed_out(origin, BODY_PHASE));
            }
            yield_once().await;
            continue;
        }
        until = rearm();
        if collected.len() + chunk.len() > limit {
            return Err(Error::response_too_large(limit));
        }
        collected.extend_from_slice(&chunk);
    }
}

/// Hop 1 as a client built with an executor sends it (SPEC §13 "Downloads"): a GET of the
/// API URL carrying `User-Agent` alone, under the download flow's own retry policy (SPEC
/// §14: network errors and `DOWNLOAD_RETRY_ON`, up to the client's cap). The executor
/// conformance suite sends the same request.
pub(crate) fn hop_one_request(
    url: &Url,
    max_retries: u32,
    user_agent: &str,
) -> Result<ExecutorRequest, Error> {
    let mut request = ExecutorRequest::new(
        OperationInfo::new("Downloads", "DownloadURL"),
        crate::http::Method::GET,
        url.clone(),
    )
    .with_retry_policy(crate::route::RetryConfig {
        max_attempts: effective_attempts(max_retries, u32::MAX),
        retry_on: DOWNLOAD_RETRY_ON,
        ..DEFAULT_RETRY_CONFIG
    });
    request
        .headers
        .insert(USER_AGENT, header_value(user_agent)?);
    Ok(request)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_filename_is_the_last_segment_decoded_or_download() {
        let named = |raw: &str| filename_of(&Url::parse(raw).unwrap());
        assert_eq!(
            named("https://x/a/report%20final.pdf?sig=1"),
            "report final.pdf"
        );
        assert_eq!(named("https://x/a/logo.png/"), "logo.png");
        assert_eq!(named("https://x/"), "download");
        assert_eq!(named("https://x"), "download");
        assert_eq!(named("https://x/a/%ZZ"), "%ZZ");
    }

    /// SPEC §14 "Hop Transports" without the shipped transport (`--no-default-features`):
    /// hop 2 has nothing to go out on unless the caller names one.
    #[cfg(not(feature = "reqwest"))]
    mod without_reqwest {
        use std::sync::Arc;
        use std::sync::atomic::{AtomicUsize, Ordering};

        use bytes::Bytes;

        use crate::error::ErrorCode;
        use crate::executor::{ExecutorError, ExecutorRequest, ExecutorResponse, RequestExecutor};
        use crate::http::{Body, HeaderMap, HttpClient, Request, Response, StatusCode};
        use crate::{Client, Config};

        const SIGNED: &str = "https://storage.example.com/signed/logo.png?sig=SECRET";
        const BLOB: &str = "https://3.basecampapi.com/999/blobs/abc/download/logo.png";

        fn redirect() -> HeaderMap {
            let mut headers = HeaderMap::new();
            headers.insert("location", SIGNED.parse().unwrap());
            headers
        }

        struct Redirecting;

        #[async_trait::async_trait]
        impl RequestExecutor for Redirecting {
            async fn execute(
                &self,
                _request: ExecutorRequest,
            ) -> Result<ExecutorResponse, ExecutorError> {
                Ok(ExecutorResponse::new(
                    StatusCode::FOUND,
                    redirect(),
                    Bytes::new(),
                ))
            }
        }

        /// Answers every request with `status` (a 302 carries the signed `Location`),
        /// counting them.
        struct Answering {
            status: StatusCode,
            sent: AtomicUsize,
        }

        impl Answering {
            fn new(status: StatusCode) -> Arc<Answering> {
                Arc::new(Answering {
                    status,
                    sent: AtomicUsize::new(0),
                })
            }
        }

        #[async_trait::async_trait]
        impl HttpClient for Answering {
            async fn send(&self, _request: Request<Bytes>) -> Result<Response<Body>, crate::Error> {
                self.sent.fetch_add(1, Ordering::SeqCst);
                let mut response = Response::new(Body::from("pixels"));
                *response.status_mut() = self.status;
                if self.status == StatusCode::FOUND {
                    *response.headers_mut() = redirect();
                }
                Ok(response)
            }
        }

        fn config() -> Config {
            Config::default().with_base_url("https://3.basecampapi.com")
        }

        fn assert_names_the_remedies(error: &crate::Error) {
            assert_eq!(error.code(), ErrorCode::Usage, "{error:?}");
            assert!(!error.is_retryable());
            let message = error.message();
            assert!(message.contains("signed_download_client"), "{message}");
            assert!(message.contains("reqwest"), "{message}");
            assert!(!message.contains("SECRET"), "{message}");
            assert!(!message.contains("/signed"), "{message}");
        }

        #[tokio::test]
        async fn a_redirect_under_an_executor_with_no_hop_two_transport_is_usage() {
            let error = Client::builder(config())
                .executor(Redirecting)
                .build()
                .unwrap()
                .for_account("999")
                .download_url(BLOB)
                .await
                .unwrap_err();
            assert_names_the_remedies(&error);
            assert!(error.message().contains("executor"), "{}", error.message());
        }

        #[tokio::test]
        async fn a_caller_http_client_never_carries_hop_two() {
            let caller = Answering::new(StatusCode::FOUND);
            let error = Client::builder(config())
                .access_token("t")
                .http_client(caller.clone())
                .build()
                .unwrap()
                .for_account("999")
                .download_url(BLOB)
                .await
                .unwrap_err();
            assert_names_the_remedies(&error);
            assert_eq!(caller.sent.load(Ordering::SeqCst), 1, "hop 1 alone");
        }

        #[tokio::test]
        async fn a_named_signed_download_client_carries_hop_two() {
            let signed = Answering::new(StatusCode::OK);
            let result = Client::builder(config())
                .executor(Redirecting)
                .signed_download_client(signed.clone())
                .build()
                .unwrap()
                .for_account("999")
                .download_url(BLOB)
                .await
                .unwrap();
            assert_eq!(result.body, "pixels");
            assert_eq!(signed.sent.load(Ordering::SeqCst), 1);
        }
    }
}
