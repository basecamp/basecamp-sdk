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
        cache_miss(&server, &executor, &account).await,
        revalidation(&server, &executor, &account).await,
        streaming_body(&server, &executor).await,
        cancellation(&server, &executor, &account).await,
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
        let mut reply = Reply::new(*status).body(r#"{"error":"conformance"}"#);
        if *status == 429 {
            reply = reply.header("Retry-After", "1");
        }
        if *status == 304 {
            reply = Reply::new(304);
        }
        server.script(&path, reply);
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
            // Any Cache-Control line may carry it: repeated lines combine (RFC 9110 §5.3).
            let carried = seen
                .headers
                .iter()
                .filter(|(name, _)| name.eq_ignore_ascii_case("cache-control"))
                .flat_map(|(_, value)| value.split(','))
                .any(|directive| directive.trim().eq_ignore_ascii_case("only-if-cached"));
            if !carried {
                failures.push(format!("{path} reached the origin without only-if-cached"));
            }
        }
    }
    report("cache-miss", failures)
}

/// A project the client decodes: what the revalidation case's server answers.
const PROJECT: &str = r#"{"id": 6000, "name": "Revalidated", "status": "active", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z", "url": "https://3.basecampapi.com/999/projects/6000.json", "app_url": "https://3.basecamp.com/999/projects/6000", "dock": [], "bookmarked": false, "purpose": "topic", "clients_enabled": false, "description": ""}"#;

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
}

impl Reply {
    fn new(status: u16) -> Reply {
        Reply {
            status,
            headers: Vec::new(),
            body: Bytes::new(),
            held: None,
            etag: None,
        }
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
}

/// A minimal HTTP/1.1 server on 127.0.0.1: one request per connection, answered from the
/// script by path and closed.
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
    let reply = {
        let mut state = state
            .lock()
            .map_err(|_| std::io::Error::other("poisoned"))?;
        state.received.push(Received {
            method,
            target,
            headers,
            body,
        });
        state
            .replies
            .get(&path)
            .cloned()
            .unwrap_or_else(|| Reply::new(404))
    };
    let reply = match (reply.etag, if_none_match) {
        (Some(etag), Some(sent)) if sent.split(',').any(|tag| tag.trim() == etag) => {
            Reply::new(304).header("ETag", etag)
        }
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
