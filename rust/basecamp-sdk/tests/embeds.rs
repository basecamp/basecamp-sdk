//! Embeds: create and get, with the sgid sent as one path segment.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod support;

use basecamp_sdk::ErrorCode;
use basecamp_sdk::generated::types::{
    CreateEmbedRequestContent, CreateLinkPreviewRequestContent, EmbedStatus,
};
use serde_json::{Value, json};
use support::account;
use wiremock::matchers::{body_json, method, path};
use wiremock::{Mock, MockServer, ResponseTemplate};

const PENDING: &str = include_str!("../../../spec/fixtures/embeds/pending.json");
const ACTIVE: &str = include_str!("../../../spec/fixtures/embeds/active.json");
const YOUTUBE_URL: &str = "https://www.youtube.com/watch?v=dQw4w9WgXcQ";

fn fixture(raw: &str) -> Value {
    serde_json::from_str(raw).unwrap()
}

fn create_request(url: &str) -> CreateEmbedRequestContent {
    CreateEmbedRequestContent {
        url: url.to_string(),
    }
}

#[tokio::test]
async fn create_sends_the_url_and_decodes_the_pending_embed() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/embeds.json"))
        .and(body_json(json!({"url": YOUTUBE_URL})))
        .respond_with(ResponseTemplate::new(200).set_body_json(fixture(PENDING)))
        .expect(1)
        .mount(&server)
        .await;
    let embed = account(&server)
        .embeds()
        .create(&create_request(YOUTUBE_URL))
        .await
        .unwrap();
    assert_eq!(embed.status, EmbedStatus::Pending);
    assert_eq!(embed.sgid, fixture(PENDING)["sgid"]);
    assert!(embed.content_type.is_none() && embed.r#type.is_none() && embed.image_url.is_none());
}

#[tokio::test]
async fn create_returns_an_existing_active_embed() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/embeds.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(fixture(ACTIVE)))
        .expect(1)
        .mount(&server)
        .await;
    let embed = account(&server)
        .embeds()
        .create(&create_request(YOUTUBE_URL))
        .await
        .unwrap();
    assert_eq!(embed.status, EmbedStatus::Active);
    assert_eq!(embed.content_type.as_deref(), Some("embed/youtube-video"));
    assert!(embed.image_url.is_none());
}

#[tokio::test]
async fn create_maps_422_and_429() {
    for (status, message, code) in [
        (
            422,
            "Basecamp can't embed this URL. Link to it instead.",
            ErrorCode::Validation,
        ),
        (
            429,
            "Too many new embeds. Try again later.",
            ErrorCode::RateLimit,
        ),
    ] {
        let server = MockServer::start().await;
        Mock::given(method("POST"))
            .and(path("/999/embeds.json"))
            .respond_with(ResponseTemplate::new(status).set_body_json(json!({"error": message})))
            .expect(1)
            .mount(&server)
            .await;
        let error = account(&server)
            .embeds()
            .create(&create_request("https://example.com/page"))
            .await
            .unwrap_err();
        assert_eq!(error.code(), code);
        assert_eq!(error.http_status(), Some(status));
        assert!(error.message().contains(message), "{}", error.message());
    }
}

#[tokio::test]
async fn get_escapes_the_sgid_as_one_path_segment() {
    let sgid = fixture(PENDING)["sgid"].as_str().unwrap().to_string();
    let escaped = sgid.replace('/', "%2F").replace('=', "%3D");
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path(format!("/999/embeds/{escaped}.json")))
        .respond_with(ResponseTemplate::new(200).set_body_json(fixture(ACTIVE)))
        .expect(1)
        .mount(&server)
        .await;
    let embed = account(&server).embeds().get(&sgid).await.unwrap();
    assert_eq!(embed.status, EmbedStatus::Active);
}

#[tokio::test]
async fn get_maps_404() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/embeds/missing.json"))
        .respond_with(ResponseTemplate::new(404).set_body_json(json!({"error": "Not found"})))
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server).embeds().get("missing").await.unwrap_err();
    assert_eq!(error.code(), ErrorCode::NotFound);
}

#[tokio::test]
async fn create_link_preview_is_none_for_a_page_without() {
    let server = MockServer::start().await;
    let preview: Value = fixture(include_str!(
        "../../../spec/fixtures/embeds/link_preview.json"
    ));
    for (url, answer) in [
        (
            "https://basecamp.com",
            ResponseTemplate::new(200).set_body_json(&preview),
        ),
        ("https://example.com", ResponseTemplate::new(204)),
    ] {
        Mock::given(method("POST"))
            .and(path("/999/unfurl_link.json"))
            .and(body_json(json!({ "url": url })))
            .respond_with(answer)
            .expect(1)
            .mount(&server)
            .await;
    }
    let account = account(&server);
    let embeds = account.embeds();
    let request = |url: &str| CreateLinkPreviewRequestContent { url: url.into() };

    let some = embeds
        .create_link_preview(&request("https://basecamp.com"))
        .await
        .unwrap()
        .unwrap();
    assert_eq!(some.title, preview["title"]);
    assert!(some.image.is_none());
    let none = embeds
        .create_link_preview(&request("https://example.com"))
        .await
        .unwrap();
    assert!(none.is_none());
}

#[tokio::test]
async fn create_link_preview_429_surfaces_on_the_first_attempt() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/unfurl_link.json"))
        .respond_with(ResponseTemplate::new(429))
        .expect(1)
        .mount(&server)
        .await;
    let request = CreateLinkPreviewRequestContent {
        url: "https://basecamp.com".into(),
    };
    let error = account(&server)
        .embeds()
        .create_link_preview(&request)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::RateLimit);
}
