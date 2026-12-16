#![allow(dead_code, unreachable_pub, clippy::unwrap_used, clippy::expect_used)]

use std::sync::{Arc, Mutex};

use std::time::Duration;

use async_trait::async_trait;
use basecamp_sdk::hooks::{Hooks, OperationInfo, OperationResult, RequestInfo, RequestResult};
use basecamp_sdk::http::{Body, HttpClient, Request, Response, StatusCode};
use basecamp_sdk::{AccountClient, Client, Config, Error};
use bytes::Bytes;
use wiremock::MockServer;

pub const PROJECT: &str = r#"{"id": 12345, "name": "Test Project", "status": "active", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z", "url": "https://3.basecampapi.com/999/projects/12345.json", "app_url": "https://3.basecamp.com/999/projects/12345", "dock": [], "bookmarked": false, "purpose": "topic", "clients_enabled": false, "description": ""}"#;

pub fn project(id: i64) -> serde_json::Value {
    let mut value: serde_json::Value = serde_json::from_str(PROJECT).unwrap();
    value["id"] = serde_json::json!(id);
    value["name"] = serde_json::json!(format!("Project {id}"));
    value
}

pub fn account(server: &MockServer) -> AccountClient {
    account_with(server, Config::default())
}

pub fn account_with(server: &MockServer, config: Config) -> AccountClient {
    Client::builder(
        config
            .with_base_url(server.uri())
            .with_timeout(std::time::Duration::from_secs(86_400)),
    )
    .access_token("test-token")
    .build()
    .unwrap()
    .for_account("999")
}

/// An [`HttpClient`] that answers from a script and remembers what it was sent.
pub struct Scripted {
    answers: Mutex<Vec<Answer>>,
    pub sent: Mutex<Vec<Request<Bytes>>>,
}

pub enum Answer {
    Status(u16, Vec<(&'static str, &'static str)>, &'static str),
    NetworkError,
    /// The transport's per-attempt timeout elapsed.
    Timeout,
    /// No answer ever comes: what an operation deadline cuts short.
    Hang,
    /// A status and headers arrive, then the connection breaks while the body streams.
    BrokenBody(u16),
    /// As `BrokenBody`, with these headers on the status.
    BrokenBodyWith(u16, Vec<(&'static str, &'static str)>),
    /// A status and headers arrive, then the body never does.
    StalledBody(u16),
    /// A status and headers arrive, then a body that is always ready with an empty piece.
    EmptyChunks(u16),
    /// A status and headers arrive, then the body's read reports the operation deadline.
    DeadlineBody(u16),
}

impl Scripted {
    pub fn new(answers: Vec<Answer>) -> Arc<Scripted> {
        Arc::new(Scripted {
            answers: Mutex::new(answers),
            sent: Mutex::new(Vec::new()),
        })
    }

    pub fn sent_count(&self) -> usize {
        self.sent.lock().unwrap().len()
    }
}

#[async_trait]
impl HttpClient for Scripted {
    async fn send(&self, request: Request<Bytes>) -> Result<Response<Body>, Error> {
        let (method, uri, headers, body) = (
            request.method().clone(),
            request.uri().clone(),
            request.headers().clone(),
            request.body().clone(),
        );
        let mut copy = Request::builder()
            .method(method)
            .uri(uri)
            .body(body)
            .unwrap();
        *copy.headers_mut() = headers;
        self.sent.lock().unwrap().push(copy);
        let answer = {
            let mut answers = self.answers.lock().unwrap();
            assert!(!answers.is_empty(), "no scripted answer left");
            answers.remove(0)
        };
        match answer {
            Answer::NetworkError => Err(Error::network(std::io::Error::other("connection reset"))),
            Answer::Timeout => Err(Error::network_timeout(std::io::Error::new(
                std::io::ErrorKind::TimedOut,
                "operation timed out",
            ))),
            Answer::Hang => std::future::pending().await,
            Answer::StalledBody(status) => {
                let mut response =
                    Response::new(Body::from_stream(futures_util::stream::pending(), None));
                *response.status_mut() = StatusCode::from_u16(status).unwrap();
                Ok(response)
            }
            Answer::EmptyChunks(status) => {
                let chunks = futures_util::stream::repeat_with(|| Ok(Bytes::new()));
                let mut response = Response::new(Body::from_stream(chunks, None));
                *response.status_mut() = StatusCode::from_u16(status).unwrap();
                Ok(response)
            }
            Answer::DeadlineBody(status) => {
                let chunks = futures_util::stream::iter([Err(Error::deadline_exceeded(
                    Duration::from_secs(1),
                ))]);
                let mut response = Response::new(Body::from_stream(chunks, None));
                *response.status_mut() = StatusCode::from_u16(status).unwrap();
                Ok(response)
            }
            Answer::BrokenBodyWith(status, headers) => {
                let chunks = futures_util::stream::iter([
                    Ok(Bytes::from_static(b"{\"id\": 1")),
                    Err(Error::network(std::io::Error::other("connection reset"))),
                ]);
                let mut response = Response::new(Body::from_stream(chunks, None));
                *response.status_mut() = StatusCode::from_u16(status).unwrap();
                for (name, value) in headers {
                    response.headers_mut().insert(name, value.parse().unwrap());
                }
                Ok(response)
            }
            Answer::BrokenBody(status) => {
                let chunks = futures_util::stream::iter([
                    Ok(Bytes::from_static(b"{\"id\": 1")),
                    Err(Error::network(std::io::Error::other("connection reset"))),
                ]);
                let mut response = Response::new(Body::from_stream(chunks, None));
                *response.status_mut() = StatusCode::from_u16(status).unwrap();
                Ok(response)
            }
            Answer::Status(status, headers, body) => {
                let mut response = Response::new(Body::from(body));
                *response.status_mut() = StatusCode::from_u16(status).unwrap();
                for (name, value) in headers {
                    response.headers_mut().insert(name, value.parse().unwrap());
                }
                Ok(response)
            }
        }
    }
}

/// A client whose every request, a download's second hop included, goes to `script`: the
/// script names itself the hop-2 transport too (SPEC §14 "Hop Transports"), so a scripted
/// redirect is answered from the script rather than dialled.
pub fn scripted_account(script: Arc<Scripted>, config: Config) -> AccountClient {
    Client::builder(
        config
            .with_base_url("https://3.basecampapi.com")
            .with_timeout(std::time::Duration::from_secs(86_400)),
    )
    .access_token("test-token")
    .http_client(script.clone())
    .signed_download_client(script)
    .build()
    .unwrap()
    .for_account("999")
}

/// Hooks that write every callback down, in order.
#[derive(Default)]
pub struct HookLog(pub Mutex<Vec<String>>);

impl HookLog {
    pub fn lines(&self) -> Vec<String> {
        self.0.lock().unwrap().clone()
    }

    fn push(&self, line: String) {
        self.0.lock().unwrap().push(line);
    }
}

impl Hooks for HookLog {
    fn on_operation_start(&self, info: &OperationInfo) {
        self.push(format!(
            "op start {} project={:?} resource={:?}",
            info.operation, info.project_id, info.resource_id
        ));
    }

    fn on_operation_end(&self, info: &OperationInfo, result: &OperationResult<'_>) {
        self.push(format!(
            "op end {} ok={}",
            info.operation,
            result.error.is_none()
        ));
    }

    fn on_request_start(&self, info: &RequestInfo) {
        self.push(format!("req start {}", info.attempt));
    }

    fn on_request_end(&self, info: &RequestInfo, result: &RequestResult<'_>) {
        self.push(format!(
            "req end {} {:?} {}",
            info.attempt,
            result.status.map(|s| s.as_u16()),
            result
                .error
                .map_or("ok".to_string(), |e| e.code().to_string())
        ));
    }

    fn on_retry(&self, info: &RequestInfo, next: u32, _error: &Error, delay: Duration) {
        self.push(format!("retry {} -> {next} in {delay:?}", info.attempt));
    }
}

/// A loopback address that resets every connection unanswered, a transport error, for as
/// long as the returned guard lives.
///
/// It holds its listener, so no other socket can be given its port meanwhile. Binding a
/// listener only to read its address and drop it does not: the freed port goes to the next
/// `MockServer` a parallel test starts, and a request meant to fail, credentials and all,
/// lands on that test's server instead. (A socket bound and never listening would refuse
/// connections on Linux, but macOS lets them time out.)
pub async fn unanswering_address() -> Unanswering {
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let address = listener.local_addr().unwrap();
    let task = tokio::spawn(async move {
        while let Ok((stream, _)) = listener.accept().await {
            // Reset, not closed: no TIME_WAIT left holding a port.
            let _ = stream.set_zero_linger();
            drop(stream);
        }
    });
    Unanswering { address, task }
}

/// How a [`storage`] server answers a download's second hop.
#[derive(Clone, Copy)]
pub enum Serve {
    /// Reads the request and never answers.
    Hold,
    /// Sends headers, then `chunks` chunks of `size` bytes, one every `every`.
    Dribble {
        chunks: usize,
        size: usize,
        every: Duration,
    },
    /// Sends headers declaring more than it sends, then `chunks` chunks, then stalls.
    Stall {
        chunks: usize,
        size: usize,
        every: Duration,
    },
}

/// A storage host on a real loopback socket, for a download's second hop: it reads each
/// request to the end of its headers and answers as `serve` says. Connections are served
/// one at a time and held by the task, so a held one stays open until the guard drops.
pub async fn storage(serve: Serve) -> Storage {
    use tokio::io::{AsyncReadExt, AsyncWriteExt};
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let address = listener.local_addr().unwrap();
    let task = tokio::spawn(async move {
        while let Ok((mut stream, _)) = listener.accept().await {
            let _ = stream.set_nodelay(true);
            let mut request = Vec::new();
            let mut buffer = [0u8; 1024];
            while !request.windows(4).any(|window| window == b"\r\n\r\n") {
                match stream.read(&mut buffer).await {
                    Ok(0) | Err(_) => break,
                    Ok(read) => request.extend_from_slice(&buffer[..read]),
                }
            }
            let (chunks, size, every, declared) = match serve {
                Serve::Hold => {
                    std::future::pending::<()>().await;
                    unreachable!()
                }
                Serve::Dribble {
                    chunks,
                    size,
                    every,
                } => (chunks, size, every, chunks * size),
                Serve::Stall {
                    chunks,
                    size,
                    every,
                } => (chunks, size, every, (chunks + 1) * size),
            };
            let head = format!(
                "HTTP/1.1 200 OK\r\ncontent-type: application/octet-stream\r\ncontent-length: {declared}\r\nconnection: close\r\n\r\n"
            );
            if stream.write_all(head.as_bytes()).await.is_err() {
                continue;
            }
            for _ in 0..chunks {
                tokio::time::sleep(every).await;
                if stream.write_all(&vec![b'x'; size]).await.is_err() {
                    break;
                }
                let _ = stream.flush().await;
            }
            if declared > chunks * size {
                std::future::pending::<()>().await;
            }
        }
    });
    Storage { address, task }
}

/// The guard [`storage`] returns; dropping it closes the listener and any held connection.
pub struct Storage {
    pub address: std::net::SocketAddr,
    task: tokio::task::JoinHandle<()>,
}

impl Storage {
    /// A signed URL on this host, its signature a credential the tests look for.
    pub fn signed_url(&self) -> String {
        format!(
            "http://{}/signed/logo.png?X-Amz-Signature=SECRET",
            self.address
        )
    }
}

impl Drop for Storage {
    fn drop(&mut self) {
        self.task.abort();
    }
}

/// The guard [`unanswering_address`] returns; dropping it frees the port.
pub struct Unanswering {
    pub address: std::net::SocketAddr,
    task: tokio::task::JoinHandle<()>,
}

impl Drop for Unanswering {
    fn drop(&mut self) {
        self.task.abort();
    }
}

/// An [`HttpClient`] over the shipped one that remembers the path of each request it sends:
/// a caller's named hop-2 transport, in the download tests.
#[cfg(feature = "reqwest")]
pub struct Recording {
    inner: basecamp_sdk::http::ReqwestClient,
    paths: Mutex<Vec<String>>,
}

#[cfg(feature = "reqwest")]
impl Recording {
    pub fn new() -> Arc<Recording> {
        Arc::new(Recording {
            inner: basecamp_sdk::http::ReqwestClient::with_timeout(Duration::from_secs(86_400))
                .unwrap(),
            paths: Mutex::new(Vec::new()),
        })
    }

    pub fn paths(&self) -> Vec<String> {
        self.paths.lock().unwrap().clone()
    }
}

#[cfg(feature = "reqwest")]
#[async_trait]
impl HttpClient for Recording {
    async fn send(&self, request: Request<Bytes>) -> Result<Response<Body>, Error> {
        self.paths
            .lock()
            .unwrap()
            .push(request.uri().path().to_string());
        self.inner.send(request).await
    }
}

/// An app executor that answers every request with a 302 to one URL.
pub struct Redirecting(pub String);

#[async_trait]
impl basecamp_sdk::RequestExecutor for Redirecting {
    async fn execute(
        &self,
        _request: basecamp_sdk::ExecutorRequest,
    ) -> Result<basecamp_sdk::ExecutorResponse, basecamp_sdk::ExecutorError> {
        let mut headers = basecamp_sdk::http::HeaderMap::new();
        headers.insert("location", self.0.parse().unwrap());
        Ok(basecamp_sdk::ExecutorResponse::new(
            StatusCode::FOUND,
            headers,
            Bytes::new(),
        ))
    }
}
