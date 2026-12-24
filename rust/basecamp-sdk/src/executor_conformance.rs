//! SPEC §13 "Executor conformance": a suite an application runs against its own
//! [`RequestExecutor`], with no test framework and no network beyond a loopback server
//! this module starts. Each case sends through the executor directly and, for the mapping
//! cases, through a [`Client`] built on it, and the [`Report`] says which passed.
//!
//! ```no_run
//! # async fn check(executor: impl basecamp_sdk::RequestExecutor + 'static) {
//! let report = basecamp_sdk::executor_conformance::run(executor).await;
//! assert!(report.passed(), "{report}");
//! # }
//! ```
//!
//! The executor must send to whatever URL it is given: the cases' URLs are on
//! `http://127.0.0.1`, never the API origin. The suite needs a Tokio runtime with I/O and
//! time enabled.

use std::collections::HashMap;
use std::fmt;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Arc, Mutex};
use std::time::Duration;

use async_trait::async_trait;
use bytes::{Bytes, BytesMut};
use tokio::io::{AsyncReadExt, AsyncWriteExt};
use tokio::net::{TcpListener, TcpStream};
use tokio::sync::oneshot;
use url::Url;

use crate::error::ErrorCode;
use crate::executor::{
    ExecutorError, ExecutorRequest, ExecutorResponse, RequestBody, RequestExecutor,
};
use crate::hooks::OperationInfo;
use crate::http::{HeaderName, HeaderValue, Method, StatusCode};
use crate::{Client, Config, RequestOptions};

/// How one case went.
#[derive(Debug, Clone)]
#[non_exhaustive]
pub struct CaseReport {
    /// The case's name in SPEC §13's table: `sends-as-given`, `errors-pass-through`.
    pub name: &'static str,
    /// What failed; empty when the case passed.
    pub failures: Vec<String>,
}

impl CaseReport {
    /// Whether the case passed.
    pub fn passed(&self) -> bool {
        self.failures.is_empty()
    }
}

/// Every case's outcome, in SPEC §13's order.
#[derive(Debug, Clone)]
#[non_exhaustive]
pub struct Report {
    /// One entry per case.
    pub cases: Vec<CaseReport>,
}

impl Report {
    /// Whether every case passed.
    pub fn passed(&self) -> bool {
        self.cases.iter().all(CaseReport::passed)
    }

    /// The case with this name, when the suite ran one.
    pub fn case(&self, name: &str) -> Option<&CaseReport> {
        self.cases.iter().find(|case| case.name == name)
    }
}

impl fmt::Display for Report {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        for case in &self.cases {
            if case.passed() {
                writeln!(f, "pass  {}", case.name)?;
            } else {
                writeln!(f, "FAIL  {}", case.name)?;
                for failure in &case.failures {
                    writeln!(f, "      - {failure}")?;
                }
            }
        }
        Ok(())
    }
}

/// Runs every case against `executor` and reports each one's outcome.
pub async fn run(executor: impl RequestExecutor + 'static) -> Report {
    let executor: Arc<dyn RequestExecutor> = Arc::new(executor);
    let server = match Server::start().await {
        Ok(server) => server,
        Err(error) => {
            return Report {
                cases: vec![CaseReport {
                    name: "loopback-server",
                    failures: vec![format!("the loopback server could not start: {error}")],
                }],
            };
        }
    };
    let counted = Arc::new(Counted {
        inner: executor.clone(),
        calls: AtomicUsize::new(0),
    });
    let account = Client::builder(
        Config::default()
            .with_base_url(server.base.as_str().trim_end_matches('/'))
            .with_timeout(Duration::from_secs(30)),
    )
    .executor(counted.clone())
    .build()
    .map(|client| client.for_account("999"));
    let cases = vec![
        sends_as_given(&server, &executor).await,
        statuses_pass_through(&server, &executor, &account, &counted).await,
        non_idempotent_once(&server, &executor, &account, &counted).await,
        write_redirect_not_followed(&server, &executor, &account, &counted).await,
        cache_miss(&server, &executor, &account).await,
        revalidation(&server, &executor, &account).await,
        error_keeps_stored(&server, &executor).await,
        redirected_read_whole(&server, &executor).await,
        streaming_body(&server, &executor).await,
        cancellation(&server, &executor, &account).await,
        read_your_writes(&server, &executor).await,
        fresh_after_store(&server, &executor).await,
        late_304(&server, &executor).await,
        errors_pass_through(&server).await,
    ];
    Report { cases }
}

type Account = Result<crate::AccountClient, crate::Error>;

/// The executor under test, counting its `execute` calls.
struct Counted {
    inner: Arc<dyn RequestExecutor>,
    calls: AtomicUsize,
}

#[async_trait]
impl RequestExecutor for Counted {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        self.calls.fetch_add(1, Ordering::SeqCst);
        self.inner.execute(request).await
    }

    fn supports_upload_progress(&self) -> bool {
        self.inner.supports_upload_progress()
    }
}

fn request(
    server: &Server,
    name: &'static str,
    method: Method,
    target: &str,
    idempotent: bool,
) -> Option<ExecutorRequest> {
    let url = server.base.join(target).ok()?;
    let mut request =
        ExecutorRequest::new(OperationInfo::new("ExecutorConformance", name), method, url);
    request.idempotent = idempotent;
    request.headers.insert(
        crate::http::header::USER_AGENT,
        HeaderValue::from_static("basecamp-sdk-executor-conformance"),
    );
    Some(request)
}

async fn sends_as_given(server: &Server, executor: &Arc<dyn RequestExecutor>) -> CaseReport {
    let mut failures = Vec::new();
    let body = Bytes::from_static(br#"{"content":"as given"}"#);
    server.script(
        "/999/given.json",
        Reply::new(201)
            .header("X-Reply", "kept")
            .body(r#"{"ok":true}"#),
    );
    let Some(mut sent) = request(
        server,
        "SendsAsGiven",
        Method::POST,
        "/999/given.json?a=1&b=two%20words",
        false,
    ) else {
        return report(
            "sends-as-given",
            vec!["the case URL could not be built".into()],
        );
    };
    sent.headers.insert(
        crate::http::header::ACCEPT,
        HeaderValue::from_static("application/json"),
    );
    sent.headers.insert(
        crate::http::header::CONTENT_TYPE,
        HeaderValue::from_static("application/json"),
    );
    sent.headers.insert(
        HeaderName::from_static("x-conformance-tag"),
        HeaderValue::from_static("caller value"),
    );
    sent.body = Some(RequestBody::bytes("application/json", body.clone()));
    let expected: Vec<(String, String)> = sent
        .headers
        .iter()
        .map(|(name, value)| {
            (
                name.as_str().to_string(),
                value.to_str().unwrap_or_default().to_string(),
            )
        })
        .collect();
    match executor.execute(sent).await {
        Err(error) => failures.push(format!("execute failed: {error}")),
        Ok(answer) => {
            if answer.status != StatusCode::CREATED {
                failures.push(format!("status {} came back as {}", 201, answer.status));
            }
            if answer.headers.get("x-reply").and_then(|v| v.to_str().ok()) != Some("kept") {
                failures.push("the response header X-Reply did not come back".into());
            }
            if answer.body.as_ref() != br#"{"ok":true}"# {
                failures.push("the response body did not come back unchanged".into());
            }
        }
    }
    match server.received("/999/given.json").first() {
        None => failures.push("the request never reached the server".into()),
        Some(seen) => {
            if seen.method != "POST" {
                failures.push(format!("method POST arrived as {}", seen.method));
            }
            if seen.target != "/999/given.json?a=1&b=two%20words" {
                failures.push(format!("the URL arrived as {}", seen.target));
            }
            // User-Agent is the one header the executor may replace with the app's own
            // (SPEC §13); it must still arrive exactly once, which the count below checks.
            for (name, value) in expected.iter().filter(|(name, _)| name != "user-agent") {
                if seen.header(name) != Some(value.as_str()) {
                    failures.push(format!(
                        "header {name}: {value:?} arrived as {:?}",
                        seen.header(name)
                    ));
                }
            }
            // The request's headers are the complete set (SPEC §13): the executor sets
            // them, never appends to what its own stack adds.
            for name in ["User-Agent", "Accept", "Content-Type"] {
                let count = seen
                    .headers
                    .iter()
                    .filter(|(candidate, _)| candidate.eq_ignore_ascii_case(name))
                    .count();
                if count != 1 {
                    failures.push(format!("{name} arrived {count} times, not once"));
                }
            }
            if let Some(failure) = user_agent_failure(seen.header("user-agent")) {
                failures.push(failure);
            }
            if seen.body != body {
                failures.push("the body did not arrive unchanged".into());
            }
        }
    }
    report("sends-as-given", failures)
}

/// What is wrong with the User-Agent that arrived, if anything: empty, or two folded onto
/// one comma-joined line, which are still two (a comma outside a (comment) joins list
/// members, where one inside a comment is text).
fn user_agent_failure(agent: Option<&str>) -> Option<String> {
    match agent {
        Some(agent) if agent.trim().is_empty() => Some("User-Agent arrived empty".into()),
        Some(agent) if is_joined_list(agent) => {
            Some(format!("User-Agent arrived as a joined list: {agent:?}"))
        }
        _ => None,
    }
}

/// Whether a header value is a comma-joined list: a comma at comment depth zero. Comments
/// (RFC 9110 §5.6.5) nest, and a comma inside one is part of its text.
fn is_joined_list(value: &str) -> bool {
    let mut depth = 0_usize;
    let mut characters = value.chars();
    while let Some(character) = characters.next() {
        match character {
            // A quoted-pair inside a comment is text: an escaped parenthesis opens or
            // closes nothing (RFC 9110 §5.6.5).
            '\\' if depth > 0 => {
                characters.next();
            }
            '(' => depth += 1,
            ')' => depth = depth.saturating_sub(1),
            ',' if depth == 0 => return true,
            _ => {}
        }
    }
    false
}

const STATUSES: [(u16, ErrorCode); 8] = [
    (304, ErrorCode::ApiError),
    (401, ErrorCode::AuthRequired),
    (403, ErrorCode::Forbidden),
    (404, ErrorCode::NotFound),
    (422, ErrorCode::Validation),
    (429, ErrorCode::RateLimit),
    (500, ErrorCode::ApiError),
    (503, ErrorCode::ApiError),
];

/// What the server answers a case's status with: the error body, a `Retry-After` on a 429,
/// and no body on a 304.
fn status_reply(status: u16) -> Reply {
    match status {
        304 => Reply::new(304),
        429 => Reply::new(429)
            .header("Retry-After", "1")
            .body(r#"{"error":"conformance"}"#),
        _ => Reply::new(status).body(r#"{"error":"conformance"}"#),
    }
}

/// Each status comes back as itself, once, and maps to its code. The 429 also keeps its
/// `Retry-After`: the direct answer must carry the header, and the client's error the
/// retry hint the SDK derives from it, since an executor that drops response headers
/// otherwise passes every status and leaves the caller retrying blind.
async fn statuses_pass_through(
    server: &Server,
    executor: &Arc<dyn RequestExecutor>,
    account: &Account,
    counted: &Counted,
) -> CaseReport {
    let mut failures = Vec::new();
    for (index, (status, code)) in STATUSES.iter().enumerate() {
        let id = 1000 + index;
        let path = format!("/999/projects/{id}.json");
        server.script(&path, status_reply(*status));
        let Some(sent) = request(server, "StatusesPassThrough", Method::GET, &path, false) else {
            failures.push(format!("{status}: the case URL could not be built"));
            continue;
        };
        match executor.execute(sent).await {
            Ok(answer) if answer.status.as_u16() == *status => {
                let retry_after = answer.headers.get("retry-after");
                if *status == 429 && retry_after.and_then(|value| value.to_str().ok()) != Some("1")
                {
                    failures.push(format!(
                        "429: the answer carried Retry-After {retry_after:?}, not \"1\""
                    ));
                }
            }
            Ok(answer) => failures.push(format!("{status} came back as {}", answer.status)),
            Err(error) => failures.push(format!(
                "{status} came back as an error, not a response: {error}"
            )),
        }
        let Ok(account) = account else {
            failures.push("a client could not be built on the executor".into());
            continue;
        };
        let before = counted.calls.load(Ordering::SeqCst);
        match account
            .projects()
            .get(i64::try_from(id).unwrap_or_default())
            .await
        {
            Ok(_) => failures.push(format!("{status}: the client answered success")),
            Err(error) => {
                if error.code() != *code {
                    failures.push(format!(
                        "{status}: the client mapped it to {}, not {}",
                        error.code(),
                        code
                    ));
                }
                if error.http_status() != Some(*status) {
                    failures.push(format!(
                        "{status}: the client's error carries status {:?}",
                        error.http_status()
                    ));
                }
                if *status == 429 && error.retry_after() != Some(1) {
                    failures.push(format!(
                        "429: the client's error carries retry_after {:?}",
                        error.retry_after()
                    ));
                }
            }
        }
        let calls = counted.calls.load(Ordering::SeqCst) - before;
        if calls != 1 {
            failures.push(format!(
                "{status}: the client made {calls} execute call(s), not 1"
            ));
        }
    }
    report("statuses-pass-through", failures)
}

async fn non_idempotent_once(
    server: &Server,
    executor: &Arc<dyn RequestExecutor>,
    account: &Account,
    counted: &Counted,
) -> CaseReport {
    let mut failures = Vec::new();
    server.script("/999/once.json", Reply::new(503));
    match request(
        server,
        "NonIdempotentOnce",
        Method::POST,
        "/999/once.json",
        false,
    ) {
        None => failures.push("the case URL could not be built".into()),
        Some(mut sent) => {
            sent.body = Some(RequestBody::bytes(
                "application/json",
                Bytes::from_static(b"{}"),
            ));
            match executor.execute(sent).await {
                Ok(answer) if answer.status == StatusCode::SERVICE_UNAVAILABLE => {}
                Ok(answer) => failures.push(format!("503 came back as {}", answer.status)),
                Err(error) => failures.push(format!("503 came back as an error: {error}")),
            }
            let arrived = server.received("/999/once.json").len();
            if arrived != 1 {
                failures.push(format!(
                    "a non-idempotent request answered 503 reached the server {arrived} times"
                ));
            }
        }
    }
    server.script("/999/projects/2000.json", Reply::new(503));
    match account {
        Err(error) => failures.push(format!(
            "a client could not be built on the executor: {error}"
        )),
        Ok(account) => {
            let before = counted.calls.load(Ordering::SeqCst);
            let outcome = account.projects().get(2000).await;
            let calls = counted.calls.load(Ordering::SeqCst) - before;
            if calls != 1 {
                failures.push(format!(
                    "the client made {calls} execute calls for an idempotent 503, not 1"
                ));
            }
            if outcome.as_ref().map_err(crate::Error::http_status).err() != Some(Some(503)) {
                failures.push("the client did not surface the 503".into());
            }
        }
    }
    report("non-idempotent-once", failures)
}

/// Where write-redirect-not-followed's redirects point: it answers anything, so a followed
/// hop succeeds, and is counted here.
const LANDED: &str = "/write-redirect/landed";

/// The account (and project id) of write-redirect-not-followed's client call, a project
/// update answered 302.
const WRITE_REDIRECT_ACCOUNT: i64 = 302;

/// A write answered by a same-origin redirect, direct (a PUT answered 302, a POST answered
/// 307) and through a client (a project update answered 302). The executor returns the 3xx
/// and sends nothing to its Location (SPEC §13 "Request Executor" rule 4, "Redirect
/// Handling"): a followed write is a different write (bc3 302s a recurring entry's PUT to its
/// occurrence) or a bodiless GET whose 200 reads as the write's success. Any request at the
/// Location counts, whatever its method.
#[allow(clippy::too_many_lines)]
async fn write_redirect_not_followed(
    server: &Server,
    executor: &Arc<dyn RequestExecutor>,
    account: &Account,
    counted: &Counted,
) -> CaseReport {
    let mut failures = Vec::new();
    let client_path = format!("/{WRITE_REDIRECT_ACCOUNT}/projects/{WRITE_REDIRECT_ACCOUNT}.json");
    for (path, status) in [
        ("/write-redirect/put", 302),
        (client_path.as_str(), 302),
        ("/write-redirect/post", 307),
    ] {
        server.script(
            path,
            Reply::new(status)
                .header("Location", LANDED)
                .header("X-Request-Id", &format!("req-{status}")),
        );
    }
    server.script(
        LANDED,
        Reply::new(200)
            .header("Content-Type", "application/json")
            .body(STORED),
    );
    for (method, name, path, status) in [
        (Method::PUT, "RedirectedPUT", "/write-redirect/put", 302_u16),
        (Method::POST, "RedirectedPOST", "/write-redirect/post", 307),
    ] {
        let before = server.received(LANDED).len();
        let idempotent = method == Method::PUT;
        match request(server, name, method.clone(), path, idempotent) {
            None => failures.push(format!(
                "{method} answered {status}: the case URL could not be built"
            )),
            Some(mut sent) => {
                sent.operation.is_mutation = true;
                sent.headers.insert(
                    crate::http::header::ACCEPT,
                    HeaderValue::from_static("application/json"),
                );
                sent.headers.insert(
                    crate::http::header::CONTENT_TYPE,
                    HeaderValue::from_static("application/json"),
                );
                sent.body = Some(RequestBody::bytes(
                    "application/json",
                    Bytes::from_static(br#"{"name":"redirected"}"#),
                ));
                match executor.execute(sent).await {
                    Ok(answer) if answer.status.as_u16() == status => {}
                    Ok(answer) => failures.push(format!(
                        "{method} answered {status}: executor returned {}, not the {status}",
                        answer.status.as_u16()
                    )),
                    // A wrapped default stack's verdict: the SDK's own api_error carrying the
                    // 3xx is the redirect returned, not followed.
                    Err(ExecutorError::Other(error))
                        if error.downcast_ref::<crate::Error>().is_some_and(|error| {
                            error.code() == ErrorCode::ApiError
                                && error.http_status() == Some(status)
                        }) => {}
                    Err(error) => failures.push(format!(
                        "{method} answered {status}: executor threw {error} instead of returning the {status}"
                    )),
                }
            }
        }
        let sent = server.received(path).len();
        if sent != 1 {
            failures.push(format!(
                "{method} answered {status} reached the server {sent} times, not once"
            ));
        }
        let followed = server.received(LANDED).len() - before;
        if followed != 0 {
            failures.push(format!(
                "{method} answered {status} was followed: {followed} request(s) reached its Location; a write's redirect is returned, never followed"
            ));
        }
    }

    match account {
        Err(error) => failures.push(format!(
            "a client could not be built on the executor: {error}"
        )),
        Ok(account) => {
            let account = account
                .client()
                .for_account(WRITE_REDIRECT_ACCOUNT.to_string());
            let before = server.received(LANDED).len();
            let calls = counted.calls.load(Ordering::SeqCst);
            match account
                .projects()
                .update(
                    WRITE_REDIRECT_ACCOUNT,
                    &crate::models::UpdateProjectRequestContent::new("redirected"),
                )
                .await
            {
                Ok(_) => failures.push("client: a project update answered 302 succeeded".into()),
                Err(error)
                    if error.code() == ErrorCode::ApiError && error.http_status() == Some(302) => {}
                Err(error) => failures.push(format!(
                    "client: a project update answered 302 surfaced as {} (HTTP {}), not api_error 302",
                    error.code(),
                    http_status(&error)
                )),
            }
            let calls = counted.calls.load(Ordering::SeqCst) - calls;
            if calls != 1 {
                failures.push(format!("client: {calls} executes for one update, not 1"));
            }
            let sent = server.received(&client_path).len();
            if sent != 1 {
                failures.push(format!(
                    "client: the update reached the server {sent} times, not once"
                ));
            }
            let followed = server.received(LANDED).len() - before;
            if followed != 0 {
                failures.push(format!(
                    "client: the update's 302 was followed: {followed} request(s) reached its Location"
                ));
            }
        }
    }
    report("write-redirect-not-followed", failures)
}

/// An error's HTTP status as a number, or `none`.
fn http_status(error: &crate::Error) -> String {
    error
        .http_status()
        .map_or_else(|| "none".to_string(), |status| status.to_string())
}

async fn cache_miss(
    server: &Server,
    executor: &Arc<dyn RequestExecutor>,
    account: &Account,
) -> CaseReport {
    let mut failures = Vec::new();
    // Whatever reaches the origin with only-if-cached is told what RFC 9111 tells it.
    server.script("/999/projects/3000.json", Reply::new(504));
    server.script("/999/projects/3001.json", Reply::new(504));
    match request(
        server,
        "CacheMiss",
        Method::GET,
        "/999/projects/3000.json",
        true,
    ) {
        None => failures.push("the case URL could not be built".into()),
        Some(mut sent) => {
            sent.headers.insert(
                crate::http::header::CACHE_CONTROL,
                HeaderValue::from_static("only-if-cached"),
            );
            match executor.execute(sent).await {
                Err(ExecutorError::CacheMiss) => {}
                Ok(answer) if answer.status == StatusCode::GATEWAY_TIMEOUT => {}
                Ok(answer) => {
                    failures.push(format!("a cache-only miss came back as {}", answer.status));
                }
                Err(error) => failures.push(format!(
                    "a cache-only miss came back as {error}, not CacheMiss"
                )),
            }
        }
    }
    match account {
        Err(error) => failures.push(format!(
            "a client could not be built on the executor: {error}"
        )),
        Ok(account) => {
            let scoped = account.with_request_options(
                RequestOptions::new().header("Cache-Control", "only-if-cached"),
            );
            match scoped.projects().get(3001).await {
                Ok(_) => failures.push("the client answered success for a cache-only miss".into()),
                Err(error) if error.code() == ErrorCode::CacheMiss && !error.is_retryable() => {}
                Err(error) => failures.push(format!(
                    "the client surfaced {} (retryable {}), not cache_miss",
                    error.code(),
                    error.is_retryable()
                )),
            }
        }
    }
    // An executor may answer a cache-only request from its own store without reaching the
    // origin; one that does reach it must carry the directive, or the 504 above is the
    // origin's answer to some other request.
    for path in ["/999/projects/3000.json", "/999/projects/3001.json"] {
        let arrived = server.received(path);
        // One cache-only call is at most one request: a miss is not retried.
        if arrived.len() > 1 {
            failures.push(format!("{path} reached the origin {} times", arrived.len()));
        }
        for seen in arrived {
            if !carries_only_if_cached(&seen.headers) {
                failures.push(format!("{path} reached the origin without only-if-cached"));
            }
        }
    }
    report("cache-miss", failures)
}

/// A project the client decodes: what the revalidation case's server answers.
const PROJECT: &str = r#"{"id": 6000, "name": "Revalidated", "status": "active", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z", "url": "https://3.basecampapi.com/999/projects/6000.json", "app_url": "https://3.basecamp.com/999/projects/6000", "people": {"team": {"count": 0, "sample": []}}, "dock": [], "bookmarked": false, "purpose": "topic", "clients_enabled": false, "description": ""}"#;

/// What the revalidation case's direct probe reads: a second resource, behind its own tag.
const PROBED: &str = r#"{"id": 6001, "name": "Probed"}"#;

/// The probed resource's entity tag.
const PROBED_ETAG: &str = "\"v2\"";

async fn revalidation(
    server: &Server,
    executor: &Arc<dyn RequestExecutor>,
    account: &Account,
) -> CaseReport {
    let mut failures = Vec::new();
    // 200 with an ETag; the same GET carrying If-None-Match for it, 304 with no body. An
    // executor that sends validators of its own must answer the 304 with its stored 200:
    // the SDK sent no validator, so a raw 304 is api_error.
    server.script(
        "/999/projects/6000.json",
        Reply::new(200).etag("\"v1\"").body(PROJECT),
    );
    match account {
        Err(error) => failures.push(format!(
            "a client could not be built on the executor: {error}"
        )),
        Ok(account) => {
            for read in ["first", "second"] {
                match account.projects().get(6000).await {
                    Ok(project) if project.name == "Revalidated" => {}
                    Ok(project) => failures.push(format!(
                        "the {read} read came back as project {:?}",
                        project.name
                    )),
                    Err(error) => failures.push(format!(
                        "the {read} read failed: {} (HTTP {:?})",
                        error.code(),
                        error.http_status()
                    )),
                }
            }
        }
    }
    // SPEC §13 "Revalidated responses": a second resource, executed twice directly. The
    // flag is never required; a response that carries it must be the stored 200 for a
    // request the origin answered 304 during that execute.
    let path = "/999/projects/6001.json";
    server.script(path, Reply::new(200).etag(PROBED_ETAG).body(PROBED));
    for probe in ["first", "second"] {
        let Some(sent) = request(server, "Revalidation", Method::GET, path, true) else {
            failures.push("the probe URL could not be built".into());
            break;
        };
        let before = server.received(path).len();
        match executor.execute(sent).await {
            Err(error) => failures.push(format!("the {probe} probe failed: {error}")),
            Ok(answer) if answer.not_modified => {
                let during = server.received(path);
                match during.get(before..).and_then(<[Received]>::last) {
                    None => failures.push(format!(
                        "the {probe} probe was marked not_modified, but no request reached the server during it"
                    )),
                    Some(last)
                        if !last.header("if-none-match").is_some_and(|sent| {
                            sent.split(',').any(|tag| tag.trim() == PROBED_ETAG)
                        }) =>
                    {
                        failures.push(format!(
                            "the {probe} probe was marked not_modified, but its last request went without If-None-Match: {PROBED_ETAG}, so the server did not answer 304"
                        ));
                    }
                    Some(_) => {}
                }
                if answer.status != StatusCode::OK {
                    failures.push(format!(
                        "the {probe} probe was marked not_modified, but came back as {} rather than the stored 200",
                        answer.status
                    ));
                } else if answer.body.as_ref() != PROBED.as_bytes() {
                    failures.push(format!(
                        "the {probe} probe was marked not_modified, but its body is not the stored 200's"
                    ));
                }
            }
            Ok(_) => {}
        }
    }
    report("revalidation", failures)
}

/// The resource error-keeps-stored reads: 200 with an `ETag` until the case turns its failure
/// on.
const STORED_PATH: &str = "/1/projects/9.json";
const STORED_ID: i64 = 9;
const STORED_ETAG: &str = "\"v9\"";
const STORED_NAME: &str = "Stored";
const STORED: &str = r#"{"id": 9, "status": "active", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z", "name": "Stored", "url": "https://3.basecampapi.com/1/projects/9.json", "app_url": "https://3.basecamp.com/1/projects/9", "people": {"team": {"count": 0, "sample": []}}}"#;

/// The 5xx statuses error-keeps-stored answers its reads with, in order.
const FAILING_STATUSES: [u16; 2] = [503, 500];

/// What a cache-only read through a client came back with.
enum CachedRead {
    /// A project, and whether the body the executor answered with was the stored body
    /// byte for byte.
    Hit {
        name: String,
        exact: bool,
    },
    Miss,
    Other(String),
}

impl CachedRead {
    /// How a hit reads in a failure: its project's name, and that its body was not the one
    /// the server sent when only the bytes say so.
    fn hit_as(name: &str, exact: bool) -> String {
        if exact || name != STORED_NAME {
            format!("as {name}")
        } else {
            format!("as {name}, but not byte for byte the body the server sent")
        }
    }
}

/// The executor under test, keeping the body it answered the stored resource's last read
/// with: a cache-only read is judged by the bytes the executor answered with, not only by
/// the fields a project decodes, so a store that rewrites or re-encodes what it keeps fails.
struct RecordsStored {
    inner: Arc<dyn RequestExecutor>,
    body: Mutex<Option<Bytes>>,
}

impl RecordsStored {
    fn take(&self) -> Option<Bytes> {
        self.body.lock().ok().and_then(|mut body| body.take())
    }
}

#[async_trait]
impl RequestExecutor for RecordsStored {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        let stored = request.url.path() == STORED_PATH;
        let answer = self.inner.execute(request).await?;
        if stored && let Ok(mut body) = self.body.lock() {
            *body = Some(answer.body.clone());
        }
        Ok(answer)
    }

    fn supports_upload_progress(&self) -> bool {
        self.inner.supports_upload_progress()
    }
}

/// A cache-only read of the stored resource. This SDK has no cache-policy value, so the
/// read says it as SPEC §13 does for a caller with no SDK store: `Cache-Control:
/// only-if-cached`, the header cache-miss sends.
async fn cached_read(account: &crate::AccountClient, recorded: &RecordsStored) -> CachedRead {
    let cache_only = account
        .with_request_options(RequestOptions::new().header("Cache-Control", "only-if-cached"));
    recorded.take();
    match cache_only.projects().get(STORED_ID).await {
        Ok(project) => CachedRead::Hit {
            name: project.name,
            exact: recorded.take().as_deref() == Some(STORED.as_bytes()),
        },
        Err(error) if error.code() == ErrorCode::CacheMiss => CachedRead::Miss,
        Err(error) => CachedRead::Other(format!(
            "surfaced {} (HTTP {})",
            error.code(),
            http_status(&error)
        )),
    }
}

/// A read stored, then the same read revalidated and answered 503 (then 500), through a
/// client, as `observe` reads: networkOnly to fetch (`Cache-Control: no-cache`, the header a
/// merge's read carries to get past a cache), cacheOnly (`only-if-cached`) to read what is
/// stored. The 5xx surfaces as `api_error` and leaves the stored copy alone (SPEC §13
/// "Request Executor" rule 3): an executor that answered the cache-only read before the 5xx
/// answers it the same after, with the body the server sent byte for byte, not with the
/// error and not with a miss. One that stores nothing (a cache-only miss after the first
/// read) must still miss after the 5xx, not serve the error it stored. The server answers
/// every read of the resource with the status once the case turns it on and counts no
/// attempts, so an executor may resend each failing read under its own retry policy (rule
/// 2); the suite bounds no case, so its waits only lengthen the run.
async fn error_keeps_stored(server: &Server, executor: &Arc<dyn RequestExecutor>) -> CaseReport {
    let stored = || {
        Reply::new(200)
            .etag(STORED_ETAG)
            .header("Cache-Control", "max-age=3600")
            .body(STORED)
    };
    server.script(STORED_PATH, stored());
    let recorded = Arc::new(RecordsStored {
        inner: executor.clone(),
        body: Mutex::new(None),
    });
    let account = Client::builder(
        Config::default()
            .with_base_url(server.base.as_str().trim_end_matches('/'))
            .with_timeout(Duration::from_secs(30)),
    )
    .executor(recorded.clone())
    .build();
    let failures = match account {
        Err(error) => vec![format!(
            "a client could not be built on the executor: {error}"
        )],
        Ok(client) => error_keeps_stored_reads(server, &client.for_account("1"), &recorded).await,
    };
    server.script(STORED_PATH, stored());
    report("error-keeps-stored", failures)
}

async fn error_keeps_stored_reads(
    server: &Server,
    account: &crate::AccountClient,
    recorded: &RecordsStored,
) -> Vec<String> {
    let mut failures = Vec::new();
    let network_only =
        account.with_request_options(RequestOptions::new().header("Cache-Control", "no-cache"));
    match network_only.projects().get(STORED_ID).await {
        Ok(project) if project.name == STORED_NAME => {}
        Ok(project) => failures.push(format!("the first read came back as {}", project.name)),
        Err(error) => return vec![format!("the first read failed: {error}")],
    }
    let stores = match cached_read(account, recorded).await {
        CachedRead::Hit { name, exact } => {
            if !exact {
                failures.push(format!(
                    "the cache-only read after the first read came back {}",
                    CachedRead::hit_as(&name, exact)
                ));
            }
            true
        }
        CachedRead::Miss => false,
        CachedRead::Other(what) => {
            failures.push(format!(
                "the cache-only read after the first read {what}, not the stored copy or cache_miss"
            ));
            return failures;
        }
    };
    for status in FAILING_STATUSES {
        // Every read of the resource that reaches the server, conditional or not, is now
        // the status: the reply carries no ETag, so no If-None-Match earns a 304.
        server.script(STORED_PATH, status_reply(status));
        match network_only.projects().get(STORED_ID).await {
            Ok(_) => failures.push(format!("{status}: the read answered {status} succeeded")),
            Err(error)
                if error.code() == ErrorCode::ApiError && error.http_status() == Some(status) => {}
            Err(error) => failures.push(format!(
                "{status}: the read surfaced {} (HTTP {}), not api_error {status}",
                error.code(),
                http_status(&error)
            )),
        }
        match (cached_read(account, recorded).await, stores) {
            (CachedRead::Hit { exact: true, .. }, true) | (CachedRead::Miss, false) => {}
            (CachedRead::Hit { name, exact }, _) => failures.push(format!(
                "{status}: the cache-only read after it came back {}, not the stored copy",
                CachedRead::hit_as(&name, exact)
            )),
            (CachedRead::Miss, true) => failures.push(format!(
                "{status}: the cache-only read after it missed: the {status} removed the stored copy, which a 5xx leaves alone"
            )),
            (CachedRead::Other(what), _) => failures.push(format!(
                "{status}: the cache-only read after it {what}: the {status} replaced the stored copy"
            )),
        }
    }
    failures
}

/// A download's hop 1, answered with a long-lived same-origin 302 and no body.
const DOWNLOAD_PATH: &str = "/download/hop1";
/// Where the hop-1 redirect leads.
const DOWNLOAD_FILE_PATH: &str = "/download/file";
/// The signed-style query the redirect carries: the file answers only with it.
const DOWNLOAD_FILE_QUERY: &str = "sig=conformance";
/// The redirect's `Location`, query included.
const DOWNLOAD_FILE_LOCATION: &str = "/download/file?sig=conformance";
/// The file the download's redirect leads to: never empty, so an empty body is never the
/// file.
const DOWNLOAD_FILE: &str = "conformance download file";

/// A download's hop 1 (SPEC §14) as the SDK sends it (the request `download_url` hands an
/// executor: a GET carrying only User-Agent, under the download retry policy), answered with
/// a long-lived 302 and no body to a file on the same origin, executed three times, so an
/// executor that stores the first answer serves the later ones from its store. Each answer
/// is the redirect itself (the SDK reads its Location and fetches the file) or the file (the
/// executor followed it). A 2xx with any other body is what the SDK hands the caller as the
/// file: an executor that keeps the redirect's empty body under the download's URL as a 2xx
/// serves an empty file.
async fn redirected_read_whole(server: &Server, executor: &Arc<dyn RequestExecutor>) -> CaseReport {
    let mut failures = Vec::new();
    server.script(
        DOWNLOAD_PATH,
        Reply::new(302)
            .header("Location", DOWNLOAD_FILE_LOCATION)
            .header("Cache-Control", "max-age=31536000"),
    );
    server.script(
        DOWNLOAD_FILE_PATH,
        Reply::new(200)
            .header("Content-Type", "application/octet-stream")
            .header("Cache-Control", "max-age=31536000")
            .header("ETag", "\"vfile\"")
            .body(DOWNLOAD_FILE)
            .only_with_query(DOWNLOAD_FILE_QUERY),
    );
    let Ok(url) = server.base.join(DOWNLOAD_PATH) else {
        return report(
            "redirected-read-whole",
            vec!["the case URL could not be built".into()],
        );
    };
    let Ok(file_url) = server.base.join(DOWNLOAD_FILE_LOCATION) else {
        return report(
            "redirected-read-whole",
            vec!["the case URL could not be built".into()],
        );
    };
    let request = match crate::download::hop_one_request(
        &url,
        Config::default().max_retries,
        "basecamp-sdk-executor-conformance",
    ) {
        Ok(request) => request,
        Err(error) => {
            return report(
                "redirected-read-whole",
                vec![format!("the hop-1 request could not be built: {error}")],
            );
        }
    };
    for read in 1..=3 {
        let label = format!("read {read}");
        let answer = match executor.execute(request.clone()).await {
            Ok(answer) => answer,
            Err(error) => {
                failures.push(format!("{label}: execute threw {error}"));
                continue;
            }
        };
        let status = answer.status.as_u16();
        match status {
            300..=399 => {
                let location = answer
                    .headers
                    .get(crate::http::header::LOCATION)
                    .and_then(|value| value.to_str().ok())
                    .unwrap_or_default();
                // The redirect as the server sent it: a 302 whose Location, resolved against
                // hop 1's URL, is the file's whole URL on this origin, signed query included.
                let leads_to_file = url
                    .join(location)
                    .is_ok_and(|target| target.as_str() == file_url.as_str());
                if status != 302 || location.is_empty() || !leads_to_file {
                    failures.push(format!(
                        "{label}: returned {status} with Location {}, not the redirect the server sent",
                        if location.is_empty() { "missing" } else { location }
                    ));
                }
            }
            200..=299 => {
                if answer.body.as_ref() != DOWNLOAD_FILE.as_bytes() {
                    failures.push(format!(
                        "{label}: returned {status} with {} bytes that are not the file; a redirect's empty body kept as a {status} is handed to the caller as the file",
                        answer.body.len()
                    ));
                }
            }
            _ => failures.push(format!(
                "{label}: returned {status}, not the redirect or the file"
            )),
        }
    }
    report("redirected-read-whole", failures)
}

/// One MiB, in a pattern a reordering or a dropped piece shows up in.
const STREAM_LENGTH: usize = 1024 * 1024;

fn pattern(offset: usize, length: usize) -> Bytes {
    #[allow(clippy::cast_possible_truncation)]
    let bytes: Vec<u8> = (offset..offset + length).map(|i| (i % 251) as u8).collect();
    Bytes::from(bytes)
}

/// A streamed upload arrives whole, in order, and exactly once: a stream is reopened per
/// attempt, so an executor that sends it again succeeds quietly and only the server's
/// count shows the second upload.
async fn streaming_body(server: &Server, executor: &Arc<dyn RequestExecutor>) -> CaseReport {
    let mut failures = Vec::new();
    server.script("/999/stream.json", Reply::new(201).body("{}"));
    let progress = Arc::new(Mutex::new(Vec::<u64>::new()));
    let seen = progress.clone();
    let body = RequestBody::stream("application/octet-stream", || {
        futures_util::stream::iter(
            (0..STREAM_LENGTH)
                .step_by(16 * 1024)
                .map(|offset| Ok::<_, std::io::Error>(pattern(offset, 16 * 1024))),
        )
    })
    .with_length(STREAM_LENGTH as u64)
    .on_progress(move |sent, _| {
        if let Ok(mut seen) = seen.lock() {
            seen.push(sent);
        }
    });
    match request(
        server,
        "StreamingBody",
        Method::POST,
        "/999/stream.json?name=stream.bin",
        false,
    ) {
        None => failures.push("the case URL could not be built".into()),
        Some(mut sent) => {
            sent.headers.insert(
                crate::http::header::CONTENT_TYPE,
                HeaderValue::from_static("application/octet-stream"),
            );
            sent.body = Some(body);
            match executor.execute(sent).await {
                Ok(answer) if answer.status.is_success() => {}
                Ok(answer) => failures.push(format!("the upload came back {}", answer.status)),
                Err(error) => failures.push(format!("the upload failed: {error}")),
            }
        }
    }
    let received = server.received("/999/stream.json");
    if received.len() > 1 {
        failures.push(format!(
            "the upload reached the server {} times, not once",
            received.len()
        ));
    }
    match received.first() {
        None => failures.push("the upload never reached the server".into()),
        Some(seen) => {
            if seen.body.len() != STREAM_LENGTH {
                failures.push(format!(
                    "{} of {STREAM_LENGTH} bytes arrived",
                    seen.body.len()
                ));
            } else if seen.body != pattern(0, STREAM_LENGTH) {
                failures.push("the bytes arrived out of order or changed".into());
            }
        }
    }
    // Progress is a declared capability: checked only when the executor declares it.
    let last = progress.lock().ok().and_then(|seen| seen.last().copied());
    if executor.supports_upload_progress() && last != Some(STREAM_LENGTH as u64) {
        failures.push(format!(
            "the last progress report was {last:?}, not {STREAM_LENGTH}"
        ));
    }
    report("streaming-body", failures)
}

async fn cancellation(
    server: &Server,
    executor: &Arc<dyn RequestExecutor>,
    account: &Account,
) -> CaseReport {
    let mut failures = Vec::new();
    for (label, path) in [
        ("executor", "/999/projects/4000.json"),
        ("client", "/999/projects/4001.json"),
    ] {
        server.script(
            path,
            Reply::new(200).body("{}").held(Duration::from_secs(30)),
        );
        let call = async {
            match label {
                "executor" => match request(server, "Cancellation", Method::GET, path, true) {
                    Some(sent) => executor
                        .execute(sent)
                        .await
                        .map(|_| ())
                        .map_err(|error| error.to_string()),
                    None => Err("the case URL could not be built".to_string()),
                },
                _ => match account {
                    Ok(account) => account
                        .projects()
                        .get(4001)
                        .await
                        .map(|_| ())
                        .map_err(|error| error.to_string()),
                    Err(error) => Err(error.to_string()),
                },
            }
        };
        let arrived = async {
            for _ in 0..200 {
                if !server.received(path).is_empty() {
                    return;
                }
                tokio::time::sleep(Duration::from_millis(25)).await;
            }
        };
        // Cancellation in Rust is the future dropped: here, once the request has reached
        // the server and the server is holding its answer back.
        let cancelled = tokio::select! {
            outcome = call => Err(outcome),
            () = arrived => Ok(()),
        };
        match cancelled {
            Ok(()) if server.received(path).is_empty() => {
                failures.push(format!("{label}: the request never reached the server"));
            }
            Ok(()) => {
                // Dropping the call must abandon the request: the server sees every
                // connection that reached it close while it still holds the answer, so an
                // executor that sent it twice and abandoned only one send fails here.
                let mut closed = false;
                for _ in 0..200 {
                    if server.closed_early(path) >= server.received(path).len() {
                        closed = true;
                        break;
                    }
                    tokio::time::sleep(Duration::from_millis(25)).await;
                }
                if !closed {
                    failures.push(format!("{label}: dropping the call left the request open"));
                }
            }
            Err(Ok(())) => failures.push(format!(
                "{label}: the call finished while the server held its answer back"
            )),
            Err(Err(error)) => failures.push(format!(
                "{label}: the call failed while the server held its answer back: {error}"
            )),
        }
    }
    report("cancellation", failures)
}

/// The URL late-304 reads, outside any walk: this SDK has no page walks.
const LATE_PATH: &str = "/late-304/plain.json";
/// The entity tags and bodies of the two versions late-304's server answers with.
const LATE_ETAGS: [&str; 2] = ["\"late-304-1\"", "\"late-304-2\""];
const LATE_BODIES: [&str; 2] = [r#"{"fetched":1}"#, r#"{"fetched":2}"#];
/// How long late-304 waits for a read to reach the server or come back before it stops
/// waiting.
const LATE_WAIT: Duration = Duration::from_secs(5);

/// What late-304's server answers a read with at a version, 1 or 2.
fn late_version(version: usize) -> Reply {
    Reply::new(200)
        .header("Content-Type", "application/json")
        .etag(LATE_ETAGS[version - 1])
        .body(LATE_BODIES[version - 1])
}

/// What a cache-only read of late-304's URL came back with.
enum LateRead {
    /// A 2xx, and the version its body names, if it names one.
    Hit(Option<u64>),
    Miss,
    Other(String),
}

impl LateRead {
    fn is_version(&self, version: u64) -> bool {
        matches!(self, LateRead::Hit(Some(got)) if *got == version)
    }
}

impl fmt::Display for LateRead {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            LateRead::Hit(Some(version)) => write!(f, "answered version {version}"),
            LateRead::Hit(None) => write!(f, "answered version unknown"),
            LateRead::Miss => write!(f, "missed"),
            LateRead::Other(what) => write!(f, "{what}"),
        }
    }
}

/// A GET of late-304's URL, carrying `cache_control` when given: `only-if-cached` for a
/// cache-only read, `no-cache` for a network-only one, none for a plain read.
fn late_request(server: &Server, cache_control: Option<&'static str>) -> Option<ExecutorRequest> {
    let mut sent = request(server, "Late304", Method::GET, LATE_PATH, true)?;
    if let Some(directive) = cache_control {
        sent.headers.insert(
            crate::http::header::CACHE_CONTROL,
            HeaderValue::from_static(directive),
        );
    }
    Some(sent)
}

/// A cache-only read of late-304's URL: a miss is `CacheMiss` or the origin's 504, as
/// cache-miss takes it.
async fn late_cached_read(server: &Server, executor: &Arc<dyn RequestExecutor>) -> LateRead {
    let Some(sent) = late_request(server, Some("only-if-cached")) else {
        return LateRead::Other("could not be built".into());
    };
    match executor.execute(sent).await {
        Err(ExecutorError::CacheMiss) => LateRead::Miss,
        Ok(answer) if answer.status == StatusCode::GATEWAY_TIMEOUT => LateRead::Miss,
        Ok(answer) if answer.status.is_success() => LateRead::Hit(
            serde_json::from_slice::<serde_json::Value>(&answer.body)
                .ok()
                .and_then(|body| body.get("fetched").and_then(serde_json::Value::as_u64)),
        ),
        Ok(answer) => LateRead::Other(format!("came back {}", answer.status.as_u16())),
        Err(error) => LateRead::Other(format!("failed: {error}")),
    }
}

/// A read late-304 sends on a task of its own, so it runs while the case waits on another.
type LateCall = tokio::task::JoinHandle<Result<ExecutorResponse, ExecutorError>>;

fn late_spawn(executor: &Arc<dyn RequestExecutor>, sent: ExecutorRequest) -> LateCall {
    let executor = executor.clone();
    tokio::spawn(async move { executor.execute(sent).await })
}

/// Releases late-304's held reply and ends its reads however the case ends: the
/// case's `finally`.
struct LateCleanup<'a> {
    server: &'a Server,
    holding: Holding,
    /// Every read the case spawned, registered as it is spawned, so a case that
    /// is cancelled mid-exchange (its caller's timeout) stops them too.
    calls: Vec<tokio::task::AbortHandle>,
}

impl Drop for LateCleanup<'_> {
    fn drop(&mut self) {
        self.server.unhold();
        self.holding.release();
        for call in &self.calls {
            call.abort();
        }
    }
}

/// A 304 that arrives after a newer response was stored refreshes only the entry its own
/// request validated (SPEC §13 "Page walks", §17 step 2): it never writes the older entry
/// back over the newer one. A plain read stores version 1; read A, network-only (so a fresh
/// entry doesn't answer it), goes out carrying `If-None-Match` for version 1, and the server
/// holds it; meanwhile read B, network-only too, stores version 2 under another `ETag`;
/// then A is answered with a bare 304. A cache-only read must still answer version 2. This
/// SDK has no page walks, so only the half outside a walk runs. An executor that stores
/// nothing, sends no validator, never lets B past the held A, or ends A itself before the
/// release passes.
async fn late_304(server: &Server, executor: &Arc<dyn RequestExecutor>) -> CaseReport {
    report(
        "late-304",
        late_304_outside_a_walk(server, executor, "outside a walk").await,
    )
}

#[allow(clippy::too_many_lines)]
async fn late_304_outside_a_walk(
    server: &Server,
    executor: &Arc<dyn RequestExecutor>,
    label: &str,
) -> Vec<String> {
    let mut failures = Vec::new();
    // Version 1, stored by a plain read.
    server.script(LATE_PATH, late_version(1));
    let Some(first) = late_request(server, None) else {
        return vec![format!("{label}: the case URL could not be built")];
    };
    if let Err(error) = executor.execute(first).await {
        return vec![format!("{label}: the first read failed: {error}")];
    }
    match late_cached_read(server, executor).await {
        // It stores nothing: no store to overwrite.
        LateRead::Miss => return failures,
        LateRead::Other(what) => {
            return vec![format!(
                "{label}: the cache-only read after the first read {what}"
            )];
        }
        LateRead::Hit(_) => {}
    }

    // A: the read whose 304 arrives late, network-only as B is, so an executor with a fresh
    // entry still goes to the origin, its validator with it.
    let mut cleanup = LateCleanup {
        server,
        holding: server.hold(
            LATE_PATH,
            LATE_ETAGS[0],
            Reply::new(304).header("ETag", LATE_ETAGS[0]),
        ),
        calls: Vec::new(),
    };
    let Some(a) = late_request(server, Some("no-cache")) else {
        return vec![format!("{label}: the case URL could not be built")];
    };
    let mut a = late_spawn(executor, a);
    cleanup.calls.push(a.abort_handle());
    let held = tokio::time::timeout(LATE_WAIT, async {
        tokio::select! {
            arrived = &mut cleanup.holding.arrived => arrived.is_ok(),
            _ = &mut a => false,
        }
    })
    .await;
    server.unhold();
    match held {
        Err(_) => {
            return vec![format!(
                "{label}: read A neither reached the server nor came back within {}ms",
                LATE_WAIT.as_millis()
            )];
        }
        // It sent no If-None-Match for version 1: nothing comes back late.
        Ok(false) => return failures,
        Ok(true) => {}
    }

    // B: version 2, under another ETag, stored while A's 304 is held.
    server.script(LATE_PATH, late_version(2));
    let Some(b) = late_request(server, Some("no-cache")) else {
        return vec![format!("{label}: the case URL could not be built")];
    };
    let mut b = late_spawn(executor, b);
    cleanup.calls.push(b.abort_handle());
    if tokio::time::timeout(LATE_WAIT, &mut b).await.is_err() {
        // B waits on A (one connection, or coalesced reads): no newer entry can land first.
        cleanup.holding.release();
        let _ = tokio::join!(a, b);
        return failures;
    }
    if !late_cached_read(server, executor).await.is_version(2) {
        // B's 200 was not stored: nothing newer for A's 304 to overwrite.
        cleanup.holding.release();
        let _ = a.await;
        return failures;
    }
    if a.is_finished() {
        // A already ended (its own timeout, or an error) while B ran: no 304 can come back
        // late to a read that is over.
        cleanup.holding.release();
        return failures;
    }

    cleanup.holding.release();
    let answered = a
        .await
        .map_err(|error| error.to_string())
        .and_then(|answered| answered.map_err(|error| error.to_string()));
    match answered {
        Ok(answer) if answer.status.is_success() => {}
        Ok(answer) => failures.push(format!(
            "{label}: read A, answered 304 after a newer 200 was stored, came back with {}",
            answer.status.as_u16()
        )),
        Err(error) => failures.push(format!(
            "{label}: read A, answered 304 after a newer 200 was stored, came back as {error}"
        )),
    }
    let after = late_cached_read(server, executor).await;
    if !after.is_version(2) {
        failures.push(format!(
            "{label}: after a 304 for version 1 arrived late, the cache-only read {after}, not version 2"
        ));
    }
    failures
}

/// The suite's own error: no app can name it, so only the SDK passing the executor's box
/// through unopened can hand it back. Not zero-sized, so its box has an address of its own.
#[derive(Debug)]
struct SuiteError(u64);

impl fmt::Display for SuiteError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "executor conformance error {}", self.0)
    }
}

impl std::error::Error for SuiteError {}

/// A suite-owned executor that fails every request with a fresh [`SuiteError`], recording
/// the address of the box it returned.
#[derive(Default)]
struct Throws {
    returned: Mutex<Option<usize>>,
}

#[async_trait]
impl RequestExecutor for Throws {
    async fn execute(&self, _: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        let error: Box<dyn std::error::Error + Send + Sync> = Box::new(SuiteError(4242));
        if let Ok(mut returned) = self.returned.lock() {
            *returned = Some(address_of(&*error));
        }
        Err(ExecutorError::Other(error))
    }
}

fn address_of(error: &(dyn std::error::Error + Send + Sync)) -> usize {
    std::ptr::from_ref(error).cast::<()>().addr()
}

/// SPEC §13 "The executor's own errors are the app's": the SDK side of the seam, so the
/// executor under test is not called. Rust cannot surface a foreign type, so the same box
/// must come back as the `network` error's [`crate::Error::executor_error`].
async fn errors_pass_through(server: &Server) -> CaseReport {
    let mut failures = Vec::new();
    let throws = Arc::new(Throws::default());
    let account = Client::builder(
        Config::default()
            .with_base_url(server.base.as_str().trim_end_matches('/'))
            .with_timeout(Duration::from_secs(30)),
    )
    .executor(throws.clone())
    .build()
    .map(|client| client.for_account("999"));
    match account {
        Err(error) => failures.push(format!("a client on the suite's executor: {error}")),
        Ok(account) => match account.projects().get(4100).await {
            Ok(_) => failures.push("the call succeeded on an executor that only fails".into()),
            Err(error) => {
                let returned = throws.returned.lock().ok().and_then(|returned| *returned);
                let carried = error.executor_error();
                if error.code() != ErrorCode::Network {
                    failures.push(format!("the call surfaced {:?}, not network", error.code()));
                }
                match carried {
                    None => failures.push(format!(
                        "the call's error carries no executor error: {error}"
                    )),
                    Some(carried) => {
                        if carried
                            .downcast_ref::<SuiteError>()
                            .is_none_or(|own| own.0 != 4242)
                        {
                            failures.push("the executor error is not the suite's own".into());
                        }
                        if returned != Some(address_of(carried)) {
                            failures.push(
                                "the executor error is a copy, not the box the executor returned"
                                    .into(),
                            );
                        }
                    }
                }
            }
        },
    }
    report("errors-pass-through", failures)
}

/// The project read-your-writes writes and reads: one no other case touches.
const RYW_PROJECT: i64 = 7000;
const RYW_PATH: &str = "/999/projects/7000.json";
/// The token the update earns.
const RYW_TOKEN: &str = "v1.conformance-ryw";
const RYW_BODY: &str = r#"{"id": 7000, "name": "Written", "status": "active", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z", "url": "https://3.basecampapi.com/999/projects/7000.json", "app_url": "https://3.basecamp.com/999/projects/7000", "people": {"team": {"count": 0, "sample": []}}}"#;

/// SPEC §13 "Read-Your-Writes Tokens", through a client of its own so its token reaches no
/// other case: an update answered with `Fresh-After`, then a read that must reach the
/// server carrying that token exactly once (the executor handed the update's header back
/// and sent the read's as given), answered `Freshness: stale` with an `ETag` and
/// `Cache-Control: private, no-store`, whose body the read returns. Then a cache-only read
/// of the same project must miss: an executor that stored the stale answer fails. One
/// with no store, or one that honours `no-store`, passes.
async fn read_your_writes(server: &Server, executor: &Arc<dyn RequestExecutor>) -> CaseReport {
    let account = Client::builder(
        Config::default()
            .with_base_url(server.base.as_str().trim_end_matches('/'))
            .with_timeout(Duration::from_secs(30)),
    )
    .executor(executor.clone())
    .build()
    .map(|client| client.for_account("999"));
    let failures = match account {
        Err(error) => vec![format!(
            "a client could not be built on the executor: {error}"
        )],
        Ok(account) => read_your_writes_calls(server, &account).await,
    };
    report("read-your-writes", failures)
}

async fn read_your_writes_calls(server: &Server, account: &crate::AccountClient) -> Vec<String> {
    let mut failures = Vec::new();
    server.script(
        RYW_PATH,
        Reply::new(200)
            .header("Fresh-After", RYW_TOKEN)
            .body(RYW_BODY),
    );
    let update = account.operation(&crate::generated::routes::UPDATE_PROJECT, &[&RYW_PROJECT]);
    if let Err(error) = account.execute(update).await {
        return vec![format!(
            "the update failed: {} (HTTP {})",
            error.code(),
            http_status(&error)
        )];
    }
    // The read is answered stale, as a replica that has not applied the write answers it.
    server.script(
        RYW_PATH,
        Reply::new(200)
            .etag("\"ryw\"")
            .header("Freshness", "stale")
            .header("Cache-Control", "private, no-store")
            .body(RYW_BODY),
    );
    match account.projects().get(RYW_PROJECT).await {
        Ok(project) if project.name == "Written" => {}
        Ok(project) => failures.push(format!("the read came back as {:?}", project.name)),
        Err(error) => failures.push(format!(
            "the read failed: {} (HTTP {})",
            error.code(),
            http_status(&error)
        )),
    }
    let reads: Vec<Received> = server
        .received(RYW_PATH)
        .into_iter()
        .filter(|seen| seen.method == "GET")
        .collect();
    match reads.first() {
        None => failures.push("the read never reached the server".into()),
        Some(read) => {
            let carried: Vec<&str> = read
                .headers
                .iter()
                .filter(|(name, _)| name.eq_ignore_ascii_case("fresh-after"))
                .map(|(_, value)| value.as_str())
                .collect();
            if carried != [RYW_TOKEN] {
                failures.push(format!(
                    "the read reached the server with Fresh-After {carried:?}, not {RYW_TOKEN:?} exactly once: the executor must return the update's header and send the read's as given"
                ));
            }
        }
    }
    let cache_only = account
        .with_request_options(RequestOptions::new().header("Cache-Control", "only-if-cached"));
    match cache_only.projects().get(RYW_PROJECT).await {
        Err(error) if error.code() == ErrorCode::CacheMiss => {}
        Ok(_) => failures.push(
            "a cache-only read after the stale answer was answered: the executor stored a 2xx carrying Freshness: stale".into(),
        ),
        Err(error) => failures.push(format!(
            "the cache-only read surfaced {} (HTTP {}), not cache_miss",
            error.code(),
            http_status(&error)
        )),
    }
    failures
}

/// The URL fresh-after-store reads: one no other case reads.
const FAS_PATH: &str = "/fresh-after-store/plain.json";
/// The entity tags and bodies of the two versions fresh-after-store's server answers with.
const FAS_ETAGS: [&str; 2] = ["\"fresh-after-store-1\"", "\"fresh-after-store-2\""];
const FAS_BODIES: [&str; 2] = [r#"{"fetched":1}"#, r#"{"fetched":2}"#];
/// Fresh for an hour: a store's copy is fresh whenever the case reads it.
const FAS_CACHE_CONTROL: &str = "private, max-age=3600";
/// The token fresh-after-store's reads carry, and the one its version 2 is answered with.
const FAS_SENT_TOKEN: &str = "v1.conformance-fresh-after-store";
const FAS_EARNED_TOKEN: &str = "v1.conformance-fresh-after-store-earned";
/// The response headers no store keeps: each describes one exchange.
const FAS_CLAIMS: [&str; 2] = ["Freshness", "Fresh-After"];

/// What fresh-after-store's server answers a read with at a version, 1 or 2.
fn fas_version(version: usize) -> Reply {
    Reply::new(200)
        .header("Content-Type", "application/json")
        .header("Cache-Control", FAS_CACHE_CONTROL)
        .etag(FAS_ETAGS[version - 1])
        .body(FAS_BODIES[version - 1])
}

/// What one of fresh-after-store's reads came back with.
enum FasRead {
    /// A 2xx: the version its body names, if it names one, and the freshness claims it
    /// carries.
    Hit(Option<u64>, Vec<&'static str>),
    Miss,
    Other(String),
}

impl fmt::Display for FasRead {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            FasRead::Hit(Some(version), _) => write!(f, "answered version {version}"),
            FasRead::Hit(None, _) => write!(f, "answered version unknown"),
            FasRead::Miss => write!(f, "missed"),
            FasRead::Other(what) => write!(f, "{what}"),
        }
    }
}

/// One `execute` of fresh-after-store's URL, carrying `cache_control` and `Fresh-After` when
/// given. A miss is `CacheMiss` or the origin's 504 to `only-if-cached`, as cache-miss takes it.
async fn fas_read(
    server: &Server,
    executor: &Arc<dyn RequestExecutor>,
    cache_control: Option<&'static str>,
    fresh_after: bool,
) -> FasRead {
    let Some(mut sent) = request(server, "FreshAfterStore", Method::GET, FAS_PATH, true) else {
        return FasRead::Other("could not be built".into());
    };
    if let Some(directive) = cache_control {
        sent.headers.insert(
            crate::http::header::CACHE_CONTROL,
            HeaderValue::from_static(directive),
        );
    }
    if fresh_after {
        sent.headers
            .insert("fresh-after", HeaderValue::from_static(FAS_SENT_TOKEN));
    }
    let cache_only = cache_control == Some("only-if-cached");
    match executor.execute(sent).await {
        Err(ExecutorError::CacheMiss) => FasRead::Miss,
        Ok(answer) if cache_only && answer.status == StatusCode::GATEWAY_TIMEOUT => FasRead::Miss,
        Ok(answer) if answer.status.is_success() => FasRead::Hit(
            serde_json::from_slice::<serde_json::Value>(&answer.body)
                .ok()
                .and_then(|body| body.get("fetched").and_then(serde_json::Value::as_u64)),
            FAS_CLAIMS
                .into_iter()
                .filter(|claim| answer.headers.contains_key(*claim))
                .collect(),
        ),
        Ok(answer) => FasRead::Other(format!("came back {}", answer.status.as_u16())),
        Err(error) => FasRead::Other(format!("failed: {error}")),
    }
}

/// The reads of fresh-after-store's URL that reached the server, cache-only ones aside.
fn fas_network_reads(server: &Server) -> Vec<Received> {
    server
        .received(FAS_PATH)
        .into_iter()
        .filter(|seen| seen.method == "GET" && !carries_only_if_cached(&seen.headers))
        .collect()
}

/// Whether a request that reached the server named `etag` in its `If-None-Match`.
fn fas_validates(seen: &Received, etag: &str) -> bool {
    seen.header("if-none-match")
        .is_some_and(|sent| sent.split(',').any(|tag| tag.trim() == etag))
}

/// A GET carrying `Fresh-After` goes to the origin, revalidates and is stored, and no
/// freshness claim is stored (SPEC §13 "Cache Policy and Reactive Reads", "Reads that carry
/// `Fresh-After`"). Six direct `execute`s on a URL no other case reads: a plain read stores
/// version 1, fresh for an hour; a network-only read shows whether the executor sends
/// validators; a cache-only read whether it has a store. Then a read under the default
/// policy carrying `Fresh-After` and `Cache-Control: no-cache`, as the SDK sends it, must
/// reach the server (validating version 1, when the executor validates) and comes back as its 200 for version 2, carrying the `Freshness: fresh` and
/// token it was answered with; a cache-only read must answer version 2 carrying neither; and a read carrying
/// `Fresh-After` and `Cache-Control: no-cache` must reach the server too, validating version
/// 2, and come back carrying neither from the bare 304 it is answered with. An executor
/// with no store passes by missing both cache-only reads.
async fn fresh_after_store(server: &Server, executor: &Arc<dyn RequestExecutor>) -> CaseReport {
    report(
        "fresh-after-store",
        fresh_after_store_steps(server, executor).await,
    )
}

#[allow(clippy::too_many_lines)]
async fn fresh_after_store_steps(
    server: &Server,
    executor: &Arc<dyn RequestExecutor>,
) -> Vec<String> {
    let mut failures = Vec::new();
    // (1) Version 1, fresh for an hour, stored by a plain read.
    server.script(FAS_PATH, fas_version(1));
    match fas_read(server, executor, None, false).await {
        FasRead::Hit(Some(1), _) => {}
        other => return vec![format!("step 1: the plain read {other}, not version 1")],
    }
    // (2) Network-only: whether the executor sends validators.
    match fas_read(server, executor, Some("no-cache"), false).await {
        FasRead::Hit(Some(1), _) => {}
        other => {
            return vec![format!(
                "step 2: the network-only read {other}, not version 1"
            )];
        }
    }
    let validates = fas_network_reads(server)
        .last()
        .is_some_and(|seen| fas_validates(seen, FAS_ETAGS[0]));
    // (3) Cache-only: whether it has a store.
    let stores = match fas_read(server, executor, Some("only-if-cached"), false).await {
        FasRead::Hit(Some(1), _) => true,
        FasRead::Miss => false,
        other => {
            return vec![format!(
                "step 3: the cache-only read after the first read {other}, not version 1 or a miss"
            )];
        }
    };

    // (4) A read carrying Fresh-After and no-cache, as the SDK sends it: never answered from
    // the store, still revalidated, its 200 stored.
    server.script(
        FAS_PATH,
        fas_version(2)
            .header("Freshness", "fresh")
            .header("Fresh-After", FAS_EARNED_TOKEN),
    );
    let before = fas_network_reads(server).len();
    let answered = fas_read(server, executor, Some("no-cache"), true).await;
    let reads = fas_network_reads(server);
    if reads.len() == before {
        return vec![format!(
            "step 4: a GET carrying Fresh-After and Cache-Control: no-cache {answered} without reaching the server: a store answered it from a copy that predates the write; it must go to the origin"
        )];
    }
    if validates
        && !reads
            .last()
            .is_some_and(|seen| fas_validates(seen, FAS_ETAGS[0]))
    {
        failures.push(
            "step 4: a GET carrying Fresh-After reached the server without If-None-Match for ETag 1, though the network-only read sent it: a store must still revalidate such a read, not step aside".into(),
        );
    }
    match &answered {
        FasRead::Hit(Some(2), claims) if claims.len() == FAS_CLAIMS.len() => {}
        FasRead::Hit(Some(2), claims) => {
            let dropped: Vec<&str> = FAS_CLAIMS
                .into_iter()
                .filter(|claim| !claims.contains(claim))
                .collect();
            failures.push(format!(
                "step 4: a GET carrying Fresh-After, answered 200 with {}, came back without {}: the executor returns the server's 200 with both headers, which the SDK captures and confirms from",
                FAS_CLAIMS.join(" and "),
                dropped.join(" and ")
            ));
        }
        other => failures.push(format!(
            "step 4: a GET carrying Fresh-After, answered 200 with version 2, {other}"
        )),
    }

    // (5) Cache-only: version 2, carrying no freshness claim.
    match fas_read(server, executor, Some("only-if-cached"), false).await {
        FasRead::Miss if !stores => {}
        FasRead::Hit(version, claims) => {
            if stores && version != Some(2) {
                failures.push(format!(
                    "step 5: the cache-only read after a GET carrying Fresh-After was answered version 2 answered version {}: a store must store that read's 2xx, not step aside for it",
                    version.map_or_else(|| "unknown".to_string(), |version| version.to_string())
                ));
            }
            if !claims.is_empty() {
                failures.push(format!(
                    "step 5: the cache-only read carried {}: a store must keep neither Freshness nor Fresh-After",
                    claims.join(" and ")
                ));
            }
        }
        other => failures.push(format!(
            "step 5: the cache-only read after a GET carrying Fresh-After {other}, not version 2"
        )),
    }

    // (6) Fresh-After and no-cache, as the SDK sends them: to the origin, validating version 2,
    // and answered by a bare 304 that carries no claim, so the answer carries none.
    server.script(FAS_PATH, fas_version(2));
    let before = fas_network_reads(server).len();
    let answered = fas_read(server, executor, Some("no-cache"), true).await;
    let reads = fas_network_reads(server);
    if reads.len() == before {
        failures.push(format!(
            "step 6: a GET carrying Fresh-After and Cache-Control: no-cache {answered} without reaching the server"
        ));
        return failures;
    }
    if validates
        && !reads
            .last()
            .is_some_and(|seen| fas_validates(seen, FAS_ETAGS[1]))
    {
        failures.push(
            "step 6: a GET carrying Fresh-After and Cache-Control: no-cache reached the server without If-None-Match for ETag 2: the store did not hold step 4's 200".into(),
        );
    }
    match answered {
        FasRead::Hit(Some(2), claims) if claims.is_empty() => {}
        FasRead::Hit(Some(2), claims) => failures.push(format!(
            "step 6: a GET carrying Fresh-After, answered by a 304 with no freshness claim, came back carrying {}: a store must answer a 304 with the 304's Freshness and Fresh-After, never the stored response's",
            claims.join(" and ")
        )),
        other => failures.push(format!(
            "step 6: a GET carrying Fresh-After and Cache-Control: no-cache {other}, not version 2"
        )),
    }
    failures
}

fn report(name: &'static str, failures: Vec<String>) -> CaseReport {
    CaseReport { name, failures }
}

/// What the loopback server answers on a path.
#[derive(Clone)]
struct Reply {
    status: u16,
    headers: Vec<(String, String)>,
    body: Bytes,
    held: Option<Duration>,
    /// An entity tag: a request whose `If-None-Match` names it is answered 304, no body.
    etag: Option<&'static str>,
    /// The query the request must carry: one without it is answered 404.
    query: Option<&'static str>,
}

impl Reply {
    fn new(status: u16) -> Reply {
        Reply {
            status,
            headers: Vec::new(),
            body: Bytes::new(),
            held: None,
            etag: None,
            query: None,
        }
    }

    fn only_with_query(mut self, query: &'static str) -> Reply {
        self.query = Some(query);
        self
    }

    fn etag(mut self, etag: &'static str) -> Reply {
        self.etag = Some(etag);
        self.headers.push(("ETag".to_string(), etag.to_string()));
        self
    }

    fn header(mut self, name: &str, value: &str) -> Reply {
        self.headers.push((name.to_string(), value.to_string()));
        self
    }

    fn body(mut self, body: &'static str) -> Reply {
        self.body = Bytes::from_static(body.as_bytes());
        self
    }

    fn held(mut self, held: Duration) -> Reply {
        self.held = Some(held);
        self
    }
}

/// One request as it arrived.
#[derive(Clone)]
struct Received {
    method: String,
    target: String,
    headers: Vec<(String, String)>,
    body: Bytes,
}

impl Received {
    fn header(&self, name: &str) -> Option<&str> {
        self.headers
            .iter()
            .find(|(candidate, _)| candidate.eq_ignore_ascii_case(name))
            .map(|(_, value)| value.as_str())
    }
}

#[derive(Default)]
struct State {
    replies: HashMap<String, Reply>,
    received: Vec<Received>,
    closed_early: Vec<String>,
    /// The one exchange to hold until the case releases it, while armed.
    hold: Option<Hold>,
}

/// An exchange to hold: the next request for `path` whose `If-None-Match` names
/// `validator`. It engages once, and is answered `reply` when the case sends on, or drops,
/// the release's other end.
struct Hold {
    path: String,
    validator: &'static str,
    reply: Reply,
    arrived: oneshot::Sender<()>,
    release: oneshot::Receiver<()>,
}

/// The case's ends of an armed [`Hold`]: `arrived` fires once a request engages it, and
/// sending on or dropping `release` lets the held reply go.
struct Holding {
    arrived: oneshot::Receiver<()>,
    release: Option<oneshot::Sender<()>>,
}

impl Holding {
    fn release(&mut self) {
        if let Some(release) = self.release.take() {
            let _ = release.send(());
        }
    }
}

/// A minimal HTTP/1.1 server on 127.0.0.1: one request per connection, answered from the
/// script by path and closed. Each connection is served on a task of its own, so a held
/// exchange never keeps the next connection waiting.
struct Server {
    base: Url,
    state: Arc<Mutex<State>>,
    task: tokio::task::JoinHandle<()>,
}

impl Drop for Server {
    fn drop(&mut self) {
        self.task.abort();
    }
}

impl Server {
    async fn start() -> std::io::Result<Server> {
        let listener = TcpListener::bind("127.0.0.1:0").await?;
        let port = listener.local_addr()?.port();
        let base =
            Url::parse(&format!("http://127.0.0.1:{port}/")).map_err(std::io::Error::other)?;
        let state = Arc::new(Mutex::new(State::default()));
        let shared = state.clone();
        let task = tokio::spawn(async move {
            while let Ok((socket, _)) = listener.accept().await {
                let state = shared.clone();
                tokio::spawn(async move {
                    let _ = serve(socket, state).await;
                });
            }
        });
        Ok(Server { base, state, task })
    }

    fn script(&self, path: &str, reply: Reply) {
        if let Ok(mut state) = self.state.lock() {
            state.replies.insert(path.to_string(), reply);
        }
    }

    fn received(&self, path: &str) -> Vec<Received> {
        self.state
            .lock()
            .map(|state| {
                state
                    .received
                    .iter()
                    .filter(|seen| seen.target.split('?').next() == Some(path))
                    .cloned()
                    .collect()
            })
            .unwrap_or_default()
    }

    /// Arms a [`Hold`] on `path` for a request carrying `validator`, replacing any armed one.
    fn hold(&self, path: &str, validator: &'static str, reply: Reply) -> Holding {
        let (arrived, arrival) = oneshot::channel();
        let (release, released) = oneshot::channel();
        if let Ok(mut state) = self.state.lock() {
            state.hold = Some(Hold {
                path: path.to_string(),
                validator,
                reply,
                arrived,
                release: released,
            });
        }
        Holding {
            arrived: arrival,
            release: Some(release),
        }
    }

    /// Disarms the hold, if no request has engaged it.
    fn unhold(&self) {
        if let Ok(mut state) = self.state.lock() {
            state.hold = None;
        }
    }

    /// How many held exchanges for `path` closed before their answer: one per arrival.
    fn closed_early(&self, path: &str) -> usize {
        self.state.lock().map_or(0, |state| {
            state
                .closed_early
                .iter()
                .filter(|closed| *closed == path)
                .count()
        })
    }
}

#[allow(clippy::too_many_lines)]
async fn serve(mut socket: TcpStream, state: Arc<Mutex<State>>) -> std::io::Result<()> {
    let mut buffer = BytesMut::with_capacity(16 * 1024);
    let head_end = loop {
        if let Some(end) = find(&buffer, b"\r\n\r\n") {
            break end;
        }
        if socket.read_buf(&mut buffer).await? == 0 {
            return Ok(());
        }
    };
    let head = String::from_utf8_lossy(&buffer[..head_end]).to_string();
    let _ = buffer.split_to(head_end + 4);
    let mut lines = head.split("\r\n");
    let mut first = lines.next().unwrap_or_default().split(' ');
    let method = first.next().unwrap_or_default().to_string();
    let target = first.next().unwrap_or_default().to_string();
    let headers: Vec<(String, String)> = lines
        .filter_map(|line| line.split_once(':'))
        .map(|(name, value)| (name.trim().to_string(), value.trim().to_string()))
        .collect();
    let header = |name: &str| {
        headers
            .iter()
            .find(|(candidate, _)| candidate.eq_ignore_ascii_case(name))
            .map(|(_, value)| value.clone())
    };
    if header("expect").is_some_and(|value| value.eq_ignore_ascii_case("100-continue")) {
        socket.write_all(b"HTTP/1.1 100 Continue\r\n\r\n").await?;
    }
    let body = if header("transfer-encoding")
        .is_some_and(|value| value.to_ascii_lowercase().contains("chunked"))
    {
        read_chunked(&mut socket, &mut buffer).await?
    } else {
        let length: usize = header("content-length")
            .and_then(|value| value.parse().ok())
            .unwrap_or(0);
        while buffer.len() < length {
            if socket.read_buf(&mut buffer).await? == 0 {
                break;
            }
        }
        buffer.split_to(length.min(buffer.len())).freeze()
    };
    let path = target.split('?').next().unwrap_or_default().to_string();
    let if_none_match = header("if-none-match");
    // RFC 9111 §5.2.1.7: nothing is stored here, so a request carrying only-if-cached is a
    // 504 whatever the path is scripted with.
    let only_if_cached = carries_only_if_cached(&headers);
    let query = target.split_once('?').map(|(_, query)| query.to_string());
    let names = |validator: &str| {
        if_none_match
            .as_deref()
            .is_some_and(|sent| sent.split(',').any(|tag| tag.trim() == validator))
    };
    let (reply, hold) = {
        let mut state = state
            .lock()
            .map_err(|_| std::io::Error::other("poisoned"))?;
        state.received.push(Received {
            method,
            target,
            headers,
            body,
        });
        let engaged = !only_if_cached
            && state
                .hold
                .as_ref()
                .is_some_and(|hold| hold.path == path && names(hold.validator));
        let hold = if engaged { state.hold.take() } else { None };
        let reply = if only_if_cached {
            Reply::new(504)
        } else {
            state
                .replies
                .get(&path)
                .cloned()
                .unwrap_or_else(|| Reply::new(404))
        };
        (reply, hold)
    };
    if let Some(hold) = hold {
        // Held until the case releases it (or drops its end), then answered as armed; a
        // client that closes the connection first ends it.
        let _ = hold.arrived.send(());
        let mut probe = [0_u8; 1];
        tokio::select! {
            _ = hold.release => {}
            read = socket.read(&mut probe) => {
                if matches!(read, Ok(0) | Err(_)) {
                    if let Ok(mut state) = state.lock() {
                        state.closed_early.push(path);
                    }
                    return Ok(());
                }
            }
        }
        return respond(&mut socket, &hold.reply).await;
    }
    let reply = match reply.query {
        Some(required) if query.as_deref() != Some(required) => Reply::new(404),
        _ => reply,
    };
    let reply = match reply.etag {
        Some(etag) if names(etag) => Reply::new(304).header("ETag", etag),
        _ => reply,
    };
    if let Some(held) = reply.held {
        let mut probe = [0_u8; 1];
        tokio::select! {
            () = tokio::time::sleep(held) => {}
            read = socket.read(&mut probe) => {
                if matches!(read, Ok(0) | Err(_)) {
                    if let Ok(mut state) = state.lock() {
                        state.closed_early.push(path);
                    }
                    return Ok(());
                }
            }
        }
    }
    respond(&mut socket, &reply).await
}

/// Writes `reply` and closes the connection.
async fn respond(socket: &mut TcpStream, reply: &Reply) -> std::io::Result<()> {
    let reason = StatusCode::from_u16(reply.status)
        .ok()
        .and_then(|status| status.canonical_reason())
        .unwrap_or("Status");
    let mut out = format!("HTTP/1.1 {} {reason}\r\n", reply.status);
    for (name, value) in &reply.headers {
        out.push_str(name);
        out.push_str(": ");
        out.push_str(value);
        out.push_str("\r\n");
    }
    out.push_str("Content-Length: ");
    out.push_str(&reply.body.len().to_string());
    out.push_str("\r\nConnection: close\r\n\r\n");
    socket.write_all(out.as_bytes()).await?;
    socket.write_all(&reply.body).await?;
    socket.shutdown().await
}

/// Whether any of a request's `Cache-Control` lines carries `only-if-cached`: repeated lines
/// combine (RFC 9110 §5.3).
fn carries_only_if_cached(headers: &[(String, String)]) -> bool {
    headers
        .iter()
        .filter(|(name, _)| name.eq_ignore_ascii_case("cache-control"))
        .flat_map(|(_, value)| value.split(','))
        .any(|directive| directive.trim().eq_ignore_ascii_case("only-if-cached"))
}

async fn read_chunked(socket: &mut TcpStream, buffer: &mut BytesMut) -> std::io::Result<Bytes> {
    let mut body = BytesMut::new();
    loop {
        let line_end = loop {
            if let Some(end) = find(buffer, b"\r\n") {
                break end;
            }
            if socket.read_buf(buffer).await? == 0 {
                return Ok(body.freeze());
            }
        };
        let line = String::from_utf8_lossy(&buffer[..line_end]).to_string();
        let _ = buffer.split_to(line_end + 2);
        let size =
            usize::from_str_radix(line.split(';').next().unwrap_or("0").trim(), 16).unwrap_or(0);
        while buffer.len() < size + 2 {
            if socket.read_buf(buffer).await? == 0 {
                return Ok(body.freeze());
            }
        }
        body.extend_from_slice(&buffer[..size]);
        let _ = buffer.split_to(size + 2);
        if size == 0 {
            return Ok(body.freeze());
        }
    }
}

fn find(haystack: &[u8], needle: &[u8]) -> Option<usize> {
    haystack
        .windows(needle.len())
        .position(|window| window == needle)
}
