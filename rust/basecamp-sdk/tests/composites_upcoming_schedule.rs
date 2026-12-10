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
        .upcoming_merged("2026-06-01", "2026-06-30")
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
        .my_upcoming_schedule_merged("2026-06-01", "2026-06-30")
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
            .upcoming_merged(bad, "2026-06-30")
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{bad:?}");
        let error = reports
            .my_upcoming_schedule_merged(bad, "2026-06-30")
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
            reports.upcoming_merged("2026-06-01", "2026-06-30").await
        } else {
            reports
                .my_upcoming_schedule_merged("2026-06-01", "2026-06-30")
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
        .upcoming_merged("2026-06-01", "2026-06-30")
        .await
        .unwrap();
    scoped
        .reports()
        .my_upcoming_schedule_merged("2026-06-01", "2026-06-30")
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
        .upcoming_merged("2026-06-01", "2026-06-30")
        .await
        .unwrap();
    account
        .reports()
        .my_upcoming_schedule_merged("2026-06-01", "2026-06-30")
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
