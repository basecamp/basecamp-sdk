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
origin (scheme, host or port); a hook that does fails the call with a `usage` error and that
request is not sent. The download helpers carry no options.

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
