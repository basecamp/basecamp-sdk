# basecamp-sdk

The Rust client for the [Basecamp API](https://github.com/basecamp/bc3-api), generated from
the Smithy model in this repository's `spec/`: every wire operation, every request and
response shape, and every operation's retry, idempotency and pagination behaviour come from
`openapi.json` and `behavior-model.json`. The hand-written part is the plumbing they share —
authentication, retries, pagination, the two-hop download, OAuth — and the SPEC §18
composites.

**Upgrading?** Read [MIGRATING.md](https://github.com/basecamp/basecamp-sdk/blob/main/MIGRATING.md) first, for every release you cross. It says what each one asks of your app, starting with what no compiler will tell you.

Basecamp keeps every field an update leaves out (bc3#15113). The `update` methods on to-dos,
to-do lists, documents, schedule entries and cards are one PUT of exactly the fields you
set; a field you leave unset is unchanged. `update_entry` reads the entry first, only to
refuse a recurring one, whose PUT Basecamp would redirect. `replace` writes the whole writable state: it
sends every clearable field you leave unset as cleared. `edit` reads the record, hands your
closure its writable state behind setters, and PUTs only the fields the closure set (a
setter call counts even when it writes the value it read); a closure that sets none sends
no PUT.

Project detail includes the optional logo; see [project logo upload, removal and authenticated download](https://github.com/basecamp/basecamp-sdk/blob/main/PROJECT-LOGOS.md).

```toml
[dependencies]
basecamp-sdk = "0.18"
tokio = { version = "1", features = ["full"] }
```

## First call

```rust,no_run
use basecamp_sdk::{Client, Config};

#[tokio::main]
async fn main() -> Result<(), basecamp_sdk::Error> {
    let client = Client::builder(Config::default())
        .access_token(std::env::var("BASECAMP_TOKEN").expect("BASECAMP_TOKEN"))
        .build()?;
    let account =
        client.for_account(std::env::var("BASECAMP_ACCOUNT_ID").expect("BASECAMP_ACCOUNT_ID"));

    for project in account.projects().list(&Default::default()).await?.iter() {
        println!("{} ({})", project.name, project.id);
    }
    Ok(())
}
```

Services hang off an [`AccountClient`]: `account.projects()`,
`account.todos()`, `account.cards()` and so on, one per Basecamp service. Every method maps
to one operation of the model; the routes themselves are public data under
[`routes`].

## Pagination

A paginated read answers a [`Page`]: the first page's items plus the cursor
Basecamp handed out. Follow it a page at a time with
[`AccountClient::next_page`], or collect the whole
collection with [`AccountClient::collect_all`], which
stops at the client's page cap and says so in [`ListMeta::truncated`](crate::ListMeta).
[`AccountClient::pages`] and
[`AccountClient::items`] walk lazily as streams; the item
stream ends with a `usage` error when the cap leaves a page unread. A read whose page is
an envelope around the collection gathers the same way: its generated shape implements
[`PageItems`]. A `Link` header pointing off the API origin
is refused, never followed.

To read one page per call — a cache that revalidates page by page, an infinite scroll —
every `Link`-paginated read has a page sibling named with `_page` (`list_page`,
`person_progress_page`, …). It sends exactly one request and answers a [`PageRead`]:
that page's items, `total_count` (`None` when the server sent no `X-Total-Count`, or one
that is not a non-negative integer), and `next`, a plain-string continuation to store and
pass back for the following page. A wrapped read's sibling answers the walk's wrapper
instead: `person_progress_page` returns `GetPersonProgressPage { person, events }`, with
`events` the `PageRead<TimelineEvent>`. A non-empty continuation wins: the call's filters
and `page` are ignored and the continuation's own query is sent; an empty one (or `None`)
reads the first page. A continuation off the client's `base_url` origin is refused before
anything is sent. The record SPEC §8 calls `Page<T>` is `PageRead` here, because [`Page`]
is already the walk's public cursor type and renaming it would break every walking caller.

```rust,no_run
# async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
let first = account.projects().list_page(&Default::default(), None).await?;
let stored: Option<String> = first.next.clone(); // persist it as is
if let Some(continuation) = stored.as_deref() {
    let second = account
        .projects()
        .list_page(&Default::default(), Some(continuation))
        .await?;
    println!("{} more, next page: {}", second.items.len(), second.has_next());
}
# Ok(())
# }
```

## Server-provided links

Basecamp hands out URLs for acting on a resource — a recording's `bookmark_url`, a
notification's `unread_url`, a to-do's `completion_url` (SPEC §24). Each model keeps the
string and answers it as a typed link (`bookmark_link()`, `unread_link()`, …), and each
operation that acts on a kind of link has a `_by_link` sibling that sends it there, through
the same hooks, retries, error mapping, request options and executor as the id-addressed
method. A link is checked first — on the client's Basecamp, in this account, of the right kind — and
refused with a `usage` error before anything is sent or any executor is called. A link you stored is a link again with `BookmarkLink::new(stored)`.

```rust,no_run
use basecamp_sdk::links::UnreadLink;

# async fn example(account: &basecamp_sdk::AccountClient, recording: &basecamp_sdk::models::Recording, stored: String) -> Result<(), basecamp_sdk::Error> {
if let Some(link) = recording.bookmark_link() {
    account.bookmarks().bookmark_readable_by_link(&link).await?;
}
account.my_notifications().mark_readable_read_by_link(&UnreadLink::new(stored)).await?;
# Ok(())
# }
```

Production needs no setup. A staging, beta or local Basecamp writes some links on
a web host of its own, so list that web origin in [`web_origins`](crate::ClientBuilder::web_origins):

```rust,no_run
use basecamp_sdk::{Client, Config};

# fn example() -> Result<(), basecamp_sdk::Error> {
let config = Config::default().with_base_url("https://staging-api.example.com");
let client = Client::builder(config)
    .access_token("token")
    .web_origins(["https://staging.example.com"])
    .build()?;
# Ok(())
# }
```

An entry is a scheme and a host, with its port if it has one and no path, matched
exactly; plain http needs localhost or a development host. `build` refuses a malformed
one with `usage`.
Nothing is ever sent to a listed origin: a link's request goes to the base URL's
origin. URL resolving accepts the same list.

## Resolving Basecamp URLs

A deep link, a push notification's target or an `app_url` names a resource by URL.
[`resolve_url`](crate::AccountClient::resolve_url) says which read it addresses, offline,
from a route table generated from the spec, and never guesses (SPEC §25):

```rust,no_run
use basecamp_sdk::{ResolvedUrl, ResourceKind};

# async fn example(account: &basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
let url = "https://app.basecamp.com/5951425/buckets/41/todos/1069#__recording_1071";
// Only a malformed entry of `origins` is an error; every URL answers a `ResolvedUrl`.
match account.resolve_url(url, &[])? {
    ResolvedUrl::Resource(r) if r.kind() == ResourceKind::Todo => {
        if let Some(todo_id) = r.id("todoId") {
            let _todo = account.todos().get(todo_id).await?;
        }
        // r.anchor(), when set, is the recording the page was scrolled to (a comment,
        // say): read it with `account.recordings().get(id)`.
    }
    ResolvedUrl::Resource(r) => {
        // r.operation() names the generated read ("GetMessage"); r.params() its ids.
        // r.has_unapplied_query() is true when a report or listing link carried a query
        // (a timesheet's dates) the reference doesn't: apply it, or open the URL instead.
        let _ = r;
    }
    ResolvedUrl::OtherAccount { account_id } => {
        // Hand it to the client for `account_id`; it is never resolved against this one.
        let _ = account_id;
    }
    ResolvedUrl::Unrecognized { .. } => {
        // This client's Basecamp, but no modeled read: open it in a web view.
    }
    ResolvedUrl::Foreign => {
        // Not on one of this client's origins: apply the app's policy for external links.
    }
    ResolvedUrl::Invalid => {
        // Not a URL to open.
    }
}
# Ok(())
# }
```

URLs on any production Basecamp host (`https://` on the default port: `3.basecampapi.com`,
`api.basecamp.com`, `3.basecamp.com`, `app.basecamp.com`) resolve for a client on any of them (https, default port); list a staging or
local bc3's app origin in `web_origins`, or pass it to one call in `origins`
(`&["https://staging.example.com"]`). A plain `http`
origin is accepted only for localhost or a [development host](crate::ClientBuilder::development_http_hosts).
Paths the table does not know (collection pages, `edit` pages, a reply whose read needs its
parent) are `Unrecognized`. A resolved account id is zero-padded to seven digits, as bc3
writes it in a path: build that account's client with it.

## Errors

Every call answers a [`Result<T, Error>`](crate::Error). The error carries the SPEC §6
record: a [`code`](crate::Error::code), the message and hint, the HTTP status, whether the
call is retryable and the `Retry-After` the server named, the request id, and — on a 400/422 —
the structured [`field_errors`](crate::Error::field_errors).

## Retries

Retries follow SPEC §7's three gates: the HTTP method's own idempotency, the model's
`idempotent` flag for a POST, and the operation's declared `retry_on` statuses. Attempts are
`min(client cap, operation max)`; a `Retry-After` header is honoured at every retried status,
and the local backoff is exponential with a 30 s ceiling and 100 ms of jitter. A 401 is
replayed once after the token provider refreshes, spending an attempt. A create (a POST
whose model is not `idempotent`) joins them while the API origin says it honours
`Idempotency-Key`; see below.

## Read-your-writes and idempotency keys

Against today's servers two things change on the wire: one `Idempotency-Key` header on each
create (a POST not marked `idempotent`), which those servers ignore, and one `GetMyProfile`
after a create's lost response on a client that has had no 2xx yet. The rest switches on
when a server starts sending the headers below (SPEC §13).

**Read-your-writes.** A response may carry a `Fresh-After` token: the server's word that a
read carrying it will see what that request wrote. The client keeps the tokens in a jar
shared by every [`AccountClient`] derived from it, and sends the live ones (each lives 15 s)
on its GETs and HEADs as `Fresh-After`, with `Cache-Control: no-cache` unless the request
already has a `Cache-Control`. A header of your own replaces either. Nothing is sent on writes,
on a cache-only read (`Cache-Control: only-if-cached`), or off the client's origin.

A read that must have seen your writes asks for it with [`FreshnessMode::Require`]: a
successful answer the server did not mark `Freshness: fresh` fails with
[`ErrorCode::NotConfirmed`] (`not_confirmed`), and [`Error::freshness`] says what it marked
instead. On a walk, the first page not confirmed fails the walk. [`FreshnessMode::Omit`] sends
no token.

```rust,no_run
use basecamp_sdk::{AccountClient, Error, ErrorCode, FreshnessMode, RequestOptions};

async fn read_back(account: &AccountClient, todo_id: i64) -> Result<(), Error> {
    let confirmed =
        account.with_request_options(RequestOptions::new().freshness(FreshnessMode::Require));
    match confirmed.todos().get(todo_id).await {
        Ok(todo) => println!("{}", todo.content),
        Err(error) if error.code() == ErrorCode::NotConfirmed => {
            println!("not caught up yet: {:?}", error.freshness());
        }
        Err(error) => return Err(error),
    }
    Ok(())
}
```

Traffic the SDK does not send (a web view, your own networking) shares the jar through
[`Client::fresh_after`]: [`tokens`](crate::FreshAfterJar::tokens) to send,
[`absorb`](crate::FreshAfterJar::absorb) a token it received, and
[`clear`](crate::FreshAfterJar::clear) on sign-out.

**Idempotency keys.** Each create carries an `Idempotency-Key`: a quoted lowercase version 7
UUID, whose first 48 bits are the time it was minted, minted once per call, so every retry and
the replay after a refreshed 401 send the same one. A server refuses a key older than its
window without running it, so a forgotten key can never create twice. To make a create safe
across a restart (an outbox), mint your own version 7 UUID at the write's first send, persist
it with the pending record, and pass it as a caller header on every send; it is sent exactly
as given, bare or quoted. Only a value no header can carry as a key (empty, over 257
characters, or with a character outside printable ASCII) fails with `usage` before anything is
sent.

```rust,no_run
use basecamp_sdk::{AccountClient, Error, RequestOptions};

async fn create_once(
    account: &AccountClient,
    todolist_id: i64,
    body: &basecamp_sdk::models::CreateTodoRequestContent,
    persisted_key: &str, // e.g. "\"00000000-0000-7000-8000-000000000001\""
) -> Result<(), Error> {
    let keyed = account
        .with_request_options(RequestOptions::new().header("Idempotency-Key", persisted_key));
    keyed.todos().create(todolist_id, body).await?;
    Ok(())
}
```

Whether the API origin honours keys is one thing the client (and every account client
derived from it) learns from responses: unknown at first, honoured once any response carries
`Idempotency-Key-Honored: ?1`, and not honoured once a 2xx arrives without it. While it is
honoured, a create retries as its declared retry block allows, on network errors too, and on
a 409 whose body's `code` is `idempotency_in_progress` (the first attempt still running,
`Retry-After` honoured); any other 409 is final. Otherwise a create is sent once. While it is
unknown, a create whose answer was lost after it was sent sends one `GetMyProfile` on the same
account, carrying no key and no `Fresh-After`, to find out; if that answer advertises keys,
the create is resent under the same key, and otherwise its own error surfaces. A status, a 5xx
included, is an answer and sends no probe. It probes only while the call could still resend: a client
whose `max_retries` is 1, a connection that was never made, a timed-out attempt (never
retried) and a spent operation deadline all surface at once, and no probe goes out under an
app executor.

Every error a create fails with names the key it sent, [`Error::idempotency_key`], so a person
or an agent can resend under it within the server's window; a create's lost answer is a
`network` error that is not marked retryable, since resent blind to a server that ignores keys
it happens twice. A refusal that leaves the outcome unknown (a 409 `idempotency_outcome_unknown`
or `idempotency_unreplayable`, a 410 `idempotency_key_expired`) is
[`ErrorCode::OutcomeUnknown`] (`outcome_unknown`, exit 7): check whether the create happened,
or resend under the same key. A 400 `idempotency_unsupported` refusing a key the SDK minted is
answered by sending the create once more without one; a caller's key fails as any 400.

## Bring your own HTTP client

The SDK sends every API request on one [`HttpClient`]. The `reqwest` feature (on by default)
ships one over rustls; with `--no-default-features` an application supplies its own.

A download's second hop is the exception (SPEC §14 "Hop Transports"). Hop 1, the
authenticated API GET, goes on your client like any API request; the signed storage URL it
redirects to is itself the credential, so hop 2 never goes on a client given to
[`ClientBuilder::http_client`], which may add credentials, cookies or headers of its own.
It goes out bare on a client the SDK builds, or on one you name with
[`ClientBuilder::signed_download_client`]. Name one to keep your proxy, root certificates or
pinning on hop 2 (build a second [`ReqwestClient`](crate::http::ReqwestClient) from the same
settings, minus any default headers), or to download at all without the `reqwest` feature:
with neither, a download that redirects fails with `usage`.

Hop 2 is bounded where nothing arrives, never as a whole: the configured timeout bounds the
wait for the storage host to answer and each wait for the next piece of the file, on
whichever client carries it, so a large file on a slow link that keeps arriving downloads.
A total timeout set on a client you name still applies to it, so leave one off that client
(`connect_timeout` bounds its connection without capping the download).

```rust,no_run
use basecamp_sdk::http::ReqwestClient;
use basecamp_sdk::{Client, Config};

fn build(token: &str) -> Result<Client, Box<dyn std::error::Error>> {
    let proxy = reqwest::Proxy::all("http://proxy.internal:3128")?;
    let timeout = std::time::Duration::from_secs(30);
    let settings = || reqwest::Client::builder().proxy(proxy.clone());
    Client::builder(Config::default())
        .access_token(token)
        .http_client(ReqwestClient::from_builder(settings().timeout(timeout))?)
        .signed_download_client(ReqwestClient::from_builder(settings().connect_timeout(timeout))?)
        .build()
        .map_err(Into::into)
}
```

### Per-call request options

A transport of your own often needs to know something about one call — a cache policy,
a tracing tag. [`AccountClient::with_request_options`] gives a copy of the client whose
calls carry a [`RequestOptions`]: opaque values keyed by their own type, which the SDK never
reads or sends; extra headers; and a `configure` hook over the native request. Every request
such a call makes — each retry, the replay after a refreshed 401, every page of a walk —
reaches [`HttpClient::send_with_options`] with them, after the caller's headers are set and
`configure` has run. The trait's default forwards to `send`, so an existing transport is
unaffected; calls with no options still go through `send`.

```rust,no_run
use async_trait::async_trait;
use basecamp_sdk::http::{Body, HttpClient, Request, ReqwestClient, Response};
use basecamp_sdk::{AccountClient, Error, RequestOptions};
use bytes::Bytes;

/// The application's own key: the SDK carries it, only the transport reads it.
#[derive(Clone)]
enum CachePolicy {
    CacheThenNetwork,
}

struct AppTransport {
    inner: ReqwestClient,
}

#[async_trait]
impl HttpClient for AppTransport {
    async fn send(&self, request: Request<Bytes>) -> Result<Response<Body>, Error> {
        self.inner.send(request).await
    }

    async fn send_with_options(
        &self,
        request: Request<Bytes>,
        options: &RequestOptions,
    ) -> Result<Response<Body>, Error> {
        if let Some(CachePolicy::CacheThenNetwork) = options.get::<CachePolicy>() {
            // answer from the application's cache when it can
        }
        self.inner.send(request).await
    }
}

async fn home_screen(account: &AccountClient) -> Result<(), Error> {
    let options = RequestOptions::new()
        .value(CachePolicy::CacheThenNetwork)
        .header("X-Request-Tag", "home-screen");
    let projects = account
        .with_request_options(options)
        .projects()
        .list(&Default::default())
        .await?;
    println!("{} project(s)", projects.len());
    Ok(())
}
```

`Authorization`, `User-Agent`, `Accept` and `Content-Type` are the SDK's as far as caller
headers go: a caller header naming one, two names that differ only by case, or a header that
could not be sent safely fails the call with a `usage` error before any request. The
`configure` hook is the escape hatch: it runs last on every request, after the SDK's own
headers and credentials, so it can replace an owned header. It cannot change the request's
origin (scheme, host or port), its method, or its `Idempotency-Key` (add, remove or change
one); a hook that does fails the call with a `usage` error and that request is not sent, on a
retry too. A caller who wants their own key sets it as a header option. The download helpers
carry no options.

## Bring your own executor

An application that already owns its HTTP stack — its own auth, retry, cache and
offline policy — can give the client a [`RequestExecutor`] instead. The SDK keeps
everything that is about Basecamp: it builds the URL, sets `User-Agent`, `Accept` and
`Content-Type`, validates the caller's headers, encodes the body, fires the hooks, and maps
the answer to a model or an [`Error`]. The executor owns everything about sending: it
receives an [`ExecutorRequest`] (operation, method, URL, headers, body, whether the request
is idempotent, and the call's [`RequestOptions`]) and answers an [`ExecutorResponse`] for
every status it got back — a 404 or a 503 is a response, not an error.

On a client built with an executor the SDK steps aside: no credentials are needed (any
given are accepted and never used, since the executor authenticates), each call and each page of a walk
is exactly one `execute`, with no retry, no 401 refresh and no redirect following, and hooks
fire once per call with attempt 1. An executor that wants the SDK's own behaviour for some
requests wraps [`DefaultExecutor`], which is the default stack (auth, retry, the shipped or
given transport) as an executor, from [`Client::default_executor`].

The request's `headers` are the complete set the SDK means it to carry: set each one,
replacing whatever your own stack would add under the same name (an interceptor that
appends a `User-Agent` or an `Accept` doubles it), and add your own, such as
`Authorization`. `Accept` and `Content-Type` must go out unchanged. `User-Agent` is the one
you may replace with your app's own; append the SDK's token to it
(`ExampleApp/5.0 basecamp-sdk-rust/x.y`) so the API can still tell which SDK sent it. [`ExecutorRequest::retry_policy`] is the operation's own SPEC §7 policy
(attempts, retried statuses, base delay, backoff; one attempt when the request is not
idempotent), so an executor that retries can honour exactly what the default stack would
do; the SDK never checks it.

The read an `edit` makes before its write (`todos().edit` and the todolist, document and
schedule-entry equivalents) carries the call's options but always sends
`Cache-Control: no-cache`, replacing the caller's: an executor with a cache of its own must
let that read through to the origin, or the closure decides what to write from a stale
body. Every other read, read-only composites included, keeps the caller's
`Cache-Control`. Under the default stack that read carries options even when the caller
gave none, so it reaches [`HttpClient::send_with_options`] rather than `send`.

```rust,no_run
use async_trait::async_trait;
use basecamp_sdk::{
    Client, Config, DefaultExecutor, ExecutorError, ExecutorRequest, ExecutorResponse,
    RequestExecutor,
};

/// The application's own key, carried by `RequestOptions`.
#[derive(Clone)]
struct CacheOnly;

struct AppExecutor {
    network: DefaultExecutor,
}

#[async_trait]
impl RequestExecutor for AppExecutor {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        if request.request_options.get::<CacheOnly>().is_some() {
            // Answer from the application's cache, or say it could not.
            return Err(ExecutorError::CacheMiss);
        }
        // Anything else goes out the way the SDK would have sent it.
        self.network.execute(request).await
    }
}

fn build(token: &str) -> Result<Client, basecamp_sdk::Error> {
    let network = Client::builder(Config::default())
        .access_token(token)
        .build()?
        .default_executor()
        .expect("a client built without an executor has a default one");
    Client::builder(Config::default())
        .executor(AppExecutor { network })
        .build()
}
```

Read-your-writes and idempotency keys (above) live in the client, above the executor: the
SDK puts `Fresh-After`, `Cache-Control: no-cache` and `Idempotency-Key` in the request's
`headers`, and reads `Fresh-After`, `Freshness` and `Idempotency-Key-Honored` from the
response's. So send those headers as given, hand back the response's headers unchanged, and
set [`ExecutorResponse::with_url`] when you followed a redirect, so a response from another
origin is not taken for the API's. A create is `idempotent`, with its operation's retry
policy, when built while the API origin honours keys; an executor that resends it must resend
the same key, and the SDK sends no probe through it. A 400 `idempotency_unsupported` refusing
a minted key comes back to the executor as a second request, without the key. A cache must not store a 2xx
carrying `Freshness: stale`, nor one marked `no-store`.

An executor with a cache of its own that revalidated a stored response, and was answered
304, returns the stored 200 marked with [`ExecutorResponse::with_not_modified`]. The SDK
reads the mark only on a GET answered 2xx and reports it to the hooks as
[`RequestResult::from_cache`](crate::hooks::RequestResult::from_cache); a 304 handed back
is still an `api_error`. Mark only a response the origin answered 304 for this request,
never one the cache served as fresh: set wrongly, it hides a change. Leaving it unset costs
only that report. [`DefaultExecutor`] keeps no cache, so it never sets it.

What an executor answers, and what the caller sees:

- [`ExecutorError::CacheMiss`] is a [`cache_miss`](crate::ErrorCode::CacheMiss) error (exit
  code 11, not retryable). So is a 504 answering a request that carried
  `Cache-Control: only-if-cached`, under the default stack too, which never retries it.
- [`ExecutorError::Timeout`] is a retryable `network` error.
- [`ExecutorError::Other`] is the app's own error, and reaches the caller as it was
  returned: a retryable `network` error that owns the executor's box, unopened and unrendered,
  as its source. [`Error::executor_error`] returns that same box (and only an executor's),
  so `error.executor_error().and_then(|e| e.downcast_ref::<MyError>())` recovers the app's
  type. An SDK [`Error`] carried in it (a wrapped [`DefaultExecutor`]'s verdict) passes
  through as itself. A download's first hop is the exception: its failures keep the fixed,
  origin-only `network` error, since the executor's error may name the signed URL.
- Cancelling a call is dropping its future, as anywhere in async Rust.

A `configure` hook in the call's options is refused with a `usage` error, since there is no
native request for it to see; so is giving the builder an executor together with an
`http_client`. The download helpers send their first hop (the
authenticated API URL) through the executor; a redirect it answers is followed by the SDK,
and the second hop (the signed storage URL, which must not carry credentials) never goes
through the executor. It goes out bare on the client named with
[`ClientBuilder::signed_download_client`], else on one the SDK builds (the `reqwest`
feature); with neither, the download fails with `usage` before hop 2 is sent, so name one,
enable `reqwest`, or have the executor follow the redirect and answer the file. OAuth token
endpoints never go through the executor.

The three raw-body operations — [`AttachmentsService::create_with_body`](crate::services::attachments::AttachmentsService::create_with_body),
[`AttachmentsService::upload_direct_upload_with_body`](crate::services::attachments::AttachmentsService::upload_direct_upload_with_body)
and [`CampfiresService::create_upload_with_body`](crate::services::campfires::CampfiresService::create_upload_with_body) —
take a [`RequestBody`]: bytes, a file, or a stream factory, with an optional length and a
progress callback. The default stack streams it without holding it whole and reopens it for
each attempt.

Upload progress is a declared capability: an executor that calls a body's progress
callback as bytes go out overrides [`RequestExecutor::supports_upload_progress`] to say so
(the default is `false`); [`DefaultExecutor`] declares it. The SDK never depends on progress
firing. Read [`Client::supports_upload_progress`] (or the account client's) and show an
indeterminate state when it is `false`.

With the `executor-conformance` feature, [`executor_conformance::run`](crate::executor_conformance::run)
checks an executor against SPEC §13's fourteen cases over a loopback server and returns a
per-case report, no test framework needed: requests sent as given, every status passed
through (and mapped by a client), a non-idempotent request sent once, a write's redirect
returned rather than followed (a PUT's 302, a POST's 307 and a client's update answered 302
each reach the server once, with nothing sent to the `Location`), a cache miss,
revalidation, a stored copy kept through a 503 and a 500 (a cache-only read that hit before
the error hits after it with the same body, and one that missed misses), a download's hop 1
answered by a 302 coming back as the redirect or the file on every read (never the 302's
empty body stored as a 200), a streamed body sent whole, cancellation, a write's
`Fresh-After` carried on the next read (and a 2xx carrying `Freshness: stale` never stored),
a GET carrying `Fresh-After` sent to the origin, revalidated and stored, with no
`Freshness` or `Fresh-After` kept in the store or carried into a 304's answer, a 304 that arrives
after a newer response was stored refreshing only the entry its own request validated (a
cache-only read still answers the newer one), and an executor's own error reaching the
caller as that same box. A cache-only read is a request carrying
`Cache-Control: only-if-cached`, and a network-only one `Cache-Control: no-cache`:

```rust,ignore
let report = basecamp_sdk::executor_conformance::run(AppExecutor { network }).await;
assert!(report.passed(), "{report}");
```

## Local development on a device

A phone on the LAN cannot reach `localhost` on your machine, so a debug build talking to a
local Basecamp uses a LAN name over plain HTTP. Name those hosts with
[`ClientBuilder::development_http_hosts`], and **set it only in debug builds**:

```rust,no_run
use basecamp_sdk::{Client, Config};

# fn example() -> Result<(), basecamp_sdk::Error> {
let mut builder = Client::builder(
    Config::default().with_base_url("http://3.basecamp.10.0.1.1.nip.io:3001"),
)
.access_token("token");
if cfg!(debug_assertions) {
    builder = builder.development_http_hosts([
        "3.basecamp.10.0.1.1.nip.io",
        "storage.3.basecamp.10.0.1.1.nip.io",
    ]);
}
let client = builder.build()?;
# drop(client);
# Ok(())
# }
```

Each entry is a bare host (no scheme, port, path or wildcard), matched exactly and
case-insensitively at any port; a malformed one fails `build` with `usage`. It exempts those
exact hosts from HTTPS only, as localhost already is, and not from any same-origin check: a
credential, a pagination `Link` or a server-provided link still goes only to the base URL's
origin. The second entry above is for a download's signed second hop to local storage. It is
the SDK's counterpart of Apple ATS's `NSExceptionDomains` and Android's
`network_security_config` `cleartextTrafficPermitted`, which the app needs as well.

## Features

| Feature | Default | What it adds |
|---|---|---|
| `reqwest` | yes | The shipped [`HttpClient`] |
| `rustls-tls` | yes | rustls for the shipped client |
| `native-tls` | no | The platform TLS stack for the shipped client (additive) |
| `oauth` | yes | [`oauth`]: PKCE, device grant, token exchange and refresh |
| `tracing` | yes | One `tracing` span per operation |
| `event-feed` | no | Reserved for the SPEC §23 connector |
| `executor-conformance` | no | `executor_conformance::run`, the SPEC §13 suite for a [`RequestExecutor`] |

## Environment variables

Only [`Config::from_env`] reads the environment; a `Config` built
literally reads no variable at all.

| Variable | Meaning | Only when |
|---|---|---|
| `BASECAMP_BASE_URL` | The API origin (trailing `/` stripped) | `Config::from_env()` |
| `BASECAMP_TIMEOUT` | Per-attempt timeout, in seconds | `Config::from_env()` |
| `BASECAMP_MAX_RETRIES` | Total attempts per request, the first included | `Config::from_env()` |

`BASECAMP_TOKEN` and `BASECAMP_ACCOUNT_ID` appear in the examples only because the caller
reads them; the SDK never looks either up.

## Examples

`examples/` holds one compiled program per README section — `first_call`, `pagination`,
`errors` and `custom_http_client` — and `rs-test` builds them all.

## Versioning

The crate follows the repository's `vX.Y.Z` tags. Pre-1.0, a breaking change lands in a
`0.MINOR` release and an additive one in a `0.x.PATCH`. The minimum supported Rust version
is 1.88 and is enforced in CI; it moves only in a `0.MINOR` release, never past the
second-newest stable.

Generated enums are open and `#[non_exhaustive]`, so a value Basecamp adds is an additive
change: until the SDK knows it, it decodes as `Unknown(String)` and re-encodes as sent, and a
later release that names it moves it to its own variant. Match the variant with a `_` arm
(required: the enums are `#[non_exhaustive]`), or compare `as_str()`, rather than matching a
raw string inside `Unknown`.
