# Basecamp TypeScript SDK

[![npm version](https://img.shields.io/npm/v/@37signals/basecamp.svg)](https://www.npmjs.com/package/@37signals/basecamp)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.0+-blue.svg)](https://www.typescriptlang.org/)
[![Test](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml/badge.svg)](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml)

Official TypeScript SDK for the [Basecamp API](https://github.com/basecamp/bc3-api).

**Upgrading to v0.14.0?** Read [MIGRATING.md](../MIGRATING.md) before you bump the version. The compiler catches the `uploads.listVersions` retype and any exhaustive handling of the widened `ErrorCode` union; what it will not catch is a non-exhaustive branch on `"api_error"`, which storage, project and webhook limit failures no longer reach — they now report `"limit_exceeded"`. Coming from v0.12.0 or earlier, read v0.13.0's section too.

## Features

- Full type safety with TypeScript generics
- 30+ services covering the complete Basecamp API
- OAuth 2.0 with PKCE support
- ETag-based HTTP caching (opt-in)
- Automatic retry with exponential backoff
- Pagination helpers for large result sets
- Observability hooks for logging, metrics, and tracing
- OpenTelemetry integration

## Installation

```bash
npm install @37signals/basecamp
```

Requires Node.js 22.12+ and TypeScript 5.0+. `performInteractiveLogin`, `startCallbackServer` and `FileTokenStore` use Node built-ins and do not run in React Native or browsers; see [React Native and browsers](#react-native-and-browsers).

## Getting a token

Every Basecamp API request carries an OAuth 2.0 access token. There is no API key and no personal access token, so even a throwaway script starts here:

1. Choose the grant that matches how your code runs:

| Your integration | Grant | Who refreshes the token |
|---|---|---|
| already holds a token you obtained elsewhere | **static token** — [`Token Providers`](#token-providers) | you do |
| can receive a browser redirect (web app, or a local callback server) | **authorization code + PKCE** — [`Manual Authorization Flow`](#manual-authorization-flow), or [`Interactive Login`](#interactive-login-cli--desktop) for a Node.js CLI, or [`React Native and browsers`](#react-native-and-browsers) for a mobile or browser app (Launchpad has no PKCE, so a server holds the client secret) | your `accessToken` function, which the SDK re-invokes per request |
| has no browser, but a person can approve on another device (CLI, headless server, TV) | **device flow** — [`Device flow`](#device-flow-rfc-8628) | your `accessToken` function, which the SDK re-invokes per request |

The one-line rule: **a redirect URI you control → authorization code; no browser but someone to approve → device flow; a token already in hand → static token.** An unattended daemon or CI job fits none of the three on its own — the device flow needs a person to enter the user code at the verification URI — so provision a token out of band and hand it to the process as a static or refresh token.

2. Get the client credentials that grant needs:

- **Authorization code + PKCE** — register your own integration at **<https://launchpad.37signals.com/integrations>**. You get a client ID, a client secret, and whatever redirect URI you nominated.
- **Device flow** — nothing to register. It runs as the pre-registered public `basecamp-cli` client, which sends no secret, against the device endpoint that discovery returns. Launchpad advertises no device endpoint, so a client you register there is not the one this flow uses.
- **Static token** — nothing to register; you already hold the token.

A bare `accessToken` string is never refreshed — once it expires every call fails with `401` until you supply a new one. Use it to get a first successful call, then pass an async token provider or an `AuthStrategy` before you ship.

## Finding your account ID

Every API path is scoped to an account — `https://3.basecampapi.com/{accountId}/…` — so `createBasecampClient` needs that number before your first call. One token can reach several accounts, so ask the token which. `getInfo()` addresses Launchpad by default, which is right for a Launchpad-issued token; a **device-flow** token is issued by the discovered BC5 server, so pass that issuer as the `endpoint` option:

```ts
import { createBasecampClient } from "@37signals/basecamp";

const token = process.env.BASECAMP_TOKEN!;

// createBasecampClient always requires an accountId, but authorization.getInfo()
// talks to Launchpad rather than the account-scoped API, so a placeholder is fine
// for the bootstrap call.
const bootstrap = createBasecampClient({ accountId: "0", accessToken: token });

// "bc3" is Basecamp; the unfiltered response also carries "hey" and other products.
// endpoint defaults to Launchpad, which is right for a Launchpad-issued token.
// For a device-flow token, pass the discovered issuer:
//   { filterProduct: "bc3", endpoint: `${issuer}/authorization.json` }
const info = await bootstrap.authorization.getInfo({ filterProduct: "bc3" });
for (const account of info.accounts) {
  console.log(`${account.id}: ${account.name}`);
}

// Rebuild with the real account ID — that is the client you keep.
const client = createBasecampClient({
  accountId: String(info.accounts[0].id),
  accessToken: token,
});
```

`info.expiresAt` is a `Date` telling you how long the token has left, which is the quickest way to confirm a static token has not lapsed.

## Quick Start

```ts
import { createBasecampClient } from "@37signals/basecamp";

const client = createBasecampClient({
  accountId: process.env.BASECAMP_ACCOUNT_ID!,
  accessToken: process.env.BASECAMP_TOKEN!,
});

// List all projects
const projects = await client.projects.list();
for (const project of projects) {
  console.log(`${project.id}: ${project.name}`);
}
```

## Configuration

### Client Options

```ts
import { createBasecampClient } from "@37signals/basecamp";

const client = createBasecampClient({
  // Required
  accountId: "12345",
  accessToken: "your-token", // or async token provider

  // Optional
  baseUrl: "https://3.basecampapi.com/12345", // default
  userAgent: "my-app/1.0",
  enableCache: true, // ETag caching (default: false)
  enableRetry: true, // Auto retry 429 and 503 (default: true)
  hooks: myHooks, // Observability hooks
  fetch: myFetch, // Transport for service-method API requests (default: globalThis.fetch)
  signedDownloadFetch: myStorageFetch, // Transport for a download's signed second hop (default: globalThis.fetch)
  developmentHttpHosts: [], // Hosts allowed plain http in debug builds (default: none; see below)
  webOrigins: [], // More web origins to take Basecamp links on (default: none; see Server-provided links)
});
```

### Local development on a device

An app running on a phone or tablet can't reach `localhost` on your machine,
so it talks to a local Basecamp over a LAN name instead, and that server
speaks plain http. Name those hosts in `developmentHttpHosts`, in debug builds
only:

```ts
const client = createBasecampClient({
  accountId: "12345",
  accessToken: token,
  baseUrl: "http://3.basecamp.10.0.1.1.nip.io:3001/12345",
  developmentHttpHosts: __DEV__
    ? ["3.basecamp.10.0.1.1.nip.io", "storage.3.basecamp.10.0.1.1.nip.io"]
    : [],
});
```

Each entry is a bare host (no scheme, port, path or wildcard), matched exactly
and case-insensitively on any port; listing a host does not admit its
subdomains. A malformed entry is refused with `usage` when the client is built.
The option exempts those exact hosts from HTTPS only, not from the SDK's
same-origin checks: a pagination link, request or redirect to a different host
is refused as before, listed or not, and an https base never follows a
redirect down to http. It is the SDK's counterpart of Apple's ATS
`NSExceptionDomains` and Android's `network_security_config`
`cleartextTrafficPermitted`, which the app needs as well. `defaultExecutor`
takes the same option for its own `baseUrl` check.

### Custom Transport and Per-Call Request Options

`fetch` is the transport every service-method request to the API is handed to — each retry attempt, each page a list walks, and multipart uploads — as a fully built `Request` (auth, `User-Agent` and any per-call headers already set). A download's first hop (the authenticated API request, sent with `redirect: "manual"`) goes through it too; a `fetch` that rebuilds the request must keep that redirect mode, or it follows the redirect to the storage host itself, carrying whatever it added. The standalone `fetchAllPages`/`paginateAll` helpers and the Launchpad/OAuth calls don't.

A download's second hop — the GET of the signed storage URL the API redirects to — never goes through `fetch` or an executor, since either may add a credential the storage host must not get. It goes on `signedDownloadFetch` (default `globalThis.fetch`), which receives only that bare request: no `Authorization`, none of the call's headers or `configure`, `redirect: "manual"`, and a signal that `requestTimeoutMs` bounds until the response headers arrive and the call's `signal` cancels throughout. Pass one to give that hop a proxy or an undici dispatcher.

Every service method takes a trailing, optional `requestOptions` argument for one call:

- `values` — anything your transport needs to know about this call (a cache policy, a tracing tag). The SDK never reads, logs or sends them; read them inside `fetch` with `requestOptionsFor(request)`.
- `headers` — extra headers sent on every request the call makes. `Authorization`, `User-Agent`, `Accept` and `Content-Type` belong to the SDK and are refused with a `usage` error before anything is sent, as are two names differing only by case and header values that are not strings or contain CR, LF or NUL. Sending any header of your own (your own `If-None-Match` or `If-Modified-Since` included), or setting `configure`, makes the ETag cache leave that call alone: it looks nothing up, adds no validator and stores nothing, and a cache-only read of it is `cache_miss` without a send. Outside a browser the default transport follows redirects itself, at most 10 hops: only a read is ever followed, and a hop that leaves the API origin carries only `User-Agent` and `Accept` (neither if your auth strategy set it), and is not followed at all when the call sets `configure`. A 3xx it does not follow (that one, a missing Location, a hop past the limit) is an `api_error` carrying the status, whose message names the Location's origin only. No redirect of a write (anything but GET or HEAD) is followed, on any origin: its 3xx is an `api_error`. In a browser a write is sent with `redirect: "manual"`, and its redirect is a non-retryable `api_error`: an opaque redirect carries no status or request id, which the browser hides, and a readable 3xx keeps its status and any request id the browser exposes; a read carrying your headers or `configure`, or any header the SDK does not set itself, is sent with `redirect: "error"`. A `fetch` option of your own sets its own policy.
- `configure(request)` — runs on every attempt and page, just before `fetch`; mutate the request or return a replacement to the same origin. A replacement to another origin, a changed method, an `Idempotency-Key` added, removed or changed, or a return that isn't a `Request`, is refused with a `usage` error and that request is not sent. An upload, like every write, is never redirected: its 3xx is an `api_error`, and in a browser it goes out with `redirect: "manual"`, as above.
- `signal` — an `AbortSignal` that cancels the call, including its retry backoff.

```ts
import { createBasecampClient, requestOptionsFor } from "@37signals/basecamp";

const CachePolicy = Symbol("cachePolicy");

const client = createBasecampClient({
  accountId: "12345",
  accessToken: "token",
  fetch: async (request) => {
    if (requestOptionsFor(request)?.values?.[CachePolicy] === "cache-first") {
      const hit = await myCache.match(request);
      if (hit) return hit;
    }
    return fetch(request);
  },
});

// The repository layer chooses the policy per call:
const projects = await client.projects.list(undefined, {
  values: { [CachePolicy]: "cache-first" },
  headers: { "X-Request-Tag": "dashboard" },
});
```

### Bring your own executor

An app that already has a network runtime of its own (a disk cache, an auth layer that refreshes and replays, a retry policy per method) can hand the SDK an **executor** instead of a `fetch`. The SDK builds each request, then calls the executor exactly once for it, and steps aside: it adds no `Authorization`, retries nothing, keeps no ETag cache and applies no redirect policy. Responses are still mapped, decoded and paginated by the SDK, and hooks fire once per request with attempt 1.

```ts
import {
  createBasecampClient,
  CacheMissError,
  type RequestExecutor,
} from "@37signals/basecamp";

const executor: RequestExecutor = async (request) => {
  // request.operation, method, url, headers (never Authorization), body,
  // idempotent, retryPolicy, requestOptions and signal describe the call.
  // request.headers is the complete set: set each one, never append, or an
  // interceptor that adds its own User-Agent or Accept doubles the header.
  const headers = new Headers(request.headers);
  // You may replace User-Agent with your app's own; keep the SDK's token after it.
  headers.set("User-Agent", `my-app/2.1 ${request.headers.get("User-Agent")}`);
  headers.set("Authorization", `Bearer ${await myTokens.current()}`);
  return myRuntime.send(request.url, {
    method: request.method,
    headers,
    body: request.body?.source,
    signal: request.signal,
    retry: request.retryPolicy, // the operation's own policy; maxAttempts is 1 when not idempotent
  });
};

const client = createBasecampClient({ accountId: "12345", executor });
```

- **Errors.** Throw `CacheMissError` for a cache-only read you cannot answer (or return a 504): it becomes `cache_miss`. Throw `TimeoutError` when you gave up waiting: it becomes a retryable `network` error. Let an abort of `request.signal` reject as the platform does; it reaches the caller unwrapped. Anything else you throw is your app's own error and reaches the caller as you threw it: the same instance, not wrapped as `network` (only a download's first hop surfaces it as the fixed `network` error, since a transport's error there can render the signed URL). A `BasecampError` you throw, such as a wrapped `defaultExecutor`'s verdict, passes as it is; `defaultExecutor` itself fails a send with `network`, its cause kept. Return every final status (an integer from 200 to 599) as a `Response`; the SDK maps it. A 1xx, or a number outside 100 to 599, is a defect in the executor and is refused with `usage`, naming the status.
- **Refused combinations.** `executor` together with `fetch` or `enableCache` is a `usage` error at construction, and a `configure` request option is a `usage` error before the executor runs; carry what your executor needs in `values` or headers. A token is optional with an executor.
- **Headers are the complete set.** `request.headers` carries `User-Agent`, `Accept`, `Content-Type` (with a body) and the caller's headers. Set them on your native request, replacing whatever your stack would add under the same name; add only what the request does not carry, such as `Authorization`. `Accept` and `Content-Type` must arrive unchanged; `User-Agent` you may replace with your app's own, ideally followed by the SDK's token so the API can still tell which SDK version sent the request. The conformance runner checks each of the three arrives exactly once.
- **Retry policy.** `request.retryPolicy` is the operation's own retry policy (`maxAttempts`, `retryOn`, `baseDelayMs`, `backoff`), read-only, so an executor that wants the SDK's retry behaviour can honour it exactly. The SDK itself never resends under an executor.
- **An edit's read revalidates.** The read an `edit`/`editEntry` makes before its write (to-dos, to-do lists, documents, schedule entries), and the one `updateEntry` makes only to refuse a recurring entry, always sends `Cache-Control: no-cache` with the policy set to network-only, replacing any caller `Cache-Control`, so the record is seen as the server holds it rather than as a stale cached body. `update` on to-dos, to-do lists and documents makes no read; every `update`/`updateEntry` PUT carries only the fields you set. Read-only composites keep the caller's policy.
- **Cache policy.** It applies to GETs only: on any other request your executor sees the policy as `"default"` and no `Cache-Control` directive is sent, so a mutation (or a composite's write) called with cache-only is sent rather than refused as a miss. `"network-only"` means RFC 9111 `no-cache`: go to the origin, validators allowed, a 304 confirms, store the answer. `{ values: { [CACHE_POLICY]: "cache-only" } }` sends `Cache-Control: only-if-cached` and reaches your executor in `request.requestOptions`. `client.observe(read)` runs a cache-only pass through your executor, then a network-only pass (`Cache-Control: no-cache`: revalidate with the origin and store the answer): cached-then-fresh.
- **Revalidated responses.** When your cache sent validators, the origin answered *this* request 304, and you return the stored 200, say so: `return markNotModified(response)` (`isNotModified(response)` reads it). It is the one thing the SDK cannot see for itself: `observe` and `observePages` count it as their store's 304, so a network emission whose every GET came back marked has `notModified` true and the app can skip a redraw, and the request hooks report it as `fromCache`. It is read on a GET answered 2xx only; a 304 you return is still `api_error`. Leaving it off costs only that redraw; set wrongly it hides a change, so never mark a response your cache served as fresh without asking the origin, nor a cache-only answer. The mark rides on that `Response` object alone: a wrapper that builds a new response decides for itself. `defaultExecutor` holds no cache, so it never marks one.
- **Page walks.** A store keeps one entry per URL, so pages stored by different reads (a new page 1 beside the page 2 an earlier, longer read left) must not be joined. `observePages`' network pass and every full `list()` (no `page`, no `maxItems`, not cache-only) are page walks: each page's request carries `request.requestOptions.values[PAGE_WALK]`, a `PageWalk` `{ id, page, tag }`. To opt in, keep that `tag` with the entry the request stores or refreshes (a bare 304 under a walk retags it; an entry stored by a request carrying no walk, or a 304 outside a walk that changes its `ETag`, `Link`, `X-Total-Count` or URL, has no tag), and give a cache-only answer its stored tag with `return markWalkTag(response, entry.walkTag)` (`walkTagOf(response)` reads it). The cache pass then joins page k to page 1 only while page k carries the same walk's `"<id>/<k>"`. Optionally stage walks too: set `beginWalk(id)` and `finishWalk(id, commit)` as properties on the executor function (`Object.assign(fn, { beginWalk, finishWalk })`, each returning `void` or a promise, never failing), hold a begun walk's stores unseen until `finishWalk`, then write them on commit, each unless the entry was written by a staged walk begun later, or drop them on abandon; a 401, 403, 404 or 410 removal applies at once and drops that URL from every held walk. Then a failed or cancelled walk leaves the last finished one whole. The SDK calls `finishWalk` exactly once for each `beginWalk`. **Until your executor returns walk tags, a cache emission of `observePages` holds the first page alone**, never a join of two reads called `complete`. The SDK's own store (`enableCache`) tags and stages. The conformance runner checks both (`page-walk-tag`, `page-walk-staging`); an executor that keeps no tags, or doesn't stage, passes them.
- **Redirects and what you store.** Follow a read's redirects as you like, but never a write's: a 3xx answering a POST, PUT, PATCH or DELETE comes back as that response (`redirect: "manual"`), or as the SDK's own `api_error` carrying it, and nothing is sent to its `Location`. If your executor stores responses, a 5xx leaves what you stored alone (the next cache-only read answers what it did before), and a stored answer is the one the origin sent for that URL: keep a redirect as the 3xx it was, or the response you followed to, never its empty body as a 200, which a download would hand the caller as the file. The conformance runner checks all three (`write-redirect-not-followed`, `error-keeps-stored`, `redirected-read-whole`).
- **Read-your-writes and idempotency keys.** A read's `Fresh-After` and a create's `Idempotency-Key` are already in `request.headers`; send them as given, once. Return response headers as the server sent them: the SDK reads `Fresh-After`, `Freshness`, `Idempotency-Key` and `Idempotency-Key-Honored` from what you return. If you store responses, never store one that says `Freshness: stale` (honouring its `Cache-Control: no-store` is enough). A GET carrying `Fresh-After` (every one for 15 s after a write, sent with `Cache-Control: no-cache` unless the call set its own) goes to the origin whatever the policy in its options says, but is still revalidated with your validators and its 2xx stored: a store that steps aside for it keeps the body from before the write. Never store `Fresh-After` or `Freshness`, and answer a 304 with its own (or none), never a stored response's. A create built while the API origin honours keys (`Idempotency-Key-Honored: ?1` on an earlier response) arrives with `idempotent: true` and the operation's retry policy; resend it only with the same key, and a 409 whose error body's `code` is `idempotency_in_progress` is worth a retry too. The conformance runner checks the read half (`read-your-writes`, `fresh-after-store`).
- **Uploads.** `attachments.create` and `campfires.createUpload` take a `RequestBody` (`{ source, length, onProgress }`, where `source` is bytes, a `Blob` or a function returning a fresh `ReadableStream`), so a large file is never held in memory. Your executor receives it as given; the SDK's own stack streams it and reports progress per chunk. Progress is a declared capability: if your executor calls `onProgress`, say so with `executor.supportsUploadProgress = true` (or `Object.assign(fn, { supportsUploadProgress: true })`). The SDK never depends on progress firing; read `client.supportsUploadProgress` and show an indeterminate state when it is false.
- **Downloads.** `downloadURL` sends its first hop through your executor, with `retryPolicy` carrying the download's own retry set (429, 502, 503, 504; never 500), which `defaultExecutor` obeys when you wrap it; a redirect you return is followed by a bare, unauthenticated request on `signedDownloadFetch` (default `globalThis.fetch`), never through your executor, bounded by `requestTimeoutMs`. With no `signedDownloadFetch` and no `globalThis.fetch`, that download fails with `usage` before the second hop. OAuth requests never go through the executor.
- **Wrap rather than replace.** `defaultExecutor({ accessToken })` is the SDK's own stack (auth, retry, redirects) as an executor, so you can route some operations to your runtime and the rest to it. It sends `request.headers` as given (the call's headers are already in them, and your change to them stands) and refuses, with `usage`, a request off its `baseUrl`'s origin (default `https://3.basecampapi.com`; localhost is allowed) before applying any credential. A write's redirect, refused on any origin, rejects with a non-retryable `api_error` carrying the 3xx's status and request id where the response is readable, so a wrapper that logs `response.status` logs it from the rejection; in a browser, a customized read's redirect rejects as `network`.

Check an executor against the contract with the conformance runner (Node only; it listens on a loopback port):

```ts
import { runExecutorConformance } from "@37signals/basecamp/executor-conformance";

const report = await runExecutorConformance(executor);
// report.cases: [{ name: "sends-as-given", passed: true }, ...]
if (report.failed.length > 0) throw new Error(`executor conformance: ${report.failed.join(", ")}`);
```

Each case gets `EXECUTOR_CONFORMANCE_CASE_TIMEOUT_MS` (60 s) by default, room for a read-retry policy like Ktor's default to spend its backoff on the two 5xx `error-keeps-stored` reads (and the one in each of `statuses-pass-through` and `non-idempotent-once`); if yours waits longer, shorten its backoff for the conformance run (keep the retry rule, shorten the wait) or pass `{ caseTimeoutMs }`.

### Token Providers

For simple use cases, pass a static token string:

```ts
const client = createBasecampClient({
  accountId: "12345",
  accessToken: "your-access-token",
});
```

For token refresh scenarios, pass an async function:

```ts
const client = createBasecampClient({
  accountId: "12345",
  accessToken: async () => {
    // Fetch or refresh your token
    const token = await myTokenStore.getValidToken();
    return token.accessToken;
  },
});
```

## OAuth 2.0

The SDK includes utilities for implementing OAuth 2.0 with automatic PKCE negotiation.
PKCE parameters are included only when the server's discovery metadata advertises
`code_challenge_methods_supported: ["S256"]` (per [RFC 8414](https://www.rfc-editor.org/rfc/rfc8414)
and [RFC 7636](https://www.rfc-editor.org/rfc/rfc7636)).

### Interactive Login (CLI / Desktop)

`performInteractiveLogin` handles the full flow — discovery, PKCE negotiation, local
callback server, browser launch, code exchange, and token storage.

**Node.js only.** It receives the redirect on a local HTTP server (`node:http`), and
`FileTokenStore` writes to disk (`node:fs`). Outside Node both throw a `usage` error
straight away, provided the bundle loads at all (see the bundler note under
[React Native and browsers](#react-native-and-browsers), which covers mobile and
browser apps).

```ts
import { performInteractiveLogin } from "@37signals/basecamp";
import open from "open"; // Node.js only

const token = await performInteractiveLogin({
  clientId: CLIENT_ID,
  clientSecret: CLIENT_SECRET,
  store: myTokenStore,
  openBrowser: (url) => open(url),
  onStatus: (msg) => console.log(msg),
});
```

### Manual Authorization Flow

For web apps or custom flows, use the lower-level helpers directly:

```ts
import {
  discoverLaunchpad,
  buildAuthorizationUrl,
  generatePKCE,
  generateState,
  exchangeCode,
  refreshToken,
  isTokenExpired,
} from "@37signals/basecamp";

// 1. Discover OAuth endpoints
const config = await discoverLaunchpad();

// 2. Generate PKCE (only if the server supports S256) and state
const supportsPKCE = config.codeChallengeMethodsSupported?.includes("S256") ?? false;
const pkce = supportsPKCE ? await generatePKCE() : undefined;
const state = generateState();

// Store pkce?.verifier and state in session for later

// 3. Build authorization URL
const authUrl = buildAuthorizationUrl({
  authorizationEndpoint: config.authorizationEndpoint,
  clientId: CLIENT_ID,
  redirectUri: REDIRECT_URI,
  state,
  pkce,
});
// Redirect user to authUrl.toString()

// 4. Exchange code for tokens (in callback handler)
const token = await exchangeCode({
  tokenEndpoint: config.tokenEndpoint,
  code: callbackParams.code,
  redirectUri: REDIRECT_URI,
  clientId: CLIENT_ID,
  clientSecret: CLIENT_SECRET,
  codeVerifier: pkce?.verifier,
  useLegacyFormat: true, // Launchpad's legacy params; it accepts the standard ones too
});

// 5. Refresh when expired (Launchpad requires the client ID and secret here too)
if (isTokenExpired(token)) {
  const newToken = await refreshToken({
    tokenEndpoint: config.tokenEndpoint,
    refreshToken: token.refreshToken!,
    clientId: CLIENT_ID,
    clientSecret: CLIENT_SECRET,
    useLegacyFormat: true,
  });
  // Launchpad returns no new refresh token on refresh; keep the original.
  const updated = { ...newToken, refreshToken: newToken.refreshToken ?? token.refreshToken };
}
```

### React Native and browsers

`performInteractiveLogin`, `startCallbackServer` and `FileTokenStore` need Node.js,
so a React Native or browser app splits the authorization-code flow between the app
and a server you control. Launchpad has no PKCE and requires the client secret for
both the code exchange and token refresh, so both run on that server.

**React Native (native iOS/Android):**

1. **Register a redirect URI the app owns** on your Launchpad integration: a custom
   scheme such as `myapp://oauth/callback`, or an https universal link / app link.
   Launchpad requires an exact match, so use the same URI in the integration, the
   authorization URL and the code exchange. An integration has one redirect URI.
   Prefer a universal link / app link: another app can claim the same custom scheme,
   and Launchpad has no PKCE to bind the code to your app. An intercepted code still
   can't be redeemed without the client secret your server holds.
2. **Sign in through the system auth session** (`ASWebAuthenticationSession` on iOS,
   Custom Tabs on Android), not an embedded web view. With Expo:

   ```ts
   import * as WebBrowser from "expo-web-browser";

   const redirectUri = "myapp://oauth/callback";
   const authUrl =
     "https://launchpad.37signals.com/authorization/new?response_type=code" +
     `&client_id=${encodeURIComponent(CLIENT_ID)}` +
     `&redirect_uri=${encodeURIComponent(redirectUri)}` +
     `&state=${encodeURIComponent(state)}`; // a random value you keep to check on return

   const result = await WebBrowser.openAuthSessionAsync(authUrl, redirectUri);
   // On result.type === "success", read code and state from result.url,
   // reject a state mismatch, and send the code to your server.
   ```

3. **Exchange and refresh on your server.** Launchpad requires the client secret for
   both, and a secret shipped inside an app is readable by anyone who has it:

   ```ts
   import { exchangeCode, refreshToken } from "@37signals/basecamp";

   const token = await exchangeCode({
     tokenEndpoint: "https://launchpad.37signals.com/authorization/token",
     code,
     redirectUri: "myapp://oauth/callback",
     clientId: CLIENT_ID,
     clientSecret: CLIENT_SECRET,
   });

   // Later, when the access token expires:
   const refreshed = await refreshToken({
     tokenEndpoint: "https://launchpad.37signals.com/authorization/token",
     refreshToken: token.refreshToken!,
     clientId: CLIENT_ID,
     clientSecret: CLIENT_SECRET,
   });

   // Launchpad's refresh returns a new access token but no new refresh token.
   // Keep the original one; it stays valid for reuse.
   const updated = { ...refreshed, refreshToken: refreshed.refreshToken ?? token.refreshToken };
   ```

4. **Keep tokens in secure storage** on the device: Keychain or Keystore, for example
   `expo-secure-store`. To plug that into code that expects a `TokenStore`, implement
   its three methods (`load`, `save`, `clear`) over that storage.

**Browser apps:** register an https redirect URI that your server handles, exchange
and refresh there as in step 3, and keep the tokens on the server behind the user's
session rather than in the page. The page can't call Launchpad itself: its discovery
and token endpoints send no CORS headers, so a direct fetch from a page fails.

**Bundling.** The package entry points import Node built-ins when they load: the main
entry `node:crypto` (webhook signing) and `node:http` (the callback server), and
`@37signals/basecamp/oauth` `node:http` plus `node:fs`, `node:path` and `node:os` (the
file token store). A React
Native or browser bundler may refuse those imports, and then the app fails while
loading, before any of the helpers' checks can run. Or it may replace them with empty
modules, and then the three helpers throw the `usage` error above when called. Check
your bundler's handling before you import the SDK in app code.

### Resource-first discovery (BC5)

BC5 serves its Authorization Server metadata only at its canonical issuer (the
web host), so discovery starts from the **resource** (RFC 9728) and composes with
AS discovery (RFC 8414):

```ts
import { discoverFromResource, DiscoverySelectionError } from "@37signals/basecamp";

const result = await discoverFromResource("https://3.basecampapi.com");
if (result.kind === "selected") {
  // result.config is bound + validated for result.issuer
} else {
  // result.reason is "resource_discovery_failed" | "no_as_advertised"
  // → fall back to Launchpad (discoverLaunchpad())
}
```

`performInteractiveLogin` supports this via `resourceBaseUrl` (mutually exclusive
with the legacy `baseUrl`; supplying both is a `usage` error):

```ts
await performInteractiveLogin({
  clientId: "basecamp-cli",
  store: myTokenStore,
  resourceBaseUrl: "https://3.basecampapi.com",
  expectedIssuer, // optional: authoritative, non-heuristic selection
  openBrowser: (url) => open(url),
});
```

**Selection.** With `expectedIssuer` (production canonical:
`https://app.basecamp.com`), the advertised member equal by code-point is
selected (else a hard `expected_issuer_unavailable`). Without it, the SDK uses a
documented Basecamp-profile heuristic: exactly one non-Launchpad issuer → selected;
≥2 → hard `ambiguous_issuers` (never guesses); zero → Launchpad.

Pass bare origins — no trailing slash. Binding is code-point exact, and the
failure mode depends on which parameter carries the slash: a trailing-slash
`expectedIssuer` fails the advertised-member lookup and throws a **hard**
`expected_issuer_unavailable`, while a trailing-slash *resource* origin breaks
the hop-1 resource binding and silently soft-falls back to Launchpad.

**Fallback is allowed only before a first-party issuer is committed.** Once valid
resource metadata advertises it and it is selected, every later failure is fatal —
the SDK **never** silently falls back to Launchpad:

| Failure | Result |
|---|---|
| Hop-1 fetch/parse fails, or `resource` mismatch | soft `resource_discovery_failed` → Launchpad |
| Valid metadata omits the first-party issuer | soft `no_as_advertised` → Launchpad |
| ≥2 non-Launchpad issuers (no `expectedIssuer`) | throws `ambiguous_issuers` |
| `expectedIssuer` not advertised | throws `expected_issuer_unavailable` |
| Committed issuer origin invalid | throws `invalid_issuer_origin` |
| Committed AS metadata fetch fails | throws `as_fetch_failed` |
| Committed issuer binding mismatch | throws `issuer_mismatch` |

Hard cases throw `DiscoverySelectionError` (with a `.reason`); soft cases return a
`{ kind: "fallback", reason }`.

> **Breaking-ish:** `OAuthConfig.authorizationEndpoint` is now **optional** —
> device-only servers omit it. Authorization-code consumers must assert it before
> use (`performInteractiveLogin` does this and errors if it is missing). Both
> discovery hops are SSRF-hardened (HTTPS-only origins, suppressed redirects,
> bounded body reads).

### Device flow (RFC 8628)

For CLIs and headless/remote environments, use the device authorization grant
with the public `basecamp-cli` client (no secret). `performDeviceLogin` takes an
already-selected config, guards the device capability, shows the user code via a
display hook, and polls for the token:

The device authorization endpoint lives on the **first-party** authorization
server, not Launchpad — so select a first-party issuer with `discoverFromResource`
and hand its config to `performDeviceLogin`. (Launchpad advertises no device
endpoint, so `performDeviceLogin`'s capability guard rejects it with
`DeviceFlowError("unavailable")`.)

```ts
import {
  createBasecampClient,
  discoverFromResource,
  performDeviceLogin,
  refreshToken,
  isTokenExpired,
  DeviceFlowError,
} from "@37signals/basecamp";

// 1. Select an AS config. Discovery can select a config WITHOUT the device
//    endpoint or device_code grant — performDeviceLogin then rejects it with
//    DeviceFlowError("unavailable").
const result = await discoverFromResource("https://3.basecampapi.com");
if (result.kind !== "selected") {
  // "resource_discovery_failed" | "no_as_advertised" → Launchpad has no device
  // flow; use the interactive (authorization-code) login instead.
  throw new Error(`Device flow unavailable: ${result.reason}`);
}

// 2. Run the device grant against the selected config.
const abortController = new AbortController();
try {
  const token = await performDeviceLogin({
    config: result.config,
    clientId: "basecamp-cli",
    // scope pinned explicitly — "read" is also the server default, but an
    // explicit scope never depends on registry defaults staying put.
    scope: "read",
    display: ({ userCode, verificationUri }) => {
      console.log(`Visit ${verificationUri} and enter code: ${userCode}`);
    },
    signal: abortController.signal, // optional: cancel the poll
  });
  // Use the token — hand it to a client or persist it via your token store.
  // Never print the token value itself.
  const client = createBasecampClient({
    accountId: process.env.BASECAMP_ACCOUNT_ID!,
    accessToken: token.accessToken,
  });
  // A long-lived CLI should PERSIST the whole token and mint a fresh one once it
  // expires — a client built from a static accessToken stops working when the
  // device access token expires. A device-token response MAY omit refresh_token,
  // so GUARD it: refresh only when one was issued, otherwise re-run the device
  // login to reauthenticate. Refresh hits the SAME first-party token endpoint
  // with the standard grant (device tokens never use Launchpad's legacy
  // `type=refresh` format):
  if (isTokenExpired(token)) {
    if (token.refreshToken) {
      const fresh = await refreshToken({
        tokenEndpoint: result.config.tokenEndpoint,
        clientId: "basecamp-cli", // public client — no secret
        refreshToken: token.refreshToken,
        // ECHO the token's RFC 8707 resource indicator: BC5 device logins as
        // basecamp-cli mint MULTI-ACCOUNT refresh tokens, and refreshing one
        // without `resource` is rejected (400 invalid_request).
        resource: token.resource,
      });
      // A refresh response MAY omit refresh_token (the server keeps the current
      // one) and MAY omit resource (the binding is unchanged). Persist the fresh
      // access token but FALL BACK to the prior values so the next refresh still
      // works:
      const nextRefresh = fresh.refreshToken ?? token.refreshToken;
      const nextResource = fresh.resource ?? token.resource;
      // ...persist { ...fresh, refreshToken: nextRefresh, resource: nextResource }
      // and rebuild the client. (TokenManager does all of this automatically.)
    } else {
      // No refresh token was issued: refreshing is impossible, so the user must
      // authorize again. Re-run the device login to get a new token — pass the
      // SAME abort signal so Ctrl-C cancels this second poll too, and don't keep
      // using the expired one.
      const reauthed = await performDeviceLogin({
        config: result.config,
        clientId: "basecamp-cli",
        display: ({ userCode, verificationUri }) => {
          console.log(`Visit ${verificationUri} and enter code: ${userCode}`);
        },
        signal: abortController.signal,
      });
      // ...persist `reauthed` and rebuild the client from reauthed.accessToken.
    }
  }
} catch (err) {
  if (err instanceof DeviceFlowError) {
    // err.reason: "access_denied" | "expired" | "transport" | "unavailable" | "cancelled"
    // err.code (parent category) is derived from the reason:
    //   access_denied/expired → auth_required, transport → network,
    //   unavailable → validation, cancelled → usage
  } else {
    // performDeviceLogin can also reject with BasecampError (e.g. a malformed
    // or non-2xx server response) — don't swallow those.
    throw err;
  }
}
```

The poll loop honors `interval`, sustains `slow_down` (+5s), backs off
exponentially on connection timeouts, and enforces a monotonic expiry deadline.
`requestDeviceAuthorization` and `pollDeviceToken` are exported for lower-level
use; the polling clock is injectable for testing.

## Services

The SDK provides typed services for the complete Basecamp API:

### Projects & Organization

| Service | Methods |
|---------|---------|
| `projects` | list, get, create, update, trash, archive, unarchive, [updateProjectLogo, removeProjectLogo](../PROJECT-LOGOS.md) |
| `templates` | list, get, createProject |
| `tools` | list, get, update |
| `people` | list, get, me, listPingable |

### To-dos

| Service | Methods |
|---------|---------|
| `todos` | list, get, create, update, complete, uncomplete, reposition |
| `todolists` | list, get, create, update, trash, reposition |
| `todosets` | get |
| `todolistGroups` | list, get, create, reposition |

### Messages & Communication

| Service | Methods |
|---------|---------|
| `messages` | list, get, create, update, pin, unpin |
| `messageBoards` | get |
| `messageTypes` | list, get, create, update, delete |
| `comments` | list, get, create, update, expandMentions, createWithMentions |
| `campfires` | list, get, listLines, getLine, createLine, updateLine, deleteLine |
| `pings` | list, get, create — private conversations, each with its own Campfire (a Ping's id is its bucket's id) |
| `embeds` | create, get — embeds for rich text, put in as `<bc-attachment sgid>` once active |

### Card Tables (Kanban)

| Service | Methods |
|---------|---------|
| `cardTables` | get, listColumns |
| `cards` | list, get, create, update, move |
| `cardColumns` | get, create, update, move |
| `cardSteps` | list, get, create, update, complete, uncomplete |
| `subtasks` | list, get, create, update, complete, uncomplete, reposition, delete — subtasks on to-dos and cards, returned as `Subtask` (formerly `CardStep`) |
| `wormholes` | create, update, delete |

### Scheduling

| Service | Methods |
|---------|---------|
| `schedules` | get, listEntries, getEntry, createEntry, updateEntry, trashEntry |
| `lineup` | create, update, delete |
| `checkins` | get, listQuestions, getQuestion, listAnswers, getAnswer |

### Files & Documents

| Service | Methods |
|---------|---------|
| `vaults` | list, get, create, update |
| `documents` | list, get, create, update, trash |
| `uploads` | list, get, create, update, trash |
| `attachments` | upload, create, createDirectUpload, uploadDirectUpload |

### Integrations & Events

| Service | Methods |
|---------|---------|
| `webhooks` | list, get, create, update, delete |
| `subscriptions` | get, subscribe, unsubscribe, update |
| `events` | list, listForRecording |
| `recordings` | archive, unarchive, trash, summarize |

### Search & Reports

| Service | Methods |
|---------|---------|
| `search` | search |
| `reports` | progress, upcoming, assigned, overdue, personProgress |
| `timesheets` | forRecording, forProject, report |
| `timeline` | get |

### Client Portal

| Service | Methods |
|---------|---------|
| `clientApprovals` | list, get |
| `clientCorrespondences` | list, get |
| `clientReplies` | list, get |
| `clientVisibility` | get, update |

### Email

| Service | Methods |
|---------|---------|
| `forwards` | list, get, listReplies, getReply |

## Recording Summaries and Mentions

### `recordings.summarize`

An event feed row or a webhook gives you a pointer — a bucket, a recording id,
and a type — not the recording. `summarize` turns that pointer into a compact
projection through the one typed read the type names, so a consumer can decide
what to do about a recording without fetching and reasoning over its whole
payload.

```ts
const summary = await client.recordings.summarize({
  bucketId: 2085958499,
  recordingId: 1069479361,
  eventType: "comment.created", // or recordingType: "Comment", which wins when both are given
});

summary.type;                  // "Comment"
summary.title;                 // "Re: We won Leto!"
summary.content;               // the rich text, in full
summary.mentioned_person_ids;  // [1049715915] — always an array
summary.bucket?.id;            // checked against the pointer's bucketId
```

`summarizableRecordingTypes()` and `summarizableEventTypes()` list what it
routes. The set is deliberate rather than exhaustive: a type outside it fails
with `unknown_recording_type` by design, and `boost.*` fails with
`no_recording_type` — a boost row points at its target, whose type it does not
carry.

A chat line is the one type whose read needs an id the pointer does not carry,
so `summarize` discovers its Campfire first: the bucket's project dock, then
the account-wide Campfire listing filtered to that bucket, trying the line under
each candidate until one answers. Both sources are cached for ten minutes on the
client, so a burst of lines costs one project read and one listing.

Failures that are the composite's own conclusion, rather than one read's HTTP
answer, are `RecordingSummaryError`s carrying a `kind` you match on. They are
statusless — no `httpStatus` — which is what tells `recording_unresolved` apart
from a 404 a read actually returned:

```ts
try {
  await client.recordings.summarize(ref);
} catch (err) {
  if (err instanceof UnresolvedRecordingError) {
    // Every visible Campfire answered 404: the line is under none you can
    // currently see. Not an outage — block the record and retry later.
    err.campfireIds;       // the candidates tried, in order
    err.staleCampfireIds;  // candidates a refresh no longer lists: visibility changed
  }
}
```

| `kind` | `code` | Meaning |
|--------|--------|---------|
| `no_recording_type` | `usage` | The event type names no recording type (`boost.*`). No request was made. |
| `unknown_recording_type` | `usage` | Neither type spelling is in the routing table. No request was made. |
| `recording_unresolved` | `not_found` | A chat line was found under no Campfire you can currently see. Unanimous across every port. |
| `campfire_discovery_incomplete` | `usage` | Candidates were left unsearched, so nothing can be reported absent. `usage` is one of only three coarse codes no HTTP response can produce (with `network` and `ambiguous`), and the one of those three that also describes a call the SDK declined to complete, so this verdict can never be read back as a constituent read's own answer. Non-retryable: both reasons are deterministic for the same account state. The merged ports had split (`api_error` here, in Python, Ruby and Rust; `usage` in Kotlin), and [card 40](https://app.basecamp.com/2914079/buckets/48699913/card_tables/cards/10308122086) settled it for all seven; the shared fixture now pins the code, not just the identity. |
| `bucket_mismatch` | `usage` | The read returned a recording from a different bucket than the pointer named — the caller's argument, not the API misbehaving. Not `not_found`: the read FOUND the recording, in another bucket, and returned it, so nothing is absent. The merged ports had split (`not_found` in Rust, exit 2; `usage` in the other four, exit 1), and [card 41](https://app.basecamp.com/2914079/buckets/48699913/card_tables/cards/10308966794) settled it for all seven. |

Any other failure is the constituent read's own error, unchanged: a candidate
Campfire answering 401, 403 or 5xx stops the search and surfaces as that error
rather than being read as "not here".

### Mentions

A mention in Basecamp rich text is a `<bc-attachment>` carrying the mentioned
person's `attachable_sgid`. `comments.createWithMentions` resolves each id
through the people read first, so a failed lookup posts nothing:

```ts
await client.comments.createWithMentions(1069479351, "<div>On it.</div>", [1049715915]);
// POSTs: <div><bc-attachment sgid="..."></bc-attachment> On it.</div>
```

`comments.expandMentions(content, personIds)` does the same expansion without
posting — the markup is identical for a rich-text Campfire line.

Four pure helpers are exported for reading and writing the markup directly:
`mentionedPersonIds(richText)`, `personIdFromSGID(sgid)`, `mentionMarkup(person)`
and `withMentions(content, people)`.

**The read and write sides are not interchangeable.** An sgid's signature can
only be verified by Basecamp, so `mentionedPersonIds` *describes* what a text
says it mentions — report it, but never treat an id in it as proof that a valid
mention exists. The write side therefore always performs the people read, and
skips a person only when the content already carries the exact
`attachable_sgid` that read returned. Deduplicating by person id instead would
let a stale or forged tag suppress the real mention.

## Downloading Files

Fetch an upload's file content in one call. The SDK fetches the upload
metadata, then follows the authenticated-hop + 302 flow against the signed
storage URL.

```ts
const result = await client.uploads.download(1069479400);
// result.body is a ReadableStream<Uint8Array>
const bytes = new Uint8Array(await new Response(result.body).arrayBuffer());
// result.contentType, result.contentLength, result.filename are also available
```

For any authenticated download URL (e.g. a `download_url` you already have
in hand), use `client.downloadURL`:

```ts
const result = await client.downloadURL(url);
```

## Server-provided links

Basecamp hands out URLs for acting on a resource: a recording's `bookmark_url`,
a notification's `unread_url`, a to-do's `completion_url`. Those members are
typed per kind (`BookmarkLink`, `UnreadLink`, `TodoCompletionLink`, ...) and
still read as strings; each operation that acts on a kind has a `ByLink`
sibling that sends the link as given:

```ts
import { bookmarkLink } from "@37signals/basecamp";

const recording = await client.recordings.get(recordingId);
await client.bookmarks.bookmarkReadableByLink(recording.bookmark_url!);

for (const notification of notifications) {
  if (notification.unread_url) {
    await client.myNotifications.markReadableReadByLink(notification.unread_url);
  }
}

// A link persisted as a string comes back through its kind's constructor.
await client.bookmarks.deleteBookmarkByLink(bookmarkLink(savedUrl));
```

A link of one kind does not compile where another is expected. Before
anything is sent, the link must be an absolute URL on the client's Basecamp
(one on `https://app.basecamp.com` is sent to `https://3.basecampapi.com`),
for the client's account, ending in the path of its kind; otherwise the call
throws a `BasecampError` with code `usage`, and nothing reaches the transport
or request executor. A `ByLink` method takes per-call request options like
every generated method; hooks, retries, the executor and error mapping are
those of the id-addressed method.

Production needs no setup. A staging, beta or local Basecamp writes some links on
a web host of its own, so list that web origin in `webOrigins`:

```ts
const client = createBasecampClient({
  accountId: "12345",
  accessToken: token,
  baseUrl: "https://staging-api.example.com/12345",
  webOrigins: ["https://staging.example.com"],
});
```

An entry is a scheme and a host, with its port if it has one and no path, matched
exactly; plain http needs localhost or a development host. A malformed one is refused with `usage` when the client is built.
Nothing is ever sent to a listed origin: a link's request goes to the base URL's
origin. URL resolving accepts the same list.

## Resolving Basecamp URLs

A deep link, a push notification's target or an `app_url` names a resource by
URL. `client.resolveUrl` says which read it addresses, offline and
synchronously, from a route table generated from the spec, and never guesses:

```ts
const r = client.resolveUrl("https://app.basecamp.com/5951425/buckets/41/todos/1069#__recording_1071");
switch (r.outcome) {
  case "resource":
    if (r.resource.kind === "Todo") {
      // Narrowing on kind types params for the generated read.
      const todo = await client.todos.get(r.resource.params.todoId);
      // r.resource.anchor, when set, is the recording the page was scrolled
      // to (a comment, say): read it with client.recordings.get.
    }
    // r.resource.hasUnappliedQuery is true when a report or listing link
    // carried a query (a timesheet's dates) the reference doesn't: apply it
    // from the URL, or open the URL instead of the unfiltered read.
    break;
  case "other_account":
    // Hand it to the client for r.accountId.
    break;
  case "unrecognized":
    // This client's Basecamp, but no modeled read: open it in a web view.
    break;
  case "foreign":
    // Not on one of this client's origins: apply the app's policy for external links.
    break;
  case "invalid":
    // Not a URL to open.
    break;
}
```

`resource` carries the kind, the generated operation's id (`"GetTodo"`), the
project it is scoped by (`bucketId`), and the operation's ids in `params` by
their label names (an occurrence's `date` is a `YYYY-MM-DD` string). URLs on
any production Basecamp host (`3.basecampapi.com`, `api.basecamp.com`,
`3.basecamp.com`, `app.basecamp.com`) resolve for a client on any of them (https, default port);
list a staging or local bc3's app origin in `webOrigins`, or pass it to one call as
`client.resolveUrl(url, { origins: ["https://staging.example.com"] })` (plain
http only for localhost or a `developmentHttpHosts` entry). The account
compared is the client's `accountId`; only `baseUrl`'s origin is read. A URL
for another account is `other_account`, never resolved against this client.
Paths the table does not know (collection pages, `edit` pages, a reply whose
read needs its parent) are `unrecognized`. Every outcome is a frozen value;
only a malformed `origins` entry throws (`BasecampError`, code `usage`). See
SPEC.md §25.

## Pagination

Service `list()` methods auto-paginate: they follow the API's `Link: rel="next"` headers and return every item across all pages (up to a 10,000-page safety cap).

The result is a `ListResult<T>` — an `Array<T>` subclass that works with `for...of`, `.map()`, `.filter()`, spread, `.length`, indexing, and `Array.isArray()` — plus a `.meta` property with pagination metadata:

```ts
const projects = await client.projects.list();

console.log(`${projects.length} of ${projects.meta.totalCount} projects`);
if (projects.meta.truncated) console.warn("more results were available");
projects.forEach(p => console.log(p.name));
```

`meta.totalCount` is parsed from the `X-Total-Count` response header (0 when the header is absent). `meta.truncated` is `true` when items beyond those returned were available — more items than `maxItems` arrived, or the last-fetched page still advertised a next page (including when the page safety cap stopped pagination early); when it is `false`, the result is complete.

To bound the work, pass `maxItems` — every list options type extends `PaginationOptions`. When `maxItems` is omitted or `0`, all pages are fetched:

```ts
const firstFifty = await client.projects.list({ maxItems: 50 });
```

### The `page` option

A positive `page` selects exactly that page: one request, that page's items,
no link-following.

```ts
const pageThree = await client.projects.list({ page: 3 });
console.log(pageThree.meta.truncated); // true when a further page existed
```

Omit `page` (or pass `0`) to auto-paginate the whole collection. `maxItems`
still trims a pinned page.

All six SDKs share these semantics — one request, that page only, no
link-following. See SPEC section 8.

### Reading one page at a time

Every auto-paginating method has a page sibling named with `Page` appended
(`listPage`, `listForProjectPage`, `personProgressPage`, ...). It sends
exactly one request and returns a `Page<T>`: `items`, `next` (the
continuation for the following page, or `null` on the last one), `hasNext`,
and `totalCount` (from `X-Total-Count`, `null` when absent). It takes the
same arguments as the walking method, except `maxItems`, plus a
`continuation`:

```ts
const first = await client.projects.listPage({ status: "active" });
render(first.items);
await store.set("projects-next", first.next); // a plain string, or null

// Later, maybe in another process:
const continuation = await store.get("projects-next");
if (continuation) {
  const second = await client.projects.listPage({ continuation });
  render(second.items);
}
```

A continuation is opaque: hand it back only to the page method that produced
it. A non-empty continuation wins: the request goes to exactly that URL, the
call's filters and `page` are ignored, and the continuation's own query is
used. An absent or empty continuation reads the first page (from a positive
`page`, where the method takes one). One that is not an absolute URL on the client's configured
origin is refused with a `usage` error before anything is sent. A wrapped
operation keeps its wrapper: `personProgressPage(id)` returns
`{ person, events: Page<TimelineEvent> }`.

For endpoints not covered by a service, drive pagination yourself over a raw `client.GET` response with `fetchAllPages` (collects all pages into one array) or `paginateAll` (async generator that yields one page at a time):

```ts
import { fetchAllPages, paginateAll } from "@37signals/basecamp";

const initial = await client.GET("/projects.json");

// Option 1: fetchAllPages - returns all results as an array
const all = await fetchAllPages(initial.response, (r) => r.json() as Promise<any[]>);

// Option 2: paginateAll - async generator for streaming large result sets
for await (const page of paginateAll(initial.response, (r) => r.json() as Promise<any[]>)) {
  for (const project of page) {
    console.log(project.name);
  }
}
```

## Low-Level API Access

For endpoints not covered by services or advanced use cases, use the raw typed client:

```ts
// Direct API calls with full type inference
const { data, error, response } = await client.GET("/projects.json");

if (error) {
  console.error("Failed:", error);
} else {
  console.log(data.map((p) => p.name));
}

// With path parameters
const { data: project } = await client.GET("/projects/{projectId}", {
  params: { path: { projectId: 12345 } },
});

// POST with body
const { data: newProject } = await client.POST("/projects.json", {
  body: { name: "My Project", description: "A new project" },
});
```

## Error Handling

The SDK provides structured errors with codes, hints, and exit codes for CLI applications:

```ts
import { BasecampError, isBasecampError, isErrorCode } from "@37signals/basecamp";

try {
  await client.todos.get(todoId);
} catch (err) {
  if (isBasecampError(err)) {
    console.error(`Error [${err.code}]: ${err.message}`);

    if (err.hint) {
      console.error(`Hint: ${err.hint}`);
    }

    if (err.retryable && err.retryAfter) {
      console.log(`Retry after ${err.retryAfter} seconds`);
    }

    // Use exit codes for CLI applications
    process.exit(err.exitCode);
  }
  throw err;
}
```

### Error Codes

| Code | HTTP Status | Exit Code | Description |
|------|-------------|-----------|-------------|
| `auth_required` | 401 | 3 | Authentication required |
| `forbidden` | 403 | 4 | Access denied |
| `not_found` | 404 | 2 | Resource not found |
| `rate_limit` | 429 | 5 | Rate limit exceeded (retryable) |
| `network` | - | 6 | Network error (retryable) |
| `api_error` | 500, 502, 503, 504, other 5xx | 7 | Server error |
| `ambiguous` | - | 8 | Multiple matches found |
| `validation` | 400, 422 | 9 | Invalid request data |
| `limit_exceeded` | 507 | 10 | Account limit reached (file storage, projects, webhooks) — never retryable |
| `usage` | - | 1 | Configuration or argument error |

### Validation Errors

Basecamp rejects invalid writes with a body keyed by field. The SDK folds those
messages into `message` and keeps the raw map in `fieldErrors`, so you can drive
a form without re-parsing the message:

```typescript
try {
  await client.calendars.updateCalendar(calendarId, { calendar: { color: "chartreuse" } });
} catch (error) {
  if (isErrorCode(error, "validation")) {
    // "color: is not a valid color"
    console.error(error.message);

    for (const [field, messages] of Object.entries(error.fieldErrors ?? {})) {
      console.error(`  ${field}: ${messages.join(", ")}`);
    }
  }
}
```

`fieldErrors` is `undefined` for every other error shape, and its messages are
the raw ones — `message` is capped at 500 characters, the map is not. It is a
null-prototype object, so a field literally named `__proto__` is an ordinary
key.

## Retry Behavior

The SDK automatically retries requests on transient failures:

- **Retryable errors**: 429 (rate limit) and 503 (service unavailable)
- **Backoff**: Exponential with jitter
- **Rate limits**: Respects `Retry-After` header
- **Max retries**: 3 attempts by default

Disable retry for specific use cases:

```ts
const client = createBasecampClient({
  accountId: "12345",
  accessToken: "token",
  enableRetry: false,
});
```

## Read-your-writes and idempotency keys

Against today's servers, the only changes on the wire from either feature are one `Idempotency-Key` header on each POST of an operation that is not idempotent, which those servers ignore, and one `GetMyProfile` after a create's lost answer on a client that has had no 2xx yet. Everything else below takes effect as servers start sending the headers it reads.

### Read-your-writes

A server may answer a write (or any request) with a `Fresh-After` token. The client keeps the tokens it received in the last 15 seconds, at most four, and sends them on every later GET and HEAD as `Fresh-After`, with `Cache-Control: no-cache` (unless the SDK already set its own), so the read reflects the write even when a replica serves it. Tokens never go on a write, a cache-only read (the cache-only policy, or your own `Cache-Control: only-if-cached` header), or a request that leaves the API origin. Every response received from the API origin is captured, each attempt of a retried request included; a cache-only read's answer is a store's and is not (nor is a read's whose `configure` added `only-if-cached`: it runs after the tokens are set, so they stay on the request, but its answer is read as a store's), and a response from elsewhere (a redirect followed off the origin) is neither captured nor judged. The same holds for what the client learns about idempotency-key support. A caller's own `Fresh-After` or `Cache-Control` header replaces the SDK's.

The freshness mode is a per-call option under `FRESHNESS_MODE`:

- `"automatic"` (the default): tokens ride along; the answer's `Freshness` changes nothing.
- `"require"`: a GET or HEAD that succeeds fails with `NotConfirmedError` unless its response says `Freshness: fresh`. Use it to confirm a write landed. `error.freshness` is `"stale"` or `"unknown"` (no answer: an older server, no live token, a response from off the API origin such as a read redirected elsewhere, or a cache-only read, which always fails under `require`), and `error.httpStatus` the response's status, and `error.exitCode` is 7, `api_error`'s. It is never resent; an error status surfaces as itself. Every page of a paginated read must be fresh.
- `"omit"`: send no tokens (a background poller); answers are still captured.

```ts
import { FRESHNESS_MODE, NotConfirmedError } from "@37signals/basecamp";

await client.todos.update(todoId, { content: "Ship it" });
try {
  const todo = await client.todos.get(todoId, { values: { [FRESHNESS_MODE]: "require" } });
} catch (error) {
  if (error instanceof NotConfirmedError) {
    // Not confirmed yet: keep the pending state and read again shortly.
  } else throw error;
}
```

`client.freshAfter` is the jar itself, for traffic the SDK does not send: `tokens()` lists the live tokens oldest first, `absorb(token)` adds one received elsewhere (a token outside `[A-Za-z0-9._-]{1,512}` is a `usage` error), and `clear()` drops them all. The jar is in memory and per client.

### Idempotency keys

Each POST of a generated operation that is not idempotent (a create, say) carries an `Idempotency-Key`: a lowercase version 7 UUID between double quotes, minted at the call's first send and reused by every attempt of that call. A UUIDv7 carries the time it was minted, so a server refuses it once it is older than the server's window instead of running it again. To make a create safe to resend across processes or restarts (an outbox), mint a UUIDv7 at the write's first send, persist it with the pending record, and pass it yourself every time; it is sent exactly as given, bare or quoted (the SDK neither adds nor strips quotes):

```ts
await client.todos.create(todolistId, { content: "Ship it" }, {
  headers: { "Idempotency-Key": pendingRecord.idempotencyKey },
});
```

Only a caller's key no header can carry is refused, as `usage` before anything is sent, on any request: an empty one, one over 257 characters, or one with a character outside printable ASCII (0x20 to 0x7E). A key that isn't a UUIDv7 is honoured for the server's window and then forgotten.

Each client learns whether its API origin honours keys from that origin's responses: `Idempotency-Key-Honored: ?1` on any response, at any status, means it does; a 2xx without it means it doesn't (a server rolled back stops advertising). Until it knows, and while the answer is no, a create is attempted once. While the origin honours keys, a create retries like any idempotent request, under its declared retry statuses and on network errors, always with the same key, and also retries a 409 whose error body's `code` is `idempotency_in_progress` (the first attempt is still running), honouring its `Retry-After`. Any other 409 stays final.

When a create's answer is lost (a network error or timeout after the request may have been sent) on a client that doesn't know yet, it sends one probe, `client.people.me()`, with no key and none of the create's headers, and reads only its headers. If the probe says the origin honours keys, the create carries on under its retry policy with the same key; otherwise the create's own error surfaces. No probe goes out for any status (a 5xx is an answer), after a failure to connect, when retry is disabled, or under an app executor. The probe's answer is read for key support alone: a `Fresh-After` on it is not captured.

The key is the SDK's, the minted one or yours: a `configure` that adds, removes or changes the `Idempotency-Key` is refused with a `usage` error before that request is sent, on any attempt, and on a retry the call ends there with nothing more sent. To send your own key, pass it in `headers` (an app executor refuses `configure`).

A server that honours keys may refuse one without running the request:

- A 409 with `code` `idempotency_outcome_unknown` or `idempotency_unreplayable`, or a 410 with `idempotency_key_expired`, fails with `OutcomeUnknownError`: the create may or may not have happened. It is a `BasecampError` (code `api_error`, exit code 7, never retryable) carrying `idempotencyKey`, the key the request sent, and `httpStatus`. Check whether the create happened, or resend under that key.
- A 400 with `code` `idempotency_unsupported` means the operation takes no key. If the SDK minted it, the request is sent once more without one, and that resend is never retried; a key you passed fails as any 400.

Every other error a create fails with keeps its code and carries the key it sent as `BasecampError.idempotencyKey` (undefined on other requests). A create's lost answer, or the client's request timeout, is a `network` error with the key, its cause kept, and `retryable: false`: resend it only under that key, to a server that honours keys. Under an app executor the same holds for the SDK's own `network` errors on a create (an executor's `TimeoutError`, or a resolution to something other than a `Response`); an error your executor throws reaches you as it is. `defaultExecutor` resends a create built while the origin honours keys after a lost answer, under the same key, and fails any keyed POST it could not send as that non-retryable `network` error carrying the key. A raw `client.POST` whose 2xx body breaks off while `openapi-fetch` reads it is the exception: it throws the platform's own error, with no key. Pass your own key in `headers` if you may need to resend such a create.

```ts
try {
  await client.todos.create(todolistId, { content: "Ship it" });
} catch (err) {
  if (err instanceof OutcomeUnknownError || (err instanceof BasecampError && err.code === "network")) {
    queueForCheck(err.idempotencyKey);
  }
  throw err;
}
```

Under an app executor, a create built while the origin honours keys arrives with `idempotent: true` and the operation's retry policy; resend it only with the same key. A refused minted key is handed to the executor a second time without it.

## Caching

The SDK can do ETag-based HTTP caching to reduce API calls and respect Basecamp's rate limits, but it is **off by default** — `enableCache` defaults to `false`, and a client built without it sends no `If-None-Match` and stores no responses. Opt in:

```ts
const client = createBasecampClient({
  accountId: "12345",
  accessToken: "token",
  enableCache: true,
});

// First request fetches from the API and stores the ETag
const projects = await client.projects.list();

// Second request revalidates with If-None-Match; a 304 is served from the store
const projects2 = await client.projects.list();
```

An answer that says `Freshness: stale` is never stored: a stale 2xx stays out of the store, and a stale 304 is answered from the stored entry without writing anything back (see [Read-your-writes](#read-your-writes)).

The store is in-memory and per-client — it lives and dies with the client instance — holds at most 1,000 entries, and is keyed by URL plus a hash of every credential header the auth strategy set (`Authorization`, `Cookie`, or any other), so a refreshed or swapped identity never reads another's entries. A 401, 403, 404 or 410 evicts the entry; a 503 keeps it. With the cache on, a cache-only read (`{ values: { [CACHE_POLICY]: "cache-only" } }`) is answered from the store without a request, or is `cache_miss` without one; a paginated read walks the stored pages (their `Link`, `X-Total-Count` and final URL are stored too) and is `cache_miss` at the first page not stored. A call carrying headers of its own or `configure` is never answered from the store. A retry that re-authenticates recomputes the key and the validator, and a 304 to a request sent without the store's validator is an `api_error`. `client.observe(read)` emits the stored value before the network one, whose `notModified` is true when every request of the read was a 304 answered from the store. `client.observePages((continuation, options) => client.projects.listPage({ continuation }, options))` does the same a page at a time: its cache emission holds the stored pages of the last walk that stored page 1, up to the first page another read stored or that is missing (`complete` when the last has no `next`), and its network emission every page, with `notModified` by the same rule when the cache emission held as many pages. The store holds a walk's pages (the network pass of `observePages`, or a full `list()`) until it ends, so a walk that fails or is cancelled leaves the last finished list whole.

## Observability

### Console Logging

For debugging or verbose CLI modes:

```ts
import { createBasecampClient, consoleHooks } from "@37signals/basecamp";

const client = createBasecampClient({
  accountId: "12345",
  accessToken: "token",
  hooks: consoleHooks({
    logOperations: true,
    logRequests: true, // More verbose
    logRetries: true,
    minDurationMs: 100, // Only log slow requests
  }),
});
```

Output:
```
[Basecamp] Projects.List
[Basecamp] -> GET https://3.basecampapi.com/12345/projects.json
[Basecamp] <- GET https://3.basecampapi.com/12345/projects.json 200 (145ms)
[Basecamp] Projects.List completed (147ms)
```

### Custom Hooks

Implement the `BasecampHooks` interface for custom observability:

```ts
import type { BasecampHooks } from "@37signals/basecamp";

const metricsHooks: BasecampHooks = {
  onOperationStart(info) {
    metrics.startTimer(`${info.service}.${info.operation}`);
  },

  onOperationEnd(info, result) {
    metrics.recordDuration(`${info.service}.${info.operation}`, result.durationMs);
    if (result.error) {
      metrics.incrementError(`${info.service}.${info.operation}`);
    }
  },

  onRetry(info, attempt, error, delayMs) {
    logger.warn(`Retrying ${info.method} ${info.url} (attempt ${attempt})`);
  },
};

const client = createBasecampClient({
  accountId: "12345",
  accessToken: "token",
  hooks: metricsHooks,
});
```

### OpenTelemetry Integration

For distributed tracing and metrics:

```ts
import { createBasecampClient, otelHooks } from "@37signals/basecamp";
import { trace, metrics } from "@opentelemetry/api";

const tracer = trace.getTracer("my-app");
const meter = metrics.getMeter("my-app");

const client = createBasecampClient({
  accountId: "12345",
  accessToken: "token",
  hooks: otelHooks({
    tracer,
    meter,
    recordRequestSpans: true, // Include HTTP-level spans
  }),
});
```

Creates spans and metrics:
- `basecamp.operation.duration` - Histogram of operation durations
- `basecamp.operations.total` - Counter of operations
- `basecamp.errors.total` - Counter of errors
- `basecamp.retries.total` - Counter of retry attempts

### Combining Multiple Hooks

```ts
import { chainHooks, consoleHooks, otelHooks } from "@37signals/basecamp";

const client = createBasecampClient({
  accountId: "12345",
  accessToken: "token",
  hooks: chainHooks(
    consoleHooks(),
    otelHooks({ tracer, meter }),
    myCustomHooks,
  ),
});
```

## Examples

### Working with Todos

```ts
// List todos in a todolist
const todos = await client.todos.list(todolistId);

// Create a todo with assignees
const todo = await client.todos.create(todolistId, {
  content: "Review pull request",
  description: "<p>Check the new auth flow</p>",
  dueOn: "2026-02-01",
  assigneeIds: [12345, 67890],
});

// Complete a todo
await client.todos.complete(todo.id);

// Reposition a todo to the top
await client.todos.reposition(todo.id, { position: 1 });
```

### Working with Messages

```ts
// Get a message board
const board = await client.messageBoards.get(boardId);

// List messages
const messages = await client.messages.list(board.id);

// Create a message
const msg = await client.messages.create(board.id, {
  subject: "Weekly Update",
  content: "<p>Here's what we accomplished...</p>",
});

// Pin a message
await client.messages.pin(msg.id);
```

### Working with Campfire

```ts
// List campfires
const campfires = await client.campfires.list();

// Send a message
await client.campfires.createLine(campfireId, {
  content: "Hello, team!",
});

// List recent messages
const lines = await client.campfires.listLines(campfireId);
```

### Working with Webhooks

```ts
const bucketId = 12345; // project/bucket ID

// Create a webhook
const webhook = await client.webhooks.create(bucketId, {
  payloadUrl: "https://example.com/webhook",
  types: ["Todo", "Comment"],
});

// List webhooks
const webhooks = await client.webhooks.list(bucketId);

// Delete a webhook
await client.webhooks.delete(webhook.id);
```

## TypeScript Types

All types are exported for use in your code:

```ts
import type {
  Project,
  Todo,
  Message,
  Person,
  CreateTodoRequest,
  BasecampError,
  ErrorCode,
} from "@37signals/basecamp";

function processTodo(todo: Todo): void {
  console.log(todo.content);
}

function createTodo(data: CreateTodoRequest): Promise<Todo> {
  return client.todos.create(todolistId, data);
}
```

## Development

```bash
# Install dependencies
npm install

# Generate types from OpenAPI spec
npm run generate

# Build
npm run build

# Run tests
npm test

# Type check (src via tsconfig.json, then tests and scripts via tsconfig.test.json)
npm run typecheck

# Lint
npm run lint
```

## License

MIT
