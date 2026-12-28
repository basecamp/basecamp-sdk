# Basecamp Kotlin SDK

[![Kotlin 2.3+](https://img.shields.io/badge/Kotlin-2.3+-blue.svg)](https://kotlinlang.org)
[![GitHub Packages](https://img.shields.io/badge/GitHub%20Packages-com.basecamp%3Abasecamp--sdk-blue)](https://github.com/basecamp/basecamp-sdk/packages)
[![Test](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml/badge.svg)](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml)

Official Kotlin SDK for the [Basecamp API](https://github.com/basecamp/bc3-api).

**Looking for a method or a field?** [REFERENCE.md](REFERENCE.md) lists every service method with its signature and every model with its fields.

**Upgrading?** Read [MIGRATING.md](../MIGRATING.md) first, for every release you cross. It says what each one asks of your app, starting with what no compiler will tell you.

## Features

- Kotlin Multiplatform (JVM target)
- Builder DSL for client configuration
- `59` services covering the complete Basecamp API <!-- @service-count -->
- OAuth 2.0 with PKCE support
- Webhook signature verification (HMAC-SHA256)
- Automatic retry with exponential backoff
- Automatic pagination via Link headers
- One sealed class for errors, so a `when` picks out the ones your app acts on
- Observability hooks for logging, metrics, and tracing
- Built on Ktor and kotlinx.serialization

## Requirements

- JDK 17+, or Android (the JVM artifact runs there as is; see [HTTP engine](#http-engine))
- Kotlin 2.3+ (see [Dependency versions](#dependency-versions))
- A Ktor client engine: `basecamp-sdk-cio` on the JVM, or the one your app already uses (see [HTTP engine](#http-engine))

**Compatibility policy (pre-1.0).** The 0.x series makes no across-the-board
source-compatibility promise. The default is append-only — new optional
parameters go after existing ones, so most minor versions compile unchanged —
but a minor version **may break source compatibility to correct the model**,
and some have. The SDK is generated from a spec that describes a server it
does not control; where the two disagree, the spec is wrong and gets fixed,
even when the fix renames a type, removes one, makes a member required, or
adds a required parameter ahead of existing ones. Shipping a knowingly wrong
model to protect a signature is the worse trade before 1.0.

Every such release documents its breaks in [MIGRATING.md](../MIGRATING.md) and
carries the `breaking` label, so they arrive in the release notes under
**⚠️ Breaking Changes**. v0.13.0 is one: it removed `TodolistGroup` and
`UpdateScheduleEntryBody`, made `Todolist.description` and `ScheduleEntry`'s
three timing members required, and added a leading `bucketId` to nine
operations.

**Binary** compatibility is not promised at all, in any release. Kotlin
default-argument and data-class synthetics make it infeasible, so recompile
against each version rather than dropping a new jar under an old build —
`copy`/`componentN` signatures move whenever a data class gains or reorders a
member, and a stale binary can hit `NoSuchMethodError` where the source would
have compiled clean. There is deliberately no binary-compatibility-validator
`.api` dump, because publishing one would imply a guarantee this project does
not make.

Generated **options** classes are the one place with a positional guarantee.
The generator pins the shipped order per class in
`sdk/src/commonMain/kotlin/com/basecamp/sdk/generated/options-param-order.json`
and appends new parameters after it, so a parameter added to an operation can
never displace one you already pass positionally. That pin covers options
classes only — response **models** like `ScheduleEntry` are not in it, and
v0.13.0 moved three of its members to positions 13–15.

## Installation

The SDK is published to [GitHub Packages](https://github.com/basecamp/basecamp-sdk/packages). GitHub Packages requires an access token for every download — including for public packages like this one — so there are three steps rather than one.

### 1. Create an access token

Create a [**classic** personal access token](https://github.com/settings/tokens) with the `read:packages` scope. Fine-grained personal access tokens do not work with GitHub Packages.

### 2. Store the credentials

Put them in `~/.gradle/gradle.properties`, so they stay out of your repository:

```properties
gpr.user=YOUR_GITHUB_USERNAME
gpr.key=YOUR_CLASSIC_TOKEN
```

The repository block below also reads the `GITHUB_USER` and `GITHUB_ACCESS_TOKEN` environment variables. Those names are this project's own convention, not GitHub Actions defaults — Actions gives you `github.actor` and `secrets.GITHUB_TOKEN` — so a workflow has to map them:

```yaml
env:
  GITHUB_USER: x-access-token
  GITHUB_ACCESS_TOKEN: ${{ secrets.GITHUB_TOKEN }}
```

`secrets.GITHUB_TOKEN` is scoped to the repository running the workflow. To consume the package from a *different* repository, grant that repository access under the package's Actions access settings and give the job `permissions: packages: read` — that avoids a long-lived PAT. Failing that, store a classic PAT as a secret and use it as `GITHUB_ACCESS_TOKEN`.

The username is not load-bearing; GitHub Packages authenticates on the token. `${{ github.actor }}` works just as well as `x-access-token`.

### 3. Declare the repository and dependency

In your `build.gradle.kts`:

<!-- not compiled: a Gradle script -->
```kotlin
repositories {
    mavenCentral()
    maven {
        url = uri("https://maven.pkg.github.com/basecamp/basecamp-sdk")
        credentials {
            username = project.findProperty("gpr.user") as String? ?: System.getenv("GITHUB_USER")
            password = project.findProperty("gpr.key") as String? ?: System.getenv("GITHUB_ACCESS_TOKEN")
        }
    }
}

dependencies {
    // Replace VERSION with the latest release:
    // https://github.com/basecamp/basecamp-sdk/releases/latest
    implementation("com.basecamp:basecamp-sdk-cio:VERSION")  // the SDK plus Ktor's CIO engine
}
```

`basecamp-sdk-cio` is `basecamp-sdk` plus Ktor's CIO engine. An app that already has a Ktor engine (an Android app's OkHttp) depends on `com.basecamp:basecamp-sdk:VERSION` alone; see [HTTP engine](#http-engine).

`mavenCentral()` is needed for the SDK's own dependencies — Ktor, kotlinx.serialization, and the Kotlin stdlib all resolve from there.

### Maven

Maven needs a different artifact, plus its own repository declaration and credentials.

Depend on **`basecamp-sdk-jvm`** (or **`basecamp-sdk-cio-jvm`** for the SDK with the CIO engine), not `basecamp-sdk`. Gradle reads the Gradle Module Metadata that ships alongside the root `com.basecamp:basecamp-sdk` artifact and transparently redirects to the JVM variant. Maven does not read that metadata, so it resolves the root jar directly — which *succeeds*, and puts a Kotlin Multiplatform metadata jar containing no classes on your classpath. Nothing fails until compile time.

```xml
<dependency>
  <groupId>com.basecamp</groupId>
  <artifactId>basecamp-sdk-cio-jvm</artifactId>
  <!-- Replace with the latest release: https://github.com/basecamp/basecamp-sdk/releases/latest -->
  <version>VERSION</version>
</dependency>
```

Declare the repository in the same `pom.xml`:

```xml
<repositories>
  <repository>
    <id>github</id>
    <url>https://maven.pkg.github.com/basecamp/basecamp-sdk</url>
  </repository>
</repositories>
```

And put the credentials in `~/.m2/settings.xml`, where `<id>` must match the repository's:

```xml
<settings>
  <servers>
    <server>
      <id>github</id>
      <username>YOUR_GITHUB_USERNAME</username>
      <password>YOUR_CLASSIC_TOKEN</password>
    </server>
  </servers>
</settings>
```

### HTTP engine

`basecamp-sdk` depends on the Ktor client API and bundles no engine, so it never puts a second HTTP stack beside your app's. The engine comes from one of these:

| You have | Depend on | Build the client with |
|---|---|---|
| A JVM app with no Ktor engine | `basecamp-sdk-cio` | nothing extra: Ktor finds CIO on the classpath |
| An Android app on OkHttp | `basecamp-sdk` and `io.ktor:ktor-client-okhttp` | `engine = OkHttp.create()`, or `OkHttp.create { preconfigured = ... }` to share the app's connection pool (see below) |
| A configured Ktor `HttpClient` | `basecamp-sdk` | `httpClient = yourClient` (the SDK doesn't close it) |

With no `engine` or `httpClient` set, the SDK takes the engine Ktor's own lookup picks from the classpath: the highest-priority one (CIO ranks lowest), with classpath order breaking ties. With none there, building the client fails at once with an `IllegalStateException` that says what to add. So do the OAuth helpers (`discover`, `exchangeCode`, the device flow) called without a `client`. With more than one engine on the classpath, set `engine` to say which.

A `preconfigured` OkHttp client brings its interceptors along, and they run on every request the SDK sends through that engine, including a download's second hop to a signed storage URL on another host, which the SDK sends without `Authorization`. An interceptor that adds your app's own credential to every request would add it there too. Share a client whose interceptors only touch their own origin, or give the SDK a client without them (`newBuilder()` copies interceptors, so remove them from its `interceptors()` list).

With `httpClient = yourClient`, a download's first hop (the API request that answers with a redirect to the file) runs on your client like every other API request: its plugins (auth, cookies, `DefaultRequest`, logging) and its `HttpTimeout` apply, and the SDK's `timeout` doesn't. The SDK replays your configuration on the same engine with `followRedirects = false` (as `yourClient.config { }` would, but without taking over your engine's lifecycle), so it can read the redirect itself; state a plugin creates inside your configuration block is rebuilt for each download: a cookie storage you didn't pass in starts empty, and a bearer `Auth` provider starts with no cached tokens, so `loadTokens` runs again, and a token it refreshes there isn't cached on your client. Keep such state outside the block (pass the storage in, and have `loadTokens` read your own token store) to share it. Ktor's `followRedirects` doesn't reach an `HttpRedirect` you install explicitly, which would follow that redirect to the storage host with your plugins aboard, so on such a client the first hop runs on your engine alone, as the second does. The second hop, to the signed storage URL, runs on your client's engine alone: none of your plugins reaches the storage host, your engine's own settings (an OkHttp engine's timeouts, proxy and TLS) apply, and the SDK's `timeout` bounds it.

The JVM artifact is Java 17 bytecode, depends on nothing Android lacks, and works in an Android app unchanged. There is no separate Android artifact. `generatePkce` and `generateState` use `java.util.Base64`, which needs API 26, and so does a named `timeZone` other than `"UTC"` on `reports.upcomingMerged` and `myUpcomingScheduleMerged`, which resolves through `java.time.ZoneId` (or core library desugaring below 26); leaving `timeZone` out, or passing `"UTC"`, reads in UTC without it.

#### Dependency versions

The SDK's POM asks for Ktor 3.6.2, kotlinx.serialization 1.12.0, kotlinx.coroutines 1.11.0 and kotlin-stdlib 2.4.21 as floors, the versions CI builds and tests with. The SDK is compiled with Kotlin 2.4.21, and a Kotlin compiler reads metadata up to one version newer than its own, so an app compiles against it on Kotlin 2.3 or newer, with kotlin-stdlib raised to 2.4.21. Kotlin, serialization and coroutines stay at the versions Basecamp's Android app builds with; the SDK raises them only when it needs something from a newer release. Ktor before 3.6.2 has a known vulnerability in its client cache ([CVE-2026-142045](https://www.cve.org/CVERecord?id=CVE-2026-142045)). Gradle resolves each library to the highest version anything in the build asks for, so an app at or above a floor keeps its own version; only an app below one is moved up to it. The SDK also depends on `io.ktor:ktor-bom` at the floor as a platform, which gives every Ktor module in your build, your engine included, the same floor: an app on an older Ktor is raised to 3.6.2 across the board rather than keeping its engine behind `ktor-client-core`. It is a floor, not an alignment: each module still resolves to the highest version anything asks for, so an app that moves only `ktor-client-core` past 3.6.2 can still end up with modules at different versions. When you upgrade Ktor, declare `implementation(platform("io.ktor:ktor-bom:<your version>"))` yourself so every module moves together. kotlinx.serialization and kotlinx.coroutines align through their own BOMs. The SDK uses kotlinx-io only through Ktor, so its version is whatever your Ktor needs. To see what your build resolved, run `./gradlew :app:dependencyInsight --configuration releaseRuntimeClasspath --dependency io.ktor`. Maven doesn't read Gradle's platform metadata, so a Maven build aligns Ktor by importing `io.ktor:ktor-bom` in its own `<dependencyManagement>`.

### Troubleshooting

| Error | Cause |
|---|---|
| `Could not find com.basecamp:basecamp-sdk` | The `maven { }` repository block is missing. |
| `Username must not be null!` | Neither `gpr.user` nor `GITHUB_USER` is set. |
| `Received status code 401 from server: Unauthorized` | The token is wrong, expired, fine-grained rather than classic, or missing the `read:packages` scope. |

## Getting a token

The access token in the snippets below is a **Basecamp API** token. It is unrelated to the GitHub token above, which only downloads the artifact.

Every Basecamp API request carries an OAuth 2.0 access token. There is no API key and no personal access token, so even a throwaway script starts here:

1. Choose the grant that matches how your code runs:

| Your integration | Grant | Who refreshes the token |
|---|---|---|
| already holds a token you obtained elsewhere | **static token** — `accessToken("…")` | you do |
| can receive a browser redirect (web app, or a local callback server) | **authorization code + PKCE** — [`Authorization Flow`](#authorization-flow) | you, calling the SDK's `refreshToken()` from `accessToken { … }` |
| has no browser, but a person can approve on another device (CLI, headless server, TV) | **device flow** — [`Device Authorization Flow`](#device-authorization-flow-rfc-8628) | you, calling the SDK's `refreshToken()` from `accessToken { … }` |

The one-line rule: **a redirect URI you control → authorization code; no browser but someone to approve → device flow; a token already in hand → static token.** An unattended daemon or CI job fits none of the three on its own — the device flow needs a person to enter the user code at the verification URI — so provision a token out of band and hand it to the process as a static or refresh token.

2. Get the client credentials that grant needs:

- **Authorization code + PKCE** — register your own integration at **<https://launchpad.37signals.com/integrations>**. You get a client ID, a client secret, and whatever redirect URI you nominated.
- **Device flow** — nothing to register. It runs as the pre-registered public `basecamp-cli` client, which sends no secret, against the device endpoint that discovery returns. Launchpad advertises no device endpoint, so a client you register there is not the one this flow uses.
- **Static token** — nothing to register; you already hold the token.

`accessToken("…")` hands back that exact string forever and never refreshes, so once the token expires every call fails with `401`. The lambda form, `accessToken { fetchFreshToken() }`, is re-invoked per request — that is where a refresh belongs.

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

Service accessors are extension properties, so `account.projects` needs the `com.basecamp.sdk.generated` import as well as the client's. Every service method is `suspend`, so the calls need a coroutine.

```kotlin
import com.basecamp.sdk.BasecampClient
import com.basecamp.sdk.generated.projects

suspend fun main() {
    val client = BasecampClient {
        accessToken("your-token")
        userAgent = "MyApp/1.0 (you@example.com)"
    }

    val account = client.forAccount("12345")

    // List all projects
    val projects = account.projects.list()
    for (project in projects) {
        println("${project.id}: ${project.name}")
    }

    // Clean up when done
    client.close()
}
```

### One client per signed-in user

Make one `BasecampClient` per signed-in user and share it across your services, view models and background work. The client remembers what it just wrote (its [read-your-writes tokens](#read-your-writes-tokens)), so its next reads show it. A second client doesn't know about those writes and can read old data.

`forAccount` is cheap, and every account client of one `BasecampClient` shares its tokens. Two clients don't, even over the same executor, Ktor `HttpClient` or cache. Where you must have two, in two processes say, hand the tokens over: pass each of `writer.freshAfter.tokens()` to `reader.freshAfter.absorb(token)`.

### Ids that arrive as words

Basecamp itself sometimes appears as a person, and its `id` arrives as a word such as `"basecamp"` or `"campfire"`. The SDK gives that `Person` an `id` of 0 and puts the word in `systemLabel`, which is null for everyone else. Every such person has id 0, so check `systemLabel` before you look one up or key a list by id.

## Configuration

```kotlin
val client = BasecampClient {
    // Authentication (required — pick one)
    accessToken("your-token")             // static token
    accessToken { fetchFreshToken() }     // dynamic token provider
    auth(myCustomAuthStrategy)            // custom auth strategy

    // Options (all optional)
    baseUrl = "https://3.basecampapi.com" // default
    userAgent = "MyApp/1.0"              // default: basecamp-sdk-kotlin/VERSION
    enableRetry = true                    // default
    hooks = consoleHooks()                // default: NoopHooks

    // Advanced
    engine = OkHttp.create()              // Ktor engine (default: the one on the classpath)
    httpClient = myKtorClient             // pre-configured Ktor HttpClient
}
```

### Configuration Options

| Option | Default | Description |
|--------|---------|-------------|
| `baseUrl` | `https://3.basecampapi.com` | Basecamp API base URL |
| `userAgent` | `BasecampConfig.DEFAULT_USER_AGENT` | User-Agent header |
| `enableRetry` | `true` | Automatic retry on 429/503 |
| `enableCache` | `false` | Deprecated: has no effect until the SDK's ETag store lands (#1142); setting it logs a warning |
| `timeout` | `30s` | Request timeout on the client the SDK builds, except that a file or stream upload is bounded by how long none of it moves, not by how long it takes; with your own `httpClient`, its `HttpTimeout` applies instead, and this bounds only a download's second hop (see [HTTP engine](#http-engine)) |
| `maxRetries` | `3` | The most times a request is sent, the first included. It can lower an operation's own limit, never raise it (see [Retry Behavior](#retry-behavior)) |
| `maxPages` | `10_000` | Maximum pages to follow during pagination |
| `developmentHttpHosts` | empty | Hosts allowed to use plain http (see [Local development on a device](#local-development-on-a-device)) |
| `webOrigins` | empty | More web origins to take Basecamp links on (staging, beta or a local Basecamp) |

### Local development on a device

An app on a physical device can't reach `localhost` on your machine, so plain
http is refused for any other host by default. To talk to a local Basecamp over
a LAN name, list those exact hosts:

```kotlin
val client = BasecampClient {
    accessToken(token)
    baseUrl = "http://3.basecamp.10.0.1.1.nip.io:3001"
    if (BuildConfig.DEBUG) {
        developmentHttpHosts = setOf("3.basecamp.10.0.1.1.nip.io")
    }
}
```

Set it only in debug builds. Each entry is a bare host (no scheme, port, path or
wildcard), matched exactly and case-insensitively, on any port: listing a host
does not admit its subdomains. It exempts those hosts from HTTPS only, never
from the same-origin checks: the credential still goes only to the base URL's
origin, and pagination, server-provided links and redirects stay on it. It is
the SDK's side of the platform's own cleartext opt-in, which the app also needs:
Android's `network_security_config` `<domain-config cleartextTrafficPermitted="true">`
(Apple's equivalent is App Transport Security `NSExceptionDomains`).
A download's signed second hop (`http://storage.3.basecamp.10.0.1.1.nip.io:3001`,
`http://preview.…`) is fetched without credentials and this SDK does not
gate its scheme, so it needs no entry here; the platform's opt-in still needs
those hosts.

## OAuth 2.0

The SDK includes full OAuth 2.0 support with PKCE for Basecamp's Launchpad identity provider.

### Discovery

Three composable operations follow the resource-first model (RFC 9728 + RFC 8414):

```kotlin
import com.basecamp.sdk.oauth.*

// Direct RFC 8414 Authorization Server metadata (issuer bound by code-point).
val config = discover("https://launchpad.37signals.com")

// Resource-first discovery: start from the API/resource host, select the
// advertised authorization server, and fall back to Launchpad when appropriate.
when (val result = discoverFromResource("https://3.basecampapi.com")) {
    is DiscoveryResult.Selected -> useConfig(result.config)          // a BC5 AS was committed
    is DiscoveryResult.FallBack -> useConfig(discoverLaunchpad())    // reason: resource_discovery_failed | no_as_advertised
}
```

`discoverFromResource` returns a `DiscoveryResult` for the two soft outcomes and
**throws** `BasecampException.DiscoverySelection` for every hard failure (e.g.
`ambiguous_issuers`, `issuer_mismatch`, `as_fetch_failed`) once a BC5 issuer is
committed — a hard failure is never converted into a Launchpad request. Pass an
`expectedIssuer` to select authoritatively instead of by exclusion.

All discovery fetches are SSRF-hardened: HTTPS-only origins (localhost exempt),
origin validated with the transport URL parser before any socket opens, redirects
suppressed, timeouts bounded, and response bodies read under a bounded cap.

`OAuthConfig.authorizationEndpoint` is **nullable** (`String?`): device-only
authorization servers omit it, so authorization-code consumers must assert its
presence before use (`token_endpoint` is always present).

### Authorization Flow

```kotlin
import com.basecamp.sdk.oauth.*

// 1. Discover OAuth endpoints
val config = discoverLaunchpad()

// 2. Generate PKCE challenge and state
val pkce = generatePkce()
val state = generateState()
// Store pkce.verifier and state in session

// 3. Build authorization URL (authorizationEndpoint is nullable; assert presence)
val authorizationEndpoint = requireNotNull(config.authorizationEndpoint) {
    "Authorization server does not support the authorization-code flow"
}
val authUrl = buildString {
    append(authorizationEndpoint)
    append("?type=web_server")
    append("&client_id=$CLIENT_ID")
    append("&redirect_uri=$REDIRECT_URI")
    append("&state=$state")
    append("&code_challenge=${pkce.challenge}")
    append("&code_challenge_method=S256")
}
// Redirect user to authUrl

// 4. Exchange code for tokens (in callback handler)
val token = exchangeCode(
    tokenEndpoint = config.tokenEndpoint,
    code = callbackCode,
    redirectUri = REDIRECT_URI,
    clientId = CLIENT_ID,
    clientSecret = CLIENT_SECRET,
    codeVerifier = pkce.verifier,
    useLegacyFormat = true,  // required for Launchpad
)

// 5. Create client with the token
val client = BasecampClient {
    accessToken(token.accessToken)
    userAgent = "MyApp/1.0"
}

// 6. Refresh when expired
if (isTokenExpired(token)) {
    val newToken = refreshToken(
        tokenEndpoint = config.tokenEndpoint,
        refreshToken = token.refreshToken!!,
        clientId = CLIENT_ID,
        clientSecret = CLIENT_SECRET,
        useLegacyFormat = true,
    )
}
```

### Device Authorization Flow (RFC 8628)

For input-constrained clients (CLIs, TVs) the SDK implements the OAuth 2.0 device
authorization grant. The public `basecamp-cli` client is pre-registered with
`token_endpoint_auth_method: none` — it sends no client secret, and an omitted
scope defaults to `read` (prefer pinning it explicitly with `scope = "read"`).
Pass bare origins everywhere (no trailing slash): binding is code-point exact
— a trailing-slash `expectedIssuer` fails the advertised-member lookup as a
**hard** `expected_issuer_unavailable`, while a trailing-slash resource origin
breaks the hop-1 binding and silently soft-falls back to Launchpad.

```kotlin
import com.basecamp.sdk.BasecampClient
import com.basecamp.sdk.oauth.*

// 1. Resource-first discovery selects the authorization server. Device flow needs
//    an AS that advertises the device_code grant AND a
//    device_authorization_endpoint — Launchpad advertises neither, so obtain the
//    config from discoverFromResource rather than discoverLaunchpad().
val config = when (val result = discoverFromResource("https://3.basecampapi.com")) {
    is DiscoveryResult.Selected -> result.config
    is DiscoveryResult.FallBack ->
        error("This authorization server does not offer device flow (${result.reason.code})")
}

// 2. Run the full flow: request a code, show it to the user, then poll for the
//    token. performDeviceLogin guards capability, so it throws
//    BasecampException.DeviceFlow(reason = "unavailable") when the server can't
//    do device flow.
val token = performDeviceLogin(
    config = config,
    clientId = "basecamp-cli",
    display = { auth ->
        println("Visit ${auth.verificationUri} and enter code ${auth.userCode}")
        // Or open auth.verificationUriComplete directly when present.
    },
)

// Use the token to build a client — never print or log its value.
val client = BasecampClient {
    accessToken(token.accessToken)
}

// BC5 device logins as basecamp-cli mint MULTI-ACCOUNT refresh tokens: the
// token carries an RFC 8707 resource indicator (token.resource,
// "urn:bc:account:<id>"), and refreshing without echoing it is rejected
// (400 invalid_request). Persist token.resource alongside the tokens and
// echo it on refresh:
// A device-token response MAY omit refresh_token — GUARD it rather than
// force-unwrapping: without one, refreshing is impossible and the user must
// re-run the device login when the access token expires.
val storedRefresh = token.refreshToken
if (storedRefresh != null) {
    val fresh = refreshToken(
        tokenEndpoint = config.tokenEndpoint,
        refreshToken = storedRefresh,
        clientId = "basecamp-cli",  // public client — no secret
        resource = token.resource,
    )
    // A refresh response MAY omit refresh_token and resource — persist
    // `fresh.refreshToken ?: storedRefresh` and `fresh.resource ?: token.resource`
    // so the next refresh still works and still echoes the binding.
}
```

The two building blocks are also public if you need finer control:

```kotlin
import kotlin.time.Duration.Companion.seconds
import kotlin.time.TimeSource

// deviceAuthorizationEndpoint is optional (device-only servers advertise it,
// others omit it), so assert its presence rather than dereferencing with `!!`.
val deviceEndpoint = config.deviceAuthorizationEndpoint
    ?: error("Selected authorization server does not offer device flow")

val auth = requestDeviceAuthorization(deviceEndpoint, "basecamp-cli")

// Anchor the expiry deadline at code issuance, BEFORE showing the code, so time
// the user spends reading it counts against the code's lifetime rather than
// resetting the clock. (performDeviceLogin does this for you.)
val issuedAt = TimeSource.Monotonic.markNow()
println("Enter ${auth.userCode} at ${auth.verificationUri}")

// Polls until approval, denial, or expiry. The wait honours the server interval,
// a sustained slow_down (+5s), and the monotonic expiry deadline.
val token = pollDeviceToken(
    tokenEndpoint = config.tokenEndpoint,
    clientId = "basecamp-cli",
    deviceCode = auth.deviceCode,
    interval = auth.interval,
    expiresIn = auth.expiresIn,
    deadline = issuedAt + auth.expiresIn.seconds,
)
```

Polling is cancellation-aware: cancel the enclosing coroutine (job/scope) to stop
it — the `CancellationException` propagates untouched. Terminal *flow* outcomes
(the user denied, the code expired, a transport failure, or the server can't do
device flow) surface as `BasecampException.DeviceFlow`, whose `reason`
(`access_denied`, `expired`, `transport`, `unavailable`) derives the parent error
`code` (`auth_required`, `network`, `validation`). Protocol faults are *not*
`DeviceFlow`: a malformed 2xx token response (unparseable body or an empty
`access_token`) and an unrecognized RFC 8628 error code both surface as
`BasecampException.Api`. `refreshToken`'s `clientSecret` is optional so public
clients like `basecamp-cli` can refresh without a secret.

## Webhook Verification

Verify incoming webhook signatures using HMAC-SHA256:

```kotlin
import com.basecamp.sdk.webhooks.verifyWebhookSignature

// In your webhook handler
val isValid = verifyWebhookSignature(
    payload = requestBody,
    signature = request.headers["X-Basecamp-Signature"]!!,
    secret = webhookSecret,
)

if (!isValid) {
    return respond(HttpStatusCode.Unauthorized)
}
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
| `pings` | Pings (private conversations) |
| `embeds` | Embeds for rich text |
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

## Pagination

List methods automatically follow Link headers and return all pages:

```kotlin
// Fetches all pages automatically
val allProjects = account.projects.list()
println("Got ${allProjects.size} projects")

// Access pagination metadata
println("Total: ${allProjects.meta.totalCount}")
println("Truncated: ${allProjects.meta.truncated}")

// ListResult implements List<T>, so all collection operations work
allProjects.forEach { println(it.name) }
```

`meta.truncated` is `true` only when items beyond those returned were available — items were dropped by `maxItems`, or the last-fetched page still advertised a next page when collection stopped; when it is `false`, the result is definitely complete.

### The `page` option

A positive `page` selects exactly that page: one request, that page's items,
no link-following.

```kotlin
val pageThree = account.projects.list(ListProjectsOptions(page = 3))
println(pageThree.meta.truncated) // true when a further page existed
```

Omit `page` (or pass `0`) to auto-paginate the whole collection. `maxItems`
still trims a pinned page.

All the SDKs share these semantics — one request, that page only, no
link-following. See SPEC section 8.

### Reading one page at a time

Every walking list method has a page sibling named with `Page` appended
(`listPage`, `listForProjectPage`, `personProgressPage`, ...). It sends exactly
one request and returns a `Page<T>`: that page's `items`, `totalCount`
(`X-Total-Count`, or `null` when absent), and `next`, a continuation for the
following page (`null` on the last one). The continuation is a plain string:
persist it and pass it back later.

```kotlin
val first = account.projects.listPage()
first.forEach { println(it.name) }       // a Page iterates its items
store.save("projects-next", first.next)  // String?, persisted as is

// Later, perhaps in another process:
val saved = store.load("projects-next")
if (saved != null) {
    val second = account.projects.listPage(continuation = saved)
    println("${second.items.size} more; another page: ${second.hasNext}")
}
```

A non-empty continuation wins: the call's filters and `page` are ignored, and
the request is the continuation as given, carrying its own query. An empty
continuation is the same as none and reads the first page. A positive `page`
in the options starts the page reads at that page; zero or negative pins none.

A page sibling takes no `maxItems`. A continuation that is not an absolute URL
on the configured base URL's origin is refused with `BasecampException.Usage`
before any request is sent. A wrapped operation's sibling returns its wrapper
with the paginated member as a `Page` (`personProgressPage` returns
`PersonProgressPageResult(events: Page<TimelineEvent>, person: Person)`).

## Downloading Files

`account.downloadURL(url)` fetches a file (an upload's `downloadUrl`, or the address in a rich text
attachment) and returns it whole, in memory. For a file that may be large, ask for its temporary
storage address instead and stream it to disk with your own HTTP client, here OkHttp:

```kotlin
val storage = OkHttpClient.Builder()
    .followRedirects(false)     // the storage address is final
    .followSslRedirects(false)
    .build()

val location = account.resolveDownloadURL(url)
storage.newCall(Request.Builder().url(location.url).build()).execute().use { response ->
    if (response.code != 200) throw IOException("Storage answered ${response.code}")
    file.outputStream().use { response.body.byteStream().copyTo(it) }
}
```

The address needs no Basecamp credential, so use a client that adds none, and never log or save it:
anyone who has it can fetch the file until it expires. Fetch it promptly; when it has expired, resolve
again. A local Basecamp that stores files on disk has no such address, and `resolveDownloadURL` throws
`BasecampException.Usage` there: use `downloadURL`. With your own
[executor](#bring-your-own-executor), return the redirect of the operation `ResolveDownloadURL`
rather than following it.

## Server-provided links

Basecamp hands out URLs for acting on a resource: a recording's `bookmark_url`,
a notification's `unread_url`, a to-do's `completion_url`. Each model keeps the
`String` and adds a typed link beside it (`bookmarkLink`, `unreadLink`,
`todoCompletionLink`, …), and each operation that acts on a link has a
`…ByLink` sibling taking that type:

```kotlin
val notification = account.myNotifications.bubbleUps().first()

// Mark it read through its unread_url, and bookmark it through its bookmark_url.
account.myNotifications.markReadableReadByLink(notification.unreadLink)
account.bookmarks.bookmarkReadableByLink(notification.bookmarkLink)

// A link you stored as a string works the same way.
account.todos.completeByLink(TodoCompletionLink(savedCompletionUrl))
```

A link of one kind does not compile where another is expected. Before sending,
the SDK refuses a link that is not absolute, is not on the client's Basecamp,
belongs to another account, or does not have its kind's path, with a
`BasecampException.Usage`; a link on `app.basecamp.com` is sent to
`3.basecampapi.com`. The request otherwise goes exactly
like the id-addressed method's: same auth, hooks, retry, error mapping and
per-call `requestOptions`, through the same request executor when one is
configured. See SPEC section 24.

Production needs no setup. A staging, beta or local Basecamp writes some links on
a web host of its own, so list that web origin in `webOrigins`:

```kotlin
val client = BasecampClient {
    accessToken(token)
    baseUrl = "https://staging-api.example.com"
    webOrigins = setOf("https://staging.example.com")
}
```

An entry is a scheme and a host, with its port if it has one and no path, matched
exactly; plain http needs localhost or a development host. A malformed one throws
`IllegalArgumentException` when the client is built.
Nothing is ever sent to a listed origin: a link's request goes to the base URL's
origin. URL resolving accepts the same list.

## Resolving Basecamp URLs

A deep link, a push notification's target or an `app_url` names a resource by
URL. `resolveUrl` says which read it addresses, offline, from a route table
generated from the spec, and never guesses. The result is a sealed interface, so
`when` is exhaustive over the outcomes, and `ResourceKind` is an enum, one entry
per read:

```kotlin
when (val r = account.resolveUrl("https://app.basecamp.com/5951425/buckets/41/todos/1069#__recording_1071")) {
    is ResolvedUrl.Resource -> when (r.resource.kind) {
        ResourceKind.Todo -> {
            val todo = account.todos.get(r.resource.id("todoId")!!)
            // r.resource.anchor, when set, is the recording the page was scrolled to
            // (a comment, say): read it with account.recordings.get(it).
        }
        // r.resource.hasUnappliedQuery is true when a report or listing link carried a
        // query (a timesheet's dates) the ref doesn't: apply it, or open the URL.
        ResourceKind.ScheduleEntryOccurrence ->
            account.schedules.getEntryOccurrence(r.resource.id("entryId")!!, r.resource.date("date")!!)
        else -> openInWebView(url)
    }
    // Hand it to the client for r.accountId.
    is ResolvedUrl.OtherAccount -> clientFor(r.accountId)
    // This client's Basecamp, but no modeled read: open it in a web view.
    is ResolvedUrl.Unrecognized -> openInWebView(url)
    // Not on one of this client's origins: the app's policy for external links.
    ResolvedUrl.Foreign -> openExternally(url)
    // Not a URL to open.
    ResolvedUrl.Invalid -> Unit
}
```

`Resource` carries the account as bc3 writes it (seven digits, zero-padded;
every outcome that names one has `accountId`) and a `ResourceRef`: the kind
(whose `operation` names the generated read, `GetTodo`), the project it is
scoped by, and the read's ids by the generated method's parameter
names, in order (`params`; `id(name)` and `date(name)` look one up). URLs on any
production Basecamp host (`3.basecampapi.com`, `api.basecamp.com`,
`3.basecamp.com`, `app.basecamp.com`) resolve for a client on any of them (https, default port); list
a staging or local bc3's app origin in `webOrigins`, or pass it to one call in `origins` (plain http only for localhost
and `developmentHttpHosts`). A malformed origin throws
`BasecampException.Usage`; every outcome for the URL itself is a value. A URL for
another account is `OtherAccount`, never resolved against this client. Paths the
table does not know (collection pages, `edit` pages, a reply whose read needs its
parent) are `Unrecognized`. Build an account's client with the id as
`resolveUrl` returns it, padded to seven digits (`forAccount("0001234")`): bc3
routes no shorter spelling, so a client built from `"1234"` resolves that
account's URLs but its reads miss. See SPEC.md §25.

## Retry Behavior

The SDK automatically retries requests on transient failures:

- **Retryable errors**: 429 (rate limit) and 503 (service unavailable)
- **Network errors**: transport-level failures (connection refused/reset, DNS, connect/socket timeouts) retry for retry-eligible operations — GET/PUT/DELETE/HEAD, plus POSTs marked idempotent; non-idempotent POSTs are attempted exactly once, unless the server has said it honours idempotency keys (see below). The request timeout is not retried: an attempt that consumed its whole time budget is slowness a retry tends to repeat, and each retry would burn another full budget.
- **Backoff**: Exponential with jitter, from the operation's own base delay (1 s for most)
- **Rate limits**: Respects `Retry-After` header
- **Attempts**: 3 in all by default, the first included. `maxRetries` in the builder lowers that; it can't raise an operation above its own limit

Disable retry:

```kotlin
val client = BasecampClient {
    accessToken("your-token")
    enableRetry = false
}
```

## Read-your-writes and idempotency keys

Against today's Basecamp servers two things change on the wire: an `Idempotency-Key` header, which the
server ignores, on each non-idempotent POST; and one `GetMyProfile` after a create's lost response
on a client that has had no 2xx yet. Everything else here waits for a server that sends the headers it
reads.

### Read-your-writes tokens

A server that answers a write with `Fresh-After: <token>` is saying "a read that carries this token
sees the write". The client keeps those tokens in one jar, shared by all its account clients, for
15 seconds each (at most four), and sends the live ones on its next GETs and HEADs as `Fresh-After`,
oldest first, with `Cache-Control: no-cache`. Writes, cache-only reads and requests to another origin
never carry them. You don't have to do anything: a read right after a write sees it, even when a
replica behind the API has not caught up. Another `BasecampClient` has its own jar
([one client per user](#one-client-per-signed-in-user)).

To insist on it, read with `FreshnessMode.Require`. The read then fails with
`NotConfirmedException` (`code` `not_confirmed`, its `freshness` `stale` or `unknown`,
the `httpStatus`, `exitCode` 7 and `retryable` false) unless the server answered `Freshness: fresh`. It is never resent, and on a walk
every page must be fresh. A server that sends no tokens fails every such read, so use it only where a
write must be confirmed, and keep the write's pending state when it fails. `FreshnessMode.Omit` sends
no tokens, for a background poller that must not bypass caches.

```kotlin
val project = account.projects.get(projectId,
    requestOptions = RequestOptions.with(FreshnessMode.Key, FreshnessMode.Require))
```

`client.freshAfter` is the jar, for traffic the SDK doesn't send (your own networking, a WebView, a
token carried across processes): `tokens()` gives the live ones, `absorb(token)` adds one (a token
outside `[A-Za-z0-9._-]{1,512}` fails with `BasecampException.Usage`), and `clear()` empties it.

### Idempotency keys

Each call of a non-idempotent POST (a create, say) sends `Idempotency-Key`: a fresh lowercase version 7
UUID between double quotes, minted at the call's first send and the same on every attempt of that
call. A UUIDv7 starts with the time it was minted, which is how a server that honours keys refuses one
older than its window instead of running it again. A server that honours keys runs a repeated key once
and answers with the original result.

Whether it does is a fact about the API origin, which the client (and every account client of it)
learns from responses: `Idempotency-Key-Honored: ?1` on any response from the API origin, whatever the
status, means it does; a 2xx without that header means it doesn't. Until a response has said, and
whenever the answer is no, a create is sent once. While the origin honours keys, a create retries like
any retry-eligible request: its operation's 429 and 503, and network errors, plus a `409` whose error
`code` is `idempotency_in_progress` (the first attempt still running, its `Retry-After` honoured),
always under the same key. Any other `409` is final. Under your own executor, a request built while the
origin honours keys comes with `idempotent` true and the operation's `retryPolicy`.

When a create's response is lost (a network error after the request may have gone out) before the
client knows, it sends one `GetMyProfile` on the same account, without `Fresh-After` and without the
create's options, and reads only whether it carries `Idempotency-Key-Honored`. If it does, the create is
sent again under its key; if not, the create's own error surfaces. A status is an answer, never a lost
response: a 500, 502 or 504 sends no probe, and a create on an honoured origin retries only its
operation's retry statuses. No probe is sent once support is known, under your own executor, or when
the create would not be sent again anyway: retries are off (`enableRetry = false`), the request ran out
of the client's `timeout` (which this client never resends), the call was cancelled or its whole-call
`withTimeout` ran out, or no connection was made.

A server that honours keys can refuse one without running the request:

- `409` `idempotency_outcome_unknown` or `idempotency_unreplayable`, or `410` `idempotency_key_expired`:
  the call fails with `OutcomeUnknownException` (`code` `outcome_unknown`, `exitCode` 7, never
  retryable), which carries the `idempotencyKey` the request sent and the `httpStatus`. The create may
  or may not have happened: check, or send it again under that key. It sits outside the sealed
  `BasecampException`, so an exhaustive `when` over that still compiles.
- `400` `idempotency_unsupported`: the operation takes no key. A key the SDK minted is dropped and the
  request is sent once more without it, never retried itself; your own key fails as any 400.

Every other error a create fails with keeps its type and code and carries the key it sent as
`BasecampException.idempotencyKey` (null on every other request). A create's network error is not
`retryable`: resent blind, it can create twice, so resend it only under that key.

The key is the SDK's: a `configure` hook that adds, removes or changes an `Idempotency-Key` fails the
call with `BasecampException.Usage` before that request is sent, on any attempt, and nothing more is
sent. To send your own key, pass it as a header (below). (An app executor refuses `configure` outright.)

To keep one key across processes, for a create you may send again after a crash, pass it yourself.
The SDK sends it exactly as given, neither quoting nor unquoting it, and the server compares it as
sent; a key that is empty, longer than 257 characters, or has a character outside printable ASCII
fails with `BasecampException.Usage` before anything is sent:

```kotlin
account.todos.create(todolistId, body,
    requestOptions = RequestOptions.Default.withHeader("Idempotency-Key", savedKey))
```

## Caching

The Kotlin SDK has no ETag store yet. `enableCache` is deprecated and has no effect until the SDK store
lands (#1142); setting it to true logs one warning per client. To cache today, do it in the
`HttpClient` you pass to the builder, or in a request executor.

## Endpoints without a method

When Basecamp has an endpoint this SDK doesn't have yet, write its service as the SDK writes its own:
extend `BaseService` and give each call a name. Your calls then get what every other call gets: sign-in,
retries, errors, hooks, request options and your executor. A POST carries an
[idempotency key](#idempotency-keys).

```kotlin
import com.basecamp.sdk.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

@Serializable
data class Widget(val id: Long, @SerialName("created_at") val createdAt: String)

class WidgetsService(account: AccountClient) : BaseService(account) {
    // Null when Basecamp answers 204, which has no body.
    suspend fun current(options: RequestOptions = RequestOptions.Default): Widget? =
        request(
            OperationInfo("Widgets", "GetCurrentWidget", "widget", isMutation = false), options,
            { httpGet("/my/widget.json") },
        ) { body -> if (body.isEmpty()) null else json.decodeFromString<Widget>(body) }

    suspend fun create(name: String, options: RequestOptions = RequestOptions.Default): Widget =
        request(
            OperationInfo("Widgets", "CreateWidget", "widget", isMutation = true), options,
            { httpPost("/widgets.json", buildJsonObject { put("name", name) }.toString()) },
        ) { body -> json.decodeFromString<Widget>(body) }
}

val widget = WidgetsService(account).create("Lamp")
```

Paths start after the account id. Use `buildQueryString` for a query and `pathSegment` for text in a path.

## Per-Call Request Options

Every generated operation takes a trailing `requestOptions: RequestOptions = RequestOptions.Default`.
The SDK carries the options to every request that call makes: each retry attempt and every page of a
walk. They reach the wire only through what you ask for: a header you add, a change your `configure`
makes, or whatever your own `HttpClient` plugins do with the values. The options never outlive the call.

- **Values** are opaque, keyed by Ktor `AttributeKey`s you define. On each request the SDK copies every
  value into `HttpRequestBuilder.attributes`, and the whole options object goes under
  `RequestOptions.Key`. A plugin on the `HttpClient` you passed to the builder reads them. The SDK
  never reads, logs or serializes a value.
- **Headers** are sent on every request the call makes. `Authorization`, `User-Agent`, `Accept` and
  `Content-Type` belong to the SDK, in any case. A call that names one, uses a name that is not an HTTP
  token, names two headers that differ only by case, or has a value containing a control character other than tab (CR, LF and NUL included) fails with `BasecampException.Usage` before anything is sent.
- **`configure`** runs on the Ktor `HttpRequestBuilder` of every attempt and page. It runs after the SDK
  has set authentication and its own headers, so it has the last word. It may change anything but the
  request's origin (scheme, host, port), its method and its `Idempotency-Key`: one that moves the request
  elsewhere, changes its method, or adds, removes or changes the key fails with
  `BasecampException.Usage` and that request is not sent. If it throws, the call fails with that exception and
  is not retried.

```kotlin
val AppCachePolicyKey = AttributeKey<AppCachePolicy>("AppCachePolicy") // an enum of your own

val http = HttpClient(OkHttp) {
    install(createClientPlugin("AppCachePolicy") {
        onRequest { request, _ ->
            when (request.attributes.getOrNull(AppCachePolicyKey)) {
                AppCachePolicy.CacheThenNetwork -> request.headers.remove("Cache-Control")
                AppCachePolicy.NetworkOnly -> request.headers["Cache-Control"] = "no-cache"
                null -> Unit
            }
        }
    })
}
val client = BasecampClient {
    accessToken("your-token")
    httpClient = http
}

val projects = client.forAccount("12345").projects.list(
    requestOptions = RequestOptions.Default
        .with(AppCachePolicyKey, AppCachePolicy.CacheThenNetwork)
        .withHeader("X-Request-Tag", "home-screen"),
)
```

Your headers go only to the API origin. On a redirect to another origin, the client the SDK builds drops
them along with `Authorization`, and with `configure` set it doesn't follow that redirect at all (an `Api` error
carrying the 3xx status and naming only the Location's origin), since it can't tell what your hook added; if you pass your own `HttpClient`, its redirect policy decides, and Ktor's
default `HttpRedirect` drops only `Authorization`.

The download helpers don't take request options yet. The hand-written composites (the
`update`/`edit` methods, `updateEntry`/`editEntry`, `summarize`, the mention helpers) take them and
pass them to every generated call they make; `edit` and `editEntry` take them before the block:
`account.todos.edit(todoId, options) { … }`.

## Bring your own executor

By default the SDK sends requests with its own Ktor stack: authentication, retry with backoff, and the
caller's `configure`. An app that already has an HTTP stack — its own auth and token refresh, an
HTTP cache, offline support, metrics — can hand the SDK an executor instead, and every API request
goes through it:

```kotlin
val client = BasecampClient {
    executor = RequestExecutor { request -> myStack.send(request) }
}
```

The executor receives an `ExecutorRequest`: the operation (`request.operation`), method, absolute URL,
headers (`User-Agent`, `Accept`, `Content-Type`, `Cache-Control` for a cache policy, and the caller's
own headers — never `Authorization`), the body as a `RequestBody`, whether the request is idempotent,
the operation's own retry policy (`request.retryPolicy`: `maxAttempts` — 1 when the request is not
retry-eligible — `retryOn`, `baseDelayMs`, `backoff`; what the default stack would do, for an executor that
wants to honour it; a download's first hop carries the download set, 429, 502, 503 and 504; a request you build by hand
without one carries `RetryPolicy.OPERATION_DEFAULT`, which `DefaultExecutor` resolves to the operation's
declared policy, never to none, so pass `maxAttempts` 1 to send once), and the call's `RequestOptions`.
`myExecutor.retrying()` honours that policy for you, and `myExecutor.retrying(maxDelay = 10.seconds)` returns
the answer at once when the next wait would be over 10 seconds. `request.headers` is the complete set: **set** each
one on the outgoing request, replacing what your stack would add under the same name — an interceptor
that appends its own `User-Agent` or `Accept` doubles the header — and add your own, such as
`Authorization`. `Accept` and `Content-Type` go out unchanged. `User-Agent` is the one you may replace
with your app's own; append the SDK's token from `request.headers` to it (`MyApp/5.1 basecamp-sdk-kotlin/x.y`)
so the API can still tell which SDK version sent the request.

A cache policy is a GET's: on any other method the request's options carry `CachePolicy.Default`, so a
write called with `CacheOnly` reaches your executor as a plain send, never a miss to refuse.

Upload progress is a declared capability. If your executor calls a stream body's `onProgress` as bytes
go out (both sketches below do), say so by overriding `supportsUploadProgress` (a `RequestExecutor`
object rather than a lambda); it is false otherwise. The SDK never assumes progress fires: read
`client.supportsUploadProgress` before showing a progress bar, and show an indeterminate state when it
is false. `DefaultExecutor` and a client with no executor report progress. It returns an `ExecutorResponse` (status, headers, body bytes, and the
final URL if it followed a redirect). Under an executor the SDK:

- adds no authentication — the executor authenticates, so no token is needed in the builder;
- never retries: each call (and each page of a walk) is exactly one `execute`, and `onRetry` never
  fires; `onRequestStart`/`onRequestEnd` fire once per `execute`, with attempt 1;
- maps the response as usual: a 401 is `BasecampException.Auth`, a 429 `RateLimit`, and so on;
- takes the final response's status, 200 to 599: a 1xx (an interim response the executor's stack
  should have consumed) or a number outside 100 to 599 is refused with `Usage`, naming the status;
- refuses `RequestOptions.withConfigure` with `Usage` (there is no Ktor request to configure), and
  refuses an executor combined with `httpClient`, `engine` or `enableCache` at construction.

What the executor throws decides the error:

| Executor outcome | SDK error |
|---|---|
| `throw ExecutorException.CacheMiss()`, or a 504 answering an `only-if-cached` request | `BasecampException.CacheMiss` (`cache_miss`, not retryable) |
| `throw ExecutorException.Timeout()` | `BasecampException.Network`, retryable |
| `CancellationException` | propagates unwrapped |
| a `TimeoutCancellationException` escaping `execute` while the caller's coroutine is still active | `BasecampException.Network`, retryable |
| a `BasecampException` (a wrapped `DefaultExecutor`'s verdict) | that exception, as it is |
| any other exception (an `IOException`, your own type) | that exception, unchanged: the same instance, not wrapped |

Your executor's own failures are your app's: the SDK did not produce them and passes them through, to
the caller and to `onRequestEnd`, as you threw them, so the error your screens already know how to
render arrives as itself. A caller that wants every failure catches `BasecampException` and your
executor's own types; the SDK's own failures (statuses, decoding, usage refusals) are still
`BasecampException`. Signal a forced-cache miss with `ExecutorException.CacheMiss`, not an
`IOException`, so the caller can catch `BasecampException.CacheMiss` as a type. The download helpers
are the exception: any failure on a download's first hop surfaces as a fixed `BasecampException.Network`
with no cause, since a download URL can carry a signed credential.

A client with an executor builds no network engine of its own: requests go through your executor, so
an app that brings one needs no Ktor engine on the classpath for API calls. The one exception is a
download's second hop (the signed file URL), which the SDK fetches itself, never through your executor,
on a client built on first use with the classpath's engine. With no engine there, a download whose first
hop your executor answers with the redirect fails with a `BasecampException.Usage` saying so; an executor
that follows the redirect itself returns the file, and needs none.

`DefaultExecutor { … }` is the SDK's own stack behind the same interface, configured with the same
builder. Wrap it to log, or to route some operations to your own stack and the rest to the SDK's.
It returns every response whole save a redirect its interceptor refuses (a write's, on any origin, or
a hop down to http, among others): that throws `BasecampException.Api` with the 3xx's status and
request id, so a wrapper that logs failures catches it there.

### Over OkHttp

```kotlin
class OkHttpExecutor(private val ok: OkHttpClient, private val tokens: TokenStore) : RequestExecutor {
    private val writes = ok.newBuilder().followRedirects(false).followSslRedirects(false).build()

    override suspend fun execute(request: ExecutorRequest): ExecutorResponse {
        val policy = request.requestOptions[CachePolicy.Key]
        val builder = Request.Builder()
            .url(request.url)
            .header("Authorization", "Bearer ${tokens.current()}")
        request.headers.forEach { name, values -> values.forEach { builder.addHeader(name, it) } }
        if (policy == CachePolicy.CacheOnly) builder.cacheControl(CacheControl.FORCE_CACHE)
        val body = request.body?.let { b ->
            object : okhttp3.RequestBody() {
                override fun contentType() = b.contentType.toMediaType()
                override fun contentLength() = b.length ?: -1
                // Called once per attempt: opens the stream afresh each time.
                override fun writeTo(sink: BufferedSink) = runBlocking {
                    val channel = b.open()
                    val buffer = ByteArray(64 * 1024)
                    var sent = 0L
                    while (true) {
                        val n = channel.readAvailable(buffer)
                        if (n < 0) break
                        sink.write(buffer, 0, n)
                        sent += n
                        b.onProgress?.invoke(sent, b.length)
                    }
                }
            }
        }
        builder.method(request.method.value, body)
        val isRead = request.method == HttpMethod.Get || request.method == HttpMethod.Head
        val call = (if (isRead) ok else writes).newCall(builder.build())
        val response = try {
            call.await() // a suspending adapter that cancels the call when the coroutine is cancelled
        } catch (e: SocketTimeoutException) {
            throw ExecutorException.Timeout(cause = e)
        }
        response.use {
            // OkHttp answers FORCE_CACHE with nothing stored as a synthetic 504.
            if (policy == CachePolicy.CacheOnly && it.code == 504) throw ExecutorException.CacheMiss()
            // These two hold for one answer only: take what the origin just sent, never the stored ones.
            val live = setOf("freshness", "fresh-after")
            return ExecutorResponse(
                status = it.code,
                headers = Headers.build {
                    it.headers.forEach { (n, v) -> if (n.lowercase() !in live) append(n, v) }
                    live.forEach { n -> it.networkResponse?.headers(n)?.forEach { v -> append(n, v) } }
                },
                body = it.body?.bytes() ?: ByteArray(0),
                url = it.request.url.toString(),
                // OkHttp's cache sent its validators and the origin answered 304.
                notModified = it.networkResponse?.code == 304 && it.cacheResponse != null,
            )
        }
    }
}
```

Retry, token refresh on a 401 and the HTTP cache are the OkHttp client's own interceptors and `Cache`.

Return a write's redirect as it came, never follow it: OkHttp would send the write again, or turn it
into a GET, wherever the redirect points. That is what `writes` is for.

### Over your own Ktor HttpClient

```kotlin
val http = HttpClient(OkHttp) {
    install(HttpRequestRetry) {
        // Never a POST: sent twice, it can create twice.
        retryIf(maxRetries = 3) { request, response -> request.method != HttpMethod.Post && response.status.value >= 500 }
        exponentialDelay()
    }
    install(HttpCache) { privateStorage(FileStorage(cacheDir)) }
    install(Auth) { bearer { loadTokens { tokens.load() }; refreshTokens { tokens.refresh() } } }
    expectSuccess = false
}

val executor = RequestExecutor { request ->
    val response = http.request(request.url) {
        method = request.method
        // Ktor sets Content-Type from the body below and refuses it as a header.
        request.headers.forEach { name, values ->
            if (!name.equals(HttpHeaders.ContentType, ignoreCase = true)) headers.appendAll(name, values)
        }
        request.body?.let { b ->
            setBody(object : OutgoingContent.WriteChannelContent() {
                override val contentType = ContentType.parse(b.contentType)
                override val contentLength = b.length
                override suspend fun writeTo(channel: ByteWriteChannel) { b.open().copyTo(channel) }
            })
            b.onProgress?.let { progress -> onUpload { sent, total -> progress(sent, total) } }
        }
    }
    // A cache-only read with nothing stored: Ktor's HttpCache answers only-if-cached
    // with a 504, which the SDK maps to CacheMiss; throwing makes the miss explicit.
    if (request.requestOptions[CachePolicy.Key] == CachePolicy.CacheOnly && response.status.value == 504) {
        throw ExecutorException.CacheMiss()
    }
    ExecutorResponse(response.status.value, response.headers, response.readRawBytes(), response.request.url.toString())
}
```

Ktor 3.6's own `HttpCache` fails three of [the suite's cases](#checking-an-executor): it throws
`InvalidCacheStateException` on a 304 for a copy it doesn't hold, and a 304 that arrives late drops the
newer copy. OkHttp's `Cache` passes them.

#### Revalidation through OkHttp's cache

With OkHttp's `Cache` under the Ktor engine (`HttpClient(OkHttp) { engine { preconfigured = … } }`)
rather than Ktor's `HttpCache`, the executor can't read `networkResponse`: the engine hands Ktor
only the status and headers. Mark a revalidated response in an OkHttp application interceptor, which
sees the response above the cache, and read the mark in the executor. The SDK asks for a
`NetworkOnly` read (`observe`'s network pass) with `Cache-Control: no-cache`, and OkHttp's cache
sends no validators for that, so the origin never answers 304: send `max-age=0` instead, which
revalidates with them and stores the answer. Translate only that `no-cache`; a
`Cache-Control` the caller set replaces the policy's and goes through unchanged.

```kotlin
object RevalidationMarker : Interceptor {
    const val HEADER = "X-MyApp-Revalidated" // a name of your own

    override fun intercept(chain: Interceptor.Chain): Response {
        val response = chain.proceed(chain.request())
        // OkHttp's cache sent its validators and the origin answered 304.
        val revalidated = response.networkResponse?.code == 304 && response.cacheResponse != null
        if (!revalidated && response.header(HEADER) == null) return response
        // Drop any copy the server sent: a wrong mark hides a change.
        return response.newBuilder().removeHeader(HEADER)
            .apply { if (revalidated) header(HEADER, "1") }.build()
    }
}

val ok = OkHttpClient.Builder()
    .cache(Cache(cacheDir, 50L * 1024 * 1024))
    .addInterceptor(RevalidationMarker) // addInterceptor, never addNetworkInterceptor
    .build()
val http = HttpClient(OkHttp) { engine { preconfigured = ok }; expectSuccess = false }
```

In the executor above, after copying the request's headers, translate only the SDK's own `no-cache`:
a `Cache-Control` the caller set replaces the policy's and goes as it is.

```kotlin
if (request.headers[HttpHeaders.CacheControl] == "no-cache") {
    headers[HttpHeaders.CacheControl] = "max-age=0"
}
```

And build the response from the mark, keeping the mark from the SDK:

```kotlin
ExecutorResponse(
    status = response.status.value,
    headers = Headers.build {
        response.headers.forEach { name, values ->
            if (!name.equals(RevalidationMarker.HEADER, ignoreCase = true)) appendAll(name, values)
        }
    },
    body = response.readRawBytes(),
    url = response.request.url.toString(),
    notModified = response.headers[RevalidationMarker.HEADER] != null,
)
```

An application interceptor runs above the cache, so the mark is never stored and never sent. A
network interceptor runs below it and never sees the cache's answer.

### An edit always revalidates its read

`update` and `updateEntry` (`todos`, `todolists`, `documents`, `schedules`) are one PUT of the fields
you set; Basecamp keeps every field a PUT leaves out. `updateEntry` reads the entry first, only to
refuse a recurring one, and that read revalidates like an edit's. `edit` and `editEntry` read the record, run your
block on it, and PUT only the fields the block assigned. That read carries your options but always goes
to the origin: its cache policy is `NetworkOnly` and it sends `Cache-Control: no-cache`, replacing any
`Cache-Control` you set, so an app cache can never hand your block a stale record to decide from. Honour
`no-cache` in your executor's cache (OkHttp's and Ktor's `HttpCache` do). The write itself carries your
options unchanged.

### Cache-then-network reads

`client.observe { options -> … }` reads twice under an executor: once with
`CachePolicy.CacheOnly` in the options (and `Cache-Control: only-if-cached`), emitting
`Observed(value, ObservedSource.Cache)` unless that read is a cache miss, then once with
`CachePolicy.NetworkOnly` (`Cache-Control: no-cache`: go to the origin, store the answer), emitting
`ObservedSource.Network`. Store what a `NetworkOnly` read brings back and the next observe of the same
URL emits the cached value first. A failure of the network read ends the flow with that error after any cached
emission. Without an executor it makes only the network read.

When your executor's cache revalidated a read (it sent the stored validators, the origin answered 304,
and it returns the stored 200), say so with `ExecutorResponse(status, headers, body, url, notModified = true)`.
The network emission is then `notModified` when every GET of its pass came back that way (`ObservedPages`
has the same field, over the whole walk), so you can skip the redraw, and `onRequestEnd` reports
`fromCache`. Set it only when the origin answered this request 304, never for a fresh hit served
without asking: a wrong `true` hides a change, while leaving it `false` costs only a redraw. The SDK
reads it on a GET answered 2xx and ignores it otherwise; `DefaultExecutor` has no cache and never sets it.

```kotlin
client.observe { options -> account.projects.list(requestOptions = options) }
    .collect { (projects, source) -> render(projects, stale = source == ObservedSource.Cache) }
```

#### Page walks

`client.observePages { continuation, options -> … }` emits cached pages only while they prove they
came from one read. Its network pass, and a `list()` that reads every page (no `page`, no `maxItems`,
not `CacheOnly`), is a page walk: each page's request carries a `PageWalk` (a fresh `id`, the `page`
number, and `tag`, `"id/page"`) under `PageWalk.Key` in `request.requestOptions`. The SDK sets it and
removes any a caller set elsewhere.

- **Tag.** Store `PageWalk.tag` with what that request stores or refreshes, a bare 304 included; a
  200 to a request with no walk clears it, and so does a 304 to one that changes the entry's `ETag`,
  `Link`, `X-Total-Count` or URL. Answer a `CacheOnly` read with the stored tag:
  `ExecutorResponse(status, headers, body, walkTag = tag)`. The cache pass then keeps page k only
  while its tag is the same walk's `"W/k"`, and a failed walk shows the newest read's pages up to the
  first one it didn't rewrite.
- **Stage (optional).** Implement `PageWalkStaging` beside `RequestExecutor`
  (`suspend fun beginWalk(id: String)`, `suspend fun finishWalk(id: String, commit: Boolean)`): hold a
  begun walk's writes unseen until `finishWalk`, write them on `commit = true` (unless a walk begun
  later already wrote the entry), drop them on `false`; apply a 401, 403, 404 or 410 removal at once,
  to the held writes too. The SDK calls `finishWalk` exactly once per `beginWalk`, cancellation
  included, and ignores anything either throws. A failed walk then leaves the last whole one cached.

Until your executor returns `walkTag`, a cache emission holds the first page alone: nothing proves a
second stored page came from the same read as the first. `DefaultExecutor` has no store and does
neither.

### Checking an executor

`com.basecamp.sdk.testing.ExecutorConformance` (JVM) runs a test-framework-free suite against your
executor over a loopback server: requests sent as given, statuses passed through, a non-idempotent
request sent once, a write's redirect returned rather than followed (a PUT's 302, a POST's 307, and a
client's update answered 302 must each reach the server once and come back as the 3xx, or as the SDK's
own `api_error` carrying it as a wrapped `DefaultExecutor` throws, with nothing
sent to the `Location`: an OkHttp client with `followRedirects` on fails, so turn it off for a method
other than GET or HEAD), a cache-only miss, revalidation (a resource answered 200 with an `ETag` and
304 to that validator must read twice with its body, so an executor that sends validators resolves the
304 from its own cache, since a raw 304 handed back is `api_error`, and a response it flags
`notModified` must be a 200 the origin confirmed with a 304 during that execute), a stored copy kept
through a 503 and a 500 (a cache-only read that hit before the error must hit after it with the same
body, byte for byte, and one that missed must miss), a download's hop 1 answered by a 302 coming back as the redirect
or the file on every read (never the 302's empty body stored as a 200), a streamed body, cancellation,
page walks (a `walkTag` returned is the last storing request's; a `PageWalkStaging` executor holds,
drops and commits walks by begin order, and keeps a 404's removal; one that does neither passes),
read-your-writes (an update's `Fresh-After` must come back to the SDK and its token reach the next
read's request once, and a read answered `Freshness: stale` must not be stored), reads that carry
`Fresh-After` (a GET carrying it must reach the server, revalidating a stored copy, and be stored;
neither a stored copy nor a 304 answered from one may carry `Freshness` or `Fresh-After`; one with no
store passes), a late 304 (a revalidation's 304 that arrives after a newer 200 was stored must not write the older
entry back, outside a walk and, for a `PageWalkStaging` executor, through a walk's commit; one that
stores nothing or sends no validator on a network-only read passes),
and errors passed through (a client on an executor the suite supplies, throwing a type of the suite's
own, surfaces that same instance: this checks the SDK you link, not your executor).

```kotlin
val report = ExecutorConformance.check { baseUrl -> OkHttpExecutor(ok, tokens) }
assertTrue(report.passed, report.toString())
```

Each case has 60 s (`ExecutorConformance.DEFAULT_CASE_TIMEOUT`). An executor that retries a read's
5xx spends its backoff inside that: Ktor's `HttpRequestRetry` defaults take about 10 s a failing read,
and `error-keeps-stored` reads two. Keep the retry rule and shorten the wait for the conformance run,
or pass a larger budget: `ExecutorConformance.check(2.minutes) { baseUrl -> … }`.

## Error Handling

Every failure the SDK produces is a `BasecampException`, save `NotConfirmedException` and
`OutcomeUnknownException` ([Read-your-writes and idempotency keys](#read-your-writes-and-idempotency-keys)). Cancelling a call
throws `CancellationException`, as in any coroutine. Match the ones your app does something about, and end the `when` with `else`: a later version can add a type.

```kotlin
import com.basecamp.sdk.BasecampException

try {
    val todo = account.todos.get(todoId = 456)
} catch (e: BasecampException) {
    when (e) {
        is BasecampException.Auth -> println("Sign in again: ${e.message}")
        is BasecampException.NotFound -> println("Gone, or not shared with you: ${e.message}")
        is BasecampException.RateLimit -> println("Try again in ${e.retryAfterSeconds}s")
        is BasecampException.Validation -> println("Not accepted: ${e.message}")
        is BasecampException.LimitExceeded -> println("Account limit reached: ${e.message}") // don't retry
        is BasecampException.Network -> println("Offline, or no answer in time: ${e.message}") // e.cause says which
        else -> println(e.message)
    }

    // On every type: hint, retryable, httpStatus, requestId, and exitCode for a command-line tool.
    if (e.retryable) println("Worth trying again")
}
```

### Error Types

| Type | HTTP Status | Exit Code | Description |
|------|-------------|-----------|-------------|
| `Auth` | 401 | 3 | Authentication required |
| `Forbidden` | 403 | 4 | Access denied |
| `NotFound` | 404 | 2 | Resource not found |
| `RateLimit` | 429 | 5 | Rate limit exceeded (retryable) |
| `Network` | - | 6 | Network error (retryable) |
| `Api` | 500, 502, 503, 504, other 5xx | 7 | Server error |
| `Ambiguous` | - | 8 | Multiple matches found |
| `Validation` | 400, 422 | 9 | Invalid request data |
| `PeopleConfirmationRequired` | 422 | 9 | A `Validation`: this template copy would let `people` into the project, so it needs confirming first |
| `ContentVersionConflict` | 409 | 7 | Someone changed the record since the `content_version` you sent |
| `LimitExceeded` | 507 | 10 | Account limit reached (file storage, projects, webhooks) — never retryable |
| `CacheMiss` | - (or 504) | 11 | A cache-only read found nothing cached (see Bring your own executor) — never retryable |
| `Usage` | - | 1 | Configuration or argument error |
| `RecordingSummaryFailure` | - | 1 or 2 | `recordings.summarize` can't summarize this recording (code derived from `reason`) |
| `FilingFailure` | - (or the refusal's) | 7, or the refusal's | `recordings.moveAndWait` or `copyAndWait` didn't finish. `reason` says how far it got: only `filing_refused` is safe to start again |
| `DiscoverySelection` | - | 7 or 9 | OAuth discovery selection failed (code derived from `reason`) |
| `DeviceFlow` | - | 1, 3, 6, or 9 | Device authorization grant failed (code derived from `reason`) |

### Validation Errors

Basecamp rejects invalid writes with a body keyed by field. The SDK folds those
messages into `message` and keeps the raw map in `fieldErrors`, so you can drive
a form without re-parsing the message:

```kotlin
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

try {
    account.calendars.updateCalendar(
        calendarId,
        UpdateCalendarBody(calendar = buildJsonObject { put("color", "chartreuse") }),
    )
} catch (e: BasecampException.Validation) {
    println(e.message) // "color: is not a valid color"

    e.fieldErrors?.forEach { (field, messages) ->
        messages.forEach { println("  $field $it") }
    }
}
```

`fieldErrors` is `null` for every other error shape, and its messages are the
raw ones — `message` is capped at 500 characters, the map is not.

## Observability

### Console Logging

For debugging or development:

```kotlin
val client = BasecampClient {
    accessToken("your-token")
    hooks = consoleHooks(
        logOperations = true,   // default
        logRequests = false,    // more verbose
        logRetries = true,      // default
    )
}
```

Output:
```
[Basecamp] Projects.ListProjects
[Basecamp] Projects.ListProjects completed (147ms)
```

### Custom Hooks

Implement the `BasecampHooks` interface. All methods have default no-op implementations:

```kotlin
val metricsHooks = object : BasecampHooks {
    override fun onOperationEnd(info: OperationInfo, result: OperationResult) {
        metrics.record("${info.service}.${info.operation}", result.duration)
        if (result.error != null) {
            metrics.incrementError("${info.service}.${info.operation}")
        }
    }

    override fun onRetry(info: RequestInfo, attempt: Int, error: Throwable, delayMs: Long) {
        logger.warn("Retrying ${info.method} ${info.url} (attempt $attempt)")
    }
}

val client = BasecampClient {
    accessToken("your-token")
    hooks = metricsHooks
}
```

### Combining Multiple Hooks

Use `chainHooks` to compose multiple hooks. Start events fire in order; end events fire in reverse order:

```kotlin
val client = BasecampClient {
    accessToken("your-token")
    hooks = chainHooks(
        consoleHooks(),
        metricsHooks,
        tracingHooks,
    )
}
```

### Zero Overhead When Disabled

By default, the SDK uses `NoopHooks` (a singleton object) — no overhead when observability isn't needed.

## Testing With Fakes

Every service implements an interface, `<Name>Api` (`TodosApi`,
`ProjectsApi`, ...). Code that should be testable without HTTP depends on the
interface and is handed the real service in production:

```kotlin
class ProjectHeader(private val projects: ProjectsApi) {   // account.projects in the app
    suspend fun title(id: Long): String = projects.get(id).name
}
```

Every interface member has a body that throws `NotImplementedError`, so a fake
overrides only what its test calls, and needs nothing new for a method the
SDK adds in a later release (unless that method collides with one the fake
declares itself):

```kotlin
val fake = object : ProjectsApi {
    override suspend fun get(projectId: Long, requestOptions: RequestOptions) = project
}
```

Every member ends in `requestOptions: RequestOptions` (the per-call options,
SPEC §13). The interface declares its default and an override inherits it, so
callers still write `projects.get(id)`, while a fake overrides the full
signature: an `override` without `requestOptions` matches no member and does
not compile. Page siblings (`projects.listPage(...)`), a raw upload's
`RequestBody` overload and link siblings (`projects.starBucketByLink(link)`)
are interface members too, so a fake overrides `listPage` to answer a page
read and `starBucketByLink` to answer a call by link.

A few list methods also keep an older overload taking `PaginationOptions`
(`campfires.list(PaginationOptions(...))`). On the interface it forwards to the
primary overload, the one taking the method's own options type
(`ListCampfiresOptions`), so a fake overrides that one and answers every
form of the call.

The hand-written composites (`todos.update`, `todos.edit`,
`recordings.summarize`, ...) live on the service classes only and are not
interface members.

## License

MIT
