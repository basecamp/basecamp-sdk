//! SPEC §13 "Per-Call Request Options": what reaches the transport, on every request a
//! call makes, and what is refused before anything is sent.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod support;

use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use async_trait::async_trait;
use basecamp_sdk::http::{Body, HttpClient, Request, Response};
use basecamp_sdk::{
    AccountClient, Client, Config, Error, ErrorCode, RequestOptions, TokenProvider,
};
use bytes::Bytes;
use support::{Answer, PROJECT, Scripted};
use wiremock::matchers::{header, method, path};
use wiremock::{Mock, MockServer, ResponseTemplate};

/// The application's own key: its transport reads it back.
#[derive(Debug, Clone, PartialEq)]
enum CachePolicy {
    CacheThenNetwork,
}

/// Which transport entry point a request came through, and the value it carried.
#[derive(Debug, Clone, PartialEq)]
enum Entry {
    Send,
    WithOptions(Option<CachePolicy>),
}

/// An application transport: records which entry point each request came through and
/// what value it carried, then answers from the script.
struct AppTransport {
    script: Arc<Scripted>,
    /// One entry per request.
    seen: Mutex<Vec<Entry>>,
}

impl AppTransport {
    fn new(answers: Vec<Answer>) -> Arc<AppTransport> {
        Arc::new(AppTransport {
            script: Scripted::new(answers),
            seen: Mutex::new(Vec::new()),
        })
    }

    fn seen(&self) -> Vec<Entry> {
        self.seen.lock().unwrap().clone()
    }

    fn header(&self, index: usize, name: &str) -> Option<String> {
        self.script.sent.lock().unwrap()[index]
            .headers()
            .get(name)
            .map(|value| value.to_str().unwrap().to_string())
    }
}

#[async_trait]
impl HttpClient for AppTransport {
    async fn send(&self, request: Request<Bytes>) -> Result<Response<Body>, Error> {
        self.seen.lock().unwrap().push(Entry::Send);
        self.script.send(request).await
    }

    async fn send_with_options(
        &self,
        request: Request<Bytes>,
        options: &RequestOptions,
    ) -> Result<Response<Body>, Error> {
        self.seen
            .lock()
            .unwrap()
            .push(Entry::WithOptions(options.get::<CachePolicy>().cloned()));
        self.script.send(request).await
    }
}

fn no_jitter() -> Config {
    Config {
        max_jitter: Duration::ZERO,
        ..Config::default()
    }
    .with_base_url("https://3.basecampapi.com")
    .with_timeout(Duration::from_secs(86_400))
}

fn account(transport: Arc<AppTransport>) -> AccountClient {
    Client::builder(no_jitter())
        .access_token("test-token")
        .http_client(transport)
        .build()
        .unwrap()
        .for_account("999")
}

fn tagged() -> RequestOptions {
    RequestOptions::new()
        .value(CachePolicy::CacheThenNetwork)
        .header("X-Request-Tag", "tag-1")
}

const CARRIED: Entry = Entry::WithOptions(Some(CachePolicy::CacheThenNetwork));

fn page_body(id: i64) -> &'static str {
    Box::leak(format!("[{}]", support::project(id)).into_boxed_str())
}

#[tokio::test(start_paused = true)]
async fn every_retry_attempt_carries_the_options() {
    let transport = AppTransport::new(vec![
        Answer::Status(503, vec![], "null"),
        Answer::NetworkError,
        Answer::Status(200, vec![], PROJECT),
    ]);
    let configured = Arc::new(AtomicUsize::new(0));
    let counter = configured.clone();
    let options = tagged().configure(move |_| {
        counter.fetch_add(1, Ordering::SeqCst);
    });
    account(transport.clone())
        .with_request_options(options)
        .projects()
        .get(12345)
        .await
        .unwrap();
    assert_eq!(
        transport.seen(),
        vec![CARRIED; 3],
        "a status retry and a network-error retry"
    );
    for index in 0..3 {
        assert_eq!(
            transport.header(index, "x-request-tag").as_deref(),
            Some("tag-1")
        );
    }
    assert_eq!(
        configured.load(Ordering::SeqCst),
        3,
        "configure runs on every attempt"
    );
}

struct Rotating {
    tokens: Mutex<Vec<&'static str>>,
}

#[async_trait]
impl TokenProvider for Rotating {
    async fn access_token(&self) -> Result<String, Error> {
        Ok(self.tokens.lock().unwrap()[0].to_string())
    }

    fn refreshable(&self) -> bool {
        true
    }

    async fn refresh(&self) -> Result<bool, Error> {
        self.tokens.lock().unwrap().remove(0);
        Ok(true)
    }
}

#[tokio::test(start_paused = true)]
async fn the_replay_after_a_refreshed_401_carries_the_options() {
    let transport = AppTransport::new(vec![
        Answer::Status(401, vec![], "null"),
        Answer::Status(200, vec![], PROJECT),
    ]);
    let account = Client::builder(no_jitter())
        .token_provider(Rotating {
            tokens: Mutex::new(vec!["stale", "fresh"]),
        })
        .http_client(transport.clone())
        .build()
        .unwrap()
        .for_account("999");
    account
        .with_request_options(tagged())
        .projects()
        .get(12345)
        .await
        .unwrap();
    assert_eq!(transport.seen(), vec![CARRIED; 2]);
    assert_eq!(
        transport.header(1, "authorization").as_deref(),
        Some("Bearer fresh")
    );
    assert_eq!(
        transport.header(1, "x-request-tag").as_deref(),
        Some("tag-1")
    );
}

#[tokio::test(start_paused = true)]
async fn every_page_of_a_walk_carries_the_options() {
    let link = "</999/projects.json?page=2>; rel=\"next\"";
    let link3 = "</999/projects.json?page=3>; rel=\"next\"";
    let transport = AppTransport::new(vec![
        Answer::Status(200, vec![("link", link)], page_body(1)),
        Answer::Status(200, vec![("link", link3)], page_body(2)),
        Answer::Status(200, vec![], page_body(3)),
        Answer::Status(200, vec![("link", link)], page_body(1)),
        Answer::Status(200, vec![], page_body(2)),
    ]);
    let unscoped = account(transport.clone());
    let scoped = unscoped.with_request_options(tagged());
    let first = scoped.projects().list(&Default::default()).await.unwrap();
    // The walk is one call: pages follow the first page's options whichever client
    // walks them.
    let all = unscoped.collect_all(first, None).await.unwrap();
    assert_eq!(all.items.len(), 3);
    let first = scoped.projects().list(&Default::default()).await.unwrap();
    unscoped.next_page(&first).await.unwrap().unwrap();
    assert_eq!(transport.seen(), vec![CARRIED; 5]);
    for index in 0..5 {
        assert_eq!(
            transport.header(index, "x-request-tag").as_deref(),
            Some("tag-1")
        );
    }
}

#[tokio::test]
async fn owned_headers_are_refused_before_any_request() {
    for name in ["authorization", "User-Agent", "ACCEPT", "Content-Type"] {
        let transport = AppTransport::new(vec![]);
        let error = account(transport.clone())
            .with_request_options(RequestOptions::new().header(name, "x"))
            .projects()
            .create(&basecamp_sdk::models::CreateProjectRequestContent::new("x"))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{name}");
        assert!(transport.seen().is_empty(), "{name}: nothing sent");
    }
}

#[tokio::test]
async fn unsendable_headers_are_refused_before_any_request() {
    for (name, value) in [
        ("X-Request-Tag", "a\r\nX-Injected: 1"),
        ("X-Request-Tag", "a\nb"),
        ("X-Request-Tag", "a\0b"),
        ("X Request Tag", "a"),
    ] {
        let transport = AppTransport::new(vec![]);
        let error = account(transport.clone())
            .with_request_options(RequestOptions::new().header(name, value))
            .projects()
            .list(&Default::default())
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{name:?}: {value:?}");
        assert!(transport.seen().is_empty());
    }
}

#[tokio::test]
async fn names_differing_only_by_case_are_refused_before_any_request() {
    let transport = AppTransport::new(vec![]);
    let error = account(transport.clone())
        .with_request_options(
            RequestOptions::new()
                .header("X-Trace", "a")
                .header("x-trace", "b"),
        )
        .projects()
        .get(12345)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(transport.seen().is_empty(), "nothing sent");
}

#[tokio::test]
async fn configure_that_moves_the_origin_is_refused_and_nothing_is_sent() {
    for target in [
        "https://elsewhere.example/999/projects/12345.json",
        "http://3.basecampapi.com/999/projects/12345.json",
        "https://3.basecampapi.com:8443/999/projects/12345.json",
    ] {
        let transport = AppTransport::new(vec![Answer::Status(200, vec![], PROJECT)]);
        let options = tagged().configure(move |request| {
            *request.uri_mut() = target.parse().unwrap();
        });
        let error = account(transport.clone())
            .with_request_options(options)
            .projects()
            .get(12345)
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{target}");
        assert!(transport.seen().is_empty(), "{target}: nothing sent");
    }
}

#[tokio::test]
async fn configure_may_change_the_path_on_the_same_origin() {
    let transport = AppTransport::new(vec![Answer::Status(200, vec![], PROJECT)]);
    let options = tagged().configure(|request| {
        *request.uri_mut() = "https://3.basecampapi.com:443/999/projects/12345.json?v=2"
            .parse()
            .unwrap();
    });
    account(transport.clone())
        .with_request_options(options)
        .projects()
        .get(12345)
        .await
        .unwrap();
    assert_eq!(transport.seen(), vec![CARRIED]);
    assert_eq!(
        transport.script.sent.lock().unwrap()[0].uri().query(),
        Some("v=2")
    );
}

#[tokio::test]
async fn configure_runs_after_the_sdk_set_credentials_and_owned_headers() {
    let transport = AppTransport::new(vec![Answer::Status(204, vec![], "")]);
    let seen_auth = Arc::new(Mutex::new(None));
    let record = seen_auth.clone();
    let options = RequestOptions::new()
        .header("X-Request-Tag", "tag-5")
        .configure(move |request| {
            *record.lock().unwrap() = request
                .headers()
                .get("authorization")
                .map(|value| value.to_str().unwrap().to_string());
            assert_eq!(request.headers()["x-request-tag"], "tag-5", "headers first");
            request
                .headers_mut()
                .insert("accept", "application/vnd.app+json".parse().unwrap());
        });
    account(transport.clone())
        .with_request_options(options)
        .projects()
        .trash(12345)
        .await
        .unwrap();
    assert_eq!(
        seen_auth.lock().unwrap().as_deref(),
        Some("Bearer test-token")
    );
    assert_eq!(
        transport.header(0, "accept").as_deref(),
        Some("application/vnd.app+json"),
        "configure has the last word, owned headers included"
    );
    assert_eq!(transport.seen(), vec![Entry::WithOptions(None)]);
}

#[tokio::test]
async fn empty_options_change_nothing() {
    let transport = AppTransport::new(vec![
        Answer::Status(200, vec![], PROJECT),
        Answer::Status(200, vec![], PROJECT),
    ]);
    let plain = account(transport.clone());
    plain.projects().get(12345).await.unwrap();
    plain
        .with_request_options(RequestOptions::new())
        .projects()
        .get(12345)
        .await
        .unwrap();
    assert_eq!(
        transport.seen(),
        vec![Entry::Send, Entry::Send],
        "the same transport entry point"
    );
    let sent = transport.script.sent.lock().unwrap();
    assert_eq!(sent[0].headers(), sent[1].headers());
    assert_eq!(sent[0].uri(), sent[1].uri());
    assert_eq!(sent[0].body(), sent[1].body());
}

#[tokio::test]
async fn options_do_not_outlive_their_scope() {
    let transport = AppTransport::new(vec![
        Answer::Status(200, vec![], PROJECT),
        Answer::Status(200, vec![], PROJECT),
    ]);
    let plain = account(transport.clone());
    plain
        .with_request_options(tagged())
        .projects()
        .get(12345)
        .await
        .unwrap();
    plain.projects().get(12345).await.unwrap();
    assert_eq!(transport.seen(), vec![CARRIED, Entry::Send]);
    assert_eq!(transport.header(1, "x-request-tag"), None);
}

#[tokio::test]
async fn downloads_carry_no_options() {
    let transport = AppTransport::new(vec![Answer::Status(200, vec![], "bytes")]);
    account(transport.clone())
        .with_request_options(tagged())
        .download_url("https://3.basecampapi.com/999/blobs/abc/download/file.txt")
        .await
        .unwrap();
    assert_eq!(transport.seen(), vec![Entry::Send]);
    assert_eq!(transport.header(0, "x-request-tag"), None);
}

/// Over the shipped transport, to a real socket: the caller's header arrives, the opaque
/// value does not.
#[tokio::test]
async fn values_never_reach_the_wire() {
    #[derive(Clone)]
    struct Secret(&'static str);

    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects/12345.json"))
        .and(header("x-request-tag", "tag-1"))
        .respond_with(ResponseTemplate::new(200).set_body_raw(PROJECT, "application/json"))
        .expect(1)
        .mount(&server)
        .await;
    let options = tagged().value(Secret("must-not-be-sent"));
    assert_eq!(options.get::<Secret>().unwrap().0, "must-not-be-sent");
    support::account(&server)
        .with_request_options(options)
        .projects()
        .get(12345)
        .await
        .unwrap();
    let received = server.received_requests().await.unwrap();
    let wire = format!("{:?}", received[0].headers);
    assert!(!wire.contains("must-not-be-sent"), "{wire}");
    assert!(!wire.to_lowercase().contains("cachethennetwork"), "{wire}");
    let names: Vec<String> = received[0]
        .headers
        .keys()
        .map(|name| name.as_str().to_string())
        .collect();
    let mut sdk_names: Vec<&str> = names
        .iter()
        .map(String::as_str)
        .filter(|name| *name != "x-request-tag")
        .collect();
    sdk_names.sort_unstable();
    assert!(
        sdk_names.iter().all(|name| [
            "accept",
            "accept-encoding",
            "authorization",
            "host",
            "user-agent"
        ]
        .contains(name)),
        "{sdk_names:?}"
    );
}

/// Carrying options must not cost `Operation` or `Page` the auto traits they had.
#[test]
fn carriers_stay_unwind_safe() {
    fn unwind_safe<T: std::panic::UnwindSafe + std::panic::RefUnwindSafe>() {}
    unwind_safe::<basecamp_sdk::Operation>();
    unwind_safe::<basecamp_sdk::Page<Vec<i64>>>();
}
