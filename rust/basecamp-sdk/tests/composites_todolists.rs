//! SPEC §5 "Merge-Safe Write Surface (Todolists)", from
//! `conformance/tests/todolists_write.json`.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod composites_support;

use basecamp_sdk::models::UpdateTodolistOrGroupRequestContent;
use basecamp_sdk::services::todolists::UpdateTodolistRequest;
use composites_support::run;

const FIXTURE: &str = "todolists_write";

#[tokio::test]
async fn update_merge_name_only_update_preserves_the_description() {
    run(
        FIXTURE,
        "update-merge: name-only update preserves the description",
        |account| async move {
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
        },
    )
    .await
    .expect("updated");
}

#[tokio::test]
async fn update_group_the_same_composite_preserves_a_todolist_groups_description() {
    run(
        FIXTURE,
        "update-group: the same composite preserves a todolist group's description",
        |account| async move {
            account
                .todolists()
                .update(
                    2,
                    &UpdateTodolistRequest {
                        name: Some("Renamed group".to_string()),
                        ..Default::default()
                    },
                )
                .await
        },
    )
    .await
    .expect("updated");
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
async fn update_track_sends_an_explicit_choice_beside_the_preserved_state() {
    for (case, track) in [
        (
            "update-track: track_todolist true is sent beside the preserved name and description",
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
        "edit-track: track_todolist set in the callback is sent",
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
