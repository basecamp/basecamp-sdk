//! SPEC §3: the client, and the account-scoped client every service hangs off.

use std::fmt;
use std::future::Future;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex, PoisonError};
use std::time::{Duration, Instant};

use bytes::Bytes;
use serde::de::DeserializeOwned;
use url::Url;

use crate::auth::{AuthStrategy, BearerAuth, StaticTokenProvider, TokenProvider};
use crate::config::Config;
use crate::consistency::{
    FreshAfterJar, Freshness, FreshnessMode, IDEMPOTENCY_KEY, IdempotencySupport,
    REFUSAL_IN_PROGRESS, REFUSAL_UNSUPPORTED, error_body_code, is_idempotency_key,
    mint_idempotency_key, refuses_outcome_unknown,
};
use crate::deadline::Deadline;
use crate::error::{Error, ErrorCode, parse_retry_after_header};
use crate::executor::{
    DefaultExecutor, ExecutorRequest, ExecutorResponse, RequestBody, RequestExecutor,
};
use crate::hooks::{Hooks, NoopHooks, OperationInfo, OperationResult, RequestInfo, RequestResult};
use crate::http::header::{ACCEPT, CACHE_CONTROL, CONTENT_LENGTH, CONTENT_TYPE, USER_AGENT};
use crate::http::{
    Body, HeaderMap, HeaderName, HeaderValue, HttpClient, Method, Request,
    Response as HttpResponse, StatusCode,
};
use crate::operation::Operation;
use crate::pagination::Page;
use crate::request_options::{Carried, RequestOptions};
use crate::retry::{backoff_with_jitter, effective_attempts};
use crate::route::{Representation, RetryConfig, Route};
use crate::security::{is_same_origin, require_secure_endpoint_allowing};
use crate::services::campfire_index::CampfireIndex;
use crate::version::default_user_agent;
use futures_util::StreamExt;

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
    /// The client a create's probe goes out on (SPEC §13 "Probe on ambiguity"): one
    /// attempt, no `Fresh-After`, and nothing of its answer kept but what it says about
    /// `Idempotency-Key`.
    probe: bool,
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
    /// The app executor every API request goes through, when the client was built with
    /// one (SPEC §13 "Request Executor"); `None` is the default stack.
    pub(crate) executor: Option<Arc<dyn RequestExecutor>>,
    /// What a download's signed second hop goes out on (SPEC §14 "Hop Transports"): the
    /// caller's [`ClientBuilder::signed_download_client`], else a bare client the SDK builds, else
    /// nothing, and the download fails with `usage`. Never the caller's
    /// [`ClientBuilder::http_client`], which carries their own credentials and layers.
    pub(crate) signed_download: Option<Arc<dyn HttpClient>>,
    /// The hosts that may use plain HTTP besides localhost, normalized
    /// ([`ClientBuilder::development_http_hosts`]). An HTTPS exemption only: every
    /// same-origin check applies to them unchanged.
    pub(crate) development_http_hosts: Vec<String>,
    /// The web origins beyond the base URL's own and its family's, checked
    /// ([`ClientBuilder::web_origins`]).
    pub(crate) web_origins: Vec<crate::resolve::Origin>,
    /// The read-your-writes tokens this client's writes earned (SPEC §13), shared by every
    /// [`AccountClient`] derived from it.
    pub(crate) fresh_after: FreshAfterJar,
    /// What the API origin's responses have said about `Idempotency-Key` (SPEC §13
    /// "Support, per origin"), shared the same way.
    pub(crate) idempotency: IdempotencySupport,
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
    /// The URL the answer came from: the URL the request was sent to, since the transport
    /// follows no redirect.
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
    executor: Option<Arc<dyn RequestExecutor>>,
    signed_download: Option<Arc<dyn HttpClient>>,
    development_http_hosts: Vec<String>,
    web_origins: Vec<String>,
    /// Test-only: the discovery index reads real time unless a test hands it a clock, and
    /// the refresh floor cannot be crossed by waiting in a test.
    #[cfg(all(test, feature = "reqwest"))]
    campfire_clock: Option<crate::services::campfire_index::Clock>,
    /// Test-only: the jar reads real time unless a test hands it a clock.
    #[cfg(test)]
    fresh_after_clock: Option<crate::consistency::Clock>,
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
            executor: None,
            signed_download: None,
            development_http_hosts: Vec::new(),
            web_origins: Vec::new(),
            #[cfg(all(test, feature = "reqwest"))]
            campfire_clock: None,
            #[cfg(test)]
            fresh_after_clock: None,
        }
    }

    /// The clock the read-your-writes jar ages its tokens by. Test-only, as
    /// [`ClientBuilder::campfire_clock`] is.
    #[cfg(test)]
    pub(crate) fn fresh_after_clock(mut self, clock: crate::consistency::Clock) -> ClientBuilder {
        self.fresh_after_clock = Some(clock);
        self
    }

    #[cfg_attr(not(test), allow(clippy::unused_self))]
    fn jar(&self) -> FreshAfterJar {
        #[cfg(test)]
        if let Some(clock) = &self.fresh_after_clock {
            return FreshAfterJar::with_clock(clock.clone());
        }
        FreshAfterJar::new()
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

    /// Replaces the HTTP client every API request goes out on, a download's first hop
    /// included. It must not follow redirects; see [`HttpClient`]. The configured timeout
    /// then has no effect on API requests — a timeout belongs to the client that can
    /// enforce it.
    ///
    /// A download's second hop, the signed storage URL, never goes out on it (SPEC §14 "Hop
    /// Transports"): that URL is itself the credential, and this client may add credentials,
    /// cookies or headers of its own to whatever it sends. Hop 2 goes on a bare client the
    /// SDK builds (the `reqwest` feature), or on the one named
    /// with [`ClientBuilder::signed_download_client`]. So this client's proxy, TLS roots or
    /// pinning do not reach hop 2 unless that one carries them too; without the `reqwest`
    /// feature and without that one, a download that redirects fails with `usage`.
    pub fn http_client(mut self, http: impl HttpClient + 'static) -> ClientBuilder {
        self.http = Some(Arc::new(http));
        self
    }

    /// Sends every API request through `executor` instead of the SDK's own stack (SPEC §13
    /// "Request Executor"): each call, and each page of a walk, is exactly one
    /// [`RequestExecutor::execute`], whatever comes back. The SDK then sets no
    /// `Authorization`, never retries, follows no redirect and caches nothing — the
    /// executor owns all of that — so the client needs no credentials. Credentials given
    /// beside it are accepted and never used (the executor authenticates); an
    /// [`HttpClient`] beside it is refused with a `usage` error at [`ClientBuilder::build`],
    /// since the executor replaces the transport it would configure. Hooks still fire, once around each `execute`; a call whose request
    /// options carry a `configure` hook is refused with `usage` before `execute`.
    ///
    /// A download's first hop is one `execute`; a redirect it answers is followed by the
    /// SDK, and that second hop (the signed storage URL) never goes through the executor
    /// (SPEC §14 "Hop Transports"). It goes out bare on the client named with
    /// [`ClientBuilder::signed_download_client`], else on one the SDK builds (the
    /// `reqwest` feature). With neither, a download whose first hop
    /// redirects fails with `usage` before anything is sent: name a client, enable
    /// `reqwest`, or have the executor follow the redirect itself and answer the file.
    pub fn executor(mut self, executor: impl RequestExecutor + 'static) -> ClientBuilder {
        self.executor = Some(Arc::new(executor));
        self
    }

    /// The HTTP client a download's second hop goes out on (SPEC §14 "Hop Transports"):
    /// the GET of the signed storage URL hop 1 redirected to. Given with or without
    /// [`ClientBuilder::http_client`] or [`ClientBuilder::executor`]; without it, hop 2
    /// goes on a bare client the SDK builds (the `reqwest` feature), and never on either
    /// of those.
    ///
    /// The signed URL is itself a credential and must reach the storage host bare, so give
    /// a client that adds nothing — no `Authorization`, no cookie store, no default headers
    /// — and follows no redirect (SPEC §14 "Hop-2 Redirect Policy"; see [`HttpClient`]).
    /// The SDK sends it one request with no credential and no request options, fires no
    /// hooks for it, never retries it, and bounds it where nothing arrives — the wait for
    /// the answer, and each wait for the next piece of the body — by the configured
    /// timeout, never as a whole. Any timeout the client applies itself still applies too:
    /// a total one (`reqwest`'s `timeout`) caps every download at that, so leave it off
    /// this client and bound the connection with `connect_timeout` instead.
    ///
    /// This is the way to keep a proxy, private root certificates or pinning on hop 2:
    /// build a second [`ReqwestClient`](crate::http::ReqwestClient) from the same
    /// settings as your API client, minus its default headers, and pass it here. It is also
    /// how a client built without the `reqwest` feature downloads at all.
    pub fn signed_download_client(mut self, http: impl HttpClient + 'static) -> ClientBuilder {
        self.signed_download = Some(Arc::new(http));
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

    /// Hosts that may use plain `http`, as localhost may: for a mobile app on a physical
    /// device talking to a local Basecamp over a LAN name, say
    /// `http://3.basecamp.10.0.1.1.nip.io:3001`. **Set it only in debug builds**, the way
    /// Apple's ATS `NSExceptionDomains` or Android's `network_security_config`
    /// `cleartextTrafficPermitted` is.
    ///
    /// Each entry is a bare host — a name or an IPv4 address — with no scheme, port, path,
    /// userinfo or wildcard; [`ClientBuilder::build`] refuses a malformed one with `usage`,
    /// by [`development_http_host_refusal`](crate::development_http_host_refusal), which an app
    /// may call to filter a list it builds at run time.
    /// A host matches exactly, case-insensitively, at any port: listing `a.test` does not
    /// admit `x.a.test`. A listed host may then be the base URL and a download's signed
    /// second hop over plain `http`.
    ///
    /// It exempts those hosts from HTTPS only, never from the same-origin rule: an absolute
    /// URL, a pagination `Link`, a server-provided link or a credential still goes only to
    /// the base URL's origin, and listing a second host does not let a request reach it.
    /// Each call replaces the list; the default is empty. Code only: nothing reads it from
    /// the environment.
    pub fn development_http_hosts<I, S>(mut self, hosts: I) -> ClientBuilder
    where
        I: IntoIterator<Item = S>,
        S: Into<String>,
    {
        self.development_http_hosts = hosts.into_iter().map(Into::into).collect();
        self
    }

    /// Web origins that are this client's Basecamp beyond the ones its base URL already
    /// implies: a staging, beta or local Basecamp's web app, say
    /// `https://app.staging.example.com`. Production needs none.
    ///
    /// Basecamp writes some links (a message's `bookmark_url`) on its web origin, so the
    /// `_by_link` methods refuse such a link until its origin is listed, and
    /// [`AccountClient::resolve_url`] reports it foreign. Listing an origin never sends it
    /// anything: a link's path goes to the base URL's origin, credential and all, whatever
    /// origin it came on. The list is there to catch a mistake, a link from another
    /// environment or another site, which would otherwise act on whatever has the same path
    /// here.
    ///
    /// Each entry is a scheme and an authority with no path, matched exactly, port included:
    /// no wildcard, and no subdomain of a listed host. It is HTTPS, unless its host is
    /// localhost or in [`ClientBuilder::development_http_hosts`]. [`ClientBuilder::build`]
    /// refuses any other with `usage`, by [`web_origin_refusal`](crate::web_origin_refusal),
    /// which an app may call to filter a list it builds at run time. Each call replaces the
    /// list; the default is empty. Code only: nothing reads it from the environment.
    pub fn web_origins<I, S>(mut self, origins: I) -> ClientBuilder
    where
        I: IntoIterator<Item = S>,
        S: Into<String>,
    {
        self.web_origins = origins.into_iter().map(Into::into).collect();
        self
    }

    /// Validates the configuration (SPEC §2) and builds the client.
    pub fn build(self) -> Result<Client, Error> {
        if self.executor.is_some() {
            return self.build_on_executor();
        }
        let fresh_after = self.jar();
        if self.auth_given > 1 {
            return Err(Error::usage(
                "Provide either auth or access_token, not both",
            ));
        }
        let auth = self
            .auth
            .ok_or_else(|| Error::usage("Either auth or access_token is required"))?;
        let development_http_hosts = development_hosts(&self.development_http_hosts)?;
        let base_url = parse_base_url(&self.config.base_url, &development_http_hosts)?;
        let web_origins = web_origins(&self.web_origins, &development_http_hosts)?;
        self.config.validate()?;
        // Hop 2 never goes on the caller's own client (SPEC §14 "Hop Transports"), nor on the
        // shipped one: its timeout bounds a request as a whole, and hop 2 is bounded only
        // where nothing arrives. Built once, here, unless one is named.
        let (http, signed_download) = if let Some(http) = self.http {
            let signed = self
                .signed_download
                .or_else(|| bare_http_client(self.config.timeout));
            (http, signed)
        } else {
            let shipped = shipped_http_client(self.config.timeout)?;
            let signed = self
                .signed_download
                .or_else(|| bare_http_client(self.config.timeout));
            (shipped, signed)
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
                executor: None,
                signed_download,
                development_http_hosts,
                web_origins,
                fresh_after,
                idempotency: IdempotencySupport::default(),
            }),
        })
    }

    fn build_on_executor(self) -> Result<Client, Error> {
        let fresh_after = self.jar();
        if self.http.is_some() {
            return Err(Error::usage(
                "a client with a request executor takes no HTTP client: the HTTP client belongs to the default executor",
            ));
        }
        if self.auth_given > 1 {
            return Err(Error::usage(
                "Provide either auth or access_token, not both",
            ));
        }
        // Credentials given beside an executor are accepted and never used (SPEC §13 "No
        // auth"): the executor authenticates, and the SDK never calls the strategy or
        // refreshes the token, so a 401 is answered once.
        let development_http_hosts = development_hosts(&self.development_http_hosts)?;
        let base_url = parse_base_url(&self.config.base_url, &development_http_hosts)?;
        let web_origins = web_origins(&self.web_origins, &development_http_hosts)?;
        self.config.validate()?;
        let signed_download = self
            .signed_download
            .or_else(|| bare_http_client(self.config.timeout));
        Ok(Client {
            shared: Arc::new(Shared {
                config: self.config,
                base_url,
                http: Arc::new(NoHttpClient),
                auth: Arc::new(NoAuth),
                user_agent: self.user_agent,
                hooks: self.hooks,
                campfires: CampfireIndex::new(),
                executor: self.executor,
                signed_download,
                development_http_hosts,
                web_origins,
                fresh_after,
                idempotency: IdempotencySupport::default(),
            }),
        })
    }
}

/// The [`ClientBuilder::web_origins`] entries, each checked.
fn web_origins(
    entries: &[String],
    development_hosts: &[String],
) -> Result<Vec<crate::resolve::Origin>, Error> {
    entries
        .iter()
        .map(|entry| {
            crate::resolve::listed_origin(entry, development_hosts, "web_origins entry refused")
        })
        .collect()
}

/// The credentials of a client whose executor authenticates: none.
struct NoAuth;

#[async_trait::async_trait]
impl AuthStrategy for NoAuth {
    async fn authenticate(&self, _request: &mut Request<Bytes>) -> Result<(), Error> {
        Ok(())
    }
}

/// The HTTP client of a client built on an executor: every API request goes through the
/// executor and a download's second hop through [`Shared::signed_download`], so nothing
/// is ever sent on it.
struct NoHttpClient;

#[async_trait::async_trait]
impl HttpClient for NoHttpClient {
    async fn send(&self, _request: Request<Bytes>) -> Result<HttpResponse<Body>, Error> {
        Err(Error::usage(
            "a client built on a request executor sends through the executor",
        ))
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

    /// Whether upload progress reports as bytes go out (SPEC §13): the executor's
    /// declaration on a client built with one, `true` for the default stack. When it is
    /// `false`, a body's progress callback may never fire; show an indeterminate state.
    pub fn supports_upload_progress(&self) -> bool {
        self.shared.supports_upload_progress()
    }

    /// This client's own stack as a [`DefaultExecutor`] — its credentials, retries and
    /// HTTP client — to wrap and hand to another client's [`ClientBuilder::executor`].
    /// It fires none of this client's hooks. `None` for a client built on an executor,
    /// which has no stack of its own.
    pub fn default_executor(&self) -> Option<DefaultExecutor> {
        if self.shared.executor.is_some() {
            return None;
        }
        let shared = &self.shared;
        Some(DefaultExecutor {
            shared: Arc::new(Shared {
                config: shared.config.clone(),
                base_url: shared.base_url.clone(),
                http: shared.http.clone(),
                auth: shared.auth.clone(),
                user_agent: shared.user_agent.clone(),
                hooks: Arc::new(NoopHooks),
                campfires: CampfireIndex::new(),
                executor: None,
                signed_download: shared.signed_download.clone(),
                development_http_hosts: shared.development_http_hosts.clone(),
                web_origins: shared.web_origins.clone(),
                // The jar sits above the executor: the client that wraps this one attaches
                // and captures, and its default executor sends what it is handed.
                fresh_after: FreshAfterJar::new(),
                idempotency: IdempotencySupport::default(),
            }),
        })
    }

    /// The client's read-your-writes jar (SPEC §13 "Read-Your-Writes Tokens"): the
    /// tokens its writes earned, shared by every [`AccountClient`] derived from it. Read
    /// them with [`FreshAfterJar::tokens`] to hand to traffic the SDK does not send, and
    /// [`FreshAfterJar::absorb`] one that traffic received.
    pub fn fresh_after(&self) -> &FreshAfterJar {
        &self.shared.fresh_after
    }

    /// The client scoped to one account. Every account-scoped path is prefixed with the id.
    pub fn for_account(&self, account_id: impl Into<String>) -> AccountClient {
        AccountClient {
            shared: self.shared.clone(),
            account_id: account_id.into(),
            options: None,
            probe: false,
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
            probe: false,
        }
    }

    /// Whether upload progress reports as bytes go out; see
    /// [`Client::supports_upload_progress`].
    pub fn supports_upload_progress(&self) -> bool {
        self.shared.supports_upload_progress()
    }

    /// The read-your-writes jar of the [`Client`] this was derived from; see
    /// [`Client::fresh_after`].
    pub fn fresh_after(&self) -> &FreshAfterJar {
        &self.shared.fresh_after
    }

    /// The request options this client's calls carry, when it carries any.
    pub fn request_options(&self) -> Option<&RequestOptions> {
        self.options.as_deref()
    }

    /// How many pages an auto-paginating read follows.
    pub fn max_pages(&self) -> usize {
        self.shared.config.max_pages
    }

    /// This client for the read an `edit` composite makes before its write (SPEC §18
    /// rule 7): the same options, with `Cache-Control: no-cache` in place of the caller's.
    pub(crate) fn revalidating(&self) -> AccountClient {
        self.with_request_options(crate::request_options::revalidating(
            self.options.as_deref(),
        ))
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

    /// The client a keyed create at `url` probes on (SPEC §13 "Probe on ambiguity"): the
    /// account the create addresses, the first path segment after the base URL's own path
    /// when it is a number, with no caller options. `None` when the URL names no account.
    fn prober(&self, url: &Url) -> Option<AccountClient> {
        let prefix = self.shared.base_url.path().trim_end_matches('/');
        let rest = url.path().strip_prefix(prefix)?.strip_prefix('/')?;
        let account = rest.split('/').next()?;
        (!account.is_empty() && account.bytes().all(|byte| byte.is_ascii_digit())).then(|| {
            AccountClient {
                shared: self.shared.clone(),
                account_id: account.to_string(),
                options: None,
                probe: true,
            }
        })
    }

    /// The probe itself: one `GetMyProfile`, through the generated method and this client's
    /// own stack, carrying no key and no `Fresh-After`. Only what its response says about
    /// `Idempotency-Key` counts; its body, status and any failure are discarded. Boxed,
    /// since the call it makes runs the loop that called it.
    fn send_probe(&self) -> std::pin::Pin<Box<dyn Future<Output = ()> + Send + '_>> {
        Box::pin(async move {
            let _ = self.people().me().await;
        })
    }

    /// Starts a request for one of the modelled routes. Generated service methods call
    /// this; reach for it directly only to add a query parameter they do not expose.
    pub fn operation(&self, route: &'static Route, params: &[&dyn fmt::Display]) -> Operation {
        let mut operation = Operation::for_route(route, params);
        operation.options = Carried(self.options.clone());
        operation
    }

    /// Starts a request for a route at a server-provided link (SPEC §24): the link checked
    /// first — absolute, on an accepted origin (and rewritten to the API's), in this account,
    /// ending in its kind's path suffix — so a refusal is a `usage` error before anything is
    /// sent and before any hook fires. Generated link siblings call this with their own route;
    /// it is not a way to send any method to any URL. Past validation the operation is an
    /// ordinary one: it carries this client's request options and goes out through the same
    /// [`AccountClient::send`] — the default stack or the app executor — as the id-addressed
    /// method (SPEC §13).
    pub(crate) fn link_operation<L: crate::links::Link>(
        &self,
        route: &'static Route,
        link: &L,
    ) -> Result<Operation, Error> {
        let url = crate::links::validate_link(
            link.as_str(),
            &self.shared.base_url,
            &crate::resolve::accepted_origins(&self.config().base_url, &self.shared.web_origins),
            &self.account_id,
            L::KIND.path_suffix(),
        )?;
        let mut operation =
            Operation::at(route, Operation::info_for(route), url, self.options.clone());
        operation.method = route.method.clone();
        Ok(operation)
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
        mut operation: Operation,
    ) -> Result<Page<T>, Error> {
        operation.drop_unpinned_page();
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
    /// page it follows, the target checked against the API origin (SPEC §8).
    pub(crate) fn follow_up<T>(&self, page: &Page<T>, next: &Url) -> Result<Operation, Error> {
        self.follow_up_at(page.route(), page.info(), next, page.options())
    }

    /// SPEC §8 and §13's walk rule: the target, already resolved against the page's final
    /// URL, must be on the configured base URL's origin — not the origin the page came
    /// from, which an executor may have redirected — and is refused here, before any
    /// operation starts, with the error the default stack gives.
    pub(crate) fn follow_up_at(
        &self,
        route: &'static Route,
        info: &OperationInfo,
        next: &Url,
        options: Option<&Arc<RequestOptions>>,
    ) -> Result<Operation, Error> {
        crate::pagination::require_same_origin_next(next, &self.shared.base_url)?;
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
    /// every non-2xx status onto an [`Error`]. On a client built with an executor, the
    /// operation is one `execute` instead (SPEC §13 "Request Executor").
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
        // Rust cancels a call by dropping its future, which would skip the end below: the
        // guard reports it instead, so every operation start has exactly one end.
        let mut cancelled = EndsOnDrop {
            hooks: &hooks,
            info: &operation.info,
            started,
            armed: true,
        };
        // Moved here so a dropped call drops the work — ending its request — before the
        // guard ends the operation: locals drop in reverse order.
        let work = std::pin::pin!(work);
        let outcome = work.await;
        cancelled.armed = false;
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
        self.send_planned(operation, deadline)
            .instrument(span)
            .await
    }

    #[cfg(not(feature = "tracing"))]
    async fn dispatch(
        &self,
        operation: &Operation,
        deadline: &Deadline,
    ) -> Result<Response, Error> {
        self.send_planned(operation, deadline).await
    }

    async fn send_planned(
        &self,
        operation: &Operation,
        deadline: &Deadline,
    ) -> Result<Response, Error> {
        let plan = self.plan(operation)?;
        let response = match self.send_plan(&plan, deadline).await {
            Err(error) => match &plan.keyed {
                // SPEC §13 "Refusals": a server that does not take a key on this operation
                // refused the one the SDK minted; the create is sent once more without it, a
                // new request that is never retried itself, and answers as it answers.
                // A create whose `configure` dropped or replaced the minted key is sent once.
                Some(keyed) if keyed.minted && keyed.intact() && refuses_unsupported(&error) => {
                    self.send_plan(&plan.without_key(), deadline).await
                }
                Some(keyed) => Err(keyed_error(error, keyed.carried().as_ref())),
                None => Err(error),
            },
            sent => sent,
        }?;
        // SPEC §13 "Freshness mode": under `require`, a read that maps to success must be
        // confirmed fresh; a cache-only read never is, since a store confirms nothing.
        match plan.track.as_ref().filter(|track| track.require) {
            Some(track) => {
                // Only the API origin can confirm (SPEC §13): an answer an executor
                // fetched from elsewhere, after a redirect, is unknown whatever it says.
                let freshness = if track.cache_only()
                    || !is_same_origin(&response.url, &self.shared.base_url)
                {
                    Freshness::Unknown
                } else {
                    Freshness::of(&response.headers)
                };
                if freshness == Freshness::Fresh {
                    Ok(response)
                } else {
                    Err(Error::not_confirmed(
                        freshness,
                        Some(response.status.as_u16()),
                    ))
                }
            }
            None => Ok(response),
        }
    }

    /// One plan through the app executor, or the default stack.
    async fn send_plan(&self, plan: &Plan<'_>, deadline: &Deadline) -> Result<Response, Error> {
        match &self.shared.executor {
            Some(executor) => self.shared.once(executor, plan, deadline).await,
            None => self.shared.attempts(plan, deadline).await,
        }
    }

    /// What every request of an operation shares: the URL, the SDK's descriptive headers
    /// and the caller's, validated once before anything is sent (SPEC §13 "Owned headers").
    fn plan<'a>(&self, operation: &'a Operation) -> Result<Plan<'a>, Error> {
        let url = self.url_for(operation)?;
        let caller_headers = match &operation.options.0 {
            Some(options) => options.validated_headers()?,
            None => Vec::new(),
        };
        let mut headers = HeaderMap::new();
        headers.insert(USER_AGENT, header_value(&self.shared.user_agent)?);
        headers.insert(ACCEPT, HeaderValue::from_static("application/json"));
        if let Some(body) = &operation.body {
            headers.insert(CONTENT_TYPE, header_value(body.content_type())?);
        }
        let route = operation.route;
        let method = operation.method.clone();
        let mode = if self.probe {
            FreshnessMode::Omit
        } else {
            operation
                .options
                .0
                .as_ref()
                .map(|options| options.freshness_mode())
                .unwrap_or_default()
        };
        let read = method == Method::GET || method == Method::HEAD;
        // In this SDK a cache-only read is a caller's `Cache-Control: only-if-cached`: its
        // answer comes from a store, so it neither carries tokens nor captures one.
        let cache_only = caller_headers
            .iter()
            .filter(|(name, _)| *name == CACHE_CONTROL)
            .any(|(_, value)| {
                value.to_str().is_ok_and(|value| {
                    value
                        .split(',')
                        .any(|directive| directive.trim().eq_ignore_ascii_case("only-if-cached"))
                })
            });
        // SPEC §13 "Read-Your-Writes Tokens": the live tokens, set after the SDK's own
        // headers and before the caller's, so a caller's `Fresh-After` or `Cache-Control`
        // replaces them.
        let jar = &self.shared.fresh_after;
        if read && mode != FreshnessMode::Omit && !cache_only {
            jar.attach_to(&mut headers);
        }
        // SPEC §13 "Idempotency Keys": a caller's key is sent exactly as given, unless no
        // header can carry it as a key, on any request. A create without one gets a key
        // minted here, once per call, so every attempt and the replay after a refreshed 401
        // carry the same value.
        let caller_key = caller_headers
            .iter()
            .find(|(name, _)| name == IDEMPOTENCY_KEY)
            .map(|(_, value)| value.clone());
        if caller_key
            .as_ref()
            .is_some_and(|key| !is_idempotency_key(key.as_bytes()))
        {
            return Err(Error::usage(
                "an Idempotency-Key must be 1 to 257 printable ASCII characters (0x20-0x7E)",
            ));
        }
        let create = method == Method::POST && !route.metadata.idempotent;
        let keyed = create.then(|| {
            if let Some(key) = caller_key {
                Keyed::new(key, false)
            } else {
                let key = mint_idempotency_key();
                headers.insert(IDEMPOTENCY_KEY, key.clone());
                Keyed::new(key, true)
            }
        });
        // SPEC §13 "Probe on ambiguity": never under an app executor, whose retries are its
        // own, and never from the probe itself.
        let prober = if keyed.is_some() && self.shared.executor.is_none() && !self.probe {
            self.prober(&url)
        } else {
            None
        };
        Ok(Plan {
            info: operation.info.clone(),
            route: Some(route),
            retry: route.metadata.retry,
            method,
            url,
            headers,
            caller_headers,
            body: operation.body.as_ref(),
            // SPEC §7 Gate 2's static half; a keyed create's other half, the origin's
            // support, is read at each retry decision (`Shared::eligible`).
            idempotent: route.retry_eligible() && !self.probe,
            options: operation.options.0.as_ref(),
            json: route.response == Representation::Json,
            raw: false,
            keyed,
            prober,
            probe: self.probe,
            track: Some(Track::new(
                cache_only,
                read && mode == FreshnessMode::Require,
            )),
        })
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
}

/// Ends an operation whose future was dropped before it finished: the end hook sees a
/// `usage` error saying so (cancellation is the caller's act, as `DeviceFlowReason::Cancelled`
/// is), so the operation hooks pair up however the call ends.
struct EndsOnDrop<'a> {
    hooks: &'a Arc<dyn Hooks>,
    info: &'a OperationInfo,
    started: Instant,
    armed: bool,
}

impl Drop for EndsOnDrop<'_> {
    fn drop(&mut self) {
        if self.armed {
            let error =
                Error::usage("operation cancelled: its future was dropped before it finished");
            let result = OperationResult {
                error: Some(&error),
                duration: self.started.elapsed(),
            };
            crate::hooks::guarded(|| self.hooks.on_operation_end(self.info, &result));
        }
    }
}

/// One request as the loop sends it, from an operation or from an [`ExecutorRequest`].
pub(crate) struct Plan<'a> {
    info: OperationInfo,
    /// The route it came from; `None` takes SPEC §7's default.
    route: Option<&'static Route>,
    /// The retry policy the default stack applies: the route's own, or an executor
    /// request's `retry_policy` when the default executor serves one.
    retry: RetryConfig,
    method: Method,
    url: Url,
    /// The SDK's own headers, in the order they go on the request.
    headers: HeaderMap,
    /// The caller's validated headers, set after credentials (SPEC §13's order).
    caller_headers: Vec<(HeaderName, HeaderValue)>,
    body: Option<&'a RequestBody>,
    idempotent: bool,
    options: Option<&'a Arc<RequestOptions>>,
    /// A 2xx JSON answer must carry a body.
    json: bool,
    /// Answer the final response whatever its status, unmapped: the default executor's
    /// mode, whose caller maps it.
    raw: bool,
    /// A create's key (SPEC §13 "Idempotency Keys"): `None` on every other request.
    keyed: Option<Keyed>,
    /// The client a keyed create probes on when its response is lost while its origin's
    /// support is unknown; `None` under an app executor, on the probe, and for a URL that
    /// names no account.
    prober: Option<AccountClient>,
    /// The probe itself: one request, no retry and no replay, and nothing of its answer
    /// recorded but support.
    probe: bool,
    /// What the client records from each response: `None` under the default executor
    /// serving an app executor's request, whose client records for itself.
    track: Option<Track>,
}

/// One call's part in the client's read-your-writes and idempotency state (SPEC §13).
pub(crate) struct Track {
    /// A caller's `Cache-Control: only-if-cached`: the request carries no tokens.
    requested_cache_only: bool,
    /// Whether the last attempt was cache-only as it went out: the caller asked, or a
    /// `configure` hook wrote `only-if-cached` on it. Its answer is a store's, so it
    /// captures no token, leaves support as it was and never confirms `require`.
    cache_only: AtomicBool,
    /// A GET or HEAD under [`FreshnessMode::Require`].
    require: bool,
}

impl Track {
    fn new(cache_only: bool, require: bool) -> Track {
        Track {
            requested_cache_only: cache_only,
            cache_only: AtomicBool::new(cache_only),
            require,
        }
    }

    /// Notes, once per attempt and from the request as `configure` left it, whether the
    /// attempt is cache-only: the one value every reader of its answer goes by.
    fn configured(&self, headers: &HeaderMap) {
        let cache_only = self.requested_cache_only || crate::error::only_if_cached(headers);
        self.cache_only.store(cache_only, Ordering::SeqCst);
    }

    fn cache_only(&self) -> bool {
        self.cache_only.load(Ordering::SeqCst)
    }
}

/// A create's `Idempotency-Key` (SPEC §13): every attempt of the call carries it.
pub(crate) struct Keyed {
    /// The value planned: the caller's, or the one the SDK minted.
    key: HeaderValue,
    /// The SDK minted it. A 400 `idempotency_unsupported` refusing it is answered by one
    /// resend without it; a caller's key fails as any 400.
    minted: bool,
    /// What the first attempt actually carried: a `configure` hook runs after the SDK sets
    /// the key, and may change or remove it. Every resend must carry the same, or it is not
    /// sent (`admit`).
    sent: Mutex<SentKey>,
}

/// The `Idempotency-Key` a keyed create's first attempt carried.
#[derive(PartialEq)]
enum SentKey {
    /// No attempt has gone out: the planned key is the one it will carry.
    Planned,
    /// One key, exactly once.
    Key(HeaderValue),
    /// None, or more than one.
    NoKey,
}

impl Keyed {
    fn new(key: HeaderValue, minted: bool) -> Keyed {
        Keyed {
            key,
            minted,
            sent: Mutex::new(SentKey::Planned),
        }
    }

    /// Whether an attempt, as `configure` left it, may go out: the first always, noting
    /// the key it carries; a resend (a retry, the replay after a refreshed 401) only when it
    /// carries what the first did (SPEC §13 "Idempotency Keys"). A hook that changes or
    /// removes the key only on a resend would send the server a second create it cannot
    /// match to the first.
    fn admit(&self, headers: &HeaderMap) -> bool {
        let mut values = headers.get_all(IDEMPOTENCY_KEY).iter();
        let carried = match (values.next(), values.next()) {
            (Some(value), None) => SentKey::Key(value.clone()),
            _ => SentKey::NoKey,
        };
        let mut sent = self.sent.lock().unwrap_or_else(PoisonError::into_inner);
        if *sent == SentKey::Planned {
            *sent = carried;
            true
        } else {
            *sent == carried
        }
    }

    /// The key the first attempt carried; the planned one before any went out.
    fn carried(&self) -> Option<HeaderValue> {
        match &*self.sent.lock().unwrap_or_else(PoisonError::into_inner) {
            SentKey::Planned => Some(self.key.clone()),
            SentKey::Key(key) => Some(key.clone()),
            SentKey::NoKey => None,
        }
    }

    /// Whether the first attempt carried the planned key, and only it: a create resent as
    /// keyed is safe only when the server saw the key the next attempt will carry.
    fn intact(&self) -> bool {
        self.carried().as_ref() == Some(&self.key)
    }
}

impl Plan<'_> {
    /// The plan of the one request a refused minted key is resent as (SPEC §13
    /// "Refusals"): the same create, without its key, and never retried.
    fn without_key(&self) -> Plan<'_> {
        let mut headers = self.headers.clone();
        headers.remove(IDEMPOTENCY_KEY);
        Plan {
            info: self.info.clone(),
            route: self.route,
            retry: self.retry,
            method: self.method.clone(),
            url: self.url.clone(),
            headers,
            caller_headers: self.caller_headers.clone(),
            body: self.body,
            idempotent: false,
            options: self.options,
            json: self.json,
            raw: self.raw,
            keyed: None,
            prober: None,
            probe: false,
            track: self
                .track
                .as_ref()
                .map(|track| Track::new(track.requested_cache_only, track.require)),
        }
    }
}

/// Whether a keyed create's error is the 400 a server answers a key with on an operation
/// that does not take one (SPEC §13 "Refusals").
fn refuses_unsupported(error: &Error) -> bool {
    error.http_status() == Some(400)
        && error.body().and_then(error_body_code).as_deref() == Some(REFUSAL_UNSUPPORTED)
}

/// The error a keyed create failed with, as the caller sees it (SPEC §13): a refusal that
/// leaves the outcome unknown is `outcome_unknown`; every other error keeps its code and
/// gains the key it sent. A transport failure is not retryable: resent blind, to a server
/// that does not honour keys, a create whose answer was lost happens twice.
///
/// The key is the one the request actually carried, after any `configure` hook: `None` when
/// the hook removed it, and then the error names no key.
fn keyed_error(error: Error, key: Option<&HeaderValue>) -> Error {
    let Some(key) = key.and_then(|key| key.to_str().ok()) else {
        return match error.code() {
            ErrorCode::Network => error.retryable(false),
            _ => error,
        };
    };
    let code = error.body().and_then(error_body_code);
    match error.http_status() {
        Some(status) if refuses_outcome_unknown(status, code.as_deref()) => {
            Error::outcome_unknown(&error, key)
        }
        _ if error.code() == ErrorCode::Network => error.retryable(false).with_idempotency_key(key),
        _ => error.with_idempotency_key(key),
    }
}

/// The default executor's `execute`: the stack's loop over a request described from
/// outside, answering the final response whatever its status.
pub(crate) async fn execute_default(
    shared: &Shared,
    request: ExecutorRequest,
) -> Result<ExecutorResponse, Error> {
    // The stack authenticates what it sends: a URL an executor moved off the API origin is
    // refused before any credential is read (SPEC §9). A localhost target is exempt, as it
    // is in Go's and Ruby's credential-origin check, so a loopback test server is reachable.
    // A listed development host gets no such waiver: it is exempt from HTTPS only, so a
    // request to one reaches here only when it is the base URL's own origin.
    if !crate::security::is_localhost(&request.url)
        && !is_same_origin(&request.url, &shared.base_url)
    {
        return Err(Error::usage(format!(
            "refusing to attach credentials to a different origin than base URL: {}",
            crate::security::redact_url(&request.url)
        )));
    }
    let retry = request.retry_policy();
    let options = (!request.request_options.is_empty()).then(|| Arc::new(request.request_options));
    // The client that built the request minted its key and decided its eligibility from its
    // own origin's support (SPEC §13); this stack only needs to know a keyed create, to
    // retry its 409 `idempotency_in_progress` while eligible. It neither probes nor resends
    // without the key: the client above it does what follows from the answer.
    let keyed = request
        .headers
        .get(IDEMPOTENCY_KEY)
        .filter(|_| {
            request.method == Method::POST
                && request
                    .route
                    .is_some_and(|route| !route.metadata.idempotent)
        })
        .map(|key| Keyed::new(key.clone(), false));
    let plan = Plan {
        info: request.operation,
        route: request.route,
        retry,
        method: request.method,
        url: request.url,
        headers: request.headers,
        caller_headers: Vec::new(),
        body: request.body.as_ref(),
        idempotent: request.idempotent,
        options: options.as_ref(),
        json: false,
        raw: true,
        keyed,
        prober: None,
        probe: false,
        track: None,
    };
    let deadline = Deadline::starting_now(None);
    let response = shared.attempts(&plan, &deadline).await?;
    Ok(ExecutorResponse::new(
        response.status,
        response.headers,
        response.body,
    ))
}

impl Shared {
    /// SPEC §13: what every response a call receives leaves on the client, read before it
    /// is decoded or mapped, whatever its method and status — the `Fresh-After` token it
    /// earned, and what it says about the origin's support for `Idempotency-Key`. The probe's answer leaves
    /// only the last. `revalidated` marks an executor's stored 200 for a 304, which replays
    /// old headers and so can advertise support but never withdraw it.
    ///
    /// Only from the API origin (SPEC §13 "Capture"), judged by the URL the response
    /// answered: `answered` when an executor reports one (it may have followed a redirect
    /// elsewhere), else the request's own, which `url_for` holds to the origin. A cache-only
    /// read's answer comes from a store, and leaves nothing.
    fn record_answer(
        &self,
        plan: &Plan<'_>,
        answered: Option<&Url>,
        status: StatusCode,
        headers: &HeaderMap,
        revalidated: bool,
    ) {
        let url = answered.unwrap_or(&plan.url);
        if !is_same_origin(url, &self.base_url) {
            return;
        }
        if plan.track.as_ref().is_some_and(|track| !track.cache_only()) {
            if !plan.probe {
                self.fresh_after.record(headers);
            }
            self.idempotency.observe(status, headers, revalidated);
        }
    }

    /// SPEC §7 Gate 2, read at each retry decision: the request is retry-eligible by its
    /// method or model, or it is a keyed create its client sent while the origin honours
    /// keys, carrying its key as planned (a `configure` hook may have changed or removed it,
    /// and a create resent under another key, or none, can happen twice). A request served
    /// for an app executor carries the eligibility its client decided.
    fn eligible(&self, plan: &Plan<'_>) -> bool {
        plan.idempotent
            || (plan.keyed.as_ref().is_some_and(Keyed::intact)
                && plan.track.is_some()
                && self.idempotency.honoured())
    }

    fn supports_upload_progress(&self) -> bool {
        self.executor
            .as_ref()
            .is_none_or(RequestExecutor::supports_upload_progress)
    }

    /// SPEC §13's app-executor path: one `execute`, hooks around it, the answer mapped.
    async fn once(
        &self,
        executor: &Arc<dyn RequestExecutor>,
        plan: &Plan<'_>,
        deadline: &Deadline,
    ) -> Result<Response, Error> {
        if plan.options.is_some_and(|options| options.has_configure()) {
            return Err(Error::usage(
                "request options configure hook is not available on a client with a request executor: the executor builds its own request",
            ));
        }
        let mut headers = plan.headers.clone();
        for (name, value) in &plan.caller_headers {
            headers.insert(name.clone(), value.clone());
        }
        let only_if_cached = crate::error::only_if_cached(&headers);
        let eligible = self.eligible(plan);
        let request = ExecutorRequest {
            operation: plan.info.clone(),
            method: plan.method.clone(),
            url: plan.url.clone(),
            headers,
            body: plan.body.cloned(),
            // A keyed create is idempotent when built while its origin honours keys (SPEC
            // §13), and an executor that resends it must resend the same key.
            idempotent: eligible,
            retry_policy: {
                // The policy this client would follow itself: the route's, capped by the
                // client's `max_retries` as `attempts` caps it (SPEC §7, §13).
                let policy = crate::executor::retry_policy_for(plan.route, eligible);
                crate::route::RetryConfig {
                    max_attempts: effective_attempts(self.config.max_retries, policy.max_attempts),
                    ..policy
                }
            },
            request_options: plan
                .options
                .map(|options| (**options).clone())
                .unwrap_or_default(),
            route: plan.route,
        };
        let hooks = &self.hooks;
        let info = RequestInfo {
            method: plan.method.clone(),
            url: plan.url.clone(),
            attempt: 1,
        };
        let mut pending = crate::hooks::RequestEnd::start(hooks.as_ref(), &info);
        let sent_at = Instant::now();
        let sent = deadline
            .bound(async {
                executor
                    .execute(request)
                    .await
                    .map_err(crate::executor::map_executor_error)
            })
            .await;
        let duration = sent_at.elapsed();
        match sent {
            Err(error) => {
                pending.end(&RequestResult {
                    status: None,
                    duration,
                    error: Some(&error),
                    retry_after: None,
                    from_cache: false,
                });
                Err(error)
            }
            Ok(response) => {
                let status = response.status;
                // SPEC §13 "Revalidated responses": read only on a GET answered 2xx.
                let from_cache =
                    response.not_modified && plan.method == Method::GET && status.is_success();
                self.record_answer(
                    plan,
                    response.url.as_ref(),
                    status,
                    &response.headers,
                    from_cache,
                );
                let retry_after =
                    parse_retry_after_header(&response.headers, jiff::Timestamp::now());
                #[cfg(feature = "tracing")]
                {
                    let span = tracing::Span::current();
                    span.record("http.status", status.as_u16());
                    if let Some(id) = response
                        .headers
                        .get("x-request-id")
                        .and_then(|v| v.to_str().ok())
                    {
                        span.record("request_id", id);
                    }
                }
                let finished = crate::executor::final_status(status)
                    .and_then(|()| self.finish_answer(plan, response, only_if_cached));
                pending.end(&RequestResult {
                    status: Some(status),
                    duration,
                    error: finished.as_ref().err(),
                    retry_after,
                    from_cache,
                });
                finished
            }
        }
    }

    /// An executor's answer mapped as the default stack maps its own (SPEC §6, §11).
    fn finish_answer(
        &self,
        plan: &Plan<'_>,
        response: ExecutorResponse,
        only_if_cached: bool,
    ) -> Result<Response, Error> {
        let ExecutorResponse {
            status,
            headers,
            body,
            url,
            not_modified: _,
        } = response;
        if !status.is_success() {
            return Err(Error::from_response_to(
                status,
                &headers,
                &body,
                only_if_cached,
            ));
        }
        let limit = self.config.max_response_body_bytes;
        if body.len() > limit {
            return Err(Error::response_too_large(limit));
        }
        if plan.json && body.is_empty() && status != StatusCode::NO_CONTENT {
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
            url: url.unwrap_or_else(|| plan.url.clone()),
        })
    }

    /// SPEC §7's loop, written out in the order the specification states it.
    #[allow(clippy::too_many_lines)]
    async fn attempts(&self, plan: &Plan<'_>, deadline: &Deadline) -> Result<Response, Error> {
        let retry = &plan.retry;
        // The transient-retry ceiling (SPEC §7), and the budget the replay after a
        // refreshed 401 draws on (SPEC §4): the same ceiling on a retry-eligible request,
        // the caller's cap alone on one the gates make single-attempt, which otherwise could
        // never replay. Eligibility is read at each decision: a keyed create becomes
        // retry-eligible the moment its origin is known to honour keys, the attempts it
        // already made counting (SPEC §13).
        let attempts = |eligible: bool| {
            if eligible {
                effective_attempts(self.config.max_retries, retry.max_attempts)
            } else {
                1
            }
        };
        let budget = |eligible: bool| {
            if plan.probe {
                1
            } else if eligible {
                attempts(true)
            } else {
                effective_attempts(self.config.max_retries, u32::MAX)
            }
        };
        let url = &plan.url;
        let hooks = &self.hooks;
        let mut probed = false;
        let mut refreshed = false;
        let mut attempt: u32 = 1;
        let mut retry_index: u32 = 0;
        // A keyed create's last failure, kept while it is retried: a resend whose
        // `configure` changed the key is never sent, and the call ends with this instead.
        let mut previous: Option<Failure> = None;

        loop {
            // Read before authenticating: a stamp older than the credentials shares the
            // verdict of the refresh that produced them, where a newer one would refresh
            // again.
            let generation = self.auth.generation();
            let mut request = deadline.bound(self.prepare(plan)).await?;
            // SPEC §13's order: the SDK's request, credentials included, then the caller's
            // headers, then `configure`, then the transport with the options.
            if let Some(options) = plan.options {
                options.apply(&plan.caller_headers, &mut request)?;
            }
            // SPEC §13 "Idempotency Keys": checked here, after `configure` and before the
            // transport, so a resend whose key the hook changed or removed never goes out.
            // Only a resend is refused, and every resend follows a kept failure.
            if plan
                .keyed
                .as_ref()
                .is_some_and(|keyed| !keyed.admit(request.headers()))
            {
                return match previous.take() {
                    Some(Failure::Error(error)) => Err(error),
                    Some(Failure::Answer(response, only_if_cached)) => {
                        self.finish(plan, url.clone(), response, deadline, only_if_cached)
                            .await
                    }
                    None => Err(Error::usage(
                        "a configure hook changed the Idempotency-Key of a create's resend",
                    )),
                };
            }
            // SPEC §6 step 10: a 504 answering `only-if-cached` is a miss, never retried.
            let only_if_cached = crate::error::only_if_cached(request.headers());
            if let Some(track) = &plan.track {
                track.configured(request.headers());
            }
            let info = RequestInfo {
                method: plan.method.clone(),
                url: url.clone(),
                attempt,
            };
            let mut pending = crate::hooks::RequestEnd::start(hooks.as_ref(), &info);
            let sent_at = Instant::now();
            let sent = match deadline.bound(self.transmit(plan, request)).await {
                Ok(sent) => sent,
                // The deadline is the transport-level failure it always was.
                Err(error) if error.is_deadline_exceeded() => Err(error),
                // A body that could not be sent fails the call, and ends the request it
                // started: every on_request_start has its on_request_end.
                Err(error) => {
                    let duration = sent_at.elapsed();
                    pending.end(&RequestResult {
                        status: None,
                        duration,
                        error: Some(&error),
                        retry_after: None,
                        from_cache: false,
                    });
                    return Err(error);
                }
            };
            let duration = sent_at.elapsed();

            match sent {
                Err(error) => {
                    pending.end(&RequestResult {
                        status: None,
                        duration,
                        error: Some(&error),
                        retry_after: None,
                        from_cache: false,
                    });
                    // SPEC §13: a request that may have reached the server, with no answer,
                    // probes only while the call could still resend it. A request that never
                    // left, a spent deadline and a timed-out attempt (terminal here, below)
                    // surface at once.
                    if !error.is_never_sent()
                        && !error.is_deadline_exceeded()
                        && !error.is_timeout()
                    {
                        self.probe_once(plan, attempt, &mut probed, deadline).await;
                    }
                    let eligible = self.eligible(plan);
                    // A timed-out attempt spent its whole per-attempt budget; another
                    // would spend another on the same slowness (SPEC §14).
                    if eligible
                        && attempt < attempts(eligible)
                        && !error.is_timeout()
                        && !error.is_deadline_exceeded()
                    {
                        let delay = backoff_with_jitter(retry, retry_index, self.config.max_jitter);
                        crate::hooks::guarded(|| hooks.on_retry(&info, attempt + 1, &error, delay));
                        deadline.wait(delay).await?;
                        retry_index += 1;
                        attempt += 1;
                        if plan.keyed.is_some() {
                            previous = Some(Failure::Error(error));
                        }
                    } else {
                        return Err(error);
                    }
                }
                Ok(response) => {
                    let mut response = response;
                    let status = response.status();
                    // Before anything can consume the response: a 401 before its replay, a
                    // 503 before its retry and an error's mapping all capture alike.
                    self.record_answer(plan, None, status, response.headers(), false);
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
                        && attempt < budget(self.eligible(plan))
                        && self.auth.refreshable()
                    {
                        let cause = Error::from_response(status, response.headers(), &[]);
                        pending.end(&RequestResult {
                            status: Some(status),
                            duration,
                            error: Some(&cause),
                            retry_after,
                            from_cache: false,
                        });
                        refreshed = true;
                        let renewed = match deadline.bound(self.auth.refresh(generation)).await {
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
                            if plan.keyed.is_some() {
                                let (kept, _) = buffer(response, deadline).await?;
                                previous = Some(Failure::Answer(kept, only_if_cached));
                            }
                            continue;
                        }
                        if plan.raw {
                            return self
                                .finish(plan, url.clone(), response, deadline, only_if_cached)
                                .await;
                        }
                        return Err(self
                            .finish_failure(response, deadline, only_if_cached)
                            .await);
                    }
                    // SPEC §13: a status is never ambiguous, so it sends no probe: a 5xx is an
                    // answer, and an honoured origin resends only the retry block's statuses.
                    let eligible = self.eligible(plan);
                    // SPEC §13: a keyed create's 409 `idempotency_in_progress` is the first
                    // attempt still running, retried like a 503. The code is in the body, so
                    // a keyed create's 409 is read here; any other 409 is final.
                    let mut in_progress = false;
                    if eligible
                        && plan.keyed.is_some()
                        && status == StatusCode::CONFLICT
                        && attempt < attempts(eligible)
                    {
                        let (buffered, body) = buffer(response, deadline).await?;
                        response = buffered;
                        in_progress =
                            error_body_code(&body).as_deref() == Some(REFUSAL_IN_PROGRESS);
                    }
                    if eligible
                        && attempt < attempts(eligible)
                        && (retry.retry_on.contains(&status.as_u16()) || in_progress)
                        && !(only_if_cached && status == StatusCode::GATEWAY_TIMEOUT)
                    {
                        let cause = Error::from_response(status, response.headers(), &[]);
                        pending.end(&RequestResult {
                            status: Some(status),
                            duration,
                            error: Some(&cause),
                            retry_after,
                            from_cache: false,
                        });
                        let delay = match retry_after {
                            Some(seconds) => Duration::from_secs(u64::from(seconds)),
                            None => backoff_with_jitter(retry, retry_index, self.config.max_jitter),
                        };
                        if plan.keyed.is_some() {
                            let (kept, _) = buffer(response, deadline).await?;
                            previous = Some(Failure::Answer(kept, only_if_cached));
                        }
                        crate::hooks::guarded(|| hooks.on_retry(&info, attempt + 1, &cause, delay));
                        deadline.wait(delay).await?;
                        retry_index += 1;
                        attempt += 1;
                        continue;
                    }
                    let finished = self
                        .finish(plan, url.clone(), response, deadline, only_if_cached)
                        .await;
                    pending.end(&RequestResult {
                        status: Some(status),
                        duration,
                        error: finished.as_ref().err(),
                        retry_after,
                        from_cache: false,
                    });
                    // A connection that broke while the body was streaming is the same
                    // transport failure as one that broke before the status arrived, and
                    // is retried the same way; a decode or size refusal is not.
                    let eligible = self.eligible(plan);
                    match finished {
                        Err(error)
                            if eligible
                                && attempt < attempts(eligible)
                                && error.code() == ErrorCode::Network
                                && !error.is_timeout()
                                && !error.is_deadline_exceeded() =>
                        {
                            let delay =
                                backoff_with_jitter(retry, retry_index, self.config.max_jitter);
                            crate::hooks::guarded(|| {
                                hooks.on_retry(&info, attempt + 1, &error, delay);
                            });
                            deadline.wait(delay).await?;
                            retry_index += 1;
                            attempt += 1;
                            if plan.keyed.is_some() {
                                previous = Some(Failure::Error(error));
                            }
                        }
                        finished => return finished,
                    }
                }
            }
        }
    }

    /// SPEC §13 "Probe on ambiguity": a keyed create whose response was lost while its
    /// origin's support is unknown sends one `GetMyProfile`, at most once per call, bounded
    /// by the call's deadline. What it learns is read by the next retry decision, so it is
    /// sent only while the call could still resend: the client's cap leaves an attempt
    /// after `attempt`. Every [`RequestBody`] can be sent again (a file or stream is opened
    /// once per attempt), so the body never stops it.
    async fn probe_once(
        &self,
        plan: &Plan<'_>,
        attempt: u32,
        probed: &mut bool,
        deadline: &Deadline,
    ) {
        if let Some(prober) = plan.prober.as_ref()
            && plan.keyed.as_ref().is_some_and(Keyed::intact)
            && !*probed
            && attempt < effective_attempts(self.config.max_retries, plan.retry.max_attempts)
            && self.idempotency.unknown()
        {
            *probed = true;
            let _ = deadline
                .bound(async {
                    prober.send_probe().await;
                    Ok(())
                })
                .await;
        }
    }

    async fn prepare(&self, plan: &Plan<'_>) -> Result<Request<Bytes>, Error> {
        let mut request = Request::builder()
            .method(plan.method.clone())
            .uri(plan.url.as_str())
            .body(Bytes::new())
            .map_err(|error| Error::usage(format!("request could not be built: {error}")))?;
        *request.headers_mut() = plan.headers.clone();
        if let Some(body) = plan.body {
            match body.as_bytes() {
                Some(bytes) => *request.body_mut() = bytes.clone(),
                None => {
                    if let Some(length) = body.length() {
                        request
                            .headers_mut()
                            .insert(CONTENT_LENGTH, HeaderValue::from(length));
                    }
                }
            }
        }
        self.auth.authenticate(&mut request).await?;
        Ok(request)
    }

    /// Hands one prepared request to the HTTP client: a body in memory as it always went,
    /// a file or stream body opened afresh for this attempt and sent as it is read.
    ///
    /// The outer result is what this attempt can do nothing about — a body that could not
    /// be opened, a `configure` that wrote a body over a stream — and is never retried;
    /// the inner one is the transport's answer.
    async fn transmit(
        &self,
        plan: &Plan<'_>,
        request: Request<Bytes>,
    ) -> Result<Result<HttpResponse<Body>, Error>, Error> {
        let streamed = plan.body.filter(|body| body.as_bytes().is_none());
        let Some(body) = streamed else {
            // Empty options take the transport entry point the call always took.
            let sent = match plan.options {
                Some(options) => self.http.send_with_options(request, options).await,
                None => self.http.send(request).await,
            };
            if let (Ok(_), Some(body)) = (&sent, plan.body)
                && let Some(length) = body.length()
            {
                body.report_progress(length);
            }
            return Ok(sent);
        };
        let (parts, written) = request.into_parts();
        if !written.is_empty() {
            return Err(Error::usage(
                "request options configure hook set a body on a request whose body is a stream",
            ));
        }
        let length = body.length();
        let stream = body
            .open_with_progress()
            .await
            .map_err(|error| Error::usage(format!("request body could not be opened: {error}")))?
            .map(|chunk| chunk.map_err(Error::network));
        let request = Request::from_parts(parts, Body::from_stream(stream, length));
        let empty = RequestOptions::new();
        let options = plan.options.map_or(&empty, |options| &**options);
        Ok(self.http.send_stream(request, options).await)
    }

    async fn finish(
        &self,
        plan: &Plan<'_>,
        url: Url,
        response: HttpResponse<Body>,
        deadline: &Deadline,
        only_if_cached: bool,
    ) -> Result<Response, Error> {
        let status = response.status();
        if !status.is_success() && !plan.raw {
            return Err(self
                .finish_failure(response, deadline, only_if_cached)
                .await);
        }
        let headers = response.headers().clone();
        let limit = self.config.max_response_body_bytes;
        let body = deadline
            .bound(
                response
                    .into_body()
                    .collect(limit, || Error::response_too_large(limit)),
            )
            .await?;
        if !plan.raw && plan.json && body.is_empty() && status != StatusCode::NO_CONTENT {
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
        response: HttpResponse<Body>,
        deadline: &Deadline,
        only_if_cached: bool,
    ) -> Error {
        let status = response.status();
        let headers = response.headers().clone();
        let read = response
            .into_body()
            .collect(crate::error::MAX_ERROR_BODY_BYTES, || {
                Error::response_too_large(crate::error::MAX_ERROR_BODY_BYTES)
            });
        match deadline.bound(read).await {
            Ok(body) => Error::from_response_to(status, &headers, &body, only_if_cached),
            Err(error) if error.is_deadline_exceeded() => error,
            Err(_) => Error::from_response_to(status, &headers, &[], only_if_cached),
        }
    }
}

/// A keyed create's attempt that failed and was retried, kept to end the call with should
/// the resend not go out: the error, or the answer to map as it would have been unretried,
/// with whether that attempt was `only-if-cached`.
enum Failure {
    Error(Error),
    Answer(HttpResponse<Body>, bool),
}

/// A response read whole (its body capped as an error body is), and rebuilt from the bytes
/// for whatever reads it next. A body that stalls past the deadline is the deadline error;
/// one that fails to read is an empty body, as `finish_failure` reads it.
async fn buffer(
    response: HttpResponse<Body>,
    deadline: &Deadline,
) -> Result<(HttpResponse<Body>, Bytes), Error> {
    let (parts, body) = response.into_parts();
    let read = body.collect(crate::error::MAX_ERROR_BODY_BYTES, || {
        Error::response_too_large(crate::error::MAX_ERROR_BODY_BYTES)
    });
    let bytes = match deadline.bound(read).await {
        Ok(bytes) => bytes,
        Err(error) if error.is_deadline_exceeded() => return Err(error),
        Err(_) => Bytes::new(),
    };
    Ok((
        HttpResponse::from_parts(parts, Body::from(bytes.clone())),
        bytes,
    ))
}

#[cfg(feature = "reqwest")]
fn shipped_http_client(timeout: Duration) -> Result<Arc<dyn HttpClient>, Error> {
    Ok(Arc::new(crate::http::ReqwestClient::with_timeout(timeout)?))
}

/// The client a download's second hop goes out on when none is named: it adds nothing to
/// what it sends, bounds the connection by `timeout` and never the request as a whole
/// (the SDK bounds each wait for the answer and the body itself). `None` without the
/// `reqwest` feature, or if one cannot be built, and the download then fails with `usage`
/// rather than the client build.
#[cfg(feature = "reqwest")]
fn bare_http_client(timeout: Duration) -> Option<Arc<dyn HttpClient>> {
    crate::http::ReqwestClient::for_signed_download(timeout)
        .ok()
        .map(|client| Arc::new(client) as Arc<dyn HttpClient>)
}

#[cfg(not(feature = "reqwest"))]
fn bare_http_client(_timeout: Duration) -> Option<Arc<dyn HttpClient>> {
    None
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
pub(crate) fn account_segment(account_id: &str) -> Result<String, Error> {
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

/// The builder's development hosts, each normalized, or the first malformed one's `usage`.
fn development_hosts(entries: &[String]) -> Result<Vec<String>, Error> {
    entries
        .iter()
        .map(|entry| crate::security::development_host(entry))
        .collect()
}

fn parse_base_url(base_url: &str, development_hosts: &[String]) -> Result<Url, Error> {
    let mut url = Url::parse(base_url.trim_end_matches('/'))
        .map_err(|error| Error::usage(format!("base URL {base_url}: {error}")))?;
    if url.cannot_be_a_base() || url.host_str().is_none() {
        return Err(Error::usage(format!("base URL {base_url} has no host")));
    }
    require_secure_endpoint_allowing(&url, development_hosts)
        .map_err(|_| Error::usage("base URL must use HTTPS"))?;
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
