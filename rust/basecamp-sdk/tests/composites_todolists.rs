//! SPEC §5 (Todolists): `update`, `edit` and `replace`, from
//! `conformance/tests/todolists_write.json`.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod composites_support;

use basecamp_sdk::models::{Todolist, UpdateTodolistOrGroupRequestContent};
use basecamp_sdk::services::todolists::{TodolistFields, UpdateTodolistRequest};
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

const EDIT_SPARSE: &str = "edit-sparse: a todolist edit sends only the fields the block assigned";

/// Runs `edit` with `mutate` against the `edit-sparse` case's read and hands back every
/// request body: `Null` for the GET, then the PUT's body when there was one.
async fn edit_bodies<F>(mutate: F) -> (Todolist, Vec<serde_json::Value>)
where
    F: FnOnce(&mut TodolistFields) -> Result<(), basecamp_sdk::Error> + Send + 'static,
{
    let (outcome, bodies) = sent_bodies(FIXTURE, EDIT_SPARSE, |account| async move {
        account.todolists().edit(2, mutate).await
    })
    .await;
    (outcome.expect("edited"), bodies)
}

/// Not a fixture case: the PUT carries exactly the fields the closure set, a `""` clear
/// as given, and a name set to the value it read is still sent.
#[tokio::test]
async fn edit_sends_exactly_the_fields_the_closure_set() {
    let (_, bodies) = edit_bodies(|list| {
        list.set_description("");
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            serde_json::Value::Null,
            serde_json::json!({"description": ""})
        ]
    );

    let (_, bodies) = edit_bodies(|list| {
        let name = list.name().to_string();
        list.set_name(name);
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            serde_json::Value::Null,
            serde_json::json!({"name": "Hardware"})
        ]
    );
}

/// Not a fixture case: a closure that sets nothing sends no PUT and returns the read.
#[tokio::test]
async fn edit_sends_no_put_for_a_closure_that_sets_nothing() {
    let (list, bodies) = edit_bodies(|_| Ok(())).await;
    assert_eq!(bodies, vec![serde_json::Value::Null]);
    assert_eq!(list.name, "Hardware");
}

/// Not a fixture case: `track_todolist` set alone goes out beside the name as read,
/// because Basecamp 400s a body carrying only it; set beside a field, it goes out with
/// that field alone.
#[tokio::test]
async fn edit_sends_track_todolist_beside_the_name_as_read_or_the_field_set() {
    let (_, bodies) = edit_bodies(|list| {
        list.track_todolist = Some(true);
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            serde_json::Value::Null,
            serde_json::json!({"name": "Hardware", "track_todolist": true}),
        ]
    );

    let (_, bodies) = edit_bodies(|list| {
        list.track_todolist = Some(false);
        list.set_description("<p>Tracked</p>");
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            serde_json::Value::Null,
            serde_json::json!({"description": "<p>Tracked</p>", "track_todolist": false}),
        ]
    );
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
                    list.set_description("");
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
