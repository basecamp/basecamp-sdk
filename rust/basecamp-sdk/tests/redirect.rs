//! SPEC §13 "Redirect Handling": a redirect of an API request that leaves the API origin
//! carries no credential. The default stack follows no redirect of an API request at all:
//! the 3xx is surfaced, and the foreign origin sees no request.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

use async_trait::async_trait;
use basecamp_sdk::http::{HeaderValue, Request};
use basecamp_sdk::{AuthStrategy, Client, Config, Error, RequestOptions};
use bytes::Bytes;
use wiremock::matchers::{method, path};
use wiremock::{Mock, MockServer, ResponseTemplate};

/// Sets a session cookie beside the bearer token.
struct CookieAndBearer;

#[async_trait]
impl AuthStrategy for CookieAndBearer {
    async fn authenticate(&self, request: &mut Request<Bytes>) -> Result<(), Error> {
        let headers = request.headers_mut();
        headers.insert(
            "authorization",
            HeaderValue::from_static("Bearer secret-token"),
        );
        headers.insert("cookie", HeaderValue::from_static("session=secret-cookie"));
        Ok(())
    }
}

#[tokio::test]
async fn a_cross_origin_redirect_of_an_api_request_is_surfaced_not_followed() {
    let api = MockServer::start().await;
    let foreign = MockServer::start().await;
    Mock::given(method("GET"))
        .respond_with(ResponseTemplate::new(200).set_body_string("{}"))
        .mount(&foreign)
        .await;
    Mock::given(method("GET"))
        .and(path("/999/projects/1.json"))
        .respond_with(
            ResponseTemplate::new(302)
                .insert_header("Location", format!("{}/elsewhere", foreign.uri()).as_str()),
        )
        .mount(&api)
        .await;
    let account = Client::builder(Config::default().with_base_url(api.uri()))
        .auth_strategy(CookieAndBearer)
        .build()
        .unwrap()
        .for_account("999")
        .with_request_options(RequestOptions::new().header("X-Caller-Secret", "caller"));
    let error = account.projects().get(1).await.unwrap_err();
    assert_eq!(error.http_status(), Some(302));
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::ApiError);
    assert!(
        error.message().contains(&foreign.uri()),
        "{}",
        error.message()
    );
    assert!(
        !error.message().contains("/elsewhere"),
        "{}",
        error.message()
    );
    // The API origin got the credentials it was meant to; the foreign origin got nothing.
    let sent = api.received_requests().await.unwrap();
    assert_eq!(sent.len(), 1);
    assert_eq!(sent[0].headers["cookie"], "session=secret-cookie");
    assert_eq!(sent[0].headers["x-caller-secret"], "caller");
    let leaked = foreign.received_requests().await.unwrap();
    assert!(leaked.is_empty(), "the redirect was followed: {leaked:?}");
}

#[tokio::test]
async fn a_same_origin_302_on_a_decoding_get_is_api_error_naming_only_the_origin() {
    let api = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects/1.json"))
        .respond_with(ResponseTemplate::new(302).insert_header(
            "Location",
            format!("{}/signed/path?signature=abc", api.uri()).as_str(),
        ))
        .expect(1)
        .mount(&api)
        .await;
    let account = Client::builder(Config::default().with_base_url(api.uri()))
        .access_token("t")
        .build()
        .unwrap()
        .for_account("999");
    let error = account.projects().get(1).await.unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::ApiError);
    assert_eq!(error.http_status(), Some(302));
    assert!(!error.is_retryable());
    assert!(error.message().contains(&api.uri()), "{}", error.message());
    assert!(!error.message().contains("signed"), "{}", error.message());
    assert!(
        !error.message().contains("signature"),
        "{}",
        error.message()
    );
}
