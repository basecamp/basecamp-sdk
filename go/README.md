# Basecamp Go SDK

[![Go Reference](https://pkg.go.dev/badge/github.com/basecamp/basecamp-sdk/go.svg)](https://pkg.go.dev/github.com/basecamp/basecamp-sdk/go)
[![Test](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml/badge.svg)](https://github.com/basecamp/basecamp-sdk/actions/workflows/test.yml)
[![Go Report Card](https://goreportcard.com/badge/github.com/basecamp/basecamp-sdk/go)](https://goreportcard.com/report/github.com/basecamp/basecamp-sdk/go)

Official Go SDK for the [Basecamp API](https://github.com/basecamp/bc3-api).

**Upgrading to v0.14.0?** Read [MIGRATING.md](../MIGRATING.md) before you bump the version. The compiler catches the type changes — `ListVersions` elements became `UploadVersion`, and `UpdateUploadRequest.Description` became `*string` — but not the reroute: every 507 now reports `limit_exceeded` instead of a retryable `api_error`, so a `case` falling through to a default arm sends storage, project and webhook limits wherever that default goes. Coming from v0.12.0 or earlier, read v0.13.0's section too.

## Features

- Full coverage of 30+ Basecamp API services
- OAuth 2.0 authentication with automatic token refresh
- Static token authentication for simple integrations
- ETag-based HTTP caching for efficient API usage (opt-in)
- Automatic retry with exponential backoff
- Pagination handling with `GetAll()`
- Structured errors with CLI-friendly exit codes
- Secure credential storage (system keyring with file fallback)

## Installation

```bash
go get github.com/basecamp/basecamp-sdk/go
```

Requires Go 1.26 or later.

## Getting a token

Every Basecamp API request carries an OAuth 2.0 access token. There is no API key and no personal access token, so even a throwaway script starts here:

1. Choose the grant that matches how your code runs:

| Your integration | Grant | Who refreshes the token |
|---|---|---|
| already holds a token you obtained elsewhere | **static token** — [below](#using-a-static-token) | you do |
| can receive a browser redirect (web app, or a local callback server) | **authorization code + PKCE** — [below](#using-oauth-20) | `AuthManager` |
| has no browser, but a person can approve on another device (CLI, headless server, TV) | **device flow** — [below](#oauth-device-authorization-grant-rfc-8628) | `AuthManager` |

The one-line rule: **a redirect URI you control → authorization code; no browser but someone to approve → device flow; a token already in hand → static token.** An unattended daemon or CI job fits none of the three on its own — the device flow needs a person to enter the user code at the verification URI — so provision a token out of band and hand it to the process as a static or refresh token.

2. Get the client credentials that grant needs:

- **Authorization code + PKCE** — register your own integration at **<https://launchpad.37signals.com/integrations>**. You get a client ID, a client secret, and whatever redirect URI you nominated.
- **Device flow** — nothing to register. It runs as the pre-registered public `basecamp-cli` client, which sends no secret, against the device endpoint that discovery returns. Launchpad advertises no device endpoint, so a client you register there is not the one this flow uses.
- **Static token** — nothing to register; you already hold the token.

`StaticTokenProvider` hands back the string you gave it and nothing more — it never refreshes, so once the token expires every call fails with `401` until you supply a new one. Use it to get a first successful call, then move to `AuthManager` before you ship.

## Finding your account ID

Every API path is scoped to an account — `https://3.basecampapi.com/{accountId}/…` — so `ForAccount` needs that number before your first call. One token can reach several accounts, so ask the token which. `Authorization()` hangs off the *top-level* client because the endpoint lives on the authorization server rather than the Basecamp API, and so takes no account context. It defaults to Launchpad, which is right for a Launchpad-issued token; a **device-flow** token is issued by the discovered BC5 server and its `authorization.json` lives there, so pass that issuer as `GetInfoOptions.Endpoint`:

```go
info, err := client.Authorization().GetInfo(context.Background(), &basecamp.GetInfoOptions{
    FilterProduct: "bc3", // Basecamp; the same response also carries "hey" and other products
    // Endpoint defaults to Launchpad, which is right for a Launchpad-issued
    // token. For a device-flow token, set it to the discovered issuer:
    //   Endpoint: issuer + "/authorization.json",
})
if err != nil {
    log.Fatal(err)
}
for _, a := range info.Accounts {
    fmt.Printf("%d: %s\n", a.ID, a.Name)
}

account := client.ForAccount(fmt.Sprint(info.Accounts[0].ID))
```

`info.Expiry()` tells you how long the token has left, which is the quickest way to confirm a static token has not lapsed. `ok` is false when the document states no expiry — both production issuers always state one today, so that branch is robustness for whatever `GetInfoOptions.Endpoint` points at:

```go
if expiry, ok := info.Expiry(); ok && time.Until(expiry) < 0 {
    log.Fatal("token has lapsed")
}
```

## Quick Start

### Using a Static Token

```go
package main

import (
    "context"
    "fmt"
    "log"
    "os"

    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
)

func main() {
    // Configure the client
    cfg := basecamp.DefaultConfig()

    // Use a static token
    token := &basecamp.StaticTokenProvider{
        Token: os.Getenv("BASECAMP_TOKEN"),
    }

    client := basecamp.NewClient(cfg, token)

    // Get account ID from environment (ForAccount validates it's numeric)
    accountID := os.Getenv("BASECAMP_ACCOUNT_ID")
    if accountID == "" {
        log.Fatal("BASECAMP_ACCOUNT_ID environment variable is required")
    }
    account := client.ForAccount(accountID)

    // List all projects
    result, err := account.Projects().List(context.Background(), nil)
    if err != nil {
        log.Fatal(err)
    }

    for _, p := range result.Projects {
        fmt.Printf("%d: %s\n", p.ID, p.Name)
    }
}
```

### Using OAuth 2.0

```go
package main

import (
    "context"
    "fmt"
    "log"
    "net/http"

    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
)

func main() {
    cfg := basecamp.DefaultConfig()

    // AuthManager handles token storage and refresh
    authMgr := basecamp.NewAuthManager(cfg, http.DefaultClient)
    client := basecamp.NewClient(cfg, authMgr)

    // Discover available accounts (account-agnostic operation)
    info, err := client.Authorization().GetInfo(context.Background(), nil)
    if err != nil {
        log.Fatal(err)
    }

    // Create an account-scoped client
    account := client.ForAccount(fmt.Sprint(info.Accounts[0].ID))

    // List projects (active by default; filter with ProjectStatusArchived/Trashed)
    result, err := account.Projects().List(context.Background(), nil)
    if err != nil {
        log.Fatal(err)
    }

    for _, p := range result.Projects {
        fmt.Printf("%s (%d)\n", p.Name, p.ID)
    }
}
```

### OAuth discovery (resource-first)

BC5's authorization-server (AS) metadata lives only at its canonical issuer (the
web host), so discovery starts from the **resource** (RFC 9728) and composes with
AS metadata discovery (RFC 8414). The `oauth` package exposes three composable
operations on `*oauth.Discoverer`:

```go
import (
    "errors"
    "net/http"

    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp/oauth"
)

d := oauth.NewDiscoverer(http.DefaultClient)

// RFC 8414 — authorization-server metadata, with issuer binding.
cfg, err := d.Discover(ctx, "https://launchpad.37signals.com")

// RFC 9728 — protected-resource metadata (hop 1).
meta, err := d.DiscoverProtectedResource(ctx, "https://3.basecampapi.com")

// Orchestrator — resource-first selection + stage-sensitive fallback.
result, err := d.DiscoverFromResource(ctx, "https://3.basecampapi.com")
if err != nil {
    // Hard failure — never fall back to Launchpad. Match with errors.Is:
    switch {
    case errors.Is(err, oauth.ErrAmbiguousIssuers):          // ≥2 non-Launchpad issuers, no expected issuer
    case errors.Is(err, oauth.ErrExpectedIssuerUnavailable): // expected issuer not advertised
    case errors.Is(err, oauth.ErrInvalidIssuerOrigin):       // advertised issuer refused: bad origin root, or blocked address
    case errors.Is(err, oauth.ErrASFetchFailed):             // committed issuer's AS metadata unavailable
    case errors.Is(err, oauth.ErrIssuerMismatch):            // committed issuer's metadata fails issuer binding
    }
    return err
}
if result.IsFallback() {
    // Soft fallback: result.FallbackReason is resource_discovery_failed or
    // no_as_advertised. Fall back to Launchpad (oauth.LaunchpadBaseURL).
} else {
    use(result.Config, result.Issuer) // selected BC5 authorization server
}
```

Pass `oauth.WithExpectedIssuer(issuer)` to select an issuer authoritatively
instead of by the exclude-Launchpad heuristic; `oauth.WithTimeout` and
`oauth.WithMaxBodyBytes` tune each fetch.

Notes:

- `Config.AuthorizationEndpoint` is now `*string` (optional): device-only servers
  omit it, so authorization-code consumers must assert its presence before use.
  `Config` also carries `DeviceAuthorizationEndpoint *string` and
  `GrantTypesSupported []string`.
- Every fetch is SSRF-hardened: origins are validated with `net/url` before any
  socket opens, HTTPS is required (localhost exempt), redirects are suppressed,
  timeouts are bounded, and bodies are read under a bounded cap. Non-2xx on
  either hop surfaces as an `api_error`.
- **The advertised-issuer hop additionally enforces an address policy.** That
  hop is the one whose destination comes from a parsed response body, so URL
  syntax is not enough: `net/url` has no notion of what a host resolves to.
  `DiscoverFromResource` judges the literal address at connection time via
  `oauth.DefaultIssuerPolicy()`, so a syntactically valid issuer pointing at
  private, loopback, link-local, or other special-use space is refused before a
  socket opens — including legacy spellings like `https://2130706433/`, and
  including a name that resolves to blocked space only at dial time. (The
  `https` here is load-bearing: on the `http` spelling of that same host the
  origin-root profile refuses first, so it would demonstrate the pre-existing
  scheme gate rather than the address policy.) The
  refusal surfaces as `ErrInvalidIssuerOrigin`; it also matches
  `errors.Is(err, surfguard.ErrBlocked)` and wraps a `*surfguard.Violation` if
  you need to tell the two causes apart. Hop 1 and `Discover` are unaffected —
  their destinations are operator-configured.

  A deployment whose issuer legitimately sits off the public internet re-admits
  exactly the space it needs rather than switching the policy off. Mind
  surfguard's precedence when you do: `Allow` re-admits space the default deny
  tables refuse but **not** space the `IANASpecialUse` tables refuse, and those
  cover all of RFC 1918.

  ```go
  // On-premises issuer in private space — build without IANASpecialUse.
  oauth.NewDiscoverer(c, oauth.WithIssuerPolicy(
      surfguard.Policy{}.AllowAllPorts().Allow(netip.MustParsePrefix("10.4.0.0/16"))))

  // Local development — AllowLoopback does pierce those tables.
  oauth.NewDiscoverer(c, oauth.WithIssuerPolicy(
      oauth.DefaultIssuerPolicy().AllowLoopback()))
  ```

  `oauth.WithIssuerHTTPClient` carries the hop on your own client, which a
  consumer egressing through a proxy needs since surfguard's transport sets
  `Proxy: nil` by construction. `oauth.WithoutIssuerPolicy` restores the
  pre-policy behavior outright.

- **The same policy governs where the credentials go next.** The selected
  `Config` carries the `token_endpoint` and `device_authorization_endpoint`
  the issuer's metadata named, and nothing constrains those to the issuer's
  origin — so a public issuer that passes the policy could still steer the
  `client_id`, `device_code`, authorization code, client secret, or refresh
  token into private space. `PerformDeviceLogin`, `RequestDeviceAuthorization`,
  `PollDeviceToken`, and an `Exchanger` therefore judge the endpoint's address
  at dial time by default, on the same shared `oauth.DefaultIssuerPolicy()`
  client. A refusal is a non-retryable `*basecamp.Error` (`api_error`) that
  matches `errors.Is(err, surfguard.ErrBlocked)`; in the poll loop it ends the
  flow on the first attempt rather than backing off. See the device-flow
  section below for the overrides.

### OAuth device authorization grant (RFC 8628)

For CLIs and other input-constrained clients, the `oauth` package implements the
RFC 8628 device authorization grant. `PerformDeviceLogin` accepts an
already-selected `*oauth.Config` (from discovery), guards the device capability,
shows the user a code, and polls the token endpoint until they approve. Each
configured endpoint is required to use HTTPS (localhost exempt) and redirects are
suppressed.

```go
import (
    "errors"
    "fmt"
    "net/http"

    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp/oauth"
)

// The device grant lives on BC5's authorization server, not Launchpad, so the
// config must be the selected first-party result of resource-first discovery. A
// Launchpad fallback advertises no device endpoint, and PerformDeviceLogin would
// return DeviceFlowError{Reason: DeviceFlowUnavailable}.
d := oauth.NewDiscoverer(http.DefaultClient)
result, err := d.DiscoverFromResource(ctx, "https://3.basecampapi.com")
if err != nil {
    return err // hard failure
}
if result.IsFallback() {
    // Launchpad fallback: no device endpoint. Surface it explicitly (or switch
    // to the authorization-code flow) — never return nil here, or the caller
    // treats the fallback as a successful device login with no token.
    return fmt.Errorf("device flow unavailable: fell back to Launchpad (%s)", result.FallbackReason)
}

token, err := oauth.PerformDeviceLogin(ctx, result.Config, "basecamp-cli",
    func(auth oauth.DeviceAuthorization) {
        fmt.Printf("Visit %s and enter code: %s\n", auth.VerificationURI, auth.UserCode)
    },
    // Optional: oauth.WithDeviceScope("read"), oauth.WithDeviceHTTPClient(hc).
)
if err != nil {
    var dfe *oauth.DeviceFlowError
    if errors.As(err, &dfe) {
        switch dfe.Reason {
        case oauth.DeviceFlowAccessDenied: // user declined  → auth_required
        case oauth.DeviceFlowExpired:      // code expired    → auth_required
        case oauth.DeviceFlowTransport:    // network failure → network (retryable)
        case oauth.DeviceFlowUnavailable:  // AS lacks device flow → validation
        case oauth.DeviceFlowCancelled:    // ctx cancelled   → wraps ctx.Err()
        }
    }
    return err
}
use(token) // *oauth.Token
```

The capability guard requires BOTH `cfg.DeviceAuthorizationEndpoint != nil` AND
`cfg.GrantTypesSupported` advertising `oauth.DeviceCodeGrantType`; otherwise it
returns `DeviceFlowError{Reason: DeviceFlowUnavailable}` before any request.

`DeviceFlowError` derives its parent error category from `Reason` (call `.Code()`
for the `basecamp` taxonomy code, `.Retryable()` for retryability). A cancelled
flow wraps the context error, so `errors.Is(err, context.Canceled)` matches.

The two lower-level steps are exported for callers that drive the flow directly:

```go
auth, err := oauth.RequestDeviceAuthorization(ctx, deviceAuthEndpoint, "basecamp-cli")
if err != nil {
    return err
}
token, err := oauth.PollDeviceToken(ctx, tokenEndpoint, "basecamp-cli",
    auth.DeviceCode, auth.Interval, auth.ExpiresIn)
```

`PollDeviceToken` runs the §3.5 loop: it waits at least `interval` seconds
between polls, enforces a monotonic expiry deadline, sustains `slow_down` bumps
(+5s), backs off exponentially on connection timeouts, and honors context
cancellation. The clock (`oauth.WithDeviceClock`) and inter-poll wait
(`oauth.WithDeviceSleep`) are injectable for deterministic tests; scope is
omitted from the authorization request unless set with `oauth.WithDeviceScope`,
so the server applies its default (`read`) — prefer pinning it explicitly.

**Both endpoints are address-policed by default**, and so is the token endpoint
an `oauth.Exchanger` posts to: the flow cannot tell a discovered endpoint from
a hand-configured one, so every request on the default client is judged by
`oauth.DefaultIssuerPolicy()` at dial time. The precedence is the same on every
surface of the package — a client you hand in is yours, enforcement included;
otherwise your policy; otherwise the default:

```go
// Local development against an AS on loopback — AllowLoopback pierces the
// IANASpecialUse tables; plain Allow does not (see the discovery notes above).
devPolicy := oauth.WithDevicePolicy(oauth.DefaultIssuerPolicy().AllowLoopback())
token, err := oauth.PerformDeviceLogin(ctx, cfg, "basecamp-cli", display, devPolicy)
ex := oauth.NewExchanger(nil, oauth.WithExchangerPolicy(oauth.DefaultIssuerPolicy().AllowLoopback()))

// Your own client carries the requests instead, policy and all. To keep the
// policy on a custom transport, build the transport from it:
hc := &http.Client{Transport: oauth.DefaultIssuerPolicy().RoundTripper()}
oauth.PerformDeviceLogin(ctx, cfg, "basecamp-cli", display, oauth.WithDeviceHTTPClient(hc))
oauth.NewExchanger(hc)

// http.DefaultClient restores the pre-policy behavior outright.
oauth.NewExchanger(http.DefaultClient)
```

`WithDevicePolicy` builds its transport once, when the option is constructed,
so build it once and reuse it; an `Exchanger` given `WithExchangerPolicy` owns
its transport the same way. Neither has a `Close`.

### Persisting device-login credentials (RFC 8707 resource echo)

BC5 device logins as `basecamp-cli` mint **multi-account** refresh tokens: the
token response carries an RFC 8707 `resource` indicator
(`urn:bc:account:<id>`, on `token.Resource`), and every refresh of a
multi-account token MUST send it back or the server rejects the refresh
(400 `invalid_request`). `AuthManager` echoes the stored `resource` (and
submits the stored `client_id` — BC5 public clients send no secret)
automatically, and preserves the stored value when a refresh response omits
it.

The oauth helpers return an `*oauth.Token`; they never write the root
package's `Credentials`. After a device login (or code exchange) the caller
bridges the two — saving the client id it used and the token's resource so
later refreshes can echo them:

```go
import (
    "net/http"

    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
)

// sdkCfg is the SDK *basecamp.Config (the device-login example above binds
// its discovery result to result.Config, an *oauth.Config — a different type).
sdkCfg := &basecamp.Config{BaseURL: "https://3.basecampapi.com"}
authMgr := basecamp.NewAuthManager(sdkCfg, http.DefaultClient)
creds := &basecamp.Credentials{
    AccessToken:   token.AccessToken,
    RefreshToken:  token.RefreshToken,
    Scope:         token.Scope,
    TokenEndpoint: result.Config.TokenEndpoint,
    ClientID:      "basecamp-cli",       // the id the login used
    Resource:      token.Resource,       // the account binding to echo on refresh
}
// A token response may omit expires_in; a zero ExpiresAt means no known
// expiry (never force-refreshed) — storing zero-time.Unix()'s negative value
// would instead mark the fresh token expired.
if !token.ExpiresAt.IsZero() {
    creds.ExpiresAt = token.ExpiresAt.Unix()
}
err = authMgr.Store().Save(basecamp.NormalizeBaseURL(sdkCfg.BaseURL), creds)
```

Pass the discovered base origin without a trailing slash everywhere a base URL
or issuer is expected: binding is code-point exact — a trailing-slash
`WithExpectedIssuer` value fails the advertised-member lookup as a **hard**
`ErrExpectedIssuerUnavailable`, while a trailing-slash resource origin breaks
the hop-1 binding and silently soft-falls back to Launchpad.

## Configuration

### Environment Variables

Nothing here is read automatically. The five `Config` variables apply only when you call `cfg.LoadConfigFromEnv()`. `BASECAMP_TOKEN` is read by `AuthManager.AccessToken` and `AuthManager.IsAuthenticated`; `BASECAMP_NO_KEYRING` is read one level down, by `NewCredentialStore`. (Separately, `DefaultConfig` consults `XDG_CACHE_HOME` to site the cache directory, and `globalConfigDir` consults `XDG_CONFIG_HOME` to site the config directory.)

| Variable | Read by | Description |
|----------|---------|-------------|
| `BASECAMP_BASE_URL` | `cfg.LoadConfigFromEnv()` | API base URL (default: `https://3.basecampapi.com`) |
| `BASECAMP_PROJECT_ID` | `cfg.LoadConfigFromEnv()` | Default project ID |
| `BASECAMP_TODOLIST_ID` | `cfg.LoadConfigFromEnv()` | Default todolist ID |
| `BASECAMP_CACHE_DIR` | `cfg.LoadConfigFromEnv()` | Cache directory path (default: `~/.cache/basecamp`) |
| `BASECAMP_CACHE_ENABLED` | `cfg.LoadConfigFromEnv()` | Enable HTTP caching (default: `false`) |
| `BASECAMP_TOKEN` | `AuthManager` | Access token. Consulted **first**, ahead of any stored OAuth credentials, so setting it short-circuits the OAuth flow — handy for scripts and CI |
| `BASECAMP_NO_KEYRING` | `NewCredentialStore` | Store credentials in a file instead of the system keyring. Read when the store is constructed, so `NewAuthManager` picks it up but `NewAuthManagerWithStore` does not — pass a store you built yourself and this variable has already been applied, or not, by that call |

`StaticTokenProvider` does **not** read `BASECAMP_TOKEN`; it uses whatever string you put in its `Token` field. The Quick Start above reads the variable itself, at the call site.

Note: account ID is specified via `client.ForAccount(accountID)` rather than configuration. `BASECAMP_ACCOUNT_ID` is a convention used by this repository's examples and tooling — no SDK reads it.

### Programmatic Configuration

```go
cfg := basecamp.DefaultConfig()
cfg.ProjectID = "67890"           // Optional default project
cfg.CacheEnabled = true           // Enable ETag caching
cfg.CacheDir = "/custom/cache"    // Custom cache location

// Or load from environment
cfg.LoadConfigFromEnv()

// Or load from JSON file
cfg, err := basecamp.LoadConfig("/path/to/config.json")
```

### Local development on a device

The client refuses a plain `http://` base URL except for localhost. A mobile app on a
physical device reaches a local Basecamp over a LAN name instead, so name those hosts
with `WithDevelopmentHTTPHosts`, and set it only in debug builds. Pass your
application's build-controlled debug flag to this helper; it must be false in
release builds. The release path keeps the default HTTPS origin and no HTTP
exceptions:

```go
func newBasecampClient(tokenProvider basecamp.TokenProvider, debugBuild bool) *basecamp.Client {
	cfg := basecamp.DefaultConfig()
	var opts []basecamp.ClientOption
	if debugBuild {
		cfg.BaseURL = "http://3.basecamp.10.0.1.1.nip.io:3001"
		opts = append(opts, basecamp.WithDevelopmentHTTPHosts(
			"3.basecamp.10.0.1.1.nip.io",
			"storage.3.basecamp.10.0.1.1.nip.io",
			"preview.3.basecamp.10.0.1.1.nip.io",
		))
	}
	return basecamp.NewClient(cfg, tokenProvider, opts...)
}
```

For a release build:

```go
client := newBasecampClient(tokenProvider, false)
```

It is code-only: no `Config` field, environment variable or config file sets it. Each
entry is a bare host (no scheme, port, path, userinfo or wildcard), matched exactly and
case-insensitively with any port, so a listed host does not admit its subdomains;
`NewClient` panics with a usage error on a malformed entry. It exempts those exact hosts
from HTTPS only, not from same-origin checks: an absolute URL, pagination `Link`,
continuation or redirect to a different listed host is still refused or stripped of
credentials, and an `https` to `http` downgrade is still refused. It is the SDK's
counterpart of Apple ATS `NSExceptionDomains` and Android `network_security_config`
`cleartextTrafficPermitted`, which the app needs for the same hosts. `eventfeed.NewLive`
honors the client's hosts for the feed's origin and `ws://` cable URL;
`eventfeed.WithDevelopmentHosts` does the same for a connector built with `New`.

## Optional Fields

Optional fields are pointers, so that "not addressed" stays distinguishable from
a value. Nil omits the field; a non-nil pointer sends the value verbatim,
including the zero value. `basecamp.Ptr` builds one for any type:

```go
entry, err := account.Schedules().UpdateEntry(ctx, entryID, &basecamp.UpdateScheduleEntryRequest{
    Summary:        basecamp.Ptr("Kickoff, moved"),
    AllDay:         basecamp.Ptr(false),     // an explicit false, not "unset"
    ParticipantIDs: basecamp.Ptr([]int64{}), // an explicit empty list: remove everyone
    // Description stays nil, so the entry's description is left alone.
})
```

Reading one is the half that fails quietly: Go auto-dereferences a value-receiver
method call, so `hc.UpdatedAt.IsZero()` compiles against a `*time.Time` and
panics at run time on a chart that has never moved. Nil-check it, or let
`basecamp.Deref` return the zero value for you:

```go
hc, err := account.HillCharts().Get(ctx, todosetID)
if updated := basecamp.Deref(hc.UpdatedAt); !updated.IsZero() {
    fmt.Println("last moved", updated)
}
```

Collapsing absence to the zero value is only safe where the caller cannot tell
the two apart. Where the difference carries meaning — a string the server really
sent as empty versus a field it omitted — compare against nil instead.

## API Coverage

### Projects & Organization

| Service | Methods |
|---------|---------|
| `Projects()` | List, Get, Create, Update, Trash, Archive, Unarchive, [UpdateLogo, RemoveLogo](../PROJECT-LOGOS.md) |
| `Templates()` | List, Get, CreateProject |
| `Tools()` | Get, Create, Update, Delete, Enable, Disable, Reposition (dock tools) |
| `People()` | List, Get, ListPingable, Me, ListProjectPeople |

### To-dos

| Service | Methods |
|---------|---------|
| `Todos()` | List, Get, Create, Update, Edit, Replace, Complete, Uncomplete, Reposition |
| `Todosets()` | Get |
| `Todolists()` | List, Get, Create, Update, Edit, Replace, Trash, Reposition |
| `TodolistGroups()` | List, Get, Create, Replace, Reposition |

Basecamp keeps any field a `PUT` leaves out (bc3#15113); `""`, `[]` or `false`
clears one. `Update` sends one `PUT` of just the fields you set. `Edit` reads
the record, hands its fields to your function, and `PUT`s the full result
back. `Replace` sends every field, with the ones you left unset as clears.
`TodolistGroups()` offers only `Replace`; use `Todolists().Update`/`Edit` to
change some of a group's fields.
That is not a workaround — BC3 has no group model, so `TodolistGroup` is a Go
alias for `Todolist` (#544) and both surfaces address one polymorphic route
through one projection. Tell the variants apart structurally: `GroupsURL` on a
list, `GroupPositionURL` on a group. Never on `Type`, which reads `"Todolist"`
for both.

### Messages & Communication

| Service | Methods |
|---------|---------|
| `Messages()` | List, Get, Create, Update, Trash |
| `MessageBoards()` | Get |
| `MessageTypes()` | List, Get, Create, Update, Destroy |
| `Comments()` | List, Get, Create, Update, Trash, ExpandMentions, CreateWithMentions |
| `Campfires()` | List, Get, ListLines, GetLine, CreateLine, UpdateLine, DeleteLine, Chatbot CRUD |
| `Pings()` | List, Get, Create |
| `Embeds()` | Create, Get |
| `Forwards()` | List, Get |

### Scheduling

| Service | Methods |
|---------|---------|
| `Schedules()` | Get, ListEntries, GetEntry, CreateEntry, UpdateEntry, TrashEntry, GetEntryOccurrence, UpdateSettings |
| `Lineup()` | List, Get, Create, Update, Delete |
| `Checkins()` | Get, List, ListQuestions, GetQuestion, ListAnswers, GetAnswer, UpdateAnswer |

### Files & Documents

| Service | Methods |
|---------|---------|
| `Vaults()` | Get, List, Create, Update |
| `Attachments()` | CreateUploadURL, Create |

### Card Tables (Kanban)

| Service | Methods |
|---------|---------|
| `CardTables()` | Get, ListColumns, GetColumn |
| `Cards()` | List, Get, Create, Update, Move |
| `CardColumns()` | List, Get, Create, Update, Watch, Unwatch |
| `CardSteps()` | List, Get |
| `Subtasks()` | List, Get, Create, Update, Complete, Uncomplete, Reposition, Delete |
| `Wormholes()` | Create, Update, Delete |

### Reporting & Search

| Service | Methods |
|---------|---------|
| `Timeline()` | Progress, ProjectTimeline, PersonProgress |
| `Reports()` | AssignablePeople, AssignedTodos, OverdueTodos, UpcomingSchedule, MyUpcomingSchedule, UpcomingScheduleWithOptions, MyUpcomingScheduleWithOptions, UpcomingScheduleMerged, MyUpcomingScheduleMerged |
| `Timesheet()` | Report, ProjectReport, RecordingReport, Get, Create, Update, Destroy |
| `Search()` | Search |
| `Events()` | List, ListForRecording |

### Integrations

| Service | Methods |
|---------|---------|
| `Webhooks()` | List, Get, Create, Update, Delete |
| `Subscriptions()` | List, Subscribe, Unsubscribe, Update |
| `Recordings()` | Get, Archive, Unarchive, Trash, Summarize, Move, Copy, MoveAndWait, CopyAndWait, GetFiling |

### Client Portal

| Service | Methods |
|---------|---------|
| `ClientApprovals()` | Get, ListResponses, GetResponse |
| `ClientCorrespondences()` | List, Get, Create, Update, Trash |

## Working with Todos

```go
ctx := context.Background()

// List todos in a todolist
todos, err := account.Todos().List(ctx, todolistID, nil)

// Create a todo
todo, err := account.Todos().Create(ctx, todolistID, &basecamp.CreateTodoRequest{
    Content:     "Review pull request",
    Description: "Check the new authentication flow",
    DueOn:       "2026-02-01",
    AssigneeIDs: []int64{12345},
})

// Complete a todo
err = account.Todos().Complete(ctx, todoID)

// Reposition a todo
err = account.Todos().Reposition(ctx, todoID, 1, nil) // Move to first position

// Move a todo to a different todolist
targetListID := int64(12345)
err = account.Todos().Reposition(ctx, todoID, 1, &targetListID)
```

## Working with Messages

```go
ctx := context.Background()

// Get the message board (boardID from project dock/tools)
var boardID int64 = 12345
board, err := account.MessageBoards().Get(ctx, boardID)

// List messages
messages, err := account.Messages().List(ctx, board.ID, nil)

// Create a message
msg, err := account.Messages().Create(ctx, board.ID, &basecamp.CreateMessageRequest{
    Subject: "Weekly Update",
    Content: "<p>Here's what we accomplished this week...</p>",
})
```

## Working with Campfire

```go
ctx := context.Background()

// List all campfires
campfires, err := account.Campfires().List(ctx, nil)

// Send a message. line is nil when a chatbot takes it.
line, err := account.Campfires().CreateLine(ctx, campfireID, "Hello, team!")

// List recent messages
lines, err := account.Campfires().ListLines(ctx, campfireID, nil)
```

## Working with recording summaries and mentions

An account event feed row or a webhook points at a recording — bucket id,
recording id, and an event type such as `comment.created` — without carrying
its content. `Recordings().Summarize` resolves that pointer through the typed
read the type names (the pointer carries the type, so it routes on it) into a
compact projection: type, title, app URL, parent, bucket, creator, assignees,
the person ids the content mentions, the content itself, and `updated_at`. To
read a recording when you hold only its id, use `Recordings().Get`.

```go
summary, err := account.Recordings().Summarize(ctx, basecamp.RecordingRef{
    BucketID:    bucketID,
    RecordingID: recordingID,
    EventType:   "comment.created", // or RecordingType: "Comment"
})
if err != nil {
    switch {
    case errors.Is(err, basecamp.ErrNoRecordingType):
        // boost.created: the row names no recording type; resolve it elsewhere.
    case errors.Is(err, basecamp.ErrUnknownRecordingType):
        // Nothing to read for this type.
    case errors.Is(err, basecamp.ErrRecordingUnresolved):
        // A chat line found under none of the Campfires you can see in that
        // bucket. Distinct from a failed read — retry on your own schedule.
    case errors.Is(err, basecamp.ErrCampfireDiscoveryIncomplete):
        // Candidates were left unsearched (too many Campfires); not absent.
    }
    return err
}
fmt.Println(summary.Type, summary.Title, summary.MentionedPersonIDs)
```

These verdicts are sentinels, not `*basecamp.Error`: they are not HTTP answers,
so they carry no status and are not members of the `Code*` taxonomy. A CLI that
still has to choose an exit status asks `RecordingSummaryCode`, which gives the
one answer every SDK now agrees on rather than leaving each consumer to invent
its own:

```go
if code, ok := basecamp.RecordingSummaryCode(err); ok {
    os.Exit(basecamp.ExitCodeFor(code)) // usage (1) for every verdict but one;
                                        // not_found (2) for an unresolved chat
                                        // line, the only one that reports an
                                        // absence
}
```

`ok` is false for anything that is not one of these verdicts — a read that
failed on its own terms carries its own `Code`. Read it: discarding it gives you
`""`, and `ExitCodeFor("")` is 7.

The routed set is deliberate, not exhaustive. By event type, any action on
these subjects routes to the subject's read; by recording type, exactly these
(the `Chat::Lines::*` subtypes share one route). `SummarizableEventTypes()`
and `SummarizableRecordingTypes()` return the same lists at run time, and a
test holds this block to them:

<!-- summarizable-types:begin -->
```
event types:     card.* chat.line.* comment.* message.* todo.*
recording types: Chat::Lines::* Chat::Transcript Client::Approval Client::Correspondence CloudFile Comment Document GoogleDocument Inbox Inbox::Forward Kanban::Board Kanban::Card Kanban::Column Kanban::Step Message Message::Board Question Question::Answer Questionnaire Schedule Schedule::Entry Todo Todolist Todoset Upload Vault
```
<!-- summarizable-types:end -->

Anything else is `ErrUnknownRecordingType` by design — including types the
SDK can read from an id (`Timesheet::Entry`, `Gauge::Needle`) and types it
cannot (`Client::Reply`, `Forward::Reply`, whose reads need a parent id the
pointer does not carry). `boost.created` is refused with `ErrNoRecordingType`
rather than read as something it is not.

Chat lines need discovery first: their read takes the Campfire id, which the
pointer does not carry. `Summarize` reads the bucket's own Campfire: a
project's dock chat tool, or, when the bucket is not a project, the Ping
read, since a Ping lives in its own bucket with one Campfire (one read per
bucket, cached ten minutes). It consults the account-wide Campfire listing
filtered to the bucket (cached ten minutes per account) when that does not
settle it: a bucket that is neither, or a line the bucket's Campfire answers
404 for. BC3 lists only dock-positioned Campfires there, so a Ping's
Campfire is never in the listing. It tries the line under each
candidate and reports `CampfireID` — the reply destination — on success. A candidate that answers anything but 404 stops the
loop with that error, so a 401, 403 or 5xx never reads as "not here". When
every candidate says 404 the cached sources are re-read (at most once per 30
seconds) and only what is new is tried; if the line is still under no
Campfire you can see, the result is `ErrRecordingUnresolved`, whose
`UnresolvedRecordingError` says whether the sources were refreshed and which
cached Campfires they no longer list. Discovery that could not finish — a
bucket with more visible Campfires than `MaxCampfireCandidates`, a listing
past `MaxCampfireListing` — is `ErrCampfireDiscoveryIncomplete`, never
"unresolved": nothing unsearched is reported absent. One limit HTTP imposes:
Basecamp answers 404 both for a line that is not in a Campfire and for a
Campfire you may no longer see, so "unresolved" means "under no Campfire you
can currently see", and is worth a retry.

Mentions are `<bc-attachment>` tags whose `sgid` is a person's
`attachable_sgid`. Two helpers read and write them:

```go
// Read: the people a rich text mentions.
ids := basecamp.MentionedPersonIDs(comment.Content)

// Write: post a comment that mentions people by id. Each id is resolved
// through People().Get for its attachable_sgid before anything is posted.
comment, err := account.Comments().CreateWithMentions(ctx, recordingID,
    "<div>On it.</div>", []int64{personID})

// Or expand first and post however you like — a Campfire line, say.
content, err := account.Comments().ExpandMentions(ctx, "<div>On it.</div>", []int64{personID})
line, err := account.Campfires().CreateLine(ctx, campfireID, content,
    &basecamp.CreateLineOptions{ContentType: basecamp.LineContentTypeHTML})
```

`MentionedPersonIDs` decodes the person id out of each sgid's envelope; it does
not verify the signature, which only Basecamp can — so it describes what the
text says, and nothing on the write side trusts it. `ExpandMentions` reads
every requested person and adds a mention unless the content already carries
that person's exact `attachable_sgid`; a different sgid that merely decodes to
the same id — stale, forged, or minted under another layout — does not count,
because it cannot be verified and would let caller-supplied content suppress
the real mention. The comparison is on the attribute's decoded value, so the
decoder's fidelity matters: an HTML5 unescaper that drops a C0 control
character would turn `sgid="<real sgid>&#1;"` into the real sgid and suppress
the mention; this reader emits the character, so the value differs and the
mention is written. `MentionMarkup` refuses an `attachable_sgid` that names
anyone other than the person it is given.

## Moving and copying recordings

Basecamp moves and copies a recording in the background. `MoveAndWait` and
`CopyAndWait` start the filing with one call (each new copy makes another), and
the SDK resends it only under its `Idempotency-Key`, to a server known to honour
keys. They then poll `GetFiling` until Basecamp finishes it, for up to a minute
or until the context ends. The destination is a container of the
recording's own kind: `FilingContainerFor` names it by dock name, such as
`message_board` for a message.

```go
filing, err := account.Recordings().CopyAndWait(ctx, messageID, &basecamp.CopyRecordingRequest{
    FilingDestinationID: messageBoardID,
}, nil)
var refused *basecamp.FilingRefusedError
var unsettled *basecamp.FilingUnsettledError
switch {
case err == nil:
    fmt.Println("copy:", filing.DestinationRecording.ID)
case errors.As(err, &refused):
    // Nothing was copied; it is safe to try again.
case errors.As(err, &unsettled):
    // Still running: check it later with GetFiling(ctx, unsettled.Filing.ID).
default:
    // FilingFailedError, or FilingMayHaveStartedError: look before copying again.
}
```

## Server-provided links

Basecamp hands out URLs for acting on a resource — a recording's
`bookmark_url`, a notification's `unread_url`, a to-do's `completion_url` —
and some (`bookmark_url`, `unread_url`) carry an opaque signed id you have no
other way to address. Each kind of link has its own type (`BookmarkLink`,
`UnreadLink`, `BubbleUpLink`, `StarLink`, `SubscriptionLink`,
`TodoCompletionLink`, `SubtaskCompletionLink`). Models keep their string
fields and gain a typed accessor beside each one, and every service method that
can act on a link has a `ByLink` sibling:

```go
notifications, err := account.MyNotifications().Get(ctx, 0)
if err != nil {
    return err
}
for _, n := range notifications.Unreads {
    // Mark it read through its unread_url.
    if err := account.MyNotifications().MarkReadableReadByLink(ctx, n.UnreadLink()); err != nil {
        return err
    }
    // Bookmark the readable through its bookmark_url.
    if err := account.Bookmarks().BookmarkReadableByLink(ctx, n.BookmarkLink()); err != nil {
        return err
    }
}

// A link stored as a string converts back explicitly.
err = account.Todos().CompleteByLink(ctx, basecamp.TodoCompletionLink(saved))
```

The link's path is sent as written, to the configured base URL's origin,
through the same authentication, hooks, retry policy and error mapping as the
id-addressed method (`MarkReadableReadByLink` reports
`MyNotifications.MarkReadableRead` to your hooks). Before anything is sent,
the link must be an absolute URL with no userinfo, query or fragment, on the
client's Basecamp (one on `https://app.basecamp.com` is sent to
`https://3.basecampapi.com`), for this client's account,
and shaped like its kind; otherwise the call returns a `usage` error that
never repeats the link, and nothing is sent. Passing one kind of link where
another is expected does not compile. See SPEC.md §24.

Production needs no setup. A staging, beta or local Basecamp writes some links on
a web host of its own, so list that web origin in `WithWebOrigins`:

```go
cfg := basecamp.DefaultConfig()
cfg.BaseURL = "https://staging-api.example.com"
client := basecamp.NewClient(cfg, tokenProvider,
	basecamp.WithWebOrigins("https://staging.example.com"))
```

An entry is a scheme and a host, with its port if it has one and no path, matched
exactly; plain http needs localhost or a development host. `NewClient` panics on a malformed one.
Nothing is ever sent to a listed origin: a link's request goes to the base URL's
origin. URL resolving accepts the same list.

A `ByLink` call is the generated operation's own call with the link as its
target, so per-call request options (`WithRequestOptions` and any context
values) and an app executor (`WithExecutor`) apply to it exactly as to the
id-addressed method: the `ExecutorRequest` carries the operation's ID,
idempotency and retry policy, and its URL is the link's path as written.

## Resolving Basecamp URLs

A deep link, a push notification's target or an `app_url` names a resource by
URL. `ResolveURL` says which read it addresses, offline, from a route table
generated from the spec, and never guesses:

```go
r, err := account.ResolveURL("https://app.basecamp.com/5951425/buckets/41/todos/1069#__recording_1071")
if err != nil {
    return err // only a malformed WithOrigins origin is an error
}
switch r.Outcome {
case basecamp.ResolvedResource:
    if r.Resource.Kind == basecamp.ResourceKindTodo {
        todoID, _ := r.Resource.ID("todoId")
        todo, err := account.Todos().Get(ctx, todoID)
        // r.Resource.Anchor, when set, is the recording the page was
        // scrolled to (a comment, say): read it with Recordings().Get.
        _, _ = todo, err
    }
    // r.Resource.HasUnappliedQuery is true when a report or listing link
    // carried a query (a timesheet's dates) the reference doesn't: apply it
    // from the URL, or open the URL instead of the unfiltered read.
case basecamp.ResolvedOtherAccount:
    // Hand it to the client for r.AccountID.
case basecamp.ResolvedUnrecognized:
    // This client's Basecamp, but no modeled read: open it in a web view.
case basecamp.ResolvedForeign:
    // Not on one of this client's origins (another host, or another
    // deployment's): apply the app's policy for external links.
case basecamp.ResolvedInvalid:
    // Not a URL to open.
}
```

`Resource` carries the kind, the generated operation's id (`GetTodo`), the
project it is scoped by, and the operation's ids by their label names. URLs on
any production Basecamp host (`3.basecampapi.com`, `api.basecamp.com`,
`3.basecamp.com`, `app.basecamp.com`) resolve for a client on any of them (https, default port);
list a staging or local bc3's app origin with `basecamp.WithWebOrigins(...)`, or pass it to
one call with `basecamp.WithOrigins(...)`. A URL
for another account is `ResolvedOtherAccount`, never resolved against this
client. Paths the table does not know (collection pages, `edit` pages, a reply
whose read needs its parent) are `ResolvedUnrecognized`. See SPEC.md §25.

## Temporary file download URLs

To hand a file to a service that imports from a URL, resolve its Basecamp
`download_url` without downloading the file into your process:

```go
location, err := account.ResolveDownloadURL(ctx, attachment.DownloadURL)
if err != nil {
    return err
}
// Pass location.URL to the intended service's immediate-import API.
// Do not log it: anyone holding it can download the file until it expires.
```

`location.URL` is the temporary storage GET address, not Basecamp's authenticated
redirect. The recipient needs no Basecamp credential. Resolution shares the normal
download's authenticated-hop retries, hooks and executor, but never contacts storage
or reads the file; file size does not affect it. The URL is not probed, and a later
fetch can still fail (expiry, removal, or a storage outage). Basecamp sets its lifetime;
the SDK does not infer an expiry from an opaque address. Have a scheduler import the
file now, rather than saving this URL to fetch when a post is published.

Local servers using disk storage return the file directly, without a signed redirect.
There `ResolveDownloadURL` returns a usage error; use `DownloadURL` and stream its
`Body` instead. No public link is needed for either flow.

## Working with Webhooks

```go
ctx := context.Background()
var bucketID int64 = 12345 // project/bucket ID

// Create a webhook
webhook, err := account.Webhooks().Create(ctx, bucketID, &basecamp.CreateWebhookRequest{
    PayloadURL: "https://example.com/webhook",
    Types:      []string{"Todo", "Comment"},
})

// List webhooks
webhooks, err := account.Webhooks().List(ctx, bucketID, nil)

// Delete a webhook
err = account.Webhooks().Delete(ctx, webhookID)
```

## Event Feed (experimental)

The `eventfeed` package is the account-wide event feed connector: an Action Cable
subscription for live push, plus a poll lane that catches up on entry, repairs on a
timer, and resumes after a disconnect. You consume it as one serial, deduplicated
stream of events; the connector owns reconnection, backoff, staleness detection, and
the durable position.

**Experimental.** The connector performs no HTTP API I/O of its own: every HTTP
exchange reaches the wire through a seam backed by a generated operation, and its one
direct wire act is the Action Cable dial above — the connector connects verbatim to the
URL a generated `CreateStreamTicket` call returned, which is the sanctioned non-HTTP wire
act. `eventfeed.NewLive` binds those seams to the generated `CreateStreamTicket`,
`PollEvents` and `PollInbox` operations over a `basecamp.Client` it builds for you — with
a transport guard that answers every 3xx at the wire instead of following it, so an
authenticated poll never egresses off the API origin and no `Location` reaches a log —
and `Connect` builds the connector over them. A host may still
supply its own `TicketMinter` and `PollSource`; the exported surface may still change.

```go
import (
    "context"
    "errors"
    "fmt"
    "log"

    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp/eventfeed"
)

var tokenProvider basecamp.TokenProvider
var agentPersonID int64 // the acting principal's own person id

ctx := context.Background()

live, err := eventfeed.NewLive(basecamp.DefaultConfig(), tokenProvider, "5951425", eventfeed.AccountLane)
if err != nil {
    return err
}
feed, err := live.Connect(
    eventfeed.WithFilters(eventfeed.Filters{
        Types: []string{"message.created"},
        // The loop guard for an agent that acts on what it hears: its own
        // performances excluded by id (the server's `self` literal, resolved
        // by the caller — the connector takes ids only).
        ExcludePerformers: []int64{agentPersonID},
    }),
    eventfeed.WithCheckpointStore(eventfeed.NewFileCheckpointStore("/var/lib/myapp/feed.json")),
    eventfeed.WithConsumerNamespace("myapp"),
    eventfeed.WithSignalHandler(func(sig eventfeed.Signal) eventfeed.Disposition {
        switch s := sig.(type) {
        case eventfeed.FeedGap:
            // History before this id is gone. Accept resumes at the server's
            // resume URL, having acknowledged what it skips.
            log.Printf("feed gap: history before %d is gone", s.EpochAfterID)
            return eventfeed.Accept
        case eventfeed.BufferOverflow:
            log.Printf("live buffer dropped %d events: %v", s.DroppedCount, s.DroppedIDs)
            return eventfeed.Terminate
        }
        return eventfeed.Terminate
    }),
)
if err != nil {
    return err // *eventfeed.TerminalError: a usage-coded construction error, zero wire attempts
}
defer feed.Close()

for ev, err := range feed.Events(ctx) {
    if err != nil {
        var te *eventfeed.TerminalError
        if errors.As(err, &te) {
            return fmt.Errorf("event feed terminated (%s): %w", te.Reason, te)
        }
        return err
    }
    // A feed row is a wake-up signal — enough to route, not enough to act on.
    // Refetch the recording through the canonical resource API before acting.
    handle(ev.BucketID, ev.RecordingID, ev.EventType)
}
```

Construction validates and does no I/O. The base origin must be `https://` — cleartext
`http://` is accepted only for localhost/loopback and the development hosts
(`WithDevelopmentHosts`; see "Local development on a device"), the same carve-out the
client's base URL and the connector's cable URL make — because that origin is the trust anchor every
continuation and resume URL is validated against before an authenticated poll follows
it. The checkpoint identity's text inputs (origin, account id, consumer namespace,
filter types) must be valid UTF-8, since the identity encoding is one-to-one only over
valid UTF-8. Either violation is a `ReasonUsage` construction error with zero wire
attempts.

`Events` is single-shot: consuming it twice yields one `ReasonUsage` error element.

**In-band renewal.** A server that bounds a ticket stream by its token's expiry
advertises that deadline in the socket's welcome, and the connector then renews the
stream in band about three minutes before it: a fresh ticket, minted with your
`TokenProvider`'s current token, sent over the open socket. There is nothing to
configure. A provider that refreshes at least five minutes ahead of expiry supplies the
later token a renewal needs; a failed renewal is retried once; and a socket that is not
renewed is closed by the server at its deadline, then reconnected and caught up as after
any disconnect. `Observer.StreamDeadline`, `Observer.Renewed` and `Observer.RenewFailed`
report it.

A second binding consumes the principal's **inbox** — the low-noise lane of items that
addressed the agent (mentions, assignments, subscriptions, watches, pings, boosts):
`eventfeed.NewLive(cfg, tokenProvider, "5951425", eventfeed.InboxLane)` binds the seams
to `PollInbox`, and its `Connect` builds the inbox connector (the lane is the binding's;
a `WithLane` naming the other lane is refused, never silently overridden). A host that
supplies its own seams passes `eventfeed.WithLane(eventfeed.InboxLane)` to `New` with a
`PollSource` over the inbox endpoint.
Every delivered event then carries `ev.Addressing` (the item id, the reason, when), and
the connector deduplicates and positions by that item id, since one event can address
you for several reasons. Filter it with `Filters{Reasons: ...}` (plus `Types` and
`Buckets` as narrowing); the account lane's other dimensions are refused at construction
there. The inbox serves agent principals only.
`Close` stops the feed without draining, and cancelling the context, calling `Close`, or
breaking out of the loop all end iteration with **no** error element — a clean stop, and
the feed is resumable by design.

`Close` only cancels: it can return while the run's final acts are still in flight —
including a checkpoint save, which deliberately outlives cancellation (an accepted
page's events were already delivered, and dropping the write would silently re-deliver
them). `Wait` is the quiescence point: it returns only once the run goroutine has
exited, so no save can still be in flight. Await the iterator's end — or `Wait` —
before opening a second connector over the same checkpoint store; a replacement opened
straight after `Close` can race the prior run's last save.

### Checkpointing

`FileCheckpointStore` is the built-in `CheckpointStore`: one JSON file holding every
lineage's position, keyed by the five-part checkpoint identity (origin, account,
consumer namespace, filter key, lane — the lane is empty on the account feed and `inbox`
on the inbox, since the two lanes' positions are never interchangeable and a store keyed
by four would let them overwrite each other). It writes temp-file-plus-rename at 0600, and it is safe
for concurrent use within one process but deliberately not across processes. A store
requires `WithConsumerNamespace` — two independent consumers in one account must not
share a lineage — and changing filters starts a new lineage, because positions are
filter-bound.

Only poll pages ever advance the durable position; live event ids never do. What the
connector publishes is SPEC.md §23's conjunctive save-ordering invariant, and nothing
stronger: a position is saved only after the retained events it covers have been
delivered **and** every loss condition in that window has been explicitly accepted.
Terminate — or no handler — means no save. A load failure is terminal
(`ReasonCheckpointLoad`, before any wire attempt: silently starting at the present would
skip history), while a save failure is reported through `Observer.CheckpointSaveFailed`
and the feed continues.

### Semantic signals

A semantic signal is a condition that changes what the feed can promise, and there are
exactly two: `BufferOverflow` (the live buffer dropped events, naming the exact ids) and
`FeedGap` (a 410 — history before `EpochAfterID` is gone; on the inbox lane, whose 410
carries no epoch, `EpochAfterID` is 0 and the fence is the retention window). The handler registered with
`WithSignalHandler` is invoked exactly once per signal, synchronously, on your own
execution context, and returns `Accept` or `Terminate`.

**With no handler registered, every semantic signal is terminal** — `ReasonBufferOverflow`
or `ReasonFeedGap` — so an unhandled signal cannot disappear, and a 410 never silently
auto-continues. `Accept` on a `FeedGap` resumes via the server's resume URL; `Accept` on a
`BufferOverflow` means you own the acknowledged incompleteness. The `Observer.Gap` and
`Observer.BufferOverflow` callbacks see the same conditions but are observability only:
the disposition lives exclusively in the handler.

### Terminal versus continuable

Continuable failures never reach the consumer as errors; you see them through
`Observer` callbacks if you register any. How each continues differs: a dropped socket,
a staleness expiry, and a throttled or transient mint ride the reconnect cycle
(full-jitter backoff, fresh ticket); a throttled or transient poll waits the poll-retry
timer on the same socket; a rejected position (400-position or 409) re-enters the walk
**immediately** — a replacement cursor re-polled on the same socket, with no timer and
no reconnect between.

A terminal condition ends the iteration with exactly one final `*eventfeed.TerminalError`
element carrying a `TerminalReason`: `subscription_rejected`, `protocol_fatal`,
`filter_invalid`, `authorization_failed`, `checkpoint_load`, `usage`, `buffer_overflow`,
`feed_gap`, `invalid_continuation`, `poll_failed`, `mint_failed`, or `invalid_cable_url`.
Switch on `te.Reason` rather than on message text. `errors.Unwrap` reaches the
generated error behind `mint_failed`, and behind `poll_failed` when one exists — the
connector's own poll verdicts carry none (a 200 whose page has no position is
`poll_failed` with no generated cause), so check the unwrapped error for nil.

## Pagination

List methods auto-paginate: they follow the API's `Link: rel="next"` headers and
collect every item across all pages, bounded by `Limit` when you set one.

`Page` opts out of that. A positive `Page` fetches exactly that page and disables
auto-pagination:

```go
// Page 3 only — one request, no link-following.
result, err := account.Projects().List(ctx, &basecamp.ProjectListOptions{Page: 3})
```

A positive `Limit` still trims that page, and dropping items from it counts as
truncation. The per-operation *default* limits (100 todos, and so on) do not
apply to a pinned page — asking for page 3 asks for page 3, not its first 100
items.

`Meta.Truncated` still answers "was there more": on a pinned page it is true when
a `rel="next"` Link went deliberately unfollowed, or when `Limit` discarded items.

A handful of endpoints are not paginated server-side (`Webhooks().List()`,
`MessageTypes().List()`, and the other cases each options struct calls out); they
return the whole list, and `Page` there only short-circuits auto-pagination.

All six SDKs share these semantics — one request, that page only, no
link-following. See SPEC section 8.

### Reading one page at a time

Every auto-paginating list method has a `…Page` sibling that sends exactly one
request and hands back a continuation instead of walking: `Projects().ListPage`,
`Todos().ListPage`, `Timeline().ProgressPage`, and so on. It takes the walk's
arguments plus a `continuation` string; an options struct's `Limit` is ignored,
since a page read returns the whole page:

```go
// First page: an empty continuation sends List's first request.
page, err := account.Projects().ListPage(ctx, nil, "")
if err != nil {
	return err
}
for _, p := range page.Items {
	fmt.Println(p.Name)
}

// page.Next is a plain string: store it (a job queue, a cursor column) and
// resume later, from this process or another one.
if page.HasNext() {
	next, err := account.Projects().ListPage(ctx, nil, page.Next)
	if err != nil {
		return err
	}
	if next.TotalCount != nil {
		fmt.Println(len(next.Items), "of", *next.TotalCount)
	}
}
```

`Page[T]` carries `Items` (never nil), `Next` (empty on the last page) and
`TotalCount` (nil when the server sent no `X-Total-Count`, or sent anything but a
non-negative integer). An empty continuation reads the first page, where a
positive `Page` option starts at that page. A non-empty continuation wins: the
call's filters and `Page` are ignored and the continuation's own query is used,
since it already carries the query of the walk it continues. A continuation must be an absolute URL on the client's base-URL origin, or the call
fails with a usage error before sending anything; a `Link` header pointing at
another origin fails the read, as it fails the walk.
`Timeline().PersonProgressPage` returns the person alongside a `*Page` of events.

## Error Handling

The SDK provides structured errors with codes for programmatic handling:

```go
projects, err := account.Projects().List(ctx, nil)
if err != nil {
    if apiErr, ok := err.(*basecamp.Error); ok {
        switch apiErr.Code {
        case basecamp.CodeNotFound:
            // Handle not found
        case basecamp.CodeAuth:
            // Handle authentication error
        case basecamp.CodeRateLimit:
            // Handle rate limiting (SDK retries automatically)
        case basecamp.CodeForbidden:
            // Handle permission error
        default:
            // Handle other errors
        }

        // Errors include helpful hints
        fmt.Printf("Error: %s\nHint: %s\n", apiErr.Message, apiErr.Hint)

        // Use exit codes for CLI applications
        os.Exit(apiErr.ExitCode())
    }
}
```

### Error Codes

| Code | Meaning | Exit Code |
|------|---------|-----------|
| `usage` | Invalid arguments or configuration | 1 |
| `not_found` | Resource not found | 2 |
| `auth_required` | Authentication required | 3 |
| `forbidden` | Access denied | 4 |
| `rate_limit` | Rate limited (retryable) | 5 |
| `network` | Network error (retryable) | 6 |
| `api_error` | Server error | 7 |
| `ambiguous` | Multiple matches found | 8 |
| `validation` | Validation error (400, 422) | 9 |
| `limit_exceeded` | Account limit reached (507) — never retryable | 10 |
| `cache_miss` | A cache-only read found nothing: an executor's `ErrCacheMiss`, or a 504 answering `Cache-Control: only-if-cached` — never retried | 11 |

### Validation Errors

Basecamp rejects invalid writes with a body keyed by field. The SDK folds those
messages into `Message` and keeps the raw map in `FieldErrors`, so you can drive
a form without re-parsing the message:

```go
_, err := account.Calendars().Update(ctx, calendarID, "chartreuse")
if apiErr, ok := err.(*basecamp.Error); ok && apiErr.Code == basecamp.CodeValidation {
    // Message: "color: is not a valid color"
    fmt.Println(apiErr.Message)

    for field, messages := range apiErr.FieldErrors {
        for _, message := range messages {
            fmt.Printf("  %s %s\n", field, message)
        }
    }
}
```

`FieldErrors` is `nil` for every other error shape, and its messages are the raw
ones — `Message` is capped at 500 bytes, the map is not.

## Caching

The SDK supports ETag-based caching for GET responses. **Caching is disabled by default** to avoid writing private data to disk unexpectedly.

To enable caching:

```go
cfg := basecamp.DefaultConfig()
cfg.CacheEnabled = true

// Or via environment variable:
// BASECAMP_CACHE_ENABLED=true
```

When enabled, the SDK caches GET responses using ETags:

```go
// First request fetches from API
projects, _ := account.Projects().List(ctx, nil)

// Second request uses cached data if unchanged (304 Not Modified)
projects, _ = account.Projects().List(ctx, nil)
```

An entry is keyed on the URL and every credential the request carries (`Authorization`, `Cookie`, and any header your `AuthStrategy` sets), so two identities never read each other's entries; a request carrying no credential is not cached. A call with any `RequestOptions.Header` bypasses the cache entirely. A 401, 403, 404 or 410 removes the entry. A credential added below the SDK (a `WithTransport` round-tripper, or a `WithHTTPClient` client's `Transport`, that sets a cookie) is invisible to the key: authenticate through an `AuthStrategy` instead, or give clients that authenticate differently below the SDK caches of their own.

An entry unused for 7 days is deleted. Any read that finds an entry counts as a use, so one that 304s keep revalidating stays. A client's own reads do the deleting: the first one, and one an hour after that, also spends up to about 100 ms on expired entries when there are any, so a large backlog goes over many runs. The cache has no size limit; `Cache.Clear` empties it.

## Custom HTTP Client

```go
httpClient := &http.Client{
    Timeout: 60 * time.Second,
    Transport: &http.Transport{
        MaxIdleConns: 50,
    },
}

client := basecamp.NewClient(cfg, token, basecamp.WithHTTPClient(httpClient))
```

`WithHTTPClient` is `WithTransport` and `WithTimeout` in one option: the SDK takes your client's `Transport` and `Timeout`, never sends on the client itself, and never modifies it. Its hooks, logging, any `WithTransportWrapper` and its redirect policy compose over your `Transport`, exactly as they do over `WithTransport`'s:

- `Transport` carries every API request, download hop 1 and authorization discovery (`Authorization().GetInfo`, sent to Launchpad) included. `WithTransport`, if also given, takes its place; nil means the SDK's default transport. It never follows a redirect to another origin, and never carries the signed download, since it may add a credential the SDK can't strip (an `oauth2.Transport` sets `Authorization` on everything it sends): a cross-origin redirect of an API request is refused, surfacing the 3xx as an `api_error` `*Error`, and download hop 2 goes to the signed URL on a transport the SDK builds. Both hold for `WithTransport` and a `WithTransportWrapper` too.
- `Timeout` bounds every API request unless `WithTimeout` is also given. Zero leaves the SDK's default; a negative one panics, as `WithTimeout`'s does. Downloads are never bounded by it, since you stream their body.
- `Jar` and `CheckRedirect` must be nil: `NewClient` panics with a usage error on a client that has either, rather than drop it silently. Redirects follow the SDK's own policy (SPEC §13 "Redirect Handling") alone. A cookie is a credential, and net/http adds a jar's cookies after the redirect check, where the SDK's cross-origin strip can't reach them; the ETag cache key can't see them either. Send cookie credentials through an `AuthStrategy`.

Without a transport of your own, the SDK clones `http.DefaultTransport`. A TLS client certificate configured there is presented to the Basecamp API, and to another origin when the API redirects a request there, but never to the storage host of a download's signed URL.

## Per-Call Request Options

The call's `context.Context` carries anything your transport needs to know about one call. Attach your own values with `context.WithValue` and read them in the `http.RoundTripper` you pass to `WithTransport`, from `req.Context()`. The SDK never reads them, and they reach your transport on every request the call makes: each retry, the replay after a token refresh, and each page of a list.

```go
type cachePolicyKey struct{}

type appTransport struct{ inner http.RoundTripper }

func (t appTransport) RoundTrip(req *http.Request) (*http.Response, error) {
    if policy, ok := req.Context().Value(cachePolicyKey{}).(string); ok && policy == "cache-only" {
        // answer from the app's cache
    }
    return t.inner.RoundTrip(req)
}

client := basecamp.NewClient(cfg, token, basecamp.WithTransport(appTransport{inner: http.DefaultTransport}))

ctx = context.WithValue(ctx, cachePolicyKey{}, "cache-only")
ctx = basecamp.WithRequestOptions(ctx, basecamp.RequestOptions{
    Header: http.Header{"X-Request-Tag": {"sync-42"}},
})
projects, err := client.ForAccount(accountID).Projects().List(ctx, nil)
```

`RequestOptions.Header` is sent on every request to the API. `Authorization`, `User-Agent`, `Accept` and `Content-Type` are the SDK's: naming one, or a value containing a control character other than tab, fails the call with a `usage` error before anything is sent. Any caller header (`If-None-Match` and `Accept-Language` alike) turns the ETag cache off for that request: no stored validator is sent and nothing is stored. See SPEC.md §13 "Per-Call Request Options".

`RequestOptions.CachePolicy` sets how a GET uses what is stored (SPEC.md §13 "Cache Policy and Reactive Reads"):

| Value | With the ETag cache (`WithCache`) | Without it, or under an executor |
|-------|-----------------------------------|----------------------------------|
| `CachePolicyDefault` (zero value, and any undeclared value) | Sends the stored validator; a 304 is answered from the store | No directive |
| `CachePolicyCacheOnly` | Answered from the store with nothing sent; a `cache_miss` error when nothing is stored, or when a caller header turns the store off | `Cache-Control: only-if-cached` |
| `CachePolicyNetworkOnly` | `Cache-Control: no-cache` with the stored validator; the answer is stored | `Cache-Control: no-cache` |

The directive is the SDK's, set before the caller's headers, so it does not turn the store off and a caller's own `Cache-Control` wins. It applies to GETs only: an executor is handed `CachePolicyDefault` for any other method. The read an `Edit` or `Schedules().UpdateEntry` makes before its write goes under `CachePolicyNetworkOnly` whatever the call's policy. A cache-only list walk follows the `Link` each stored page kept, refreshed by every 304. Entries live in `responses/days/`, where an older SDK version sharing the cache directory never looks. This one takes over the entries v0.41.0 and later wrote in `responses/`, and never reads what came before; an entry `Cache.Set` stored, without a URL, is a cache-only miss. The store's key needs the call's credential, so a cache-only read still runs the auth strategy, and a token provider that refreshes an expired token does so over the wire.

## Read-Your-Writes and Idempotency Keys

Against today's servers two things change on the wire: one `Idempotency-Key` header on each non-idempotent POST, which those servers ignore, and one `GetMyProfile` after a create fails ambiguously on a client that has had no 2xx yet. No create is ever resent, and every error maps as it did (a create's network failure now arrives as a `*basecamp.Error`, below). The rest of this section describes what the SDK does once a server takes part. See SPEC.md §13 "Read-Your-Writes Tokens" and "Idempotency Keys".

**Read-your-writes.** A server that can serve a read from a replica behind your last write answers that write with a `Fresh-After` token. The client keeps each such token for 15 seconds (at most 4, shared by every `AccountClient` it hands out) and sends the live ones on its GETs to the API as `Fresh-After`, with `Cache-Control: no-cache` unless the call sets its own `Cache-Control`. Writes, cache-only reads and requests off the API origin carry none. A read the server answers `Freshness: stale` is returned to you but never stored in the ETag cache.

`RequestOptions.Freshness` sets how one call's reads use the tokens:

| Value | Effect |
|-------|--------|
| `FreshnessAutomatic` (zero value, and any undeclared value) | Send the live tokens; return whatever comes back |
| `FreshnessRequire` | Send them, and fail a successful read the server did not answer `Freshness: fresh` with `*basecamp.NotConfirmedError` (its `Freshness` and `HTTPStatus` say what came back). A list fails on the first page not confirmed. Error statuses still surface as themselves |
| `FreshnessOmit` | Send no token |

```go
ctx = basecamp.WithRequestOptions(ctx, basecamp.RequestOptions{Freshness: basecamp.FreshnessRequire})
project, err := account.Projects().Get(ctx, projectID)
var nc *basecamp.NotConfirmedError
if errors.As(err, &nc) {
    // The server could not confirm this read reflects your writes yet.
}
```

`client.FreshAfter()` (and `AccountClient.FreshAfter()`, the same jar) is the handle: `Tokens()` returns the live tokens oldest first, `Absorb(token)` adds one received elsewhere (another process, a push), and `Clear()` drops them all. `Absorb` refuses a value outside the token grammar with a `usage` error.

**Idempotency keys.** Every call of a non-idempotent POST operation carries an `Idempotency-Key`. Unless you pass one, the SDK mints it immediately before the call's first send: a quoted lowercase UUIDv7, whose first 48 bits are the time it was minted, once per call, so a retry or the replay after a token refresh sends the same key. A server refuses a key older than its window without running it, so a key it has forgotten never creates again; the window is the server's, and the SDK holds no number for it.

To resend a create after a restart (an outbox), mint your own UUIDv7 at the write's first send, persist it with the pending record, and pass it as a caller header on every send. It is sent exactly as given, bare or quoted, and the SDK neither adds nor strips quotes:

```go
ctx = basecamp.WithRequestOptions(ctx, basecamp.RequestOptions{
    Header: http.Header{"Idempotency-Key": {pending.Key}},
})
```

Only a key no header can carry fails the call with a `usage` error before anything is sent: an empty one, one over 257 characters, or one with a character outside printable ASCII (0x20 to 0x7E).

**When a create is resent.** A client (and every `AccountClient` it hands out) knows one of three things about its API origin: unknown, where it starts; honoured, once any response from the API origin carries `Idempotency-Key-Honored: ?1`, whatever its status; not honoured, once a 2xx from it lacks that header. Nothing else changes it, and nothing persists it. While the origin is honoured, read at each retry decision, a create retries under its operation's declared retry policy: its retry statuses, network errors, and a 409 whose error body's `code` is `idempotency_in_progress` (the first attempt is still running), honouring `Retry-After`. Any other 409 is final. Under an executor a create built while the origin is honoured arrives with `ExecutorRequest.Idempotent` set and its `RetryPolicy` filled in; resend it with the same key. Only then does net/http's own resend of a keyed request after a reused connection fails stay on: on any other origin the SDK takes the request's `GetBody` away, and sends a bodiless create's key under the lowercase name `idempotency-key`, which net/http's resend does not read (`ExecutorRequest.NewHTTPRequest` does both for a request that is not `Idempotent`), so a create is sent once.

A create that fails ambiguously (its response lost once the request may have been sent) while the origin is unknown, and that has an attempt left, sends one `GetMyProfile` on the same account, carrying no `Fresh-After` and none of the call's headers, once per call; only its headers count. If it shows the origin honours keys, the create retries under the same key, the failed attempt counted; otherwise the create's own error comes back unchanged. There is no probe under an app executor, whose retries are its own, nor after any status, a 500, 502 or 504 included: a status is the server's answer, and sends no probe.

**Refusals and the key on errors.** The SDK reads the error body's `code`:

| Status, `code` | Result |
|----------------|--------|
| 409 `idempotency_in_progress` | retried, as above |
| 409 `idempotency_outcome_unknown`, 409 `idempotency_unreplayable`, 410 `idempotency_key_expired` | `*basecamp.Error` with `Code` `basecamp.CodeOutcomeUnknown` (`outcome_unknown`), its `HTTPStatus`, never retryable, exit code 7: the create may or may not have happened |
| 400 `idempotency_unsupported` | for a key the SDK minted, the request is sent once more without it (never retried itself, and handed to an executor too); a key you passed fails as any 400 |

Every error a keyed create fails with that the SDK maps (an outcome-unknown refusal, a status, a network error, retries exhausted) carries the key it sent in `Error.IdempotencyKey`, empty on every other request's error. Check whether the create happened, or resend it under that key within the server's window. A create's network failure is therefore a `*basecamp.Error` with `Code` `network`, the transport's error its `Cause` (`errors.As` still finds a `*url.Error`). An error your executor returns passes through as itself, without the key.

## Bring your own executor

An app with a network runtime of its own (token refresh and replay, a retry policy per method, a disk cache, several signed-in identities) should not sit *below* the SDK as a `WithTransport` round-tripper: the SDK's own retry, auth and cache loop runs above a transport, so retries multiply, a 401 is answered before the app can replay it, and a cache-only miss looks like a retryable 504. Give the client an `Executor` instead. The SDK still builds each request, validates your headers, fires the hooks, follows pagination and maps every response to a `*basecamp.Error`; the executor decides how to send it.

Recipe:

1. Implement `basecamp.Executor`: `Execute(ctx, *basecamp.ExecutorRequest) (*http.Response, error)`. The request carries the method, absolute URL, headers (no `Authorization`: you authenticate), the body, whether a resend is safe (`Idempotent`), the operation's own retry policy (`RetryPolicy`: `MaxAttempts`, 1 when a resend is unsafe, `RetryOn`, `BaseDelay`, `Backoff`), the operation (`Operation`, `OperationID`) and the call's `RequestOptions`; your own per-call values ride `ctx`.
2. Treat `Header` as the complete set: set each header on the outgoing request, replacing anything your stack would add under the same name, never appending. `Accept` and `Content-Type` must go out once and unchanged. `User-Agent` must go out once, but may be your app's own; append the SDK's token to it (`ExampleApp/5.1 basecamp-sdk-go/x.y`) so the API can still tell which SDK sent the request. An interceptor that adds a second `User-Agent` or `Accept` doubles the header, and the conformance suite fails it. Add headers of your own (`Authorization`) freely.
3. Return the final response whatever its status, which is an integer from 200 to 599: a 1xx (an interim response your stack should consume) or a number outside 100 to 599 fails the call with a `usage` error naming it. Return `basecamp.ErrCacheMiss` for a cache-only request you hold nothing for, `basecamp.ErrExecutorTimeout` when you gave up waiting, and `ctx.Err()` when cancelled. Any other error you return is yours and reaches the caller, and `OnRequestEnd`, unchanged: the same instance, not wrapped as a `network` error, so `errors.As` for your own type still works. A `*basecamp.Error` you return (a wrapped `NewDefaultExecutor`'s, whose transport failures are `network` errors) passes as itself. Download hop 1 is the exception: any other error there surfaces as the fixed `network` error, since a transport's error renders the signed URL. Follow a GET's or HEAD's redirects as you like, but never a write's: a 3xx answering a POST, PUT, PATCH or DELETE comes back as that 3xx, with nothing sent to its `Location` (a `CheckRedirect` that returns `http.ErrUseLastResponse` when `via[0].Method` is neither GET nor HEAD).
4. Build the client with `basecamp.WithExecutor(e)`. It needs no token provider, and refuses `WithTransport`, `WithHTTPClient`, `WithTransportWrapper`, `WithCache` and `Config.CacheEnabled`, which belong to the default stack.
5. If you cache responses, honour `Cache-Control: no-cache` by going to the origin. The read a write makes first (`Todos`, `Todolists` and `Documents` `Edit`, `Schedules` `EditEntry` and `UpdateEntry`) always sends it, replacing the caller's `Cache-Control`, so a cached body is never written back over someone else's change and a recurring entry is never missed. Its other headers and the write are the caller's; read-only calls keep the caller's `Cache-Control`. Store only what the origin sent for a URL: a redirect as the 3xx it was (the SDK reads its `Location`) or the response it led to, never the 3xx's empty body kept as a 200, which a download hands the caller as the file. A read answered 500 to 599 leaves a stored entry alone, neither replaced nor removed, so the next cache-only read answers as it did before the error. Treat a GET carrying `Fresh-After` as networkOnly whatever its policy: never answer it from the store, but send it the validators you would send for its URL and store its 2xx as any other (never one answered `Freshness: stale`). Never store `Freshness` or `Fresh-After`, and answer a 304 with the 304's own, never a stored one's.
6. Run the conformance suite against your executor in your own tests: `executortest.Run(t, e)`. Each case has a budget, 60 s by default (`executortest.DefaultCaseTimeout`), covering every call it makes and every wait between your executor's own resends; a retry policy that waits longer should shorten its backoff for the run (keep the retry rule, shorten the wait), or run `executortest.RunWith(t, e, executortest.WithCaseTimeout(d))`.

```go
type appExecutor struct {
    http   *http.Client           // your runtime: auth, retries, cache
    tokens func(ctx context.Context) (string, error)
}

func (a appExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
    hreq, err := req.NewHTTPRequest(ctx) // body opened (with progress), GetBody set
    if err != nil {
        return nil, err
    }
    token, err := a.tokens(ctx)
    if err != nil {
        return nil, err
    }
    hreq.Header.Set("Authorization", "Bearer "+token)
    // req.RetryPolicy is the SDK's own policy for this operation, should you
    // want to honour it; req.Idempotent says whether any resend is safe.
    return a.http.Do(hreq)
}

client := basecamp.NewClient(cfg, nil, basecamp.WithExecutor(appExecutor{http: myClient, tokens: myTokens}))
```

Under an executor each call, and each page of a list, is exactly one `Execute`: the SDK never retries (a 429, 503, network error or 401 is answered once), never refreshes a token, never touches its ETag cache, and follows no redirect itself. Request hooks fire once per `Execute` with attempt 1, and `OnRetry` never fires. Download hop 1 goes through the executor; if it returns the redirect, the SDK fetches the signed URL itself without credentials. `NewDefaultExecutor`, wrapped or not, never follows that redirect: it knows hop 1 by a mark the SDK sets on the `ExecutorRequest`, which survives a fresh context or a copy of the request, and otherwise by its `Operation` (`Account`/`DownloadURL`, `Account`/`ResolveDownloadURL` or `Uploads`/`Download`) with no `OperationID`. OAuth endpoints never go through it.

To keep the SDK's policy and add to it (logging, routing some operations elsewhere), wrap `basecamp.NewDefaultExecutor(cfg, tokenProvider, opts...)`, which is the SDK's auth, 401 refresh-and-replay, retry and ETag cache as an `Executor`. It retries by the request's `RetryPolicy`, all of it (`RetryOn`, `MaxAttempts`, `BaseDelay`, `Backoff`), so a wrapper can narrow or cap retries by editing it before delegating. The SDK fills that policy from the operation's declared one under the calling client's `WithMaxRetries` and `WithBaseDelay` (§14's set on download hop 1); a request you build by hand with a zero policy runs on the default executor's own options.

Large uploads stream: `Attachments().CreateFromBody` and `Campfires().CreateUploadFromBody` take a `*basecamp.RequestBody` from `FileBody`, `StreamBody` (a factory reopened for every send) or `BytesBody`, with an optional `OnProgress(sent, total)`.

Upload progress is a declared capability. `OnProgress` fires on the default stack and under `NewDefaultExecutor` (whose body reader reports as `net/http` reads it). An app executor declares it by implementing `basecamp.UploadProgressReporter` (`SupportsUploadProgress() bool`); one that doesn't declares none, and the conformance suite checks progress only when it is declared. The SDK never depends on `OnProgress` firing: check `client.SupportsUploadProgress()` and show an indeterminate state when it is false. If you send through `req.NewHTTPRequest`, progress is reported for you and you can declare it.

```go
body, err := basecamp.FileBody("video/mp4", "/path/to/clip.mp4")
if err != nil { return err }
body.OnProgress = func(sent, total int64) { fmt.Printf("%d/%d\n", sent, total) }
att, err := account.Attachments().CreateFromBody(ctx, "clip.mp4", body)
```

See SPEC.md §13 "Request Executor".

## Observability

The SDK provides a hooks interface for observability at two levels:

- **Operation-level**: Semantic SDK operations like `Todos.Complete`, `Projects.List`
- **Request-level**: HTTP requests including retries, caching, and timing

### Debug Logging with SlogHooks

For debugging or verbose CLI modes, use `SlogHooks` to log all SDK activity:

```go
import (
    "log/slog"
    "os"
    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
)

// Create a debug logger
logger := slog.New(slog.NewTextHandler(os.Stderr, &slog.HandlerOptions{
    Level: slog.LevelDebug,
}))

// Enable observability hooks
hooks := basecamp.NewSlogHooks(logger)
client := basecamp.NewClient(cfg, token, basecamp.WithHooks(hooks))
```

Output:
```
level=DEBUG msg="basecamp operation start" service=Todos operation=Complete resource_type=todo is_mutation=true
level=DEBUG msg="basecamp request start" method=POST url=https://3.basecampapi.com/*/todos/*/completion.json attempt=1
level=DEBUG msg="basecamp request complete" method=POST url=... duration=145ms status=204 from_cache=false
level=DEBUG msg="basecamp operation complete" service=Todos operation=Complete duration=147ms
```

A URL prints as its route: a path segment that isn't a literal of some API
route prints as `*`, and the query is dropped. A failure logs the error's type
(`error_type`), and its kind, code and status where it has them, never its text.
A hook of your own receives the URL and the error unchanged.

### OpenTelemetry Integration

For distributed tracing and metrics with OTel:

```go
import (
    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
    basecampotel "github.com/basecamp/basecamp-sdk/go/pkg/basecamp/otel"
)

// Uses global TracerProvider/MeterProvider by default
hooks := basecampotel.NewHooks()

// Or with custom providers
hooks = basecampotel.NewHooks(
    basecampotel.WithTracerProvider(tp),
    basecampotel.WithMeterProvider(mp),
)

client := basecamp.NewClient(cfg, token, basecamp.WithHooks(hooks))
```

Creates spans like:
- `Todos.Complete` (operation span)
  - `basecamp.request` (HTTP span, child of operation)

Spans record a request URL as its route (`basecamp.url`, with each path segment
that isn't a literal of some API route as `*`, and no query), and a failure as
its type (`error.type`), and its kind, code and status where the SDK knows
them, never the error's text. A hook of your own receives the URL and the error
unchanged.

### Prometheus Metrics

For Prometheus-style metrics:

```go
import (
    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
    basecampprom "github.com/basecamp/basecamp-sdk/go/pkg/basecamp/prometheus"
    "github.com/prometheus/client_golang/prometheus"
)

hooks := basecampprom.NewHooks(prometheus.DefaultRegisterer)
client := basecamp.NewClient(cfg, token, basecamp.WithHooks(hooks))
```

Exposes metrics:
| Metric | Type | Labels |
|--------|------|--------|
| `basecamp_operation_duration_seconds` | Histogram | `operation` |
| `basecamp_operations_total` | Counter | `operation`, `status` |
| `basecamp_http_requests_total` | Counter | `http_method`, `status_code` |
| `basecamp_retries_total` | Counter | `http_method` |
| `basecamp_cache_operations_total` | Counter | `result` |
| `basecamp_errors_total` | Counter | `http_method`, `type` |

### Combining Multiple Backends

Use `NewChainHooks` to send telemetry to multiple backends:

```go
import (
    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
    basecampotel "github.com/basecamp/basecamp-sdk/go/pkg/basecamp/otel"
    basecampprom "github.com/basecamp/basecamp-sdk/go/pkg/basecamp/prometheus"
    "github.com/prometheus/client_golang/prometheus"
)

otelHooks := basecampotel.NewHooks()
promHooks := basecampprom.NewHooks(prometheus.DefaultRegisterer)

client := basecamp.NewClient(cfg, token,
    basecamp.WithHooks(basecamp.NewChainHooks(otelHooks, promHooks)),
)
```

### Custom Hooks

Implement the `Hooks` interface for custom behavior. Embed `NoopHooks` to only override what you need:

```go
type AlertingHooks struct {
    basecamp.NoopHooks
}

func (h *AlertingHooks) OnRetry(ctx context.Context, info basecamp.RequestInfo, attempt int, err error) {
    if attempt >= 3 {
        alertOncall(fmt.Sprintf("Basecamp API struggling: %s %s attempt %d", info.Method, info.URL, attempt))
    }
}

hooks := &AlertingHooks{}
client := basecamp.NewClient(cfg, token, basecamp.WithHooks(hooks))
```

### Zero Overhead When Disabled

By default, the SDK uses `NoopHooks` which compiles to nothing—no overhead when observability isn't needed.

## Logging

Enable HTTP-level debug logging with a custom `slog` logger:

```go
logger := slog.New(slog.NewTextHandler(os.Stderr, &slog.HandlerOptions{
    Level: slog.LevelDebug,
}))

client := basecamp.NewClient(cfg, token, basecamp.WithLogger(logger))
```

For semantic operation logging (recommended), use `SlogHooks` instead—see [Observability](#observability) above.

## License

MIT
