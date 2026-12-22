use std::time::Duration;

use async_trait::async_trait;
use bytes::Bytes;
use futures_util::stream;
use reqwest::redirect::Policy;

use crate::config::DEFAULT_TIMEOUT;
use crate::error::Error;
use crate::http::{Body, HttpClient, Request, Response};
use crate::request_options::RequestOptions;

/// The [`HttpClient`] the SDK ships, over [`reqwest`]. This is what a client gets when
/// nothing else is supplied.
///
/// It never follows a redirect, whatever it was built from: the SDK does that itself.
#[derive(Debug, Clone)]
pub struct ReqwestClient {
    http: reqwest::Client,
}

impl ReqwestClient {
    /// A client with the SDK's default per-attempt timeout.
    pub fn new() -> Result<ReqwestClient, Error> {
        ReqwestClient::with_timeout(DEFAULT_TIMEOUT)
    }

    /// A client that gives an answer `timeout` to arrive.
    pub fn with_timeout(timeout: Duration) -> Result<ReqwestClient, Error> {
        ReqwestClient::from_builder(reqwest::Client::builder().timeout(timeout))
    }

    /// The client a download's signed second hop goes out on when none is named (SPEC §14
    /// "Hop Transports"): bare, and with no bound on the request as a whole, so a large file
    /// on a slow link that keeps arriving downloads. `idle` bounds the connection — TCP, TLS
    /// and a proxy's CONNECT together, reqwest having no knob for each — and the SDK bounds
    /// the wait for the answer and each piece of the body by the same timeout itself.
    pub(crate) fn for_signed_download(idle: Duration) -> Result<ReqwestClient, Error> {
        let builder = reqwest::Client::builder().connect_timeout(idle);
        // reqwest's 30 s `TCP_USER_TIMEOUT` would end a connection whose data goes
        // unacknowledged sooner than a longer configured timeout would.
        #[cfg(any(target_os = "android", target_os = "fuchsia", target_os = "linux"))]
        let builder = builder.tcp_user_timeout(idle.max(Duration::from_secs(30)));
        ReqwestClient::from_builder(builder)
    }

    /// A client built from settings of the caller's own — a proxy, a root certificate, a
    /// timeout. Two settings the builder carries are replaced, because each would act
    /// beneath the SDK where it cannot see: redirects are never followed (the SDK follows
    /// its own) and reqwest's own retries are off (SPEC §7's attempt budget counts every
    /// request).
    ///
    /// Default headers are the caller's and cannot be taken back: reqwest adds them to
    /// every request that lacks the header. Given to
    /// [`ClientBuilder::http_client`](crate::ClientBuilder::http_client), that is every
    /// API request, and never a download's second hop, which goes out bare on another
    /// client (SPEC §14 "Hop Transports"). To keep a proxy, root certificates or pinning on
    /// that hop, build a second client from the same settings **without** default headers,
    /// a cookie store or anything else that adds to a request, and pass it to
    /// [`ClientBuilder::signed_download_client`](crate::ClientBuilder::signed_download_client):
    /// a default `Authorization` or `Cookie` there would reach the storage host.
    pub fn from_builder(builder: reqwest::ClientBuilder) -> Result<ReqwestClient, Error> {
        let http = builder
            .redirect(Policy::none())
            .retry(reqwest::retry::never())
            .build()
            .map_err(|error| Error::usage(format!("HTTP client: {error}")))?;
        Ok(ReqwestClient { http })
    }
}

#[async_trait]
impl HttpClient for ReqwestClient {
    async fn send(&self, request: Request<Bytes>) -> Result<Response<Body>, Error> {
        let request = reqwest::Request::try_from(request).map_err(classify)?;
        self.answer(request).await
    }

    /// Sends the stream as it is read; the body never sits whole in memory.
    async fn send_stream(
        &self,
        request: Request<Body>,
        options: &RequestOptions,
    ) -> Result<Response<Body>, Error> {
        let _ = options;
        let (parts, body) = request.into_parts();
        let url = reqwest::Url::parse(&parts.uri.to_string())
            .map_err(|error| Error::usage(format!("request URL: {error}")))?;
        let mut request = reqwest::Request::new(parts.method, url);
        *request.headers_mut() = parts.headers;
        *request.version_mut() = parts.version;
        *request.body_mut() = Some(reqwest::Body::wrap_stream(body.stream));
        self.answer(request).await
    }
}

impl ReqwestClient {
    async fn answer(&self, request: reqwest::Request) -> Result<Response<Body>, Error> {
        let answered = self.http.execute(request).await.map_err(classify)?;

        let status = answered.status();
        let version = answered.version();
        let headers = answered.headers().clone();
        let content_length = answered.content_length();

        let mut response = Response::new(Body::from_stream(chunks(answered), content_length));
        *response.status_mut() = status;
        *response.version_mut() = version;
        *response.headers_mut() = headers;
        Ok(response)
    }
}

fn chunks(response: reqwest::Response) -> impl stream::Stream<Item = Result<Bytes, Error>> + Send {
    stream::try_unfold(response, |mut response| async move {
        match response.chunk().await {
            Ok(Some(chunk)) => Ok(Some((chunk, response))),
            Ok(None) => Ok(None),
            Err(error) => Err(classify(error)),
        }
    })
}

/// A transport failure as the SDK's network error, less the URL reqwest writes into its
/// own message: the failure ends up in hints and logs, and a signed URL carries its
/// credential in the query (SPEC §9).
///
/// A failure to connect (a lookup, a refused or timed-out connection, a TLS handshake) is
/// marked as never sent: the server cannot have run the request, so a create's failure is
/// not ambiguous and sends no probe (SPEC §13 "Probe on ambiguity"). A timeout once
/// connected is a lost response like any other.
fn classify(error: reqwest::Error) -> Error {
    let error = error.without_url();
    let connect = error.is_connect();
    let mapped = if error.is_timeout() {
        Error::network_timeout(error)
    } else {
        Error::network(error)
    };
    if connect { mapped.never_sent() } else { mapped }
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]

    use super::*;

    /// SPEC §13 "Probe on ambiguity": a connection never made is no lost response.
    #[tokio::test]
    async fn a_refused_connection_is_marked_never_sent() {
        // Bound, then dropped: nothing listens on the port.
        let port = std::net::TcpListener::bind("127.0.0.1:0")
            .unwrap()
            .local_addr()
            .unwrap()
            .port();
        let request = Request::builder()
            .method(http::Method::POST)
            .uri(format!(
                "http://127.0.0.1:{port}/999/todolists/7/todos.json"
            ))
            .body(Bytes::new())
            .unwrap();
        let error = ReqwestClient::new()
            .unwrap()
            .send(request)
            .await
            .unwrap_err();
        assert_eq!(error.code(), crate::ErrorCode::Network);
        assert!(error.is_never_sent(), "{error:?}");
    }
}
