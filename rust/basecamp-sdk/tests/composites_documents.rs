//! SPEC §5 (Documents): `update`, `edit` and `replace`, from
//! `conformance/tests/documents_write.json`.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod composites_support;

use basecamp_sdk::models::{Document, ReplaceDocumentRequestContent};
use basecamp_sdk::services::documents::{DocumentFields, UpdateDocumentRequest};
use basecamp_sdk::{Client, Config};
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
                ..Default::default()
            },
            serde_json::json!({"content": ""}),
        ),
        (
            UpdateDocumentRequest {
                title: Some("Q3 Plan".to_string()),
                content: Some("<div>New</div>".to_string()),
                ..Default::default()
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

const EDIT_SPARSE: &str = "edit-sparse: a document edit sends only the fields the block assigned";

/// Runs `edit` with `mutate` against the `edit-sparse` case's read and hands back every
/// request body: `Null` for the GET, then the PUT's body when there was one.
async fn edit_bodies<F>(mutate: F) -> (Document, Vec<serde_json::Value>)
where
    F: FnOnce(&mut DocumentFields) -> Result<(), basecamp_sdk::Error> + Send + 'static,
{
    let (outcome, bodies) = sent_bodies(FIXTURE, EDIT_SPARSE, |account| async move {
        account.documents().edit(456, mutate).await
    })
    .await;
    (outcome.expect("edited"), bodies)
}

/// Not a fixture case: the PUT carries exactly the fields the closure set, a `""` clear
/// as given, and a title set to the value it read is still sent.
#[tokio::test]
async fn edit_sends_exactly_the_fields_the_closure_set() {
    let (_, bodies) = edit_bodies(|document| {
        document.set_content("");
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![serde_json::Value::Null, serde_json::json!({"content": ""})]
    );

    let (_, bodies) = edit_bodies(|document| {
        let title = document.title().to_string();
        document.set_title(title);
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            serde_json::Value::Null,
            serde_json::json!({"title": "Project Overview"}),
        ]
    );
}

/// Not a fixture case: a closure that sets nothing sends no PUT and returns the read.
#[tokio::test]
async fn edit_sends_no_put_for_a_closure_that_sets_nothing() {
    let (document, bodies) = edit_bodies(|_| Ok(())).await;
    assert_eq!(bodies, vec![serde_json::Value::Null]);
    assert_eq!(document.title, "Project Overview");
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
                    document.set_content("");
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
                        ..Default::default()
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
                    ..Default::default()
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
                    ..Default::default()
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

/// Not a fixture case: `edit` writes nothing it read, so a read with a blank `title` (an
/// absent one fails to decode) is no longer refused: the PUT carries only the content the
/// closure set, and the title Basecamp holds is left alone.
#[tokio::test]
async fn edit_sends_only_what_it_set_over_a_read_with_a_blank_title() {
    let server = MockServer::start().await;
    let document = fixture_body("documents_write", "edit-clear");
    Mock::given(method("GET"))
        .respond_with(ResponseTemplate::new(200).set_body_json({
            let mut document = document.clone();
            document["title"] = serde_json::json!("");
            document
        }))
        .mount(&server)
        .await;
    Mock::given(method("PUT"))
        .respond_with(ResponseTemplate::new(200).set_body_json(&document))
        .mount(&server)
        .await;
    let account = Client::builder(Config::default().with_base_url(server.uri()))
        .access_token("test-token")
        .build()
        .expect("client")
        .for_account("999");
    account
        .documents()
        .edit(456, |document| {
            document.set_content("<div>New</div>");
            Ok(())
        })
        .await
        .expect("edited");
    let requests = server.received_requests().await.unwrap_or_default();
    assert_eq!(requests.len(), 2);
    assert_eq!(requests[1].method.as_str(), "PUT");
    assert_eq!(
        serde_json::from_slice::<serde_json::Value>(&requests[1].body).expect("JSON body"),
        serde_json::json!({"content": "<div>New</div>"})
    );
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

/// Not a fixture case: a stale write reports the version Basecamp holds now, keeps the
/// canonical `api_error` record, and a 409 naming no version stays a plain one.
#[tokio::test]
async fn a_stale_write_reports_the_version_basecamp_holds_now() {
    for (body, expected) in [
        (
            serde_json::json!({"error": "It changed", "content_version": "1069479412"}),
            Some("1069479412"),
        ),
        (serde_json::json!({"error": "Someone is editing"}), None),
        (serde_json::json!({"content_version": 12}), None),
        (serde_json::json!({"content_version": ""}), None),
    ] {
        let server = MockServer::start().await;
        Mock::given(method("PUT"))
            .respond_with(ResponseTemplate::new(409).set_body_json(body))
            .expect(1)
            .mount(&server)
            .await;
        let account = Client::builder(Config::default().with_base_url(server.uri()))
            .access_token("test-token")
            .build()
            .expect("client")
            .for_account("999");
        let error = account
            .documents()
            .update(
                456,
                &UpdateDocumentRequest {
                    content: Some("new".to_string()),
                    content_version: Some("1069479400".to_string()),
                    ..Default::default()
                },
            )
            .await
            .unwrap_err();
        assert_eq!(error.conflicting_content_version(), expected);
        assert_eq!(error.code(), basecamp_sdk::ErrorCode::ApiError);
        assert_eq!(error.http_status(), Some(409));
        assert!(!error.is_retryable());
    }
}
