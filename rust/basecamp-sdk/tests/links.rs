//! SPEC §24: link siblings send their operation to the server-provided link verbatim, through
//! the operation's own request path, and refuse a link that fails validation before anything
//! is sent or any hook fires.

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fmt::Write as _;
use std::sync::Arc;

use basecamp_sdk::links::{
    BookmarkLink, BubbleUpLink, Link, LinkKind, StarLink, SubscriptionLink, SubtaskCompletionLink,
    TodoCompletionLink, UnreadLink,
};
use basecamp_sdk::models::{
    CreateBubbleUpRequestContent, Folder, Notification, Recording, UpdateSubscriptionRequestContent,
};
use basecamp_sdk::{AccountClient, Client, Config, ErrorCode};
use support::{Answer, HookLog, Scripted};

const API: &str = "https://3.basecampapi.com";

fn account(script: &Arc<Scripted>, hooks: &Arc<HookLog>) -> AccountClient {
    Client::builder(Config::default().with_base_url(API))
        .access_token("test-token")
        .http_client(script.clone())
        .hooks(SharedHooks(hooks.clone()))
        .build()
        .unwrap()
        .for_account("999")
}

/// The test keeps the log; the client holds a handle on it.
struct SharedHooks(Arc<HookLog>);

impl basecamp_sdk::Hooks for SharedHooks {
    fn on_operation_start(&self, info: &basecamp_sdk::hooks::OperationInfo) {
        self.0.on_operation_start(info);
    }
    fn on_operation_end(
        &self,
        info: &basecamp_sdk::hooks::OperationInfo,
        result: &basecamp_sdk::hooks::OperationResult<'_>,
    ) {
        self.0.on_operation_end(info, result);
    }
    fn on_request_start(&self, info: &basecamp_sdk::hooks::RequestInfo) {
        self.0.on_request_start(info);
    }
    fn on_request_end(
        &self,
        info: &basecamp_sdk::hooks::RequestInfo,
        result: &basecamp_sdk::hooks::RequestResult<'_>,
    ) {
        self.0.on_request_end(info, result);
    }
    fn on_retry(
        &self,
        info: &basecamp_sdk::hooks::RequestInfo,
        next: u32,
        error: &basecamp_sdk::Error,
        delay: std::time::Duration,
    ) {
        self.0.on_retry(info, next, error, delay);
    }
}

fn setup(answers: Vec<Answer>) -> (Arc<Scripted>, Arc<HookLog>, AccountClient) {
    let script = Scripted::new(answers);
    let hooks = Arc::new(HookLog::default());
    let account = account(&script, &hooks);
    (script, hooks, account)
}

/// Method, URL and JSON body (if any) of every request sent.
fn sent(script: &Scripted) -> Vec<(String, String, Option<serde_json::Value>)> {
    script
        .sent
        .lock()
        .unwrap()
        .iter()
        .map(|request| {
            (
                request.method().to_string(),
                request.uri().to_string(),
                (!request.body().is_empty())
                    .then(|| serde_json::from_slice(request.body()).unwrap()),
            )
        })
        .collect()
}

fn one_operation(hooks: &HookLog, operation: &str) {
    let lines = hooks.lines();
    assert_eq!(
        lines.first().map(String::as_str),
        Some(format!("op start {operation} project=None resource=None").as_str()),
        "{lines:?}"
    );
    assert_eq!(
        lines.last().map(String::as_str),
        Some(format!("op end {operation} ok=true").as_str()),
        "{lines:?}"
    );
}

#[tokio::test]
async fn a_bookmark_link_reads_and_decodes_through_get_bookmark() {
    let (script, hooks, account) = setup(vec![Answer::Status(
        200,
        vec![("Content-Type", "application/json")],
        r#"{"bookmarked": true}"#,
    )]);
    let link = BookmarkLink::new(format!(
        "{API}/999/my/bookmarks/BAh7BkkiCGdpZAY6BkVU--0a1b2c.json"
    ));
    let answer = account
        .bookmarks()
        .get_bookmark_by_link(&link)
        .await
        .unwrap();
    assert!(answer.bookmarked);
    assert_eq!(
        sent(&script),
        vec![("GET".into(), link.as_str().to_string(), None)]
    );
    one_operation(&hooks, "GetBookmark");
}

#[tokio::test]
async fn a_bookmark_link_puts_through_bookmark_readable() {
    let (script, hooks, account) = setup(vec![Answer::Status(204, vec![], "")]);
    let link = BookmarkLink::new(format!("{API}/999/my/bookmarks/BAh7--0a1b2c"));
    account
        .bookmarks()
        .bookmark_readable_by_link(&link)
        .await
        .unwrap();
    assert_eq!(sent(&script), vec![("PUT".into(), link.to_string(), None)]);
    one_operation(&hooks, "BookmarkReadable");
}

#[tokio::test]
async fn an_unread_link_posts_through_mark_readable_unread() {
    let (script, hooks, account) = setup(vec![Answer::Status(200, vec![], "")]);
    let link = UnreadLink::new(format!("{API}/999/my/unreads/BAh7--9f8e.json"));
    account
        .my_notifications()
        .mark_readable_unread_by_link(&link)
        .await
        .unwrap();
    assert_eq!(sent(&script), vec![("POST".into(), link.to_string(), None)]);
    one_operation(&hooks, "MarkReadableUnread");
}

#[tokio::test]
async fn a_bubble_up_link_reads_and_decodes_through_get_bubble_up() {
    let (script, hooks, account) = setup(vec![Answer::Status(
        200,
        vec![("Content-Type", "application/json")],
        r#"{"bubbled": true, "bubble_up_at": null}"#,
    )]);
    let link = BubbleUpLink::new(format!("{API}/999/buckets/5/recordings/42/bubble_up.json"));
    let status = account
        .bubble_ups()
        .get_bubble_up_by_link(&link)
        .await
        .unwrap();
    assert!(status.bubbled);
    assert_eq!(status.bubble_up_at, None);
    assert_eq!(
        sent(&script),
        vec![("GET".into(), link.as_str().to_string(), None)]
    );
    one_operation(&hooks, "GetBubbleUp");
}

#[tokio::test]
async fn a_bubble_up_link_posts_the_operations_body() {
    let (script, hooks, account) = setup(vec![Answer::Status(204, vec![], "")]);
    let link = BubbleUpLink::new(format!("{API}/999/my/readings/77/bubble_up.json"));
    let body = CreateBubbleUpRequestContent {
        at: Some("tomorrow".into()),
    };
    account
        .bubble_ups()
        .create_bubble_up_by_link(&link, &body)
        .await
        .unwrap();
    assert_eq!(
        sent(&script),
        vec![(
            "POST".into(),
            link.to_string(),
            Some(serde_json::json!({"at": "tomorrow"}))
        )]
    );
    one_operation(&hooks, "CreateBubbleUp");
}

#[tokio::test]
async fn a_star_link_posts_through_star_bucket() {
    let (script, hooks, account) = setup(vec![Answer::Status(204, vec![], "")]);
    let link = StarLink::new(format!("{API}/999/buckets/5/stars.json"));
    account.projects().star_bucket_by_link(&link).await.unwrap();
    assert_eq!(sent(&script), vec![("POST".into(), link.to_string(), None)]);
    one_operation(&hooks, "StarBucket");
}

#[tokio::test]
async fn a_subscription_link_puts_the_operations_body() {
    let (script, hooks, account) = setup(vec![Answer::Status(
        200,
        vec![("Content-Type", "application/json")],
        r#"{"subscribed": true, "count": 1, "url": "https://3.basecampapi.com/999/recordings/42/subscription.json", "subscribers": []}"#,
    )]);
    let link = SubscriptionLink::new(format!("{API}/999/buckets/5/recordings/42/subscription"));
    let body = UpdateSubscriptionRequestContent {
        subscriptions: Some(vec![1, 2]),
        unsubscriptions: None,
    };
    let answer = account
        .subscriptions()
        .update_by_link(&link, &body)
        .await
        .unwrap();
    assert!(answer.subscribed);
    assert_eq!(
        sent(&script),
        vec![(
            "PUT".into(),
            link.to_string(),
            Some(serde_json::json!({"subscriptions": [1, 2]}))
        )]
    );
    one_operation(&hooks, "UpdateSubscription");
}

#[tokio::test]
async fn a_todo_completion_link_posts_through_complete_todo() {
    let (script, hooks, account) = setup(vec![Answer::Status(204, vec![], "")]);
    let link = TodoCompletionLink::new(format!("{API}/999/buckets/5/todos/456/completion.json"));
    account.todos().complete_by_link(&link).await.unwrap();
    assert_eq!(sent(&script), vec![("POST".into(), link.to_string(), None)]);
    one_operation(&hooks, "CompleteTodo");
}

#[tokio::test]
async fn a_subtask_completion_link_deletes_through_uncomplete_subtask() {
    let (script, hooks, account) = setup(vec![Answer::Status(204, vec![], "")]);
    let link = SubtaskCompletionLink::new(format!("{API}/999/subtasks/9/completion"));
    account.subtasks().uncomplete_by_link(&link).await.unwrap();
    assert_eq!(
        sent(&script),
        vec![("DELETE".into(), link.to_string(), None)]
    );
    one_operation(&hooks, "UncompleteSubtask");
}

#[tokio::test]
async fn an_idempotent_link_operation_retries_to_the_same_link() {
    let (script, hooks, account) = setup(vec![
        Answer::Status(503, vec![("Retry-After", "0")], ""),
        Answer::Status(204, vec![], ""),
    ]);
    let link = SubscriptionLink::new(format!(
        "{API}/999/buckets/5/recordings/42/subscription.json"
    ));
    account
        .subscriptions()
        .unsubscribe_by_link(&link)
        .await
        .unwrap();
    let expected = ("DELETE".to_string(), link.to_string(), None);
    assert_eq!(sent(&script), vec![expected.clone(), expected]);
    let lines = hooks.lines();
    assert!(
        lines.iter().any(|line| line.starts_with("retry 1 -> 2")),
        "{lines:?}"
    );
    one_operation(&hooks, "Unsubscribe");
}

#[tokio::test]
async fn a_link_operation_retries_by_its_own_operations_policy() {
    // Subscribe allows 2 attempts where its siblings allow 3: the link sibling must
    // read the policy of the operation it names, not a default.
    let (script, _, account) = setup(vec![
        Answer::Status(503, vec![("Retry-After", "0")], ""),
        Answer::Status(503, vec![("Retry-After", "0")], ""),
        Answer::Status(503, vec![("Retry-After", "0")], ""),
    ]);
    let link = SubscriptionLink::new(format!(
        "{API}/999/buckets/5/recordings/42/subscription.json"
    ));
    let error = account
        .subscriptions()
        .subscribe_by_link(&link)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::ApiError);
    assert_eq!(script.sent_count(), 2);
}

#[tokio::test]
async fn an_error_answer_maps_like_the_operations() {
    let (_, hooks, account) = setup(vec![Answer::Status(
        404,
        vec![("Content-Type", "application/json")],
        r#"{"error": "Not found"}"#,
    )]);
    let link = TodoCompletionLink::new(format!("{API}/999/todos/456/completion.json"));
    let error = account.todos().complete_by_link(&link).await.unwrap_err();
    assert_eq!(error.code(), ErrorCode::NotFound);
    assert_eq!(
        hooks.lines().last().map(String::as_str),
        Some("op end CompleteTodo ok=false")
    );
}

#[tokio::test]
async fn an_app_host_link_is_sent_to_the_api_origin() {
    let (script, _, account) = setup(vec![Answer::Status(204, vec![], "")]);
    let link =
        SubscriptionLink::new("https://app.basecamp.com/999/buckets/5/recordings/42/subscription");
    account
        .subscriptions()
        .unsubscribe_by_link(&link)
        .await
        .unwrap();
    assert_eq!(
        sent(&script),
        vec![(
            "DELETE".into(),
            format!("{API}/999/buckets/5/recordings/42/subscription"),
            None
        )]
    );
}

#[tokio::test]
async fn a_refused_link_sends_nothing_and_fires_no_hook() {
    let refusals = [
        "/999/my/bookmarks/x.json".to_string(),
        "https://evil.example.com/999/my/bookmarks/x.json".to_string(),
        "http://3.basecampapi.com/999/my/bookmarks/x.json".to_string(),
        format!("{API}/1234/my/bookmarks/x.json"),
        format!("{API}/999/my/unreads/x.json"),
        "https://evil.basecamp.com/999/my/bookmarks/x.json".to_string(),
        "http://3.basecamp.com/999/my/bookmarks/x.json".to_string(),
        "not a url".to_string(),
        format!("{API}/999/my/bookmarks/x.json?a=1"),
        format!("{API}/999/my/bookmarks/x.json#top"),
        "https://me@3.basecampapi.com/999/my/bookmarks/x.json".to_string(),
        format!("{API}/1234/%2e%2e/999/my/bookmarks/x.json"),
        format!("{API}/999/my//bookmarks/x.json"),
        format!("{API}/999/my/bookmarks/.json"),
    ];
    for refused in refusals {
        let (script, hooks, account) = setup(vec![]);
        let error = account
            .bookmarks()
            .delete_bookmark_by_link(&BookmarkLink::new(refused.as_str()))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{refused}: {error}");
        assert_eq!(script.sent_count(), 0, "{refused}");
        assert!(hooks.lines().is_empty(), "{refused}: {:?}", hooks.lines());
    }
}

#[test]
fn models_answer_their_links_beside_the_untouched_strings() {
    let mut recording = Recording::default();
    recording.bookmark_url = Some(format!("{API}/999/my/bookmarks/sgid.json"));
    assert_eq!(
        recording.bookmark_link(),
        Some(BookmarkLink::new(format!(
            "{API}/999/my/bookmarks/sgid.json"
        )))
    );
    assert_eq!(recording.bubble_up_link(), None);

    let mut notification = Notification::default();
    notification.unread_url = Some(format!("{API}/999/my/unreads/sgid.json"));
    assert_eq!(
        notification.unread_link().map(UnreadLink::into_string),
        notification.unread_url
    );

    let mut folder = Folder::default();
    folder.star_url = format!("{API}/999/buckets/5/stars.json");
    let star: StarLink = folder.star_link();
    assert_eq!(star.as_str(), folder.star_url);
}

#[test]
fn a_link_round_trips_as_its_string() {
    let link =
        SubtaskCompletionLink::new("https://3.basecampapi.com/999/subtasks/9/completion.json");
    let json = serde_json::to_string(&link).unwrap();
    assert_eq!(
        json,
        "\"https://3.basecampapi.com/999/subtasks/9/completion.json\""
    );
    assert_eq!(
        serde_json::from_str::<SubtaskCompletionLink>(&json).unwrap(),
        link
    );
    assert_eq!(
        <SubtaskCompletionLink as Link>::KIND,
        LinkKind::SubtaskCompletion
    );
    assert_eq!(
        LinkKind::SubtaskCompletion.path_suffix(),
        "subtasks/*/completion"
    );
    assert_eq!(LinkKind::Bookmark.path_suffix(), "my/bookmarks/*");
}

#[tokio::test]
async fn an_encoded_slash_in_an_sgid_is_handed_to_the_transport_unchanged() {
    let (script, hooks, account) = setup(vec![Answer::Status(200, vec![], "")]);
    let link = basecamp_sdk::links::UnreadLink::new(format!(
        "{API}/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
    ));
    account
        .my_notifications()
        .mark_readable_read_by_link(&link)
        .await
        .unwrap();
    let request = &script.sent.lock().unwrap()[0];
    assert_eq!(request.method().as_str(), "DELETE");
    assert_eq!(
        request.uri().path(),
        "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
    );
    assert_eq!(request.uri().to_string(), link.to_string());
    one_operation(&hooks, "MarkReadableRead");
}

#[tokio::test]
async fn a_refused_signed_link_keeps_its_secret_out_of_the_error() {
    for link in [
        "https://user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json".to_string(),
        format!("{API}/999/my/bookmarks/x.json?token=s3cr3t"),
    ] {
        let (script, hooks, account) = setup(vec![]);
        let error = account
            .bookmarks()
            .delete_bookmark_by_link(&BookmarkLink::new(link.as_str()))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{link}");
        assert_eq!(script.sent_count(), 0, "{link}");
        assert!(hooks.lines().is_empty(), "{link}");
        let mut chain = format!("{error} {error:?}");
        let mut source = std::error::Error::source(&error);
        while let Some(cause) = source {
            write!(chain, " {cause} {cause:?}").unwrap();
            source = cause.source();
        }
        assert!(!chain.contains("s3cr3t"), "{link}: {chain}");
    }
}

#[tokio::test]
async fn a_backslash_before_the_path_never_reaches_another_account() {
    for link in [
        format!("{API}\\1234/999/my/bookmarks/x.json"),
        "https://3.basecamp.com\\1234/999/my/bookmarks/x.json".to_string(),
    ] {
        let (script, _, account) = setup(vec![Answer::Status(204, vec![], "")]);
        let error = account
            .bookmarks()
            .delete_bookmark_by_link(&BookmarkLink::new(link.as_str()))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{link}");
        assert_eq!(script.sent_count(), 0, "{link}");
    }
}

// --- SPEC §13: a link sibling is an ordinary operation past validation -------------------

/// An app executor: records every request it is handed and answers each with `status`.
struct RecordingExecutor {
    seen: std::sync::Mutex<Vec<basecamp_sdk::ExecutorRequest>>,
    status: u16,
    body: &'static str,
}

impl RecordingExecutor {
    fn answering(status: u16, body: &'static str) -> Arc<RecordingExecutor> {
        Arc::new(RecordingExecutor {
            seen: std::sync::Mutex::new(Vec::new()),
            status,
            body,
        })
    }

    fn seen(&self) -> Vec<basecamp_sdk::ExecutorRequest> {
        self.seen.lock().unwrap().clone()
    }
}

#[async_trait::async_trait]
impl basecamp_sdk::RequestExecutor for RecordingExecutor {
    async fn execute(
        &self,
        request: basecamp_sdk::ExecutorRequest,
    ) -> Result<basecamp_sdk::ExecutorResponse, basecamp_sdk::ExecutorError> {
        self.seen.lock().unwrap().push(request);
        let mut headers = basecamp_sdk::http::HeaderMap::new();
        if !self.body.is_empty() {
            headers.insert(
                "content-type",
                basecamp_sdk::http::HeaderValue::from_static("application/json"),
            );
        }
        Ok(basecamp_sdk::ExecutorResponse::new(
            basecamp_sdk::http::StatusCode::from_u16(self.status).unwrap(),
            headers,
            self.body,
        ))
    }
}

fn on_executor(executor: Arc<RecordingExecutor>, hooks: &Arc<HookLog>) -> AccountClient {
    Client::builder(Config::default().with_base_url(API))
        .executor(executor)
        .hooks(SharedHooks(hooks.clone()))
        .build()
        .unwrap()
        .for_account("999")
}

/// A value only the application's executor reads.
#[derive(Clone, Debug, PartialEq)]
struct CachePolicy(&'static str);

#[tokio::test]
async fn a_link_siblings_request_options_reach_the_executor_as_the_id_methods_do() {
    let executor = RecordingExecutor::answering(204, "");
    let hooks = Arc::new(HookLog::default());
    let account = on_executor(executor.clone(), &hooks).with_request_options(
        basecamp_sdk::RequestOptions::new()
            .header("X-Request-Tag", "inbox")
            .value(CachePolicy("network-only")),
    );
    let link = SubscriptionLink::new(format!(
        "{API}/999/buckets/5/recordings/42/subscription.json"
    ));
    account
        .subscriptions()
        .unsubscribe_by_link(&link)
        .await
        .unwrap();
    account.subscriptions().unsubscribe(42).await.unwrap();

    let seen = executor.seen();
    assert_eq!(seen.len(), 2, "one execute per call");
    let (by_link, by_id) = (&seen[0], &seen[1]);
    assert_eq!(by_link.url.as_str(), link.as_str());
    assert_eq!(by_link.method, "DELETE");
    assert_eq!(by_link.operation.operation, "Unsubscribe");
    // The caller's options, values untouched, and the caller's header.
    assert_eq!(
        by_link.request_options.get::<CachePolicy>(),
        Some(&CachePolicy("network-only"))
    );
    assert_eq!(by_link.headers["x-request-tag"], "inbox");
    // No credential: the executor authenticates, for a link as for an id.
    assert!(by_link.headers.get("authorization").is_none());
    // The same operation's retry policy and idempotence the id method hands over.
    assert_eq!(by_link.retry_policy(), by_id.retry_policy());
    assert_eq!(by_link.idempotent, by_id.idempotent);
    assert_eq!(
        by_id.request_options.get::<CachePolicy>(),
        by_link.request_options.get::<CachePolicy>()
    );
    one_operation(&hooks, "Unsubscribe");
}

#[tokio::test]
async fn a_link_siblings_body_and_options_reach_the_executor_on_a_write() {
    let executor = RecordingExecutor::answering(204, "");
    let hooks = Arc::new(HookLog::default());
    let account = on_executor(executor.clone(), &hooks)
        .with_request_options(basecamp_sdk::RequestOptions::new().value(CachePolicy("tag")));
    let link = BubbleUpLink::new(format!("{API}/999/my/readings/77/bubble_up.json"));
    account
        .bubble_ups()
        .create_bubble_up_by_link(
            &link,
            &CreateBubbleUpRequestContent {
                at: Some("tomorrow".into()),
            },
        )
        .await
        .unwrap();
    let seen = executor.seen();
    assert_eq!(seen.len(), 1);
    assert_eq!(seen[0].method, "POST");
    assert_eq!(seen[0].url.as_str(), link.as_str());
    assert_eq!(
        seen[0].request_options.get::<CachePolicy>(),
        Some(&CachePolicy("tag"))
    );
    let body = seen[0].body.as_ref().unwrap();
    assert_eq!(body.as_bytes().unwrap().as_ref(), br#"{"at":"tomorrow"}"#);
}

#[tokio::test]
async fn a_refused_link_reaches_the_executor_zero_times() {
    let executor = RecordingExecutor::answering(204, "");
    let hooks = Arc::new(HookLog::default());
    let account = on_executor(executor.clone(), &hooks)
        .with_request_options(basecamp_sdk::RequestOptions::new().value(CachePolicy("any")));
    for link in [
        "https://evil.example.com/999/buckets/5/recordings/42/subscription.json".to_string(),
        format!("{API}/1000/buckets/5/recordings/42/subscription.json"),
        format!("{API}/999/buckets/5/recordings/42/subscription.json?sig=abc"),
        format!("{API}/999/buckets/5/recordings/42/comments.json"),
        format!("{API}/999/buckets/5%2F..%2F6/recordings/42/subscription"),
        "/999/buckets/5/recordings/42/subscription.json".to_string(),
    ] {
        let error = account
            .subscriptions()
            .unsubscribe_by_link(&SubscriptionLink::new(link.clone()))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{link}");
    }
    assert!(executor.seen().is_empty(), "a refused link reached execute");
    assert!(hooks.lines().is_empty(), "{:?}", hooks.lines());
}

#[tokio::test]
async fn an_encoded_slash_in_an_sgid_reaches_the_executor_byte_for_byte() {
    // conformance/tests/links.json: the %2F inside a readable's Base64 sgid.
    let executor = RecordingExecutor::answering(200, "");
    let hooks = Arc::new(HookLog::default());
    let link = UnreadLink::new(format!(
        "{API}/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
    ));
    on_executor(executor.clone(), &hooks)
        .my_notifications()
        .mark_readable_unread_by_link(&link)
        .await
        .unwrap();
    let seen = executor.seen();
    assert_eq!(seen.len(), 1);
    assert_eq!(seen[0].url.as_str(), link.as_str());
    assert_eq!(
        seen[0].url.path(),
        "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
    );
}

#[tokio::test]
async fn the_default_executor_sends_an_encoded_slash_in_an_sgid_unchanged() {
    // The app wraps the shipped stack: the request it hands down reaches the wire as written.
    let script = Scripted::new(vec![Answer::Status(200, vec![], "")]);
    let base = Client::builder(Config::default().with_base_url(API))
        .access_token("test-token")
        .http_client(script.clone())
        .build()
        .unwrap();
    let account = Client::builder(Config::default().with_base_url(API))
        .executor(base.default_executor().unwrap())
        .build()
        .unwrap()
        .for_account("999");
    let link = UnreadLink::new(format!(
        "{API}/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
    ));
    account
        .my_notifications()
        .mark_readable_unread_by_link(&link)
        .await
        .unwrap();
    let sent = script.sent.lock().unwrap();
    assert_eq!(sent.len(), 1);
    assert_eq!(sent[0].method(), "POST");
    assert_eq!(sent[0].uri().to_string(), link.as_str());
    assert_eq!(
        sent[0].uri().path(),
        "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
    );
    // The default executor authenticates what it sends: the link is on the API origin.
    assert_eq!(sent[0].headers()["authorization"], "Bearer test-token");
}

#[tokio::test]
async fn a_get_by_link_carries_its_cache_policy_and_maps_a_cache_miss_like_the_id_method() {
    let executor = RecordingExecutor::answering(504, "");
    let hooks = Arc::new(HookLog::default());
    let account = on_executor(executor.clone(), &hooks).with_request_options(
        basecamp_sdk::RequestOptions::new()
            .header("Cache-Control", "only-if-cached")
            .value(CachePolicy("cache-only")),
    );
    let link = BookmarkLink::new(format!("{API}/999/my/bookmarks/BAh7--0a1b2c.json"));
    let error = account
        .bookmarks()
        .get_bookmark_by_link(&link)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::CacheMiss);
    assert!(!error.is_retryable());
    let seen = executor.seen();
    assert_eq!(seen.len(), 1);
    assert_eq!(seen[0].method, "GET");
    assert_eq!(seen[0].url.as_str(), link.as_str());
    assert_eq!(seen[0].headers["cache-control"], "only-if-cached");
    assert_eq!(
        seen[0].request_options.get::<CachePolicy>(),
        Some(&CachePolicy("cache-only"))
    );
}
