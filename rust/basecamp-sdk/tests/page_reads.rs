//! SPEC §8 single-page reads: the page siblings of Link-paginated reads, from the
//! `page-read` cases of `conformance/tests/pagination.json`.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod support;

use basecamp_sdk::ErrorCode;
use basecamp_sdk::services::projects::ListProjectsParams;
use basecamp_sdk::services::recordings::ListRecordingsParams;
use basecamp_sdk::services::reports::GetPersonProgressParams;
use basecamp_sdk::services::search::SearchParams;
use serde_json::json;
use support::{HookLog, account, project};
use wiremock::matchers::{method, path, query_param};
use wiremock::{Mock, MockServer, ResponseTemplate};

fn projects(ids: &[i64], link: Option<&str>, total: Option<&str>) -> ResponseTemplate {
    let body: Vec<_> = ids.iter().map(|id| project(*id)).collect();
    with_headers(ResponseTemplate::new(200).set_body_json(body), link, total)
}

fn progress(ids: &[i64], link: Option<&str>, total: Option<&str>) -> ResponseTemplate {
    let events: Vec<_> = ids
        .iter()
        .map(|id| json!({"id": id, "kind": "todo_created", "created_at": "2025-01-01T00:00:00Z"}))
        .collect();
    let body = json!({"person": {"id": 45678, "name": "Test"}, "events": events});
    with_headers(ResponseTemplate::new(200).set_body_json(body), link, total)
}

fn with_headers(
    mut template: ResponseTemplate,
    link: Option<&str>,
    total: Option<&str>,
) -> ResponseTemplate {
    if let Some(link) = link {
        template = template.insert_header("Link", link);
    }
    if let Some(total) = total {
        template = template.insert_header("X-Total-Count", total);
    }
    template
}

#[tokio::test]
async fn a_page_read_sends_one_request_and_hands_back_the_continuation() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects.json"))
        .respond_with(projects(
            &[1, 2],
            Some("</999/projects.json?page=2>; rel=\"next\""),
            Some("75"),
        ))
        .expect(1)
        .mount(&server)
        .await;
    let page = account(&server)
        .projects()
        .list_page(&ListProjectsParams::default(), None)
        .await
        .unwrap();
    assert_eq!(
        page.items.iter().map(|p| p.id).collect::<Vec<_>>(),
        vec![1, 2]
    );
    assert!(page.has_next());
    assert_eq!(
        page.next.as_deref(),
        Some(format!("{}/999/projects.json?page=2", server.uri()).as_str())
    );
    assert_eq!(page.total_count, Some(75));
    assert_eq!(page.into_iter().count(), 2);
}

#[tokio::test]
async fn an_empty_continuation_reads_the_first_page() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects.json"))
        .and(query_param("status", "archived"))
        .respond_with(projects(&[1], None, None))
        .expect(1)
        .mount(&server)
        .await;
    let params = ListProjectsParams {
        status: Some("archived".into()),
        ..Default::default()
    };
    let page = account(&server)
        .projects()
        .list_page(&params, Some(""))
        .await
        .unwrap();
    assert_eq!(page.items.len(), 1);
}

#[tokio::test]
async fn the_last_page_has_no_continuation_and_an_absent_total_is_none() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects.json"))
        .respond_with(projects(&[1], None, None))
        .expect(1)
        .mount(&server)
        .await;
    let page = account(&server)
        .projects()
        .list_page(&ListProjectsParams::default(), None)
        .await
        .unwrap();
    assert_eq!(page.items.len(), 1);
    assert!(!page.has_next());
    assert_eq!(page.next, None);
    assert_eq!(page.total_count, None);
}

#[tokio::test]
async fn following_a_continuation_sends_exactly_one_request_to_it() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects.json"))
        .and(query_param("page", "2"))
        .respond_with(projects(&[3], None, None))
        .mount(&server)
        .await;
    Mock::given(method("GET"))
        .and(path("/999/projects.json"))
        .respond_with(projects(
            &[1, 2],
            Some("</999/projects.json?page=2&x=y>; rel=\"next\""),
            None,
        ))
        .mount(&server)
        .await;
    let client = account(&server);
    let first = client
        .projects()
        .list_page(&ListProjectsParams::default(), None)
        .await
        .unwrap();
    // The continuation round-trips as a plain string, and the parameters are ignored once
    // one is given: the request is the continuation, verbatim.
    let stored: String = first.next.clone().unwrap();
    let params = ListProjectsParams {
        status: Some("trashed".into()),
        page: Some(7),
    };
    let second = client
        .projects()
        .list_page(&params, Some(&stored))
        .await
        .unwrap();
    assert_eq!(
        second.items.iter().map(|p| p.id).collect::<Vec<_>>(),
        vec![3]
    );
    assert!(!second.has_next());
    let requests = server.received_requests().await.unwrap();
    assert_eq!(requests.len(), 2);
    assert_eq!(requests[1].url.path(), "/999/projects.json");
    assert_eq!(requests[1].url.query(), Some("page=2&x=y"));
}

/// SPEC §8 step 2c: a continuation on the configured origin is followed only on the path
/// this call's path parameters build, so one saved from another list is not read as this one.
#[tokio::test]
async fn a_continuation_for_another_path_is_refused_before_any_request() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .respond_with(projects(&[1], None, None))
        .expect(0)
        .mount(&server)
        .await;
    let client = account(&server);
    let origin = server.uri();
    for continuation in [
        format!("{origin}/999/people.json?page=2"),
        format!("{origin}/1000/projects.json?page=2"),
        format!("{origin}/999/projects.json/x?page=2"),
    ] {
        let error = client
            .projects()
            .list_page(&ListProjectsParams::default(), Some(&continuation))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{continuation}");
        assert!(error.message().contains("another list"), "{error}");
    }
}

/// SPEC §8 steps 1 and 2d: a walk-required query parameter is needed only for the first
/// page, since a continuation carries the query.
#[tokio::test]
async fn a_continuation_needs_no_walk_required_query_argument() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/search.json"))
        .and(query_param("q", "hello"))
        .and(query_param("page", "2"))
        .respond_with(ResponseTemplate::new(200).set_body_json(json!([])))
        .expect(1)
        .mount(&server)
        .await;
    let client = account(&server);
    let continuation = format!("{}/999/search.json?q=hello&page=2", server.uri());
    client
        .search()
        .search_page(None, &SearchParams::default(), Some(&continuation))
        .await
        .unwrap();

    let error = client
        .search()
        .search_page(None, &SearchParams::default(), None)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(
        error
            .message()
            .contains("q is required unless a continuation is given"),
        "{error}"
    );
    let error = client
        .recordings()
        .list_page(None, &ListRecordingsParams::default(), Some(""))
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
}

#[tokio::test]
async fn a_cross_origin_next_link_is_refused() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects.json"))
        .respond_with(projects(
            &[1],
            Some("<https://evil.example.com/999/projects.json?page=2>; rel=\"next\""),
            None,
        ))
        .expect(1)
        .mount(&server)
        .await;
    let error = account(&server)
        .projects()
        .list_page(&ListProjectsParams::default(), None)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(error.message().contains("different origin"), "{error}");
}

#[tokio::test]
async fn a_cross_origin_continuation_is_refused_before_any_request() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .respond_with(projects(&[1], None, None))
        .expect(0)
        .mount(&server)
        .await;
    let error = account(&server)
        .projects()
        .list_page(
            &ListProjectsParams::default(),
            Some("https://evil.example.com/999/projects.json?page=2"),
        )
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
}

/// The input only the continuation check refuses: plain-HTTP localhost passes the
/// HTTPS-or-localhost guard, so this rests on step 2's origin check against `base_url`, which
/// runs before the operation starts — no hook fires, nothing is sent, and the refusal names
/// the continuation. Without that check the request would get as far as the transport's
/// own same-origin guard, inside the operation, and fail there with another message.
#[tokio::test]
async fn a_continuation_on_another_localhost_origin_is_refused_before_any_request() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .respond_with(projects(&[1], None, None))
        .expect(0)
        .mount(&server)
        .await;
    let log = std::sync::Arc::new(HookLog::default());
    let client =
        basecamp_sdk::Client::builder(basecamp_sdk::Config::default().with_base_url(server.uri()))
            .access_token("t")
            .hooks(log.clone())
            .build()
            .unwrap()
            .for_account("999");
    let error = client
        .projects()
        .list_page(
            &ListProjectsParams::default(),
            Some("http://localhost:1/999/projects.json?page=2"),
        )
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(error.message().contains("continuation"), "{error}");
    assert!(log.lines().is_empty(), "{:?}", log.lines());
    assert!(server.received_requests().await.unwrap().is_empty());
}

/// `+3` is the input that tells the page read's strict `X-Total-Count` parse from the walk's
/// lenient one (Rust's integer parse accepts a leading `+`), so it pins which one is wired.
#[tokio::test]
async fn a_signed_total_count_is_none_on_a_page_read() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects.json"))
        .respond_with(projects(&[1], None, Some("+3")))
        .expect(1)
        .mount(&server)
        .await;
    let page = account(&server)
        .projects()
        .list_page(&ListProjectsParams::default(), None)
        .await
        .unwrap();
    assert_eq!(page.total_count, None);
}

#[tokio::test]
async fn a_page_that_is_not_positive_is_not_sent() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects.json"))
        .respond_with(projects(&[1], None, None))
        .expect(4)
        .mount(&server)
        .await;
    let client = account(&server);
    for page in [0, -1] {
        let params = ListProjectsParams {
            page: Some(page),
            ..Default::default()
        };
        client.projects().list_page(&params, None).await.unwrap();
        client.projects().list(&params).await.unwrap();
    }
    for request in server.received_requests().await.unwrap() {
        assert_eq!(request.url.query(), None, "{}", request.url);
    }
}

#[tokio::test]
async fn a_relative_or_hostless_continuation_is_refused_before_any_request() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .respond_with(projects(&[1], None, None))
        .expect(0)
        .mount(&server)
        .await;
    let client = account(&server);
    for continuation in [
        "/999/projects.json?page=2",
        "mailto:someone@example.com",
        "not a url",
    ] {
        let error = client
            .projects()
            .list_page(&ListProjectsParams::default(), Some(continuation))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{continuation}");
    }
}

#[tokio::test]
async fn the_walk_is_unchanged_beside_its_sibling() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/projects.json"))
        .respond_with(projects(
            &[1],
            Some("</999/projects/next.json>; rel=\"next\""),
            Some("2"),
        ))
        .mount(&server)
        .await;
    Mock::given(method("GET"))
        .and(path("/999/projects/next.json"))
        .respond_with(projects(&[2], None, None))
        .mount(&server)
        .await;
    let client = account(&server);
    let first = client
        .projects()
        .list(&ListProjectsParams::default())
        .await
        .unwrap();
    let all = client.collect_all(first, None).await.unwrap();
    assert_eq!(
        all.items.iter().map(|p| p.id).collect::<Vec<_>>(),
        vec![1, 2]
    );
    assert_eq!(all.meta.total_count, 2);
}

#[tokio::test]
async fn a_wrapped_page_read_returns_the_envelope_with_one_page_of_items() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/reports/users/progress/45678.json"))
        .respond_with(progress(
            &[1, 2],
            Some("</999/reports/users/progress/45678.json?page=2>; rel=\"next\""),
            Some("3"),
        ))
        .expect(1)
        .mount(&server)
        .await;
    let page = account(&server)
        .reports()
        .person_progress_page(45678, &GetPersonProgressParams::default(), None)
        .await
        .unwrap();
    assert_eq!(page.person.id, 45678);
    assert_eq!(page.events.items.len(), 2);
    assert_eq!(page.events.total_count, Some(3));
    assert_eq!(
        page.events.next.as_deref(),
        Some(
            format!(
                "{}/999/reports/users/progress/45678.json?page=2",
                server.uri()
            )
            .as_str()
        )
    );
}

#[tokio::test]
async fn a_wrapped_page_read_follows_its_continuation_to_the_last_page() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/reports/users/progress/45678.json"))
        .and(query_param("page", "2"))
        .respond_with(progress(&[3], None, None))
        .expect(1)
        .mount(&server)
        .await;
    let client = account(&server);
    let continuation = format!(
        "{}/999/reports/users/progress/45678.json?page=2",
        server.uri()
    );
    let page = client
        .reports()
        .person_progress_page(
            45678,
            &GetPersonProgressParams::default(),
            Some(&continuation),
        )
        .await
        .unwrap();
    assert_eq!(page.person.id, 45678);
    assert_eq!(page.events.items.len(), 1);
    assert!(!page.events.has_next());
    assert_eq!(page.events.total_count, None);
}

#[tokio::test]
async fn a_wrapped_page_read_refuses_a_cross_origin_link_and_continuation() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/reports/users/progress/45678.json"))
        .respond_with(progress(
            &[1],
            Some("<https://evil.example.com/999/reports/users/progress/45678.json?page=2>; rel=\"next\""),
            None,
        ))
        .expect(1)
        .mount(&server)
        .await;
    let client = account(&server);
    let error = client
        .reports()
        .person_progress_page(45678, &GetPersonProgressParams::default(), None)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    let error = client
        .reports()
        .person_progress_page(
            45678,
            &GetPersonProgressParams::default(),
            Some("https://evil.example.com/999/reports/users/progress/45678.json?page=2"),
        )
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    let error = client
        .reports()
        .person_progress_page(
            45678,
            &GetPersonProgressParams::default(),
            Some("/999/reports/users/progress/45678.json?page=2"),
        )
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
}

#[tokio::test]
async fn a_followed_continuation_reports_as_the_walking_operation() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/reports/users/progress/45678.json"))
        .respond_with(progress(&[3], None, None))
        .expect(1)
        .mount(&server)
        .await;
    let log = std::sync::Arc::new(HookLog::default());
    let client =
        basecamp_sdk::Client::builder(basecamp_sdk::Config::default().with_base_url(server.uri()))
            .access_token("t")
            .hooks(log.clone())
            .build()
            .unwrap()
            .for_account("999");
    let continuation = format!(
        "{}/999/reports/users/progress/45678.json?page=2",
        server.uri()
    );
    client
        .reports()
        .person_progress_page(
            45678,
            &GetPersonProgressParams::default(),
            Some(&continuation),
        )
        .await
        .unwrap();
    let lines = log.lines();
    assert!(
        lines[0].starts_with("op start GetPersonProgress "),
        "{lines:?}"
    );
    assert_eq!(lines.last().unwrap(), "op end GetPersonProgress ok=true");
}
