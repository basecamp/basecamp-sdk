//! Campfire line contracts BC3 changed: an update answers 200 with the line (BC3 #14536), and a
//! reply carries `original_id` and `original` and is created with `original_id`, `excerpt` and
//! `uuid` (BC3 #14407, #14461). Also search's custom date range (BC3 #14236).

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod support;

use basecamp_sdk::ErrorCode;
use basecamp_sdk::models::{
    CreateCampfireLineRequestContent, RecordingStatus, RecordingType,
    UpdateCampfireLineRequestContent,
};
use basecamp_sdk::services::campfires::CreateCampfireUploadParams;
use serde_json::{Value, json};
use support::account;
use wiremock::matchers::{body_json, method, path, query_param};
use wiremock::{Mock, MockServer, ResponseTemplate};

fn reply_fixture() -> Value {
    let path = concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../spec/fixtures/campfires/reply_line_get.json"
    );
    serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
}

#[tokio::test]
async fn update_line_returns_the_updated_line() {
    let server = MockServer::start().await;
    let mut edited = reply_fixture();
    edited["content"] = json!("Edited!");
    Mock::given(method("PUT"))
        .and(path("/999/chats/42/lines/300.json"))
        .and(body_json(json!({"content": "Edited!"})))
        .respond_with(ResponseTemplate::new(200).set_body_json(edited))
        .expect(1)
        .mount(&server)
        .await;
    let body = UpdateCampfireLineRequestContent {
        content: "Edited!".to_string(),
    };
    let line = account(&server)
        .campfires()
        .update_line(42, 300, &body)
        .await
        .unwrap();
    assert_eq!(line.id, 1_069_479_351);
    assert_eq!(line.content.as_deref(), Some("Edited!"));
}

#[tokio::test]
async fn update_line_maps_403_to_forbidden() {
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path("/999/chats/42/lines/300.json"))
        .respond_with(ResponseTemplate::new(403))
        .expect(1)
        .mount(&server)
        .await;
    let body = UpdateCampfireLineRequestContent {
        content: "Edited!".to_string(),
    };
    let error = account(&server)
        .campfires()
        .update_line(42, 300, &body)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Forbidden);
}

#[tokio::test]
async fn create_reply_line_sends_and_reads_the_original() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/chats/42/lines.json"))
        .and(body_json(json!({
            "content": "<div>Morning!</div>",
            "original_id": 1_069_479_350_i64,
            "excerpt": "Hello",
            "uuid": "abc-123"
        })))
        .respond_with(ResponseTemplate::new(201).set_body_json(reply_fixture()))
        .expect(1)
        .mount(&server)
        .await;
    let body = CreateCampfireLineRequestContent {
        original_id: Some(1_069_479_350),
        excerpt: Some("Hello".to_string()),
        uuid: Some("abc-123".to_string()),
        content: Some("<div>Morning!</div>".to_string()),
        ..Default::default()
    };
    let line = account(&server)
        .campfires()
        .create_line(42, &body)
        .await
        .unwrap()
        .expect("a line");
    assert_eq!(line.original_id, Some(1_069_479_350));
    let original = line.original.expect("original decodes");
    assert_eq!(original.excerpt.as_deref(), Some("Hello"));
    assert_eq!(original.creator.name.expose(), "Victor Cooper");
    assert_eq!(original.status, RecordingStatus::Active);
    assert_eq!(original.r#type, RecordingType::ChatLinesText);
}

#[tokio::test]
async fn create_a_line_of_several_uploaded_files() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/chats/42/lines.json"))
        .and(body_json(json!({
            "type": "upload",
            "name": "2 images",
            "sgid": ["sgid-one", "sgid-two"]
        })))
        .respond_with(ResponseTemplate::new(201).set_body_json(reply_fixture()))
        .expect(1)
        .mount(&server)
        .await;
    let body = CreateCampfireLineRequestContent {
        r#type: Some("upload".to_string()),
        name: Some("2 images".to_string()),
        sgid: Some(vec!["sgid-one".to_string(), "sgid-two".to_string()]),
        ..Default::default()
    };
    let line = account(&server)
        .campfires()
        .create_line(42, &body)
        .await
        .unwrap();
    assert!(line.is_some());
}

/// Basecamp takes a chatbot's command and answers no line: 202 with no body.
#[tokio::test]
async fn a_chatbot_command_answers_no_line() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/chats/42/lines.json"))
        .and(body_json(json!({
            "content": "!deploy beta",
            "type": "integration_command",
            "service_name": "deploy",
            "command": "beta"
        })))
        .respond_with(ResponseTemplate::new(202))
        .expect(1)
        .mount(&server)
        .await;
    let body = CreateCampfireLineRequestContent {
        content: Some("!deploy beta".to_string()),
        r#type: Some("integration_command".to_string()),
        service_name: Some("deploy".to_string()),
        command: Some("beta".to_string()),
        ..Default::default()
    };
    let line = account(&server)
        .campfires()
        .create_line(42, &body)
        .await
        .unwrap();
    assert!(line.is_none());
}

#[tokio::test]
async fn an_upload_carries_its_uuid_only_when_given_one() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/chats/42/uploads.json"))
        .respond_with(ResponseTemplate::new(201).set_body_json(reply_fixture()))
        .expect(2)
        .mount(&server)
        .await;
    let account = account(&server);
    for uuid in [Some("abc-123".to_string()), None] {
        account
            .campfires()
            .create_upload(
                42,
                "a.png",
                &CreateCampfireUploadParams { uuid },
                "image/png",
                "png".into(),
            )
            .await
            .unwrap();
    }
    let sent = server.received_requests().await.unwrap();
    assert_eq!(sent[0].url.query(), Some("name=a.png&uuid=abc-123"));
    assert_eq!(sent[1].url.query(), Some("name=a.png"));
}

/// The quoted line's status and type are the open `RecordingStatus` and `RecordingType`
/// (SPEC.md §10 "Open Enums"): a value this SDK does not list decodes, keeps its raw string,
/// and re-encodes unchanged.
#[tokio::test]
async fn get_line_keeps_an_unknown_original_status_and_type() {
    let server = MockServer::start().await;
    let path_ = concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../spec/fixtures/campfires/reply_line_unknown_original.json"
    );
    let body: Value = serde_json::from_str(&std::fs::read_to_string(path_).unwrap()).unwrap();
    Mock::given(method("GET"))
        .and(path("/999/chats/42/lines/1069479351.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let line = account(&server)
        .campfires()
        .get_line(42, 1_069_479_351)
        .await
        .unwrap();
    let original = line.original.expect("original decodes");
    assert_eq!(
        original.status,
        RecordingStatus::Unknown("frozen".to_string())
    );
    assert!(!original.status.is_known());
    assert_eq!(
        original.r#type,
        RecordingType::Unknown("Chat::Lines::Poll".to_string())
    );
    assert!(!original.r#type.is_known());
    let out = serde_json::to_value(&original).unwrap();
    assert_eq!(out["status"], json!("frozen"));
    assert_eq!(out["type"], json!("Chat::Lines::Poll"));
}

#[tokio::test]
async fn search_sends_a_custom_date_range() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/search.json"))
        .and(query_param("since", "custom"))
        .and(query_param("from", "2026-11-01"))
        .and(query_param("to", "2026-11-15"))
        .respond_with(ResponseTemplate::new(200).set_body_json(json!([])))
        .expect(1)
        .mount(&server)
        .await;
    let params = basecamp_sdk::services::search::SearchParams {
        since: Some("custom".to_string()),
        from: Some("2026-11-01".to_string()),
        to: Some("2026-11-15".to_string()),
        page: Some(1),
        ..Default::default()
    };
    account(&server)
        .search()
        .search("hello", &params)
        .await
        .unwrap();
}
