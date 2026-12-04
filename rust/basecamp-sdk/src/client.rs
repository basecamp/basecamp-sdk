//! SPEC §3: the client, and the account-scoped client every service hangs off.

use std::fmt;
use std::sync::Arc;
use std::time::{Duration, Instant};

use bytes::Bytes;
use serde::de::DeserializeOwned;
use url::Url;

use crate::auth::{AuthStrategy, BearerAuth, StaticTokenProvider, TokenProvider};
use crate::config::Config;
use crate::deadline::Deadline;
use crate::error::{Error, ErrorCode, parse_retry_after_header};
use crate::hooks::{Hooks, NoopHooks, OperationInfo, OperationResult, RequestInfo, RequestResult};
use crate::http::header::{ACCEPT, CONTENT_TYPE, USER_AGENT};
use crate::http::{
    Body, HeaderMap, HeaderValue, HttpClient, Request, Response as HttpResponse, StatusCode,
};
use crate::operation::Operation;
use crate::pagination::Page;
use crate::request_options::{Carried, RequestOptions};
use crate::retry::{backoff_with_jitter, effective_attempts};
use crate::route::{Representation, Route};
use crate::security::{is_same_origin, require_secure_endpoint};
use crate::services::campfire_index::CampfireIndex;
use crate::version::default_user_agent;

/// A Basecamp client: one identity, one API origin. Derive an [`AccountClient`] with
/// [`Client::for_account`] to reach the services.
///
/// Clients are cheap to clone and share their connection pool, credentials and hooks.
#[derive(Clone)]
pub struct Client {
    shared: Arc<Shared>,
}

/// The client scoped to one account: where every service lives.
#[derive(Clone)]
pub struct AccountClient {
    shared: Arc<Shared>,
    account_id: String,
    /// The request options every call through this client carries (SPEC §13); `None` is
    /// the empty default.
    options: Option<Arc<RequestOptions>>,
}

pub(crate) struct Shared {
    pub(crate) config: Config,
    pub(crate) base_url: Url,
    pub(crate) http: Arc<dyn HttpClient>,
    pub(crate) auth: Arc<dyn AuthStrategy>,
    pub(crate) user_agent: String,
    pub(crate) hooks: Arc<dyn Hooks>,
    /// The Campfire discovery caches the recording-summary composite reads chat lines
    /// through (SPEC §18). It hangs here, beside the credential it is bound to, so every
    /// [`AccountClient`] derived from one [`Client`] shares one index and a burst of chat
    /// lines costs one listing rather than one per line — and so entries are never shared
    /// across authorization contexts.
    pub(crate) campfires: CampfireIndex,
}

/// What came back from Basecamp, before it is decoded. Its `Debug` form redacts the
/// credential-bearing headers (SPEC §9).
#[derive(Clone)]
#[non_exhaustive]
pub struct Response {
    /// The status.
    pub status: StatusCode,
    /// The headers.
    pub headers: HeaderMap,
    /// The body, read whole.
    pub body: Bytes,
    /// The URL the answer came from.
    pub url: Url,
}

impl fmt::Debug for Response {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("Response")
            .field("status", &self.status)
            .field("headers", &crate::security::redact_headers(&self.headers))
            .field("body", &self.body)
            .field("url", &self.url)
            .finish()
    }
}

impl Response {
    /// The body decoded as JSON. A body that does not decode as `T` is a statusless,
    /// non-retryable `api_error` (SPEC §6) that keeps the request id.
    pub fn json<T: DeserializeOwned>(&self) -> Result<T, Error> {
        serde_json::from_slice(&self.body).map_err(|error| {
            let mut mapped = Error::malformed_response(error.to_string());
            if let Some(request_id) = self.header("x-request-id") {
                mapped = mapped.with_request_id(request_id);
            }
            mapped
        })
    }

    /// One header, when present and readable as text.
    pub fn header(&self, name: &str) -> Option<&str> {
        self.headers.get(name).and_then(|value| value.to_str().ok())
    }
}

/// Builds a [`Client`].
pub struct ClientBuilder {
    config: Config,
    auth: Option<Arc<dyn AuthStrategy>>,
    http: Option<Arc<dyn HttpClient>>,
    user_agent: String,
    hooks: Arc<dyn Hooks>,
    auth_given: u8,
    /// Test-only: the discovery index reads real time unless a test hands it a clock, and
    /// the refresh floor cannot be crossed by waiting in a test.
    #[cfg(all(test, feature = "reqwest"))]
    campfire_clock: Option<crate::services::campfire_index::Clock>,
}

impl ClientBuilder {
    /// A builder over a configuration.
    pub fn new(config: Config) -> ClientBuilder {
        ClientBuilder {
            config,
            auth: None,
            http: None,
            user_agent: default_user_agent(),
            hooks: Arc::new(NoopHooks),
            auth_given: 0,
            #[cfg(all(test, feature = "reqwest"))]
            campfire_clock: None,
        }
    }

    /// The clock the Campfire discovery index ages its entries by. Test-only: nothing
    /// outside this crate's own tests can move it, and the shipped client always reads
    /// [`std::time::Instant::now`].
    #[cfg(all(test, feature = "reqwest"))]
    pub(crate) fn campfire_clock(
        mut self,
        clock: crate::services::campfire_index::Clock,
    ) -> ClientBuilder {
        self.campfire_clock = Some(clock);
        self
    }

    /// A fixed bearer token — a personal access token, say.
    pub fn access_token(self, token: impl Into<String>) -> ClientBuilder {
        self.token_provider(StaticTokenProvider::new(token.into()))
    }

    /// Bearer authentication over a [`TokenProvider`], refreshed on 401 where the provider
    /// supports it.
    pub fn token_provider(self, provider: impl TokenProvider + 'static) -> ClientBuilder {
        self.auth_strategy(BearerAuth::new(provider))
    }

    /// Any [`AuthStrategy`]. Exactly one of this, [`ClientBuilder::access_token`] or
    /// [`ClientBuilder::token_provider`] must be given.
    pub fn auth_strategy(mut self, strategy: impl AuthStrategy + 'static) -> ClientBuilder {
        self.auth_given += 1;
        self.auth = Some(Arc::new(strategy));
        self
    }

    /// Replaces the HTTP client every request goes out on. It must not follow redirects;
    /// see [`HttpClient`]. The configured timeout then has no effect — a timeout belongs to
    /// the client that can enforce it.
    pub fn http_client(mut self, http: impl HttpClient + 'static) -> ClientBuilder {
        self.http = Some(Arc::new(http));
        self
    }

    /// Another `User-Agent`.
    pub fn user_agent(mut self, user_agent: impl Into<String>) -> ClientBuilder {
        self.user_agent = user_agent.into();
        self
    }

    /// Reports every operation and every request the client makes. Several sets of hooks
    /// go on as one with [`crate::hooks::ChainHooks`].
    pub fn hooks(mut self, hooks: impl Hooks + 'static) -> ClientBuilder {
        self.hooks = Arc::new(hooks);
        self
    }

    /// The whole-operation deadline; see [`Config::operation_deadline`].
    pub fn operation_deadline(mut self, deadline: Duration) -> ClientBuilder {
        self.config.operation_deadline = Some(deadline);
        self
    }

    /// Validates the configuration (SPEC §2) and builds the client.
    pub fn build(self) -> Result<Client, Error> {
        if self.auth_given > 1 {
            return Err(Error::usage(
                "Provide either auth or access_token, not both",
            ));
        }
        let auth = self
            .auth
            .ok_or_else(|| Error::usage("Either auth or access_token is required"))?;
        let base_url = parse_base_url(&self.config.base_url)?;
        self.config.validate()?;
        let http = match self.http {
            Some(http) => http,
            None => shipped_http_client(self.config.timeout)?,
        };
        #[cfg(all(test, feature = "reqwest"))]
        let campfires = match self.campfire_clock {
            Some(clock) => CampfireIndex::with_clock(clock),
            None => CampfireIndex::new(),
        };
        #[cfg(not(all(test, feature = "reqwest")))]
        let campfires = CampfireIndex::new();
        Ok(Client {
            shared: Arc::new(Shared {
                config: self.config,
                base_url,
                http,
                auth,
                user_agent: self.user_agent,
                hooks: self.hooks,
                campfires,
            }),
        })
    }
}

impl Client {
    /// A builder over a configuration.
    pub fn builder(config: Config) -> ClientBuilder {
        ClientBuilder::new(config)
    }

    /// The configuration the client was built with.
    pub fn config(&self) -> &Config {
        &self.shared.config
    }

    /// The API origin.
    pub fn base_url(&self) -> &Url {
        &self.shared.base_url
    }

    /// The client scoped to one account. Every account-scoped path is prefixed with the id.
    pub fn for_account(&self, account_id: impl Into<String>) -> AccountClient {
        AccountClient {
            shared: self.shared.clone(),
            account_id: account_id.into(),
            options: None,
        }
    }
}

impl fmt::Debug for Client {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("Client")
            .field("base_url", &self.shared.base_url)
            .finish_non_exhaustive()
    }
}

impl fmt::Debug for AccountClient {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("AccountClient")
            .field("base_url", &self.shared.base_url)
            .field("account_id", &self.account_id)
            .finish_non_exhaustive()
    }
}

impl AccountClient {
    /// The account this client is scoped to.
    pub fn account_id(&self) -> &str {
        &self.account_id
    }

    /// The configuration the client was built with.
    pub fn config(&self) -> &Config {
        &self.shared.config
    }

    /// The API origin.
    pub fn base_url(&self) -> &Url {
        &self.shared.base_url
    }

    /// A copy of this client whose every call carries `options` (SPEC §13 "Per-Call
    /// Request Options"): every generated operation, every page a walk from it fetches,
    /// and every hand-written composite built over them. Each request such a call makes —
    /// each retry attempt, the replay after a refreshed 401, each page — gets the caller's
    /// headers, then the `configure` hook, and goes to
    /// [`HttpClient::send_with_options`] with the options. This client is unchanged, and
    /// the copy replaces any options it carried; empty options give a copy that behaves as
    /// an unscoped client does. The download helpers carry none.
    ///
    /// ```no_run
    /// # async fn run(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// use basecamp_sdk::RequestOptions;
    ///
    /// // A type the application owns; its transport reads it back from the options.
    /// #[derive(Clone)]
    /// enum CachePolicy { CacheThenNetwork }
    ///
    /// let options = RequestOptions::new()
    ///     .value(CachePolicy::CacheThenNetwork)
    ///     .header("X-Request-Tag", "home-screen");
    /// let project = account.with_request_options(options).projects().get(12345).await?;
    /// # let _ = project;
    /// # Ok(())
    /// # }
    /// ```
    #[must_use]
    pub fn with_request_options(&self, options: RequestOptions) -> AccountClient {
        AccountClient {
            shared: self.shared.clone(),
            account_id: self.account_id.clone(),
            options: (!options.is_empty()).then(|| Arc::new(options)),
        }
    }

    /// The request options this client's calls carry, when it carries any.
    pub fn request_options(&self) -> Option<&RequestOptions> {
        self.options.as_deref()
    }

    /// How many pages an auto-paginating read follows.
    pub fn max_pages(&self) -> usize {
        self.shared.config.max_pages
    }

    pub(crate) fn shared(&self) -> &Arc<Shared> {
        &self.shared
    }

    /// The Campfire discovery index, shared with every other account client derived from
    /// the same [`Client`].
    pub(crate) fn campfire_index(&self) -> &CampfireIndex {
        &self.shared.campfires
    }

    /// The account-independent client this was derived from.
    pub fn client(&self) -> Client {
        Client {
            shared: self.shared.clone(),
        }
    }

    /// Starts a request for one of the modelled routes. Generated service methods call
    /// this; reach for it directly only to add a query parameter they do not expose.
    pub fn operation(&self, route: &'static Route, params: &[&dyn fmt::Display]) -> Operation {
        let mut operation = Operation::for_route(route, params);
        operation.options = Carried(self.options.clone());
        operation
    }

    /// Sends an operation and decodes its JSON body.
    pub async fn send<T: DeserializeOwned>(&self, operation: Operation) -> Result<T, Error> {
        self.run(operation, |response| response.json()).await
    }

    /// The whole-operation deadline, started now (SPEC §2's `operation_deadline`).
    pub(crate) fn deadline(&self) -> Deadline {
        Deadline::starting_now(self.shared.config.operation_deadline)
    }

    /// Sends an operation whose answer carries no body worth reading.
    pub async fn send_unit(&self, operation: Operation) -> Result<(), Error> {
        self.run(operation, |_| Ok(())).await
    }

    /// Sends a paginated read and keeps the cursor Basecamp answered with.
    pub async fn send_page<T: DeserializeOwned>(
        &self,
        operation: Operation,
    ) -> Result<Page<T>, Error> {
        let route = operation.route;
        let info = operation.info.clone();
        let pinned = operation.pins_a_page();
        let options = operation.options.0.clone();
        self.run(operation, |response| {
            Ok(Page::<T>::new(response.json()?, &response, route, info, pinned).carrying(options))
        })
        .await
    }

    /// Sends an operation and reads its answer with `decode`, so a body that does not decode
    /// ends the operation as a failure in the hooks' eyes too (SPEC §12).
    pub async fn run<T>(
        &self,
        operation: Operation,
        decode: impl FnOnce(Response) -> Result<T, Error>,
    ) -> Result<T, Error> {
        let deadline = self.deadline();
        self.observe(&operation, async {
            self.dispatch(&operation, &deadline).await.and_then(decode)
        })
        .await
    }

    /// The follow-on read for a `Link` target: the same route and hook identity as the
    /// page it follows, the target checked against the origin the walk started on
    /// (SPEC §8).
    pub(crate) fn follow_up<T>(&self, page: &Page<T>, next: &Url) -> Result<Operation, Error> {
        self.follow_up_at(
            page.route(),
            page.info(),
            page.origin(),
            next,
            page.options(),
        )
    }

    #[allow(clippy::unused_self)]
    pub(crate) fn follow_up_at(
        &self,
        route: &'static Route,
        info: &OperationInfo,
        origin: &Url,
        next: &Url,
        options: Option<&Arc<RequestOptions>>,
    ) -> Result<Operation, Error> {
        if !is_same_origin(next, origin) {
            return Err(Error::usage(format!(
                "pagination Link header points to a different origin: {}",
                crate::security::redact_url(next)
            )));
        }
        // The page's own request options, not this client's: a walk is one call, and every
        // page of it carries what its first page did (SPEC §13).
        Ok(Operation::at(
            route,
            info.clone(),
            next.clone(),
            options.cloned(),
        ))
    }

    /// Sends an operation: applies credentials and account scope, retries transient
    /// failures under SPEC §7's three gates, resends once after a refreshed 401, and maps
    /// every non-2xx status onto an [`Error`].
    pub async fn execute(&self, operation: Operation) -> Result<Response, Error> {
        let deadline = self.deadline();
        self.observe(&operation, self.dispatch(&operation, &deadline))
            .await
    }

    /// Runs `work` inside the operation hook lifecycle. The operation deadline is applied
    /// inside `work`, at each await, so a request the deadline cuts short still reports
    /// its end to the request hooks before the operation ends.
    pub(crate) async fn observe<T>(
        &self,
        operation: &Operation,
        work: impl std::future::Future<Output = Result<T, Error>>,
    ) -> Result<T, Error> {
        let started = Instant::now();
        let hooks = self.shared.hooks.clone();
        crate::hooks::guarded(|| hooks.on_operation_start(&operation.info));
        let outcome = work.await;
        let result = OperationResult {
            error: outcome.as_ref().err(),
            duration: started.elapsed(),
        };
        crate::hooks::guarded(|| hooks.on_operation_end(&operation.info, &result));
        outcome
    }

    #[cfg(feature = "tracing")]
    async fn dispatch(
        &self,
        operation: &Operation,
        deadline: &Deadline,
    ) -> Result<Response, Error> {
        use tracing::Instrument;
        let span = tracing::info_span!(
            "basecamp.operation",
            operation = operation.route.id,
            service = operation.route.service,
            http.status = tracing::field::Empty,
            request_id = tracing::field::Empty,
        );
        self.attempts(operation, deadline).instrument(span).await
    }

    #[cfg(not(feature = "tracing"))]
    async fn dispatch(
        &self,
        operation: &Operation,
        deadline: &Deadline,
    ) -> Result<Response, Error> {
        self.attempts(operation, deadline).await
    }

    /// SPEC §7's loop, written out in the order the specification states it.
    #[allow(clippy::too_many_lines)]
    async fn attempts(
        &self,
        operation: &Operation,
        deadline: &Deadline,
    ) -> Result<Response, Error> {
        let route = operation.route;
        let retry = &route.metadata.retry;
        let eligible = route.retry_eligible();
        // The transient-retry ceiling (SPEC §7), and the budget the replay after a
        // refreshed 401 draws on (SPEC §4): the same ceiling on a retry-eligible route, the
        // caller's cap alone on one the gates make single-attempt, which otherwise could
        // never replay.
        let attempts = if eligible {
            effective_attempts(self.shared.config.max_retries, retry.max_attempts)
        } else {
            1
        };
        let budget = if eligible {
            attempts
        } else {
            effective_attempts(self.shared.config.max_retries, u32::MAX)
        };
        let url = self.url_for(operation)?;
        // Checked once, before anything is sent (SPEC §13 "Owned headers").
        let caller_headers = match &operation.options.0 {
            Some(options) => options.validated_headers()?,
            None => Vec::new(),
        };
        let hooks = &self.shared.hooks;
        let mut refreshed = false;
        let mut attempt: u32 = 1;
        let mut retry_index: u32 = 0;

        loop {
            // Read before authenticating: a stamp older than the credentials shares the
            // verdict of the refresh that produced them, where a newer one would refresh
            // again.
            let generation = self.shared.auth.generation();
            let mut request = deadline.bound(self.prepare(operation, &url)).await?;
            // SPEC §13's order: the SDK's request, credentials included, then the caller's
            // headers, then `configure`, then the transport with the options.
            if let Some(options) = &operation.options.0 {
                options.apply(&caller_headers, &mut request)?;
            }
            let info = RequestInfo {
                method: operation.method.clone(),
                url: url.clone(),
                attempt,
            };
            crate::hooks::guarded(|| hooks.on_request_start(&info));
            let sent_at = Instant::now();
            // Empty options take the transport entry point the call always took.
            let sent = match &operation.options.0 {
                Some(options) => {
                    deadline
                        .bound(self.shared.http.send_with_options(request, options))
                        .await
                }
                None => deadline.bound(self.shared.http.send(request)).await,
            };
            let duration = sent_at.elapsed();

            match sent {
                Err(error) => {
                    crate::hooks::guarded(|| {
                        hooks.on_request_end(
                            &info,
                            &RequestResult {
                                status: None,
                                duration,
                                error: Some(&error),
                                retry_after: None,
                            },
                        );
                    });
                    // A timed-out attempt spent its whole per-attempt budget; another
                    // would spend another on the same slowness (SPEC §14).
                    if eligible
                        && attempt < attempts
                        && !error.is_timeout()
                        && !error.is_deadline_exceeded()
                    {
                        let delay =
                            backoff_with_jitter(retry, retry_index, self.shared.config.max_jitter);
                        crate::hooks::guarded(|| hooks.on_retry(&info, attempt + 1, &error, delay));
                        deadline.wait(delay).await?;
                        retry_index += 1;
                        attempt += 1;
                    } else {
                        return Err(error);
                    }
                }
                Ok(response) => {
                    let status = response.status();
                    let retry_after =
                        parse_retry_after_header(response.headers(), jiff::Timestamp::now());
                    #[cfg(feature = "tracing")]
                    {
                        let span = tracing::Span::current();
                        span.record("http.status", status.as_u16());
                        if let Some(id) = response
                            .headers()
                            .get("x-request-id")
                            .and_then(|v| v.to_str().ok())
                        {
                            span.record("request_id", id);
                        }
                    }
                    if status == StatusCode::UNAUTHORIZED
                        && !refreshed
                        && attempt < budget
                        && self.shared.auth.refreshable()
                    {
                        let cause = Error::from_response(status, response.headers(), &[]);
                        crate::hooks::guarded(|| {
                            hooks.on_request_end(
                                &info,
                                &RequestResult {
                                    status: Some(status),
                                    duration,
                                    error: Some(&cause),
                                    retry_after,
                                },
                            );
                        });
                        refreshed = true;
                        let renewed =
                            match deadline.bound(self.shared.auth.refresh(generation)).await {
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
                        return Err(self.finish_failure(operation, response, deadline).await);
                    }
                    if eligible && attempt < attempts && retry.retry_on.contains(&status.as_u16()) {
                        let cause = Error::from_response(status, response.headers(), &[]);
                        crate::hooks::guarded(|| {
                            hooks.on_request_end(
                                &info,
                                &RequestResult {
                                    status: Some(status),
                                    duration,
                                    error: Some(&cause),
                                    retry_after,
                                },
                            );
                        });
                        let delay = match retry_after {
                            Some(seconds) => Duration::from_secs(u64::from(seconds)),
                            None => backoff_with_jitter(
                                retry,
                                retry_index,
                                self.shared.config.max_jitter,
                            ),
                        };
                        crate::hooks::guarded(|| hooks.on_retry(&info, attempt + 1, &cause, delay));
                        deadline.wait(delay).await?;
                        retry_index += 1;
                        attempt += 1;
                        continue;
                    }
                    let finished = self
                        .finish(operation, url.clone(), response, deadline)
                        .await;
                    crate::hooks::guarded(|| {
                        hooks.on_request_end(
                            &info,
                            &RequestResult {
                                status: Some(status),
                                duration,
                                error: finished.as_ref().err(),
                                retry_after,
                            },
                        );
                    });
                    // A connection that broke while the body was streaming is the same
                    // transport failure as one that broke before the status arrived, and
                    // is retried the same way; a decode or size refusal is not.
                    match finished {
                        Err(error)
                            if eligible
                                && attempt < attempts
                                && error.code() == ErrorCode::Network
                                && !error.is_timeout()
                                && !error.is_deadline_exceeded() =>
                        {
                            let delay = backoff_with_jitter(
                                retry,
                                retry_index,
                                self.shared.config.max_jitter,
                            );
                            crate::hooks::guarded(|| {
                                hooks.on_retry(&info, attempt + 1, &error, delay);
                            });
                            deadline.wait(delay).await?;
                            retry_index += 1;
                            attempt += 1;
                        }
                        finished => return finished,
                    }
                }
            }
        }
    }

    /// SPEC §3's `buildURL`: an absolute same-origin URL as given; else the base URL —
    /// any path it carries included — the account id and the path.
    pub(crate) fn url_for(&self, operation: &Operation) -> Result<Url, Error> {
        let mut url = if let Some(url) = &operation.url {
            if !is_same_origin(url, &self.shared.base_url) {
                return Err(Error::usage("absolute URL must be same-origin as base_url"));
            }
            url.clone()
        } else {
            let path = operation.path.trim_start_matches('/');
            let mut url = self.shared.base_url.clone();
            let prefix = self.shared.base_url.path().trim_end_matches('/');
            let account = account_segment(&self.account_id)?;
            url.set_path(&format!("{prefix}/{account}/{path}"));
            url
        };
        if !operation.query.is_empty() {
            url.query_pairs_mut().extend_pairs(&operation.query);
        }
        Ok(url)
    }

    async fn prepare(&self, operation: &Operation, url: &Url) -> Result<Request<Bytes>, Error> {
        let mut request = Request::builder()
            .method(operation.method.clone())
            .uri(url.as_str())
            .body(Bytes::new())
            .map_err(|error| Error::usage(format!("request could not be built: {error}")))?;
        let headers = request.headers_mut();
        headers.insert(USER_AGENT, header_value(&self.shared.user_agent)?);
        headers.insert(ACCEPT, HeaderValue::from_static("application/json"));
        if let Some(body) = &operation.body {
            headers.insert(CONTENT_TYPE, header_value(&body.content_type)?);
            *request.body_mut() = body.bytes.clone();
        }
        self.shared.auth.authenticate(&mut request).await?;
        Ok(request)
    }

    async fn finish(
        &self,
        operation: &Operation,
        url: Url,
        response: HttpResponse<Body>,
        deadline: &Deadline,
    ) -> Result<Response, Error> {
        let status = response.status();
        if !status.is_success() {
            return Err(self.finish_failure(operation, response, deadline).await);
        }
        let headers = response.headers().clone();
        let limit = self.shared.config.max_response_body_bytes;
        let body = deadline
            .bound(
                response
                    .into_body()
                    .collect(limit, || Error::response_too_large(limit)),
            )
            .await?;
        if operation.route.response == Representation::Json
            && body.is_empty()
            && status != StatusCode::NO_CONTENT
        {
            let mut error = Error::malformed_response("empty body");
            if let Some(id) = headers.get("x-request-id").and_then(|v| v.to_str().ok()) {
                error = error.with_request_id(id);
            }
            return Err(error);
        }
        Ok(Response {
            status,
            headers,
            body,
            url,
        })
    }

    /// The error a non-2xx response maps to, its body read under the deadline: a body
    /// that stalls past it is the deadline error, and one that fails to read is the
    /// status alone.
    async fn finish_failure(
        &self,
        _operation: &Operation,
        response: HttpResponse<Body>,
        deadline: &Deadline,
    ) -> Error {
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

#[cfg(feature = "reqwest")]
fn shipped_http_client(timeout: Duration) -> Result<Arc<dyn HttpClient>, Error> {
    Ok(Arc::new(crate::http::ReqwestClient::with_timeout(timeout)?))
}

#[cfg(not(feature = "reqwest"))]
fn shipped_http_client(_timeout: Duration) -> Result<Arc<dyn HttpClient>, Error> {
    Err(Error::usage(
        "no HTTP client: supply one with ClientBuilder::http_client, or enable the reqwest feature",
    ))
}

/// The account id as one path segment: percent-encoded, and never a segment that the URL
/// parser would fold away (`.`, `..`, nothing at all), which would put the request outside
/// the account's scope.
fn account_segment(account_id: &str) -> Result<String, Error> {
    let trimmed = account_id.trim_matches('.');
    if account_id.is_empty() || trimmed.is_empty() {
        return Err(Error::usage(format!(
            "account id {account_id:?} is not a path segment"
        )));
    }
    Ok(percent_encoding::utf8_percent_encode(account_id, ACCOUNT_SEGMENT).to_string())
}

const ACCOUNT_SEGMENT: &percent_encoding::AsciiSet = &percent_encoding::NON_ALPHANUMERIC
    .remove(b'-')
    .remove(b'_')
    .remove(b'.')
    .remove(b'~');

fn parse_base_url(base_url: &str) -> Result<Url, Error> {
    let mut url = Url::parse(base_url.trim_end_matches('/'))
        .map_err(|error| Error::usage(format!("base URL {base_url}: {error}")))?;
    if url.cannot_be_a_base() || url.host_str().is_none() {
        return Err(Error::usage(format!("base URL {base_url} has no host")));
    }
    require_secure_endpoint(&url).map_err(|_| Error::usage("base URL must use HTTPS"))?;
    url.set_query(None);
    url.set_fragment(None);
    Ok(url)
}

pub(crate) fn header_value(value: &str) -> Result<HeaderValue, Error> {
    HeaderValue::from_str(value)
        .map_err(|_| Error::usage(format!("{value:?} is not a valid header value")))
}

impl From<ErrorCode> for Error {
    fn from(code: ErrorCode) -> Error {
        Error::new(code, code.as_str())
    }
}
