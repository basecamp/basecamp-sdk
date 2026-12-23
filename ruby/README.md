# Basecamp Ruby SDK

Official Ruby SDK for the [Basecamp API](https://github.com/basecamp/bc3-api).

**Upgrading to v0.14.0?** Read [MIGRATING.md](../MIGRATING.md) before you bump the version — nothing catches either break at load time. `uploads.list_versions` entries now carry the version event's keys, with the file nested under `"upload"` — code reading `version["filename"]` was getting nil and now has a real place to look — and every 507 reports `limit_exceeded` instead of a retryable `api_error`, so a `when` falling through to an else arm reroutes storage, project and webhook limits silently. Coming from v0.12.0 or earlier, read v0.13.0's section too.

## Requirements

- Ruby 3.2+
- Faraday HTTP client

## Installation

Add to your Gemfile:

```ruby
gem "basecamp-sdk"
```

Or install directly:

```bash
gem install basecamp-sdk
```

## Getting a token

Every Basecamp API request carries an OAuth 2.0 access token. There is no API key and no personal access token, so even a throwaway script starts here:

1. Choose the grant that matches how your code runs:

| Your integration | Grant | Who refreshes the token |
|---|---|---|
| already holds a token you obtained elsewhere | **static token** — [`Token Providers`](#token-providers) | you do |
| can receive a browser redirect (web app, or a local callback server) | **authorization code + PKCE** — [`OAuth Flow Helpers`](#oauth-flow-helpers) | `OauthTokenProvider` |
| has no browser, but a person can approve on another device (CLI, headless server, TV) | **device flow** — [`Device Authorization Grant`](#device-authorization-grant-rfc-8628) | `Basecamp::Oauth.refresh_token`, echoing the token's `resource` — **not** `OauthTokenProvider` |

The one-line rule: **a redirect URI you control → authorization code; no browser but someone to approve → device flow; a token already in hand → static token.** An unattended daemon or CI job fits none of the three on its own — the device flow needs a person to enter the user code at the verification URI — so provision a token out of band and hand it to the process as a static or refresh token.

2. Get the client credentials that grant needs:

- **Authorization code + PKCE** — register your own integration at **<https://launchpad.37signals.com/integrations>**. You get a client ID, a client secret, and whatever redirect URI you nominated.
- **Device flow** — nothing to register. It runs as the pre-registered public `basecamp-cli` client, which sends no secret, against the device endpoint that discovery returns. Launchpad advertises no device endpoint, so a client you register there is not the one this flow uses.
- **Static token** — nothing to register; you already hold the token.

`StaticTokenProvider` hands back the string you gave it and nothing more — it never refreshes, so once the token expires every call fails with `401` until you supply a new one. Use it to get a first successful call, then move to a refreshing path before you ship — `OauthTokenProvider` for an authorization-code token from Launchpad, or, for a device-flow token, `Basecamp::Oauth.refresh_token` echoing the stored `resource`. Do not hand a device-flow token to `OauthTokenProvider`: it refreshes only against Launchpad and sends no `resource`, so it fails at the first expiry.

## Finding your account ID

Every API path is scoped to an account — `https://3.basecampapi.com/{accountId}/…` — so `for_account` needs that number before your first call. One token can reach several accounts, so ask the token which. `authorization` hangs off the *top-level* client because it takes no account context. Unlike the other SDKs that ship this service (Go, Python, TypeScript all hardcode Launchpad), Ruby does not: `Http#get_authorization_document` runs resource-first discovery (SPEC.md §16) against your configured base URL and fetches `/authorization.json` from the *selected* issuer, reaching Launchpad only on a soft fallback. Point egress rules and HTTP stubs at the issuer discovery selects, not at Launchpad; a hard selection failure raises `Basecamp::Oauth::DiscoverySelectionError` before any credentialed request goes out.

```ruby
client = Basecamp.client(access_token: ENV["BASECAMP_TOKEN"])

info = client.authorization.get
# "bc3" is Basecamp; the same response also carries "hey" and other products,
# and they are not ordered — filter before you pick, or you may scope the
# client to a HEY account.
basecamp_accounts = info["accounts"].select { |a| a["product"] == "bc3" }
basecamp_accounts.each do |a|
  puts "#{a["id"]}: #{a["name"]}"
end

account = client.for_account(basecamp_accounts.first["id"])
```

The response is parsed JSON with **string** keys, not symbols. `info["expires_at"]` tells you how long the token has left, which is the quickest way to confirm a static token has not lapsed.

## Quick Start

```ruby
require "basecamp"

# Create client with access token
client = Basecamp.client(access_token: ENV["BASECAMP_TOKEN"])

# Scope to an account
account = client.for_account(ENV["BASECAMP_ACCOUNT_ID"])

# List projects
account.projects.list.each do |project|
  puts "#{project['id']}: #{project['name']}"
end

# Get a specific project
project = account.projects.get(project_id: 12345)

# Create a todo
todo = account.todos.create(
  todolist_id: 67890,
  content: "Review PR",
  due_on: "2024-12-31"
)
```

## Configuration

### Basic Configuration

```ruby
config = Basecamp::Config.new(
  base_url: "https://3.basecampapi.com",  # Default
  timeout: 30,                             # Request timeout in seconds
  max_retries: 3,                          # Total request attempts for GET requests (including the initial request)
  base_delay: 1.0,                         # Base delay for exponential backoff
  max_pages: 10_000                         # Max pages for pagination
)

token_provider = Basecamp::StaticTokenProvider.new(ENV["BASECAMP_TOKEN"])
client = Basecamp::Client.new(config: config, token_provider: token_provider)
```

### Configuration Options

| Option | Default | Description |
|--------|---------|-------------|
| `base_url` | `https://3.basecampapi.com` | Basecamp API base URL |
| `timeout` | `30` | HTTP request timeout (seconds) |
| `max_retries` | `3` | Total request attempts for GET requests (including the initial request) |
| `base_delay` | `1.0` | Base delay for exponential backoff (seconds) |
| `max_jitter` | `0.1` | Maximum random jitter added to delays |
| `max_pages` | `10_000` | Maximum pages to fetch during pagination |
| `development_http_hosts` | `[]` | Hosts that may use plain http (see below); code only, never read from the environment or a config file |
| `web_origins` | `[]` | More web origins to take Basecamp links on (see [Server-provided links](#server-provided-links)); code only |

### Local development on a device

An app on a physical device can't reach `localhost` on your machine, so it
talks to a local Basecamp over a LAN name instead, usually plain http. Name
those hosts in `development_http_hosts`, and enable them only in development.
Pass your application's development-mode flag to this helper; it must be false
in production. Omitting it keeps the default HTTPS origin and an empty HTTP
allowlist:

```ruby
require "basecamp"

def basecamp_config(development: false)
  if development
    Basecamp::Config.new(
      base_url: "http://3.basecamp.10.0.1.1.nip.io:3001",
      development_http_hosts: [ "3.basecamp.10.0.1.1.nip.io" ]
    )
  else
    Basecamp::Config.new
  end
end

config = basecamp_config # Production defaults; no HTTP exception.
```

Each entry is a bare host (no scheme, port, path or wildcard), matched exactly
and case-insensitively on any port: listing `3.basecamp.10.0.1.1.nip.io` does
not admit `storage.3.basecamp.10.0.1.1.nip.io`. The listed hosts are exempt
from HTTPS only, not from the same-origin checks: a Link, absolute URL or
continuation on another host, listed or not, is still refused and never gets
the credential. A download's signed second hop carries no credential. This is the SDK's counterpart of Apple ATS
`NSExceptionDomains` and Android `network_security_config`'s
`cleartextTrafficPermitted`.

## OAuth Authentication

### Token Providers

The SDK supports multiple authentication patterns:

```ruby
# Static token (simplest)
token_provider = Basecamp::StaticTokenProvider.new("your-access-token")

# OAuth with refresh
token_provider = Basecamp::OauthTokenProvider.new(
  access_token: "access-token",
  refresh_token: "refresh-token",
  expires_at: Time.now + 3600,
  client_id: ENV["BASECAMP_CLIENT_ID"],
  client_secret: ENV["BASECAMP_CLIENT_SECRET"]
)
```

### OAuth Flow Helpers

```ruby
# 1. Discover OAuth configuration
config = Basecamp::Oauth.discover_launchpad

# 2. Build authorization URL (redirect user here)
auth_url = "#{config.authorization_endpoint}?" + URI.encode_www_form(
  type: "web_server",
  client_id: ENV["BASECAMP_CLIENT_ID"],
  redirect_uri: "https://myapp.com/callback"
)

# 3. Exchange code for tokens (in callback handler)
token = Basecamp::Oauth.exchange_code(
  token_endpoint: config.token_endpoint,
  code: params[:code],
  redirect_uri: "https://myapp.com/callback",
  client_id: ENV["BASECAMP_CLIENT_ID"],
  client_secret: ENV["BASECAMP_CLIENT_SECRET"],
  use_legacy_format: true  # Required for Launchpad
)

# 4. Use the token
client = Basecamp.client(access_token: token.access_token)

# 5. Refresh when needed
if token.expired?
  token = Basecamp::Oauth.refresh_token(
    token_endpoint: config.token_endpoint,
    refresh_token: token.refresh_token,
    use_legacy_format: true
  )
end
```

### Device Authorization Grant (RFC 8628)

For input-constrained clients (CLIs, TVs) that can't host a redirect URI, the
device flow trades a redirect for a user-entered code. Basecamp pre-registers the
public `basecamp-cli` client (`token_endpoint_auth_method: none`, no secret); an
omitted scope defaults to `read` — prefer pinning it explicitly with
`scope: "read"`. Pass bare origins everywhere (no trailing slash): binding is
code-point exact — a trailing-slash `expected_issuer` raises a **hard**
`expected_issuer_unavailable`, while a trailing-slash resource origin breaks
the hop-1 binding and silently soft-falls back to Launchpad.

```ruby
# The device grant runs against an ALREADY-SELECTED config whose issuer advertises
# a device_authorization_endpoint. Resolve one with resource-first discovery —
# NOT discover_launchpad: Launchpad advertises no device endpoint, so the
# capability guard would reject it.
result = Basecamp::Oauth.discover_from_resource("https://3.basecampapi.com")
raise "device login is not available for this resource" unless result.selected?
config = result.config

# One call runs the whole grant against the SELECTED config: it guards
# capability, requests a device/user code, shows it via the display hook, then
# polls the token endpoint until the user approves.
token = Basecamp::Oauth.perform_device_login(
  config: config,
  client_id: "basecamp-cli",
  display: ->(auth) do
    puts "Visit #{auth.verification_uri} and enter code: #{auth.user_code}"
    puts "Or open: #{auth.verification_uri_complete}" if auth.verification_uri_complete
  end
)

client = Basecamp.client(access_token: token.access_token)

# BC5 device logins as basecamp-cli mint MULTI-ACCOUNT refresh tokens: the
# token carries an RFC 8707 resource indicator (token.resource,
# "urn:bc:account:<id>"), and refreshing without echoing it is rejected
# (400 invalid_request). Persist token.resource alongside the tokens and
# echo it on refresh:
# A device-token response MAY omit refresh_token — guard it: without one,
# refreshing is impossible and the user must re-run the device login.
if token.expired? && token.refresh_token
  fresh = Basecamp::Oauth.refresh_token(
    token_endpoint: config.token_endpoint,
    refresh_token: token.refresh_token,
    client_id: "basecamp-cli",   # public client — no secret
    resource: token.resource
  )
  # A refresh response MAY omit resource (the binding is unchanged) — persist
  # `fresh.resource || token.resource` so the next refresh still echoes it.
end
```

The capability guard requires BOTH `config.device_authorization_endpoint` AND the
exact grant-type URN `urn:ietf:params:oauth:grant-type:device_code` in
`config.grant_types_supported` — servers advertise the full URN, so checking for
a bare `device_code` entry would wrongly conclude the flow is unavailable;
otherwise it raises
`Basecamp::Oauth::DeviceFlowError` with `reason: :unavailable` before any request
is issued. The two lower-level steps are also exposed directly:

```ruby
auth = Basecamp::Oauth.request_device_authorization(
  device_authorization_endpoint: config.device_authorization_endpoint,
  client_id: "basecamp-cli"
)

token = Basecamp::Oauth.poll_device_token(
  token_endpoint: config.token_endpoint,
  client_id: "basecamp-cli",
  device_code: auth.device_code,
  interval: auth.interval,
  expires_in: auth.expires_in
)
```

The polling loop waits at least `interval` seconds between polls against a
**monotonic** deadline, sustains a `slow_down` bump (+5s for every later poll),
and backs off exponentially on connection timeouts. A terminal outcome raises
`DeviceFlowError` carrying a `reason` whose parent `type` is derived from it:

| `reason` | `type` | Meaning |
|---|---|---|
| `:access_denied` | `auth` | The user declined the request |
| `:expired` | `auth` | The code expired before approval |
| `:transport` | `network` (retryable) | A network failure ended the flow |
| `:unavailable` | `validation` | The config can't do device flow |
| `:cancelled` | `usage` | The caller cancelled the flow |

`poll_device_token` and `perform_device_login` accept injectable `clock`,
`sleeper`, and `cancelled` callables — pass a `cancelled` probe (e.g. one that
checks a signal set by SIGINT) to abort a pending login cleanly.

### Resource-First Discovery (RFC 9728 + RFC 8414)

BC5's Authorization Server (AS) metadata lives only at the canonical issuer (the
web host), so discovery starts from the **resource** (the API host) rather than
probing the API host for AS metadata. Three composable operations are provided:

```ruby
# RFC 8414 — AS metadata for a known issuer, bound to the requested issuer by
# code-point. token_endpoint is required; authorization_endpoint is OPTIONAL
# (device-only servers omit it) — authorization-code consumers must assert it.
config = Basecamp::Oauth.discover("https://launchpad.37signals.com")

# RFC 9728 — protected-resource metadata for a resource origin. resource is
# bound by code-point; authorization_servers preserves absent (nil) vs [].
resource = Basecamp::Oauth.discover_protected_resource("https://3.basecampapi.com")

# Orchestrator — resource-first selection + stage-sensitive fallback.
result = Basecamp::Oauth.discover_from_resource(
  "https://3.basecampapi.com",
  expected_issuer: nil # optional: authoritative issuer selection
)

if result.selected?
  config = result.config # bound AS config for the selected issuer
else
  # Only two SOFT reasons ever yield a fallback (→ Launchpad):
  #   "resource_discovery_failed" | "no_as_advertised"
  result.reason
end
```

`discover_from_resource` returns a `DiscoveryResult` that is either **selected**
or a **soft fallback**. Every *hard* failure — an ambiguous advertised set, an
unavailable `expected_issuer`, an invalid advertised issuer origin, an AS-metadata
fetch failure, or an issuer-binding mismatch after a BC5 issuer was selected —
raises `Basecamp::Oauth::DiscoverySelectionError` (carrying a `reason`). A hard
failure is **never** silently converted into a Launchpad request.

All discovery fetches are SSRF-hardened: origins are validated against the
origin-root profile (HTTPS-only, localhost exempt) with Ruby's `URI` parser before
any socket opens, redirects are not followed, timeouts are bounded, non-2xx maps
to `api_error`, and the response body is read under a genuine streaming cap that
aborts before an oversized body is buffered.

## Services

The SDK provides the full account-scoped service set documented in SPEC §5. The table below covers the common ones; see `lib/basecamp/generated/services/` for the authoritative, complete set:

| Service | Description |
|---------|-------------|
| `projects` | Project management, [logo upload and removal](../PROJECT-LOGOS.md) |
| `todos` | Todo items |
| `todolists` | Todo lists |
| `todosets` | Todo set containers |
| `todolist_groups` | Todolist grouping/folders |
| `people` | People/users |
| `comments` | Comments on recordings |
| `messages` | Message posts |
| `message_boards` | Message boards |
| `message_types` | Message categories |
| `campfires` | Chat rooms |
| `schedules` | Calendar schedules |
| `documents` | Documents |
| `vaults` | File folders |
| `uploads` | File uploads |
| `attachments` | Binary attachments |
| `recordings` | Generic recordings |
| `webhooks` | Webhook subscriptions |
| `subscriptions` | Notification subscriptions |
| `templates` | Project templates |
| `events` | Activity events |
| `checkins` | Automatic check-ins |
| `forwards` | Email forwards |
| `cards` | Card table cards |
| `card_tables` | Card tables (kanban) |
| `card_columns` | Card table columns |
| `card_steps` | Card workflow steps |
| `subtasks` | Subtasks (checklist items) on to-dos and cards |
| `pings` | Pings (direct and group chats) |
| `embeds` | Embeds for rich text (create, get) |
| `wormholes` | Card table wormholes (cross-project moves) |
| `lineup` | Card lineup view |
| `tools` | Project dock tools |
| `search` | Full-text search |
| `reports` | Activity reports |
| `timeline` | Activity timeline |
| `timesheet` | Time tracking reports |
| `client_approvals` | Client approval workflows |
| `client_correspondences` | Client communications |
| `client_replies` | Client replies |
| `authorization` | Auth info |

### Merged upcoming schedule

`reports.upcoming` and `reports.get_my_upcoming_schedule` answer entries and
recurring occurrences as separate arrays. `reports.upcoming_merged` and
`reports.my_upcoming_schedule_merged` make the same one read and answer them as
one `schedule_entries` list in Basecamp's upcoming-first order (SPEC §18,
"Merged Upcoming Schedule"):

```ruby
schedule = account.reports.my_upcoming_schedule_merged(
  window_starts_on: "2026-06-01", window_ends_on: "2026-06-30",
  time_zone: "America/Los_Angeles" # optional; nil (the default) is UTC
)
schedule["schedule_entries"] # entries and occurrences, merged
```

`time_zone` is an IANA zone name. It sets the zone the merge reads calendar
dates in (what started before the window, and when an all-day entry starts),
and it is sent on the read as `time_zone`, so Basecamp also bounds the window at
that zone's midnights; the response renders as without it. Pass the zone your app
shows the schedule in. Any zone other
than `"UTC"` is resolved with the `tzinfo` gem, which the SDK loads only then
and does not depend on: add `gem "tzinfo", "~> 2.0"` to your Gemfile to use one
(Rails 6 and later already have it). An unknown zone, or a zone without
`tzinfo` 2.0 or later loaded, raises `Basecamp::UsageError` before any request.

## Pagination

All list methods return a lazy `ListEnumerator` — an `Enumerator` subclass
that automatically handles pagination and carries metadata. The first page is
fetched when the method is called; later pages are fetched only as iteration
demands them:

```ruby
# Automatically fetches all pages
account.projects.list.each do |project|
  puts project["name"]
end

# Take only what you need — no extra pages are fetched
first_10 = account.todos.list(todolist_id: 456).take(10)

# Convert to array (fetches all pages)
all_projects = account.projects.list.to_a
```

Pagination is automatic: the SDK follows Link headers up to `config.max_pages`
(default: 10,000). The enumerator's `meta` exposes pagination metadata:

```ruby
projects = account.projects.list
projects.meta.total_count  # X-Total-Count from the first page (0 if absent),
                           # available immediately — page 1 is fetched eagerly
projects.to_a
projects.meta.truncated    # true if items beyond those yielded were available
```

Every list method also accepts a `max_items` keyword to cap how many items are
yielded. Enumeration stops as soon as the cap is met, without fetching further
pages. Zero or negative values disable the cap, as in the other SDKs:

```ruby
recent = account.projects.list(max_items: 50)
recent.to_a
recent.meta.truncated  # true only if more items were available
```

`meta.truncated` is final once enumeration completes, and is `true` only when
items beyond those yielded were available — items were dropped by `max_items`,
or the last-fetched page still advertised a next page when enumeration stopped
(at `max_items` or the `max_pages` safety cap). Landing exactly on the final
item is not truncation: when `truncated` is `false` after full enumeration,
the result is definitely complete.

### The `page` keyword

A positive `page` selects exactly that page: one request, that page's items,
no link-following.

```ruby
page_3 = account.projects.list(page: 3).to_a
```

Omit `page` (or pass `0`) to auto-paginate the whole collection. `max_items`
still trims a pinned page.

All six SDKs share these semantics — one request, that page only, no
link-following. See SPEC section 8.

### Reading one page at a time

Every list method that follows Link headers has a page sibling named with a
`_page` suffix (`list_page`, `list_for_project_page`, `person_progress_page`,
...). It sends exactly one request and returns a `Basecamp::Page`: that page's
`items` (it is `Enumerable` over them), `next` — the continuation for the
page after it, a plain `String`, or `nil` on the last page — and
`total_count` (`X-Total-Count`, or `nil` when the header is absent). Page
siblings take no `max_items`; they take `request_options:` last, as the walk
does, and the one request carries them.

```ruby
page = account.projects.list_page
page.each { |project| puts project["name"] }
store["projects_next"] = page.next   # persist it as a string

# Later: hand the same string back for the next page
if (continuation = store["projects_next"])
  page = account.projects.list_page(continuation: continuation)
end
```

A non-empty continuation wins: the call's filters and `page` are ignored, and the
continuation's own query is used. A `nil` or empty continuation reads the first
page, starting at `page` when that is positive.

The continuation must be an absolute URL on the client's configured origin; any
other value raises `Basecamp::UsageError` before a request is sent. Treat it as
opaque, and pass it only to the method that produced it. A wrapped list returns
its wrapper with the paginated member as a page:
`account.reports.person_progress_page(person_id: 1)["events"]` is a
`Basecamp::Page`.

## Uploading Files

`attachments.create` and `campfires.create_upload` take `data:` as a String, an
IO, or a `Basecamp::RequestBody`, which streams a file or IO instead of reading
it into memory and can report progress (on the default stack, or an executor
whose `supports_upload_progress?` is true; check `client.supports_upload_progress?`):

```ruby
body = Basecamp::RequestBody.file("report.pdf", on_progress: ->(sent, total) { puts "#{sent}/#{total}" })
account.attachments.create(data: body, content_type: "application/pdf", name: "report.pdf")

# Any IO source: the block opens a fresh one for each send; length may be nil (sent chunked)
body = Basecamp::RequestBody.stream(length: size) { storage.open(key) }
```

## Downloading Files

Fetch an upload's file content in one call. The SDK fetches the upload
metadata, then follows the authenticated-hop + 302 flow against the
signed storage URL.

```ruby
result = account.uploads.download(upload_id: 1069479400)
File.binwrite("uploaded.bin", result.body)
# result.content_type, result.content_length, result.filename are also available
```

For any authenticated download URL (e.g. a `download_url` you already
have in hand), use `AccountClient#download_url`:

```ruby
result = account.download_url(url)
```

## Server-provided links

Basecamp hands out URLs for acting on a resource: a recording's `bookmark_url`,
a notification's `unread_url`, a to-do's `completion_url`. Each kind of link has
a value class under `Basecamp::Links` (`BookmarkLink`, `UnreadLink`,
`BubbleUpLink`, `StarLink`, `SubscriptionLink`, `TodoCompletionLink`,
`SubtaskCompletionLink`), and each operation that acts on a kind has a
`_by_link` sibling of its id-addressed method:

```ruby
recording = account.recordings.get(recording_id: 42)
account.bookmarks.bookmark_readable_by_link(link: Basecamp::Links::BookmarkLink.new(recording["bookmark_url"]))

notification = account.my_notifications.get_my_notifications["unreads"].first
account.my_notifications.mark_readable_read_by_link(link: Basecamp::Links::UnreadLink.new(notification["unread_url"]))
```

Response hashes are unchanged: wrap the string yourself, or pass it as a plain
String. A link value is frozen and holds the URL exactly as received, so you
can store `link.to_s` and act on it later. A link value of another kind is
refused: convert explicitly with `UnreadLink.new(link.to_s)`.

Before anything is sent, and before the operation's hooks fire, the link must be
an absolute URL on the client's Basecamp (a link on `https://app.basecamp.com`
is sent to `https://3.basecampapi.com`), with no userinfo, query, fragment, empty or dot segment,
for this client's account, and its path must end the way that kind's links do. Anything else raises `Basecamp::UsageError`. The
sibling then sends the operation's method and body to the link through the same
call as the id-addressed method: authentication, retry, hooks under the same
operation name, error mapping and response decoding. It takes `request_options:`
as every generated operation does, and under an app executor it hands the
executor the same request the id-addressed method would, with the link's URL as
written; a refused link never reaches the executor.

Production needs no setup. A staging, beta or local Basecamp writes some links on
a web host of its own, so list that web origin in `web_origins`:

```ruby
config = Basecamp::Config.new(
  base_url: "https://staging-api.example.com",
  web_origins: [ "https://staging.example.com" ]
)
```

An entry is a scheme and a host, with its port if it has one and no path, matched
exactly; plain http needs localhost or a development host. A malformed one raises
`Basecamp::UsageError`.
Nothing is ever sent to a listed origin: a link's request goes to the base URL's
origin. URL resolving accepts the same list.

## Resolving Basecamp URLs

A deep link, a push notification's target or an `app_url` names a resource by
URL. `resolve_url` says which read it addresses, offline, from a route table
generated from the spec, and never guesses:

```ruby
resolved = account.resolve_url("https://app.basecamp.com/5951425/buckets/41/todos/1069#__recording_1071")

case resolved.outcome
when :resource
  ref = resolved.resource
  ref.kind       # => :todo
  ref.operation  # => "GetTodo"
  ref.bucket_id  # => 41
  ref.params     # => { todo_id: 1069 }, the generated read's keywords
  todo = account.todos.get(**ref.params) if ref.kind == :todo
  # ref.anchor, when set, is the recording the page was scrolled to
  # (a comment, say): account.recordings.get(recording_id: ref.anchor)
  # ref.has_unapplied_query? is true when a report or listing link carried a
  # query (a timesheet's dates) the reference doesn't: apply it from the URL,
  # or open the URL instead of the unfiltered read.
when :other_account
  # Hand it to the client for resolved.account_id.
when :unrecognized
  # This client's Basecamp, but no modeled read: open it in a web view.
when :foreign
  # Not on one of this client's origins: apply the app's policy for external links.
when :invalid
  # Not a URL to open.
end
```

Every outcome is a value, frozen; `resolved.resource?` and its siblings ask
for one. `Basecamp::ResourceRoutes::KINDS` lists every kind. URLs on any
production Basecamp host (`3.basecampapi.com`, `api.basecamp.com`,
`3.basecamp.com`, `app.basecamp.com`) resolve for a client on any of them (https, default port);
list a staging or local bc3's app origin in `web_origins`, or pass it to one call with `origins:`
(`account.resolve_url(url, origins: [ "http://bc3.localhost:3000" ])`), which
must be https unless its host may use plain http under the client's
configuration. A malformed origin raises `Basecamp::UsageError`. A URL for
another account is `:other_account`, never resolved against this client, and
its `account_id` is written as bc3 writes it, zero-padded to seven digits.
Paths the table does not know (collection pages, `edit` pages, a reply whose
read needs its parent) are `:unrecognized`. See SPEC.md §25.

## Retry Behavior

Only plain GET requests retry — automatically, with exponential backoff. Mutation operations (POST, PUT, DELETE) do **not** retry to prevent data duplication (the one exception is a create while the API origin honours `Idempotency-Key`; see [Read-your-writes and idempotency keys](#read-your-writes-and-idempotency-keys)), and the raw upload path otherwise skips the retry loop — it is one request. The download flow's authenticated first hop does retry, but under its own declared status set (`429`, `502`, `503`, `504` — never `500`); its second hop, the fetch from the signed URL, is a single unauthenticated request.

- **Which errors**: A GET issued through a generated service carries its operation ID and is **governed** — status retries are gated on the statuses that operation declares, which is `[429, 503]` for every operation in the current metadata. A governed GET does **not** retry 500. Only the handful of GETs that carry no operation ID (`get_absolute`, OAuth discovery) fall back to the error taxonomy, where 429, 500, 502, 503, 504, and any other 5xx all retry. `NetworkError` (connection failures, including DNS and connect-phase timeouts) retries on both paths, since it has no status to gate on. Read timeouts are the exception: Faraday surfaces them as a status-less `ApiError` with `retryable? == false`, so a GET that times out mid-response fails on the first attempt. 400, 401, 403, 404, and 422 never retry.
- **`max_retries`**: Total request attempts for GET requests, including the initial request — the default `3` means one initial attempt plus two retries. `max_retries: 0` is floored to a single attempt rather than sending zero requests.
- **Backoff**: Exponential with jitter — `base_delay * 2^(attempt - 1) + rand * max_jitter` — uncapped, bounded in practice by the attempt budget.
- **`Retry-After`**: A `Retry-After` header overrides the calculated backoff at every status the loop is already retrying — a 429, or a retryable 5xx — and `retry_after` is carried on the error at every status, not only 429. Network errors have no header and always use the exponential backoff.
- **401 responses**: With a refresh-capable token provider, the SDK refreshes the token and replays the request **once** — for all methods, including mutations — outside the `max_retries` budget. A second 401 is surfaced. The raw upload path has no 401 replay.
- **Per-operation metadata**: Every GET a generated service issues passes its canonical operation ID, so essentially all SDK reads are **governed**: attempts are bounded by `min(config.max_retries, operation max)` and status retries are gated on the operation's declared `retry_on`. The GETs that carry no operation ID — `get_absolute` and the Launchpad authorization fetch it backs — are **ungoverned** and ride the classification-based loop bounded by `config.max_retries` alone. The declared `base_delay_ms` and `backoff` are inert in Ruby either way: the backoff is always the client's. (OAuth discovery uses its own single-attempt transport.)
- **`retryable?`**: Unlike SDKs where the error classification is only a hint for your own code, in Ruby an error's `retryable?` (and `retry_after`) is exactly what the transport acts on for GET requests.

## Read-your-writes and idempotency keys

Against today's servers these change two things on the wire: one
`Idempotency-Key` header on each create (a POST not declared idempotent), which
the server ignores, and one `GetMyProfile` after a create fails ambiguously on
a client that has not yet had a 2xx. Everything else below switches on only
when a server answers with the headers it describes.

**Read-your-writes.** A server that commits a write answers with a
`Fresh-After` token. The client keeps it for 15 seconds and sends its live
tokens (at most four) on every read it makes, with `Cache-Control: no-cache`,
so a read right after a write is answered from data that includes the write.
Account clients share their client's tokens. To confirm a write landed, read
with `require`: the read raises `Basecamp::NotConfirmedError` unless the
server answered `Freshness: fresh`, and the SDK never resends it.

```ruby
account.todos.complete(todo_id: 123)
begin
  todo = account.todos.get(todo_id: 123, request_options: Basecamp::RequestOptions.new(freshness: :require))
rescue Basecamp::NotConfirmedError => e
  e.freshness   # "stale" or "unknown": keep showing the pending state
end
```

`freshness: :omit` sends no tokens (a background poller that does not need its
reads confirmed). `require` against a server that sends no tokens always fails,
so it is opt-in. For traffic the SDK does not send, `client.fresh_after` is
the handle: `tokens` (the live ones, oldest first), `absorb(token)` (one
received elsewhere; a value that is not a token is a `UsageError`) and `clear`.

**Idempotency keys.** Every create carries a key, the same on every attempt
of that call (a 401 replay included): a version 7 UUID between double quotes,
minted at the call's first send, whose first 48 bits are its mint time, so a
server that honours keys can refuse one older than its window instead of
creating again. To resend a create after a restart, mint a UUIDv7 at its first
send, persist it with the pending record and pass it as a caller header on
every send. It is sent exactly as given, bare or quoted; only a value no
header can carry (empty, over 257 characters, or holding a control or
non-ASCII character) is refused with a `UsageError` before anything is sent:

```ruby
key = %("#{SecureRandom.uuid_v7}")   # Ruby 3.3+; stored with the pending record
account.todos.create(todolist_id: 456, content: "Ship it",
  request_options: Basecamp::RequestOptions.new(headers: { "Idempotency-Key" => key }))
```

Each client (its account clients share it) learns from its API origin's
answers whether the origin honours keys: `Idempotency-Key-Honored: ?1` on any
answer, whatever the status, says it does, and a 2xx without it says it no
longer does. While it does, a create retries like a read: its declared
statuses, network errors, and a 409 `idempotency_in_progress` (the first
attempt is still running; its `Retry-After` is honoured), with the one key on
every attempt. Any other 409 is final. While the client doesn't know yet, a
create whose response is lost (a network error after the request may have
been sent) sends one `GetMyProfile` on the same account to find out; if that answer
advertises, the create carries on retrying under its key, and otherwise its
own error is raised. A status is an answer, so no 5xx probes. It probes only when
the create could still be resent: a connection that never opened, a client whose `max_retries`
allows one attempt, or a body that can be read only once sends no probe.
A `configure` hook may not add, remove or change the key: the call fails with
a `UsageError` before that attempt is sent. To send your own key, pass an
`Idempotency-Key` in the call's `headers`.
Under an app executor the SDK never probes or retries:
`ExecutorRequest#idempotent` and `retry_policy` say whether the origin honoured
keys when the request was built.

A server that honours keys may refuse one. A 409 `idempotency_outcome_unknown`
or `idempotency_unreplayable`, or a 410 `idempotency_key_expired`, raises
`Basecamp::OutcomeUnknownError`, an `ApiError` with code `outcome_unknown`:
the create may or may not have happened, so check, or resend under its
`idempotency_key`. A 400 `idempotency_unsupported`
is sent once more without the key when the SDK minted it; a key you passed
fails as any 400. Every other error a create fails with keeps its type and
carries the key it sent as `idempotency_key` (nil on every other request); its
`NetworkError`, an app executor's included, is not `retryable?`, since a blind resend to a
server that ignores keys creates twice.

```ruby
begin
  account.todos.create(todolist_id: 456, content: "Ship it")
rescue Basecamp::OutcomeUnknownError, Basecamp::NetworkError => e
  pending.update!(idempotency_key: e.idempotency_key)   # resend under it, or check
end
```

## Error Handling

```ruby
begin
  account.projects.get(project_id: 99999)
rescue Basecamp::NotFoundError => e
  puts "Project not found: #{e.message}"
rescue Basecamp::RateLimitError => e
  puts "Rate limited, retry after: #{e.retry_after} seconds"
rescue Basecamp::AuthError => e
  puts "Authentication failed: #{e.message}"
rescue Basecamp::ApiError => e
  puts "API error (#{e.http_status}): #{e.message}"
end
```

### Error Types

| Error | Description |
|-------|-------------|
| `ApiError` | Base error class for all API errors |
| `AuthError` | Authentication failures (401) |
| `ForbiddenError` | Access denied (403) |
| `NotFoundError` | Resource not found (404) |
| `ValidationError` | Invalid request data (400, 422) |
| `RateLimitError` | Rate limit exceeded (429) |
| `NetworkError` | Connection failures (an app executor's own errors reach you as it raised them; see Request Executor) |
| `CacheMissError` | A cache-only read found nothing (`cache_miss`, exit code 11; a 504 answering `Cache-Control: only-if-cached`) |
| `OutcomeUnknownError` | An `ApiError`: a server that honours `Idempotency-Key` refused a create's key and can't say whether it happened (`outcome_unknown`, exit code 7; a 409 `idempotency_outcome_unknown` or `idempotency_unreplayable`, or a 410 `idempotency_key_expired`). Carries `idempotency_key` and `http_status`. Never retried |
| `NotConfirmedError` | A read made with `freshness: :require` was not answered `Freshness: fresh` (`not_confirmed`; `freshness` is `"stale"` or `"unknown"`). Never retried |
| `LimitExceededError` | Account limit reached (507) — file storage, projects, webhooks |

### Validation Errors

Basecamp rejects invalid writes with a body keyed by field. The SDK folds those
messages into the message and keeps the raw map in `field_errors`, so you can
drive a form without re-parsing the message:

```ruby
begin
  account.calendars.update_calendar(calendar_id: calendar_id, calendar: { "color" => "chartreuse" })
rescue Basecamp::ValidationError => e
  puts e.message # => "color: is not a valid color"

  e.field_errors&.each do |field, messages|
    messages.each { |message| puts "  #{field} #{message}" }
  end
end
```

`field_errors` is `nil` for every other error shape, and its messages are the
raw ones — the message is capped at 500 bytes, the map is not.

## Observability Hooks

Monitor SDK behavior with hooks:

```ruby
class MyHooks
  include Basecamp::Hooks

  def on_request_start(info)
    puts "Starting #{info.method} #{info.url}"
  end

  def on_request_end(info, result)
    puts "Completed in #{result.duration}s with status #{result.status_code}"
  end

  def on_retry(info, attempt, error, delay)
    puts "Retrying attempt #{attempt} after #{delay}s"
  end

  def on_paginate(url, page)
    puts "Fetching page #{page}"
  end
end

client = Basecamp::Client.new(
  config: config,
  token_provider: token_provider,
  hooks: MyHooks.new
)
```

## Per-Call Request Options

Every generated operation takes a trailing `request_options:` keyword, a
`Basecamp::RequestOptions` (or `nil`, the default, which changes nothing). It
carries three things to the HTTP transport on **every** request the call makes —
each retry attempt, the replay after a 401 token refresh, and every page a list
walks:

- `values:` — an opaque Hash the SDK never reads, logs or sends. Key it by
  something your code owns. Your Faraday middleware or adapter reads it from the
  request context, `env.request.context[Basecamp::RequestOptions::CONTEXT_KEY]`.
- `headers:` — extra request headers. `Authorization`, `User-Agent`, `Accept`
  and `Content-Type` (any case) are the SDK's and are refused with a
  `Basecamp::UsageError`, as are names that are not HTTP tokens and values
  containing CR, LF or NUL — raised by `RequestOptions.new`, so nothing is sent.
- `configure:` — a callable given the `Faraday::Request` just before each send,
  after the SDK's headers and yours. It may change anything, owned headers included,
  but the request's origin, its method and its `Idempotency-Key`: a hook that
  changes any of them, or adds or removes the key, raises `Basecamp::UsageError`
  and that request is not sent. To send your own key, put it in `headers:`.

Bring your transport with the client's `faraday:` seam: a callable given the
`Faraday::Connection` the SDK uses for API requests, after the SDK's own
middleware is in place. Middleware you `use` there sees the final request
(owned headers, encoded body) and its context; `conn.adapter` replaces the
default `Faraday.default_adapter`.

```ruby
CACHE_POLICY = Object.new.freeze  # a key your app owns

class CachePolicy < Faraday::Middleware
  def on_request(env)
    options = env.request.context&.[](Basecamp::RequestOptions::CONTEXT_KEY)
    policy = options&.values&.[](CACHE_POLICY)  # nil when the call set none
    # ...consult or fill your cache according to policy...
  end
end

client = Basecamp::Client.new(
  config: config,
  token_provider: token_provider,
  faraday: ->(conn) { conn.use CachePolicy }
)
account = client.for_account("12345")

opts = Basecamp::RequestOptions.new(
  values: { CACHE_POLICY => :cache_then_network },
  headers: { "X-Request-Tag" => "sync-42" }
)
account.projects.list(request_options: opts).each { |project| ... }
```

The seam covers API requests; OAuth and discovery use connections of their own.
A download's signed second hop runs on the adapter, TLS (`conn.ssl`) and proxy
you leave on the connection, and on nothing else of it: none of your middleware,
default headers or request options, which are where an app's credentials live
and which the signed URL must reach storage without. The SDK's `timeout` bounds
it, not one set on `conn.options`, and your callable is not run again for it. Options apply only to API requests: the download helpers
(`download_url`, `uploads.download`) take none, and observability hooks do not
see them. The hand-written composites take `request_options:` too and pass it
to every generated call they make (a read before a write sends
`Cache-Control: no-cache` in place of yours; see below) — the write of
`todos.update`, `todolists.update`, `documents.update` and `cards.update`;
the read and the write of `schedules.update_entry` (which reads only to refuse
a recurring entry), `todos.edit`, `todolists.edit`, `documents.edit` and
`schedules.edit_entry`;
`recordings.summarize`'s typed read and, for a chat line, its project, Ping,
Campfire listing and line reads; `comments.expand_mentions`/`create_with_mentions`'
person reads and comment write; and `reports.upcoming_merged`/`my_upcoming_schedule_merged`'
one upcoming-schedule read.

## Bring your own executor

The `faraday:` seam changes how the SDK's own stack sends. An **executor**
replaces the stack: the client builds each request and hands it to your
callable, which sends it however your app does — its HTTP client, its cache,
its auth, its retry policy — and returns the response. The SDK still builds
paths, encodes bodies, follows a walk's next links, fires the hooks and maps
statuses to errors.

An executor is anything with `#call(request)`. `request` is a
`Basecamp::ExecutorRequest`:

| Member | |
|--------|-|
| `method` | `"GET"`, `"POST"`, … |
| `url` | the absolute URL, query included — send it verbatim |
| `headers` | `User-Agent`, `Accept`, `Content-Type` and the call's `request_options` headers: the complete set. **Set** each one, replacing whatever your stack would add under that name; never append (a stack that adds its own `User-Agent` would send two). `Accept` and `Content-Type` go as given. `User-Agent` you may replace with your app's own, best with the SDK's appended (`"MyApp/2.1 #{request.header("User-Agent")}"`) so the API can still tell which SDK sent it. No `Authorization`: add your own |
| `body` | `nil` or a `Basecamp::RequestBody`: JSON as bytes (`body.data`), an upload as a file or stream (`body.open` gives a fresh IO each time, `body.length` may be `nil`, `body.on_progress` may be set) |
| `idempotent?` | whether the operation is safe to resend — your retry policy's input |
| `retry_policy` | the operation's own retry policy, read-only: `max_attempts` (1 for anything but a GET, since the default stack retries only GETs), `retry_on` statuses, `base_delay_ms`, `backoff`, and `retries?(status)`. What the default stack would do; honour it to match. A `Retry-After` on a retried status replaces the computed delay |
| `operation`, `operation_id` | the generated operation (`Basecamp::OperationInfo`, and its canonical id such as `"GetProject"`) |
| `request_options` | the call's `Basecamp::RequestOptions`, `values` included |

Return a `Basecamp::ExecutorResponse.new(status:, headers:, body:, url:, not_modified:)`
(`not_modified` defaults to false) for **every** status, 4xx and 5xx included — the SDK maps them. Raise
`Basecamp::Executor::CacheMiss` when a cache-only read finds nothing,
`Basecamp::Executor::Timeout` on a timeout (it becomes a retryable
`NetworkError`). Anything else you raise is your app's own error and reaches
the caller, and `on_request_end`'s result, unchanged: the same instance, not
wrapped as a `NetworkError` (a `Basecamp::Error`, such as a wrapped
`DefaultExecutor`'s `NetworkError`, passes as itself too). A caller that
wants one error type rescues `Basecamp::Error` and your executor's errors;
the SDK's own failures (statuses, decoding, usage refusals) are still
`Basecamp::Error`. A download's first hop is the exception: an error raised
there is the fixed `NetworkError`, holding nothing of yours, since your
executor may have followed the redirect to the signed URL.
Cancellation (`Timeout.timeout`, `Thread#raise`) passes through unwrapped.

With an executor the SDK adds **no** auth, retry, cache or redirect handling:
each call or page is exactly one `#call`, and the hooks see attempt 1 and
never `on_retry`. No token is needed to build the client. A call whose
options carry `configure:` is refused (there is no Faraday request to
configure), as is `executor:` together with `faraday:`. A download's first
hop goes through the executor; its signed second hop does not, running
uncredentialed on a connection the SDK builds on `Faraday.default_adapter`. OAuth,
discovery never do, and `get_absolute` (with `authorization.get`, which uses
it) is refused with a `UsageError`: it is a credentialed read off the API
origin, which an app executor would have to authenticate blind.

```ruby
class AppExecutor
  def initialize(http, tokens)
    @http = http      # your app's HTTP client
    @tokens = tokens  # your app's credentials
  end

  def call(request)
    # The request's headers are the complete set: send exactly these (plus
    # your own Authorization), replacing any your client adds by default.
    headers = request.headers.merge(
      "Authorization" => "Bearer #{@tokens.current}",
      "User-Agent" => "MyApp/2.1 #{request.header("User-Agent")}"  # optional: your app's, SDK token appended
    )
    body = request.body&.read_all
    policy = request.retry_policy
    response = nil
    policy.max_attempts.times do |attempt|
      sleep(policy.base_delay_ms / 1000.0 * (2**attempt)) if attempt.positive?
      response = @http.request(request.method, request.url, headers: headers, body: body)
      break unless policy.retries?(response.status)
    end
    Basecamp::ExecutorResponse.new(status: response.status, headers: response.headers,
      body: response.body, url: request.url)
  rescue MyHttp::TimeoutError => e
    raise Basecamp::Executor::Timeout, e.message
  end
end

client = Basecamp::Client.new(config: config, executor: AppExecutor.new(http, tokens))
```

If your executor caches responses, honour `Cache-Control: no-cache` on a
request: the edit composites (`todos`, `todolists` and `documents` `edit`,
`schedules.edit_entry`) and `schedules.update_entry` send it on the read they
make before their write, replacing any `Cache-Control` the caller gave, so the
block (or the recurring-entry check) sees the current record. The write, and read-only composites such as `recordings.summarize`,
keep the caller's options as given.

**Say when a response was revalidated.** If your executor's cache sent its
validators and the origin answered *this* request 304, return the stored 200
with `not_modified: true`. The SDK can't see that for itself: on a GET
answered 2xx the request hooks report it as `from_cache` on
`on_request_end`, and anything else ignores it (a 304 you hand back is still
an `api_error`). Left false, the hooks report `from_cache` false; set
wrongly, it hides a change, so never set it for a response your cache served
without asking the origin. The default executor keeps no cache, so it never sets it; a wrapper
that builds a new response decides for itself.

**Upload progress is declared, not assumed.** An executor that calls a body's
`on_progress` as bytes go out says so with `supports_upload_progress?`
returning true; one that doesn't define it is taken not to report. The
default stack declares it: it reports each chunk as Net::HTTP takes it for
the socket. Nothing in the SDK depends on progress firing; a UI that shows
progress checks `client.supports_upload_progress?` (on a `Client` or an
account) and shows an indeterminate state when it is false.

`Basecamp::DefaultExecutor.new(config:, token_provider:)` is the SDK's own
stack as an executor, for one that delegates to it after doing its own work.

Check yours with the executor conformance suite, which runs against a loopback
server on 127.0.0.1 and needs no test framework:

```ruby
report = Basecamp::ExecutorConformance.run(AppExecutor.new(http, tokens))
raise report.to_s unless report.passed?
```

It checks that a request is sent as given (`Accept` and `Content-Type`
exactly once and unchanged, `User-Agent` exactly once, the request's or your
app's own) and its reply returned as received, every status passes through,
a non-idempotent request is sent once, a write's redirect comes back rather
than being followed (a PUT's 302, a POST's 307 and a client's project update
answered 302 each reach the server once, with nothing sent to the
`Location`), a cache-only read misses as
`CacheMiss` (or a 504), a resource read twice comes back both times even
when the server answers a revalidation with 304 (the SDK sends no validator,
so a 304 reaching it is an `api_error`: an executor that adds
`If-None-Match` answers the 304 with its stored 200), a response marked
`not_modified` is one the origin answered 304 (the mark is never required), a
stored copy survives a 503 and a 500 (a cache-only read, `Cache-Control:
only-if-cached`, that hit before the error hits after it with the same body,
and one that missed misses), a download's hop 1 answered by a 302 comes back
as the redirect or the file on every read (never the 302's empty body stored
as a 200), a streamed body arrives whole (with progress
reported, if your executor declares `supports_upload_progress?`),
a read carrying `Fresh-After` goes to the origin, is revalidated and
stored, and no stored answer carries `Freshness` or `Fresh-After`
(`fresh-after-store`: such a read, sent with `Cache-Control: no-cache` as
the SDK sends it, is never answered from a store's fresh copy, whatever
cache policy your store keys on, a store that steps aside for it keeps the body from before the write,
and an entry keeps neither header, so neither a cache-only read nor a 304
answered from the entry carries an old one; an executor with no store
passes), cancellation propagates, a 304 that arrives after a newer response was
stored refreshes only the entry its own request validated (`late-304`: read
A, network-only (`Cache-Control: no-cache`) so a fresh stored copy doesn't
answer it, revalidates version 1 and the server holds its reply while a
network-only read B stores version 2, then A is answered 304, and a
cache-only read must still answer version 2; an executor that stores
nothing or sends no validator passes), and an error an executor raises reaches the caller
as the same instance (`errors-pass-through`, which runs on the suite's own
raising executor: it checks the SDK side of the seam, not yours).

Each case has 60 seconds (`ExecutorConformance::DEFAULT_CASE_TIMEOUT`),
retries included: an executor that resends a read answered 5xx spends its
backoff twice in the stored-copy case (and again on the 500 and 503 reads of
the status and send-once cases), so one whose policy waits longer than ~25 s
per failing read passes `case_timeout:` (seconds), or the conformance run
shortens its backoff (same retry rule, shorter waits).

## Environment Variables

`Basecamp::Config.from_env` (and `#load_from_env` on an existing config) reads these three. They are the only `BASECAMP_*` variables the SDK reads anywhere; the sole other environment read is `XDG_CONFIG_HOME`, for `Config.global_config_dir`.

| Variable | Description |
|----------|-------------|
| `BASECAMP_BASE_URL` | API base URL (default: `https://3.basecampapi.com`) |
| `BASECAMP_TIMEOUT` | Request timeout in seconds (default: `30`) |
| `BASECAMP_MAX_RETRIES` | Total request attempts for GET requests, including the initial request (default: `3`) |

```ruby
config = Basecamp::Config.from_env
client = Basecamp::Client.new(config: config, token_provider: token_provider)
```

Credentials are **not** among them. `BASECAMP_TOKEN` and `BASECAMP_ACCOUNT_ID` appear in the examples above only because the caller reads them and passes the values in; the SDK never looks them up. Pass the token to `Basecamp.client(access_token:)` or `StaticTokenProvider`, and the account ID to `#for_account`.

## Development

```bash
# Install dependencies
bundle install

# Run tests
bundle exec rake test

# Run linter
bundle exec rubocop

# Generate types from OpenAPI
ruby scripts/generate-types.rb
```

## License

MIT
