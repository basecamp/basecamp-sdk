# Basecamp Swift SDK

[![Swift 6.0](https://img.shields.io/badge/Swift-6.0+-orange.svg)](https://swift.org)
[![Platforms](https://img.shields.io/badge/Platforms-iOS%2016+%20|%20macOS%2012+-blue.svg)](https://developer.apple.com)
[![Test](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml/badge.svg)](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml)

Official Swift SDK for the [Basecamp API](https://github.com/basecamp/bc3-api).

**Looking for a method or a field?** [REFERENCE.md](REFERENCE.md) lists every service method with its signature and every model with its fields.

**Upgrading?** Read [MIGRATING.md](../MIGRATING.md) first, for every version you cross: it names the breaks the compiler won't catch.

## Features

- Full Swift 6 concurrency support (strict `Sendable` throughout)
- `59` services covering the complete Basecamp API <!-- @service-count -->
- Async/await API with structured concurrency
- ETag-based HTTP caching (opt-in)
- Automatic retry with exponential backoff
- Automatic pagination via Link headers
- Structured error enum with exhaustive `switch` matching
- Observability hooks for logging, metrics, and tracing
- Extensible service architecture via `AccountClient` extensions

## Requirements

- Swift 6.0+
- iOS 16+ / macOS 12+

## Installation

In Xcode: **File > Add Package Dependencies**, enter `https://github.com/basecamp/basecamp-sdk`, and choose the version you want.

Or add the package to your `Package.swift`. Replace `MAJOR.MINOR.PATCH` with the version you want — `Package.swift` requires a literal, so this snippet does not compile until you do:

<!-- not compiled: part of a package manifest -->
```swift
dependencies: [
    // Replace with the latest release:
    // https://github.com/basecamp/basecamp-sdk/releases/latest
    .package(url: "https://github.com/basecamp/basecamp-sdk", from: "MAJOR.MINOR.PATCH"),
],
targets: [
    .target(
        name: "YourApp",
        dependencies: [
            .product(name: "Basecamp", package: "basecamp-sdk"),
        ]
    ),
]
```

## Choosing products: link only what you use

The package is one library per service over a shared core, so an app links the
services it imports and nothing else. `Basecamp` is the umbrella: it re-exports
everything, exactly as the single module did before, and an app that depends on
it links every service.

| Product | What it is |
|---|---|
| `BasecampSDKCore` | `BasecampClient`, `AccountClient`, configuration, errors, pagination, hooks and transport |
| `Basecamp<Service>` | One per service (`BasecampTodos`, `BasecampProjects`, `BasecampBookmarks`, …): the service, its `account.<service>` accessor, and the models only it returns. Each re-exports `BasecampSDKCore` and the shared models it returns. |
| `BasecampMentions` | `Mentions` and `CommentsService.expandMentions` / `createWithMentions` |
| `BasecampRecordingSummaries` | `RecordingsService.summarize(_:)`, which reads through every recording type's service |
| `BasecampURLResolution` | `AccountClient.resolveURL(_:origins:)`: which read a Basecamp URL addresses (below). Core alone, no service |
| `Basecamp` | Everything above, re-exported |
| `BasecampDynamic` | `Basecamp` as a dynamic framework (below) |

The models more than one service returns (`Person`, `Project`, `Recording`,
`Todo`, …) live in internal `BasecampShared…` targets, grouped by the services
that return them, so an app links one only when it links a service that does.
They are not products: each service product re-exports the ones its models
live in.

**The size win comes only from the per-service products.** `import Basecamp`
links every service whatever you call: Swift keeps every public declaration of a
module it links, and the models' `Codable` conformances keep the rest, so the
linker strips almost nothing inside a module. Measured on a Release build for
generic iOS (Xcode 27.2), an app that makes one call:

| The app imports | Linked size |
|---|---|
| `Basecamp` before the split (one module) | 4,380 KB |
| `Basecamp` (the umbrella) | 5,104 KB |
| `BasecampTodos`, `BasecampCards`, `BasecampProjects`, `BasecampPeople`, `BasecampComments`, `BasecampMessages` | 1,294 KB |
| `BasecampBookmarks` | 712 KB |
| nothing (an empty app, for scale) | 67 KB |

<!-- not compiled: part of a package manifest -->
```swift
.target(
    name: "YourApp",
    dependencies: [
        .product(name: "BasecampTodos", package: "basecamp-sdk"),
        .product(name: "BasecampProjects", package: "basecamp-sdk"),
    ]
)
```

```swift
import BasecampTodos
import BasecampProjects

let account = BasecampClient(accessToken: token, userAgent: "MyApp/1.0").forAccount(accountId)
let projects = try await account.projects.list()
```

A model's module is decided by which services return it, so a model can move
between a shared-model module and a service module when the API changes. Import the
service modules your code calls, not the module a model happens to live in, and
a move never breaks you.

### Apps with extensions: `BasecampDynamic`

Each static product is copied into every binary that links it, so an app and a
widget or share extension that both use the SDK each carry their own copy.
`BasecampDynamic` is the whole SDK as one dynamic framework that the app and
its extensions share: the executables shrink to their own code (69 KB for the
one-call app above) and the framework is 3,912 KB, once, in the app bundle.
Choose it when two or more of your binaries use the SDK and the per-service
products would still add up to more than that; import `Basecamp` in code either
way. Link it instead of the static products, never beside them: a process that
holds both carries two copies of every SDK type, and Swift treats them as
different types.

### Names an app shares with the SDK

Two models were renamed because they collided with Foundation: `Calendar` is
`BasecampCalendar` and `Notification` is `BasecampNotification` (see
[MIGRATING.md](../MIGRATING.md)). Other model names (`Ping`, `OutOfOffice`)
keep their names, as do any an app declares itself (a `ProjectStatus`, say):
an app's own type of the same name wins inside the app's module, and the
module name reaches the SDK's. Through the umbrella that is `Basecamp.Ping`,
whichever module the model lives in. An app importing per-service products has
no `Basecamp` module to qualify with, so it writes the model's own module,
`BasecampPings.Ping`, and a model that moves to a shared-model module later breaks
that spelling. If you rely on qualified names, `import Basecamp` in the files
that need them is the stable choice, at the size cost above for the binary.

## Getting a token

Every Basecamp API request carries an OAuth 2.0 access token. There is no API key and no personal access token, so even a throwaway script starts here:

1. Choose the grant that matches how your code runs:

| Your integration | Grant | Who refreshes the token |
|---|---|---|
| already holds a token you obtained elsewhere | **static token** — `BasecampClient(accessToken:)` | you do |
| can receive a browser redirect (app with `ASWebAuthenticationSession`, or a local callback server) | **authorization code + PKCE** | your code |
| has no browser, but a person can approve on another device (CLI, headless server, TV) | **device flow** ([RFC 8628](https://www.rfc-editor.org/rfc/rfc8628)) | your code |

The one-line rule: **a redirect URI you control → authorization code; no browser but someone to approve → device flow; a token already in hand → static token.** An unattended daemon or CI job fits none of the three on its own — the device flow needs a person to enter the user code at the verification URI — so provision a token out of band and hand it to the process as a static or refresh token.

2. Get the client credentials that grant needs:

- **Authorization code + PKCE** — register your own integration at **<https://launchpad.37signals.com/integrations>**. You get a client ID, a client secret, and whatever redirect URI you nominated.
- **Device flow** — nothing to register. It runs as the pre-registered public `basecamp-cli` client, which sends no secret, against the device endpoint that discovery returns. Launchpad advertises no device endpoint, so a client you register there is not the one this flow uses.
- **Static token** — nothing to register; you already hold the token.

**This SDK ships no OAuth client.** It consumes tokens; it does not obtain them. `accessToken:` is never refreshed, so once it expires every call fails with `401`. For anything longer-lived, run the flow yourself (or in a companion service) and supply a [`TokenProvider`](#token-providers) that hands back a fresh token on each call — that is the extension point the SDK gives you in place of a built-in flow.

## Finding your account ID

Every API path is scoped to an account — `https://3.basecampapi.com/{accountId}/…` — so `forAccount` needs that number before your first call. One token can reach several accounts.

This SDK has no `authorization` service, because that endpoint lives on the authorization server rather than on the Basecamp API. Fetch it once yourself, from the server that issued your token:

```bash
# Launchpad-issued token. For a device-flow token, replace the host with the
# issuer discovery selected — that is where its authorization.json lives.
curl -s https://launchpad.37signals.com/authorization.json \
  -H "Authorization: Bearer $BASECAMP_TOKEN" \
  -H "User-Agent: MyApp/1.0 (you@example.com)"
```

Take `accounts[].id` for an entry whose `product` is `"bc3"` — that is Basecamp; the same response also carries `"hey"` and other 37signals products. `expires_at` tells you how long the token has left. A `User-Agent` identifying your app is required on every Basecamp request, including this one.

## Quick Start

```swift
import Basecamp

let client = BasecampClient(
    accessToken: "your-token",
    userAgent: "MyApp/1.0 (you@example.com)"
)

let account = client.forAccount("12345")

// List all projects
let projects = try await account.projects.list()
for project in projects {
    print("\(project.id): \(project.name)")
}
```

### One client per signed-in user

Make one `BasecampClient` per signed-in user and share it across your services, view models and background work. The client remembers what it just wrote (its [read-your-writes tokens](#reading-your-own-writes)), so its next reads show it. A second client doesn't know about those writes and can read old data.

`forAccount` is cheap, and every account client of one `BasecampClient` shares its tokens. Two clients don't, even over the same executor, transport or cache. Where you must have two, in an app and its extension say, hand the tokens over: pass each of `writer.freshAfter.tokens()` to `reader.freshAfter.absorb(token)`.

### Ids that arrive as words

Basecamp itself sometimes appears as a person, and its `id` arrives as a word such as `"basecamp"` or `"campfire"`. The SDK gives that `Person` an `id` of 0 and puts the word in `systemLabel`, which is `nil` for everyone else. Every such person has id 0, so check `systemLabel` before you look one up or key a list by id.

## Configuration

```swift
let config = BasecampConfig(
    baseURL: "https://3.basecampapi.com",  // default
    enableRetry: true,                      // default
    enableCache: false,                     // default
    maxPages: 10_000,                       // default
    timeoutInterval: 30                     // default (seconds)
)

let client = BasecampClient(
    accessToken: "your-token",
    userAgent: "MyApp/1.0 (you@example.com)",
    config: config
)
```

### Configuration Options

| Option | Default | Description |
|--------|---------|-------------|
| `baseURL` | `https://3.basecampapi.com` | Basecamp API base URL |
| `enableRetry` | `true` | Automatic retry on 429/503 |
| `enableCache` | `false` | ETag-based HTTP caching |
| `maxPages` | `10_000` | Maximum pages to follow during pagination |
| `timeoutInterval` | `30` | Request timeout in seconds |
| `developmentHTTPHosts` | `[]` | Hosts allowed plain HTTP, for a local server in a debug build (below) |
| `webOrigins` | `[]` | More web origins to take Basecamp links on, for staging, beta or a local server |

### Local development on a device

The client requires an HTTPS base URL, except for localhost. A physical
device can't reach your Mac's localhost, so to point it at a local Basecamp
over a LAN name, list that exact host in `developmentHTTPHosts`:

```swift
#if DEBUG
let config = BasecampConfig(
    baseURL: "http://3.basecamp.10.0.1.1.nip.io:3001",
    developmentHTTPHosts: [
        "3.basecamp.10.0.1.1.nip.io",
        "storage.3.basecamp.10.0.1.1.nip.io",  // signed download redirects
        "preview.3.basecamp.10.0.1.1.nip.io",
    ]
)
#endif
```

Set it only in debug builds; the SDK never reads it from anywhere but code.
Each entry is a bare host (no scheme, port, path or `*`), matched exactly and
case-insensitively, on any port: listing `a.test` does not admit `x.a.test`.
It exempts those hosts from HTTPS only, not from the same-origin checks: a
request, pagination link or redirect to a different listed host is still
refused, and credentials go only to the base URL's origin. It is the SDK's
counterpart of App Transport Security's `NSExceptionDomains` (and Android's
`network_security_config` `cleartextTrafficPermitted`); your app still needs
its own ATS exception for the same hosts. A malformed entry traps when the
config is built; an HTTP base URL on a host not listed traps when the client
is built, except through `init(executor:…)`, which throws
`BasecampError.usage`.

### Token Providers

For static tokens, pass a string directly:

```swift
let client = BasecampClient(
    accessToken: "your-token",
    userAgent: "MyApp/1.0 (you@example.com)"
)
```

For token refresh scenarios, use a custom `TokenProvider`:

```swift
let client = BasecampClient(
    tokenProvider: myTokenProvider,
    userAgent: "MyApp/1.0 (you@example.com)"
)
```

For non-Bearer authentication (API keys, cookies, mTLS), use a custom `AuthStrategy`:

```swift
let client = BasecampClient(
    auth: myAuthStrategy,
    userAgent: "MyApp/1.0 (you@example.com)"
)
```

## Services

The SDK exposes `59` account-scoped services. <!-- @service-count --> The tables below group the common ones; [REFERENCE.md](REFERENCE.md#services) has every service and method.

### Projects & Organization

| Service | Description |
|---------|-------------|
| `projects` | Project management, [logo upload and removal](../PROJECT-LOGOS.md) |
| `templates` | Project templates |
| `tools` | Project dock tools |
| `people` | People and users |

### To-dos

| Service | Description |
|---------|-------------|
| `todos` | Todo items |
| `todolists` | Todo lists |
| `todosets` | Todo set containers |
| `todolistGroups` | Todolist grouping/folders |

### Messages & Communication

| Service | Description |
|---------|-------------|
| `messages` | Message posts |
| `messageBoards` | Message boards |
| `messageTypes` | Message categories |
| `comments` | Comments on recordings |
| `campfires` | Chat rooms |
| `pings` | Pings: direct and group chats, each with its own Campfire |
| `embeds` | Embeds for rich text: create one for a URL, get it by sgid |
| `forwards` | Email forwards |

### Card Tables (Kanban)

| Service | Description |
|---------|-------------|
| `cardTables` | Card tables |
| `cards` | Card table cards |
| `cardColumns` | Card table columns |
| `cardSteps` | Card workflow steps |
| `wormholes` | Card table wormholes (cross-project moves) |

### Scheduling

| Service | Description |
|---------|-------------|
| `schedules` | Calendar schedules |
| `lineup` | Card lineup view |
| `checkins` | Automatic check-ins |

### Files & Documents

| Service | Description |
|---------|-------------|
| `vaults` | File folders |
| `documents` | Documents |
| `uploads` | File uploads |
| `attachments` | Binary attachments |

### Integrations & Events

| Service | Description |
|---------|-------------|
| `webhooks` | Webhook subscriptions |
| `subscriptions` | Notification subscriptions |
| `events` | Activity events |
| `recordings` | Generic recordings |
| `boosts` | Boosts / reactions |
| `subtasks` | Subtasks (checklist items) on to-dos and cards |

### Search & Reports

| Service | Description |
|---------|-------------|
| `search` | Full-text search |
| `reports` | Activity reports |
| `timeline` | Activity timeline |
| `timesheets` | Time tracking reports |

### Client Portal

| Service | Description |
|---------|-------------|
| `clientApprovals` | Client approval workflows |
| `clientCorrespondences` | Client communications |
| `clientReplies` | Client replies |
| `clientVisibility` | Client visibility settings |

## Uploading Files

`attachments.upload` creates a direct upload, then streams the file to it, with
progress, cancellation (cancel the task) and typed errors whose `hint` says
what to do next.

```swift
let attachment = try await account.attachments.upload(
    file: URL(fileURLWithPath: "q3-plan.pdf"),
    progress: { sent, total in print("\(sent) of \(total ?? 0)") })
let html = "<div>Draft attached.</div>" + attachment.richTextTag(caption: "Q3 plan")
```

`.data` and `.stream(length:open:)` sources upload bytes already in memory or
produced on demand. The `attachableSgid` can go into a local draft at once;
saving content that references it waits until the upload has finished.

The PUT carries the bytes' `Content-MD5`. Once Basecamp holds a file, it
answers a repeat PUT 204 only when that header names it, so the SDK's retry of
the PUT, or your resend after an answer was lost, is safe. The SDK reads the
source once for it before creating the upload (so an unreadable file fails
before anything is staged), then again as it sends: a `.stream`'s `open` is
called once for the digest and once per send. A `Content-MD5` of your own in
`requestOptions.headers` is replaced on the PUT. The generated
`uploadDirectUpload` computes nothing: pass `Content-MD5` in its
`requestOptions.headers` yourself.

For a background `URLSession`, which carries an upload while the app is
suspended, split the call in two. `prepareUpload(file:)` creates the upload and
returns a `PreparedUpload`; `authorize(_:)` builds the signed PUT for the
session, and `serialized()` gives a string for the task's `taskDescription`
that holds no credential. When the session reports back, perhaps after a
relaunch, rebuild it with `PreparedUpload(serialized:)` and call
`decode(response:request:body:)` for the `UploadedAttachment` or the typed
error. The prepared PUT carries the file's `Content-MD5`, computed once by
`prepareUpload` and kept in the serialized form.

A direct-upload PUT is meant to reach the account's origin and nothing else,
so a redirect of it is never followed. The SDK's own transport refuses one. In
your own session, call `DirectUploadRedirects.request(_:redirectedFrom:)` from
your task delegate's `urlSession(_:task:willPerformHTTPRedirection:newRequest:completionHandler:)`.
Apple calls that method only for tasks in default and ephemeral sessions: a
background session follows redirects without asking, so nothing can stop it
sending the file where a redirect points. What you can stop is taking that as
success: `decode(response:request:body:)`, given the task's `originalRequest`,
refuses an answer from any URL but the one the PUT was sent to.

```swift
let upload = try await account.attachments.prepareUpload(file: fileURL)
let task = backgroundSession.uploadTask(with: try await account.attachments.authorize(upload), fromFile: upload.fileURL)
task.taskDescription = try upload.serialized()
task.resume()
```

In the task delegate's `willPerformHTTPRedirection`, which only default and ephemeral sessions call:

```swift
completionHandler(DirectUploadRedirects.request(request, redirectedFrom: task.originalRequest))
```

And in its `didCompleteWithError`:

```swift
let upload = try PreparedUpload(serialized: task.taskDescription!)
let attachment = try upload.decode(response: task.response, request: task.originalRequest, body: receivedData)
```

## Downloading Files

Fetch an upload's file content in one call. The SDK fetches the upload
metadata, then follows the authenticated-hop + 302 flow against the signed
storage URL.

```swift
let account = client.forAccount("999999999")
let result = try await account.uploads.download(uploadId: 1069479400)
try result.body.write(to: URL(fileURLWithPath: "uploaded.bin"))
// result.contentType, result.contentLength, result.filename are also available
```

For any authenticated download URL (e.g. a `downloadUrl` you already have
in hand), use `AccountClient.downloadURL(_:)`:

```swift
let result = try await account.downloadURL(url)
```

Both return the whole file in memory. For a file that may be large, ask for its
temporary storage address instead and stream it to disk yourself:

```swift
/// The storage address is final: follow no redirect from it.
final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? { nil }
}

let storage = URLSession(configuration: .ephemeral, delegate: NoRedirects(), delegateQueue: nil)
let location = try await account.resolveDownloadURL(url)
let (file, response) = try await storage.download(from: location.url)
guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
// Move `file` into place; `location.filename` is its name.
```

The address needs no Basecamp credential, so send none, and never log or save it: anyone who
has it can fetch the file until it expires. Fetch it promptly; when it has expired, resolve
again. A local Basecamp that stores files on disk has no such address, and
`resolveDownloadURL` throws a usage error there: use `downloadURL`. With your own
[executor](#bring-your-own-executor), return the redirect of the operation
`ResolveDownloadURL` rather than following it.

A download is two requests. The first is an API request and goes where every
API request goes: your `Transport` (or executor), authenticated by the SDK,
never following the redirect. The second fetches the signed storage URL it
redirected to; that URL is the credential, so the request carries none and
does not ride your transport. It goes on `Transport.signedDownloadTransport`:
by default a `URLSession` the SDK owns, with no default headers, cookies,
credential storage, `URLCache` or delegate, bounded by
`BasecampConfig.timeoutInterval`, never retried and never redirected.
`URLSessionTransport(session:)` derives its second-hop session from your
session's configuration, so your proxy settings, TLS versions and timeouts
carry over, minus those request-level layers and your own `URLProtocol`
classes.

What doesn't carry over: your session's delegate, so certificate pinning, a
client certificate, or a proxy that authenticates through the delegate or
stored credentials; and your `URLProtocol` classes, so a URLProtocol-based
test stub. To keep one, name the second hop's transport yourself and have it
add nothing to a request:

```swift
struct PinnedTransport: Transport {
    let api: URLSessionTransport      // your session, with its pinning delegate
    let storage: URLSessionTransport  // a session with the same delegate, no headers or cookies

    func data(for request: URLRequest) async throws -> (Data, URLResponse) { try await api.data(for: request) }
    func data(for request: URLRequest, requestOptions: RequestOptions) async throws -> (Data, URLResponse) {
        try await api.data(for: request, requestOptions: requestOptions)
    }
    func data(for request: URLRequest, body: RequestBody, requestOptions: RequestOptions) async throws -> (Data, URLResponse) {
        try await api.data(for: request, body: body, requestOptions: requestOptions)
    }
    func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) { try await api.dataNoRedirect(for: request) }
    var signedDownloadTransport: any Transport { storage }
}
```

The SDK calls only the returned transport's `dataNoRedirect(for:)`, so a
`URLSessionTransport(session:)` returned here sends on that session itself.
A wrapper like this one reports `supportsUploadProgress` false, since only
`URLSessionTransport` itself declares it.

## Server-provided links

Basecamp hands out URLs for acting on a resource: a recording's `bookmark_url`,
a notification's `unread_url`, a to-do's `completion_url`. Models keep the
`String` and add a typed accessor (`bookmarkLink`, `unreadLink`, ...), and each
action has a `...ByLink` method that sends it to the link (SPEC §24):

```swift
// Bookmark a recording, and mark a notification read, through the links the API returned.
if let link = recording.bookmarkLink {
    try await account.bookmarks.bookmarkReadableByLink(link)
}
try await account.myNotifications.markReadableReadByLink(notification.unreadLink)

// A link you persisted as a string is wrapped with its kind's initializer.
try await account.todos.completeByLink(TodoCompletionLink(savedCompletionURL))
```

Each kind is its own type, so an `UnreadLink` cannot be passed where a
`BookmarkLink` is expected. Before anything is sent, the link must be absolute
with no userinfo, query or fragment, have no empty, dot or encoded-separator path
segment, be on the client's Basecamp (a link on `app.basecamp.com` is sent to
`3.basecampapi.com`), for this client's account, and end in
its kind's path; otherwise the call throws `BasecampError.usage` and nothing is
sent. A `...ByLink` method takes `requestOptions:` like every other operation and
reaches the request executor the same way, so cache and retry policy apply
unchanged.

Production needs no setup. A staging, beta or local Basecamp writes some links on
a web host of its own, so list that web origin in `webOrigins`:

```swift
let config = BasecampConfig(
    baseURL: "https://staging-api.example.com",
    webOrigins: ["https://staging.example.com"]
)
```

An entry is a scheme and a host, with its port if it has one and no path, matched
exactly; plain http needs localhost or a development host. A malformed one traps
when the configuration is built.
Nothing is ever sent to a listed origin: a link's request goes to the base URL's
origin. URL resolving accepts the same list.

## Resolving Basecamp URLs

Deep links, push notification targets, `app_url`s and pasted links are
Basecamp URLs the app did not ask for. `resolveURL` says which read one
addresses, offline and without guessing (SPEC.md §25), from a route table
generated from the spec. It sends nothing and is synchronous; it throws only for
a malformed `origins` entry, never for the URL.

```swift
import BasecampURLResolution   // or Basecamp
import BasecampTodos
import BasecampCampfires

switch try account.resolveURL(link) {
case .resource(let ref):
    switch ref.address {
    case .todo(let todoId):
        show(try await account.todos.get(todoId: todoId))
    case .campfireLine(let campfireId, let lineId):
        show(try await account.campfires.getLine(campfireId: campfireId, lineId: lineId))
    default:
        openInWebView(link)
    }
case .otherAccount(let accountId):
    route(link, toAccount: accountId)       // that account's client resolves it
case .unrecognized, .foreign, .invalid:
    openInWebView(link)
}
```

- `ref.address` is a `ResourceAddress`, one case per kind, carrying the read's
  ids named as the generated method takes them. `ref.kind` (`ResourceKind`),
  `ref.operation` (`"GetTodo"`), `ref.params`, `ref.id(_:)` and
  `ref.date(_:)` carry the same thing untyped.
- `ref.bucketId` is the project the URL is scoped by, when it names one.
  `ref.anchor` is the recording a `#__recording_<id>` fragment scrolls to: an
  unverified id of unknown kind, read with `account.recordings.get`.
- `ref.hasUnappliedQuery` is true when a report or listing link carried a
  query (a timesheet's dates, a page) that the reference does not: apply it
  from the URL, or open the URL instead of the unfiltered read.
- A resolved address is not a promise that the record exists; the read finds
  out.
- Account ids come back as bc3 writes them in a path, zero-padded to seven
  digits; build another account's client with that string.
- Every production origin (https on the default port at `3.basecampapi.com`,
  `api.basecamp.com`, `3.basecamp.com` and `app.basecamp.com`) counts as this client's Basecamp when
  the client is configured for any of them. A staging, beta or local bc3 app
  origin goes in `BasecampConfig.webOrigins`, or to one call in `origins`: `try account.resolveURL(link, origins:
  ["http://bc3.localhost:3000"])`. Plain http is accepted only for localhost and
  `developmentHTTPHosts`.

## Pagination

List methods automatically follow Link headers and return all pages:

```swift
// Fetches all pages automatically
let allProjects = try await account.projects.list()
print("Got \(allProjects.count) projects")

// Access pagination metadata
print("Total: \(allProjects.meta.totalCount)")
print("Truncated: \(allProjects.meta.truncated)")
```

### The `page` option

A positive `page` selects exactly that page: one request, that page's items,
no link-following.

```swift
let pageThree = try await account.projects.list(options: .init(page: 3))
print(pageThree.meta.truncated) // true when a further page existed
```

Omit `page` (or pass `0`) to auto-paginate the whole collection. `maxItems`
still trims a pinned page.

All the SDKs share these semantics — one request, that page only, no
link-following. See SPEC section 8.

### Reading one page at a time

Every auto-paginating list method has a page sibling named with `Page`
appended (`listPage`, `personProgressPage`, ...). It sends exactly one
request and returns a `Page`: that page's `items`, a `next` continuation
(nil on the last page), and `totalCount` (`X-Total-Count`, nil when absent).
The continuation is a plain string, so you can persist it and pass it back
later:

```swift
let first = try await account.projects.listPage()
for project in first { print(project.name) }

// Persist the continuation as a string (a cache, a scroll position)...
let saved: String? = first.next

// ...and read the page after it later, in one request.
if let saved {
    let second = try await account.projects.listPage(continuation: saved)
    print(second.items.count, second.hasNext, second.totalCount ?? 0)
}
```

A non-empty continuation wins: the call's filters and `page` are ignored,
and the continuation's own query is sent. A nil or empty continuation reads
the first page, where a positive `page` starts the reads at that page (`0`
or a negative `page` pins nothing).

A continuation must be the `next` of a page read on the same base URL:
one that is relative, or on another origin, is refused with
`BasecampError.usage` before any request is sent. Page siblings take the
same filters as their walking method, minus `maxItems`. A page read fires
the operation and request hooks, named as the walking operation.

## Retry Behavior

The SDK automatically retries requests on transient failures:

- **Retryable errors**: 429 (rate limit) and 503 (service unavailable)
- **Backoff**: Exponential with jitter
- **Rate limits**: Respects `Retry-After` header
- **Per-operation config**: Each operation has its own retry settings from the behavior model

Disable retry globally:

```swift
let config = BasecampConfig(enableRetry: false)
```

## Caching

The SDK supports ETag-based HTTP caching. **Caching is disabled by default** to avoid storing private data unexpectedly.

```swift
let config = BasecampConfig(enableCache: true)
let client = BasecampClient(
    accessToken: "your-token",
    userAgent: "MyApp/1.0 (you@example.com)",
    config: config
)

// First request fetches from API
let projects = try await account.projects.list()

// Second request returns cached data if unchanged (304 Not Modified)
let projects2 = try await account.projects.list()
```

The cache is in memory only: it is empty again when your app starts. To keep
responses between launches, or show them offline, cache them in an executor
([Bring your own executor](#bring-your-own-executor)).

The ETag cache is the only cache on the default transport: `URLSessionTransport()`
sends over a session with no `URLCache`, where `URLSession.shared`'s would keep
the first 200 itself and answer the origin's 304 with it, so the ETag cache (and
`observe`'s `notModified`) never saw a 304. A request the ETag cache validates
skips the URLCache of a session you pass to `URLSessionTransport(session:)` too;
any other request is that session's to cache.

## Reading your own writes

Basecamp answers some reads from replicas that can trail the primary by a
moment, so a read sent right after a write may not show it yet. A server that
supports read-your-writes tokens answers a write with a short opaque
`Fresh-After` token; the SDK keeps it and sends it back on the client's reads
for the next 15 seconds, and the server answers those from data that reflects
the write.

It is automatic. One jar per `BasecampClient`, shared by every account client
it makes and no one else ([one client per user](#one-client-per-signed-in-user)), in memory only:

- Every response's `Fresh-After` is captured, whatever the method. Each token
  is kept for its 15 seconds and a newer one never replaces an older one, so
  serial writes and writes in flight at once alike keep every token (at most
  four are held, the earliest received dropped first).
- Every GET and HEAD to the API origin carries the live tokens, oldest first,
  with `Cache-Control: no-cache` so no cache in between answers it from a copy
  stored before the write. Writes, cache-only reads and requests to any other
  origin carry none. A `Cache-Control` or `Fresh-After` you set per call
  replaces the SDK's.
- A response the server marks `Freshness: stale` is returned to you but never
  stored in the ETag cache, and a stale 304 answers from the stored copy
  without refreshing it.

To make a read fail when the server did not confirm it reflects your writes,
ask for `require`. It throws `NotConfirmedError`, a separate type (so an
exhaustive `switch` over `BasecampError` still compiles), carrying the
server's `freshness` (`stale` or `unknown`) and the HTTP status. It
is never retried; keep the write's pending state, and read again with
`require` while a token is live. `omit` sends no token (a background poller);
`automatic` is the default.

```swift
do {
    let todo = try await account.todos.get(
        todoId: todoId, requestOptions: .init().with(FreshnessMode.Key.self, .require))
} catch let error as NotConfirmedError {
    // error.freshness, error.httpStatus
}
```

On every page of a walk under `require`, the first page not marked fresh
fails it. A cache-only read under `require` always fails (a store cannot
confirm a write), and against a server that sends no tokens, so does every
`require` read: it is opt-in for that reason.

The jar is reachable for traffic the SDK does not send (your own networking,
a web view, a token carried across processes):

```swift
let tokens = client.freshAfter.tokens()   // the live ones, oldest first
try client.freshAfter.absorb(token)       // one received elsewhere; a value that
                                          // is not a token throws .usage
client.freshAfter.clear()                 // drop them all
```

## Idempotency keys

Every POST of an operation that is not idempotent (a create, a comment, a
completion) carries an `Idempotency-Key`: a quoted lowercase version 7 UUID,
minted at the call's first send, so every attempt of that call sends the same
one. A UUIDv7 carries the time it was minted, so a server that keeps keys for
a window refuses one older than that window instead of creating again.

To make a create safe across an app restart (an outbox), mint your own
UUIDv7 when the write is first sent, persist it with the pending record, and
pass it on every send; it goes out exactly as given:

```swift
let key = pendingTodo.idempotencyKey   // minted at first send, stored with the draft
let todo = try await account.todos.create(
    todolistId: listId, req: CreateTodoRequest(content: "Ship it"),
    requestOptions: RequestOptions(headers: ["Idempotency-Key": key]))
```

Your key is never quoted or unquoted: a bare token or a quoted string goes
out exactly as you pass it. Only a value no header can carry as a key (an
empty one, one over 257 characters, or one with a character outside printable
ASCII, 0x20 to 0x7E) throws `.usage` before anything is sent.

The client learns from its API origin whether it honours keys: a response
carrying `Idempotency-Key-Honored: ?1`, to any request at any status, says it
does, and a 2xx without it says it doesn't. That is kept in memory per
client, shared by its account clients. While the origin honours keys, a
create retries like any idempotent request under its declared retry policy,
network errors included, along with a 409 `idempotency_in_progress` after its
`Retry-After`; until then a create is sent once. If a create's response is
lost (a network error or timeout after it may have been sent) before the
client knows, it sends one `GET /my/profile.json` on the same account to find
out, and resends the create under the same key only if that answer says keys
are honoured. A status, a 500 included, is the server's answer and sends no
probe; nor does a call that could not resend anyway (retries off, no attempt
left, or cancelled).

A server that honours keys can refuse one. A 409 `idempotency_outcome_unknown`
or `idempotency_unreplayable`, or a 410 `idempotency_key_expired`, throws
`OutcomeUnknownError`: the create may or may not have happened. It carries the
`idempotencyKey` the request sent and the `httpStatus`, and is never retryable
(exit code 7). It is its own type, outside `BasecampError`, so your exhaustive
`switch` still compiles:

```swift
do {
    _ = try await account.todos.create(todolistId: listId, req: req, requestOptions: options)
} catch let error as OutcomeUnknownError {
    // Check whether it was created, or resend under error.idempotencyKey.
}
```

A 400 `idempotency_unsupported` to a key the SDK minted is sent once more
without one; to your own key it fails as any 400. Other errors a create fails
with are the `BasecampError`s they always were, with no key on them: a
`BasecampError` case can't gain one without breaking your `switch`, so pass
your own key if you need it after a failure.

Against today's servers the changes on the wire are the `Idempotency-Key`
header on non-idempotent POSTs, which they ignore, and one `GET
/my/profile.json` after a create's ambiguous failure on a client that has had
no 2xx yet. No create is resent, and errors are the ones they were.

## Endpoints without a method

When Basecamp has an endpoint this SDK doesn't have yet, write its service as
the SDK writes its own: subclass `BaseService` and give each call a name. Your
calls then get what every other call gets: sign-in, retries, errors, hooks,
request options and your executor. A POST carries an
[idempotency key](#idempotency-keys).

```swift
struct Widget: Decodable, Sendable { let id: Int; let createdAt: String }
struct NewWidget: Encodable, Sendable { let name: String }

final class WidgetsService: BaseService, @unchecked Sendable {
    // nil when Basecamp answers 204, which has no body.
    func current(requestOptions: RequestOptions = .init()) async throws -> Widget? {
        try await request(
            OperationInfo(service: "Widgets", operation: "GetCurrentWidget", resourceType: "widget", isMutation: false),
            method: "GET", path: "/my/widget.json", requestOptions: requestOptions)
    }

    func create(_ widget: NewWidget, requestOptions: RequestOptions = .init()) async throws -> Widget {
        try await request(
            OperationInfo(service: "Widgets", operation: "CreateWidget", resourceType: "widget", isMutation: true),
            method: "POST", path: "/widgets.json", body: widget, requestOptions: requestOptions)
    }
}

let widget = try await WidgetsService(accountClient: account).create(NewWidget(name: "Lamp"))
```

Paths start after the account id. The SDK writes and reads JSON names in
`snake_case`, so `createdAt` is `created_at`. For an endpoint that never answers
with a body, use `requestVoid`.

## Per-Call Request Options

An app that brings its own `Transport` often needs to tell it something about one
call — a cache policy, a tracing tag. Every generated operation takes a trailing
`requestOptions: RequestOptions = .init()`; the SDK carries it, unread, to
`Transport.data(for:requestOptions:)` on every request the call makes: each retry
attempt and every page of a walk.

```swift
enum CachePolicyKey: RequestOptionKey {
    typealias Value = MyCachePolicy
}

struct AppTransport: Transport {
    let api = URLSessionTransport() // sends as the SDK does: no write's redirect followed

    func data(for request: URLRequest, requestOptions: RequestOptions) async throws -> (Data, URLResponse) {
        switch requestOptions[CachePolicyKey.self] {
        case .cacheOnly?: return try await cachedResponse(for: request)
        default: return try await api.data(for: request, requestOptions: requestOptions)
        }
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await api.data(for: request)
    }

    func dataNoRedirect(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await api.dataNoRedirect(for: request)
    }
}

let projects = try await account.projects.list(
    requestOptions: .init().with(CachePolicyKey.self, .cacheOnly))
```

- **Values** are opaque: the SDK never reads, logs or sends them. They reach the
  wire only if your transport puts them there.
- **`headers`** are sent on every request of the call. `Authorization`,
  `User-Agent`, `Accept` and `Content-Type` belong to the SDK (in any case), and
  naming one — or a non-token name, a value with CR, LF or NUL, or two names
  that differ only by case — throws `BasecampError.usage` before anything is
  sent. A caller `If-None-Match` makes
  the call your own conditional GET: the ETag cache leaves that request alone.
- **`configure`** (`@Sendable (inout URLRequest) -> Void`) runs on every attempt
  and page, after the SDK's own headers and yours, and may change anything but
  the request's origin, its method and its `Idempotency-Key`: a changed
  scheme, host, port or method, or an added, removed or changed key, throws
  `BasecampError.usage` and that request is not sent (on a retry, the call
  ends there). Pass your own key in `headers`.
- **Redirects:** `URLSessionTransport` follows only a read's redirect. It
  strips your header names, with `Authorization`, from a redirect that leaves
  the API origin, and does not follow such a redirect at all when `configure`
  is set (the 3xx surfaces as an error). A read's same-origin redirect keeps
  every header, the credential included, until a hop leaves the origin: a
  chain that left it never gets the credential back. A write's redirect is
  never followed, on any origin (the 3xx surfaces as an error), since bc3
  redirects a recurring schedule entry's PUT to one occurrence, which would
  take it as an edit of that occurrence.
- The default `data(for:requestOptions:)` forwards to `data(for:)`, so existing
  transports compile and behave unchanged. Downloads (`downloadURL`) take no
  request options. Hooks are unchanged.

See SPEC section 13, "Per-Call Request Options".

### Cache policy and cached-then-fresh reads

`CachePolicy.Key` is the one request-options key the SDK itself reads. On a GET
it sends the policy as `Cache-Control` (`cacheOnly` is `only-if-cached`,
`networkOnly` is `no-cache`), before your own headers, so a caller
`Cache-Control` replaces it. A 504 answering an `only-if-cached` request is
`BasecampError.cacheMiss` and is never retried.

`observe` reads cached-then-fresh: with an app executor (below) it runs the read
once under `.cacheOnly`, emitting if your executor answered from its cache, then
once under `.networkOnly` (revalidate with the origin and store the answer).
Without one there is no SDK store, so it emits once, from the network.

```swift
for try await update in account.observe({ options in
    try await account.todos.list(todolistId: 1, requestOptions: options)
}) {
    render(update.value)          // update.source is .cache, then .network
}
```

Every hand-written composite (`todos.update`, `recordings.summarize`, ...)
takes `requestOptions` and passes them to each request it makes.

## Bring your own executor

An app that already has an HTTP layer (its own auth refresh, cache, offline
queue, metrics) can have the SDK send every API request through it.
`BasecampClient(executor:userAgent:)` takes a `RequestExecutor`; the SDK
still builds each request (URL, method, body, its own headers and your
`requestOptions.headers`), decodes the response, maps errors and walks pages,
and your executor sends it.

Return a write's redirect as it came, never follow it: `URLSession` would send
the write again, or turn it into a GET, wherever the redirect points. That is
what `NoWriteRedirects` is for.

```swift
struct AppExecutor: RequestExecutor {
    let session: URLSession
    let auth: AppAuth          // your token store and refresh
    // Your response cache. It skips an answer marked `no-store`, and drops
    // `Freshness` and `Fresh-After` from one it keeps.
    let cache: AppCache

    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        if request.header("Cache-Control") == "only-if-cached" {
            guard let hit = cache.response(for: request.url) else { throw ExecutorError.cacheMiss }
            return hit
        }
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) }
        // Your app's own User-Agent, with the SDK's token kept after it.
        urlRequest.setValue("MyApp/1.0 \(request.header("User-Agent") ?? "")", forHTTPHeaderField: "User-Agent")
        urlRequest.setValue("Bearer \(try await auth.token())", forHTTPHeaderField: "Authorization")

        var (data, response) = try await send(urlRequest, body: request.body)
        if (response as? HTTPURLResponse)?.statusCode == 401, try await auth.refresh() {
            urlRequest.setValue("Bearer \(try await auth.token())", forHTTPHeaderField: "Authorization")
            (data, response) = try await send(urlRequest, body: request.body)
        }
        let http = response as! HTTPURLResponse
        let result = ExecutorResponse(
            status: http.statusCode,
            headers: http.allHeaderFields as? [String: String] ?? [:],
            body: data, url: http.url)
        if request.method == "GET", http.statusCode == 200 { cache.store(result, for: request.url) }
        return result
    }

    private func send(_ request: URLRequest, body: RequestBody?) async throws -> (Data, URLResponse) {
        guard let body else { return try await session.data(for: request, delegate: NoWriteRedirects()) }
        var request = request
        request.httpBodyStream = try body.makeStream()   // opened afresh for each send
        return try await session.data(for: request, delegate: NoWriteRedirects())
    }
}

final class NoWriteRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest) async -> URLRequest? {
        ["GET", "HEAD"].contains(task.originalRequest?.httpMethod) ? request : nil
    }
}

let client = try BasecampClient(executor: AppExecutor(session: uncached, auth: auth, cache: cache),
                                userAgent: "MyApp/1.0 (you@example.com)")
```

What the SDK does and doesn't do on this path:

- **One `execute` per call, per page.** No SDK auth (`Authorization` is never
  set), retry, backoff, ETag cache or redirect policy: those are the
  executor's. `request.idempotent` says whether a retry is safe; a
  non-idempotent request must not be resent once it may have reached the
  server. A create carrying an `Idempotency-Key` is idempotent when it is
  built while the API origin honours keys; resend it only with the same key.
  The SDK sends no support probe on this path. `request.retryPolicy` is the operation's own retry policy (the
  default stack's attempts, statuses, base delay and backoff; `maxAttempts`
  is 1 when a resend is not safe or the client has `enableRetry` off; a
  download's first hop carries the download set, 429/502/503/504), for an
  executor that wants to retry the way the SDK would. The SDK never checks
  what you did with it. `DefaultExecutor` honours the whole policy, so a
  wrapper that narrows or caps `retryPolicy` before delegating changes what
  it does.
- **Headers are the complete set.** Set each of `request.headers` on the
  outgoing request, replacing what your own stack would add under the same
  name; don't append. An interceptor that appends its own `User-Agent` or
  `Accept` sends the header twice. Add only headers the request doesn't
  carry, such as `Authorization`. `User-Agent` is the one you may replace:
  your app's own identifies it better, and appending the SDK's value to it
  (`MyApp/1.0 basecamp-sdk-swift/x.y`, as the sketch does) lets the API still
  tell which SDK version sent the request. The conformance suite checks that
  `User-Agent`, `Accept` and `Content-Type` each arrive exactly once, and
  `Accept` and `Content-Type` unchanged.
- **The cache policy is a GET's.** On any other method the SDK hands you
  `requestOptions` with `CachePolicy.Key` set back to `.default` (and sends no
  policy `Cache-Control`), so a write called with `.cacheOnly`, a composite's
  PUT included, is sent rather than answered as a miss.
- **Edit reads revalidate.** The read an edit makes before its write
  (`todos.edit`, `todolists.edit`, `documents.edit`, `schedules.editEntry`)
  carries your options, but its `CachePolicy` is `.networkOnly` and it sends
  `Cache-Control: no-cache` in place of any of yours. An executor cache that
  honours either must go to the origin for it: a stale read there hands the
  edit's closure stale values. The write itself, and read-only composites,
  keep your options as given. The matching `update` methods make no read:
  each is one PUT of the fields you set, and Basecamp keeps the rest. The
  exception is `schedules.updateEntry`, which reads the entry first, only to
  refuse a recurring one; that read takes the same `.networkOnly` policy and
  `Cache-Control: no-cache` as an edit's.
- **Return every status.** A 4xx or 5xx comes back as an `ExecutorResponse`;
  the SDK turns it into `BasecampError` (reading `Retry-After` and
  `X-Request-Id` in any case). `status` is the final response's, 200 to 599:
  a 1xx is an interim response your HTTP stack must consume, and a status
  outside that range is refused with `BasecampError.usage`. Throw only when there is no response:
  `ExecutorError.cacheMiss` (nothing stored for an `only-if-cached` request),
  `ExecutorError.timedOut`, cancellation (`CancellationError` or
  `URLError(.cancelled)`, surfaced as `CancellationError`), or any other error,
  which reaches the caller as you threw it: the same instance, not wrapped
  in `BasecampError`, so your app's own error handling still recognises it.
  A `BasecampError` you throw (a wrapped `DefaultExecutor`'s) surfaces as it
  is. The one exception is a download's first hop, where any other error is
  the fixed `BasecampError.network`, since it may render the signed URL.
- **Hooks** fire once per `execute`, at attempt 1; `onRetry` never fires.
- **Bodies:** `request.body` is a `RequestBody` (`.data`, `.file` or
  `.stream`). Upload operations also take one (`attachments.create(body:name:)`,
  `campfires.createUpload(campfireId:body:name:)`), so a large file is streamed,
  never buffered. Upload progress is declared, not assumed: implement
  `supportsUploadProgress` to return true only if your executor calls
  `onProgress` as bytes go out (the protocol's default is false). A caller
  showing progress reads `client.supportsUploadProgress` and shows an
  indeterminate state when it is false. The default stack declares it on
  `URLSessionTransport`, not on a custom `Transport`.
- **Refused:** `requestOptions.configure` (it edits a `URLRequest` the SDK
  no longer builds) throws `BasecampError.usage` before `execute`, and so does
  `BasecampConfig(enableCache: true)` at construction. There is no `transport`
  parameter.
- **Downloads:** `downloadURL`'s first hop (the API request) goes through
  the executor; the second, to the signed storage URL, carries no credentials
  and never goes through the executor. It goes on the SDK's own bare
  `URLSession` (no default headers, cookies, credential storage or delegate),
  or on the transport you pass as
  `BasecampClient(executor:…, signedDownloadTransport:)`, used as given: the
  SDK calls its `dataNoRedirect(for:)` with a bare GET, so
  `URLSessionTransport(session: storageSession)` sends on that session,
  delegate included. Give it one that adds nothing to a request. OAuth token exchange never uses the
  executor.

- **Say when you revalidated.** When your cache sent validators, the origin
  answered that request 304, and you return the stored 200, pass
  `notModified: true` to `ExecutorResponse`. `observe` and `observePages`
  count it as the store's 304, so a network emission can say its value is
  the cached one and the app skips a redraw, and `onRequestEnd` reports it
  as `fromCache`. It is read only on a GET answered 2xx (a returned 304 is
  still an `api` error). Leaving it false costs only that redraw; setting it
  wrongly hides a change, so never set it for an answer your cache served
  without asking the origin.
- **Keep page walks whole.** `observePages`, and a `list` that reads every
  page, send each page with a `PageWalk` under `PageWalk.Key` in the request
  options. Store its `tag` with what you store or revalidate for that request
  (for a request without the key, a store clears the tag, and so does a 304 that
  changes the entry's `ETag`, `Link`, `X-Total-Count` or URL), and return it on a `cacheOnly` answer as
  `ExecutorResponse(…, walkTag:)`. Without it, `observePages`' cache emission
  holds the first page alone, since the SDK can't tell which pages came from
  one read. To also keep the last whole list through a failed walk, conform
  the executor you hand the client to `PageWalkStaging`: hold a begun walk's
  writes until `finishWalk(_:commit:)`, write them on `true` unless a walk begun
  later already wrote that entry, drop them on `false`, and apply removals at
  once. A 304 refreshes (or a held walk holds) only the entry its own request
  validated, while that entry is still the one stored: one that arrives after
  a newer 200 was stored answers from the entry it validated and writes
  nothing. `DefaultExecutor` conforms, for its own store. SPEC §13 "Page walks"
  has the rules; the conformance suite's `page-walk-tag`, `page-walk-staging`
  and `late-304` cases check them.
- **A URLCache hides the 304.** A session with a `URLCache` (`URLSession.shared`
  has one) revalidates on its own and hands you its stored 200 in place of the
  origin's 304, so the response alone can't tell you. Either take SDK traffic out
  of the URLCache and keep your own cache, as the sketch above does over
  `uncached`:

  ```swift
  let uncached: URLSession = {
      let configuration = URLSessionConfiguration.default
      configuration.urlCache = nil
      configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
      return URLSession(configuration: configuration)
  }()
  ```

  or let the URLCache be your cache and read its revalidations from the task's
  metrics: the load was revalidated when its last transaction went to the
  network and the origin answered it 304.

  ```swift
  final class RevalidationProbe: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
      private let lock = NSLock()
      private var _revalidated = false
      var revalidated: Bool { lock.withLock { _revalidated } }

      func urlSession(_ session: URLSession, task: URLSessionTask,
                      didFinishCollecting metrics: URLSessionTaskMetrics) {
          let last = metrics.transactionMetrics.last
          let revalidated = last?.resourceFetchType == .networkLoad
              && (last?.response as? HTTPURLResponse)?.statusCode == 304
          lock.withLock { _revalidated = revalidated }
      }
  }

  // What execute(_:) sends a GET with. A write keeps the delegate that refuses redirects.
  func get(_ urlRequest: URLRequest, on session: URLSession) async throws -> ExecutorResponse {
      let probe = RevalidationProbe()
      let (data, response) = try await session.data(for: urlRequest, delegate: probe)
      let http = response as! HTTPURLResponse
      return ExecutorResponse(
          status: http.statusCode, headers: http.allHeaderFields as? [String: String] ?? [:],
          body: data, url: http.url, notModified: http.statusCode == 200 && probe.revalidated)
  }
  ```

  An answer the URLCache served without asking the origin has no network
  transaction, and a fresh 200 has no 304, so neither is flagged. Missing a
  revalidation costs only a redraw.

`DefaultExecutor` is the SDK's own stack (auth, retry, ETag cache) as an
executor, for wrapping: an executor that adds metrics and forwards to a
`DefaultExecutor` keeps everything a plain client does. Its responses carry
`notModified` when its ETag cache answered a 304, so a wrapper that returns
them unchanged reports the revalidation; one that builds its own response
sets the flag itself. What it throws is already the SDK's: a transport
failure is `BasecampError.network`, a cache miss and a timeout are
`ExecutorError.cacheMiss` and `.timedOut`, so a wrapper that rethrows it
gives the caller what a plain client would.

### Checking an executor

The `BasecampExecutorConformance` library runs the executor contract against
yours, over a loopback server on 127.0.0.1, with no test framework:

```swift
import BasecampExecutorConformance

let report = await ExecutorConformance.run(AppExecutor(session: uncached, auth: auth, cache: cache))
XCTAssertTrue(report.passed, report.description)
```

It checks sixteen cases: requests sent as given, every status passed through
(and mapped by a client), a non-idempotent request sent once, a write's
redirect returned rather than followed (a PUT's 302, a POST's 307, and a
client's update answered 302 must each reach the server once, with nothing
sent to the `Location`: a `URLSessionTaskDelegate` that hands back every hop
fails, so return nil from `willPerformHTTPRedirection` unless
`task.originalRequest?.httpMethod` is GET or HEAD), a cache miss,
revalidation (two reads of one resource both succeed: an executor that sends
`If-None-Match` must answer the 304 from its own stored 200, since a raw 304
reaches the caller as an `api` error; then two direct executes of a second
resource, where a response carrying `notModified` fails unless that execute
sent the resource's ETag and got the 304, and returned the stored 200),
a stored copy kept through a 503 and a 500 (a cache-only read that hit
before the error must hit after it with the same body, and one that missed
must miss), a download's hop 1 answered by a 302 coming back as the redirect
or the file on every read (never the 302's empty body stored as a 200),
a streamed body sent whole (progress checked only when the executor
declares `supportsUploadProgress`), cancellation, the two page-walk cases
above, a 304 that arrives after a newer 200 was stored refreshing only the
entry its own request validated (`late-304`), and that an error an
executor throws reaches the caller as that same instance (the suite supplies
that executor: this case checks the SDK version you link), a page walk's
tag and staging, and read-your-writes (an update's `Fresh-After` returned
through the executor, the next read sending it once as given, and that read's
`Freshness: stale` answer never stored: an executor whose store honours
`no-store`, or that has none, passes), and `fresh-after-store` (a read
carrying `Fresh-After` and `no-cache`, as the SDK sends it, goes to the
server whatever the policy in its options says, revalidating any stored copy
with its ETag rather than stepping aside or answering from a fresh entry,
and comes back as the server's 200 with its `Freshness` and `Fresh-After`; a
store keeps that 200, so a later cache-only read sees the write; and a
stored copy keeps neither `Freshness` nor `Fresh-After`, so a 304 merged
with it carries no claim the server did not make: keep only the headers you
need, never the response's whole set). Point your
executor's auth at anything; the loopback server ignores it.

## Error Handling

Every failure the SDK produces is a `BasecampError`, save `NotConfirmedError` and `OutcomeUnknownError`
([Reading your own writes](#reading-your-own-writes)), and `RecordingSummaryError` when
`recordings.summarize` can't summarize a recording. Cancelling a call throws `CancellationError` or
`URLError(.cancelled)`. Match the cases your app does something about, and
end the `switch` with `default`: a later version can add a case.

```swift
do {
    let todo = try await account.todos.get(todoId: 456)
} catch let error as BasecampError {
    switch error {
    case .auth(let message, _, _):
        print("Sign in again: \(message)")
    case .notFound(let message, _, _):
        print("Gone, or not shared with you: \(message)")
    case .rateLimit(_, let retryAfter, _, _):
        if let seconds = retryAfter {
            try await Task.sleep(nanoseconds: UInt64(seconds) * 1_000_000_000)
        }
    case .network(let message, let cause):
        // The cause is the URLError, when there was one: .notConnectedToInternet is offline.
        let offline = (cause as? URLError)?.code == .notConnectedToInternet
        print(offline ? "You're offline" : "No answer: \(message)")
    case .validation(let message, _, _, _, let fieldErrors):
        print("Not accepted: \(message)")
        fieldErrors?.forEach { field, messages in
            messages.forEach { print("  \(field) \($0)") }
        }
    case .limitExceeded(let message, _, _):
        print("Account limit reached: \(message)") // don't retry
    default:
        print(error.message)
    }

    // On every case: message, hint, isRetryable, and exitCode for a command-line tool.
    if error.isRetryable { print("Worth trying again") }

    // Set only when Basecamp answered 2xx with a body this SDK couldn't decode.
    if let decodeFailure = error.decodeFailure { print(decodeFailure) }
}
```

### Error Cases

| Case | HTTP Status | Exit Code | Description |
|------|-------------|-----------|-------------|
| `.auth` | 401 | 3 | Authentication required |
| `.forbidden` | 403 | 4 | Access denied |
| `.notFound` | 404 | 2 | Resource not found |
| `.rateLimit` | 429 | 5 | Rate limit exceeded (retryable) |
| `.network` | - | 6 | Network error (retryable) |
| `.api` | 500, 502, 503, 504, other 5xx | 7 | Server error |
| `.ambiguous` | - | 8 | Multiple matches found |
| `.validation` | 400, 422 | 9 | Invalid request data |
| `.peopleConfirmationRequired` | 422 | 9 | This template copy would let more people into the project, so it needs confirming first |
| `.contentVersionConflict` | 409 | 7 | Someone changed the record since the `content_version` you sent |
| `.limitExceeded` | 507 | 10 | Account limit reached (file storage, projects, webhooks) — never retryable |
| `.cacheMiss` | 504 to `only-if-cached`, or none | 11 | A `CachePolicy.cacheOnly` read found nothing stored — never retryable |
| `.usage` | - | 1 | Configuration or argument error |

### Validation Errors

Basecamp rejects invalid writes with a body keyed by field. The SDK folds those
messages into `message` and keeps the raw map in the `.validation` case's
`fieldErrors` associated value, also reachable as a property on any
`BasecampError`:

```swift
do {
    try await account.calendars.updateCalendar(
        calendarId: calendarID,
        req: UpdateCalendarRequest(calendar: CalendarAttributes(color: "chartreuse")))
} catch let error as BasecampError {
    print(error.message) // "color: is not a valid color"

    for (field, messages) in error.fieldErrors ?? [:] {
        print("  \(field): \(messages.joined(separator: ", "))")
    }
}
```

`fieldErrors` is `nil` for every other error shape, and its messages are the raw
ones — `message` is capped at 500 characters, the map is not.

## Observability

### Custom Hooks

Implement the `BasecampHooks` protocol. All methods have default no-op implementations, so override only what you need:

```swift
struct LoggingHooks: BasecampHooks {
    func onOperationStart(_ info: OperationInfo) {
        print("\(info.service).\(info.operation) starting")
    }

    func onOperationEnd(_ info: OperationInfo, result: OperationResult) {
        if let error = result.error {
            print("\(info.service).\(info.operation) failed (\(result.durationMs)ms): \(error)")
        } else {
            print("\(info.service).\(info.operation) completed (\(result.durationMs)ms)")
        }
    }

    func onRetry(_ info: RequestInfo, attempt: Int, error: any Error, delaySeconds: TimeInterval) {
        print("Retrying \(info.method) \(info.url) (attempt \(attempt), delay \(delaySeconds)s)")
    }
}

let client = BasecampClient(
    accessToken: "your-token",
    userAgent: "MyApp/1.0 (you@example.com)",
    hooks: LoggingHooks()
)
```

### Combining Multiple Hooks

Use `ChainHooks` to compose multiple hooks. Start events fire in order; end events fire in reverse order:

```swift
let client = BasecampClient(
    accessToken: "your-token",
    userAgent: "MyApp/1.0 (you@example.com)",
    hooks: ChainHooks(LoggingHooks(), MetricsHooks())
)
```

### Zero Overhead When Disabled

By default, the SDK uses `NoopHooks` which compiles to empty method bodies — no overhead when observability isn't needed.

## Testing With Fakes

Every service has a protocol, `<Name>ServiceProtocol` (`TodosServiceProtocol`,
`ProjectsServiceProtocol`, ...), that the service class conforms to. Code that
should be testable without HTTP depends on the protocol and is handed the real
service in production:

```swift
struct ProjectHeader {
    let projects: any ProjectsServiceProtocol   // account.projects in the app

    func title(for id: Int) async throws -> String {
        try await projects.get(projectId: id).name
    }
}
```

A fake conforms to the protocol and to `BasecampFake`, and implements only the
methods its test calls. Every other method throws `NotFakedError`, including
methods the SDK adds in later releases, so a fake needs nothing new for them
unless one collides with a member the fake declares itself:

```swift
struct FakeProjects: ProjectsServiceProtocol, BasecampFake {
    let project: Project
    func get(projectId: Int, requestOptions _: RequestOptions) async throws -> Project { project }
}
```

Each requirement is the method's full signature, which ends in
`requestOptions: RequestOptions` (the per-call options, SPEC §13), so a fake
implements `get(projectId:requestOptions:)`, not `get(projectId:)`.
Protocol requirements cannot carry default arguments, so a convenience
supplies them: `projects.get(projectId: 1)` and `projects.list()` work on the
protocol type as they do on the class, and so do the page siblings'
`projects.listPage()` and `projects.listPage(continuation: page.next)`. A
fake that implements only the shorter form still compiles, since it merely
shadows the convenience, but a caller holding the protocol type reaches the
requirement, which throws a `NotFakedError` naming it:

```
ProjectsServiceProtocol.get(projectId:requestOptions:) isn't faked. If you implemented get(projectId:), add requestOptions _: RequestOptions
```

A raw upload's `RequestBody` overload (`attachments.create(body:name:)`) is a
requirement too, and so is every link sibling, whose link stays unlabelled: a
fake implements `starBucketByLink(_ link: StarLink, requestOptions _: RequestOptions)`.
The protocols refine `Sendable`, so a fake that records
calls is an `actor`:

```swift
actor RecordingProjects: ProjectsServiceProtocol, BasecampFake {
    private(set) var listed: [ListProjectOptions?] = []
    func list(options: ListProjectOptions?, requestOptions _: RequestOptions) async throws -> ListResult<Project> {
        listed.append(options)
        return ListResult([], meta: ListMeta())
    }
}
```

The hand-written composites
(`todos.update`, `todos.edit`, `recordings.summarize`, ...) live on the
classes only and are not protocol requirements.

## Not Yet Available

- OAuth helpers (discovery, PKCE, token exchange)
- Webhook signature verification

## License

MIT
