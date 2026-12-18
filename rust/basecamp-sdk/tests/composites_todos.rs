//! SPEC §5 (Todos): `update`, `edit` and `replace`, from `conformance/tests/todos_write.json`.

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

const UPDATE: &str = "update-single-request: a content-only update is one PUT of the content alone";

#[tokio::test]
async fn update_single_request_a_content_only_update_is_one_put_of_the_content_alone() {
    run(FIXTURE, UPDATE, |account| async move {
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
    .expect("updated");
}

#[tokio::test]
async fn update_dates_a_start_date_alone_is_sent_alone() {
    run(
        FIXTURE,
        "update-dates: a start date alone is sent alone",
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

/// Sends `request` through `update` and hands back every request body it made.
async fn update_bodies(request: UpdateTodoRequest) -> Vec<serde_json::Value> {
    let (outcome, bodies) = sent_bodies(FIXTURE, UPDATE, |account| async move {
        account.todos().update(456, &request).await
    })
    .await;
    outcome.expect("updated");
    bodies
}

/// Not a fixture case: every member set goes out exactly as given, empties included, in
/// one PUT and nothing else.
#[tokio::test]
async fn update_sends_exactly_the_fields_set() {
    let bodies = update_bodies(UpdateTodoRequest {
        content: Some("Buy oat milk".to_string()),
        description: Some(String::new()),
        assignee_ids: Some(Vec::new()),
        completion_subscriber_ids: Some(vec![7]),
        due_on: Some(DateChange::Clear),
        starts_on: Some(DateChange::On(Date::parse("2024-02-01").unwrap())),
        notify: Some(true),
        repetition_schedule_attributes: Some(weekly_until_june()),
    })
    .await;
    assert_eq!(
        bodies,
        vec![serde_json::json!({
            "content": "Buy oat milk",
            "description": "",
            "assignee_ids": [],
            "completion_subscriber_ids": [7],
            "due_on": "",
            "starts_on": "2024-02-01",
            "notify": true,
            "repetition_schedule_attributes": {
                "schedule": {"frequency": "every_week"},
                "repeats_until": "2024-06-30",
            },
        })]
    );
}

/// Not a fixture case: no client-side date settling, no explicit clear, and `notify` is a
/// send directive sent only when true.
#[tokio::test]
async fn update_sends_a_cleared_due_date_alone_and_never_a_false_notify() {
    let bodies = update_bodies(UpdateTodoRequest {
        due_on: Some(DateChange::Clear),
        notify: Some(false),
        ..Default::default()
    })
    .await;
    assert_eq!(bodies, vec![serde_json::json!({"due_on": ""})]);
}

/// Not a fixture case: a request that sets nothing is one PUT of an empty body, like
/// `cards.update`.
#[tokio::test]
async fn update_with_nothing_set_sends_an_empty_body() {
    let bodies = update_bodies(UpdateTodoRequest::default()).await;
    assert_eq!(bodies, vec![serde_json::json!({})]);
}

const EDIT_SPARSE: &str = "edit-sparse: a to-do edit sends only the fields the block assigned";

/// Runs `edit` with `mutate` against the `edit-sparse` case's read and hands back every
/// request body: `Null` for the GET, then the PUT's body when there was one.
async fn edit_bodies<F>(mutate: F) -> (Todo, Vec<serde_json::Value>)
where
    F: FnOnce(&mut basecamp_sdk::services::todos::TodoFields) -> Result<(), basecamp_sdk::Error>
        + Send
        + 'static,
{
    let (outcome, bodies) = sent_bodies(FIXTURE, EDIT_SPARSE, |account| async move {
        account.todos().edit(456, mutate).await
    })
    .await;
    (outcome.expect("edited"), bodies)
}

/// Not a fixture case: the PUT carries exactly the fields the closure set, and the
/// clears `""` and `[]` go out as given. Nothing else, no `null`, no `notify`.
#[tokio::test]
async fn edit_sends_exactly_the_fields_the_closure_set() {
    let (_, bodies) = edit_bodies(|todo| {
        todo.set_description("");
        todo.set_assignee_ids(Vec::new());
        todo.set_due_on(None);
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            serde_json::Value::Null,
            serde_json::json!({"description": "", "assignee_ids": [], "due_on": ""}),
        ]
    );
}

/// Not a fixture case: setting the value the read returned still sends it, because the
/// read can lag what Basecamp holds.
#[tokio::test]
async fn edit_sends_a_field_set_to_the_value_it_read() {
    let (_, bodies) = edit_bodies(|todo| {
        let content = todo.content().to_string();
        todo.set_content(content);
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            serde_json::Value::Null,
            serde_json::json!({"content": "Buy milk"})
        ]
    );
}

/// Not a fixture case: a closure that sets nothing sends no PUT and returns the read;
/// `notify` is a directive, so set alone it sends nothing either.
#[tokio::test]
async fn edit_sends_no_put_for_a_closure_that_sets_no_field() {
    let (todo, bodies) = edit_bodies(|_| Ok(())).await;
    assert_eq!(bodies, vec![serde_json::Value::Null]);
    assert_eq!(todo.content, "Buy milk");

    let (todo, bodies) = edit_bodies(|todo| {
        todo.notify = true;
        Ok(())
    })
    .await;
    assert_eq!(bodies, vec![serde_json::Value::Null]);
    assert_eq!(todo.content, "Buy milk");
}

/// Not a fixture case: `notify` rides along only when true and only beside a field, and
/// a repetition schedule on its own is a field: it makes the edit write.
#[tokio::test]
async fn edit_sends_notify_beside_a_field_and_a_schedule_alone() {
    let (_, bodies) = edit_bodies(|todo| {
        todo.notify = true;
        todo.set_completion_subscriber_ids(vec![7]);
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            serde_json::Value::Null,
            serde_json::json!({"completion_subscriber_ids": [7], "notify": true}),
        ]
    );

    let (_, bodies) = edit_bodies(|todo| {
        todo.repetition_schedule_attributes = Some(weekly_until_june());
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            serde_json::Value::Null,
            serde_json::json!({"repetition_schedule_attributes": {
                "schedule": {"frequency": "every_week"},
                "repeats_until": "2024-06-30",
            }}),
        ]
    );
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
                    todo.set_description("");
                    todo.set_assignee_ids(Vec::new());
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

/// Not a fixture case: a cleared date goes out as `""`, never `null`, and alone: no
/// client-side settling adds the start date, which Basecamp clears itself.
#[tokio::test]
async fn edit_sends_a_cleared_due_date_as_an_empty_string_alone() {
    let (outcome, bodies) = sent_bodies(
        FIXTURE,
        "edit-dates: clearing the due date clears the start date too",
        |account| async move {
            account
                .todos()
                .edit(456, |todo| {
                    todo.set_due_on(None);
                    Ok(())
                })
                .await
        },
    )
    .await;
    outcome.expect("edited");
    assert_eq!(
        bodies,
        vec![serde_json::Value::Null, serde_json::json!({"due_on": ""})]
    );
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
async fn edit_dates_clearing_the_due_date_clears_the_start_date_too() {
    run(
        FIXTURE,
        "edit-dates: clearing the due date clears the start date too",
        |account| async move {
            account
                .todos()
                .edit(456, |todo| {
                    todo.set_due_on(None);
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
                    todo.set_starts_on(None);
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
                    todo.set_starts_on(Some(Date::parse("2024-02-01").unwrap()));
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
