//! SPEC §5 "Merge-Safe Write Surface (Schedule Entries)", from
//! `conformance/tests/schedule_entries_write.json`. The three `create-*` cases are plain
//! `create_entry` wire cases that share the file; they are reproduced here as well.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod composites_support;
mod support;

use basecamp_sdk::FlexibleTime;
use basecamp_sdk::models::{
    CreateScheduleEntryRequestContent, RecurrenceFrequency, ReplaceScheduleEntryRequestContent,
    ScheduleEntryRecurrence,
};
use basecamp_sdk::services::schedules::UpdateScheduleEntryRequest;
use basecamp_sdk::types::Date;
use composites_support::{run, run_recording};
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

#[tokio::test]
async fn update_merge_a_summary_only_update_preserves_the_times_description_and_all_day_flag() {
    run(
        FIXTURE,
        "update-merge: a summary-only update preserves the times, description and all-day flag",
        |account| async move {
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
        },
    )
    .await
    .expect("updated");
}

#[tokio::test]
async fn update_addresses_carve_outs_a_caller_set_join_link_and_highlight_reach_the_wire() {
    run(
        FIXTURE,
        "update-addresses-carve-outs: a caller-set join link and highlight reach the wire",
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
async fn update_clears_carve_outs_an_explicitly_empty_join_link_empty_participant_list_and_false_highlight_are_sent()
 {
    run(
        FIXTURE,
        "update-clears-carve-outs: an explicitly empty join link, empty participant list and false highlight are sent",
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
async fn update_refuses_recurring_a_recurring_entry_is_refused_before_any_put() {
    run(
        FIXTURE,
        "update-refuses-recurring: a recurring entry is refused before any PUT",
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
                    entry.summary = "never written".to_string();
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
                    entry.description = String::new();
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn edit_untouched_carve_outs_a_block_that_never_assigns_them_leaves_them_off_the_wire() {
    run(
        FIXTURE,
        "edit-untouched-carve-outs: a block that never assigns them leaves them off the wire",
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
                    entry.summary = "Team Sync".to_string();
                    Ok(())
                })
                .await
        },
    )
    .await
    .expect("edited");
}

#[tokio::test]
async fn edit_touched_carve_outs_assigning_the_value_the_read_already_returned_still_sends_it() {
    run(
        FIXTURE,
        "edit-touched-carve-outs: assigning the value the read already returned still sends it",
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

/// Not a fixture case: the bounds are round-tripped verbatim, so an all-day entry's bare
/// dates survive a summary-only edit unparsed and unrendered.
#[tokio::test]
async fn edit_round_trips_bare_date_bounds_verbatim() {
    let (entry, requests) = run_recording(
        FIXTURE,
        "edit-untouched-carve-outs: a block that never assigns them leaves them off the wire",
        |account| async move {
            account
                .schedules()
                .edit_entry(ENTRY, |entry| {
                    entry.starts_at = FlexibleTime::from("2026-06-01");
                    entry.ends_at = FlexibleTime::from("2026-06-02");
                    entry.all_day = true;
                    entry.summary = "Team Sync".to_string();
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
