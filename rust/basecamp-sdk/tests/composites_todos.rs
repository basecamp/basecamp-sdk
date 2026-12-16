//! SPEC §5 "Merge-Safe Write Surface (Todos)", from `conformance/tests/todos_write.json`.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod composites_support;

use basecamp_sdk::ErrorCode;
use basecamp_sdk::models::{
    RecurrenceFrequency, ReplaceTodoRequestContent, Todo, TodoRepetitionPattern,
    TodoRepetitionScheduleAttributes,
};
use basecamp_sdk::services::DateChange;
use basecamp_sdk::services::todos::UpdateTodoRequest;
use basecamp_sdk::types::Date;
use composites_support::{run, run_recording, sent_bodies};

const FIXTURE: &str = "todos_write";

#[tokio::test]
async fn update_merge_content_only_update_preserves_every_unset_field() {
    run(
        FIXTURE,
        "update-merge: content-only update preserves every unset field",
        |account| async move {
            account
                .todos()
                .update(
                    456,
                    &UpdateTodoRequest {
                        content: Some("New title".to_string()),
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
async fn edit_clear_setting_fields_empty_clears_them_while_everything_else_is_preserved() {
    run(
        FIXTURE,
        "edit-clear: setting fields empty clears them while everything else is preserved",
        |account| async move {
            account
                .todos()
                .edit(456, |todo| {
                    todo.description = String::new();
                    todo.assignee_ids = Vec::new();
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
                .todos()
                .replace(456, &ReplaceTodoRequestContent::new("The whole new todo"))
                .await
        },
    )
    .await
    .expect("replaced");
}

#[tokio::test]
async fn replace_omission_clears_a_start_date_alone_is_sent_with_the_same_due_date() {
    run(
        FIXTURE,
        "replace-omission-clears: a start date alone is sent with the same due date",
        |account| async move {
            account
                .todos()
                .replace(
                    456,
                    &ReplaceTodoRequestContent {
                        starts_on: Some(Date::parse("2024-02-01").unwrap()),
                        ..ReplaceTodoRequestContent::new("The whole new todo")
                    },
                )
                .await
        },
    )
    .await
    .expect("replaced");
}

#[tokio::test]
async fn update_dates_a_legacy_start_date_with_no_due_date_is_dropped_not_made_a_due_date() {
    run(
        FIXTURE,
        "update-dates: a legacy start date with no due date is dropped, not made a due date",
        |account| async move {
            account
                .todos()
                .update(
                    456,
                    &UpdateTodoRequest {
                        content: Some("Buy oat milk".to_string()),
                        ..Default::default()
                    },
                )
                .await
        },
    )
    .await
    .expect("updated");
}

/// Not a fixture case: SPEC §18 "Explicit Clears" fills only what the caller left
/// unset. A set member, empty or not, goes out as written; a set due date is never
/// replaced by the start date's default, and a set start date beside it stays its own.
#[tokio::test]
async fn replace_sends_a_callers_values_over_the_fill() {
    let (outcome, bodies) = sent_bodies(FIXTURE, "replace-omission-clears: sparse replace sends every unset clearable field as cleared, with no GET", |account| async move {
        account
            .todos()
            .replace(
                456,
                &ReplaceTodoRequestContent {
                    description: Some("<p>Kept</p>".to_string()),
                    assignee_ids: Some(vec![100]),
                    completion_subscriber_ids: Some(Vec::new()),
                    due_on: Some(Date::parse("2024-03-01").unwrap()),
                    notify: Some(false),
                    ..ReplaceTodoRequestContent::new("The whole new todo")
                },
            )
            .await
    })
    .await;
    outcome.expect("replaced");
    assert_eq!(
        bodies,
        vec![serde_json::json!({
            "content": "The whole new todo",
            "description": "<p>Kept</p>",
            "assignee_ids": [100],
            "completion_subscriber_ids": [],
            "due_on": "2024-03-01",
            "starts_on": "",
            "notify": false,
        })]
    );

    let (outcome, bodies) = sent_bodies(FIXTURE, "replace-omission-clears: sparse replace sends every unset clearable field as cleared, with no GET", |account| async move {
        account
            .todos()
            .replace(
                456,
                &ReplaceTodoRequestContent {
                    due_on: Some(Date::parse("2024-03-01").unwrap()),
                    starts_on: Some(Date::parse("2024-02-01").unwrap()),
                    ..ReplaceTodoRequestContent::new("The whole new todo")
                },
            )
            .await
    })
    .await;
    outcome.expect("replaced");
    assert_eq!(bodies[0]["due_on"], "2024-03-01");
    assert_eq!(bodies[0]["starts_on"], "2024-02-01");
    assert!(bodies[0].get("repetition_schedule_attributes").is_none());
    assert!(bodies[0].get("notify").is_none());
}

/// Not a fixture case: the composites' cleared dates go out as `""`, never `null` and
/// never omitted. `TodoFields` holds `Option<Date>`, which cannot spell `""`, so the
/// clear is the generated replace's explicit-clear fill.
#[tokio::test]
async fn edit_sends_cleared_dates_as_empty_strings() {
    let (outcome, bodies) = sent_bodies(
        FIXTURE,
        "edit-dates: clearing the due date clears the start date too",
        |account| async move {
            account
                .todos()
                .edit(456, |todo| {
                    todo.due_on = None;
                    Ok(())
                })
                .await
        },
    )
    .await;
    outcome.expect("edited");
    let put = bodies.last().expect("a PUT");
    assert_eq!(put["due_on"], serde_json::json!(""));
    assert_eq!(put["starts_on"], serde_json::json!(""));
}

async fn update_is_refused(name: &str) {
    let error = run(FIXTURE, name, |account| async move {
        account
            .todos()
            .update(
                456,
                &UpdateTodoRequest {
                    content: Some("New title".to_string()),
                    ..Default::default()
                },
            )
            .await
    })
    .await
    .expect_err("refused");
    assert_eq!(error.code(), ErrorCode::ApiError);
    assert_eq!(error.http_status(), None);
    assert!(!error.is_retryable());
}

#[tokio::test]
async fn update_kill_an_array_description_is_refused_before_the_full_replace_put() {
    update_is_refused("update-kill: an array description is refused before the full-replace PUT")
        .await;
}

#[tokio::test]
async fn update_kill_an_empty_object_description_is_refused_not_coalesced_to_empty() {
    update_is_refused(
        "update-kill: an empty-object description is refused, not coalesced to empty",
    )
    .await;
}

#[tokio::test]
async fn update_kill_a_bare_scalar_description_is_refused_before_the_full_replace_put() {
    update_is_refused(
        "update-kill: a bare-scalar description is refused before the full-replace PUT",
    )
    .await;
}

#[tokio::test]
async fn edit_aborts_before_the_put_when_the_closure_fails() {
    let server = wiremock::MockServer::start().await;
    let fixture = std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../conformance/tests/todos_write.json"
    ))
    .expect("fixture");
    let cases: Vec<serde_json::Value> = serde_json::from_str(&fixture).expect("json");
    wiremock::Mock::given(wiremock::matchers::method("GET"))
        .respond_with(
            wiremock::ResponseTemplate::new(200)
                .set_body_json(&cases[0]["mockResponses"][0]["body"]),
        )
        .mount(&server)
        .await;
    let account =
        basecamp_sdk::Client::builder(basecamp_sdk::Config::default().with_base_url(server.uri()))
            .access_token("test-token")
            .build()
            .expect("client")
            .for_account("999");
    let error = account
        .todos()
        .edit(456, |_| Err(basecamp_sdk::Error::usage("changed my mind")))
        .await
        .expect_err("aborted");
    assert_eq!(error.code(), ErrorCode::Usage);
    let requests = server.received_requests().await.unwrap_or_default();
    assert_eq!(requests.len(), 1);
    assert_eq!(requests[0].method.as_str(), "GET");
}

fn weekly_until_june() -> TodoRepetitionScheduleAttributes {
    TodoRepetitionScheduleAttributes {
        repeats_until: Some(Date::parse("2024-06-30").unwrap()),
        ..TodoRepetitionScheduleAttributes::new(TodoRepetitionPattern::new(
            RecurrenceFrequency::EveryWeek,
        ))
    }
}

fn put_body(requests: &[wiremock::Request]) -> serde_json::Value {
    let put = requests
        .iter()
        .find(|request| request.method.as_str() == "PUT")
        .expect("a PUT");
    serde_json::from_slice(&put.body).expect("JSON body")
}

#[tokio::test]
async fn update_merge_a_repeating_todos_schedule_is_never_sent_back() {
    let (outcome, requests) = run_recording(
        FIXTURE,
        "update-merge: a repeating to-do's schedule is never sent back",
        |account| async move {
            account
                .todos()
                .update(
                    456,
                    &UpdateTodoRequest {
                        content: Some("New title".to_string()),
                        ..Default::default()
                    },
                )
                .await
        },
    )
    .await;
    outcome.expect("updated");
    let body = put_body(&requests);
    assert!(body.get("repetition_schedule_attributes").is_none());
    assert!(body.get("repetition_schedule").is_none());
}

#[tokio::test]
async fn update_repetition_a_set_schedule_is_sent_verbatim() {
    run(
        FIXTURE,
        "update-repetition: a set schedule is sent as repetition_schedule_attributes, verbatim",
        |account| async move {
            account
                .todos()
                .update(
                    456,
                    &UpdateTodoRequest {
                        repetition_schedule_attributes: Some(weekly_until_june()),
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
async fn update_repetition_a_blank_frequency_stops_the_todo_repeating() {
    let (outcome, requests) = run_recording(
        FIXTURE,
        "update-repetition: a blank frequency stops the to-do repeating",
        |account| async move {
            account
                .todos()
                .update(
                    456,
                    &UpdateTodoRequest {
                        repetition_schedule_attributes: Some(
                            TodoRepetitionScheduleAttributes::new(TodoRepetitionPattern::new(
                                RecurrenceFrequency::from(""),
                            )),
                        ),
                        ..Default::default()
                    },
                )
                .await
        },
    )
    .await;
    outcome.expect("updated");
    assert_eq!(
        put_body(&requests)["repetition_schedule_attributes"],
        serde_json::json!({"schedule": {"frequency": ""}})
    );
}

#[tokio::test]
async fn edit_repetition_a_schedule_set_in_the_closure_is_sent() {
    run(
        FIXTURE,
        "edit-repetition: a schedule set in the callback is sent; the read shape never is",
        |account| async move {
            account
                .todos()
                .edit(456, |todo| {
                    assert_eq!(todo.repetition_schedule_attributes, None, "never read back");
                    todo.repetition_schedule_attributes = Some(weekly_until_june());
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn update_dates_a_start_date_on_an_undated_todo_becomes_its_due_date_too() {
    run(
        FIXTURE,
        "update-dates: a start date on a to-do with no due date becomes its due date too",
        |account| async move {
            account
                .todos()
                .update(
                    456,
                    &UpdateTodoRequest {
                        starts_on: Some(DateChange::On(Date::parse("2024-02-01").unwrap())),
                        ..Default::default()
                    },
                )
                .await
        },
    )
    .await
    .expect("updated");
}

// The fixture states the PUT body Basecamp must receive; update and edit owe the same one.
#[tokio::test]
async fn update_dates_clearing_the_due_date_clears_the_start_date_too() {
    run(
        FIXTURE,
        "edit-dates: clearing the due date clears the start date too",
        |account| async move {
            account
                .todos()
                .update(
                    456,
                    &UpdateTodoRequest {
                        due_on: Some(DateChange::Clear),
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
async fn edit_dates_clearing_the_due_date_clears_the_start_date_too() {
    run(
        FIXTURE,
        "edit-dates: clearing the due date clears the start date too",
        |account| async move {
            account
                .todos()
                .edit(456, |todo| {
                    todo.due_on = None;
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn edit_dates_clearing_only_the_start_date_keeps_the_due_date() {
    run(
        FIXTURE,
        "edit-dates: clearing only the start date keeps the due date",
        |account| async move {
            account
                .todos()
                .edit(456, |todo| {
                    todo.starts_on = None;
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn edit_dates_a_start_date_set_on_an_undated_todo_becomes_its_due_date_too() {
    run(
        FIXTURE,
        "edit-dates: a start date set on an undated to-do becomes its due date too",
        |account| async move {
            account
                .todos()
                .edit(456, |todo| {
                    todo.starts_on = Some(Date::parse("2024-02-01").unwrap());
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn replace_repetition_replace_sends_the_schedule_verbatim() {
    run(
        FIXTURE,
        "replace-repetition: replace sends repetition_schedule_attributes verbatim",
        |account| async move {
            account
                .todos()
                .replace(
                    456,
                    &ReplaceTodoRequestContent {
                        due_on: Some(Date::parse("2024-03-01").unwrap()),
                        repetition_schedule_attributes: Some(
                            TodoRepetitionScheduleAttributes::new(TodoRepetitionPattern {
                                week_interval: Some(2),
                                ..TodoRepetitionPattern::new(RecurrenceFrequency::CustomWeek)
                            }),
                        ),
                        ..ReplaceTodoRequestContent::new("Water the plants")
                    },
                )
                .await
        },
    )
    .await
    .expect("replaced");
}

#[test]
fn a_todo_decodes_its_repetition_schedule() {
    let text = std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../spec/fixtures/todos/get.json"
    ))
    .expect("fixture");
    let todo: Todo = serde_json::from_str(&text).expect("decodes");
    let schedule = todo.repetition_schedule.expect("repetition_schedule");
    assert_eq!(schedule.frequency, RecurrenceFrequency::EveryWeek);
    assert_eq!(schedule.days, Some(vec![4]));
    assert_eq!(schedule.end_date, Some(Date::parse("2023-06-30").unwrap()));
}
