# basecamp-sdk

The Rust client for the [Basecamp API](https://github.com/basecamp/bc3-api), generated from
the Smithy model in this repository's `spec/`: every wire operation, every request and
response shape, and every operation's retry, idempotency and pagination behaviour come from
`openapi.json` and `behavior-model.json`. The hand-written part is the plumbing they share —
authentication, retries, pagination, the two-hop download, OAuth — and the SPEC §18
merge-safe composites.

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
replayed once after the token provider refreshes, spending an attempt.

## Bring your own HTTP client

The SDK sends on one [`HttpClient`]. The `reqwest` feature (on by default)
ships one over rustls; with `--no-default-features` an application supplies its own.

## Features

| Feature | Default | What it adds |
|---|---|---|
| `reqwest` | yes | The shipped [`HttpClient`] |
| `rustls-tls` | yes | rustls for the shipped client |
| `native-tls` | no | The platform TLS stack for the shipped client (additive) |
| `oauth` | yes | [`oauth`]: PKCE, device grant, token exchange and refresh |
| `tracing` | yes | One `tracing` span per operation |
| `event-feed` | no | Reserved for the SPEC §23 connector |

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
