//! SPEC §5 (Todolists): `update`, `edit` and `replace`, from
//! `conformance/tests/todolists_write.json`.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod composites_support;

use basecamp_sdk::models::UpdateTodolistOrGroupRequestContent;
use basecamp_sdk::services::todolists::UpdateTodolistRequest;
use composites_support::{run, sent_bodies};

const FIXTURE: &str = "todolists_write";

const UPDATE: &str = "update-single-request: a name-only update is one PUT of the name alone";

#[tokio::test]
async fn update_single_request_a_name_only_update_is_one_put_of_the_name_alone() {
    run(FIXTURE, UPDATE, |account| async move {
        account
            .todolists()
            .update(
                2,
                &UpdateTodolistRequest {
                    name: Some("Renamed list".to_string()),
                    ..Default::default()
                },
            )
            .await
    })
    .await
    .expect("updated");
}

/// Not a fixture case: a set empty description goes out empty with no name beside it,
/// and a request that sets nothing is one PUT of an empty body.
#[tokio::test]
async fn update_sends_exactly_the_fields_set() {
    for (request, expected) in [
        (
            UpdateTodolistRequest {
                description: Some(String::new()),
                ..Default::default()
            },
            serde_json::json!({"description": ""}),
        ),
        (UpdateTodolistRequest::default(), serde_json::json!({})),
    ] {
        let (outcome, bodies) = sent_bodies(FIXTURE, UPDATE, |account| async move {
            account.todolists().update(2, &request).await
        })
        .await;
        outcome.expect("updated");
        assert_eq!(bodies, vec![expected]);
    }
}

/// Not a fixture case, and the reason the Rust runner skips `edit-sparse`: `edit` hands
/// its closure public fields, which can't record assignment, so it PUTs the name back too.
#[tokio::test]
async fn edit_puts_the_whole_writable_state_back() {
    let (outcome, bodies) = sent_bodies(
        FIXTURE,
        "edit-sparse: a todolist edit sends only the fields the block assigned",
        |account| async move {
            account
                .todolists()
                .edit(2, |list| {
                    list.description = String::new();
                    Ok(())
                })
                .await
        },
    )
    .await;
    outcome.expect("edited");
    let put = bodies.last().expect("a PUT");
    assert_eq!(put["description"], "");
    assert!(put.get("name").is_some());
}

#[tokio::test]
async fn edit_clear_clearing_the_description_leaves_the_name_intact() {
    run(
        FIXTURE,
        "edit-clear: clearing the description leaves the name intact",
        |account| async move {
            account
                .todolists()
                .edit(2, |list| {
                    list.description = String::new();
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
                .todolists()
                .replace(
                    2,
                    &UpdateTodolistOrGroupRequestContent {
                        name: "The whole new list".to_string(),
                        description: None,
                        track_todolist: None,
                    },
                )
                .await
        },
    )
    .await
    .expect("replaced");
}

#[tokio::test]
async fn update_track_is_sent_beside_the_fields_set_with_it() {
    for (case, track) in [
        (
            "update-track: track_todolist true is sent beside the fields set with it",
            true,
        ),
        (
            "update-track: track_todolist false takes the list off the hill chart",
            false,
        ),
    ] {
        run(FIXTURE, case, |account| async move {
            account
                .todolists()
                .update(
                    2,
                    &UpdateTodolistRequest {
                        name: Some("Hardware".to_string()),
                        track_todolist: Some(track),
                        ..Default::default()
                    },
                )
                .await
        })
        .await
        .expect("updated");
    }
}

#[tokio::test]
async fn edit_track_starts_unset_and_sends_what_the_closure_sets() {
    run(
        FIXTURE,
        "edit-track: track_todolist set alone in the callback is sent beside the name as read",
        |account| async move {
            account
                .todolists()
                .edit(2, |list| {
                    assert_eq!(list.track_todolist, None);
                    list.track_todolist = Some(false);
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}
