//! SPEC §5 (Documents): `update`, `edit` and `replace`, from
//! `conformance/tests/documents_write.json`.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod composites_support;

use basecamp_sdk::models::ReplaceDocumentRequestContent;
use basecamp_sdk::services::documents::UpdateDocumentRequest;
use basecamp_sdk::{Client, Config, ErrorCode};
use composites_support::{run, sent_bodies};
use wiremock::matchers::method;
use wiremock::{Mock, MockServer, ResponseTemplate};

const FIXTURE: &str = "documents_write";

const UPDATE: &str = "update-single-request: a title-only update is one PUT of the title alone";

#[tokio::test]
async fn update_single_request_a_title_only_update_is_one_put_of_the_title_alone() {
    run(FIXTURE, UPDATE, |account| async move {
        account
            .documents()
            .update(
                456,
                &UpdateDocumentRequest {
                    title: Some("Q3 Plan".to_string()),
                    ..Default::default()
                },
            )
            .await
    })
    .await
    .expect("updated");
}

/// Not a fixture case: a set empty member goes out empty, an unset one not at all, and
/// a request that sets nothing is one PUT of an empty body.
#[tokio::test]
async fn update_sends_exactly_the_fields_set() {
    for (request, expected) in [
        (
            UpdateDocumentRequest {
                title: None,
                content: Some(String::new()),
            },
            serde_json::json!({"content": ""}),
        ),
        (
            UpdateDocumentRequest {
                title: Some("Q3 Plan".to_string()),
                content: Some("<div>New</div>".to_string()),
            },
            serde_json::json!({"title": "Q3 Plan", "content": "<div>New</div>"}),
        ),
        (UpdateDocumentRequest::default(), serde_json::json!({})),
    ] {
        let (outcome, bodies) = sent_bodies(FIXTURE, UPDATE, |account| async move {
            account.documents().update(456, &request).await
        })
        .await;
        outcome.expect("updated");
        assert_eq!(bodies, vec![expected]);
    }
}

/// Not a fixture case, and the reason the Rust runner skips `edit-sparse`: `edit` hands
/// its closure public fields, which can't record assignment, so it PUTs both back.
#[tokio::test]
async fn edit_puts_the_whole_writable_state_back() {
    let (outcome, bodies) = sent_bodies(
        FIXTURE,
        "edit-sparse: a document edit sends only the fields the block assigned",
        |account| async move {
            account
                .documents()
                .edit(456, |document| {
                    document.content = String::new();
                    Ok(())
                })
                .await
        },
    )
    .await;
    outcome.expect("edited");
    assert_eq!(
        bodies.last().expect("a PUT"),
        &serde_json::json!({"title": "Project Overview", "content": ""})
    );
}

#[tokio::test]
async fn edit_clear_setting_content_empty_clears_it_while_the_title_is_preserved() {
    run(
        FIXTURE,
        "edit-clear: setting content empty clears it while the title is preserved",
        |account| async move {
            account
                .documents()
                .edit(456, |document| {
                    document.content = String::new();
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn replace_omission_clears_sparse_replace_sends_every_unset_clearable_field_as_cleared() {
    run(
        FIXTURE,
        "replace-omission-clears: sparse replace sends every unset clearable field as cleared, with no GET",
        |account| async move {
            account
                .documents()
                .replace(
                    456,
                    &ReplaceDocumentRequestContent {
                        title: Some("The whole new document".to_string()),
                        content: None,
                    },
                )
                .await
        },
    )
    .await
    .expect("replaced");
}

/// Not a fixture case: SPEC §18 "Explicit Clears" fills nothing when the caller set no
/// member at all, so an empty replace stays an empty body that changes nothing rather
/// than becoming a request that blanks the document.
#[tokio::test]
async fn replace_with_no_member_set_sends_an_empty_body() {
    let (_, bodies) = sent_bodies(FIXTURE, "replace-omission-clears: sparse replace sends every unset clearable field as cleared, with no GET", |account| async move {
        account
            .documents()
            .replace(
                456,
                &ReplaceDocumentRequestContent {
                    title: None,
                    content: None,
                },
            )
            .await
    })
    .await;
    assert_eq!(bodies, vec![serde_json::json!({})]);
}

/// Not a fixture case: a member the caller set empty is sent empty, and the fill
/// supplies only the one left unset.
#[tokio::test]
async fn replace_sends_a_set_empty_member_as_written() {
    let (_, bodies) = sent_bodies(FIXTURE, "replace-omission-clears: sparse replace sends every unset clearable field as cleared, with no GET", |account| async move {
        account
            .documents()
            .replace(
                456,
                &ReplaceDocumentRequestContent {
                    title: None,
                    content: Some(String::new()),
                },
            )
            .await
    })
    .await;
    assert_eq!(
        bodies,
        vec![serde_json::json!({"title": "", "content": ""})]
    );
}

/// Not a fixture case: SPEC §5 says an absent `title` in a 2xx read is a malformed
/// response, never coalesced to `""`. `edit` writes the read back, so it must stop
/// before the PUT.
#[tokio::test]
async fn edit_refuses_a_read_back_without_a_title() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .respond_with(ResponseTemplate::new(200).set_body_json({
            let mut document = fixture_body("documents_write", "edit-clear");
            document.as_object_mut().expect("object").remove("title");
            document
        }))
        .mount(&server)
        .await;
    let account = Client::builder(Config::default().with_base_url(server.uri()))
        .access_token("test-token")
        .build()
        .expect("client")
        .for_account("999");
    let error = account
        .documents()
        .edit(456, |document| {
            document.content = "<div>New</div>".to_string();
            Ok(())
        })
        .await
        .expect_err("refused");
    assert_eq!(error.code(), ErrorCode::ApiError);
    assert_eq!(error.http_status(), None);
    assert!(error.message().contains("title"));
    let requests = server.received_requests().await.unwrap_or_default();
    assert_eq!(requests.len(), 1);
}

fn fixture_body(file: &str, case: &str) -> serde_json::Value {
    let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../conformance/tests")
        .join(format!("{file}.json"));
    let fixture: serde_json::Value =
        serde_json::from_str(&std::fs::read_to_string(path).expect("fixture file"))
            .expect("fixture JSON");
    let tests = fixture.get("tests").cloned().unwrap_or(fixture);
    let case = tests
        .as_array()
        .expect("cases")
        .iter()
        .find(|c| {
            c["name"]
                .as_str()
                .is_some_and(|name| name.starts_with(case))
        })
        .expect("case");
    case["mockResponses"][0]["body"].clone()
}
