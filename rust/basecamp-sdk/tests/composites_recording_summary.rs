//! SPEC §18 / Appendix F: the recording-summary projection, its Campfire discovery, and the
//! mention composites.
//!
//! `conformance/tests/recording_summary.json` is the contract, and the Rust conformance
//! runner executes all of its cases. What is here is what a single-case fixture cannot
//! reach: the discovery index living ACROSS calls, the budget and listing bounds, the
//! difference between "unresolved" and "incomplete", and the hook identities SPEC §18 rule 3
//! requires.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod support;

use std::sync::Arc;

use basecamp_sdk::services::campfire_index::MAX_CAMPFIRE_CANDIDATES;
use basecamp_sdk::services::recordings::{
    RecordingRef, RecordingSummary, RecordingSummaryError, summarizable_event_types,
    summarizable_recording_types,
};
use basecamp_sdk::{AccountClient, Client, Config, Error, ErrorCode};
use serde_json::{Value, json};
use support::HookLog;
use wiremock::matchers::{method, path};
use wiremock::{Mock, MockServer, ResponseTemplate};

const BUCKET: i64 = 2_085_958_499;
const OTHER_BUCKET: i64 = 2_085_958_500;
const LINE: i64 = 1_069_479_350;
const FIRST_CAMPFIRE: i64 = 1_069_479_340;
const SECOND_CAMPFIRE: i64 = 1_069_479_345;
const ANNIE: i64 = 1_049_715_915;
/// Annie's `attachable_sgid`: `{"gid" => "gid://bc3/Person/1049715915?expires_in",
/// "purpose" => "attachable", "expires_at" => nil}`, Marshal 4.8, as BC3 mints it.
const ANNIE_SGID: &str = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL1BlcnNvbi8xMDQ5NzE1OTE1P2V4cGlyZXNfaW4GOwBUSSIMcHVycG9zZQY7AFRJIg9hdHRhY2hhYmxlBjsAVEkiD2V4cGlyZXNfYXQGOwBUMA==--919d2c8b11ff403eefcab9db42dd26846d0c3102";

fn person(id: i64, sgid: Option<&str>) -> Value {
    let mut person = json!({ "id": id, "name": "Victor Cooper" });
    if let Some(sgid) = sgid {
        person["attachable_sgid"] = json!(sgid);
    }
    person
}

fn campfire(id: i64, bucket: i64) -> Value {
    json!({
        "id": id,
        "status": "active",
        "visible_to_clients": false,
        "created_at": "2022-10-28T15:25:00.000Z",
        "updated_at": "2022-10-28T15:25:00.000Z",
        "title": "Campfire",
        "inherits_status": true,
        "type": "Chat::Transcript",
        "url": "https://3.basecampapi.com/999/buckets/x/chats/x.json",
        "app_url": "https://3.basecamp.com/999/buckets/x/chats/x",
        "bucket": { "id": bucket, "name": "A project", "type": "Project" },
        "creator": person(1, None),
    })
}

fn chat_line(bucket: i64, campfire_id: i64, line_type: &str, content: &str) -> Value {
    json!({
        "id": LINE,
        "status": "active",
        "visible_to_clients": false,
        "created_at": "2022-10-28T15:25:00.000Z",
        "updated_at": "2022-10-28T15:25:00.000Z",
        "title": "Hello everyone!",
        "inherits_status": true,
        "type": line_type,
        "url": "https://3.basecampapi.com/999/buckets/x/chats/x/lines/x.json",
        "app_url": "https://3.basecamp.com/999/buckets/x/chats/x",
        "content": content,
        "parent": {
            "id": campfire_id,
            "title": "Campfire",
            "type": "Chat::Transcript",
            "url": "https://3.basecampapi.com/999/buckets/x/chats/x.json",
            "app_url": "https://3.basecamp.com/999/buckets/x/chats/x",
        },
        "bucket": { "id": bucket, "name": "A project", "type": "Project" },
        "creator": person(1, None),
    })
}

fn comment(bucket: i64, content: &str) -> Value {
    json!({
        "id": 1_069_479_361_i64,
        "status": "active",
        "visible_to_clients": false,
        "created_at": "2022-10-30T01:01:58.169Z",
        "updated_at": "2022-10-30T01:01:58.169Z",
        "title": "Re: We won Leto!",
        "inherits_status": true,
        "type": "Comment",
        "url": "https://3.basecampapi.com/999/buckets/x/comments/x.json",
        "app_url": "https://3.basecamp.com/999/buckets/x/comments/x",
        "parent": {
            "id": 1_069_479_351_i64,
            "title": "We won Leto!",
            "type": "Message",
            "url": "https://3.basecampapi.com/999/buckets/x/messages/x.json",
            "app_url": "https://3.basecamp.com/999/buckets/x/messages/x",
        },
        "bucket": { "id": bucket, "name": "A project", "type": "Project" },
        "creator": person(ANNIE, Some(ANNIE_SGID)),
        "content": content,
        "content_attachments": [],
    })
}

fn project_with_chat(campfire_id: i64) -> Value {
    json!({
        "id": BUCKET,
        "status": "active",
        "created_at": "2022-10-28T15:25:00.000Z",
        "updated_at": "2022-10-28T15:25:00.000Z",
        "name": "A project",
        "url": "https://3.basecampapi.com/999/projects/x.json",
        "app_url": "https://3.basecamp.com/999/projects/x", "people": {"team": {"count": 0, "sample": []}},
        "dock": [
            { "id": 1, "title": "To-dos", "name": "todoset", "enabled": true, "url": "u", "app_url": "a" },
            { "id": campfire_id, "title": "Campfire", "name": "chat", "enabled": true, "url": "u", "app_url": "a" },
        ],
    })
}

async fn mount(server: &MockServer, verb: &str, route: &str, status: u16, body: &Value) {
    Mock::given(method(verb))
        .and(path(route))
        .respond_with(ResponseTemplate::new(status).set_body_json(body.clone()))
        .mount(server)
        .await;
}

fn not_found() -> Value {
    json!({ "error": "Record not found" })
}

fn account(server: &MockServer) -> AccountClient {
    support::account(server)
}

async fn paths(server: &MockServer) -> Vec<String> {
    server
        .received_requests()
        .await
        .unwrap_or_default()
        .iter()
        .map(|request| request.url.path().to_string())
        .collect()
}

fn line_path(campfire_id: i64) -> String {
    format!("/999/chats/{campfire_id}/lines/{LINE}.json")
}

/// The dock, the listing and both line reads, as the fixture's discovery case scripts them:
/// the bucket is not a project, and not a Ping either (the unmounted Ping route answers
/// 404), so the listing supplies two candidates and the second answers.
async fn discovery_server(second_line_status: u16) -> MockServer {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        &format!("/999/projects/{BUCKET}.json"),
        404,
        &not_found(),
    )
    .await;
    mount(
        &server,
        "GET",
        "/999/chats.json",
        200,
        &json!([
            campfire(1_069_479_400, OTHER_BUCKET),
            campfire(FIRST_CAMPFIRE, BUCKET),
            campfire(SECOND_CAMPFIRE, BUCKET),
        ]),
    )
    .await;
    mount(
        &server,
        "GET",
        &line_path(FIRST_CAMPFIRE),
        404,
        &not_found(),
    )
    .await;
    mount(
        &server,
        "GET",
        &line_path(SECOND_CAMPFIRE),
        second_line_status,
        &if second_line_status == 200 {
            chat_line(BUCKET, SECOND_CAMPFIRE, "Chat::Lines::Text", "Hello!")
        } else {
            not_found()
        },
    )
    .await;
    server
}

/// A Ping as BC3 answers it, with the Campfire its `room_url` names.
fn ping_with_room(room_url: &str) -> Value {
    let mut ping: Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/pings/get.json")).unwrap();
    ping["id"] = json!(BUCKET);
    ping["room_url"] = json!(room_url);
    ping
}

fn ping_room(campfire_id: i64) -> String {
    format!("https://3.basecampapi.com/999/buckets/{BUCKET}/chats/{campfire_id}.json")
}

fn chat_line_ref() -> RecordingRef {
    RecordingRef::from_event(BUCKET, LINE, "chat.line.created")
}

/// A ping's bucket is a Ping, not a project, and BC3's Campfire listing holds only
/// dock-positioned Campfires, so the Ping read is what names a ping's Campfire.
#[tokio::test]
async fn a_pings_line_is_found_under_its_campfire_and_the_ping_is_cached() {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        &format!("/999/projects/{BUCKET}.json"),
        404,
        &not_found(),
    )
    .await;
    mount(
        &server,
        "GET",
        &format!("/999/circles/{BUCKET}.json"),
        200,
        &ping_with_room(&ping_room(SECOND_CAMPFIRE)),
    )
    .await;
    mount(
        &server,
        "GET",
        &line_path(SECOND_CAMPFIRE),
        200,
        &chat_line(BUCKET, SECOND_CAMPFIRE, "Chat::Lines::Text", "Hello!"),
    )
    .await;
    let account = account(&server);
    let summary = account
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap();
    assert_eq!(summary.campfire_id, Some(SECOND_CAMPFIRE));
    assert_eq!(
        paths(&server).await,
        vec![
            format!("/999/projects/{BUCKET}.json"),
            format!("/999/circles/{BUCKET}.json"),
            line_path(SECOND_CAMPFIRE),
        ],
        "no listing is read for a Ping"
    );

    account
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap();
    assert_eq!(
        &paths(&server).await[3..],
        &[line_path(SECOND_CAMPFIRE)],
        "a second line in the same Ping costs no project or Ping read"
    );
}

#[tokio::test]
async fn a_ping_read_that_fails_is_that_reads_own_error_not_unresolved() {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        &format!("/999/projects/{BUCKET}.json"),
        404,
        &not_found(),
    )
    .await;
    mount(
        &server,
        "GET",
        &format!("/999/circles/{BUCKET}.json"),
        403,
        &json!({ "error": "Pings have been disabled" }),
    )
    .await;
    let error = account(&server)
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Forbidden);
    assert!(RecordingSummaryError::of(&error).is_none());
    assert_eq!(
        paths(&server).await,
        vec![
            format!("/999/projects/{BUCKET}.json"),
            format!("/999/circles/{BUCKET}.json")
        ],
        "no listing, no line reads"
    );
}

#[tokio::test]
async fn a_ping_whose_room_url_names_no_campfire_yields_no_candidates() {
    let server = discovery_server(200).await;
    mount(
        &server,
        "GET",
        &format!("/999/circles/{BUCKET}.json"),
        200,
        &ping_with_room(&format!(
            "https://3.basecampapi.com/999/buckets/{BUCKET}/todos/1.json"
        )),
    )
    .await;
    let summary = account(&server)
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap();
    assert_eq!(summary.campfire_id, Some(SECOND_CAMPFIRE));
    assert_eq!(
        paths(&server).await[..3],
        [
            format!("/999/projects/{BUCKET}.json"),
            format!("/999/circles/{BUCKET}.json"),
            "/999/chats.json".to_string(),
        ]
    );
}

#[tokio::test]
async fn the_discovery_index_is_reused_across_calls_on_one_client() {
    let server = discovery_server(200).await;
    let account = account(&server);
    let first = account.recordings().summarize(&chat_line_ref()).await;
    assert_eq!(first.unwrap().campfire_id, Some(SECOND_CAMPFIRE));
    assert_eq!(paths(&server).await.len(), 5);

    // The dock, the Ping and the listing are all cached now, so the second call pays only
    // for the line reads: nothing re-reads a source inside its TTL.
    let second = account.recordings().summarize(&chat_line_ref()).await;
    assert_eq!(second.unwrap().campfire_id, Some(SECOND_CAMPFIRE));
    let paths = paths(&server).await;
    assert_eq!(paths.len(), 7);
    assert_eq!(
        &paths[5..],
        &[line_path(FIRST_CAMPFIRE), line_path(SECOND_CAMPFIRE)]
    );
}

#[tokio::test]
async fn a_value_configure_or_caller_cache_control_keeps_the_index_to_the_call() {
    let server = discovery_server(200).await;
    let account = account(&server);
    for options in [
        None,
        Some(basecamp_sdk::RequestOptions::new().header("X-Request-Tag", "t")),
        Some(basecamp_sdk::RequestOptions::new().header("cache-control", "no-cache")),
        Some(basecamp_sdk::RequestOptions::new().value("a")),
        Some(basecamp_sdk::RequestOptions::new().configure(|_| {})),
        None,
    ] {
        let account = options.map_or_else(|| account.clone(), |o| account.with_request_options(o));
        account
            .recordings()
            .summarize(&chat_line_ref())
            .await
            .unwrap();
    }
    let project = format!("/999/projects/{BUCKET}.json");
    assert_eq!(
        paths(&server)
            .await
            .iter()
            .filter(|p| **p == project)
            .count(),
        4,
        "the plain calls (a non-cache header included) share one project read; the calls with \
         a value, a configure or their own Cache-Control read their own",
    );
}

#[tokio::test]
async fn the_index_is_shared_by_every_account_client_of_one_client() {
    let server = discovery_server(200).await;
    let client = Client::builder(Config::default().with_base_url(server.uri()))
        .access_token("test-token")
        .build()
        .unwrap();
    client
        .for_account("999")
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap();
    client
        .for_account("999")
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap();
    assert_eq!(
        paths(&server).await.len(),
        7,
        "one project, one Ping and one listing read"
    );
}

#[tokio::test]
async fn a_separate_client_starts_with_an_empty_index() {
    let server = discovery_server(200).await;
    for _ in 0..2 {
        account(&server)
            .recordings()
            .summarize(&chat_line_ref())
            .await
            .unwrap();
    }
    assert_eq!(
        paths(&server).await.len(),
        10,
        "a second client re-reads every source"
    );
}

/// The dock has its say before the listing is fetched, so a listing that is down never
/// stands between a project's line and the one project read that finds it. The listing is
/// mounted as a 503 here rather than left unmounted: an unmounted route proves only that
/// the request was not made, while a failing one proves the call does not depend on it.
#[tokio::test]
async fn the_dock_is_read_first_and_the_listing_only_when_it_misses() {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        &format!("/999/projects/{BUCKET}.json"),
        200,
        &project_with_chat(SECOND_CAMPFIRE),
    )
    .await;
    mount(
        &server,
        "GET",
        "/999/chats.json",
        503,
        &json!({ "error": "the listing is down" }),
    )
    .await;
    mount(
        &server,
        "GET",
        &line_path(SECOND_CAMPFIRE),
        200,
        &chat_line(BUCKET, SECOND_CAMPFIRE, "Chat::Lines::Text", "Hello!"),
    )
    .await;
    let summary = account(&server)
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap();
    assert_eq!(summary.campfire_id, Some(SECOND_CAMPFIRE));
    assert_eq!(
        paths(&server).await,
        vec![
            format!("/999/projects/{BUCKET}.json"),
            line_path(SECOND_CAMPFIRE)
        ],
        "the expensive account-wide listing is never fetched"
    );
}

#[tokio::test]
async fn a_line_under_no_visible_campfire_is_unresolved_not_a_failed_read() {
    let server = discovery_server(404).await;
    let error = account(&server)
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    let Some(RecordingSummaryError::Unresolved(unresolved)) = RecordingSummaryError::of(&error)
    else {
        panic!("expected an unresolved line, got {error}");
    };
    assert_eq!(
        unresolved.campfire_ids,
        vec![FIRST_CAMPFIRE, SECOND_CAMPFIRE]
    );
    assert_eq!(unresolved.bucket_id, BUCKET);
    assert_eq!(unresolved.recording_id, LINE);
    // Both sources were loaded during this call, so there was nothing cached to refresh.
    assert!(!unresolved.refreshed);
    assert!(unresolved.stale_campfire_ids.is_empty());
    assert_eq!(error.code(), ErrorCode::NotFound);
    assert!(
        error
            .to_string()
            .contains("found under no visible campfire")
    );
}

#[tokio::test]
async fn a_second_unresolvable_line_declines_the_refresh_under_the_floor() {
    let server = discovery_server(404).await;
    let account = account(&server);
    account
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    let error = account
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    let Some(RecordingSummaryError::Unresolved(unresolved)) = RecordingSummaryError::of(&error)
    else {
        panic!("expected an unresolved line, got {error}");
    };
    // The floor declined both re-reads, so the conclusion stands on cached data and says so
    // — and a run of unresolvable lines never turns into a listing per line.
    assert!(!unresolved.refreshed);
    assert_eq!(
        paths(&server).await.len(),
        7,
        "only the two line reads were paid for again"
    );
}

#[tokio::test]
async fn a_candidates_non_404_answer_is_returned_as_that_reads_own_error() {
    let server = discovery_server(403).await;
    let error = account(&server)
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Forbidden);
    assert_eq!(error.http_status(), Some(403));
    assert!(
        RecordingSummaryError::of(&error).is_none(),
        "a permission failure is not the composite's own verdict"
    );
    assert_eq!(paths(&server).await.len(), 5);
}

#[tokio::test]
async fn a_dock_read_that_fails_for_any_other_reason_stops_the_search() {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        &format!("/999/projects/{BUCKET}.json"),
        403,
        &json!({ "error": "forbidden" }),
    )
    .await;
    let error = account(&server)
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Forbidden);
    assert_eq!(paths(&server).await.len(), 1, "no listing, no line reads");
}

#[tokio::test]
async fn more_candidates_than_the_budget_is_incomplete_discovery_never_unresolved() {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        &format!("/999/projects/{BUCKET}.json"),
        404,
        &not_found(),
    )
    .await;
    let crowded: Vec<Value> = (0..=MAX_CAMPFIRE_CANDIDATES)
        .map(|index| campfire(9_000_000 + i64::try_from(index).unwrap(), BUCKET))
        .collect();
    mount(&server, "GET", "/999/chats.json", 200, &json!(crowded)).await;
    Mock::given(method("GET"))
        .respond_with(ResponseTemplate::new(404).set_body_json(not_found()))
        .mount(&server)
        .await;
    let error = account(&server)
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    let Some(RecordingSummaryError::CampfireDiscoveryIncomplete { reason, .. }) =
        RecordingSummaryError::of(&error)
    else {
        panic!("expected incomplete discovery, got {error}");
    };
    assert!(reason.contains(&MAX_CAMPFIRE_CANDIDATES.to_string()));
    // Never not_found: nothing left unsearched may be reported absent. `usage`
    // is one of only three coarse codes no HTTP response can produce (with
    // `network` and `ambiguous`), and the one of those three that also describes
    // a call the SDK declined to complete, so this verdict can never be read back
    // as a constituent read's own answer — settled for every port on card 40
    // after this one shipped `api_error` and Kotlin `usage`.
    // Non-retryable is the other half of that decision.
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(!error.is_retryable());
}

/// The boundary the `skipped` flag cannot express: a dock holding EXACTLY the budget, every
/// candidate answering 404. The budget is spent but nothing was ever passed over, so
/// `skipped` is false — and the account listing has not been consulted, so candidates may
/// exist there unsearched. That is `incomplete`, and it must not be a listing fetch: the
/// fetch could admit no candidate, and a failure on it would replace a settled verdict with
/// a transient error the consumer retries forever.
#[tokio::test]
async fn a_budget_spent_before_the_listing_is_incomplete_and_costs_no_listing_fetch() {
    let server = MockServer::start().await;
    let crowded: Vec<Value> = (0..MAX_CAMPFIRE_CANDIDATES)
        .map(|index| {
            json!({
                "id": 9_000_000 + i64::try_from(index).unwrap(),
                "title": "Campfire",
                "name": "chat",
                "enabled": true,
                "url": "u",
                "app_url": "a",
            })
        })
        .collect();
    let mut project = project_with_chat(SECOND_CAMPFIRE);
    project["dock"] = json!(crowded);
    mount(
        &server,
        "GET",
        &format!("/999/projects/{BUCKET}.json"),
        200,
        &project,
    )
    .await;
    // Every line read answers "not here".
    Mock::given(method("GET"))
        .respond_with(ResponseTemplate::new(404).set_body_json(not_found()))
        .mount(&server)
        .await;

    let error = account(&server)
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    let Some(RecordingSummaryError::CampfireDiscoveryIncomplete { reason, .. }) =
        RecordingSummaryError::of(&error)
    else {
        panic!("expected incomplete discovery, got {error}");
    };
    assert!(
        reason.contains("before the account listing was consulted"),
        "the reason names the source that went unsearched: {reason}"
    );
    let paths = paths(&server).await;
    assert_eq!(
        paths.len(),
        1 + MAX_CAMPFIRE_CANDIDATES,
        "one dock read and the whole budget, and nothing else"
    );
    assert!(
        !paths.iter().any(|path| path == "/999/chats.json"),
        "a listing fetch that could admit no candidate was not paid for"
    );
}

/// The other half of the same rule: both sources WERE consulted and the budget ran out, so
/// nothing went unsearched and the answer is the settled `unresolved`, not `incomplete`. The
/// re-reads are skipped — they could hand this call no candidate it may try — and the
/// conclusion says so by reporting `refreshed` false.
///
/// The bucket holds exactly `MAX_CAMPFIRE_CANDIDATES` campfires so the budget is genuinely
/// spent. An earlier version of this test used a two-campfire bucket and finished with 48
/// of the budget left: it passed because of the refresh floor, not because of the rule it
/// claimed to pin, and the named property went untested.
#[tokio::test]
async fn a_budget_spent_after_both_sources_were_consulted_is_unresolved_not_incomplete() {
    let server = MockServer::start().await;
    let ids: Vec<i64> = (0..MAX_CAMPFIRE_CANDIDATES)
        .map(|index| 9_000_000 + i64::try_from(index).unwrap())
        .collect();
    mount(
        &server,
        "GET",
        &format!("/999/projects/{BUCKET}.json"),
        404,
        &not_found(),
    )
    .await;
    mount(
        &server,
        "GET",
        "/999/chats.json",
        200,
        &json!(
            ids.iter()
                .map(|id| campfire(*id, BUCKET))
                .collect::<Vec<_>>()
        ),
    )
    .await;
    Mock::given(method("GET"))
        .respond_with(ResponseTemplate::new(404).set_body_json(not_found()))
        .mount(&server)
        .await;

    let account = account(&server);
    // First call fills both caches and spends the budget on the listing's candidates.
    account
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    let after_first = paths(&server).await.len();

    // Second call: both sources are consulted from cache in pass 1 and the budget is spent
    // there, so pass 2 re-reads neither and the verdict stands on what was seen.
    let error = account
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    let Some(RecordingSummaryError::Unresolved(unresolved)) = RecordingSummaryError::of(&error)
    else {
        panic!("expected unresolved, got {error}");
    };
    assert!(!unresolved.refreshed);
    assert_eq!(unresolved.campfire_ids, ids);
    assert!(
        unresolved.stale_campfire_ids.is_empty(),
        "nothing changed, so nothing is stale"
    );
    assert_eq!(
        paths(&server).await.len() - after_first,
        MAX_CAMPFIRE_CANDIDATES,
        "the budget's worth of line reads; neither source was re-read"
    );
}

/// Only a listing OVER ITS CAP is incomplete discovery. Any other listing failure is that
/// read's own error and passes through: a 403 is not a settled verdict about where the line
/// is, and reporting it as one would tell a consumer to stop looking.
#[tokio::test]
async fn a_listing_failure_that_is_not_an_overflow_passes_through() {
    for (status, code) in [
        (403, ErrorCode::Forbidden),
        (401, ErrorCode::AuthRequired),
        (422, ErrorCode::Validation),
    ] {
        let server = MockServer::start().await;
        mount(
            &server,
            "GET",
            &format!("/999/projects/{BUCKET}.json"),
            404,
            &not_found(),
        )
        .await;
        mount(
            &server,
            "GET",
            "/999/chats.json",
            status,
            &json!({ "error": "nope" }),
        )
        .await;
        let error = account(&server)
            .recordings()
            .summarize(&chat_line_ref())
            .await
            .unwrap_err();
        assert_eq!(error.code(), code, "status {status}");
        assert_eq!(error.http_status(), Some(status));
        assert!(
            RecordingSummaryError::of(&error).is_none(),
            "a failed listing read is not the composite's own verdict (status {status})"
        );
    }
}

#[tokio::test]
async fn a_listing_that_overflows_its_cap_is_incomplete_discovery_too() {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        &format!("/999/projects/{BUCKET}.json"),
        404,
        &not_found(),
    )
    .await;
    Mock::given(method("GET"))
        .and(path("/999/chats.json"))
        .respond_with(
            ResponseTemplate::new(200)
                .set_body_json(json!([campfire(FIRST_CAMPFIRE, BUCKET)]))
                .insert_header("Link", r#"<https://x/999/chats.json?page=2>; rel="next""#),
        )
        .mount(&server)
        .await;
    // One page allowed, a second named: the walk stops short and reports it, which is what
    // the listing cap looks like from `collect_all`.
    let mut config = Config::default().with_base_url(server.uri());
    config.max_pages = 1;
    let account = Client::builder(config)
        .access_token("test-token")
        .build()
        .unwrap()
        .for_account("999");
    let error = account
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap_err();
    assert!(
        matches!(
            RecordingSummaryError::of(&error),
            Some(RecordingSummaryError::CampfireDiscoveryIncomplete { .. })
        ),
        "got {error}"
    );
}

#[tokio::test]
async fn a_read_from_another_bucket_is_refused() {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        "/999/comments/1069479361.json",
        200,
        &comment(OTHER_BUCKET, "<div>hi</div>"),
    )
    .await;
    let error = account(&server)
        .recordings()
        .summarize(&RecordingRef::from_event(
            BUCKET,
            1_069_479_361,
            "comment.created",
        ))
        .await
        .unwrap_err();
    assert!(matches!(
        RecordingSummaryError::of(&error),
        Some(RecordingSummaryError::BucketMismatch {
            found_in: OTHER_BUCKET,
            ..
        })
    ));
    // `usage`, settled on card 41 after this port shipped `not_found` where the
    // other four shipped `usage`: the read FOUND the recording, in another
    // bucket, and returned it, so nothing is absent. What failed is the
    // caller's pointer.
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(!error.is_retryable());
}

#[tokio::test]
async fn a_pointer_without_ids_is_refused_before_any_request() {
    let server = MockServer::start().await;
    for reference in [
        RecordingRef::from_event(0, LINE, "comment.created"),
        RecordingRef::from_event(BUCKET, 0, "comment.created"),
        RecordingRef::from_event(-1, LINE, "comment.created"),
    ] {
        let error = account(&server)
            .recordings()
            .summarize(&reference)
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
    }
    assert!(paths(&server).await.is_empty());
}

#[tokio::test]
async fn only_a_rich_text_line_reports_the_mentions_its_content_spells() {
    let markup = format!(r#"<div><bc-attachment sgid="{ANNIE_SGID}"></bc-attachment></div>"#);
    for (line_type, expected) in [
        ("Chat::Lines::RichText", vec![ANNIE]),
        ("Chat::Lines::Integration", vec![ANNIE]),
        // A plain-text or code line's content is text BC3 never read as markup, so a
        // literal bc-attachment in it mentions nobody.
        ("Chat::Lines::Text", vec![]),
        ("Chat::Lines::Code", vec![]),
    ] {
        let server = MockServer::start().await;
        mount(
            &server,
            "GET",
            &format!("/999/projects/{BUCKET}.json"),
            200,
            &project_with_chat(SECOND_CAMPFIRE),
        )
        .await;
        mount(
            &server,
            "GET",
            &line_path(SECOND_CAMPFIRE),
            200,
            &chat_line(BUCKET, SECOND_CAMPFIRE, line_type, &markup),
        )
        .await;
        let summary: RecordingSummary = account(&server)
            .recordings()
            .summarize(&RecordingRef::from_recording_type(BUCKET, LINE, line_type))
            .await
            .unwrap();
        assert_eq!(summary.mentioned_person_ids, expected, "{line_type}");
    }
}

#[tokio::test]
async fn hooks_see_the_constituent_reads_under_their_own_names() {
    let server = discovery_server(200).await;
    let log = Arc::new(HookLog::default());
    let account = Client::builder(Config::default().with_base_url(server.uri()))
        .access_token("test-token")
        .hooks(log.clone())
        .build()
        .unwrap()
        .for_account("999");
    account
        .recordings()
        .summarize(&chat_line_ref())
        .await
        .unwrap();
    let operations: Vec<String> = log
        .lines()
        .iter()
        .filter_map(|line| line.strip_prefix("op start ").map(str::to_string))
        .map(|line| line.split(' ').next().unwrap_or_default().to_string())
        .collect();
    assert_eq!(
        operations,
        vec![
            "GetProject",
            "GetPing",
            "ListCampfires",
            "GetCampfireLine",
            "GetCampfireLine"
        ],
        "SPEC section 18 rule 3: no synthetic composite operation name"
    );
}

#[tokio::test]
async fn create_with_mentions_reads_every_person_before_it_posts() {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        &format!("/999/people/{ANNIE}.json"),
        200,
        &person(ANNIE, Some(ANNIE_SGID)),
    )
    .await;
    mount(
        &server,
        "POST",
        "/999/recordings/1069479351/comments.json",
        201,
        &comment(BUCKET, "posted"),
    )
    .await;
    let account = account(&server);
    account
        .comments()
        .create_with_mentions(1_069_479_351, "<div>On it.</div>", &[ANNIE, ANNIE])
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap_or_default();
    assert_eq!(requests.len(), 2, "the repeated id is read once");
    let body: Value = serde_json::from_slice(&requests[1].body).unwrap();
    assert_eq!(
        body["content"],
        json!(format!(
            r#"<div><bc-attachment sgid="{ANNIE_SGID}"></bc-attachment> On it.</div>"#
        ))
    );
}

#[tokio::test]
async fn a_failed_person_read_posts_nothing() {
    let server = MockServer::start().await;
    mount(
        &server,
        "GET",
        &format!("/999/people/{ANNIE}.json"),
        403,
        &json!({ "error": "forbidden" }),
    )
    .await;
    let error = account(&server)
        .comments()
        .create_with_mentions(1_069_479_351, "<div>On it.</div>", &[ANNIE])
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Forbidden);
    assert!(error.to_string().contains("resolving mention for person"));
    // Context is added to the message and nothing else: the read's own error travels
    // whole, so a caller still classifies it through the ordinary accessors.
    assert_eq!(error.http_status(), Some(403));
    assert_eq!(paths(&server).await.len(), 1, "nothing was posted");
}

#[tokio::test]
async fn an_empty_mention_list_posts_the_content_untouched_with_no_people_read() {
    let server = MockServer::start().await;
    mount(
        &server,
        "POST",
        "/999/recordings/1069479351/comments.json",
        201,
        &comment(BUCKET, "posted"),
    )
    .await;
    account(&server)
        .comments()
        .create_with_mentions(1_069_479_351, "<div>On it.</div>", &[])
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap_or_default();
    assert_eq!(requests.len(), 1);
    let body: Value = serde_json::from_slice(&requests[0].body).unwrap();
    assert_eq!(body["content"], json!("<div>On it.</div>"));
}

#[tokio::test]
async fn an_unusable_pointer_or_mention_id_is_refused_before_any_request() {
    let server = MockServer::start().await;
    let account = account(&server);
    assert_eq!(
        account
            .comments()
            .create_with_mentions(1, "", &[ANNIE])
            .await
            .unwrap_err()
            .code(),
        ErrorCode::Usage
    );
    let bad_id: Error = account
        .comments()
        .expand_mentions("hi", &[0])
        .await
        .unwrap_err();
    assert_eq!(bad_id.code(), ErrorCode::Usage);
    assert!(paths(&server).await.is_empty());
}

#[test]
fn the_documented_routing_sets_are_published() {
    let types = summarizable_recording_types();
    assert!(types.contains(&"Chat::Lines::*".to_string()));
    assert!(types.contains(&"Kanban::Card".to_string()));
    assert_eq!(
        summarizable_event_types(),
        vec![
            "card.*".to_string(),
            "chat.line.*".to_string(),
            "comment.*".to_string(),
            "message.*".to_string(),
            "todo.*".to_string(),
        ]
    );
}

/// The app's identity, carried as a request-option value its executor routes on.
#[derive(Clone)]
struct Identity(&'static str);

/// One client serving identities an app executor routes on a per-call [`Identity`] or,
/// with none, on its own `current`: state the SDK never sees, as an app's "current
/// account" would be. Each identity's project dock lists only its own Campfire, and only
/// that Campfire holds the line for it.
struct IdentityExecutor {
    seen: std::sync::Mutex<Vec<(&'static str, String)>>,
    current: std::sync::Mutex<&'static str>,
}

impl Default for IdentityExecutor {
    fn default() -> IdentityExecutor {
        IdentityExecutor {
            seen: std::sync::Mutex::default(),
            current: std::sync::Mutex::new("default"),
        }
    }
}

impl IdentityExecutor {
    fn dock(who: &str) -> i64 {
        match who {
            "a" => FIRST_CAMPFIRE,
            "b" => SECOND_CAMPFIRE,
            _ => 1_069_479_399,
        }
    }

    fn paths(&self, who: &str) -> Vec<String> {
        let seen = self.seen.lock().unwrap();
        seen.iter()
            .filter(|(w, _)| *w == who)
            .map(|(_, p)| p.clone())
            .collect()
    }
}

#[async_trait::async_trait]
impl basecamp_sdk::RequestExecutor for IdentityExecutor {
    async fn execute(
        &self,
        request: basecamp_sdk::ExecutorRequest,
    ) -> Result<basecamp_sdk::ExecutorResponse, basecamp_sdk::ExecutorError> {
        let who = request
            .request_options
            .get::<Identity>()
            .map_or_else(|| *self.current.lock().unwrap(), |i| i.0);
        let path = request.url.path().to_string();
        self.seen.lock().unwrap().push((who, path.clone()));
        let dock = IdentityExecutor::dock(who);
        let (status, body) = if path == format!("/999/projects/{BUCKET}.json") {
            (200, project_with_chat(dock))
        } else if path == line_path(dock) {
            (200, chat_line(BUCKET, dock, "Chat::Lines::Text", "hi"))
        } else {
            (404, not_found())
        };
        let mut headers = basecamp_sdk::http::HeaderMap::new();
        headers.insert(
            "content-type",
            basecamp_sdk::http::HeaderValue::from_static("application/json"),
        );
        Ok(basecamp_sdk::ExecutorResponse::new(
            basecamp_sdk::http::StatusCode::from_u16(status).unwrap(),
            headers,
            body.to_string(),
        ))
    }
}

#[tokio::test]
async fn two_identities_through_one_client_never_share_the_campfire_index() {
    let executor = Arc::new(IdentityExecutor::default());
    let account = Client::builder(Config::default().with_base_url("https://3.basecampapi.com"))
        .executor(executor.clone())
        .build()
        .unwrap()
        .for_account("999");
    let as_identity = |who| {
        account.with_request_options(basecamp_sdk::RequestOptions::new().value(Identity(who)))
    };
    let reference = chat_line_ref();

    let a = as_identity("a")
        .recordings()
        .summarize(&reference)
        .await
        .unwrap();
    assert_eq!(a.campfire_id, Some(FIRST_CAMPFIRE));
    let b = as_identity("b")
        .recordings()
        .summarize(&reference)
        .await
        .unwrap();
    assert_eq!(b.campfire_id, Some(SECOND_CAMPFIRE));
    assert_eq!(
        executor.paths("b"),
        vec![
            format!("/999/projects/{BUCKET}.json"),
            line_path(SECOND_CAMPFIRE)
        ],
        "B reads its own dock and never tries a Campfire A's dock listed",
    );

    // A plain call sees nothing either identity loaded, and under an app executor even plain
    // calls (a non-cache header included) read their own dock.
    let plain = account.recordings().summarize(&reference).await.unwrap();
    assert_eq!(plain.campfire_id, Some(1_069_479_399));
    let tagged = account
        .with_request_options(basecamp_sdk::RequestOptions::new().header("X-Request-Tag", "t"));
    tagged.recordings().summarize(&reference).await.unwrap();
    let dock = format!("/999/projects/{BUCKET}.json");
    let line = line_path(1_069_479_399);
    assert_eq!(
        executor.paths("default"),
        vec![dock.clone(), line.clone(), dock, line],
        "each plain call reads its own dock",
    );
}

#[tokio::test]
async fn an_executor_choosing_the_identity_from_its_own_state_never_shares_the_campfire_index() {
    let executor = Arc::new(IdentityExecutor::default());
    let account = Client::builder(Config::default().with_base_url("https://3.basecampapi.com"))
        .executor(executor.clone())
        .build()
        .unwrap()
        .for_account("999");
    let reference = chat_line_ref();

    // No request options at all: the executor alone knows who is calling.
    *executor.current.lock().unwrap() = "a";
    let a = account.recordings().summarize(&reference).await.unwrap();
    assert_eq!(a.campfire_id, Some(FIRST_CAMPFIRE));
    *executor.current.lock().unwrap() = "b";
    let b = account.recordings().summarize(&reference).await.unwrap();
    assert_eq!(b.campfire_id, Some(SECOND_CAMPFIRE));
    assert_eq!(
        executor.paths("b"),
        vec![
            format!("/999/projects/{BUCKET}.json"),
            line_path(SECOND_CAMPFIRE)
        ],
        "B reads its own dock and never tries a Campfire A's dock listed",
    );
}
