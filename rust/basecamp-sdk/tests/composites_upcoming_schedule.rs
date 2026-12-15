//! SPEC §18 "Merged Upcoming Schedule": `upcoming_merged` and
//! `my_upcoming_schedule_merged` over the generated upcoming-schedule reads.
//!
//! `conformance/tests/upcoming_schedule_merged.json` is the contract, and the Rust
//! conformance runner executes all of its cases. These tests serve the same bodies and
//! add what a fixture cannot state: the query each read sends, the request options and
//! cache policy reaching it unchanged, and the operation identity hooks see.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod support;

use std::path::Path;
use std::sync::Arc;

use basecamp_sdk::services::reports::MergedUpcomingSchedule;
use basecamp_sdk::{Client, Config, ErrorCode, RequestOptions};
use serde_json::Value;
use support::{HookLog, account};
use wiremock::matchers::{method, path, query_param};
use wiremock::{Mock, MockServer, ResponseTemplate};

const UPCOMING: &str = "/999/reports/schedules/upcoming.json";
const MY_UPCOMING: &str = "/999/my/schedules/upcoming.json";

/// The first mock body of the named case in the shared fixture.
fn fixture_body(name_prefix: &str) -> Value {
    let path = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../conformance/tests/upcoming_schedule_merged.json");
    let cases: Vec<Value> = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    cases
        .into_iter()
        .find(|case| case["name"].as_str().unwrap().starts_with(name_prefix))
        .unwrap_or_else(|| panic!("no case {name_prefix:?}"))["mockResponses"][0]["body"]
        .clone()
}

async fn serve(server: &MockServer, at: &str, body: Value) {
    Mock::given(method("GET"))
        .and(path(at))
        .and(query_param("window_starts_on", "2026-06-01"))
        .and(query_param("window_ends_on", "2026-06-30"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(server)
        .await;
}

fn order(merged: &MergedUpcomingSchedule) -> String {
    merged
        .schedule_entries
        .iter()
        .map(|entry| format!("{}/{}", entry.id, entry.comments_count))
        .collect::<Vec<_>>()
        .join(",")
}

#[tokio::test]
async fn upcoming_merged_orders_entries_and_occurrences_upcoming_first() {
    let server = MockServer::start().await;
    serve(&server, UPCOMING, fixture_body("upcoming-merged:")).await;
    let merged = account(&server)
        .reports()
        .upcoming_merged("2026-06-01", "2026-06-30", None)
        .await
        .unwrap();
    assert_eq!(
        order(&merged),
        "60/3,700/10,500/6,250/7,300/4,500/8,150/9,200/5,100/1,50/2"
    );
    // Each element exactly as decoded: the second occurrence of 500 keeps its own start.
    assert_eq!(
        merged.schedule_entries[5].starts_at.as_str(),
        "2026-06-09T15:00:00.000Z"
    );
    let ids: Vec<i64> = merged.assignables.iter().map(|a| a.id).collect();
    assert_eq!(ids, vec![9002, 9001]);
    assert_eq!(server.received_requests().await.unwrap().len(), 1);
}

#[tokio::test]
async fn my_upcoming_schedule_merged_keeps_both_occurrences_of_one_entry() {
    let server = MockServer::start().await;
    serve(&server, MY_UPCOMING, fixture_body("my-upcoming-merged:")).await;
    let merged = account(&server)
        .reports()
        .my_upcoming_schedule_merged("2026-06-01", "2026-06-30", None)
        .await
        .unwrap();
    assert_eq!(order(&merged), "800/1,800/2");
    assert!(merged.assignables.is_empty());
    assert_eq!(server.received_requests().await.unwrap().len(), 1);
}

#[tokio::test]
async fn a_window_start_that_is_not_a_date_is_refused_before_any_request() {
    let server = MockServer::start().await;
    let reports_account = account(&server);
    let reports = reports_account.reports();
    for bad in ["June 1, 2026", "2026-6-1", "2026-02-30", ""] {
        let error = reports
            .upcoming_merged(bad, "2026-06-30", None)
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{bad:?}");
        let error = reports
            .my_upcoming_schedule_merged(bad, "2026-06-30", None)
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{bad:?}");
    }
    assert!(server.received_requests().await.unwrap().is_empty());
}

#[tokio::test]
async fn the_reads_error_is_the_composites_error() {
    for at in [UPCOMING, MY_UPCOMING] {
        let server = MockServer::start().await;
        Mock::given(method("GET"))
            .and(path(at))
            .respond_with(ResponseTemplate::new(404).set_body_json(serde_json::json!({
                "error": "Not found"
            })))
            .mount(&server)
            .await;
        let reports_account = account(&server);
        let reports = reports_account.reports();
        let error = if at == UPCOMING {
            reports
                .upcoming_merged("2026-06-01", "2026-06-30", None)
                .await
        } else {
            reports
                .my_upcoming_schedule_merged("2026-06-01", "2026-06-30", None)
                .await
        }
        .unwrap_err();
        assert_eq!(error.code(), ErrorCode::NotFound, "{at}");
        assert_eq!(server.received_requests().await.unwrap().len(), 1, "{at}");
    }
}

#[tokio::test]
async fn request_options_and_cache_policy_reach_the_read_unchanged() {
    let server = MockServer::start().await;
    serve(&server, UPCOMING, fixture_body("upcoming-merged:")).await;
    serve(&server, MY_UPCOMING, fixture_body("my-upcoming-merged:")).await;
    let scoped = account(&server).with_request_options(
        RequestOptions::new()
            .header("X-Trace", "abc")
            .header("Cache-Control", "max-age=60"),
    );
    scoped
        .reports()
        .upcoming_merged("2026-06-01", "2026-06-30", None)
        .await
        .unwrap();
    scoped
        .reports()
        .my_upcoming_schedule_merged("2026-06-01", "2026-06-30", None)
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap();
    assert_eq!(requests.len(), 2);
    for request in &requests {
        assert_eq!(request.headers.get("x-trace").unwrap(), "abc");
        let cache: Vec<_> = request.headers.get_all("cache-control").iter().collect();
        assert_eq!(
            cache,
            vec!["max-age=60"],
            "the caller's cache policy, not no-cache"
        );
    }
}

#[tokio::test]
async fn hooks_see_the_generated_read_under_its_own_identity() {
    let server = MockServer::start().await;
    serve(&server, UPCOMING, fixture_body("upcoming-merged:")).await;
    serve(&server, MY_UPCOMING, fixture_body("my-upcoming-merged:")).await;
    let log = Arc::new(HookLog::default());
    let account = Client::builder(Config::default().with_base_url(server.uri()))
        .access_token("test-token")
        .hooks(log.clone())
        .build()
        .unwrap()
        .for_account("999");
    account
        .reports()
        .upcoming_merged("2026-06-01", "2026-06-30", None)
        .await
        .unwrap();
    account
        .reports()
        .my_upcoming_schedule_merged("2026-06-01", "2026-06-30", None)
        .await
        .unwrap();
    let operations: Vec<String> = log
        .lines()
        .into_iter()
        .filter(|line| line.starts_with("op start"))
        .map(|line| line.split_whitespace().nth(2).unwrap().to_string())
        .collect();
    assert_eq!(
        operations,
        vec!["GetUpcomingSchedule", "GetMyUpcomingSchedule"]
    );
}

/// The first case's body with its `schedule_entries` and occurrences replaced.
fn body_with(entries: Vec<Value>, occurrences: Vec<Value>) -> Value {
    let mut body = fixture_body("upcoming-merged:");
    body["schedule_entries"] = Value::Array(entries);
    body["recurring_schedule_entry_occurrences"] = Value::Array(occurrences);
    body["assignables"] = Value::Array(vec![]);
    body
}

/// The fixture's first entry with a new id, start and comments count.
fn entry_at(id: i64, starts_at: &str, comments_count: i64) -> Value {
    let mut entry = fixture_body("upcoming-merged:")["schedule_entries"][0].clone();
    entry["id"] = id.into();
    entry["starts_at"] = starts_at.into();
    entry["ends_at"] = starts_at.into();
    entry["all_day"] = (starts_at.len() == 10).into();
    entry["comments_count"] = comments_count.into();
    entry
}

#[tokio::test]
async fn a_zone_keys_started_before_and_all_day_starts_in_that_zone() {
    let server = MockServer::start().await;
    let body = fixture_body("upcoming-merged-time-zone:");
    Mock::given(method("GET"))
        .and(path(UPCOMING))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(2)
        .mount(&server)
        .await;
    let reports_account = account(&server);
    let reports = reports_account.reports();
    let zoned = reports
        .upcoming_merged("2026-06-01", "2026-06-30", Some("America/Los_Angeles"))
        .await
        .unwrap();
    assert_eq!(order(&zoned), "10/1,11/2,4/4,5/5,12/3,13/6");
    // The same body without a zone keys in UTC, where nothing started before the window.
    let utc = reports
        .upcoming_merged("2026-06-01", "2026-06-30", None)
        .await
        .unwrap();
    assert_eq!(order(&utc), "10/1,12/3,13/6,11/2,5/5,4/4");
    // The zone goes on the read as time_zone, so bc3 bounds the window at its
    // midnights; with none the query is the window alone.
    let queries: Vec<Vec<(String, String)>> = server
        .received_requests()
        .await
        .unwrap()
        .iter()
        .map(|request| {
            let mut query: Vec<(String, String)> = request
                .url
                .query_pairs()
                .map(|(key, value)| (key.into_owned(), value.into_owned()))
                .collect();
            query.sort();
            query
        })
        .collect();
    let pair = |key: &str, value: &str| (key.to_string(), value.to_string());
    assert_eq!(
        queries,
        vec![
            vec![
                pair("time_zone", "America/Los_Angeles"),
                pair("window_ends_on", "2026-06-30"),
                pair("window_starts_on", "2026-06-01"),
            ],
            vec![
                pair("window_ends_on", "2026-06-30"),
                pair("window_starts_on", "2026-06-01"),
            ],
        ]
    );
}

#[tokio::test]
async fn my_upcoming_schedule_merged_sends_the_zone() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path(MY_UPCOMING))
        .and(wiremock::matchers::query_param(
            "time_zone",
            "America/Los_Angeles",
        ))
        .respond_with(
            ResponseTemplate::new(200).set_body_json(fixture_body("upcoming-merged-time-zone:")),
        )
        .expect(1)
        .mount(&server)
        .await;
    let reports_account = account(&server);
    let zoned = reports_account
        .reports()
        .my_upcoming_schedule_merged("2026-06-01", "2026-06-30", Some("America/Los_Angeles"))
        .await
        .unwrap();
    assert_eq!(order(&zoned), "10/1,11/2,4/4,5/5,12/3,13/6");
}

#[tokio::test]
async fn an_unknown_zone_is_refused_before_any_request() {
    let server = MockServer::start().await;
    let reports_account = account(&server);
    let reports = reports_account.reports();
    for bad in ["Mars/Olympus_Mons", ""] {
        let error = reports
            .upcoming_merged("2026-06-01", "2026-06-30", Some(bad))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{bad:?}");
        let error = reports
            .my_upcoming_schedule_merged("2026-06-01", "2026-06-30", Some(bad))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{bad:?}");
    }
    assert!(server.received_requests().await.unwrap().is_empty());
}

#[tokio::test]
async fn an_explicit_utc_zone_orders_as_no_zone() {
    let server = MockServer::start().await;
    serve(
        &server,
        MY_UPCOMING,
        fixture_body("upcoming-merged-time-zone:"),
    )
    .await;
    let merged = account(&server)
        .reports()
        .my_upcoming_schedule_merged("2026-06-01", "2026-06-30", Some("UTC"))
        .await
        .unwrap();
    assert_eq!(order(&merged), "10/1,12/3,13/6,11/2,5/5,4/4");
}

#[tokio::test]
async fn an_all_day_start_in_a_zone_that_skips_midnight_is_the_first_instant_of_its_day() {
    // America/Santiago skips 2026-09-06 00:00 local: at 04:00Z its clocks go from
    // Sep 5 24:00 (UTC-4) to Sep 6 01:00 (UTC-3). The all-day entry starts at 04:00Z,
    // after 03:30Z (still Sep 5 23:30 there, so inside a window opening Sep 5) and
    // before 04:30Z.
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path(MY_UPCOMING))
        .and(query_param("window_starts_on", "2026-09-05"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body_with(
            vec![
                entry_at(3, "2026-09-06T04:30:00Z", 3),
                entry_at(2, "2026-09-06", 2),
            ],
            vec![entry_at(1, "2026-09-06T03:30:00Z", 1)],
        )))
        .expect(1)
        .mount(&server)
        .await;
    let merged = account(&server)
        .reports()
        .my_upcoming_schedule_merged("2026-09-05", "2026-09-30", Some("America/Santiago"))
        .await
        .unwrap();
    assert_eq!(order(&merged), "1/1,2/2,3/3");
}
