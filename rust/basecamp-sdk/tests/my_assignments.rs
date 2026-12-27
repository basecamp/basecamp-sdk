//! The by-project, assigned-to-others and paged completed assignment lists: the cursor a
//! `Link` carries goes back as it came, a project that repeats stays repeated, and the
//! paged completed list asks for page 1.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod support;

use basecamp_sdk::ErrorCode;
use basecamp_sdk::models::RecordingType;
use basecamp_sdk::services::my_assignments::ListMyCompletedAssigningsParams;
use serde_json::{Value, json};
use support::account;
use wiremock::matchers::{method, path};
use wiremock::{Mock, MockServer, Request, ResponseTemplate};

const BY_PROJECT: &str = include_str!("../../../spec/fixtures/my_assignments/by_project.json");
const NEXT_PAGE: &str =
    include_str!("../../../spec/fixtures/my_assignments/by_project_next_page.json");
const OVERDUE: &str = include_str!("../../../spec/fixtures/my_assignments/overdue_assignings.json");
const BY_PROJECT_CARDS: &str =
    include_str!("../../../spec/fixtures/my_assignments/by_project_cards.json");
const ASSIGNINGS_CARDS: &str =
    include_str!("../../../spec/fixtures/my_assignments/assignings_by_project_cards.json");
const OVERDUE_STEPS: &str =
    include_str!("../../../spec/fixtures/my_assignments/overdue_assignings_steps.json");

/// A cursor with the escaped characters a decode and a rebuild would change.
const CURSOR: &str = "eyJwYWdlIjoyfQ%2B%2F%3D%3D";

fn fixture(raw: &str) -> Value {
    serde_json::from_str(raw).unwrap()
}

/// Answers `at`'s first request with `first` and a next link, and that link with `second`.
async fn two_pages(
    at: &'static str,
    page: &'static str,
    first: Value,
    second: Value,
) -> MockServer {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path(at))
        .respond_with(move |request: &Request| {
            if request.url.query() == Some(format!("page={page}").as_str()) {
                ResponseTemplate::new(200).set_body_json(&second)
            } else {
                ResponseTemplate::new(200)
                    .insert_header("Link", format!("<{at}?page={page}>; rel=\"next\""))
                    .set_body_json(&first)
            }
        })
        .mount(&server)
        .await;
    server
}

async fn queries(server: &MockServer) -> Vec<String> {
    server
        .received_requests()
        .await
        .unwrap()
        .iter()
        .map(|request| request.url.query().unwrap_or_default().to_string())
        .collect()
}

#[tokio::test]
async fn by_project_lists_follow_the_cursor_and_keep_a_project_that_repeats() {
    for (at, assigned_to_others) in [
        ("/999/my/assignments/buckets.json", false),
        ("/999/my/assignings/buckets.json", true),
    ] {
        let server = two_pages(at, CURSOR, fixture(BY_PROJECT), fixture(NEXT_PAGE)).await;
        let client = account(&server);
        let service = client.my_assignments();
        let projects = if assigned_to_others {
            let first = service.list_my_assignings_by_project().await.unwrap();
            client.collect_all(first, None).await.unwrap()
        } else {
            let first = service.list_my_assignments_by_project().await.unwrap();
            client.collect_all(first, None).await.unwrap()
        };
        assert_eq!(
            projects.items.iter().map(|p| p.id).collect::<Vec<_>>(),
            [2_085_958_504, 2_085_958_503, 2_085_958_503]
        );
        assert!(projects.items[0].starred);
        let list = &projects.items[0].lists[0];
        assert_eq!(list.r#type, RecordingType::Todolist);
        assert_eq!(list.title, "Marketing Campaign: TV Ad");
        assert_eq!(list.assignments[0].id, 1_069_479_804);
        assert_eq!(projects.items[2].lists[0].assignments[0].id, 1_069_479_712);
        assert_eq!(queries(&server).await, ["", &format!("page={CURSOR}")]);
    }
}

#[tokio::test]
async fn by_project_page_reads_one_page_and_follows_its_continuation() {
    let at = "/999/my/assignments/buckets.json";
    let server = two_pages(at, CURSOR, fixture(BY_PROJECT), fixture(NEXT_PAGE)).await;
    let client = account(&server);
    let service = client.my_assignments();
    let first = service
        .list_my_assignments_by_project_page(None)
        .await
        .unwrap();
    assert_eq!(first.items.len(), 2);
    assert_eq!(first.total_count, None);
    let last = service
        .list_my_assignments_by_project_page(first.next.as_deref())
        .await
        .unwrap();
    assert_eq!(last.items.len(), 1);
    assert!(!last.has_next());
    assert_eq!(queries(&server).await, ["", &format!("page={CURSOR}")]);
}

fn assignment(id: i64) -> Value {
    json!({
        "id": id,
        "app_url": format!("https://3.basecamp.com/999/buckets/2/todos/{id}"),
        "content": "Task",
        "starts_on": null,
        "due_on": null,
        "bucket": {"id": 2, "name": "Project", "app_url": "https://3.basecamp.com/999/projects/2"},
        "completed": false,
        "type": "todo",
        "assignees": [],
        "comments_count": 0,
        "has_description": false,
        "parent": {"id": 20, "title": "List", "app_url": "https://3.basecamp.com/999/buckets/2/todolists/20"},
        "children": []
    })
}

#[tokio::test]
async fn overdue_assignings_follow_the_cursor() {
    let at = "/999/my/assignings/overdue.json";
    let server = two_pages(at, CURSOR, fixture(OVERDUE), json!([assignment(2)])).await;
    let client = account(&server);
    let first = client
        .my_assignments()
        .list_my_overdue_assignings()
        .await
        .unwrap();
    let overdue = client.collect_all(first, None).await.unwrap();
    assert_eq!(
        overdue.items.iter().map(|a| a.id).collect::<Vec<_>>(),
        [1_069_479_801, 2]
    );
    assert_eq!(queries(&server).await, ["", &format!("page={CURSOR}")]);
}

#[tokio::test]
async fn completed_assignings_send_no_page_unless_asked() {
    let at = "/999/my/assignings/completed.json";
    let server = two_pages(at, "2", json!([assignment(1)]), json!([assignment(2)])).await;
    let client = account(&server);
    let service = client.my_assignments();
    let first = service
        .list_my_completed_assignings(&Default::default())
        .await
        .unwrap();
    assert_eq!(
        client.collect_all(first, None).await.unwrap().items.len(),
        2
    );
    let pinned = service
        .list_my_completed_assignings(&ListMyCompletedAssigningsParams { page: Some(2) })
        .await
        .unwrap();
    assert_eq!(pinned[0].id, 2);
    assert_eq!(queries(&server).await, ["", "page=2", "page=2"]);
}

/// Without a page Basecamp answers the whole list; `page=1` is what makes it page.
#[tokio::test]
async fn completed_assignments_ask_for_page_one() {
    let at = "/999/my/assignments/completed.json";
    let server = two_pages(at, "2", json!([assignment(1)]), json!([assignment(2)])).await;
    let client = account(&server);
    let service = client.my_assignments();
    service.my_completed_assignments().await.unwrap();
    let first = service.list_my_completed_assignments().await.unwrap();
    assert_eq!(
        client.collect_all(first, None).await.unwrap().items.len(),
        2
    );
    let page = service
        .list_my_completed_assignments_page(None)
        .await
        .unwrap();
    service
        .list_my_completed_assignments_page(page.next.as_deref())
        .await
        .unwrap();
    assert_eq!(
        queries(&server).await,
        ["", "page=1", "page=2", "page=1", "page=2"]
    );
}

#[tokio::test]
async fn by_project_maps_403() {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path("/999/my/assignments/buckets.json"))
        .respond_with(ResponseTemplate::new(403))
        .mount(&server)
        .await;
    let error = account(&server)
        .my_assignments()
        .list_my_assignments_by_project()
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Forbidden);
}

async fn one_page(at: &'static str, body: Value) -> MockServer {
    let server = MockServer::start().await;
    Mock::given(method("GET"))
        .and(path(at))
        .respond_with(ResponseTemplate::new(200).set_body_json(body))
        .mount(&server)
        .await;
    server
}

/// Cards and steps as bc3's shared assignable view sends them: the card table lists keep
/// their types, an on hold section keeps its own id with its column's URL, a step rides in
/// its card's or to-do's children, and a card listed only for its step can have no assignees.
#[tokio::test]
async fn by_project_lists_decode_cards_and_steps() {
    let server = one_page(
        "/999/my/assignments/buckets.json",
        fixture(BY_PROJECT_CARDS),
    )
    .await;
    let client = account(&server);
    let mine = client
        .my_assignments()
        .list_my_assignments_by_project()
        .await
        .unwrap();
    let lists = &mine[0].lists;
    assert_eq!(
        lists.iter().map(|l| l.r#type.clone()).collect::<Vec<_>>(),
        [
            RecordingType::KanbanTriage,
            RecordingType::KanbanColumn,
            RecordingType::KanbanOnHold,
            RecordingType::Todoset,
            RecordingType::Todolist,
        ]
    );
    let (column, on_hold) = (&lists[1], &lists[2]);
    assert_ne!(on_hold.id, column.id);
    assert_eq!(on_hold.app_url, column.app_url);
    assert_eq!(
        on_hold.assignments[0].parent.id,
        on_hold.id
    );

    let card = &column.assignments[0];
    assert_eq!(card.r#type, "card");
    let step = &card.children[0];
    assert_eq!(step.r#type, "step");
    assert_eq!(step.parent.id, card.id);
    assert_eq!(step.due_on.as_ref().unwrap().to_string(), "2026-12-16");
    assert_eq!(
        step.app_url,
        format!(
            "{}#__recording_1069480922",
            card.app_url
        )
    );

    let todo = &lists[4].assignments[0];
    let todo_step = &todo.children[0];
    assert_eq!(todo_step.r#type, "step");
    assert_ne!(
        todo.assignees[0].id,
        todo_step.assignees[0].id
    );

    let server = one_page("/999/my/assignings/buckets.json", fixture(ASSIGNINGS_CARDS)).await;
    let client = account(&server);
    let assigned = client
        .my_assignments()
        .list_my_assignings_by_project()
        .await
        .unwrap();
    let lists = &assigned[0].lists;
    assert_eq!(lists[0].r#type, RecordingType::KanbanNotNowColumn);
    let unassigned = &lists[1].assignments[0];
    assert_eq!(unassigned.assignees.len(), 0);
    assert_eq!(
        unassigned.children[0].r#type,
        "step"
    );

    let server = one_page("/999/my/assignings/overdue.json", fixture(OVERDUE_STEPS)).await;
    let client = account(&server);
    let overdue = client
        .my_assignments()
        .list_my_overdue_assignings()
        .await
        .unwrap();
    assert_eq!(
        overdue
            .iter()
            .map(|a| a.r#type.as_str())
            .collect::<Vec<_>>(),
        ["step", "card"]
    );
    assert_eq!(overdue[0].parent.id, 1_069_480_921);
    assert!(overdue[0].children.is_empty());
}
