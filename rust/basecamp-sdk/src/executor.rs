//! SPEC §13 "Request Executor": the seam above the SDK's own auth, retry and cache loop.
//!
//! Generated operations describe the request as an [`ExecutorRequest`]; a
//! [`RequestExecutor`] decides how to send it. A client built without one uses the
//! [`DefaultExecutor`] — the stack the SDK has always had: credentials and the refreshed
//! 401's replay, SPEC §7's retries, request options' headers and `configure`, and the
//! [`HttpClient`](crate::http::HttpClient) beneath. A client given an executor with
//! [`ClientBuilder::executor`](crate::ClientBuilder::executor) sends every API request
//! through it exactly once and steps aside: no credentials, no retry, no redirect policy.
//! The SDK still builds the request, validates the caller's headers, fires the hooks and
//! maps the answer onto [`Error`].

use std::fmt;
use std::path::{Path, PathBuf};
use std::pin::Pin;
use std::sync::Arc;

use async_trait::async_trait;
use bytes::{Bytes, BytesMut};
use futures_util::{Stream, StreamExt, stream};
use url::Url;

use crate::client::Shared;
use crate::error::{Error, ErrorCode};
use crate::hooks::OperationInfo;
use crate::http::{HeaderMap, Method, StatusCode};
use crate::request_options::RequestOptions;
use crate::retry::DEFAULT_RETRY_CONFIG;
use crate::route::{RetryConfig, Route};

/// The bytes of a [`RequestBody`] as they are read, one chunk at a time.
pub type ByteStream = Pin<Box<dyn Stream<Item = Result<Bytes, std::io::Error>> + Send>>;

/// The upload progress callback: bytes sent so far, and the total when it is known.
type Progress = Arc<dyn Fn(u64, Option<u64>) + Send + Sync>;

/// How big a piece of a file body is read at a time.
const FILE_CHUNK: usize = 64 * 1024;

/// A request body (SPEC §13 "Bodies"): bytes held in memory, a file read as it is sent, or
/// a stream the caller opens on demand — so a large upload is never held whole in memory.
/// Every JSON body is bytes; the raw-body operations (`CreateAttachment`,
/// `CreateCampfireUpload`, `UploadDirectUpload`) also take one the caller builds.
///
/// A file or stream body is opened once per attempt: the default executor calls
/// [`RequestBody::open`] again for a resend, so a stream factory must be able to start
/// over.
#[derive(Clone)]
pub struct RequestBody {
    content_type: String,
    length: Option<u64>,
    source: BodySource,
    on_progress: Option<Progress>,
}

// Asserted, as `RequestOptions`' carrier asserts it, so `Operation` keeps the
// `UnwindSafe` and `RefUnwindSafe` it had before it could carry a body like this. Sound
// for what the SDK does with one: a body is never mutated once built, and the stream
// factory and progress callback are the caller's own code, as unwind-safe as the caller
// made them.
impl std::panic::UnwindSafe for RequestBody {}
impl std::panic::RefUnwindSafe for RequestBody {}

/// Where a [`RequestBody`]'s bytes come from.
#[derive(Clone, Debug)]
#[non_exhaustive]
pub enum BodySource {
    /// Bytes already in memory.
    Bytes(Bytes),
    /// A file, read as it is sent.
    File(PathBuf),
    /// A stream the caller opens, once per attempt.
    Stream(StreamOpener),
}

/// Opens a fresh [`ByteStream`] over a stream body's bytes.
#[derive(Clone)]
pub struct StreamOpener(Arc<dyn Fn() -> ByteStream + Send + Sync>);

// See `RequestBody`'s assertion: the factory is never mutated once built.
impl std::panic::UnwindSafe for StreamOpener {}
impl std::panic::RefUnwindSafe for StreamOpener {}

impl StreamOpener {
    /// A new stream over the body, from its first byte.
    pub fn open(&self) -> ByteStream {
        (self.0)()
    }
}

impl fmt::Debug for StreamOpener {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("StreamOpener")
    }
}

impl RequestBody {
    /// A body held in memory.
    pub fn bytes(content_type: impl Into<String>, bytes: impl Into<Bytes>) -> RequestBody {
        let bytes = bytes.into();
        RequestBody {
            content_type: content_type.into(),
            length: Some(bytes.len() as u64),
            source: BodySource::Bytes(bytes),
            on_progress: None,
        }
    }

    /// A file, read in pieces as it is sent. Its length is the file's size now, when that
    /// can be read; [`RequestBody::with_length`] states it instead.
    pub fn file(content_type: impl Into<String>, path: impl Into<PathBuf>) -> RequestBody {
        let path = path.into();
        let length = std::fs::metadata(&path).ok().map(|metadata| metadata.len());
        RequestBody {
            content_type: content_type.into(),
            length,
            source: BodySource::File(path),
            on_progress: None,
        }
    }

    /// A stream the SDK opens with `open`, once per attempt. Give its length with
    /// [`RequestBody::with_length`] when it is known: a server may need `Content-Length`.
    pub fn stream<F, S>(content_type: impl Into<String>, open: F) -> RequestBody
    where
        F: Fn() -> S + Send + Sync + 'static,
        S: Stream<Item = Result<Bytes, std::io::Error>> + Send + 'static,
    {
        RequestBody {
            content_type: content_type.into(),
            length: None,
            source: BodySource::Stream(StreamOpener(Arc::new(move || {
                Box::pin(open()) as ByteStream
            }))),
            on_progress: None,
        }
    }

    /// The body's length in bytes.
    #[must_use]
    pub fn with_length(mut self, length: u64) -> RequestBody {
        self.length = Some(length);
        self
    }

    /// Reports upload progress: bytes sent so far, and the total when it is known. Called
    /// by whoever sends the body — the default executor as its transport reads each piece,
    /// an app executor through [`RequestBody::open_with_progress`] or
    /// [`RequestBody::report_progress`]. A callback that panics is ignored.
    #[must_use]
    pub fn on_progress(
        mut self,
        on_progress: impl Fn(u64, Option<u64>) + Send + Sync + 'static,
    ) -> RequestBody {
        self.on_progress = Some(Arc::new(on_progress));
        self
    }

    /// The body's content type.
    pub fn content_type(&self) -> &str {
        &self.content_type
    }

    /// The body's length in bytes, when it is known.
    pub fn length(&self) -> Option<u64> {
        self.length
    }

    /// Where the bytes come from.
    pub fn source(&self) -> &BodySource {
        &self.source
    }

    /// The bytes, when the body is held in memory.
    pub fn as_bytes(&self) -> Option<&Bytes> {
        match &self.source {
            BodySource::Bytes(bytes) => Some(bytes),
            _ => None,
        }
    }

    /// The file, when the body is one.
    pub fn path(&self) -> Option<&Path> {
        match &self.source {
            BodySource::File(path) => Some(path),
            _ => None,
        }
    }

    /// Whether a progress callback is set.
    pub fn has_progress(&self) -> bool {
        self.on_progress.is_some()
    }

    /// Tells the progress callback, if there is one, that `sent` bytes have gone out.
    pub fn report_progress(&self, sent: u64) {
        if let Some(on_progress) = &self.on_progress {
            let total = self.length;
            crate::hooks::guarded(|| on_progress(sent, total));
        }
    }

    /// A fresh stream over the body's bytes, from the first. A file is opened here.
    pub async fn open(&self) -> Result<ByteStream, std::io::Error> {
        match &self.source {
            BodySource::Bytes(bytes) => {
                let bytes = bytes.clone();
                Ok(Box::pin(stream::once(async move { Ok(bytes) })))
            }
            BodySource::File(path) => {
                let file = tokio::fs::File::open(path).await?;
                Ok(Box::pin(stream::try_unfold(file, |mut file| async move {
                    use tokio::io::AsyncReadExt;
                    let mut buffer = BytesMut::with_capacity(FILE_CHUNK);
                    let read = file.read_buf(&mut buffer).await?;
                    Ok::<_, std::io::Error>((read > 0).then(|| (buffer.freeze(), file)))
                })))
            }
            BodySource::Stream(opener) => Ok(opener.open()),
        }
    }

    /// [`RequestBody::open`], reporting progress as each piece is read from the stream —
    /// which, for a stream a transport reads as it writes, is as each piece is sent.
    pub async fn open_with_progress(&self) -> Result<ByteStream, std::io::Error> {
        let opened = self.open().await?;
        if self.on_progress.is_none() {
            return Ok(opened);
        }
        let body = self.clone();
        let mut sent: u64 = 0;
        Ok(Box::pin(opened.map(move |chunk| {
            if let Ok(chunk) = &chunk {
                sent += chunk.len() as u64;
                body.report_progress(sent);
            }
            chunk
        })))
    }
}

impl fmt::Debug for RequestBody {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let source = match &self.source {
            BodySource::Bytes(_) => "bytes",
            BodySource::File(_) => "file",
            BodySource::Stream(_) => "stream",
        };
        f.debug_struct("RequestBody")
            .field("content_type", &self.content_type)
            .field("length", &self.length)
            .field("source", &source)
            .field("on_progress", &self.on_progress.is_some())
            .finish()
    }
}

/// One API request, described for an executor to send (SPEC §13 `ExecutorRequest`).
#[derive(Clone)]
#[non_exhaustive]
pub struct ExecutorRequest {
    /// What the call is.
    pub operation: OperationInfo,
    /// The method the SDK built. An executor must not change it: retry eligibility was
    /// decided for it.
    pub method: Method,
    /// Absolute, on the API origin; a walk's next page is same-origin by SPEC §8.
    pub url: Url,
    /// `User-Agent`, `Accept`, `Content-Type` and the caller's validated headers. No
    /// `Authorization`: the executor authenticates.
    pub headers: HeaderMap,
    /// The body, when there is one.
    pub body: Option<RequestBody>,
    /// Whether resending it after a lost answer is safe: SPEC §7's method set, the
    /// operation's idempotent trait, or a create carrying an `Idempotency-Key` built while
    /// the client's API origin honours keys (SPEC §13). A resend must carry the same key,
    /// and a keyed create may also be resent on a 409 whose body's `code` is
    /// `idempotency_in_progress`, as the default executor does.
    pub idempotent: bool,
    /// The call's request options, values untouched.
    pub request_options: RequestOptions,
    /// The operation's own SPEC §7 policy, read through [`ExecutorRequest::retry_policy`].
    pub(crate) retry_policy: RetryConfig,
    /// The route the request was built from, when it was: the default executor reads its
    /// retry policy from it.
    pub(crate) route: Option<&'static Route>,
}

impl ExecutorRequest {
    /// A request with no headers, no body and empty options; `idempotent` follows the
    /// method (GET, HEAD, PUT and DELETE are).
    pub fn new(operation: OperationInfo, method: Method, url: Url) -> ExecutorRequest {
        let idempotent = matches!(
            method,
            Method::GET | Method::HEAD | Method::PUT | Method::DELETE
        );
        ExecutorRequest {
            operation,
            method,
            url,
            headers: HeaderMap::new(),
            body: None,
            idempotent,
            request_options: RequestOptions::new(),
            retry_policy: retry_policy_for(None, idempotent),
            route: None,
        }
    }

    /// The operation's own SPEC §7 retry policy, read-only: what the default executor
    /// would do with this request. `max_attempts` is 1 when the request is not
    /// retry-eligible (not idempotent). The SDK never retries under an app executor and
    /// does not check what the executor did with this; an executor that wants the SDK's
    /// retry behaviour honours it, with §7's rule that a `Retry-After` at a retried status
    /// replaces the computed delay.
    pub fn retry_policy(&self) -> RetryConfig {
        if self.idempotent {
            self.retry_policy
        } else {
            RetryConfig {
                max_attempts: 1,
                ..self.retry_policy
            }
        }
    }

    /// The request with another retry policy: what a wrapper around the default executor
    /// uses to narrow or cap the SDK's retries for this request. The default executor
    /// honours the whole policy it is handed (SPEC §13 "No retry").
    pub fn with_retry_policy(mut self, retry_policy: RetryConfig) -> ExecutorRequest {
        self.retry_policy = retry_policy;
        self
    }
}

/// SPEC §13's `retryPolicy`: the route's own §7 values (the default policy for a request
/// built without one), with a single attempt when the request is not retry-eligible.
pub(crate) fn retry_policy_for(route: Option<&Route>, idempotent: bool) -> RetryConfig {
    let policy = route.map_or(DEFAULT_RETRY_CONFIG, |route| route.metadata.retry);
    if idempotent {
        policy
    } else {
        RetryConfig {
            max_attempts: 1,
            ..policy
        }
    }
}

/// Redacts credential-bearing headers (SPEC §9) and never shows the body.
impl fmt::Debug for ExecutorRequest {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("ExecutorRequest")
            .field("operation", &self.operation.operation)
            .field("method", &self.method)
            .field("url", &crate::security::redact_url(&self.url))
            .field("headers", &crate::security::redact_headers(&self.headers))
            .field("body", &self.body)
            .field("idempotent", &self.idempotent)
            .field("retry_policy", &self.retry_policy)
            .field("request_options", &self.request_options)
            .finish_non_exhaustive()
    }
}

/// What an executor answered: the final response, whatever its status.
#[derive(Clone)]
#[non_exhaustive]
pub struct ExecutorResponse {
    /// The final response's status, 200 to 599. A 1xx or a status past 599 is
    /// refused with `usage` (SPEC §13).
    pub status: StatusCode,
    /// Its headers.
    pub headers: HeaderMap,
    /// Its body, read whole.
    pub body: Bytes,
    /// Where it came from, when the executor followed a redirect.
    pub url: Option<Url>,
    /// A revalidation (SPEC §13 "Revalidated responses"): the executor's cache sent
    /// validators, the origin answered 304, and this is the stored 200. False unless the
    /// executor says so. The SDK reads it only on a GET answered 2xx, and reports it to the
    /// hooks as [`RequestResult::from_cache`](crate::hooks::RequestResult::from_cache). Set
    /// it only when the origin answered this request 304: set wrongly, it hides a change.
    pub not_modified: bool,
}

impl ExecutorResponse {
    /// A response that came from the URL it was asked for.
    pub fn new(status: StatusCode, headers: HeaderMap, body: impl Into<Bytes>) -> ExecutorResponse {
        ExecutorResponse {
            status,
            headers,
            body: body.into(),
            url: None,
            not_modified: false,
        }
    }

    /// The same response, marked as having come from `url` after a redirect.
    #[must_use]
    pub fn with_url(mut self, url: Url) -> ExecutorResponse {
        self.url = Some(url);
        self
    }

    /// The same response, marked as a revalidation: the stored 200 the executor's cache
    /// returns for a request the origin answered 304 ([`ExecutorResponse::not_modified`]).
    #[must_use]
    pub fn with_not_modified(mut self) -> ExecutorResponse {
        self.not_modified = true;
        self
    }
}

impl fmt::Debug for ExecutorResponse {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("ExecutorResponse")
            .field("status", &self.status)
            .field("headers", &crate::security::redact_headers(&self.headers))
            .field("body", &self.body.len())
            .field("url", &self.url.as_ref().map(crate::security::redact_url))
            .field("not_modified", &self.not_modified)
            .finish()
    }
}

/// How an executor failed to produce a response. Cancellation is not one: dropping the
/// future is Rust's cancellation, and the SDK propagates it as it is.
#[derive(Debug, thiserror::Error)]
#[non_exhaustive]
pub enum ExecutorError {
    /// An `only-if-cached` request the executor cannot answer: surfaces as `cache_miss`.
    #[error("cache miss: nothing stored answers this cache-only request")]
    CacheMiss,
    /// The executor gave up waiting: surfaces as a retryable `network` error (the caller's
    /// to retry; the SDK never resends).
    #[error("the request executor timed out")]
    Timeout,
    /// Any other failure — the app's own networking error: surfaces as a retryable
    /// `network` error that owns this same box as its cause, rendered without its message
    /// (SPEC §9), and returned by [`Error::executor_error`] for `downcast_ref` to the
    /// executor's own type (SPEC §13 "The executor's own errors are the app's"). An SDK
    /// [`Error`] carried here (see `From<Error>`) surfaces as itself.
    #[error("the request executor could not send the request")]
    Other(#[source] Box<dyn std::error::Error + Send + Sync>),
}

impl ExecutorError {
    /// Any other failure, as [`ExecutorError::Other`].
    pub fn other(error: impl std::error::Error + Send + Sync + 'static) -> ExecutorError {
        ExecutorError::Other(Box::new(error))
    }
}

/// An SDK error as an executor outcome: a transport timeout is [`ExecutorError::Timeout`]
/// and a cache miss [`ExecutorError::CacheMiss`], so an executor wrapping the default one
/// sees the typed outcome; anything else — a refused `configure`, credentials that could
/// not be refreshed, the operation deadline — is carried unchanged and reaches the caller
/// as the error it is.
impl From<Error> for ExecutorError {
    fn from(error: Error) -> ExecutorError {
        if error.code() == ErrorCode::CacheMiss {
            ExecutorError::CacheMiss
        } else if error.is_timeout() && !error.is_deadline_exceeded() {
            ExecutorError::Timeout
        } else {
            ExecutorError::Other(Box::new(error))
        }
    }
}

/// SPEC §13's outcome table: the typed outcomes onto [`Error`].
/// SPEC §13 "A final status, 200 to 599": an executor's answer carries the final
/// response's status. A 1xx is an interim response its stack should have consumed,
/// and anything past 599 is no HTTP status; either is a defect in the executor,
/// refused with `usage` before the status is mapped.
pub(crate) fn final_status(status: StatusCode) -> Result<(), Error> {
    if (200..=599).contains(&status.as_u16()) {
        Ok(())
    } else {
        Err(Error::usage(format!(
            "executor returned status {}; a final HTTP status from 200 to 599 is expected",
            status.as_u16()
        )))
    }
}

pub(crate) fn map_executor_error(error: ExecutorError) -> Error {
    match error {
        ExecutorError::CacheMiss => Error::cache_miss(),
        ExecutorError::Timeout => Error::new(
            ErrorCode::Network,
            "Network error: the request executor timed out",
        )
        .retryable(true)
        .timed_out(),
        // SPEC §13: Rust cannot hand the caller a foreign type, so the executor's error
        // reaches it as the `network` error's cause — the box itself, never copied —
        // where `Error::executor_error` finds it.
        ExecutorError::Other(cause) => match cause.downcast::<Error>() {
            Ok(error) => *error,
            Err(cause) => Error::from_executor(cause),
        },
    }
}

/// Sends an API request (SPEC §13 `RequestExecutor`). Return the final response, whatever
/// its status — a 401, a 429, a 503 are answers, not errors — or an [`ExecutorError`]
/// when there is none.
#[async_trait]
pub trait RequestExecutor: Send + Sync {
    /// Sends the request.
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError>;

    /// Whether this executor calls a body's progress callback as its bytes go out (SPEC
    /// §13 "Upload progress is a declared capability"). `false` unless the executor says
    /// otherwise. The SDK never depends on progress firing: a caller that shows progress
    /// reads [`Client::supports_upload_progress`](crate::Client::supports_upload_progress)
    /// and shows an indeterminate state when it is `false`.
    fn supports_upload_progress(&self) -> bool {
        false
    }
}

#[async_trait]
impl<E: RequestExecutor + ?Sized> RequestExecutor for Arc<E> {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        (**self).execute(request).await
    }

    fn supports_upload_progress(&self) -> bool {
        (**self).supports_upload_progress()
    }
}

/// The stack the SDK has always had, as an executor (SPEC §13 "Two executors"): the
/// client's credentials with a refreshed 401's replay, SPEC §7's retries, request
/// options' headers and `configure`, and its [`HttpClient`](crate::http::HttpClient).
/// Take one from a client with [`Client::default_executor`](crate::Client::default_executor)
/// to wrap it — to log, or to route some operations elsewhere — and hand the wrapper to
/// another client's [`ClientBuilder::executor`](crate::ClientBuilder::executor).
///
/// It fires no hooks of its own: the client it is installed in fires them around each
/// `execute`. Retries follow the operation's own policy when the request came from a
/// generated operation, and otherwise SPEC §7's default policy when `idempotent` is set.
/// It keeps no cache and sends no validators of its own, so it never sets
/// [`ExecutorResponse::not_modified`].
#[derive(Clone)]
pub struct DefaultExecutor {
    pub(crate) shared: Arc<Shared>,
}

impl fmt::Debug for DefaultExecutor {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("DefaultExecutor")
            .field("base_url", &self.shared.base_url)
            .finish_non_exhaustive()
    }
}

#[async_trait]
impl RequestExecutor for DefaultExecutor {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        crate::client::execute_default(&self.shared, request)
            .await
            .map_err(ExecutorError::from)
    }

    /// The default stack reports a stream or file body's progress as its transport pulls
    /// each piece, and a bytes body's once it has been sent.
    fn supports_upload_progress(&self) -> bool {
        true
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_sdk_timeout_carried_through_an_executor_is_timeout() {
        let timeout = Error::network(std::io::Error::other("slow")).timed_out();
        assert!(matches!(
            ExecutorError::from(timeout),
            ExecutorError::Timeout
        ));
        assert!(matches!(
            ExecutorError::from(Error::cache_miss()),
            ExecutorError::CacheMiss
        ));
        // The operation deadline is the SDK's own outcome, not the transport's: it stays.
        let deadline = Error::deadline_exceeded(std::time::Duration::from_secs(1));
        assert!(matches!(
            ExecutorError::from(deadline),
            ExecutorError::Other(_)
        ));
        let usage = Error::usage("refused");
        assert!(matches!(
            ExecutorError::from(usage),
            ExecutorError::Other(_)
        ));
    }

    #[tokio::test]
    async fn a_stream_body_reopens_and_reports_progress_to_its_length() {
        let reports = Arc::new(std::sync::Mutex::new(Vec::new()));
        let seen = reports.clone();
        let body = RequestBody::stream("application/octet-stream", || {
            stream::iter([
                Ok(Bytes::from_static(b"abc")),
                Ok(Bytes::from_static(b"de")),
            ])
        })
        .with_length(5)
        .on_progress(move |sent, total| seen.lock().unwrap().push((sent, total)));
        for _ in 0..2 {
            let chunks: Vec<_> = body.open_with_progress().await.unwrap().collect().await;
            let joined: Vec<u8> = chunks
                .into_iter()
                .flat_map(|c| c.unwrap().to_vec())
                .collect();
            assert_eq!(joined, b"abcde");
        }
        assert_eq!(
            *reports.lock().unwrap(),
            [(3, Some(5)), (5, Some(5)), (3, Some(5)), (5, Some(5))]
        );
    }

    #[test]
    fn a_response_is_not_a_revalidation_until_the_executor_says_so() {
        let response = ExecutorResponse::new(StatusCode::OK, HeaderMap::new(), "{}");
        assert!(!response.not_modified);
        assert!(response.with_not_modified().not_modified);
    }

    #[test]
    fn executor_errors_map_onto_the_taxonomy() {
        let miss = map_executor_error(ExecutorError::CacheMiss);
        assert_eq!(miss.code(), ErrorCode::CacheMiss);
        assert_eq!(miss.exit_code(), 11);
        assert!(!miss.is_retryable());
        assert_eq!(miss.http_status(), None);
        let timeout = map_executor_error(ExecutorError::Timeout);
        assert_eq!(timeout.code(), ErrorCode::Network);
        assert!(timeout.is_retryable());
        let io = std::io::Error::other("secret-token in a message");
        let boxed: Box<dyn std::error::Error + Send + Sync> = Box::new(io);
        let address = std::ptr::from_ref(&*boxed).cast::<()>();
        let other = map_executor_error(ExecutorError::Other(boxed));
        assert_eq!(other.code(), ErrorCode::Network);
        assert!(other.is_retryable());
        assert!(!other.to_string().contains("secret-token"));
        assert!(!format!("{other:?}").contains("secret-token"));
        let carried = other.executor_error().expect("the executor's error");
        assert_eq!(std::ptr::from_ref(carried).cast::<()>(), address);
        assert!(carried.downcast_ref::<std::io::Error>().is_some());
        assert!(std::error::Error::source(&other).is_some());
        let passed = map_executor_error(Error::usage("kept").into());
        assert_eq!(passed.code(), ErrorCode::Usage);
        assert_eq!(passed.message(), "kept");
        assert!(passed.executor_error().is_none());
        assert!(
            map_executor_error(ExecutorError::Timeout)
                .executor_error()
                .is_none()
        );
    }
}
