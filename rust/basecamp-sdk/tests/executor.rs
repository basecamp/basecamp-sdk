//! SPEC §13 "Request Executor": a client given an app executor sends each call, and each
//! page of a walk, through exactly one `execute`, and the SDK's own retry, auth and
//! redirect policy steps aside; what still happens (headers, refusals, hooks, mapping)
//! happens as it does under the default stack.

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use async_trait::async_trait;
use basecamp_sdk::http::{HeaderMap, HeaderValue, StatusCode};
use basecamp_sdk::{
    AccountClient, Client, Config, ErrorCode, ExecutorError, ExecutorRequest, ExecutorResponse,
    RequestBody, RequestExecutor, RequestOptions, TokenProvider,
};
use bytes::Bytes;
use futures_util::StreamExt;
use support::{HookLog, PROJECT};

/// One scripted outcome of `execute`.
enum Outcome {
    Status(u16, Vec<(&'static str, &'static str)>, &'static str),
    Owned(u16, Vec<(&'static str, String)>, String),
    /// A 200 the executor reports at a final URL of its own (`ExecutorResponse::with_url`).
    At(&'static str, Vec<(&'static str, String)>, String),
    /// An answer the executor marks as a revalidation (`ExecutorResponse::with_not_modified`).
    Revalidated(u16, &'static str),
    CacheMiss,
    Timeout,
    NetworkError,
    Hang,
}

/// An app executor: records every request, answers from a script.
#[derive(Default)]
struct AppExecutor {
    script: Mutex<Vec<Outcome>>,
    seen: Mutex<Vec<ExecutorRequest>>,
    calls: AtomicUsize,
}

impl AppExecutor {
    fn new(script: Vec<Outcome>) -> Arc<AppExecutor> {
        Arc::new(AppExecutor {
            script: Mutex::new(script),
            ..Default::default()
        })
    }

    fn calls(&self) -> usize {
        self.calls.load(Ordering::SeqCst)
    }

    fn seen(&self, index: usize) -> ExecutorRequest {
        self.seen.lock().unwrap()[index].clone()
    }
}

#[async_trait]
impl RequestExecutor for AppExecutor {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        self.calls.fetch_add(1, Ordering::SeqCst);
        self.seen.lock().unwrap().push(request);
        let outcome = {
            let mut script = self.script.lock().unwrap();
            assert!(!script.is_empty(), "no scripted outcome left");
            script.remove(0)
        };
        let answer = |status: u16, headers: Vec<(&'static str, String)>, body: String| {
            let mut map = HeaderMap::new();
            for (name, value) in headers {
                map.insert(name, HeaderValue::from_str(&value).unwrap());
            }
            Ok(ExecutorResponse::new(
                StatusCode::from_u16(status).unwrap(),
                map,
                body,
            ))
        };
        match outcome {
            Outcome::Status(status, headers, body) => answer(
                status,
                headers
                    .into_iter()
                    .map(|(n, v)| (n, v.to_string()))
                    .collect(),
                body.to_string(),
            ),
            Outcome::Owned(status, headers, body) => answer(status, headers, body),
            Outcome::At(url, headers, body) => answer(200, headers, body)
                .map(|response| response.with_url(url::Url::parse(url).unwrap())),
            Outcome::Revalidated(status, body) => {
                answer(status, vec![], body.to_string()).map(ExecutorResponse::with_not_modified)
            }
            Outcome::CacheMiss => Err(ExecutorError::CacheMiss),
            Outcome::Timeout => Err(ExecutorError::Timeout),
            Outcome::NetworkError => Err(ExecutorError::other(std::io::Error::other(
                "connection reset by https://user:secret@example.com",
            ))),
            Outcome::Hang => std::future::pending().await,
        }
    }
}

fn config() -> Config {
    Config::default().with_base_url("https://3.basecampapi.com")
}

fn account_on(executor: Arc<AppExecutor>) -> AccountClient {
    Client::builder(config())
        .executor(executor)
        .build()
        .unwrap()
        .for_account("999")
}

fn account_with_hooks(executor: Arc<AppExecutor>, hooks: Arc<HookLog>) -> AccountClient {
    Client::builder(config())
        .executor(executor)
        .hooks(hooks)
        .build()
        .unwrap()
        .for_account("999")
}

#[tokio::test]
async fn a_status_outside_200_to_599_is_a_usage_error_and_ends_its_request() {
    for status in [100u16, 101, 103, 199, 600, 999] {
        let hooks = Arc::new(HookLog::default());
        let executor = AppExecutor::new(vec![Outcome::Status(status, vec![], "{}")]);
        let error = account_with_hooks(executor.clone(), hooks.clone())
            .projects()
            .get(1)
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{status}");
        assert!(
            error.to_string().contains(&status.to_string()),
            "{status}: {error}"
        );
        assert_eq!(executor.calls(), 1, "{status}");
        let lines = hooks.lines();
        assert_eq!(
            lines.iter().filter(|l| l.starts_with("req start")).count(),
            1,
            "{status}: {lines:?}"
        );
        assert_eq!(
            lines.iter().filter(|l| l.starts_with("req end")).count(),
            1,
            "{status}: {lines:?}"
        );
        assert_eq!(
            lines.iter().filter(|l| l.starts_with("op end")).count(),
            1,
            "{status}: {lines:?}"
        );

        let executor = AppExecutor::new(vec![Outcome::Status(status, vec![], "")]);
        let error = account_on(executor)
            .download_url("https://3.basecampapi.com/999/blobs/abc/download/file.bin")
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "download {status}");
    }
    for status in [200u16, 599] {
        let executor = AppExecutor::new(vec![Outcome::Status(status, vec![], PROJECT)]);
        let outcome = account_on(executor).projects().get(1).await;
        if let Err(error) = outcome {
            assert_ne!(error.code(), ErrorCode::Usage, "{status}");
        }
    }
}

#[tokio::test]
async fn a_wrapped_default_executor_retries_download_hop_one_by_the_download_set() {
    // SPEC §14: hop 1 retries {429, 502, 503, 504}, never a 500, even when an app
    // wraps the default stack.
    let script = support::Scripted::new(vec![support::Answer::Status(500, vec![], "{}")]);
    let base = Client::builder(config())
        .access_token("t")
        .http_client(script.clone())
        .build()
        .unwrap();
    let counted = Arc::new(Counting {
        inner: base.default_executor().unwrap(),
        calls: AtomicUsize::new(0),
    });
    let error = Client::builder(config())
        .executor(counted.clone())
        .build()
        .unwrap()
        .for_account("999")
        .download_url("https://3.basecampapi.com/999/blobs/abc/download/file.bin")
        .await
        .unwrap_err();
    assert_eq!(error.http_status(), Some(500));
    assert_eq!(script.sent_count(), 1, "a 500 on hop 1 is not retried");

    let executor = AppExecutor::new(vec![Outcome::Status(200, vec![], "x")]);
    let _ = account_on(executor.clone())
        .download_url("https://3.basecampapi.com/999/blobs/abc/download/file.bin")
        .await;
    let mut set = executor.seen(0).retry_policy().retry_on.to_vec();
    set.sort_unstable();
    assert_eq!(set, [429, 502, 503, 504]);
}

/// Narrows the retry policy before handing the request to the default stack.
struct Narrows<F: Fn(&mut basecamp_sdk::routes::RetryConfig) + Send + Sync> {
    inner: basecamp_sdk::DefaultExecutor,
    narrow: F,
}

#[async_trait]
impl<F: Fn(&mut basecamp_sdk::routes::RetryConfig) + Send + Sync> RequestExecutor for Narrows<F> {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        let mut policy = request.retry_policy();
        (self.narrow)(&mut policy);
        self.inner.execute(request.with_retry_policy(policy)).await
    }
}

async fn sent_through(
    narrow: impl Fn(&mut basecamp_sdk::routes::RetryConfig) + Send + Sync + 'static,
) -> usize {
    let script = support::Scripted::new(vec![
        support::Answer::Status(503, vec![], ""),
        support::Answer::Status(503, vec![], ""),
        support::Answer::Status(503, vec![], ""),
    ]);
    let base = Client::builder(config())
        .access_token("t")
        .http_client(script.clone())
        .build()
        .unwrap();
    let wrapped = Narrows {
        inner: base.default_executor().unwrap(),
        narrow,
    };
    let _ = Client::builder(config())
        .executor(wrapped)
        .build()
        .unwrap()
        .for_account("999")
        .projects()
        .get(1)
        .await;
    script.sent_count()
}

#[tokio::test(start_paused = true)]
async fn the_default_executor_honours_the_whole_retry_policy_it_is_handed() {
    assert!(
        sent_through(|_| {}).await > 1,
        "unwrapped policy still retries a 503"
    );
    assert_eq!(
        sent_through(|p| p.max_attempts = 1).await,
        1,
        "a capped policy"
    );
    assert_eq!(
        sent_through(|p| p.retry_on = &[429]).await,
        1,
        "a narrowed set"
    );
}

#[tokio::test]
async fn a_503_get_is_one_execute_whatever_the_retry_policy() {
    let executor = AppExecutor::new(vec![Outcome::Status(503, vec![], "")]);
    let error = account_on(executor.clone())
        .projects()
        .get(1)
        .await
        .unwrap_err();
    assert_eq!(executor.calls(), 1);
    assert_eq!(error.code(), ErrorCode::ApiError);
    assert_eq!(error.http_status(), Some(503));
    assert!(error.is_retryable());
    assert!(executor.seen(0).idempotent);
}

#[tokio::test]
async fn a_429_is_one_execute_and_keeps_its_retry_after() {
    let executor = AppExecutor::new(vec![Outcome::Status(429, vec![("Retry-After", "7")], "")]);
    let error = account_on(executor.clone())
        .projects()
        .get(1)
        .await
        .unwrap_err();
    assert_eq!(executor.calls(), 1);
    assert_eq!(error.code(), ErrorCode::RateLimit);
    assert_eq!(error.retry_after(), Some(7));
}

#[tokio::test]
async fn a_401_is_one_execute_and_surfaces_auth_required() {
    let executor = AppExecutor::new(vec![Outcome::Status(401, vec![], "")]);
    let error = account_on(executor.clone())
        .projects()
        .get(1)
        .await
        .unwrap_err();
    assert_eq!(executor.calls(), 1);
    assert_eq!(error.code(), ErrorCode::AuthRequired);
}

/// A refreshable provider, to prove the default executor would replay a 401 the app
/// executor path never does.
struct Refreshable(AtomicUsize);

#[async_trait]
impl TokenProvider for Refreshable {
    async fn access_token(&self) -> Result<String, basecamp_sdk::Error> {
        Ok(format!("token-{}", self.0.load(Ordering::SeqCst)))
    }
    fn refreshable(&self) -> bool {
        true
    }
    async fn refresh(&self) -> Result<bool, basecamp_sdk::Error> {
        self.0.fetch_add(1, Ordering::SeqCst);
        Ok(true)
    }
}

#[tokio::test]
async fn a_401_through_a_wrapped_default_executor_is_still_one_execute() {
    // The app wraps the default stack, which owns the refresh: the client sees one
    // execute; the stack beneath replays once, as it always did.
    let script = support::Scripted::new(vec![
        support::Answer::Status(401, vec![], ""),
        support::Answer::Status(200, vec![], PROJECT),
    ]);
    let base = Client::builder(config())
        .token_provider(Refreshable(AtomicUsize::new(0)))
        .http_client(script.clone())
        .build()
        .unwrap();
    let counted = Arc::new(Counting {
        inner: base.default_executor().unwrap(),
        calls: AtomicUsize::new(0),
    });
    let account = Client::builder(config())
        .executor(counted.clone())
        .build()
        .unwrap()
        .for_account("999");
    account.projects().get(12345).await.unwrap();
    assert_eq!(counted.calls.load(Ordering::SeqCst), 1);
    assert_eq!(
        script.sent_count(),
        2,
        "the default stack replayed the refreshed 401"
    );
    let sent = script.sent.lock().unwrap();
    assert_eq!(sent[1].headers()["authorization"], "Bearer token-1");
}

#[tokio::test]
async fn a_401_with_a_refreshable_provider_is_one_execute_and_no_refresh() {
    let provider = Arc::new(Refreshable(AtomicUsize::new(0)));
    let executor = AppExecutor::new(vec![Outcome::Status(401, vec![], "")]);
    let account = Client::builder(config())
        .executor(executor.clone())
        .token_provider(provider.clone())
        .build()
        .unwrap()
        .for_account("999");
    let error = account.projects().get(1).await.unwrap_err();
    assert_eq!(error.code(), ErrorCode::AuthRequired);
    assert_eq!(executor.calls(), 1);
    assert_eq!(
        provider.0.load(Ordering::SeqCst),
        0,
        "the SDK never refreshed"
    );
    assert!(executor.seen(0).headers.get("authorization").is_none());
}

/// A token provider that counts how often it was asked.
#[derive(Default)]
struct CountingToken(AtomicUsize);

#[async_trait]
impl TokenProvider for CountingToken {
    async fn access_token(&self) -> Result<String, basecamp_sdk::Error> {
        self.0.fetch_add(1, Ordering::SeqCst);
        Ok("token".into())
    }
}

/// Points every request at another origin before handing it to the default stack.
struct RewritesUrl(basecamp_sdk::DefaultExecutor);

#[async_trait]
impl RequestExecutor for RewritesUrl {
    async fn execute(
        &self,
        mut request: ExecutorRequest,
    ) -> Result<ExecutorResponse, ExecutorError> {
        request.url.set_host(Some("elsewhere.example.com")).unwrap();
        self.0.execute(request).await
    }
}

#[tokio::test]
async fn the_default_executor_refuses_an_off_origin_url_before_authenticating() {
    let script = support::Scripted::new(vec![]);
    let tokens = Arc::new(CountingToken::default());
    let base = Client::builder(config())
        .token_provider(tokens.clone())
        .http_client(script.clone())
        .build()
        .unwrap();
    let account = Client::builder(config())
        .executor(RewritesUrl(base.default_executor().unwrap()))
        .build()
        .unwrap()
        .for_account("999");
    let error = account.projects().get(1).await.unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(
        error.to_string().contains("https://elsewhere.example.com"),
        "{error}"
    );
    assert_eq!(
        tokens.0.load(Ordering::SeqCst),
        0,
        "no credentials were read"
    );
    assert_eq!(script.sent_count(), 0, "nothing was sent");
}

/// Rewrites a caller header on its way to the default stack beneath.
struct RewritesTag(basecamp_sdk::DefaultExecutor);

#[async_trait]
impl RequestExecutor for RewritesTag {
    async fn execute(
        &self,
        mut request: ExecutorRequest,
    ) -> Result<ExecutorResponse, ExecutorError> {
        request
            .headers
            .insert("x-tag", HeaderValue::from_static("rewritten"));
        self.0.execute(request).await
    }
}

#[tokio::test]
async fn the_default_executor_sends_the_headers_it_was_given_without_reapplying_the_options() {
    let script = support::Scripted::new(vec![support::Answer::Status(200, vec![], PROJECT)]);
    let base = Client::builder(config())
        .access_token("token")
        .http_client(script.clone())
        .build()
        .unwrap();
    let account = Client::builder(config())
        .executor(RewritesTag(base.default_executor().unwrap()))
        .build()
        .unwrap()
        .for_account("999")
        .with_request_options(RequestOptions::new().header("X-Tag", "caller"));
    account.projects().get(1).await.unwrap();
    let sent = script.sent.lock().unwrap();
    assert_eq!(sent.len(), 1);
    let tags: Vec<_> = sent[0].headers().get_all("x-tag").iter().collect();
    assert_eq!(tags, ["rewritten"]);
}

struct Counting<E> {
    inner: E,
    calls: AtomicUsize,
}

#[async_trait]
impl<E: RequestExecutor> RequestExecutor for Counting<E> {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        self.calls.fetch_add(1, Ordering::SeqCst);
        self.inner.execute(request).await
    }
}

#[tokio::test]
async fn a_network_error_is_one_execute_and_a_retryable_network_error_without_its_text() {
    let executor = AppExecutor::new(vec![Outcome::NetworkError]);
    let error = account_on(executor.clone())
        .projects()
        .get(1)
        .await
        .unwrap_err();
    assert_eq!(executor.calls(), 1);
    assert_eq!(error.code(), ErrorCode::Network);
    assert!(error.is_retryable());
    assert!(!error.to_string().contains("secret"), "{error}");
    assert!(!format!("{error:?}").contains("secret"), "{error:?}");
    assert!(std::error::Error::source(&error).is_some());
    assert!(
        error
            .executor_error()
            .and_then(|cause| cause.downcast_ref::<std::io::Error>())
            .is_some()
    );
}

#[tokio::test]
async fn a_put_answered_503_is_one_execute() {
    let executor = AppExecutor::new(vec![Outcome::Status(503, vec![], "")]);
    let error = account_on(executor.clone())
        .projects()
        .update(
            5,
            &basecamp_sdk::models::UpdateProjectRequestContent::new("Renamed"),
        )
        .await
        .unwrap_err();
    assert_eq!(executor.calls(), 1);
    assert_eq!(error.http_status(), Some(503));
    let seen = executor.seen(0);
    assert_eq!(seen.method, "PUT");
    assert!(
        seen.idempotent,
        "a PUT is idempotent; the app executor still gets it once"
    );
}

#[tokio::test]
async fn a_post_answered_503_is_one_execute_and_marked_not_idempotent() {
    let executor = AppExecutor::new(vec![Outcome::Status(503, vec![], "")]);
    let error = account_on(executor.clone())
        .projects()
        .create(&basecamp_sdk::models::CreateProjectRequestContent::new(
            "New",
        ))
        .await
        .unwrap_err();
    assert_eq!(executor.calls(), 1);
    assert_eq!(error.http_status(), Some(503));
    assert!(!executor.seen(0).idempotent);
}

#[tokio::test]
async fn a_timeout_is_a_retryable_network_timeout() {
    let executor = AppExecutor::new(vec![Outcome::Timeout]);
    let error = account_on(executor.clone())
        .projects()
        .get(1)
        .await
        .unwrap_err();
    assert_eq!(executor.calls(), 1);
    assert_eq!(error.code(), ErrorCode::Network);
    assert!(error.is_retryable());
    assert!(error.is_timeout());
    assert!(error.executor_error().is_none());
}

#[tokio::test]
async fn a_cache_miss_is_cache_miss_exit_11_not_retryable() {
    let executor = AppExecutor::new(vec![Outcome::CacheMiss]);
    let error = account_on(executor.clone())
        .projects()
        .get(1)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::CacheMiss);
    assert_eq!(error.code().as_str(), "cache_miss");
    assert_eq!(error.exit_code(), 11);
    assert!(!error.is_retryable());
    assert_eq!(error.http_status(), None);
    assert!(error.executor_error().is_none());
}

/// An app's own networking error, of a type the SDK has never seen. Not zero-sized, so each
/// box has an address of its own.
#[derive(Debug)]
struct AppNetworkError {
    offline: u32,
}

impl std::fmt::Display for AppNetworkError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(
            f,
            "offline for {}s at https://user:secret@example.com",
            self.offline
        )
    }
}

impl std::error::Error for AppNetworkError {}

fn address_of(error: &(dyn std::error::Error + Send + Sync)) -> usize {
    std::ptr::from_ref(error).cast::<()>().addr()
}

/// Answers the first `pages` calls with a page linking to the next, then fails with its
/// own [`AppNetworkError`], recording the address of each box it returns.
#[derive(Default)]
struct FailsWithItsOwnError {
    pages: usize,
    calls: AtomicUsize,
    returned: Mutex<Vec<usize>>,
}

#[async_trait]
impl RequestExecutor for FailsWithItsOwnError {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        let call = self.calls.fetch_add(1, Ordering::SeqCst);
        if call < self.pages {
            let mut headers = HeaderMap::new();
            let next = format!("<{}?page={}>; rel=\"next\"", request.url, call + 2);
            headers.insert("Link", HeaderValue::from_str(&next).unwrap());
            return Ok(ExecutorResponse::new(
                StatusCode::OK,
                headers,
                format!("[{PROJECT}]"),
            ));
        }
        let error: Box<dyn std::error::Error + Send + Sync> =
            Box::new(AppNetworkError { offline: 30 });
        self.returned.lock().unwrap().push(address_of(&*error));
        Err(ExecutorError::Other(error))
    }
}

impl FailsWithItsOwnError {
    fn last_returned(&self) -> usize {
        *self.returned.lock().unwrap().last().unwrap()
    }
}

/// The address of the executor error each request and operation end carried.
#[derive(Default)]
struct EndExecutorErrors {
    requests: Mutex<Vec<Option<usize>>>,
    operations: Mutex<Vec<Option<usize>>>,
}

impl basecamp_sdk::Hooks for EndExecutorErrors {
    fn on_request_end(
        &self,
        _info: &basecamp_sdk::hooks::RequestInfo,
        result: &basecamp_sdk::hooks::RequestResult<'_>,
    ) {
        let carried = result
            .error
            .and_then(basecamp_sdk::Error::executor_error)
            .map(address_of);
        self.requests.lock().unwrap().push(carried);
    }

    fn on_operation_end(
        &self,
        _info: &basecamp_sdk::hooks::OperationInfo,
        result: &basecamp_sdk::hooks::OperationResult<'_>,
    ) {
        let carried = result
            .error
            .and_then(basecamp_sdk::Error::executor_error)
            .map(address_of);
        self.operations.lock().unwrap().push(carried);
    }
}

fn account_on_own(
    executor: Arc<FailsWithItsOwnError>,
    hooks: Arc<EndExecutorErrors>,
) -> AccountClient {
    Client::builder(config())
        .executor(executor)
        .hooks(hooks)
        .build()
        .unwrap()
        .for_account("999")
}

#[tokio::test]
async fn an_executors_own_error_reaches_the_caller_and_the_hooks_as_the_same_box() {
    let executor = Arc::new(FailsWithItsOwnError::default());
    let hooks = Arc::new(EndExecutorErrors::default());
    let error = account_on_own(executor.clone(), hooks.clone())
        .projects()
        .get(1)
        .await
        .unwrap_err();
    // SPEC §13: Rust's one error type wraps it as a retryable `network` error, and the
    // app's own error is that error's cause — the box the executor returned, not a copy.
    assert_eq!(error.code(), ErrorCode::Network);
    assert!(error.is_retryable());
    assert_eq!(executor.calls.load(Ordering::SeqCst), 1);
    let carried = error.executor_error().expect("the executor's own error");
    assert_eq!(address_of(carried), executor.last_returned());
    assert_eq!(
        carried.downcast_ref::<AppNetworkError>().unwrap().offline,
        30
    );
    let source = std::error::Error::source(&error).unwrap();
    assert_eq!(
        std::ptr::from_ref(source).cast::<()>().addr(),
        executor.last_returned()
    );
    // Its message is the app's, and is rendered by neither Display nor Debug (SPEC §9).
    assert!(!error.to_string().contains("secret"), "{error}");
    assert!(!format!("{error:?}").contains("secret"), "{error:?}");
    let returned = Some(executor.last_returned());
    assert_eq!(*hooks.requests.lock().unwrap(), [returned]);
    assert_eq!(*hooks.operations.lock().unwrap(), [returned]);
}

#[tokio::test]
async fn an_executors_own_error_on_a_later_page_reaches_every_walk_as_the_same_box() {
    for walk in ["collect_all", "next_page", "items"] {
        let executor = Arc::new(FailsWithItsOwnError {
            pages: 1,
            ..Default::default()
        });
        let account = account_on_own(executor.clone(), Arc::default());
        let first = account.projects().list(&Default::default()).await.unwrap();
        let error = match walk {
            "collect_all" => account.collect_all(first, None).await.unwrap_err(),
            "next_page" => account.next_page(&first).await.unwrap_err(),
            _ => {
                let items: Vec<_> = account.items(first).collect().await;
                items.into_iter().find_map(Result::err).unwrap()
            }
        };
        assert_eq!(error.code(), ErrorCode::Network, "{walk}");
        let carried = error.executor_error().expect(walk);
        assert_eq!(address_of(carried), executor.last_returned(), "{walk}");
        assert!(carried.is::<AppNetworkError>(), "{walk}");
    }
}

#[tokio::test]
async fn an_executors_own_error_on_a_download_hop_one_stays_projected_for_caller_and_hooks() {
    let executor = Arc::new(FailsWithItsOwnError::default());
    let hooks = Arc::new(EndExecutorErrors::default());
    let error = account_on_own(executor.clone(), hooks.clone())
        .download_url("https://3.basecampapi.com/999/blobs/abc/download/file.bin")
        .await
        .unwrap_err();
    assert_eq!(executor.calls.load(Ordering::SeqCst), 1);
    assert_eq!(error.code(), ErrorCode::Network);
    assert!(error.is_retryable());
    assert_eq!(
        error.message(),
        "Network error contacting https://3.basecampapi.com"
    );
    assert!(error.executor_error().is_none());
    assert!(std::error::Error::source(&error).is_none());
    assert_eq!(*hooks.requests.lock().unwrap(), [None]);
}

/// SPEC §13 through the hand-written composites (SPEC §18): each read that fails on the
/// executor's own error hands the caller that same box — an edit's read `?`, the
/// mention read's added context, and the recording summary's Campfire discovery, whose
/// shared load reaches its caller as a copy with the original chained on.
#[tokio::test]
async fn an_executors_own_error_passes_through_the_composites_as_the_same_box() {
    for composite in [
        "todos.edit",
        "comments.expand_mentions",
        "recordings.summarize",
    ] {
        let executor = Arc::new(FailsWithItsOwnError::default());
        let account = account_on_own(executor.clone(), Arc::default());
        let error = match composite {
            "todos.edit" => account
                .todos()
                .edit(7, |_| Ok(()))
                .await
                .map(|_| ())
                .unwrap_err(),
            "comments.expand_mentions" => account
                .comments()
                .expand_mentions("hi", &[42])
                .await
                .map(|_| ())
                .unwrap_err(),
            _ => account
                .recordings()
                .summarize(
                    &basecamp_sdk::services::recordings::RecordingRef::from_event(
                        2_085_958_499,
                        1_069_479_350,
                        "chat.line.created",
                    ),
                )
                .await
                .map(|_| ())
                .unwrap_err(),
        };
        assert_eq!(error.code(), ErrorCode::Network, "{composite}: {error}");
        let carried = error
            .executor_error()
            .unwrap_or_else(|| panic!("{composite}: no executor error on {error:?}"));
        assert_eq!(address_of(carried), executor.last_returned(), "{composite}");
        assert!(carried.is::<AppNetworkError>(), "{composite}");
    }
}

#[test]
fn a_cause_chained_by_anyone_else_is_not_an_executor_error() {
    let error = basecamp_sdk::Error::new(ErrorCode::Network, "Network error")
        .with_source(AppNetworkError { offline: 1 });
    assert!(error.executor_error().is_none());
}

#[tokio::test]
async fn a_504_answering_only_if_cached_is_cache_miss_and_otherwise_api_error() {
    let executor = AppExecutor::new(vec![
        Outcome::Status(504, vec![], ""),
        Outcome::Status(504, vec![], ""),
    ]);
    let account = account_on(executor.clone());
    let error = account
        .with_request_options(
            RequestOptions::new().header("Cache-Control", "max-age=0, Only-If-Cached"),
        )
        .projects()
        .get(1)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::CacheMiss);
    assert_eq!(error.http_status(), Some(504));
    assert!(!error.is_retryable());
    let error = account.projects().get(1).await.unwrap_err();
    assert_eq!(error.code(), ErrorCode::ApiError);
    assert!(error.is_retryable());
}

#[tokio::test]
async fn the_request_carries_the_descriptive_and_caller_headers_and_no_authorization() {
    #[derive(Clone, Debug, PartialEq)]
    struct Policy(&'static str);
    let executor = AppExecutor::new(vec![Outcome::Status(200, vec![], PROJECT)]);
    let account = account_on(executor.clone()).with_request_options(
        RequestOptions::new()
            .header("X-Request-Tag", "home")
            .value(Policy("cache-then-network")),
    );
    account.projects().get(12345).await.unwrap();
    let seen = executor.seen(0);
    assert_eq!(
        seen.url.as_str(),
        "https://3.basecampapi.com/999/projects/12345.json"
    );
    assert_eq!(seen.method, "GET");
    assert!(seen.headers.get("authorization").is_none());
    assert!(
        seen.headers["user-agent"]
            .to_str()
            .unwrap()
            .starts_with("basecamp-sdk-rust/")
    );
    assert_eq!(seen.headers["accept"], "application/json");
    assert_eq!(seen.headers["x-request-tag"], "home");
    assert_eq!(
        seen.request_options.get::<Policy>(),
        Some(&Policy("cache-then-network"))
    );
    assert_eq!(seen.operation.operation, "GetProject");
    assert!(seen.body.is_none());
}

#[tokio::test]
async fn a_json_body_reaches_the_executor_as_bytes() {
    let executor = AppExecutor::new(vec![Outcome::Status(201, vec![], PROJECT)]);
    account_on(executor.clone())
        .projects()
        .create(&basecamp_sdk::models::CreateProjectRequestContent::new(
            "New",
        ))
        .await
        .unwrap();
    let seen = executor.seen(0);
    assert_eq!(seen.headers["content-type"], "application/json");
    let body = seen.body.unwrap();
    assert_eq!(body.content_type(), "application/json");
    assert_eq!(body.as_bytes().unwrap().as_ref(), br#"{"name":"New"}"#);
    assert!(!seen.idempotent);
}

#[tokio::test]
async fn an_owned_header_and_configure_are_refused_before_execute() {
    let executor = AppExecutor::new(vec![]);
    let account = account_on(executor.clone());
    let error = account
        .with_request_options(RequestOptions::new().header("Authorization", "Bearer x"))
        .projects()
        .get(1)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    let error = account
        .with_request_options(RequestOptions::new().configure(|_| {}))
        .projects()
        .get(1)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(error.message().contains("configure"), "{}", error.message());
    assert_eq!(executor.calls(), 0);
}

#[test]
fn construction_refuses_an_http_client_beside_an_executor_and_needs_no_token() {
    let executor = AppExecutor::new(vec![]);
    let error = Client::builder(config())
        .executor(executor.clone())
        .http_client(support::Scripted::new(vec![]))
        .build()
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    // No token is needed.
    let client = Client::builder(config())
        .executor(executor)
        .build()
        .unwrap();
    assert!(client.default_executor().is_none());
}

/// Declares upload progress.
struct DeclaresProgress;

#[async_trait]
impl RequestExecutor for DeclaresProgress {
    async fn execute(&self, _request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        Err(ExecutorError::Timeout)
    }

    fn supports_upload_progress(&self) -> bool {
        true
    }
}

#[test]
fn upload_progress_is_the_executors_declaration_and_the_default_stacks_true() {
    let on_app = Client::builder(config())
        .executor(AppExecutor::new(vec![]))
        .build()
        .unwrap();
    assert!(!on_app.supports_upload_progress());
    assert!(!on_app.for_account("999").supports_upload_progress());
    let declaring = Client::builder(config())
        .executor(DeclaresProgress)
        .build()
        .unwrap();
    assert!(declaring.supports_upload_progress());
    let default = Client::builder(config()).access_token("t").build().unwrap();
    assert!(default.supports_upload_progress());
    assert!(
        default
            .default_executor()
            .unwrap()
            .supports_upload_progress()
    );
}

#[tokio::test]
async fn hooks_fire_once_around_each_execute_with_attempt_one_and_never_retry() {
    let hooks = Arc::new(HookLog::default());
    let executor = AppExecutor::new(vec![
        Outcome::Status(503, vec![], ""),
        Outcome::NetworkError,
    ]);
    let account = account_with_hooks(executor.clone(), hooks.clone());
    account.projects().get(1).await.unwrap_err();
    account.projects().get(1).await.unwrap_err();
    assert_eq!(
        hooks.lines(),
        [
            "op start GetProject project=Some(1) resource=None",
            "req start 1",
            "req end 1 Some(503) api_error",
            "op end GetProject ok=false",
            "op start GetProject project=Some(1) resource=None",
            "req start 1",
            "req end 1 None network",
            "op end GetProject ok=false",
        ]
    );
}

#[tokio::test]
async fn each_page_of_a_walk_is_one_execute() {
    let page = format!("[{PROJECT}]");
    let executor = AppExecutor::new(vec![
        Outcome::Owned(
            200,
            vec![(
                "Link",
                "<https://3.basecampapi.com/999/projects.json?page=2>; rel=\"next\"".to_string(),
            )],
            page.clone(),
        ),
        Outcome::Owned(200, vec![], page),
    ]);
    let account = account_on(executor.clone())
        .with_request_options(RequestOptions::new().header("X-Tag", "walk"));
    let all = account
        .collect_all(
            account.projects().list(&Default::default()).await.unwrap(),
            None,
        )
        .await
        .unwrap();
    assert_eq!(all.items.len(), 2);
    assert_eq!(executor.calls(), 2);
    assert_eq!(
        executor.seen(1).url.as_str(),
        "https://3.basecampapi.com/999/projects.json?page=2"
    );
    assert_eq!(executor.seen(1).headers["x-tag"], "walk");
}

/// A first page the executor answered from `final_url`, naming `link` as the next one.
fn first_page_at(final_url: &'static str, link: &str) -> Outcome {
    Outcome::At(
        final_url,
        vec![("Link", format!("<{link}>; rel=\"next\""))],
        format!("[{PROJECT}]"),
    )
}

#[tokio::test]
async fn a_relative_next_link_resolves_against_the_executors_final_url() {
    let page = format!("[{PROJECT}]");
    let executor = AppExecutor::new(vec![
        first_page_at(
            "https://3.basecampapi.com/999/moved/projects.json",
            "?page=2",
        ),
        Outcome::Owned(200, vec![], page),
    ]);
    let account = account_on(executor.clone());
    let all = account
        .collect_all(
            account.projects().list(&Default::default()).await.unwrap(),
            None,
        )
        .await
        .unwrap();
    assert_eq!(all.items.len(), 2);
    assert_eq!(
        executor.seen(1).url.as_str(),
        "https://3.basecampapi.com/999/moved/projects.json?page=2"
    );
}

#[tokio::test]
async fn an_absolute_link_back_to_the_api_origin_after_a_redirect_is_followed() {
    let page = format!("[{PROJECT}]");
    let executor = AppExecutor::new(vec![
        first_page_at(
            "https://cache.example.com/999/projects.json",
            "https://3.basecampapi.com/999/projects.json?page=2",
        ),
        Outcome::Owned(200, vec![], page),
    ]);
    let account = account_on(executor.clone());
    let first = account.projects().list(&Default::default()).await.unwrap();
    let all = account.collect_all(first, None).await.unwrap();
    assert_eq!(all.items.len(), 2);
    assert_eq!(executor.calls(), 2);
    assert_eq!(
        executor.seen(1).url.as_str(),
        "https://3.basecampapi.com/999/projects.json?page=2"
    );
}

/// The error SPEC §8 gives a cross-origin next link under the default stack, as it
/// names `target`.
fn cross_origin_link_error(target: &str) -> String {
    format!("pagination Link header points to a different origin: {target}")
}

#[tokio::test]
async fn a_link_on_the_redirected_origin_is_refused_as_8_refuses_it_with_no_second_operation() {
    let log = Arc::new(HookLog::default());
    for walk in ["collect_all", "next_page", "items"] {
        let executor = AppExecutor::new(vec![first_page_at(
            "https://cache.example.com/999/projects.json",
            "/999/projects.json?page=2",
        )]);
        let account = account_with_hooks(executor.clone(), log.clone());
        let first = account.projects().list(&Default::default()).await.unwrap();
        let error = match walk {
            "collect_all" => account.collect_all(first, None).await.unwrap_err(),
            "next_page" => account.next_page(&first).await.unwrap_err(),
            _ => {
                let items: Vec<_> = account.items(first).collect().await;
                items.into_iter().find_map(Result::err).unwrap()
            }
        };
        assert_eq!(error.code(), ErrorCode::Usage, "{walk}");
        assert_eq!(
            error.to_string(),
            cross_origin_link_error("https://cache.example.com/999/projects.json"),
            "{walk}"
        );
        assert_eq!(executor.calls(), 1, "{walk}");
    }
    let started = log
        .lines()
        .into_iter()
        .filter(|line| line.starts_with("op start"))
        .count();
    assert_eq!(
        started, 3,
        "one operation per walk, none for a refused page 2"
    );
}

#[tokio::test]
async fn a_page_sibling_carries_the_clients_request_options_to_every_page_it_reads() {
    #[derive(Clone, Debug, PartialEq)]
    struct Policy(&'static str);
    let executor = AppExecutor::new(vec![
        first_page_at(
            "https://3.basecampapi.com/999/projects.json",
            "https://3.basecampapi.com/999/projects.json?page=2",
        ),
        Outcome::Owned(200, vec![], format!("[{PROJECT}]")),
    ]);
    let account = account_on(executor.clone()).with_request_options(
        RequestOptions::new()
            .header("X-Request-Tag", "page")
            .header("Cache-Control", "only-if-cached")
            .value(Policy("cache-only")),
    );
    let first = account
        .projects()
        .list_page(&Default::default(), None)
        .await
        .unwrap();
    let next = first.next.clone().expect("a continuation");
    account
        .projects()
        .list_page(&Default::default(), Some(&next))
        .await
        .unwrap();
    assert_eq!(executor.calls(), 2);
    for index in 0..2 {
        let seen = executor.seen(index);
        assert_eq!(seen.headers["x-request-tag"], "page", "request {index}");
        assert_eq!(
            seen.headers["cache-control"], "only-if-cached",
            "request {index}"
        );
        assert_eq!(
            seen.request_options.get::<Policy>(),
            Some(&Policy("cache-only")),
            "request {index}"
        );
    }
    assert_eq!(
        executor.seen(1).url.as_str(),
        "https://3.basecampapi.com/999/projects.json?page=2"
    );
}

/// SPEC §8 (after "Cross-origin pagination Link headers are rejected") and Single-Page
/// Reads step 5: a next link resolves against the URL that answered, but its origin is
/// checked against the URL the SDK requested, never a final URL an executor reports.
#[tokio::test]
async fn a_page_read_checks_its_next_link_against_the_api_origin_not_the_executors_final_url() {
    // Page 1 answered from a foreign final URL, linking back to the API origin: the
    // continuation is that link, and following it reads page 2.
    let executor = AppExecutor::new(vec![
        first_page_at(
            "https://mirror.example.com/999/first.json",
            "https://3.basecampapi.com/999/projects.json?page=2",
        ),
        Outcome::Owned(200, vec![], format!("[{PROJECT}]")),
    ]);
    let account = account_on(executor.clone());
    let first = account
        .projects()
        .list_page(&Default::default(), None)
        .await
        .unwrap();
    assert_eq!(
        first.next.as_deref(),
        Some("https://3.basecampapi.com/999/projects.json?page=2")
    );
    account
        .projects()
        .list_page(&Default::default(), first.next.as_deref())
        .await
        .unwrap();
    assert_eq!(executor.calls(), 2);
    assert_eq!(
        executor.seen(1).url.as_str(),
        "https://3.basecampapi.com/999/projects.json?page=2"
    );

    // A link on the final URL's foreign origin, relative or absolute, is refused as the
    // walk refuses it.
    for link in [
        "next.json?page=2",
        "https://mirror.example.com/999/next.json?page=2",
    ] {
        let executor = AppExecutor::new(vec![first_page_at(
            "https://mirror.example.com/999/first.json",
            link,
        )]);
        let error = account_on(executor.clone())
            .projects()
            .list_page(&Default::default(), None)
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{link}");
        assert_eq!(
            error.to_string(),
            cross_origin_link_error("https://mirror.example.com/999/next.json"),
            "{link}"
        );
        assert_eq!(executor.calls(), 1, "{link}");
    }
}

/// SPEC §13 `retryPolicy`: the policy handed to the executor is the one the client would
/// follow itself, so it carries the client's `max_retries` cap, as the download hop does.
#[tokio::test]
async fn the_retry_policy_carries_the_clients_max_retries_cap() {
    for (cap, want) in [(1, 1), (2, 2), (10, 3)] {
        let executor = AppExecutor::new(vec![Outcome::Status(200, vec![], PROJECT)]);
        Client::builder(config().with_max_retries(cap))
            .executor(executor.clone())
            .build()
            .unwrap()
            .for_account("999")
            .projects()
            .get(1)
            .await
            .unwrap();
        assert_eq!(
            executor.seen(0).retry_policy().max_attempts,
            want,
            "max_retries {cap}"
        );
    }
}

#[tokio::test]
async fn a_composite_carries_the_options_to_every_constituent_execute() {
    const TODO: &str = include_str!("../../../spec/fixtures/todos/get.json");
    #[derive(Clone)]
    struct Tag;
    let executor = AppExecutor::new(vec![
        Outcome::Status(200, vec![], TODO),
        Outcome::Status(200, vec![], TODO),
    ]);
    let account = account_on(executor.clone()).with_request_options(
        RequestOptions::new()
            .header("X-Tag", "composite")
            .value(Tag),
    );
    account
        .todos()
        .edit(456, |todo| {
            todo.set_content("New");
            Ok(())
        })
        .await
        .unwrap();
    assert_eq!(executor.calls(), 2);
    for index in 0..2 {
        let seen = executor.seen(index);
        assert_eq!(seen.headers["x-tag"], "composite", "request {index}");
        assert!(
            seen.request_options.get::<Tag>().is_some(),
            "request {index}"
        );
    }
    assert_eq!(executor.seen(0).method, "GET");
    assert_eq!(executor.seen(1).method, "PUT");
}

#[tokio::test]
async fn an_edits_read_validates_cache_control_before_replacing_it() {
    // Two Cache-Control spellings are a usage error before anything is sent; edit's read
    // replacing the caller's Cache-Control must not wash that away and send a GET.
    let executor = AppExecutor::new(vec![]);
    let error = account_on(executor.clone())
        .with_request_options(
            RequestOptions::new()
                .header("Cache-Control", "max-age=0")
                .header("cache-control", "no-store"),
        )
        .todos()
        .edit(456, |todo| {
            todo.set_content("New");
            Ok(())
        })
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert_eq!(executor.calls(), 0);
}

/// Records each request end's `retry_after`.
#[derive(Default)]
struct RetryAfterLog(Mutex<Vec<Option<u32>>>);

impl basecamp_sdk::Hooks for RetryAfterLog {
    fn on_request_end(
        &self,
        _info: &basecamp_sdk::hooks::RequestInfo,
        result: &basecamp_sdk::hooks::RequestResult<'_>,
    ) {
        self.0.lock().unwrap().push(result.retry_after);
    }
}

/// Records each request end's `from_cache`.
#[derive(Default)]
struct FromCacheLog(Mutex<Vec<bool>>);

impl basecamp_sdk::Hooks for FromCacheLog {
    fn on_request_end(
        &self,
        _info: &basecamp_sdk::hooks::RequestInfo,
        result: &basecamp_sdk::hooks::RequestResult<'_>,
    ) {
        self.0.lock().unwrap().push(result.from_cache);
    }
}

#[tokio::test]
async fn a_get_answered_2xx_and_marked_not_modified_reports_from_cache_and_nothing_else_does() {
    let executor = AppExecutor::new(vec![
        Outcome::Revalidated(200, PROJECT),
        Outcome::Status(200, vec![], PROJECT),
        Outcome::Revalidated(201, PROJECT),
        Outcome::Revalidated(404, ""),
        Outcome::Revalidated(304, ""),
        Outcome::Revalidated(200, "direct"),
    ]);
    let log = Arc::new(FromCacheLog::default());
    let account = Client::builder(config())
        .executor(executor.clone())
        .hooks(log.clone())
        .build()
        .unwrap()
        .for_account("999");
    account.projects().get(1).await.unwrap();
    account.projects().get(1).await.unwrap();
    // Read only on a GET: a write's answer is never a revalidation.
    account
        .projects()
        .create(&basecamp_sdk::models::CreateProjectRequestContent::new(
            "New",
        ))
        .await
        .unwrap();
    // Read only on a 2xx, and a 304 handed back is api_error whatever the flag says.
    let missing = account.projects().get(1).await.unwrap_err();
    assert_eq!(missing.http_status(), Some(404));
    let raw = account.projects().get(1).await.unwrap_err();
    assert_eq!(raw.code(), ErrorCode::ApiError);
    assert_eq!(raw.http_status(), Some(304));
    // A download's first hop is a GET through the executor like any other.
    let result = account
        .download_url("https://3.basecampapi.com/999/blobs/abc/download/notes.txt")
        .await
        .unwrap();
    assert_eq!(result.body.as_ref(), b"direct");
    assert_eq!(
        *log.0.lock().unwrap(),
        [true, false, false, false, false, true]
    );
}

#[tokio::test]
async fn a_download_answered_429_reports_its_retry_after_to_the_hook() {
    let executor = AppExecutor::new(vec![Outcome::Status(429, vec![("Retry-After", "7")], "")]);
    let log = Arc::new(RetryAfterLog::default());
    let error = Client::builder(config())
        .executor(executor.clone())
        .hooks(log.clone())
        .build()
        .unwrap()
        .for_account("999")
        .download_url("https://3.basecampapi.com/999/blobs/abc/download/file.bin")
        .await
        .unwrap_err();
    assert_eq!(error.retry_after(), Some(7));
    assert_eq!(*log.0.lock().unwrap(), [Some(7)]);
}

#[tokio::test]
async fn the_request_carries_the_operations_own_retry_policy() {
    let executor = AppExecutor::new(vec![
        Outcome::Status(200, vec![], PROJECT),
        Outcome::Status(201, vec![], PROJECT),
    ]);
    let account = account_on(executor.clone());
    account.projects().get(12345).await.unwrap();
    account
        .projects()
        .create(&basecamp_sdk::models::CreateProjectRequestContent::new(
            "New",
        ))
        .await
        .unwrap();
    let get = executor.seen(0);
    assert_eq!(
        get.retry_policy(),
        basecamp_sdk::routes::GET_PROJECT.metadata.retry
    );
    assert_eq!(get.retry_policy().max_attempts, 3);
    assert_eq!(get.retry_policy().retry_on, &[429, 503]);
    assert_eq!(get.retry_policy().base_delay_ms, 1000);
    assert_eq!(
        get.retry_policy().backoff,
        basecamp_sdk::routes::Backoff::Exponential
    );
    let create = executor.seen(1);
    assert_eq!(
        create.retry_policy().max_attempts,
        1,
        "a POST that is not idempotent"
    );
    assert_eq!(executor.calls(), 2, "the SDK still never retries");
    let mut built = ExecutorRequest::new(
        basecamp_sdk::hooks::OperationInfo::new("App", "Probe"),
        basecamp_sdk::http::Method::GET,
        "https://3.basecampapi.com/999/projects/1.json"
            .parse()
            .unwrap(),
    );
    assert_eq!(built.retry_policy().max_attempts, 3);
    built.idempotent = false;
    assert_eq!(built.retry_policy().max_attempts, 1);
}

/// An app executor with a cache of its own: a GET it has answered before is served from
/// the cache unless the request says `Cache-Control: no-cache`.
struct CachingExecutor {
    cache: Mutex<std::collections::HashMap<String, String>>,
    origin: Mutex<Vec<(String, String)>>,
    stored: Mutex<String>,
    seen_cache_control: Mutex<Vec<Option<String>>>,
}

#[async_trait]
impl RequestExecutor for CachingExecutor {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        let cache_control = request
            .headers
            .get("cache-control")
            .map(|value| value.to_str().unwrap().to_string());
        self.seen_cache_control
            .lock()
            .unwrap()
            .push(cache_control.clone());
        let url = request.url.to_string();
        let ok = |body: String| {
            Ok(ExecutorResponse::new(
                StatusCode::OK,
                HeaderMap::new(),
                body,
            ))
        };
        if request.method == "GET" {
            let cached = if cache_control.as_deref() == Some("no-cache") {
                None
            } else {
                self.cache.lock().unwrap().get(&url).cloned()
            };
            if let Some(body) = cached {
                return ok(body);
            }
            self.origin
                .lock()
                .unwrap()
                .push(("GET".into(), url.clone()));
            let body = self.stored.lock().unwrap().clone();
            self.cache.lock().unwrap().insert(url, body.clone());
            return ok(body);
        }
        self.origin
            .lock()
            .unwrap()
            .push((request.method.to_string(), url));
        let sent = request.body.unwrap().as_bytes().unwrap().clone();
        let mut stored: serde_json::Value =
            serde_json::from_str(&self.stored.lock().unwrap()).unwrap();
        for (key, value) in
            serde_json::from_slice::<serde_json::Map<String, serde_json::Value>>(&sent).unwrap()
        {
            // A date sent as `""` is an explicit clear (SPEC §18), which BC3 stores, and
            // renders back, as `null`.
            let value = if key.ends_with("_on") && value == "" {
                serde_json::Value::Null
            } else {
                value
            };
            stored[key.as_str()] = value;
        }
        *self.stored.lock().unwrap() = stored.to_string();
        ok(stored.to_string())
    }
}

#[tokio::test]
async fn an_edits_read_revalidates_past_an_app_cache() {
    const TODO: &str = include_str!("../../../spec/fixtures/todos/get.json");
    let executor = Arc::new(CachingExecutor {
        cache: Mutex::default(),
        origin: Mutex::default(),
        stored: Mutex::new(TODO.to_string()),
        seen_cache_control: Mutex::default(),
    });
    let account = Client::builder(config())
        .executor(executor.clone())
        .build()
        .unwrap()
        .for_account("999")
        .with_request_options(
            RequestOptions::new()
                .header("Cache-Control", "max-age=600")
                .header("X-Tag", "merge"),
        );
    let id = serde_json::from_str::<serde_json::Value>(TODO).unwrap()["id"]
        .as_i64()
        .unwrap();
    // The app reads the to-do once, which fills its cache.
    account.todos().get(id).await.unwrap();
    // Another client changes it at the origin.
    {
        let mut stored: serde_json::Value =
            serde_json::from_str(&executor.stored.lock().unwrap()).unwrap();
        stored["description"] = serde_json::Value::from("<p>Changed elsewhere</p>");
        *executor.stored.lock().unwrap() = stored.to_string();
    }
    account
        .todos()
        .edit(id, |todo| {
            todo.set_content("Renamed");
            Ok(())
        })
        .await
        .unwrap();
    let origin = executor.origin.lock().unwrap().clone();
    assert_eq!(origin.len(), 3, "{origin:?}");
    assert_eq!(origin[1].0, "GET", "the edit's read reached the origin");
    assert_eq!(origin[2].0, "PUT");
    let stored: serde_json::Value = serde_json::from_str(&executor.stored.lock().unwrap()).unwrap();
    assert_eq!(
        stored["description"], "<p>Changed elsewhere</p>",
        "no stale write-back"
    );
    assert_eq!(stored["content"], "Renamed");
    let seen = executor.seen_cache_control.lock().unwrap().clone();
    assert_eq!(
        seen,
        [
            Some("max-age=600".to_string()),
            Some("no-cache".to_string()),
            Some("max-age=600".to_string()),
        ],
        "the caller's policy on the plain read and the write; no-cache on the edit's read"
    );
}

#[tokio::test]
async fn a_streamed_upload_reaches_the_executor_as_its_stream() {
    let executor = AppExecutor::new(vec![Outcome::Status(
        200,
        vec![],
        r#"{"attachable_sgid":"sgid"}"#,
    )]);
    let body = RequestBody::stream("image/png", || {
        futures_util::stream::iter([
            Ok(Bytes::from_static(b"pix")),
            Ok(Bytes::from_static(b"els")),
        ])
    })
    .with_length(6);
    account_on(executor.clone())
        .attachments()
        .create_with_body("a.png", body)
        .await
        .unwrap();
    let seen = executor.seen(0);
    assert_eq!(seen.headers["content-type"], "image/png");
    assert!(
        seen.url
            .as_str()
            .ends_with("/999/attachments.json?name=a.png")
    );
    let body = seen.body.unwrap();
    assert_eq!(body.length(), Some(6));
    let chunks: Vec<_> = body.open().await.unwrap().collect().await;
    let joined: Vec<u8> = chunks
        .into_iter()
        .flat_map(|c| c.unwrap().to_vec())
        .collect();
    assert_eq!(joined, b"pixels");
}

/// How many operation starts and ends the hooks saw.
fn operation_events(log: &HookLog) -> (usize, usize) {
    let lines = log.lines();
    let count = |prefix: &str| lines.iter().filter(|l| l.starts_with(prefix)).count();
    (count("op start"), count("op end"))
}

/// Every request start has exactly one end, at least one request was made, and the
/// operation's end comes after all of them.
fn assert_requests_pair(log: &HookLog, case: &str) {
    let lines = log.lines();
    let count = |prefix: &str| lines.iter().filter(|l| l.starts_with(prefix)).count();
    let (starts, ends) = (count("req start"), count("req end"));
    assert!(starts >= 1, "{case}: {lines:?}");
    assert_eq!(starts, ends, "{case}: {lines:?}");
    assert!(
        lines.last().is_some_and(|line| line.starts_with("op end")),
        "{case}: {lines:?}"
    );
}

#[tokio::test]
async fn an_app_executor_call_starts_and_ends_its_operation_once_however_it_ends() {
    for (case, outcome) in [
        ("success", Outcome::Status(200, vec![], PROJECT)),
        ("http error", Outcome::Status(404, vec![], "")),
        ("transport error", Outcome::NetworkError),
        ("cancellation", Outcome::Hang),
    ] {
        let log = Arc::new(HookLog::default());
        let account = account_with_hooks(AppExecutor::new(vec![outcome]), log.clone());
        let call =
            tokio::time::timeout(Duration::from_millis(100), account.projects().get(1)).await;
        assert_eq!(call.is_err(), case == "cancellation", "{case}");
        assert_eq!(operation_events(&log), (1, 1), "{case}: {:?}", log.lines());
        assert_requests_pair(&log, case);
    }
}

#[tokio::test]
async fn a_cancelled_download_on_an_app_executor_ends_its_request() {
    let log = Arc::new(HookLog::default());
    let account = account_with_hooks(AppExecutor::new(vec![Outcome::Hang]), log.clone());
    let call = tokio::time::timeout(
        Duration::from_millis(100),
        account.download_url("https://3.basecampapi.com/999/blobs/abc/download/file.bin"),
    )
    .await;
    assert!(call.is_err());
    // A download reports its requests, not an operation (it never has).
    assert_eq!(log.lines(), ["req start 1", "req end 1 None usage"]);
}

/// Records each request end's error, as text with its whole cause chain.
#[derive(Default)]
struct EndErrors(Mutex<Vec<String>>);

fn with_chain(error: &basecamp_sdk::Error) -> String {
    use std::fmt::Write as _;
    let mut text = format!("{error} {error:?}");
    let mut cause = std::error::Error::source(error);
    while let Some(next) = cause {
        let _ = write!(text, " <- {next} {next:?}");
        cause = next.source();
    }
    text
}

impl basecamp_sdk::Hooks for EndErrors {
    fn on_request_end(
        &self,
        _info: &basecamp_sdk::hooks::RequestInfo,
        result: &basecamp_sdk::hooks::RequestResult<'_>,
    ) {
        if let Some(error) = result.error {
            self.0.lock().unwrap().push(with_chain(error));
        }
    }
}

/// An executor whose failure renders the signed URL it was asked for.
struct FailsNamingTheUrl;

#[async_trait]
impl RequestExecutor for FailsNamingTheUrl {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        Err(ExecutorError::other(std::io::Error::other(format!(
            "connection reset fetching {}?sig=SECRET",
            request.url
        ))))
    }
}

#[tokio::test]
async fn a_download_hop_one_failure_carries_no_query_to_the_caller_or_the_hooks() {
    let log = Arc::new(EndErrors::default());
    let error = Client::builder(config())
        .executor(FailsNamingTheUrl)
        .hooks(log.clone())
        .build()
        .unwrap()
        .for_account("999")
        .download_url("https://3.basecampapi.com/999/blobs/abc/download/file.bin?sig=SECRET")
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Network);
    assert!(error.is_retryable());
    // Hop 1 keeps its projection (SPEC §13, §14): the executor's own error is not handed on.
    assert!(error.executor_error().is_none());
    assert!(std::error::Error::source(&error).is_none());
    let shown = with_chain(&error);
    assert!(!shown.contains("SECRET"), "{shown}");
    let ended = log.0.lock().unwrap().clone();
    assert_eq!(ended.len(), 1);
    assert!(!ended[0].contains("SECRET"), "{}", ended[0]);
}

#[tokio::test]
async fn a_download_hop_one_300_or_304_echoing_a_signed_url_does_not_show_it() {
    for status in [300, 304] {
        let body = r#"{"error":"moved to https://s.example.com/f?sig=SECRET","error_description":"https://s.example.com/f?sig=SECRET"}"#;
        let executor = AppExecutor::new(vec![Outcome::Status(
            status,
            vec![("Location", "https://s.example.com/f?sig=SECRET")],
            body,
        )]);
        let outcome = account_on(executor)
            .download_url("https://3.basecampapi.com/999/blobs/abc/download/file.bin")
            .await;
        if let Err(error) = outcome {
            let shown = with_chain(&error);
            assert!(!shown.contains("SECRET"), "{status}: {shown}");
        }
    }
}

#[tokio::test]
async fn cancellation_is_the_dropped_future() {
    let executor = AppExecutor::new(vec![Outcome::Hang]);
    let account = account_on(executor.clone());
    let outcome = tokio::time::timeout(Duration::from_millis(50), account.projects().get(1)).await;
    assert!(
        outcome.is_err(),
        "the call was still pending when it was dropped"
    );
    assert_eq!(executor.calls(), 1);
}

#[cfg(feature = "reqwest")]
mod over_the_wire {
    use super::*;
    use wiremock::matchers::{body_bytes, header, method, path};
    use wiremock::{Mock, MockServer, ResponseTemplate};

    #[tokio::test]
    async fn the_default_stack_never_retries_a_504_answering_only_if_cached() {
        let server = MockServer::start().await;
        Mock::given(method("GET"))
            .and(path("/999/projects/1.json"))
            .respond_with(ResponseTemplate::new(504))
            .mount(&server)
            .await;
        let account = support::account(&server)
            .with_request_options(RequestOptions::new().header("Cache-Control", "only-if-cached"));
        let error = account.projects().get(1).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::CacheMiss);
        assert_eq!(error.http_status(), Some(504));
        assert_eq!(server.received_requests().await.unwrap().len(), 1);
    }

    /// An app executor that only wraps the shipped one, as a logging layer would.
    struct Wraps(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for Wraps {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            self.0.execute(request).await
        }
    }

    #[tokio::test]
    async fn a_wrapped_default_executors_transport_failure_is_the_sdks_own_network_error() {
        let unanswering = support::unanswering_address().await;
        let on = Config::default()
            .with_base_url(format!("http://{}", unanswering.address))
            .with_max_retries(1);
        let inner = Client::builder(on.clone())
            .access_token("test-token")
            .build()
            .unwrap()
            .default_executor()
            .unwrap();
        let error = Client::builder(on)
            .executor(Wraps(inner))
            .build()
            .unwrap()
            .for_account("999")
            .projects()
            .get(1)
            .await
            .unwrap_err();
        // The default executor answers with the SDK's verdict, already mapped, so a wrapper
        // hands on that verdict, not a raw transport error (SPEC §13).
        assert_eq!(error.code(), ErrorCode::Network);
        assert!(error.is_retryable());
        assert!(error.executor_error().is_none());
        let source = std::error::Error::source(&error);
        assert!(
            source.is_none_or(|cause| !cause.is::<basecamp_sdk::Error>()),
            "{error:?}"
        );
    }

    #[tokio::test]
    async fn a_default_stack_call_starts_and_ends_its_operation_once_however_it_ends() {
        let server = MockServer::start().await;
        Mock::given(method("GET"))
            .and(path("/999/projects/1.json"))
            .respond_with(ResponseTemplate::new(200).set_body_string(PROJECT))
            .mount(&server)
            .await;
        Mock::given(method("GET"))
            .and(path("/999/projects/2.json"))
            .respond_with(ResponseTemplate::new(404))
            .mount(&server)
            .await;
        Mock::given(method("GET"))
            .and(path("/999/projects/4.json"))
            .respond_with(
                ResponseTemplate::new(200)
                    .set_body_string(PROJECT)
                    .set_delay(Duration::from_secs(30)),
            )
            .mount(&server)
            .await;
        let on = |base: String, log: Arc<HookLog>| {
            Client::builder(
                Config::default()
                    .with_base_url(base)
                    .with_max_retries(1)
                    .with_timeout(Duration::from_secs(60)),
            )
            .access_token("test-token")
            .hooks(log)
            .build()
            .unwrap()
            .for_account("999")
        };
        // A port held for the test that resets each connection unanswered, a transport error.
        let unanswering = support::unanswering_address().await;
        let closed = format!("http://{}", unanswering.address);
        for (case, base, id) in [
            ("success", server.uri(), 1),
            ("http error", server.uri(), 2),
            ("transport error", closed, 3),
            ("cancellation", server.uri(), 4),
        ] {
            let log = Arc::new(HookLog::default());
            let account = on(base, log.clone());
            let call =
                tokio::time::timeout(Duration::from_millis(500), account.projects().get(id)).await;
            assert_eq!(call.is_err(), case == "cancellation", "{case}");
            if case != "cancellation" {
                assert_eq!(call.unwrap().is_ok(), case == "success", "{case}");
            }
            assert_eq!(operation_events(&log), (1, 1), "{case}: {:?}", log.lines());
            assert_requests_pair(&log, case);
        }
    }

    #[tokio::test]
    async fn a_cancelled_default_stack_download_ends_its_request() {
        let server = MockServer::start().await;
        Mock::given(method("GET"))
            .and(path("/999/blobs/abc/download/file.bin"))
            .respond_with(
                ResponseTemplate::new(200)
                    .set_body_string("x")
                    .set_delay(Duration::from_secs(30)),
            )
            .mount(&server)
            .await;
        let log = Arc::new(HookLog::default());
        let account = Client::builder(Config::default().with_base_url(server.uri()))
            .access_token("test-token")
            .hooks(log.clone())
            .build()
            .unwrap()
            .for_account("999");
        let call = tokio::time::timeout(
            Duration::from_millis(500),
            account.download_url(&format!("{}/999/blobs/abc/download/file.bin", server.uri())),
        )
        .await;
        assert!(call.is_err());
        // A download reports its requests, not an operation (it never has).
        assert_eq!(log.lines(), ["req start 1", "req end 1 None usage"]);
    }

    #[tokio::test]
    async fn the_default_stack_refuses_a_cross_origin_next_link_with_the_error_executors_share() {
        let server = MockServer::start().await;
        Mock::given(method("GET"))
            .and(path("/999/projects.json"))
            .respond_with(
                ResponseTemplate::new(200)
                    .insert_header(
                        "Link",
                        "<https://cache.example.com/999/projects.json?page=2>; rel=\"next\"",
                    )
                    .set_body_string(format!("[{PROJECT}]")),
            )
            .mount(&server)
            .await;
        let account = support::account(&server);
        let first = account.projects().list(&Default::default()).await.unwrap();
        let error = account.collect_all(first, None).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
        assert_eq!(
            error.to_string(),
            cross_origin_link_error("https://cache.example.com/999/projects.json")
        );
        assert_eq!(server.received_requests().await.unwrap().len(), 1);
    }

    #[tokio::test]
    async fn a_body_that_cannot_be_opened_still_ends_the_request_it_started() {
        let server = MockServer::start().await;
        let log = Arc::new(HookLog::default());
        let missing = std::env::temp_dir().join(format!(
            "basecamp-sdk-missing-{}/upload.bin",
            std::process::id()
        ));
        let error = Client::builder(Config::default().with_base_url(server.uri()))
            .access_token("test-token")
            .hooks(log.clone())
            .build()
            .unwrap()
            .for_account("999")
            .attachments()
            .create_with_body(
                "upload.bin",
                RequestBody::file("application/octet-stream", &missing),
            )
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
        let requests: Vec<_> = log
            .lines()
            .into_iter()
            .filter(|line| line.starts_with("req "))
            .collect();
        assert_eq!(requests, ["req start 1", "req end 1 None usage"]);
        assert!(server.received_requests().await.unwrap().is_empty());
    }

    #[tokio::test]
    async fn the_default_stack_streams_a_file_upload_with_its_length_and_progress() {
        let server = MockServer::start().await;
        let content: Vec<u8> = (0..300_000_u32).map(|i| (i % 251) as u8).collect();
        Mock::given(method("POST"))
            .and(path("/999/attachments.json"))
            .and(header("content-type", "application/octet-stream"))
            .and(header("content-length", "300000"))
            .and(body_bytes(content.clone()))
            .respond_with(
                ResponseTemplate::new(200).set_body_string(r#"{"attachable_sgid":"sgid"}"#),
            )
            .expect(1)
            .mount(&server)
            .await;
        let dir = std::env::temp_dir().join(format!("basecamp-sdk-upload-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let file = dir.join("upload.bin");
        std::fs::write(&file, &content).unwrap();
        let last = Arc::new(Mutex::new(None));
        let seen = last.clone();
        let body = RequestBody::file("application/octet-stream", &file)
            .on_progress(move |sent, total| *seen.lock().unwrap() = Some((sent, total)));
        support::account(&server)
            .attachments()
            .create_with_body("upload.bin", body)
            .await
            .unwrap();
        assert_eq!(*last.lock().unwrap(), Some((300_000, Some(300_000))));
        std::fs::remove_file(&file).unwrap();
    }

    /// The transport-error port stays the test's own: no server a parallel test starts can be
    /// given it, so the failing request, with its credential, cannot reach one.
    #[tokio::test]
    async fn an_unanswering_address_keeps_its_port_and_answers_nothing() {
        let unanswering = support::unanswering_address().await;
        assert!(
            std::net::TcpListener::bind(unanswering.address).is_err(),
            "another socket was given the held port"
        );
        // The reset can land before the connect completes; that too is an unanswered
        // connection. Any other connect error is not.
        let mut stream = match tokio::net::TcpStream::connect(unanswering.address).await {
            Ok(stream) => stream,
            Err(error) if error.kind() == std::io::ErrorKind::ConnectionReset => return,
            Err(error) => panic!("connect failed: {error}"),
        };
        let mut answer = Vec::new();
        // Closed, or reset: either way at once, and with no byte of an answer.
        let _closed = tokio::time::timeout(
            Duration::from_secs(5),
            tokio::io::AsyncReadExt::read_to_end(&mut stream, &mut answer),
        )
        .await
        .expect("the connection was left open");
        assert!(answer.is_empty(), "the held port answered");
    }

    #[tokio::test]
    async fn a_download_sends_hop_one_through_the_executor_and_hop_two_bare() {
        let storage = MockServer::start().await;
        Mock::given(method("GET"))
            .and(path("/signed/file.bin"))
            .respond_with(ResponseTemplate::new(200).set_body_bytes(b"content".to_vec()))
            .expect(1)
            .mount(&storage)
            .await;
        let location = format!("{}/signed/file.bin?sig=abc", storage.uri());
        let executor = AppExecutor::new(vec![Outcome::Owned(
            302,
            vec![("Location", location)],
            String::new(),
        )]);
        let account = account_on(executor.clone());
        let result = account
            .download_url("https://3.basecampapi.com/999/blobs/abc/download/file.bin")
            .await
            .unwrap();
        assert_eq!(result.body.as_ref(), b"content");
        assert_eq!(executor.calls(), 1);
        let seen = executor.seen(0);
        assert!(seen.headers.get("authorization").is_none());
        assert!(seen.headers.get("accept").is_none());
        let sent = storage.received_requests().await.unwrap();
        assert!(sent[0].headers.get("authorization").is_none());
    }

    #[tokio::test]
    async fn a_download_the_executor_answered_directly_is_the_file() {
        let executor = AppExecutor::new(vec![Outcome::Status(
            200,
            vec![("Content-Type", "text/plain")],
            "direct",
        )]);
        let result = account_on(executor.clone())
            .download_url("https://3.basecampapi.com/999/blobs/abc/download/notes.txt")
            .await
            .unwrap();
        assert_eq!(result.body.as_ref(), b"direct");
        assert_eq!(result.filename, "notes.txt");
    }
}

#[cfg(all(feature = "executor-conformance", feature = "reqwest"))]
mod conformance {
    use super::*;
    use basecamp_sdk::executor_conformance;

    fn default_executor() -> basecamp_sdk::DefaultExecutor {
        Client::builder(config())
            .access_token("conformance-token")
            .build()
            .unwrap()
            .default_executor()
            .unwrap()
    }

    #[tokio::test]
    async fn the_default_executor_passes() {
        let report = executor_conformance::run(default_executor()).await;
        assert!(report.passed(), "{report}");
        let names: Vec<&str> = report.cases.iter().map(|case| case.name).collect();
        assert_eq!(
            names,
            [
                "sends-as-given",
                "statuses-pass-through",
                "non-idempotent-once",
                "write-redirect-not-followed",
                "cache-miss",
                "revalidation",
                "error-keeps-stored",
                "redirected-read-whole",
                "streaming-body",
                "cancellation",
                "read-your-writes",
                "fresh-after-store",
                "late-304",
                "errors-pass-through",
            ]
        );
    }

    // write-redirect-not-followed, error-keeps-stored, redirected-read-whole

    /// Follows every redirect the default executor returns, writes included, with the same
    /// method, headers and body: what a stack that hands back every hop does to a PUT.
    struct FollowsRedirects(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for FollowsRedirects {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let mut current = request;
            let mut answer = self.0.execute(current.clone()).await?;
            for _ in 0..5 {
                if !answer.status.is_redirection() {
                    break;
                }
                let Some(next) = answer
                    .headers
                    .get(basecamp_sdk::http::header::LOCATION)
                    .and_then(|value| value.to_str().ok())
                    .and_then(|location| current.url.join(location).ok())
                else {
                    break;
                };
                current.url = next;
                answer = self.0.execute(current.clone()).await?;
            }
            Ok(answer)
        }
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_follows_a_writes_redirect() {
        let report = executor_conformance::run(FollowsRedirects(default_executor())).await;
        let failures = &report.case("write-redirect-not-followed").unwrap().failures;
        for prefix in ["PUT answered 302", "POST answered 307", "client:"] {
            assert!(
                failures
                    .iter()
                    .any(|failure| failure.starts_with(prefix) && failure.contains("was followed")),
                "{prefix}: {report}"
            );
        }
    }

    /// Returns a write's 3xx as the SDK's own `api_error` carrying it, as a wrapped default
    /// stack's verdict would.
    struct RejectsWriteRedirects(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for RejectsWriteRedirects {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let write = request.method != basecamp_sdk::http::Method::GET;
            let answer = self.0.execute(request).await?;
            if write && answer.status.is_redirection() {
                return Err(basecamp_sdk::Error::from_response(
                    answer.status,
                    &answer.headers,
                    &answer.body,
                )
                .into());
            }
            Ok(answer)
        }
    }

    #[tokio::test]
    async fn an_executor_that_rejects_a_writes_redirect_with_the_sdks_api_error_passes() {
        let report = executor_conformance::run(RejectsWriteRedirects(default_executor())).await;
        assert!(
            report.case("write-redirect-not-followed").unwrap().passed(),
            "{report}"
        );
    }

    /// Answers the download's hop 1 with a redirect other than the one the server sent: a 302
    /// to another path ending in the file's, a 302 dropping the signed query, a 307 to the
    /// right one, or (`USERINFO`) a 302 to the right URL with userinfo added.
    struct RewritesHopOne(StatusCode, &'static str);

    const USERINFO: &str = "userinfo";

    #[async_trait]
    impl RequestExecutor for RewritesHopOne {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            if request.url.path() != "/download/hop1" {
                return default_executor().execute(request).await;
            }
            let location = if self.1 == USERINFO {
                let mut url = request.url.join("/download/file?sig=conformance").unwrap();
                url.set_username("user").unwrap();
                url.to_string()
            } else {
                self.1.to_string()
            };
            let mut headers = basecamp_sdk::http::HeaderMap::new();
            headers.insert(
                basecamp_sdk::http::header::LOCATION,
                HeaderValue::from_str(&location).unwrap(),
            );
            Ok(ExecutorResponse::new(self.0, headers, Bytes::new()))
        }
    }

    #[tokio::test]
    async fn the_suite_catches_a_hop_one_redirect_the_server_did_not_send() {
        for (status, location) in [
            (
                StatusCode::FOUND,
                "/elsewhere/download/file?sig=conformance",
            ),
            (StatusCode::FOUND, "/download/file"),
            (
                StatusCode::TEMPORARY_REDIRECT,
                "/download/file?sig=conformance",
            ),
        ] {
            let report = executor_conformance::run(RewritesHopOne(status, location)).await;
            let expected: Vec<String> = (1..=3)
                .map(|read| {
                    format!(
                        "read {read}: returned {} with Location {location}, not the redirect the server sent",
                        status.as_u16()
                    )
                })
                .collect();
            assert_eq!(
                report.case("redirected-read-whole").unwrap().failures,
                expected,
                "{report}"
            );
        }
        let report = executor_conformance::run(RewritesHopOne(StatusCode::FOUND, USERINFO)).await;
        let failures = &report.case("redirected-read-whole").unwrap().failures;
        assert_eq!(failures.len(), 3, "{report}");
        assert!(
            failures.iter().all(|failure| failure.contains("://user@")
                && failure.ends_with("not the redirect the server sent")),
            "{report}"
        );
    }

    /// What a [`StoringExecutor`] keeps of a GET's answer.
    #[derive(Clone, Copy, PartialEq)]
    enum Keeps {
        /// A 2xx or 3xx as the origin sent it, but its `Freshness` and `Fresh-After`; a 5xx,
        /// or a 2xx carrying `Freshness: stale`, leaves the entry (SPEC §13).
        WhatTheOriginSent,
        /// Wrong: a 2xx carrying `Freshness: stale` too, as any other.
        StaleAnswers,
        /// Wrong: a response's `Freshness` and `Fresh-After` with it, and a 304 answered
        /// with the stored ones rather than its own.
        FreshnessClaims,
        /// Wrong: what the origin sent, but a GET's 2xx handed back without its
        /// `Freshness` and `Fresh-After` too, so the caller never sees them.
        StripsAnswer,
        /// Wrong: whatever came back, a 5xx included.
        EveryStatus,
        /// Wrong: removes the entry on any status but a 2xx or 3xx.
        DropsOnError,
        /// Wrong: a 3xx as a 200 with the 3xx's (empty) body.
        RedirectsAs200,
        /// Wrong: a 2xx's JSON body re-encoded, the same fields in other bytes.
        Reencodes,
    }

    /// Whether, and how, a [`StoringExecutor`] revalidates what it stored.
    #[derive(Clone, Copy, PartialEq)]
    enum Validates {
        /// It answers from its store and sends no validator.
        Never,
        /// A GET that isn't cache-only, network-only included, for an entry stored with an
        /// `ETag` carries `If-None-Match` for it, and a
        /// bare 304 refreshes that entry only while it is still the one stored (SPEC §17
        /// step 2): otherwise it answers from the entry it validated and stores nothing.
        OnlyWhatItValidated,
        /// Wrong: a 304 stores the entry its request validated even when a newer one was
        /// stored since the request went out.
        Late304Unconditional,
    }

    /// How a [`StoringExecutor`] treats a GET carrying `Fresh-After` (SPEC §13 "Reads that
    /// carry `Fresh-After`").
    #[derive(Clone, Copy, PartialEq)]
    enum FreshAfterReads {
        /// As network-only: never answered from the store, revalidated and stored as any.
        NetworkOnly,
        /// Wrong, the bc3-ios bug: passed by the store, with no validator, and not stored.
        StepsAside,
        /// Wrong: it takes a read's policy from a value of its own on the call, never from
        /// the request's headers, so `Fresh-After` and `Cache-Control: no-cache` are lost on
        /// it and a read the suite sends with no such value is answered from a fresh entry.
        /// It still answers `only-if-cached` from the store or misses.
        FromStore,
    }

    /// The response headers that describe one exchange, which a store never keeps.
    const CLAIMS: [&str; 2] = ["freshness", "fresh-after"];

    /// `response` without its `Freshness` and `Fresh-After`.
    fn without_claims(response: &ExecutorResponse) -> ExecutorResponse {
        let mut kept = response.clone();
        for claim in CLAIMS {
            kept.headers.remove(claim);
        }
        kept
    }

    /// An app executor with a store of its own, keyed by URL, over the default executor,
    /// which follows no redirect. This SDK has no cache-policy value, so the policy is the
    /// request's `Cache-Control`: a GET carrying `only-if-cached` (cacheOnly) is answered
    /// from the store or misses; one carrying `no-cache` (networkOnly) goes to the origin;
    /// any other is answered from the store when it holds the URL. When it validates, a GET
    /// that isn't cache-only for an entry with an `ETag`, network-only included, is
    /// revalidated at the origin instead. A GET carrying `Fresh-After` is network-only. What
    /// it stores is its mode's.
    struct StoringExecutor {
        inner: basecamp_sdk::DefaultExecutor,
        keeps: Keeps,
        validates: Validates,
        fresh_after: FreshAfterReads,
        store: Mutex<std::collections::HashMap<String, ExecutorResponse>>,
        answered: Mutex<Vec<String>>,
        /// The path of each 304 it answered from its store, and whether that 304 came
        /// back after a newer entry was stored.
        revalidated: Mutex<Vec<(String, bool)>>,
    }

    impl StoringExecutor {
        fn new(keeps: Keeps) -> Arc<StoringExecutor> {
            StoringExecutor::validating(keeps, Validates::Never)
        }

        fn validating(keeps: Keeps, validates: Validates) -> Arc<StoringExecutor> {
            StoringExecutor::reading(keeps, validates, FreshAfterReads::NetworkOnly)
        }

        fn reading(
            keeps: Keeps,
            validates: Validates,
            fresh_after: FreshAfterReads,
        ) -> Arc<StoringExecutor> {
            Arc::new(StoringExecutor {
                inner: default_executor(),
                keeps,
                validates,
                fresh_after,
                store: Mutex::default(),
                answered: Mutex::default(),
                revalidated: Mutex::default(),
            })
        }

        /// The 304s for `path` it answered: all of them, and those that arrived late.
        fn revalidations(&self, path: &str) -> (usize, usize) {
            let revalidated = self.revalidated.lock().unwrap();
            let of_path = revalidated.iter().filter(|(seen, _)| seen == path);
            (
                of_path.clone().count(),
                of_path.filter(|(_, late)| *late).count(),
            )
        }

        /// Stores a GET's answer as its mode keeps it.
        fn keep(&self, key: String, answer: &ExecutorResponse) {
            let stale = answer
                .headers
                .get("freshness")
                .is_some_and(|value| value.as_bytes().eq_ignore_ascii_case(b"stale"));
            if !(stale && self.keeps != Keeps::StaleAnswers) {
                let status = answer.status;
                let kept = status.is_success() || status.is_redirection();
                let stored = if self.keeps == Keeps::FreshnessClaims {
                    answer.clone()
                } else {
                    without_claims(answer)
                };
                let mut store = self.store.lock().unwrap();
                match self.keeps {
                    Keeps::WhatTheOriginSent
                    | Keeps::StaleAnswers
                    | Keeps::FreshnessClaims
                    | Keeps::StripsAnswer => {
                        if kept {
                            store.insert(key, stored);
                        }
                    }
                    Keeps::EveryStatus => {
                        store.insert(key, stored);
                    }
                    Keeps::DropsOnError => {
                        if kept {
                            store.insert(key, stored);
                        } else {
                            store.remove(&key);
                        }
                    }
                    Keeps::Reencodes => {
                        if status.is_success() {
                            let value: serde_json::Value =
                                serde_json::from_slice(&answer.body).unwrap();
                            store.insert(
                                key,
                                ExecutorResponse::new(
                                    status,
                                    stored.headers,
                                    serde_json::to_vec_pretty(&value).unwrap(),
                                ),
                            );
                        }
                    }
                    Keeps::RedirectsAs200 => {
                        if status.is_success() {
                            store.insert(key, stored);
                        } else if status.is_redirection() {
                            store.insert(
                                key,
                                ExecutorResponse::new(StatusCode::OK, stored.headers, stored.body),
                            );
                        }
                    }
                }
            }
        }

        /// How many of the requests for `path` the store answered.
        fn store_answers(&self, path: &str) -> usize {
            self.answered
                .lock()
                .unwrap()
                .iter()
                .filter(|answered| *answered == path)
                .count()
        }
    }

    fn carries(request: &ExecutorRequest, directive: &str) -> bool {
        request
            .headers
            .get_all(basecamp_sdk::http::header::CACHE_CONTROL)
            .iter()
            .filter_map(|value| value.to_str().ok())
            .flat_map(|value| value.split(','))
            .any(|candidate| candidate.trim().eq_ignore_ascii_case(directive))
    }

    fn etag_of(response: &ExecutorResponse) -> Option<String> {
        response
            .headers
            .get("etag")
            .and_then(|value| value.to_str().ok())
            .map(str::to_string)
    }

    #[async_trait]
    impl RequestExecutor for StoringExecutor {
        async fn execute(
            &self,
            mut request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let get = request.method == basecamp_sdk::http::Method::GET;
            let fresh_after = get && request.headers.contains_key("fresh-after");
            if fresh_after && self.fresh_after == FreshAfterReads::StepsAside {
                return self.inner.execute(request).await;
            }
            let cache_only = carries(&request, "only-if-cached");
            let network_only = self.fresh_after != FreshAfterReads::FromStore
                && (carries(&request, "no-cache")
                    || (fresh_after && self.fresh_after == FreshAfterReads::NetworkOnly));
            let key = request.url.to_string();
            let path = request.url.path().to_string();
            let mut prior = None;
            let hit = if get {
                self.store.lock().unwrap().get(&key).cloned()
            } else {
                None
            };
            match hit {
                // A validating store revalidates an entry with an ETag, a network-only read
                // included: it still sends its validator.
                Some(hit)
                    if !cache_only
                        && self.validates != Validates::Never
                        && etag_of(&hit).is_some() =>
                {
                    prior = Some(hit);
                }
                Some(hit) if !network_only => {
                    self.answered.lock().unwrap().push(path);
                    return Ok(hit);
                }
                None if get && cache_only => return Err(ExecutorError::CacheMiss),
                _ => {}
            }
            let sent = prior.as_ref().and_then(etag_of);
            if let Some(etag) = &sent {
                request
                    .headers
                    .insert("if-none-match", HeaderValue::from_str(etag).unwrap());
            }
            let answer = self.inner.execute(request).await?;
            if let (Some(prior), Some(sent)) = (prior, sent)
                && answer.status == StatusCode::NOT_MODIFIED
            {
                let mut store = self.store.lock().unwrap();
                let current = store.get(&key).and_then(etag_of) == Some(sent);
                self.revalidated.lock().unwrap().push((path, !current));
                if current || self.validates == Validates::Late304Unconditional {
                    store.insert(key, prior.clone());
                }
                if self.keeps == Keeps::FreshnessClaims {
                    return Ok(prior);
                }
                // The 304's own claims, never the stored response's (it keeps none).
                let mut answered = prior;
                for claim in CLAIMS {
                    for value in answer.headers.get_all(claim) {
                        answered.headers.append(claim, value.clone());
                    }
                }
                return Ok(answered);
            }
            if get {
                self.keep(key, &answer);
            }
            if get && self.keeps == Keeps::StripsAnswer && answer.status.is_success() {
                return Ok(without_claims(&answer));
            }
            Ok(answer)
        }
    }

    const STORED_PATH: &str = "/1/projects/9.json";

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_stores_a_stale_answer() {
        let report = executor_conformance::run(StoringExecutor::new(Keeps::StaleAnswers)).await;
        assert_eq!(failing(&report), ["read-your-writes"], "{report}");
        assert_eq!(
            report.case("read-your-writes").unwrap().failures,
            [
                "a cache-only read after the stale answer was answered: the executor stored a 2xx carrying Freshness: stale"
            ],
            "{report}"
        );
    }

    /// The cases a report failed, in its order.
    fn failing(report: &executor_conformance::Report) -> Vec<&'static str> {
        report
            .cases
            .iter()
            .filter(|case| !case.passed())
            .map(|case| case.name)
            .collect()
    }

    #[tokio::test]
    async fn a_storing_executor_passes_from_its_store() {
        let executor = StoringExecutor::new(Keeps::WhatTheOriginSent);
        let report = executor_conformance::run(executor.clone()).await;
        assert!(report.passed(), "{report}");
        for name in [
            "write-redirect-not-followed",
            "error-keeps-stored",
            "redirected-read-whole",
        ] {
            assert!(report.case(name).unwrap().passed(), "{name}: {report}");
        }
        assert_eq!(
            executor.store_answers(STORED_PATH),
            3,
            "the cache-only reads came from the store: {report}"
        );
        assert_eq!(
            executor.store_answers("/download/hop1"),
            2,
            "reads 2 and 3 were the stored 302: {report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_stores_a_5xx() {
        let report = executor_conformance::run(StoringExecutor::new(Keeps::EveryStatus)).await;
        assert_eq!(
            report.case("error-keeps-stored").unwrap().failures,
            [
                "503: the cache-only read after it surfaced api_error (HTTP 503): the 503 replaced the stored copy",
                "500: the cache-only read after it surfaced api_error (HTTP 500): the 500 replaced the stored copy",
            ],
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_drops_its_entry_on_a_5xx() {
        let report = executor_conformance::run(StoringExecutor::new(Keeps::DropsOnError)).await;
        assert_eq!(
            report.case("error-keeps-stored").unwrap().failures,
            [
                "503: the cache-only read after it missed: the 503 removed the stored copy, which a 5xx leaves alone",
                "500: the cache-only read after it missed: the 500 removed the stored copy, which a 5xx leaves alone",
            ],
            "{report}"
        );
    }

    const LATE_PATH: &str = "/late-304/plain.json";

    #[tokio::test]
    async fn a_store_that_refreshes_only_the_entry_its_304_validated_passes_late_304() {
        let executor =
            StoringExecutor::validating(Keeps::WhatTheOriginSent, Validates::OnlyWhatItValidated);
        let report = executor_conformance::run(executor.clone()).await;
        assert!(report.passed(), "{report}");
        // It reached the late 304: read A's, the one 304 for the path, arrived after B
        // stored version 2.
        assert_eq!(executor.revalidations(LATE_PATH), (1, 1), "{report}");
    }

    #[tokio::test]
    async fn the_suite_catches_a_store_that_writes_a_late_304s_refresh_over_the_newer_entry() {
        let executor =
            StoringExecutor::validating(Keeps::WhatTheOriginSent, Validates::Late304Unconditional);
        let report = executor_conformance::run(executor.clone()).await;
        assert_eq!(failing(&report), ["late-304"], "{report}");
        assert_eq!(
            report.case("late-304").unwrap().failures,
            [
                "outside a walk: after a 304 for version 1 arrived late, the cache-only read answered version 1, not version 2"
            ],
            "{report}"
        );
        assert_eq!(executor.revalidations(LATE_PATH), (1, 1), "{report}");
    }

    /// Sends one late-304 read at a time, each under a short timeout of its own, over a
    /// storing executor: a client with one connection and a short read timeout. Held, read
    /// A times out while B waits behind it; B then stores version 2 before the release.
    struct OneLateReadAtATime {
        inner: Arc<StoringExecutor>,
        connection: tokio::sync::Mutex<()>,
    }

    #[async_trait]
    impl RequestExecutor for OneLateReadAtATime {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            if !request.url.path().starts_with("/late-304/") {
                return self.inner.execute(request).await;
            }
            let _connection = self.connection.lock().await;
            tokio::time::timeout(Duration::from_secs(1), self.inner.execute(request))
                .await
                .unwrap_or(Err(ExecutorError::Timeout))
        }
    }

    #[tokio::test]
    async fn an_executor_whose_held_read_times_out_before_the_release_passes_late_304() {
        let inner =
            StoringExecutor::validating(Keeps::WhatTheOriginSent, Validates::Late304Unconditional);
        let executor = OneLateReadAtATime {
            inner: inner.clone(),
            connection: tokio::sync::Mutex::new(()),
        };
        let report = executor_conformance::run(executor).await;
        assert!(report.case("late-304").unwrap().passed(), "{report}");
        // A gave up before the release: no 304 ever reached it, so even the store that
        // writes a late 304's refresh back unconditionally had none to write.
        assert_eq!(inner.revalidations(LATE_PATH), (0, 0), "{report}");
        // B ran once A had given up, and stored version 2: the case got past B.
        assert_eq!(
            inner.store_answers(LATE_PATH),
            2,
            "the cache-only reads after the first read and after B: {report}"
        );
    }

    #[tokio::test]
    async fn a_store_that_sends_no_validators_passes_late_304() {
        let executor = StoringExecutor::new(Keeps::WhatTheOriginSent);
        let report = executor_conformance::run(executor.clone()).await;
        assert!(report.case("late-304").unwrap().passed(), "{report}");
        // Network-only, read A went to the origin with no validator and came back with
        // version 1: no 304 came back, late or otherwise. Only the cache-only read after the
        // first read came from the store.
        assert_eq!(executor.store_answers(LATE_PATH), 1, "{report}");
        assert_eq!(executor.revalidations(LATE_PATH), (0, 0), "{report}");
    }

    // fresh-after-store

    const FRESH_AFTER_STORE_PATH: &str = "/fresh-after-store/plain.json";

    #[tokio::test]
    async fn a_store_that_reads_fresh_after_as_network_only_and_keeps_no_claim_passes() {
        for validates in [Validates::Never, Validates::OnlyWhatItValidated] {
            let executor = StoringExecutor::validating(Keeps::WhatTheOriginSent, validates);
            let report = executor_conformance::run(executor.clone()).await;
            assert!(report.passed(), "{report}");
            // The cache-only reads of steps 3 and 5 came from the store, and nothing else.
            assert_eq!(
                executor.store_answers(FRESH_AFTER_STORE_PATH),
                2,
                "{report}"
            );
        }
        // Validating, it reached both 304s: the network-only read's, and step 6's for the
        // version step 4 stored.
        let executor =
            StoringExecutor::validating(Keeps::WhatTheOriginSent, Validates::OnlyWhatItValidated);
        let report = executor_conformance::run(executor.clone()).await;
        assert_eq!(
            executor.revalidations(FRESH_AFTER_STORE_PATH),
            (2, 0),
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_a_store_that_steps_aside_for_a_read_carrying_fresh_after() {
        let executor = StoringExecutor::reading(
            Keeps::WhatTheOriginSent,
            Validates::OnlyWhatItValidated,
            FreshAfterReads::StepsAside,
        );
        let report = executor_conformance::run(executor).await;
        assert_eq!(failing(&report), ["fresh-after-store"], "{report}");
        assert_eq!(
            report.case("fresh-after-store").unwrap().failures,
            [
                "step 4: a GET carrying Fresh-After reached the server without If-None-Match for ETag 1, though the network-only read sent it: a store must still revalidate such a read, not step aside",
                "step 5: the cache-only read after a GET carrying Fresh-After was answered version 2 answered version 1: a store must store that read's 2xx, not step aside for it",
                "step 6: a GET carrying Fresh-After and Cache-Control: no-cache reached the server without If-None-Match for ETag 2: the store did not hold step 4's 200",
            ],
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_a_store_that_keeps_freshness_and_fresh_after() {
        let executor =
            StoringExecutor::validating(Keeps::FreshnessClaims, Validates::OnlyWhatItValidated);
        let report = executor_conformance::run(executor).await;
        assert_eq!(failing(&report), ["fresh-after-store"], "{report}");
        assert_eq!(
            report.case("fresh-after-store").unwrap().failures,
            [
                "step 5: the cache-only read carried Freshness and Fresh-After: a store must keep neither Freshness nor Fresh-After",
                "step 6: a GET carrying Fresh-After, answered by a 304 with no freshness claim, came back carrying Freshness and Fresh-After: a store must answer a 304 with the 304's Freshness and Fresh-After, never the stored response's",
            ],
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_a_store_that_hands_back_its_200_without_the_freshness_claims() {
        let executor =
            StoringExecutor::validating(Keeps::StripsAnswer, Validates::OnlyWhatItValidated);
        let report = executor_conformance::run(executor).await;
        assert_eq!(failing(&report), ["fresh-after-store"], "{report}");
        assert_eq!(
            report.case("fresh-after-store").unwrap().failures,
            [
                "step 4: a GET carrying Fresh-After, answered 200 with Freshness and Fresh-After, came back without Freshness and Fresh-After: the executor returns the server's 200 with both headers, which the SDK captures and confirms from"
            ],
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_a_store_that_answers_a_read_carrying_fresh_after_from_a_fresh_entry()
    {
        let executor = StoringExecutor::reading(
            Keeps::WhatTheOriginSent,
            Validates::Never,
            FreshAfterReads::FromStore,
        );
        let report = executor_conformance::run(executor).await;
        // This SDK has no cache-policy value: a request's policy is its Cache-Control. A
        // store that ignores it answers error-keeps-stored's network-only reads from storage
        // too, so it fails that case as well.
        assert_eq!(
            failing(&report),
            ["error-keeps-stored", "fresh-after-store"],
            "{report}"
        );
        assert_eq!(
            report.case("fresh-after-store").unwrap().failures,
            [
                "step 4: a GET carrying Fresh-After and Cache-Control: no-cache answered version 1 without reaching the server: a store answered it from a copy that predates the write; it must go to the origin"
            ],
            "{report}"
        );
    }

    /// The waits between a slow-retrying executor's attempts: a read-retry policy like Ktor's
    /// `HttpRequestRetry` (three retries at 1, 2 and 4 s plus jitter), scaled down.
    const RETRY_WAITS: [Duration; 3] = [
        Duration::from_millis(50),
        Duration::from_millis(100),
        Duration::from_millis(200),
    ];

    /// An app executor with a read-retry policy of its own (SPEC §13 rule 2) over a storing
    /// one: an idempotent request answered 5xx goes again, up to three more times, after a
    /// real wait. It counts each attempt by path. Each attempt caps the default stack under
    /// the store at one send, so these retries are the only ones and each attempt that passes
    /// the store reaches the origin once.
    struct SlowlyRetries {
        inner: Arc<StoringExecutor>,
        attempts: Mutex<std::collections::HashMap<String, usize>>,
    }

    impl SlowlyRetries {
        fn new(keeps: Keeps) -> Arc<SlowlyRetries> {
            Arc::new(SlowlyRetries {
                inner: StoringExecutor::new(keeps),
                attempts: Mutex::default(),
            })
        }

        /// How many of the attempts for `path` went past the store to the origin.
        fn sent(&self, path: &str) -> usize {
            let attempts = self.attempts.lock().unwrap().get(path).copied();
            attempts.unwrap_or_default() - self.inner.store_answers(path)
        }
    }

    #[async_trait]
    impl RequestExecutor for SlowlyRetries {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let mut waits = RETRY_WAITS.iter();
            loop {
                *self
                    .attempts
                    .lock()
                    .unwrap()
                    .entry(request.url.path().to_string())
                    .or_default() += 1;
                let mut once = request.retry_policy();
                once.max_attempts = 1;
                let answer = self
                    .inner
                    .execute(request.clone().with_retry_policy(once))
                    .await?;
                match waits.next() {
                    Some(wait) if request.idempotent && answer.status.is_server_error() => {
                        tokio::time::sleep(*wait).await;
                    }
                    _ => return Ok(answer),
                }
            }
        }
    }

    #[tokio::test]
    async fn a_storing_executor_that_retries_its_5xx_reads_slowly_still_passes() {
        let bare = executor_conformance::run(StoringExecutor::new(Keeps::WhatTheOriginSent)).await;
        let executor = SlowlyRetries::new(Keeps::WhatTheOriginSent);
        let report = executor_conformance::run(executor.clone()).await;
        // Every case comes out as it does bare: the retried client reads of
        // statuses-pass-through and non-idempotent-once included.
        assert_eq!(report.cases.len(), bare.cases.len(), "{report}");
        for case in &bare.cases {
            assert_eq!(
                report.case(case.name).unwrap().failures,
                case.failures,
                "{}: {report}",
                case.name
            );
        }
        for name in [
            "statuses-pass-through",
            "non-idempotent-once",
            "error-keeps-stored",
        ] {
            assert!(report.case(name).unwrap().passed(), "{name}: {report}");
        }
        assert_eq!(
            executor.inner.store_answers(STORED_PATH),
            3,
            "the cache-only reads came from the store: {report}"
        );
        assert_eq!(
            executor.sent(STORED_PATH),
            9,
            "the first read once, then the 503 and the 500 four times each: {report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_a_wrong_store_behind_a_slow_retry_as_it_does_bare() {
        for keeps in [Keeps::EveryStatus, Keeps::DropsOnError] {
            let bare = executor_conformance::run(StoringExecutor::new(keeps)).await;
            let retried = executor_conformance::run(SlowlyRetries::new(keeps)).await;
            let failures = |report: &executor_conformance::Report| {
                report.case("error-keeps-stored").unwrap().failures.clone()
            };
            assert!(!failures(&bare).is_empty(), "{bare}");
            assert_eq!(failures(&retried), failures(&bare), "{retried}");
        }
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_stores_other_bytes_than_the_origin_sent() {
        let report = executor_conformance::run(StoringExecutor::new(Keeps::Reencodes)).await;
        let other = "as Stored, but not byte for byte the body the server sent";
        assert_eq!(
            report.case("error-keeps-stored").unwrap().failures,
            [
                format!("the cache-only read after the first read came back {other}"),
                format!("503: the cache-only read after it came back {other}, not the stored copy"),
                format!("500: the cache-only read after it came back {other}, not the stored copy"),
            ],
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_keeps_a_redirect_as_an_empty_200() {
        let report = executor_conformance::run(StoringExecutor::new(Keeps::RedirectsAs200)).await;
        assert_eq!(
            report.case("redirected-read-whole").unwrap().failures,
            [
                "read 2: returned 200 with 0 bytes that are not the file; a redirect's empty body kept as a 200 is handed to the caller as the file",
                "read 3: returned 200 with 0 bytes that are not the file; a redirect's empty body kept as a 200 is handed to the caller as the file",
            ],
            "{report}"
        );
    }

    /// Retries every 503, the idempotent flag ignored.
    struct RetriesWrites(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for RetriesWrites {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let first = self.0.execute(request.clone()).await?;
            if first.status == StatusCode::SERVICE_UNAVAILABLE {
                return self.0.execute(request).await;
            }
            Ok(first)
        }
    }

    /// Turns a 404 into an error instead of answering it.
    struct ThrowsOn404(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for ThrowsOn404 {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let answer = self.0.execute(request).await?;
            if answer.status == StatusCode::NOT_FOUND {
                return Err(ExecutorError::other(std::io::Error::other("not found")));
            }
            Ok(answer)
        }
    }

    /// Drops a stream body and reports no progress.
    struct DropsStreams(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for DropsStreams {
        async fn execute(
            &self,
            mut request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            if request
                .body
                .as_ref()
                .is_some_and(|body| body.as_bytes().is_none())
            {
                request.body = Some(RequestBody::bytes("application/octet-stream", Bytes::new()));
            }
            self.0.execute(request).await
        }
    }

    /// Appends a second User-Agent to the SDK's, as an interceptor stack might.
    struct AppendsUserAgent(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for AppendsUserAgent {
        async fn execute(
            &self,
            mut request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            request.headers.append(
                basecamp_sdk::http::header::USER_AGENT,
                HeaderValue::from_static("app-stack/1.0"),
            );
            self.0.execute(request).await
        }
    }

    /// Folds the app's User-Agent and the SDK's onto one line, comma-joined, as a stack that
    /// merges repeated headers would; or, with `comment`, names the app with a comment that
    /// holds a comma, which is one product list and not a joined one.
    struct FoldsUserAgent {
        inner: basecamp_sdk::DefaultExecutor,
        value: &'static str,
    }

    #[async_trait]
    impl RequestExecutor for FoldsUserAgent {
        async fn execute(
            &self,
            mut request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let sdk = request.headers[basecamp_sdk::http::header::USER_AGENT]
                .to_str()
                .unwrap()
                .to_string();
            request.headers.insert(
                basecamp_sdk::http::header::USER_AGENT,
                HeaderValue::from_str(&format!("{} {sdk}", self.value)).unwrap(),
            );
            self.inner.execute(request).await
        }
    }

    #[tokio::test]
    async fn the_suite_catches_two_user_agents_folded_onto_one_line_but_not_a_comment() {
        let folded = FoldsUserAgent {
            inner: default_executor(),
            value: "App/1.0,",
        };
        let report = executor_conformance::run(folded).await;
        let case = report.case("sends-as-given").unwrap();
        assert!(!case.passed(), "{report}");
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("joined list")),
            "{report}"
        );
        let commented = FoldsUserAgent {
            inner: default_executor(),
            value: "App/1.0 (iPhone; iOS 17, build 3)",
        };
        let report = executor_conformance::run(commented).await;
        assert!(report.case("sends-as-given").unwrap().passed(), "{report}");
    }

    #[tokio::test]
    async fn the_suite_reads_an_escaped_parenthesis_in_a_comment_as_text() {
        // An escaped ")" does not close the comment, so its comma is still text.
        let escaped_close = FoldsUserAgent {
            inner: default_executor(),
            value: r"App/1.0 (a \) , b)",
        };
        let report = executor_conformance::run(escaped_close).await;
        assert!(report.case("sends-as-given").unwrap().passed(), "{report}");
        // An escaped "(" opens nothing, so the comma after the comment joins a list.
        let escaped_open = FoldsUserAgent {
            inner: default_executor(),
            value: r"App/1.0 (a \() , Other/2.0",
        };
        let report = executor_conformance::run(escaped_open).await;
        let case = report.case("sends-as-given").unwrap();
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("joined list")),
            "{report}"
        );
    }

    /// Sends an empty User-Agent in place of the SDK's.
    struct BlanksUserAgent(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for BlanksUserAgent {
        async fn execute(
            &self,
            mut request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            request.headers.insert(
                basecamp_sdk::http::header::USER_AGENT,
                HeaderValue::from_static(""),
            );
            self.0.execute(request).await
        }
    }

    #[tokio::test]
    async fn the_suite_catches_an_empty_user_agent() {
        let report = executor_conformance::run(BlanksUserAgent(default_executor())).await;
        let case = report.case("sends-as-given").unwrap();
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("User-Agent arrived empty")),
            "{report}"
        );
    }

    /// Replaces the SDK's User-Agent with the app's own, appending the SDK's token, as
    /// SPEC §13 recommends. Declares no upload progress (the trait's default).
    struct ReplacesUserAgent(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for ReplacesUserAgent {
        async fn execute(
            &self,
            mut request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let sdk = request.headers[basecamp_sdk::http::header::USER_AGENT]
                .to_str()
                .unwrap()
                .to_string();
            request.headers.insert(
                basecamp_sdk::http::header::USER_AGENT,
                HeaderValue::from_str(&format!("ExampleApp/5.0 {sdk}")).unwrap(),
            );
            self.0.execute(request).await
        }
    }

    #[tokio::test]
    async fn an_executor_that_replaces_the_user_agent_and_declares_no_progress_passes() {
        let executor = ReplacesUserAgent(default_executor());
        assert!(!executor.supports_upload_progress());
        let report = executor_conformance::run(executor).await;
        assert!(report.passed(), "{report}");
    }

    /// Sends If-None-Match for what it stored, as a caching stack would; with `resolve`,
    /// answers the 304 with the stored 200, and with `mark` marks what it answers the 304
    /// with as a revalidation.
    struct Revalidates {
        inner: basecamp_sdk::DefaultExecutor,
        resolve: bool,
        mark: bool,
        stored: Mutex<std::collections::HashMap<String, (String, ExecutorResponse)>>,
        /// The path of each answer it marked.
        flagged: Mutex<Vec<String>>,
    }

    impl Revalidates {
        fn new(resolve: bool, mark: bool) -> Revalidates {
            Revalidates {
                inner: default_executor(),
                resolve,
                mark,
                stored: Mutex::default(),
                flagged: Mutex::default(),
            }
        }

        /// How many answers it marked, outside fresh-after-store, whose network-only
        /// read and last read are 304s too.
        fn flagged(&self) -> usize {
            self.flagged
                .lock()
                .unwrap()
                .iter()
                .filter(|path| !path.starts_with("/fresh-after-store/"))
                .count()
        }
    }

    #[async_trait]
    impl RequestExecutor for Revalidates {
        async fn execute(
            &self,
            mut request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let key = request.url.to_string();
            let path = request.url.path().to_string();
            let stored = self.stored.lock().unwrap().get(&key).cloned();
            if let Some((etag, _)) = &stored {
                request
                    .headers
                    .insert("if-none-match", HeaderValue::from_str(etag).unwrap());
            }
            let answer = self.inner.execute(request).await?;
            if answer.status == StatusCode::NOT_MODIFIED {
                // A 304 to a request it sent no validator for is the origin's own answer.
                let revalidated = stored.is_some();
                let answer = match (self.resolve, stored) {
                    (true, Some((_, response))) => response,
                    _ => answer,
                };
                return Ok(if self.mark && revalidated {
                    self.flagged.lock().unwrap().push(path);
                    answer.with_not_modified()
                } else {
                    answer
                });
            }
            if let Some(etag) = answer.headers.get("etag") {
                let etag = etag.to_str().unwrap().to_string();
                self.stored
                    .lock()
                    .unwrap()
                    .insert(key, (etag, answer.clone()));
            }
            Ok(answer)
        }
    }

    #[tokio::test]
    async fn revalidation_passes_a_pass_through_executor_and_one_that_resolves_its_304() {
        let report = executor_conformance::run(ReplacesUserAgent(default_executor())).await;
        assert!(report.case("revalidation").unwrap().passed(), "{report}");
        // The flag is never required: one that resolves its 304s and never marks them passes.
        let unmarked = Arc::new(Revalidates::new(true, false));
        let report = executor_conformance::run(unmarked.clone()).await;
        assert!(report.case("revalidation").unwrap().passed(), "{report}");
        assert_eq!(unmarked.flagged(), 0);
        let marked = Arc::new(Revalidates::new(true, true));
        let report = executor_conformance::run(marked.clone()).await;
        assert!(report.case("revalidation").unwrap().passed(), "{report}");
        // The second client read and the second probe were each a 304 it answered, flagged.
        assert_eq!(marked.flagged(), 2);
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_marks_the_304_it_hands_back() {
        let report = executor_conformance::run(Revalidates::new(false, true)).await;
        let case = report.case("revalidation").unwrap();
        assert!(!case.passed(), "{report}");
        assert!(
            case.failures.iter().any(|failure| failure
                .contains("came back as 304 Not Modified rather than the stored 200")),
            "{report}"
        );
    }

    /// Marks every 2xx GET as a revalidation, whatever the origin answered.
    struct MarksFresh200s(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for MarksFresh200s {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let get = request.method == basecamp_sdk::http::Method::GET;
            let answer = self.0.execute(request).await?;
            Ok(if get && answer.status.is_success() {
                answer.with_not_modified()
            } else {
                answer
            })
        }
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_marks_a_fresh_200_not_modified() {
        let report = executor_conformance::run(MarksFresh200s(default_executor())).await;
        let case = report.case("revalidation").unwrap();
        assert!(!case.passed(), "{report}");
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("without If-None-Match")),
            "{report}"
        );
    }

    /// Answers a stored GET from its cache without asking the origin, and marks it.
    struct MarksCacheHits {
        inner: basecamp_sdk::DefaultExecutor,
        stored: Mutex<std::collections::HashMap<String, ExecutorResponse>>,
    }

    #[async_trait]
    impl RequestExecutor for MarksCacheHits {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let key = request.url.to_string();
            let stored = self.stored.lock().unwrap().get(&key).cloned();
            if let Some(response) = stored {
                return Ok(response.with_not_modified());
            }
            let answer = self.inner.execute(request).await?;
            if answer.status.is_success() {
                self.stored.lock().unwrap().insert(key, answer.clone());
            }
            Ok(answer)
        }
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_marks_a_response_it_never_revalidated() {
        let executor = MarksCacheHits {
            inner: default_executor(),
            stored: Mutex::default(),
        };
        let report = executor_conformance::run(executor).await;
        let case = report.case("revalidation").unwrap();
        assert!(!case.passed(), "{report}");
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("no request reached the server")),
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_hands_back_a_raw_304() {
        let report = executor_conformance::run(Revalidates::new(false, false)).await;
        let case = report.case("revalidation").unwrap();
        assert!(!case.passed(), "{report}");
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("api_error (HTTP Some(304))")),
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_appends_a_second_user_agent() {
        let report = executor_conformance::run(AppendsUserAgent(default_executor())).await;
        let case = report.case("sends-as-given").unwrap();
        assert!(!case.passed(), "{report}");
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("User-Agent arrived 2 times")),
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_retries_a_non_idempotent_503() {
        let report = executor_conformance::run(RetriesWrites(default_executor())).await;
        assert!(
            !report.case("non-idempotent-once").unwrap().passed(),
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_throws_on_404() {
        let report = executor_conformance::run(ThrowsOn404(default_executor())).await;
        assert!(
            !report.case("statuses-pass-through").unwrap().passed(),
            "{report}"
        );
        assert!(report.case("sends-as-given").unwrap().passed(), "{report}");
    }

    /// Sends a cache-only request again when the first answer is a 504.
    struct ResendsOn504(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for ResendsOn504 {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let first = self.0.execute(request.clone()).await?;
            if first.status == StatusCode::GATEWAY_TIMEOUT {
                return self.0.execute(request).await;
            }
            Ok(first)
        }
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_resends_a_cache_only_miss() {
        let report = executor_conformance::run(ResendsOn504(default_executor())).await;
        let case = report.case("cache-miss").unwrap();
        assert!(!case.passed(), "{report}");
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("reached the origin 2 times")),
            "{report}"
        );
    }

    /// Drops the request's Cache-Control on the way out.
    struct StripsCacheControl(basecamp_sdk::DefaultExecutor);

    #[async_trait]
    impl RequestExecutor for StripsCacheControl {
        async fn execute(
            &self,
            mut request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            request
                .headers
                .remove(basecamp_sdk::http::header::CACHE_CONTROL);
            self.0.execute(request).await
        }
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_drops_only_if_cached() {
        let report = executor_conformance::run(StripsCacheControl(default_executor())).await;
        let case = report.case("cache-miss").unwrap();
        assert!(!case.passed(), "{report}");
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("without only-if-cached")),
            "{report}"
        );
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_drops_a_stream_body() {
        let report = executor_conformance::run(DropsStreams(default_executor())).await;
        assert!(!report.case("streaming-body").unwrap().passed(), "{report}");
    }

    /// Hedges the cancellation case's held GET: starts two sends of it together and, when
    /// the call is dropped, abandons only the first, leaving the second running detached.
    /// The abandoned send ends [`CANCEL_LAG`] after the drop, so both sends have reached the
    /// server before either closes, whichever the scheduler started first: arrivals then
    /// outnumber closes on every run, not only when the detached copy happens to arrive
    /// first. Only the held project paths are hedged, so every other case sees one send.
    struct HedgesHeldGet {
        inner: Arc<basecamp_sdk::DefaultExecutor>,
        detached: Mutex<Vec<tokio::task::JoinHandle<()>>>,
    }

    /// How long the abandoned send outlives the dropped call: well inside the cancellation
    /// case's wait for every held exchange to close.
    const CANCEL_LAG: Duration = Duration::from_millis(500);

    /// Held in the hedged call's future: dropping the call, which is how Rust cancels it,
    /// ends the abandoned send [`CANCEL_LAG`] later. Disarmed once the send finishes on its
    /// own.
    struct AbortAfterLag(Option<tokio::task::AbortHandle>);

    impl Drop for AbortAfterLag {
        fn drop(&mut self) {
            if let Some(send) = self.0.take() {
                tokio::spawn(async move {
                    tokio::time::sleep(CANCEL_LAG).await;
                    send.abort();
                });
            }
        }
    }

    #[async_trait]
    impl RequestExecutor for HedgesHeldGet {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            if !(request.method == basecamp_sdk::http::Method::GET
                && request.url.path().starts_with("/999/projects/400"))
            {
                return self.inner.execute(request).await;
            }
            let (inner, hedge) = (self.inner.clone(), request.clone());
            self.detached.lock().unwrap().push(tokio::spawn(async move {
                let _ = inner.execute(hedge).await;
            }));
            let inner = self.inner.clone();
            let send = tokio::spawn(async move { inner.execute(request).await });
            let mut guard = AbortAfterLag(Some(send.abort_handle()));
            let outcome = send.await.unwrap();
            guard.0 = None;
            outcome
        }
    }

    /// Every held exchange must close, not just one: an executor that abandons one send of
    /// two and leaves the other open at the server fails cancellation, and only
    /// cancellation.
    #[tokio::test]
    async fn the_suite_catches_an_executor_that_leaves_a_hedged_send_open() {
        let executor = Arc::new(HedgesHeldGet {
            inner: Arc::new(default_executor()),
            detached: Mutex::new(Vec::new()),
        });
        let report = executor_conformance::run(executor.clone()).await;
        let failing: Vec<&str> = report
            .cases
            .iter()
            .filter(|case| !case.passed())
            .map(|case| case.name)
            .collect();
        assert_eq!(failing, ["cancellation"], "{report}");
        let failures = &report.case("cancellation").unwrap().failures;
        assert!(
            failures
                .iter()
                .any(|failure| failure == "executor: dropping the call left the request open"),
            "{report}"
        );
        // The held reply outlives the run: reap the detached sends rather than leave them
        // to the runtime.
        let detached: Vec<_> = executor.detached.lock().unwrap().drain(..).collect();
        for send in detached {
            send.abort();
            let _ = send.await;
        }
    }

    /// Sends a streamed body twice, reopening it, and answers with the first send's
    /// response: the mistake streaming-body's send count is there to catch.
    struct StreamsTwice<E>(E);

    #[async_trait]
    impl<E: RequestExecutor> RequestExecutor for StreamsTwice<E> {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let streamed = request
                .body
                .as_ref()
                .is_some_and(|body| body.as_bytes().is_none() && body.path().is_none());
            let first = self.0.execute(request.clone()).await;
            if streamed {
                let _ = self.0.execute(request).await;
            }
            first
        }
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_uploads_a_stream_twice() {
        let report = executor_conformance::run(StreamsTwice(default_executor())).await;
        let case = report.case("streaming-body").unwrap();
        assert!(
            case.failures
                .iter()
                .any(|failure| failure.contains("the upload reached the server 2 times, not once")),
            "{report}"
        );
        // Broken in that one way only.
        assert!(
            report
                .cases
                .iter()
                .all(|other| other.name == "streaming-body" || other.passed()),
            "{report}"
        );
    }

    /// Drops `Retry-After` from the 429s it answers the suite's direct requests with,
    /// leaving the client's alone, so only the direct check can see it.
    struct DropsDirectRetryAfter<E>(E);

    #[async_trait]
    impl<E: RequestExecutor> RequestExecutor for DropsDirectRetryAfter<E> {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let direct = request.operation.service == "ExecutorConformance";
            let mut answer = self.0.execute(request).await?;
            if direct && answer.status == StatusCode::TOO_MANY_REQUESTS {
                answer.headers.remove("retry-after");
            }
            Ok(answer)
        }
    }

    #[tokio::test]
    async fn the_suite_catches_an_executor_that_drops_a_direct_retry_after() {
        let report = executor_conformance::run(DropsDirectRetryAfter(default_executor())).await;
        let case = report.case("statuses-pass-through").unwrap();
        assert_eq!(
            case.failures,
            ["429: the answer carried Retry-After None, not \"1\""],
            "{report}"
        );
        assert!(
            report
                .cases
                .iter()
                .all(|other| other.name == "statuses-pass-through" || other.passed()),
            "{report}"
        );
    }
}
