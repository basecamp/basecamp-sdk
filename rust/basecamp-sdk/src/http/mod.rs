//! The HTTP layer the client sends on, and the seam for replacing it.
//!
//! Every API request the SDK sends goes out through one [`HttpClient`]. The one it ships,
//! [`ReqwestClient`], is what [`crate::ClientBuilder::build`] uses when nothing else is
//! supplied; an application that already has an HTTP stack implements the trait and hands
//! it to [`crate::ClientBuilder::http_client`]. A download's signed second hop goes out
//! bare on another, never that one: see [`crate::ClientBuilder::signed_download_client`].
//!
//! The request and response types are the `http` crate's, re-exported here so a caller
//! needs no dependency of its own to name a [`Method`] or read a [`StatusCode`].

use std::pin::Pin;

use async_trait::async_trait;
use bytes::{Bytes, BytesMut};
use futures_util::{Stream, StreamExt, stream};

use crate::error::Error;
use crate::request_options::RequestOptions;

pub use ::http::header::{self, HeaderMap, HeaderName, HeaderValue};
pub use ::http::{Method, Request, Response, StatusCode, Version};

#[cfg(feature = "reqwest")]
mod reqwest;
#[cfg(feature = "reqwest")]
#[cfg_attr(docsrs, doc(cfg(feature = "reqwest")))]
pub use self::reqwest::ReqwestClient;

/// Sends one HTTP request and answers with the response, its body still unread.
///
/// An implementation **must not follow redirects**: SPEC §13 has the SDK handle every
/// redirect itself, so the download flow can read a `Location` and keep credentials on the
/// API origin. Timeouts belong to the implementation, since the SDK cannot interrupt a
/// transport it does not know; the operation deadline of
/// [`crate::ClientBuilder::operation_deadline`] bounds the whole call from above. The one
/// exception is a download's signed second hop, where the configured timeout bounds each
/// wait in which nothing arrives — never the request as a whole — on whichever client
/// carries it (see [`crate::ClientBuilder::signed_download_client`]).
///
/// A failure to get an answer at all — no connection, a timeout, a broken stream — is
/// [`Error::network`]; a response with any status is `Ok`.
#[async_trait]
pub trait HttpClient: Send + Sync {
    /// Sends the request.
    async fn send(&self, request: Request<Bytes>) -> Result<Response<Body>, Error>;

    /// Sends a request of a call that carried [`RequestOptions`] (SPEC §13): the caller's
    /// headers are already on the request and its `configure` hook has run, and the
    /// options' opaque [`values`](RequestOptions::values) are here for the transport to
    /// read — a cache policy, a tracing tag — and never on the wire unless the transport
    /// puts them there. Called on every request such a call makes: each retry attempt, the
    /// replay after a refreshed 401, every page of a walk. A call with empty options goes
    /// through [`HttpClient::send`] as before.
    ///
    /// The default ignores the options and calls [`HttpClient::send`], so an existing
    /// implementation keeps working unchanged.
    async fn send_with_options(
        &self,
        request: Request<Bytes>,
        options: &RequestOptions,
    ) -> Result<Response<Body>, Error> {
        let _ = options;
        self.send(request).await
    }

    /// Sends a request whose body is a stream — an upload built from a file or a stream
    /// factory (SPEC §13 "Bodies") — with the call's options, empty when it carried none.
    /// The SDK has already set `Content-Length` when the length is known. The stream is
    /// opened afresh for each attempt, and reading it is what reports upload progress.
    ///
    /// The default reads the stream whole and hands the bytes to
    /// [`HttpClient::send_with_options`] (or [`HttpClient::send`] when the options are
    /// empty), so an existing implementation keeps working, holding the upload in memory;
    /// override it to send the stream as it is read, as [`ReqwestClient`] does.
    async fn send_stream(
        &self,
        request: Request<Body>,
        options: &RequestOptions,
    ) -> Result<Response<Body>, Error> {
        let (parts, body) = request.into_parts();
        let bytes = body
            .collect(usize::MAX, || Error::usage("upload body too large to hold"))
            .await?;
        let request = Request::from_parts(parts, bytes);
        if options.is_empty() {
            self.send(request).await
        } else {
            self.send_with_options(request, options).await
        }
    }
}

#[async_trait]
impl<H: HttpClient + ?Sized> HttpClient for std::sync::Arc<H> {
    async fn send(&self, request: Request<Bytes>) -> Result<Response<Body>, Error> {
        (**self).send(request).await
    }

    async fn send_with_options(
        &self,
        request: Request<Bytes>,
        options: &RequestOptions,
    ) -> Result<Response<Body>, Error> {
        (**self).send_with_options(request, options).await
    }

    async fn send_stream(
        &self,
        request: Request<Body>,
        options: &RequestOptions,
    ) -> Result<Response<Body>, Error> {
        (**self).send_stream(request, options).await
    }
}

/// A response body as it arrives, read once.
///
/// An implementation builds one with [`Body::from_stream`], passing along the length the
/// transport knows so a body declared past the caller's cap is refused before a byte of it
/// is read. The SDK reads it with [`Body::chunk`] or [`Body::collect`].
pub struct Body {
    stream: Pin<Box<dyn Stream<Item = Result<Bytes, Error>> + Send>>,
    content_length: Option<u64>,
}

impl Body {
    /// A body over a stream of chunks.
    pub fn from_stream(
        stream: impl Stream<Item = Result<Bytes, Error>> + Send + 'static,
        content_length: Option<u64>,
    ) -> Body {
        Body {
            stream: Box::pin(stream),
            content_length,
        }
    }

    /// No body at all.
    pub fn empty() -> Body {
        Body::from(Bytes::new())
    }

    /// What the transport declared the body's length to be, when it declared one.
    pub fn content_length(&self) -> Option<u64> {
        self.content_length
    }

    /// The next piece of the body, or `None` once it has all arrived.
    pub async fn chunk(&mut self) -> Result<Option<Bytes>, Error> {
        self.stream.next().await.transpose()
    }

    /// Reads the body whole, up to `limit` bytes, and answers `too_large` on the first byte
    /// past. A body exactly at the limit reads whole; one declared past it never starts.
    pub async fn collect(
        mut self,
        limit: usize,
        too_large: impl Fn() -> Error,
    ) -> Result<Bytes, Error> {
        if self
            .content_length
            .is_some_and(|length| length > limit as u64)
        {
            return Err(too_large());
        }
        let mut body = BytesMut::new();
        while let Some(chunk) = self.chunk().await? {
            if body.len() + chunk.len() > limit {
                return Err(too_large());
            }
            body.extend_from_slice(&chunk);
        }
        Ok(body.freeze())
    }
}

impl From<Bytes> for Body {
    fn from(bytes: Bytes) -> Body {
        let content_length = Some(bytes.len() as u64);
        Body::from_stream(stream::once(async move { Ok(bytes) }), content_length)
    }
}

impl From<Vec<u8>> for Body {
    fn from(bytes: Vec<u8>) -> Body {
        Body::from(Bytes::from(bytes))
    }
}

impl From<&'static str> for Body {
    fn from(text: &'static str) -> Body {
        Body::from(Bytes::from_static(text.as_bytes()))
    }
}

impl std::fmt::Debug for Body {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("Body")
            .field("content_length", &self.content_length)
            .finish_non_exhaustive()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn too_large() -> Error {
        Error::usage("too large")
    }

    #[tokio::test]
    async fn collects_a_body_up_to_the_limit() {
        let body = Body::from(Bytes::from_static(b"hello"));
        assert_eq!(body.content_length(), Some(5));
        assert_eq!(body.collect(5, too_large).await.unwrap(), "hello");
    }

    #[tokio::test]
    async fn refuses_a_body_declared_past_the_limit_before_reading_it() {
        let body = Body::from_stream(
            stream::once(async { panic!("the body should never be read") }),
            Some(6),
        );
        assert_eq!(
            body.collect(5, too_large).await.unwrap_err().message(),
            "too large"
        );
    }

    #[tokio::test]
    async fn refuses_an_undeclared_body_on_the_first_byte_past_the_limit() {
        let chunks = stream::iter([
            Ok(Bytes::from_static(b"hel")),
            Ok(Bytes::from_static(b"lo!")),
        ]);
        let body = Body::from_stream(chunks, None);
        assert_eq!(
            body.collect(5, too_large).await.unwrap_err().message(),
            "too large"
        );
    }
}
