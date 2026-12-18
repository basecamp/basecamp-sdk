//! SPEC §5 (Schedule Entries): `update_entry`, `edit_entry` and `replace_entry`, from
//! `conformance/tests/schedule_entries_write.json`. The three `create-*` cases are plain
//! `create_entry` wire cases that share the file; they are reproduced here as well.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod composites_support;
mod support;

use basecamp_sdk::models::{
    CreateScheduleEntryRequestContent, RecurrenceFrequency, ReplaceScheduleEntryRequestContent,
    ScheduleEntry, ScheduleEntryRecurrence,
};
use basecamp_sdk::services::schedules::{ScheduleEntryFields, UpdateScheduleEntryRequest};
use basecamp_sdk::types::Date;
use basecamp_sdk::{ErrorCode, FlexibleTime};
use composites_support::{run, run_recording, sent_bodies};
use serde_json::{Value, json};
use wiremock::matchers::{method, path};
use wiremock::{Mock, MockServer, ResponseTemplate};

const FIXTURE: &str = "schedule_entries_write";
const ENTRY: i64 = 1_069_479_523;
const SCHEDULE: i64 = 1_069_479_520;

#[tokio::test]
async fn replace_omission_clears_unset_fields_are_sent_cleared_and_an_unaddressed_carve_out_stays_off_the_wire()
 {
    run(
        FIXTURE,
        "replace-omission-clears: unset fields are sent cleared, and an unaddressed participant list, join link and highlight stay off the wire",
        |account| async move {
            account
                .schedules()
                .replace_entry(
                    ENTRY,
                    &ReplaceScheduleEntryRequestContent {
                        summary: Some("Team Meeting".to_string()),
                        ..ReplaceScheduleEntryRequestContent::new("2026-06-05T06:00:00Z", "2026-06-05T08:30:00Z")
                    },
                )
                .await
        },
    )
    .await
    .expect("replaced");
}

#[tokio::test]
async fn replace_omission_clears_an_unset_summary_is_sent_as_empty() {
    run(
        FIXTURE,
        "replace-omission-clears: an unset summary is sent as empty",
        |account| async move {
            account
                .schedules()
                .replace_entry(
                    ENTRY,
                    &ReplaceScheduleEntryRequestContent::new(
                        "2026-06-05T06:00:00Z",
                        "2026-06-05T08:30:00Z",
                    ),
                )
                .await
        },
    )
    .await
    .expect("replaced");
}

#[tokio::test]
async fn replace_clears_carve_outs_explicit_empty_values_reach_the_wire() {
    run(
        FIXTURE,
        "replace-clears-carve-outs: explicit empty values reach the wire",
        |account| async move {
            account
                .schedules()
                .replace_entry(
                    ENTRY,
                    &ReplaceScheduleEntryRequestContent {
                        summary: Some("Team Meeting".to_string()),
                        participant_ids: Some(Vec::new()),
                        url: Some(String::new()),
                        highlighted: Some(false),
                        ..ReplaceScheduleEntryRequestContent::new(
                            "2026-06-05T06:00:00Z",
                            "2026-06-05T08:30:00Z",
                        )
                    },
                )
                .await
        },
    )
    .await
    .expect("replaced");
}

#[tokio::test]
async fn replace_single_request_the_raw_path_never_reads_before_writing() {
    run(
        FIXTURE,
        "replace-single-request: the raw path never reads before writing",
        |account| async move {
            account
                .schedules()
                .replace_entry(
                    ENTRY,
                    &ReplaceScheduleEntryRequestContent {
                        summary: Some("Offsite".to_string()),
                        starts_at: "2026-07-01T09:00:00Z".to_string(),
                        ends_at: "2026-07-01T17:00:00Z".to_string(),
                        description: Some("<div>Whole day.</div>".to_string()),
                        all_day: Some(true),
                        participant_ids: Some(vec![1_049_715_914]),
                        url: Some("https://meet.example.com/offsite".to_string()),
                        highlighted: Some(true),
                        notify: None,
                    },
                )
                .await
        },
    )
    .await
    .expect("replaced");
}

const UPDATE: &str =
    "update-single-request: a summary-only update reads the entry, then PUTs the summary alone";

#[tokio::test]
async fn update_single_request_a_summary_only_update_reads_the_entry_then_puts_the_summary_alone() {
    run(FIXTURE, UPDATE, |account| async move {
        account
            .schedules()
            .update_entry(
                ENTRY,
                &UpdateScheduleEntryRequest {
                    summary: Some("Team Meeting & Kickoff".to_string()),
                    ..Default::default()
                },
            )
            .await
    })
    .await
    .expect("updated");
}

#[tokio::test]
async fn update_join_link_a_caller_set_join_link_and_highlight_reach_the_wire() {
    run(
        FIXTURE,
        "update-join-link: a caller-set join link and highlight reach the wire",
        |account| async move {
            account
                .schedules()
                .update_entry(
                    ENTRY,
                    &UpdateScheduleEntryRequest {
                        url: Some("https://meet.example.com/new-room".to_string()),
                        highlighted: Some(true),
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
async fn update_clears_an_explicitly_empty_join_link_empty_participant_list_and_false_highlight_are_sent()
 {
    run(
        FIXTURE,
        "update-clears: an explicitly empty join link, empty participant list and false highlight are sent",
        |account| async move {
            account
                .schedules()
                .update_entry(
                    ENTRY,
                    &UpdateScheduleEntryRequest {
                        url: Some(String::new()),
                        highlighted: Some(false),
                        participant_ids: Some(Vec::new()),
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
async fn update_refuses_recurring_a_recurring_entry_is_refused_after_the_read_before_any_put() {
    let error = run(
        FIXTURE,
        "update-refuses-recurring: a recurring entry is refused after the read, before any PUT",
        |account| async move {
            account
                .schedules()
                .update_entry(
                    ENTRY,
                    &UpdateScheduleEntryRequest {
                        summary: Some("Moved".to_string()),
                        ..Default::default()
                    },
                )
                .await
        },
    )
    .await
    .expect_err("refused");
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(error.message().contains("recurs;"), "{error}");
    assert!(
        error
            .hint()
            .is_some_and(|hint| hint.contains("get_entry_occurrence")),
        "{error:?}"
    );
}

/// Not a fixture case: `update_entry` shares `edit_entry`'s refusal of a read that answers
/// for another entry, and sends nothing after it.
#[tokio::test]
async fn update_refuses_a_read_that_answers_for_another_entry_before_any_put() {
    let (outcome, bodies) = sent_bodies(
        FIXTURE,
        "edit-refuses-other-entry: a read that answers for another entry is refused before any PUT",
        |account| async move {
            account
                .schedules()
                .update_entry(
                    ENTRY,
                    &UpdateScheduleEntryRequest {
                        summary: Some("never written".to_string()),
                        ..Default::default()
                    },
                )
                .await
        },
    )
    .await;
    let error = outcome.expect_err("refused");
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(
        error
            .hint()
            .is_some_and(|hint| hint.contains("replace_entry")),
        "{error:?}"
    );
    assert_eq!(bodies.len(), 1, "the read alone");
}

/// Not a fixture case: the raw `replace_entry` reads nothing first, so a recurring entry's
/// PUT meets Basecamp's redirect to its occurrence, which is never followed: the 302
/// surfaces as an api error, and the occurrence is never written.
#[tokio::test]
async fn replace_entry_surfaces_a_recurring_entrys_redirect_as_an_api_error() {
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path(format!("/999/schedule_entries/{ENTRY}.json")))
        .respond_with(ResponseTemplate::new(302).insert_header(
            "Location",
            format!("/999/schedule_entries/{ENTRY}/occurrences/20260605.json").as_str(),
        ))
        .expect(1)
        .mount(&server)
        .await;
    let error = support::account(&server)
        .schedules()
        .replace_entry(
            ENTRY,
            &ReplaceScheduleEntryRequestContent {
                summary: Some("Moved".to_string()),
                ..ReplaceScheduleEntryRequestContent::new(
                    "2026-06-05T06:00:00Z",
                    "2026-06-05T08:30:00Z",
                )
            },
        )
        .await
        .expect_err("redirected");
    assert_eq!(error.http_status(), Some(302));
    assert_eq!(server.received_requests().await.unwrap().len(), 1);
}

/// Not a fixture case: after the read, every member set goes out exactly as given, `false`
/// and empties included, and a request that sets nothing is one PUT of an empty body.
/// Nothing from the read reaches the PUT.
#[tokio::test]
async fn update_sends_exactly_the_fields_set() {
    for (request, expected) in [
        (
            UpdateScheduleEntryRequest {
                summary: Some(String::new()),
                description: Some("<div>Agenda</div>".to_string()),
                all_day: Some(false),
                starts_at: Some(FlexibleTime::from("2026-06-01")),
                ends_at: Some(FlexibleTime::from("2026-06-02T10:00:00Z")),
                participant_ids: Some(vec![7]),
                url: Some(String::new()),
                highlighted: Some(false),
                notify: Some(true),
            },
            json!({
                "summary": "",
                "description": "<div>Agenda</div>",
                "all_day": false,
                "starts_at": "2026-06-01",
                "ends_at": "2026-06-02T10:00:00Z",
                "participant_ids": [7],
                "url": "",
                "highlighted": false,
                "notify": true,
            }),
        ),
        (
            UpdateScheduleEntryRequest {
                ends_at: Some(FlexibleTime::from("2026-06-05T09:00:00Z")),
                ..Default::default()
            },
            json!({"ends_at": "2026-06-05T09:00:00Z"}),
        ),
        // notify is sent only when true, as the to-do's is: Basecamp acts on the key's
        // presence, so a sent `false` would recompute a drafted entry's subscribers.
        (
            UpdateScheduleEntryRequest {
                summary: Some("Revised".to_string()),
                notify: Some(false),
                ..Default::default()
            },
            json!({"summary": "Revised"}),
        ),
        (UpdateScheduleEntryRequest::default(), json!({})),
    ] {
        let (outcome, bodies) = sent_bodies(FIXTURE, UPDATE, |account| async move {
            account.schedules().update_entry(ENTRY, &request).await
        })
        .await;
        outcome.expect("updated");
        assert_eq!(bodies, vec![Value::Null, expected], "the GET, then the PUT");
    }
}

const EDIT_SPARSE: &str =
    "edit-sparse: a schedule entry edit sends only the fields the block assigned";

/// Runs `edit_entry` with `mutate` against the `edit-sparse` case's read and hands back
/// every request body: `Null` for the GET, then the PUT's body when there was one.
async fn edit_bodies<F>(mutate: F) -> (ScheduleEntry, Vec<Value>)
where
    F: FnOnce(&mut ScheduleEntryFields) -> Result<(), basecamp_sdk::Error> + Send + 'static,
{
    let (outcome, bodies) = sent_bodies(FIXTURE, EDIT_SPARSE, |account| async move {
        account.schedules().edit_entry(ENTRY, mutate).await
    })
    .await;
    (outcome.expect("edited"), bodies)
}

/// Not a fixture case: the PUT carries exactly the fields the closure set, the clears
/// `""`, `[]` and `false` as given. Nothing else, no `null`, no `notify`.
#[tokio::test]
async fn edit_sends_exactly_the_fields_the_closure_set() {
    let (_, bodies) = edit_bodies(|entry| {
        entry.set_description("");
        entry.set_participant_ids(Vec::new());
        entry.set_highlighted(false);
        entry.set_url("");
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            Value::Null,
            json!({"description": "", "participant_ids": [], "highlighted": false, "url": ""}),
        ]
    );
}

/// Not a fixture case: setting the values the read returned still sends them, because
/// the read can lag what Basecamp holds.
#[tokio::test]
async fn edit_sends_fields_set_to_the_values_they_read() {
    let (_, bodies) = edit_bodies(|entry| {
        let summary = entry.summary().to_string();
        entry.set_summary(summary);
        let all_day = entry.all_day();
        entry.set_all_day(all_day);
        let starts_at = entry.starts_at().clone();
        entry.set_starts_at(starts_at);
        let ends_at = entry.ends_at().clone();
        entry.set_ends_at(ends_at);
        Ok(())
    })
    .await;
    assert_eq!(
        bodies,
        vec![
            Value::Null,
            json!({
                "summary": "Team Meeting",
                "all_day": false,
                "starts_at": "2026-06-05T06:00:00Z",
                "ends_at": "2026-06-05T08:30:00Z",
            }),
        ]
    );
}

/// Not a fixture case: a closure that sets no field sends no PUT and returns the read;
/// `notify` is a directive, so set alone it sends nothing either.
#[tokio::test]
async fn edit_sends_no_put_for_a_closure_that_sets_no_field() {
    let (entry, bodies) = edit_bodies(|_| Ok(())).await;
    assert_eq!(bodies, vec![Value::Null]);
    assert_eq!(entry.summary, "Team Meeting");

    let (entry, bodies) = edit_bodies(|entry| {
        entry.set_notify(true);
        Ok(())
    })
    .await;
    assert_eq!(bodies, vec![Value::Null]);
    assert_eq!(entry.summary, "Team Meeting");
}

/// Not a fixture case: `notify` rides along beside a field only when true; a false one is
/// never sent.
#[tokio::test]
async fn edit_sends_notify_only_when_true_beside_a_field() {
    for (notify, expected) in [
        (true, json!({"summary": "Team Sync", "notify": true})),
        (false, json!({"summary": "Team Sync"})),
    ] {
        let (_, bodies) = edit_bodies(move |entry| {
            entry.set_notify(notify);
            entry.set_summary("Team Sync");
            Ok(())
        })
        .await;
        assert_eq!(bodies, vec![Value::Null, expected]);
    }
}

#[tokio::test]
async fn edit_refuses_recurring_a_recurring_entry_is_refused_before_the_block_runs_or_any_put() {
    run(
        FIXTURE,
        "edit-refuses-recurring: a recurring entry is refused before the block runs or any PUT",
        |account| async move {
            account
                .schedules()
                .edit_entry(ENTRY, |_| panic!("the block never runs"))
                .await
        },
    )
    .await
    .expect_err("refused");
}

#[tokio::test]
async fn edit_refuses_other_entry_a_read_that_answers_for_another_entry_is_refused_before_any_put()
{
    run(
        FIXTURE,
        "edit-refuses-other-entry: a read that answers for another entry is refused before any PUT",
        |account| async move {
            account
                .schedules()
                .edit_entry(ENTRY, |entry| {
                    entry.set_summary("never written");
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect_err("refused");
}

#[tokio::test]
async fn edit_clear_clearing_the_description_keeps_every_other_field() {
    run(
        FIXTURE,
        "edit-clear: clearing the description keeps every other field",
        |account| async move {
            account
                .schedules()
                .edit_entry(ENTRY, |entry| {
                    entry.set_description("");
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn edit_untouched_a_block_that_never_assigns_the_join_link_highlight_or_participants_leaves_them_off_the_wire()
 {
    run(
        FIXTURE,
        "edit-untouched: a block that never assigns the join link, highlight or participants leaves them off the wire",
        |account| async move {
            account
                .schedules()
                .edit_entry(ENTRY, |entry| {
                    assert_eq!(entry.url(), Some("https://meet.example.com/team"));
                    assert_eq!(entry.highlighted(), Some(true));
                    assert_eq!(
                        entry.participant_ids(),
                        Some(&[1_049_715_914, 1_049_715_915][..])
                    );
                    entry.set_summary("Team Sync");
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn edit_touched_assigning_the_value_the_read_already_returned_still_sends_it() {
    run(
        FIXTURE,
        "edit-touched: assigning the value the read already returned still sends it",
        |account| async move {
            account
                .schedules()
                .edit_entry(ENTRY, |entry| {
                    let url = entry.url().unwrap_or_default().to_string();
                    entry.set_url(url);
                    let highlighted = entry.highlighted().unwrap_or_default();
                    entry.set_highlighted(highlighted);
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn create_join_link_url_highlighted_and_status_reach_the_wire_on_create() {
    run(
        FIXTURE,
        "create-join-link: url, highlighted and status reach the wire on create",
        |account| async move {
            account
                .schedules()
                .create_entry(
                    SCHEDULE,
                    &CreateScheduleEntryRequestContent {
                        url: Some("https://zoom.us/j/999".to_string()),
                        highlighted: Some(true),
                        status: Some("drafted".to_string()),
                        ..CreateScheduleEntryRequestContent::new(
                            "Kickoff call",
                            "2026-06-05T06:00:00Z",
                            "2026-06-05T08:30:00Z",
                        )
                    },
                )
                .await
        },
    )
    .await
    .expect("created");
}

#[tokio::test]
async fn create_omits_unset_an_unset_join_link_highlight_and_status_stay_off_the_wire() {
    run(
        FIXTURE,
        "create-omits-unset: an unset join link, highlight and status stay off the wire",
        |account| async move {
            account
                .schedules()
                .create_entry(
                    SCHEDULE,
                    &CreateScheduleEntryRequestContent::new(
                        "Kickoff call",
                        "2026-06-05T06:00:00Z",
                        "2026-06-05T08:30:00Z",
                    ),
                )
                .await
        },
    )
    .await
    .expect("created");
}

#[tokio::test]
async fn create_all_day_bare_date_a_bare_date_reaches_the_wire_on_create_matching_replace() {
    run(
        FIXTURE,
        "create-all-day-bare-date: a bare date reaches the wire on create, matching replace",
        |account| async move {
            account
                .schedules()
                .create_entry(
                    SCHEDULE,
                    &CreateScheduleEntryRequestContent {
                        all_day: Some(true),
                        ..CreateScheduleEntryRequestContent::new(
                            "Offsite",
                            "2026-06-01",
                            "2026-06-02",
                        )
                    },
                )
                .await
        },
    )
    .await
    .expect("created");
}

/// Not a fixture case: the bounds are sent verbatim, so an all-day entry's bare dates
/// reach the wire unparsed and unrendered.
#[tokio::test]
async fn edit_round_trips_bare_date_bounds_verbatim() {
    let (entry, requests) = run_recording(
        FIXTURE,
        "edit-untouched: a block that never assigns the join link, highlight or participants leaves them off the wire",
        |account| async move {
            account
                .schedules()
                .edit_entry(ENTRY, |entry| {
                    entry.set_starts_at("2026-06-01");
                    entry.set_ends_at("2026-06-02");
                    entry.set_all_day(true);
                    entry.set_summary("Team Sync");
                    Ok(())
                })
                .await
        },
    )
    .await;
    let entry = entry.expect("edited");
    assert_eq!(entry.summary, "Team Sync");
    let put = requests
        .iter()
        .find(|request| request.method == "PUT")
        .expect("the edit is a PUT");
    let body: serde_json::Value = serde_json::from_slice(&put.body).expect("a JSON body");
    assert_eq!(body["starts_at"], "2026-06-01");
    assert_eq!(body["ends_at"], "2026-06-02");
    assert_eq!(body["all_day"], true);
}

/// `time_zone_name` reaches the wire on create when set, and stays off it when not.
#[tokio::test]
async fn create_sends_time_zone_name_only_when_set() {
    let entry: Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/schedules/entry_get.json"
    ))
    .unwrap();
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path(format!("/999/schedules/{SCHEDULE}/entries.json")))
        .respond_with(ResponseTemplate::new(201).set_body_json(entry))
        .expect(2)
        .mount(&server)
        .await;

    let account = support::account(&server);
    let schedules = account.schedules();
    let plain = CreateScheduleEntryRequestContent::new(
        "Standup",
        "2026-03-02T15:00:00Z",
        "2026-03-02T15:15:00Z",
    );
    schedules
        .create_entry(
            SCHEDULE,
            &CreateScheduleEntryRequestContent {
                recurrence_schedule: Some(ScheduleEntryRecurrence::new(
                    RecurrenceFrequency::EveryWeek,
                )),
                time_zone_name: Some("America/Chicago".into()),
                ..plain.clone()
            },
        )
        .await
        .expect("created");
    schedules
        .create_entry(SCHEDULE, &plain)
        .await
        .expect("created");

    let requests = server.received_requests().await.unwrap();
    let with_zone: Value = serde_json::from_slice(&requests[0].body).expect("a JSON body");
    let without_zone: Value = serde_json::from_slice(&requests[1].body).expect("a JSON body");
    assert_eq!(with_zone["time_zone_name"], "America/Chicago");
    assert!(without_zone.get("time_zone_name").is_none());
}

/// Not a fixture case: a recurrence and its end date reach the wire on create, and the
/// entry's recurrence reads back, null days included.
#[tokio::test]
async fn create_sends_recurrence_and_reads_it_back() {
    let mut entry: Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/schedules/entry_get.json"
    ))
    .unwrap();
    entry["recurrence_schedule"] = json!({
        "frequency": "every_month",
        "days": null,
        "hour": 15,
        "minute": 0,
        "week_instance": -1,
        "week_interval": null,
        "month_interval": null,
        "start_date": "2026-01-27",
        "end_date": "2026-12-31",
        "duration": 3600
    });
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path(format!("/999/schedules/{SCHEDULE}/entries.json")))
        .respond_with(ResponseTemplate::new(201).set_body_json(entry))
        .expect(1)
        .mount(&server)
        .await;

    let created = support::account(&server)
        .schedules()
        .create_entry(
            SCHEDULE,
            &CreateScheduleEntryRequestContent {
                recurrence_schedule: Some(ScheduleEntryRecurrence {
                    week_instance: Some(-1),
                    ..ScheduleEntryRecurrence::new(RecurrenceFrequency::EveryMonth)
                }),
                recurs_until: Some(Date::parse("2026-12-31").expect("a date")),
                ..CreateScheduleEntryRequestContent::new(
                    "Monthly review",
                    "2026-01-27T15:00:00Z",
                    "2026-01-27T16:00:00Z",
                )
            },
        )
        .await
        .expect("created");

    let requests = server.received_requests().await.unwrap();
    let body: Value = serde_json::from_slice(&requests[0].body).expect("a JSON body");
    assert_eq!(
        body["recurrence_schedule"],
        json!({"frequency": "every_month", "week_instance": -1})
    );
    assert_eq!(body["recurs_until"], "2026-12-31");

    let recurrence = created.recurrence_schedule.expect("a recurrence");
    assert_eq!(recurrence.frequency, RecurrenceFrequency::EveryMonth);
    assert_eq!(recurrence.days, None);
    assert_eq!((recurrence.hour, recurrence.minute), (15, 0));
    assert_eq!(recurrence.week_instance, Some(-1));
    assert_eq!(recurrence.month_interval, None);
    assert_eq!(recurrence.start_date.to_string(), "2026-01-27");
    assert_eq!(
        recurrence.end_date.map(|d| d.to_string()).as_deref(),
        Some("2026-12-31")
    );
    assert_eq!(recurrence.duration, Some(3600));
}
