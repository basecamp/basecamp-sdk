//! SPEC §13 "Per-Call Request Options": what one call carries, unread, to the transport.
//!
//! An application that brings its own [`HttpClient`](crate::http::HttpClient) often needs to
//! tell it something about one call — a cache policy its repository layer chose, a tracing
//! tag, an idempotency key it minted. The SDK cannot know what those mean and does not try:
//! [`RequestOptions::values`] is a type-keyed map the SDK never reads, and the whole set
//! reaches [`HttpClient::send_with_options`](crate::http::HttpClient::send_with_options) on
//! every request the call makes — each retry attempt, the replay after a refreshed 401, and
//! every page a walk fetches. Headers and [`RequestOptions::configure`] are the only fields
//! the SDK interprets.
//!
//! Options attach to an [`AccountClient`](crate::AccountClient) scope:
//! [`AccountClient::with_request_options`](crate::AccountClient::with_request_options)
//! answers a copy of the client whose calls all carry them, so every generated operation,
//! and every hand-written composite built over them, takes them without a new parameter.

use std::fmt;
use std::sync::Arc;

use bytes::Bytes;

use crate::consistency::FreshnessMode;
use crate::error::Error;
use crate::http::{HeaderName, HeaderValue, Request};

/// The hook [`RequestOptions::configure`] installs.
type Configure = Arc<dyn Fn(&mut Request<Bytes>) + Send + Sync>;

/// Per-call request options (SPEC §13). The default is empty, and a call made with it
/// sends exactly what it would have sent without it, through [`HttpClient::send`].
///
/// [`HttpClient::send`]: crate::http::HttpClient::send
#[derive(Clone, Default)]
pub struct RequestOptions {
    values: http::Extensions,
    headers: Vec<(String, String)>,
    configure: Option<Configure>,
    freshness: FreshnessMode,
}

/// SPEC §18 rule 7: the options the read before a merge write carries. The caller's
/// values, headers and `configure` stay; its `Cache-Control`, in any spelling, is replaced
/// by `no-cache`, so any cache beneath the read revalidates instead of handing back a body
/// the write would put back over a concurrent change. Headers the call would refuse are
/// left as given, so the read meets the same `usage` error before it sends anything: two
/// spellings of `Cache-Control`, or one with a line break, must not be washed away here.
pub(crate) fn revalidating(options: Option<&RequestOptions>) -> RequestOptions {
    let mut revalidating = options.cloned().unwrap_or_default();
    if revalidating.validated_headers().is_ok() {
        revalidating
            .headers
            .retain(|(name, _)| !name.eq_ignore_ascii_case("cache-control"));
        revalidating
            .headers
            .push(("Cache-Control".to_string(), "no-cache".to_string()));
    }
    revalidating
}

/// Whether a call made with `options` may share the client's caches: the Campfire index
/// recordings summaries discover through (SPEC Appendix F) is shared only by calls with no
/// value, no `configure` and no caller `Cache-Control`. An app executor can route a call to
/// another identity on a value, a `configure` can replace the credential, and a
/// `Cache-Control` changes what a cache beneath may answer, so a read made under any of them
/// is not every caller's to reuse. Other headers share the cache.
pub(crate) fn shares_client_caches(options: Option<&RequestOptions>) -> bool {
    options.is_none_or(|options| {
        options.values.is_empty()
            && options.configure.is_none()
            && !options
                .headers
                .iter()
                .any(|(name, _)| name.eq_ignore_ascii_case("cache-control"))
    })
}

/// SPEC §18 "Attachment Uploads": the options an upload's PUT carries. A copy of the
/// caller's, values, headers and `configure` kept, with any `Content-MD5` of theirs, in any
/// spelling, replaced by the digest of the bytes the PUT sends: a stale or mistyped one
/// would turn the composite's own resend into a 403. As in [`revalidating`], headers the
/// call would refuse are left as given, so the PUT meets the same `usage` error.
pub(crate) fn with_content_md5(
    options: Option<&RequestOptions>,
    content_md5: &str,
) -> RequestOptions {
    let mut put = options.cloned().unwrap_or_default();
    if put.validated_headers().is_ok() {
        put.headers
            .retain(|(name, _)| !name.eq_ignore_ascii_case("content-md5"));
        put.headers
            .push(("Content-MD5".to_string(), content_md5.to_string()));
    }
    put
}

impl RequestOptions {
    /// Empty options.
    pub fn new() -> RequestOptions {
        RequestOptions::default()
    }

    /// Adds an opaque value for the transport, keyed by its own type: a value of a type
    /// already present replaces it. The SDK never reads, logs or sends it; the transport
    /// reads it back with [`RequestOptions::get`].
    #[must_use]
    pub fn value<T: Clone + Send + Sync + 'static>(mut self, value: T) -> RequestOptions {
        self.values.insert(value);
        self
    }

    /// Adds a header sent on every request the call makes, replacing a same-named header
    /// the SDK set and does not own. `Authorization`, `User-Agent`, `Accept` and
    /// `Content-Type` are the SDK's: naming one (in any case), a name that is not an
    /// RFC 9110 token, a value with a CR, LF or NUL, or two names that differ only by ASCII
    /// case (`X-Trace` and `x-trace`) fails the call with a `usage` error before anything
    /// is sent. Adding the same name again, spelled the same, replaces the earlier value.
    #[must_use]
    pub fn header(mut self, name: impl Into<String>, value: impl Into<String>) -> RequestOptions {
        self.headers.push((name.into(), value.into()));
        self
    }

    /// Runs `configure` on the request just before it is handed to the transport, on every
    /// attempt and every page, after the SDK's own last word on it (credentials included).
    /// It may change anything, owned headers included, except the request's origin, its
    /// method and its `Idempotency-Key`: a hook that changes the scheme, host or port,
    /// the method, or adds, removes or changes the `Idempotency-Key` fails the call with a
    /// `usage` error, and that request is not sent. A caller who wants their own key sets
    /// it as a header option, which every attempt then carries.
    #[must_use]
    pub fn configure(
        mut self,
        configure: impl Fn(&mut Request<Bytes>) + Send + Sync + 'static,
    ) -> RequestOptions {
        self.configure = Some(Arc::new(configure));
        self
    }

    /// The call's freshness mode (SPEC §13 "Read-Your-Writes Tokens"):
    /// [`FreshnessMode::Require`] to confirm a write by reading it back,
    /// [`FreshnessMode::Omit`] to send no tokens. The default is
    /// [`FreshnessMode::Automatic`].
    ///
    /// ```no_run
    /// # async fn run(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// use basecamp_sdk::{ErrorCode, FreshnessMode, RequestOptions};
    ///
    /// let confirmed =
    ///     account.with_request_options(RequestOptions::new().freshness(FreshnessMode::Require));
    /// match confirmed.todos().get(42).await {
    ///     // Reflects every write this client made in the last 15 s.
    ///     Ok(todo) => println!("{}", todo.content),
    ///     // Not confirmed: keep the pending state.
    ///     Err(error) if error.code() == ErrorCode::NotConfirmed => {}
    ///     Err(error) => return Err(error),
    /// }
    /// # Ok(())
    /// # }
    /// ```
    #[must_use]
    pub fn freshness(mut self, mode: FreshnessMode) -> RequestOptions {
        self.freshness = mode;
        self
    }

    /// The call's freshness mode.
    pub fn freshness_mode(&self) -> FreshnessMode {
        self.freshness
    }

    /// The opaque value of type `T`, when the caller attached one.
    pub fn get<T: Send + Sync + 'static>(&self) -> Option<&T> {
        self.values.get::<T>()
    }

    /// Every opaque value, as the type-keyed map they travel in.
    pub fn values(&self) -> &http::Extensions {
        &self.values
    }

    /// The caller's headers, in the order they were added.
    pub fn headers(&self) -> impl Iterator<Item = (&str, &str)> {
        self.headers
            .iter()
            .map(|(name, value)| (name.as_str(), value.as_str()))
    }

    /// Whether a `configure` hook is set.
    pub fn has_configure(&self) -> bool {
        self.configure.is_some()
    }

    /// Whether these are the empty options: no value, no header, no hook, and the default
    /// freshness mode.
    pub fn is_empty(&self) -> bool {
        self.values.is_empty()
            && self.headers.is_empty()
            && self.configure.is_none()
            && self.freshness == FreshnessMode::Automatic
    }

    /// The caller's headers checked once, before the call sends anything (SPEC §13
    /// "Owned headers").
    pub(crate) fn validated_headers(&self) -> Result<Vec<(HeaderName, HeaderValue)>, Error> {
        self.headers
            .iter()
            .map(|(name, value)| {
                if !is_token(name) {
                    return Err(Error::usage(format!(
                        "request option header {name:?} is not a valid header name"
                    )));
                }
                if OWNED.iter().any(|owned| name.eq_ignore_ascii_case(owned)) {
                    return Err(Error::usage(format!(
                        "request option header {name:?} is set by the SDK and cannot be overridden"
                    )));
                }
                if TRANSPORT.iter().any(|transport| name.eq_ignore_ascii_case(transport)) {
                    return Err(Error::usage(format!(
                        "request option header {name:?} is managed by the HTTP transport (framing or routing) and cannot be set per call"
                    )));
                }
                if let Some((other, _)) = self
                    .headers
                    .iter()
                    .find(|(other, _)| other != name && other.eq_ignore_ascii_case(name))
                {
                    return Err(Error::usage(format!(
                        "request option headers {other:?} and {name:?} differ only by case"
                    )));
                }
                if value.bytes().any(|byte| matches!(byte, b'\r' | b'\n' | 0)) {
                    return Err(Error::usage(format!(
                        "request option header {name:?} has a line break or NUL in its value"
                    )));
                }
                let header_name = HeaderName::from_bytes(name.as_bytes()).map_err(|_| {
                    Error::usage(format!(
                        "request option header {name:?} is not a valid header name"
                    ))
                })?;
                let header_value = HeaderValue::from_bytes(value.as_bytes()).map_err(|_| {
                    Error::usage(format!(
                        "request option header {name:?} has a value that cannot be sent"
                    ))
                })?;
                Ok((header_name, header_value))
            })
            .collect()
    }

    /// SPEC §13's order on each request, after the SDK built it: the caller's headers
    /// replace same-named ones, then the hook runs. The hook may change anything but the
    /// request's origin, its method and its `Idempotency-Key`; one that changes any of them
    /// fails the call before the request is sent. Every request that runs `configure`
    /// passes through here, every attempt, replay, resend and page alike, so a refusal on a
    /// retry ends the call with nothing more sent.
    pub(crate) fn apply(
        &self,
        headers: &[(HeaderName, HeaderValue)],
        request: &mut Request<Bytes>,
    ) -> Result<(), Error> {
        for (name, value) in headers {
            request.headers_mut().insert(name.clone(), value.clone());
        }
        if let Some(configure) = &self.configure {
            let before = Origin::of(request.uri());
            let method = request.method().clone();
            let key = idempotency_keys(request);
            configure(request);
            if Origin::of(request.uri()) != before {
                return Err(Error::usage(
                    "request options configure hook changed the request's origin",
                ));
            }
            // Retry eligibility and the cache were decided for this method: a GET's
            // retries applied to a write would repeat it when a response is lost.
            if *request.method() != method {
                return Err(Error::usage(
                    "request options configure hook changed the request's method",
                ));
            }
            // SPEC §13 "Idempotency Keys": the key is the SDK's, as the method is, so every
            // attempt sent carries the key the SDK set (or none, as it set none).
            if idempotency_keys(request) != key {
                return Err(Error::usage(
                    "request options configure hook may not add, remove or change the Idempotency-Key",
                ));
            }
        }
        Ok(())
    }
}

/// Every `Idempotency-Key` value the request carries, in order: none is a value too.
fn idempotency_keys(request: &Request<Bytes>) -> Vec<HeaderValue> {
    request
        .headers()
        .get_all(crate::consistency::IDEMPOTENCY_KEY)
        .iter()
        .cloned()
        .collect()
}

/// A call's request options as an [`Operation`](crate::Operation) or a
/// [`Page`](crate::Page) carries them: `None` is the empty default.
///
/// It asserts unwind safety so the types carrying it keep the `UnwindSafe` and
/// `RefUnwindSafe` they had before options existed. That is sound for what the SDK does
/// with them: the options sit behind an `Arc` and are never mutated after the caller built
/// them, so a panic cannot leave them half-changed; the `configure` hook and the opaque
/// values are the caller's own code and data, as unwind-safe as the caller made them.
#[derive(Clone, Debug, Default)]
pub(crate) struct Carried(pub(crate) Option<Arc<RequestOptions>>);

impl std::panic::UnwindSafe for Carried {}
impl std::panic::RefUnwindSafe for Carried {}

/// A request's origin: scheme, host and port, compared without regard to ASCII case and
/// with the scheme's default port written out, so `https://h` and `HTTPS://H:443` agree.
#[derive(PartialEq)]
struct Origin(Option<String>, Option<String>, Option<u16>);

impl Origin {
    fn of(uri: &http::Uri) -> Origin {
        let scheme = uri.scheme_str().map(str::to_ascii_lowercase);
        let port = uri.port_u16().or(match scheme.as_deref() {
            Some("https") => Some(443),
            Some("http") => Some(80),
            _ => None,
        });
        Origin(scheme, uri.host().map(str::to_ascii_lowercase), port)
    }
}

/// The headers SPEC §13 requires the SDK to set, and so refuses from a caller.
const OWNED: [&str; 4] = ["authorization", "user-agent", "accept", "content-type"];

/// SPEC §13 "Transport headers": framing and routing are the transport's. One
/// list in every SDK, whatever reqwest or hyper would let through.
const TRANSPORT: [&str; 9] = [
    "host",
    "content-length",
    "transfer-encoding",
    "connection",
    "keep-alive",
    "upgrade",
    "expect",
    "te",
    "trailer",
];

/// RFC 9110 §5.6.2 `token`: one or more `tchar`.
fn is_token(name: &str) -> bool {
    !name.is_empty()
        && name.bytes().all(|byte| {
            byte.is_ascii_alphanumeric()
                || matches!(
                    byte,
                    b'!' | b'#'
                        | b'$'
                        | b'%'
                        | b'&'
                        | b'\''
                        | b'*'
                        | b'+'
                        | b'-'
                        | b'.'
                        | b'^'
                        | b'_'
                        | b'`'
                        | b'|'
                        | b'~'
                )
        })
}

/// Names the headers, never their values or the opaque values: either may carry a
/// credential the caller minted.
impl fmt::Debug for RequestOptions {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("RequestOptions")
            .field("values", &self.values.len())
            .field(
                "headers",
                &self
                    .headers
                    .iter()
                    .map(|(name, _)| name)
                    .collect::<Vec<_>>(),
            )
            .field("configure", &self.configure.is_some())
            .field("freshness", &self.freshness)
            .finish()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn refused(options: &RequestOptions) -> String {
        let error = options.validated_headers().unwrap_err();
        assert_eq!(error.code(), crate::ErrorCode::Usage);
        error.message().to_string()
    }

    #[test]
    fn owned_headers_are_refused_in_any_case() {
        for name in [
            "Authorization",
            "authorization",
            "USER-AGENT",
            "Accept",
            "content-type",
        ] {
            refused(&RequestOptions::new().header(name, "x"));
        }
    }

    #[test]
    fn transport_headers_are_refused_in_any_case() {
        for name in [
            "Host",
            "content-length",
            "Transfer-Encoding",
            "connection",
            "Keep-Alive",
            "upgrade",
            "Expect",
            "te",
            "Trailer",
        ] {
            refused(&RequestOptions::new().header(name, "x"));
        }
    }

    #[test]
    fn unsendable_names_and_values_are_refused() {
        refused(&RequestOptions::new().header("X Tag", "x"));
        refused(&RequestOptions::new().header("", "x"));
        refused(&RequestOptions::new().header("X-Tag:", "x"));
        refused(&RequestOptions::new().header("X-Tag", "a\r\nX-Injected: 1"));
        refused(&RequestOptions::new().header("X-Tag", "a\nb"));
        refused(&RequestOptions::new().header("X-Tag", "a\0b"));
    }

    #[test]
    fn names_differing_only_by_case_are_refused() {
        let message = refused(
            &RequestOptions::new()
                .header("X-Trace", "a")
                .header("x-trace", "b"),
        );
        assert!(message.contains("differ only by case"), "{message}");
        let options = RequestOptions::new()
            .header("X-Trace", "a")
            .header("X-Trace", "b");
        let headers = options.validated_headers().unwrap();
        let mut sent = request("https://3.basecampapi.com/999/projects.json");
        options.apply(&headers, &mut sent).unwrap();
        let values: Vec<_> = sent.headers().get_all("x-trace").iter().collect();
        assert_eq!(values, ["b"], "the same spelling twice is a replacement");
    }

    fn request(uri: &str) -> Request<Bytes> {
        http::Request::builder()
            .uri(uri)
            .body(Bytes::new())
            .unwrap()
    }

    #[test]
    fn configure_may_not_move_the_origin() {
        for target in [
            "http://3.basecampapi.com/999/projects.json",
            "https://evil.example/999/projects.json",
            "https://3.basecampapi.com:8443/999/projects.json",
        ] {
            let options = RequestOptions::new().configure(move |request| {
                *request.uri_mut() = target.parse().unwrap();
            });
            let mut sent = request("https://3.basecampapi.com/999/projects.json");
            let error = options.apply(&[], &mut sent).unwrap_err();
            assert_eq!(error.code(), crate::ErrorCode::Usage, "{target}");
        }
    }

    #[test]
    fn configure_may_not_change_the_method() {
        let options = RequestOptions::new().configure(|request| {
            *request.method_mut() = http::Method::DELETE;
        });
        let mut sent = request("https://3.basecampapi.com/999/projects.json");
        let error = options.apply(&[], &mut sent).unwrap_err();
        assert_eq!(error.code(), crate::ErrorCode::Usage);
    }

    #[test]
    fn configure_may_not_add_remove_or_change_the_idempotency_key() {
        fn keyed(key: Option<&'static str>) -> Request<Bytes> {
            let mut sent = request("https://3.basecampapi.com/999/projects.json");
            if let Some(key) = key {
                sent.headers_mut()
                    .insert("idempotency-key", HeaderValue::from_static(key));
            }
            sent
        }
        let add = RequestOptions::new().configure(|request| {
            request
                .headers_mut()
                .insert("Idempotency-Key", HeaderValue::from_static("k-2"));
        });
        let remove = RequestOptions::new().configure(|request| {
            request.headers_mut().remove("idempotency-key");
        });
        let append = RequestOptions::new().configure(|request| {
            request
                .headers_mut()
                .append("idempotency-key", HeaderValue::from_static("k-1"));
        });
        for (options, before, case) in [
            (&add, None, "added"),
            (&add, Some("k-1"), "changed"),
            (&remove, Some("k-1"), "removed"),
            (&append, Some("k-1"), "sent twice"),
        ] {
            let error = options.apply(&[], &mut keyed(before)).unwrap_err();
            assert_eq!(error.code(), crate::ErrorCode::Usage, "{case}");
            assert!(error.message().contains("Idempotency-Key"), "{case}");
        }
        // The same value written back, or a key that was never there removed, is no change.
        add.apply(&[], &mut keyed(Some("k-2"))).unwrap();
        remove.apply(&[], &mut keyed(None)).unwrap();
        // A caller's header is set before the hook runs, so it is the key the hook must keep.
        let headers = [(
            HeaderName::from_static("idempotency-key"),
            HeaderValue::from_static("mine"),
        )];
        let error = add.apply(&headers, &mut keyed(None)).unwrap_err();
        assert_eq!(error.code(), crate::ErrorCode::Usage);
    }

    #[test]
    fn configure_may_change_the_path_and_spell_the_origin_differently() {
        let options = RequestOptions::new().configure(|request| {
            *request.uri_mut() = "HTTPS://3.BasecampAPI.com:443/999/other.json?x=1"
                .parse()
                .unwrap();
        });
        let mut sent = request("https://3.basecampapi.com/999/projects.json");
        options.apply(&[], &mut sent).unwrap();
        assert_eq!(sent.uri().path(), "/999/other.json");
    }

    #[test]
    fn a_token_name_and_a_plain_value_pass() {
        let headers = RequestOptions::new()
            .header("X-Request-Tag", "tag 1\tok")
            .header("If-None-Match", "\"abc\"")
            .validated_headers()
            .unwrap();
        assert_eq!(headers.len(), 2);
        assert_eq!(headers[0].0, "x-request-tag");
    }

    #[derive(Clone, Debug, PartialEq)]
    struct CachePolicy(&'static str);

    #[test]
    fn values_are_keyed_by_type_and_never_in_debug() {
        let options = RequestOptions::new()
            .value(CachePolicy("secret-policy"))
            .header("X-Tag", "secret-value");
        assert_eq!(
            options.get::<CachePolicy>(),
            Some(&CachePolicy("secret-policy"))
        );
        assert_eq!(options.get::<String>(), None);
        let shown = format!("{options:?}");
        assert!(!shown.contains("secret"), "{shown}");
        assert!(shown.contains("X-Tag"), "{shown}");
        assert!(RequestOptions::new().is_empty());
        assert!(!options.is_empty());
    }
}
