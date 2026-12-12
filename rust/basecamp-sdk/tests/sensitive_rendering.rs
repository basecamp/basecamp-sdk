//! SPEC.md §9 "Bearer Members Render Redacted". Rust redacts wider than the
//! bearer set: every member whose `x-basecamp-sensitive` says redact is a
//! `SensitiveString` (since #1226), so `{:?}` and `{:#?}` print `[REDACTED]`
//! wherever the value sits, and serde keeps it. The bearer members are among
//! them; the hooks test holds that no hook argument carries one.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use basecamp_sdk::generated::types::{
    CreateDeviceRequestContent, CreateStreamTicketResponseContent, Device, Person,
    UpdateDeviceRequestContent,
};
use std::fmt::Write as _;
use std::sync::{Arc, Mutex};
use std::time::Duration;

use basecamp_sdk::Error;
use basecamp_sdk::hooks::{Hooks, OperationInfo, OperationResult, RequestInfo, RequestResult};
use serde_json::{Value, json};
use wiremock::matchers::{method, path};
use wiremock::{Mock, MockServer, ResponseTemplate};

const TOKEN: &str = "apns-7f3a-secret-push-token";
const TICKET: &str = "tkt-7f3a-secret";

fn renderings<T: std::fmt::Debug>(value: &T) -> Vec<String> {
    vec![
        format!("{value:?}"),
        format!("{value:#?}"),
        format!("{:?}", vec![value]),
        format!("{:?}", Some(value)),
        format!("{:?}", (value, 1)),
    ]
}

fn assert_redacts<T: std::fmt::Debug>(value: &T, secrets: &[&str]) {
    for text in renderings(value) {
        for secret in secrets {
            assert!(!text.contains(secret), "renders {secret}: {text}");
        }
        assert!(text.contains("[REDACTED]"), "no [REDACTED]: {text}");
    }
}

#[test]
fn a_device_debug_prints_its_token_redacted_and_serde_keeps_it() {
    let wire = json!({
        "id": 1, "user_id": 2, "name": "phone", "token": TOKEN, "platform": "ios", "uuid": "u-1",
        "created_at": "2026-12-11T00:00:00Z", "updated_at": "2026-12-11T00:00:00Z"
    });
    let device: Device = serde_json::from_value(wire).unwrap();

    assert_redacts(&device, &[TOKEN]);
    assert_eq!(device.token.expose(), TOKEN);
    assert_eq!(
        serde_json::to_value(&device).unwrap()["token"],
        Value::from(TOKEN)
    );
}

#[test]
fn device_request_bodies_debug_print_the_token_redacted() {
    let create: CreateDeviceRequestContent = serde_json::from_value(
        json!({"name": "phone", "token": TOKEN, "platform": "ios", "uuid": "u-1"}),
    )
    .unwrap();
    let update: UpdateDeviceRequestContent =
        serde_json::from_value(json!({"token": TOKEN})).unwrap();

    assert_redacts(&create, &[TOKEN]);
    assert_redacts(&update, &[TOKEN]);
    assert_eq!(
        serde_json::to_value(&update).unwrap(),
        json!({"token": TOKEN})
    );
}

#[test]
fn a_person_and_a_stream_ticket_debug_print_redacted() {
    let person: Person = serde_json::from_value(
        json!({"id": 9, "name": "Annie Example", "email_address": "annie@example.com"}),
    )
    .unwrap();
    let ticket: CreateStreamTicketResponseContent = serde_json::from_value(
        json!({"ticket": "tkt-secret", "expires_in": 120, "url": "wss://example.com/cable?ticket=tkt-secret"}),
    )
    .unwrap();

    assert_redacts(&person, &["Annie Example", "annie@example.com"]);
    assert_redacts(&ticket, &["tkt-secret"]);
}

/// Everything the SDK hands a hook, as a hook that logs it would render it.
#[derive(Default)]
struct Recording(Mutex<Vec<String>>);

impl Recording {
    fn push(&self, line: String) {
        self.0.lock().unwrap().push(line);
    }
}

fn chain(error: Option<&Error>) -> String {
    let mut text = String::new();
    let mut next: Option<&dyn std::error::Error> = error.map(|e| e as &dyn std::error::Error);
    while let Some(e) = next {
        let _ = write!(text, "{e} {e:?} ");
        next = e.source();
    }
    text
}

impl Hooks for Recording {
    fn on_operation_start(&self, info: &OperationInfo) {
        self.push(format!("{info:?}"));
    }
    fn on_operation_end(&self, info: &OperationInfo, result: &OperationResult<'_>) {
        self.push(format!("{info:?} {result:?} {}", chain(result.error)));
    }
    fn on_request_start(&self, info: &RequestInfo) {
        self.push(format!("{info:?}"));
    }
    fn on_request_end(&self, info: &RequestInfo, result: &RequestResult<'_>) {
        self.push(format!("{info:?} {result:?} {}", chain(result.error)));
    }
    fn on_retry(&self, info: &RequestInfo, next: u32, error: &Error, delay: Duration) {
        self.push(format!("{info:?} {next} {delay:?} {}", chain(Some(error))));
    }
}

#[tokio::test]
async fn hooks_never_carry_a_bearer_value_on_success_or_failure() {
    let server = MockServer::start().await;
    let device = json!({
        "id": 1, "user_id": 2, "name": "phone", "token": TOKEN, "platform": "ios", "uuid": "u-1",
        "created_at": "2026-12-11T00:00:00Z", "updated_at": "2026-12-11T00:00:00Z"
    });
    Mock::given(method("POST"))
        .and(path("/999/internal/devices.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(device))
        .mount(&server)
        .await;
    // Failure: a 422 whose body carries the token.
    Mock::given(method("PUT"))
        .and(path("/999/internal/devices/1.json"))
        .respond_with(
            ResponseTemplate::new(422)
                .set_body_json(json!({"error": "Validation failed", "device": {"token": TOKEN}})),
        )
        .mount(&server)
        .await;
    Mock::given(method("POST"))
        .and(path("/999/events/stream_ticket.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(json!({
            "ticket": TICKET, "expires_in": 120, "url": format!("wss://example.com/cable?ticket={TICKET}")
        })))
        .mount(&server)
        .await;
    let recording = Arc::new(Recording::default());
    let account =
        basecamp_sdk::Client::builder(basecamp_sdk::Config::default().with_base_url(server.uri()))
            .access_token("test-token")
            .hooks(recording.clone())
            .build()
            .unwrap()
            .for_account("999");

    // Success: the token goes out in the request body and comes back in the response.
    let create: CreateDeviceRequestContent = serde_json::from_value(
        json!({"name": "phone", "token": TOKEN, "platform": "ios", "uuid": "u-1"}),
    )
    .unwrap();
    account.internal().create_device(&create).await.unwrap();
    let update: UpdateDeviceRequestContent =
        serde_json::from_value(json!({"token": TOKEN})).unwrap();
    let rejected = account
        .internal()
        .update_device(1, &update)
        .await
        .unwrap_err();
    assert_eq!(rejected.http_status(), Some(422));
    // A stream ticket mint: the ticket and its URL come back in the response.
    account.event_feed().create_stream_ticket().await.unwrap();

    let lines = recording.0.lock().unwrap();
    assert!(lines.len() >= 6, "{lines:?}");
    for line in lines.iter() {
        assert!(!line.contains(TOKEN), "a hook carries the token: {line}");
        assert!(!line.contains(TICKET), "a hook carries the ticket: {line}");
    }
}
