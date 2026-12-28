//! Builds the client a case asks for and dispatches its operation — one explicit arm per
//! operation the fixtures name, so an operation this runner does not know is refused
//! loudly rather than dispatched by reflection.
//!
//! Where a fixture reads `responseBody`, the arm answers a FLAT summary of the decoded
//! model (the Go runner's shape): a `responseBody` path resolves as a top-level key in
//! every runner, so nested paths and array indexes are not portable. The summaries are
//! built from the decoded models rather than the wire body, which is where a decode that
//! dropped a member would show.

use std::collections::BTreeMap;
use std::time::Duration;

use basecamp_sdk::links::{
    BookmarkLink, BubbleUpLink, SubscriptionLink, TodoCompletionLink, UnreadLink,
};
use basecamp_sdk::models::*;
use basecamp_sdk::pagination::PageItems;
use basecamp_sdk::services::attachments::{UploadOptions, UploadSource};
use basecamp_sdk::services::cards::UpdateCardRequest;
use basecamp_sdk::services::documents::UpdateDocumentRequest;
use basecamp_sdk::services::recordings::RecordingRef;
use basecamp_sdk::services::reports::MergedUpcomingSchedule;
use basecamp_sdk::services::schedules::UpdateScheduleEntryRequest;
use basecamp_sdk::services::todolists::{GetTodolistOrGroupParams, UpdateTodolistRequest};
use basecamp_sdk::services::todos::UpdateTodoRequest;
use basecamp_sdk::services::{
    DateChange, bookmarks, drafts, event_feed, internal, people, pings, projects, reports, search,
    timeline, timesheets, todolist_groups, todos,
};
use basecamp_sdk::{
    AccountClient, Client, Config, Date, Error, FlexibleTime, FlexibleTimeValue, IdChange,
    ListResult, Page, PageRead,
};
use serde::Serialize;
use serde::de::DeserializeOwned;
use serde_json::{Value, json};

use crate::fixtures::{
    Params, TestCase, int64_param, optional_bool_param, optional_int64_list_param,
    optional_string_list_param, optional_string_param, string_param, string_param_or,
};
use crate::transport::{FOREIGN_ORIGIN, Probe, ScriptedTransport};

const CONFORMANCE_TOKEN: &str = "conformance-test-token";
/// Default account for conformance cases.
const ACCOUNT_ID: &str = "999";

/// The date window every `GetUpcomingSchedule` case is dispatched with. Fixed here rather
/// than read from the case: the cases predate the requestQueryParam assertion, which
/// could now pin it.
const UPCOMING_WINDOW_START: &str = "2026-06-01";
const UPCOMING_WINDOW_END: &str = "2026-06-30";

/// The query every Search case is dispatched with, fixed for the same reason. It is
/// required (an empty q is a client-side usage error), and the mock answers its queued
/// body regardless of what is asked for.
const SEARCH_QUERY: &str = "Leto";

/// What an operation answered, in a shape the assertions can read.
///
/// `List` carries the pagination metadata a list result reports.
pub enum Outcome {
    Unit,
    Json(Value),
    List {
        value: Value,
        meta: BTreeMap<String, Value>,
    },
}

impl Outcome {
    pub fn body(&self) -> Option<&Value> {
        match self {
            Outcome::Unit => None,
            Outcome::Json(value) | Outcome::List { value, .. } => Some(value),
        }
    }

    pub fn meta(&self) -> Option<&BTreeMap<String, Value>> {
        match self {
            Outcome::List { meta, .. } => Some(meta),
            _ => None,
        }
    }
}

/// A failure of the harness itself — an operation this runner has no arm for, a fixture
/// value it cannot express — as distinct from what the SDK answered. It is reported as a
/// failed case, never as an SDK error an `errorRaised` or `errorCode` assertion could
/// accept.
#[derive(Debug)]
pub struct Harness(pub String);

/// What a case's run answered: the result of its own call, and where its own requests
/// start among those recorded, after its prior calls'.
pub struct Executed {
    pub outcome: Result<Outcome, Error>,
    pub own_start: usize,
}

pub async fn execute_case(
    case: &TestCase,
    transport: ScriptedTransport,
) -> Result<Executed, Harness> {
    let account = match client_for(case, transport.clone()) {
        Ok(account) => account,
        Err(error) => {
            return Ok(Executed {
                outcome: Err(error),
                own_start: 0,
            });
        }
    };
    // SPEC §19 priorCalls: on the same client, in order, each with its own options rather
    // than the case's. A prior call exists to leave state for the case, so one that fails
    // is a fixture error, never a result an assertion could accept.
    for (i, prior) in case.prior_calls.iter().enumerate() {
        let scoped = match &prior.request_options {
            None => account.clone(),
            Some(fixture) => account.with_request_options(options_for(fixture)?),
        };
        if let Err(error) = harnessed(dispatch(&scoped, &prior.as_case()).await)? {
            return Err(Harness(format!(
                "fixture error: priorCalls[{i}] ({}) failed: {} ({error})",
                prior.operation,
                error.code()
            )));
        }
    }
    let own_start = transport.recorded().methods.len();
    let scoped = match &case.request_options {
        None => account,
        Some(fixture) => account.with_request_options(options_for(fixture)?),
    };
    Ok(Executed {
        outcome: harnessed(dispatch(&scoped, case).await)?,
        own_start,
    })
}

/// Harness failures travel as usage errors tagged `harness:` so the arms can use `?`
/// uniformly; they are separated from SDK errors here, before any assertion runs.
fn harnessed(result: Result<Outcome, Error>) -> Result<Result<Outcome, Error>, Harness> {
    match result {
        Err(error)
            if error.code() == basecamp_sdk::ErrorCode::Usage
                && error.message().starts_with("harness:") =>
        {
            Err(Harness(error.message().to_string()))
        }
        other => Ok(other),
    }
}

/// SPEC §13: a fixture's headers become caller headers, its probe an opaque value under a
/// key this runner owns (the `Probe` type), which only the probe transport reads, and its
/// freshness the call's freshness mode.
fn options_for(
    fixture: &crate::fixtures::RequestOptionsFixture,
) -> Result<basecamp_sdk::RequestOptions, Harness> {
    let mut options = basecamp_sdk::RequestOptions::new();
    for (name, value) in &fixture.headers {
        options = options.header(name, value);
    }
    if let Some(probe) = &fixture.probe {
        options = options.value(Probe(probe.clone()));
    }
    if let Some(freshness) = &fixture.freshness {
        options = options.freshness(match freshness.as_str() {
            "automatic" => basecamp_sdk::FreshnessMode::Automatic,
            "require" => basecamp_sdk::FreshnessMode::Require,
            "omit" => basecamp_sdk::FreshnessMode::Omit,
            other => {
                return Err(Harness(format!(
                    "harness: requestOptions.freshness {other:?} is not automatic, require or omit"
                )));
            }
        });
    }
    Ok(options)
}

fn client_for(case: &TestCase, transport: ScriptedTransport) -> Result<AccountClient, Error> {
    let overrides = &case.config_overrides;
    let mut config = Config::default()
        .with_timeout(Duration::from_secs(10))
        .with_max_retries(overrides.max_retries.unwrap_or(3));
    if let Some(base_url) = &overrides.base_url {
        config = config.with_base_url(base_url);
    }
    if let Some(max_pages) = overrides.max_pages {
        config.max_pages = usize::try_from(max_pages).unwrap_or(usize::MAX);
    }
    // A download's second hop never goes on the caller's `http_client` (SPEC §14 "Hop
    // Transports"): the runner names the same scripted transport as its hop-2 client, so the
    // fixture's hop-2 answers are served and recorded in order rather than dialled.
    let client = Client::builder(config)
        .access_token(CONFORMANCE_TOKEN)
        .http_client(transport.clone())
        .signed_download_client(transport)
        .development_http_hosts(overrides.development_http_hosts.iter().cloned())
        .web_origins(
            overrides
                .web_origins
                .iter()
                .map(|origin| origin.replace("{{foreignOrigin}}", FOREIGN_ORIGIN)),
        )
        .build()?;
    // The case's request options (`options_for`) are attached to the account scope by the
    // caller, so every arm's call carries them, except the download arms (UploadsDownload,
    // DownloadURL): `AccountClient::download_url` sends both its hops without options, so
    // `uploads().download` carries them only on its `GetUpload` (SPEC §13: the download
    // helpers do not take request options yet).
    Ok(client.for_account(ACCOUNT_ID))
}

/// The `max_items` cap a case asks for, threaded to `collect_all`.
fn max_items(case: &TestCase) -> Option<usize> {
    case.config_overrides
        .max_items
        .map(|n| usize::try_from(n).unwrap_or(usize::MAX))
}

/// The page a page read (SPEC §8, Single-Page Reads) pins, as the generated params spell
/// it. SPEC pins page reads on a POSITIVE page only; zero is not a selection.
fn page_param(case: &TestCase) -> Option<i32> {
    case.config_overrides
        .page
        .filter(|page| *page > 0)
        .and_then(|page| i32::try_from(page).ok())
}

/// The page a walk is given, forwarded whatever its sign: a page of 0 or less pins
/// nothing, and it is the SDK, not the runner, that must leave it off the walk's first
/// request (SPEC §8). Dropping it here would make those cases pass without reaching it.
fn walk_page_param(case: &TestCase) -> Option<i32> {
    case.config_overrides
        .page
        .and_then(|page| i32::try_from(page).ok())
}

#[allow(clippy::unnecessary_wraps)] // every arm is a `Result`, and `json(x.await?)` reads as one
fn json<T: Serialize>(value: T) -> Result<Outcome, Error> {
    Ok(decoded(value))
}

fn decoded<T: Serialize>(value: T) -> Outcome {
    Outcome::Json(serde_json::to_value(value).unwrap_or(Value::Null))
}

fn unit<T>(result: Result<T, Error>) -> Result<Outcome, Error> {
    result.map(|_| Outcome::Unit)
}

fn list_meta<T>(result: &ListResult<T>) -> BTreeMap<String, Value> {
    BTreeMap::from([
        ("totalCount".to_string(), json!(result.meta.total_count)),
        ("truncated".to_string(), json!(result.meta.truncated)),
    ])
}

/// The case's literal continuation, its leading `{origin}` written as the client's origin:
/// the inverse of what `page_read_meta` does to `next`.
fn continuation_with_origin(account: &AccountClient, case: &TestCase) -> Option<String> {
    case.continuation.as_deref().map(|continuation| {
        continuation.strip_prefix("{origin}").map_or_else(
            || continuation.to_string(),
            |rest| {
                format!(
                    "{}{rest}",
                    account.base_url().origin().ascii_serialization()
                )
            },
        )
    })
}

/// What a page read (SPEC §8, Single-Page Reads) reports. `next` is written with the
/// client's origin as `{origin}`, so a fixture can pin it without knowing the mock's.
fn page_read_meta<T>(account: &AccountClient, page: &PageRead<T>) -> BTreeMap<String, Value> {
    let origin = account.base_url().origin().ascii_serialization();
    let next = page.next.as_deref().map(|next| {
        next.strip_prefix(origin.as_str())
            .map_or_else(|| next.to_string(), |rest| format!("{{origin}}{rest}"))
    });
    BTreeMap::from([
        ("itemCount".to_string(), json!(page.items.len())),
        ("hasNext".to_string(), json!(page.has_next())),
        ("next".to_string(), json!(next)),
        ("totalCount".to_string(), json!(page.total_count)),
    ])
}

/// Walks every page of a list read and answers its metadata, with the items as the body.
async fn list<P>(
    account: &AccountClient,
    case: &TestCase,
    first: Result<Page<P>, Error>,
) -> Result<Outcome, Error>
where
    P: PageItems + DeserializeOwned,
    P::Item: Serialize,
{
    list_with(account, case, first, |items| {
        Ok(serde_json::to_value(items).unwrap_or(Value::Null))
    })
    .await
}

/// Like [`list`], but the body is a summary computed from the decoded items. A case that
/// pins a `page` (SPEC §8) gets the SDK's own answer: `collect_all` on a pinned page
/// follows nothing and reports the cursor it did not follow as `truncated`.
async fn list_with<P: PageItems + DeserializeOwned>(
    account: &AccountClient,
    case: &TestCase,
    first: Result<Page<P>, Error>,
    summarize: impl FnOnce(&[P::Item]) -> Result<Value, Error>,
) -> Result<Outcome, Error> {
    let result = account.collect_all(first?, max_items(case)).await?;
    Ok(Outcome::List {
        meta: list_meta(&result),
        value: summarize(&result.items)?,
    })
}

/// A link case's `link`, its leading `{origin}` replaced by the client's API origin and
/// `{{foreignOrigin}}` by the second mock origin. A case without one is a harness failure, never an SDK error.
fn link(account: &AccountClient, case: &TestCase) -> Result<String, Error> {
    let link = case
        .link
        .as_deref()
        .ok_or_else(|| harness(format!("{} names no link", case.operation)))?;
    // Anywhere in the link: a case may put text before it (a leading space).
    Ok(link
        .replace(
            "{origin}",
            &account.base_url().origin().ascii_serialization(),
        )
        .replace("{{foreignOrigin}}", FOREIGN_ORIGIN))
}

fn harness(message: impl std::fmt::Display) -> Error {
    Error::usage(format!("harness: {message}"))
}

async fn dispatch(account: &AccountClient, case: &TestCase) -> Result<Outcome, Error> {
    let path = &case.path_params;
    let body = &case.request_body;
    let id = |key: &str| int64_param(path, key);

    match case.operation.as_str() {
        // --- projects / templates ------------------------------------------------------
        "ListProjects" => {
            let params = projects::ListProjectsParams {
                page: walk_page_param(case),
                ..Default::default()
            };
            list_with(
                account,
                case,
                account.projects().list(&params).await,
                |projects| Ok(summarize_projects(projects)),
            )
            .await
        }
        "ListProjectsPage" => {
            let params = projects::ListProjectsParams {
                page: page_param(case),
                ..Default::default()
            };
            let service = account.projects();
            let mut page = service
                .list_page(&params, continuation_with_origin(account, case).as_deref())
                .await?;
            for _ in 0..case.follow_next.unwrap_or(0) {
                let Some(next) = page.next.clone() else {
                    break;
                };
                page = service.list_page(&params, Some(&next)).await?;
            }
            Ok(Outcome::List {
                meta: page_read_meta(account, &page),
                value: summarize_projects(&page.items),
            })
        }
        "GetProject" => json(account.projects().get(id("projectId")).await?),
        "ListRecentProjects" => {
            let projects = account.projects().list_recent_projects().await?;
            Ok(Outcome::Json(summarize_projects(&projects)))
        }
        "JoinProject" => unit(account.projects().join_project(id("projectId")).await),
        "RecordProjectVisit" => unit(
            account
                .projects()
                .record_project_visit(id("projectId"))
                .await,
        ),
        "PollEvents" => {
            let params = event_feed::PollEventsParams {
                since: Some("now".to_string()),
                ..Default::default()
            };
            let page = account.event_feed().poll_events(&params).await?;
            Ok(Outcome::Json(summarize_event_feed_page(&page)))
        }
        "PollInbox" => {
            let params = event_feed::PollInboxParams {
                since: Some("now".to_string()),
                ..Default::default()
            };
            let page = account.event_feed().poll_inbox(&params).await?;
            Ok(Outcome::Json(summarize_inbox_page(&page)))
        }
        "CreateStreamTicket" => {
            let ticket = account.event_feed().create_stream_ticket().await?;
            Ok(Outcome::Json(json!({
                "ticket": ticket.ticket.expose(),
                "expires_in": ticket.expires_in,
                "url": ticket.url.expose(),
            })))
        }
        "CreateProject" => {
            let name = string_param_or(body, "name", "Conformance Test");
            let request = CreateProjectRequestContent::new(name);
            unit(account.projects().create(&request).await)
        }
        "UpdateProject" => {
            let name = string_param_or(body, "name", "Conformance Test");
            let request = UpdateProjectRequestContent::new(name);
            unit(account.projects().update(id("projectId"), &request).await)
        }
        "TrashProject" => unit(account.projects().trash(id("projectId")).await),
        "ListPings" => {
            let pings = account.pings().list().await?;
            Ok(Outcome::Json(summarize_pings(&pings)))
        }
        "CreatePing" => {
            let request = CreatePingRequestContent {
                user_ids: optional_int64_list_param(body, "user_ids").unwrap_or_default(),
                new_group: optional_bool_param(body, "new_group"),
            };
            json(account.pings().create(&request).await?)
        }
        "CreateEmbed" => {
            let request = CreateEmbedRequestContent {
                url: string_param(body, "url"),
            };
            json(account.embeds().create(&request).await?)
        }
        "ListHillChartVersions" => unit(
            account
                .hill_charts()
                .list_versions(id("todosetId"), &Default::default())
                .await,
        ),
        "CreateHillChartVersion" => {
            // A key the fixture omits stays None and never reaches the wire, so an
            // empty fixture body posts {}.
            let dots = body.get("dots").and_then(Value::as_array).map(|dots| {
                dots.iter()
                    .map(|dot| HillChartDotPosition {
                        id: dot.get("id").and_then(Value::as_i64).unwrap_or_default(),
                        position: dot
                            .get("position")
                            .and_then(Value::as_i64)
                            .and_then(|position| i32::try_from(position).ok())
                            .unwrap_or_default(),
                    })
                    .collect()
            });
            let request = CreateHillChartVersionRequestContent {
                description: optional_string_param(body, "description"),
                dots,
                subscriptions: optional_int64_list_param(body, "subscriptions"),
            };
            json(
                account
                    .hill_charts()
                    .create_version(id("todosetId"), &request)
                    .await?,
            )
        }
        "GetHillChartVersion" => json(
            account
                .hill_charts()
                .get_version(id("todosetId"), id("versionId"))
                .await?,
        ),
        "ListDoors" => json(account.doors().list(id("bucketId")).await?),
        "GetDoor" => json(account.doors().get(id("doorId")).await?),
        "CreateDoor" => {
            // The fixture's door object is the payload as written; a key it
            // omits stays None and never reaches the wire.
            let door = serde_json::from_value(body.get("door").cloned().unwrap_or_default())
                .map_err(|error| harness(format!("CreateDoor fixture door: {error}")))?;
            let request = CreateDoorRequestContent {
                door,
                visible_to_clients: optional_bool_param(body, "visible_to_clients"),
            };
            json(account.doors().create(id("bucketId"), &request).await?)
        }
        "UpdateDoor" => {
            let door = body
                .get("door")
                .cloned()
                .map(serde_json::from_value)
                .transpose()
                .map_err(|error| harness(format!("UpdateDoor fixture door: {error}")))?;
            let request = UpdateDoorRequestContent {
                door,
                visible_to_clients: optional_bool_param(body, "visible_to_clients"),
            };
            json(account.doors().update(id("doorId"), &request).await?)
        }
        "DeleteDoor" => unit(account.doors().delete(id("doorId")).await),
        "GetRecording" => json(account.recordings().get(id("recordingId")).await?),
        "GetEmbed" => json(account.embeds().get(&string_param(path, "sgid")).await?),
        "GetTemplateLibraryTodolists" => {
            let library = account.templates().get_library_todolists().await?;
            Ok(Outcome::Json(summarize_template_library_todolists(
                &library,
            )))
        }
        "GetTemplateLibraryCardTables" => {
            let library = account.templates().get_library_card_tables().await?;
            Ok(Outcome::Json(summarize_template_library_card_tables(
                &library,
            )))
        }
        "CreateTemplateLibraryCardTable" => {
            let request = CreateTemplateLibraryCardTableRequestContent {
                name: string_param(body, "name"),
            };
            let card_table = account
                .templates()
                .create_library_card_table(&request)
                .await?;
            Ok(Outcome::Json(summarize_card_table(&card_table)))
        }
        "CreateTemplateLibraryTodolist" => {
            let request = CreateTemplateLibraryTodolistRequestContent {
                name: string_param(body, "name"),
                description: optional_string_param(body, "description"),
            };
            let todolist = account
                .templates()
                .create_library_todolist(&request)
                .await?;
            Ok(Outcome::Json(summarize_todolist(&todolist)))
        }
        "CreateTemplatification" => {
            let request = CreateTemplatificationRequestContent {
                template_name: optional_string_param(body, "template_name"),
                copy_comments: optional_bool_param(body, "copy_comments"),
                copy_assignments: optional_bool_param(body, "copy_assignments"),
                move_cards_to_triage: optional_bool_param(body, "move_cards_to_triage"),
            };
            let templatification = account
                .templates()
                .create_templatification(
                    exact_int64(path, "bucketId")?,
                    exact_int64(path, "recordingId")?,
                    &request,
                )
                .await?;
            Ok(Outcome::Json(summarize_templatification(&templatification)))
        }
        "GetTemplatification" => {
            let templatification = account
                .templates()
                .get_templatification(
                    exact_int64(path, "bucketId")?,
                    exact_int64(path, "recordingId")?,
                    exact_int64(path, "templatificationId")?,
                )
                .await?;
            Ok(Outcome::Json(summarize_templatification(&templatification)))
        }
        "CreateTemplateLibraryCopy" => {
            let request = CreateTemplateLibraryCopyRequestContent {
                template_recording_id: exact_int64(body, "template_recording_id")?,
                destination_parent_id: optional_exact_int64(body, "destination_parent_id")?,
                destination_project_id: optional_exact_int64(body, "destination_project_id")?,
                adding_people_confirmed: optional_bool_param(body, "adding_people_confirmed"),
            };
            let copy = account.templates().create_library_copy(&request).await?;
            Ok(Outcome::Json(summarize_template_library_copy(&copy)))
        }
        "CreateProjectFromTemplate" => {
            let request = CreateProjectFromTemplateRequestContent {
                project: ProjectConstructionAttributes {
                    description: optional_string_param(body, "description"),
                    start_date: date_param(body, "start_date")?,
                    ..ProjectConstructionAttributes::new(string_param(body, "name"))
                },
            };
            let construction = account
                .templates()
                .create_project(exact_int64(path, "templateId")?, &request)
                .await?;
            Ok(Outcome::Json(json!({
                "id": construction.id,
                "status": construction.status,
            })))
        }
        "GetTemplateLibraryCopy" => {
            let copy = account
                .templates()
                .get_library_copy(exact_int64(path, "copyId")?)
                .await?;
            Ok(Outcome::Json(summarize_template_library_copy(&copy)))
        }

        // --- todos / todolists ---------------------------------------------------------
        "ListTodos" => {
            let params = todos::ListTodosParams::default();
            list(
                account,
                case,
                account.todos().list(id("todolistId"), &params).await,
            )
            .await
        }
        "GetTodo" => unit(account.todos().get(id("todoId")).await),
        "CreateTodo" => {
            let content = string_param_or(body, "content", "Conformance Test");
            let request = CreateTodoRequestContent::new(content);
            unit(account.todos().create(id("todolistId"), &request).await)
        }
        "ListTodosetTodos" => {
            let params = todos::ListTodosetTodosParams::default();
            list(
                account,
                case,
                account
                    .todos()
                    .list_todoset_todos(id("bucketId"), id("todosetId"), &params)
                    .await,
            )
            .await
        }
        "CreateTodosetTodo" => {
            let content = string_param_or(body, "content", "Conformance Test");
            let request = CreateTodosetTodoRequestContent::new(content);
            unit(
                account
                    .todos()
                    .create_todoset_todo(id("bucketId"), id("todosetId"), &request)
                    .await,
            )
        }
        "CompleteTodo" => unit(account.todos().complete(id("todoId")).await),
        "ReplaceTodo" => {
            let request = ReplaceTodoRequestContent {
                description: optional_string_param(body, "description"),
                assignee_ids: optional_int64_list_param(body, "assignee_ids"),
                completion_subscriber_ids: optional_int64_list_param(
                    body,
                    "completion_subscriber_ids",
                ),
                due_on: date_param(body, "due_on")?,
                starts_on: date_param(body, "starts_on")?,
                notify: optional_bool_param(body, "notify"),
                repetition_schedule_attributes: repetition_schedule_param(body)?,
                ..ReplaceTodoRequestContent::new(string_param(body, "content"))
            };
            unit(account.todos().replace(id("todoId"), &request).await)
        }
        "GetTodolistOrGroup" => json(
            account
                .todolists()
                .get(id("id"), &GetTodolistOrGroupParams::default())
                .await?,
        ),
        "ReplaceTodolist" => {
            let request = UpdateTodolistOrGroupRequestContent {
                description: optional_string_param(body, "description"),
                track_todolist: optional_bool_param(body, "track_todolist"),
                ..UpdateTodolistOrGroupRequestContent::new(string_param(body, "name"))
            };
            unit(account.todolists().replace(id("id"), &request).await)
        }
        "ListTodolistGroups" => {
            let params = todolist_groups::ListTodolistGroupsParams {
                page: walk_page_param(case),
            };
            list_with(
                account,
                case,
                account.todolist_groups().list(id("todolistId"), &params).await,
                |groups| {
                    // Not a pass on an empty list: responseBody assertions read the first
                    // decoded element, so nothing would be compared.
                    groups.first().map_or_else(
                        || {
                            Err(harness(
                                "ListTodolistGroups decoded 0 groups; responseBody assertions read the first element, so there is nothing to assert against",
                            ))
                        },
                        |first| Ok(serde_json::to_value(first).unwrap_or(Value::Null)),
                    )
                },
            )
            .await
        }
        "RepositionTodolistGroup" => {
            let request = RepositionTodolistGroupRequestContent {
                position: i32::try_from(int64_param(body, "position")).unwrap_or_default(),
                parent_id: optional_exact_int64(body, "parent_id")?,
            };
            unit(
                account
                    .todolist_groups()
                    .reposition(id("groupId"), &request)
                    .await,
            )
        }
        "CreateTodolistGroup" => {
            let request = CreateTodolistGroupRequestContent {
                color: optional_string_param(body, "color"),
                ..CreateTodolistGroupRequestContent::new(string_param(body, "name"))
            };
            unit(
                account
                    .todolist_groups()
                    .create(id("todolistId"), &request)
                    .await,
            )
        }
        "UpdateTodolistGroup" => {
            let request = UpdateTodolistGroupRequestContent {
                name: optional_string_param(body, "name"),
                ..UpdateTodolistGroupRequestContent::new(string_param(body, "color"))
            };
            unit(
                account
                    .todolist_groups()
                    .update(id("bucketId"), id("todolistId"), id("groupId"), &request)
                    .await,
            )
        }
        "CreateTodolist" => {
            let request = CreateTodolistRequestContent {
                description: optional_string_param(body, "description"),
                track_todolist: optional_bool_param(body, "track_todolist"),
                ..CreateTodolistRequestContent::new(string_param(body, "name"))
            };
            unit(account.todolists().create(id("todosetId"), &request).await)
        }
        "RepositionTodolist" => {
            let request = RepositionTodolistRequestContent {
                position: i32::try_from(int64_param(body, "position")).unwrap_or_default(),
                show_completed: optional_bool_param(body, "show_completed"),
                parent_id: optional_exact_int64(body, "parent_id")?,
            };
            unit(
                account
                    .todolists()
                    .reposition(id("todolistId"), &request)
                    .await,
            )
        }
        "UncompleteTodo" => unit(account.todos().uncomplete(id("todoId")).await),
        "RepositionTodo" => {
            let request = RepositionTodoRequestContent {
                position: i32::try_from(int64_param(body, "position")).unwrap_or_default(),
                parent_id: optional_exact_int64(body, "parent_id")?,
            };
            unit(account.todos().reposition(id("todoId"), &request).await)
        }
        "TrashRecording" => unit(account.recordings().trash(id("recordingId")).await),
        "ArchiveRecording" => unit(account.recordings().archive(id("recordingId")).await),
        "MarkAsRead" => {
            let request = MarkAsReadRequestContent {
                readables: optional_string_list_param(body, "readables").unwrap_or_default(),
            };
            unit(account.my_notifications().mark_as_read(&request).await)
        }
        "UngroupTodolistGroup" => {
            let params = todolist_groups::UngroupTodolistGroupParams {
                parent_id: optional_exact_int64(&case.query_params, "parent_id")?,
            };
            unit(
                account
                    .todolist_groups()
                    .ungroup_todolist_group(id("todolistId"), id("groupId"), &params)
                    .await,
            )
        }
        "AssignCard" => {
            let request = basecamp_sdk::models::AssignCardRequestContent::new(string_param(
                body,
                "assignee_id",
            ));
            unit(account.cards().assign(id("cardId"), &request).await)
        }
        "GetMyNotificationSettings" => {
            unit(account.my_notifications().my_notification_settings().await)
        }
        "UpdateMyNotificationSettings" => {
            let request = basecamp_sdk::models::UpdateMyNotificationSettingsRequestContent::new(
                optional_bool_param(body, "sort_pings_first").unwrap_or(true),
            );
            unit(
                account
                    .my_notifications()
                    .update_my_notification_settings(&request)
                    .await,
            )
        }
        "EnableMyNotifications" => unit(account.my_notifications().enable_my_notifications().await),
        "DisableMyNotifications" => {
            unit(account.my_notifications().disable_my_notifications().await)
        }
        "SnoozeMyNotifications" => {
            let request = basecamp_sdk::models::SnoozeMyNotificationsRequestContent::new(
                i32::try_from(int64_param(body, "duration")).unwrap_or_default(),
            );
            unit(
                account
                    .my_notifications()
                    .snooze_my_notifications(&request)
                    .await,
            )
        }
        "GetNavigationPings" => {
            let params = internal::GetNavigationPingsParams::default();
            unit(account.internal().navigation_pings(&params).await)
        }
        "GetNavigationAssignments" => unit(account.internal().navigation_assignments().await),
        "CreateDevice" => {
            let request = basecamp_sdk::models::CreateDeviceRequestContent::new(
                string_param(body, "name"),
                string_param(body, "token").into(),
                serde_json::from_value(serde_json::Value::String(string_param(body, "platform")))
                    .expect("platform"),
                string_param(body, "uuid"),
            );
            unit(account.internal().create_device(&request).await)
        }
        "GetDevice" => unit(account.internal().device(id("deviceId")).await),
        "UpdateDevice" => {
            let request = basecamp_sdk::models::UpdateDeviceRequestContent {
                token: Some(string_param(body, "token").into()),
                ..Default::default()
            };
            unit(
                account
                    .internal()
                    .update_device(id("deviceId"), &request)
                    .await,
            )
        }
        "DeleteDevice" => unit(account.internal().delete_device(id("deviceId")).await),
        "CreateReply" => {
            let request =
                basecamp_sdk::models::CreateReplyRequestContent::new(string_param(body, "content"));
            unit(
                account
                    .internal()
                    .create_reply(id("recordingId"), &request)
                    .await,
            )
        }
        "ListProjectsDirectory" => {
            let params = projects::ListProjectsDirectoryParams::default();
            list(
                account,
                case,
                account.projects().list_projects_directory(&params).await,
            )
            .await
        }
        "GetHome" => unit(account.projects().home().await),
        "GetMatchingPingGroups" => json(
            account
                .pings()
                .matching_ping_groups(&[1_049_715_915, 1_049_715_916])
                .await?,
        ),
        "ListProjectAutocompletables" => {
            let params = people::ListProjectAutocompletablesParams {
                people_scope: Some("team_users".to_owned()),
                include_groups: Some(true),
                exclude_agents: Some(true),
                mentionable: Some(true),
            };
            unit(
                account
                    .people()
                    .list_project_autocompletables(id("projectId"), &params)
                    .await,
            )
        }
        "ListPingAutocompletables" => {
            let params = pings::ListPingAutocompletablesParams::default();
            unit(account.pings().list_ping_autocompletables(&params).await)
        }
        // Same fixed window as GetUpcomingSchedule, for the same reason.
        "GetMyUpcomingSchedule" => unit(
            account
                .reports()
                .my_upcoming_schedule(
                    UPCOMING_WINDOW_START,
                    UPCOMING_WINDOW_END,
                    &Default::default(),
                )
                .await,
        ),
        // --- SPEC section 18 composites (hand-written, over the generated replace) -------
        "UpdateTodo" => {
            let request = UpdateTodoRequest {
                content: optional_string_param(body, "content"),
                description: optional_string_param(body, "description"),
                assignee_ids: optional_int64_list_param(body, "assignee_ids"),
                completion_subscriber_ids: optional_int64_list_param(
                    body,
                    "completion_subscriber_ids",
                ),
                due_on: date_change_param(body, "due_on")?,
                starts_on: date_change_param(body, "starts_on")?,
                notify: optional_bool_param(body, "notify"),
                repetition_schedule_attributes: repetition_schedule_param(body)?,
            };
            unit(account.todos().update(id("todoId"), &request).await)
        }
        "EditTodo" => {
            // The edit closure sets each fixture key through the same-named setter; absence
            // stays absence, so an untouched field is never sent.
            let content = optional_string_param(body, "content");
            let description = optional_string_param(body, "description");
            let assignee_ids = optional_int64_list_param(body, "assignee_ids");
            let completion_subscriber_ids =
                optional_int64_list_param(body, "completion_subscriber_ids");
            let due_on = date_change_param(body, "due_on")?;
            let starts_on = date_change_param(body, "starts_on")?;
            let notify = optional_bool_param(body, "notify");
            let repetition_schedule_attributes = repetition_schedule_param(body)?;
            json(
                account
                    .todos()
                    .edit(id("todoId"), |fields| {
                        if let Some(content) = content {
                            fields.set_content(content);
                        }
                        if let Some(description) = description {
                            fields.set_description(description);
                        }
                        if let Some(ids) = assignee_ids {
                            fields.set_assignee_ids(ids);
                        }
                        if let Some(ids) = completion_subscriber_ids {
                            fields.set_completion_subscriber_ids(ids);
                        }
                        if let Some(change) = due_on {
                            fields.set_due_on(match change {
                                DateChange::On(date) => Some(date),
                                DateChange::Clear => None,
                            });
                        }
                        if let Some(change) = starts_on {
                            fields.set_starts_on(match change {
                                DateChange::On(date) => Some(date),
                                DateChange::Clear => None,
                            });
                        }
                        if let Some(notify) = notify {
                            fields.notify = notify;
                        }
                        if let Some(schedule) = repetition_schedule_attributes {
                            fields.repetition_schedule_attributes = Some(schedule);
                        }
                        Ok(())
                    })
                    .await?,
            )
        }
        "EditTodoInPlace" => {
            // Appends each fixture id to the seeded assignee list. Rust's getter hands out a
            // borrowed slice, so the seeded list can't be changed in place as the fixture
            // describes; the nearest equivalent is to copy it, extend the copy and set it.
            let appended = optional_int64_list_param(body, "assignee_ids").unwrap_or_default();
            json(
                account
                    .todos()
                    .edit(id("todoId"), |fields| {
                        let mut assignee_ids = fields.assignee_ids().to_vec();
                        assignee_ids.extend(appended);
                        fields.set_assignee_ids(assignee_ids);
                        Ok(())
                    })
                    .await?,
            )
        }
        "UpdateTodolist" => {
            let request = UpdateTodolistRequest {
                name: optional_string_param(body, "name"),
                description: optional_string_param(body, "description"),
                track_todolist: optional_bool_param(body, "track_todolist"),
            };
            unit(account.todolists().update(id("id"), &request).await)
        }
        "EditTodolist" => {
            let name = optional_string_param(body, "name");
            let description = optional_string_param(body, "description");
            let track_todolist = optional_bool_param(body, "track_todolist");
            json(
                account
                    .todolists()
                    .edit(id("id"), |fields| {
                        if let Some(name) = name {
                            fields.set_name(name);
                        }
                        if let Some(description) = description {
                            fields.set_description(description);
                        }
                        if track_todolist.is_some() {
                            fields.track_todolist = track_todolist;
                        }
                        Ok(())
                    })
                    .await?,
            )
        }
        "UpdateDocument" => {
            let request = UpdateDocumentRequest {
                title: optional_string_param(body, "title"),
                content: optional_string_param(body, "content"),
                content_version: optional_string_param(body, "content_version"),
            };
            unit(account.documents().update(id("documentId"), &request).await)
        }
        "UpdateMessage" => {
            let request = UpdateMessageRequestContent {
                subject: optional_string_param(body, "subject"),
                content: optional_string_param(body, "content"),
                category_id: id_change_param(body, "category_id")?,
                content_version: optional_string_param(body, "content_version"),
                ..UpdateMessageRequestContent::default()
            };
            unit(account.messages().update(id("messageId"), &request).await)
        }
        "EditDocument" => {
            let title = optional_string_param(body, "title");
            let content = optional_string_param(body, "content");
            json(
                account
                    .documents()
                    .edit(id("documentId"), |fields| {
                        if let Some(title) = title {
                            fields.set_title(title);
                        }
                        if let Some(content) = content {
                            fields.set_content(content);
                        }
                        Ok(())
                    })
                    .await?,
            )
        }
        "UpdateScheduleEntry" => {
            let request = UpdateScheduleEntryRequest {
                summary: optional_string_param(body, "summary"),
                description: optional_string_param(body, "description"),
                all_day: optional_bool_param(body, "all_day"),
                starts_at: optional_string_param(body, "starts_at").map(FlexibleTime::from),
                ends_at: optional_string_param(body, "ends_at").map(FlexibleTime::from),
                participant_ids: optional_int64_list_param(body, "participant_ids"),
                url: optional_string_param(body, "url"),
                highlighted: optional_bool_param(body, "highlighted"),
                notify: optional_bool_param(body, "notify"),
            };
            unit(
                account
                    .schedules()
                    .update_entry(id("entryId"), &request)
                    .await,
            )
        }
        "EditScheduleEntry" => {
            // Every field goes through its setter because assignment, not value, is what
            // sends it: setting exactly what the GET returned still sends it.
            let summary = optional_string_param(body, "summary");
            let description = optional_string_param(body, "description");
            let all_day = optional_bool_param(body, "all_day");
            let starts_at = optional_string_param(body, "starts_at");
            let ends_at = optional_string_param(body, "ends_at");
            let participant_ids = optional_int64_list_param(body, "participant_ids");
            let url = optional_string_param(body, "url");
            let highlighted = optional_bool_param(body, "highlighted");
            let notify = optional_bool_param(body, "notify");
            json(
                account
                    .schedules()
                    .edit_entry(id("entryId"), |fields| {
                        if let Some(summary) = summary {
                            fields.set_summary(summary);
                        }
                        if let Some(description) = description {
                            fields.set_description(description);
                        }
                        if let Some(all_day) = all_day {
                            fields.set_all_day(all_day);
                        }
                        if let Some(starts_at) = starts_at {
                            fields.set_starts_at(starts_at);
                        }
                        if let Some(ends_at) = ends_at {
                            fields.set_ends_at(ends_at);
                        }
                        if let Some(ids) = participant_ids {
                            fields.set_participant_ids(ids);
                        }
                        if let Some(url) = url {
                            fields.set_url(url);
                        }
                        if let Some(highlighted) = highlighted {
                            fields.set_highlighted(highlighted);
                        }
                        if let Some(notify) = notify {
                            fields.set_notify(notify);
                        }
                        Ok(())
                    })
                    .await?,
            )
        }
        "UpdateCard" => {
            let request = UpdateCardRequest {
                title: optional_string_param(body, "title"),
                content: optional_string_param(body, "content"),
                due_on: date_change_param(body, "due_on")?,
                assignee_ids: optional_int64_list_param(body, "assignee_ids"),
                notify: optional_bool_param(body, "notify").unwrap_or(false),
            };
            unit(account.cards().update(id("cardId"), &request).await)
        }
        "CreateCard" => {
            let request = CreateCardRequestContent {
                title: string_param(body, "title"),
                content: optional_string_param(body, "content"),
                due_on: date_param(body, "due_on")?,
                assignee_ids: optional_int64_list_param(body, "assignee_ids"),
                notify: optional_bool_param(body, "notify"),
            };
            unit(account.cards().create(id("columnId"), &request).await)
        }
        "UploadsDownload" => unit(account.uploads().download(id("uploadId")).await),

        // --- attachments: the direct upload (SPEC §18 "Attachment Uploads") -------------
        // The composite answers its own model, whose `attachable_sgid` a fixture reads.
        "AttachmentsUpload" => {
            let options = UploadOptions::new()
                .filename(string_param(body, "filename"))
                .content_type(string_param(body, "contentType"));
            let source = UploadSource::bytes(string_param(body, "data").into_bytes());
            json(account.attachments().upload(source, options).await?)
        }
        "CreateDirectUpload" => {
            let request: CreateDirectUploadRequestContent =
                serde_json::from_value(Value::Object(body.clone()))
                    .map_err(|error| harness(format!("CreateDirectUpload body: {error}")))?;
            json(account.attachments().create_direct_upload(&request).await?)
        }
        "UploadDirectUpload" => unit(
            account
                .attachments()
                .upload_direct_upload(
                    &string_param(path, "attachableSgid"),
                    &string_param(body, "contentType"),
                    string_param(body, "data").into_bytes().into(),
                )
                .await,
        ),
        "DownloadURL" => {
            // An absolute URL the SDK accepts: it rewrites scheme and host to the configured
            // origin (SPEC §14), so only the case's path matters.
            let raw = format!("https://storage.3.basecamp.com{}", case.path);
            unit(account.download_url(&raw).await)
        }

        // The recording-summary and mention composites (SPEC §18, Appendix F). Both answer
        // the SDK's own model, serialized whole rather than summarized: this fixture pins
        // nested identities (`bucket.id`, `creator.id`, `assignees.0.id`), which the Go
        // runner resolves by descending, and so does `assertions::lookup`.
        "RecordingsSummarize" => {
            let reference = RecordingRef {
                bucket_id: id("bucketId"),
                recording_id: id("recordingId"),
                event_type: optional_string_param(path, "eventType"),
                recording_type: optional_string_param(path, "recordingType"),
            };
            json(account.recordings().summarize(&reference).await?)
        }
        "RecordingsMoveAndWait" => {
            let request = MoveRecordingRequestContent {
                filing_destination_id: Some(int64_param(body, "filing_destination_id")),
                ..Default::default()
            };
            json(
                account
                    .recordings()
                    .move_and_wait(id("recordingId"), &request, None)
                    .await?,
            )
        }
        "RecordingsCopyAndWait" => {
            let request = CopyRecordingRequestContent {
                filing_destination_id: Some(int64_param(body, "filing_destination_id")),
                ..Default::default()
            };
            json(
                account
                    .recordings()
                    .copy_and_wait(id("recordingId"), &request, None)
                    .await?,
            )
        }
        "CommentsCreateWithMentions" => {
            let content = string_param(body, "content");
            let mentions = optional_int64_list_param(body, "mentions").unwrap_or_default();
            json(
                account
                    .comments()
                    .create_with_mentions(id("recordingId"), &content, &mentions)
                    .await?,
            )
        }

        // --- documents / schedules / cards ---------------------------------------------
        "UpdateCloudFile" => {
            // An unset title or description stays off the wire, and Basecamp keeps it.
            let mut request = UpdateCloudFileRequestContent::new(
                string_param(body, "url"),
                string_param(body, "service"),
            );
            request.title = optional_string_param(body, "title");
            request.description = optional_string_param(body, "description");
            unit(
                account
                    .cloud_files()
                    .update_cloud_file(id("cloudFileId"), &request)
                    .await,
            )
        }
        "UpdateGoogleDocument" => {
            let mut request = UpdateGoogleDocumentRequestContent::new(
                string_param(body, "url"),
                GoogleDocumentType::from(string_param(body, "document_type")),
            );
            request.title = optional_string_param(body, "title");
            request.description = optional_string_param(body, "description");
            unit(
                account
                    .google_documents()
                    .update_google_document(id("googleDocumentId"), &request)
                    .await,
            )
        }
        "ReplaceDocument" => {
            let request = ReplaceDocumentRequestContent {
                title: optional_string_param(body, "title"),
                content: optional_string_param(body, "content"),
                content_version: optional_string_param(body, "content_version"),
            };
            unit(
                account
                    .documents()
                    .replace(id("documentId"), &request)
                    .await,
            )
        }
        "CreateScheduleEntry" => {
            let request = CreateScheduleEntryRequestContent {
                description: optional_string_param(body, "description"),
                all_day: optional_bool_param(body, "all_day"),
                participant_ids: optional_int64_list_param(body, "participant_ids"),
                notify: optional_bool_param(body, "notify"),
                url: optional_string_param(body, "url"),
                highlighted: optional_bool_param(body, "highlighted"),
                status: optional_string_param(body, "status"),
                ..CreateScheduleEntryRequestContent::new(
                    string_param(body, "summary"),
                    string_param(body, "starts_at"),
                    string_param(body, "ends_at"),
                )
            };
            unit(
                account
                    .schedules()
                    .create_entry(id("scheduleId"), &request)
                    .await,
            )
        }
        "ReplaceScheduleEntry" => {
            // The raw wire method: one verbatim PUT, no read-before-write. Presence-bearing,
            // so only the keys the fixture carries reach the wire.
            let request = ReplaceScheduleEntryRequestContent {
                summary: optional_string_param(body, "summary"),
                description: optional_string_param(body, "description"),
                all_day: optional_bool_param(body, "all_day"),
                participant_ids: optional_int64_list_param(body, "participant_ids"),
                notify: optional_bool_param(body, "notify"),
                url: optional_string_param(body, "url"),
                highlighted: optional_bool_param(body, "highlighted"),
                ..ReplaceScheduleEntryRequestContent::new(
                    string_param(body, "starts_at"),
                    string_param(body, "ends_at"),
                )
            };
            unit(
                account
                    .schedules()
                    .replace_entry(id("entryId"), &request)
                    .await,
            )
        }
        "UpdateCardVerbatim" => {
            let request = UpdateCardRequestContent {
                title: optional_string_param(body, "title"),
                content: optional_string_param(body, "content"),
                due_on: date_change_param(body, "due_on")?,
                assignee_ids: optional_int64_list_param(body, "assignee_ids"),
                notify: optional_bool_param(body, "notify"),
                ..Default::default()
            };
            unit(
                account
                    .cards()
                    .update_verbatim(id("cardId"), &request)
                    .await,
            )
        }

        // --- my things -----------------------------------------------------------------
        "Subscribe" => unit(account.subscriptions().subscribe(id("recordingId")).await),
        "ListMyBookmarks" => {
            let params = bookmarks::ListMyBookmarksParams::default();
            list(
                account,
                case,
                account.bookmarks().list_my_bookmarks(&params).await,
            )
            .await
        }
        "ListMyAssignmentsByProject" => {
            list(
                account,
                case,
                account
                    .my_assignments()
                    .list_my_assignments_by_project()
                    .await,
            )
            .await
        }
        "ListMyAssigningsByProject" => {
            list(
                account,
                case,
                account
                    .my_assignments()
                    .list_my_assignings_by_project()
                    .await,
            )
            .await
        }
        "ListMyOverdueAssignings" => {
            list(
                account,
                case,
                account.my_assignments().list_my_overdue_assignings().await,
            )
            .await
        }
        "ListMyCompletedAssignings" => {
            list(
                account,
                case,
                account
                    .my_assignments()
                    .list_my_completed_assignings(&Default::default())
                    .await,
            )
            .await
        }
        "ListMyCompletedAssignments" => {
            list(
                account,
                case,
                account
                    .my_assignments()
                    .list_my_completed_assignments()
                    .await,
            )
            .await
        }
        // By-project lists page by an opaque cursor, so there is no first page to pin.
        "ListMyAssignmentsByProjectPage" => {
            let service = account.my_assignments();
            let mut page = service
                .list_my_assignments_by_project_page(
                    continuation_with_origin(account, case).as_deref(),
                )
                .await?;
            for _ in 0..case.follow_next.unwrap_or(0) {
                let Some(next) = page.next.clone() else {
                    break;
                };
                page = service
                    .list_my_assignments_by_project_page(Some(&next))
                    .await?;
            }
            Ok(Outcome::List {
                meta: page_read_meta(account, &page),
                value: json!({}),
            })
        }
        "ListMyDrafts" => {
            let params = drafts::ListMyDraftsParams::default();
            list(
                account,
                case,
                account.drafts().list_my_drafts(&params).await,
            )
            .await
        }
        "GetMyNote" => unit(account.my_notes().get_my_note().await),
        "UpdateMyNote" => {
            let content = body
                .get("note")
                .and_then(Value::as_object)
                .map(|note| string_param(note, "content"))
                .unwrap_or_default();
            let request = UpdateMyNoteRequestContent {
                note: MyNoteAttributes { content },
            };
            unit(account.my_notes().update_my_note(&request).await)
        }
        "PrioritizeAssignment" => {
            let request = PrioritizeAssignmentRequestContent {
                id: int64_param(body, "id"),
            };
            unit(
                account
                    .my_assignments()
                    .prioritize_assignment(&request)
                    .await,
            )
        }
        "DeprioritizeAssignment" => unit(
            account
                .my_assignments()
                .deprioritize_assignment(id("recordingId"))
                .await,
        ),
        "ReorderUpNext" => {
            let request = ReorderUpNextRequestContent {
                source_id: int64_param(body, "source_id"),
                position: i32::try_from(int64_param(body, "position")).unwrap_or_default(),
            };
            unit(account.my_assignments().reorder_up_next(&request).await)
        }
        "GetCalendar" => unit(account.calendars().get_calendar(id("calendarId")).await),
        "UpdateBoost" => {
            let request = UpdateBoostRequestContent {
                content: string_param(body, "content"),
            };
            unit(account.boosts().update(id("boostId"), &request).await)
        }
        "UpdateCalendar" => {
            let color = body
                .get("calendar")
                .and_then(Value::as_object)
                .map(|calendar| string_param(calendar, "color"))
                .unwrap_or_default();
            let request = UpdateCalendarRequestContent {
                calendar: CalendarAttributes { color },
            };
            unit(
                account
                    .calendars()
                    .update_calendar(id("calendarId"), &request)
                    .await,
            )
        }

        // --- people / clients ----------------------------------------------------------
        "UpdateProjectClientAccess" => {
            let create = body.get("create").and_then(Value::as_array).map(|rows| {
                rows.iter()
                    .map(|row| {
                        let row = row.as_object().cloned().unwrap_or_default();
                        CreateClientRequest {
                            email_address: string_param(&row, "email_address"),
                            name: optional_string_param(&row, "name"),
                            title: optional_string_param(&row, "title"),
                            company_name: optional_string_param(&row, "company_name"),
                        }
                    })
                    .collect()
            });
            let request = UpdateProjectClientAccessRequestContent {
                grant: optional_int64_list_param(body, "grant"),
                revoke: optional_int64_list_param(body, "revoke"),
                create,
            };
            json(
                account
                    .people()
                    .update_project_client_access(id("projectId"), &request)
                    .await?,
            )
        }
        "EnableProjectClients" => json(
            account
                .people()
                .enable_project_clients(id("projectId"))
                .await?,
        ),
        "DisableProjectClients" => json(
            account
                .people()
                .disable_project_clients(id("projectId"))
                .await?,
        ),

        // --- bookmarks / bubble ups / spotlights ---------------------------------------
        "GetBookmark" => unit(account.bookmarks().get_bookmark(id("recordingId")).await),
        // SPEC §24 link siblings: the case's `link`, as the kind's typed value.
        "GetBookmarkByLink" => json(
            account
                .bookmarks()
                .get_bookmark_by_link(&BookmarkLink::new(link(account, case)?))
                .await?,
        ),
        "BookmarkReadableByLink" => unit(
            account
                .bookmarks()
                .bookmark_readable_by_link(&BookmarkLink::new(link(account, case)?))
                .await,
        ),
        "DeleteBookmarkByLink" => unit(
            account
                .bookmarks()
                .delete_bookmark_by_link(&BookmarkLink::new(link(account, case)?))
                .await,
        ),
        "CreateBubbleUpByLink" => {
            let request = CreateBubbleUpRequestContent {
                at: optional_string_param(body, "at"),
            };
            unit(
                account
                    .bubble_ups()
                    .create_bubble_up_by_link(&BubbleUpLink::new(link(account, case)?), &request)
                    .await,
            )
        }
        "MarkReadableReadByLink" => unit(
            account
                .my_notifications()
                .mark_readable_read_by_link(&UnreadLink::new(link(account, case)?))
                .await,
        ),
        "UnsubscribeByLink" => unit(
            account
                .subscriptions()
                .unsubscribe_by_link(&SubscriptionLink::new(link(account, case)?))
                .await,
        ),
        "CompleteTodoByLink" => unit(
            account
                .todos()
                .complete_by_link(&TodoCompletionLink::new(link(account, case)?))
                .await,
        ),
        "CreateBookmark" => unit(account.bookmarks().create_bookmark(id("recordingId")).await),
        "DeleteBookmark" => unit(account.bookmarks().delete_bookmark(id("recordingId")).await),
        "GetBubbleUp" => unit(account.bubble_ups().get_bubble_up(id("recordingId")).await),
        "CreateBubbleUp" => {
            let request = CreateBubbleUpRequestContent {
                at: optional_string_param(body, "at"),
            };
            unit(
                account
                    .bubble_ups()
                    .create_bubble_up(id("recordingId"), &request)
                    .await,
            )
        }
        "DeleteBubbleUp" => unit(
            account
                .bubble_ups()
                .delete_bubble_up(id("recordingId"))
                .await,
        ),
        "SpotlightRecording" => unit(account.recordings().spotlight(id("recordingId")).await),
        "UnspotlightRecording" => unit(account.recordings().unspotlight(id("recordingId")).await),

        // --- folders -------------------------------------------------------------------
        "ListFolders" => unit(account.folders().list_folders().await),
        "GetFolder" => unit(account.folders().get_folder(id("folderId")).await),
        "CreateFolder" => {
            let request = CreateFolderRequestContent {
                name: optional_string_param(body, "name"),
                project_ids: optional_int64_list_param(body, "project_ids"),
                ..Default::default()
            };
            unit(account.folders().create_folder(&request).await)
        }
        "UpdateFolder" => {
            let request = UpdateFolderRequestContent {
                name: string_param(body, "name"),
            };
            unit(
                account
                    .folders()
                    .update_folder(id("folderId"), &request)
                    .await,
            )
        }
        "DeleteFolder" => unit(account.folders().delete_folder(id("folderId")).await),

        // --- timesheets / reports / timeline -------------------------------------------
        "GetTimesheetEntry" => unit(account.timesheets().get(id("entryId")).await),
        "DestroyTimesheetEntry" => unit(account.timesheets().destroy(id("entryId")).await),
        "UpdateTimesheetEntry" => {
            let non_empty = |key: &str| optional_string_param(body, key).filter(|v| !v.is_empty());
            let request = UpdateTimesheetEntryRequestContent {
                date: non_empty("date")
                    .map(|text| {
                        Date::parse(&text).map_err(|error| {
                            harness(format!("date={text:?} is not a date ({error})"))
                        })
                    })
                    .transpose()?,
                hours: non_empty("hours"),
                description: non_empty("description"),
                ..Default::default()
            };
            unit(account.timesheets().update(id("entryId"), &request).await)
        }
        "GetProjectTimesheet" => {
            let params = timesheets::GetProjectTimesheetParams::default();
            unit(
                account
                    .timesheets()
                    .for_project(id("projectId"), &params)
                    .await,
            )
        }
        "GetProjectTimeline" => {
            let params = timeline::GetProjectTimelineParams::default();
            list(
                account,
                case,
                account
                    .timeline()
                    .project_timeline(id("projectId"), &params)
                    .await,
            )
            .await
        }
        "GetProgressReport" => {
            let params = reports::GetProgressReportParams {
                date: optional_string_param(&case.query_params, "date"),
                since: optional_string_param(&case.query_params, "since"),
                until: optional_string_param(&case.query_params, "until"),
                ..Default::default()
            };
            list(account, case, account.reports().progress(&params).await).await
        }
        "GetPersonProgress" => {
            let params = reports::GetPersonProgressParams {
                page: walk_page_param(case),
            };
            list(
                account,
                case,
                account
                    .reports()
                    .person_progress(id("personId"), &params)
                    .await,
            )
            .await
        }
        "GetPersonProgressPage" => {
            let params = reports::GetPersonProgressParams {
                page: page_param(case),
            };
            let service = account.reports();
            let person_id = id("personId");
            let mut page = service
                .person_progress_page(
                    person_id,
                    &params,
                    continuation_with_origin(account, case).as_deref(),
                )
                .await?;
            for _ in 0..case.follow_next.unwrap_or(0) {
                let Some(next) = page.events.next.clone() else {
                    break;
                };
                page = service
                    .person_progress_page(person_id, &params, Some(&next))
                    .await?;
            }
            let mut meta = page_read_meta(account, &page.events);
            meta.insert("personId".to_string(), json!(page.person.id));
            Ok(Outcome::List {
                meta,
                value: serde_json::to_value(&page.events.items).unwrap_or(Value::Null),
            })
        }
        "GetUpcomingSchedule" => {
            let result = account
                .reports()
                .upcoming(
                    UPCOMING_WINDOW_START,
                    UPCOMING_WINDOW_END,
                    &Default::default(),
                )
                .await?;
            Ok(Outcome::Json(summarize_upcoming(&result)))
        }
        // The merged composites (SPEC §18 "Merged Upcoming Schedule") read their window
        // from the case: the bad-window case depends on it. The case's time_zone query
        // param is the method's zone argument, which it sends on its read.
        "ReportsUpcomingMerged" => {
            let (starts_on, ends_on, zone) = upcoming_window(case);
            let result = account
                .reports()
                .upcoming_merged(&starts_on, &ends_on, zone.as_deref())
                .await?;
            Ok(Outcome::Json(summarize_merged_upcoming(&result)))
        }
        "ReportsMyUpcomingScheduleMerged" => {
            let (starts_on, ends_on, zone) = upcoming_window(case);
            let result = account
                .reports()
                .my_upcoming_schedule_merged(&starts_on, &ends_on, zone.as_deref())
                .await?;
            Ok(Outcome::Json(summarize_merged_upcoming(&result)))
        }

        // --- webhooks / tools ----------------------------------------------------------
        "ListWebhooks" => list(account, case, account.webhooks().list(id("bucketId")).await).await,
        "CreateWebhook" => {
            let request = CreateWebhookRequestContent::new(
                string_param(body, "payload_url"),
                optional_string_list_param(body, "types").unwrap_or_default(),
            );
            unit(account.webhooks().create(id("bucketId"), &request).await)
        }
        "GetTool" => unit(account.tools().get(id("toolId")).await),
        "CreateTool" => {
            let request = CreateToolRequestContent {
                title: optional_string_param(body, "title").filter(|t| !t.is_empty()),
                ..CreateToolRequestContent::new(string_param(body, "tool_type"))
            };
            unit(account.tools().create(id("bucketId"), &request).await)
        }
        "EnableTool" => unit(account.tools().enable(id("toolId")).await),

        // --- uploads -------------------------------------------------------------------
        "CreateUpload" => {
            let request: CreateUploadRequestContent =
                serde_json::from_value(Value::Object(body.clone()))
                    .map_err(|error| harness(format!("CreateUpload body: {error}")))?;
            json(account.uploads().create(id("vaultId"), &request).await?)
        }
        "CreateUploadVersion" => {
            // Presence-bearing: a key the fixture omits never reaches the wire, so an
            // unaddressed description carries forward while "" is sent and clears.
            let request = CreateUploadVersionRequestContent {
                base_name: optional_string_param(body, "base_name"),
                description: optional_string_param(body, "description"),
                notify: optional_string_param(body, "notify"),
                subscriptions: optional_int64_list_param(body, "subscriptions"),
                ..CreateUploadVersionRequestContent::new(string_param(body, "attachable_sgid"))
            };
            unit(
                account
                    .uploads()
                    .create_version(id("uploadId"), &request)
                    .await,
            )
        }
        "UpdateUpload" => {
            let request = UpdateUploadRequestContent {
                description: optional_string_param(body, "description"),
                base_name: optional_string_param(body, "base_name"),
            };
            unit(account.uploads().update(id("uploadId"), &request).await)
        }
        "ListUploadVersions" => {
            list_with(
                account,
                case,
                account.uploads().list_versions(id("uploadId")).await,
                |versions| Ok(summarize_upload_versions(versions)),
            )
            .await
        }

        // --- search / everything -------------------------------------------------------
        // q comes from the case's queryParams when it names one, else None: given a
        // continuation, a page read needs no q (the continuation carries it); with
        // neither, the SDK raises a usage error before any request.
        "SearchPage" => {
            let q = case.query_params.get("q").map(|q| match q {
                Value::String(text) => text.clone(),
                other => other.to_string(),
            });
            let params = search::SearchParams {
                page: page_param(case),
                ..Default::default()
            };
            let service = account.search();
            let mut page = service
                .search_page(
                    q.as_deref(),
                    &params,
                    continuation_with_origin(account, case).as_deref(),
                )
                .await?;
            for _ in 0..case.follow_next.unwrap_or(0) {
                let Some(next) = page.next.clone() else {
                    break;
                };
                page = service.search_page(None, &params, Some(&next)).await?;
            }
            Ok(Outcome::List {
                meta: page_read_meta(account, &page),
                value: summarize_search(&page.items),
            })
        }
        "Search" => {
            list_with(
                account,
                case,
                account
                    .search()
                    .search(SEARCH_QUERY, &search::SearchParams::default())
                    .await,
                |results| Ok(summarize_search(results)),
            )
            .await
        }
        "GetEverythingMessages" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_messages(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingComments" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_comments(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingCheckins" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_checkins(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingForwards" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_forwards(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingFiles" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_files(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingOverdueTodos" => unit(
            account
                .everything()
                .everything_overdue_todos(&Default::default())
                .await,
        ),
        "GetEverythingOverdueCards" => unit(
            account
                .everything()
                .everything_overdue_cards(&Default::default())
                .await,
        ),
        "GetEverythingOpenTodos" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_open_todos(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingCompletedTodos" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_completed_todos(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingUnassignedTodos" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_unassigned_todos(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingNoDueDateTodos" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_no_due_date_todos(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingOpenCards" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_open_cards(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingCompletedCards" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_completed_cards(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingUnassignedCards" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_unassigned_cards(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingNoDueDateCards" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_no_due_date_cards(&Default::default())
                    .await,
            )
            .await
        }
        "GetEverythingNotNowCards" => {
            list(
                account,
                case,
                account
                    .everything()
                    .everything_not_now_cards(&Default::default())
                    .await,
            )
            .await
        }

        // --- forwards / campfires / clients (#588 bucket-scoped spellings) -------------
        "ListForwards" => {
            list(
                account,
                case,
                account
                    .forwards()
                    .list(id("inboxId"), &Default::default())
                    .await,
            )
            .await
        }
        "ListChatbots" => {
            list(
                account,
                case,
                account
                    .campfires()
                    .list_chatbots(id("bucketId"), id("campfireId"))
                    .await,
            )
            .await
        }
        "GetChatbot" => unit(
            account
                .campfires()
                .get_chatbot(id("bucketId"), id("campfireId"), id("chatbotId"))
                .await,
        ),
        "CreateChatbot" => {
            let request = CreateChatbotRequestContent {
                service_name: string_param(body, "service_name"),
                command_url: optional_string_param(body, "command_url"),
            };
            unit(
                account
                    .campfires()
                    .create_chatbot(id("bucketId"), id("campfireId"), &request)
                    .await,
            )
        }
        "UpdateChatbot" => {
            let request = UpdateChatbotRequestContent {
                service_name: string_param(body, "service_name"),
                command_url: optional_string_param(body, "command_url"),
            };
            unit(
                account
                    .campfires()
                    .update_chatbot(id("bucketId"), id("campfireId"), id("chatbotId"), &request)
                    .await,
            )
        }
        "DeleteChatbot" => unit(
            account
                .campfires()
                .delete_chatbot(id("bucketId"), id("campfireId"), id("chatbotId"))
                .await,
        ),
        "ListClientApprovals" => {
            list(
                account,
                case,
                account
                    .client_approvals()
                    .list(id("bucketId"), &Default::default())
                    .await,
            )
            .await
        }
        "ListClientCorrespondences" => {
            list(
                account,
                case,
                account
                    .client_correspondences()
                    .list(id("bucketId"), &Default::default())
                    .await,
            )
            .await
        }
        "ListClientReplies" => {
            list(
                account,
                case,
                account
                    .client_replies()
                    .list(id("bucketId"), id("recordingId"), &Default::default())
                    .await,
            )
            .await
        }
        "GetClientReply" => unit(
            account
                .client_replies()
                .get(id("bucketId"), id("recordingId"), id("replyId"))
                .await,
        ),

        other => Err(harness(format!("unknown operation: {other}"))),
    }
}

/// A date the fixture carries, as the typed request spells it. A raw replace has no way to
/// spell the `""` clear — that is the composites' carve-out (SPEC §18) — so an empty
/// string here is a fixture asking for something this arm cannot send.
fn date_param(params: &Params, key: &str) -> Result<Option<Date>, Error> {
    optional_string_param(params, key)
        .map(|text| {
            Date::parse(&text)
                .map_err(|error| harness(format!("{key}={text:?} is not a date ({error})")))
        })
        .transpose()
}

/// A date the fixture carries for an update or edit composite or an `x-basecamp-clearable`
/// request member: `""` is the clear, anything else a date the request sets.
fn date_change_param(params: &Params, key: &str) -> Result<Option<DateChange>, Error> {
    optional_string_param(params, key)
        .map(|text| {
            if text.is_empty() {
                Ok(DateChange::Clear)
            } else {
                Date::parse(&text).map(DateChange::On)
            }
        })
        .transpose()
}

/// An id the fixture carries for an `x-basecamp-clearable` member: absent leaves it alone,
/// `""` clears it, an integer sets it, and anything else is a harness error.
fn id_change_param(params: &Params, key: &str) -> Result<Option<IdChange>, Error> {
    params
        .get(key)
        .map(|value| {
            serde_json::from_value(value.clone())
                .map_err(|error| harness(format!("{key}={value} is not an id change ({error})")))
        })
        .transpose()
}

/// A to-do's repetition schedule the fixture carries, decoded into the typed value the
/// request sends: absent stays absent, and a shape the type cannot hold is a harness error
/// rather than a silent drop.
fn repetition_schedule_param(
    params: &Params,
) -> Result<Option<TodoRepetitionScheduleAttributes>, Error> {
    params
        .get("repetition_schedule_attributes")
        .map(|value| {
            serde_json::from_value(value.clone()).map_err(|error| {
                harness(format!(
                    "repetition_schedule_attributes={value} is not a schedule ({error})"
                ))
            })
        })
        .transpose()
}

/// A required integer read without rounding: a fixture id past 2^53 must survive.
fn exact_int64(params: &Params, key: &str) -> Result<i64, Error> {
    match params.get(key) {
        None => Err(harness(format!("{key} is required"))),
        Some(value) => value
            .as_i64()
            .ok_or_else(|| harness(format!("{key} must be an integer"))),
    }
}

/// Absent answers `None`; present-but-not-an-integer is still an error.
/// Which form a schedule entry bound was read in, the summary key every runner
/// reports for it.
fn flexible_time_form(bound: &FlexibleTime) -> &'static str {
    match bound.value() {
        Some(FlexibleTimeValue::Date(_)) => "date",
        Some(FlexibleTimeValue::DateTime(_)) => "date-time",
        None => "neither",
    }
}

fn optional_exact_int64(params: &Params, key: &str) -> Result<Option<i64>, Error> {
    match params.get(key) {
        None => Ok(None),
        Some(value) => value
            .as_i64()
            .map(Some)
            .ok_or_else(|| harness(format!("{key} must be an integer"))),
    }
}

// --- summaries ---------------------------------------------------------------------------

/// Flattens a poll page into top-level scalars; null and absence become boolean
/// predicates because a responseBody path is a top-level key only.
fn summarize_event_feed_page(page: &PollEventsResponseContent) -> Value {
    let mut summary = json!({
        "event_count": page.events.len(),
        "position": page.position,
        "has_next": page.next.as_deref().is_some_and(|next| !next.is_empty()),
    });
    let Some(first) = page.events.first() else {
        return summary;
    };
    summary["first_event_id"] = json!(first.id);
    summary["first_event_type"] = json!(first.event_type);
    summary["first_recording_id"] = json!(first.recording_id);
    summary["first_performed_by_null"] = json!(first.performed_by_id.is_none());
    summary["first_has_details"] = json!(first.details.is_some());
    for event in &page.events {
        // `details` is a verbatim document (serde_json::Value); read the members the fixture pins.
        let Some(details) = event.details.as_ref().and_then(Value::as_object) else {
            continue;
        };
        let int = |key: &str| details.get(key).and_then(Value::as_i64);
        let string = |key: &str| details.get(key).and_then(Value::as_str);
        let explicit_null = |key: &str| details.get(key).is_some_and(Value::is_null);
        if let Some(boost_id) = int("boost_id") {
            if explicit_null("boosted_event_id") && explicit_null("boosted_event_type") {
                // A boost on the recording itself: both boosted_* members are explicit nulls.
                summary["recording_boost_id"] = json!(boost_id);
                summary["recording_boost_nulls"] = json!(true);
            } else {
                summary["boost_id"] = json!(boost_id);
                if let Some(performer) = event.performed_by_id {
                    summary["boost_performed_by_id"] = json!(performer);
                }
                if let Some(boosted) = int("boosted_event_id") {
                    summary["boosted_event_id"] = json!(boosted);
                }
                if let Some(boosted_type) = string("boosted_event_type") {
                    summary["boosted_event_type"] = json!(boosted_type);
                }
            }
        }
        if let Some(column) = int("column_id") {
            summary["moved_column_id"] = json!(column);
        }
        if let Some(previous) = int("previous_column_id") {
            summary["moved_previous_column_id"] = json!(previous);
        }
    }
    summary
}

fn summarize_inbox_page(page: &PollInboxResponseContent) -> Value {
    let mut summary = json!({
        "item_count": page.items.len(),
        "position": page.position,
        "has_next": page.next.as_deref().is_some_and(|next| !next.is_empty()),
    });
    let (Some(first), Some(last)) = (page.items.first(), page.items.last()) else {
        return summary;
    };
    summary["first_addressing_id"] = json!(first.addressing_id);
    summary["first_reason"] = json!(first.reason);
    summary["first_event_id"] = json!(first.event.id);
    summary["first_event_type"] = json!(first.event.event_type);
    summary["last_addressing_id"] = json!(last.addressing_id);
    summary["last_reason"] = json!(last.reason);
    summary
}

fn summarize_projects(projects: &[Project]) -> Value {
    json!({
        "project_count": projects.len(),
        "first_project_id": projects.first().map_or(0, |p| p.id),
        "last_project_id": projects.last().map_or(0, |p| p.id),
    })
}

fn summarize_pings(pings: &[Ping]) -> Value {
    json!({
        "ping_count": pings.len(),
        "first_ping_id": pings.first().map_or(0, |p| p.id),
        "last_ping_id": pings.last().map_or(0, |p| p.id),
        "first_ping_room_url": pings.first().map_or("", |p| p.room_url.as_str()),
    })
}

fn summarize_template_library_todolists(library: &TemplateLibraryTodolists) -> Value {
    let mut summary = json!({
        "bucket_id": library.bucket.id,
        "todoset_id": library.todoset.id,
    });
    if let Some(first) = library.todolists.first() {
        summary["first_todolist_id"] = json!(first.id);
    }
    summary
}

fn summarize_template_library_card_tables(library: &TemplateLibraryCardTables) -> Value {
    let mut summary = json!({
        "bucket_id": library.bucket.id,
        "has_kanban_boardset": library.kanban_boardset.is_some(),
        "card_tables_count": library.card_tables.len(),
    });
    if let Some(boardset) = &library.kanban_boardset {
        summary["kanban_boardset_id"] = json!(boardset.id);
    }
    if let Some(first) = library.card_tables.first() {
        summary["first_card_table_id"] = json!(first.id);
    }
    summary
}

fn summarize_card_table(card_table: &CardTable) -> Value {
    let mut summary = json!({
        "id": card_table.id,
        "title": card_table.title,
        "lists_count": card_table.lists.as_ref().map_or(0, Vec::len),
    });
    if let Some(parent) = &card_table.parent {
        summary["parent_id"] = json!(parent.id);
    }
    if let Some(position) = card_table.position {
        summary["position"] = json!(position);
    }
    summary
}

fn summarize_template_library_copy(copy: &TemplateLibraryCopy) -> Value {
    let mut summary = json!({ "id": copy.id, "status": copy.status });
    if let Some(todolist) = &copy.destination_todolist {
        summary["destination_todolist_id"] = json!(todolist.id);
    }
    if let Some(card_table) = &copy.destination_card_table {
        summary["destination_card_table_id"] = json!(card_table.id);
    }
    summary
}

fn summarize_templatification(templatification: &Templatification) -> Value {
    let mut summary = json!({ "id": templatification.id, "status": templatification.status });
    if let Some(todolist) = &templatification.destination_todolist {
        summary["destination_todolist_id"] = json!(todolist.id);
    }
    if let Some(card_table) = &templatification.destination_card_table {
        summary["destination_card_table_id"] = json!(card_table.id);
    }
    summary
}

fn summarize_todolist(todolist: &Todolist) -> Value {
    json!({ "id": todolist.id, "title": todolist.title })
}

fn summarize_upcoming(result: &GetUpcomingScheduleResponseContent) -> Value {
    let mut summary = json!({
        "schedule_entries_count": result.schedule_entries.len(),
        "recurring_occurrences_count": result.recurring_schedule_entry_occurrences.len(),
        "assignables_count": result.assignables.len(),
    });
    if let Some(entry) = result.schedule_entries.first() {
        summary["entry_summary"] = json!(entry.summary);
        summary["entry_recurring"] = json!(entry.recurring);
        summary["entry_bucket_name"] = json!(entry.bucket.name);
        summary["entry_starts_at_form"] = json!(flexible_time_form(&entry.starts_at));
    }
    if let Some(occurrence) = result.recurring_schedule_entry_occurrences.first() {
        summary["occurrence_recurring"] = json!(occurrence.recurring);
        summary["occurrence_all_day"] = json!(occurrence.all_day);
        summary["occurrence_starts_at_form"] = json!(flexible_time_form(&occurrence.starts_at));
        summary["occurrence_starts_at"] = json!(
            occurrence
                .starts_at
                .date()
                .map(|d| d.to_string())
                .unwrap_or_default()
        );
    }
    if let Some(assignable) = result.assignables.first() {
        summary["assignable_content"] = json!(assignable.content);
        summary["assignable_type"] = json!(assignable.r#type);
        summary["assignable_parent_title"] = json!(assignable.parent.title);
        summary["assignable_completion_url"] = json!(assignable.completion_url);
    }
    summary
}

/// The case's `window_starts_on` and `window_ends_on` query params, as given, and its
/// `time_zone` when it names one: the composite's zone argument, which it never sends.
fn upcoming_window(case: &TestCase) -> (String, String, Option<String>) {
    (
        string_param(&case.query_params, "window_starts_on"),
        string_param(&case.query_params, "window_ends_on"),
        optional_string_param(&case.query_params, "time_zone"),
    )
}

fn summarize_merged_upcoming(result: &MergedUpcomingSchedule) -> Value {
    let order = result
        .schedule_entries
        .iter()
        .map(|entry| format!("{}/{}", entry.id, entry.comments_count))
        .collect::<Vec<_>>()
        .join(",");
    let assignable_ids = result
        .assignables
        .iter()
        .map(|assignable| assignable.id.to_string())
        .collect::<Vec<_>>()
        .join(",");
    json!({
        "schedule_entries_count": result.schedule_entries.len(),
        "order": order,
        "assignables_count": result.assignables.len(),
        "assignable_ids": assignable_ids,
    })
}

fn summarize_upload_versions(versions: &[UploadVersion]) -> Value {
    let current_count = versions
        .iter()
        .filter(|v| v.upload.as_ref().is_some_and(|u| u.current))
        .count();
    let mut summary = json!({
        "versions_count": versions.len(),
        "current_count": current_count,
    });
    if let (Some(first), Some(last)) = (versions.first(), versions.last()) {
        summary["first_action"] = json!(first.action);
        if let Some(upload) = &first.upload {
            summary["first_filename"] = json!(upload.filename);
            summary["first_content_type"] = json!(upload.content_type);
            summary["first_byte_size"] = json!(upload.byte_size);
            summary["first_current"] = json!(upload.current);
        }
        summary["last_action"] = json!(last.action);
        summary["last_has_upload"] = json!(last.upload.is_some());
    }
    summary
}

/// One group per branch of BC3's polymorphic search projection; see the Go runner's
/// `summarizeSearch` for why each hit is selected by predicate and reported as booleans.
fn summarize_search(results: &[SearchResult]) -> Value {
    let find = |pred: &dyn Fn(&SearchResult) -> bool| results.iter().find(|r| pred(r));
    let non_empty = |s: &Option<String>| s.as_deref().is_some_and(|s| !s.is_empty());
    let text = |s: &Option<String>| s.clone().unwrap_or_default();
    let int = |n: Option<i32>| n.unwrap_or_default();

    let mut summary = json!({
        "result_count": results.len(),
        "bubble_up_url_count": results.iter().filter(|r| non_empty(&r.bubble_up_url)).count(),
        "generic_type": "",
        "attachment_has_content": false,
        "attachment_has_description": false,
        "attachment_filename": "",
        "attachment_content_type": "",
        "attachment_byte_size": 0,
        "attachment_previewable": false,
        "attachment_width": 0,
        "attachment_height": 0,
        "upload_line_type": "",
        "upload_boosts_count": 0,
        "upload_attachment_filename": "",
        "upload_attachment_has_title": false,
        "upload_attachment_has_id": false,
        "upload_attachment_has_sgid": false,
        "needle_type": "",
        "needle_color": "",
        "needle_position": 0,
        "needle_comments_count": 0,
        "needle_comment_count": 0,
        "needle_boosts_count": 0,
        "needle_attachment_has_id": false,
        "needle_attachment_has_sgid": false,
        "needle_attachment_width": 0,
        "kanban_type": "",
        "kanban_position": 0,
        "kanban_cards_count": 0,
        "kanban_comment_count": 0,
        "kanban_subscriber_count": 0,
        "kanban_has_color": false,
        "kanban_has_on_hold": false,
        "kanban_on_hold_cards_count": 0,
    });
    for key in ["id", "title", "type", "url", "app_url"] {
        summary[format!("generic_has_{key}")] = json!(false);
        summary[format!("attachment_has_{key}")] = json!(false);
    }

    if let Some(g) = find(&|r| non_empty(&r.r#type)) {
        summary["generic_type"] = json!(text(&g.r#type));
        summary["generic_has_id"] = json!(g.id.is_some_and(|id| id != 0));
        summary["generic_has_title"] = json!(non_empty(&g.title));
        summary["generic_has_type"] = json!(true);
        summary["generic_has_url"] = json!(non_empty(&g.url));
        summary["generic_has_app_url"] = json!(non_empty(&g.app_url));
    }
    if let Some(a) = find(&|r| !non_empty(&r.r#type)) {
        summary["attachment_has_id"] = json!(a.id.is_some_and(|id| id != 0));
        summary["attachment_has_title"] = json!(non_empty(&a.title));
        summary["attachment_has_type"] = json!(false);
        summary["attachment_has_url"] = json!(non_empty(&a.url));
        summary["attachment_has_app_url"] = json!(non_empty(&a.app_url));
        summary["attachment_has_content"] = json!(a.content.is_some());
        summary["attachment_has_description"] = json!(a.description.is_some());
        summary["attachment_filename"] = json!(text(&a.filename));
        summary["attachment_content_type"] = json!(text(&a.content_type));
        summary["attachment_byte_size"] = json!(a.byte_size.unwrap_or_default());
        summary["attachment_previewable"] = json!(a.previewable.unwrap_or_default());
        summary["attachment_width"] = json!(int(a.width));
        summary["attachment_height"] = json!(int(a.height));
    }
    if let Some(u) = find(&|r| r.r#type.as_deref() == Some("Chat::Lines::Upload")) {
        summary["upload_line_type"] = json!(text(&u.r#type));
        summary["upload_boosts_count"] = json!(int(u.boosts_count));
        if let Some(att) = u.attachments.as_ref().and_then(|a| a.first()) {
            summary["upload_attachment_filename"] = json!(att.filename);
            summary["upload_attachment_has_title"] = json!(non_empty(&att.title));
            summary["upload_attachment_has_id"] = json!(att.id.is_some_and(|id| id != 0));
            summary["upload_attachment_has_sgid"] = json!(non_empty(&att.sgid));
        }
    }
    if let Some(n) = find(&|r| r.r#type.as_deref() == Some("Gauge::Needle")) {
        summary["needle_type"] = json!(text(&n.r#type));
        summary["needle_color"] = json!(text(&n.color));
        summary["needle_position"] = json!(int(n.position));
        summary["needle_comments_count"] = json!(int(n.comments_count));
        summary["needle_comment_count"] = json!(int(n.comment_count));
        summary["needle_boosts_count"] = json!(int(n.boosts_count));
        if let Some(att) = n.attachments.as_ref().and_then(|a| a.first()) {
            summary["needle_attachment_has_id"] = json!(att.id.is_some_and(|id| id != 0));
            summary["needle_attachment_has_sgid"] = json!(non_empty(&att.sgid));
            summary["needle_attachment_width"] = json!(int(att.width));
        }
    }
    if let Some(k) = find(&|r| r.r#type.as_deref() == Some("Kanban::Column")) {
        summary["kanban_type"] = json!(text(&k.r#type));
        summary["kanban_position"] = json!(int(k.position));
        summary["kanban_cards_count"] = json!(int(k.cards_count));
        summary["kanban_comment_count"] = json!(int(k.comment_count));
        summary["kanban_subscriber_count"] = json!(k.subscribers.as_ref().map_or(0, Vec::len));
        summary["kanban_has_color"] = json!(non_empty(&k.color));
        summary["kanban_has_on_hold"] = json!(k.on_hold.is_some());
        summary["kanban_on_hold_cards_count"] =
            json!(k.on_hold.as_ref().map_or(0, |h| h.cards_count));
    }
    summary
}
