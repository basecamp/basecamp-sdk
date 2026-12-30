//! One generated call per service: the accessor, the method, the path, the account prefix and
//! the SPEC §13 headers reach the wire. One representative operation per service, chosen as the
//! simplest read the service offers.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod support;

use basecamp_sdk::models::{
    CopyRecordingRequestContent, CreateCommentRequestContent, CreateDoorPayload,
    CreateDoorRequestContent, CreateHillChartVersionRequestContent, HillChartDotPosition,
    MoveRecordingRequestContent, RecordingType, ReplaceScheduleEntryOccurrenceRequestContent,
    SetClientVisibilityRequestContent, UpdateCardRequestContent, UpdateCardStepRequestContent,
    UpdateCommentRequestContent, UpdateDoorRequestContent, UpdateMessageRequestContent,
    UpdateSubtaskRequestContent,
};
use basecamp_sdk::services::subscriptions::GetSubscriptionParams;
use basecamp_sdk::services::todolists::GetTodolistOrGroupParams;
use basecamp_sdk::{Date, DateChange, IdChange};
use support::account;
use wiremock::matchers::{body_json, header, method, path};
use wiremock::{Mock, MockServer, ResponseTemplate};

#[tokio::test]
async fn account_account_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/account.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"created_at": "2025-01-01T00:00:00Z", "id": 1, "name": "x", "updated_at": "2025-01-01T00:00:00Z"})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).account().account().await.unwrap();
}

#[tokio::test]
async fn attachments_create_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/attachments.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(201).set_body_json(serde_json::json!({})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .attachments()
        .create(
            "q",
            "application/octet-stream",
            bytes::Bytes::from_static(b"x"),
        )
        .await
        .unwrap();
}

#[tokio::test]
async fn lineup_list_lineup_markers_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/lineup/markers.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .lineup()
        .list_lineup_markers()
        .await
        .unwrap();
}

#[tokio::test]
async fn bookmarks_list_my_bookmarks_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/bookmarks.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .bookmarks()
        .list_my_bookmarks(&Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn event_feed_create_stream_ticket_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/events/stream_ticket.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({
            "ticket": "fixture-ticket-not-a-credential",
            "expires_in": 120,
            "url": "wss://cable.example.invalid/999?ticket=fixture-ticket-not-a-credential"
        })))
        .expect(1)
        .mount(&server)
        .await;
    let ticket = account(&server)
        .event_feed()
        .create_stream_ticket()
        .await
        .unwrap();
    assert_eq!(ticket.expires_in, 120);
    assert_eq!(ticket.ticket.expose(), "fixture-ticket-not-a-credential");
}

#[tokio::test]
async fn event_feed_poll_events_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/events.json"))
        .and(wiremock::matchers::query_param("since", "0"))
        .and(wiremock::matchers::query_param(
            "types",
            "message.created,boost.created",
        ))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({
            "events": [{
                "id": 1_071_915_468,
                "kind": "message_created",
                "action": "created",
                "created_at": "2026-07-14T06:10:00.159Z",
                "event_type": "message.created",
                "bucket_id": 2_085_958_499,
                "creator_id": 1_049_715_945,
                "performed_by_id": null,
                "recording_id": 1_069_479_766
            }],
            "position": "posAAA"
        })))
        .expect(1)
        .mount(&server)
        .await;
    let params = basecamp_sdk::services::event_feed::PollEventsParams {
        since: Some("0".to_string()),
        types: Some("message.created,boost.created".to_string()),
        ..Default::default()
    };
    let page = account(&server)
        .event_feed()
        .poll_events(&params)
        .await
        .unwrap();
    assert_eq!(page.position, "posAAA");
    assert!(page.next.is_none());
    assert_eq!(page.events.len(), 1);
    assert_eq!(page.events[0].performed_by_id, None);
    assert!(page.events[0].details.is_none());
}

#[tokio::test]
async fn boosts_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/boosts/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(
            ResponseTemplate::new(200)
                .set_body_json(serde_json::json!({"created_at": "2025-01-01T00:00:00Z", "id": 1})),
        )
        .expect(1)
        .mount(&server)
        .await;
    account(&server).boosts().get(100).await.unwrap();
}

#[tokio::test]
async fn bubble_ups_delete_bubble_up_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/recordings/100/bubble_up.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .bubble_ups()
        .delete_bubble_up(100)
        .await
        .unwrap();
}

#[tokio::test]
async fn bubble_ups_get_bubble_up_reads_the_status() {
    let server = MockServer::start().await;
    let unscheduled: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/bubble_ups/get.json")).unwrap();
    let scheduled: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/bubble_ups/get-scheduled.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/recordings/100/bubble_up.json"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(200).set_body_json(unscheduled))
        .expect(1)
        .mount(&server)
        .await;
    Mock::given(method("GET"))
        .and(path("/999/recordings/101/bubble_up.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(scheduled))
        .expect(1)
        .mount(&server)
        .await;

    let status = account(&server)
        .bubble_ups()
        .get_bubble_up(100)
        .await
        .unwrap();
    assert!(!status.bubbled);
    assert_eq!(status.bubble_up_at, None);

    let status = account(&server)
        .bubble_ups()
        .get_bubble_up(101)
        .await
        .unwrap();
    assert!(!status.bubbled);
    assert_eq!(
        status.bubble_up_at,
        Some(
            "2026-12-16T08:00:00Z"
                .parse::<basecamp_sdk::DateTime>()
                .unwrap()
        )
    );
}

#[tokio::test]
async fn bubble_ups_get_bubble_up_not_found() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/recordings/999/bubble_up.json"))
        .respond_with(ResponseTemplate::new(404))
        .mount(&server)
        .await;
    let error = account(&server)
        .bubble_ups()
        .get_bubble_up(999)
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::NotFound);
}

#[tokio::test]
async fn calendars_get_calendar_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/calendars/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "color": "x", "created_at": "2025-01-01T00:00:00Z", "id": 1, "name": "x", "schedule_url": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x"})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .calendars()
        .get_calendar(100)
        .await
        .unwrap();
}

#[tokio::test]
async fn calendars_get_calendar_reads_a_calendar_with_no_color() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/calendars/100.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "color": null, "created_at": "2025-01-01T00:00:00Z", "id": 1, "name": "x", "schedule_url": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x"})))
        .expect(1)
        .mount(&server)
        .await;
    let calendar = account(&server)
        .calendars()
        .get_calendar(100)
        .await
        .unwrap();
    assert_eq!(calendar.color, None);
}

#[tokio::test]
async fn campfires_list_chatbots_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/buckets/100/chats/101/integrations.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .campfires()
        .list_chatbots(100, 101)
        .await
        .unwrap();
}

#[tokio::test]
async fn card_columns_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/card_tables/columns/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).card_columns().get(100).await.unwrap();
}

#[tokio::test]
async fn card_steps_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/card_tables/steps/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).card_steps().get(100).await.unwrap();
}

#[tokio::test]
async fn card_tables_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/card_tables/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).card_tables().get(100).await.unwrap();
}

#[tokio::test]
async fn cards_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/card_tables/cards/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "description_attachments": [], "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).cards().get(100).await.unwrap();
}

#[tokio::test]
async fn cards_assign_sends_the_assignee_and_returns_the_card() {
    let server = MockServer::start().await;
    let card: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/cards/get.json")).unwrap();
    Mock::given(method("POST"))
        .and(path("/999/card_tables/cards/42/assignments.json"))
        .and(body_json(serde_json::json!({"assignee_id": "me"})))
        .respond_with(ResponseTemplate::new(200).set_body_json(card))
        .expect(1)
        .mount(&server)
        .await;
    let request = basecamp_sdk::models::AssignCardRequestContent::new("me");
    let card = account(&server).cards().assign(42, &request).await.unwrap();
    assert_eq!(card.id, 1_069_479_350);
}

#[tokio::test]
async fn cards_assign_someone_who_cannot_join_is_not_found() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/card_tables/cards/42/assignments.json"))
        .respond_with(ResponseTemplate::new(404))
        .mount(&server)
        .await;
    let request = basecamp_sdk::models::AssignCardRequestContent::new("7");
    let error = account(&server)
        .cards()
        .assign(42, &request)
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::NotFound);
}

#[tokio::test]
async fn my_notification_settings_read_and_update() {
    let server = MockServer::start().await;
    let on: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/my_notifications/settings.json"
    ))
    .unwrap();
    let snoozed: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/my_notifications/settings_snoozed.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/my/notifications.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(on))
        .expect(1)
        .mount(&server)
        .await;
    Mock::given(method("PUT"))
        .and(path("/999/my/notifications.json"))
        .and(body_json(serde_json::json!({"sort_pings_first": false})))
        .respond_with(ResponseTemplate::new(200).set_body_json(snoozed))
        .expect(1)
        .mount(&server)
        .await;
    let account = account(&server);

    let settings = account
        .my_notifications()
        .my_notification_settings()
        .await
        .unwrap();
    assert_eq!(settings.state.as_str(), "on");
    assert!(settings.sort_pings_first && !settings.hide_badge_counts);
    assert!(settings.refresh_in.is_none() && settings.refresh_at.is_none());

    let request = basecamp_sdk::models::UpdateMyNotificationSettingsRequestContent::new(false);
    let settings = account
        .my_notifications()
        .update_my_notification_settings(&request)
        .await
        .unwrap();
    assert_eq!(settings.state.as_str(), "snoozed");
    assert!(!settings.sort_pings_first);
    assert_eq!(settings.refresh_in, Some(5400));
    assert!(settings.refresh_at.is_some());
}

#[tokio::test]
async fn my_notifications_enable_and_disable() {
    let server = MockServer::start().await;
    let on: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/my_notifications/settings.json"
    ))
    .unwrap();
    let off: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/my_notifications/settings_off.json"
    ))
    .unwrap();
    Mock::given(method("POST"))
        .and(path("/999/my/notifications.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(on))
        .expect(1)
        .mount(&server)
        .await;
    Mock::given(method("DELETE"))
        .and(path("/999/my/notifications.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(off))
        .expect(1)
        .mount(&server)
        .await;
    let account = account(&server);

    let settings = account
        .my_notifications()
        .enable_my_notifications()
        .await
        .unwrap();
    assert_eq!(settings.state.as_str(), "on");

    let settings = account
        .my_notifications()
        .disable_my_notifications()
        .await
        .unwrap();
    assert_eq!(settings.state.as_str(), "off_by_choice");
    assert!(settings.refresh_in.is_none());
}

#[tokio::test]
async fn my_notifications_enable_maps_403_to_forbidden() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/my/notifications.json"))
        .respond_with(ResponseTemplate::new(403))
        .mount(&server)
        .await;
    let error = account(&server)
        .my_notifications()
        .enable_my_notifications()
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::Forbidden);
}

#[tokio::test]
async fn my_notifications_disable_maps_403_to_forbidden() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/my/notifications.json"))
        .respond_with(ResponseTemplate::new(403))
        .mount(&server)
        .await;
    let error = account(&server)
        .my_notifications()
        .disable_my_notifications()
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::Forbidden);
}

#[tokio::test]
async fn checkins_reminders_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/question_reminders.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .checkins()
        .reminders(&Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn pings_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/circles.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).pings().list().await.unwrap();
}

#[tokio::test]
async fn embeds_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/embeds/BAh7--abc.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({
            "url": "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
            "status": "pending",
            "sgid": "BAh7--abc"
        })))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).embeds().get("BAh7--abc").await.unwrap();
}

#[tokio::test]
async fn client_approvals_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/buckets/100/client/approvals.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .client_approvals()
        .list(100, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn client_correspondences_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/buckets/100/client/correspondences.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .client_correspondences()
        .list(100, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn client_replies_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/buckets/100/client/recordings/101/replies.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .client_replies()
        .list(100, 101, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn client_visibility_set_visibility_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path("/999/recordings/100/client_visibility.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .client_visibility()
        .set_visibility(100, &SetClientVisibilityRequestContent::new(true))
        .await
        .unwrap();
}

#[tokio::test]
async fn cloud_files_cloud_file_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/cloud_files/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "description_attachments": [], "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "service": {"code": "x", "example_url": "x", "name": "x", "valid_patterns": []}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .cloud_files()
        .cloud_file(100)
        .await
        .unwrap();
}

#[tokio::test]
async fn cloud_files_list_cloud_files_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/vaults/100/cloud_files.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([{"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "description_attachments": [], "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "service": {"code": "x", "example_url": "x", "name": "x", "valid_patterns": []}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false}])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .cloud_files()
        .list_cloud_files(100, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn comments_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/comments/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "content": "x", "content_attachments": [], "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).comments().get(100).await.unwrap();
}

// A saved change has already split the series, so it is never sent again.
#[tokio::test]
async fn schedules_replace_entry_occurrence_sends_the_members_given_once() {
    for status in [404, 429, 503] {
        let server = MockServer::start().await;
        Mock::given(method("PUT"))
            .and(path("/999/schedule_entries/100/occurrences/2024-12-22.json"))
            .and(body_json(serde_json::json!({
                "starts_at": "2024-12-23T09:00:00Z", "ends_at": "2024-12-23T10:00:00Z", "apply_edits_to_future": true
            })))
            .respond_with(ResponseTemplate::new(status))
            .expect(1)
            .mount(&server)
            .await;
        let request = ReplaceScheduleEntryOccurrenceRequestContent {
            apply_edits_to_future: Some(true),
            ..ReplaceScheduleEntryOccurrenceRequestContent::new(
                "2024-12-23T09:00:00Z",
                "2024-12-23T10:00:00Z",
            )
        };
        let error = account(&server)
            .schedules()
            .replace_entry_occurrence(100, "2024-12-22", &request)
            .await
            .unwrap_err();
        assert_eq!(error.http_status(), Some(status));
    }
}

#[tokio::test]
async fn comments_create_sends_a_reply_and_reports_a_missing_original() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/recordings/200/comments.json"))
        .and(body_json(serde_json::json!({
            "content": "Agreed", "original_id": 100, "excerpt": "ship it"
        })))
        .respond_with(ResponseTemplate::new(404))
        .expect(1)
        .mount(&server)
        .await;
    let request = CreateCommentRequestContent {
        content: "Agreed".to_string(),
        original_id: Some(100),
        excerpt: Some("ship it".to_string()),
    };
    let error = account(&server)
        .comments()
        .create(200, &request)
        .await
        .unwrap_err();
    assert_eq!(error.http_status(), Some(404));
}

#[tokio::test]
async fn comments_update_sends_the_version_and_reports_a_conflict_once() {
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path("/999/comments/100.json"))
        .and(body_json(
            serde_json::json!({"content": "new", "content_version": "1"}),
        ))
        .respond_with(ResponseTemplate::new(409).set_body_json(
            serde_json::json!({"error": "It changed", "content_version": "1069479412"}),
        ))
        .expect(1)
        .mount(&server)
        .await;
    let request = UpdateCommentRequestContent {
        content: "new".to_string(),
        content_version: Some("1".to_string()),
    };
    let error = account(&server)
        .comments()
        .update(100, &request)
        .await
        .unwrap_err();
    assert_eq!(error.conflicting_content_version(), Some("1069479412"));
}

#[tokio::test]
async fn doors_get_reaches_the_wire() {
    let server = MockServer::start().await;
    let body: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/doors/get.json")).unwrap();
    Mock::given(method("GET"))
        .and(path("/999/dock/doors/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let door = account(&server).doors().get(100).await.unwrap();
    assert_eq!(door.url, "https://www.figma.com/file/abc123/Design-system");
}

#[tokio::test]
async fn doors_create_wraps_the_door_and_puts_visibility_beside_it() {
    let server = MockServer::start().await;
    let request: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/doors/create-request.json"
    ))
    .unwrap();
    let body: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/doors/get.json")).unwrap();
    Mock::given(method("POST"))
        .and(path("/999/buckets/100/dock/doors.json"))
        .and(header("Content-Type", "application/json"))
        .and(body_json(&request))
        .respond_with(ResponseTemplate::new(201).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let door: CreateDoorPayload = serde_json::from_value(request["door"].clone()).unwrap();
    account(&server)
        .doors()
        .create(
            100,
            &CreateDoorRequestContent {
                door,
                visible_to_clients: request["visible_to_clients"].as_bool(),
            },
        )
        .await
        .unwrap();
}

#[tokio::test]
async fn doors_update_can_change_only_visibility() {
    let server = MockServer::start().await;
    let body: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/doors/get.json")).unwrap();
    Mock::given(method("PUT"))
        .and(path("/999/dock/doors/100.json"))
        .and(body_json(serde_json::json!({"visible_to_clients": true})))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .doors()
        .update(
            100,
            &UpdateDoorRequestContent {
                door: None,
                visible_to_clients: Some(true),
            },
        )
        .await
        .unwrap();
}

#[tokio::test]
async fn documents_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/documents/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "content_attachments": [], "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).documents().get(100).await.unwrap();
}

#[tokio::test]
async fn drafts_list_my_drafts_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/drafts.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .drafts()
        .list_my_drafts(&Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn events_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/recordings/100/events.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .events()
        .list(100, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn everything_everything_completed_cards_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/cards/completed.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .everything()
        .everything_completed_cards(&Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn folders_list_folders_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/stacks.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).folders().list_folders().await.unwrap();
}

/// `gauges_url` is the API's gauges list and `gauges_app_url` the web page; a folder from a
/// server that sends no `gauges_app_url` still decodes, with `None`.
#[tokio::test]
async fn folders_carry_both_gauges_links() {
    let server = MockServer::start().await;
    let folder = |id: i64, gauged: bool| {
        let mut folder = serde_json::json!({
            "id": id, "name": "Marketing", "type": "Stack",
            "created_at": "2026-02-01T09:00:00.000Z", "updated_at": "2026-11-01T09:00:00.000Z",
            "bucket_ids": [2_085_958_499_i64], "is_emoji_only_name": false,
            "star_url": "https://3.basecampapi.com/999/buckets/1/stars.json",
            "gauges_url": null, "color": null, "image_url": null,
            "url": "https://3.basecampapi.com/999/stacks/1.json"
        });
        if gauged {
            folder["gauges_url"] =
                "https://3.basecampapi.com/999/reports/gauges.json?bucket_ids=2085958499".into();
            folder["gauges_app_url"] =
                "https://3.basecamp.com/999/reports/gauges?bucket_ids=2085958499".into();
        }
        folder
    };
    Mock::given(method("GET"))
        .and(path("/999/stacks.json"))
        .respond_with(
            ResponseTemplate::new(200)
                .set_body_json(serde_json::json!([folder(1, true), folder(2, false)])),
        )
        .expect(1)
        .mount(&server)
        .await;
    let folders = account(&server).folders().list_folders().await.unwrap();
    assert_eq!(
        folders[0].gauges_url.as_deref(),
        Some("https://3.basecampapi.com/999/reports/gauges.json?bucket_ids=2085958499")
    );
    assert_eq!(
        folders[0].gauges_app_url.as_deref(),
        Some("https://3.basecamp.com/999/reports/gauges?bucket_ids=2085958499")
    );
    assert_eq!(folders[1].gauges_url, None);
    assert_eq!(folders[1].gauges_app_url, None);
}

#[tokio::test]
async fn forwards_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/inbox_forwards/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "content_attachments": [], "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "subject": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).forwards().get(100).await.unwrap();
}

#[tokio::test]
async fn gauges_gauge_needle_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/gauge_needles/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"comment_count": 0, "created_at": "2025-01-01T00:00:00Z", "description_attachments": [], "id": 1, "updated_at": "2025-01-01T00:00:00Z"})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).gauges().gauge_needle(100).await.unwrap();
}

#[tokio::test]
async fn google_documents_google_document_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/google_documents/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "description_attachments": [], "document_type": "x", "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .google_documents()
        .google_document(100)
        .await
        .unwrap();
}

#[tokio::test]
async fn google_documents_list_google_documents_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/vaults/100/google_documents.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([{"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "description_attachments": [], "document_type": "x", "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false}])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .google_documents()
        .list_google_documents(100, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn hill_charts_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/todosets/100/hill.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(
            ResponseTemplate::new(200)
                .set_body_json(serde_json::json!({"enabled": false, "stale": false})),
        )
        .expect(1)
        .mount(&server)
        .await;
    account(&server).hill_charts().get(100).await.unwrap();
}

#[tokio::test]
async fn hill_charts_list_versions_reaches_the_wire() {
    let server = MockServer::start().await;
    let body: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/hill_charts/versions.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/todosets/100/hills/versions.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .respond_with(
            ResponseTemplate::new(200)
                .insert_header("X-Total-Count", "1")
                .set_body_json(body),
        )
        .expect(1)
        .mount(&server)
        .await;
    let page = account(&server)
        .hill_charts()
        .list_versions(100, &Default::default())
        .await
        .unwrap();
    assert_eq!(page.total_count(), Some(1));
    let versions = page.into_inner();
    assert_eq!(versions.len(), 1);
    assert_eq!(versions[0].id, 1_069_480_194);
    assert_eq!(versions[0].dots[0].id, Some(1_069_479_863));
    assert_eq!(versions[0].dots[0].position, 40);
}

#[tokio::test]
async fn hill_charts_get_version_reads_a_dot_whose_todolist_is_gone() {
    let server = MockServer::start().await;
    let body: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/hill_charts/version_todolist_gone.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/todosets/100/hills/versions/200.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let version = account(&server)
        .hill_charts()
        .get_version(100, 200)
        .await
        .unwrap();
    let gone = &version.dots[1];
    assert_eq!(
        (gone.id, gone.url.as_deref(), gone.label.as_str()),
        (None, None, "Old research list")
    );
}

#[tokio::test]
async fn hill_charts_create_version_posts_the_documented_request() {
    let server = MockServer::start().await;
    let request: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/hill_charts/create-version-request.json"
    ))
    .unwrap();
    let body: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/hill_charts/create-version.json"
    ))
    .unwrap();
    Mock::given(method("POST"))
        .and(path("/999/todosets/100/hills/versions.json"))
        .and(header("Content-Type", "application/json"))
        .and(body_json(request))
        .respond_with(ResponseTemplate::new(201).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let version = account(&server)
        .hill_charts()
        .create_version(
            100,
            &CreateHillChartVersionRequestContent {
                description: Some("<div>Research is done. Building starts Monday.</div>".into()),
                dots: Some(vec![HillChartDotPosition {
                    id: 1_069_479_863,
                    position: 55,
                }]),
                subscriptions: Some(vec![1_049_715_913]),
            },
        )
        .await
        .unwrap();
    assert_eq!(version.id, 1_069_480_194);
    assert_eq!(version.dots[0].position, 55);
}

#[tokio::test]
async fn hill_charts_create_version_with_nothing_posts_an_empty_object() {
    let server = MockServer::start().await;
    let body: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/hill_charts/create-version.json"
    ))
    .unwrap();
    Mock::given(method("POST"))
        .and(path("/999/todosets/100/hills/versions.json"))
        .and(body_json(serde_json::json!({})))
        .respond_with(ResponseTemplate::new(201).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .hill_charts()
        .create_version(100, &CreateHillChartVersionRequestContent::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn hill_charts_get_version_maps_404_to_not_found() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/todosets/100/hills/versions/404.json"))
        .respond_with(
            ResponseTemplate::new(404).set_body_json(serde_json::json!({"error": "Not found"})),
        )
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .hill_charts()
        .get_version(100, 404)
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::NotFound);
}

#[tokio::test]
async fn lineup_delete_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/lineup/markers/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).lineup().delete(100).await.unwrap();
}

#[tokio::test]
async fn message_boards_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/message_boards/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).message_boards().get(100).await.unwrap();
}

#[tokio::test]
async fn message_types_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/buckets/100/categories.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).message_types().list(100).await.unwrap();
}

#[tokio::test]
async fn messages_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/message_boards/100/messages.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .messages()
        .list(100, &Default::default())
        .await
        .unwrap();
}

/// BC3 embeds a message's category through recordings/_category: id, name and icon, with
/// none of the timestamps a full message type carries.
#[tokio::test]
async fn messages_get_reads_the_embedded_category() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/messages/100.json"))
        .respond_with(ResponseTemplate::new(200).set_body_raw(
            include_str!("../../../spec/fixtures/messages/get.json"),
            "application/json",
        ))
        .expect(1)
        .mount(&server)
        .await;
    let message = account(&server).messages().get(100).await.unwrap();
    let category = message
        .category
        .expect("the fixture's message is categorized");
    assert_eq!(
        (
            category.id,
            category.name.as_str(),
            category.icon.as_deref()
        ),
        (1_069_479_340, "Announcement", Some("📢"))
    );
}

#[tokio::test]
async fn my_assignments_my_assignments_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/assignments.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(
            ResponseTemplate::new(200)
                .set_body_json(serde_json::json!({"priorities": [], "non_priorities": []})),
        )
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .my_assignments()
        .my_assignments()
        .await
        .unwrap();
}

#[tokio::test]
async fn my_notes_get_my_note_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/notes.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "content": "x", "content_attachments": [], "created_at": null, "id": null, "type": "x", "updated_at": null, "url": "x"})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).my_notes().get_my_note().await.unwrap();
}

#[tokio::test]
async fn my_notifications_my_notifications_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/readings.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(
            serde_json::json!({"unreads": [], "reads": [], "memories": [], "bubble_ups": [], "bubble_ups_count": 1, "scheduled_bubble_ups_count": 1}),
        ))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .my_notifications()
        .my_notifications(&Default::default())
        .await
        .unwrap();
}

/// The shared fixture's `icon_type` on every reading, and `avatar_url` on a ping,
/// decode onto the typed Notification.
#[tokio::test]
async fn my_notifications_reads_icon_type_and_ping_avatar_url() {
    let server = MockServer::start().await;
    let fixture: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/my_notifications/get.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/my/readings.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(fixture))
        .expect(1)
        .mount(&server)
        .await;
    let result = account(&server)
        .my_notifications()
        .my_notifications(&Default::default())
        .await
        .unwrap();
    let unreads = result.unreads;
    let [message, event, direct, group] = unreads.as_slice() else {
        panic!("expected four unreads, got {}", unreads.len());
    };
    assert_eq!(message.icon_type, "message");
    assert_eq!(message.avatar_url, None);
    assert_eq!(event.r#type, "Event");
    assert_eq!(event.icon_type, "todo_scheduled");
    assert_eq!(direct.icon_type, "chat");
    let other = &direct.participants.as_ref().expect("participants")[0];
    let direct_avatar = direct
        .avatar_url
        .as_ref()
        .map(basecamp_sdk::SensitiveString::expose)
        .expect("a ping's avatar_url");
    assert_eq!(
        Some(direct_avatar),
        other
            .avatar_url
            .as_ref()
            .map(basecamp_sdk::SensitiveString::expose)
    );
    assert!(
        !format!("{direct:?}").contains(direct_avatar),
        "Debug must redact a ping's avatar_url"
    );
    assert_eq!(group.named, Some(true));
    assert_eq!(
        group
            .avatar_url
            .as_ref()
            .map(basecamp_sdk::SensitiveString::expose),
        group.image_url.as_deref()
    );
    assert!(group.avatar_url.is_some());
}

/// A link announcement keeps its `external_url` on both operations that return
/// notifications, and an item without one reads as `None`.
#[tokio::test]
async fn my_notifications_reads_a_link_announcements_external_url() {
    let server = MockServer::start().await;
    let fixture: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/my_notifications/get.json"
    ))
    .unwrap();
    for (route, body) in [
        ("/999/my/readings/bubble_ups.json", &fixture["bubble_ups"]),
        ("/999/my/readings.json", &fixture),
    ] {
        Mock::given(method("GET"))
            .and(path(route))
            .respond_with(ResponseTemplate::new(200).set_body_json(body))
            .expect(1)
            .mount(&server)
            .await;
    }
    let account = account(&server);
    let menu = account
        .my_notifications()
        .my_notifications(&Default::default())
        .await
        .unwrap();
    let page = account
        .my_notifications()
        .bubble_ups(&Default::default())
        .await
        .unwrap();
    for items in [&menu.bubble_ups[..], &page[..]] {
        let [message, link] = items else {
            panic!("expected two bubble-ups, got {}", items.len());
        };
        assert_eq!(link.r#type, "Bulletin");
        assert_eq!(link.external_url.as_deref(), Some("https://37signals.com/"));
        assert_eq!(message.external_url, None);
    }
}

/// What bc3 sends on a previewable attachment, over the same shared fixture.
#[tokio::test]
async fn my_notifications_reads_previewable_attachments() {
    let server = MockServer::start().await;
    let fixture: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/my_notifications/get.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/my/readings.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(fixture))
        .expect(1)
        .mount(&server)
        .await;
    let result = account(&server)
        .my_notifications()
        .my_notifications(&Default::default())
        .await
        .unwrap();
    let unreads = result.unreads;
    let attachments = unreads[0].previewable_attachments.as_deref();
    let Some([logo, video]) = attachments else {
        panic!("expected two previewable attachments");
    };
    assert_eq!(logo.caption.as_deref(), Some("The new logo"));
    assert_eq!(logo.byte_size, Some(1281));
    assert_eq!(logo.previewable, Some(true));
    assert_eq!(logo.processing_preview, None);
    let download_url = logo.download_url.as_ref().expect("download_url").as_str();
    assert!(download_url.ends_with("/download/company-logo.png"));
    assert!(
        logo.preview_url
            .as_ref()
            .unwrap()
            .ends_with("/previews/full")
    );
    assert!(
        logo.thumbnail_url
            .as_ref()
            .unwrap()
            .ends_with("/previews/card")
    );
    assert!(logo.sgid.is_some());
    assert_eq!(logo.sgid, logo.attachable_sgid);
    assert!(logo.status_url.is_some() && logo.key.is_some());
    assert_eq!(video.caption, None);
    assert_eq!(video.processing_preview, Some(true));
}

#[tokio::test]
async fn people_list_pingable_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/circles/people.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).people().list_pingable().await.unwrap();
}

// The project people-picker (BC3 #15048): person and group entries only.
// BC3 reads each flag only as the string "true".
#[tokio::test]
async fn people_list_project_autocompletables_sends_its_flags() {
    let server = MockServer::start().await;
    let body: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/people/autocompletables.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/autocompletables/buckets/2085958499/people.json"))
        .and(wiremock::matchers::query_param(
            "people_scope",
            "team_users",
        ))
        .and(wiremock::matchers::query_param("include_groups", "true"))
        .and(wiremock::matchers::query_param("exclude_agents", "true"))
        .and(wiremock::matchers::query_param("mentionable", "true"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let params = basecamp_sdk::services::people::ListProjectAutocompletablesParams {
        people_scope: Some("team_users".to_owned()),
        include_groups: Some(true),
        exclude_agents: Some(true),
        mentionable: Some(true),
    };
    let entries = account(&server)
        .people()
        .list_project_autocompletables(2_085_958_499, &params)
        .await
        .unwrap();
    let types: Vec<&str> = entries.iter().map(|e| e.r#type.as_str()).collect();
    assert_eq!(types, ["person", "person", "group"]);
    assert_eq!(entries[1].value, serde_json::json!(1_049_715_938));
    assert_eq!(
        entries[1].mentionable.as_ref().map(|m| m.gid.as_str()),
        Some("gid://bc3/Person/1049715938")
    );
    assert_eq!(entries[2].value, serde_json::json!("1049715913,1049715938"));
    assert_eq!(entries[2].rank, None);
}

#[tokio::test]
async fn people_list_project_autocompletables_not_found() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/autocompletables/buckets/1/people.json"))
        .and(wiremock::matchers::query_param_is_missing("include_groups"))
        .respond_with(ResponseTemplate::new(404))
        .mount(&server)
        .await;
    let error = account(&server)
        .people()
        .list_project_autocompletables(1, &Default::default())
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::NotFound);
}

#[tokio::test]
async fn projects_list_recent_projects_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/recent_projects.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .projects()
        .list_recent_projects()
        .await
        .unwrap();
}

#[tokio::test]
async fn recordings_unspotlight_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/recordings/100/spotlight.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .recordings()
        .unspotlight(100)
        .await
        .unwrap();
}

#[tokio::test]
async fn recordings_move_recording_returns_the_filing() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/recordings/100/moves.json"))
        .and(body_json(serde_json::json!({"filing_destination_id": 200})))
        .respond_with(ResponseTemplate::new(201).set_body_json(serde_json::json!({
            "id": 4, "status": "pending", "type": "Move", "source_recording_id": 100,
            "url": "https://3.basecampapi.com/999/filings/4.json"
        })))
        .expect(1)
        .mount(&server)
        .await;
    let body = MoveRecordingRequestContent {
        filing_destination_id: Some(200),
        ..Default::default()
    };
    let filing = account(&server)
        .recordings()
        .move_recording(100, &body)
        .await
        .unwrap();
    assert_eq!((filing.id, filing.status.as_str()), (4, "pending"));
    assert!(filing.destination_recording.is_none());
}

#[tokio::test]
async fn recordings_copy_is_sent_once_on_a_503() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/recordings/100/copies.json"))
        .respond_with(ResponseTemplate::new(503))
        .expect(1)
        .mount(&server)
        .await;
    let body = CopyRecordingRequestContent {
        filing_destination_id: Some(200),
        include_comments: Some(true),
        ..Default::default()
    };
    let error = account(&server)
        .recordings()
        .copy(100, &body)
        .await
        .unwrap_err();
    assert_eq!(error.http_status(), Some(503));
}

#[tokio::test]
async fn recordings_get_reads_type_parent_and_bucket() {
    let server = MockServer::start().await;
    let body: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/recordings/get.json")).unwrap();
    Mock::given(method("GET"))
        .and(path("/999/recordings/1069479351.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let recording = account(&server)
        .recordings()
        .get(1_069_479_351)
        .await
        .unwrap();
    let parent = recording.parent.unwrap();
    assert_eq!(
        (
            recording.r#type.as_str(),
            parent.id,
            parent.r#type.as_str(),
            recording.bucket.id
        ),
        ("Message", 1_069_479_338, "Message::Board", 2_085_958_499)
    );
}

#[tokio::test]
async fn recordings_get_reads_a_dock_tool_without_a_parent() {
    let server = MockServer::start().await;
    let body: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/recordings/get_tool.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/recordings/1069479338.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let recording = account(&server)
        .recordings()
        .get(1_069_479_338)
        .await
        .unwrap();
    assert_eq!(recording.r#type, RecordingType::MessageBoard);
    assert!(recording.parent.is_none());
}

#[tokio::test]
async fn recordings_get_maps_404_to_not_found() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/recordings/9999.json"))
        .respond_with(ResponseTemplate::new(404))
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server).recordings().get(9999).await.unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::NotFound);
}

#[tokio::test]
async fn recordings_get_filing_decodes_the_destination() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/filings/4.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({
            "id": 4, "status": "completed", "type": "Move", "source_recording_id": 100,
            "url": "https://3.basecampapi.com/999/filings/4.json",
            "destination_recording": {
                "id": 300, "type": "Kanban::Card",
                "url": "https://3.basecampapi.com/999/buckets/1/card_tables/cards/300.json",
                "app_url": "https://3.basecamp.com/999/buckets/1/card_tables/cards/300"
            }
        })))
        .expect(1)
        .mount(&server)
        .await;
    let filing = account(&server).recordings().get_filing(4).await.unwrap();
    let destination = filing.destination_recording.unwrap();
    assert_eq!(
        (destination.id, destination.r#type.as_str()),
        (300, "Kanban::Card")
    );
}

#[tokio::test]
async fn reports_progress_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/reports/progress.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .reports()
        .progress(&Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn reports_progress_sends_date_and_filters_as_bc3_reads_them() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/reports/progress.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .reports()
        .progress(&basecamp_sdk::services::reports::GetProgressReportParams {
            date: Some("2026-08-30".into()),
            project_ids: Some(vec![27, 45_144_734]),
            people_ids: Some(vec![49_285_301]),
            filter: Some("everything".into()),
            page: Some(2),
            ..Default::default()
        })
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap();
    let pairs: Vec<(String, String)> = requests[0].url.query_pairs().into_owned().collect();
    let pair = |k: &str, v: &str| (k.to_string(), v.to_string());
    assert_eq!(
        pairs,
        vec![
            pair("date", "2026-08-30"),
            pair("project_ids[]", "27"),
            pair("project_ids[]", "45144734"),
            pair("people_ids[]", "49285301"),
            pair("filter", "everything"),
            pair("page", "2"),
        ]
    );
}

#[tokio::test]
async fn reports_progress_sends_a_range_of_days() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/reports/progress.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(3)
        .mount(&server)
        .await;
    let account = account(&server);
    let range = basecamp_sdk::services::reports::GetProgressReportParams {
        since: Some("2026-08-01".into()),
        until: Some("2026-08-30".into()),
        ..Default::default()
    };
    account.reports().progress(&range).await.unwrap();
    account.reports().progress_page(&range, None).await.unwrap();
    account
        .reports()
        .progress(&basecamp_sdk::services::reports::GetProgressReportParams {
            until: None,
            ..range
        })
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap();
    let queries: Vec<_> = requests.iter().map(|r| r.url.query()).collect();
    assert_eq!(
        queries,
        [
            Some("since=2026-08-01&until=2026-08-30"),
            Some("since=2026-08-01&until=2026-08-30"),
            Some("since=2026-08-01"),
        ]
    );
}

#[tokio::test]
async fn schedules_get_entry_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/schedule_entries/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"all_day": false, "app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "description_attachments": [], "ends_at": "2025-01-01T01:00:00Z", "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "starts_at": "2025-01-01T00:00:00Z", "status": "x", "summary": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).schedules().get_entry(100).await.unwrap();
}

#[tokio::test]
async fn search_metadata_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/searches/metadata.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"default_bucket_label": "x", "default_circle_label": "x", "default_creator_label": "x", "default_file_type_label": "x", "default_type_label": "x", "file_search_types": [], "recording_search_types": []})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).search().metadata().await.unwrap();
}

#[tokio::test]
async fn subscriptions_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/recordings/100/subscription.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(
            ResponseTemplate::new(200)
                .set_body_json(serde_json::json!({"count": 1, "subscribed": false, "url": "x"})),
        )
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .subscriptions()
        .get(100, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn subscriptions_get_reads_the_page_asked_for() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/recordings/100/subscription.json"))
        .and(wiremock::matchers::query_param("page", "2"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({
            "count": 51, "subscribed": false, "url": "x", "subscribers": [{"id": 51, "name": "User Fifty-One"}]
        })))
        .expect(1)
        .mount(&server)
        .await;
    let params = GetSubscriptionParams { page: Some(2) };
    let page = account(&server)
        .subscriptions()
        .get(100, &params)
        .await
        .unwrap();
    assert_eq!(page.subscribers.unwrap().len(), 1);
}

#[tokio::test]
async fn subtasks_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/subtasks/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({
            "id": 100,
            "status": "active",
            "visible_to_clients": false,
            "created_at": "2026-07-02T00:23:00Z",
            "updated_at": "2026-07-02T00:23:00Z",
            "title": "Hero shot on the desk",
            "inherits_status": true,
            "type": "Kanban::Step",
            "url": "https://3.basecampapi.com/999/buckets/1/subtasks/100.json",
            "app_url": "https://3.basecamp.com/999/buckets/1/todos/200#__recording_100",
            "parent": {"id": 200, "title": "Shot list", "type": "Todo", "url": "u", "app_url": "a"},
            "bucket": {"id": 1, "name": "The Leto Laptop", "type": "Project"},
            "creator": {"id": 7, "name": "Matt Donahue"}
        })))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).subtasks().get(100).await.unwrap();
}

#[tokio::test]
async fn subtasks_get_decodes_who_completed_it_and_when() {
    let server = MockServer::start().await;
    let fixture: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/subtasks/get-completed.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/subtasks/1069479879.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(fixture))
        .expect(1)
        .mount(&server)
        .await;
    let subtask = account(&server)
        .subtasks()
        .get(1_069_479_879)
        .await
        .unwrap();
    assert_eq!(subtask.completed, Some(true));
    let completion = subtask
        .completion
        .expect("a completed subtask carries its completion");
    assert_eq!(
        completion.created_at,
        "2026-07-03T15:42:10Z"
            .parse::<basecamp_sdk::DateTime>()
            .unwrap()
    );
    assert_eq!(completion.creator.id, 1_049_715_938);
    assert_eq!(completion.creator.name.expose(), "Annie Bryan");
}

/// `CardStep` is the deprecated former name of `Subtask`: a type alias, so a
/// value the old spelling names is the very value both services return, and
/// it still decodes the wire shape.
#[test]
#[allow(deprecated)]
fn card_step_is_a_deprecated_alias_of_subtask() {
    fn takes_subtask(s: &basecamp_sdk::models::Subtask) -> i64 {
        s.id
    }
    let step: basecamp_sdk::models::CardStep = serde_json::from_value(serde_json::json!({
        "id": 100,
        "status": "active",
        "visible_to_clients": false,
        "created_at": "2026-07-02T00:23:00Z",
        "updated_at": "2026-07-02T00:23:00Z",
        "title": "Hero shot on the desk",
        "inherits_status": true,
        "type": "Kanban::Step",
        "url": "https://3.basecampapi.com/999/buckets/1/subtasks/100.json",
        "app_url": "https://3.basecamp.com/999/buckets/1/todos/200#__recording_100",
        "parent": {"id": 200, "title": "Shot list", "type": "Todo", "url": "u", "app_url": "a"},
        "bucket": {"id": 1, "name": "The Leto Laptop", "type": "Project"},
        "creator": {"id": 7, "name": "Matt Donahue"}
    }))
    .unwrap();
    assert_eq!(step.r#type, "Kanban::Step");
    assert_eq!(takes_subtask(&step), 100);
}

/// The three things a partial update can say about an `x-basecamp-clearable` due date, and
/// the body each puts on the wire beside a title: no key, `""` (never `null`), or the date.
fn due_on_changes() -> [(Option<DateChange>, serde_json::Value); 3] {
    [
        (None, serde_json::json!({"title": "x"})),
        (
            Some(DateChange::Clear),
            serde_json::json!({"title": "x", "due_on": ""}),
        ),
        (
            Date::new(2026, 3, 4).map(DateChange::On),
            serde_json::json!({"title": "x", "due_on": "2026-03-04"}),
        ),
    ]
}

/// The JSON body one call PUT to `route`, answered with a recording both a card and a
/// subtask decode.
async fn put_body<F, Fut, T>(route: &str, call: F) -> serde_json::Value
where
    F: FnOnce(basecamp_sdk::AccountClient) -> Fut,
    Fut: std::future::Future<Output = Result<T, basecamp_sdk::Error>>,
{
    put_body_answered(route, serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "description_attachments": [], "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false}), call).await
}

/// The JSON body one call PUT to `route`, answered with `response`, which the call must
/// decode.
async fn put_body_answered<F, Fut, T>(
    route: &str,
    response: serde_json::Value,
    call: F,
) -> serde_json::Value
where
    F: FnOnce(basecamp_sdk::AccountClient) -> Fut,
    Fut: std::future::Future<Output = Result<T, basecamp_sdk::Error>>,
{
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path(route))
        .respond_with(ResponseTemplate::new(200).set_body_json(response))
        .expect(1)
        .mount(&server)
        .await;
    call(account(&server)).await.unwrap();
    let requests = server.received_requests().await.unwrap();
    serde_json::from_slice(&requests[0].body).unwrap()
}

#[tokio::test]
async fn subtasks_update_leaves_clears_or_sets_the_due_date() {
    for (due_on, wire) in due_on_changes() {
        let body = put_body("/999/subtasks/100.json", |account| async move {
            let request = UpdateSubtaskRequestContent {
                title: Some("x".into()),
                due_on,
                ..Default::default()
            };
            account.subtasks().update(100, &request).await
        })
        .await;
        assert_eq!(body, wire, "{due_on:?}");
    }
}

#[tokio::test]
async fn card_steps_update_leaves_clears_or_sets_the_due_date() {
    for (due_on, wire) in due_on_changes() {
        let body = put_body("/999/card_tables/steps/100.json", |account| async move {
            let request = UpdateCardStepRequestContent {
                title: Some("x".into()),
                due_on,
                ..Default::default()
            };
            account.card_steps().update(100, &request).await
        })
        .await;
        assert_eq!(body, wire, "{due_on:?}");
    }
}

#[tokio::test]
async fn cards_update_verbatim_leaves_clears_or_sets_the_due_date() {
    for (due_on, wire) in due_on_changes() {
        let body = put_body("/999/card_tables/cards/100.json", |account| async move {
            let request = UpdateCardRequestContent {
                title: Some("x".into()),
                due_on,
                ..Default::default()
            };
            account.cards().update_verbatim(100, &request).await
        })
        .await;
        assert_eq!(body, wire, "{due_on:?}");
    }
}

/// `category_id` is `x-basecamp-clearable`: no key leaves the category, `""` (never `null`)
/// removes it, and an id files the message under that type. BC3 answers with the message,
/// whose category it embeds as id, name and icon.
#[tokio::test]
async fn messages_update_leaves_clears_or_sets_the_category() {
    let changes = [
        (None, serde_json::json!({"subject": "x"})),
        (
            Some(IdChange::Clear),
            serde_json::json!({"subject": "x", "category_id": ""}),
        ),
        (
            Some(1_069_479_340.into()),
            serde_json::json!({"subject": "x", "category_id": 1_069_479_340}),
        ),
    ];
    let message: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/messages/get.json")).unwrap();
    for (category_id, wire) in changes {
        let body = put_body_answered(
            "/999/messages/100.json",
            message.clone(),
            |account| async move {
                let request = UpdateMessageRequestContent {
                    subject: Some("x".into()),
                    category_id,
                    ..Default::default()
                };
                account.messages().update(100, &request).await
            },
        )
        .await;
        assert_eq!(body, wire, "{category_id:?}");
    }
}

#[tokio::test]
async fn templates_get_library_todolists_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/template_library/todolists.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"bucket": {"id": 1, "name": "x", "type": "x"}, "todolists": [], "todoset": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .templates()
        .get_library_todolists()
        .await
        .unwrap();
}

#[tokio::test]
async fn templates_get_library_card_tables_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/template_library/card_tables.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({
            "bucket": {"id": 1, "name": "x", "type": "TemplateLibrary"},
            "kanban_boardset": {"app_url": "x", "id": 2, "title": "x", "type": "Kanban::Boardset", "url": "x"},
            "card_tables": []
        })))
        .expect(1)
        .mount(&server)
        .await;
    let library = account(&server)
        .templates()
        .get_library_card_tables()
        .await
        .unwrap();
    assert_eq!(library.kanban_boardset.expect("boardset").id, 2);
}

#[tokio::test]
async fn templates_get_library_card_tables_accepts_a_null_container() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/template_library/card_tables.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({
            "bucket": {"id": 1, "name": "x", "type": "TemplateLibrary"},
            "kanban_boardset": null,
            "card_tables": []
        })))
        .expect(1)
        .mount(&server)
        .await;
    let library = account(&server)
        .templates()
        .get_library_card_tables()
        .await
        .unwrap();
    assert!(library.kanban_boardset.is_none());
    assert!(library.card_tables.is_empty());
}

#[tokio::test]
async fn templates_create_library_card_table_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/template_library/card_tables.json"))
        .respond_with(ResponseTemplate::new(201).set_body_json(serde_json::json!({
            "id": 3, "status": "active", "visible_to_clients": false,
            "created_at": "2026-09-09T01:52:46Z", "updated_at": "2026-09-09T01:52:46Z",
            "title": "Client onboarding", "inherits_status": true, "type": "Kanban::Board",
            "url": "x", "app_url": "x",
            "parent": {"app_url": "x", "id": 2, "title": "x", "type": "Kanban::Boardset", "url": "x"},
            "bucket": {"id": 1, "name": "x", "type": "TemplateLibrary"},
            "creator": {"id": 4, "name": "Victor"}
        })))
        .expect(1)
        .mount(&server)
        .await;
    let request = basecamp_sdk::models::CreateTemplateLibraryCardTableRequestContent {
        name: "Client onboarding".to_string(),
    };
    let card_table = account(&server)
        .templates()
        .create_library_card_table(&request)
        .await
        .unwrap();
    assert_eq!(card_table.title, "Client onboarding");
    assert_eq!(card_table.parent.expect("parent").id, 2);
    assert!(card_table.position.is_none());
}

#[tokio::test]
async fn timeline_project_timeline_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects/100/timeline.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .timeline()
        .project_timeline(100, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn timesheets_for_project_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects/100/timesheet.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .timesheets()
        .for_project(100, &Default::default())
        .await
        .unwrap();
}

// bc3's Reports::TimesheetsController reads start_date/end_date and
// permit(bucket_ids: [], people_ids: []); it never read from, to or person_id.
#[tokio::test]
async fn timesheets_report_sends_the_names_bc3_reads() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/reports/timesheet.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .timesheets()
        .report(
            &basecamp_sdk::services::timesheets::GetTimesheetReportParams {
                start_date: Some("2024-01-01".into()),
                end_date: Some("2024-01-31".into()),
                people_ids: Some(vec![7, 8]),
                bucket_ids: Some(vec![100, 101]),
            },
        )
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap();
    let mut pairs: Vec<(String, String)> = requests[0]
        .url
        .query_pairs()
        .map(|(k, v)| (k.into_owned(), v.into_owned()))
        .collect();
    pairs.sort();
    let mut want: Vec<(String, String)> = [
        ("start_date", "2024-01-01"),
        ("end_date", "2024-01-31"),
        ("people_ids[]", "7"),
        ("people_ids[]", "8"),
        ("bucket_ids[]", "100"),
        ("bucket_ids[]", "101"),
    ]
    .iter()
    .map(|(k, v)| ((*k).to_owned(), (*v).to_owned()))
    .collect();
    want.sort();
    assert_eq!(pairs, want);
}

#[tokio::test]
async fn timesheets_report_start_without_end_is_a_bad_request() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/reports/timesheet.json"))
        .and(wiremock::matchers::query_param("start_date", "2024-01-01"))
        .and(wiremock::matchers::query_param_is_missing("end_date"))
        .respond_with(ResponseTemplate::new(400))
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .timesheets()
        .report(
            &basecamp_sdk::services::timesheets::GetTimesheetReportParams {
                start_date: Some("2024-01-01".into()),
                ..Default::default()
            },
        )
        .await
        .unwrap_err();
    assert_eq!(error.http_status(), Some(400));
    let requests = server.received_requests().await.unwrap();
    let pairs: Vec<(String, String)> = requests[0]
        .url
        .query_pairs()
        .map(|(k, v)| (k.into_owned(), v.into_owned()))
        .collect();
    assert_eq!(
        pairs,
        vec![("start_date".to_owned(), "2024-01-01".to_owned())]
    );
}

#[tokio::test]
async fn todolist_groups_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/todolists/100/groups.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .todolist_groups()
        .list(100, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn todolists_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/todolists/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bubble_up_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "comments_app_url": "x", "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "description": "x", "description_attachments": [], "id": 1, "inherits_status": false, "name": "x", "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false, "color": null})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .todolists()
        .get(100, &GetTodolistOrGroupParams::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn todolists_get_expanded_sends_the_param_and_decodes_the_nested_members() {
    let server = MockServer::start().await;
    let body: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/todolists/get-expanded.json"
    ))
    .unwrap();
    Mock::given(method("GET"))
        .and(path("/999/todolists/1069479519.json"))
        .and(wiremock::matchers::query_param("expanded", "true"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let list = account(&server)
        .todolists()
        .get(
            1_069_479_519,
            &GetTodolistOrGroupParams {
                expanded: Some(true),
            },
        )
        .await
        .unwrap();
    assert_eq!(
        list.plain_text_description.as_deref(),
        Some("Parts and wiring for the locator.")
    );
    let ids = |todos: &Option<Vec<basecamp_sdk::models::Todo>>| {
        todos
            .as_ref()
            .map(|t| t.iter().map(|t| t.id).collect::<Vec<_>>())
    };
    assert_eq!(ids(&list.remaining_todos), Some(vec![1_069_479_520]));
    assert_eq!(
        ids(&list.recently_completed_todos),
        Some(vec![1_069_479_525])
    );
    let group = &list.groups.as_ref().unwrap()[0];
    assert_eq!(group.id, 1_069_479_600);
    assert_eq!(ids(&group.remaining_todos), Some(vec![1_069_479_601]));
    assert!(group.groups.is_none());
}

#[tokio::test]
async fn todolists_get_sends_no_expanded_param_by_default() {
    let server = MockServer::start().await;
    let body: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/todolists/get.json")).unwrap();
    Mock::given(method("GET"))
        .and(path("/999/todolists/1069479519.json"))
        .and(wiremock::matchers::query_param_is_missing("expanded"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let list = account(&server)
        .todolists()
        .get(1_069_479_519, &GetTodolistOrGroupParams::default())
        .await
        .unwrap();
    assert!(list.remaining_todos.is_none());
    assert!(list.groups.is_none());
}

#[tokio::test]
async fn todosets_get_decodes_previews_hill_chart_and_app_todoslists_url() {
    let server = MockServer::start().await;
    let body: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/todosets/get.json")).unwrap();
    Mock::given(method("GET"))
        .and(path("/999/todosets/1069479338.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let todoset = account(&server)
        .todosets()
        .get(1_069_479_338)
        .await
        .unwrap();
    let previews = todoset.todolists.as_ref().unwrap();
    assert_eq!(
        previews.iter().map(|l| l.id).collect::<Vec<_>>(),
        vec![1_069_479_519, 1_069_479_530]
    );
    assert_eq!(previews[0].completed_ratio, "0/3");
    assert_eq!(
        previews[0].description.as_deref(),
        Some("<div>Parts and wiring for the locator.</div>")
    );
    assert!(previews[1].description.is_none());
    assert_eq!(
        todoset.hill_chart_url.as_deref(),
        Some(
            "https://3.basecampapi.com/195539477/buckets/2085958500/todosets/1069479338/hill.json"
        )
    );
    assert_eq!(
        todoset.app_todoslists_url.as_deref(),
        Some("https://3.basecamp.com/195539477/buckets/2085958500/todosets/1069479338/todolists")
    );
}

#[tokio::test]
async fn todos_list_todoset_todos_reaches_the_wire() {
    let server = MockServer::start().await;
    let todo: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/todos/get.json")).unwrap();
    Mock::given(method("GET"))
        .and(path("/999/buckets/2/todosets/9/todos.json"))
        .and(wiremock::matchers::query_param("status", "archived"))
        .and(wiremock::matchers::query_param("completed", "true"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([todo])))
        .expect(1)
        .mount(&server)
        .await;
    let page = account(&server)
        .todos()
        .list_todoset_todos(
            2,
            9,
            &basecamp_sdk::services::todos::ListTodosetTodosParams {
                status: Some("archived".to_string()),
                completed: Some(true),
                page: None,
            },
        )
        .await
        .unwrap();
    assert_eq!(
        page.value().iter().map(|t| t.id).collect::<Vec<_>>(),
        vec![1_069_479_520]
    );
}

#[tokio::test]
async fn todos_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/todolists/100/todos.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .todos()
        .list(100, &Default::default())
        .await
        .unwrap();
}

#[tokio::test]
async fn todosets_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/todosets/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "name": "x", "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).todosets().get(100).await.unwrap();
}

#[tokio::test]
async fn tools_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/dock/tools/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).tools().get(100).await.unwrap();
}

#[tokio::test]
async fn uploads_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/uploads/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "description_attachments": [], "id": 1, "inherits_status": false, "parent": {"app_url": "x", "id": 1, "title": "x", "type": "x", "url": "x"}, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).uploads().get(100).await.unwrap();
}

#[tokio::test]
async fn vaults_get_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/vaults/100.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header("User-Agent", basecamp_sdk::version::default_user_agent().as_str()))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"app_url": "x", "bucket": {"id": 1, "name": "x", "type": "x"}, "created_at": "2025-01-01T00:00:00Z", "creator": {"id": 1, "name": "x"}, "id": 1, "inherits_status": false, "status": "x", "title": "x", "type": "x", "updated_at": "2025-01-01T00:00:00Z", "url": "x", "visible_to_clients": false})))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).vaults().get(100).await.unwrap();
}

#[tokio::test]
async fn webhooks_list_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/buckets/100/webhooks.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).webhooks().list(100).await.unwrap();
}

#[tokio::test]
async fn wormholes_delete_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/buckets/100/card_tables/wormholes/101.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).wormholes().delete(100, 101).await.unwrap();
}

#[tokio::test]
async fn a_base_url_path_prefix_is_kept_in_front_of_the_account() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/api/v1/999/account.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"created_at": "2025-01-01T00:00:00Z", "id": 1, "name": "x", "updated_at": "2025-01-01T00:00:00Z"})))
        .expect(1)
        .mount(&server)
        .await;
    let account = basecamp_sdk::Client::builder(
        basecamp_sdk::Config::default().with_base_url(format!("{}/api/v1/", server.uri())),
    )
    .access_token("test-token")
    .build()
    .unwrap()
    .for_account("999");
    account.account().account().await.unwrap();
}

#[tokio::test]
async fn an_account_id_is_one_path_segment_or_a_usage_error() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/a%20b/account.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"created_at": "2025-01-01T00:00:00Z", "id": 1, "name": "x", "updated_at": "2025-01-01T00:00:00Z"})))
        .expect(1)
        .mount(&server)
        .await;
    let client =
        basecamp_sdk::Client::builder(basecamp_sdk::Config::default().with_base_url(server.uri()))
            .access_token("test-token")
            .build()
            .unwrap();
    client.for_account("a b").account().account().await.unwrap();
    for account in ["", ".", ".."] {
        let error = client
            .for_account(account)
            .account()
            .account()
            .await
            .unwrap_err();
        assert_eq!(error.code(), basecamp_sdk::ErrorCode::Usage, "{account:?}");
    }
    assert_eq!(server.received_requests().await.unwrap().len(), 1);
    let error = client
        .for_account("../../evil")
        .account()
        .account()
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::NotFound);
    let requests = server.received_requests().await.unwrap();
    assert_eq!(
        requests[1].url.path(),
        "/..%2F..%2Fevil/account.json",
        "a path-shaped id stays one segment"
    );
}

#[tokio::test]
async fn internal_navigation_pings_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/navigation/pings.json"))
        .and(wiremock::matchers::query_param("limit", "5"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!({"unreads": []})))
        .expect(1)
        .mount(&server)
        .await;
    let pings = account(&server)
        .internal()
        .navigation_pings(
            &basecamp_sdk::services::internal::GetNavigationPingsParams { limit: Some(5) },
        )
        .await
        .unwrap();
    assert!(pings.unreads.is_empty());
    assert!(
        pings.recents.is_none(),
        "recents is absent when there are none"
    );
}

#[tokio::test]
async fn internal_navigation_assignments_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/navigation/assignment.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(
            ResponseTemplate::new(200)
                .set_body_json(serde_json::json!({"priorities": [], "non_priorities": []})),
        )
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .internal()
        .navigation_assignments()
        .await
        .unwrap();
}

// Device registration (Internal::DevicesController): the body is flat, with no
// device wrapper, as Basecamp's apps send it.
fn device_json() -> serde_json::Value {
    serde_json::json!({
      "id": 1_069_479_901,
      "user_id": 1_049_715_920,
      "name": "Annie's iPhone",
      "platform": "ios",
      "token": "apns-device-token",
      "uuid": "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
      "created_at": "2026-11-30T09:00:00.000Z",
      "updated_at": "2026-12-01T14:05:00.000Z"
    })
}

#[tokio::test]
async fn internal_create_device_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/internal/devices.json"))
        .and(body_json(serde_json::json!({
            "name": "Annie's iPhone",
            "token": "apns-device-token",
            "platform": "ios",
            "uuid": "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77"
        })))
        .respond_with(ResponseTemplate::new(200).set_body_json(device_json()))
        .expect(1)
        .mount(&server)
        .await;
    let device = account(&server)
        .internal()
        .create_device(&basecamp_sdk::models::CreateDeviceRequestContent::new(
            "Annie's iPhone",
            "apns-device-token".into(),
            basecamp_sdk::models::DevicePlatform::Ios,
            "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
        ))
        .await
        .unwrap();
    assert_eq!(device.id, 1_069_479_901);
    assert_eq!(device.user_id, 1_049_715_920);
    assert_eq!(
        device.platform,
        Some(basecamp_sdk::models::DevicePlatform::Ios)
    );
}

#[tokio::test]
async fn internal_device_reads_a_legacy_row() {
    let server = MockServer::start().await;
    let mut body = device_json();
    body["platform"] = serde_json::Value::Null;
    body["uuid"] = serde_json::Value::Null;
    Mock::given(method("GET"))
        .and(path("/999/internal/devices/1069479901.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let device = account(&server)
        .internal()
        .device(1_069_479_901)
        .await
        .unwrap();
    assert_eq!(device.name, "Annie's iPhone");
    assert!(device.platform.is_none());
    assert!(device.uuid.is_none());
}

#[tokio::test]
async fn internal_update_device_sends_only_the_members_given() {
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path("/999/internal/devices/1069479901.json"))
        .and(body_json(serde_json::json!({"token": "fresh-token"})))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .internal()
        .update_device(
            1_069_479_901,
            &basecamp_sdk::models::UpdateDeviceRequestContent {
                token: Some("fresh-token".into()),
                ..Default::default()
            },
        )
        .await
        .unwrap();
}

#[tokio::test]
async fn internal_delete_device_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/internal/devices/1069479901.json"))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .internal()
        .delete_device(1_069_479_901)
        .await
        .unwrap();
}

#[tokio::test]
async fn internal_create_reply_posts_the_content() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/internal/replies/1069479400.json"))
        .and(body_json(serde_json::json!({"content": "On my way"})))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .internal()
        .create_reply(
            1_069_479_400,
            &basecamp_sdk::models::CreateReplyRequestContent::new("On my way"),
        )
        .await
        .unwrap();
}

#[tokio::test]
async fn internal_create_reply_maps_404_to_not_found() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/internal/replies/1069479400.json"))
        .respond_with(ResponseTemplate::new(404))
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .internal()
        .create_reply(
            1_069_479_400,
            &basecamp_sdk::models::CreateReplyRequestContent::new("On my way"),
        )
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::NotFound);
}

#[tokio::test]
async fn internal_create_device_maps_an_untrusted_client_to_auth() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/internal/devices.json"))
        .respond_with(ResponseTemplate::new(401))
        .mount(&server)
        .await;
    let error = account(&server)
        .internal()
        .create_device(&basecamp_sdk::models::CreateDeviceRequestContent::new(
            "Annie's iPhone",
            "t".into(),
            basecamp_sdk::models::DevicePlatform::Ios,
            "u",
        ))
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::AuthRequired);
    assert_eq!(error.http_status(), Some(401));
}

#[tokio::test]
async fn projects_list_projects_directory_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects/directory.json"))
        .and(wiremock::matchers::query_param("name_filter", "Launch"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .projects()
        .list_projects_directory(
            &basecamp_sdk::services::projects::ListProjectsDirectoryParams {
                name_filter: Some("Launch".to_string()),
                ..Default::default()
            },
        )
        .await
        .unwrap();
}

#[tokio::test]
async fn projects_list_projects_directory_sends_inactive_view() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects/directory.json"))
        .and(wiremock::matchers::query_param("view", "inactive"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([])))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .projects()
        .list_projects_directory(
            &basecamp_sdk::services::projects::ListProjectsDirectoryParams {
                view: Some("inactive".to_string()),
                ..Default::default()
            },
        )
        .await
        .unwrap();
}

/// `list.json` as served: a colored project off all-access, then an uncolored
/// all-access one.
fn assert_project_color_people_and_all_access(projects: &[basecamp_sdk::models::Project]) {
    let [colored, uncolored] = projects else {
        panic!("expected two projects, got {}", projects.len());
    };
    assert_eq!(colored.color.as_deref(), Some("blue"));
    assert_eq!(colored.all_access, Some(false));
    let team = &colored.people.team;
    assert_eq!((team.count, team.sample.len()), (3, 3));
    let annie = &team.sample[0];
    assert_eq!(annie.id, 1_049_715_938);
    assert_eq!(annie.name.expose(), "Annie Bryan");
    assert!(annie.avatar_url.expose().ends_with("/avatar"));
    let debug = format!("{colored:?}");
    assert!(
        !debug.contains("Annie Bryan") && !debug.contains(annie.avatar_url.expose()),
        "Debug must redact the team sample"
    );
    assert_eq!(uncolored.color, None);
    assert_eq!(uncolored.all_access, Some(true));
}

#[tokio::test]
async fn projects_read_color_people_and_all_access() {
    let list: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/projects/list.json")).unwrap();
    let one: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/projects/get.json")).unwrap();
    let server = MockServer::start().await;
    for (route, body) in [
        (
            "/999/home.json",
            serde_json::json!({"projects": &list, "stacks": [], "ordered_root_bucket_ids": []}),
        ),
        ("/999/projects.json", list.clone()),
        ("/999/projects/2085958499.json", one),
    ] {
        Mock::given(method("GET"))
            .and(path(route))
            .respond_with(ResponseTemplate::new(200).set_body_json(body))
            .expect(1)
            .mount(&server)
            .await;
    }
    let account = account(&server);

    let home = account.projects().home().await.unwrap();
    assert_project_color_people_and_all_access(&home.projects);
    let page = account.projects().list(&Default::default()).await.unwrap();
    assert_project_color_people_and_all_access(&page);
    let project = account.projects().get(2_085_958_499).await.unwrap();
    assert_eq!(project.color.as_deref(), Some("blue"));
    assert_eq!(project.all_access, Some(false));
    assert_eq!(project.people.team.count, 3);
}

/// A project without the two optional keys still decodes; one without `people`,
/// which Basecamp always sends, does not.
#[test]
fn project_decodes_without_color_or_all_access_but_not_without_people() {
    let mut body: serde_json::Value =
        serde_json::from_str(include_str!("../../../spec/fixtures/projects/get.json")).unwrap();
    let fields = body.as_object_mut().unwrap();
    for key in ["color", "all_access"] {
        assert!(fields.remove(key).is_some(), "{key}");
    }
    let project: basecamp_sdk::models::Project = serde_json::from_value(body.clone()).unwrap();
    assert_eq!((project.color, project.all_access), (None, None));

    body.as_object_mut().unwrap().remove("people");
    let error = serde_json::from_value::<basecamp_sdk::models::Project>(body).unwrap_err();
    assert!(error.to_string().contains("people"), "{error}");
}

#[tokio::test]
async fn projects_home_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/home.json"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(200).set_body_json(
            serde_json::json!({"projects": [], "stacks": [], "ordered_root_bucket_ids": [300_i64]}),
        ))
        .expect(1)
        .mount(&server)
        .await;
    let home = account(&server).projects().home().await.unwrap();
    assert_eq!(home.ordered_root_bucket_ids, vec![300]);
}

#[tokio::test]
async fn pings_list_ping_autocompletables_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/autocompletables/circles/people.json"))
        .and(wiremock::matchers::query_param("people_only", "true"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(200).set_body_json(serde_json::json!([
            {"type": "person", "value": 400_i64, "name": "Victor Cooper", "avatar_url": "https://example.com/a"},
            {"type": "circle", "value": "circle:500", "name": "Launch crew (3)", "avatar_url": "https://example.com/b"}
        ])))
        .expect(1)
        .mount(&server)
        .await;
    let choices = account(&server)
        .pings()
        .list_ping_autocompletables(
            &basecamp_sdk::services::pings::ListPingAutocompletablesParams {
                people_only: Some(true),
                ..Default::default()
            },
        )
        .await
        .unwrap();
    assert_eq!(choices.len(), 2);
    assert_eq!(choices[0].value, serde_json::json!(400_i64));
    assert_eq!(choices[1].value, serde_json::json!("circle:500"));
}

/// `highlighted` on an upcoming-schedule entry is optional: a server without BC3 #14912 omits it,
/// and the response must still decode, reading it as unknown rather than false.
#[tokio::test]
async fn reports_my_upcoming_schedule_reads_highlighted_when_sent() {
    let server = MockServer::start().await;
    let mut body: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/schedules/upcoming.json"
    ))
    .unwrap();
    body["recurring_schedule_entry_occurrences"][0]
        .as_object_mut()
        .unwrap()
        .remove("highlighted");
    Mock::given(method("GET"))
        .and(path("/999/my/schedules/upcoming.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .expect(1)
        .mount(&server)
        .await;
    let result = account(&server)
        .reports()
        .my_upcoming_schedule("2026-06-01", "2026-06-30", &Default::default())
        .await
        .unwrap();
    assert_eq!(result.schedule_entries[0].highlighted, Some(true));
    assert_eq!(
        result.recurring_schedule_entry_occurrences[0].highlighted,
        None
    );
}

#[tokio::test]
async fn reports_my_upcoming_schedule_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/schedules/upcoming.json"))
        .and(wiremock::matchers::query_param(
            "window_starts_on",
            "2026-12-01",
        ))
        .and(wiremock::matchers::query_param(
            "window_ends_on",
            "2026-12-31",
        ))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(200).set_body_raw(
            include_str!("../../../spec/fixtures/schedules/upcoming.json"),
            "application/json",
        ))
        .expect(1)
        .mount(&server)
        .await;
    let report = account(&server)
        .reports()
        .my_upcoming_schedule("2026-12-01", "2026-12-31", &Default::default())
        .await
        .unwrap();
    // The schedule each entry is filed under, id + title: what tells apart the
    // entries of a project's two schedules.
    let entry = &report.schedule_entries[0];
    assert_eq!(entry.parent.id, 1_069_479_338);
    assert_eq!(entry.parent.title, "Schedule");
    let occurrence = &report.recurring_schedule_entry_occurrences[0];
    assert_eq!(occurrence.parent.title, "Schedule");
}

#[tokio::test]
async fn reports_upcoming_reads_send_time_zone() {
    let server = MockServer::start().await;
    for (route, zone) in [
        ("/999/my/schedules/upcoming.json", "America/Los_Angeles"),
        ("/999/reports/schedules/upcoming.json", "Europe/Berlin"),
    ] {
        Mock::given(method("GET"))
            .and(path(route))
            .and(wiremock::matchers::query_param(
                "window_starts_on",
                "2026-12-01",
            ))
            .and(wiremock::matchers::query_param(
                "window_ends_on",
                "2026-12-31",
            ))
            .and(wiremock::matchers::query_param("time_zone", zone))
            .respond_with(ResponseTemplate::new(200).set_body_raw(
                include_str!("../../../spec/fixtures/schedules/upcoming.json"),
                "application/json",
            ))
            .expect(1)
            .mount(&server)
            .await;
    }
    let account = account(&server);
    let reports = account.reports();
    reports
        .my_upcoming_schedule(
            "2026-12-01",
            "2026-12-31",
            &basecamp_sdk::services::reports::GetMyUpcomingScheduleParams {
                time_zone: Some("America/Los_Angeles".into()),
            },
        )
        .await
        .unwrap();
    reports
        .upcoming(
            "2026-12-01",
            "2026-12-31",
            &basecamp_sdk::services::reports::GetUpcomingScheduleParams {
                time_zone: Some("Europe/Berlin".into()),
            },
        )
        .await
        .unwrap();
}

/// The route's URI fixes `?ungroup=true`. It has to reach the wire as a real query parameter:
/// set as part of the path, `Url::set_path` would encode the `?` as `%3F` and BC3 would read
/// the request as the plain DELETE that archives the group with its to-dos still in it.
#[tokio::test]
async fn todolist_groups_ungroup_sends_its_query_literal_as_a_query_parameter() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/todolists/100/groups/200.json"))
        .and(wiremock::matchers::query_param("ungroup", "true"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .todolist_groups()
        .ungroup_todolist_group(100, 200, &Default::default())
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap();
    let url = &requests[0].url;
    assert_eq!(url.path(), "/999/todolists/100/groups/200.json");
    assert!(
        !url.as_str().contains("%3F"),
        "the literal leaked into the path: {url}"
    );
    assert_eq!(url.query(), Some("ungroup=true"));
}

/// `parent_id` joins the route's literal in one query: a second `?` would leave it inside the
/// `ungroup` value, where BC3 never reads it.
#[tokio::test]
async fn todolist_groups_ungroup_sends_parent_id_beside_the_literal() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/todolists/100/groups/200.json"))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    let params = basecamp_sdk::services::todolist_groups::UngroupTodolistGroupParams {
        parent_id: Some(300),
    };
    account(&server)
        .todolist_groups()
        .ungroup_todolist_group(100, 200, &params)
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap();
    let pairs: Vec<(String, String)> = requests[0]
        .url
        .query_pairs()
        .map(|(k, v)| (k.into_owned(), v.into_owned()))
        .collect();
    assert_eq!(
        pairs,
        vec![
            ("ungroup".to_string(), "true".to_string()),
            ("parent_id".to_string(), "300".to_string())
        ]
    );
}

/// Every service maps a rejected call the same way: the error path per service AGENTS.md
/// asks for, driven through the same call as its happy case.
macro_rules! error_case {
    ($name:ident, $call:expr) => {
        #[tokio::test]
        async fn $name() {
            let server = MockServer::start().await;
            Mock::given(wiremock::matchers::any())
                .respond_with(
                    ResponseTemplate::new(422)
                        .insert_header("x-request-id", "req-422")
                        .set_body_json(serde_json::json!({"error": "Validation failed"})),
                )
                .expect(1)
                .mount(&server)
                .await;
            let error = ($call)(account(&server)).await.unwrap_err();
            assert_eq!(error.code(), basecamp_sdk::ErrorCode::Validation);
            assert_eq!(error.http_status(), Some(422));
            assert_eq!(error.request_id(), Some("req-422"));
            assert!(error.message().contains("Validation failed"), "{}", error.message());
        }
    };
}

error_case!(
    account_account_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.account().account().await }
);

error_case!(
    attachments_create_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .attachments()
            .create(
                "q",
                "application/octet-stream",
                bytes::Bytes::from_static(b"x"),
            )
            .await
    }
);

error_case!(
    lineup_list_lineup_markers_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.lineup().list_lineup_markers().await }
);

error_case!(
    bookmarks_list_my_bookmarks_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .bookmarks()
            .list_my_bookmarks(&Default::default())
            .await
    }
);

error_case!(
    event_feed_create_stream_ticket_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.event_feed().create_stream_ticket().await
    }
);

error_case!(
    boosts_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.boosts().get(100).await }
);

error_case!(
    bubble_ups_delete_bubble_up_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.bubble_ups().delete_bubble_up(100).await
    }
);

error_case!(
    calendars_get_calendar_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.calendars().get_calendar(100).await }
);

error_case!(
    campfires_list_chatbots_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.campfires().list_chatbots(100, 101).await
    }
);

error_case!(
    card_columns_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.card_columns().get(100).await }
);

error_case!(
    card_steps_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.card_steps().get(100).await }
);

error_case!(
    card_tables_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.card_tables().get(100).await }
);

error_case!(
    cards_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.cards().get(100).await }
);

error_case!(
    checkins_reminders_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.checkins().reminders(&Default::default()).await
    }
);

error_case!(
    pings_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.pings().list().await }
);

error_case!(
    pings_matching_ping_groups_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.pings().matching_ping_groups(&[1]).await
    }
);

error_case!(
    embeds_create_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .embeds()
            .create(&basecamp_sdk::generated::types::CreateEmbedRequestContent {
                url: "https://example.com/page".to_string(),
            })
            .await
    }
);

error_case!(
    client_approvals_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .client_approvals()
            .list(100, &Default::default())
            .await
    }
);

error_case!(
    client_correspondences_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .client_correspondences()
            .list(100, &Default::default())
            .await
    }
);

error_case!(
    client_replies_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .client_replies()
            .list(100, 101, &Default::default())
            .await
    }
);

error_case!(
    client_visibility_set_visibility_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .client_visibility()
            .set_visibility(100, &SetClientVisibilityRequestContent::new(true))
            .await
    }
);

error_case!(
    cloud_files_cloud_file_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.cloud_files().cloud_file(100).await }
);

error_case!(
    cloud_files_list_cloud_files_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .cloud_files()
            .list_cloud_files(100, &Default::default())
            .await
    }
);

error_case!(
    comments_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.comments().get(100).await }
);

error_case!(
    documents_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.documents().get(100).await }
);

error_case!(
    doors_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.doors().get(100).await }
);

error_case!(
    drafts_list_my_drafts_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.drafts().list_my_drafts(&Default::default()).await
    }
);

error_case!(
    events_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.events().list(100, &Default::default()).await
    }
);

error_case!(
    everything_everything_completed_cards_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .everything()
            .everything_completed_cards(&Default::default())
            .await
    }
);

error_case!(
    folders_list_folders_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.folders().list_folders().await }
);

error_case!(
    forwards_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.forwards().get(100).await }
);

error_case!(
    gauges_gauge_needle_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.gauges().gauge_needle(100).await }
);

error_case!(
    google_documents_google_document_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.google_documents().google_document(100).await
    }
);

error_case!(
    google_documents_list_google_documents_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .google_documents()
            .list_google_documents(100, &Default::default())
            .await
    }
);

error_case!(
    hill_charts_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.hill_charts().get(100).await }
);

error_case!(
    hill_charts_list_versions_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .hill_charts()
            .list_versions(100, &Default::default())
            .await
    }
);

error_case!(
    hill_charts_get_version_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.hill_charts().get_version(100, 200).await
    }
);

error_case!(
    hill_charts_create_version_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .hill_charts()
            .create_version(100, &CreateHillChartVersionRequestContent::default())
            .await
    }
);

error_case!(
    lineup_delete_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.lineup().delete(100).await }
);

error_case!(
    message_boards_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.message_boards().get(100).await }
);

error_case!(
    message_types_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.message_types().list(100).await }
);

error_case!(
    messages_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.messages().list(100, &Default::default()).await
    }
);

error_case!(
    my_assignments_my_assignments_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.my_assignments().my_assignments().await
    }
);

error_case!(
    my_notes_get_my_note_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.my_notes().get_my_note().await }
);

error_case!(
    my_notifications_my_notifications_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .my_notifications()
            .my_notifications(&Default::default())
            .await
    }
);

error_case!(
    people_list_pingable_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.people().list_pingable().await }
);

error_case!(
    projects_list_recent_projects_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.projects().list_recent_projects().await
    }
);

error_case!(
    recordings_unspotlight_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.recordings().unspotlight(100).await }
);

error_case!(
    reports_progress_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.reports().progress(&Default::default()).await
    }
);

error_case!(
    schedules_get_entry_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.schedules().get_entry(100).await }
);

error_case!(
    search_metadata_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.search().metadata().await }
);

error_case!(
    subscriptions_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.subscriptions().get(100, &Default::default()).await
    }
);

error_case!(
    subtasks_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.subtasks().get(100).await }
);

error_case!(
    templates_get_library_todolists_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.templates().get_library_todolists().await
    }
);

error_case!(
    timeline_project_timeline_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .timeline()
            .project_timeline(100, &Default::default())
            .await
    }
);

error_case!(
    timesheets_for_project_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .timesheets()
            .for_project(100, &Default::default())
            .await
    }
);

error_case!(
    todolist_groups_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .todolist_groups()
            .list(100, &Default::default())
            .await
    }
);

error_case!(
    todolists_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .todolists()
            .get(100, &GetTodolistOrGroupParams::default())
            .await
    }
);

error_case!(
    todos_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account.todos().list(100, &Default::default()).await
    }
);

error_case!(
    todos_list_todoset_todos_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .todos()
            .list_todoset_todos(2, 9, &Default::default())
            .await
    }
);

error_case!(
    todosets_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.todosets().get(100).await }
);

error_case!(
    tools_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.tools().get(100).await }
);

error_case!(
    uploads_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.uploads().get(100).await }
);

error_case!(
    vaults_get_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.vaults().get(100).await }
);

error_case!(
    webhooks_list_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.webhooks().list(100).await }
);

error_case!(
    wormholes_delete_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.wormholes().delete(100, 101).await }
);

error_case!(
    internal_navigation_pings_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .internal()
            .navigation_pings(&Default::default())
            .await
    }
);

error_case!(
    internal_device_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move { account.internal().device(100).await }
);

error_case!(
    todolist_groups_ungroup_todolist_group_maps_a_rejection,
    |account: basecamp_sdk::AccountClient| async move {
        account
            .todolist_groups()
            .ungroup_todolist_group(100, 200, &Default::default())
            .await
    }
);

// The five id-addressed operations SPEC §24 added: one happy path and one error case each.

#[tokio::test]
async fn bookmarks_bookmark_readable_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path("/999/my/bookmarks/BAh7--0a1b.json"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .bookmarks()
        .bookmark_readable("BAh7--0a1b")
        .await
        .unwrap();
}

#[tokio::test]
async fn bookmarks_bookmark_readable_maps_an_error() {
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path("/999/my/bookmarks/BAh7--0a1b.json"))
        .respond_with(
            ResponseTemplate::new(403).set_body_json(serde_json::json!({"error": "Forbidden"})),
        )
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .bookmarks()
        .bookmark_readable("BAh7--0a1b")
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::Forbidden);
}

#[tokio::test]
async fn my_notifications_mark_readable_unread_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/my/unreads/BAh7--9f8e.json"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(200))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .my_notifications()
        .mark_readable_unread("BAh7--9f8e")
        .await
        .unwrap();
}

#[tokio::test]
async fn my_notifications_mark_readable_unread_maps_an_error() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/my/unreads/BAh7--9f8e.json"))
        .respond_with(
            ResponseTemplate::new(403).set_body_json(serde_json::json!({"error": "Forbidden"})),
        )
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .my_notifications()
        .mark_readable_unread("BAh7--9f8e")
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::Forbidden);
}

#[tokio::test]
async fn my_notifications_mark_readable_read_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/my/unreads/BAh7--9f8e.json"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(200))
        .expect(1)
        .mount(&server)
        .await;
    account(&server)
        .my_notifications()
        .mark_readable_read("BAh7--9f8e")
        .await
        .unwrap();
}

#[tokio::test]
async fn my_notifications_mark_readable_read_maps_an_error() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/my/unreads/BAh7--9f8e.json"))
        .respond_with(
            ResponseTemplate::new(403).set_body_json(serde_json::json!({"error": "Forbidden"})),
        )
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .my_notifications()
        .mark_readable_read("BAh7--9f8e")
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::Forbidden);
}

#[tokio::test]
async fn projects_star_bucket_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/buckets/5/stars.json"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).projects().star_bucket(5).await.unwrap();
}

#[tokio::test]
async fn projects_star_bucket_maps_an_error() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/buckets/5/stars.json"))
        .respond_with(
            ResponseTemplate::new(403).set_body_json(serde_json::json!({"error": "Forbidden"})),
        )
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .projects()
        .star_bucket(5)
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::Forbidden);
}

#[tokio::test]
async fn projects_unstar_bucket_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/buckets/5/stars.json"))
        .and(header("Authorization", "Bearer test-token"))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).projects().unstar_bucket(5).await.unwrap();
}

#[tokio::test]
async fn projects_unstar_bucket_maps_an_error() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .and(path("/999/buckets/5/stars.json"))
        .respond_with(
            ResponseTemplate::new(403).set_body_json(serde_json::json!({"error": "Forbidden"})),
        )
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .projects()
        .unstar_bucket(5)
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::Forbidden);
}

/// SPEC §24: a Base64 sgid's `/` arrives as `%2F` inside one segment, and reqwest must put it on
/// the wire as written, neither decoded to `/` nor re-encoded to `%252F`. Read off the request
/// line the mock server received over TCP.
#[tokio::test]
async fn an_encoded_slash_in_a_link_reaches_the_wire_unchanged() {
    let server = MockServer::start().await;
    Mock::given(method("DELETE"))
        .respond_with(ResponseTemplate::new(200))
        .expect(1)
        .mount(&server)
        .await;
    let link = basecamp_sdk::links::UnreadLink::new(format!(
        "{}/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json",
        server.uri()
    ));
    account(&server)
        .my_notifications()
        .mark_readable_read_by_link(&link)
        .await
        .unwrap();
    let received = server.received_requests().await.unwrap();
    assert_eq!(received.len(), 1);
    assert_eq!(
        received[0].url.path(),
        "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
    );
}

#[tokio::test]
async fn projects_join_project_reaches_the_wire() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/buckets/42/admissions.json"))
        .and(header("Authorization", "Bearer test-token"))
        .and(header("Accept", "application/json"))
        .and(header(
            "User-Agent",
            basecamp_sdk::version::default_user_agent().as_str(),
        ))
        .respond_with(ResponseTemplate::new(201))
        .expect(1)
        .mount(&server)
        .await;
    account(&server).projects().join_project(42).await.unwrap();
}

// A person who already has access gets a 302 to the project. No write's redirect
// is followed, so the join surfaces as an api_error carrying 302: the person is on the
// project either way.
#[tokio::test]
async fn projects_join_project_already_on_project_is_a_302_api_error() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/buckets/42/admissions.json"))
        .respond_with(ResponseTemplate::new(302).insert_header("Location", "/999/projects/42"))
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .projects()
        .join_project(42)
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::ApiError);
    assert_eq!(error.http_status(), Some(302));
}

#[tokio::test]
async fn projects_join_project_not_found() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/buckets/999/admissions.json"))
        .respond_with(
            ResponseTemplate::new(404).set_body_json(serde_json::json!({"error": "Not found"})),
        )
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .projects()
        .join_project(999)
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::NotFound);
    assert_eq!(error.http_status(), Some(404));
}

#[tokio::test]
async fn todolist_groups_update_sends_the_color_and_no_unset_name() {
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path("/999/buckets/1/todolists/2/groups/4.json"))
        .respond_with(ResponseTemplate::new(404))
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .todolist_groups()
        .update(
            1,
            2,
            4,
            &basecamp_sdk::models::UpdateTodolistGroupRequestContent::new("green"),
        )
        .await
        .unwrap_err();
    assert_eq!(error.http_status(), Some(404));
    let requests = server.received_requests().await.unwrap();
    let body: serde_json::Value = serde_json::from_slice(&requests[0].body).unwrap();
    assert_eq!(body, serde_json::json!({"color": "green"}));
}

#[tokio::test]
async fn my_notifications_snooze_sends_the_duration() {
    for duration in [5400, 0] {
        let server = MockServer::start().await;
        let snoozed: serde_json::Value = serde_json::from_str(include_str!(
            "../../../spec/fixtures/my_notifications/settings_snoozed.json"
        ))
        .unwrap();
        Mock::given(method("PUT"))
            .and(path("/999/my/notifications/snooze.json"))
            .and(body_json(serde_json::json!({"duration": duration})))
            .respond_with(ResponseTemplate::new(200).set_body_json(snoozed))
            .expect(1)
            .mount(&server)
            .await;
        let request = basecamp_sdk::models::SnoozeMyNotificationsRequestContent::new(duration);
        let settings = account(&server)
            .my_notifications()
            .snooze_my_notifications(&request)
            .await
            .unwrap();
        assert_eq!(settings.state.as_str(), "snoozed");
        assert_eq!(settings.refresh_in, Some(5400));
    }
}

#[tokio::test]
async fn my_notifications_snooze_maps_403_to_forbidden() {
    let server = MockServer::start().await;
    Mock::given(method("PUT"))
        .and(path("/999/my/notifications/snooze.json"))
        .respond_with(ResponseTemplate::new(403))
        .expect(1)
        .mount(&server)
        .await;
    let request = basecamp_sdk::models::SnoozeMyNotificationsRequestContent::new(3600);
    let error = account(&server)
        .my_notifications()
        .snooze_my_notifications(&request)
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::Forbidden);
}

/// The whole attachment, the same while its preview is being made, and
/// `attachable_sgid` alone, the answer before BC3 #15097.
#[tokio::test]
async fn attachments_create_returns_the_attachment() {
    let mut answers = Vec::new();
    for fixture in [
        include_str!("../../../spec/fixtures/attachments/create_full.json"),
        include_str!("../../../spec/fixtures/attachments/create_processing.json"),
        include_str!("../../../spec/fixtures/attachments/create.json"),
    ] {
        let server = MockServer::start().await;
        Mock::given(method("POST"))
            .and(path("/999/attachments.json"))
            .respond_with(ResponseTemplate::new(201).set_body_raw(fixture, "application/json"))
            .expect(1)
            .mount(&server)
            .await;
        answers.push(
            account(&server)
                .attachments()
                .create(
                    "company-logo.png",
                    "image/png",
                    bytes::Bytes::from_static(b"x"),
                )
                .await
                .unwrap(),
        );
    }
    let [logo, video, sparse] = &answers[..] else {
        panic!("expected three answers");
    };

    assert_eq!(logo.id, Some(1_046_628_515));
    assert!(logo.sgid.is_some() && logo.sgid == logo.attachable_sgid);
    assert_eq!(
        logo.key.as_deref(),
        Some("c0ffeec0ffeec0ffeec0ffeec0ffeec0ffeec0ff")
    );
    assert_eq!(logo.content_type.as_deref(), Some("image/png"));
    assert_eq!(logo.previewable, Some(true));
    assert_eq!(logo.processing_preview, None);
    // Spelled 164.0 on the wire.
    assert_eq!((logo.width, logo.height), (Some(164), Some(39)));
    assert_eq!(logo.caption, None);
    assert!(
        logo.preview_url
            .as_deref()
            .unwrap()
            .ends_with("/previews/full")
    );

    assert_eq!(video.processing_preview, Some(true));
    assert_eq!((video.width, video.height), (None, None));

    assert!(sparse.attachable_sgid.is_some());
    assert!(sparse.sgid.is_none() && sparse.previewable.is_none());
}

#[tokio::test]
async fn recordings_list_backlinks_carries_the_text_around_the_link() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/recordings/1/backlinks.json"))
        .respond_with(ResponseTemplate::new(200).set_body_raw(
            include_str!("../../../spec/fixtures/recordings/backlinks.json"),
            "application/json",
        ))
        .expect(1)
        .mount(&server)
        .await;
    let backlinks = account(&server)
        .recordings()
        .list_backlinks(1)
        .await
        .unwrap();
    assert_eq!(
        backlinks[0].excerpt_highlight.as_deref(),
        Some("Research findings")
    );
    assert!(backlinks[0].referenced_at.is_some() && backlinks[0].ping_title.is_none());
    assert_eq!(backlinks[1].excerpt, None);
    assert_eq!(backlinks[1].ping_title.as_deref(), Some("Annie B."));
}

#[tokio::test]
async fn my_notifications_my_unreads_lists_what_is_unread() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/unreads.json"))
        .respond_with(ResponseTemplate::new(200).set_body_raw(
            include_str!("../../../spec/fixtures/my_notifications/unreads.json"),
            "application/json",
        ))
        .expect(1)
        .mount(&server)
        .await;
    let unreads = account(&server)
        .my_notifications()
        .my_unreads()
        .await
        .unwrap();
    let sections: Vec<_> = unreads
        .iter()
        .map(|unread| unread.section.as_str())
        .collect();
    assert_eq!(sections, ["inbox", "pings"]);
}

#[tokio::test]
async fn recordings_list_backlinks_not_found() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/recordings/2/backlinks.json"))
        .respond_with(ResponseTemplate::new(404))
        .mount(&server)
        .await;
    let error = account(&server)
        .recordings()
        .list_backlinks(2)
        .await
        .unwrap_err();
    assert_eq!(error.code(), basecamp_sdk::ErrorCode::NotFound);
}

#[tokio::test]
async fn internal_time_zone_suggestion_is_none_when_there_is_none() {
    let server = MockServer::start().await;
    let suggestion: serde_json::Value = serde_json::from_str(include_str!(
        "../../../spec/fixtures/my/time_zone_suggestion.json"
    ))
    .unwrap();
    for (zone, answer) in [
        (
            "Europe/London",
            ResponseTemplate::new(200).set_body_json(&suggestion),
        ),
        ("Etc/UTC", ResponseTemplate::new(204)),
    ] {
        Mock::given(method("GET"))
            .and(path("/999/my/time_zone_suggestion.json"))
            .and(wiremock::matchers::query_param(
                "device_time_zone_name",
                zone,
            ))
            .respond_with(answer)
            .expect(1)
            .mount(&server)
            .await;
    }
    let account = account(&server);

    let some = account
        .internal()
        .time_zone_suggestion("Europe/London")
        .await
        .unwrap()
        .unwrap();
    assert_eq!(some.time_zone_name, "London");
    assert_eq!(some.difference, Some(3600));
    assert!(
        account
            .internal()
            .time_zone_suggestion("Etc/UTC")
            .await
            .unwrap()
            .is_none()
    );
}
