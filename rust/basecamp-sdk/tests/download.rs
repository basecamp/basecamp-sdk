//! SPEC §14 wire-level cases, from `conformance/tests/downloads.json`.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod support;

use std::time::Duration;

use basecamp_sdk::{Config, ErrorCode};
use support::{Answer, Scripted, account_with, scripted_account};
use wiremock::matchers::{header_exists, method, path};
use wiremock::{Mock, MockServer, ResponseTemplate};

fn no_jitter() -> Config {
    Config {
        max_jitter: Duration::ZERO,
        ..Config::default()
    }
}

fn blob_url(server: &MockServer) -> String {
    format!(
        "{}/999999999/blobs/abcd1234/download/logo.png",
        server.uri()
    )
}

#[tokio::test]
async fn hop_one_is_authenticated_and_hop_two_is_bare() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999999999/blobs/abcd1234/download/logo.png"))
        .and(header_exists("Authorization"))
        .respond_with(ResponseTemplate::new(302).insert_header("Location", "/signed/logo.png"))
        .expect(1)
        .mount(&server)
        .await;
    Mock::given(method("GET"))
        .and(path("/signed/logo.png"))
        .respond_with(ResponseTemplate::new(200).set_body_raw("pixels", "image/png"))
        .expect(1)
        .mount(&server)
        .await;
    let result = account_with(&server, no_jitter())
        .download_url(&format!(
            "https://storage.example.com{}",
            "/999999999/blobs/abcd1234/download/logo.png"
        ))
        .await
        .unwrap();
    assert_eq!(result.body, "pixels");
    assert_eq!(result.content_type, "image/png");
    assert_eq!(result.filename, "logo.png");
    assert_eq!(result.content_length, 6);
    let requests = server.received_requests().await.unwrap();
    assert!(requests[0].headers.get("authorization").is_some());
    assert_ne!(
        requests[0]
            .headers
            .get("accept")
            .map(|value| value.to_str().unwrap()),
        Some("application/json"),
        "a download asks for bytes, not JSON"
    );
    assert!(requests[1].headers.get("authorization").is_none());
    assert_eq!(requests[1].url.path(), "/signed/logo.png");
}

#[tokio::test]
async fn a_direct_2xx_is_the_download() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999999999/blobs/abcd1234/download/doc.pdf"))
        .respond_with(ResponseTemplate::new(200).set_body_raw("pdf-data", "application/pdf"))
        .expect(1)
        .mount(&server)
        .await;
    let result = account_with(&server, no_jitter())
        .download_url(&format!(
            "{}/999999999/blobs/abcd1234/download/doc.pdf",
            server.uri()
        ))
        .await
        .unwrap();
    assert_eq!(result.body, "pdf-data");
}

#[tokio::test(start_paused = true)]
async fn hop_one_retries_on_503_and_network_errors_but_not_500() {
    let script = Scripted::new(vec![
        Answer::Status(503, vec![], ""),
        Answer::NetworkError,
        Answer::Status(
            302,
            vec![("location", "https://3.basecampapi.com/signed/logo.png")],
            "",
        ),
        Answer::Status(200, vec![("content-type", "image/png")], "pixels"),
    ]);
    let client = scripted_account(script.clone(), no_jitter());
    let started = tokio::time::Instant::now();
    let result = client
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap();
    assert_eq!(result.body, "pixels");
    assert_eq!(script.sent_count(), 4);
    assert!(started.elapsed() >= Duration::from_secs(3), "1s then 2s");
    {
        let sent = script.sent.lock().unwrap();
        assert!(sent[2].headers().get("authorization").is_some());
        assert!(sent[3].headers().get("authorization").is_none());
    }

    let script = Scripted::new(vec![Answer::Status(
        500,
        vec![],
        r#"{"error": "Internal server error"}"#,
    )]);
    let error = scripted_account(script.clone(), no_jitter())
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap_err();
    assert_eq!(error.http_status(), Some(500));
    assert_eq!(script.sent_count(), 1);
}

#[tokio::test(start_paused = true)]
async fn hop_one_honours_retry_after_and_a_zero_cap_sends_once() {
    let script = Scripted::new(vec![
        Answer::Status(429, vec![("retry-after", "7")], ""),
        Answer::Status(302, vec![("location", "/signed/logo.png")], ""),
        Answer::Status(200, vec![("content-type", "image/png")], "pixels"),
    ]);
    let started = tokio::time::Instant::now();
    scripted_account(script.clone(), no_jitter())
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap();
    assert_eq!(script.sent_count(), 3);
    assert_eq!(
        started.elapsed(),
        Duration::from_secs(7),
        "Retry-After replaces the 1 s curve, with nothing added"
    );

    let script = Scripted::new(vec![Answer::Status(
        503,
        vec![],
        r#"{"error": "Service Unavailable"}"#,
    )]);
    let error = scripted_account(script.clone(), no_jitter().with_max_retries(0))
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::ApiError);
    assert_eq!(script.sent_count(), 1);
}

#[tokio::test]
async fn redirects_without_location_and_on_hop_two_are_refused() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999999999/blobs/abcd1234/download/logo.png"))
        .respond_with(ResponseTemplate::new(302))
        .expect(1)
        .mount(&server)
        .await;
    let error = account_with(&server, no_jitter())
        .download_url(&blob_url(&server))
        .await
        .unwrap_err();
    assert!(
        error.message().contains("no Location"),
        "{}",
        error.message()
    );

    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999999999/blobs/abcd1234/download/logo.png"))
        .respond_with(ResponseTemplate::new(302).insert_header("Location", "/signed/logo.png"))
        .expect(1)
        .mount(&server)
        .await;
    Mock::given(method("GET"))
        .and(path("/signed/logo.png"))
        .respond_with(ResponseTemplate::new(302).insert_header("Location", "/elsewhere/logo.png"))
        .expect(1)
        .mount(&server)
        .await;
    let error = account_with(&server, no_jitter())
        .download_url(&blob_url(&server))
        .await
        .unwrap_err();
    assert_eq!(error.http_status(), Some(302));
    assert!(
        error.message().contains("not followed"),
        "{}",
        error.message()
    );
    assert!(
        !error.message().contains("/signed"),
        "the signed URL is never rendered"
    );
}

#[tokio::test]
async fn the_filename_comes_from_the_given_url_not_the_signed_one() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path(
            "/999999999/blobs/abcd1234/download/report%20final.pdf",
        ))
        .respond_with(ResponseTemplate::new(302).insert_header("Location", "/signed/blob?sig=abc"))
        .expect(1)
        .mount(&server)
        .await;
    Mock::given(method("GET"))
        .and(path("/signed/blob"))
        .respond_with(ResponseTemplate::new(200).set_body_raw("pdf", "application/pdf"))
        .expect(1)
        .mount(&server)
        .await;
    let result = account_with(&server, no_jitter())
        .download_url(&format!(
            "{}/999999999/blobs/abcd1234/download/report%20final.pdf",
            server.uri()
        ))
        .await
        .unwrap();
    assert_eq!(result.filename, "report final.pdf");
}

#[tokio::test(start_paused = true)]
async fn hop_one_does_not_resend_a_timed_out_attempt() {
    let script = Scripted::new(vec![
        Answer::Timeout,
        Answer::Status(200, vec![("content-type", "image/png")], "pixels"),
    ]);
    let error = scripted_account(script.clone(), no_jitter())
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Network);
    assert!(error.is_timeout());
    assert!(
        !error.message().contains("abcd1234"),
        "the projection keeps only the origin"
    );
    assert_eq!(script.sent_count(), 1);
}

#[tokio::test(start_paused = true)]
async fn a_deadline_that_cuts_hop_one_short_still_closes_its_hooks() {
    use support::HookLog;
    let script = Scripted::new(vec![Answer::Hang]);
    let log = std::sync::Arc::new(HookLog::default());
    let mut config = no_jitter().with_base_url("https://3.basecampapi.com");
    config.operation_deadline = Some(Duration::from_secs(5));
    let client = basecamp_sdk::Client::builder(config)
        .access_token("t")
        .http_client(script.clone())
        .hooks(log.clone())
        .build()
        .unwrap()
        .for_account("999");
    let error = client
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap_err();
    assert!(error.is_deadline_exceeded());
    assert_eq!(log.lines(), ["req start 1", "req end 1 None network"]);
}

#[tokio::test(start_paused = true)]
async fn a_direct_download_whose_body_breaks_is_retried() {
    let script = Scripted::new(vec![
        Answer::BrokenBody(200),
        Answer::Status(200, vec![("content-type", "image/png")], "pixels"),
    ]);
    let result = scripted_account(script.clone(), no_jitter())
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap();
    assert_eq!(result.body, "pixels");
    assert_eq!(script.sent_count(), 2);
}

#[tokio::test(start_paused = true)]
async fn a_deadline_during_the_hop_one_refresh_is_the_deadline() {
    use basecamp_sdk::TokenProvider;
    struct Slow;
    #[async_trait::async_trait]
    impl TokenProvider for Slow {
        async fn access_token(&self) -> Result<String, basecamp_sdk::Error> {
            Ok("stale".to_string())
        }
        fn refreshable(&self) -> bool {
            true
        }
        async fn refresh(&self) -> Result<bool, basecamp_sdk::Error> {
            tokio::time::sleep(Duration::from_secs(60)).await;
            Ok(true)
        }
    }
    let script = Scripted::new(vec![Answer::Status(401, vec![], "")]);
    let config = Config {
        operation_deadline: Some(Duration::from_secs(2)),
        ..no_jitter().with_base_url("https://3.basecampapi.com")
    };
    let error = basecamp_sdk::Client::builder(config)
        .token_provider(Slow)
        .http_client(script)
        .build()
        .unwrap()
        .for_account("999")
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap_err();
    assert!(error.is_deadline_exceeded(), "{error:?}");
}
/// A refreshable provider whose one refresh answers as scripted.
struct RefreshScript {
    outcome: std::sync::Mutex<Option<Result<bool, basecamp_sdk::Error>>>,
}

#[async_trait::async_trait]
impl basecamp_sdk::TokenProvider for RefreshScript {
    async fn access_token(&self) -> Result<String, basecamp_sdk::Error> {
        Ok("t".to_string())
    }

    fn refreshable(&self) -> bool {
        true
    }

    async fn refresh(&self) -> Result<bool, basecamp_sdk::Error> {
        self.outcome
            .lock()
            .unwrap()
            .take()
            .expect("refresh asked more than once")
    }
}

fn refreshing_account(
    script: std::sync::Arc<Scripted>,
    outcome: Result<bool, basecamp_sdk::Error>,
) -> basecamp_sdk::AccountClient {
    let config = no_jitter()
        .with_base_url("https://3.basecampapi.com")
        .with_timeout(Duration::from_secs(86_400));
    basecamp_sdk::Client::builder(config)
        .token_provider(RefreshScript {
            outcome: std::sync::Mutex::new(Some(outcome)),
        })
        .http_client(script)
        .build()
        .unwrap()
        .for_account("999")
}

const BLOB: &str = "https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png";

#[tokio::test]
async fn hop_one_replays_a_401_once_the_credentials_are_refreshed() {
    let script = Scripted::new(vec![
        Answer::Status(401, vec![], ""),
        Answer::Status(200, vec![("content-type", "image/png")], "pixels"),
    ]);
    let result = refreshing_account(script.clone(), Ok(true))
        .download_url(BLOB)
        .await
        .unwrap();
    assert_eq!(result.body, "pixels");
    assert_eq!(script.sent_count(), 2);
}

#[tokio::test]
async fn a_hop_one_refresh_that_fails_is_why_credentials_are_still_required() {
    let script = Scripted::new(vec![
        Answer::Status(401, vec![], ""),
        Answer::Status(200, vec![("content-type", "image/png")], "pixels"),
    ]);
    let error = refreshing_account(
        script.clone(),
        Err(basecamp_sdk::Error::new(
            ErrorCode::Network,
            "the token endpoint is down",
        )),
    )
    .download_url(BLOB)
    .await
    .unwrap_err();
    assert_eq!(error.code(), ErrorCode::AuthRequired);
    assert_eq!(error.http_status(), Some(401));
    assert_eq!(error.message(), "credentials could not be refreshed");
    assert!(!error.is_deadline_exceeded());
    let source = std::error::Error::source(&error).expect("the provider's failure is chained");
    assert_eq!(source.to_string(), "the token endpoint is down");
    assert_eq!(script.sent_count(), 1);
}

#[tokio::test(start_paused = true)]
async fn a_direct_body_that_breaks_ends_its_attempt_as_a_failure_in_the_hooks() {
    use support::HookLog;
    let script = Scripted::new(vec![
        Answer::BrokenBody(200),
        Answer::Status(200, vec![("content-type", "image/png")], "pixels"),
    ]);
    let log = std::sync::Arc::new(HookLog::default());
    let client =
        basecamp_sdk::Client::builder(no_jitter().with_base_url("https://3.basecampapi.com"))
            .access_token("t")
            .http_client(script)
            .hooks(log.clone())
            .build()
            .unwrap()
            .for_account("999");
    client
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap();
    assert_eq!(
        log.lines(),
        [
            "req start 1",
            "req end 1 Some(200) network",
            "retry 1 -> 2 in 1s",
            "req start 2",
            "req end 2 Some(200) ok",
        ]
    );
}

/// SPEC §14 "Hop Transports": a caller's [`HttpClient`] stands in for every layer an app adds
/// to its requests — here a credential and a marker header of its own, stamped on everything
/// it sends — over a real socket with no timeout to speak of.
struct Stamping {
    inner: basecamp_sdk::http::ReqwestClient,
    sent: std::sync::atomic::AtomicUsize,
}

impl Stamping {
    fn new() -> std::sync::Arc<Stamping> {
        std::sync::Arc::new(Stamping {
            inner: basecamp_sdk::http::ReqwestClient::with_timeout(Duration::from_secs(86_400))
                .unwrap(),
            sent: std::sync::atomic::AtomicUsize::new(0),
        })
    }

    fn sent(&self) -> usize {
        self.sent.load(std::sync::atomic::Ordering::SeqCst)
    }
}

#[async_trait::async_trait]
impl basecamp_sdk::http::HttpClient for Stamping {
    async fn send(
        &self,
        mut request: basecamp_sdk::http::Request<bytes::Bytes>,
    ) -> Result<basecamp_sdk::http::Response<basecamp_sdk::http::Body>, basecamp_sdk::Error> {
        self.sent.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
        let headers = request.headers_mut();
        headers.insert("authorization", "Bearer caller-secret".parse().unwrap());
        headers.insert("cookie", "session=caller-cookie".parse().unwrap());
        headers.insert("x-caller-layer", "1".parse().unwrap());
        self.inner.send(request).await
    }
}

/// An API origin whose blob answers 302 to `storage`'s signed URL, and a storage origin
/// answering it after `delay`.
async fn api_and_storage(delay: Duration) -> (MockServer, MockServer) {
    let (api, storage) = (MockServer::start().await, MockServer::start().await);
    Mock::given(method("GET"))
        .and(path("/999999999/blobs/abcd1234/download/logo.png"))
        .respond_with(ResponseTemplate::new(302).insert_header(
            "Location",
            format!("{}/signed/logo.png?sig=SECRET", storage.uri()).as_str(),
        ))
        .mount(&api)
        .await;
    Mock::given(method("GET"))
        .and(path("/signed/logo.png"))
        .respond_with(
            ResponseTemplate::new(200)
                .set_body_raw("pixels", "image/png")
                .set_delay(delay),
        )
        .mount(&storage)
        .await;
    (api, storage)
}

async fn assert_bare(storage: &MockServer) {
    let received = storage.received_requests().await.unwrap();
    assert_eq!(received.len(), 1, "hop 2 is sent once");
    for name in ["authorization", "cookie", "x-caller-layer"] {
        assert!(
            received[0].headers.get(name).is_none(),
            "hop 2 carried the caller's {name}"
        );
    }
}

#[tokio::test]
async fn a_caller_http_client_carries_hop_one_and_never_hop_two() {
    let (api, storage) = api_and_storage(Duration::ZERO).await;
    let caller = Stamping::new();
    let result = basecamp_sdk::Client::builder(no_jitter().with_base_url(api.uri()))
        .access_token("t")
        .http_client(caller.clone())
        .build()
        .unwrap()
        .for_account("999")
        .download_url(&blob_url(&api))
        .await
        .unwrap();
    assert_eq!(result.body, "pixels");
    assert_eq!(caller.sent(), 1, "hop 1 alone goes on the caller's client");
    let hop_one = api.received_requests().await.unwrap();
    assert_eq!(
        hop_one[0].headers.get("x-caller-layer").unwrap(),
        "1",
        "hop 1 keeps the caller's layers"
    );
    assert_bare(&storage).await;
}

#[tokio::test]
async fn a_named_signed_download_client_carries_hop_two() {
    let (api, storage) = api_and_storage(Duration::ZERO).await;
    let caller = Stamping::new();
    let signed = support::Recording::new();
    let result = basecamp_sdk::Client::builder(no_jitter().with_base_url(api.uri()))
        .access_token("t")
        .http_client(caller.clone())
        .signed_download_client(signed.clone())
        .build()
        .unwrap()
        .for_account("999")
        .download_url(&blob_url(&api))
        .await
        .unwrap();
    assert_eq!(result.body, "pixels");
    assert_eq!(caller.sent(), 1);
    assert_eq!(signed.paths(), ["/signed/logo.png"]);
    assert_bare(&storage).await;
}

#[tokio::test]
async fn a_named_signed_download_client_carries_hop_two_under_an_executor() {
    let (_api, storage) = api_and_storage(Duration::ZERO).await;
    let signed = support::Recording::new();
    let location = format!("{}/signed/logo.png?sig=SECRET", storage.uri());
    let result =
        basecamp_sdk::Client::builder(no_jitter().with_base_url("https://3.basecampapi.com"))
            .executor(support::Redirecting(location))
            .signed_download_client(signed.clone())
            .build()
            .unwrap()
            .for_account("999")
            .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
            .await
            .unwrap();
    assert_eq!(result.body, "pixels");
    assert_eq!(signed.paths(), ["/signed/logo.png"]);
    assert_bare(&storage).await;
}

/// The bound the hop-2 tests configure: short, so nothing sleeps long, and wide enough that a
/// loaded host does not trip it.
const BOUND: Duration = Duration::from_millis(500);

/// Which client carries a download's second hop.
#[derive(Clone, Copy, Debug)]
enum HopTwo {
    /// The one the SDK builds beside its shipped client.
    Shipped,
    /// The one the SDK builds beside a caller's [`ClientBuilder::http_client`].
    BesideCaller,
    /// A named [`ClientBuilder::signed_download_client`] that applies no bound of its own.
    Named,
}

async fn hop_two_account(
    via: HopTwo,
    storage: &support::Storage,
) -> (MockServer, basecamp_sdk::AccountClient) {
    let api = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999999999/blobs/abcd1234/download/logo.png"))
        .respond_with(
            ResponseTemplate::new(302).insert_header("Location", storage.signed_url().as_str()),
        )
        .mount(&api)
        .await;
    let builder =
        basecamp_sdk::Client::builder(no_jitter().with_base_url(api.uri()).with_timeout(BOUND))
            .access_token("t");
    let builder = match via {
        HopTwo::Shipped => builder,
        HopTwo::BesideCaller => builder.http_client(Stamping::new()),
        HopTwo::Named => builder.signed_download_client(
            basecamp_sdk::http::ReqwestClient::with_timeout(Duration::from_secs(86_400)).unwrap(),
        ),
    };
    let account = builder.build().unwrap().for_account("999");
    (api, account)
}

/// Downloads through `via` from a storage host serving as `serve`, and how long it took.
async fn hop_two(
    via: HopTwo,
    serve: support::Serve,
) -> (
    Result<basecamp_sdk::DownloadResult, basecamp_sdk::Error>,
    Duration,
) {
    let storage = support::storage(serve).await;
    let (api, account) = hop_two_account(via, &storage).await;
    let started = std::time::Instant::now();
    let outcome = tokio::time::timeout(
        Duration::from_secs(30),
        account.download_url(&blob_url(&api)),
    )
    .await
    .unwrap_or_else(|_| panic!("hop 2 on {via:?} was never bounded"));
    (outcome, started.elapsed())
}

/// A stalled hop 2 fails, within the bound and with slack, as a timed-out network error that
/// names the storage host's origin and nothing past it.
fn assert_stalled(
    via: HopTwo,
    outcome: Result<basecamp_sdk::DownloadResult, basecamp_sdk::Error>,
    took: Duration,
    phase: &str,
) {
    let error = outcome.expect_err("a stalled hop 2 succeeded");
    assert!(
        took >= BOUND,
        "{via:?}: failed in {took:?}, before the bound"
    );
    assert!(took < BOUND * 10, "{via:?}: took {took:?}");
    assert_eq!(error.code(), ErrorCode::Network, "{via:?}: {error:?}");
    assert!(error.is_timeout(), "{via:?}: {error:?}");
    let shown = format!("{error} {error:?}");
    assert!(shown.contains(phase), "{via:?}: {shown}");
    assert!(shown.contains("http://127.0.0.1:"), "{via:?}: {shown}");
    for secret in ["SECRET", "X-Amz-Signature", "/signed"] {
        assert!(
            !shown.contains(secret),
            "{via:?} rendered {secret}: {shown}"
        );
    }
}

const ALL: [HopTwo; 3] = [HopTwo::Shipped, HopTwo::BesideCaller, HopTwo::Named];

/// SPEC §14 "Hop Transports": a storage host that takes the request and never answers is
/// cut off after the configured timeout, on whichever client carries hop 2.
#[tokio::test]
async fn hop_two_waiting_for_an_answer_is_bounded_by_the_configured_timeout() {
    for via in ALL {
        let (outcome, took) = hop_two(via, support::Serve::Hold).await;
        assert_stalled(
            via,
            outcome,
            took,
            "waiting for the storage service to answer",
        );
    }
}

/// A body that stops arriving partway is cut off after the configured timeout of silence.
#[tokio::test]
async fn a_hop_two_body_that_stalls_is_bounded_by_the_configured_timeout() {
    for via in ALL {
        let serve = support::Serve::Stall {
            chunks: 3,
            size: 64,
            every: Duration::from_millis(50),
        };
        let (outcome, took) = hop_two(via, serve).await;
        assert_stalled(via, outcome, took, "stalled reading the file");
    }
}

/// The bound is on silence, not on the whole download: a file that keeps arriving, each piece
/// well inside the bound, downloads whole however long it takes in all.
#[tokio::test]
async fn a_slow_but_progressing_hop_two_is_not_cut_off() {
    for via in ALL {
        let serve = support::Serve::Dribble {
            chunks: 30,
            size: 100,
            every: Duration::from_millis(50),
        };
        let (outcome, took) = hop_two(via, serve).await;
        let result = outcome.unwrap_or_else(|error| panic!("{via:?}: {error:?}"));
        assert_eq!(result.body.len(), 3000, "{via:?}");
        assert!(result.body.iter().all(|&byte| byte == b'x'), "{via:?}");
        assert!(took > BOUND * 2, "{via:?}: took only {took:?}");
    }
}

/// A scripted client, named the hop-2 transport too, bounded by [`BOUND`], whose hop 1
/// redirects to a signed URL and whose hop 2 answers with `body`.
fn scripted_hop_two(body: Answer) -> basecamp_sdk::AccountClient {
    scripted_hop_two_within(body, BOUND)
}

fn scripted_hop_two_within(body: Answer, timeout: Duration) -> basecamp_sdk::AccountClient {
    let script = Scripted::new(vec![
        Answer::Status(
            302,
            vec![(
                "location",
                "https://3.basecampapi.com/signed/logo.png?X-Amz-Signature=SECRET",
            )],
            "",
        ),
        body,
    ]);
    basecamp_sdk::Client::builder(
        no_jitter()
            .with_base_url("https://3.basecampapi.com")
            .with_timeout(timeout),
    )
    .access_token("test-token")
    .http_client(script.clone())
    .signed_download_client(script)
    .build()
    .unwrap()
    .for_account("999")
}

fn assert_renders_only_the_origin(error: &basecamp_sdk::Error) {
    let shown = format!("{error} {error:?}");
    for secret in ["SECRET", "X-Amz-Signature", "/signed"] {
        assert!(!shown.contains(secret), "rendered {secret}: {shown}");
    }
}

/// A named transport's body that is always ready with an empty piece makes no progress, and
/// is cut off after the configured timeout like any stalled body. It runs on a thread of its
/// own, joined on the wall clock: a download that spins without yielding would never let a
/// tokio timer fire, so only an outside clock can fail it.
#[test]
fn a_named_hop_two_body_of_endless_empty_pieces_is_bounded() {
    let started = std::time::Instant::now();
    let (sent, outcome) = std::sync::mpsc::channel();
    std::thread::spawn(move || {
        let runtime = tokio::runtime::Builder::new_current_thread()
            .enable_all()
            .build()
            .unwrap();
        let result =
            runtime.block_on(scripted_hop_two(Answer::EmptyChunks(200)).download_url(
                "https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png",
            ));
        let _ = sent.send(result.map(|_| ()));
    });
    let error = outcome
        .recv_timeout(Duration::from_secs(30))
        .expect("an always-ready empty body was never bounded")
        .expect_err("an always-ready empty body succeeded");
    let took = started.elapsed();
    assert!(took >= BOUND, "failed in {took:?}, before the bound");
    assert!(took < BOUND * 10, "took {took:?}");
    assert_eq!(error.code(), ErrorCode::Network, "{error:?}");
    assert!(error.is_timeout(), "{error:?}");
    assert!(!error.is_deadline_exceeded(), "{error:?}");
    assert!(
        format!("{error} {error:?}").contains("stalled reading the file"),
        "{error:?}"
    );
    assert_renders_only_the_origin(&error);
}

/// A named transport's body read that reports the operation deadline is the deadline still.
#[tokio::test]
async fn a_named_hop_two_body_reporting_the_deadline_stays_the_deadline() {
    let error = scripted_hop_two(Answer::DeadlineBody(200))
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .expect_err("a body reporting the deadline succeeded");
    assert!(error.is_deadline_exceeded(), "{error:?}");
    assert_renders_only_the_origin(&error);
}

#[tokio::test]
async fn a_timeout_too_large_for_the_clock_leaves_hop_two_unbounded() {
    let result = scripted_hop_two_within(Answer::Status(200, vec![], "file"), Duration::MAX)
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .expect("a huge timeout failed the download");
    assert_eq!(&result.body[..], b"file");
}

#[tokio::test(start_paused = true)]
async fn hop_one_returns_a_retry_after_past_the_ceiling_rather_than_waiting() {
    let script = Scripted::new(vec![
        Answer::Status(429, vec![("retry-after", "86400")], ""),
        Answer::Status(302, vec![("location", "/signed/logo.png")], ""),
        Answer::Status(200, vec![("content-type", "image/png")], "pixels"),
    ]);
    let started = tokio::time::Instant::now();
    let error = scripted_account(script.clone(), no_jitter())
        .download_url("https://3.basecampapi.com/999999999/blobs/abcd1234/download/logo.png")
        .await
        .unwrap_err();
    assert_eq!(script.sent_count(), 1);
    assert_eq!(started.elapsed(), Duration::ZERO);
    assert_eq!(error.code(), ErrorCode::RateLimit);
    assert_eq!(error.retry_after(), Some(86_400));
}
