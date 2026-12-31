# Basecamp SDK — Natural Language Specification

## §0. Preamble

### Audience

This document is a complete, implementation-grade specification for building a Basecamp API SDK in any programming language. The primary audience is coding agents and developers who need to implement a new language SDK.

### Existing SDKs as Exemplars

Seven shipping SDKs live alongside this spec in the same repository: Go, Ruby, Python, TypeScript, Kotlin, Swift, and Rust. Use them as reference implementations when the spec leaves room for interpretation. TypeScript (`typescript/src/client.ts`) is the most complete single-file reference for auth, retry, pagination, and caching. Ruby (`ruby/lib/basecamp/http.rb`) has the most explicit pagination variants. Go (`go/pkg/basecamp/`) demonstrates the hand-written service wrapper pattern. Rust (`rust/basecamp-sdk/src/http/`) is the reference for the generated per-operation retry tuple driving a typed runtime. When in doubt, read the code — the spec prescribes the contract, the SDKs show how it's been realized.

### Input Artifacts

| Artifact | Path | Role |
|----------|------|------|
| `openapi.json` | repo root | API surface: operations, paths, parameters, response schemas, tags |
| `behavior-model.json` | repo root | Operation metadata: retry config, idempotency flags |
| `conformance/schema.json` | `conformance/` | Test assertion type definitions |
| `conformance/tests/*.json` | `conformance/tests/` | Behavioral truth — 9 test categories |
| `spec/` directory | `spec/` | Smithy model source (generates `openapi.json` and `behavior-model.json`) |

### Notation Conventions

- **RECORD** — a data structure with named fields and types. Language adaptation: struct, class, data class, record, etc.
- **INTERFACE** — a contract with method signatures. Language adaptation: interface, protocol, trait, abstract class, etc.
- **Algorithms** — numbered steps executed sequentially. Step references use `→` for return and `⊥` for abort/throw.
- **Verification tags** — every behavioral requirement is tagged:
  - `[conformance]` — verified by conformance test suite
  - `[static]` — verified by static analysis, build checks, or code generation
  - `[manual]` — requires human review

### Source-of-Truth Precedence

When artifacts conflict, this precedence governs:

1. **Conformance tests** — behavioral truth. If a test asserts a behavior, the spec matches it.
2. **Shipping SDK code** (consensus of Go, Ruby, Python, TypeScript, Kotlin, Swift, Rust) — implementation truth. When 4+ SDKs agree, that's the contract.
3. **`behavior-model.json`** — machine-readable metadata. Descriptive of retry/idempotency semantics, but the retry block alone does not activate retry for POST (see §7).
4. **`rubric-audit.json`** — audit snapshot. Known to drift (e.g., 3C.3 claims 1024 chars; all seven SDKs use 500). Trust code over audit.
5. **RUBRIC.md** — evaluation framework (external governance reference in the `basecamp/sdk` repo, not this repo). Defines criteria, not implementations. Referenced by criteria IDs (e.g., 2A.3, 3C.1) but not as an input artifact — this spec is self-contained.

`[CONFLICT]` annotations appear inline where sources disagree, with resolution rationale.

---

## §1. Architecture Overview

### Component Responsibilities

| Component | Responsibility |
|-----------|---------------|
| **Config** | Holds validated configuration: base URL, timeouts, retry params, pagination caps. May support env-var override (see §2). |
| **Client** | Top-level entry point. Enforces exactly-one-of auth. Owns account-independent services (authorization). |
| **AccountClient** | Account-scoped facade. Prepends `/{accountId}` to paths. Owns all `59` account-scoped services. <!-- @service-count --> |
| **Services** | One class per API resource group. Generated from OpenAPI tags. Methods map to operations. |
| **BaseService** | Abstract base for generated services. Provides request execution, error mapping, pagination following, hooks integration. |
| **HTTP Transport** | Executes HTTP requests. Applies auth headers, User-Agent, Content-Type. Implements retry, caching. |
| **Errors** | Structured error hierarchy. Maps HTTP statuses to typed error codes with exit codes. |
| **Security** | HTTPS enforcement, body size limits, message truncation, header redaction, same-origin validation, credential-bearing values never rendered. |

### Two-Tier Topology

```
Client
├── authorization (service — no account context)
└── forAccount(accountId) → AccountClient
    ├── projects (service)
    ├── todos (service)
    ├── ... (every other account-scoped service)
    └── HTTP Transport
        ├── Auth Middleware
        ├── Retry Middleware
        ├── Cache Middleware (opt-in)
        └── Hooks Middleware (opt-in)
```

### Dependency Invariant `[static]`

Generated code depends only on `BaseService` + schema types. `BaseService` may wrap a raw HTTP client or an account-scoped facade (e.g., Swift and Ruby services are initialized with an `AccountClient` reference), but the generated service code itself does not import or depend on the top-level `Client` constructor.

---

## §2. Configuration

### Config RECORD

```
RECORD Config
  base_url        : String    = "https://3.basecampapi.com"
  timeout         : Duration  = 30s
  max_pages       : Integer   = 10000
  -- Retry/backoff fields below are optional. Exposure varies:
  -- Ruby and Go expose all three. Kotlin exposes max_retries and
  -- base_delay but hard-codes jitter (MAX_JITTER_MS = 100).
  -- TypeScript uses per-operation metadata from a generated
  -- metadata.json (derived from OpenAPI x-basecamp-* extensions).
  -- Swift uses per-operation metadata from behavior-model.json.
  -- New implementations may omit these from the public config
  -- and use the per-operation metadata defaults directly.
  max_retries     : Integer   = 3       -- optional config field
  base_delay      : Duration  = 1000ms  -- optional config field
  max_jitter      : Duration  = 100ms   -- optional config field (Kotlin hard-codes this)
END
```

**Go Config divergence:** Go splits this across two structs — `Config` (base URL, project/todolist IDs, cache settings) and `HTTPOptions` (timeout, retry params, redirect policy, TLS config). The spec's single `Config` RECORD is the canonical shape; Go's split is a language adaptation.

**Naming note:** `max_retries` means total attempts (including the initial request), not the number of retries after the first attempt. With `max_retries = 3`, the transport makes at most 3 attempts total (1 initial + 2 retries). This name is inherited from the shipping Ruby SDK; the behavior-model.json uses `retry.max` with identical semantics.

**Per-operation retry ceiling.** Each operation carries a per-op `retry.max` in behavior-model.json (205 ops at `3`, 45 at `2`). **TypeScript and Swift** drive their retry loops directly from this per-op value, which is unambiguous there because neither exposes a numeric client-wide cap — only an on/off (`enableRetry`). Generated Go, Python, Kotlin (`BasecampConfig.maxRetries`), and Ruby's governed GET path (`config.max_retries`) expose a numeric client cap *and* honor the per-op value as a **ceiling**: `effective_attempts = min(client_cap, op_max)`. The ceiling can only reduce attempts below the client cap, never raise them, so a client that lowered its cap (e.g. to `1` to disable retries) is still honored. In every SDK exposing a numeric cap the cap is floored at one attempt before the ceiling applies (`min(max(1, cap), op_max)`, an absent `op_max` meaning no ceiling), so a cap of `0` yields a single attempt rather than none whether or not the operation declares a retry block — Ruby's ungoverned path and hand-written Go's GET and download loops included. Because every op's `max` is ≤ the default cap of `3`, a default or raised client makes exactly the per-op number of attempts in every capped SDK — matching TS/Swift. Observable changes from the former client-wide behavior, by client configuration:

- **Default client (`max_retries = 3`):** only the **11 idempotent `max:2` operations** (account/gauge/preference writes plus two subscription-style POSTs: `UpdateAccountName`, `UpdateAccountLogo`, `RemoveAccountLogo`, `UpdateMyPreferences`, `DisableOutOfOffice`, `MarkAsRead`, `ToggleGauge`, `UpdateGaugeNeedle`, `DestroyGaugeNeedle`, `Subscribe`, `EnableCardColumnOnHold`) change — they now retry at most twice instead of three times. The other 197 retry-eligible ops are unaffected (`min(3, 3) = 3`).
- **Client that raised its cap above 3:** **all 208 retry-eligible operations** are now clamped to their per-op `max` (197 to `3`, 11 to `2`) instead of retrying up to the raised cap. This is the intended meaning of a per-op ceiling and brings Go/Python into line with TS/Swift/Kotlin, which never retry beyond the per-op `max`. Go, Python, Kotlin, Rust, and Ruby's governed path all equally honor a caller who wants *fewer* attempts than the operation declares.
- **Client that lowered its cap to `1`:** unchanged — the cap still wins (`min(cap, op_max) = cap`). A cap of `0` is coerced to one attempt on every path, governed or not (§2 validation algorithm step 4). Go, Python, and Ruby's governed GET path consume `max` **and** `retry_on` (the declared status gate); only the emitted `base_delay_ms`/`backoff` remain inert per-op metadata for them (retained for parity — see `scripts/check-retry-metadata-parity.py`). Ruby remains GET-only: mutations never retry there, so per-op metadata governs only its reads.

**Recommended default:** A connect timeout of 10 seconds is recommended but not a required config field. Only Ruby exposes this (Faraday `open_timeout = 10`); other SDKs use their HTTP library's default.

### Environment Variable Mapping (optional convention)

These environment variables are implemented in the Ruby SDK and recommended for new implementations. Go also loads environment overrides via `Config.LoadConfigFromEnv()` (supports `BASECAMP_BASE_URL`, `BASECAMP_PROJECT_ID`, `BASECAMP_TODOLIST_ID`, `BASECAMP_CACHE_DIR`, `BASECAMP_CACHE_ENABLED`). TypeScript and Kotlin do not currently load config from environment variables.

| Variable | Config field | Parse |
|----------|-------------|-------|
| `BASECAMP_BASE_URL` | `base_url` | string, strip trailing `/` |
| `BASECAMP_TIMEOUT` | `timeout` | integer seconds |
| `BASECAMP_MAX_RETRIES` | `max_retries` | integer |

### Validation Algorithm

All validation errors are `BasecampError(code: "usage")` (see §6 error taxonomy).

1. Parse `base_url`. → `⊥ BasecampError(code: "usage")` if malformed.
2. If `base_url` is not the default (`https://3.basecampapi.com`), not localhost, and not on a configured development host (§9), enforce HTTPS. → `⊥ BasecampError(code: "usage", message: "base URL must use HTTPS")` if scheme ≠ `https`.
3. Validate `timeout > 0`. → `⊥ BasecampError(code: "usage")` otherwise.
4. Validate `max_retries ≥ 0`. → `⊥ BasecampError(code: "usage")` otherwise. `max_retries` is total attempts including the initial request, so a **negative** cap is the configuration error; **`0` is legal and means "no retries — exactly one attempt"** `[conformance]`. Every SDK exposing a numeric cap floors it at one attempt on **every** path, governed or ungoverned: whether a request reaches the wire does not depend on whether the operation carries a declared retry block. A declared operation ceiling still clamps the floored cap downward (§2 per-operation retry ceiling).

   Read literally, "total attempts" makes `0` a request to send nothing, which is why this step said `⊥` until #718. That reading lost: `0` is the spelling users reach for to mean "don't retry", four of the five numeric implementations already accepted and floored it, and §14's attempt-budget table already blessed "a zero cap" as yielding exactly one hop-1 attempt — so the `⊥` contradicted this document rather than any SDK but one. The name is the thing that is wrong (it is inherited from the shipping Ruby SDK; see the naming note in §2), and the remedy is to document the name, not to reject the value.

   All five numeric implementations already agree on the boundary; only how they spell the rejection is idiomatic, and none of that changes. Generated Go returns a plain `error` from `WithRetryConfig`/`doWithRetry`; Python's `Config` raises `ValueError("max_retries must be non-negative")`; Ruby's `Config#validate!` raises `ArgumentError("max_retries must be non-negative")`, its `is_a?(Integer)` test also excluding `true`/`false`; Kotlin's builder uses `require(maxRetries >= 0)`; hand-written Go panics, as it does for every config failure (§3 step 5). That Ruby and Python had both settled on the words "must be non-negative" is the clearest evidence that `≥ 0` was the de-facto contract this step now states.

   **TypeScript and Swift expose no numeric cap at all**, only `enable_retry`, and that is deliberate rather than an omission. Their loops are driven by the per-operation `retry.max` ceiling (§2), so a client-wide number could only ever *lower* the budget, and the only lowering callers actually want is "off" — which `enable_retry: false` already spells, yielding the same one attempt this step licenses `0` to mean. Adding a numeric knob to two SDKs to express something they can already express would be new public API for no new capability. `max_retries: 0` and `enable_retry: false` are therefore the same contract in different spellings, and a conformance case pinning a zero cap maps to the latter in those two runners.
5. Validate `max_pages > 0`. → `⊥ BasecampError(code: "usage")` otherwise. Each SDK raises its own idiomatic configuration error rather than a literal `BasecampError`: Ruby `ArgumentError`, Python `ValueError`, Kotlin `IllegalArgumentException` (via `require`), TypeScript `BasecampError("usage")`. **Divergence:** Go and Swift are the two that are *not* recoverable, each for the same structural reason — the constructor that receives the cap has no way to report a failure. Go's `NewClient` has no error return, and panics `"basecamp: max pages must be positive"`; that is not special to this check, being how it reports every config failure (§3 step 5). Swift's `BasecampConfig.init` is public and non-throwing, so it uses `precondition`, which traps. The low-level generated Go client carries no `MaxPages` at all, so the hand-written `pkg/basecamp` client is the only Go path that validates a cap. Neither is a new failure mode, only an earlier and more legible one: Swift's `BaseService` pagination loops are `for _ in 1..<maxPages`, and Swift already trapped forming that range when `maxPages <= 0`, but only after page 1 had been fetched, and reporting a `Range` violation rather than a configuration mistake; Go's loops are bounded by `page <= MaxPages`, which a non-positive cap makes vacuous — the all-pages walk returned an empty result and the continuation walk returned only the page it had already been handed, each flagged by nothing louder than a `pagination capped` log line. **TypeScript is the only one that must also reject non-integers and unsafe integers**, because its `maxPages` is a `number` rather than an integer type. Its predicate is `Number.isSafeInteger(n) && n > 0`. `Infinity` makes the bound unreachable so pagination never stops; a fractional cap overruns by one page; and `Number.isInteger` is *not* sufficient, because it returns `true` for `Number.MAX_VALUE` and everything else above `2 ** 53`, where the page counter stops advancing — `page++` on `2 ** 53` yields `2 ** 53` again — so a bound like `2 ** 53 + 2` is never reached. `2 ** 53` itself does terminate, being arrived at from `2 ** 53 - 1`; rejecting it too is deliberately conservative, `MAX_SAFE_INTEGER` being the edge of the guarantee that the counter can reach the bound at all. **Python needs the same check for a different reason**: its `int` annotation is not enforced at runtime, so `Config(max_pages=float("inf"))` and `max_pages=2.5` are both accepted by a bare `<= 0` test, and `page < max_pages` then never terminates. It validates with `isinstance(self.max_pages, int)` alongside the sign, and excludes `bool` explicitly: `bool` subclasses `int`, so `max_pages=True` otherwise passes and yields a cap of `True`, which both `range(1, cap + 1)` and `page < cap` read as 1 — silently returning the first page as the whole collection. (`False` is refused either way, by being `0`.) Its `max_retries` check excludes `bool` for the same reason. Only Go, Kotlin, Swift and Rust get the integer guarantee from their compilers; Ruby buys it back with `is_a?(Integer)`, which also excludes `true`/`false`. In all six the check belongs at **every** construction path that accepts a cap, not only the client factory: TypeScript exports `BaseService` and its generated subclasses, so a directly-constructed service is a second door to the same loop. And construction-path validation holds only while the stored cap cannot be *replaced* afterward: Go, Kotlin, Swift, Python and Rust store it immutably (an unexported options copy, `val`, `let`, a frozen dataclass, and a builder-consumed config behind an `Arc` respectively), TypeScript holds it in a native `#`-private field the pagination loops read directly — its compile-time `readonly` was assignable through a cast — and Ruby, whose `Config` stays deliberately mutable, validates in the `max_pages=` writer that `Http` re-reads at every page boundary. Those doors must further agree on what *absence* means, or they disagree about exactly one value. An absent cap is `undefined` **or** `null`, and both fall through to the default: TypeScript's client factory and `BaseService` each end in `maxPages ?? DEFAULT_MAX_PAGES`, so each guards `!= null` rather than `!== undefined`. A guard stricter than the `??` beside it would reject a value that the very same constructor goes on to treat as absent. The two standalone helpers, `fetchAllPages` and `paginateAll`, are the deliberate exception and validate unconditionally: their `maxPages: number = DEFAULT_MAX_PAGES` default *parameter* fires only on `undefined`, so an explicit `null` cannot reach a default there and must be rejected rather than silently become one.
6. Normalize `base_url`: strip trailing `/`.

---

## §3. Client Architecture

### Client Construction Algorithm

1. Accept auth options: exactly one of `access_token` (string or provider) or `auth` (AuthStrategy). **Go divergence:** Go takes a single `TokenProvider` interface directly rather than offering dual `access_token`/`auth` options; the exactly-one-of guard is a TS/Ruby/Kotlin/Swift pattern.
2. If both provided → `⊥ BasecampError(code: "usage", message: "Provide either auth or access_token, not both")`. `[static]`
3. If neither provided → `⊥ BasecampError(code: "usage", message: "Either auth or access_token is required")`. `[static]`
4. If `access_token` provided, wrap in `BearerAuth` strategy.
5. Validate config (§2 validation algorithm). **Go divergence:** Go's `NewClient` panics on validation failure rather than returning a `BasecampError`; all other SDKs return/throw a structured error.
6. Initialize HTTP transport with auth strategy, config, and optional hooks.
7. Expose `forAccount(accountId)` method that returns an `AccountClient`.

### AccountClient INTERFACE

```
INTERFACE AccountClient
  account_id  : String
  get(path, params)     → Response
  post(path, body)      → Response
  put(path, body)       → Response
  delete(path)          → Response
  paginate(path, params) → ListResult<Item> | Iterator<Item>  -- language adaptation (see §8)
  download_url(url)     → DownloadResult
END
```

### Service Placement Rule

- `authorization` → on Client (no account context; calls Launchpad endpoints)
- All other services → on AccountClient (account-scoped)

**TypeScript divergence:** TypeScript embeds `accountId` in the base URL (`https://3.basecampapi.com/{accountId}`) and exposes all services on a single flat `BasecampClient` — no separate `AccountClient`. The path construction still prepends `/{accountId}`, but it happens at client creation rather than per-request. This is a valid language adaptation.

### Account Path Construction `[conformance]`

Every account-scoped request prepends `/{accountId}` to the path:

```
FUNCTION buildURL(base_url, account_id, path) → String
  -- Internal to the HTTP transport layer. Callers (service methods) pass
  -- relative paths; only the transport passes absolute URLs (e.g., pagination
  -- follow-up URLs). This is not a public API surface.
  1. If path starts with "https://":
     a. If NOT isSameOrigin(path, base_url) → ⊥ BasecampError(code: "usage", message: "absolute URL must be same-origin as base_url").
     b. → return path unchanged.
  2. If path starts with "http://":
     a. If it is a localhost URL or on a configured development host (see §9) AND isSameOrigin(path, base_url) → return path unchanged.
     b. Else → ⊥ BasecampError(code: "usage", message: "URL must use HTTPS or be same-origin localhost").
  3. If path does not start with "/" → prepend "/".
  4. → base_url + "/" + account_id + path
END
```

Conformance tests in `paths.json` verify correct path construction (e.g., `GetProjectTimeline` → `/999/projects/12345/timeline.json`).

Every operation path in `openapi.json` ends in `.json`, the spelling bc3 documents and renders in a resource's `url`, including a path whose last segment is a parameter (`GetTodo` → `/999/todos/42.json`). A literal query the URI carries stays after the extension (`UngroupTodolistGroup` → `/999/todolists/2/groups/3.json?ungroup=true`). The Smithy model cannot spell `{todoId}.json`, since an `@http` label must fill its whole segment, so the OpenAPI projection adds the extension (`JsonExtensionPathMapper`). Without it, bc3 still answers JSON because of the `Accept` header, but the request URL differs from a `url` bc3 renders with the same path only by the extension, so an HTTP cache keyed on the URL keeps two entries for it. (A bucket-scoped `url` is a different path and a different key either way.)

### Service Initialization Pattern

Services are lazy-initialized, cached, and (where the language supports it) thread-safe. On first access, the service is constructed and stored; subsequent accesses return the cached instance.

---

## §4. Authentication

### AuthStrategy INTERFACE

```
INTERFACE AuthStrategy
  authenticate(headers: Headers) → void
    -- Mutates headers to apply authentication credentials.
    -- May be async (e.g., to fetch/refresh tokens).
END
```

### BearerAuth RECORD

The default strategy. Accepts a token as a static string or an async function that returns one:

```
RECORD BearerAuth implements AuthStrategy
  token : String | (() → async String)

  authenticate(headers) →
    1. resolved = (typeof token == function) ? await token() : token
    2. headers.set("Authorization", "Bearer " + resolved)
END
```

### Token Refresh (Go/Ruby/Rust extension)

Go, Ruby, and Rust support automatic token refresh via a richer provider interface (Rust's is the `RefreshableTokenProvider` trait, which the transport consults for its single 401 refresh-and-replay). TypeScript ships a `TokenManager` (`typescript/src/oauth/token-manager.ts`) that handles automatic refresh with deduplication, but it is an opt-in helper rather than built into the transport. Kotlin and Swift delegate refresh to the caller (the async function can internally handle refresh logic).

```
INTERFACE RefreshableTokenProvider
  access_token()  → String       -- returns current token
  refresh()       → Boolean      -- attempts refresh, returns success
  refreshable()   → Boolean      -- whether refresh is supported
END
```

**OAuthTokenProvider** (Go/Ruby only):
- Caches the access token and its expiry timestamp.
- Proactively refreshes when `expires_at - now() < TOKEN_REFRESH_BUFFER` (Go uses 300s; Ruby refreshes only on expiry).
- `refresh()` POSTs to the token URL with `grant_type=refresh_token`. Go's
  `AuthManager` additionally submits `client_id` when stored (BC5 public
  clients authenticate by id alone) and echoes/preserves the stored RFC 8707
  `resource` per §16's Token Response `resource` section. The Ruby and Python
  legacy token providers are Launchpad-only and out of the BC5 resource-echo
  scope.

### 401 Refresh-and-Retry Algorithm

1. Receive 401 response.
2. If the token provider supports refresh (`refreshable() == true`), refresh has not yet been attempted for this request, **and the attempt budget has another attempt left**:
   a. Call `refresh()`.
   b. If refresh succeeded, retry the request once with updated token.
   c. → response from retry.
3. → `⊥ BasecampError(code: "auth_required", http_status: 401)`.

Refresh is attempted at most once per request. Implementations track this with a boolean (e.g., `refresh_attempted`) rather than a counter.

**The replay spends an attempt.** It puts a request on the wire, so it draws
from the same total-attempt budget as a transient retry (§7): `max_retries`
counts requests, not failure kinds, and a cap of one means one request no
matter what would have caused the second. That is what makes §14's "disabling
retry yields exactly ONE hop-1 attempt" literally true — refresh included —
and it preserves the total-attempt semantics settled for observed attempts in
#461.

Step 2's budget gate is checked **before** `refresh()` is called, not after.
Refreshing a token the SDK has no budget left to use would burn a rotation for
nothing and still hand the caller the stale 401; declining to refresh at all is
both cheaper and easier to reason about. The consequence is worth stating
plainly: with a budget of one attempt, a refreshable 401 is NOT replayed and
surfaces as `auth_required`. Callers who want the refresh replay must leave an
attempt for it.

This gate applies wherever a total-attempt budget governs the path. Go's
hand-written mutation path has no such budget — mutations are deliberately
single-attempt for transient failures — and keeps its documented
mutation-specific single re-attempt after a successful refresh (see §7's
Cross-SDK Divergence).

---

## §5. Service Surface

### Client-Level Services (account-independent)

- **authorization** — identity lookup and account listing via Launchpad. Exposes `getInfo()` which GETs `https://launchpad.37signals.com/authorization.json` and returns `{expires_at, identity, accounts}`. Implemented in Go, Ruby, and TypeScript. Swift, Kotlin, and Rust do not currently expose this service — a known gap. OAuth utility functions (PKCE, state generation, discovery, code exchange) are standalone helpers in §16, not service methods.

### AccountClient-Level Services (account-scoped) — `59` services <!-- @service-count -->

<!-- @account-scoped-services:begin -->
account, attachments, bookmarks, boosts, bubbleUps, calendars, campfires, cardColumns, cardSteps, cardTables, cards, checkins, clientApprovals, clientCorrespondences, clientReplies, clientVisibility, cloudFiles, comments, documents, doors, drafts, embeds, eventFeed, events, everything, folders, forwards, gauges, googleDocuments, hillCharts, internal, lineup, messageBoards, messageTypes, messages, myAssignments, myNotes, myNotifications, people, pings, projects, recordings, reports, schedules, search, subscriptions, subtasks, templates, timeline, timesheets, todolistGroups, todolists, todos, todosets, tools, uploads, vaults, webhooks, wormholes
<!-- @account-scoped-services:end -->

**Total surface:** one client-level service (authorization) alongside the `59` account-scoped ones above. <!-- @service-count -->

That roster is the canonical surface, not a per-SDK inventory. Accessor counts vary by SDK with split and wiring decisions, and Appendix F tabulates each — that table, not this section, is where a given SDK's surface is stated.

### Derivation Rule `[static]`

The OpenAPI spec groups operations under coarse tags (e.g., `Card Tables`, `Todos`, `Files`). The service generators split those tags into the `59` fine-grained services above <!-- @service-count --> using a two-table mapping: `TAG_TO_SERVICE` (tag → default service name) and `SERVICE_SPLITS` (tag → {service → [operationIds]}). For example, the `Todos` tag splits into `Todos`, `Todolists`, `Todosets`, `TodolistGroups`, `HillCharts`; the `Files` tag splits into `Attachments`, `Uploads`, `Vaults`, `Documents`, `CloudFiles`, `GoogleDocuments`. Both examples are exhaustive on purpose: an abridged one is how `cloudFiles` and `googleDocuments` stayed invisible to this section for so long — a service that arrives through a split rather than a tag of its own is named nowhere a reader would look. These mappings are defined in each language's generator script. They are six hand-maintained copies of one table (Rust's is the `names.toml` its generator reads), and `make check-service-inventory-parity` compares what those copies **emitted** — the TypeScript, Ruby, Kotlin, Swift and Rust generated service directories, Python's generated `__init__.py` barrel, the two generated accessor files this section's roster is derived from, Rust's generated `accessors.rs`, and Go's hand-written accessors — so identical service sets are enforced rather than merely expected. It reads what each generator already emitted rather than reimplementing the mappings, which is what keeps it from being a seventh copy — with Go the one exception, having no generated per-service files, so its hand-written accessors are compared against the others' generated output and carry the carve-outs noted below. (Python is read from its barrel rather than its directory. That began as a workaround: its generator, alone among the five, did not delete outputs a mapping stopped producing, so a directory listing counted the corpse as still emitted. The generator sweeps now (#757), which fixes it at the source. That sweep reads this same barrel — it is the generator's own record of what it last emitted, and each run deletes `that record minus its own output`, inspecting no file's contents; the two readers share a source and remain independent, since a sweep that stops working leaves the barrel correct and the corpse invisible to a barrel reader exactly as before. The barrel reading is kept for that reason and because it names exactly the modules the mapping produced, excluding the two hand-written base files without a drop-list.) Each per-SDK `check-*-service-drift` script remains the freshness gate for its own SDK; none of them can see another SDK, which is the axis this one adds. Go's two divergences (it folds `clientVisibility` into another service and spells `timesheets` singular) are stated as data in that gate and fail it if they ever stop applying; Appendix F records them.

### Write Surface (Cards)

BC3's JSON card update is **presence-aware** (basecamp/bc3#12521): an omitted key is left unchanged,
an explicit `""` or `null` clears. `card_update_params` forks on representation — JSON gets
`card_params` untouched, while the HTML/turbo_stream leg keeps `card_params.with_defaults(due_on: nil)`
because the web form omits `due_on` entirely when "No due date" is picked. API callers only ever see
the JSON leg.

This reversed a destructive default. BC3 used to build the params as `{ due_on: nil }.merge(card_params)`
for every representation, so **any** update whose body omitted `due_on` erased the card's due date, and
the composite had to defend against it with a read-modify-write. That defence is gone.

- **`update`** — a single PUT sending exactly the fields the caller addressed. No read-before-write, no
  race. `due_on` is tri-state: unaddressed omits the key (BC3 leaves the date alone), an explicit empty
  sends `"due_on": ""` (BC3 blank-casts to nil and clears), a date sets it.
- **`updateVerbatim`** — the raw single PUT. Since the server became presence-aware this is behaviourally
  identical to `update`; both names are retained because they are load-bearing in the generated surface.

Clearing is encoded as `"due_on": ""` — never as null (§18). The empty string is the only clear spelling
all seven SDKs can express identically, since six of them strip nulls structurally before the wire, and
it is pinned by a BC3 server test so it cannot regress.

The composite deliberately does **not** resend anything the caller did not set. BC3 filters incoming
assignee IDs through `reachable_people`, so echoing assignees back would silently unassign anyone who
has since lost board access.

`notify` is a send directive, as on the todo writes: `update` puts `"notify": true` on the wire only
when the caller asks, and never otherwise, so an assignment is silent by default. BC3 reads it as a
boolean cast of the top-level param and notifies only the people this request's `assignee_ids` newly
adds, so it does nothing on its own. `CreateCard` takes `assignee_ids` and `notify` too, so a card can
be created assigned, with its assignees notified, in one request. Conformance: `update-notify`,
`update-notify-false`, `update-verbatim-notify` and `create-assigns-and-notifies` in
`conformance/tests/cards_write.json`.

Presence detection is language-native: Go `*string` (nil omits, pointer-to-empty clears),
TypeScript `dueOn?: string | null`, Ruby/Python `nil`/`None` kwarg defaults with `""` to clear,
Kotlin nullable parameters with `""` to clear, Swift a `DueDate` enum (`.preserve`/`.clear`/`.on`)
because an optional cannot carry three states, Rust `Option<DateChange>` (`None`/`Some(Clear)`/`Some(On(date))`)
on the generated request itself, because the spec marks `due_on` `x-basecamp-clearable`.

Card **steps** share the contract: `title` is optional on update, an omitted key is unchanged,
`"assignee_ids": []` removes everyone, and an assignee-only body is a valid partial update where it
used to 400. `UpdateStepRequest.DueOn` is presence-bearing for the same reason as the card's, and
Rust's generated `UpdateCardStepRequestContent.due_on` and `UpdateSubtaskRequestContent.due_on` are
`Option<DateChange>` for the same reason.

**Uploads** share it too, on both write paths. `Uploads::VersionsController#create` reads
`description` with `key?`, so an omitted key carries the previous version's description forward and
`""` clears; `UploadsController#update` reaches the same `serialize(:description, coder:
ActionText::Content)` attribute through `@upload.changing`, with no blank-cast in between. Both are
pinned by BC3 server tests (basecamp/bc3#12565), so `""` cannot regress to a no-op on either.
`CreateUploadVersionRequest.Description` and `UpdateUploadRequest.Description` are therefore
presence-bearing in every SDK — including Go, which uses `*string` here rather than the zero-value
guard described under Todolists below.

`base_name` is deliberately **not** presence-bearing on either: `Upload#base_name=` guards on
`new_base_name.present?`, so `""` and absent are the same server write and there is no third state
to model. Stating that is what keeps the asymmetry legible as a verified server fact rather than an
oversight.

### Partial Updates

Basecamp keeps every field a JSON update leaves out (basecamp/bc3#15113, live in production 2026-12-17): the update actions for to-dos, to-do lists, documents, schedule entries, cloud files and Google documents apply only the keys a body carries, through `PartialUpdates#update_recordable`, which calls `recordable.changing(changes)` under the recording's lock. An omitted key is unchanged; `""`, `[]` or `false` clears it (basecamp/bc3#15111 made a blank clear, and #15116 made a blank and NULL compare equal, so a clear of a field that is already empty is no change). Before that, these PUTs rebuilt the recordable from the body and cleared what it omitted, and the SDK defended every field with a read-modify-write. That defence is gone. Basecamp is not rolled back past that deploy, so the SDK carries no guard for the old behaviour.

The four surfaces below share one shape, the cards shape:

- **`update`** — one PUT of exactly the fields the caller set. No overlay and no race: nothing read is written. To-dos, lists and documents make no read at all; `updateEntry` reads the entry first only to refuse a recurring one (Schedule Entries, below). Set-detection is language-native: TypeScript `!== undefined`, Python/Ruby `None`/`nil` keyword defaults, Kotlin and Swift optionals, Rust `Option::is_some`, Go zero-value guards (see **Go's unset marker** below). A request that sets nothing is sent as it is, and Basecamp answers what it answers for an empty body.
- **`edit`** — a GET, then one PUT of only the fields the callback **assigned or changed**: a field is sent when its setter ran (setter-invocation tracking) or when its value no longer equals a copy of its seed taken before the callback, arrays compared element by element. Assignment alone is enough because the read can lag what Basecamp holds, so a value equal to the read is not one equal to the server's. The callback sees every field seeded from the read. Assigning the value the read already holds still sends it (`edit-touched`); changing a seeded list in place sends it (`edit-in-place`), and an in-place change undone before the callback returns sends nothing, except in Swift, whose value types report any mutation of a field as its assignment; a callback that assigns nothing sends no PUT, and `edit` returns what it read; a callback that throws or returns an error aborts before the PUT. The callback runs once. A send directive (`notify`, `track_todolist`) never decides whether the PUT is sent: it rides along with an assigned field, and assigned alone it sends nothing, with one exception: `track_todolist` assigned alone is sent beside the read `name`, because Basecamp refuses a body that carries no list attribute and the toggle would otherwise be unreachable from `edit`. That writes back the name the GET read, so a rename made elsewhere between the read and the PUT is reverted; to change tracking without touching the name, use `hillCharts.updateSettings` with `tracked` or `untracked`. Kotlin types its lists `List`, so an in-place change takes a cast (or a Java caller); it is found against the seed copy like any other. The read revalidates (§18 rule 7). Python's form is also a context manager (`with`/`async with`) whose `.result` holds the written record, or the read when nothing was assigned. **Go and Rust** hand the callback a struct whose fields sit behind getters and setters, the setter recording the assignment, so a same-value assignment is sent and a field read and left alone is not; their directives (Go's `Notify`, `RepetitionScheduleAttributes` and `TrackTodolist`, and Rust's counterparts) stay plain fields. Neither has an in-place change to detect: a list getter returns a copy (Go) or a shared slice (Rust), so a changed list reaches the record only through its setter.
- **`replace`** — the generated wire method: one PUT, no GET, its required member required, and every listed field the caller leaves unset sent as an explicit clear (§18 "Explicit Clears"). It still writes the whole writable state, so it means what it always meant; only now the clears are on the wire rather than implied by omission. A caller that wants a field cleared names it.

`update` and `edit` send their PUT through a non-public partial sibling of `replace` that each generator emits for every operation with `explicitClears` (§18 "Explicit Clears"): the same wire operation, hook identity and retry policy as `replace`, without its fill or its required-member check, so a body can carry only what the caller set. Hooks therefore observe one `Replace*` operation for `update`, and one read plus one `Replace*` for `edit`; never a synthetic composite.

`notify` is a send directive wherever it appears: sent only when the caller sets it true, never filled from a read.

**Go's unset marker.** Go's update request structs use zero-value guards (`if req.Description != ""`), so `""` *is* the unset marker: `Update` with an empty description leaves that field alone. To clear one in the same single PUT, Go sets a `Clear<Field>` flag (`json:"-"`), which sends `""` and wins over the value when both are set, the idiom `ClearCategory`, `ClearTitle` and `ClearDescription` already use: `UpdateTodoRequest` has `ClearDescription`, `ClearDueOn` and `ClearStartsOn` (a date clear goes through the to-do date carve-out of §18 rule 1), `UpdateTodolistRequest` has `ClearDescription`, and `UpdateDocumentRequest` has `ClearTitle` and `ClearContent` — one flag for each string or date member the operation's `explicitClears` lists. A to-do's id lists clear as a non-nil empty slice, and `UpdateScheduleEntryRequest`'s members are pointers, so `Ptr("")` and `Ptr(false)` clear and need no flag. Uploads need none either: `UpdateUploadRequest.Description` and `CreateUploadVersionRequest.Description` are `*string`, so `Ptr("")` clears and `nil` leaves the field alone. `UpdateGaugeNeedleRequest.Description` is `*string` too but carries no third state: the description is the payload's only member and bc3 requires it, so `nil` is refused as a usage error before any request is sent. `BaseName` stays a plain `string` on both upload requests, because `Upload#base_name=` guards on `new_base_name.present?`. This is a language-adaptation of Go's absent/empty conflation, not a behavioural divergence: every SDK leaves unaddressed fields alone identically.

```go
// Does NOT clear the description: "" reads as "unaddressed".
svc.Update(ctx, id, &UpdateTodolistRequest{Description: ""})

// Clears it.
svc.Edit(ctx, id, func(f *TodolistFields) error { f.SetDescription(""); return nil })
```

Conformance for all four: the `update-single-request`, `edit-clear`, `edit-sparse` and `replace-omission-clears` cases of `conformance/tests/{todos,todolists,documents,schedule_entries}_write.json`, plus `edit-noop` and `edit-in-place` in `todos_write.json`.

### Write Surface (Todos)

`PUT /{accountId}/todos/{todoId}` (spec operation `ReplaceTodo`, `content` required). `replace` clears an unset `description`, `due_on` and `starts_on` with `""` and both ID lists with `[]`; an unset `due_on` beside a set `starts_on` is sent as the start date, which is what BC3 stores for it (§18 "Explicit Clears"). `TodoFields` carries content, description, assignee_ids, completion_subscriber_ids, due_on, starts_on, and the write-only directives notify and repetition_schedule_attributes.

BC3 replaces the assignees and completion subscribers only when a body addresses them (`addresses_any?`), so an update that leaves them out keeps them and `[]` removes everyone.

**Repetition schedule.** A repeating to-do reads back a `repetition_schedule` (the ten-key `RecurrenceSchedule` schedule entries read) and is written through `repetition_schedule_attributes` (`TodoRepetitionScheduleAttributes`: a `schedule` of `frequency`, `days`, `week_instance`, `week_interval` and `month_interval`, plus `repeats_until`). The read shape is not the write shape, so nothing sends the schedule back under either name. A PUT that leaves it out keeps the schedule (BC3 #14824); `TodoFields` carries it as a write-only directive like `notify`, never filled from the read. Setting it decides the schedule. A schedule whose `frequency` is `""` (the web form's "Don't repeat") stops the to-do repeating; it is the stop all seven SDKs can send, since a composite never puts `null` on the wire (§18), though BC3 accepts `null` too. A kept schedule repeats from the dates the to-do keeps, `starts_on` or else `due_on`, and stops when it keeps neither, so clearing the due date stops a repeating to-do. BC3 discards a schedule that can't repeat at least twice and still answers 200, so check the returned `repetition_schedule`.

**Dates.** BC3 settles the dates itself, and `update` sends them as given. It keeps a start date only beside a due date: `Todo#starts_on=` fills a blank `due_on` with the start date, and a blank `due_on` clears `starts_on`. It applies `starts_on` before `due_on`, whatever order the body names them in, so a start date sent alone on an undated to-do becomes its due date too, and a due date sent alone that lands before the kept start date drops the start date. A start date after the due date is refused with a 422.

Conformance: `conformance/tests/todos_write.json` (`update-single-request`, `edit-clear`, `edit-sparse`, `edit-noop`, `edit-in-place`, `update-repetition`, `edit-repetition`, `update-dates`, `edit-dates`, `replace-omission-clears` (including a start date alone, sent with the same due date), `replace-repetition`).

### Write Surface (Todolists)

`PUT /{accountId}/todolists/{id}` (spec operation `UpdateTodolistOrGroup`, `name` required on `replace`). BC3's `TodolistsController#update` requires the `todolist` wrapper (`params.require(:todolist).permit(:name, :description, :track_todolist)`), so a body with no list attribute is a 400. `name` is presence-validated: an empty one is a 422. `replace` clears an unset `description` with `""`; `TodolistFields` carries name and description, plus the write-only `track_todolist`.

`track_todolist` rides in the same body and is not list state: it is an instruction about the project's hill chart. BC3 reads it from the top level (`toggle_hill_chart_tracking`, guarded by `params.key?(:track_todolist)`): `true` starts tracking the list, `false`, `""` and `null` stop it, and an absent key leaves tracking alone. Three edges, each checked against BC3:

- **Top level only.** `wrap_parameters Todolist` wraps `Todolist.attribute_names` (`id`, `name`, `description`), so a top-level key stays out of `params[:todolist]`. Nested inside an explicit `todolist` object, the key passes `permit`, reaches the model, and the request fails as an unknown attribute. The SDKs send bare bodies.
- **Never alone.** The wrapper is required, so `track_todolist` with no `name` or `description` beside it is a 400. Set one of them with it.
- **Nothing reads it back.** No response says whether a list is tracked, and BC3 ignores the directive, without an error, on a group or where the caller can't reach the project's hill chart.

So it is a **write-only directive**, as `notify` is for to-dos: `update` sends it only when the caller sets it, `true` or `false`, and `TodolistFields` carries it unset on entry to `edit` and sends it only when the callback sets it.

The endpoint is polymorphic, and more literally so than the name suggests: there is no separate group model. A "group" is just a `Todolist` whose parent is another `Todolist` (`Todolist.group?`), there is no `Todolist::Group` class, and the API-canonical routes mount `resources :groups, only: %i[ index create ]` — so a group's name and description are written by `TodolistsController#update` through this same URI. Its color is not: this route keeps a group's color and ignores one sent (see **A group's own route** below). BC3 renders both variants through `todolists/_todolist.json.jbuilder`, so a group carries `description` and `description_attachments` too and reports `"type": "Todolist"`, and the only structural discriminator is `groups_url` (list) XOR `group_position_url` (group). The composites are therefore **variant-agnostic**: they write a group's `{name, description}` exactly as a list's, with no type-sniffing.

**The spec says the same thing (#544).** `Todolist`, `TodolistGroup` and the `TodolistOrGroup` union were three declared shapes for one wire body; they are one `Todolist` structure, returned by every operation that used to carry any of them — the polymorphic GET/PUT, the todoset-scoped list, and group-list/group-create/group-get. `description` and `description_attachments` are `@required` and never null (`format_api_content` funnels a blank rich text through `call_pipeline`, which returns `""`, and `rich_text&.downloadable_attachments.to_a` is `[]`), and the structural discriminator is modelled: `groups_url` XOR `group_position_url`, both optional, with `color` and `comments_app_url` alongside them. Those last two are **required** (#630) — `_todolist.json.jbuilder` calls `json.color` in both branches of its `todolist_group?` conditional and emits `comments_app_url` from a route helper, so neither key is ever absent. `color` is required-AND-nullable: `recordings.color` is a nullable column, so an uncolored list or group sends an explicit `null`. Smithy cannot express that natively on this shape — the member carries `@examples`, and an example cannot hold a `null` for a `String` — so both halves are layered onto the OpenAPI projection by `jsonAdd` (the `["string","null"]` union and an append to `Todolist.required`), the `SearchType.key` treatment. `comments_app_url` is never null and takes native `@required`. Read `groups_url`/`group_position_url` to tell the variants apart — never `type`, which reads `"Todolist"` for both. Conformance: `conformance/tests/todolists_read.json`.

**Go asymmetry.** Group-ness is service-static in Go: `TodolistGroupsService` has its own write path over the same `UpdateTodolistOrGroup` wire operation, where the other six SDKs reach it through `todolists` alone. Go's group surface gets the raw method **renamed to `Replace`**, and no `Update`/`Edit`: the other six SDKs spell a group's `{name, description}` write `todolists.update`, and Go's `todolists.Update` already addresses this exact route variant-agnostically, so a seventh spelling would widen a cross-SDK asymmetry rather than close a gap. `TestTodolistGroupsService_ShipsNoMergeSafeComposite` pins that, and `ReplaceTodolistGroupRequest` keeps its `description` field.

**A group's own route.** `UpdateTodolistGroup` (`PUT /{accountId}/buckets/{bucketId}/todolists/{todolistId}/groups/{groupId}`, `todolistGroups.update` in all seven SDKs) is the only write that changes a group's color. BC3 draws it inside a project alone, so it takes the project's id. Two BC3 behaviors shape it, and each is the opposite of what a caller would guess:

- **An omitted color is a cleared color.** The controller passes `params[:color]` through whatever the body holds. `color` is therefore `@required`: no SDK can send this request without saying what the color should be, and `""` is the clear. Go refuses a nil `Color` before sending.
- **A name erases the description.** The controller rebuilds the group from its `name` only when the body carries one, and this route has no `description` member. `name` is therefore optional and stays off the wire unless the caller sets it. To rename a group and keep its description, use `todolists.update` with the group's id, which leaves the color alone.

It is a single request and not a composite: everything the body can omit, BC3 keeps.

**Positions.** `RepositionTodolist` counts only the incomplete lists unless the body carries `show_completed: true`, which counts every list. Omitting it is the same as `false` for a request authorized by a token; one that carries a web session's cookie follows that session's "show completed lists" setting instead, so every SDK can send an explicit `false`. A client that shows completed lists among the others and leaves it out puts the list in the wrong place whenever a completed one comes first. `parent_id`, on it and on `RepositionTodolistGroup`, moves the list or group under another parent in the project; BC3 answers 422 for a parent that can't hold it, except an archived one: that is a 204 that moves nothing, so a 204 doesn't prove a move to a parent whose status the caller hasn't checked.

Conformance: `conformance/tests/todolists_write.json` (`update-single-request`, `update-track`, `edit-clear`, `edit-sparse`, `edit-track`, `replace-omission-clears`, `replace-track`, and the single writes: `create-todolist`, `reposition-todolist`, `create-group`, `update-group-color`, `reposition-group`).

### Write Surface (Documents)

`PUT /{accountId}/documents/{documentId}` (spec operation `ReplaceDocument`). The writable set is `{title, content}`, and **both are optional**, on `replace` too: an empty `title` reads back as `"Untitled"` (`Document#title` is `super.presence || "Untitled"`, with no presence validation), and an empty `content` clears it. `replace` clears the one the caller leaves unset with `""`; a request that sets neither is sent empty, never filled into a clear of both (Go's `Replace` refuses it locally). `ReplaceDocumentRequest` is the one Go request here that does **not** use zero-value guards: both fields are `*string`, nil omits and a pointer to `""` sends, because on a replace absent and explicitly empty are different requests.

BC3's `DocumentsController#update` reads `params.fetch(:document, {}).permit(:title, :content)`, so a body naming neither field is accepted and changes nothing.

**Read-side, `title` is required.** `Document.title` is `@required` on the response schema and BC3 can never render it blank, so an absent or null `title` in a 2xx body is a **malformed response**. Kotlin, Swift and Rust refuse it in the decoder. Go's typed decode reads it as `""`, which no write carries back: `Edit` sends only what its callback set. `content` is optional on the response schema.

**Content version.** `update` and `replace` take an optional `content_version` and send it only when the caller sets it; `replace` never fills it in as a clear. `edit` always sends the one its GET answered with, when there was one, and `DocumentFields` doesn't carry it. The version covers the title and content together, so an edit someone saves to either between `edit`'s GET and its PUT refuses the PUT, whichever field the callback assigned: `edit` reports the conflict instead of merging. It doesn't run the callback again. See §6 "Content Version Conflicts".

**Subscribers are never addressed.** No document write here names `subscriptions` or `notify`, and BC3's `Recording::DraftSubscribers` (#12494, #12501) changes a draft's subscriber list only when a request addresses one of them, so every update keeps the list. The list is unreadable over the API (only `subscription_url` is emitted), so nothing could preserve it by resending.

**Publishing a draft is not modeled.** Setting `status: "active"` is how a draft is published. `status` is on `CreateDocument` but not on `ReplaceDocument`; a caller who needs to publish sends it through the raw HTTP surface. Modelling it is deferred rather than declined.

Conformance: `conformance/tests/documents_write.json` (`update-single-request`, `update-version`, `update-stale`, `replace-version`, `replace-stale`, `edit-clear`, `edit-sparse`, `edit-version`, `edit-stale`, `replace-omission-clears`).

### Write Surface (Schedule Entries)

`PUT /{accountId}/schedule_entries/{entryId}` (spec operation `ReplaceScheduleEntry`, `starts_at` and `ends_at` required on `replace`). BC3's `Schedules::EntriesController#update` requires the `schedule_entry` wrapper, so a body with no entry attribute is a 400, and refuses with a 422 a window whose end comes before its start, only when the write moves the window. `replace` clears an unset `summary` or `description` with `""` and sends an unset `all_day` as `false`; `participant_ids`, `url` and `highlighted` stay off the wire unless set, and so does `notify`. BC3 replaces the participants only when a body addresses them, so `participant_ids: []` clears them, `url: ""` clears the join link and `highlighted: false` removes the highlight.

`editEntry` seeds its fields from the read for *reading*: `url` from the response's `join_url`, `participant_ids` projected from `participants`, `highlighted` from `highlighted`. Those three never reach the wire unless the callback assigns them, in every SDK:

- `url` is **identity-colliding**. On write it is the entry's join link; on read, `url` is the entry's own Basecamp API URL, because `recordings/_recording.json.jbuilder` writes that key before the entry partial renders. BC3 emits the join link as **`join_url`**. Echoing the response's `url` into the request's `url` writes the API URL into the join link.
- `participant_ids` reads back as `participants` (objects, not IDs) and BC3 re-screens a submitted list through the bucket's reachable people, so a resent projection can silently drop a participant who has since become unreachable.
- `highlighted` was accepted on write but never emitted before basecamp/bc3#12502.

**Read-side requiredness is a separate fact from request optionality**, as for Documents:

- `summary` is `@required` on the response — `Schedule::Entry#summary` is `super.presence || "Untitled"`, so an absent/null/blank `summary` in a 2xx body is a malformed response.
- `all_day` is `@required` on the response (`schedule_entries.all_day` is NOT NULL, default `false`). Its guard cannot be a truthiness test: the value it most needs to admit is `false`.
- `starts_at`/`ends_at` are `@required` on both sides. Their wire value is a bare **date** (`2016-06-01`) for an all-day entry and a full timestamp otherwise, because BC3 renders `starts_at_date_or_time`. They target `ISO8601DateOrTimestamp`, which carries no `format` and `x-basecamp-date-or-date-time: true` (§10, Date/Time Fields), so both shapes decode, and every SDK sends the value verbatim rather than parsing and re-rendering it. **`CreateScheduleEntry` takes the same two forms** — `base_schedule_entry_params` is the one permit list behind both `new_schedule_entry_params` and `update_schedule_entry_params` — so an SDK that narrows the create bound to a timestamp makes an all-day entry reachable by replace and unreachable by create (#634).
- `join_url` and `highlighted` are optional on the response, and are **under**-modelled rather than correctly modelled: both are emitted unconditionally by `api/schedules/entries/_entry.json.jbuilder`. Tightening them is a separate contract change across five operations and every inline stub, deliberately not ridden along.

**Recurring entries are redirected on this route.** `ensure_non_recurring_event` 302-redirects `show`, `edit` and `update` to the entry's occurrence (still so at bc3 `1198b131957`, after #15113), so `ReplaceScheduleEntry` and its composites serve non-recurring entries only; read a recurring entry through `GetScheduleEntryOccurrence` and change it through `ReplaceScheduleEntryOccurrence`, which changes one date or, with `apply_edits_to_future`, that date and every later one, clears what the request leaves out, and is sent once (§7). No SDK follows a redirect of a write (§13 "Redirect Handling"), so a recurring entry's `replaceEntry` surfaces the 302 as `api_error` (carrying its status and request id wherever the response is readable; §13 names what a browser hides), and the PUT never reaches the occurrence, where bc3 would apply it as a one-off edit of that occurrence. That error says a redirect was not followed, not that the entry recurs, and a browser hides even its status, so the composites refuse a recurring entry themselves: `updateEntry` and `editEntry` both read the entry first (a revalidating read, §18 rule 7), and the read is the only thing `updateEntry` reads for; its PUT still carries only what the caller set. A stack that follows the GET's redirect reads the occurrence instead: its body carries the occurrence's own id and the entry's `recurrence_schedule`. So both refuse, with `usage` and before the callback runs or any PUT is sent, a read carrying a non-null `recurrence_schedule` (checked first, with a hint to `getEntryOccurrence`) or an id other than the one addressed (with a hint to `replaceEntry`); a stack that does not follow surfaces the GET's 302 as `api_error` first, and a customized TypeScript read in a browser, sent with `redirect: "error"`, fails as `network` before the guard. `time_zone_name` is deliberately **not modeled** — BC3 forces it to nil for any entry that is not both recurring and timed. Recurrence is modeled on create and read: `CreateScheduleEntry` takes `recurrence_schedule` and `recurs_until`, and `ScheduleEntry` reads back `recurrence_schedule`.

Conformance: `conformance/tests/schedule_entries_write.json`. This surface: `replace-omission-clears` (two cases), `replace-clears-carve-outs`, `replace-single-request`, `update-single-request`, `update-join-link`, `update-clears`, `update-refuses-recurring`, `edit-clear`, `edit-sparse`, `edit-untouched`, `edit-touched`, `edit-refuses-recurring`, `edit-refuses-other-entry`. The other three, `create-join-link`, `create-omits-unset` and `create-all-day-bare-date`, pin `CreateScheduleEntry`: that `url`, `highlighted` and `status` (#641) reach the wire when set and stay off it when unset, and that a bare date reaches the wire on create as it does on replace.

### Cloud Files and Google Documents

`UpdateCloudFile` and `UpdateGoogleDocument` are presence-aware since bc3#15113 and declare no write semantics: their generated `update` sends exactly the members the caller set, and an unset `title` or `description` is left alone. `url` and `service` (cloud file) and `url` and `document_type` (Google document) stay `@required` on the request, as they were; relaxing them is a separate, breaking change. An explicit `""` is sent and clears; Go, whose request members are plain strings where `""` is unset, spells the clear with `ClearTitle` and `ClearDescription`, which win over the value when both are set (as `ClearCategory` does on messages). BC3's `CloudFilesController#update` needs at least one of title, description, url or service. Conformance: the `update-sparse` and `update-clears` cases of `conformance/tests/cloud_files_write.json` and `google_documents_write.json`.

### Internal Operations

Some operations exist only for Basecamp's first-party clients: its own apps and
its CLI. They are part of the SDK
like every other operation, and generated like them, but they belong to one
service and carry a different promise.

**The trait and the extension.** `basecampVisibility` (`spec/basecamp-traits.smithy`)
marks an operation `@basecampVisibility("internal")`, which smithy-openapi emits
as the operation extension `x-basecamp-visibility: "internal"`. `"internal"` is the
only value. An operation without the extension is public; there is no
`"public"` spelling to forget.

**The namespace rule.** Every internal operation is tagged `Internal`
(`spec/overlays/tags.smithy`) and generates into one service, `Internal`, in
every SDK: `client.internal` in TypeScript, `account.internal` in Ruby and
Python, `internal` on the account client in Kotlin, Swift and Rust, and
`AccountClient.Internal()` in Go. Nothing public lives there, and no internal
operation lives anywhere else, so a caller can tell from the accessor alone what
it is depending on.

**Fail closed.** Each of the six service generators refuses to generate, naming
the operation, when a marked operation would land outside `Internal`, when an
unmarked operation would land inside it, or when the extension holds any value
but `"internal"`; a typo must not publish an operation. The refusal happens
before anything is written. `scripts/test-compiled-generator-refusal` (TypeScript,
Kotlin, Swift, Rust) and `scripts/test-generator-verb-inversion.rb` (Ruby,
Python) drive each refusal. Go's wrappers are hand-written, so
`make check-internal-visibility` reads `openapi.json` and `go/pkg/basecamp`:
marked operations are tagged `Internal` only, every `Internal`-tagged operation
is marked, and each internal operation's generated method is called from
`internal.go` and nowhere else.

**The server-side gate.** Most controllers behind internal operations serve
first-party clients (the native apps, the CLI, browser sessions and legacy
Launchpad tokens), refuse personal access tokens and third-party OAuth
clients, and answer every other signed-in caller 404, as an endpoint that does
not exist for them. Device registration (`CreateDevice`, `GetDevice`,
`UpdateDevice`, `DeleteDevice`) is the exception: its controller gates on a
trusted OAuth client instead. It answers 401 with no body to a third-party
client and to a browser session, and `CreateDevice` also to a Basecamp-issued
token whose grant has ended. A personal access token passes it, because BC3
provisions the token's issuer as a trusted client. Each of those operations
says so.
A 401 there is a refusal, not an expired token, though an SDK that refreshes on
401 (§4) will try one refresh first. The SDK
does not try to enforce this; it cannot know which client it runs as. It states
it, on the `Internal` service and on every internal method:

> Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.

**The stability promise.** None. An internal operation may change shape, move or
disappear in any release, without a major version and without a deprecation
window. The release classification (AGENTS.md, "Debounced release of spec
merges") does not tell them apart, so dropping one still reads as a dropped
operation there; the promise is to callers, and callers outside Basecamp's
first-party clients have no contract to break.

**Rosters and counts include them.** Internal operations are operations: the
operation count, the service roster above, `behavior-model.json`, the route
tables, conformance and every per-SDK test suite include them, under the same
completeness bar as public ones. Only the namespace and the promise differ.

### Known Gaps (informational, not prescriptive)

- Go implements `clientVisibility` on `RecordingsService` (not a separate service); uses singular `Timesheet` vs `timesheets`
- TypeScript flattens both tiers onto a single client object (no separate AccountClient exposed to consumers) — a valid language adaptation
- Ruby returns a lazy `ListEnumerator` (an `Enumerator` subclass carrying `ListMeta`) for pagination rather than an eager `ListResult`; the first page is fetched eagerly so `meta.total_count` is available at call time, while `meta.truncated` is final only once enumeration completes

---

## §6. Error Taxonomy

*Rubric-critical: 2A.1, 2A.3*

### BasecampError RECORD `[static]`

```
RECORD BasecampError extends Error
  code        : ErrorCode     -- categorical error code
  message     : String        -- human-readable description (truncated to MAX_ERROR_MESSAGE_LENGTH)
  hint        : String?       -- optional user-friendly resolution guidance
  http_status : Integer?      -- HTTP status code that caused the error
  retryable   : Boolean       -- whether the operation can be retried
  retry_after : Integer?      -- seconds to wait before retrying (from Retry-After header, at any status)
  request_id          : String?       -- X-Request-Id from response headers
  field_errors        : Map<String, String[]>? -- structured 400/422 field messages
  confirmation_people : TemplateLibraryConfirmationPerson[]? -- people requiring template-copy access confirmation
  exit_code           : Integer       -- CLI-friendly exit code (derived from code)
END
```

**Go divergence:** Go exposes a `Cause` field (the underlying error) not present in this canonical RECORD — a language-specific extension. `retry_after` is no longer a divergence: Go's `Error` carries it, populated at every status the header parses at, and the raw GET retry loop sleeps it in place of the backoff curve. `RequestResult.retry_after` is unchanged and remains the hook-facing copy rather than the only one.

### Error Code Table

Status-mapped codes are verified per the Verification column and are `[conformance]`-verified. Client-side codes (`usage`, `network`, `ambiguous`) and exit codes are `[static]`.

| Code | Exit Code | HTTP Status | Retryable | Description | Verification |
|------|-----------|-------------|-----------|-------------|-------------|
| `usage` | 1 | — | false | Client misconfiguration (invalid args, bad URL) | `[static]` |
| `not_found` | 2 | 404 | false | Resource not found | `[conformance]` |
| `auth_required` | 3 | 401 | false | Authentication required or token expired | `[conformance]` |
| `forbidden` | 4 | 403 | false | Insufficient permissions | `[conformance]` |
| `rate_limit` | 5 | 429 | true | Rate limit exceeded | `[conformance]` |
| `network` | 6 | — | true | Connection failure, timeout, DNS | `[static]` |
| `api_error` | 7 | 500, 502, 503, 504 | true | Server-side error | `[conformance]` |
| `ambiguous` | 8 | — | false | Multiple matches found (CLI disambiguation) | `[static]` |
| `validation` | 9 | 422 | false | Request validation failed | `[conformance]` |
| `validation` | 9 | 400 | false | Request validation failed | `[conformance]` |
| `limit_exceeded` | 10 | 507 | false | An account limit blocks the request (file storage, webhooks) | `[conformance]` |
| `cache_miss` | 11 | — (or 504) | false | A cache-only read found nothing: a request executor's typed miss, or a 504 answering a request that carried `Cache-Control: only-if-cached` (§13 "Request Executor") | `[conformance]` |

### HTTP Status Mapping Algorithm

Each explicitly enumerated status mapping below (steps 1–11) is `[conformance]`-verified. The two catch-all fallback steps (12: general 5xx; 13: any other non-mapped status) have no dedicated conformance case and are `[static]`.

Given an HTTP response with status code `status` and body `body`:

1. If `status == 401` → `BasecampError(code: "auth_required", http_status: 401, retryable: false)`.
2. If `status == 403` → `BasecampError(code: "forbidden", http_status: 403, retryable: false)`.
3. If `status == 404` → `BasecampError(code: "not_found", http_status: 404, retryable: false)`.
4. If `status == 429` → `BasecampError(code: "rate_limit", http_status: 429, retryable: true, retry_after: parseRetryAfter(headers))`.
5. If `status == 400` → `BasecampError(code: "validation", http_status: 400, retryable: false)`.
6. If `status == 422` → `BasecampError(code: "validation", http_status: 422, retryable: false)`.
7. If `status == 500` → `BasecampError(code: "api_error", http_status: 500, retryable: true)`.
8. If `status == 502` → `BasecampError(code: "api_error", http_status: 502, retryable: true)`.
9. If `status == 503` → `BasecampError(code: "api_error", http_status: 503, retryable: true)`.
10. If `status == 504` → `BasecampError(code: "api_error", http_status: 504, retryable: true)`, unless the request carried `Cache-Control: only-if-cached`: then `BasecampError(code: "cache_miss", http_status: 504, retryable: false)`, never retried (§13 "Request Executor").
11. If `status == 507` → `BasecampError(code: "limit_exceeded", http_status: 507, retryable: false)`.
12. If `status >= 500` → `BasecampError(code: "api_error", http_status: status, retryable: true)`. `[static]`
13. Otherwise → `BasecampError(code: "api_error", http_status: status, retryable: false)`. `[static]`

Step 11 must precede the 5xx catch-all. A 507 is a *server* status carrying a *client* fact: the account is out of storage, or at its webhook ceiling. Retrying cannot satisfy it, so classifying it by its 5xx range alone would report a plan limit as a transient server error — indistinguishable, to a caller deciding whether to back off, from a 500. Ordering is what makes the distinction, since both steps match.

In all cases, extract `request_id` from `X-Request-Id` response header if present. `[conformance]`

In all cases, `retry_after` is `parseRetryAfter(headers)` — populated at **every** status the header
parses at, not only in step 4. One parse feeds both the retry loop's sleep and the error's field, so
an exhausted 503 that was slept on for the value the origin named surfaces that value to the caller,
and so does the error §7 step 3i hands to `on_retry`. Step 4 spells it out only because 429 is where
the `hint` is derived from it. `[CONFLICT: Go, TypeScript, Ruby, Python and Rust populate it at every
status THIS ALGORITHM MAPS — the shared mapper each retry loop and operation path returns through; a
status mapped by hand elsewhere carries it only where that site parses the header itself. Ruby's two
download hops do (#855); Go's hop-2 errors and its hop-1 500, Python's download errors on both the sync
and async paths, and TypeScript's hop-2 errors build their `api_error` without the header, so a
`Retry-After` on those responses is dropped — owed by the sweep (#857), where routing them through this
mapper or parsing the header at the site is the change. Kotlin and Swift carry it on their rate-limit and `api_error` shapes — every status a retry
loop reaches, and every 5xx — but not on the 401/403/404/400/422/507 shapes, whose classes have no
slot; `error-mapping.json` pins the `api_error` arm and `retry.json` the 429 arm.]`

### Statusless `api_error` for a malformed 2xx body `[manual]`

The mapping above is keyed on an HTTP status, because it maps *failed* responses. A composite (§18) can also fail on a **successful** one: the transport returned 2xx, and the body is malformed in a way that makes the composite's next step unsafe — a writable field of the wrong type, or a required field absent, on a read the composite is about to echo back into a full-replace write.

That error is `api_error` with **no `http_status`** and **`retryable: false`**. Statusless because no status describes it (the request succeeded), and non-retryable because re-requesting cannot repair a malformed body. It is deliberately *not* `usage`/`validation`: the value came off the wire, so nothing the caller passed is at fault. The mirror case — the *caller* supplying the offending value — stays a usage error. **Classification is by origin, not by value:** the same empty string is a caller error when the caller passed it and a malformed response when the server did, so each provenance is checked where it is unambiguous (the read step owns the response, the write step owns the caller).

Message is truncated to `MAX_ERROR_MESSAGE_LENGTH` like any other (§9) — the malformed value is embedded in it, so the cap is load-bearing rather than cosmetic.

The composites are where this shape is *required*, not where it is *bounded*. Kotlin, Swift and Rust decode into typed models, so their decoder refuses a malformed body, and each **request primitive** maps that failure to this same shape rather than leaking `SerializationException`/`DecodingError` (#604). The mapping is scoped to the decode expression alone: an auth-phase throw, a transport failure and a *request-body* encoding failure are not malformed responses and keep their own classification — in Kotlin the request body is serialized inside the same `try` and raises the identical exception type, so the distinction is positional, not type-based.

A **wrapped-pagination** response is decoded in two halves — the items array on every page, and the first page's remaining members — and both are the primitive's decode, so an absent or wrong-typed member of the envelope is a malformed body and not an empty result. Absence is malformed because BC3 writes these envelopes unconditionally; the only such operation is `GetPersonProgress`, whose two members are two bare lines of `app/views/api/users/timelines/show.json.jbuilder` (#728).

### Error Body Parsing Algorithm

1. Attempt to parse `body` as JSON.
2. If JSON and has `"error"` key (string value) → use as `message`.
3. If JSON and has `"error_description"` key (string value) → use as `hint`.
4. Else if JSON and has `"message"` key (string value) and `message` not yet set → use as `message`.
5. If parsing fails or body is empty → `message` is the fixed phrase carrying the status code: `Request failed (HTTP 500)`.
6. Truncate `message` and `hint` to `MAX_ERROR_MESSAGE_LENGTH` (see §9) — `hint` is default-rendered too.

Note: `"error"` takes precedence over `"message"` — step 4 is a fallback for APIs that use `"message"` instead of `"error"`.

Step 5 used to say "HTTP status text", which is not one thing: the wire reason phrase is whatever the server sent under HTTP/1.1 and does not exist under HTTP/2, and a platform's status-code table is empty for an unregistered code (Go's `http.StatusText(599)` is `""`) and localized on Apple platforms. The fixed phrase is the only portable spelling. Ruby, Python and Go's raw client path always rendered it; #837 brought TypeScript (`response.statusText`), Kotlin (`status.description`), Go's `checkResponse` (`resp.Status`) and Swift (`localizedString(forStatusCode:)`) to it.

### Field-Keyed Validation Bodies (400/422) `[conformance]`

BC5 controllers that render Rails `RecordInvalid` emit a field-keyed 422 body instead of the flat `{"error": ...}` shape (e.g. `UpdateCalendar` rejecting an unknown color):

```json
{"errors": {"color": ["is not a valid color"]}}
```

Other controllers render the same `ActiveModel::Errors` payload with no wrapper at all — `render json: @webhook.errors` — so the field map arrives as the whole body (webhooks and chat integrations at 400, message-type categories at 400, lineup markers at 422):

```json
{"payload_url": ["is not a valid URL"]}
```

For `status == 400` or `status == 422` only:

1. If the parsed JSON body has an `"errors"` key whose value is an object, build `field_errors`: for each entry whose value is an array, keep its string elements; skip entries whose value is not an array and entries with no usable messages. If no entries remain, treat the map as absent. The map is parsed independently of the scalar members: a non-string `"error"` or `"error_description"` value (ignored per the Error Body Parsing Algorithm's string-value requirement) must not prevent field-error extraction — `{"error": {}, "errors": {...}}` still yields the flattened message and the structured slot.
2. Otherwise, if the body is a non-empty object carrying no `"errors"` key, and **every** member's value is a non-empty array whose elements are all non-empty strings, the body itself is the field map: `field_errors` is the body. This gate is deliberately stricter than step 1's per-entry filtering, and the asymmetry is the point — an explicit `"errors"` key already declares the body's intent, so a partly malformed map is still unambiguously a field map, whereas an unwrapped body is recognizable by shape alone. One non-conforming member means it is some other JSON object and must not be reinterpreted as validation detail.

   `"errors"` is the only structurally reserved key, because it belongs to step 1. `"error"` and `"message"` are **not** excluded by name: a flat body carries them as strings, and the shape gate already rejects a string-valued member — so `{"error": "Webhook is invalid", "payload_url": ["is invalid"]}` stays flat without a name-based rule, while a record whose validated attribute happens to be called `message` still gets `{"message": ["can't be blank"]}` recognized.
3. Flatten `field_errors` into a single string: fields sorted lexicographically, each rendered as `{field}: {msg1}; {msg2}` (a field's messages joined with `"; "`), fields joined with `", "`. This shape is shared by all seven SDKs — change it everywhere or nowhere.
4. Compose the error message: appended in parentheses after the top-level message when both are present (`{message} ({flattened})`), standing alone when only the field map is present. The top-level message comes from the Error Body Parsing Algorithm above — including its `"message"`-key fallback, so `{"message": "Validation failed", "errors": {...}}` composes just like the `"error"`-keyed shape. A bare field map (step 2) never has a top-level message by construction, so it always stands alone. Truncation to `MAX_ERROR_MESSAGE_LENGTH` (§9) applies to the composed result — after flattening — so the appended tail is capped too.
5. Expose the raw map as a structured slot on the validation error (idiomatic spelling per language: `FieldErrors` / `fieldErrors` / `field_errors`; Swift carries it as the fifth associated value of `.validation` plus a `fieldErrors` computed property on `BasecampError`), preserving the raw, untruncated per-field messages. The slot is `nil`/`null`/`None`/`undefined` for every other error shape, including non-validation statuses whose bodies happen to carry an `errors` key.

Field names are data, never structure. Once a field map is recognized, no name is privileged: `"base"` — Rails' record-level error key — renders as an ordinary field (`base: Can't be undocked`), and `"__proto__"` is an ordinary key rather than a prototype mutation. The one place a name carries meaning is step 2's `"errors"` check, which is shape recognition on an unwrapped body — deciding *whether* this JSON object is a field map at all — not a claim about what a field may be called.

Swift carries the slot as a fifth associated value on `.validation` plus a `fieldErrors` property on `BasecampError`; the earlier flatten-only deviation is closed.

### Row-keyed validation bodies (422) `[conformance]`

Batch endpoints reject a whole request on behalf of one bad row and name the rows, not the fields. `UpdateProjectClientAccess` (bc3 #13098) renders one element per rejected `create` entry:

```json
{"errors": [{"email_address": "not-an-address", "messages": ["Email address must be valid"]}]}
```

A row with no address still appears, as `"email_address": null` with a "can't be blank" message. The account enrollment API renders the same list keyed by `index` instead.

For `status == 400` or `status == 422` only, this is **step 1b**, taken when the `"errors"` value is an array (step 1 takes an object; step 2 the wrapperless body):

1. The list is a row list only if it is non-empty and **every** element is an object whose `"messages"` member is an array holding at least one non-empty string. One non-conforming element means it is some other list, and `field_errors` stays absent — the same all-or-nothing gate as step 2, for the same reason: an array under `"errors"` declares less than a field map does, so shape is the only signal.
2. Each row becomes one `field_errors` entry. Its key is the row's `"email_address"` when that is a non-empty string; otherwise the row's `"index"` when that is an integer, rendered in decimal; otherwise the row's zero-based position in the list, rendered in decimal. A repeated key appends its messages. The non-empty string elements of `"messages"` are the entry's messages.
3. Flatten, compose and expose exactly as steps 3–5 above, so the rejected addresses reach both `message` (`not-an-address: Email address must be valid`) and the structured slot. No new slot is added: the rows are already a map from an identifier to messages, and every consumer of `field_errors` gets them for free.

The key precedence is deliberate. An address identifies a row to the person who typed it; an `index` identifies it to the program that built the batch; a position in the *errors* list identifies it to nobody, but is unique, so a null-address row still surfaces rather than being dropped or merged.

### Template-library people confirmation errors

A `422` object with a non-empty `people` array whose entries carry a positive
integer `id` and non-empty string `name` and `avatar_url` surfaces as the
public people-confirmation-required validation error. It retains the canonical
`validation` code, status, message, hint, request ID, and field errors while
exposing every confirmation person as the typed
`TemplateLibraryConfirmationPerson` projection. Ruby and Python specialize
their validation error classes, TypeScript and Go expose dedicated error types,
Kotlin exposes `BasecampException.PeopleConfirmationRequired`, and Swift
exposes `BasecampError.peopleConfirmationRequired` plus the
`confirmationPeople` computed property.

The typed list is available only when every person entry satisfies that shape.
A different or malformed `people` member remains a canonical validation error,
so unrelated validation bodies retain the shared error taxonomy.

### Content Version Conflicts `[conformance]`

An update to a message, document or comment may carry the `content_version` of the read it is based on. When the subject or title, or the content, has been edited since, Basecamp answers `409` with `{ error, content_version }` and saves nothing (basecamp/bc3#15108, basecamp/bc3#15264). It exists so that an API update can't silently erase an edit someone saved in the browser after the client read.

For `status == 409` only: when the body is an object whose `"content_version"` is a non-empty string, the error is the public content-version-conflict error carrying that version. It keeps the canonical `api_error` code, status 409, `retryable: false`, message, hint, request ID and `Retry-After`. TypeScript, Python and Ruby raise `ContentVersionConflictError`, Go returns `*ContentVersionConflictError` (which unwraps to `*Error`), Kotlin throws `BasecampException.ContentVersionConflict`, Swift throws `BasecampError.contentVersionConflict`, and Rust's `Error` answers `conflicting_content_version()`. Any other 409, the event feed's included, stays a plain `api_error`.

Three rules hold in every SDK, because breaking any of them restores the overwrite:

1. **The version is the caller's.** `update` and `replace` send the version they are given and never fetch one. A version read only to be sent always matches.
2. **The conflict always reaches the caller.** The SDK never resends an update after this 409, with the new version or without one. A client that wants to go on reads again and reapplies its change to what is there now.
3. **`edit` sends the version its own read answered with** (§5 "Write Surface (Documents)").

The version is opaque: compare it for equality only. `SearchResult` does not model the `content_version` BC3 renders on a result, because a result carries no content for it to vouch for.

Conformance: `update-version`, `update-stale`, `replace-version`, `replace-stale`, `edit-version` and `edit-stale` in `documents_write.json`; `update-unversioned`, `update-version` and `update-stale` in `messages_write.json`.

### Retry-After Parsing Algorithm `[conformance]`

Given header value `value`, after the transport has stripped the optional whitespace RFC 9110
permits around any field value:

1. If `value` is RFC 9110's `delay-seconds` — `1*DIGIT`, nothing else — read it as a whole number of
   seconds. If that is `0` → step 3. If it exceeds `MAX_RETRY_AFTER_SECONDS` → return
   `MAX_RETRY_AFTER_SECONDS`. Otherwise → return it.
2. If `value` is an HTTP-date (RFC 7231 §7.1.1.1) → compute `date - now()` in seconds, **rounding a
   sub-second remainder up**. If that is not positive → step 3. If it exceeds
   `MAX_RETRY_AFTER_SECONDS` → return `MAX_RETRY_AFTER_SECONDS`. Otherwise → return it.
3. → `undefined`: no server-directed delay. The caller falls through to the backoff formula.

The same algorithm as a table, because the seven SDKs each inherited a different answer from whatever
standard-library parse they reached for, and the rows are where that showed:

| `value` | Result | Why |
|---|---|---|
| absent, or empty | `undefined` | nothing was said |
| `120` | 120 | step 1 |
| `0` | `undefined` | a zero wait is not an instruction to retry at once; it is no instruction, and the backoff curve applies |
| `-5`, `+5`, `1.5`, `120junk` | `undefined` | not `1*DIGIT`. A sign, a fraction, a trailing character — any of them makes the whole value malformed. Parsers that delegate to a stdlib integer parse tend to accept `+5` as 5; the grammar does not |
| `2147483648`, `99999999999999999999` | `2147483647` | step 1 saturates. The value is over-range, not malformed: `1*DIGIT` has no upper bound, so no digit string is refused for its length, and a parse that reads it as "no delay" would replace a request for a very long wait with the millisecond backoff curve |
| `Wed, 09 Jun 2021 10:18:14 GMT` (past) | `undefined` | step 2, non-positive |
| IMF-fixdate 2.4 s ahead | 3 | step 2, rounded up |
| IMF-fixdate centuries ahead | `2147483647` | step 2 saturates, the same ceiling |
| `Sunday, 06-Nov-94 08:49:37 GMT` (RFC 850), `Sun Nov  6 08:49:37 1994` (asctime) | MAY parse as step 2; otherwise `undefined` | see "Date forms" |
| `2021-06-09T10:18:14Z`, `2099`, `Jan 1 2099` | `undefined` | not an HTTP-date. A permissive date parser is how a malformed header once bought a 73-year delay (#781) |

**`MAX_RETRY_AFTER_SECONDS` is 2,147,483,647** (Appendix A), and it is a representability bound
pinned once for all seven SDKs rather than a policy cap: the largest value the narrowest integer any
of the seven carries a `retry_after` in can hold — Go's `int` on its 32-bit targets, Kotlin's `Int` —
and the same number §16 already names as the shared token-lifetime ceiling. It replaces the two-tier
rule an earlier revision stated here, under which a digit string wider than the parser's own integer
type was *malformed* and one inside it *saturated*. That tier boundary was the parser's word size,
which is exactly the kind of inherited-not-chosen answer this table exists to remove: the same header
was honoured on a 64-bit build and dropped on a 32-bit one. One ceiling, compared against the digit
string before any conversion can overflow, gives every host the same answer. Saturation sits **in the
parser**, so the error's `retry_after` reads the saturated value; that is the one deliberate exception
to the "never in the parser" rule in the next section, and it is accepted because a value beyond the
ceiling is one the SDK could not have reported faithfully in that field anyway.

**Rounding** (step 2) is up, not truncating, for two reasons: a positive remainder must never round to
zero, because zero is read as "no usable value" and drops the request onto the local backoff curve —
the opposite of what the header said; and rounding down retries up to a second *before* the moment
the server named, which is the one thing a date is unambiguous about. The difference is exactly one
second wide, so a test that asserts the parsed value against a literal is flaky by construction — the
room before the answer drops by one is `1 - frac(now)`; pin it one-sidedly (the parsed delay is never
shorter than the time actually remaining) or against a frozen clock.

**Date forms.** RFC 7231 §7.1.1.1 obliges a sender to emit IMF-fixdate (`Sun, 06 Nov 1994 08:49:37
GMT`) and a recipient to also accept the obsolete RFC 850 and asctime forms. This contract requires the
first and permits the other two: **an SDK MUST accept IMF-fixdate, MAY accept RFC 850 and asctime, and
MUST NOT accept a shape that is not an HTTP-date at all.** The obsolete forms are permitted rather than
required because no conformant origin can send them, BC5 does not, and requiring them costs the SDKs
whose standard library lacks them a hand-rolled two-digit-year pivot for a header they will never see —
whereas the cost of not accepting one is a ~1 s local backoff in place of the server's interval, which
nothing hangs on. The last clause is the load-bearing one: it is the shape gate that keeps an ISO-8601
timestamp or a bare year from being read as a date. An SDK whose stdlib parser takes the obsolete forms
keeps them; an SDK whose parser takes a wider family of HTTP-date-shaped variants (Kotlin's ktor list)
is inside the MAY, because every member is an HTTP-date shape. What this rules out is the accidental
state that preceded it — two permissive by inheritance, four strict by inheritance, and the contract
silent on which. Shape is the template, not the alphabet of its tokens: a value in one of the three forms whose day-name is not one of the seven, or whose month is misspelt, is still an HTTP-date shape, and what the SDK honours is the date fields, which name the instant on their own. An SDK MAY enumerate the names (Swift's gate does); one that does not is not accepting a foreign shape, so no SDK needs a per-token regex for it.

This algorithm defines **parsing** only — how a header value becomes a number of seconds. Which
statuses honour the result, and what bounds the sleep it buys, is the next section; do not read a
status set into the steps above.

All eight parsers — Go's two, Rust, TypeScript, Ruby, Python, Kotlin and Swift — implement this table: the
status gate, the rounding rule, the sign row and the ceiling row alike. The obsolete date forms
remain a MAY, and each parser's answer to them is whatever its standard library gives (#775 keeps
the per-parser inventory).

### Retry-After Honouring `[CONFLICT]`

**A parsed `Retry-After` is honoured at any status a retry is already going to happen at.** There is
no status gate of its own, and this is a property of retrying rather than of one loop: §7's three
gates decide whether *this* response is retried on the generated-operation path, and §14's hop-1
policy decides it for `DownloadURL`. Wherever the deciding rule says yes, the parsed value governs the
wait — at 429, at 503, and at every status a declared retry set carries today or grows to carry later.
Where it says no, the value may still be parsed and surfaced on the error for the caller to read, but
nothing sleeps on it.

That is a rule about **which statuses**, and it is the only thing this section decides for every loop
at once. *How* the value composes with whatever delay the loop would otherwise have computed is a
separate question with a separate answer per loop, settled under "Composition is per-loop" below.

#### What "retry" means here

The rule above turns entirely on that word, and leaving it to intuition cost three review rounds — each
one finding another repeating loop the rule appeared to reach and the code deliberately did not. The
answer is not a longer list of loops. It is that **a loop which repeats a request is not thereby
retrying one.**

> **A retry is the re-issue of a request whose previous attempt produced no answer** — the transport
> failed, or the origin declined to serve it with a status the loop **declares retryable**. Re-issuing
> a request because the answer was *"not yet"* is a **poll**, and this section does not reach it.

Both halves carry weight, and the second is not decoration. §4's 401 refresh-and-retry re-issues after
the origin declined to serve — but 401 is on §7's explicit never-retry list, so no loop declares it
retryable, and §4 is outside. §23's below-threshold authorization recovery is the same shape one level
up, and is outside on the same clause: an unauthorized mint, disconnect or poll rides the reconnect
cycle to a fresh mint, but the seam classifies 401/403 as `unauthorized` — a kind that carries no
`retry_after` by construction, distinct from the `transient`/`throttled` kinds the `backoff` row
declares — and the cycle is bounded by the shared authorization counter, not a retry budget. Nothing
for the header to reach, and no declared retryable status. §7's `retry_on`, §14's hop-1
`{429, 502, 503, 504}`, §23's transient/throttled error kinds and §16's `429`-plus-`too_many_requests`
pair are all declared sets, so all four are inside.

For §23 the *kind* is what carries the header across the seam, so the adapter's mapping is fixed
here rather than left to each implementation: a retryable outcome exhausted inside the seam whose
last response carried a parsed `Retry-After` maps to `throttled(retry_after)` **whatever its
status**, and one without maps to `transient`. A mapping keyed on status instead — 429 to
`throttled`, 503 to `transient` — would honour the header at one retryable status and drop it at
another, which is exactly the gate this section removes.

There is a second, independent reason the boundary falls here, and it is worth stating because it
shows the definition is not merely stipulated. This section governs the relationship between a
server-directed delay and a **locally computed backoff** — what may replace it, floor it, cap it. A
completion poll has no backoff to relate to. It waits a cadence the *same server* already prescribed
(§16's `interval`, raised by each `slow_down`), so there is nothing for `Retry-After` to displace and
no question for this section to answer. Where the rule has no subject, it does not apply.

**The definition replaces the enumeration, so a loop is in or out by the criterion** rather than by
someone noticing it. Every delay-bearing branch in this document, walked back through it:

| Loop / branch | Repeat is driven by | Verdict |
|---|---|---|
| §7 generated-operation retry | declared `retry_on` (`{429, 503}`; `{503}` for `UpdateProjectClientAccess`, `CreateEmbed` and `CreateLinkPreview`), or a network error | **in** |
| §14 `DownloadURL` hop 1 | declared `{429, 502, 503, 504}`, or a network error | **in** |
| §16 poll — `authorization_pending`, `slow_down` | a 4xx protocol answer meaning "not yet" | **out** |
| §16 poll — `429` + `too_many_requests` | the one pair §16 declares retryable; the origin refused to serve | **in** |
| §16 poll — connection timeout | a network error | **in** |
| §16 poll — `429` alone, or `too_many_requests` off 429 | nothing; terminal `api_error` | **out** |
| §23 reconnect `backoff` | mint/connect outcomes classified transient or throttled | **in** |
| §23 `poll-retry` | poll outcomes classified transient or throttled | **in** |
| §23 `backoff` after an unauthorized mint, disconnect or poll (below threshold) | 401/403, classified `unauthorized` — a kind carrying no `retry_after`; authorization recovery bounded by the shared counter | **out** |
| §23 `repair-poll` | a schedule — 60s ± 20% per cycle, no failure involved | **out** |
| §23 `staleness`, `handshake-deadline`, `confirmation-deadline` | elapsed time; deadlines, not repeats | **out** |
| §4 401 refresh-and-retry | a status no loop declares retryable, gated on a token refresh | **out** |

Those verdicts are the contract — what the criterion decides, independent of what any SDK does today.
Nothing above is a carve-out: `repair-poll` and the §16 pending branch are outside for the same reason
as each other — they repeat without a failed attempt — and §4 and §23's authorization recovery are
outside for the second clause alone, which is what shows that clause is load-bearing rather than
restating the first.

*(As-of check, not a contract: the §7, §14, §16 and §4 rows were verified against shipped code —
`wt/lane-spec` @ `fc5645dfe`, §16 read in four SDKs — and every one agreed with its verdict. The §23
rows could only be checked against §23's written text, because no event-feed connector ships in any
SDK yet; they are the weaker evidence and should be re-checked, not assumed, once it does.)*

§8's auto-pagination is the case that makes the distinction obvious, which is why it is worth naming
even though it takes no delay and so has no row: it issues request after request, and not one of them
is a retry — each asks for a *different* page and each previous one answered. It is also the cleanest
illustration of how the two layers nest, because an individual request inside that loop **is** under
§7, and is retried, and honours `Retry-After` accordingly. "Repeats requests" and "retries a request"
are properties of different things, and conflating them is the specific mistake this definition exists
to prevent.

Verified across four SDKs rather than read off the spec: Go, Kotlin, TypeScript and Python all
structure §16's poll the same way, and Go's own field comment states the boundary outright — the raw
header is *"consumed by the loop's 429 `too_many_requests` handling only"*.

RFC 9110 §10.2.3 defines `Retry-After` as a general response header field restricted to no status
set, and attaches explicit semantics to two cases: **503**, where the value is how long the service
expects to be unavailable, and **3xx**, where it is the minimum wait before issuing the redirected
request. Of the statuses this SDK's retry sets carry, 503 is therefore the only one the RFC speaks to
directly — a redirect is followed or refused (§8, §14 hop 1) and never retried, so the 3xx case never
reaches this rule. RFC 6585 §4 says a **429** *MAY* carry it. So among retried statuses 429 is the
permitted use and 503 the canonical one, which makes a 429-only rule narrowest exactly where the RFCs
are most specific. Deriving the answer from retry eligibility rather than from a status list is also
the only position that needs no amendment when a retry set grows: a status worth retrying is a status
whose `Retry-After` was worth reading.

It is also what §7's Retry Algorithm has always spelled. Step 3h reads "if `last_response` exists and
has a valid `Retry-After` header" with no status test of its own, and it is reachable only for a
response that already passed step 3f's `status IN retry_config.retry_on`. The status gates the five
SDKs grew are narrower than the algorithm they implement; what was missing was this section saying so.

**The value is honoured as given.** It is exempt from §7's backoff ceiling (§7 "Backoff Ceiling",
requirement 4): the ceiling governs the locally computed formula, and a client that silently caps a
server's instruction retries sooner than the origin asked for. **Nothing is added to it either** — a
jitter term is part of the locally computed formula, where it exists to decorrelate clients choosing
the same delay independently; a delay the origin named is already the origin's choice, so adding to
it makes the client wait longer than it was told for no benefit. An implementation MAY have a **host
limit** — a timer that cannot schedule the value, a conversion that would trap or wrap — and where a
parsed value meets one it MUST bound the value there: saturate, never let the conversion trap or
wrap, and never fall back to the local backoff. A bound of
that kind belongs at the sleep, so wherever the error carries `retry_after` the caller reads what the
server said, never the clamped copy. TypeScript's `Math.min(seconds × 1000,
MAX_TIMEOUT_MS)`, applied in both of its retry loops as the delay is computed, is the worked example:
the parser's result stays the public `retryAfter`, and only what reaches the timer is clamped.

That is a guarantee about the field's *integrity*, and the Status Mapping Algorithm above now settles
its *presence* too: `retry_after` is populated at every status the header parses at, so an exhausted
503 that was slept on for the value the origin named surfaces that value, and so does the error §7
step 3i hands to `on_retry`. For the SDKs whose delay loop reads the value off the constructed error
it is literally the same change as the status gate, because one parse feeds both. The one exception
to integrity is the ceiling: a value above `MAX_RETRY_AFTER_SECONDS` saturates in the parser, so the
field reads the ceiling rather than the origin's number (Parsing Algorithm above).

Read the paragraph before last narrowly: it says what may not be done *to* the value — not capped, not summed
with a jitter term. It does not say what the value is combined *with*, which is the next paragraph's
subject and is not the same question. `max(interval, retryAfter)` neither caps the value nor adds to
it.

**Composition is per-loop, and every loop states its own.** Honouring settles that the parsed value
governs the wait. Whether it *replaces* the delay the loop would otherwise have computed, *floors*
it, or is combined with it some other way is not one answer, because the delay loops in this document
are not one mechanism: two schedule a retry of the same request, one paces a poll the server is
throttling against a fixed code lifetime, and one selects a gap between whole reconnect cycles. A
single composition asserted here would have silently overridden three of the five rows below.

So the obligation runs the other way. **Each loop the definition above puts *inside* — one whose wait a
`Retry-After` can reach — states its own composition in its own section, and such a loop added to this
document later MUST state its own rather than inherit one from here.** There is deliberately no
default to fall back on: an in-scope loop that says nothing is under-specified, not governed by §7's
answer. A loop the definition puts outside — `repair-poll`, the §16 pending branch, the deadline
timers — has no composition to state, because no header reaches it, and is not made under-specified
by this rule. The rows that exist today:

| Loop | Composition with the locally computed delay | Stated in |
|---|---|---|
| §7 generated-operation retry | **replaces** it — step 3h computes `parsed × 1000` *instead of* the backoff formula, never a sum | §7 "Retry Algorithm" step 3h, "Backoff Formula" |
| §14 `DownloadURL` hop 1 | **replaces** it, at every status in that hop's own `{429, 502, 503, 504}` set | §14 "Hop-1 Retry" |
| §16 device-flow poll | **`max` with the current `interval`** — a one-shot `nextWaitOverride = max(interval, retryAfter)`, still clamped to the remaining code lifetime by the wait rule, then decayed. Reads the **delta-seconds form only** — a declared exception to the Parsing Algorithm, reasoned below | §16 "RFC 8628 Device Authorization Grant" |
| §23 reconnect `backoff` timer | **floors** the full-jitter draw, and wins outright when it exceeds the cap | §23 "Clock, Timers, and Virtual Time" |
| §23 `poll-retry` timer | **replaces** the full-jitter draw — waited exactly | §23, same table |

One row also departs from the Parsing Algorithm, and says so rather than leaving two prescriptions for
one response. **§16's branch accepts delta-seconds and nothing else; an HTTP-date there is malformed
and falls back to the current `interval`.** That is an exception, declared here, for a reason that is a
property of that loop rather than of the header: the poll measures every wait on an injectable
**monotonic** clock against a deadline fixed at code issuance (§16 `pollDeviceToken` step 2), and an
HTTP-date is resolvable only against wall-clock `now()`, which that loop deliberately never reads — a
wall-clock comparison is the one thing a monotonic deadline exists to exclude. The cost of the
exception is bounded by the loop's own shape: the fallback is the cadence the same authorization
server prescribed, not a locally computed backoff, and the wait rule clamps everything to the
remaining code lifetime regardless. §16's block already pins the shape — digits-only, a shared
significant-digit bound, clamped to the device ceiling; this paragraph is what makes it an exception
instead of a contradiction.

§23 is two rows because its two timers genuinely differ, and that is the sharpest evidence that one
rule would not have fitted. A 1-second header against a 50-second selected reconnect delay waits 50
seconds: that timer's job is to space whole cycles apart after repeated failure, and a server naming
one second has said nothing about whether the condition that failed the last four cycles has cleared.
The same header on a `poll-retry` waits exactly one second, because there the server is pacing
precisely the request that is about to be re-sent. Both are `Retry-After` honoured at a status that
was going to be retried anyway; only the composition differs, which is the whole point.

The five rows do not conflict with each other — they are five loops, not five answers to one
question — and this paragraph converges nothing: each section keeps the behaviour it already has, and
what changes is that it now states it on purpose rather than by omission. The one *implementation*
divergence that sat on this axis — the generated Go client sleeping `retryDelay + rand(0, 100ms)` on
the §7 row — is closed: `go/templates/client.tmpl` now waits a server-directed delay exactly and adds
its jitter to the local curve alone.

**Representability is not a policy cap, and its one bound is fixed by the Parsing Algorithm.** A
policy cap answers "how long *should* a caller wait"; representability answers "can this host express
the value at all", and where the answer is no there is nothing to preserve. The Parsing Algorithm
above pins that bound once for every SDK — `MAX_RETRY_AFTER_SECONDS`, applied in the parser to both
the delta-seconds and the HTTP-date form — so the honoured wait no longer depends on which integer
type a standard-library parse happened to use. Below the ceiling, a host that cannot *schedule* a
value it can hold MUST still saturate at its own limit — at the sleep, never by falling back to the
local backoff, which would replace a server's request for a long wait with the millisecond curve and
hammer a peer that just asked to be left alone. TypeScript's `setTimeout` bound of 2,147,483,647 ms
is the worked example: the parser's result stays the public `retryAfter`, and only what reaches the
timer is clamped. Every other host can schedule the full ceiling — 2,147,483,647 s is inside `sleep`,
`time.sleep`, `float`, `Duration`, coroutine `delay` and `Task.sleep`'s nanosecond `UInt64` alike — so
no second bound is needed elsewhere, and none is permitted. Swift's sleep used to clamp at 86,400 s —
a policy cap by its own comment ("no SDK retry is worth sleeping longer"), five orders of magnitude
below the trap it cited — and now bounds only at the ceiling the parser already applied, which is
representability and nothing else.

**The exemption is conditioned on the escape, not on a number.** There is deliberately no policy cap;
in its place, **an honoured `Retry-After` delay MUST be awaited through the platform's cancellation
primitive, with the caller's cancellation handle threaded into the sleep.** A cancellation primitive
is the better control precisely because it is not a cap: it bounds the caller's *total* wait,
including the network time no ceiling on a header value can reach, and it lets the caller choose that
bound instead of the SDK guessing one on their behalf. Where such a primitive is threaded through, a
policy cap is redundant. Where none is, the caller holds nothing, and a server-directed sleep that is
merely long becomes a sleep that cannot be abandoned.

**What the requirement rules out, so a remedy is not chosen wrongly.** An interruptible incremental
sleep polling a cancellation flag satisfies it. A bound against a caller-supplied **total-time budget
does not** — a numeric deadline fixed before the call cannot be acted on during it, so a caller who
changes their mind still waits it out, and bounding the worst case that way is a policy cap under
another name. Which satisfying shape each language picks carries a caller-facing API dimension and is
not settled here.

`[CONFLICT: four of the SDK sleep paths give the caller no handle today — TypeScript's multipart
upload and `DownloadURL` hop 1, Ruby, and Python's sync client — and all four carried the exposure
before the status rule, since each honoured Retry-After on its 429 path already; the status
convergence widened it rather than introducing it. Per-path inventory and remedies in #775.]`

Strictly, none of those four is *uninterruptible*: a signal on the main thread, or `Thread#raise`
from another, will break any of them. What they lack is a cancellation handle the caller can **hold**,
and the requirement above is about the handle, not about whether the platform can ever intervene.

**Where the seven stand against this section**, stated as which clause is still open rather than as a
per-SDK inventory, which changes as work lands and belongs in #775: the status gate is converged in
all seven loops (§7 and §14 hop 1 alike, `retry.json` and `downloads.json` pin it); the added-jitter
term is gone; `retry_after` is on the error at every status except in Kotlin and Swift (Status
Mapping Algorithm); every parser implements the table, ceiling and sign row included (Parsing
Algorithm); no policy cap remains; and the cancellation handle is owed by the four paths above.

---

## §7. Retry

*Rubric-critical: 2B.4*

### Three-Gate Precedence Algorithm `[conformance]`

Retry eligibility is determined by three sequential gates. All three must pass for a retry to occur.

**Gate 1 — HTTP method default:**

| Method | Default Retry | Rationale |
|--------|--------------|-----------|
| GET, HEAD | retryable | Read-only, naturally idempotent |
| PUT, DELETE | retryable | Naturally idempotent |
| POST | NOT retryable | May create duplicate resources |

**Gate 2 — Idempotency override (POST only):**

If `behavior-model.json` marks an operation with `idempotent: true`, the POST becomes retryable. So does a POST that carries an `Idempotency-Key` while its client's API origin is known to honour keys, read at each retry decision (§13 "Idempotency Keys"): every attempt carries the call's one key. The `retry` block present on non-idempotent POSTs is **inert metadata** until then — it describes what retry parameters apply once the operation is retryable, but does not activate retry. The `idempotent` flag and that per-origin support are the only gates for POST retry eligibility.

**Gate 3 — Error retryability:**

The error must be retryable. Two categories qualify:

- **HTTP status retry:** Response status is in the operation's **declared** retryable set. `behavior-model.json` specifies `retry_on: [429, 503]` for every operation but three, which declare `retry_on: [503]` because their 429 is a verdict (no `Retry-After`; re-asking cannot change the answer), not throttling: `UpdateProjectClientAccess`, whose 429 is the account seat limit, and `CreateEmbed` and `CreateLinkPreview`, whose 429 refuses new embeds or previews for the rest of the hour. The declared set is **exhaustive**: a status outside it — including 500, 502, and 504 — is not retried and is surfaced to the caller on the first attempt. An implementation may still *classify* those statuses as retryable in its error taxonomy (§6); that is a caller-facing hint and must not widen the transport's gate.
- **Network error retry:** Connection failures, timeouts, and DNS errors (no HTTP response received) are retryable. These correspond to `BasecampError(code: "network", retryable: true)` in §6. **Divergence:** **Go, Python, Swift, TypeScript, Kotlin, and Rust** retry network errors for retry-eligible operations — including idempotent mutations — with Swift, Go, TypeScript, Kotlin, and Rust gating on operation idempotency, so a non-idempotent POST is attempted once. TypeScript additionally treats caller aborts and request timeouts as terminal, Rust treats a per-attempt transport timeout as terminal (its shipped transport tells one apart from other connection failures), and Kotlin carves out the whole-request time budget (Ktor's `HttpRequestTimeoutException`): once the caller's configured request timeout has elapsed, the failure surfaces without retry. **Ruby** retries network errors too, but only on GET: its transport routes every non-GET to a single-attempt path, so no mutation ever sees a network retry. The spec prescribes network error retry as the target behavior.

**Non-retryable statuses (never retry regardless of method):** 401, 403, 404, 400, 422.

**Gate 3 consumption `[CONFLICT]`.** Gates 1 and 2 read `behavior-model.json`. Gate 3's parameters
are consumed unevenly:

| | Gates status retry on the declared `retryOn` | Honors a caller asking for *fewer* attempts than the operation declares |
|---|---|---|
| Go | yes | yes — `min(caller_cap, operation_max)` |
| Python | yes | yes — `min(caller_cap, operation_max)` |
| TypeScript | yes | n/a — exposes no numeric cap (only `enableRetry`), so the operation value is the only input |
| Swift | yes | n/a — exposes no numeric cap (only `enableRetry`) |
| Kotlin | yes | yes — `min(caller cap, operation max)`, with the cap coerced to at least one attempt |
| Rust | yes | yes — `min(caller cap, operation max)`, cap floored at one attempt |
| Ruby | yes for governed GETs — a status-bearing error retries exactly when the declared `retryOn` says so; the error taxonomy's 500/502/504 classification neither widens nor vetoes the declared set. Status-less network errors keep the taxonomy's judgment | yes — governed GETs are bounded by `min(caller cap, operation max)`; Ruby's transport is GET-only, so mutations never reach the retry loop |

TypeScript and Swift expose no numeric cap, so the operation value is the only attempts input there;
every SDK with a cap now resolves it as a ceiling (#485).

**Ungoverned traffic.** A transport may carry requests that are not Smithy operations — today the
Launchpad authorization request. Those carry no behavior-model metadata, and the declared policy
must **not** be applied to them: they keep whatever contract the SDK gives non-generated traffic.
Python enforces this structurally — `get_absolute()` passes no operation id, so both the status gate
and the attempt ceiling no-op — and pins it with sync and async regressions that fail if generated
policy ever reaches OAuth traffic.

**Enforcement.** `scripts/check-retry-metadata-parity.py` asserts every SDK's emitted per-operation
retry metadata equals `behavior-model.json`, and records which fields each SDK actually consumes at
runtime. It deliberately does not assert *effective behavior* parity, since Ruby's GET-only
transport is intentional. Effective Gate 3 behavior is pinned by tests in Go, Python, TypeScript,
Kotlin, and Ruby.

### Cross-SDK Divergence `[CONFLICT]`

- **TypeScript** implements the three-gate algorithm with the retry loop beneath the openapi-fetch middleware chain (the client's custom `fetch`), so attempts run to each operation's declared `retry.max` and network errors retry under the same idempotency gate; caller aborts and request timeouts are terminal. **Kotlin** implements the three-gate algorithm for both HTTP status and network-error retries (POST retries only when `idempotent: true`, full exponential backoff): one eligibility gate covers both failure shapes, with the whole-request timeout (Ktor's `HttpRequestTimeoutException`) deliberately not retried and auth headers re-attached per attempt.
- **Go** implements the three-gate on its generated operation path: it retries operations classified idempotent at generation time — GET/HEAD by method, plus any operation carrying `x-basecamp-idempotent` (the naturally-idempotent PUT/DELETE mutations like `UpdateProject`/`TrashProject`, and the flagged-idempotent POSTs like `CompleteTodo`) — with exponential backoff; non-idempotent operations (e.g. `CreateTodo`) are single-attempt. The separate hand-written `doRequestURL` helper remains GET-only for ordinary retries, with a mutation-specific single re-attempt after successful 401 token refresh.
- **Ruby** is stricter: only GET retries; all non-GET methods do not retry. Governed GETs (those carrying their canonical operation ID) are bounded by the per-op ceiling and status-gated on the declared `retryOn`; ungoverned GETs (`get_absolute`, OAuth discovery) keep the taxonomy-driven pre-metadata status contract, under the same floored caller cap. Ruby is acceptably conservative.
- **Swift** implements the three-gate algorithm: the transport retries only when the method is naturally idempotent (GET/HEAD/PUT/DELETE) **or** the operation is marked `idempotent: true`, so non-idempotent POSTs like `CreateProject` are attempted exactly once while the ten idempotent POSTs (`CompleteTodo`, `CreateBookmark`, `CreateBubbleUp`, `EnableCardColumnOnHold`, `PauseQuestion`, `PrioritizeAssignment`, `RecordProjectVisit`, `SpotlightRecording`, `Subscribe`, `SubscribeToCardColumn`) keep retrying. The gate covers both retry paths — HTTP status (`429`/`503`) and network errors — so Swift retries network errors but only for retry-eligible operations. A network error is classified by *meaning*, not by type: a `Transport` that reports connectivity failure as the SDK's own `BasecampError.network` reaches the retry branch exactly as a raw `URLError` does (#567). `Transport` is `public`, so that normalization is the natural implementation and must not be the one that disables retry. Any other `BasecampError` out of the transport (`.auth`, `.usage`, `.api`, …) stays terminal on sight, and the non-HTTP-response guard raises a distinct internal error so a deterministic programming fault is never mistaken for a transport blip. `BaseService` threads the per-operation flag from generated `Metadata` into the transport; the naturally-idempotent method set is allowlisted so PATCH/OPTIONS and future methods stay fail-closed.
- **Rust** implements the three-gate algorithm on the generated route table: every generated method hands the transport its operation's full `(max, base_delay_ms, backoff, retry_on)` tuple and idempotency flag, so status retries run to the declared set and ceiling, non-idempotent POSTs are single-attempt, and network errors retry under the same idempotency gate — except a per-attempt transport timeout, which is terminal (§14's carve-out, applied in the main loop the download hop inherits it from). The caller's `max_retries` is a total-attempt cap (`u32`, so it cannot be negative) floored at one and intersected with the operation's `max`; the backoff term saturates in the log domain, and `Retry-After` is honoured at every retryable status, parsed as seconds or an IMF-fixdate (rounded up) and saturating at 2,147,483,647.
- The spec prescribes the three-gate algorithm.

### Retry Algorithm

```
FUNCTION executeWithRetry(request, retry_config) → Response
  -- retry_config has fields: max_attempts, base_delay_ms, retry_on, backoff.
  -- These map to behavior-model.json fields: retry.max → max_attempts,
  -- retry.base_delay_ms → base_delay_ms, retry.retry_on → retry_on.

  1. Determine retry eligibility:
     a. method = request.method
     b. If method is POST:
        - Look up operation in behavior-model.json by operationId
          (the generated service passes the operationId directly as
          the behavior-model.json key)
        - If operation.idempotent ≠ true → retry_config = NO_RETRY_CONFIG (max_attempts=1)
     c. If method is GET, HEAD, PUT, DELETE → use retry_config as passed
        by the caller (the generated service provides per-operation
        retry_config from behavior-model metadata; DEFAULT_RETRY_CONFIG
        is the fallback when no per-operation config exists)

  2. last_error = null
     last_response = null

  3. For attempt = 0 to retry_config.max_attempts - 1:
     a. Invoke hooks.on_request_start(RequestInfo{method, url, attempt+1}).
     b. Execute request → (response, error).
        - On success: last_response = response, last_error = null.
        - On network error: last_response = null, last_error = error.
     c. Construct request_result: RequestResult from last_response (or from last_error for network errors).
     d. Invoke hooks.on_request_end(RequestInfo{method, url, attempt+1}, request_result).

     e. If last_error (network error):
        - If attempt == retry_config.max_attempts - 1 → raise last_error.
        - Else → go to step 3h (skip status check, no Retry-After header).
     f. If last_response.status NOT IN retry_config.retry_on → return last_response.
     g. If attempt == retry_config.max_attempts - 1 → return last_response.

     h. Calculate delay:
        - If last_response exists and has valid Retry-After header →
          delay = parsed value × 1000 (Retry-After is in seconds; delay is in ms).
        - Else → delay = backoff formula (see below).
     i. retry_error = if last_response, construct BasecampError from HTTP status;
        if network error, use last_error.
     j. Invoke hooks.on_retry(RequestInfo{method, url, attempt+1}, attempt+2, retry_error, delay).
        -- RequestInfo.attempt = attempt+1: the 1-based attempt that just failed
        --   (1 = initial request failed, 2 = first retry failed, etc.)
        -- Standalone attempt = attempt+2: the 1-based attempt about to happen
        --   (2 = about to do first retry, 3 = about to do second retry, etc.)
        -- This matches shipped SDKs: all seven pass the failed attempt in
        -- RequestInfo and the next attempt number as the standalone parameter.
     k. Sleep delay ms.
     l. Refresh auth headers (token may have been refreshed during sleep).
END
```

The loop always terminates via step 3e (raise on network error), 3f (return non-retryable response), or 3g (return on exhaustion). `on_request_start`/`on_request_end` are invoked per attempt within the loop; `on_operation_start`/`on_operation_end` are invoked by the calling layer (generated service method), not by the retry transport.

### Backoff Formula

```
delay = min(base_delay_ms * 2^(retry_index), MAX_BACKOFF_DELAY_MS) + random(0, max_jitter)
```

Where `retry_index` is the 0-indexed retry count (first retry = 0, second retry = 1, etc.). In the `executeWithRetry` loop, `retry_index = attempt` — when the initial request (attempt=0) fails and reaches step 3h, it computes the delay for the first retry using `2^0 = 1×base_delay_ms`. Default constants (from `retry_config` or Config):
- `base_delay_ms` = 1000 (from `retry_config.base_delay_ms`)
- `max_jitter` = 100ms (from Config; not part of `retry_config` — sourced from the client's Config RECORD)
- `MAX_BACKOFF_DELAY_MS` = 30,000 (30s) — the ceiling on the backoff term, below

Retry-After header value takes precedence when present and valid, at every status this loop reaches
(§6 "Retry-After Honouring").

**Composition (§6 "Composition is per-loop"): a valid `Retry-After` REPLACES this formula.** Step 3h
computes one branch or the other and never a sum, so neither the `2^(retry_index)` term nor the
`random(0, max_jitter)` term is present in a server-directed delay. This loop's answer is stated here
because §6 deliberately supplies no default: a delay loop that does not state its composition is
under-specified rather than governed by this one.

### Backoff Ceiling `[CONFLICT]`

The backoff term is **saturating**: it grows exponentially up to `MAX_BACKOFF_DELAY_MS`
and then stops. This is a correctness requirement, not a politeness one — an unbounded
`2^n` is not merely a long sleep, it is a different failure in every host language, and
each of the six SDKs demonstrated one before #577:

| Overflow shape | SDKs | What actually happens |
|---|---|---|
| Signed 64-bit wrap | Kotlin (`1L shl`), Go (`1<<`) | The product goes negative and the sleep primitive treats a non-positive delay as "no delay" — the client tight-loops against a server that is already answering 429/503, which is the exact traffic pattern backoff exists to prevent |
| Trap on overflow | Swift (`UInt64` multiply) | The process **crashes**. Swift's `<<` is a smart shift, so an over-shift silently yields `0` (tight loop), but at `1 << 63` the multiply overflows `UInt64` and traps |
| Saturate to infinity | TypeScript (`Math.pow`) | `Infinity` reaches `setTimeout`, which clamps an out-of-range delay to **1ms** — a tight loop again |
| Unbounded integer | Python (`2 **`), Ruby (`2**`) | No wrap: the multiplier becomes an arbitrary-precision bignum. Python raises `OverflowError` converting it to a float; Ruby coerces to `Float::INFINITY` and `sleep` never returns |

Requirements:

1. **Saturate, never wrap, never diverge.** An implementation must not evaluate an
   unbounded `2^retry_index`. Compare against `MAX_BACKOFF_DELAY_MS / base_delay_ms`
   *before* multiplying — either the multiplier itself, or, where the power is the
   thing that overflows, the exponent against the point at which the term first
   reaches the ceiling. That keeps every intermediate inside the host's numeric range
   **and** lands the term on the ceiling.

   A **fixed** exponent cap followed by `min(base × 2^capped, MAX_BACKOFF_DELAY_MS)`
   is not an acceptable substitute, however generous the cap looks. It bounds the
   intermediate but not the *outcome*: for a base delay small enough that
   `base × 2^cap < MAX_BACKOFF_DELAY_MS`, the term plateaus below the ceiling for
   every subsequent attempt instead of saturating at it. At `base_delay_ms = 1e-30`
   a cap of 64 pins every attempt from the 65th onward at ~1.84e-11s — which is
   requirement 1's tight loop, not a fix for it.

   The bound must be derived from the base **without overflowing its own
   arithmetic**. `MAX_BACKOFF_DELAY_MS / base_delay_ms` is itself infinite once
   `base_delay_ms` drops below `MAX_BACKOFF_DELAY_MS / MAX_FLOAT`, and falling back
   to a fixed exponent there fails in the mirror direction: the term saturates
   **early**, returning the ceiling at an attempt whose specified value is still far
   below it. Compute the crossing in the log domain (`log2(ceiling) - log2(base)`)
   and scale the term directly — `ldexp`, or repeated bounded multiplication where
   the host has no `ldexp` — so no fixed exponent cap is needed at all. Saturating
   early is as much a deviation as plateauing: the term must track
   `base × 2^retry_index` at every attempt below the ceiling and equal the ceiling
   at every attempt at or above it.
2. **The ceiling bounds the backoff term, not the total sleep.** Jitter is added after
   clamping, so the longest single backoff sleep is `MAX_BACKOFF_DELAY_MS + max_jitter`.
   This matches Go's generated client, which has capped at `RetryConfig.MaxDelay = 30s`
   since it was first templated; 30s is adopted as the cross-SDK constant because it is
   the one value already shipping.
3. **The ceiling applies to `linear` and `constant` backoff too**, and therefore to
   `base_delay_ms` itself: a caller configuring a base delay above the ceiling gets the
   ceiling. The rule is "no single computed backoff sleep exceeds `MAX_BACKOFF_DELAY_MS`",
   with no carve-out for the first one. No shipped configuration approaches it —
   `behavior-model.json` tops out at `base_delay_ms: 2000`, and the default three
   attempts never compute past `2000 × 2 = 4000ms`, so the ceiling is unreachable on
   default paths and changes no shipped behavior.
4. **`Retry-After` is exempt.** It is server-directed and takes precedence per step 3h,
   at every status that step reaches (§6 "Retry-After Honouring"); the ceiling governs
   the locally-computed formula only, and step 2's jitter is part of that formula rather
   than an addend on a server-directed delay. The one bound on it is
   `MAX_RETRY_AFTER_SECONDS`, applied in the parser (§6 "Retry-After Parsing Algorithm"),
   plus whatever a host's timer cannot schedule below that — TypeScript's clamp to the
   2,147,483,647 ms `setTimeout` accepts — applied at the sleep. A **policy** cap is a
   different thing and is not permitted: Swift's former 86,400 s clamp was one (the
   `UInt64` nanosecond trap it cited sits five orders of magnitude higher, and the parser
   ceiling already keeps the product inside `UInt64`), and is gone. The
   exemption is not unconditional: §6 requires the honoured delay to be awaited through
   the caller's cancellation primitive, and that requirement — not a number — is what
   stands in for a policy cap here.

**Reachability.** Every SDK exposes a path to a high attempt count: Kotlin's builder
validates `maxRetries >= 0` with no upper bound, Go's `WithMaxRetries` only rejects
`n < 0`, Rust's `max_retries(u32)` cannot be handed a negative and has no upper bound, and Python/Ruby take a caller cap that is intersected with — never raised
above — the per-operation max, so a caller who *lowers* the cap is fine but the
operation ceiling itself is whatever `behavior-model.json` says. Reaching the overflow
needs a long genuine failure streak, so this is a robustness gap rather than a live
incident; the consequences (crash, tight loop, infinite sleep) are severe enough that
the gate belongs in the spec rather than in six independent judgment calls.

### Default and No-Retry Configs

```
RECORD DEFAULT_RETRY_CONFIG
  max_attempts : 3
  base_delay_ms : 1000
  backoff      : "exponential"
  retry_on     : [429, 503]
END

RECORD NO_RETRY_CONFIG
  max_attempts : 1
  base_delay_ms : 0
  backoff      : "constant"
  retry_on     : []
END
```

### behavior-model.json Retry Patterns

All `346` operations in `behavior-model.json` use `retry_on: [429, 503]`, except `UpdateProjectClientAccess`, `CreateEmbed` and `CreateLinkPreview` (`[503]` — each one's 429 is a verdict, the seat limit or an hourly limit on new embeds or previews, §7 Gate 3). <!-- @operation-count --> Four `(max, base_delay_ms)` patterns exist:
- `(1, 1000)` — `ReplaceScheduleEntryOccurrence`, never resent. A PUT is retryable by method (Gate 1), but a saved change has already split the series, so a resend answers 404 or a redirect, or splits it again. An app executor sees this as `maxAttempts` 1 and must not resend either
- `(2, 1000)` — most create operations
- `(3, 1000)` — most read/update/delete operations
- `(3, 2000)` — `CreateAttachment`, `CreateCampfireUpload`, `CreateDirectUpload`, `UploadDirectUpload` (file uploads)

---

## §8. Pagination

*Rubric-critical: 2C.5*

### ListResult RECORD

```
RECORD ListResult<T>
  items : List<T>    -- the items (may extend Array, wrap List, or use language-appropriate collection)
  meta  : ListMeta
END

RECORD ListMeta
  total_count : Integer   -- from X-Total-Count header; 0 if absent
  truncated   : Boolean   -- true only when items beyond those returned were available: a next Link was present or excess items were discarded. Landing exactly on the final item is not truncation.
  next_url    : String?   -- URL of the next page when truncated; not populated by all SDKs (optional field)
END
```

### Link Header Parsing Algorithm `[conformance]`

```
FUNCTION parseNextLink(linkHeader: String?) → String?
  1. If linkHeader is null or empty → return null.
  2. Split linkHeader by ",". (Basecamp's API does not produce URLs with bare commas in Link headers, so naive comma splitting is safe. A general-purpose implementation could use RFC 8288-aware parsing.)
  3. For each part:
     a. Trim whitespace.
     b. If part contains 'rel="next"':
        - url ← extractAngleBracketed(part)
        - If url is not null → return url.
        - Otherwise CONTINUE to the next part. A part that says rel="next" but
          carries no extractable URL must NOT suppress a well-formed part after
          it: the return value feeds `truncated`/`hasMore`, so short-circuiting
          to null there reports "no further pages" for a list that has them.
  4. → null (no next link found).
END

FUNCTION extractAngleBracketed(part: String) → String?
  1. cursor ← 0.
  2. Loop:
     a. start ← offset of "<" at or after cursor. If none → return null.
     b. end ← offset of ">" at or after start + 1. If none → return null.
     c. If end > start + 1 → return the substring strictly between them.
     d. Otherwise the pair is an empty "<>" → cursor ← start + 1, continue.
END
```

Two properties this shape is required to have, both of which an implementation
can lose without failing any well-formed-input test:

- **Leftmost-match parity with `/<([^>]+)>/`.** Step 2d skips an empty `<>`
  rather than returning `""`, because `[^>]+` requires at least one character
  and so the regex moves on to the next `<`. Verified exhaustively over
  `{<,>,a,b}^≤8`.
- **Linear time.** Step 2b must search for `>` from *after* the `<`, never from
  the start — searching from 0 is both quadratic and, when a `>` precedes the
  `<`, silently wrong. The offsets must also be O(1) to compute: bytes, UTF-16
  code units, or flat code points. A *character* offset into a variable-width
  string is O(offset) in some runtimes, which makes step 2d quadratic on any
  header carrying a non-ASCII byte.

### Auto-Pagination Algorithm `[conformance]`

```
FUNCTION paginate(initial_response, max_pages, max_items?) → ListResult<T>
  1. Parse first_page_items from initial_response body.
  2. total_count = parse X-Total-Count header (0 if absent).
  3. all_items = first_page_items.
  4. If max_items set and all_items.length ≥ max_items:
     a. has_more = parseNextLink(initial_response.headers["Link"]) ≠ null OR all_items.length > max_items.
     → ListResult(all_items[0:max_items], meta: {total_count, truncated: has_more}).

  5. response = initial_response.
  6. For page = 1 to max_pages - 1:
     a. raw_next_url = parseNextLink(response.headers["Link"]).
     b. If raw_next_url is null → break.
     c. next_url = resolveURL(response.url, raw_next_url).
     d. Validate same-origin (see below). If fails → ⊥ BasecampError.
     e. response = authenticatedFetch(next_url).
     f. Parse page items, append to all_items.
     g. If max_items set and all_items.length ≥ max_items:
        a. has_more = parseNextLink(response.headers["Link"]) ≠ null OR all_items.length > max_items.
        → ListResult(all_items[0:max_items], meta: {total_count, truncated: has_more}).

  7. truncated = parseNextLink(response.headers["Link"]) ≠ null.
  8. → ListResult(all_items, meta: {total_count, truncated}).
END
```

### Pagination Variants

Three response shapes exist across the API:

| Variant | Response shape | Extraction |
|---------|---------------|------------|
| **Bare array** | `[item, item, ...]` | Parse body as array |
| **Keyed array** | `{"events": [item, ...]}` | Extract items from named key |
| **Wrapped response** | `{"wrapper_field": ..., "events": [item, ...]}` | Return wrapper fields + paginated items from named key |

The variant is determined at code-generation time from the OpenAPI response schema and encoded in the generated service method (via `x-basecamp-pagination` extension or response schema analysis). The extension's `style` decides whether a walk is generated at all: `link` produces the Link-following, page-flattening variants above, and `cursor` produces none — one call answers one page carrying its own opaque position, which is the only thing a consumer may persist, and flattening would swallow every one. Every service generator refuses any other value rather than reading it as unpaginated.

**Wrapped response pagination:** For endpoints that return a wrapper object with a paginated array inside (e.g., `personProgress` returns `{person, events: [...]}`), the generated service method paginates the embedded array while preserving the wrapper fields from the first page. The `paginate` algorithm above handles item extraction; the wrapping/unwrapping is a code-generation concern, not a transport concern. See `typescript/src/generated/services/reports.ts` and `go/pkg/basecamp/timeline.go` for reference implementations.

### The `page` Query Parameter `[conformance]`

Operations whose Basecamp endpoint honors `?page=` accept a `page` query
parameter. **A positive `page` selects exactly that page. It is not a starting
offset.** In every SDK:

- the operation issues **exactly one** request;
- it returns **only** that page's items;
- the `Link: rel="next"` header is **not** followed;
- `ListMeta.truncated` is true when that page carried a next link (or when
  `max_items` dropped items from it), because items beyond those returned were
  available;
- `ListMeta.total_count` comes from `X-Total-Count` as usual.

This is about a `page` the caller passes. One that the operation's own URI fixes
(`ListMyCompletedAssignments` sends `?page=1`, which is what makes Basecamp page
that route) is only where the walk starts, and the walk follows `Link` from it.

Absent, `0`, and negative all mean the same thing: auto-paginate the whole
collection per the algorithm above. `page` and `max_items` compose — the cap
still trims the selected page, and dropping items from it is itself truncation
— but `max_items` is not itself a page selector: it caps *items*, so it
collapses to a single request only when the cap does not exceed that page's
item count, which requires the caller to know the server's page size.

One qualification for Go, whose `max_items` analog is a per-operation `Limit`
with a **nonzero default** on several services (`DefaultTodoLimit` and
friends): only an explicitly-set positive `Limit` trims a pinned page. The
default must not, because a caller who asked for page 3 asked for page 3, not
for its first 100 items. The other six SDKs have no such default — an absent
`max_items` is uncapped — so the rule reads identically in all seven: whatever
cap the caller set applies to the page they pinned.

```
FUNCTION paginate(initial_response, max_pages, max_items?, page?) → ListResult<T>
  0. If page is set and page > 0:
     a. items = parse first_page_items from initial_response body.
     b. dropped = max_items set (explicitly, not a per-operation default)
        AND items.length > max_items.
     c. truncated = dropped OR parseNextLink(initial_response.headers["Link"]) ≠ null.
     d. → ListResult(dropped ? items[0:max_items] : items,
                     meta: {total_count, truncated}).
  ... otherwise continue with step 1 of the algorithm above.
END
```

Three carve-outs, so the rule is not read as universal:

- `ListWebhooks`, `ListMessageTypes`, `ListChatbots`, `ListPingablePeople`, `ListQuestionAnswerers`, and `ListUploadVersions` carry the link-style pagination trait but declare **no** `page` parameter: their Basecamp index actions return the whole collection rather than paginating, so there is no page to select. Where an SDK's shared pagination options type still admits a `page` (TypeScript, Kotlin, Swift), passing one on those operations changes nothing — the responses carry no next link to suppress.
- `GetMyNotifications` and `GetOverdueTodos` declare `page` but carry **no** pagination trait, so no SDK follows links for them and this section is inapplicable — each returns the page you asked for, in all seven. Both answer with an object of several arrays, which no pagination `key` can name. Go's `OverdueTodos` reports the unfollowed next page in `Meta.Truncated`.
- `PollEvents` and `PollInbox` carry the trait with `style: "cursor"` and declare no `page`, and this section is inapplicable to them from the other side: no walk is generated, so there is no page to pin within one. They page by the envelope's opaque `position`, never by number — §23 "Wire Operations".

**How each SDK learns the pinned page.** The paginator reads it from whichever
representation it already holds, so no SDK carries a second copy that can drift
from the query string actually sent:

| SDK | Source of the pinned page |
|-----|---------------------------|
| TypeScript | `PaginationOptions.page` (generated options interfaces extend it) |
| Kotlin | `PaginationOptions.page`, via the generated `toPaginationOptions()` |
| Swift | `PaginationOptions.page`, passed by the generated service method |
| Rust | `PaginationOptions.page`, passed by the generated service method |
| Python | the outgoing `params` dict (`selects_single_page`) |
| Ruby | the outgoing `params` hash (`single_page_selected?`) |
| Go | the hand-written wrapper's `opts.Page` (or `page` argument) |

Before #566 this held only in Go: `page` rode in the query string of the *first*
request while every subsequent request came from the `Link` header, so in the
other five SDKs `page: 3` of a 100-page collection issued 98 requests and
returned pages 3..N concatenated. Go escaped it because its hand-written
wrappers short-circuited before the follow loop when `Page > 0`. #566 converged
the five on Go's semantics; #570 closed the last Go hole (`GaugesService.List`
and `ListNeedles` took no options struct, so `page` could not reach the wire).

### Single-Page Reads `[conformance]`

The walk above suits a caller that wants the whole collection now. A caller that
stores and revalidates one page at a time — a stale-while-revalidate cache, an
infinite-scroll view, an agent that reads until it has enough — needs the
opposite: one request per call, that page's items, and a handle on the next page
it can persist and hand back later. Every operation whose
`x-basecamp-pagination` style is `link` therefore has a **page sibling** in all
seven SDKs, named after its walking method with `Page` appended in the
language's idiom: `listPage` / `list_page` / `ListPage`,
`listForProjectPage`, `progressPage`, and so on. A generator refuses an
operation whose sibling name collides with another method of the same service.
Cursor-style operations (`PollEvents`, `PollInbox`) get none: each call already
answers one page with its own position (§23).

```
RECORD Page<T>
  items       : List<T>    -- this page's items, decoded as the walk decodes them
  next        : String?    -- the continuation for the page after this one; null on the last page
  total_count : Integer?   -- X-Total-Count; null when the header is absent
  has_next    : Boolean    -- next ≠ null
END
```

A wrapped operation (`GetPersonProgress`) returns the wrapper its walking method
returns, with the paginated member as a `Page` of that page's items in place of
the walk's `ListResult`: the wrapper fields are the ones this response carried.

`total_count` differs from `ListMeta.total_count` on purpose: `0` there means
"absent" as well as "empty", and a cache that shows "n of N" needs to tell them
apart. `ListMeta` is unchanged.

**The continuation** is the absolute URL of the next page: the `rel="next"`
target of this response's `Link` header (parsed as above), resolved against
the URL this response answered. It is set whenever the `Link` header has a
`rel="next"` target and is null only on the last page; `ListMeta` may leave
its `next_url` unset, but this primitive always reports the next page. It is a
plain string, so a caller persists it as is and passes the same string back.
It is opaque to callers: its form may change, and nothing but the page sibling
of the operation that produced it should read it.

```
FUNCTION readPage(operation, params, continuation?) → Page<T>
  1. If continuation is null or empty:
       request ← the first request the walking method would build from params
       (path parameters, filters and, where the operation declares one, `page`:
       a positive `page` starts the page reads at that page). A query
       parameter the walking method requires (Search's `q`, ListRecordings'
       `type`) is optional in the page sibling's signature, since a
       continuation carries it; absent here → ⊥ BasecampError(code: "usage")
       before any request. Path parameters stay required.
  2. Otherwise:
       a. Parse continuation as a URL. If it does not parse, or is not absolute
          (no scheme or no host) → ⊥ BasecampError(code: "usage").
       b. If not isSameOrigin(continuation, config.base_url) → ⊥ BasecampError(code: "usage").
       c. If continuation's path is not the path of the request step 1 would
          build from params (its query aside) → ⊥ BasecampError(code: "usage").
       d. request ← GET continuation, verbatim. params' query filters and `page`
          are ignored, and a query parameter the walk requires may be absent:
          the continuation already carries the query of the walk it continues.
     All three checks run before any request is sent.
  3. response ← send request through the operation's ordinary path: the same
     authentication, headers, hooks (OperationInfo names the walking
     operation), retry policy (§7) and error mapping. Exactly one request is
     sent, plus only the retries §7 already allows a GET.
  4. items ← the response's items, extracted per the operation's variant.
  5. raw ← parseNextLink(response.headers["Link"]).
     If raw is null → next ← null.
     Otherwise next ← resolveURL(response.url, raw); if not
     isSameOrigin(next, request.url) → ⊥ BasecampError (the error the walk
     raises for a cross-origin Link).
  6. total_count ← X-Total-Count parsed as a non-negative decimal integer; null
     when the header is absent or is anything else.
  7. → Page(items, next, total_count).
END
```

Rules that follow from it:

- **Hooks.** A page read fires the operation hooks and the request hooks, named
  as the walking operation. It never fires a per-page pagination hook
  (`on_paginate` and the like): that hook reports a walk's progress by page
  number, and a page read is not a walk and, read from a continuation, has no
  page number.
- **A continuation wins.** When one is given, the call's filters and `page`
  are ignored, and each sibling's documentation says so. An empty string is
  the same as none: the first page.
- **No item cap.** A page sibling takes no `max_items` / `Limit`, and Go's
  per-operation `Default*Limit` values do not apply to it: trimming a page and
  then handing out its continuation would skip the trimmed items for good.
- **Both ends are checked.** The continuation is server-written when produced
  and caller-held when followed: a persisted one is input an attacker who can
  write the caller's storage controls. Step 5 refuses a `Link` off the
  request's origin; step 2 refuses a continuation off the configured
  `base_url`'s origin, so credentials are never sent anywhere the client was
  not configured to send them.
- **A continuation is scoped to its call's path.** Step 2c compares the
  continuation's path with the path this call's own path parameters build,
  the account's included, so one saved from project A's list and passed with
  project B's parameters, to another operation, or under another account is
  refused rather than read as if it answered this call. The comparison is
  exact, on each URL's path as its parser reports it, percent-encoding kept:
  every path parameter of a paginated operation is an id, which the server's
  `Link` and the SDK spell alike. The path is all an SDK can see. Two people
  on one account share every path, so a caller that persists continuations
  keys them by identity, operation and path parameters, as it keys the pages
  themselves. Known limitation: a page that answered from another path after
  a redirect hands out a continuation on that path, which the original
  parameters then refuse. For an endpoint whose first page redirects within
  the origin, every follow-up page read is refused, so it can be read only by
  its walk. That is accepted because Basecamp does not redirect API reads; a
  redirecting endpoint would need the check to learn the redirect. Walks are
  unaffected: they follow their own next links through step 5, never step 2.
- **One code path.** Each SDK's walking method reads its first page with the
  same request as the page sibling and follows `Link` with the same
  next-link resolution and same-origin check, so the two cannot disagree about
  what the next page is. For a walk that means: a `page` of 0 or less is left
  out of the first request, and every next link it follows is resolved against
  the URL that answered and checked against the URL requested for that page
  (step 5).

| Variant | Sibling returns |
|---------|-----------------|
| Bare array | `Page<Item>` |
| Keyed array | `Page<Item>` of the keyed member |
| Wrapped response | the walk's wrapper, its paginated member a `Page<Item>` |

The conformance cases in `pagination.json` tagged `page-read` run the page
siblings of `ListProjects`, `GetPersonProgress` and `Search`. Their dispatch keys are the
operation id with `Page` appended (`SearchPage` takes `q` from the case's
`queryParams` when it names one, and otherwise passes none); the case fields `continuation` (a literal
continuation for the first call, `{origin}` in it standing for the mock
server's origin) and `followNext` (how many times to call again with the
previous page's `next`, passed through its string form) drive them, and `responseMeta` reads `itemCount`, `hasNext`, `totalCount` and
`next` — the last with the mock server's origin written as `{origin}`.

### Same-Origin Validation Algorithm `[conformance]`

```
FUNCTION isSameOrigin(a: String, b: String) → Boolean
  1. Parse a and b as URLs.
  2. If either parse fails → return false.
  3. If either has no scheme → return false.
  4. Compare: scheme (case-insensitive) AND normalizeHost (case-insensitive).
  5. → true if match, false otherwise.
END

FUNCTION normalizeHost(url: URL) → String
  1. host = url.hostname (lowercase).
  2. port = url.port.
  3. If port is empty → return host.
  4. If scheme is "https" and port is 443 → return host (strip default port).
  5. If scheme is "http" and port is 80 → return host (strip default port).
  6. → host + ":" + port, with an IPv6 host in brackets ("[::1]:8080"), so a
     host whose last group looks like a port never equals another host on
     that port.
END
```

Cross-origin pagination Link headers are rejected to prevent SSRF and token leakage. `[conformance]`

The URL a next link is checked against is the one the SDK requested, which it built itself,
never one an executor (§13) or its transport reports: a response can carry the executor's own
request, with no redirect history behind it. A walk's first page is on the client's base
origin and every hop must match the one before, so a walk stays on that origin throughout. A
page read checks its continuation as Single-Page Reads step 2 says.

Protocol downgrade (HTTPS → HTTP) in Link headers is also rejected. `[conformance]`

---

## §9. Security

*Rubric-critical: 3C.1*

### HTTPS Enforcement `[conformance]`

All API requests must use HTTPS. Exception: localhost addresses are permitted for development and testing. Conformance tests verify the general rule (non-localhost HTTP rejected) and basic localhost exemption.

**Localhost carve-out** `[static]` — the following are recognized as localhost (only `localhost` is conformance-tested; the remaining forms are `[static]` contract):
- `localhost` (exact) `[conformance]` — all SDKs
- `127.0.0.1` — all SDKs
- `::1` — Go, Ruby, TypeScript (Swift, Kotlin, and Rust require bracket-wrapped URL form `http://[::1]:...`; bare `http://::1` does not parse as a valid URL in any of the three — Rust's `url` crate refuses it)
- `[::1]` (bracket-wrapped IPv6) — Go, Ruby, TypeScript, Swift, Kotlin, Rust
- `*.localhost` (any subdomain, per RFC 6761) — all SDKs (Swift's `isLocalhost` and Kotlin's `isLocalhostHost` both match the `.localhost` suffix)

Client construction with a non-HTTPS, non-localhost base URL must fail with `BasecampError(code: "usage")`, unless its host is a configured development host (below). `[conformance]`

### Development Hosts `[conformance]`

A client may be configured with a set of **development hosts** that may use plain `http` as localhost does: Go `WithDevelopmentHTTPHosts(...)`, TypeScript `developmentHttpHosts`, Ruby and Python `development_http_hosts`, Rust `ClientBuilder::development_http_hosts`, Swift `BasecampConfig(developmentHTTPHosts:)`, Kotlin `developmentHttpHosts`. It exists for a mobile app on a physical device testing against a local Basecamp over a LAN name (`http://3.basecamp.<ip>.nip.io:3001`), which no localhost form can reach. It is the SDK's counterpart of the platform's own opt-in — App Transport Security's `NSExceptionDomains`, Android's `network_security_config` `domain-config cleartextTrafficPermitted` — and an app sets both, in debug builds only.

- **Opt-in, code only.** Empty by default. Never read from an environment variable or a config file, so nothing outside the app's own code can open cleartext.
- **Exact host match.** Case-insensitive, compared against the host the transport's own URL parser yields (userinfo and port excluded). No wildcards and no suffix rule: listing `3.basecamp.10.0.1.1.nip.io` admits neither `storage.3.basecamp.10.0.1.1.nip.io` nor any other host. An entry carries no scheme, port, path or userinfo, and any port on a listed host is accepted. A malformed entry fails construction with `usage` (Go panics, as it does for every configuration failure, §3).
- **HTTPS exemption only.** A listed host is excused from the HTTPS requirement wherever localhost is: the base URL (§2), an absolute `http://` request URL that is same-origin with the base (§3 `buildURL` step 2a), a download's hop 2 (§14) after a plain-`http` hop 1 (a hop 1 over `https` never downgrades to a listed host), and, in Go, the Event Feed's base origin and `ws://` cable URL (§23). It is never excused from an origin check: a pagination link, continuation, server-provided link (§24), redirect or credential-attach guard that requires the base origin still requires it, so a different listed host is cross-origin like any other and never receives the credential. Cross-origin redirects are still stripped of credentials, and an `https` → `http` downgrade is refused as before. Where an SDK lets a localhost URL of any origin past an origin check, that latitude is localhost's alone.
- **Unchanged elsewhere.** The OAuth helpers (§16) take no client configuration and keep the plain localhost rule.
- **Checking an entry first.** An app that builds the list at run time (from a stage, a typed-in host, an account URL) can ask whether an entry would be accepted without constructing a client. Every SDK exposes the check its constructor applies, as the same function, so an app's filter and the SDK's rule cannot drift: Go `CheckDevelopmentHTTPHost(entry)` (a `*ConfigRefusal`, nil when accepted), TypeScript `developmentHttpHostRefusal(entry)`, Ruby `Basecamp::Config.development_http_host_refusal(entry)`, Python `Config.development_http_host_refusal(entry)`, Rust `development_http_host_refusal(entry)`, Swift `BasecampConfig.refusal(developmentHost:)`, Kotlin `BasecampConfig.developmentHttpHostRefusal(entry)`. Each returns a refusal carrying the entry as given and a reason, or nothing when the entry is accepted; a non-string entry, where the language admits one, is refused rather than raised. The constructor fails on an entry exactly when the check refuses it.

Conformance cases in `security.json` (tag `development-hosts`) pin that a listed `http` host constructs and is used, that an unlisted `http` host still fails with `usage` when a different host is listed, that a subdomain of a listed host is not admitted, and that a pagination link to a second listed host is rejected as cross-origin.

### Response Body Size Cap

```
MAX_RESPONSE_BODY_BYTES = 52,428,800  (50 MiB, i.e., 50 × 1024 × 1024)
MAX_ERROR_BODY_BYTES    = 1,048,576   (1 MiB)
```

Go, Ruby, and Rust enforce this limit (Rust in `rust/basecamp-sdk/src/config.rs`). TypeScript, Kotlin, and Swift do not currently enforce it — they rely on the HTTP library's native limits. New implementations should enforce it. `[static]`

### Error Message Truncation `[static]`

```
MAX_ERROR_MESSAGE_LENGTH = 500
```

`[CONFLICT: rubric-audit.json 3C.3 says 1024; all seven SDKs use 500. Code wins.]`

Error messages extracted from response bodies are truncated to 500 units. If the string exceeds the limit, the last 3 units are replaced with `"..."`, so the result is at most 500 units long.

**Unit semantics:** The unit is language-defined: Go (`len()`), Ruby (`bytesize`), Python (`len(s.encode())`), and Rust (`s.len()`) use bytes; TypeScript (`s.length`), Swift (`s.count`), and Kotlin (`s.length`) use character/code-unit length. For ASCII text (which conformance test fixtures use today), these coincide. Unicode truncation semantics are a per-language divergence documented in Appendix F. Note: byte-level truncation (Go/Ruby) can produce invalid UTF-8 mid-codepoint; this is accepted behavior. Python slices bytes too but decodes with `errors="ignore"`, so it drops the partial codepoint instead of emitting it; Rust backs the cut off to the nearest char boundary, so it drops it as well.

The cap is a resource bound and a hygiene measure — it limits how much server text lands in a message. It is not a secrecy control, and it is not asked to be one: the next section says which values must never be rendered at all, and none of them is bounded by a cap.

### Credential-Bearing Values Are Never Rendered `[manual]`

**A value that carries a credential the SDK holds or requested is never rendered — not in an error message, a cause chain, an observability hook's argument (§12), or a log line. A credential-bearing URL is rendered as its origin only, projected from a parse before any library can render the whole; a credential-bearing body is not rendered at all.**

Handing a credential to its owner is not rendering it. `on_refresh(access_token, refresh_token, expires_at)` and an auth strategy returning the token it holds are the credential's own lifecycle, and sit outside this rule; what the rule governs is text that leaves the SDK for someone who did not ask for the secret.

**The trust model, stated once.** The SDK's API peer is Basecamp: §8 and §23 refuse any cross-origin or downgraded URL before a request is issued. It contacts two other hosts, and both are precisely the credential-bearing exchanges — the storage host of §14's hop 2, and the OAuth token and device-authorization endpoints (§16, discovered under issuer binding and free to sit on any `https` origin). Their error bodies can echo what was sent to them (a storage host's `SignatureDoesNotMatch` quotes the signed query it rejected), so neither body is rendered: a hop-2 failure carries the status alone — `download failed with status 403`, which every SDK already does — and an OAuth endpoint failure carries RFC 6749's `error` and `error_description`, truncated, and no other part of the body. `error_description` is rendered deliberately: it is the caller's only diagnostic for an OAuth failure, and the endpoint that could echo a submitted secret into it is the endpoint the SDK handed that secret to — a broken issuer rather than a hostile peer, and under §16's issuer binding, Basecamp's own. Within the API peer, server-chosen text — an error body, a close reason, a reason phrase, a decoder's quotation of a malformed body — reaching a Basecamp customer's log is not a leak, and this document does not treat it as one; the truncation cap above bounds it and that is enough. What must not echo is the SDK's *own* secrets: the material it was issued, or asked for, in order to make requests. That is the whole class, and it is the class #788 was actually about — the §23 stream ticket rides in the mint URL's query string, and Go's `*url.Error` renders the URL it failed on, so a failed dial put a live credential in the logs.

**The secrets are a closed set, and enumerating them is sound.** Four rounds on #788 established that enumerating *destinations* — every log, hook, return path, chain and serializer a value can reach — is an open set that grows with every integration anyone writes. Enumerating *secrets* is the opposite: the SDK creates or requests every one, so the list is complete by construction and grows only when this document adds a credential.

| Secret | Where it travels | What renders it if unguarded |
|---|---|---|
| Bearer token (§4), and any header an auth strategy sets (a session `Cookie`) | `Authorization` header, or the strategy's header | header logging — already covered by Sensitive Header Redaction below; and a transport's refusal of a value it cannot send, which quotes the value whole: Net::HTTP's `ArgumentError`, h11's `LocalProtocolError`, httpx's `UnicodeEncodeError` (its `object`), `Headers.set`'s `TypeError`, Ktor's `IllegalHeaderValueException`. So an SDK whose transport quotes the value (Ruby, Python, TypeScript, Kotlin) refuses it itself, before anything is sent, as `auth_required` with the fixed message "auth strategy set a header that is not a valid header value" (Rust's bearer: "access token is not a valid header value"), no cause and no HTTP status, so it is not taken for a 401 and refreshed; only the strategy's header writes are judged, and anything else the strategy or its token provider raises reaches the caller as it was. Go's net/http names only the header |
| Stream ticket (§23) | query string of the mint URL the cable dials | a transport's rendering of the dial URL: Go's `*url.Error`, a WebSocket library's connect error |
| Signed download URL (§14 hop 2) | the URL itself | a transport's rendering of the hop-2 URL: `httpx`, `URLError`, Ktor, Faraday |
| OAuth token and device-authorization responses (§4, §16) | response bodies — `access_token`, `refresh_token`, `device_code` | a JSON parser quoting the body it could not parse — or retaining it: CPython's `JSONDecodeError.doc` holds the whole document, so chaining that exception chains the body |
| OAuth request bodies (§16) | form bodies — `client_secret`, `code`, `code_verifier`, `device_code`, `refresh_token` | request-body logging. Nothing in this document logs a request body and a transport error renders a URL, never a body; that is the invariant to keep |

The SDK also **holds** credentials at rest that never transit a failure path: the bearer token inside its auth strategy, the OAuth `client_secret` in configuration, and §15's webhook signing secret on the receiver. A held value has nothing to project — it appears in no URL, response body, or transport error — and owes only that no rendering is ever built from configuration, which none is: not an error message, a log line, or a hook argument. (A caller who serializes their own configured client or receiver is publishing their own secret; no library rule reaches that act.) Beyond the table and those held values, nothing the SDK handles carries a credential — an inventory audited by sweep, not assembled from review findings, after three rounds each surfaced a missing row. Request URLs carry none — the token is in the header — which is why §12's `RequestInfo.url` and the pagination hooks may carry the full URL, and why hop 2 fires no request hooks (§14). One input can smuggle a credential into hop 1: `downloadURL` accepts any absolute URL and §14 step 2 preserves its query through the origin rewrite, so a caller who passes a signed storage URL puts its signature on hop 1's request. Hop 1's hook arguments are therefore projected, in every SDK (#837): its URL is rendered as origin and path — no userinfo, query or fragment, which is all an observer needs from a download request — and a transport failure reaches `on_request_end`, `on_retry` and the caller as the fixed network error with its cause projected as below, because a transport's rendering of that failure is the same URL. The wire request keeps the whole URL. Ordinary API requests were once left alone on the ground that their URLs carry no credential, with the projection gated on the download flow. That gate held only as long as nothing else could reach the same transport error, and other paths did — a caller sending a signed storage URL through the generic request primitive, the generic path beneath a projected download flow, a discovered OAuth endpoint — so where a transport writes the URL it failed on into its own error, the projection now sits at the one site that turns that error into the SDK's network error, and applies to every request (#869, #871, #872). The rule there: the text is built from the URL the SDK issued, never from the transport's rendering of it. A URL on the API origin carrying no userinfo renders as scheme, host and path — the token rides in the header and the query is paging and filtering; any other URL, a storage host's or a discovered issuer's, renders as its origin alone, since a storage service can sign the path as readily as the query. Never the query, the userinfo or the fragment, in either case. Rust strips the URL from the reqwest error before it becomes hint or source (`without_url`, #869), rendering nothing; Swift rebuilds `URLError` from its code and the failing URL as origin and path, on every host (#871); Kotlin rebuilds Ktor's timeout exceptions around the projected URL and the budget the SDK itself installed (#872). A transport whose error renders no URL — undici, `Net::HTTP`, httpx — has nothing to project and keeps its diagnostic as the cause. Go's ordinary path keeps the gate: hooks and `ErrNetwork`'s hint carry `*url.Error`'s whole rendering, and only hop 1 of a download is projected.

**An app executor's errors are the app's.** An error an app's executor throws (§13 "Request Executor") is the app's object, passed to the caller unchanged: the SDK neither inspects nor scrubs it, and the app is responsible for what it carries, such as a request with its `Authorization` header. This rule binds the SDK's own executors and transports, which keep the no-credentials guarantee; a download's hop 1 is the one place an app executor's error is still replaced, by the fixed `network` error (§13, §14).

**The rule binds at the sites where the table's values can enter an error, and only there.** Each is a construction site the SDK owns: the cable dial failure (§23), the hop-2 failure (§14), and the OAuth exchange and refresh paths (network failure or unparseable token response) — and the failures *before* a dial as much as the dial itself: a signed `Location` that fails validation or URL construction is the same value, and is rendered the same way. At each, the error is constructed from a *projection* of the value before any library rendering can occur — the parsed URL's origin, or nothing — and the transport's own error is not chained where a caller or a runtime would render it:

- **Projection, not redaction.** Take the origin out of a successful parse and discard the rest; the query the credential rides in is gone before anything can be searched for. Searching the rendered text for the credential is the thing that failed three times in a row on #788 (a value below a length threshold, a percent-encoded form, a query with no `=`), and it cannot work in principle for the ticket, which the contract makes opaque. Where the URL yields no complete origin — it does not parse, or parses without a scheme or a host — the origin component is the fixed token `unparsable`.
- **The cause chain is an egress too.** Chaining the raw transport error so callers can unwrap it hands the URL straight back. Two runtimes attach it without being asked: CPython sets `__context__` at raise time, after the constructor returns, so construct inside the `except` and raise after it, or clear `__context__` at a boundary that runs after the raise. `from None` is **not** sufficient for these values: it suppresses the default rendering but leaves `__context__` populated, and for an unparseable token response that slot holds the `JSONDecodeError` whose `.doc` retains the entire credential-bearing body — a credential in a serializable slot, which the bold sentence forbids. `oauth/exchange.py` and `device.py` rely on `from None` today and owe the stronger form (#788); MRI sets the built-in cause at raise time past any `cause:` keyword the class stores, so pass `cause: nil` at the raise site — `ruby/lib/basecamp/oauth/exchange.rb` already does, for exactly this reason. Where a classifier legitimately reads through the chain (Go's `shouldTripCircuit` looks for `context.Canceled` and `context.DeadlineExceeded`; Swift's `isCancellation` looks for `CancellationError` or `URLError(.cancelled)`), chain the peer-free sentinel or a fresh instance of that type in place of the transport error, so classification survives and the URL does not.
- **A transport error can hold the request itself.** Faraday's `raise_error` builds its status errors from the request env, headers and body included, and `Faraday::Error#inspect` renders it; an adapter or a caller's middleware may attach the env to a transport error too. httpx's errors carry `.request`, and an SDK error kept the `httpx.Response`, whose `.request` is the same. Kept as the cause, or left as MRI's built-in cause or CPython's `__context__` by raising inside the handler, either hands the bearer token, or a token form's `client_secret` and refresh token, to anything that walks the chain. So Ruby and Python keep, as the cause, a fresh instance of the transport error's class with its message and no request (`Basecamp::Error.scrubbed_cause`, `basecamp._security.scrubbed_cause`), map a Faraday or httpx error only after the handler that caught it has ended, and raise with the cause named; Python's error keeps its final response cut from its request. Go's `*url.Error`, undici's errors, the `URLError` Swift rebuilds, the socket errors Kotlin passes through and `reqwest::Error` hold no request headers, and Kotlin keeps no Ktor `ResponseException`.
- **Retention is fine.** Keeping the origin, or a typed failure kind, on the error is encouraged. Keeping the credential-bearing value itself on the error is not, in any field, because any field can be serialized.

**What this deliberately does not do.** It does not prescribe how a close reason, a decoder's message, a reason phrase, or a rejected pagination `Link` is rendered — those are Basecamp's own text, bounded by the cap, and free to be as diagnostic as an SDK likes. It does not restrict what hooks receive beyond the table's values — the download flow's hop-1 projection above is the one place a hook argument is shaped by this rule. It does not ask for a closed vocabulary or a type allowlist. Every one of those was tried on #788 as a way to make a general theory of "peer-derived text" hold across six languages, and each failed because text flow through six languages is an open set. This rule holds because its subject is the short list of values the SDK itself can name — the table above, and nothing outside it. (The list is deliberately not counted in prose: a count restated outside the table is one more constant to drift, and it did, twice, before this sentence learned that.)

**The pre-conformance state, for #788 — resolved by #837.** Before that change, the hop-2 sites in Python (`download.py`), TypeScript (`download.ts`), Ruby (`client.rb`) and Kotlin (`Download.kt`) constructed their network error from the transport's rendering (`f"Download failed: {e}"`, `err.message`, `e.message`, `cause.message`) and chained the raw cause; Go's `ErrNetwork` appended `cause.Error()` as `Hint` and returned it from `Unwrap`. Two pre-dial sites rendered the signed URL before any transport was involved: Ruby's `client.rb` (`redirect to undialable download URL: #{Security.truncate(url)}` — the cap kept a short query intact) and Swift's `HTTPClient.swift` (`Invalid URL: \(url)`); TypeScript's `new URL(location, …)` threw Node's `ERR_INVALID_URL`, which retains its input. Python's `auth.py` refresh path chained its `JSONDecodeError` with `from e`; `oauth/exchange.py` and `device.py` used `from None`, which silences the traceback but still leaves the body-retaining exception in `__context__` (above) — and every Python OAuth transport failure chained the `httpx` error, which retains the request whose form body is the table's last row. Hop-2 non-2xx errors were already status-only in every SDK, and Swift's transport messages were fixed strings that owed only the chain. Ruby's OAuth exchange (`raise ..., cause: nil`, with a comment saying why) was already conformant and was the pattern copied. The §23 dial-failure site is owed by each connector as it is written — none exists yet.

### Sensitive Header Redaction `[static]`

The following headers must be redacted (replaced with `"[REDACTED]"`) before logging:

- `Authorization`
- `Cookie`
- `Set-Cookie`
- `X-CSRF-Token`

Comparison is case-insensitive.

### Bearer Members Render Redacted `[static]`

**A bearer member renders as `[REDACTED]` wherever an SDK prints its own model and request types.** A bearer member is one whose `x-basecamp-sensitive` carries `bearer: true` (Smithy: `@basecampSensitive(..., bearer: true)`): a value whose holder can act with it. Today that is `CreateStreamTicketResponseContent`'s `ticket` and `url` (the ticket opens a stream; the URL carries it) and `token` on `Device`, `CreateDeviceRequestContent` and `UpdateDeviceRequestContent` (an APNs or FCM push token addresses pushes to one install). The member keeps its type and value: reading it, encoding it on the wire and comparing two values are unchanged. An empty or absent value renders as itself, since whether it is set is not the secret.

**Why a flag of its own.** The set is keyed on one predicate in the spec, not a list in each generator. `category: "credential"` was the other candidate, but it already means more than this: it is the closed set the egress rule above governs, and Kotlin withholds whole response bodies for credential-category operations. The push token is `pii` (it identifies an install; it authenticates nothing to Basecamp), and reclassifying it would have widened those behaviours to the device endpoints. `bearer` is independent of category, so the stream ticket is credential and bearer, and the push token pii and bearer.

| SDK | What renders `[REDACTED]` |
|-----|---------------------------|
| Go | The generated types' `Format` (every verb `fmt` hands to it) and `LogValue` (slog), and the same on the hand-written `Device`, `CreateDeviceRequest`, `UpdateDeviceRequest`, `StreamTicket` and `eventfeed.StreamTicket` |
| Kotlin | The generated data class's `toString`; `equals`, `hashCode`, `copy` and serialization stay the data class's |
| Swift | The generated struct's `description`, `debugDescription` and `Mirror` (so `print`, `dump` and string interpolation) |
| Ruby | `Basecamp::Types` classes' `inspect` and `pretty_print` |
| Rust | `Debug` of every `redact` or `bearer` member: each is a `SensitiveString`, a set wider than the bearer one |
| TypeScript, Python | Nothing: an operation answers a plain object or dict, which cannot hide one member without becoming another type |

Ruby's operations answer Hashes, so outside the `Basecamp::Types` classes a Ruby caller has the same limit as TypeScript and Python. What the SDKs hold everywhere instead is their own output: no logger hook line, and no rendering of a hook argument (its string forms, and those of every error in its chain), carries a bearer value, on success or on failure, which each SDK's sensitive-rendering test (Go's `redaction_test.go`) asserts with a canary on a device create, a rejected device update whose 422 body carries the token, and a stream ticket mint. That is a promise about rendering, not retention: an error a hook receives is the error the caller receives, and may keep the response it came from (Python's keeps it as `_basecamp_response`), which is the caller's data as the operation's answer is. Nor does it reach Basecamp's own error text: an error message the server sends is rendered as sent, as Basecamp's own text under the trust model above, so a validation message that quoted a token would carry it. The SDKs do not search text for a value (the failure #788 records), and Basecamp's device validation (presence) does not quote the token.

**Go's limits.** `Format` and `LogValue` are methods, so they render only where Go calls them: slog's JSON handler encodes a value nested in a slice, map or struct with `encoding/json`, which is the wire encoding and carries the value; a `*string` member's pointer prints as an address under `fmt`, not as the redacted text; a struct that embeds one of these types promotes `Format` and renders as the embedded value; `fmt` and slog's text handler skip `Format` for a value held in an unexported struct field, and print it in clear, so log the ticket or the device itself, not a private struct holding it; `fmt` prints an operand without `Format` in its own diagnostics, as when `%p` is given a struct or `%w` an operand that is not an error; a generated `…WithResponse` wrapper (`CreateStreamTicketResponse`) keeps the raw body and a decoded `JSON200` that slog's JSON handler encodes as JSON, so log the decoded model, never the wrapper; and a nil pointer to one of them makes slog report that `LogValue` panicked, which it catches.

**Not done: person data.** A person's name, email address and avatar are `pii` with `redact`, not bearer, and render in clear everywhere but Rust. Whether to redact them is a product decision this rule does not make.

---

## §10. Type Fidelity

### One Renderer, One Schema `[conformance]`

**Two operations may share a schema only when BC3 renders them through the same
jbuilder partial.** When one of them renders a *reduced* partial instead, it gets
its own schema — even when the two shapes overlap almost entirely.

The failure mode is not cosmetic. A `@required` member that the reduced renderer
omits is a decode error in the strict tiers and a silent zero-fill in the lenient
ones, so the same response is a thrown `DecodingError` in Swift, a
`MissingFieldException` in Kotlin, `""`/`false` in Go, and `undefined` behind a
non-optional type in TypeScript. Relaxing the shared schema to optional is the
tempting fix and the wrong one: it weakens the contract for every operation that
really does always send the member, and it hides the next instance.

The worked example is `GetUpcomingSchedule` (#635). It renders
`app/views/api/schedules/calendar/_entry.json.jbuilder` and `_assignable.json.jbuilder`
— purpose-built calendar partials that do not render `recordings/_recording` at
all — while the five other schedule-entry operations render
`schedules/entries/_entry.json.jbuilder`. Modeling both with `ScheduleEntry` made
any populated window undecodable in Swift; an empty window, and a call with no
window (a bodiless BC3 400), were the only shapes that ever worked. The fix is
the `UpcomingScheduleEntry` / `UpcomingAssignable` / `UpcomingScheduleBucket` /
`UpcomingSchedulePerson` / `UpcomingAssignableParent` /
`UpcomingAssignableCompletion` family, named after their owning report the way
`Draft*`, `MyAssignment*` and `Timeline*` already are.

Two corollaries worth stating, because both were violated here:

- **A reduced projection is entitled to members the full one lacks.** The
  calendar entry partial emits `recurring`, which no other schedule-entry
  projection carries, and the calendar assignable partial emits the item text as
  `content` where the retired schema declared `title`. A reduced schema is not a
  subset — it is a different schema.
- **Fixtures must be built from the renderer, not invented.** Every test that
  covered this endpoint before #635 used a fabricated body — one whose top-level
  key was `entries`, which BC3 has never sent — so six SDKs shipped the mismatch
  with tests passing. Conformance cases and `spec/fixtures/` bodies are read out
  of the partial.

A second instance, absorbed the same way: `ListUploadVersions`. BC3 renders it
through `app/views/api/uploads/versions/_version.json.jbuilder` over the shared
`recordings/events/_event.json.jbuilder`, not through `uploads/_upload`. The
output declared `uploads: UploadList` anyway, which was a typed lie of the
sharpest kind — **11 of `Upload`'s 14 `@required` members are absent from every
response**, so the CLI's versions command and the MCP server's
`list_upload_versions` rendered blank fields (basecamp-sdk#649). It is now
`UploadVersion` / `UploadVersionFile`.

The reason not to widen `Event` instead is stated by bc3's own commit for the
partial: doing so "would leak upload fields onto todo, message, and card
events". `UploadVersion` also demonstrates the first corollary above from the
other direction — it is an Event *plus* a member no other event projection
carries (`upload`), which is exactly why plain `EventList` would have needed
growing again the moment anyone wanted the filename, the only reason the
endpoint is called at all.

### Integer Precision `[conformance]`

All integer IDs must use at least 64 bits of precision (e.g., Go `int64`, Kotlin `Long`, Rust `i64`, Swift `Int` on 64-bit platforms). Note: Kotlin `Int` is 32-bit and must not be used for IDs — use `Long`. IDs up to 2^53 + 1 (`9007199254740993`) must survive JSON round-trip without precision loss.

`[CONFLICT: JavaScript Number.MAX_SAFE_INTEGER is 2^53 - 1. On the supported Node >=22.12 floor, JSON.parse reviver source access makes lossless bigint decoding feasible, but returning bigint would break the TypeScript SDK's number-typed API surface. The spec prescribes 64-bit precision; TypeScript implementations must document the retained limitation. See waiver 1B.6 in rubric-audit.json.]`

### Person Ids Off the Wire `[static]`

BC3 serializes a person id as a JSON **string** in some responses and a JSON
number in others, and it uses non-numeric strings — `"basecamp"`,
`"campfire"` — as the id of system-generated entities. Every SDK therefore
turns an integer-shaped string into a number somewhere, and every SDK reached
for its own language's integer parser to do it. **None of those parsers is
`strconv.ParseInt(s, 10, 64)`**, which is the rule the reference actually
applies, and the disagreements all landed in the same direction: an id the
reference reads as **0 — the system actor** — read as a real person, or a real
person read as the system actor.

**The rule is `strconv.ParseInt(s, 10, 64)`, scan order included.** One
optional ASCII `+` or `-`; then one or more ASCII digits `0`-`9` and nothing
else. No surrounding whitespace of any kind (Go trims none), no `_` separator
(base 10 never allows it, only base 0 does), no Unicode decimal digits, and
leading zeros carry no meaning — `"010"` is **ten**, because the base is never
detected from the literal.

`ParseInt` refuses in two distinguishable ways and the SDK does something
different with each, so a single "is this a number?" predicate cannot implement
this:

| `ParseInt` | pre-decode normalizer | reader |
|---|---|---|
| ok(n) | write the number `n`, no `system_label` | return `n` |
| `ErrSyntax` | write id `0` and `system_label` = the raw string | return `0` |
| `ErrRange` | **leave the string untouched**, so the reader refuses | **fail the read** |

**Which refusal you get depends on where in the string the disqualifying byte
sits.** `ParseUint` checks the magnitude *inside* the scan and returns
`ErrRange` the instant the accumulator would overflow `uint64` — before it ever
looks at the rest of the string — and the bound there is `uint64`'s, not
`int64`'s. So `"18446744073709551615x"` is a **syntax** refusal that reads 0,
and its one-digit-longer neighbour `"18446744073709551616x"` is a **range**
refusal that fails the read. Testing the whole string for well-formedness first
gets that pair backwards, and backwards means an oversized malformed id
silently becoming the system actor.

**Two rules for a person id live in the reference and they are deliberately
different. Do not unify them.**

| | site | rule |
|---|---|---|
| **A** | the person id inside `gid://bc3/Person/<id>`, `PersonIDFromSGID` (`go/pkg/basecamp/mentions.go:252-256`) | walks the bytes and refuses anything outside `0..=9` **before** parsing, then refuses `id <= 0`. It therefore **rejects a leading `+`** |
| **B** | every other person id off the wire — `types.FlexibleInt64` (`go/pkg/types/flexible_int64.go:34`) and the pre-decode normalizer `coercePersonID` (`go/pkg/basecamp/normalize.go`) | `ParseInt` taken whole, no pre-walk. **Accepts a leading `+`** |

Check-then-parse is **correct** at the gid site: loosening it to match B is the
defect closed by "Port the recording-summary and mention composites to Rust"
(#886), where `gid://bc3/Person/+77` began naming person 77. Tightening B to
match A is the same mistake in the other direction. A is not simply the
stricter of the two either — leading zeros pass its digit walk, so `"007"` is 7
on both sides, and a port that "hardens" the walk by refusing them diverges
just as surely.

**A person is found two ways, not one.** `normalizeEmbeddedPeopleJSON`
(`go/pkg/basecamp/normalize.go`) runs a `personable_type`-keyed pass AND a
second one that finds people by structural position — the `creator` object and
each `participants` element, at any depth, **whether or not they carry a
`personable_type`**. The second is not redundant: embedded creator and
participant people frequently omit that key, so the first pass skips exactly the
payloads the second exists to fix. A port with only the first pass leaves such
an id as the string it arrived as. That is invisible in a port whose id field
has a decoder behind it — the string is converted at read time either way — and
it reaches the caller in a port that has none.

**Where the second way runs is the reference's call sites, and no wider.**
`normalizeEmbeddedPeopleJSON` is a function, not a layer: Go calls it from
`decodeGaugePayload` (`gauges.go:170`, every gauge and needle body) and from the
notification decoders (`my_notifications.go:171, 281, 296`), and from nowhere
else. Every other person id in Go converts at *decode* instead, because
`generated.Person.Id` is `types.FlexibleInt64`. A port runs the positional pass
on exactly those two surfaces. The `personable_type` pass is not narrowed with
it: an object that declares that key IS the `Person` projection.

**Swift and Kotlin run the `personable_type` pass at decode, in the person's
own decoder, not over the body.** They used to parse every response body that
mentioned `personable_type` into a tree, rewrite it, and serialize it again for
the typed decode — three passes over a body to label a few objects. The
generated person now labels its own sentinel while it decodes
(`KeyedDecodingContainer.decodePersonID` in `swift/Sources/Basecamp/PersonList.swift`,
`OnePassPersonSerializer` in `kotlin/.../serialization/`), by the
normalizer's rule exactly: a syntax refusal on an object whose `personable_type`
KEY is present (any value, `null` included) is id `0` with `system_label` set
to the id's text, and the body's own `system_label` is then never read. Both
are held to the old normalize-then-decode pipeline row for row
(`PersonIdDecodeTests`, `OnePassPersonDecodeTest`). Reach narrows to the
generated person, which is the reference's: Go runs no pre-decode pass on these
paths and reads a person's id at decode. So a string id on a person-shaped
object that is not a `Person` (the plain-`int64` types in the table below) now
fails as it does in Go rather than being rewritten, and a free-form member
(`WebhookEvent.details`, Swift's `FeedEvent.details`) carries the id as the
wire sent it.

The narrowing loses nothing BC3 sends, and that is checked rather than assumed.
The rewrite keyed on the `personable_type` key on the wire, and the only
objects that carry it are BC3's full person partial, which decodes as `Person`
(it is the only schema in `openapi.json` that declares the key). The four
plain-id person shapes are BC3's `people/_person_minimal` partial — `id`,
`name`, `avatar_url`, no `personable_type` — so the rewrite never touched them
either, and a sentinel there failed the read before as it does now (and in Go):

| Schema | BC3 view (via `people/_person_minimal`) |
|---|---|
| `UpcomingSchedulePerson` | `api/schedules/calendar/_entry` (creator, participants), `_assignable` (assignees, completion creator) |
| `MyAssignmentAssignee` | `api/my/assignments/_assignable` (assignees) |
| `OutOfOfficePerson` | `api/out_of_offices/show` (person) |
| `TemplateLibraryConfirmationPerson` | `api/template_library/copies/add_people_confirmation` (people) |

`PersonIdReachDifferentialTest` (Kotlin) and `PersonIdReachDifferentialTests`
(Swift) hold this: every `spec/fixtures` body and `conformance/tests` mock
body, decoded into every generated model by the old pipeline and the new one,
gives the same outcome; with each `personable_type` object's id seeded to a
sentinel in turn, a difference never lands on `Person` — only on a schema whose
id the reference reads as a strict `int64`, which is where a person body
decodes as a model it is not. Both fail if a schema other than `Person`
declares `personable_type`: one that does must decode through the one pass. A body decoded from storage onto the model gets the same person
the SDK returned, with no normalizer to remember. No response is left to a
rewrite of the parsed tree: every Kotlin operation decodes into a model, as in
Swift, and the generator refuses one that would return `JsonElement`.

The keys are not unique to the wrappers, which is why the boundary matters.
Ruby, Python and TypeScript once ran the positional pass on every response body
(TypeScript over twelve spec-derived keys, the other two over the reference's
two), and it reached schemas whose person id is a plain `int64` in the
reference — where a string is a decode error, and the pass instead wrote person
`0` with a `system_label`: **the system actor, for a body the reference refuses
outright.** A divergence in the accepting direction on an identity field. Six
sites, all now left strict:

| type (plain `int64` id) | field |
|---|---|
| `UpcomingSchedulePerson` | `UpcomingScheduleEntry.creator`, `UpcomingScheduleEntry.participants`, `UpcomingAssignable.assignees`, `UpcomingAssignableCompletion.creator` |
| `MyAssignmentAssignee` | `MyAssignment.assignees` |
| `OutOfOfficePerson` | `DisableOutOfOfficeOutput.person` |

It was latent — BC3 sends integers at every one of them today — and it was
still wrong. None of the operations serving them (`GetUpcomingSchedule`,
`GetMyAssignments` and its siblings, `DisableOutOfOffice`) carries a genuine
`Person` field at any depth, so leaving them strict costs no coverage.

What the wider reach WAS covering was a real gap, and it is closed at typed
decode rather than by a wider walk. Off the two surfaces, a port with no decoder
on its generated path left an untagged string person id AS A STRING wherever
Go's decoder reads the number: TypeScript's `comments.get` returned a
`creator.id` of `"7"` as the string `"7"` in a field typed `number`, and Ruby and
Python handed the string back in their hashes the same way. See "Person Ids at
Typed Decode" below.

The edit composites' read, and the ports whose generated model is the decoder,
are decoder coverage too, field by field against the reference, rather than
normalizer reach:

- **The edit read is closed, with one residual in TypeScript.** Since
  basecamp/bc3#15113 an `edit` sends an id list only when its callback
  assigned one, but the list it
  seeds is still read from the response. The composites' id seeding reads a person id itself, by the same
  `ParseInt` scan the normalizer uses, at exactly the three fields it writes
  back — `assignees`, `completion_subscribers` and a schedule entry's
  `participants` ([PR #913](https://github.com/basecamp/basecamp-sdk/pull/913)).
  It also answers the two shapes no walk reaches: an absent `id` is `0`, and a
  `null` element is the zero person, as in the reference. An explicit
  `"id": null` still fails the read. Python and Ruby match the reference on
  every measured row. TypeScript does not on the JavaScript number boundary,
  in both directions: an id past 2^53 is REFUSED where the reference reads it,
  rather than rounded into a different person's id; and a JSON number spelled
  `1024.0` or `1e3` is ACCEPTED where the reference refuses it, because
  `JSON.parse` has made it an integer before any code can look.
- **In Swift and Rust the decoder answers both shapes, on the read as well as
  the write.** Neither has a reader of its own on the write path: the generated
  model is the reader, so the two shapes are generated-model optionality. A
  *person* here is a generated struct whose id is a required flexible id — the
  `FlexibleInt64` marker, not the name, so the plain-`int64` person types in the
  table above, and `TemplateLibraryConfirmationPerson`, are not persons and stay
  strict. A person reads an absent `id` as
  `0` while an explicit `"id": null` still fails; a member whose element type is
  a person reads a `null` element as the zero person, while a non-object
  element still fails and a `null` list is still no list. Being a decode rule,
  it reaches a plain generated read too: `todos.get` gives `0` for such an
  assignee, as Go does. Two positions Go also reads as the zero person are
  **not** reached: a `null` element of a top-level people list (`ListPeople`
  and its siblings, decoded by the generic page reader rather than a generated
  member), and a `null` *required* single person such as `creator`, which would
  put the system actor on "who acted". Swift keeps its float residual
  (`FlexibleInt`): `1024.0`, `1e3` and `0.0` read as integers where Go fails
  the read. **Kotlin** still refuses an absent `id` and a `null` element.

**The oracle, not the documentation.** Every port that reasoned from
`ParseInt`'s docs rather than probing it got something wrong. The corpus and
both properties are pinned in `go/pkg/basecamp/person_id_grammar_test.go`,
which doubles as the probe:

```
ORACLE_OUT=/tmp/oracle.json go test ./pkg/basecamp/ -run TestPersonIDOracleDump
```

It writes each row's verdict under all three of `PersonIDFromSGID`,
`FlexibleInt64` and the normalize-then-decode wrapper path, as the real code
answers them. A port re-derives its table from that run. A corpus is only
evidence about what it contains, so the shapes that **discriminate** are the
point: the leading `+`, leading zeros and `"010"`; Unicode decimal digits from
more than one script; ASCII whitespace before and after; PEP-515-style
underscores; the `u64` scan-order pair above; and ids past 2^53 that are
ordinary `int64` values.

| SDK | state |
|-----|-------|
| **Go** | The reference. `coercePersonID` normalizes to the number `ParseInt` returned — it used to hold the string verbatim as a `json.Number`, which the JSON encoder then refused because the JSON number grammar allows neither a leading `+` nor leading zeros, so `"+7"` and `"007"` failed the whole response on the notification, gauge and bubble-up paths while `FlexibleInt64` read them fine. |
| **Rust** | Already exact, and the only SDK with no pre-decode normalizer to get wrong: `flexible_i64::parse_int` is `ParseUint`'s loop written out, with the two refusals kept apart. `mentions::parse_global_id` carries rule A separately, and each comment points at the other. 0 of 74. |
| **Ruby** | `Ids.parse_int`, shared by `Http.coerce_person_id` and `Ids.person_from_wire`. `Ids.bounded_decimal` is a DIFFERENT rule — lexical, then bounded — and stays that way for its four other callers, the gid walk among them. |
| **Python** | `basecamp._person_id.parse_int64`, shared by the sync and async normalizers and by the `FlexibleInt64` reader in `services/_campfire_index.py`. `int()` is the wrong tool in four accepting directions at once: it strips whitespace, honours PEP 515 underscores, takes every Unicode decimal digit, and is arbitrary-precision. |
| **Kotlin** | `serialization.parseInt64`, shared by `normalizePersonIds`, `FlexibleLongSerializer` and the person's one-pass `OnePassPersonSerializer`. `String.toLongOrNull` is Unicode-aware through `digitOf` / `Character.digit`, so it read a fullwidth `"１２３"` as a real person. |
| **Swift** | `parsePersonID` (`FlexibleInt.swift`), shared by `BaseService.normalizeWalk` and `FlexibleInt` (whose reader the person's one-pass `decodePersonID` calls). An `NSRegularExpression` `\d` is ICU's, which matches `\p{Nd}`, so the regex that stood in for the range check treated a fullwidth digit run as an overflow and failed the whole response — and ICU's `$` matches before a final newline while `range(of:options:)` matches a SUBSTRING, so `"7\n"` did the same. Bytes, not a regex, is what settles both permanently. |
| **TypeScript** | `scanPersonId` (`src/person-id.ts`), shared by `normalizePersonIds` and `personIdValue`. **One residual, 11 of 74:** a JS `number` cannot carry an `int64` past 2^53 — the same constraint as waiver 1B.6 and `conformance/tests/integer-precision.json` — so an id Go reads is reported UNREADABLE rather than rounded: the normalizer leaves the string in place and the reader answers `undefined`. Writing `0` there, which is what it did before, hands back the system actor for a real person; throwing would discard every other record in the body. Both refuse the id rather than the response. The same limit reaches rule A's site too: `personIdFromSGID` answers "no person" for a gid naming an id past 2^53, rather than round it into a neighbouring one. **`mentionedPersonIds` SKIPS such a mention rather than throwing, an availability trade-off made deliberately.** It under-reports — a text naming `7, 9007199254740991, 9007199254740992, 9007199254740993, 9223372036854775807, 0009223372036854775807` gives Go 5 ids and this 2 — and it briefly threw so that a short list could not pass for a short text. The throw was worse: `recordings.summarize()` calls it on server-returned `content`, and no sgid signature is verified on that path, so the id is chosen by whoever wrote the comment and one crafted `<bc-attachment>` made the whole recording unreadable. Skipping is also the reference's failure mode — `MentionedPersonIDs` continues past every sgid it declines. The skip is not silent: `readMentions` returns the ids it could not name as decimal strings, and the summary carries them as `unnameable_mention_ids`, a key present only when the mention list is actually short. |

### Person Ids at Typed Decode `[static]`

**A port with no decoder on its generated read path decodes a person id at
exactly the sites Go's generated types read as `types.FlexibleInt64`, and
nowhere else.** That marker is on one field in the whole model, `Person.id`
(`x-go-type` in `openapi.json`, added by `scripts/enhance-openapi-go-types.sh`),
and no hand-written Go wrapper type uses it. Every Go service decodes its
response through the generated `Parse<Op>Response` before anything else, so the
sites are the places an operation's 2xx response schema reaches `Person` through
`$ref`: 161 operations, 359 sites. They are found by walking the schema and
selecting on the marker, never on a key name. A key name is what reached the
plain-`int64` people in "Person Ids Off the Wire", and it would reach them again:
`UpcomingSchedulePerson`, `MyAssignmentAssignee`, `OutOfOfficePerson` and
`TemplateLibraryConfirmationPerson` are not sites, and an untagged string id there is
still left for the caller as it arrived.

Each port's generator emits the table keyed by operation id, so the generator
drift check guards it. The generated read path applies it after the normalizer,
on every body it decodes: a single object, an unpaginated list, and every page of
a paginated or wrapped listing. A FOLLOWED page is decoded exactly as far as Go
decodes it, which is less than the first page, and three rules follow from Go's
pagination code rather than from the schema:

- **A capped list decodes only the items the cap keeps.** `followPagination`
  (`go/pkg/basecamp/client.go`) trims a followed page's raw items to the limit
  before anything decodes them, so a bad id past the cap never fails the read.
  The first page went through `Parse<Op>Response` whole, so there it still does.
- **A wrapped listing's followed page decodes only the wrapped key.**
  `GetPersonProgress` reads nothing but `events` from page 2 onward
  (`timeline.go`), every event on the page, before the limit trims them; that
  page's `person` is never read.
- **`ListGauges`, `ListGaugeNeedles` and `GetBubbleUps` read a `null` id on a
  followed page.** Go decodes those pages into the hand-written `Gauge`,
  `GaugeNeedle` and `Notification`, whose person id is a plain `int64`, where
  `null` is `0` rather than an error (`gauges.go`, `my_notifications.go`). The
  ports leave it `null`, the same representation residual as an absent id.
  Every other refusal stands on those pages, and a `null` on their first page
  still fails.

Ruby fetches followed pages lazily, so with no cap a consumer that stops early
(`first`, `take`) never decodes the items it did not reach, where Go, having
collected them, would fail on a bad one.

| SDK | table | applied by |
|-----|-------|------------|
| **Ruby** | `personIdSites` in `lib/basecamp/generated/metadata.json` (`scripts/generate-metadata.rb`) | `Basecamp::PersonIdSites.decode!`, called from `Response#json(operation:)` and `Http#parse_page` |
| **Python** | `generated/services/_person_id_sites.py` (`scripts/generate_services.py`) | `_person_id.decode_person_id_sites`, called from every request and pagination path in `_base.py` and `_async_base.py` |
| **TypeScript** | `src/generated/person-id-sites.ts` (`scripts/extract-person-id-sites.ts`) | `BaseService`'s request methods and both followed-page loops |

At a site, a person that is an object carrying `id` has that id read the way
`FlexibleInt64.UnmarshalJSON` reads it:

| wire `id` | result |
|---|---|
| string, `ParseInt` ok(n) | the number `n` |
| string, `ErrSyntax` | `0`, with no `system_label` (the decoder writes none; the normalizer's `personable_type` pass still does) |
| string, `ErrRange` | **fail the read**: a non-retryable API error naming the operation and the site |
| integer inside `int64` | unchanged |
| anything else: a float, an integer outside `int64`, `null`, a boolean, an array, an object | **fail the read** |

Some shapes are declared rather than closed, and a site does not touch them: a
person that is `null`, not an object, or has no `id`, and a container that is not
an array. Go zero-fills or refuses those as part of decoding the whole body, and
these ports do that for no field.

Measured against the reference over the card-42 id-shape corpus at all 359
sites (13,239 cases, each also run through Go's real `Parse<Op>Response`):

| | rows Go reads as a value | rows Go refuses |
|---|---|---|
| **Ruby**, before → after | 5,577 → **0** | 3,949 → **0** |
| **Python**, before → after | 5,577 → **0** | 3,949 → **0** |
| **TypeScript**, before → after | 5,987 → 1,436 | 3,949 → 1,077 |

TypeScript's residue is the JavaScript number boundary and nothing else, four
rows and three rows at every site. An id outside ±(2^53 − 1) is left as the
string when it arrives as one (the `int64` bounds, and a string past 2^53), and
arrives already rounded by `JSON.parse` when it is a number. The numbers
`1024.0`, `1e3` and 2^63 are ordinary integers before any code can look, so a
read Go refuses is accepted. This is waiver 1B.6 again.

The edit composites (§5) read through the same generated operations. A
person id Go refuses now fails at that read, before the id-list guard above sees
it, as it does in the reference. No write is sent either way.

### Nullable Numeric Dimensions (rich-text attachment width/height)

Rich-text `*_attachments` elements — the companion array the API pairs with
every rich-text attribute, spanning 18 modeled emitters (`Todo`, 14 concrete
resources, `GaugeNeedle`, and the polymorphic `SearchResult`/`Recording`
projections; three are optional — `Gauge`, `SearchResult`, `Recording` — the
rest `@required`), all sharing the `RichTextAttachment` schema — always emit
`width` and `height` keys, but the
**value is `null` for non-image blobs**, and the BC3 API may serialize a present
dimension **float-spelled** (`1024.0`). These two members are deliberately
optional/nullable in the schema (not `@required`, and marked `nullable: true` in
the canonical OpenAPI); the nine other attachment fields are `@required`. All
SDKs **decode both forms faithfully and type the nullable value statically**; the
only residual is a pre-existing encoder behavior in three SDKs, noted below:

| SDK | static type | decode `null` | decode `1024.0` |
|-----|-------------|--------------|-----------------|
| **Go** | `*types.FlexInt` → `*int32` | `nil` | `1024` (+ re-encodes as `"width": null`) |
| **Swift** | `Int32?` via `decodeDimensionIfPresent` | `nil` | `1024` |
| **Ruby** | nilable (`parse_integer`) | `nil` | `1024` (a Float rounds) |
| **TypeScript** | `width?: number \| null` | `null` | `1024` (JS number) |
| **Python** | `NotRequired[Optional[int \| float]]` | `None` | `1024.0` (float, no coercion) |
| **Kotlin** | `Int?` via `FlexibleIntSerializer` | `null` | `1024` |
| **Rust** | `Option<i32>` (`FlexInt`) | `None` | `1024` |

- **Go** is fully faithful and round-trips: `*int32` without `omitempty`, so a
  `nil` dimension re-encodes as an explicit `"width": null`.
- **Kotlin** decodes faithfully: the generated `width`/`height` are nullable
  `Int?` decoded through `FlexibleIntSerializer` (mirroring `FlexibleLongSerializer`
  and Go's `types.FlexInt`), so a served `null` stays `null` — never the sentinel
  `0` that a bare `Int = 0` under `coerceInputValues = true` would produce — and a
  float-spelled `1024.0` decodes to `1024`. `Upload.width`/`height` share this
  representation.
- **TypeScript / Python** model the nullable value in their **static** types
  because the schema is `nullable: true`, so a present `null` is captured — not
  just an absent key. TypeScript is `width?: number | null` (JS has no int/float
  distinction, so a float-spelled `1024.0` is simply the number `1024`). Python
  is `NotRequired[Optional[int | float]]`: the raw `response.json()` performs no
  int coercion, so a float-spelled `1024.0` stays a Python `float`, and the type
  admits both `int` and `float` rather than lying with a bare `int`.
- **Ruby / Swift / Rust** decode faithfully but omit a `nil` dimension on **re-encode**
  (Ruby `to_h` `.compact`; Swift's generated `encodeIfPresent`; Rust's
  `skip_serializing_if = "Option::is_none"`). This is a pre-existing
  SDK-wide *encoder* behavior, **out of scope** for this response field (`todos
  show --json` surfaces it via the Go SDK, which round-trips faithfully).

**Fractional dimensions round.** The API serves fractions in these members.
Some are floating-point noise on an integer (`752.0000000000001`,
`496.00000000000006`); some are real: an upload's `width`/`height` come
straight from the file analyzer, so a PDF's are its page size in points
(`538.125`) and a scaled image's are fractional (`1012.5`, `1188.99`), and
rich-text and search attachments carry computed sizes (`628.0261175288799`,
`3413.333333333333`). A dimension is a display hint, and refusing one fails
the whole response it sits in (a page of uploads, a search, a timeline), so
**any finite number reads as its nearest integer, ties rounded half away from
zero** (Go's `math.Round`): `538.125` is `538`, `1012.5` is `1013`, `-752.5`
is `-753`. A value whose rounding falls outside int32 range (`2147483647.5`,
`1e20`, an id-sized `9007199254740993`) is refused, as are a string (except
in Kotlin, below) and a bool. JSON has no NaN or infinity, and a literal past
float64 (`1e400`) is refused by the parser. Go (`types.FlexInt`), Kotlin
(`FlexibleIntSerializer`), Rust (`flex_int`), Swift
(`decodeDimensionIfPresent`) and Ruby (`parse_integer`, for a `Float`)
implement it; Kotlin writes the tie rule out, since `kotlin.math.round`
rounds ties to even. TypeScript and Python pass the number through unchanged.
Kotlin also reads a quoted number (`"752"`), which the others but Ruby
refuse; Swift reads a value it can't take as a `Double` the way `Int32`
always has. Ruby does no range check, and reads a string or an Integer with
`to_i` as before.

This replaced a rule that refused anything more than `1e-6` from an integer
(#1028), which matched the int32 schema but failed every response carrying a
real fraction.

The rule covers the members the OpenAPI marks `x-go-type: types.FlexInt`
(Ruby's `parse_integer` reads every integer member, but only a dimension is
served as a fraction). `PreviewableAttachment` is not marked: a notification lists only the
files in a rich text, and everything in Basecamp that measures those writes
integers.

### Date/Time Fields `[static]` `[conformance]`

The OpenAPI document says which strings are dates, and nothing else does. The
Smithy model marks the two string shapes `ISO8601Timestamp` and `ISO8601Date`,
and the one either-or shape `ISO8601DateOrTimestamp`, with
`@basecamp.traits#wireFormat`; the custom mapper in `spec/smithy-bare-arrays`
(`WireFormatSchemaMapper`) projects it onto every member that names them:

| Wire form | OpenAPI | What BC3 sends |
|-----------|---------|----------------|
| Instant | `format: date-time` | RFC 3339 date-time, usually with milliseconds and `Z` (`2022-10-28T08:23:58.169Z`); a numeric offset and a missing fraction are both legal and must decode |
| Calendar date | `format: date` | RFC 3339 full-date (`2024-02-29`) |
| Date or instant | no `format`; `x-basecamp-date-or-date-time: true` | a schedule entry bound: a bare date for an all-day entry, an instant otherwise (`starts_at_date_or_time`) |

A generator reads the format, never a field-name suffix (`_at`, `_on`): the
suffix rule missed every date not named `*_on` (`start_date`, `date`,
`back_on_date`), and a name says nothing a reader can check. The date-or-instant form is not a `oneOf` of the two formats
because JSON Schema treats `format` as an annotation by default, so a bare date
satisfies both branches and fails `oneOf`; and it is not `format: date-time`,
which would make a strict decoder refuse an all-day entry.

**A calendar date is not an instant.** `format: date` decodes to a date-only
type where the language has one, never to a midnight instant in some zone, and
re-encodes as the same `YYYY-MM-DD` it read: the edit composites (§5,
§18) send back what they read, and a date that came back as a different day in
another time zone would be a write nobody asked for.

**The date-or-instant form keeps which form it is** (§5, Write Surface
(Schedule Entries)): a type that says which form it is, or a string
with a helper that reads it. Swift, Kotlin and Rust hold the wire string beside
the parsed value and write the string back, so re-encoding is byte-exact; Go's
`FlexibleTime` holds a `time.Time` whose re-encoding may spell an instant
differently. In the typed SDKs a value that is neither an RFC 3339 full-date nor
an RFC 3339 date-time is a decode error, as a malformed `date` or `date-time`
is. An all-day entry covers whole days on the account's calendar, from the start
of its `starts_at` day to the end of its `ends_at` day inclusive (an entry on
one day has both bounds the same date); the date carries no zone, so placing it
on a timeline takes the account's time zone (Swift `instant(in:)`, Kotlin's JVM
`instant(zone)`). Request bounds are always a string, the caller's or the one
read off the wire, never a re-encoding.

**Decoding is the type's job, not the decoder's.** Where a model field is a
native instant or date type, decoding it must not depend on a strategy set on
the SDK's own JSON decoder: a consumer that caches the SDK's models and decodes
them again with its own decoder must get the same values.

| SDK | `date-time` | `date` | date-or-instant |
|-----|-------------|--------|-----------------|
| Go | `time.Time` | `types.Date` (generated); `YYYY-MM-DD` `string` on the hand-written `basecamp` structs | `types.FlexibleTime` (response), `string` (request) |
| Rust | `types::DateTime` (jiff `Timestamp`) | `types::Date` (jiff `civil::Date`) | `types::FlexibleTime` (response), `String` (request) |
| Swift | `Date` (decoded and encoded by each model's own `init(from:)`/`encode(to:)`, written as UTC with milliseconds) | `CalendarDate` (its `startOfDay(in:)` and `init?(_:in:)` use its own proleptic Gregorian calendar, never Foundation's 1582 cutover) | `FlexibleTime` (response: `value` is `.date(CalendarDate)` or `.dateTime(Date)`, `wireValue` the string), `String` (request) |
| Kotlin | `kotlin.time.Instant` | `CalendarDate` (SDK-owned; `toJavaLocalDate()` on the JVM) | `FlexibleTime` (response: sealed, `Date(day)` or `DateTime(at)`, `wireValue` the string), `String` (request) |
| TypeScript | `string` | `string` | `string`; `parseFlexibleTime` reads it as `{kind: "date"}` or `{kind: "dateTime"}` |
| Python | `DateTimeString` (alias of `str`) | `DateString` (alias of `str`) | `DateOrDateTimeString` (alias of `str`); `basecamp.parse_flexible_time` reads it as a `date` or an aware `datetime` |
| Ruby | `Time` in `Basecamp::Types` models, `String` in service hashes | `String` | `String`; `Basecamp::FlexibleTime.parse` reads it as a `Date` or a `Time` |

Swift and Kotlin type dates in response models only: request bodies keep `String` dates, because the write composites take `""` as a cleared date (`CardsService` sends it as `due_on`; `TodoFields` sends it as the date), which a date type cannot spell. TypeScript, Python and Ruby (outside the `Basecamp::Types` models, which parse instants to `Time` as before) keep the JSON string: their generated reads return
the decoded JSON itself (`openapi-fetch` objects, `dict`s, hashes), so a parsed
value would need a conversion layer over every response, and a string compares
and sorts correctly in these formats. The format is still in the generated
types' documentation. Query parameters with a date format stay strings in every
SDK.

Conformance: `conformance/tests/typed_values.json` decodes timestamps with
milliseconds and a numeric offset and without a fraction, asserts each
re-encodes as the same instant, and asserts that dates re-encode unchanged;
`schedule_entries_write.json` covers the all-day bound.
### Open Enums `[static]` `[conformance]`

A Smithy `enum` is open — adding a member is a compatible change — and BC3
grows the sets the model names (a recording status, a recordable type). A bare
`enum` list is closed in JSON Schema, so every enum schema in the OpenAPI
document is written open, as the common open-enum idiom:

```json
"FilingStatus": {
  "description": "…",
  "anyOf": [
    { "type": "string", "enum": ["pending", "processing", "completed", "failed"] },
    { "type": "string" }
  ],
  "x-basecamp-open-enum": true
}
```

The first branch carries the known values, the second admits any other string,
and nothing else sits beside them (no top-level `type` or `enum`).
`WireFormatSchemaMapper` writes every enum shape this way, so no enum can be
declared closed by forgetting a trait. Each enum's Smithy documentation cites
the bc3 file its values come from.

This repo's seven generators read that schema back as one enum,
`{type, enum, x-basecamp-open-enum}`, through one collapse step each (Go's,
`scripts/collapse-open-enums`, feeds oapi-codegen and the tool catalog's
gen-catalog), so their output is what it was when the document wrote a bare
`enum`. Every collapse meets
`openapi-consumers/open-enum-collapse.json` and refuses a malformed wrapper, and
`make check-open-enum-readers` fails on code that reads an `enum` key without
saying how it sees this form (`openapi-consumers/open-enum-readers.json`).

An SDK decodes a value outside the list without failing the read, keeps the raw
string, and re-encodes it unchanged; a known value always decodes as its known
case. On the request side the raw string is sent, so a caller can send a value
the SDK does not know yet.

| SDK | Shape |
|-----|-------|
| Go | named string type with constants (`generated.RecordingStatus`, `generated.RecordingStatusActive`); any string converts |
| Rust | enum with `Unknown(String)`, `#[non_exhaustive]`, serde through the raw string; `From<&str>`/`From<String>` (an unknown `String` is kept, not copied), `is_known()`; `Default` is `Unknown("")` (Go's zero value), never a declared value |
| Swift | `struct X: RawRepresentable` over the raw string with a never-failing `init(rawValue:)` and a `static let` per known value camel-cased from it (`.kanbanCard`, `.companyHq`), `allKnown`, `isKnown`/`isUnknown`: an open set has no exhaustive `switch` |
| Kotlin | final `class X private constructor(val value: String)` with `@JvmField` companion constants (`RecordingType.CHAT_LINES_TEXT`), `entries`, `isKnown`, `X("v")` / `X.of("v")` returning the constant for a known value, equality on the string, and a string serializer: an open set has no exhaustive `when`, and a known value has one spelling. Not a `@JvmInline value class`, which mangles every JVM signature that touches it and so shuts out Java callers |
| TypeScript | the literal union widened with `(string & {})` in `schema.d.ts`, plus `as const` value objects in `enums.ts`; the raw openapi-fetch client is typed over `WirePaths`, where open enums are plain `string`, because openapi-fetch's `Readable`/`Writable` recurse into `string & {}` and mangle it |
| Python | `StrEnum` of named values; fields are `X \| str`, values stay `str` at runtime |
| Ruby | module of `String` constants plus a frozen `ALL` (`Basecamp::Types::RecordingType::KANBAN_CARD`); values stay `String` |

A third-party generator reading the OpenAPI alone decodes an unknown value
rather than failing. What it keeps of the known values varies:
swift-openapi-generator emits a struct with the known cases as `value1` and the
raw string as `value2`; fabrikt types the member as `String`; openapi-generator
emits a wrapper with the raw string (Go: `struct { String *string }`) or, in
`typescript-fetch`, an empty interface whose value passes through unchecked. `make openapi-consumers` generates from `openapi.json` with
each of them, at pinned versions, and compiles the result; the Swift run also
decodes an unknown status (`openapi-consumers/README.md`).

Conformance: `conformance/tests/typed_values.json` decodes an unknown project
status and an unknown recording type, and known values (`archived`, `guide`,
`copying`, `Chat::Lines::Text`), and asserts each re-encodes as sent. The
assertions compare the re-serialized string, so they cannot tell a known value
from one decoded as unknown; each SDK's own typed-values unit tests hold that
half, checking every value of every enum in `openapi.json` against the known
cases its representation declares: an enum case where the SDK decodes to one,
a generated constant where it reads the value as a string.

### Optional Fields `[static]`

Fields not listed in the `required` array of the OpenAPI schema must be nullable or optional in the language's type system. Sentinel values (empty string, 0, etc.) are not acceptable substitutes for absence.

**Scope.** This rule constrains the **static type** of a member on a **generated type**. It says an optional member must be *representable* as absent — it does not, on its own, mandate that every SDK's runtime decode and re-encode round-trip absence. Where a language's encoder drops an explicit null (Ruby `compact`, Swift's synthesized encoder), that is a separate concern, documented per language in the Nullable Numeric Dimensions table above.

**A third wire state.** A member may be *required and nullable* (`type: [T, "null"]` on a required member — e.g. `SearchType.key`, `TimelineEventData.starts_at`/`ends_at`, `Wormhole.color`/`destination_url`). This is distinct from optional: the key must be **present**, and its value may be null. It must not be encoded as though it were optional, because that would silently accept a response that omits the key. Kotlin therefore emits `T?` **with no default** for this case, versus `T? = null` for a genuinely optional member.

Enforced for Kotlin arrays and primitive scalars by `make kt-check-optional-arrays-and-scalars` (and its `Instant`, `CalendarDate` and open-enum value-class members; object-typed `$ref` members are out of that checker's scope — reference types with no zero-value sentinel to guard against), and for Go by `make go-check-optional-pointers`.

**Go: absence-capability by type, no waivers.** Every optional (`omitempty`) field in the generated Go client must have a type that can represent absence:

- **Pointers** (`*T`) — the default: `go/oapi-codegen.yaml` does **not** set `prefer-skip-optional-pointer`, so optional value types (strings, booleans, numerics, `time.Time`, `types.Date`, nested structs) generate as pointers. `IsZero()` on a value-typed temporal field is a zero-value sentinel, not a representation of absence — there is no date/time carve-out.
- **Slices** (`[]T`) — optional non-nullable arrays on response-shaped schemas keep native `[]T` via a generic pass in `scripts/enhance-openapi-go-types.sh` (`x-go-type-skip-optional-pointer: true`): a nil slice already represents absence. Request-shaped arrays stay pointers so an explicit empty array is sendable (`omitempty` drops a len-0 slice — e.g. `Create*` `subscriptions`, where nil means server default and `[]` means subscribe nobody), and nullable arrays stay pointers to capture present-null.
- **Maps and interfaces** — nil-capable as-is (oapi-codegen never emits `*interface{}`; `WebhookEvent.Details` is the one such field today).

`make go-check-optional-pointers` enforces exactly this classification over `client.gen.go` with **no waiver list** — the type classifier is the policy. For a writable optional scalar this is what makes an explicit `false` / `0` / `""` sendable at all: with a value type plus `omitempty`, the zero value was unsendable and absence was unrepresentable on decode.

### 204 No Content

Responses with status 204 have no body. The SDK must handle this without attempting JSON parse (`[static]`). Return `void`/`nil`/`undefined`/`Unit` as appropriate. Conformance tests verify the 204 path completes without error (`[conformance]`).

An operation that answers its declared output *or* nothing carries `@basecampEmptyAnswer` (`x-basecamp-empty-answer`, naming the status of the empty one, which `openapi.json` also lists as a response with no content). Its return type is optional (`T | undefined`, `T?`, `Option<T>`, `dict | None`, a nil pointer in Go), and a successful answer with no body returns nothing (`[static]`). On any other operation that declares an output, a success with no body is an error: a body that should be there and is not must not read as an answer. TypeScript doesn't hold that line yet: `BaseService.request` resolves any empty success to `undefined`, whatever the method's declared type.

---

## §11. Response Semantics

### Success Status Codes

Common patterns by HTTP verb:

| Method | Typical Status | Behavior | Verification |
|--------|---------------|----------|-------------|
| GET | 200 | Parse body as JSON, return typed result | `[conformance]` |
| PUT | 200 | Parse body as JSON, return typed result | `[conformance]` |
| POST (create) | 201 | Parse body as JSON, return typed result | `[conformance]` |
| POST (action) | 200 or 204 | Some POST operations (e.g., `Subscribe`, `MoveCard`, `PinMessage`) are state mutations, not creates, and may return 200 or 204 | `[static]` |
| DELETE | 204 | No body; return void | `[conformance]` |

The authoritative success status for each operation is defined in `openapi.json`. The table above covers common patterns; generated code should use the per-operation status from the OpenAPI spec.

### Error Surfacing

All 4xx and 5xx responses must produce typed `BasecampError` errors (not silently swallowed). The error must include the HTTP status code, error code, retryable flag, and request ID (`[conformance]`-verified). Message parsing from the response body is `[static]` (see §6 Error Body Parsing Algorithm).

### Non-Retryable Errors

Status codes 401, 403, 404, and 422 must NOT be retried. Conformance tests assert `requestCount == 1` for these statuses. `[conformance]`

Status code 400 must also NOT be retried. The error-mapping conformance suite asserts `retryable == false` for 400 (mapped to `validation`), so its non-retryable classification is `[conformance]`-verified; there is no dedicated `requestCount` fixture for 400. `[conformance]`

### Retry Exhaustion

When all retry attempts fail, surface the **last** error to the caller. Do not synthesize a new error — propagate the final response's error.

---

## §12. Hooks

### BasecampHooks INTERFACE

```
INTERFACE BasecampHooks
  on_operation_start(info: OperationInfo) → void
  on_operation_end(info: OperationInfo, result: OperationResult) → void   -- see OperationResult RECORD below
  on_request_start(info: RequestInfo) → void
  on_request_end(info: RequestInfo, result: RequestResult) → void
  on_retry(info: RequestInfo, attempt: Integer, error: Error, delay?: Number) → void
    -- delay is optional; Go's OnRetry omits it entirely
    -- delay unit is a language adaptation: ms in TS/Kotlin (delayMs), seconds in Ruby/Swift (delay/delaySeconds)
  on_paginate(url: String, page: Integer) → void       -- Ruby and Python only; not in Go/TS/Kotlin/Swift
END
```

All methods are optional. A no-op default is valid. `on_paginate` is Ruby- and Python-only — new implementations may omit it.

### OperationInfo RECORD

```
RECORD OperationInfo
  service       : String     -- e.g., "Todos", "Projects"
  operation     : String     -- full operationId, e.g., "ListProjects", "GetTodo", "CreateProject"
  resource_type : String     -- e.g., "todo", "project"
  is_mutation   : Boolean    -- true for POST, PUT, DELETE
  project_id    : Integer?   -- if operation is project-scoped
  resource_id   : Integer?   -- if operation targets a specific resource
END
```

### RequestInfo RECORD

```
RECORD RequestInfo
  method  : String    -- HTTP method
  url     : String    -- full request URL
  attempt : Integer   -- 1-based attempt number
END
```

### RequestResult RECORD

```
RECORD RequestResult
  status_code : Integer?   -- HTTP status code; language adaptation: Ruby and Rust use null for network errors, TS/Swift/Kotlin/Go use 0
  duration    : Duration   -- request duration; language adaptation: ms Integer in TS/Swift, Float seconds in Ruby, native Duration in Go/Kotlin/Rust
  from_cache  : Boolean    -- whether response was served from ETag cache
  error       : Error?     -- error if the request failed (Swift omits this field; network failures reported via status_code: 0)
  retry_after : Integer?   -- Retry-After value in seconds if present (Ruby, Go and Rust; other SDKs omit this field)
END
```

**Go-specific extension:** Go's `RequestResult` also includes a `retryable` field (Boolean) indicating whether the error was eligible for retry. This is not part of the canonical RECORD.

### OperationResult RECORD

```
RECORD OperationResult
  error       : Error?     -- error if the operation failed (after all retries exhausted)
  duration    : Duration   -- total operation duration including retries; same language adaptation as RequestResult.duration
END
```

### Operation Hooks Around a Raw Request `[static]`

A generated service method gates and brackets its request: the client's gate (the circuit breaker, bulkhead and rate limit, §12's `GatingHooks` in Go) decides first and can refuse it, then `on_operation_start` and `on_operation_end` surround it. A raw request (Go's `Get`, `Post`, `Put`, `Delete`) fires only the request hooks. Go's `Client.Operation(ctx, op, fn)` (and `AccountClient.Operation`) runs `fn` as the operation `op` the same way, so a caller that sends a raw request for a catalog operation (an MCP server serving one as a tool) keeps the operation metrics, spans and gate a service method has. Go only; the other SDKs have no caller that needs it.

### Hook Safety Invariant `[static]`

Hook failures must not propagate to the caller or break API operations. Implementations should log caught exceptions to stderr, but the logging mechanism is a language adaptation. Cross-SDK status: TypeScript, Ruby, and Kotlin wrap hook calls in try/catch (or equivalent); Rust catches a panicking hook with `catch_unwind` and logs it to stderr. Go does not currently use `recover` for hooks (a known gap). Swift hook methods are non-throwing, so `do/catch` does not apply — however, Swift's `safeInvokeHooks` also does not guard against traps/fatalErrors from hook implementations.

### ChainHooks Combinator

```
FUNCTION chainHooks(hooks: BasecampHooks[]) → BasecampHooks
  Invokes start events (on_operation_start, on_request_start) in forward order.
  End events (on_operation_end, on_request_end): reverse order (LIFO) is
  recommended (mirrors middleware stacking), but forward order is acceptable.
  Ruby, Go, Swift, Kotlin, and Rust use LIFO; TypeScript uses forward order.
  In languages with exceptions, each invocation is wrapped in try/catch
  so a failing hook does not prevent subsequent hooks from running.
  Swift hooks are non-throwing; trap/fatalError protection is not provided.
END
```

---

## §13. HTTP Transport

### Required Headers

Every JSON API request must include all four headers below. Download requests (§14) differ: Hop 1 sends only `Authorization` + `User-Agent` (no `Accept` or `Content-Type` — it's a binary download, not a JSON API call). Hop 2 sends no SDK headers (unauthenticated signed URL fetch).

| Header | Value | Scope | Verification |
|--------|-------|-------|-------------|
| `Authorization` | `Bearer {token}` (from AuthStrategy) | All API requests + download Hop 1 | `[conformance]` |
| `User-Agent` | `basecamp-sdk-{lang}/{VERSION} (api:{API_VERSION})` | All API requests + download Hop 1 | `[conformance]` |
| `Accept` | `application/json` | JSON API requests only (not download Hop 1) | `[static]` |
| `Content-Type` | `application/json` (for requests with a body; preserve if already set, e.g., for binary uploads). TS sets if missing; Go sets unconditionally; Swift/Kotlin set only when a body is present. All approaches are acceptable. | JSON API requests only (not download Hop 1) | `[conformance]` |

Where:
- `{lang}` is the language identifier: `go`, `ts`, `ruby`, `kotlin`, `swift`, `rust`
- `{VERSION}` is the SDK version (e.g., `0.6.0`)
- `{API_VERSION}` is the API version from `openapi.json` `info.version` (currently `2026-11-29`), derived from the shared date in `spec/api-provenance.json` <!-- @api-version -->

### Redirect Handling

`follow_redirects = false` on **both** hops of the download flow (§14). Hop 1's redirect is the
flow's own dispatch — the SDK reads `Location` itself and decides what to do with it — and a
redirect on hop 2 is refused outright (§14 "Hop-2 Redirect Policy"). Redirect responses are
handled explicitly, never by the HTTP stack's default policy.

**A write's redirect is never followed**, on any origin and whatever its status: only a
GET or HEAD is. The 3xx answering a POST, PUT, PATCH or DELETE surfaces as `api_error`
carrying its status and request id (§6), and nothing is sent to its `Location`. A
redirected write is never what the caller asked for: bc3 302s a recurring schedule
entry's PUT to its occurrence, which takes a PUT as a one-off edit of that occurrence
(resending it there is silently a different write); a 301, 302 or 303 turns the write into
a bodiless GET in most stacks, whose `200` reads as the write's success though nothing was
written; and a 307 or 308 would resend the body, and with it the credential, to a target
the caller never chose. Each SDK enforces it in the redirect policy it owns: Go's
`CheckRedirect`, TypeScript's default transport (outside a browser it refuses the hop
itself; in a browser it sends every write with `redirect: "manual"`, whose opaque answer
it raises as a non-retryable `api_error` with no status or request id, which the browser
hides), Swift's `URLSessionTransport`, and the Ktor
client Kotlin builds (whose `HttpRedirect` follows only GET and HEAD by default; the SDK
refuses the rest itself, whatever the plugin's configuration). Python, Ruby and Rust follow
no redirect at all. A transport or client the app injects keeps its own policy, but an
app executor does not: it is held to this rule (§13 "Request Executor" rule 4), and its
conformance suite checks it (`write-redirect-not-followed`).
`conformance/tests/security.json` pins it: a PUT answered by a same-origin 302 fails with
`api_error` and status 302 after exactly one request.

A redirect of a read that stays on the API origin keeps the credential the request
carried: a following stack sends the hop with the `Authorization` and every other header
the auth strategy set, as the first hop sent them. bc3 relies on it: a recurring schedule
entry's read 302s to its occurrence on the same origin, and an unauthenticated hop
answers 401.
Apple's URLSession drops `Authorization` from every redirect, same-origin included, so
Swift's `URLSessionTransport` puts the strategy's headers back itself, for a GET or HEAD
and only while every hop so far has stayed on the origin: a chain that left it and comes
home was addressed by the other host. `conformance/tests/security.json` pins the
same-origin hop of a read for every runner whose stack follows.

A redirect that leaves the API origin carries **no credential**: not `Authorization`, not
`Cookie`, and not any other header the auth strategy (§4) set on the request. An SDK that
follows one sends the cross-origin hop only `User-Agent` and `Accept` (no body goes with a
hop, since only a read is followed), less either of those the strategy set: an allowlist, because a header
an app executor or `configure` added is as unknown to the SDK as a strategy's. Simpler where
the stack allows, an SDK does not follow a cross-origin redirect of an API request at all
and surfaces the 3xx (§6 maps it). Under the default stack a 3xx answering an API request (outside the §14
download hops, and other than a 304 the SDK's own cache revalidated) is never success:
the stack follows it same-origin, or raises `api_error` carrying the status, with a
message naming the `Location`'s origin and never the whole `Location`, whose path or
query may be signed. An SDK that doesn't follow redirects pins this with a unit test. A strategy is caller code: a cookie or a signed header it adds is as much
a credential as a bearer token, and an HTTP stack's own policy (Ktor's `HttpRedirect`,
`fetch`, URLSession) strips only `Authorization`. `[manual]`: a runner whose stack does
not follow never reaches the second mock origin, and the per-request assertions index
every recorded request together, so no one case reads the foreign hop's headers for
every runner; each SDK pins this with a unit test over two loopback origins (an auth
strategy setting `Cookie`, a same-origin request that 302s to the other origin, which
must see neither `Cookie` nor `Authorization` nor a caller header).

A redirect from `https` down to `http` is never followed, on any hop of the chain: it
would send the request, and a 307 or 308's body, in plaintext (§9 "All API requests must
use HTTPS"). The 3xx surfaces as `api_error` carrying its status, like any redirect the
stack does not follow. An SDK whose stack follows redirects refuses it itself rather than
trusting the stack's default: Go's `CheckRedirect`, TypeScript's default transport
outside a browser, Swift's `URLSessionTransport` and the Ktor client Kotlin builds.
Python, Ruby and Rust follow no redirect of an API request at all. A transport the app
injects keeps its own policy, and so does an uncustomized TypeScript read in a
browser, which follows the browser's. `[manual]`: the conformance mock server has one
plain-`http` origin, so each following SDK pins this with a unit test (a GET or HEAD
redirected to an `http` Location, which must be sent nowhere: a write's redirect is refused
by the rule above whatever its scheme, so only a read probes this one).

### Per-Call Request Options `[conformance]`

An app that brings its own transport (§13 above; Swift `Transport`, an injected Ktor
`HttpClient`, a TypeScript `fetch` client option, an httpx transport, Faraday middleware
or an adapter, a custom `http.RoundTripper`)
often needs to tell that transport something about one call: a cache policy chosen by
its repository layer, a tracing tag, a timeout, an idempotency key it mints itself. The
SDK cannot know what those mean and must not try. **Request options** are the per-call
carrier for them: the caller attaches values to a call, the SDK carries them unread to
the transport on every request that call makes, and nothing about them reaches the wire
unless the caller asked for a header.

```
RECORD RequestOptions
  values    : TypedMap            -- caller-defined keys, each with its own value type; never read by the SDK
  headers   : Map<String, String> -- extra request headers, sent on every request the call makes
  configure : (NativeRequest) → void?  -- optional; mutates the language's native request just before it is sent
  signal    : AbortSignal?        -- TypeScript only; see cancellation below
END
```

The empty RequestOptions is the default, and a call made with it behaves exactly as the
call did before this section existed: same requests, same headers, same transport entry
point.

**Values are opaque.** A key is defined by the caller, in the caller's code, and carries
its value's type (Swift: a `RequestOptionKey` type with an associated `Value`; Kotlin:
a Ktor `AttributeKey<T>`; Rust: the value's own type in an `http::Extensions` map;
TypeScript, Python, Ruby: any key the caller owns, ideally a symbol or object it
exported). The SDK never reads, copies into the request, logs, serializes or hashes a
value — it only hands the whole set to the transport. A value therefore never reaches
the wire except by the transport's own act. The SDK never reads a value under a key the
caller defined; the only keys it reads are its own: the cache-policy key and the page-walk key ("Cache Policy and Reactive Reads" below), and the freshness mode ("Read-Your-Writes Tokens" below).

**Headers and `configure` are the only fields the SDK interprets**, because they are the
only two that mean the same thing to every transport. Nothing else joins them without
a section here saying why it is universal. One such section: **cancellation.** Where the
language's per-call cancellation idiom is an argument rather than ambient (TypeScript's
`AbortSignal`), RequestOptions carries it as `signal`, and it cancels every attempt, the
backoff between them, and every page. Go's `ctx`, Swift's task cancellation, Kotlin's
coroutine scope and Python's asyncio cancellation already are this.

An SDK whose stack refuses more header values than CR, LF and NUL (Kotlin's Ktor refuses
any control character but HTAB; Python's httpx and h11 refuse that, any non-ASCII
character, and leading or trailing whitespace) refuses those too, still as `usage` before
sending. The headers sent are the ones validated: an SDK whose options carry a mutable
header map copies it when it validates, so a caller who mutates the map mid-call
(between attempts, or between a walk's pages) changes nothing that call sends.

**Every generated operation takes them.** Each generated operation accepts a trailing,
optional request-options argument that defaults to empty, in the language's idiom (table
below). Go adds no parameter: `context.Context` is already Go's per-call carrier, so Go
callers attach opaque values with `context.WithValue` and the SDK-understood fields with
`basecamp.WithRequestOptions(ctx, …)`, and a custom `http.RoundTripper` reads both from
`req.Context()`. The options are threaded through the shared base request and
pagination entry points, not per method, so every operation the generators emit —
single-request, walking, and single-page — gets them the same way.

**Propagation `[conformance]`.** The same options reach the transport on every request
the call makes:

1. every retry attempt (§7), including a network-error retry;
2. the replay after a 401 token refresh (§4), in the SDKs that replay (Go, Ruby, Python, Rust);
3. every page a walk fetches (§8), each of which is same-origin by §8's validation.

A hand-written composite (§18) that forwards its options does so to each constituent
generated call. Options never persist past the call: the next call starts empty.

**Owned headers `[conformance]`.** `Authorization`, `User-Agent`, `Accept` and
`Content-Type` (the four required headers above) are the SDK's. A caller header naming
one of them, compared case-insensitively, is **refused** with a `usage` error (§6)
before any request is sent; it is never silently dropped or silently allowed to win. So
is a header the HTTP stack cannot send safely: a name that is not an RFC 9110 token, or
a value containing CR, LF or NUL, and two names that are equal ignoring ASCII case (which
of them the stack would send is the map's iteration order; the same spelling given twice,
where the language's builder allows it, is a replacement).

**Transport headers.** Framing and routing are the transport's: a
caller header naming `Host`, `Content-Length`, `Transfer-Encoding`, `Connection`,
`Keep-Alive`, `Upgrade`, `Expect`, `TE` or `Trailer`, compared case-insensitively,
is refused with a `usage` error before any request is sent. One list in every SDK,
whatever its HTTP stack would do with the name: a stack that refuses one mid-send
fails as a network error the retry loop would retry, one that drops it silently
leaves the caller believing it was sent, and one that sends it lets a caller reframe
the body or route the request, and its `Authorization`, to another virtual host.
`configure` can still set any of them (it can change anything but the origin, the method and
the `Idempotency-Key`); what the stack then does is the caller's to own.

`If-None-Match` and
`If-Modified-Since` are not owned: a caller that sends either is doing its own
conditional GET, so the ETag cache (§17) leaves that request alone — it adds no
validator of its own and does not answer a 304 from its store — and the response
reaches the caller as §11 says it does.

**Order on each request.** The SDK builds the request (method, URL, body, owned headers,
any cache `If-None-Match`), then sets the caller's headers (replacing a same-named
header the SDK did not own, such as a cache `If-None-Match` — which is why that cache
steps aside), then runs `configure`, then hands the request and the options to the
transport. `configure` runs on every attempt and every page, after the SDK's last word
on the request, so it can change anything, owned headers included. That is the escape
hatch the refusal above is not: it is code the caller wrote against the native request,
not a value that could arrive from anywhere, and the SDK does not second-guess it. Its
limits are the origin, the method and the `Idempotency-Key`. The request already carries the caller's
credentials, so a `configure` that changes the request's scheme, host or port is refused
with `usage` and the request is not sent. Retry eligibility (§7) and the cache (§17)
were decided for the method the SDK built, so a `configure` that changes it is refused
the same way: a GET's retry budget applied to a write would repeat the write whenever a
response was lost. The `Idempotency-Key` is the SDK's as the method is (§13 "Idempotency
Keys"): a `configure` that adds, removes or changes it is refused the same way. (Go has no `configure`; its `RoundTripper` is the caller's own
transport.)

**Never across an origin.** Caller headers and `configure` apply only to requests to the
API origin. Download hop 2 (§14) and any request to another origin carry neither. Python,
Ruby and Rust never follow a redirect. Where the SDK owns the redirect policy of a stack
that follows one (Go; Swift's `URLSessionTransport`; the Kotlin client the SDK builds), a
hop that leaves the API origin loses the caller's headers as it loses `Authorization`
(Redirect Handling above), and Swift and Kotlin do not follow such a hop at all when
`configure` is set, since they cannot tell what `configure` changed. A transport or client the app injects
(a Swift `Transport`, a Ktor `HttpClient`, a TypeScript `fetch`) follows its own redirect
policy. TypeScript's default transport, outside a browser, sends every API request with
`redirect: "manual"` and follows a read's redirect itself, at most 10 hops (a write's
redirect is never followed, Redirect Handling above): a same-origin hop
keeps every header, and a cross-origin hop loses `Authorization` and the caller's headers,
and is not followed at all when `configure` is set, as in Swift and Kotlin. In a browser,
where a manual redirect is opaque and its target cannot be checked, a request carrying
caller headers or a `configure` is a read sent with `redirect: "error"`, so a redirect
fails closed as a `network` error; a write, customized or not, is sent with
`redirect: "manual"`, and its redirect is a non-retryable `api_error` (an opaque one with
no status or request id, which the browser hides) (Redirect Handling above); an
uncustomized read follows the browser's own policy,
which drops `Authorization` across origins. (The download helpers are hand-written and do
not take request options yet.)

**Hooks are unchanged.** §12's records carry no options; an observer that needs them reads
them at the transport.

| SDK | Argument | Values | What the transport receives |
|-----|----------|--------|-----------------------------|
| Go | none — `ctx`; `basecamp.WithRequestOptions(ctx, basecamp.RequestOptions{Header: …})`; no `configure`, since the `http.RoundTripper` given to `WithTransport` already is one | `context.WithValue` | `req.Context()` on every attempt; `basecamp.RequestOptionsFromContext` |
| TypeScript | trailing `requestOptions?: RequestOptions` | `values` keyed by the caller's symbol or string | `requestOptionsFor(request)` inside the `fetch` client option (defaults to `globalThis.fetch`), on every attempt, page and multipart upload |
| Ruby | `request_options:` keyword (`Basecamp::RequestOptions` or nil) | `values` hash | `env.request.context[:basecamp_request_options]` (the `RequestOptions`; read `.values`) in middleware or an adapter installed with `Client.new(faraday: ->(conn) { … })`; `configure` receives the `Faraday::Request` before the middleware stack |
| Python | keyword-only `request_options: RequestOptions \| None = None` | `values` mapping | httpx `request.extensions["basecamp.request_options"]` in the transport given to `Client(transport=…)` / `AsyncClient(transport=…)` |
| Swift | `requestOptions: RequestOptions = .init()` | `RequestOptionKey`, `.with(Key.self, value)` | `Transport.data(for:requestOptions:)`, defaulting to `data(for:)` |
| Kotlin | `requestOptions: RequestOptions = RequestOptions.Default` | Ktor `AttributeKey<T>`, `RequestOptions.with(key, value)` | each value copied into `HttpRequestBuilder.attributes` (the whole set under `RequestOptions.Key`), readable from any Ktor plugin on the injected `HttpClient` |
| Rust | none — scope: `account.with_request_options(RequestOptions::new()…)` returns an `AccountClient` whose every call, composites included, carries them | `http::Extensions` via `.value(v)`, keyed by the value's type | `HttpClient::send_with_options(request, &options)`, defaulting to `send`; a call with empty options still uses `send` |

In TypeScript, `requestOptionsFor(request)` and an executor's `ExecutorRequest.requestOptions` return the call's own frozen snapshot of the options, taken when the call starts. It equals what the caller passed but is not the same object. A change to the caller's object during a call, a walk's later pages included, reaches nothing downstream.

The conformance cases are `conformance/tests/request_options.json`. The mock server sees
only the wire, and a value never reaches it, so each runner installs a **probe** at its
transport seam for these cases: the runner passes the fixture's `requestOptions.probe`
string under a key of its own, and its probe transport — standing in for an app's —
reads that key and sets the `X-Conformance-Probe` header from it. A `headerInjected`
assertion on that header at each `index` is then the proof that the value reached the
transport on that request.

### Request Executor `[conformance]`

An app with a sophisticated network runtime of its own (a disk cache answering
stale-while-revalidate reads, an auth layer that refreshes a token and replays, a
retry policy tuned per method, several signed-in identities) cannot hand that runtime
to the SDK as a **Transport**: a Transport sits *below* the SDK's own retry, auth and
cache loop (§4, §7, §17), so the two policies stack. Retries multiply (the app's three
under the SDK's three), a 401 is never replayed by the app because the SDK answers it
first, a PUT the app deliberately does not retry is retried by the SDK, and the app's
cache-only miss reaches the SDK as a retryable 504. The **request executor** is the seam
above that loop: generated operations describe the request, and the executor decides how
to send it.

```
RECORD ExecutorRequest
  operation      : OperationInfo      -- §12; what the call is
  method         : String             -- the method the SDK built; never changed after this point
  url            : URL                -- absolute, on the API origin (a walk's next page: same-origin by §8)
  headers        : Headers            -- User-Agent, Accept, Content-Type and the caller's validated headers; no Authorization
  body           : RequestBody?       -- see "Bodies" below
  idempotent     : Boolean            -- whether resending it after a lost answer is safe (§7's method set or the operation's idempotent trait)
  retryPolicy    : RetryPolicy        -- the operation's own §7 policy, read-only: what the default executor would do
  requestOptions : RequestOptions     -- the call's options, values untouched (Per-Call Request Options above)
END

RECORD RetryPolicy                    -- §7's per-operation values (behavior-model.json), for an executor to honour
  maxAttempts    : Integer            -- 1 when the operation is not retry-eligible (not idempotent)
  retryOn        : Set<Integer>       -- statuses the default executor retries
  baseDelayMs    : Integer
  backoff        : "exponential" | "linear" | "constant"
  -- plus §7's rule that a Retry-After at a retried status replaces the computed delay
END

RECORD RequestBody
  contentType    : String
  length         : Integer?           -- bytes, when known
  source         : bytes | file(path) | stream(open: () → ByteStream)   -- `open` may be called again for a resend
  onProgress     : ((sent: Integer, total: Integer?) → void)?           -- upload progress, reported by whoever sends it
END

RECORD ExecutorResponse
  status         : Integer            -- the final response's status, whatever it is
  headers        : Headers
  body           : Bytes
  url            : URL?               -- where the final response came from, when a redirect was followed
  notModified    : Boolean            -- default false; see "Revalidated responses" below
  walkTag        : String?            -- default none; a cache-only answer's stored page-walk tag ("Page walks" below)
END

INTERFACE RequestExecutor
  execute(request: ExecutorRequest) → ExecutorResponse
      | ⊥ CacheMiss                    -- an only-if-cached request the executor cannot answer
      | ⊥ Timeout                      -- the executor gave up waiting
      | ⊥ Cancelled                    -- the language's own cancellation
      | ⊥ any other error              -- a failure to send (connection, DNS, TLS)
END

INTERFACE PageWalkStaging               -- optional, beside RequestExecutor ("Page walks" below)
  beginWalk(id: String)                 -- async, never fails
  finishWalk(id: String, commit: Boolean)
END
```

**Two executors, one at a time.** The SDK ships a **default executor**: today's stack,
unchanged (auth injection and 401 refresh-and-replay §4, retry §7, the ETag cache §17,
caller headers and `configure` above, the Transport or HTTP client beneath it). A client
built with no executor uses it, and behaves exactly as it did before this section
existed. A client built with an **app executor** sends every API request through it, and
the SDK's own policy steps aside entirely:

1. **No auth.** The SDK never calls its AuthStrategy and sets no `Authorization`; the
   executor authenticates. A client given an executor needs no token or token provider.
2. **No retry.** Each call (each page of a walk) is exactly one `execute`. The SDK never
   resends, whatever comes back: a 429, a 503, a network error and a 401 are all
   answered once. `idempotent` tells the executor whether a resend of its own is safe,
   and `retryPolicy` is the operation's own §7 policy, so an executor that wants the
   SDK's retry behaviour can honour it exactly rather than guess. The SDK does not
   check what the executor did with it. The default executor honours the whole policy it
   is handed (`retryOn`, `maxAttempts`, the delay and backoff), so a wrapper that narrows or
   caps it before delegating changes what the default executor does. The SDK fills it from
   the operation's declared policy under the client's retry cap, and a download's hop 1
   carries §14's set, so an unwrapped call retries as it always did. A request an app builds
   by hand with no policy gets the operation's declared one (§14's set for a download's hop 1,
   the client default outside an operation), never silently none; an app that wants no retry
   sets `maxAttempts` 1.
3. **No cache.** Neither the ETag cache nor a response cache (§17) is consulted or
   written. The executor owns caching, and reads the call's cache policy from its options:
   the SDK's own cache-policy value ("Cache Policy and Reactive Reads" below) reaches the executor in `requestOptions` like any
   other value, and is the one way a caller (or `observe`, below, whose cache pass runs over
   an app executor this way) asks the executor for a cache-only read. `CacheMiss`, or a 504
   answering `only-if-cached`, is how the executor says that read found nothing.
   An executor that stores responses owes the SDK two things about what it serves, since
   the SDK cannot tell a stored answer from a fresh one. **A 5xx leaves the stored copy
   alone:** a read answered 500 to 599 stores nothing in its place and removes nothing, so
   the next cache-only read answers what it answered before the error (`observe`'s "Stale
   on error" below, and the offline copy an app shows, rest on it; RFC 9111 §3 stores no
   500 or 503 that carries no freshness of its own). Whether a 401, 403, 404 or 410 removes
   the entry is the executor's call. **A stored answer is one the origin sent for that
   URL:** a redirect it kept is the 3xx it was (the SDK reads its `Location`), or the
   response it followed to, whole; never the 3xx's empty body kept as a 2xx, which the SDK
   decodes as the read's answer and a download's hop 1 (below) hands the caller as the
   file.
4. **No redirect policy for a read; a write's redirect comes back.** The executor follows
   a GET's or HEAD's redirects by its own rules and returns the final response; `url` says
   where it came from. A redirect answering a POST, PUT, PATCH or DELETE it never follows,
   on any origin: it returns the 3xx (or throws the SDK's own `api_error` carrying its
   status, as a wrapped default executor may: TypeScript's and Kotlin's reject the 3xx this
   way; a browser hides a write's redirect, status and all, so there the `api_error` carries
   none), and sends nothing to its `Location` ("Redirect
   Handling": a followed write is a different write, or a bodiless GET whose 200 reads as
   the write's success). A 3xx it returns is mapped as any status. An executor that sends validators of its own
   resolves the 304 from its cache and returns the stored 200: the SDK sent no validator,
   so a 304 it receives is `api_error`. It says so with `notModified` (below).

**Revalidated responses.** An executor whose cache revalidated a stored response with the
origin, and was answered 304, returns the stored 200 with `notModified` set. That is the
one thing the SDK cannot see for itself under an app executor, and the one thing
`observe` needs ("Reactive reads" below): without it a network emission can never say
its value is the cached one, and an app redraws what did not change. The flag is
optional and defaults to false, which costs only that redraw; set wrongly, it hides a
change, so set it only when the origin answered *this* request 304 (not for a response
the cache served as fresh without asking the origin, and not for a cache-only answer).
The SDK reads it only on a GET answered 2xx; on anything else it is ignored, and a 304
returned as the status is still `api_error` whatever the flag says. It reaches two
places: `observe` and `observePages` count it as their store's 304 ("Reactive reads"),
and the request hooks report it as `fromCache` on `onRequestEnd`, as the default
stack reports a 304 its store answered. Swift's default executor holds its store
(`enableCache`) and sets it when that store answered a 304, so a wrapper that returns its
response unchanged reports the revalidation, and one that builds a new response decides for
itself. TypeScript's store sits outside its default executor and reports a revalidation to
`observe` itself; Go's executor response has no place for the flag (below); Kotlin, Ruby,
Python and Rust have no store. A wrapper owns
the response it returns, and the flag rides on that response, never on anything the SDK
observes beneath the executor.

| SDK | How an executor sets it |
|-----|-------------------------|
| Swift | `ExecutorResponse(status:headers:body:url:notModified:)` |
| Kotlin | `ExecutorResponse(status, headers, body, url, notModified = true)` |
| TypeScript | `return markNotModified(response)`; `isNotModified(response)` reads it (a `Symbol.for("@37signals/basecamp.notModified")` property on the `Response`, so two copies of the SDK agree; apps use the two functions, never the symbol) |
| Ruby | `Basecamp::ExecutorResponse.new(…, not_modified: true)` |
| Python | `ExecutorResponse(…, not_modified=True)` |
| Rust | `ExecutorResponse::new(…).with_not_modified()` |
| Go | not yet: Go's executor returns an `*http.Response`, which has no place for it, and Go has no `observe` to read it; it lands with Go's `observe` |

**An HTTP cache beneath hides the 304.** A cache that revalidates for itself (a
URLSession's `URLCache`, OkHttp's `Cache`) answers the origin's 304 with its own stored
200, so whatever reads the response sees a 200 and cannot tell. Beneath the default
stack that would starve the SDK store of every 304, so the store is the only cache there:
Swift's `URLSessionTransport()` sends over a session with no `URLCache`
(`URLSessionConfiguration.default` with `urlCache` nil and
`.reloadIgnoringLocalCacheData`), and a request the store takes part in carries
`.reloadIgnoringLocalCacheData` whatever session the transport was given, as the Fetch
standard turns off the HTTP cache for a request carrying a conditional header. A request
the store steps aside for (the caller's own conditional GET, a caller header,
`configure`), or any request when there is no store, leaves a transport's cache in charge ("No SDK store" below). An app executor over such a cache
does one of two things: takes SDK traffic out of it and keeps its own cache, or reads the
cache's own record of the exchange and sets `notModified` from it (OkHttp's
`networkResponse`, a 304). Over URLSession only the first is right: a `URLCache` doesn't
store the answer to a request carrying `no-cache`, so after a write it keeps the copy from
before it (`fresh-after-store` fails). An executor over a Ktor client on
OkHttp's engine can't read `networkResponse`: the engine hands Ktor only the status and
headers. There an OkHttp application interceptor (`addInterceptor`, which sees the response
above the cache, never a network interceptor) marks a response whose `networkResponse` is a
304 and whose `cacheResponse` is set with a header of the app's own, removes that header from
any response that wasn't revalidated (the server's own copy of it included, since a wrong
mark hides a change), and the executor sets `notModified` from the mark and drops the header
before the SDK sees it. The mark is added above the cache, so it is never stored or sent.
OkHttp's cache sends no validators for a request carrying `no-cache`, so such an executor
sends the SDK's own `no-cache` for a `networkOnly` read as `max-age=0`, which revalidates
with them; a caller's `Cache-Control` goes through unchanged.
The Kotlin README shows it.

A client given an executor together with a Transport, an injected HTTP client, a fetch
function, or the ETag or response cache is refused with `usage` at construction: those
belong to the default executor, and silently ignoring one would leave a caller believing
it applied. The default executor is public, so an app can wrap it (to log, or to route
some operations to its own runtime) rather than replace it.

**Headers are the complete set.** `headers` is every header the SDK means the request to
carry. An executor sets each of them, replacing any value its own stack would add under the
same name (an interceptor that appends `User-Agent` or `Accept` doubles the header); it may
add headers of its own, such as `Authorization`, that the request does not carry. The
executor conformance suite checks that `User-Agent`, `Accept` and `Content-Type` each
arrive exactly once.
`Accept` and `Content-Type` arrive unchanged. `User-Agent` is the one the executor may replace:
an app's own (`BC3 iOS/5.x`) identifies the app better than the SDK's. It should then append
the SDK's token (`BC3 iOS/5.x basecamp-sdk-swift/x.y`), so the API can still tell which SDK
version sent the request.

**What still happens under either executor.** The SDK builds the request (path and query
from the operation, body compaction §18, the three descriptive headers), validates and
applies the caller's headers (Per-Call Request Options above: refusals are still `usage`
before `execute`), maps the response (§6, §11), decodes it, follows a walk's next links
(§8: a relative next link resolves against `url` when the executor sets it, and every next
link must be on the API origin, refused as §8 refuses a cross-origin link under the default
stack, including one on the origin an executor redirected the page to) and fires the hooks (§12): `onOperationStart`/`onOperationEnd` around the call, and
`onRequestStart`/`onRequestEnd` once around each `execute`, with attempt 1.
`onRetry` never fires under an app executor. The request hooks count `execute` calls, not
wire requests: a cache-only read the executor answers, or misses, from its own store is
one `onRequestStart`/`onRequestEnd` pair with no traffic behind it, and a retry or redirect
inside the executor is invisible to them. Read hook counts as calls, never as network load. Composites (§18) call generated operations, so
each of their constituent requests is one `execute`.

**`configure` under an app executor** is refused with `usage` before `execute`: it
mutates the default executor's native request, which an app executor never builds. The
executor has the whole typed request and the call's options; what it does with a value is
its own. Headers and values still flow.

**Responses are mapped as today.** A status the executor returns is mapped by §6's
algorithm, `Retry-After` and `X-Request-Id` included, so a 401 the executor could not
cure surfaces as `auth_required`, a 429 as `rate_limit` with its `retry_after`, and so
on. What the executor throws maps as:

| Executor outcome | What the caller sees |
|---|---|
| `CacheMiss` | `cache_miss` (§6), not retryable, no `http_status` |
| a 504 answering a request whose `Cache-Control` carries `only-if-cached` | `cache_miss`, not retryable, `http_status` 504 |
| `Timeout` | `network`, retryable (the caller's to decide; the SDK never resends) |
| `Cancelled` | none: the language's cancellation propagates unwrapped |
| a `BasecampError` (a wrapped default executor's verdict) | that error, as it is |
| what the app's auth strategy or `configure` threw inside a wrapped default executor | read like anything else the executor throws, since nothing outside it says whose code threw: one shaped like an outcome in this table or the next (a timeout, a cache miss, a cancellation, in the SDK's or the platform's word for it) reads as that outcome; any other is that error, unchanged, in every SDK, as a client with no executor surfaces it (Rust's strategy returns the SDK's `Error`, which passes as itself unless its code makes it one of those outcomes) |
| any other error | that error, unchanged: the same instance, not wrapped, copied or re-rendered (Rust and a download's hop 1: below) |

**The executor's own errors are the app's.** An app executor is the app's networking
layer, and its failures are already in the app's vocabulary: the offline banner, the
re-authentication prompt, the error a screen already knows how to render. The SDK did not
produce such a failure and has nothing to add to it: under an app executor it never
retries, so the `retryable` a `network` wrapping would carry drives nothing, and the §9
projection the SDK applies to its own transport's errors would rebuild the app's error
into a copy (Swift's `URLError`, Kotlin's timeouts) that the app's own matching no longer
recognises. So the error reaches the caller, and `onRequestEnd`'s result, as the executor
threw it (Swift's `RequestResult` carries no error, §12, so there it reaches
`onOperationEnd`; TypeScript's hook results type it `Error`, so a thrown value that is
not an `Error` reaches the hooks as an `Error` carrying it as `cause`, and the caller as
the value itself). A caller that wants one error type for every failure catches the SDK's error
and the executor's; the SDK's own failures (statuses, decoding, `usage` refusals, a walk's
cross-origin link) are still `BasecampError`. Only the outcomes this section defines are
translated, because the SDK acts on them: `CacheMiss` is what `observe`'s cache pass reads
as "no cached emission", and `Timeout` and `Cancelled` are the language's waiting and
cancellation. An error an app's executor throws is the app's object: the SDK neither inspects
nor scrubs it, and the app is responsible for what it carries (a request with its
`Authorization` header, say). The SDK's own executors keep §9's no-credentials guarantee. Where a platform already has a word for one of those outcomes, an executor
built on it may use that word and the SDK reads it as the outcome:

| SDK | Also read as an outcome |
|-----|-------------------------|
| Swift | `URLError(.cannotLoadFromNetwork)` on a request carrying `only-if-cached` or the cacheOnly policy: `CacheMiss` (URLSession's own answer to such a request when nothing is stored) |
| TypeScript | a `DOMException` named `TimeoutError` (`AbortSignal.timeout`'s): `Timeout`; one named `AbortError`: `Cancelled` |
| Kotlin | a `TimeoutCancellationException` escaping the executor while the caller's coroutine is still active: `Timeout` (passed through, it would read as the caller's cancellation) |
| Go | an error matching `context.Canceled`, or any error once the call's context is done: `Cancelled`, returned as it is |
| Ruby | a `::Timeout::Error` raised inside the executor (`Net::OpenTimeout`, `Net::ReadTimeout` and `Net::WriteTimeout` are kinds of it): `Timeout`. A caller's `Timeout.timeout(n)` around the call (no class given) is its cancellation and unwinds past the SDK; given `Timeout::Error` as its class, it raises inside the executor and reads as `Timeout` |

Two exceptions keep a wrapping:

- **A download's hop 1** (§14). The executor may follow the redirect to the signed storage
  URL, and a transport's error renders the URL it failed on, which there is the credential
  (§9). Any error the executor throws on hop 1, other than the typed outcomes and
  cancellation, surfaces as the fixed `network` error, as it does today and under the
  default executor (any cause it keeps projected by §9, never the executor's instance).
  The SDK's own error type is the one exception, and an SDK may pass it as it is (Go,
  Python and Ruby do): the SDK's executors build theirs already projected, and an app
  executor that constructs one itself owns what it carries, as it owns any other error.
- **Rust.** Every call returns the SDK's `Error`, so no other type can reach the caller.
  `ExecutorError::Other(e)` surfaces as a retryable `network` error that owns `e`, the
  same box the executor returned, as its `source()`; `Error::executor_error()` returns it
  (and only an executor's), for `downcast_ref::<E>()` to the executor's own type.

A composite (§18) that says which of its calls failed adds that context without replacing
the error: Go wraps it with `%w`, so `errors.Is` and `errors.As` reach the executor's
instance; Python adds a note to an error of the executor's own type and leaves its
message alone; an SDK error, a wrapped default executor's included, is the SDK's own and
takes the context as the SDK's errors always have (Python in its message, TypeScript as a
new plain error whose `cause` is the original); Rust keeps the box
(`executor_error()` finds it through the chain). Every other composite rethrows the
instance as it came, and a branch that acts on the SDK's error (a 404 that means "try
the next Campfire") lets any other error through.

The 504 row is RFC 9111 §5.2.1.7's answer to `only-if-cached` when nothing is stored, and
it holds under the default executor too: such a 504 is `cache_miss` and is never retried,
since the request asked not to reach the origin and a resend cannot change the answer.

**A final status, 200 to 599.** `status` is the final response's, so an executor returns an
integer from 200 to 599. A 1xx is an interim response its HTTP stack should have consumed
(100 Continue, 103 Early Hints), and a number outside 100 to 599 is no HTTP status; either
is refused with `usage`, naming the status, before §6 maps anything, because it is a defect
in the executor, not an answer from the API. Every SDK applies the same range.

**Bodies.** Every operation with a JSON body hands the executor `bytes`. The raw-body
operations (`CreateAttachment`, `CreateCampfireUpload` and `UploadDirectUpload`, `application/octet-stream`)
also take a RequestBody the caller builds, from a file or a stream, with `onProgress`, so
a large upload is never held in memory and its progress reaches the caller's UI. The
default executor reads a stream body by calling `open` once per attempt, and reports
progress where its HTTP stack can (Swift, Kotlin). An app executor must deliver every byte
`open`'s stream yields, and report progress when `onProgress` is set. The multipart
operations (logos, avatar, wallpaper) still take bytes.

Upload progress is a declared capability: an executor says `supportsUploadProgress` (false
unless it says otherwise) when it calls `onProgress` as bytes go out. The default executor
declares it where its stack can report (Swift, Kotlin; elsewhere as each SDK's README
says). The SDK never assumes `onProgress` fires: a caller that shows progress reads the
client's executor capability and shows an indeterminate state otherwise.

**Downloads.** The download helpers (§14) send hop 1 through the executor, as the API
request it is; if the executor returns the 3xx, the SDK reads `Location` and fetches
hop 2 itself, unauthenticated and never through the executor, as §14 says; if the executor
followed the redirect, its final response is the file. §14 "Hop Transports" says which
transport carries each hop, with or without an executor. OAuth and token endpoints (§16)
never go through an executor: they are not API operations.

**Executor conformance `[conformance]`.** Each SDK ships an executor conformance suite an
app runs against its own executor, without this repository: a public, test-framework-free
entry point that starts a loopback HTTP server, runs the cases below through the given
executor (and through a client built on it, for the mapping cases), and returns a report
of each case's pass or failure. The default executor passes it in the SDK's own tests.
Before 1.0, a new or stricter case may only check a duty this document already gives an
executor, or one added to fix a security problem or lost or wrong data: MIGRATING.md
promises apps no other new duties.

| Case | Proves |
|---|---|
| `sends-as-given` | Method, URL with query, every header (caller headers included) and the body reach the server unchanged, `User-Agent`, `Accept` and `Content-Type` each exactly once (`Accept` and `Content-Type` unchanged; `User-Agent` may be the executor's own), and the response's status, headers and body come back unchanged. |
| `statuses-pass-through` | 304, 401, 403, 404, 422, 429 (with `Retry-After`, which comes back with it), 500 and 503 come back as responses, not errors, and a client on the executor maps each as §6 does: a 304 is `api_error`, because an SDK over an app executor sent no validator of its own (an executor with a cache answers its own revalidation as the stored 200). |
| `non-idempotent-once` | A request with `idempotent: false` answered 503 reaches the server exactly once; a client on the executor makes exactly one `execute` per call even for an idempotent 503. |
| `write-redirect-not-followed` | A PUT answered by a same-origin 302 and a POST answered by a same-origin 307 each reach the server exactly once and come back as that 3xx (or as the SDK's `api_error` carrying it), with no request of any method at the `Location`; a client's project update answered 302 surfaces `api_error` with status 302 after exactly one `execute` and one request (rule 4). |
| `cache-miss` | A GET carrying `Cache-Control: only-if-cached` for a URL never fetched ends in `CacheMiss` or a 504, and a client on the executor surfaces `cache_miss`. The executor may answer from its own store and send nothing, but every request that reaches the server, directly or through the client, carries `only-if-cached` on one of its `Cache-Control` lines: a miss reported over a plain read hides a full fetch from the origin. |
| `revalidation` | The suite's server answers a GET with 200 and an `ETag`, and the same GET carrying `If-None-Match` with 304. The client reads the resource twice; both reads succeed with the body. An executor that sends validators must resolve the 304 from its own cache and return the stored 200; a raw 304 handed back is `api_error` (`statuses-pass-through`), and fails here. Then the suite executes a GET for a second resource twice, directly: a response carrying `notModified` fails unless the server received a request during that `execute`, the last of them carried the resource's `ETag` as `If-None-Match` (so the server answered 304), and the response is the 200 with the stored body. The flag is never required: an executor that leaves it false passes. |
| `error-keeps-stored` | Through a client, as `observe` reads: a networkOnly read answered 200 with an `ETag` and `max-age=3600`, then a cacheOnly read, which the executor answers from its store or misses. Then, for 503 and for 500, a networkOnly read the server answers with that status, which surfaces `api_error` with it, and another cacheOnly read: an executor whose first cacheOnly read hit must answer this one with the same body, byte for byte as the server sent it (not the error, not a miss, not the project re-encoded); one whose first read missed must miss again (rule 3). An executor with no store passes by missing. |
| `redirected-read-whole` | A download's hop 1 as the SDK sends it (GET, `User-Agent` alone, default policy), answered with a long-lived same-origin 302 and no body, is executed three times, so a store that kept the first answer serves the others. Each comes back as that 302, its `Location` resolving to the file's URL with its signed-style query, or as the file it leads to; a 2xx with any other body (the 302's empty one, kept as a 200) fails (rule 3). |
| `streaming-body` | A stream body of 1 MiB arrives whole, in order, and exactly once (the POST is not idempotent, so a second send is a second upload). When the executor declares `supportsUploadProgress`, `onProgress` reports and the last report's `sent` equals the length; otherwise progress is not checked. |
| `cancellation` | Cancelling a call whose response the server holds back surfaces the language's cancellation, not `network`, and the request ends at the server too: within the case's bound, the server sees every held exchange that arrived for the call closed while it still holds the reply, so an executor that stops waiting but leaves a send running (or sends the request twice and cancels one) fails. The held reply is released only after that verdict. |
| `page-walk-tag` | Swift, Kotlin and TypeScript ("Page walks"). Networked GETs carrying a `PageWalk` the executor was never told to begin, then cache-only reads of the same URL: an executor that answers them with no `walkTag` passes (it keeps no tags). One that returns a tag must return the tag of the request that last stored or refreshed the entry: a 200 under walk A's tag, a bare 304 under walk B's (retagged though nothing else changed), and none after a 200 from a request carrying no walk. |
| `page-walk-staging` | Swift, Kotlin and TypeScript, for an executor that implements `PageWalkStaging` (one that doesn't passes). Through `beginWalk`, `finishWalk` and cache-only reads of one URL the server changes on every fetch: a begun walk's 200 is not seen until it commits; an abandoned walk leaves the entry stored before it; a committed one is answered with its body and tag; of two overlapping walks committed in the opposite order to their begins, the later-begun one's entry stands. An executor that removes an entry on a 404 must not bring it back when a walk that stored it before the 404 commits. |
| `read-your-writes` | Through a client, on a project the suite has not read before (§13 "Read-Your-Writes Tokens"): an update the server answers 200 with `Fresh-After: v1.conformance-ryw`, then a read, which must reach the server carrying `Fresh-After: v1.conformance-ryw` exactly once (so the executor returned the update's header and sent the read's as given) and which the server answers 200 with an `ETag`, `Freshness: stale` and `Cache-Control: private, no-store`; the read returns that body. Then a cacheOnly read of the same project must miss: an executor that stored the stale answer fails. An executor with no store, or one that honours `no-store`, passes. |
| `fresh-after-store` | A GET carrying `Fresh-After` goes to the origin, revalidates and is stored, and no freshness claim is stored (§13 "Cache Policy and Reactive Reads", "Reads that carry `Fresh-After`"). Each step is one `execute`, directly, on a URL no other case reads. (1) A plain GET is answered 200 with `ETag` 1, `Cache-Control: private, max-age=3600` and version 1. (2) A networkOnly GET (`Cache-Control: no-cache`): the executor sends validators when this request carries `If-None-Match`. (3) A cacheOnly GET: the executor has a store when it answers version 1. (4) A GET under the default policy carrying `Fresh-After` and `Cache-Control: no-cache`, as the SDK sends it, which must reach the server (a store's copy is fresh for an hour, so one that keys on the policy and answers it from storage fails), carrying `ETag` 1 as `If-None-Match` when the executor sends validators; it is answered 200 with `ETag` 2, version 2, the same `Cache-Control`, `Freshness: fresh` and a `Fresh-After` token, and comes back as that 200, both headers included. (5) A cacheOnly GET: an executor with a store must answer version 2 (one that skipped the read in step 4 still holds version 1, and fails), carrying neither `Freshness` nor `Fresh-After`; one without misses. (6) A GET carrying `Fresh-After` and `Cache-Control: no-cache`, as the SDK sends it, must reach the server, carrying `ETag` 2 when the executor sends validators; a matching validator is answered by a bare 304 with no `Freshness` or `Fresh-After`, and the answer (the stored 200, or the server's 200 to an executor that sent none) must carry neither. An executor with no store passes by missing in (3) and (5). |
| `late-304` | A 304 refreshes only the entry its own request validated ("Page walks", §17 step 2). A plain GET stores version 1 under one `ETag`; a networkOnly GET (A) goes out carrying `If-None-Match` for it (networkOnly, so a store with a fresh entry still revalidates rather than answering A itself), and the server holds its reply; meanwhile another networkOnly GET (B) is answered 200 with version 2 under another `ETag`; then A is answered with a bare 304. A must come back 2xx, and a cache-only read must answer version 2: an executor that stores the 304's refresh of version 1 regardless writes the older page back over the newer one, and fails. Swift, Kotlin and TypeScript run it again for an executor that implements `PageWalkStaging`, with A as a begun walk's page, and read version 2 again after that walk commits. An executor that stores nothing, sends no validator, or doesn't let B reach the server while A is held passes. |
| `errors-pass-through` | A client on an executor that throws an error of the suite's own type surfaces that same instance, unwrapped (Rust: a `network` error whose `executor_error()` is that same box). This case checks the SDK side of the seam, the version the app links: the suite supplies the throwing executor, so the app's executor is not called. |

**Each case's time budget.** Go's, TypeScript's, Ruby's and Kotlin's suites give each case 60 s by
default and fail one not done within it ("did not finish within"; in Go the budget is the deadline of
every context the case's calls carry, so it binds an executor that honours its context); the entry
point takes another
(`executortest.CheckWith(e, executortest.WithCaseTimeout(d))`, `caseTimeoutMs`, `case_timeout:`,
`ExecutorConformance.check(caseTimeout) { … }`). Python's, Swift's and Rust's suites bound no case.
An executor may resend an idempotent read under its own policy (rule 2), and that backoff is spent
inside the budget: `statuses-pass-through` and `non-idempotent-once` each read a 500 or 503
through a client, and `error-keeps-stored` reads a 503 and a 500. A policy like Ktor's
`HttpRequestRetry` defaults (three retries at 1, 2 and 4 s plus up to 1 s of jitter each, about
10 s for a read that keeps failing) spends about 20 s in such a case. The suite's server answers
every attempt at those reads with the case's status and counts none of them, so retries change how
long a case takes, never its verdict. An app whose policy waits longer keeps its retry rule and
shortens the wait for the conformance run (a counting interceptor can show the retries still
happen), or passes a larger budget.

| SDK | Executor | Default | Typed outcomes | Conformance entry point |
|-----|----------|---------|----------------|-------------------------|
| Go | `basecamp.WithExecutor(e)`; `type Executor interface { Execute(ctx context.Context, req *ExecutorRequest) (*http.Response, error) }` | `basecamp.NewDefaultExecutor(cfg, tokenProvider, opts...)` | `basecamp.ErrCacheMiss`, `basecamp.ErrExecutorTimeout` (`errors.Is`); `ctx` cancellation | `executortest.Check(e)` (framework-free, returns a `Report`); `executortest.Run(t, e)` (package `basecamp/executortest`) |
| TypeScript | `createBasecampClient({ executor })`; `(request: ExecutorRequest) => Promise<Response>` | `defaultExecutor(options)` | `throw new CacheMissError()`, `TimeoutError`; `AbortError` | `runExecutorConformance(executor)` from `@37signals/basecamp/executor-conformance` |
| Ruby | `Basecamp::Client.new(executor:)`; any object responding to `call(request) → Basecamp::ExecutorResponse` | `Basecamp::DefaultExecutor` | `raise Basecamp::Executor::CacheMiss`, `Basecamp::Executor::Timeout` | `Basecamp::ExecutorConformance.run(executor)` |
| Python | `Client(executor=…)` / `AsyncClient(executor=…)`; `execute(request) → ExecutorResponse` (async on `AsyncClient`) | `basecamp.DefaultExecutor` / `basecamp.AsyncDefaultExecutor` | `raise basecamp.ExecutorCacheMiss`, `basecamp.ExecutorTimeout`; `asyncio.CancelledError` | `basecamp.testing.run_executor_conformance(executor)` (sync: `cancellation` reports not-applicable, as a blocking call has no cancellation to surface) / `await basecamp.testing.run_executor_conformance_async(executor)` |
| Swift | `BasecampClient(executor:…)`; `protocol RequestExecutor { func execute(_:) async throws -> ExecutorResponse }` | `DefaultExecutor` | `throw ExecutorError.cacheMiss`, `.timedOut`; `CancellationError` | `ExecutorConformance.run(_:)` in the `BasecampExecutorConformance` product |
| Kotlin | `BasecampClient { executor = … }`; `fun interface RequestExecutor { suspend fun execute(request: ExecutorRequest): ExecutorResponse }` | `DefaultExecutor { … }` | `throw ExecutorException.CacheMiss()`, `ExecutorException.Timeout()`; `CancellationException` | `ExecutorConformance.run { baseUrl -> executor }` (`com.basecamp.sdk.testing`, JVM) |
| Rust | `Client::builder(config).executor(e)`; `trait RequestExecutor { async fn execute(&self, ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> }` | `DefaultExecutor`, from `Client::default_executor()` on a client built without one | `ExecutorError::CacheMiss`, `::Timeout`; a dropped future | `basecamp_sdk::executor_conformance::run(executor)` (feature `executor-conformance`) |

#### Retrying an App Executor

Rule 2 hands an app executor the policy and leaves the resend to it. An app whose runtime sends once (a pending-write queue that wants a blip on an idempotent mark-read resent, not rolled back) would otherwise write §7's loop again. Swift and Kotlin ship it as an optional wrapper: `executor.retrying(maxDelay:isRetryable:)` returns an executor that sends each request through `executor` as `retryPolicy` says, the way the default executor does:

1. **Who is resent.** A request with `idempotent` false is sent once, whatever its policy (in Kotlin a hand-built request carrying `RetryPolicy.OPERATION_DEFAULT` gets its operation's declared policy first, as the default executor resolves it). So is a cache-only read (`only-if-cached`, or the cacheOnly policy): it reaches no origin, so a resend can't change its answer. Anything else gets `retryPolicy.maxAttempts` attempts, at least one.
2. **Statuses.** A response whose status is in `retryOn` is resent while attempts remain; any other, and the last attempt's, is returned as it came, so the client maps it as §6 says.
3. **Thrown errors.** Cancellation, the typed outcomes (`CacheMiss`, `Timeout`) and the SDK's `usage` refusal of a request it never sent are thrown at once. Any other error is resent while attempts remain when `isRetryable` says so, and thrown as it came otherwise. The default predicate, public as `ExecutorRetry.isNetworkFailure`, matches what the default executor resends: Swift's any `URLError` (cancellation aside) and the SDK's `network` error; Kotlin's an `IOException` and the SDK's `Network`, but not Ktor's `HttpRequestTimeoutException`, the whole request budget spent. An app error matches neither, so an app that wants its own failures resent passes a predicate that names them, and can call the default for the rest.
4. **The wait** before each resend is §7 step 3h's: the response's parsed `Retry-After` when it carries one, else the backoff (`baseDelayMs`, the policy's curve, the 30 s ceiling, up to 100 ms of jitter), from the default executor's own functions. A thrown error has no `Retry-After`. The wait ends with the caller's cancellation. An app with a person waiting can pass `maxDelay` (Swift `TimeInterval`, Kotlin `Duration`; no limit by default): when the next wait, from either source and jitter included, would be longer, the response is returned, or the error thrown, at once. It bounds each wait, not the call. It is not the policy cap §7 "Backoff Ceiling" rules out: that one resends sooner than the server asked, and this one doesn't resend.
5. **One send beneath.** Each attempt reaches the wrapped executor with a `retryPolicy` of one attempt (the rest of the policy unchanged), so wrapping the default executor doesn't multiply its loop.
6. **The seam is kept.** The result forwards `supportsUploadProgress`, and implements `PageWalkStaging`, forwarding both calls, exactly when the wrapped executor does. Its attempts are invisible to the client: the request hooks still see one `execute` per call, and `onRetry` still never fires. A stream body is reopened for each attempt by the wrapped executor, as rule "Bodies" already requires.

It is optional: an executor with its own retry rules keeps them, and the SDK neither requires nor detects the wrapper. Both SDKs test it over a scripted executor and over the default executor, and run the executor conformance suite through it over the default executor; no case of the suite requires a resend, so an app executor that sends once still passes.

### Cache Policy and Reactive Reads `[conformance]`

A cache-only read and a cached-then-fresh read are what an app with a cache asks for
most. Both are defined here, independent of who holds the cache: the SDK store (§17),
an HTTP cache beneath the default executor's transport, or an app executor's own.

The policy is a request option (§13): a value under the SDK's own key. It and the
page-walk key ("Page walks" below) are the only keys in `values` the SDK reads.

| | Swift | Kotlin | TypeScript | Go |
|-|-------|--------|------------|----|
| Key | `CachePolicy.Key` (a `RequestOptionKey`) | `CachePolicy.Key: AttributeKey<CachePolicy>` | exported symbol `CACHE_POLICY` | the `RequestOptions.CachePolicy` field |
| Set it | `.init().with(CachePolicy.Key.self, .cacheOnly)` | `RequestOptions.with(CachePolicy.Key, CachePolicy.CacheOnly)` | `{ values: { [CACHE_POLICY]: "cache-only" } }` | `WithRequestOptions(ctx, RequestOptions{CachePolicy: CachePolicyCacheOnly})` |
| Values | `.default`, `.cacheOnly`, `.networkOnly` | `Default`, `CacheOnly`, `NetworkOnly` | `"default"`, `"cache-only"`, `"network-only"` | `CachePolicyDefault` (the zero value), `CachePolicyCacheOnly`, `CachePolicyNetworkOnly` |

Each value means what the matching HTTP request directive means (RFC 9111 §5.2.1),
one request wide:

| Policy | Directive | With the SDK store |
|--------|-----------|--------------------|
| default | (none) | Revalidate: send the stored validators; a 304 is answered from the store. |
| cacheOnly | `only-if-cached` | Answer from the store without sending anything; no entry is ⊥ `cache_miss` (§6), the analogue of the 504 RFC 9111 prescribes. |
| networkOnly | `no-cache` | Go to the origin before using anything stored, as RFC 9111 §5.2.1.4 says: validators may be sent and a 304 confirms what is stored; store what comes back. For a caller that must not be answered from storage without the origin's word. |

The SDK store keys an entry on the URL and every credential the request carries: `Authorization`,
`Cookie`, and any other header the client's auth strategy sets, each by name and value, so two
identities, a token and a cookie session among them, never share an entry. It keeps the
response's `Link`, `X-Total-Count` and final URL with it, so a walk answered from the store
resolves its pages as the network walk would. It steps aside entirely (no lookup, no validator,
nothing stored) for a call that carries `configure` or any caller header, conditional headers
included, since either can change what the response is for; such a call under cacheOnly is
`cache_miss` without sending anything, because nothing local can answer it. An entry is removed
on 401, 403, 404 and 410.

A value that is not one of these (a caller's own type under the key in a dynamically
typed language) is treated as default. The policy has no effect on a request that is not
a GET. Nor does it reach an executor on one: on a non-GET request the SDK replaces the
policy with default in the options it hands `execute`, so a composite's write, or any
mutation, called with a caller's cacheOnly is sent, not refused as a miss. "Cached-then-fresh" is not a policy: one request cannot be both. It is a
sequence of two, which "Reactive Reads" below composes.

**No SDK store.** When the client has no store, the SDK acts on the policy in HTTP's
terms only: on a GET whose policy is cacheOnly or networkOnly it sets
`Cache-Control: only-if-cached` or `Cache-Control: no-cache` before the caller's
headers (§13 "Order on each request"), so a caller `Cache-Control` header replaces it,
and the transport also receives the key with the rest of the options. An app whose
transport has an HTTP cache (URLCache, OkHttp, a service worker) gets the policy with no
glue (Swift's default transport has none: "Revalidated responses" above); a custom transport may honour, reinterpret or ignore the key. What such a cache
answers to `only-if-cached` on a miss (504, usually) is `cache_miss`, as §6 step 10
maps a 504 answering a request that carried `Cache-Control: only-if-cached`: not
retryable, and the default stack never retries it.

Under an app executor the policy reaches `execute` in the request options, and the
SDK also sets the matching `Cache-Control` header as above, so an executor that keys on
either sees it.

**Reads that carry `Fresh-After`.** For 15 s after a write, every GET the SDK sends
carries `Fresh-After` (§13 "Read-Your-Writes Tokens"), under the default policy. A
store, the SDK's or an app executor's, treats such a GET as networkOnly, whatever the
policy in its options says. The SDK sends it with `Cache-Control: no-cache` (unless the
caller set its own), so an HTTP cache that honours request directives (URLCache, OkHttp's)
already does:

- **Not answered from the store.** It goes to the origin; the token is what the server
  judges, and a stored copy predates the write.
- **Still revalidated and stored.** It is not a reason to step aside: it sends the
  validators the store would send for that URL, a 304 is answered from the entry it
  validated, and a 2xx is stored as any other would be (`Freshness: stale` aside). A
  store that skips these reads keeps the body from before the write, and the next
  cache-only read, the cache pass of `observe` among them, shows the old state.
- **No freshness claim is stored.** `Fresh-After` and `Freshness` describe one
  exchange: the write a token came from, the replica a read was answered by. A store
  never keeps either response header, so a cache-only answer carries neither. A 304
  answered from the store carries the 304's own `Freshness` and `Fresh-After`, or none
  where the 304 has none, never the stored response's: an old `fresh` would confirm a
  `require` read the server never confirmed, and an old token would be captured again
  as if it were new.

The executor conformance case `fresh-after-store` checks all three.

#### Reactive reads


```
RECORD Observed<T>
  value        : T
  source       : "cache" | "network"
  not_modified : Boolean   -- network only: every request of the read was answered 304 from
                           -- the store, or, under an app executor, came back 2xx with
                           -- notModified set ("Revalidated responses"), so value equals
                           -- the cached emission's. False for a read that sent nothing.
END

FUNCTION observe(read: (RequestOptions) → T, options) → Stream<Observed<T>>
  1. If the client has a store (§17) or an app executor:
       cached ← read(options with policy cacheOnly)
       success → emit Observed(cached, "cache", false)
       any error (cache_miss, a corrupt entry, …) → emit nothing for the cache
  2. fresh ← read(options with policy networkOnly)
     success → emit Observed(fresh, "network", not_modified); the stream ends
     error   → the stream ends with the error, as §6 maps it (its retryable flag set);
               a cache emission already made stands
END
```

`observe` is one generic combinator per SDK, not a generated method per operation: it
takes any read — a generated operation, a page sibling (§8), a composite (§18) — as a
closure over the request options it is handed, and so covers every read that passes
those options on to every call it makes. A read that drops them cannot be observed:
its cache pass goes to the wire and would be labelled `cache`. Composites that take
no request options yet (`recordings.summarize` among them) are in that set until
they thread options through to their constituent reads. The options passed in are the caller's (headers, values,
`configure`), with the policy key replaced; a policy the caller set on them is
overridden.

| SDK | Form | Stream |
|-----|------|--------|
| Swift | `client.observe { options in try await … (requestOptions: options) }` | `AsyncThrowingStream<Observed<T>, Error>` |
| Swift | `client.observePages { continuation, options in try await …Page(continuation: continuation, requestOptions: options) }` | `AsyncThrowingStream<ObservedPages<T>, Error>` |
| Kotlin | `client.observe { options -> … (requestOptions = options) }` | cold `Flow<Observed<T>>` |
| Kotlin | `client.observePages { continuation, options -> …Page(continuation = continuation, requestOptions = options) }` | cold `Flow<ObservedPages<T>>` |
| TypeScript | `client.observe((options) => …(…, options))` | `AsyncIterable<Observed<T>>` |
| TypeScript | `client.observePages((continuation, options) => …Page({ continuation }, options))` | `AsyncIterable<ObservedPages<T>>` |

- **Two emissions when there is something stored**, one when there is not. Under an app
  executor, "stored" is the executor's to say: the cache pass is one `execute` carrying
  the cacheOnly policy in its options (and `Cache-Control: only-if-cached`), and a
  `CacheMiss` or a 504 answer (`cache_miss`) means no cache emission. So one combinator
  drives cached-then-fresh over an app's own cache. Under the default executor with no
  store there is one emission: nothing local can answer, and an `only-if-cached` sent to
  the origin could come back fresh and be labelled `cache`.
- **The network emission always comes**, even on a 304, so a caller knows revalidation
  finished; `not_modified` lets it skip a redraw. Under an app executor it is true when
  every GET `execute` of the pass returned a 2xx with `notModified` set; one fresh
  answer, or one executor that leaves the flag false, makes it false.
- **Stale on error.** A failed revalidation ends the stream with the error after the
  cached emission, which the caller keeps showing. The entry stays for a retryable
  error and, with the SDK store, is removed for 401, 403, 404 and 410 (§17), so the next
  cacheOnly read misses rather than resurrecting what the server refused. An app
  executor's store keeps its entry for a 5xx too ("Request Executor" rule 3, checked by
  `error-keeps-stored`); whether a 401, 403, 404 or 410 removes it is that store's call.
- **Cancellation.** Cancelling the stream cancels the request in flight: cancelling
  the consuming Swift task, or the coroutine collecting the Kotlin flow; in
  TypeScript, leaving a `for await` loop early (or calling the iterator's
  `return()`) — an iterator merely dropped is not closed, so pass an `AbortSignal`
  in the request options to cancel one that is.
- **Pages.** Observe one page at a time: `observe { listPage(continuation, options) }`,
  or a walk with `observePages` (below) where the client has it.
  The cached and fresh emissions each carry their own `next`; follow the fresh one
  when it arrives. If it differs from the cached one, the list shifted, and later pages
  read from the store may overlap or skip items, so re-observe them from the fresh
  continuation. `observePages` makes that check itself, by page walk (below).

  **The network pass is networkOnly**, not default: its whole point is the origin's
  answer, stored for the next cache pass. Under an app executor whose cache stores
  only what a networkOnly read brings back (a common model: default may be answered
  from storage and stores nothing new), a default network pass would never fill the
  cache, and every observe would emit the network value alone. With networkOnly the
  first observe of a URL emits network, and the next emits cache then network.

```
FUNCTION observePages(readPage: (Continuation?, RequestOptions) → Page<T>, options) → Stream<ObservedPages<T>>
  1. Cache pass, when the client has a store or an app executor: read the first page with
     policy cacheOnly. If its walk tag is "W/1" for some walk id W, read each next page from
     its continuation and keep page k only if its walk tag is "W/k"; stop before the first
     page that misses, fails or carries another tag (or none). If the first page has no
     walk tag, stop after it: nothing proves a second page came from the same read. If the
     first page hit, emit ObservedPages(pages: the kept pages, source: "cache",
     complete: whether the last kept page had no next).
  2. Network pass: a fresh walk id W. If the store stages walks, beginWalk(W). Walk from
     the first page with policy networkOnly, page k's request carrying PageWalk(W, k), up
     to the client's maxPages. When the walk ends (a page with no next, or maxPages), and
     the store stages walks, finishWalk(W, commit: true); then emit
     ObservedPages(pages: all of them, source: "network", complete: whether the last page
     read had no next, not_modified: whether every page's request was a revalidation, by
     observe's rule, and the cache emission held as many pages); the stream ends. A cache
     emission's not_modified is false.
     An error, or cancellation, ends the walk with finishWalk(W, commit: false) (when the
     store stages walks), and the stream with the error; a cache emission already made stands.
END
```

`observePages` keeps the cached prefix where `observe` over a whole walk is all or nothing
(a miss on page 2 would discard page 1). `complete` means the walk reached a page with no next link, in either pass. A walk that `maxPages` stops with a next link still present is not complete; it is truncated, as in §8. So an app that reconciles its own copy against the walk, removing what the walk didn't return, may do so only on a complete emission. It takes a page sibling (§8 single-page reads) and
lands with them, in the same SDKs as `observe`: Swift, Kotlin and TypeScript.

#### Page walks

A store keeps one entry per URL, so the pages a cache pass reads were each stored by
whichever read last wrote that URL. A network walk that fails after page 1 leaves the new
page 1 linked to the old page 2; a single-page read of page 1, or a walk `maxPages` cut
short, does the same. Joined, they repeat or drop rows, and the old last page can make
the join look `complete`. A page walk records which read stored each page, so the cache
pass never joins two reads, and lets a store hold a walk's writes until it ends, so a
failed or cut-off read leaves the last finished one whole.

```
RECORD PageWalk                        -- a request option under the SDK's page-walk key
  id   : String                        -- fresh per walk (a UUID); never contains "/"
  page : Integer                       -- 1 for the first page, k for the k-th
  tag  : String                        -- id + "/" + page, in decimal: what a store keeps
END
```

- **Who walks.** The network pass of `observePages`, and a paginated `list` that reads
  every page (§8: no page selected, no item cap), on a GET whose policy is not
  cacheOnly, on a client with a store or an app executor. Each page's request carries
  its `PageWalk` in its options. The SDK sets the key itself, over any the caller set,
  and removes it from a cache pass's options, from every non-GET and from the pages of
  any other paginated read. An SDK may remove one the caller set from single reads
  too. A stream of a list's items that the caller may stop anywhere (Kotlin's
  `listAsFlow`) is not a walk: its pages are stored untagged.
- **Tags (every store).** An entry a request carrying a `PageWalk` stores, a 200 or a 304
  that refreshes it, is stored with that walk's `tag`, even when the 304 changed nothing
  else. For a request carrying none, a 200 is stored with no tag, and so is a 304 that
  changes what the entry answers with (its `ETag`, `Link`, `X-Total-Count` or URL); a 304
  that changes none of those leaves the stored tag. A
  cache-only answer returns the stored tag: an app executor in `ExecutorResponse.walkTag`
  (an empty string is none), read on a GET answered 2xx only. A store that keeps no tags
  is correct, and its cache emissions hold the first page alone.
- **Staging (optional).** A store stages walks when the client can call `beginWalk` and
  `finishWalk` on it: the SDK store always; an app executor that implements
  `PageWalkStaging`. It stages only the ids begun on it: a request carrying an id it never
  began (an executor wrapped by one that doesn't forward the calls) is stored at once,
  tagged. For a begun walk it holds every store and refresh until `finishWalk`, unseen
  by any read. A 304 holds a refresh only while the stored entry still carries the ETag
  the request sent (§17 step 2): when that entry was removed, or replaced under another
  ETag, after the request went out, the 304 answers its own request and nothing is held,
  so the walk commits without that page and the next cache pass stops before it. `finishWalk(W, commit: true)` writes them, each over the entry stored now
  unless that entry was written by a staged walk begun after W (begin order, not
  finish order, so of two overlapping walks the later one's list stands). `commit: false`
  drops them. A removal (401, 403, 404, 410, where the store removes) is never held: it
  applies at once, and drops that URL from every walk being held, so a commit cannot
  bring back what the server refused. What it holds is the process's alone, and bounded:
  a walk never finished (the process ended, a stream dropped unclosed) leaves nothing
  behind but the store as it was, and a store may forget the oldest held walk to make
  room, whose commit then writes nothing. Both calls are async and never fail; the SDK
  calls `finishWalk` exactly once for each `beginWalk`, cancellation included, and never
  from a cancelled context, so a cancelled read can't cut a commit or an abandon short.
- **What each store gives.** A store that stages: a failed or cancelled walk leaves the
  last finished walk whole, and the next cache pass shows it. A store that tags but
  doesn't stage: the newest read's pages up to the first page it didn't rewrite. Neither:
  the first page alone. In no case does a cache emission join two reads, or call such a
  join `complete`. A finished walk is one that ended, at the last page or at `maxPages`;
  the cache then holds what its network emission showed, `complete` or not.
- **What it doesn't cover.** A single-page read of page 1 (`observe` over a page sibling,
  a `listPage` call) stores page 1 untagged, so the next cache pass shows page 1 alone
  until the next walk. A cache-only `list` still reads stored pages without checking
  their tags; read a list cached-then-fresh with `observePages`.

| SDK | Walk key | `walkTag` on a response | Staging |
|-----|----------|-------------------------|---------|
| Swift | `PageWalk.Key` (value `PageWalk`) | `ExecutorResponse(…, walkTag:)` | `protocol PageWalkStaging { func beginWalk(_ id: String) async; func finishWalk(_ id: String, commit: Bool) async }`; `DefaultExecutor` conforms, for its store |
| Kotlin | `PageWalk.Key: AttributeKey<PageWalk>` | `ExecutorResponse(…, walkTag = tag)` | `interface PageWalkStaging { suspend fun beginWalk(id: String); suspend fun finishWalk(id: String, commit: Boolean) }` |
| TypeScript | exported symbol `PAGE_WALK` (value `{ id, page, tag }`) | `return markWalkTag(response, tag)`; `walkTagOf(response)` reads it | optional `beginWalk(id)` and `finishWalk(id, commit)` properties on the executor function, each returning `void` or a `Promise<void>` |
| Go, Ruby, Python, Rust | not yet: they land with `observePages` | | |


---

### Read-Your-Writes Tokens `[conformance]`

A client that writes and then reads can be answered by a database replica that has not yet
applied its write: the to-do it just completed reads as open, and an app that redraws from
the read reverts the row. The server cures that with a token it mints after the write
commits and judges when the client echoes it. To the client the token is opaque, like a
pagination cursor or an `ETag`: it is stored and sent back, never parsed, compared or
edited. The server may change what it holds (it is versioned), and a token from another
app means nothing here. Nothing in this section changes a request against a server that
sends no tokens.

**The wire.**

| Header | Direction | Value |
|--------|-----------|-------|
| `Fresh-After` | response | One token: 1 to 512 characters of `[A-Za-z0-9._-]`. The server sends it on a response whose request committed a write (every 2xx answering a POST, PUT, PATCH or DELETE, and a read that wrote). |
| `Fresh-After` | request | The client's live tokens, oldest first, joined by `", "`: at most 4. Sent on GET and HEAD only. |
| `Freshness` | response | On a read that carried tokens: `fresh` when what the server read reflects every write the tokens it could read name, `stale` when it does not. Absent means unknown: a server from before this section, a read whose tokens the server could use none of (expired, unreadable, another app's), or an error while it checked. |

The SDK reads a response's `Fresh-After` only when the whole value matches the token
grammar; anything else (a list, a parameter, an empty value, an over-long one) is ignored
and changes nothing. `Freshness` is compared case-sensitively with `fresh` and `stale`; any
other value is unknown and changes nothing. A request's `Fresh-After` is at most 2,048 bytes
(`FRESH_AFTER_MAX_HEADER_BYTES`), the most the server reads: when the live tokens would
exceed it, the oldest are left off until they fit.

**The jar.** Each client holds one jar: the tokens its writes earned, for one identity on
one origin. A client's account clients share their parent's jar. It holds at most 4
entries of `(token, receivedAt)` in the order they were received, where `receivedAt` is
read from a monotonic clock. It lives in memory only (a token
lives 15 s, so there is nothing worth persisting) and is safe to use from concurrent calls,
threads or actors.

**Capture.** When the SDK receives a response through the executor (the default executor
or an app's), whatever the method and status, it reads `Fresh-After` before it decodes or
maps anything, so a 204 and an error response capture alike. It captures only from a
response to a request on the API origin, the one origin tokens are sent to: a response from
anywhere else (a redirect hop or download hop 2 on a storage host, an absolute URL off the
origin) is neither captured nor judged, so a foreign server can neither fill the jar's four
places nor confirm a read. A token T answering a request on the API
origin:

1. drops any held entry whose token equals T;
2. adds T with `receivedAt` now;
3. drops the earliest received while more than 4 are held.

A newer token does not replace an older one. A token names only the writes the primary
that minted it had made, so after a failover, or a switch back to a former primary, it
need not cover a write an older token names. The server joins every token a read sends.
Serial writes therefore hold up to 4 tokens for 15 s each, and so do overlapping writes
answered in either order. The rule needs no parsing and no order among tokens. A
cache-only read (§13 "Cache Policy and Reactive
Reads") captures nothing: its answer came from a store, never from the origin.

**Expiry.** An entry is live for 15 s after `receivedAt` (`FRESH_AFTER_TTL`); an expired
entry is never sent and is dropped. Nothing drops one early: no server tells a client a token
is unusable (a read whose tokens it could use none of carries no `Freshness`, the same as an
error while it checked), and a dropped token could never confirm its write.

**Attach.** On every GET and HEAD the SDK hands the executor, when the jar holds a live
entry, the SDK sets `Fresh-After` to the live tokens, and `Cache-Control: no-cache` unless
the request already carries a `Cache-Control` of the SDK's own. That covers every page of a
walk, a download's hop 1 (§14), and the read a composite makes before its write (§18). The
`no-cache` is what keeps any cache beneath (the SDK store, a transport's URLCache or OkHttp
cache, an app executor's) from answering a read that asks for its writes from a copy stored
before them: it revalidates, as RFC 9111 §5.2.1.4 says, and the server judges the token on
the way. Both are set after the SDK's own headers and before the caller's (§13 "Order on
each request"), so a caller's `Fresh-After` or `Cache-Control` replaces the SDK's. With no
live entry nothing is set, and the request is byte for byte what it was before this
section. The default stack reads the jar for each attempt it sends, a retry included, so a
retry carries a token an earlier attempt earned and never one that expired in the wait; the
key, by contrast, is one per call (below). An app executor, or a `DefaultExecutor` one
wraps, sends what the request it was handed carries. Neither is set:

- on a POST, PUT, PATCH or DELETE (the server ignores it on a write);
- on a cache-only read: the cacheOnly policy, or a caller `Cache-Control` carrying
  `only-if-cached` (the decision reads the caller's headers, though they are set after);
- on a call whose freshness mode is `omit` (below);
- on any request off the API origin: a redirect hop that leaves the origin loses it where it
  loses `Authorization` (Redirect Handling above), and download hop 2 never carries it.

**Not a caller header.** The SDK's own `Fresh-After` is not a caller header: it does not
make the ETag store step aside (§17 step 2), and it is not part of the cache key. Otherwise
every read within 15 s of a write would bypass the store.

**The store.** A 2xx carrying `Freshness: stale` is returned to the caller but never stored:
the entry already held stays (§17 step 3). A 304 carrying `Freshness: stale` still answers
from the entry it validated, and stores nothing back (§17 step 2). The server sends
`Cache-Control: no-store` on a stale answer too, but the §17 store reads no `Cache-Control`,
so this rule is what keeps it out.

**Through the executor seam.** The jar sits above the executor (§13 "Request Executor"):
tokens go out in `ExecutorRequest.headers` and come back in `ExecutorResponse.headers`, so
an app executor needs nothing new and the records gain no member. An app executor owes
what it already owes every header: it sends `Fresh-After` and `Cache-Control` as given,
and returns the response's `Fresh-After` and `Freshness` unchanged (for a 304 it resolves
from its store, the 304's `Freshness`, which says whether the copy it confirmed is fresh).
One that keeps a store also never stores a 2xx carrying `Freshness: stale`, and leaves the
entry it held; the server marks such an answer `Cache-Control: private, no-store`, so a
store that honours `no-store` already complies. One that keeps a store also treats a GET
carrying `Fresh-After` as networkOnly, revalidating and storing it, and never stores
`Fresh-After` or `Freshness` or carries a stored one into a 304's answer (§13 "Cache
Policy and Reactive Reads", "Reads that carry `Fresh-After`"). The executor conformance
cases `read-your-writes` and `fresh-after-store` check the round trip, the stale answer
and the store.

**Freshness mode.** A per-call request option the SDK reads, under its own key (§13
"Per-Call Request Options"):

| Mode | Meaning |
|------|---------|
| `automatic` | The default. Tokens are attached; `Freshness` changes nothing about the call. |
| `require` | Tokens are attached, and a GET or HEAD whose response maps to success (a 2xx, or a 304 the store resolved) fails unless that response carries `Freshness: fresh`: `stale` and unknown fail alike, with the typed error below. A response from off the API origin (a read redirected elsewhere) is never judged, so its `Freshness` counts as unknown. The SDK never resends it. For a walk, every page must be fresh; the first page that is not ends the walk with the error. A response that maps to an error surfaces that error as before. A cache-only read under `require` always fails (a store cannot confirm anything). Ignored on any other method. |
| `omit` | No tokens are attached; capture still runs. For a background poller that doesn't need its reads confirmed and shouldn't spend the server's wait on them. |

`require` is how a writer confirms a write: read with it, and on the error keep the pending
state. While a token is live, a later `require` read can still confirm; once none is (15 s
after the write), nothing can, and the writer falls back to what it
did before this section (a hold, then a plain read). Unknown fails because
nothing confirmed the write: a server from before this section, a token the server could
not read, an error while it checked, or a jar with no live token. So `require` against a
server that sends no tokens always fails; it is opt-in for that reason.

The error is not one of §6's status-mapped errors, and never retryable. It carries
`freshness` (`stale` or `unknown`) and the response's HTTP status. Where an SDK's
errors carry an exit code, its exit code is 7, `api_error`'s: a CLI reports a read it could not
confirm as it reports any other answer it could not use. In Swift and Kotlin,
whose `BasecampError` is closed, it is a separate type, so an exhaustive `switch` or `when`
over `BasecampError` still compiles.

| SDK | Set the mode | Values | Error |
|-----|--------------|--------|-------|
| Go | `WithRequestOptions(ctx, RequestOptions{Freshness: FreshnessRequire})` | `FreshnessAutomatic` (the zero value), `FreshnessRequire`, `FreshnessOmit` | `*basecamp.NotConfirmedError` (`errors.As`); `Freshness`, `HTTPStatus` |
| TypeScript | `{ values: { [FRESHNESS_MODE]: "require" } }` | `"automatic"`, `"require"`, `"omit"` | `NotConfirmedError` (`freshness`, `httpStatus`) |
| Ruby | `RequestOptions.new(freshness: :require)` | `:automatic`, `:require`, `:omit` | `Basecamp::NotConfirmedError` (`freshness`, `http_status`) |
| Python | `RequestOptions(freshness="require")` | `"automatic"`, `"require"`, `"omit"` | `basecamp.NotConfirmedError` (`freshness`, `http_status`) |
| Swift | `.init().with(FreshnessMode.Key.self, .require)` | `.automatic`, `.require`, `.omit` | `NotConfirmedError` (`freshness`, `httpStatus`) |
| Kotlin | `RequestOptions.with(FreshnessMode.Key, FreshnessMode.Require)` | `Automatic`, `Require`, `Omit` | `NotConfirmedException` (`freshness`, `httpStatus`) |
| Rust | `RequestOptions::new().freshness(FreshnessMode::Require)` | `Automatic`, `Require`, `Omit` | `Error` with `ErrorCode::NotConfirmed` (`not_confirmed`; `ErrorCode` is `#[non_exhaustive]`) |

A value that is not one of these (a caller's own type under the key in a dynamically typed
language) is treated as `automatic`.

**The jar's handle.** Each client exposes its jar, for traffic the SDK does not send (an
app's own networking for some screens, a WebView it hands a token to, a CLI that carries one
across processes):

- `tokens()`: the live tokens, oldest first;
- `absorb(token)`: adds a token received elsewhere, as if it arrived now; a value outside
  the token grammar is refused with `usage`;
- `clear()`: drops every entry.

| SDK | Handle |
|-----|--------|
| Go | `client.FreshAfter()` → `*FreshAfterJar` with `Tokens()`, `Absorb(token) error`, `Clear()` |
| TypeScript | `client.freshAfter`: `tokens()`, `absorb(token)`, `clear()` |
| Ruby | `client.fresh_after`: `tokens`, `absorb(token)`, `clear` |
| Python | `client.fresh_after`: `tokens()`, `absorb(token)`, `clear()` |
| Swift | `client.freshAfter`: `tokens()`, `absorb(_:)`, `clear()` |
| Kotlin | `client.freshAfter`: `tokens()`, `absorb(token)`, `clear()` |
| Rust | `client.fresh_after()`: `tokens()`, `absorb(token)`, `clear()` |

**Browsers.** A browser shows a cross-origin script only the response headers the server
exposes, and preflights a request carrying `Fresh-After`. Until a server exposes
`Fresh-After` and `Freshness` and allows `Fresh-After`, a browser client captures nothing
and sends nothing: it stays exactly as it was.

**What a result does not carry yet.** The design this section implements also puts a
read's `freshness` on its result: `observe` emissions, §12's request results and Go's
response meta. That is additive and comes later; today a caller learns it through
`require`, or from the response headers its executor or transport sees.

**Conformance.** `conformance/tests/read_your_writes.json` runs a write and the calls after
it on one client (`priorCalls`, §19): capture on a write and on a 204, the echo (with its
`no-cache`) on the next read and on every page of a walk, serial writes keeping each token,
no echo on a write, the `omit` mode, the 15 s expiry (two reads the mock holds 8 s each),
a retried read carrying the token its first attempt earned,
an unrecognised `Freshness` and a missing one that drop nothing, a stale read
not stored beside a fresh one that is, and `require` against `fresh`, `stale`, an
unrecognised value and no answer. The harness runs one call at a time, so two overlapping writes answered in
reverse order are each SDK's own test, with concurrent calls.

### Idempotency Keys `[conformance]`

A create whose response is lost cannot be resent safely: the server may have committed it,
and a resend makes a second. `Idempotency-Key` (IETF draft-ietf-httpapi-idempotency-key-header)
fixes that on a server that honours it: the client names the create before its first send,
and the server answers a resend under that name with what the first attempt created, never
a second one. A resend to a server that ignores the key is the duplicate the key exists to
prevent, so the SDK resends a create only to an origin that has said it honours keys.

**Which requests carry a key.** Every POST of a named operation that §7 Gate 2 does not
already make retryable (the operation is not `idempotent`). An operation the app names
itself, to call an endpoint the SDK doesn't model yet, is one of these: the SDK knows
nothing that would make it safe to send twice. Not an idempotent POST, a raw POST sent with
no operation name, any other method, OAuth traffic (§16), or download hop 2.

**The key.** A caller's `Idempotency-Key` header (§13 caller headers, matched
case-insensitively) is sent exactly as given, on every attempt: that is how an app that
resends a create after a restart passes the key it persisted with the pending record, and
callers have been passing such headers through per-call options all along (the
`request_options.json` case sends a bare `key-4` and must still see `key-4` on the wire).
The SDK neither quotes nor unquotes it. It refuses, with `usage` before sending on any
request, only a value no header can carry as a key: an empty one, one over 257 characters
(255 between a pair of quotes), or one holding any character outside `0x20`–`0x7E`.

Without one, the SDK mints a key at the call's first send: a lowercase version 7 UUID (RFC
9562), whose first 48 bits are the Unix time in milliseconds it was minted, as a
structured-field string, between double quotes (`"0190f3c2-7b1e-7…"`). It is minted once per
call, immediately before the first attempt and outside the retry (§7) and 401 replay (§4)
loops, so every attempt of that call carries the same value. A UUIDv7 carries its own age,
and that is what makes a resend safe for good: a server refuses a key older than its window
without running it, so a key it has forgotten can never create again. An app that queues a
write and sends it later (an outbox) mints its own UUIDv7 at the write's first send,
persists it with the pending record, and passes it as the caller header on every send. Any
other caller key is honoured for the window and then forgotten. Each call has its own key; a
composite (§18) forwards a caller's key to its constituent calls as it forwards any caller
header, and each constituent POST otherwise mints its own. Under an app executor the key is
in `ExecutorRequest.headers` like any header.

The window is the server's configuration, not the SDK's: the SDK holds no number for it and
reads none. It learns the window's end only from the server's refusal (below).

**Support, per origin.** Each client (its account clients share it) knows one of three
things about its API origin: unknown (where it starts), honoured, or not honoured. A
response on the API origin carrying `Idempotency-Key-Honored: ?1`, to any request, whatever
the status, makes it honoured. A 2xx on the API origin without that header makes it not
honoured: a server rolled back past its key handling stops advertising, and the client
stops resending on its next 2xx. Nothing else changes it: not an echoed key, not a response
from another origin, not an error status without the header. Nor does a response whose body
fails before it is read whole have to: several native clients hand over no response until the
body is in, so to them it is an answer lost, as one lost before its headers is, and it leaves
the jar and support as they were. It lives in memory for the
client's lifetime and is never persisted or shared between clients.

**Retry.** §7 Gate 2 reads: a POST is retry-eligible when its operation is `idempotent`, or
when it carries a key and the origin is honoured. That is read at each retry decision, not
once per call. Such a create retries under the `retry` block `behavior-model.json` declares
for it (until now inert metadata, §7): its `retry_on` statuses, its `max` and backoff, and
network errors where the SDK retries those, with the same key on every attempt. One answer
joins `retry_on` for a keyed POST: a 409 whose error body (§6) has `code`
`idempotency_in_progress` is the first attempt still running, and is retried like a 503,
its `Retry-After` honoured. Any other 409 stays final, as does a 422 with `code`
`idempotency_key_reused` (the key was sent with a different request), which maps as any 422.
Under an app executor, `ExecutorRequest.idempotent` is true for a keyed POST when the
request is built while the origin is honoured, and `retryPolicy` carries that block; an
executor that resends must resend the same key.

**Probe on ambiguity.** A keyed POST whose response is lost (a network error or timeout
once the request may have been sent) while the origin is unknown sends one probe: a
`GetMyProfile` call on the same account, through the same stack, carrying no caller headers,
no key and no `Fresh-After`, and capturing nothing but support. Only its headers count; its
body, its status and any failure are discarded. If the probe left the origin honoured, the
create is resent under the same key, counting the failed attempt; otherwise the create's own
failure surfaces, unchanged. A status is never ambiguous here: a 5xx is an answer, and a
create on an honoured origin retries only the statuses its `retry` block names. A client
probes only when the resend could follow: at most once per call; never while the origin is
known; never under an app executor (whose retries are its own); not when the SDK would not
resend that failure on an honoured origin (it makes one attempt, its retries are off, the
body can't be sent again, or it never resends that kind of failure); and not when the call's
own time is spent. A per-attempt timeout leaves it time (Go's `http.Client.Timeout`); a
deadline over the whole call, the caller's cancellation, or a failure to connect at all (the
request never left) does not, and those surface at once. A connection that failed after the
request may have been written (a reset, a browser's opaque `Failed to fetch`) counts as
sent.

**Refusals.** A server that honours keys may refuse one without running the request. The
SDK reads the error body's `code`:

| Status, `code` | Meaning | The SDK |
|----------------|---------|---------|
| 409 `idempotency_in_progress` | the first attempt is still running | retries (above) |
| 409 `idempotency_outcome_unknown` | an earlier attempt failed after it may have committed | fails with the outcome-unknown error |
| 409 `idempotency_unreplayable` | an earlier attempt succeeded, and its answer can't be replayed | fails with the outcome-unknown error |
| 410 `idempotency_key_expired` | the key is older than the server's window, or predates its key handling | fails with the outcome-unknown error |
| 400 `idempotency_unsupported` | this operation does not take a key | resends once without the key, if the SDK minted it; a caller's key fails as any 400 |

The keyless resend is a new request, not a retry: it is never retried itself. Under an app
executor the SDK hands the executor that second request.

**The key is the SDK's, not `configure`'s.** A `configure` hook (§13 "Per-Call Request
Options") runs after the key is set, on every attempt, and it may not touch it: a hook that
adds an `Idempotency-Key` the request did not carry, removes the one it carried, or changes
its value is refused with `usage` before that request is sent, as a hook that moves the
origin or changes the method is. On a retry, that ends the call with the `usage` error and
nothing more is sent: no further attempt. A probe (above) can already have gone out by then:
it runs between a lost answer and the next attempt's `configure`, since it is what makes that
attempt eligible, and it carries no key and creates nothing, so nothing follows the refusal. So every attempt the SDK sends carries
the key it set, and the retry, probe and resend rules above never have to ask which key an
attempt actually sent. A caller who wants their own key passes it as a caller header (above),
which every attempt then carries. Where an SDK's errors carry the key (below), the `usage`
error carries it only if a request carrying that key already went out in this call: none on
attempt 1, and on a later attempt or the keyless resend the key the earlier attempt sent. Likewise a read is cache-only (§13 "Cache Policy and Reactive Reads") by the request as
`configure` left it: a hook that adds `Cache-Control: only-if-cached` makes the answer capture
no token, change no support and confirm no `require`. A client on an app executor
refuses `configure`, so this arises only on the SDK's own stack.

**The outcome-unknown error.** It says the create may or may not have happened, and names
the key, so that a person, an agent or an outbox can check, or resend under the same key.
It is never retryable, carries `idempotencyKey` (the value the request sent) and the HTTP
status, and exits 7 (`api_error`'s) where an SDK's errors carry an exit code. Where an SDK's
errors form a class hierarchy, it is a subclass of its API error, so a handler for API errors
still catches it. Its code is `outcome_unknown` where an SDK's codes are an open set (Go's
string constants, Rust's `#[non_exhaustive]` enum, Ruby); where they are a closed type a
caller may match exhaustively (TypeScript's `ErrorCode` union, Python's `ErrorCode`
`StrEnum`), a new member would break that match, so the error keeps code `api_error`, as these
statuses always mapped, and is told apart by its class. A conformance runner reads
`errorCode` `outcome_unknown` as that class there. It is raised only for the
refusals above, which no server sent before it honoured keys.

| SDK | Outcome-unknown error | `idempotencyKey` on other errors |
|-----|-----------------------|----------------------------------|
| Go | `*basecamp.Error` with `Code` `outcome_unknown` (`basecamp.CodeOutcomeUnknown`; not a §6 status mapping) | `Error.IdempotencyKey` |
| TypeScript | `OutcomeUnknownError` (`idempotencyKey`, `httpStatus`; code `api_error`) | `BasecampError.idempotencyKey` |
| Ruby | `Basecamp::OutcomeUnknownError` (`idempotency_key`, `http_status`) | `Basecamp::Error#idempotency_key` |
| Python | `basecamp.OutcomeUnknownError` (`idempotency_key`, `http_status`; code `api_error`) | `BasecampError.idempotency_key` |
| Swift | `OutcomeUnknownError` (`idempotencyKey`, `httpStatus`), outside the closed `BasecampError` | none: a caller that needs the key passes its own |
| Kotlin | `OutcomeUnknownException` (`idempotencyKey`, `httpStatus`), outside the sealed `BasecampException` | `BasecampException.idempotencyKey` |
| Rust | `Error` with `ErrorCode::OutcomeUnknown` (`outcome_unknown`) | `Error::idempotency_key()` |

**The key on an ambiguous failure.** Every other error a keyed POST fails with (a network
error, a 5xx, retries exhausted) keeps its §6 type and code, and carries the key it sent as
an added member, nil or absent on every other request. A keyed create's network error is not retryable
(`retryable` false), since a blind resend duplicates on a server that doesn't honour keys;
Swift's `BasecampError.network` derives `isRetryable` from its case and stays true. A default
executor an app's executor wraps throws that same error, key and `retryable` both, once its
own attempts are spent: the wrapper reads it before the client does, and may resend on it.
A person or agent retrying by hand within the window resends under it (the CLI prints it; an MCP tool returns it and takes it
back as an argument). Swift's `BasecampError` is a closed enum whose cases cannot gain a
member without breaking every exhaustive `switch`, so a Swift caller that needs the key
mints and passes its own.

**Inert until a server opts in.** A server that does not know the header ignores it, and
sends no `Idempotency-Key-Honored`, so against today's servers: the header goes out on those
POSTs, no create is ever resent, the errors are the ones they were, and a client that has
not yet seen a 2xx sends one `GetMyProfile` after a create's ambiguous failure.

**Conformance.** `conformance/tests/idempotency_key.json`: a create sent once with a key
while support is unknown; a probe after a lost response and none after a 500 or a 503; a
probe that advertises leading to a resend under the same key, and one that doesn't leading
to the create's own error; an honoured origin retrying a 503, a lost response and a 409
`idempotency_in_progress` with one key; a 2xx without the header withdrawing support; a
plain 409 final; each outcome-unknown refusal, with its key; a refused minted key resent
once without one, and a refused caller key not; a lost response's error carrying the key
it sent; a caller's key sent as given on every attempt, a bare one unquoted, and one no
header can carry refused; no key on an idempotent POST or a PUT. The UUIDv7 layout and its
mint time are each SDK's own unit test, against an injected clock.

| SDK | Retry of a keyed POST on an honoured origin |
|-----|---------------------------------------------|
| Go, TypeScript, Python, Swift, Kotlin, Rust | as any retry-eligible operation: declared statuses and network errors |
| Ruby | declared statuses and network errors: a keyed create is the one non-GET Ruby's transport retries |

---

### Prepared Requests `[manual]`

Some transfers must outlive the process that starts them: an iOS background `URLSession` upload, an Android WorkManager job. Neither can call back into the SDK's send loop, so the SDK hands them the request instead: a **prepared request** is an operation's exact request, built and authorized but not sent, with a decoder for whatever answer the app's runtime brings back.

```
RECORD PreparedRequest<Output>
  operation : OperationInfo       -- §12
  method    : String
  url       : URL                 -- absolute, on the API origin; never a server-provided link
  headers   : Headers             -- as ExecutorRequest's, plus Authorization from the client's AuthStrategy at prepare time
  body      : RequestBody?        -- a file, for a transfer service to stream
  decode(status: Integer, headers: Headers, body: Bytes) → Output | ⊥ BasecampError   -- §6's mapping and the operation's decoder
END
```

- **Built by the operation's own request path,** so its URL, headers and body are byte-for-byte what the SDK would send. Nothing here constructs a path by hand.
- **No retry, hooks or cache.** The app's runtime sends it; `decode` maps whatever comes back, once. A 2xx decodes to `Output`; anything else is the `BasecampError` §6 makes of it.
- **Authorization is fixed at prepare time.** A token that expires before the runtime sends it comes back 401, which decodes as `auth_required`; prepare again. A client whose auth is owned by an app executor (§13 "Request Executor") prepares without `Authorization` and the app's runtime adds its own.
- **A serialized prepared upload carries no credential.** `PreparedUpload` serializes (for a task description or WorkManager `Data`) to its account, origin, sgid, file reference, filename, content type, size and `Content-MD5` — never `Authorization`, never the bytes. After a relaunch, `attachments.authorize(prepared)` builds the PUT again with fresh credentials; that is also the answer to a 401.
- **A prepared upload PUT is never redirected.** It is meant to reach the configured origin and nothing else; Basecamp answers the direct-upload route itself, so a 3xx there is something in between, and following it sends the file, with a 307 or 308 its headers too, where the upload was not addressed. Swift's own transport refuses such a redirect, and Swift ships the same rule for an app's task delegate (`DirectUploadRedirects`) and a completion check (`PreparedUpload.decode(response:request:body:)`) that refuses an answer from any URL but the PUT's, so a redirected upload is never taken for success. Apple asks a delegate about redirects only for tasks in default and ephemeral sessions; a background session follows them itself, so there the completion check is the only guard, and it cannot stop the bytes being sent.

Swift and Kotlin ship it for `UploadDirectUpload`, the one operation an app hands to a transfer service today. Both generators emit the `prepare` sibling for every operation that takes a raw body, so `CreateAttachment` and `CreateCampfireUpload` get one too. The other SDKs run in processes that outlive their transfers, and get `upload` alone.

## §14. Download

### Two-Hop Algorithm

Downloads use a two-hop pattern: an authenticated API request that returns a redirect to a signed storage URL.

```
FUNCTION downloadURL(raw_url: String) → DownloadResult
  1. Validate raw_url is an absolute URL with http(s) scheme.
  2. Rewrite URL: replace origin with base_url origin, preserve path+query+fragment.
  3. Hop 1 — Authenticated API GET, wrapped in the hop-1 retry loop (below):
     a. Set Authorization and User-Agent headers only (no Accept or Content-Type — this is a binary download, not a JSON API call). Every attempt is authenticated — re-run the auth strategy on retry so a rotated token is picked up. Request hooks receive the rewritten URL projected to origin and path — no query, no fragment: the input may have been a signed storage URL whose signature step 2 preserved (§9 "Credential-Bearing Values Are Never Rendered").
     b. Fetch with redirect: manual (do not follow redirects automatically).
     c. If the attempt fails with a network error, or the response status is in DOWNLOAD_RETRY_ON = {429, 502, 503, 504}: retry with exponential backoff while attempts remain (honor Retry-After at every status in the set, per §6), else surface the failure. 500 is DELIBERATELY outside the set — it is never retried.
     d. If response is redirect (301, 302, 303, 307, 308):
        - Extract Location header. ⊥ if absent.
        - Resolve Location against rewritten URL (handle relative redirects).
        - Proceed to Hop 2.
     e. If response is 2xx:
        - Direct download (no second hop needed).
        - → DownloadResult from response body.
     f. If response is any other error → ⊥ BasecampError from response, without retry.

  4. Hop 2 — Unauthenticated fetch (signed URL):
     a. Fetch Location URL with NO auth headers and redirect: manual. Hop 2 is NEVER retried, NEVER authenticated and NEVER redirected — the signed URL is single-purpose, credentials must not leak to the storage host, and the storage host does not get to choose a further destination (Hop-2 Redirect Policy below). It fires NO request hooks, and a hop-2 failure renders at most the signed URL's origin — a transport failure as a fixed message with the transport error unchained, a Location that fails validation or URL construction as its origin or the fixed token `unparsable`: the URL is itself a credential (§9 "Credential-Bearing Values Are Never Rendered").
     b. If response is a redirect (301, 302, 303, 307, 308) → ⊥ BasecampError api_error carrying that status; its Location is never dialled.
     c. If not 2xx → ⊥ BasecampError.
     d. → DownloadResult from response body.
END
```

### Hop-1 Retry `[conformance]`

The authenticated first hop retries on **network errors plus {429, 502, 503, 504}** — never 500. The set is declared here rather than inherited from anywhere else, and it matches neither of the two sets an SDK already has to hand: it is broader than the per-operation `retry_on` in `behavior-model.json` (`{429, 503}` for all `346` operations but `UpdateProjectClientAccess`, `CreateEmbed` and `CreateLinkPreview`, and never governing `DownloadURL` because it has no entry there), and narrower than the error taxonomy's "all 5xx retryable" flag, which would sweep in the 500 this policy deliberately excludes. It is the gateway-error set Go's hand-written `singleRequest` already uses for GETs. <!-- @operation-count --> Backoff is exponential from a 1-second base with jitter; `Retry-After` is honoured at **every status in that set**, not at 429 alone. The second hop is exempt: no retry, no auth.

That last clause changed with §6's "Retry-After Honouring", and the reason it changed is the reason this set is declared here at all: honouring is derived from retry eligibility, so a loop that declares its own eligibility set inherits the honouring rule over that set rather than over §7's. A 502, 503 or 504 on hop 1 carrying `Retry-After` therefore waits what the origin named, exactly as a 429 does — `downloads.json` pins all four statuses. The honoured value is subject to §6's other two clauses on this path as well: nothing is added to it, and it must be awaited through a cancellation handle the caller holds, which not every download path yet gives them (#775).

**Composition (§6 "Composition is per-loop"): a valid `Retry-After` REPLACES this hop's exponential-plus-jitter delay**, the same answer §7's loop gives and for the same reason — the wait is pacing a retry of exactly the request the origin just answered. It is stated here rather than inherited: §6 supplies no default, so a loop that declares its own retry set (as this one does) declares its own composition too.

"Network error" means a transport failure, with one carve-out that SDKs inherit from their main GET loop rather than restate: an attempt that exhausted the caller's entire per-attempt time budget (a request timeout) is not retried. The timeout is per attempt, so a retry spends another full budget on the same slowness rather than riding out a blip. Kotlin and Rust implement this explicitly; SDKs whose transports surface timeouts indistinguishably from other connection failures retry them.

Attempt budget per SDK — disabling retry (each SDK's spelling of `enable_retry=false` or a zero cap) yields exactly ONE hop-1 attempt:

| SDK | Budget |
|-----|--------|
| Go | `MaxRetries` as total attempts, floored at one (`MaxRetries: 0` still sends one attempt); the hand-written client rejects a negative cap |
| Python | `max_retries` as total attempts, floored at one (`max_retries: 0` still sends one attempt) |
| Ruby | `max_retries` as total attempts, floored at one on every path — downloads, governed GETs and ungoverned GETs alike (`max_retries: 0` still sends one attempt) |
| Kotlin | `maxRetries` as total attempts, floored at one, gated on `enableRetry`; an accepted `maxRetries = 0` still sends exactly one attempt |
| TypeScript | Fixed three-attempt policy when `enableRetry` is true; one attempt when false. No public numeric knob. |
| Swift | Fixed three-attempt policy when `enableRetry` is true; one attempt when false. No public numeric knob. |

Python and Ruby carve downloads out of their ungoverned GET taxonomy (which retries 500): the download hop uses the declared `{429, 502, 503, 504}` set, in both directions — the taxonomy neither widens nor vetoes it. `DownloadURL` is deliberately absent from `behavior-model.json`; SDKs pass this policy to their retry primitive directly rather than looking it up by operation.

### Hop-2 Redirect Policy `[conformance]`

The signed hop follows no redirect. A redirect (301, 302, 303, 307 or 308) from the storage host surfaces as `api_error` carrying
that status, with a message saying the redirect is **not followed** — the substring the conformance
case asserts — and the `Location` it carries is never dialled. The refusal is a property of hop 2's
own HTTP client, not of the dispatch around it: `CheckRedirect: ErrUseLastResponse` (Go),
`redirect: "manual"` (TS), `follow_redirects=False` (httpx), `dataNoRedirect` (Swift's
`Transport`), `followRedirects = false` (Ktor), `Policy::none()` (reqwest), and in Ruby a connection
with no middleware, so no redirect middleware, on an adapter that doesn't follow: Faraday's
`net_http` never does. An adapter the app configured to follow redirects itself (typhoeus's
`followlocation`, httpx's `follow_redirects`, excon's `redirect_follower`) follows on hop 2 too,
and Faraday reports no final URL the SDK could check, so there it stays the app's transport
choice, as it already is for the app's API requests.
Every other hop in the SDK that a response could steer already refuses redirects or validates
each target — hop 1 here, §16's discovery fetches, §23's polls — and until #805 this hop was the
exception in four SDKs, by four different stack defaults, none of them argued.

**Why refuse rather than cap or validate.** Hop 2's target is the one URL the API host named, and
that host is operator-configured; what a followed redirect adds is a destination chosen by whoever
answers *that* URL. A hop cap bounds loops and resource use, not destination — one redirect to an
internal address is under every cap. Per-hop validation has nothing to validate against: a signed
URL is legitimately cross-origin to the API, and the SDK holds no roster of storage hosts, so the
only policy it can state is "the host the API named, and nothing that host names in turn". Refusal
states exactly that.

**Why it is safe to refuse.** Upstream, hop 2 is a presigned GET against a single-endpoint
S3-compatible object store (bc3 `config/storage.yml`; the redirect is minted by
`Downloading#respond_with_download_redirect` from the blob's service URL, with no
`direct_download_endpoint` configured). A presigned GET on a path-style single endpoint is answered
by that endpoint — the region and virtual-host redirects that make "S3 redirects" a real phenomenon
are artefacts of AWS's multi-region addressing, which this store does not have — and nothing
redirecting sits in front of it. Local and test environments never reach hop 2 at all:
`respond_with_download_on_disk` sends the body on hop 1. The strongest evidence is empirical,
though: Kotlin (by design, with `followRedirects = false` on its hop-2 client) and Ruby (by
`Net::HTTP`'s default) have refused hop-2 redirects since #178 introduced the download path, with
no download reported broken.

**What happens if that changes.** Should the storage tier ever start redirecting — a CDN in front of
it, a region move — every SDK fails loudly with the redirect's status and the "not followed" message rather than
quietly following somewhere. That is deliberate: the remedy is then a spec change argued from the new
evidence, with a destination policy attached, not a default that happened to work.

### Hop Transports

Which transport carries each hop when the caller brought their own, decided by what each hop is.

**Hop 1 is an API request**, so it goes where every other API request goes: through the app
executor when one is set (§13 "Downloads"), otherwise on the caller's injected client with all its
request-level layers (plugins, middleware, interceptors, its own timeout), and bounded as every
other API request on that client is. Only the redirect policy differs: hop 1 never follows
(Redirect Handling, §13).

**Hop 2 is not an API request** and must carry no credential, so it never goes through the
executor and gets none of the caller's request-level layers, which are where an app adds its own
credentials (an auth plugin, a cookie jar, default headers, middleware, a wrapping `fetch`). It runs
on a transport the SDK builds, bounded as "Hop-2 Bounds" below says. The caller's own object
carries it only where the SDK's injection point is the connection layer alone, below every place an
app authenticates (Kotlin's engine, Python's httpx transport, Ruby's adapter with the connection's
TLS and proxy), or where the caller names a hop-2 transport explicitly. Where the injection point is
one object that may add a credential to whatever it sends (Go's `RoundTripper`, Swift's
`Transport`, Rust's `HttpClient`, TypeScript's `fetch`), hop 2 doesn't ride it; the SDK builds
its own, carrying over the connection settings it can read (Swift: a `URLSession` configuration's
proxy, TLS and timeouts), and offers a named seam for the rest:

| SDK | Hop-2 seam | Default |
|---|---|---|
| Swift | `Transport.signedDownloadTransport`; `BasecampClient(executor:…, signedDownloadTransport:)` | a shared bare `URLSession`; `URLSessionTransport(session:)` derives one from its session's configuration |
| Rust | `ClientBuilder::signed_download_client` | a reqwest client the SDK builds beside the shipped one, with `connect_timeout` and no total timeout (Hop-2 Bounds) |
| TypeScript | `signedDownloadFetch` | `globalThis.fetch` (undici in Node; the browser's own `fetch` in a browser) |

A named hop-2 transport receives only the bare signed GET, carrying the SDK's bounds (an abort
signal, `timeoutInterval`, the idle bounds the SDK enforces around the call in Rust); where the SDK hands
a bound to the transport rather than enforcing it, a transport that ignores it isn't bounded.
Where the SDK has to build hop 2's transport and the platform has none to build it on (Kotlin and
Rust without a bundled HTTP stack, TypeScript without a global `fetch`), a download that redirects
fails with `usage`, raised before hop 2 is sent and never as `network`, since no retry would find a
transport. It can't be raised earlier: only hop 1's answer says whether there is a hop 2.

Kotlin: hop 1 runs on the caller's configuration replayed onto the same engine with
`followRedirects = false; expectSuccess = false`. `HttpClient.config` is Ktor's one way to replay
it, but the client it builds inherits the caller's `manageEngine`, and a managing client closes an
engine Ktor doesn't reference-count when its job ends. So the SDK takes the replayed configuration
from inside `config`'s block and builds the client with the public constructor, which manages no
engine. That client is released (its job completed) and never closed, because `close()` would also
close the replayed plugins, whose state can be the caller's own object (a cookie storage passed in).
State a plugin creates inside the configuration block is rebuilt for each download: a cookie
storage the caller didn't pass in starts empty, and a bearer `Auth` provider starts with no cached
tokens, so its `loadTokens` runs again, and a refresh on hop 1 isn't seen by the caller's client. A
`ResponseException` from the caller's own response validator is taken as its response. Ktor's
`followRedirects` governs only the `HttpRedirect` it installs itself, so a caller's explicit
`HttpRedirect` would follow hop 1's redirect to the storage host with every plugin aboard: on such a
client hop 1 runs on the engine alone, as hop 2 does, authenticated by the SDK. Hop 2 runs on `HttpClient(engine)` with no plugin but `HttpTimeout` (no request cap; connect and
socket at the configured timeout, the engine's own when it is infinite; none on an engine without the
timeout capability; see Hop-2 Bounds), `followRedirects = false`. `DefaultExecutor` sends hop 1 the same way on its own client. Under an
app executor, hop 2 runs on a client built the same way on first use from the classpath's engine (no
`HttpTimeout` there either when that engine lacks the capability); with none on
the classpath, the download fails with `BasecampException.Usage` naming the remedies: add an
engine, or have the executor follow the redirect.

#### Hop-2 Bounds

Hop 2 is bounded in every phase where no bytes move, and **never as a whole**. Its body is a file of
any size on a link of any speed, so a timeout over the whole transfer fails a large download that is
still arriving — the failure this section exists to rule out. The phases: connecting (TCP, TLS, an
HTTPS proxy's `CONNECT`); waiting for the answer once the request is sent; and the body, where a
stall is a gap with no bytes for the bound, re-armed by every chunk. A body stall fails the hop: the
body is the payload. Where the body is handed to the caller as a stream (Go, TypeScript), time the
caller spends not reading it counts for nothing; elsewhere the SDK reads it whole. A bound that
lapses is the SDK's `network` error, retryable as every network error is; the SDK itself still never
retries hop 2 (step 4a), so a caller that retries the download re-runs hop 1. It renders no part of
the signed URL beyond what step 4a allows, and where the SDK can tell, names the phase
(`stalled: no bytes moved for 2m0s while reading the file from the storage service`).

The bound is the SDK's configured timeout (default 30 s), applied as an idle timer rather than a cap,
wherever the SDK has one that hop 2 already honoured; Go's configured timeout is a whole-request
`http.Client.Timeout`, which hop 2 has always run without, so Go uses a fixed stall bound instead:

| SDK | Connect / TLS / proxy `CONNECT` | Answer, then body | Phase named |
|---|---|---|---|
| Go | a stall watchdog, 2 min, armed before the dial and cancelling the request's context, until the request is sent; `newSignedTransport` sets no bound of its own and keeps whatever the process set on `http.DefaultTransport` (by default dial 30 s, TLS 10 s), and net/http's own one-minute `CONNECT` bound | the same watchdog, re-armed once the request is sent; over the body it runs only inside the caller's `Read` | yes |
| TypeScript | in Node, undici's connect timeout, 10 s for TCP and TLS together; the SDK's `requestTimeoutMs` until headers covers all three | `requestTimeoutMs` until headers; then, in Node, undici's `bodyTimeout` (300 s idle, paused only while the stream applies backpressure, so time a caller spends before reading an answer smaller than undici's buffer still counts) | no |
| Python | httpx `connect` (TCP and TLS); a proxy `CONNECT` under `write`/`read` | httpx `read`, per socket read | no |
| Ruby | Net::HTTP `open_timeout` (TCP, then TLS, each its own budget); `CONNECT` under `read`/`write` | `read_timeout`, per read wait | no |
| Swift | `timeoutInterval`, URLSession's idle timer, over every phase | the same | no |
| Kotlin | the engine's connect and socket timeouts; the SDK's own timer until headers, on any engine, one budget for connecting and the answer | the SDK's per-read bound; no `requestTimeoutMillis` | yes |
| Rust | `connect_timeout` (TCP, TLS and `CONNECT` together) on the SDK-built client; the SDK's bound until headers, one budget for connecting and the answer | the SDK's bound per chunk with bytes in it, on any hop-2 client | yes |

Known limits, each a platform's and not argued away: TypeScript's body bound is undici's 300 s,
which no option of the platform `fetch` can shorten without a dispatcher, and in a browser the body
has only the browser's own bounds (a browser reaches hop 2 only through an executor that hands back
the redirect, since its `fetch` hides a manual redirect's `Location`); Ruby's and Python's timers
restart on every read wait, so a peer that dribbles a byte per wait is never cut off (it is still
progressing); in Kotlin and Rust connecting and waiting for the answer share one budget, since
neither SDK sees the request leave on every engine, so a slow handshake leaves less for the answer;
TypeScript's body failures (a stall, a reset) reach the caller as undici's own stream error, not the
SDK's, since the body is handed over as the platform's stream; Go counts the bytes its caller reads, which for a gzip-encoded answer net/http has decoded: the
decoder can hold up to 32 KiB of output back, so a decoded rate under 32 KiB per 2 min (about
270 B/s) reads as a stall, and over HTTP/2 a body read that must send flow-control credit on a
connection whose writes block waits in net/http's own write path, which the watchdog's cancellation
does not interrupt, and a dial the watchdog cuts short ends the request but not the dial, which
net/http lets run on, detached from the request, under the transport's own dial and TLS bounds as
the process set them; Rust's `Config::operation_deadline`, when the caller sets one, bounds the
whole download, hop 2 included, as the caller's own cap; Swift inherits a derived session's `timeoutIntervalForResource` (7 days unless the
app's own configuration shortened it, which is the app's choice for its own requests too); a caller's
named transport (`signedDownloadFetch`, `signedDownloadTransport`, Python's `transport=`, Ruby's
adapter, Kotlin's engine — an OkHttp client's own `callTimeout` among them) keeps whatever its own stack does, beneath the bounds the SDK enforces itself. That is the whole
guarantee for anything the caller or the process supplies, a dialer installed on Go's
`http.DefaultTransport` included: the SDK bounds what it enforces itself, and how the caller's
object behaves beneath those bounds is the caller's. Hop 1 is an
API request and keeps its own bounds.

**Conformance.** Each SDK against this section (Go as of #1183):

| SDK | Hop 1 | Hop 2 | Notes; known exceptions marked ✗ |
|---|---|---|---|
| Go | executor, else `WithHTTPClient`'s client or `WithTransport`'s transport | `newSignedTransport()`, never the caller's | ✗ hop 1 carries no timeout (`Timeout: 0`, for the streamed body); hop 2 is bounded per Hop-2 Bounds |
| TypeScript | executor, else the caller's `fetch`, `redirect: "manual"` | `signedDownloadFetch`, else `globalThis.fetch`; `requestTimeoutMs` until headers, and the call's signal | hop 1 on a caller's `fetch` keeps `requestTimeoutMs`, as every TypeScript API request does |
| Python | executor, else the SDK's httpx client over the caller's `transport=` | a fresh bare client over the caller's `transport=`, never closed by the SDK; else SDK-built | a transport that adds a credential itself carries it to storage; httpx authenticates above the transport (`auth=`), so that is the app's choice |
| Ruby | executor, else the Faraday connection with the caller's `faraday:` setup | a bare connection with the caller's adapter, TLS and proxy, no middleware; under an executor, `Faraday.default_adapter` | ✗ an adapter that follows redirects itself follows on hop 2 (Hop-2 Redirect Policy) |
| Swift | executor, else the caller's `Transport` | `signedDownloadTransport` | hop 1 on a caller's `Transport` keeps `timeoutInterval`, as every Swift API request does; a delegate's pinning or client certificate doesn't reach the derived hop-2 session |
| Kotlin | executor, else the caller's configuration replayed without redirects | the engine alone | under an app executor, hop 2 uses the classpath's engine, not a wrapped `DefaultExecutor`'s |
| Rust | executor, else `ClientBuilder::http_client` | `signed_download_client`, else a client built beside the shipped one with no total timeout; without the `reqwest` feature and a named client, `usage` | a named client's own total `timeout` still caps every download it carries |

### Temporary Download URL Handoff (Go, Kotlin, Swift)

Go additionally offers `AccountClient.ResolveDownloadURL(rawURL) → DownloadLocation`,
and Kotlin and Swift the same as `resolveDownloadURL`,
where `DownloadLocation` carries `URL` and `Filename`. It hands a file to another service,
and in Kotlin and Swift, whose `downloadURL` returns the whole file in memory, it is how an
app streams a large one to disk with its own HTTP client. This is download infrastructure,
not a new API operation: it shares `DownloadURL`'s authenticated hop, including origin
rewriting, retries, request hooks, gating and the executor, but stops at its redirect.
It closes that response without reading the file, never requests storage, and has no
file-size limit. The returned URL is the direct storage GET address, not the API URL.
Storage's no-redirect contract above applies to the recipient's GET too; resolution
itself does not probe storage or guarantee a later fetch will succeed.

Resolve a relative `Location` against the rewritten API URL. Refuse a missing or
unparseable location, userinfo, non-HTTP(S), and an HTTPS-to-HTTP downgrade. Plain HTTP
is permitted only after an HTTP API hop and for localhost or a configured development
host (§9). Failures render none of the location, including its path. A direct 2xx
response means no independent storage URL exists (local disk storage, for example):
close it unread and return `usage`, directing callers to stream with `DownloadURL`.
Two reads of that file remain. Swift's `Transport` answers with a whole body, so on such a
server Swift reads the file before refusing it. And an app's executor must return the 3xx of
the operation `ResolveDownloadURL` as it is: one that follows it fetches the whole file, and
the call returns the same `usage`.
API errors retain their own status and hop-1 retry policy. Each default executor
recognizes resolution as a download hop even when a wrapper reconstructs its request
from exported fields and changes context. Download hops bypass the API ETag cache:
a direct JSON file with an ETag must remain unread, not buffered or cached before
resolution can refuse it or the streaming download's caller can read it.

The URL is a bearer capability (§9): hand it only to the intended recipient, never
log it, and fetch promptly. Basecamp determines the expiry; do not invent a lifetime
from an opaque URL, cache it as a permalink, or save it for a future scheduled fetch.
Returning the credential to the caller who requested it is intentional, as for token
lifecycle callbacks; it remains forbidden in hooks, logs, errors and cause chains.
`DownloadLocation` itself prints its URL as `[REDACTED]`, as a bearer member does (§9).
TypeScript, Python, Ruby and Rust do not yet expose this optional resolution-only entry point.

### DownloadResult RECORD

```
RECORD DownloadResult
  body           : Bytes          -- file content (language adaptation: TS uses ReadableStream, Swift uses Data, Go uses io.ReadCloser, Ruby uses String)
  content_type   : String         -- MIME type from Content-Type header
  content_length : Integer        -- size in bytes (-1 if unknown)
  filename       : String         -- extracted from last URL path segment
END
```

---

## §15. Webhooks

### HMAC-SHA256 Verification

```
FUNCTION verifyWebhookSignature(payload: Bytes, signature: String, secret: String) → Boolean
  1. If signature or secret is empty → return false.
  2. Compute HMAC-SHA256 of payload using secret as key.
  3. Hex-encode the digest.
  4. Compare with signature using constant-time comparison.
  5. → true if match, false otherwise.
END
```

Constant-time comparison prevents timing attacks. Never short-circuit on first mismatch.

### WebhookReceiver (optional component)

```
RECORD WebhookReceiver
  handlers : Map<GlobPattern, List<Handler>>  -- multiple handlers per pattern; on() appends
  dedup    : Set<String>            -- bounded window (~1000 entries), FIFO eviction, keyed by event ID
    -- Implementations may add a pending set for concurrent-safe dedup (e.g., Go
    -- tracks dedupSeen + dedupPending + dedupOrder). The key type is String
    -- (event IDs extracted as strings to avoid precision loss).
  secret   : String

  receive(payload, signature) →
    1. Verify signature. If invalid → reject.
    2. Extract event_id from the payload's `id` field as a string.
       -- In languages with limited integer precision (e.g., JavaScript/TypeScript),
       -- extract the ID via string matching BEFORE JSON.parse to avoid 64-bit
       -- precision loss. See typescript/src/webhooks/handler.ts extractIdString().
    3. If event_id in dedup → skip (already processed).
    4. Dispatch to matching handler(s) by event type glob.
    5. Add event_id to dedup only after successful handler execution.
       (If a handler throws, the event can be reprocessed on redelivery.)
END
```

---

## §16. OAuth Utilities

### PKCE S256

```
FUNCTION generatePKCE() → (verifier: String, challenge: String)
  1. Generate 32 random bytes.
  2. verifier = base64url_encode(random_bytes) (no padding).
  3. challenge = base64url_encode(SHA-256(verifier)) (no padding).
  4. → (verifier, challenge)
END
```

### State Generation

```
FUNCTION generateState() → String
  1. Generate 16 random bytes.
  2. → base64url_encode(random_bytes) (no padding).
END
```

### Resource-First Discovery `[conformance]`

*Rubric-critical: BC5 OAuth go-live (communique §2/§3).*

BC5's Authorization Server (AS) metadata lives **only** at the canonical issuer
(the web host — production canonical `https://app.basecamp.com`). Probing the
API host (`3.basecampapi.com/.well-known/oauth-authorization-server`) 404s permanently
because RFC 8414 §3.3 requires `issuer` to equal the URL the metadata was
derived from, and BC5's issuer is the web host. Discovery therefore starts from
the **resource** (RFC 9728) and composes with AS discovery (RFC 8414).

**Two composable operations, never merged:**

1. `discover(issuerURL)` — RFC 8414 AS metadata (unchanged public op).
2. `discoverProtectedResource(resourceOrigin)` — RFC 9728 resource metadata.

A third orchestrator, `discoverFromResource(resourceOrigin, expectedIssuer?)`,
composes them and encodes selection + the stage-sensitive fallback below.

#### Origin-root profile `[conformance]`

Both hops derive a well-known path from a caller- or metadata-supplied origin.
The origin MUST be parsed with the SDK's **own transport URL parser** (Go
`net/url`, JS `URL`, Python `urllib`, Ruby `URI`, Kotlin the extracted Ktor
`parseAbsoluteUrl`) — never a hand-rolled regex, because bracketed IPv6
(`http://[::1]:3000`) and ports break naive regexes and can disagree with the
host the client actually dials.

```
FUNCTION requireOriginRoot(raw: String) → Origin | raise usage
  1. parsed = transportParser.parse(raw)          # fail-closed on parse error
  2. REQUIRE scheme ∈ {https} OR (scheme == http AND isLocalhost(host))
  3. REQUIRE host present
  4. REQUIRE port absent OR a valid numeric port
  5. REQUIRE path is empty OR exactly "/"
  6. REQUIRE no query, no fragment, no userinfo
  7. → origin = scheme "://" host [":" port]
  # A bad caller-supplied origin is a usage error; a bad *advertised* issuer
  # origin is a discovery-classification failure (see fallback table).
END
```

Accept `http://[::1]:3000`; reject `http://[::1]:notaport`, any path beyond `/`,
and any query/fragment/userinfo.

#### Hop 1 — RFC 9728 resource metadata `[conformance]`

```
FUNCTION discoverProtectedResource(resourceOrigin: String) → ProtectedResourceMetadata
  1. origin = requireOriginRoot(resourceOrigin)
  2. doc = fetchJSON(origin + "/.well-known/oauth-protected-resource")   # SSRF-hardened
  3. REQUIRE doc.resource present and non-empty
  4. REQUIRE doc.resource IDENTICAL BY CODE-POINT to the resource identifier used
            (the requested resourceOrigin); NO normalization
  5. authorization_servers is OPTIONAL; preserve absent vs [] DISTINCTLY
  6. → ProtectedResourceMetadata{ resource, authorizationServers? }
END
```

`ProtectedResourceMetadata` models `authorization_servers` as a nullable list so
"key absent" (BC5 omits it while dark) and "present but empty `[]`" stay
distinguishable at the type level, even though both select Launchpad.

#### Hop 2 — RFC 8414 AS metadata with issuer binding `[conformance]`

```
FUNCTION discover(issuerURL: String) → OAuthConfig
  1. origin = requireOriginRoot(issuerURL)
  2. doc = fetchJSON(origin + "/.well-known/oauth-authorization-server")  # SSRF-hardened
  3. REQUIRE doc.issuer present, non-empty, and IDENTICAL BY CODE-POINT to
            issuerURL (the advertised issuer string); NO normalization  # RFC 8414 §3.3/§4
  4. Universal endpoint validation: token_endpoint present + non-empty;
     any endpoint field that IS present must be non-empty (reject "").
  5. authorization_endpoint is OPTIONAL (device-only AS omit it).
  6. → OAuthConfig{ issuer, tokenEndpoint, authorizationEndpoint?, ... }
END
```

**Per-grant endpoint validation is the consumer's, not `discover`'s.** `discover`
no longer requires `authorization_endpoint`. Each consumer asserts the endpoints
its grant needs:
- authorization-code: `authorization_endpoint` + `token_endpoint`.
- device flow: `device_authorization_endpoint` + `token_endpoint`.

#### `authorization_endpoint` is now OPTIONAL `[static]`

Previously required in every SDK model; now optional/nullable, preserving absent
vs present-empty (Go `*string`, TS `authorizationEndpoint?`, Python `str | None`,
Ruby kw default `nil`, Kotlin `String? = null`). `token_endpoint` stays required.
**Public-compatibility impact:** a previously-always-present field becomes
optional — authorization-code consumers MUST assert presence before use.

#### Selection — one name, one rule `[conformance]`

`expectedIssuer` is the single selection parameter (`preferredIssuer` is dropped).

```
FUNCTION selectIssuer(advertised: [String], expectedIssuer?: String)
  IF expectedIssuer provided:                       # explicit, authoritative
    IF ∃ m ∈ advertised with m == expectedIssuer (code-point): SELECT m
    ELSE raise expected_issuer_unavailable          # HARD
  ELSE:                                              # Basecamp-profile heuristic
    nonLaunchpad = advertised \ {Launchpad}          #   (identification by exclusion)
    IF |nonLaunchpad| == 1: SELECT that member       # documented heuristic
    IF |nonLaunchpad| ≥ 2: raise ambiguous_issuers   # HARD — never guess
    IF |nonLaunchpad| == 0: soft no_as_advertised → Launchpad
END
```

The SDK does not know BC5's canonical issuer a priori; during migration the
advertised set is {BC5 canonical, Launchpad}, so exactly-one-non-Launchpad
identifies BC5 by exclusion. Callers wanting no heuristic pass `expectedIssuer`.

#### Stage-sensitive fallback state machine `[conformance]`

Launchpad fallback is allowed **only before BC5 is committed**. Once valid
resource metadata advertises BC5 and it is selected, every later failure is
**fatal — no Launchpad request may be issued.**

| Stage / failure | Outcome |
|---|---|
| Hop-1 fetch/parse fails, or `resource` mismatch | **soft** `resource_discovery_failed` → Launchpad |
| Valid resource metadata omits BC5 (absent / `[]` / only-Launchpad) | **soft** `no_as_advertised` → select Launchpad |
| ≥2 non-Launchpad issuers advertised (no `expectedIssuer`) | **hard** `ambiguous_issuers` |
| `expectedIssuer` provided but not advertised | **hard** `expected_issuer_unavailable` |
| BC5 committed → invalid BC5 issuer origin | **hard** `invalid_issuer_origin` |
| BC5 committed → AS-metadata fetch fails (5xx / network) | **hard** `as_fetch_failed` |
| BC5 committed → issuer binding mismatch | **hard** `issuer_mismatch` |
| BC5 committed → missing per-grant endpoint/capability | **hard** `capability_unavailable` (consumer-asserted) |

`discoverFromResource` returns `Selected(config)` **or** `FallBack(reason)` where
`reason ∈ {resource_discovery_failed, no_as_advertised}` ONLY, and **raises** a
typed selection error for every hard case. **No consumer may convert a raise into
a Launchpad request.** ("BC5 committed" = valid resource metadata advertised a
BC5 issuer that was then selected.)

#### SSRF hardening — both hops, all six SDKs with OAuth discovery `[conformance]`

RFC 9728 §7.7 flags SSRF via attacker-influenced metadata; advertised AS URLs are
untrusted input. Swift is out of scope here — it ships no OAuth discovery
implementation, so it has no `fetchJSON` hop to harden. In the six that do,
every `fetchJSON` above MUST:

1. **Require HTTPS** (localhost exempt) — validated by `requireOriginRoot` before
   any socket is opened.
2. **Bound the timeout.**
3. **Suppress redirects** — fetch `redirect:"error"` (TS) / `CheckRedirect:
   ErrUseLastResponse` (Go) / `followRedirects=false` (Ktor) /
   `follow_redirects=False` (httpx) / no redirect middleware (Faraday) /
   `redirect::Policy::none()` (reqwest) — or
   re-validate each target against the origin-root profile.
4. **Read the body under a genuine, bounded/streaming cap that aborts once the
   limit is exceeded** — NOT a post-hoc size check on an already-buffered body.
   Python streams via `httpx.stream()`; Ruby's default transport is the
   headers-first bounded `Fetcher.stream_http` primitive (Net::HTTP block form:
   status classified at header time, watchdog wall-clock deadline, streamed cap
   — injected Faraday connections keep a capped `on_data` read); Go/Kotlin/TS
   use bounded reads.

Non-2xx on either hop → `api_error` (not `network`).

##### 5. Judge the advertised issuer's ADDRESS, not only its spelling `[Go-first]`

Requirements 1–4 apply to both hops, and hop 1 needs nothing further: its origin
is the resource identifier the *caller* supplied. Hop 2 is different in kind.
`discoverFromResource` lifts `authorization_servers[]` out of a parsed response
body, and with no `expectedIssuer` the "single non-Launchpad entry wins"
heuristic makes a remote peer's string the socket destination. `requireOriginRoot`
is a syntax gate with no notion of what a host *resolves to*, and issuer binding
runs only after the response comes back — so a refusal there is already too late
to stop the connection from reporting whether an internal host and port are live.
The exposure is bounded — fixed path, GET, no credentials, near-blind — but it is
a working internal host/port oracle, and the discovery fetch is not where the
selected issuer stops being used. The `Config` it returns carries
`token_endpoint` (required) and `device_authorization_endpoint`, and those become
the destinations of the grant itself: `performDeviceLogin` takes exactly this
already-selected config and posts the `client_id` to one and the `device_code` to
the other, and the token exchange and refresh post the authorization code,
`client_secret`, or refresh token to `token_endpoint`. Those are form-body
credentials, not an `Authorization: Bearer` header — no Bearer header is sent to
a discovered issuer.

Hop 2 therefore SHOULD refuse an advertised issuer whose **address** is in
private, loopback, link-local, CGNAT, or IANA special-purpose space, judged at
the moment of connection rather than by parsing the URL — which is also what
catches a legacy-numeric spelling (`https://2130706433/` is `127.0.0.1`) and a
name that resolves into that space. The refusal is the existing hard
`invalid_issuer_origin`, not `as_fetch_failed`: it is a permanent verdict on the
origin, and must not be marked retryable. It applies on **both** selection paths,
`expectedIssuer` included — an SDK-level exemption for a caller-named issuer is
silently wrong when the consumer computed that value from untrusted input.

Because an SDK is a shared dependency, an implementation MUST expose an override
for the policy, for the client that carries the hop, and to disable it — an
internal deployment must be able to admit its own range without abandoning the
rest of the deny tables.

**Go is the only implementation today**, via
`github.com/basecamp/surfguard/go`'s dial-time enforcement
(`oauth.DefaultIssuerPolicy`, `WithIssuerPolicy` / `WithIssuerHTTPClient` /
`WithoutIssuerPolicy`). It is written `SHOULD` and marked `[Go-first]` rather
than folded into the `[conformance]` list above because the corpus cannot express
it: the assertion is "no connection was attempted", which is not an observable
of the mock-HTTP runner, and the remaining four SDKs have no equivalent
enforcement layer to point at yet. See Appendix F.

##### 6. Judge the ADDRESS of the endpoints the selected metadata names `[Go-first]`

Requirement 5 closes the metadata GET and leaves an indirect route open
(#806). An attacker-controlled issuer on *public* space passes the policy, is
selected, and returns correctly issuer-bound metadata whose `token_endpoint`
and `device_authorization_endpoint` point wherever it likes — the metadata
parser checks only that `token_endpoint` is non-empty and copies it verbatim.
`requireSecureEndpoint` then admits any `https` host, private space included.
So the cost of reaching private space is one public host, and what arrives
there is the `client_id`, the `device_code`, the authorization code, the
`client_secret`, or the refresh token — real credentials, where requirement 5's
exposure was a blind GET. That is strictly worse than the one it closes.

Two remedies that look sufficient are not, and the reasons are worth keeping:

- **Same-origin is not the control.** RFC 8414 §2 requires the endpoint fields
  to be URLs and says nothing about their origin, and RFC 8705 §5's
  `mtls_endpoint_aliases` exists precisely so a server can publish endpoints
  *off* the issuer origin. A same-origin rule is a departure from the standard,
  not a tightening of it. It also does not survive DNS rebinding: the rule
  compares hostname strings, and the hostname is resolved twice — once during
  discovery, once at the later credential POST — so a name that resolves
  publicly at discovery can resolve privately when the credentials go out.
  Same-origin MAY be added as BC5 profile policy once fleet compatibility is
  confirmed — BC5's metadata controller mints every endpoint from its own
  route helpers next to `issuer: canonical_issuer_url`, but whether those share
  an origin in every deployment is the check to run first — and even then it is
  defence in depth, not the closure.
- **Scheme alone is not the control.** `https` is satisfied by any private host.

The control is the same one as requirement 5: **dial-time address enforcement
on every device-authorization and token endpoint request the device flow and
the token exchanger make**, judging the literal address at the moment each
socket opens, so there is no check-to-use gap for a rebind to exploit and no
assumption about what the AS chose to publish.

The device and exchange functions cannot tell a discovered endpoint from a
hand-configured one — `performDeviceLogin` takes a `Config`, `exchangeCode` and
`refreshToken` take a string — so the policy applies to every request those
functions make on their default client. That is the same uniformity decision as
requirement 5's `expectedIssuer` rule, for the same reason: a provenance flag on
the config is a marker that a consumer round-tripping the config through
storage silently drops. The overrides are therefore the consumer's, and an
implementation MUST expose the same three as requirement 5 — a replacement
policy, a replacement client for the request, and a way to disable it (handing
over a plain client counts). A refusal is coded `api_error`, is NOT retryable,
and in the poll loop terminates the flow on the first attempt rather than
backing off — surfguard's `unresolvable` (retry later) and `blocked` (stop)
are distinct verdicts and must stay distinct here.

The boundary stops at those functions, and one SDK path sits outside it by
construction: a refresh driven by **stored credentials** — Go's `AuthManager`
posting to `Credentials.TokenEndpoint` on the client its constructor was
handed — is caller-configured territory even when the stored endpoint was
originally discovered. The documented device-login bridge copies
`result.Config.TokenEndpoint` into the credential store, and that round trip
through storage is exactly the provenance loss described above: the endpoint
re-enters the SDK as caller configuration, on a caller-owned client, and the
enforcement is that client's. Consumers persisting discovered endpoints MUST
NOT infer that later automatic refreshes receive this requirement's default
policy; they compose the policy into the client they hand `AuthManager`, the
same as any caller-supplied client here. See Appendix F.

**Go is the only implementation today** (`oauth.DefaultIssuerPolicy` on the
device flow's and `Exchanger`'s default client; `WithDevicePolicy`,
`WithExchangerPolicy`, `WithDeviceHTTPClient`, a non-nil `NewExchanger`
client). Written `SHOULD` and `[Go-first]` for requirement 5's reasons. A
caller-supplied client is the caller's, enforcement included: the policy is not
layered on top of it, because the enforcement seam is the client's own dialer.
That contract is what makes a consumer that passes its general-purpose client
into these functions (as `basecamp-cli` does) responsible for composing the
policy into that client's transport. See Appendix F.

#### Injected-client fidelity tier `[static]`

SDKs that accept a caller-supplied HTTP client (Ruby `http_client:`, and any
future equivalent) MUST hold the same security invariants on it — redirect
suppression, bounded/streaming body cap, and a wall-clock bound on the whole
request — but MAY deliver coarser timing and classification fidelity than the
default transport: status classification may occur only after the body read
completes (no headers-time seam), and deadline enforcement is wall-clock
around the call rather than woven through each read. A definitive completed
status still outranks a deadline race; a response completing past the
deadline without one is refused as a transport timeout. Callers needing exact
headers-time classification use the default transport.

#### Token-Endpoint Transport Policy `[static]`

Every token-exchange and refresh POST — `exchangeCode`/`refreshToken` and
their per-SDK spellings, Ruby's legacy `OauthTokenProvider`, and Go's
`AuthManager` refresh — carries the transport contract the device flow and
the signed download hop (§14 "Hop-2 Redirect Policy") already hold. The
device flow's own POSTs already refuse and classify redirects status-first
under their own messages; the message contract below binds the
exchange/refresh paths it names:

- **No redirect is followed.** A 301, 302, 303, 307 or 308 from the token
  endpoint surfaces as the SDK's typed API error (`api_error`) carrying that
  status, with a message saying the redirect is **not followed** — the same
  substring contract as §14 — and the `Location` it names is never dialled.
  A followed 307/308 would re-POST the form — the authorization code, the
  client secret, or the refresh token — to a destination the response chose.
  Any other 3xx (304 above all) is the generic non-2xx failure, not this
  refusal. One carrier cannot deliver the status: a browser Fetch answers
  `redirect: "manual"` with an `opaqueredirect` (type set, status 0, headers
  hidden), so TypeScript running in a browser refuses it by type — same
  typed `api_error`, same **not followed** substring, but no `httpStatus`,
  because the browser withholds the real one. Browser consumers MUST NOT
  key redirect handling on the status field; the substring is the portable
  contract.
- **Classification precedes the body read on the default transport.** The
  refusal is read off the status line, so a redirect whose body stalls
  forever is the typed refusal above, never a timeout. The one permitted
  exception is an injected buffered client (Ruby's `http_client:` Faraday
  lane), which has no headers-time seam: it keeps the injected-client
  fidelity tier's coarser contract stated above — status-first
  classification on the completed response, wall-clock deadline otherwise.
- **The request is timeout-bounded**: 30 s default, the shared 3600 s
  ceiling, and an invalid caller value normalizes to the default — the
  numbers every other credential POST already converged on. One exclusion:
  Go's `AuthManager` refresh runs on the operator-configured API client and
  adds no SDK timeout of its own; it still refuses redirects, because a
  response-steered hop is response-steered whichever client carries it.
- **Suppression applies to injected clients too** (the device-flow
  precedent). Handing these functions your own client keeps your transport,
  dialer, and address policy — requirement 6's enforcement is deliberately
  NOT layered on top — but never re-enables redirect following. The
  distinction: redirect refusal is a property of the token-request
  functions themselves; the address policy is a property of the default
  client they post on. Suppression is applied at the SDK's own layer, and
  an injected transport must not undo it beneath that layer: Kotlin's
  engine re-wrap sets `followRedirects = false` on the Ktor client and
  cannot reach an engine that follows redirects on its own before Ktor sees
  the response. No Ktor engine does so by default (OkHttp and Java pin it
  off even over a preconfigured client; Apache, Android, Darwin, WinHTTP,
  curl, and JS default it off), so engine-level following is an explicit
  operator opt-in inside the engine's own config — and, like Ruby's
  adapter-only Faraday requirement, an injected engine must not carry it.

Marked `[static]` (per-SDK unit tests), not `[conformance]`: the oauth-token
corpus schema is scoped to resource semantics — a response is a status and a
body — and expressing even one redirect case would mean adding headers,
redirect, and never-dialled vocabulary to that schema, stretching the
instrument past what it observes.

### Launchpad Legacy Format

The Basecamp Launchpad OAuth endpoints use a mix of standard and legacy parameters:

- Authorization URL: standard `response_type=code`
- Token exchange: `type=web_server` (legacy) or `grant_type=authorization_code` (standard) — SDKs use one or the other based on a legacy-format flag
- Token refresh: `type=refresh` (legacy) or `grant_type=refresh_token` (standard) — same flag controls which is sent

### Authorization Code Exchange

```
FUNCTION exchangeCode(token_endpoint, code, redirect_uri, client_id, client_secret?, code_verifier?) → TokenResponse
  1. POST to token_endpoint with Content-Type: application/x-www-form-urlencoded.
  2. Body parameters:
     - type=web_server OR grant_type=authorization_code (Launchpad accepts either;
       shipped SDKs choose one based on a legacy-format flag, not both simultaneously)
     - code={code}
     - redirect_uri={redirect_uri}
     - client_id={client_id}
     - client_secret={client_secret} (if provided; confidential clients)
     - code_verifier={code_verifier} (if PKCE was used)
  3. Parse JSON response → {access_token, refresh_token, expires_in}.
END
```

### Token Response `resource` Indicator (RFC 8707) `[conformance]`

*BC5 go-live. Contract source: bc3 #9471 (`Oauth::RefreshToken#resolve_target_account!`,
`Oauth::ResourceIndicator`).*

Every token response — authorization-code exchange, device grant, AND refresh —
MAY carry a `resource` member: an RFC 8707 resource indicator naming the account
the token is bound to. BC5 emits the URN form `urn:bc:account:<queenbee_id>`
(the server also parses a URL form). Token models in all five SDKs carry it as
an **optional string, appended after all existing fields** (never repositioning
existing positional/keyword parameters):

- Omitted or JSON `null` → absent (same null-as-absent rule as
  `refresh_token`/`scope` in §16 device validation).
- Present → MUST be a non-empty string; a present-but-empty `""` or non-string
  value is a malformed response (`api_error`). No format validation beyond
  non-empty: the indicator is an opaque echo token from the client's viewpoint.

**Refresh contract.** Refresh requests accept an optional `resource` form
parameter, sent only when set and appended without repositioning existing
parameters. BC5's `trusted` clients (e.g. `basecamp-cli`) receive
**multi-account refresh tokens** (identity-wide grant, no bound account); for
these the BC5 refresh grant HARD-REQUIRES `resource` — a refresh without it is
rejected 400 `invalid_request` ("resource parameter required for multi-account
token"). The rule for every consumer:

> **Echo the stored token's `resource` when refreshing.**

**Lifecycle managers** (TS `TokenManager`, Go `AuthManager`, and any consumer
that owns the refresh loop) do this automatically: they submit the stored
`resource` on every refresh, and when a refresh response OMITS `resource` they
preserve the prior stored value on the rotated credentials (same
carry-forward rule as an omitted rotated `refresh_token`). A refresh response
that carries `resource` replaces the stored value.

### Token Endpoint Error Classification `[conformance]`

A non-2xx response to an authorization-code exchange or a refresh is classified
by its RFC 6749 §5.2 `error` code first and its status second. A refused
redirect is classified before this, by status alone (Token-Endpoint Transport
Policy, above), as is a body over the response size cap:

1. `error` ∈ {`invalid_grant`, `invalid_client`, `unauthorized_client`,
   `access_denied`}, on any status → `auth_required` — the server refused the
   grant or the client: the caller authorizes again, or fixes its client
   credentials.
2. Status 401, whatever the body — an OAuth error object, some other JSON, no
   body at all → `auth_required`.
3. Anything else → `api_error` carrying the status. Rust refines two cases:
   429 is `rate_limit` (retryable) and a 5xx is a retryable `api_error`. Go
   refines the first: 429 is `rate_limit`.

Go also carries, on every class, the `error` code and `error_description` the
body named (`OAuthError`, `OAuthErrorDescription`; empty when it named none,
bounded as the message is) and the wait a `Retry-After` names (`RetryAfter`,
parsed as §6 parses it). A refusal whose body cannot be read, or is over the
cap, is classified by its status and `Retry-After` alone, with no OAuth error. bc3's abuse tracker answers every OAuth endpoint with a
429 for up to a day once a client and address have failed often enough, and a
caller that cannot read the wait has nothing to do but resend into the block.

Keying on 401 alone is wrong: RFC 6749 §5.2 answers `invalid_client` with a 400
unless the client authenticated through the `Authorization` header, and RFC 9110
§15.5.2 requires a 401 to carry a `WWW-Authenticate` challenge — so bc3 answers
a body-authenticated `invalid_client` with a 400 and keeps the 401 for Basic
auth. Rule 2 keeps Launchpad and other servers that refuse with a bare 401
classified. The body is read for the `error` and `error_description` string
members — no other part of it is rendered (§9) — and a non-JSON body never
becomes a parse-failure `api_error` on a non-2xx. `conformance/oauth-token` pins the
rule; Go's `AuthManager` refresh applies it too. The device flow's poll keeps
its own reason-keyed outcomes (§16 RFC 8628 below), and the Ruby and Python
legacy Launchpad token providers, which raise their auth error on any refused
refresh, are outside it.

### RFC 8628 Device Authorization Grant `[conformance]`

*BC5 go-live (communique §4). Public pre-registered client `basecamp-cli`:
`token_endpoint_auth_method: none`, grants `device_code`+`refresh_token`, no
redirect URIs, no secret. An omitted scope defaults to the registry's
least-privilege first entry (`read` for `basecamp-cli`) — consumers SHOULD pin
the scope explicitly rather than rely on the server default. While BC5 OAuth is
dark-launched (`issuance_enabled` off), the device authorization endpoint
answers **503** — surfaced as `api_error` with that status, meaning "not yet
enabled here", not a protocol failure.*

Three functions per SDK. All device-auth + token requests are TLS-guarded (§9),
and — Go only, today — address-policed at dial time on the default client (§16
SSRF hardening, requirement 6), since the endpoints they POST credentials to may
be the ones a discovered issuer's metadata named.

```
FUNCTION requestDeviceAuthorization(deviceAuthEndpoint, clientId, scope?, loginHint?) → DeviceAuthorization
  1. requireSecureEndpoint(deviceAuthEndpoint)
  2. POST deviceAuthEndpoint (application/x-www-form-urlencoded):
       client_id={clientId}
       scope={scope}          # OMITTED entirely when unset → server default `read`
       login_hint={loginHint} # OMITTED when unset. Basecamp extension (RFC 8628
                              # §3.1 permits extension parameters; the name follows
                              # OIDC Core §3.1.2.1): steers the sign-in page, never
                              # authenticates. Go and Rust only, today.
  3. Parse → { device_code, user_code, verification_uri,
               verification_uri_complete?, expires_in, interval? }
     A non-2xx is api_error carrying its status. Go types it as the token
     endpoint's refusals are typed: a 429 is `rate_limit`, and a 4xx body's
     `error` and `error_description` are read (as the poll reads only a 4xx's)
     into `OAuthError`, `OAuthErrorDescription` and the message, with `Retry-After` in `RetryAfter`.
     A body that cannot be read leaves the status to classify alone — never a
     transport failure. Nothing here is `auth_required`: the refusal is of the
     login being started.
  4. Validate: device_code, user_code, verification_uri non-empty;
     expires_in and interval are positive WHOLE seconds ≤ 2147483 — an
     integer-valued float (900.0) is accepted, a fractional value (2.5) is
     malformed (api_error). interval defaults to 5 when absent; a JSON null
     duration is treated as absent (Go/Kotlin decoders cannot distinguish
     null from omission).
     The 2147483 s (~24.8 day) ceiling is the largest whole-second duration
     whose millisecond form fits a 32-bit signed timer (2147483 × 1000 ≤ 2³¹−1):
     beyond it JS setTimeout silently clamps to 1 ms (hot poll loop) and Go's
     float→int conversion is implementation-defined. An absurd value such as
     1e100 is a malformed response (api_error), not a schedulable deadline.
     The bound is shared across all five SDKs.
END
```

```
FUNCTION pollDeviceToken(tokenEndpoint, clientId, deviceCode, interval, expiresIn, clock) → Token
  1. requireSecureEndpoint(tokenEndpoint)
  2. deadline = clock.now() + expiresIn    # MONOTONIC clock, injectable
     backoff = interval                    # transient timeout backoff, SEPARATE
                                           # from the server-driven interval
     nextWaitOverride = 0                  # one-shot 429 Retry-After override
  3. LOOP (cancellation-aware):
       IF cancelled → raise DeviceFlowError(cancelled)
       IF clock.now() ≥ deadline → raise DeviceFlowError(expired)   # check BEFORE waiting,
              # so a long display hook, a stalled prior request, or a long backoff
              # cannot carry the loop past expiry undetected
       wait = max(interval, backoff, nextWaitOverride), clamped to the
              remaining lifetime (> 0 here)
       nextWaitOverride = 0   # one-shot: consumed by this wait, then gone
       SLEEP wait   # abortable; a cancel mid-wait → DeviceFlowError(cancelled)
       IF clock.now() ≥ deadline → raise DeviceFlowError(expired)
              # re-check AFTER the wait, before POSTing: the clamp above makes the
              # final sleep land exactly on expiry, so without this check the loop
              # would issue one POST for a code already known to be expired
       POST tokenEndpoint: grant_type=urn:ietf:params:oauth:grant-type:device_code,
                           device_code, client_id
            # the per-request timeout is min(request timeout, remaining
            # lifetime): near expiry a stalled POST must not hold the flow past
            # the monotonic deadline for the full request budget
       CASE response:
         # ONLY a 200 can produce a token, and OAuth protocol error codes
         # (authorization_pending / slow_down / access_denied / expired_token)
         # are recognized ONLY on a 4xx (RFC 8628 §3.5 error responses are
         # 400-class). Any other status — a nonstandard 2xx like 201/202, or a
         # 5xx — is terminal api_error (http_<status>) even if its body
         # carries a protocol error code.
         200 with a non-empty access_token → validate optional fields, return Token
         200 that is not a JSON object, or lacks a non-empty access_token
              → raise api_error (a malformed success body is NOT a usable Token,
                and is NOT a retryable transport error)
         200 whose optional token fields are malformed → raise api_error:
              expires_in, when present, MUST be a finite positive WHOLE number ≤
              2147483647 s — a non-numeric value, a non-finite one (1e400 parses
              to Infinity), a fractional one, a non-positive one, or one past the
              ceiling would make expires_at arithmetic overflow/NaN so the token
              would appear to never expire (an integer-valued float like 3600.0 is
              accepted and coerced to whole seconds, matching the device-duration
              rule; every SDK decodes the numeric value and validates it
              explicitly to reject a fractional lifetime);
              refresh_token/token_type/scope/resource, when present and non-null,
              MUST be strings — a JSON null is treated as absent (like an omitted
              field), consistent with the null-duration rule above. token_type is
              additionally non-empty when present: absent or JSON null defaults to
              Bearer, while an explicit "" is malformed (api_error). resource is
              likewise non-empty when present (RFC 8707 indicator, see the
              Token Response `resource` section above) and is captured onto the
              returned Token. A non-object
              or unparsable body, and every field/status error above, carries the
              HTTP status on the raised api_error.
              Absent expires_in is allowed (the token carries no expiry).
              The 2147483647 s (~68 year) token-lifetime ceiling is separate from
              the 2147483 s device-duration ceiling above: it bounds expires_at
              arithmetic (a Date/instant), not a schedulable timer, so it is the
              cross-runtime-safe int/Date maximum rather than the 32-bit-ms timer
              bound. Shared across all five SDKs.
         3xx (redirects are never followed)
              → raise api_error BEFORE OAuth-error body parsing (a redirect
                carrying an authorization_pending body must not keep polling)
         error authorization_pending → keep polling
         error slow_down → interval += 5   (this AND all subsequent polls)
         error access_denied → raise DeviceFlowError(access_denied)
         error expired_token → raise DeviceFlowError(expired)
         HTTP 429 AND error too_many_requests → keep polling with a ONE-SHOT
              next-wait override: nextWaitOverride = max(interval, retryAfter)
              when the response carries a positive integral Retry-After delta
              (seconds), else the current interval. The override applies to the
              NEXT wait only (still clamped to the remaining lifetime by the
              wait rule above) and then decays — it never permanently inflates
              the slow_down-driven interval. A missing, malformed, fractional,
              non-positive, or UNREPRESENTABLE (overflowing the parser's native
              integer range or digit bound) Retry-After falls back to the
              current interval. A representable delta beyond the shared device
              ceiling CLAMPS to the ceiling instead of falling back: the wait
              rule clamps to the remaining code lifetime anyway, so an
              over-ceiling throttle waits out the rest of the lifetime rather
              than resending before the server's throttle. Parsing trims ONLY
              ASCII SP and HTAB around the value (RFC 9110 optional
              whitespace): delta-seconds is 1*DIGIT, so a value wrapped in any
              other whitespace (NBSP, Unicode spaces) is malformed and falls
              back — never trimmed into validity. Cancellation stays live through the (possibly longer)
              wait. ONLY this exact combination is retryable: a 429 without
              error=too_many_requests, or too_many_requests on any other
              status, stays terminal (api_error) like any unrecognized error.
         connection timeout → backoff = min(backoff × 2, 60), keep polling
       ANY completed round-trip (2xx or OAuth error) → backoff = interval
       # The two timers never contaminate each other: slow_down inflates
       # interval permanently; timeouts inflate backoff transiently, and a
       # completed round-trip resets backoff to the current interval; a 429
       # Retry-After override outlives neither — it is consumed by the next
       # wait and gone.
END
```

**Scope first (§6 "What 'retry' means here"): of the branches that received a response, only the
`429` + `too_many_requests` branch is a retry.** The connection-timeout branch is the loop's other
in-scope path — a transport failure re-issued with backoff, §6's first clause, and §6's table already
lists it — but no response means no header, so it has nothing to honour and nothing to compose.
`authorization_pending` and `slow_down` are 4xx protocol *answers* — the completion poll
asked whether the user had finished and was told "not yet" — so re-issuing the POST is polling, not
re-attempting a failed request, and §6's honouring rule does not reach it. That is why this loop reads
the header on one branch and not the others, and it is a boundary rather than an omission: there is
also nothing for a `Retry-After` to displace on the pending branch, which waits the `interval` this
same authorization server prescribed and then raised with each `slow_down`, not a locally computed
backoff. A `429` without `too_many_requests`, or `too_many_requests` off any other status, is terminal
and never repeats, so it is outside for the plainer reason that no wait follows it.

**Composition (§6 "Composition is per-loop"): on the branch that *is* a retry, this loop takes
`max(interval, retryAfter)`, not the value alone.** §6 settles that a `Retry-After` on a status about to be retried is honoured, and
forbids capping it or adding jitter to it; `max` does neither — it selects between two waits rather
than shortening or padding either. The `max` is what makes this loop's answer differ from §7's, and
it is deliberate: `interval` here is not a backoff term the server is better informed about, it is
the polling cadence the authorization server itself handed out in the device-code response and then
raised with each `slow_down`. A 429 naming a *shorter* wait than the cadence the same server just
prescribed is not permission to poll faster than that cadence, so the larger of the two wins. Two
further bounds, already stated in the block above, are properties of this flow rather than of
`Retry-After`: the override applies to the next wait only and then decays, and the wait rule still
clamps it to the remaining code lifetime — a *domain* ceiling on how long polling can usefully
continue, not the locally computed backoff ceiling §6 exempts the value from.

**Parsing (§6 "Composition is per-loop", the paragraph under its table): this branch reads the
delta-seconds form only, and that is a declared exception to §6's Parsing Algorithm, not a fourth
parser.** An HTTP-date here is malformed and falls back to the current `interval`. The reason is
this loop's clock: every wait is measured on the injectable monotonic `clock` against a deadline
fixed at issuance, and a date can only be resolved against wall-clock `now()`, which this loop never
reads. §6 records the exception and its cost; the block above is the contract.

```
FUNCTION performDeviceLogin(config: OAuthConfig, clientId, scope?, display, clock?, loginHint?) → Token
  1. Capability guard: REQUIRE config.deviceAuthorizationEndpoint present
     AND config.grantTypesSupported ∋ "urn:ietf:params:oauth:grant-type:device_code"
     ELSE raise DeviceFlowError(unavailable)      # accepts an ALREADY-SELECTED config
  2. auth = requestDeviceAuthorization(config.deviceAuthorizationEndpoint, clientId, scope, loginHint)
     # loginHint is Go only, today (forwarded from WithDeviceLoginHint)
  3. deadline = clock.now() + auth.expiresIn   # anchor at ISSUANCE, before the hook
     display(auth)         # hook: show user_code + verification_uri
  4. remaining = deadline − clock.now()        # deduct display-hook time
     IF remaining ≤ 0 → raise DeviceFlowError(expired)
     return pollDeviceToken(config.tokenEndpoint, clientId, auth.deviceCode,
                            auth.interval, remaining, clock)
     # A slow display hook consumes code lifetime; polling gets only what is
     # left of the server-issued expires_in, never a fresh full window.
END
```

**Terminal outcomes — `DeviceFlowError` carrying a `DeviceFlowReason`; the parent
error category is DERIVED from the reason:**

| reason | parent `code` |
|---|---|
| `access_denied` | `auth_required` |
| `expired` | `auth_required` |
| `transport` | `network` (retryable) |
| `unavailable` | `validation` |
| `cancelled` | native cancellation (Go `ctx.Err()`, Kotlin `CancellationException`) else `usage` |

Clocks are injectable for tests and SHOULD be monotonic: Go `time.Now`
(monotonic reading); TS `performance.now` when available, falling back to
`Date.now()` (wall-clock — a system clock adjustment can move the deadline;
environments without `performance` accept this); Python `time.monotonic`;
Ruby `CLOCK_MONOTONIC`; Kotlin a `TimeSource` (default `Monotonic`; tests
pass a `TestTimeSource` locked to virtual time). The public
`basecamp-cli` client sends no secret; Kotlin `refreshToken`'s `clientSecret`
becomes nullable.

---

## §17. ETag Caching

### Configuration

- **Default:** disabled (opt-in via `cache_enabled`; SDK-specific names: TS `enableCache`, Go `CacheEnabled`)
- **Scope:** GET requests only
- **Implementation status:** TypeScript, Go, and Swift implement ETag caching. Ruby, Kotlin, and Rust do not (Rust defers it past its first landing). New implementations may omit this or defer it.

### Cache Key

The key is the URL and every credential the SDK sees on the request when it builds it:
`Authorization`, `Cookie`, and any other header the client's auth strategy has set, each by name and value (§13
"Cache Policy and Reactive Reads"). Two identities never share an entry, so one client
reused under another identity, a token and a cookie session among them, never reads the
last one's. The key is never logged, rendered or sent; Go also names its on-disk entries by it, so its entries outlive the process. The exact format is a
language adaptation:

- **TypeScript:** the credential headers (lower-cased names, sorted, one `name:value` per
  line) hashed with SHA-256, the first 8 bytes as 16 hex characters, then `":" + url`.
- **Go:** the credential headers (sorted names, one `name:value` line each, every line
  ending in a newline, repeated values joined by NUL) hashed with SHA-256, the first 8 bytes as 16 hex characters as
  `tokenHash`; the key is the hex of `SHA256(url + "::" + tokenHash)`. A request carrying no
  credential is not stored.
- **Swift:** the URL, then `"\n" + name + ":" + value` for each header the auth strategy
  set on the request.

### Cache Algorithm

```
FUNCTION cacheMiddleware(request, cache) → Response
  ON REQUEST:
    1. If method ≠ GET → pass through.
    2. If the call carries `configure` or any caller header, conditional headers
       included → step aside: no lookup, no validator, nothing stored (§13).
       The SDK's own `Fresh-After` is not a caller header and is not part of
       the key (§13 "Read-Your-Writes Tokens").
    3. Compute cache key (see Cache Key above — format varies by SDK).
    4. If cache has entry for key → set If-None-Match: entry.etag on request
       (a cacheOnly read answers from the entry instead, sending nothing: §13).
       A GET carrying `Fresh-After` is never answered from the entry; it is
       revalidated, and its 2xx stored, like any other (§13 "Reads that carry
       `Fresh-After`"). An entry keeps no response header beyond those in
       step 3b, so no answer from it carries a stored `Freshness` or
       `Fresh-After`.

  ON RESPONSE:
    1. If method ≠ GET, or the store stepped aside → pass through.
    2. If status == 304, cache has entry and the request carried that entry's
       validator → return cached body as 200, with
       the 304's headers, at the 304's final URL, else the entry's. A 304 need
       not repeat Link or X-Total-Count: for each, the 304's own value wins,
       else the entry's is restored, so an unchanged page keeps its
       continuation and total count. When that changes the entry's ETag, Link,
       X-Total-Count or final URL, store the merge back, so a later cache-only
       walk resolves its next link against the URL the walk last reached.
       A 304 refreshes only the entry its request validated: it stores (or a
       held walk holds, §13 "Page walks") its merge only while the entry at
       key still carries the ETag the request sent, and outside a held walk
       only over that very entry (an SDK may compare the whole entry). Once
       the entry was removed (step 4), or another response stored one under
       another ETag, the 304 still answers its own request from the entry it
       validated, but stores and holds nothing: it never brings back what was
       removed, and never writes an older body over a newer one.
       A 304 carrying `Freshness: stale` answers from the entry it validated
       and stores nothing back (§13 "Read-Your-Writes Tokens").
    3. If status is 2xx (Swift and Go: 200), response has ETag header, and the
       response does not carry `Freshness: stale` (§13 "Read-Your-Writes
       Tokens": a stale answer is returned, never stored, and the entry held
       stays):
       a. Clone response body.
       b. Store {etag, body, Link, X-Total-Count, final URL} in cache at key,
          as one entry.
       c. Evict oldest if cache.size ≥ MAX_CACHE_ENTRIES (in-memory stores;
          Go's disk store has no cap, and drops unused entries instead: see
          "Unused Entries on Disk" below).
    4. If status is 401, 403, 404 or 410 → remove the entry at key.
    5. → response.
END
```

### Unused Entries on Disk

Go's store outlives the process, and its key covers the credential, so nothing ever reads
an entry made under a replaced token again. The store deletes an entry that has gone unused
for `CACHE_UNUSED_DAYS` whole days. Any read that finds an entry is a use of it, so one that
304s keep revalidating, or that answers cache-only reads, stays.

- Entries are kept in one directory per UTC day, `responses/days/<YYYY-MM-DD>/`. A read moves
  the entry it finds into today's, and a write goes there, so a directory older than that
  holds only unused entries.
- The deleting is done by the store's own reads, at most once an hour per client: for about
  `CACHE_SWEEP_BUDGET`, though never stopping before one file is gone, and the read waits for
  it no longer than twice that. What is left goes in later runs, in any process. Once one
  finds nothing to do, there are no more that day.
- What earlier versions wrote into `responses/` itself goes by the file's age: `<key>.entry2`,
  `<key>.entry` and temporary files left by a crash. `<key>.body` and `etags.json` stay: they
  are two halves of one response, and an older version sharing the directory still reads them.
- A failure to delete or move a file is ignored: the call goes on as if nothing were due.

### Constants

- `MAX_CACHE_ENTRIES` = 1000 (evict oldest-inserted entry when full; FIFO via insertion-order map, not true LRU)
- `MAX_TOKEN_HASH_ENTRIES` = 100 (for token hash map)
- `CACHE_UNUSED_DAYS` = 7 (Go's disk store)
- `CACHE_SWEEP_BUDGET` = 100 ms (Go's disk store)

---

## §18. Code Generation

### Input Artifacts

| Artifact | Generates |
|----------|----------|
| `openapi.json` | Schema types, service methods, path mappings |
| `behavior-model.json` | Retry config per operation, idempotency flags |
| Smithy model (`spec/`) | `openapi.json` and `behavior-model.json` (upstream) |

### Generated File Marker `[static]`

Generated files should include an unambiguous generated-file marker comment. Examples: `// @generated from OpenAPI spec — do not edit directly` (TypeScript, Swift), `Code generated by oapi-codegen. DO NOT EDIT.` (Go), `// Generated by basecamp-sdk-generator from openapi.json and behavior-model.json. DO NOT EDIT.` (Rust). The specific format is a language adaptation. Not all shipping SDKs include markers today (Kotlin and Ruby generated services currently lack them); this is a recommended practice for new implementations, not a retroactive requirement.

### Service Generation Pattern `[static]`

- One class per fine-grained service (see §5 derivation rule), extending `BaseService`.
- Each method maps to one OpenAPI operation.
- Method naming algorithm:
  1. Check explicit override table (e.g., `ListEventBoosts` → `listForEvent`). If found, use it.
  2. Match a verb prefix (`Get`, `List`, `Create`, `Update`, `Delete`, `Trash`, etc.) and extract the remainder.
  3. If remainder is empty → return the bare verb (e.g., `List` → `list`).
  4. If remainder matches a "simple resource" (the service's own resource name) → return the bare verb (e.g., `GetProject` in ProjectsService → `get`).
  5. Otherwise, the remainder disambiguates: for `get` verbs, return the camelCased remainder (e.g., `GetProjectTimeline` → `projectTimeline`); for other verbs, return verb + remainder (e.g., `CreateScheduleEntry` → `createEntry`).

### Service Test Doubles (Swift, Kotlin) `[static]`

The two mobile SDKs generate a fakeable surface beside each service, so app code can depend on it and a unit test can substitute a small fake for HTTP.

- **Swift:** `<Name>ServiceProtocol: Sendable`, one requirement per generated wire method, page siblings (§8 "Single-Page Reads"), a raw upload's `RequestBody` overload (§13 "Bodies") and link siblings (§24 "Link Siblings", the link unlabelled as on the class: `starBucketByLink(_:requestOptions:)`) included, with the method's signature minus default arguments; every requirement ends in `requestOptions: RequestOptions` (§13), so a fake implements, e.g., `get(todoId:requestOptions:)`. The class conforms through a separate `extension <Name>Service: <Name>ServiceProtocol {}`. An unconstrained protocol extension adds, for each method with defaulted parameters, a convenience for each proper subset of them left out (`get(todoId:)` for `get(todoId:requestOptions:)`; `list()` and `list(options:)` for `list(options:requestOptions:)`; and likewise for a page sibling's `options`, `continuation` and `requestOptions`), passing `nil`, or `.init()` for `requestOptions`, for what it leaves out, so every call the class accepts is also a call on the protocol type. A wrapped page sibling's result has a public memberwise init, as the walk's does, so a fake can build one. A second extension, constrained to `Self: BasecampFake`, gives every requirement a body that throws `NotFakedError`, whose message names the requirement's full selector and, when a fake implemented the form without `requestOptions` (which compiles, shadowing only the convenience), tells it to add `requestOptions _: RequestOptions`. The class does not conform to `BasecampFake`, so it must witness every requirement itself; a drifted signature is a compile error, never a silent fallback to the throwing body. The compiler holds nothing the other way, so `ServiceFakeTests` holds every public method of a generated class to a requirement with the same signature, defaults aside.
- **Kotlin:** `<Name>Api`, one member per generated wire method, page siblings, the `RequestBody` upload overload and link siblings included, each ending in `requestOptions: RequestOptions` and with a body that throws `NotImplementedError`. Default arguments, `requestOptions`'s among them, live on the interface, so an override inherits them and a fake overriding a member without `requestOptions` matches nothing and fails to compile; the class implements it and marks each method `override` (`final override` in an `EXTENSIBLE_SERVICES` class, so the methods stay as closed as before). A `PAGINATION_OPTIONS_COMPAT_OVERLOADS` overload forwards to the primary method on both, so a fake gets it for free and the class keeps it as closed as before. Because the interface bodies cannot be kept from the class, an omitted override would compile and throw in production; `ServiceApiCoverageTest` holds every interface member to an override on its class, and every public method of the class to `override`, so none is left off the interface.

The throwing bodies are what let a fake implement only what its test reaches, and what spare it any new work when the SDK adds an operation, unless the new requirement collides with a member the fake declares itself. Hand-written composites (§18 "Hand-Written Composite Methods") are not part of either surface, and neither are the generated `prepare<Method>` siblings (§13 "Prepared Requests"): they send nothing, so there is no wire call to fake, and the `PreparedRequest` they return is built only by the SDK. Accessors on `AccountClient` keep returning the concrete classes, so existing call sites, including those relying on default arguments, compile unchanged.

### Body Compaction

When serializing request bodies to JSON, strip keys with null/nil values. Do not send `{"field": null}` — omit the key entirely.

### Idempotency Wiring

The generated service method must pass its operation name to the HTTP transport layer so the retry middleware can look up the operation's idempotency flag in `behavior-model.json` for Gate 2 (§7). The same name decides which POSTs carry an `Idempotency-Key` (§13 "Idempotency Keys").

### Hand-Written Composite Methods `[manual]`

All wire operations are generated (rubric 1A.6). One narrow exception is sanctioned here: a hand-written **composite convenience method** may be added on top of a generated service when the generator cannot express a safety-critical surface. (A second, non-HTTP carve-out lives in §23: the Event Feed connector's cable dial of the URL a generated `CreateStreamTicket` call returned — see §23 "Classification: Infrastructure, Not a Composite".) A composite is permitted only when all of the following hold:

1. **No hand-written wire I/O.** Every request flows through public generated wire methods (Go: through the shared generated-client transport). No manual path construction or verb selection. Bodies use the generated request types, with one Go-specific carve-out: where the wire contract is inexpressible through the generated request type, the method MAY marshal an explicit body map and call the operation's generated `*WithBody` variant, with keys matching the generated request schema — the generated wrapper still owns path, verb, content type, and response decoding, and the operation identity still reaches hooks and retry. The known instances are `""` clears that no generated member can spell. A partial body is not one: for each operation that declares `explicitClears`, Go's generator also emits an all-optional `<Operation>PartialRequestContent` type (`scripts/go-oapi-codegen` marks the request schema, `go/templates/typedef.tmpl` emits it), and `Update` and `Edit` on to-dos, to-do lists and schedule entries marshal that type through the `*WithBody` variant, so every key they send is a generated json tag (documents need no such type: both of `ReplaceDocument`'s members are already optional). The two clears are the date clear (`CardsService.UpdateVerbatim`, `CardStepsService.Update`, and the to-do date clears behind `TodosService.Replace`/`Update`/`Edit`, see "Explicit Clears" below), which cannot pass through a `*types.Date` member — its three spellings are absent (nil pointer), `null` (zero value), and a real date — and the `category_id` clear (`MessagesService.Update`), which cannot pass through a `*int64` member — its two spellings are absent (nil) and an integer, neither of them `""`. An empty string or empty list behind a pointer member is NOT such an instance: a non-nil pointer to an empty value survives `omitempty` and reaches the wire. This is the only sanctioned use of hand-marshaled bodies; a body the generated request type can express keeps using it.
2. **Composition, not substitution.** It composes existing generated operations (e.g. a GET, then a PUT of the fields a callback assigned or changed); it never introduces a wire operation the spec lacks — fix the spec and regenerate instead. A non-public generated sibling of a public method (the partial sibling of a `replace`, §18 "Explicit Clears") is a generated wire method: it shares the operation, path, verb and hook identity of the public one.
3. **Native hook identities.** Hooks observe the constituent wire operations under their normal per-language identities; composites never mint synthetic operation names.
4. **Conformance-covered.** The composite's behavior is encoded in `conformance/tests/` fixtures run by every runner. All seven SDKs now have one, so a native test mirror is no longer a substitute for fixture coverage.
5. **Declared placement.** The composite lives in the language's designated hand-written extension point (Kotlin generator `EXTENSIBLE_SERVICES`/`HAND_WRITTEN_SERVICES`, TS `src/services/*-extensions.ts` wired in `client.ts`, Ruby zeitwerk `prepend` module, Python service subclass re-exported by the client, Swift extension in the service's own module or in a composite target the generator declares in `swift/Sources/BasecampGenerator/TargetPlan.swift` (`BasecampMentions`, `BasecampRecordingSummaries`; the same declaration places §25's URL resolver, which is infrastructure and not a composite, in `BasecampURLResolution`), Rust `src/services/*.rs` extension impls) so regeneration can never silently drop or fork it.
6. **The raw operation stays reachable.** When a composite takes over the plain method name, the generated single-request method is renamed (via `METHOD_NAME_OVERRIDES`) rather than hidden, and gets its own conformance case asserting it makes exactly one request with no read-before-write. Without that second case, later generator drift could silently turn both public methods into composite behavior and nothing would notice.
7. **Request options reach every constituent call, and a read before a write revalidates.** A composite takes the caller's request options (§13) and passes them to every generated call it makes. One override: the read a composite makes before its write (an `edit`'s GET) always goes to the origin, whatever the caller's cache policy. It carries the caller's headers, values and `configure`, but its cache policy is replaced with networkOnly and it sends `Cache-Control: no-cache` (replacing a caller `Cache-Control`), so any HTTP cache beneath it revalidates: the SDK store, a transport's URLCache or OkHttp cache, and an app executor that ignores the SDK's policy key but honours the header. A read served from a cache hands the callback stale fields, and a write the callback derives from one (an id appended to a stale list) lands over a concurrent change: a read after a networkOnly refresh, held fresh for days by an app cache, overwrote another client's edit in a measured Android run. A read-only composite (`recordings.summarize`, the mention helpers) keeps the caller's policy, and the write is unchanged. Conformance: `request_options.json` "An edit's read revalidates whatever the caller's cache policy".

### Replace-Semantic Operation Naming `[static]`

A wire operation is named for what the server does with the body, not for what the caller usually intends:

- **`Replace*`** when the generated method writes the resource's whole writable state — `ReplaceTodo`, `ReplaceDocument`, `ReplaceScheduleEntry`. These endpoints cleared what a body omitted when they were named; since basecamp/bc3#15113 they keep it, like every JSON update, so the generated `replace` now names each field it clears (`explicitClears`, "Explicit Clears" below) and the name still describes what the method does. A field the replace leaves as it is when unset — a to-do's `repetition_schedule_attributes`, a list's `track_todolist`, an entry's `participant_ids`, `url` and `highlighted` — is one a client could not safely resend from a read-back (write-only, system-managed, or identity-colliding; §5), so it is simply not listed.
- **`Update*`** when the generated method sends a partial body — the server preserves fields the body omits (`Recordable#changing` and friends), as Messages does. Cards was the one hybrid — merge for `title`/`content`, key-guarded for `assignee_ids`, forced-replace for `due_on` (#467) — until basecamp/bc3#12521 made its JSON representation uniformly merge-semantic; it is now an ordinary `Update*`. `UpdateTodolistGroup` is the remaining edge: BC3 keeps the name and description a body omits and clears a color it omits. It is an `Update*` because the one field omission would clear is required, so no omission this operation allows clears anything (§5 "A group's own route").

One shipped operation's method is a replace but its operation is still named `Update*`: `UpdateTodolistOrGroup` reached the honest *method* name through `METHOD_NAME_OVERRIDES` (rule 6) rather than a wire rename, so its SDK surface reads `replace` while the operationId does not. That is naming debt, not a second sanctioned pattern; the wave that closes it is #374. New replace-semantic operations take the wire rename.

A rename is breaking and ships **without a deprecated alias** (`ReplaceTodo`, #375; `ReplaceDocument`, #543). An alias would keep the destructive method reachable under the name that misdescribes it, which is the defect the rename exists to remove.

Current composites:
- **Todos** `update` (one PUT of the set fields) and `edit` (a GET, then a PUT of the fields assigned or changed) — see §5 "Partial Updates" and "Write Surface (Todos)". The raw path is `replace`.
- **Todolists** `update` and `edit` — see §5 "Write Surface (Todolists)". The raw path is `replace`, renamed from `update` via `METHOD_NAME_OVERRIDES` (rule 6) rather than by renaming the wire operation.
- **Documents** `update` and `edit` — see §5 "Write Surface (Documents)". The raw path is `replace`, and it needs no override: the wire operation is `ReplaceDocument`, so the ordinary naming algorithm produces it.
- **Schedule entries** `updateEntry` and `editEntry` — see §5 "Write Surface (Schedule Entries)". The raw path is `replaceEntry`. Both read the entry first and refuse a recurring one before any PUT; `updateEntry` reads for nothing else.
- **Cards** `update` (one PUT of the set fields) — see §5 "Write Surface (Cards)". The raw path is `updateVerbatim`.
- **Recordings** move-and-wait and copy-and-wait — start a move or copy once and poll `GetFiling` until it settles; see Appendix F "Filing Waits".
- **Attachments** `upload` — `createDirectUpload` then `uploadDirectUpload`, the PUT addressed by sgid on the client's origin; see "Attachment Uploads" below.
- **Reports** `upcomingMerged` and `myUpcomingScheduleMerged` — one generated read of the upcoming schedule, its entries and recurring occurrences merged into one list in bc3's upcoming-first order; see "Merged Upcoming Schedule" below.
- **Uploads** `download` — composes the generated `get` (GetUpload) with the client-level `downloadURL` primitive (§14), erroring when the upload carries no `download_url`; the result's filename prefers the upload metadata's `filename`.

**Body compaction is not relaxed for composites.** A composite never sends `{"field": null}` to express "clear" (§18 rule). Where a server accepts a blank-cast — as BC3 does for `due_on`, which it casts to nil and which a server test pins — the **empty string** is the clear encoding, and it is the only one all seven SDKs can express identically: six strip nulls structurally before the wire (Python `_compact`, Ruby `compact_params`, Kotlin `?.let`, TypeScript's `JSON.stringify` dropping `undefined`, Swift `encodeIfPresent`, Rust `skip_serializing_if = "Option::is_none"`), but none of them strip `""`. The spec marks each request member that takes this clear on a partial update with `@basecampClearable` (`x-basecamp-clearable` in OpenAPI): today the `due_on` of `UpdateCard`, `UpdateCardStep` and `UpdateSubtask`, and the `category_id` of `UpdateMessage`, which BC3 reads as blank and so removes the category. A generator whose type for such a member cannot spell `""` gives it a type that can, so the generated request sends the clear itself. For an id that is `IdChange` in Rust, Kotlin and Swift (clear, or set to an id), `number | ""` in TypeScript, `int | Literal[""]` in Python, and an `Integer` or `""` in Ruby. For a date it is `DateChange` in Rust; the other five send dates as strings, which already spell it. Go's generated types spell neither, so its hand-written methods marshal the body (rule 1's carve-out).

Omission is **not** a clear encoding. It once was for `due_on`, when BC3 merged card params over `{ due_on: nil }`; basecamp/bc3#12521 removed that default, so an absent key now means "leave unchanged" and an omission-encoded clear silently no-ops.

### Explicit Clears `[conformance]`

Every JSON update BC3 serves keeps an omitted key and clears with `""`, `[]` or `false` (basecamp/bc3#15113, following cards). A replace has to say what it clears:

- **`replace`** sends an explicit clear for each listed field the caller leaves unset, so it keeps meaning "fields you don't set are cleared". The fields are declared on the operation, `explicitClears` on `@basecampWriteSemantics` (carried into `x-basecamp-write-semantics` and the `write` clause of `behavior-model.json`), and each generator spells the clear from the member's type: `""` for a string or date, `[]` for a list, `false` for a boolean, never `null`. The declarations: `ReplaceTodo` `description`, `assignee_ids`, `completion_subscriber_ids`, `due_on`, `starts_on`; `UpdateTodolistOrGroup` `description`; `ReplaceDocument` `title`, `content`; `ReplaceScheduleEntry` `summary`, `description`, `all_day`.
- **Never filled:** a required member, a field the replace leaves as it is (a to-do's repetition schedule, a list's `track_todolist`, an entry's participants, join link and highlight), and a send directive such as `notify`. A request that sets no member at all is sent as it is, so a body the server refuses stays refused rather than becoming a clear of every field. `content_version` (§6 "Content Version Conflicts") is a precondition, not something to write, so a request that sets only that is sent as it is too.
- **`explicitClearDefaults`** names a field whose value stands in for a clear. `ReplaceTodo` maps `due_on` to `starts_on`: BC3 assigns `starts_on` before `due_on`, and `Todo#starts_on=` fills a blank due date with the start date, so a replace naming only a start date has always stored that day as its due date too. An explicit `due_on: ""` would clear both, so an unset due date beside a set start date is sent as the start date.
- **The partial sibling.** For each operation that declares `explicitClears`, every generator but Go's emits a non-public sibling of the public method (`replacePartial`, `replaceEntryPartial`, in each language's spelling and visibility) that sends exactly the members it is given: no clears, no `explicitClearDefaults` fill and no required-member check, under the same operation name, hooks and retry policy. It is how `update` and `edit` (§5 "Partial Updates") send a partial body through a generated wire method. It is not on Swift's `<Name>ServiceProtocol` or Kotlin's `<Name>Api`. Go's `Update` marshals the partial body through the operation's generated `*WithBody` variant instead (rule 1).
- **What BC3 stores.** `""` is the stored blank for a cleared text field (an empty rich-text body for rich text); a date cast from `""` is `NULL`; `[]` leaves an empty id list; `all_day` stores `false`, its column default. BC3 counts a blank and `NULL` as the same value when it decides whether a recording changed (basecamp/bc3#15116), so clearing a field that is already blank records no event.

`UpdateCloudFile` and `UpdateGoogleDocument` declared explicit clears for their `title` and `description` until bc3#15113 made them presence-aware; they declare none now, and their generated `update` sends only what the caller set (§5 "Cloud Files and Google Documents").

`make check-write-semantics-parity` refuses a declaration that names a required member, a member the request lacks, or a type with no clear spelling, and an `explicitClearDefaults` entry whose field is not declared. Conformance: the `replace-omission-clears`, `replace-repetition` and `update-clears` cases in `todos_write.json`, `todolists_write.json`, `documents_write.json` and `schedule_entries_write.json`, and the `update-sparse` cases in `cloud_files_write.json` and `google_documents_write.json`.

### Attachment Uploads `[conformance]`

bc3's direct upload is the API's upload path: `CreateDirectUpload` makes an attachment awaiting its file and answers its `attachable_sgid`; `UploadDirectUpload` PUTs the file's bytes to that sgid's route. The two-request shape is what lets the bytes travel on their own: from a file on disk, with progress, or handed to a background transfer (§13 "Prepared Requests"). Every SDK ships the same ladder, in its own case:

1. **Generated:** `attachments.createDirectUpload(blob)` and `attachments.uploadDirectUpload(attachableSgid, bytes, contentType)`, plus `uploadDirectUpload(attachableSgid, body: RequestBody)` where the SDK has §13's `RequestBody`.
2. **Composite:** `attachments.upload(source, filename?, contentType?, onProgress?, requestOptions?) → UploadedAttachment` — `createDirectUpload` then `uploadDirectUpload`, each a generated call carrying the caller's request options (§18 rule 7), hooks seeing the two operations under their own identities (rule 3). `source` is whatever the language spells a byte source as (bytes, a file path or handle, a stream with a known length). `filename` defaults to the file's name and is required for bytes or a stream; `contentType` defaults to the type the extension names, else `application/octet-stream` (bc3 sniffs the type itself). `byte_size` is the source's exact length; a stream of unknown length is a `usage` error before any request.
3. **Prepared** (Swift and Kotlin first): `attachments.prepareUpload(file, …) → PreparedUpload` makes the create and returns the PUT unsent, for the app's own transfer service; `attachments.sendPreparedUpload(prepared, onProgress?) → UploadedAttachment` sends it in process (§13 "Prepared Requests").

**The PUT is addressed by sgid, on the client's own base URL.** The create answers a `direct_upload.url` too — the host it was created on, or bc3's upload host for a first-party app on the web host — but bc3 answers the sgid route on every host it serves, so the composite never follows that URL: no second origin, no link to validate, and the `Authorization` header never leaves the configured origin. A redirect the configured origin itself answers is §13's to handle, as for every request with a body: this rule is about the URL the create hands back, not about the transport's redirect policy. `direct_upload.headers` is only `Content-Type` today, which the operation sends. Conformance: `attachments_upload.json` "sends the bytes to the configured origin, never to direct_upload.url".

**`UploadedAttachment`** = `{attachableSgid, filename, contentType, byteSize, previewable?, previewStatusUrl?}`, from the create's answer (filename, content type and size fall back to what the caller sent). Its `richTextTag(caption?)` renders `<bc-attachment sgid="…"></bc-attachment>`, with ` caption="…"` when a caption is given, each attribute value escaped for an HTML attribute (`&` `<` `>` `"` `'`). The sgid can go into a local draft at once, but content embedding it saves only once its PUT has answered: bc3 refuses rich text naming an attachment whose upload hasn't completed (422).

**Errors** keep §6's mapping. bc3 sends these without a hint, so the composite supplies one when the error carries none, word for word in every SDK:

| Request | Status | Code | Hint |
|---|---|---|---|
| create | 507 | `limit_exceeded` | The account has reached its storage limit. Free up space or upgrade before uploading. |
| PUT | 404 | `not_found` | This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload. |
| PUT | 403 | `forbidden` | This direct upload already holds a file, or you can't upload to it. Start a new upload. |

There is no server-side type or size refusal to map, and the SDK invents none. bc3 refuses a create with an empty filename or a `byte_size` that isn't a non-negative integer (400); the composite refuses both as `usage` before any request, so neither reaches it. The PUT's sgid can upload for 24 hours after the create, and only the sgid the create answered can: after that, or for any other sgid, the PUT is 404. It never expires as an embed handle.

**`Content-MD5`.** A PUT that never stored its file may be sent again for the same sgid. Once a file is stored, bc3 answers a PUT 204, storing nothing and reading no body, only when its `Content-MD5` header (RFC 1864: the base64 of the file's 16-byte MD5) names that file; a missing, malformed or different one is 403 (basecamp/bc3#14821). So the composite sends `Content-MD5` on every PUT, which is what makes a PUT whose answer was lost safe to resend. It hashes the source before the create, so a source it cannot read fails before anything is staged, and a prepared PUT (§13 "Prepared Requests") carries the header to the app's transfer service. A source that can be read twice (bytes, a file, a stream factory, a seekable stream returned to where it stood) is read once for the digest, without progress reports; a one-shot stream, which the SDK cannot read twice without holding it, goes without the header, and no resend of it is possible anyway. The header rides the PUT's request options: a copy of the caller's, with any caller `Content-MD5` (in any case) replaced, handed to the PUT alone, never the create. A caller of the generated `uploadDirectUpload` makes its own resends safe the same way, with `Content-MD5` in `requestOptions.headers`. Each SDK hashes with its platform's MD5 wherever one exists (Go, Python and Ruby's standard libraries, CryptoKit on Apple platforms, `MessageDigest` on the JVM and Android, `node:crypto` in Node, RustCrypto's `md-5` crate in Rust) and falls back to an RFC 1321 implementation of its own only where none does (Swift on Linux, Kotlin's other targets, TypeScript in a browser). Every path hashes incrementally, never holding the whole file, and every path, platform and fallback alike, is tested against `conformance/vectors/content-md5.json`.

The PUT is idempotent with that header, so §7 resends it, each time from byte zero and with the same header, which needs a source it can open again (`RequestBody`'s `open`). Ruby is the exception, as it is for its other raw bodies: it sends the PUT once and raises what it answered, carrying the upload's sgid, content type and `Content-MD5` on the error, so a caller can resend with `upload_direct_upload`, the same bytes and that header. Cancellation is the language's own and leaves the staged attachment for bc3 to delete after 30 days.

**Publishing.** `CreateUpload` (`uploads.create`) makes a staged attachment an upload in a vault. It is a POST with no idempotency flag, so §7's Gate 2 never resends it on a lost answer or a 5xx unless its origin honours `Idempotency-Key` (§13 "Idempotency Keys"; a client that doesn't know yet probes first) (§4's one replay after a refreshed 401 still applies: bc3 refused that request before saving anything). A lost answer surfaces as the SDK's network failure (in Go, a `*basecamp.Error` with code `network` that unwraps to the transport's own error and carries the key) and a 5xx as itself, and after either the caller doesn't know whether the upload was saved. The caller may send it again with the same `attachable_sgid`, because since basecamp/bc3#14934 (`6699d5c`) publishing the same staged attachment again never creates a second upload, even when the two requests overlap; a server from before it can save both when they do. The guarantee covers one staged attachment, not one file staged twice. What the retry's answer says about the first request:

| Retry | Code | The first request |
|---|---|---|
| 201 | | Saved nothing; the retry's upload is the only one. |
| 404 | `not_found` | Unknown. It probably saved its upload, which uses up the attachment, but a bad `attachable_sgid` answers the same. |
| 507 | `limit_exceeded` | Unknown. The storage limit is checked first, and the first request's own upload may be what reached it. |
| other 5xx | `api_error` | Unknown: the retry can land just as the first finishes. Send it again. |

After a 404 or 507, `ListUploads` may show the upload, but its absence proves nothing: the list can lag a new upload by a few seconds, and the first request may still be finishing. Staging the file again makes a new `attachable_sgid`, and publishing that one can create a second upload. Conformance: `uploads_write.json` "create-upload …".

### Campfire Line Resends

`CreateCampfireLine` (`campfires.createLine`) is the same case as `CreateUpload` above: a POST with no idempotency flag, which §7's Gate 2 never resends, where the server itself makes a resend safe. Its key is the request's optional `uuid`, a string the caller generates for the line (up to 255 characters). Since basecamp/bc3#14017 (`2d578f2`), a create carrying a `uuid` that matches a line the same person created in the same Campfire within the last day, of the same kind, answers `201` with that line and neither records nor announces another; one with no `uuid` always creates a line. The kind is the `content_type`'s: plain text and rich text are different kinds, though a plain-text line edited into rich text is still found by a plain-text resend. Only the `uuid` is matched, never the content. So the flag stays off, as `CreateUpload`'s does: the SDK resends nothing on its own, and a caller that doesn't know whether a line was saved sends the same request again with the same `uuid`.

| Resend | Code | The first request |
|---|---|---|
| 201 | | Either saved the line this answer carries, or saved nothing and this resend did. Either way that line is the only one, returned as it is now (edited, or since deleted). |
| 422 | `validation` | Unknown, if it may still be running: bc3 takes a lock per person and `uuid`, waits up to five seconds for an attempt in flight, then refuses the resend without saving anything. Send it again. The same 422 answers blank content or a reply to a line that is gone, which no resend cures. |
| other 5xx | `api_error` | Unknown. Send it again. |

A resend after the day has passed, or with another `uuid`, creates a second line. `CreateCampfireUpload` takes the same `uuid`, as a query parameter, with the same guarantee; without one, a resend posts the file again as a second upload line.

A message a chatbot takes (a `type` of `integration_command`, or any text in a Ping with a chatbot) answers `202` with no body, and the method returns no line. The line appears in the chat once the chatbot has it. Its `uuid` is matched the same way, so a resend with the same one runs the command once; every resend answers `202`.

---

### Merged Upcoming Schedule `[conformance]`

`GetUpcomingSchedule` and `GetMyUpcomingSchedule` answer three arrays: `schedule_entries` (entries without a recurrence), `recurring_schedule_entry_occurrences` (one element per occurrence of a repeating entry in the window) and `assignables`. bc3 sorts each array on its own (`app/controllers/concerns/upcoming_schedule.rb`), so a caller that reads only `schedule_entries` loses every repeating event, and one that concatenates the two gets a list out of start order. bc3's own web calendar endpoint (`/my/schedules/display.json`) answers the entries and occurrences as one `schedule_entries` list (`Recording::Scheduled#schedule_entries_and_occurrences`, `app/models/recording/scheduled.rb`). Every SDK ships that merge as a composite over each operation:

- `reports.upcomingMerged(windowStartsOn, windowEndsOn, timeZone?, requestOptions?)` over `GetUpcomingSchedule`, and `reports.myUpcomingScheduleMerged(…)` over `GetMyUpcomingSchedule`, in each language's case (Go `UpcomingScheduleMerged`/`MyUpcomingScheduleMerged`, with the zone in `*UpcomingMergedOptions`; TypeScript in an options object `{ timeZone }`; Kotlin and Swift a `timeZone` parameter; Ruby and Python `upcoming_merged`/`my_upcoming_schedule_merged` with a `time_zone:` keyword; Rust `upcoming_merged`/`my_upcoming_schedule_merged` with `time_zone: Option<&str>`). The raw methods keep their names (rule 6 does not apply: the composite takes no existing name).
- Each makes exactly the one generated read, with the caller's request options and cache policy (rule 7; a read-only composite), its hooks seeing that operation under its own identity (rule 3). A failed read is the composite's error, unchanged.
- It answers `{schedule_entries, assignables}` (the language's `MergedUpcomingSchedule` where it types results): `schedule_entries` the two entry arrays merged, each element the generated `UpcomingScheduleEntry` exactly as decoded, and `assignables` the read's own, in wire order. Nothing is deduplicated: every occurrence of one repeating entry carries that entry's `id` (bc3 builds each with `Recording.instantiate` of the parent's attributes, `app/models/recording/recurrable.rb`), so an element's identity in the merged list is `id` with `starts_at`, never `id` alone.

**Zone.** The key reads calendar dates in a zone: the caller's `timeZone`, an IANA zone name (`America/Los_Angeles`), or UTC when it is absent. bc3's calendar card (`Schedules::CardsController`, like `/my/schedules/display.json`) runs under `use_viewer_time_zone` (the browser's zone cookie, else the person's zone), and the report the SDK reads renders in UTC, so the zone is the caller's to give: an app showing the schedule in the device's zone passes that zone to order the list as the web card does for a viewer there. The composite also sends it on its read, as the operation's optional `time_zone` query parameter, exactly as the caller gave it, so bc3 bounds the window at that zone's midnights rather than UTC's for timed entries and occurrences (all-day entries and assignables are chosen by date either way); without it a caller behind UTC would lose timed events late on the window's last local day. bc3 zones only the selection: the response renders as it does without the parameter, its times read as instants, which is what the order reads. With no zone the composite sends no `time_zone`, and the window is cut at UTC midnights as before. The raw methods take `time_zone` as an optional argument of their own (Go's hand-written `UpcomingSchedule`/`MyUpcomingSchedule` keep their signatures, with `UpcomingScheduleWithOptions`/`MyUpcomingScheduleWithOptions` beside them). Each SDK resolves it from the platform's zone database (Go `time.LoadLocation`, TypeScript `Intl`, Ruby the `tzinfo` gem, loaded only when a zone is given, Python `zoneinfo`, Kotlin and Swift the platform's zones, Rust `jiff`). What resolves follows that database, so beyond canonical IANA names the SDKs differ at the edges (an offset such as `+05:00`, a legacy alias, a name in the wrong case may resolve on one platform and not another), and where the host has no zone data (Windows Python without `tzdata`, a slim container for Go or Rust) every zone but `UTC` is refused: pass a canonical IANA name, and ship zone data where the host lacks it. A name an SDK resolves that bc3 does not know is bc3's to refuse, with `400`, as the read's error.

**Range.** The order is specified for starts whose instants and zoned dates fall after 0001-01-01 and before 9999-12-31. bc3's `starts_at` comes from a schedule a person entered, and each SDK's date type ends somewhere near those years (Go reads its zero time, 0001-01-01T00:00:00Z, as no start at all; Python's `datetime` spans 1 to 9999, jiff's civil range stops before 9999-12-31 at extreme offsets), so a start that lands outside them, by its offset or by the zone, may be refused as a malformed response rather than ordered. An SDK that can order one does: a zoned date past 9999 follows every window start, and one before year 0 precedes them.

**Order.** The merged list is sorted by the key bc3 uses whenever it orders a merge of entries with occurrences, `Recording::Scheduled#upcoming_first_key` (read at bc3 `29d4659b`):

1. whether the element started before the window: the calendar date of its `starts_at` in the zone is earlier than `windowStartsOn` (`started_before_window?`). A bare date is its own calendar date in every zone. Those that did sort after all that did not;
2. `starts_at` as an instant. A bare date (an all-day element) is the first instant of that date in the zone, as `Date#in_time_zone` reads it (midnight, or the end of the gap where a gap begins at midnight; a transition that straddles midnight, which only historical zone data holds, may resolve differently by SDK and from Rails: a gap from before midnight to after it, such as America/Toronto on 1919-03-31, to the transition or to midnight moved forward by the gap's length, and a midnight repeated in standard time on both sides, such as Asia/Colombo on 2006-04-15, to its first occurrence where Rails may take the later); a timestamp with an offset is compared as the instant it names, never as text, to the millisecond at least: bc3 writes milliseconds, and digits past an SDK's own instant precision (TypeScript's millisecond, Python's microsecond) do not order, so two starts that differ only there fall to `id`;
3. `id`, ascending;
4. position in the read, `schedule_entries` before `recurring_schedule_entry_occurrences`, each in wire order. bc3 needs no fourth key because a recording is either recurring or not, and two occurrences of one entry differ in start; the SDKs write it so the order is total in every language, whatever its sort's stability.

That key is a port, with one departure: bc3 applies it only when its calendar card asks for the first few items (`merge_entries_and_occurrences` under a `limit`); without a limit it concatenates entries and occurrences and leaves the order to the client, and bc3-ios sorts the result by `starts_at` alone. The SDK applies the key always, so the merged list is ordered the same way at every length. It is upcoming-first, not the report's own chronological wire order (`chronological_schedule_entries`, where an item under way when the window opens comes first): an app replacing the web calendar read keeps the web's order.

The composite parses `windowStartsOn` as `YYYY-MM-DD` (a real calendar date) before any request, and refuses anything else as `usage`; likewise a `timeZone` the platform cannot resolve as an IANA zone name. It judges `windowEndsOn` no further than the raw method does (Go's wrapper already refuses a malformed one; elsewhere the server does). What the composite reads itself it refuses as the SDK's decode error rather than merging what is there or sorting the element somewhere: a missing or non-array envelope member, a `starts_at` it parses that is neither a date nor a timestamp with an offset, and in Go an entry with no `id` (its plain `int64` decodes absent or null as 0). A body the read's own decoder refuses fails as the raw read fails, unchanged. Conformance: `upcoming_schedule_merged.json`, whose fixtures pass the zone as a `time_zone` query parameter that runners hand to the method, and assert the composite sends it on the read, and sends none without it.

## §19. Conformance Testing

### Test Schema

Test cases conform to `conformance/schema.json`. Each test specifies:
- `operation` — OpenAPI operation ID
- `method` — HTTP method
- `path` — URL path pattern
- `mockResponses` — sequence of mock responses the test server returns
- `assertions` — behavioral assertions to verify
- `priorCalls` — optional: calls made first, in order, on the same client, each answered from the front of `mockResponses`. They exist for what one call leaves on the client for the next (§13: the read-your-writes jar, the operations confirmed to honour `Idempotency-Key`). Their results are not asserted, and one that fails fails the case as a fixture error; per-request assertions index the whole run, prior calls' requests first, and the implicit method check reads the case's own first request.

A fixture is a static JSON literal, and the harness has no clock of its own — which is enough for
every assertion but one. §6's Retry-After Parsing Algorithm honours an HTTP-date only when
`date - now()` is positive, so a literal date is either already past (and pins only the fall-through)
or far enough ahead to make a compliant SDK sleep for years. A response header value MAY therefore
carry the token **`{{httpdate+Ns}}`** (`N` = one to nine digits, so every runner resolves it in exact
integer arithmetic and every date formatter stays in range), which every runner resolves **at the moment
it serves that response** to the IMF-fixdate of `floor(now) + N + 1` seconds — the first whole
second strictly more than `N` seconds after the second the response is served in. A compliant parser
sees a remainder in `(N - latency, N + 1]` and, rounding up, computes at least `N` whole seconds for
any serve-to-parse latency under one second, so the fixture asserts `delayBetweenRequests` with
`min: N × 1000`; a parser that drops the date form waits the ~1 s local backoff instead and fails.
The token is deliberately relative and near: an absolute far-future date is not merely slow, it is
differently behaved per host (one saturates, one clamps, four run long), so a fixture naming one would
assert six different things. An unrecognised `{{…}}` token is a runner error, never served literally,
whether it is the whole value or embedded in a longer one, closed or not, and the fixture schema rejects one too: a
typo'd `{{foreignOrigin}}` inside a `Link` would otherwise resolve as a same-origin path, and a case
counting foreign requests would pass having never named the foreign origin. A runner checks every
mock header before it dispatches the case and fails the case as a fixture error: raised while serving,
the resolver's error would reach the SDK as a transport error, which an `errorRaised` case accepts.
Each runner's resolver is unit-tested the way `checkDelayGaps` is.

A header value MAY also carry **`{{foreignOrigin}}`**, anywhere inside it (a `Link` target, a
`Location`), which every runner replaces with its second mock origin: an origin other than the
API's that the SDK's HTTPS rule admits, answered from the same `mockResponses` queue in the same
order, whose requests `foreignRequestCount` counts. It lets a fixture point a link or a redirect at
another origin that a transport, or an SDK whose origin check failed, would really reach, so the
case observes the reach itself rather than an unresolvable host's dial error. A case's `link` and
`configOverrides.webOrigins` (§24) may carry it too.

### Assertion Types

Enumerated from `conformance/schema.json` — the table below is gated against
that enum by `make doc-constants-check`, so a new assertion type cannot ship
undocumented:

<!-- @assertion-types:begin -->

| Type | Description |
|------|-------------|
| `requestCount` | Number of HTTP requests made (verifies retry behavior) |
| `delayBetweenRequests` | Minimum delay between requests in ms (verifies backoff). `index` names one inter-request gap; omitted, every gap must clear the minimum. Never passes vacuously: a named gap the run did not produce fails, an omitted index with no gaps fails, and a negative index is rejected. |
| `statusCode` | HTTP status code of the response |
| `responseStatus` | Response status category |
| `responseBody` | Specific value in response body (by path) |
| `headerPresent` | Named header exists on request |
| `headerAbsent` | Named header does **not** exist on the request. Absence is decided on the header's value list, not a `get` that returns the empty string for both "missing" and "present but empty" — a present-but-empty header fails this assertion. |
| `headerValue` | Named header has specific value |
| `errorType` | Error type classification |
| `noError` | Operation completed without error |
| `errorRaised` | Operation failed, without naming how — the code-agnostic inverse of `noError`. For cases the SDKs refuse by *different* mechanisms (a hand-written guard raises `api_error`; a model decoder raises its own language's decode failure), so no single `errorType` is assertable and what all six agree on is that the call fails at all. Declaring it also tells the decoder-backed runners that a decode failure is the behaviour under test rather than a stale fixture body, which switches the stop-on-mismatch policy off for that case — so every fixture declaring it must have a non-`errorRaised` control sibling whose decoded body differs in exactly one field, enforced by `conformance/check_kill_case_controls.py`. A case whose error comes after its first response may instead carry a first body identical to a decoded control's, if it pins a later request with `requestPath` at index 1 or more. |
| `requestPath` | URL path of the outgoing request |
| `requestMethod` | HTTP method of the outgoing request |
| `requestBody` | Value at `path` (dot-notation key) inside the captured JSON request body — or, with `path` omitted, the **whole** body: `expected` must equal it exactly, so a key the SDK added is a failure, not an unnoticed extra. A request that sent no JSON body fails in either form, as does a body that omits the named key. |
| `requestBodyAbsent` | The `path` key is **not** present in the captured JSON request body — the assertion that pins body compaction (§18) and, for a merge-semantic endpoint, that an unaddressed field is left off the wire rather than echoed back. A request with no JSON body at all satisfies it. |
| `errorCode` | Error code in structured error |
| `errorMessage` | Error message text |
| `errorField` | Specific field value on the error object |
| `headerInjected` | Header was injected with specific value |
| `requestScheme` | URL scheme (http/https) of request |
| `requestQueryParam` | Query parameter `path` of the outgoing request: a string `expected` compares its first value, an array every value in order. A parameter the request did not carry fails, even against `""`. |
| `urlOrigin` | Origin validation result (accepted/rejected) |
| `responseMeta` | Metadata on paginated response (totalCount, truncated) |
| `requestBodyRaw` | The captured request's raw body bytes equal `expected`, read per `encoding`: `utf8` (the default) compares its UTF-8 bytes, `base64` its standard base64 decoding. Requires `expected`. A request with no body compares as zero bytes. Pins a binary body such as a direct upload's PUT, where a generator that drops the body sends an empty request the server answers 204. Takes `index` as the other per-request assertions do. |
| `requestHeaderValue` | The captured request carries the header named by `path` (matched case-insensitively) exactly once, with exactly the value `expected`. Requires `path` and `expected`; `expected` contains no comma. A missing header fails, and so does a repeated one: a runner that sees each value fails it by count, and a runner whose HTTP stack joins repeated values into one (Fetch, Foundation) sees a comma-joined value that cannot equal a comma-free `expected`. That is why the comma is refused: it keeps the two kinds of runner giving the same verdict. Takes `index` as the other per-request assertions do. Unlike `headerInjected`, it reads what the request sent, including a header the SDK set from the body, such as `Content-Type`. |
| `requestQueryAbsent` | The query parameter named by `path` is **not** on the request's URL. A parameter present with an empty value (`page=`) is present and fails. It pins what the SDK leaves off the wire, such as the `page` a walk given a page of 0 or less must not send (§8). |
| `requestHeaderSame` | The header named by `path` is on both the request at `index` and the one at `otherIndex`, exactly once each, and `expected` (a boolean) says whether the two values are equal. It pins a value the SDK minted, which no fixture can spell: one `Idempotency-Key` on every attempt of a call, and a new one for the next call (§13 "Idempotency Keys"). |
| `foreignRequestCount` | How many requests reached the runner's second mock origin, the one `{{foreignOrigin}}` names: exactly `expected`, or with no `expected`, at most `max`. It asserts that a cross-origin link or redirect was not followed past where the case allows, whichever mechanism (the transport's redirect policy or the SDK's origin check) stopped it. |

<!-- @assertion-types:end -->

The per-request assertions — `requestHeaderSame` (both of its indexes), `headerPresent`, `headerAbsent`, `headerInjected`,
`requestPath`, `requestQueryParam`, `requestMethod`, `requestBody`,
`requestBodyAbsent`, `requestBodyRaw`, `requestHeaderValue`, `requestQueryAbsent` — take an
optional `index` naming which recorded request to inspect (0-based; negative
counts from the end, so `-1` is the last request). It defaults to `0`, and an
index past the number of recorded requests fails rather than passing vacuously.

`path` is optional for `requestBody` alone, because its path-less form has a
meaning (the whole body, above). Every other path-taking type — `errorField`,
`headerAbsent`, `headerInjected`, `headerPresent`, `headerValue`,
`requestBodyAbsent`, `requestHeaderValue`, `requestQueryAbsent`, `requestQueryParam`, `responseBody`, `responseMeta` —
requires it, and `conformance/schema.json` rejects a fixture that omits it, so the form reaches
`make conformance-fixtures-check` with a message naming the field rather than a
runner that cannot execute it (#587). The same schema requires `expected` on a
`requestBody` assertion (and on `requestBodyRaw` and `requestHeaderValue`), since a path-less one has nothing else to say: without
it, `{"type": "requestBody"}` was schema-valid and failed in a different way per
runner. It requires `expected` on `requestQueryParam` for the same reason.

### Test Categories and Owning Sections

Every tracked fixture under `conformance/tests/` has exactly one row here, and
the category slug is the filename (basename, `_` written as `-`).
`make doc-constants-check` asserts the bijection.

<!-- @fixture-categories:begin -->
| Category | Files | Owning Spec Section(s) |
|----------|-------|----------------------|
| attachments-upload | `attachments_upload.json` | §18 Hand-Written Composite Methods, Attachment Uploads; §6 Error Taxonomy (hints on 507, 404, 403) |
| auth | `auth.json` | §4 Authentication, §13 HTTP Transport |
| boosts-write | `boosts_write.json` | §6 Error Taxonomy, §11 Response Semantics |
| cards-write | `cards_write.json` | §5 Write Surface (Cards), §18 Hand-Written Composite Methods |
| cloud-files-write | `cloud_files_write.json` | §5 Cloud Files and Google Documents |
| documents-write | `documents_write.json` | §5 Write Surface (Documents), §18 Hand-Written Composite Methods |
| messages-write | `messages_write.json` | §6 Content Version Conflicts |
| doors | `doors.json` | §3 Client Architecture (account path construction, a flat path beside a bucket-scoped one), §6 Error Taxonomy, §7 Retry (Gate 2: creating a link is attempted once), §11 Response Semantics |
| embeds | `embeds.json` | §6 Error Taxonomy, §7 Retry (Gate 3: a declared `retry_on` without 429), §11 Response Semantics |
| downloads | `downloads.json` | §14 Download |
| error-mapping | `error-mapping.json` | §6 Error Taxonomy |
| event-feed | `event_feed.json` | §23 Event Feed Connector (Wire Operations), §6 Error Taxonomy, §11 Response Semantics |
| google-documents-write | `google_documents_write.json` | §5 Cloud Files and Google Documents |
| hill-chart-versions | `hill_chart_versions.json` | §3 Client Architecture (account path construction), §6 Error Taxonomy, §7 Retry (Gate 2: posting an update is attempted once), §10 Type Fidelity (a nullable id on an optional member) |
| idempotency | `idempotency.json` | §7 Retry (Gate 2) |
| idempotency-key | `idempotency_key.json` | §13 HTTP Transport (Idempotency Keys), §7 Retry (Gate 2: a keyed POST on an origin that honours keys) |
| integer-precision | `integer-precision.json` | §10 Type Fidelity |
| typed-values | `typed_values.json` | §10 Date/Time Fields, §10 Open Enums |
| links | `links.json` | §24 Server-Provided Links, §9 Security (a link off the API origin, for another account or of another kind is refused before sending) |
| live-my-surface | `live-my-surface.json` | External governance (CONTRIBUTING.md, live canary — opt-in via `BASECAMP_LIVE`) |
| network-retry | `network-retry.json` | §7 Retry (network errors, Gate 2) |
| pagination | `pagination.json` | §8 Pagination |
| paths | `paths.json` | §3 Client Architecture (account path construction) |
| pings | `pings.json` | §3 Client Architecture (account path construction), §6 Error Taxonomy, §10 Type Fidelity (an optional wire field omitted, not nulled, when unset), §11 Response Semantics |
| project-constructions | `project_constructions.json` | §3 Client Architecture (account path construction), §10 Type Fidelity (an optional wire field sent when given and omitted, not nulled, when not), §11 Response Semantics |
| recording-summary | `recording_summary.json` | §18 Hand-Written Composite Methods, Appendix F (Recording Summaries and Mention Helpers — the composite every runner executes; Go was the reference the ports followed) |
| recordings-get | `recordings_get.json` | §3 Client Architecture (account path construction), §6 Error Taxonomy, §10 Type Fidelity (an optional member omitted on a dock tool) |
| recordings-filing-wait | `recordings_filing_wait.json` | §18 Hand-Written Composite Methods, Appendix F (Filing Waits — the composite every runner executes; Go was the reference the ports followed) |
| project-logo | `project_logo.json` | §10 Type Fidelity |
| read-your-writes | `read_your_writes.json` | §13 HTTP Transport (Read-Your-Writes Tokens), §17 ETag Caching (a stale answer is not stored) |
| request-options | `request_options.json` | §13 HTTP Transport (Per-Call Request Options) |
| retry | `retry.json` | §7 Retry |
| schedule-entries-write | `schedule_entries_write.json` | §5 Write Surface (Schedule Entries), §18 Hand-Written Composite Methods, §10 Type Fidelity (explicit-empty vs. omitted wire semantics) |
| search | `search.json` | §10 Type Fidelity — the polymorphic search projection, whose file-attachment branch is recognized by the ABSENCE of the recording envelope's `id`/`title`/`type`/`url`/`app_url` |
| security | `security.json` | §9 Security |
| status-codes | `status-codes.json` | §11 Response Semantics |
| template-library | `template_library.json` | §3 Client Architecture (account path construction), §6 Error Taxonomy, §10 Type Fidelity, §11 Response Semantics |
| templatifications | `templatifications.json` | §3 Client Architecture (account path construction), §10 Type Fidelity, §11 Response Semantics |
| timeline-read | `timeline_read.json` | §10 Type Fidelity — a timeline event's bucket is `{id, name, url, app_url}` with no `type`, unlike a recording's bucket |
| todolists-read | `todolists_read.json` | §5 Write Surface (Todolists) — the flat read shape the composites read through |
| todolists-write | `todolists_write.json` | §5 Write Surface (Todolists), §18 Hand-Written Composite Methods |
| todos-write | `todos_write.json` | §5 Write Surface (Todos), §18 Hand-Written Composite Methods |
| upcoming-schedule-merged | `upcoming_schedule_merged.json` | §18 Hand-Written Composite Methods, Merged Upcoming Schedule |
| upcoming-schedule | `upcoming_schedule.json` | §10 Type Fidelity — the reduced calendar projection `GetUpcomingSchedule` renders, distinct from the shared `ScheduleEntry` shape |
| uploads-download | `uploads_download.json` | §14 Download, §18 Hand-Written Composite Methods |
| uploads-write | `uploads_write.json` | §5 Write Surface (Cards, Uploads), §18 Hand-Written Composite Methods, §10 Type Fidelity, §6 Error Taxonomy (507 → limit_exceeded), §7 Retry (Gate 2: publishing an upload is attempted once) |
<!-- @fixture-categories:end -->

### Runner Pattern

```
1. Start mock HTTP server.
2. Configure SDK client with mock server URL (localhost — bypasses HTTPS enforcement).
3. For each test case:
   a. Register mockResponses on the mock server.
   b. Execute the operation via SDK.
   c. Evaluate each assertion against the observed behavior.
4. Report pass/fail per test, per category.
```

### Zero-Skip Target `[manual]`

All conformance tests should pass. The roster below enumerates every skip a
default (mock-mode) conformance run reports, one line per runner × test,
verbatim from the runners' skip mechanisms. A skip is
either **waiver-backed** (a `rubric-audit.json` waiver ID), **architectural**
(runner mechanics, compensated by native tests), or **unwaivered** (a known gap
with no rubric record — tracked work, not an accepted divergence). A PR that
closes a gap deletes exactly its own entry from `spec/zero-skip-roster.yml`,
which is where the roster is written; the block below is rendered from it.

One fixture, "List operation returns first page with Link header"
(`conformance/tests/pagination.json`, tagged `link-header`), is handled by a
tag branch rather than a named-skip entry, because the exclusion is
architectural: every SDK auto-paginates by design, so its first-page-only
`requestCount` assertion is inapplicable. What that branch excludes differs by
runner, and the difference is deliberate:

- **Go, Python, Ruby, TypeScript, Rust** suppress the `requestCount` ASSERTION only.
  The case still runs, and its `statusCode: 200` and `noError` assertions still
  fire. This is what lets `requestCount` be asserted as an exact count
  everywhere else (#573) without shedding the rest of the case. Rust's
  named-skip constant `RUST_SKIPS` is empty; this tag branch is the only
  exclusion its runner makes.

- **Kotlin and Swift** skip the whole CASE, as they always have. Both derive a
  response's status from the last mock response the SDK consumed, and an
  auto-paginating SDK walks past the end of a one-response queue, so `statusCode`
  reports "no response" and the case cannot pass on those two runners. Narrowing
  them to the assertion was tried and reverted: `make conformance-kotlin` and
  `make conformance-swift` each then report
  `FAIL: List operation returns first page with Link header` /
  `Expected status code 200, but got no response` and exit 2. Widening their
  status model is separate work, not a skip to delete here.

Note the shape this avoids: #573 first narrowed nothing and instead added the
whole-case skip to all four remaining runners, which left the fixture skipped by
all six — present in `pagination.json`, passing `conformance-fixtures-check` and
`check-fixture-coverage`, and executed by nothing. That is #572's defect one
layer down.

Two checks cover that state, and the split between them is the point.

Each runner takes a **case census** (#742): at the end of its own run it asserts
that `passed + failed + skipped` equals the number of cases under
`conformance/tests` whose `mode` is not `live`, counted by a walk independent of
its own load path. That catches a case executed by no runner for a MECHANICAL
reason — an unrecognized `mode`, a fixture that failed to parse or was never
globbed, one nested where no runner looks, a case dropped between load and
dispatch. It cannot catch the case this section describes: where every runner
excludes the same fixture deliberately, each census counts its own skip and
stays green.

`make check-fixture-execution` (#602) is what catches that one. Every runner
writes the cases it did not execute to `conformance/manifests/<runner>.json`,
and the gate fails when a case appears in all seven. Manifests rather than parsed
output because TypeScript prints no `SKIP:` line — a skip there is `it.skip` —
so a gate scraping stdout would be blind to exactly one runner, in the silent
direction.

Its absence rule is the whole design. FULL mode requires all seven manifests and
fails if any is missing, because a missing manifest must never read as "that
runner executed everything" — that assumption is precisely what makes an all-seven
case invisible. Swift's runner is macOS-only, so a Linux run produces six and
runs in PARTIAL mode instead: an exclusion shared by every VISIBLE runner is a
warning, never a failure, since six-of-seven is not the all-seven claim and a
warning cannot false-fail. CI resolves it properly — the seven language jobs each
upload their manifest and the fan-in job runs FULL mode over all seven. On a pull
request whose changes reach nothing Swift Tests reads, that macOS job is skipped
by its path filter and the fan-in runs `--swift-skipped` over the other six: a
case all six exclude FAILS, a superset of the all-seven claim, so the reduced
input can over-report but never miss. Main's push run always checks all seven.

Maximum overlap today is 2 of 7 (narrowed by #596), so the gate is green on
arrival and a live run only proves it can say yes;
`scripts/test-check-fixture-execution.rb` crafts the all-seven state and every
absence case, and is what proves it can say no.

The roster below is GENERATED. Its source is `spec/zero-skip-roster.yml`; `make
doc-constants-check` renders that file and requires the block between the
markers to match byte for byte, and `make sync-api-version` rewrites it. A hand
edit to the block is REJECTED rather than repaired: `make` runs `check`, which
reports the drift and stops; `make sync-api-version` is the only thing that
rewrites the block, and it rewrites it from the YAML. It used to be the other
way round — the roster lived here and a parser read it back out — until that
reader's "a misreading always surfaces as a mismatch" invariant had been
breached five times, each fix a new selector for a new spelling. Prose is an
output now, so there is nothing left to misread.

The roster is still HALF checked, and the split is the point. Its ENUMERATION —
which runner skips which case — is compared for set equality against the
execution manifests by `make check-fixture-execution` (#736), so a skip added to
a runner without an entry in the YAML, or an entry left behind after a gap
closes, fails the build. Its CLASSIFICATION and reasoning are judgement, and
nothing asserts them; that is why the section keeps its `[manual]` tag.

The check found this roster already wrong on arrival: Kotlin and Swift each
exclude the `link-header` case wholesale through their tag branch, and the
roster described that in prose instead of enumerating it — two of six runners
misstated, in a roster whose own text promises one line per runner × test.

Checking the enumeration against what the runners REPORTED is stronger than
parsing their source: a source parser cannot see a tag branch, a derived table,
or a case the loader dropped, which is why the enumeration waited for the
manifests rather than being checked on its own.

<!-- @zero-skip-roster:begin -->
**Go** (`conformance/runner/go/main.go` `goSDKSkips`) — architectural; same-origin logic is covered by `TestIsSameOrigin` unit tests:
- "Mixed-case host and explicit default port stay on the mocked origin" — Go runner dials `configOverrides.baseUrl` directly; its `httptest` mock owns its origin, so origin-interception normalization does not apply.
- "Bracketed IPv6 loopback origin stays on the mocked origin" — same as above.

**Python** (`conformance/runner/python/runner.py` `SKIPS`) — the `link-header` fixture above runs; only its `requestCount` assertion is suppressed:
- "A fresh tokened read is stored and revalidated" — no ETag store (SPEC section 17): the control for a stale read not stored has nothing to store into.

**Ruby** (`conformance/runner/ruby/runner.rb` `RUBY_SKIPS`):
- "PUT operation is naturally idempotent" — GET-only retry (waiver 2B.3).
- "DELETE operation is naturally idempotent" — GET-only retry (waiver 2B.3).
- "POST operation retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "Subscribe POST retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "CreateBookmark POST retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "DeleteBookmark DELETE retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "CreateBubbleUp POST retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "DeleteBubbleUp DELETE retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "SpotlightRecording POST retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "UnspotlightRecording DELETE retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "RecordProjectVisit POST retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "UpdateProjectClientAccess PUT retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "EnableProjectClients POST retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "DisableProjectClients DELETE retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "UpdateMyNote PUT retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "UpdateCalendar PUT retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "PrioritizeAssignment POST retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "DeprioritizeAssignment DELETE retries when marked idempotent" — GET-only retry (waiver 2B.3).
- "Network error on an idempotent POST is retried then succeeds" — GET-only network retry (waiver 2B.3).
- "A fresh tokened read is stored and revalidated" — no ETag store (SPEC section 17): the control for a stale read not stored has nothing to store into.

**TypeScript** (`conformance/runner/typescript/runner.test.ts` `TS_SDK_SKIPS`):
- "Large integer IDs preserved without precision loss" — `Number` is 53-bit (waiver 1B.6).

**Kotlin** (`kotlin/conformance/.../Main.kt` `KOTLIN_SKIPS`, plus the `link-header` entry below, which comes from the tag branch rather than from the constant):
- "List operation returns first page with Link header" — architectural: the SDK auto-paginates, and its status model reports the last consumed response, so a one-response queue yields "no response" (see the tag-branch discussion above).
- "RecordingsSummarize refuses a wrong-typed parent id, which is not a person's flexible one" — accepting-direction: `kotlinx.serialization` reads a quoted number into any numeric primitive regardless of `isLenient`, so a plain int64 is not strict here until the generator emits a serializer that makes it so (card 43).
- "RecordingsSummarize refuses a wrong-typed id on a parent's bucket" — accepting-direction: the same quoted-number read, one member further in.
- "A fresh tokened read is stored and revalidated" — no ETag store (SPEC section 17): the control for a stale read not stored has nothing to store into.

**Swift** (`conformance/runner/swift/.../Runner.swift` — `temporarySkips` holds the closed-enum case; the `link-header` entry comes from the tag branch):
- "List operation returns first page with Link header" — architectural, same as Kotlin: auto-pagination plus a last-consumed-response status model.
- "A lost response's error carries the key it sent" — closed enum: `BasecampError.network` has no member for the key, and adding one breaks every exhaustive switch (SPEC section 13, Idempotency Keys); a Swift caller passes its own key.

**Rust** (`conformance/runner/rust/src/main.rs` `RUST_SKIPS`) — the `link-header` fixture above runs; only its `requestCount` assertion is suppressed:
- "A fresh tokened read is stored and revalidated" — no ETag store (SPEC section 17): the control for a stale read not stored has nothing to store into.

<!-- @zero-skip-roster:end -->

Swift carries no capability skips. It is three-gate on retry (status, network,
idempotent POST) and, since #563, retries the authenticated download hop, so
`SWIFT_CONFORMANCE_NO_SKIPS=1` is a no-op today — the mechanism is kept live so
a future temporary skip must be proven genuine before it is added.

The TypeScript live canary additionally reports one placeholder skip when
`BASECAMP_LIVE` is unset (`live-runner.test.ts`) — that is the opt-in gate for
`live-my-surface.json` documented in the category table above, not a
conformance gap, and it is deliberately not rostered.

---

## §20. Critical Requirements

The following are must-pass criteria from the rubric. Each maps to a spec section and verification method.

| # | Rubric ID | Requirement | Spec Section | Verification |
|---|-----------|------------|--------------|-------------|
| 1 | 1A.1 | Smithy model validates | §18 | `[static]` |
| 2 | 1A.2 | OpenAPI derived from Smithy | §18 | `[static]` |
| 3 | 2A.1 | Structured error type with code, message, hint, http_status, retryable | §6 | `[static]` |
| 4 | 2A.3 | HTTP status → error code mapping | §6 | `[conformance]` |
| 5 | 2B.4 | POST not retried unless idempotent | §7 | `[conformance]` |
| 6 | 2C.5 | Cross-origin pagination Link header rejected | §8 | `[conformance]` |
| 7 | 3C.1 | HTTPS enforcement for non-localhost | §9 | `[conformance]` |
| 8 | 1C.3 | No manual path construction | §3, §18 | `[manual]` |
| 9 | 1A.6 | No hand-written wire methods (multi-language only; Go uses hand-written service wrappers around generated client — see Appendix F). Conformance-tested composites over generated operations are permitted per §18 "Hand-Written Composite Methods", and the §23 Event Feed connector's cable dial (verbatim, of a generated mint's URL) is the one sanctioned non-HTTP wire act | §18, §23 | `[manual]` |
| 10 | 4A.1 | Smithy → OpenAPI freshness check | §21 | `[static]` |

---

## §21. Verification Gates

### Enforced by `make check`

| Target | What it verifies |
|--------|-----------------|
| `smithy-check` | `openapi.json` matches Smithy rebuild |
| `behavior-model-check` | `behavior-model.json` matches regeneration |
| `provenance-check` | Embedded provenance matches `spec/api-provenance.json` |
| `sync-spec-version-check` | Smithy service version matches the shared date in `spec/api-provenance.json` |
| `sync-api-version-check` | `API_VERSION` constants match `openapi.json` `info.version` across all SDKs |
| `doc-constants-check` | Constants restated in prose match their sources: `@api-version`-marked spans vs. `openapi.json` `info.version`, `@bc3-pin`-marked spans vs. `spec/api-provenance.json`, and §19's `@assertion-types` table vs. `conformance/schema.json`. Only marked spans are checked — `spec/api-gaps/` cites historical bc3 SHAs on purpose — and `spec/doc-constants.json` commits the exact per-file marker count, so neither deleting a marker nor adding an unrecorded one can silence the gate. It also bounds, by count and with a reason, the files allowed to name today's pin unmarked. `make sync-api-version` rewrites the two scalar constants, except in files listed `.writerExcludes` |
| `url-routes-check` | `go/pkg/basecamp/url-routes.json` (embedded via `//go:embed`) matches regeneration from `openapi.json` |
| `resource-routes-check` | The URL resolver's route table (`spec/resource-routes.json` and its emitted copies) matches regeneration from `openapi.json`, and holds §25's invariants: GET reads, exact labels, no two paths matching one URL, bc3 evidence for every path |
| `go-check-drift` | Go generated services match current OpenAPI spec |
| `kt-check-drift` | Kotlin generated services match current OpenAPI spec (operation-level coverage) |
| `rs-check-drift` | Rust generated code matches current OpenAPI spec (regenerate + diff) |
| `go-check` | Go: lint + test |
| `ts-check` | TypeScript: typecheck + test |
| `rb-check` | Ruby: test + rubocop |
| `kt-check` | Kotlin: build + test |
| `swift-check` | Swift: build + test |
| `rs-check` | Rust: fmt + clippy + test + doc + deny + drift + publish dry-run |
| `conformance` | All conformance test categories pass with documented waivers (go, kotlin, python, ruby, rust, swift, typescript runners) |

Representative dependency chain (see the Makefile `check:` line for the authoritative, complete list): `check: … sync-api-version-check url-routes-check go-check-drift … kt-check-drift … rs-check-drift go-check ts-check rb-check kt-check swift-check py-check rs-check … conformance …`

Regenerate-and-diff freshness gates now exist for all seven SDKs' generated output. Six run inside `make check` — `check-go-generated-drift.sh`, `check-typescript-service-drift.sh`, `check-ruby-service-drift.sh`, `check-python-service-drift.sh`, `check-swift-service-drift.sh` (via `swift-check-drift`), and `check-rust-service-drift.sh` (via `rs-check-drift`). The seventh, Kotlin's `kt-check-generated-drift`, is a heavier Gradle/JVM run kept out of the default `make check` and exercised as its own target plus the `test-kotlin` CI job; the fast, coverage-only `kt-check-drift` remains in `make check`.

### Advisory (not in `make check` today)

| Target | Status |
|--------|--------|
| `kt-check-generated-drift` | Kotlin regenerate-and-diff freshness gate; runs as a standalone target and in the `test-kotlin` CI job (kept out of default `make check` to avoid JVM/Gradle startup latency) |
| `audit-check` | Defined in the Makefile convention (external governance reference in `basecamp/sdk` `MAKEFILE-CONVENTION.md`) but no target exists in this repo's Makefile |

---

## §22. Out of Scope

The following are explicitly NOT part of this specification:

- GraphQL or SSE transport. WebSocket as a general API transport remains out of scope; the §23 Event Feed connector's Action Cable lane is in scope
- CLI UI or interactive prompts
- Circuit breaker, bulkhead, or client-side rate limiter (rubric T2D criteria exist but are optional extras, not core contracts)
- Prometheus or OpenTelemetry hook implementations (the hook protocol is in scope; specific integrations are not)
- Package publishing or release automation
- Language-specific async/concurrency model (spec is synchronous-first; async is a language adaptation). The §23 Event Feed connector is the carve-out: its surface is inherently asynchronous — a long-lived, serially back-pressured event stream — and each language realizes it with its native streaming idiom (§23 "Consumer Surface"); the concurrency primitive is the adaptation, the behavioral contract is not
- Smithy model authoring
- File upload multipart encoding details
- Webhook receiver HTTP server implementation (the verification algorithm is in scope; how to run an HTTP server is not)

---

## §23. Event Feed Connector

### What This Is

BC3 exposes an account-wide **event feed** — a resumable notification feed, not an audit
log — over two lanes. The **push lane** is a native Action Cable WebSocket (`EventsChannel`),
authenticated by short-lived stream tickets minted at `POST /events/stream_ticket.json`;
its payloads are wake-up signals that may be delayed, duplicated, or dropped. The **poll
lane** is `GET /events.json`: stateless, client-held cursor, strict event-id order, behind a
best-effort ~30-second safety horizon. The poll lane repairs what push missed **for ids above
the held position whose transactions commit within the horizon** — the bound is
position-relative, never wall-clock, and it is best-effort rather than guaranteed delivery.
Completeness-critical workflows corroborate against canonical resource APIs.

The SDK ships **one blessed connector** in every language so that six integrations never
become six divergent reinventions of a subtle stateful protocol: mint → dial the mint's URL
verbatim → subscribe → await confirmation → catch-up poll → drain the live buffer → stream,
with the reconnect, backoff, staleness, dedupe, and checkpoint discipline specified below —
and, where the server bounds a stream by its token's expiry, the in-band renewal that keeps
the socket open past it.
Connecting the live lane **before** entering the poll lane is load-bearing, not an
optimization: entry at the present places every already-visible event — and any in-flight
event that drew a lower id and commits after entry — permanently behind the entry position,
so the live buffer is the only carrier of an in-flight-at-entry straggler (see Entry
Boundary below).

The wire operations beneath the connector — `PollEvents`, `PollInbox` and
`CreateStreamTicket` — are ordinary generated operations on the `EventFeed` tag (service
`eventFeed`; "Wire Operations" below). The connector performs **no wire I/O of its own**
except dialing the mint's URL verbatim through the transport seam; every HTTP exchange
reaches the wire through a seam backed by a generated operation. That is what let this
section fix the connector contract ahead of the generated layer landing, and what keeps the
two layers separately verifiable now that both exist.

### Wire Operations `[conformance]`

The generated layer is the account event feed's HTTP surface as BC3 documents it in
`doc/api/sections/event_feed.md` (merged to `master` by BC3 #13049, #13053, #13056 and
#13058). Three operations, tagged `EventFeed`:

| Operation | Method + path | Traits | Errors |
|---|---|---|---|
| `PollEvents` | `GET /{accountId}/events.json` | `@readonly`; `@basecampPagination(style: "cursor", key: "events", maxPageSize: 100)`; retry 429/503 ×3 | 400 `FeedRequestError` (malformed position **or** malformed filter, told apart by its optional `reason`), 409 `FeedFilterMismatchError`, 410 `FeedPositionGoneError` (re-enters at the epoch), 401, 403, 429, 500 |
| `PollInbox` | `GET /{accountId}/inbox.json` | `@readonly`; `@basecampPagination(style: "cursor", key: "items", maxPageSize: 100)`; retry 429/503 ×3 | 400 `FeedRequestError` and 409 as `PollEvents`; 403 `BareForbiddenError` — a bodyless `head :forbidden` — for every non-agent principal; 410 `InboxPositionGoneError` (re-enters at `since=0`), a distinct shape from the feed's `FeedPositionGoneError` |
| `CreateStreamTicket` | `POST /{accountId}/events/stream_ticket.json`, no body, 200 | `@idempotent` + `@basecampIdempotent(natural: true)`; retry 429/503 ×3 | 401, 403, 429, 500 |

**Pagination is the body envelope, never the Link walk.** Every 200 from the two poll
operations carries `position` (the durable cursor — persist it only after the page's rows
are processed) and, only while the current walk has more to serve, `next`, an absolute
continuation URL for the same operation. The `X-Feed-Position` and `Link: rel="next"`
headers merely echo those two members. Both operations carry
`@basecampPagination(style: "cursor")` — §8's cursor mode, which declares the paging and
generates no walk — and neither is wired into any SDK's Link-following paginator:
flattening pages would swallow the per-page `position`. One call is one page; follow
`next` by re-issuing the operation with the query it carries (Go: `PollEventsOptionsFromURL`
/ `PollInboxOptionsFromURL` parse the query only — origin validation stays the
connector's, "Continuation and Resume URL Validation" below). `CreateStreamTicket` mints
one ticket per call and carries no pagination trait.

**Filters are comma-joined query strings** (`types`, `buckets`, `creators`, `performers`,
`exclude_performers`, `actor_types`; inbox: `reasons`, `types`, `buckets`), because a
repeated scalar key collapses to its last value in Rails and BC3's own continuation URLs
use the comma form. `performers`/`exclude_performers` accept the literal `self`
(resolved server-side to the request's effective actor); at most 100 ids per list.
`since` is a decimal 64-bit event id, `0` (replay served history), or the literal `now`;
`position` is opaque and signed and is never parsed or constructed client-side.

**Shapes.** `FeedEvent` — `id`, `kind`, `action`, `event_type`, `bucket_id`, `creator_id`,
`performed_by_id` (present on the wire, `null` unless an agent performed the action),
`recording_id`, `created_at`, and `details` only for the types that publish one.
`details` is a Smithy **document**, carried verbatim rather than projected into a typed
structure: the push lane delivers the same object, and a typed projection would drop the
explicit nulls (`boosted_event_id: null` for a boost on the recording itself) and any
member a newly cataloged type adds, so the two lanes would disagree. Per language it is
Go `json.RawMessage` (the bytes, untouched), TypeScript `unknown`, Python `Any`, Ruby a
Hash, Kotlin `JsonElement`, Rust `serde_json::Value`, and Swift the SDK's `JSONValue`
(the generator's rendering of every document, which used to be `String?`; numbers ride
as `Double`, so a consumer that needs an exact 64-bit id reads it from a language with
raw or integer-preserving JSON). `InboxItem` —
`addressing_id` (the dedupe key: one event can address a principal for several reasons),
`reason`, `addressed_at`, `event: FeedEvent`. The mint returns `{ticket, expires_in, url}`
with `ticket` and `url` marked `@sensitive`: that records both members in
`behavior-model.json`'s `redaction` map and renders them as Rust's `SensitiveString`, and,
with `bearer: true`, every SDK's rendering of its own model types prints them as
`[REDACTED]` (§9 "Bearer Members Render Redacted"); their string types stay strings.
What keeps the credential out of logs is that no SDK renders a response body in its logs or
hooks, and the connector's §9 projection rule (origin only, never the ticket); `url` is
connected to verbatim (Hard Rule 2).

**Typed error bodies.** The 400 is `FeedRequestError` `{error, reason?}` on both lanes:
`reason` is `invalid_position` (recover by re-entering with `since=`) or `invalid_filter`
(fix the filters; a position reset will not help), shipped by bc3 #13362 and **optional**
— when it is absent the 400 is undifferentiated and a consumer surfaces it rather than
guessing between recovering and stopping. 409 carries `position_digest` and
`filters_digest` (bare 16-hex srv2 digests). The two lanes' 410s are **two shapes on two
operations, deliberately not interchangeable**: `PollEvents` answers `FeedPositionGoneError`
`{error, epoch_after_id, resume}` — `epoch_after_id` required, `resume` re-entering at
`since=<epoch_after_id>` so the servable history above the fence is not skipped — and
`PollInbox` answers `InboxPositionGoneError` `{error, resume}` — no epoch, `resume`
re-entering at `since=0`, the earliest retained item, because a stale inbox position has
seen none of the retained backlog. A consumer must not handle one lane's 410 with the
other's arm, which is why they are not one shape with an optional member. The inbox's 403
for a non-agent principal is bodyless (`BareForbiddenError`, `BareNotFoundError`'s
treatment), so nothing advertises a decodable body the server never sends. 409 and both
410s map to `api_error`, non-retryable, and the 400 to `validation`, under §6's status
algorithm. The Go wrapper additionally returns them as `*FeedRequestError` (with
`Reason`), `*FeedFilterMismatchError`, `*FeedPositionGoneError` (feed only) and
`*InboxPositionGoneError` (inbox only), each unwrapping to the canonical `*Error`, so the
seam adapters read the reason, the digests and the resume URL off the typed value; the
other SDKs surface the canonical error and leave the typed members to their connector
adapters. `CreateStreamTicket` is marked idempotent because the mint is a stateless signed
capability with no server-side consumption — a replayed request is harmless — and not as
a claim that two mints return the same ticket.

**Fixtures.** `conformance/tests/event_feed.json` (thirteen cases, all seven runners) pins
the envelope decode including a `null` `performed_by_id` and every `details` variant, the
walk-end page without `next`, the 400 with and without `reason` plus the 409 and the epoch
410 on the feed, the inbox envelope decode and its one-page answer to a continuation (a
relative `Link: rel="next"` served beside `next`, one request), the agents-only bodyless
403, the reasoned 400 and the retention 410 on the inbox, and the bodyless mint with its
401. The feed's envelope case serves a continuation too and asserts one request. If either
lane were flipped to the link style, these two cases go red on the request count in
TypeScript, Python and a Link-following Go wrapper, on the resulting error in Ruby (whose
lazily walked items the runner's summarizer cannot measure), and at the runner's compile in
Kotlin and Swift, whose generated return type changes. Rust's generated link-style method
fetches one page and leaves the walk to the caller, so its runner stays green; the Rust
route-table test (`guarantees.rs`) is what pins these two lanes to the cursor style there. The connector's
own family stays under `conformance/event-feed/`.

**Decode validation.** A wrapper that types these bodies decides each of the three typed
statuses TOTALLY (#915): the arm returns either the typed value or the SDK's
malformed-response error — `api_error`, non-retryable, and **statusless**, the shape §6 gives
every malformed body — and never hands the body back for something further down to interpret.
The contract gives each status exactly one body shape, so "not that shape" is a decidable
verdict: a 400 is `{error, reason?}` with `reason` absent or one of the two values named here,
a 409 is `{error, position_digest, filters_digest}` with both digests the bare
16-lowercase-hex srv2 form, and each 410 is its own lane's shape with `resume` present and the
feed's `epoch_after_id` a number. `error` is `@required` on all three and enforced on all
three. The 200 envelope is held the same way — an object carrying `position` and the lane's
rows — and a 200 that does not decode into the envelope at all is rendered as the same
malformed response rather than as the decoder's own error, so the lane has one verdict for
"this is not the envelope" instead of two. A required member is a nonempty string: §6's
error-body parse falls back to a `message` member when `error` is empty, so an empty one would
carry a message the declared member never supplied into a consumer's classifier, whose answer
is a position reset.

The same totality covers the body's object STRUCTURE — its member names — in two ways a decoder
answers silently. **A name repeated within one object makes the body malformed**: `encoding/json`
keeps the last occurrence, RFC 8259 leaves the choice to the parser, and a 400 carrying both
`"reason":"invalid_filter"` and `"reason":"invalid_position"` would otherwise become one verdict
chosen by position in the body — a verdict that discards a held cursor. A body that answers a
one-answer question twice is not one to act on. **And a substituted name makes it malformed**,
since names are subject to the substitution below exactly as values are — and worse, because a substituted key does not arrive wrong, it arrives missing: an
optional member reads as absent and a required one as omitted. Both are judged over every key rather than the ones a
given arm happens to read, since which key was mangled or repeated is what cannot be known in
advance, and **at every depth** rather than at the envelope's top level: a row's `performed_by_id` arriving mangled reads as absent, which
attributes a delegated action to its creator — the attribution `exclude_performers=self` is
computed from — while the page's position commits over it. The walk's one stopping boundary is a
FeedEvent's `details`: its bytes are carried verbatim and never decoded into strings, so nothing
inside it is substituted, and refusing an escape there would contradict the byte-identical
carriage the push lane depends on. Structural member names are validated; opaque `details`
contents are not. The exemption is by member PATH and by OPERATION, not by name — `events[*].details` on
`PollEvents`, `items[*].event.details` on `PollInbox`, each the one place that response declares
a raw member. A member that merely happens to be named `details`, including the other lane's
path on this response, carries no raw bytes the SDK reads and is walked like any other subtree. The walk is one linear token pass over the body carrying O(1) state per
level: decoding each nested value from its raw bytes re-reads every suffix, and materialising
each container's path re-copies it, either of which is quadratic in nesting depth — seconds, or
hundreds of megabytes, on a body of a few tens of kilobytes, which a continuous poller cannot
carry. There is deliberately no depth cap: one would refuse a page over the shape of a member
nothing reads, which is what the additive-member rule forbids, and a body deep enough to matter
does not decode into a page at all. The boundary belongs to the shape that declares a verbatim member, not to the
name: the error bodies declare none, so they are walked whole — a body carrying a member that
happens to be named `details` is not carrying raw bytes, and exempting it would be an escape
hatch for nothing.

Every refusal carries what §6 records from the RESPONSE rather than from its body — the request
id and the server's `Retry-After` — on the 200 paths as much as the error ones, because
`errors.As` stops at the malformed error rather than walking to its cause, and those are the
refusals a caller cannot otherwise look up or reschedule against. `Retry-After` rides even
though a malformed response is never retryable: retryability is the SDK's verdict about
repeating the call, and the delay is the server's instruction to a caller who reschedules the
work themselves.

The totality is the mechanism, not the individual checks. A permissive arm — *if the body
looks like the documented shape, judge it; otherwise fall through to the canonical error* —
leaves one escape door per shape it fails to recognize, and the doors are not enumerable: a
`null` where a string belongs, a number where a string belongs, an omitted required member, a
body that is not an object, a top-level `null`. Every one of them opens onto the status-keyed
recovery paths this validation exists to close, because the canonical error still carries the
status. Only the default is enumerable, so the default refuses. Statuslessness is the second
half: it is what keeps a refused body out of a consumer's status-keyed fallbacks, so it is
part of the contract rather than a rendering choice.

These members are not decoration. The digests are what a consumer discards a held position on
and keys its checkpoint lineage by; `reason` is the recover-versus-stop split, with the message
classifier documented for an ABSENT reason alone; the epoch is a boundary, so a missing one
typed as `0` re-enters at the bottom of history. An unrecognized reason left to look absent buys
a position reset off a reason nobody defined, and a digest that is not a digest buys the same
reset off a 409 the server did not make.

**Required members are enforced; unknown members are ignored.** The members in question are the
ENVELOPE's and the error shapes' — `error`, the digests, `resume`, `epoch_after_id`, `position`,
the lane's rows collection. A ROW's own required members are not enforced here: the poll and push
lanes must refuse identical row shapes for the two to deliver identically (§23), so that rule
belongs where both lanes meet — the connector refuses a row missing any of them today — and
moving half of it to the wrapper would leave the contract in two places rather than one. That is one rule read from both
ends: the contract binds what the server must send, not what it may add. A response that grows a
member is not malformed — refusing it would make every additive server change a client outage,
on a wire format that is expected to grow (`reason` itself arrived that way, and `details` is
carried verbatim precisely so members of newly cataloged types survive). One consequence to
state plainly: `null` is not a way to satisfy a required member. A JSON decoder that accepts
`null` into any type — Go's does, leaving the zero value — would otherwise let a nulled epoch
read back as `0`; for the one OPTIONAL member, `reason`, `null` is the absent case and the
undifferentiated 400 is the documented answer for it.

The strings a consumer PERSISTS or RE-ISSUES carry a second, unrelated defect class, which no
decoder strictness reaches: a page's `position` and `next`, a 410's `resume`, and the rows'
catalog tokens (`kind`, `action`, `event_type`, the inbox's `reason`) must reach the caller as
the server wrote them. A JSON decoder that substitutes U+FFFD for an invalid byte or a lone
surrogate escape — Go's does, and it is not alone — hands back a position the feed cannot
resolve (which answers 400 or 410, and provokes the reset that loses the walk), a continuation
followed somewhere the walk was not, a re-entry whose preserved filters are no longer the ones
the position was minted for, or an `event_type` a consumer fails to dispatch on while the
page's position commits over it. The value is what is checked, not the bytes: the escape form
is well-formed ASCII on the wire and exists only after decoding. U+FFFD is a shape these
members can afford to refuse on — an opaque signed cursor, an absolute URL and a catalog token
are machine-written ASCII. The mint's `url` and an event's `details` are out of scope: the URL
is held to cable-URL policy before it is dialed and the ticket is signed, and `details` is
`json.RawMessage`, never decoded into a string, so no substitution can reach it — its shape is
the push decoder's rule at the layer comparing the two lanes.

The verdict belongs at the decode rather than in a connector adapter because the adapter is one
consumer of the wrapper and this is a property of the response: an adapter check leaves every
other consumer — and every other SDK's port — reading the unchecked value, and makes the
contract two copies that drift. Go is the only SDK that types these bodies today, so it is the
only one where the rule has anything to enforce; the rule is written here so that each remaining
SDK inherits it with its typed layer rather than rediscovering it. The cross-SDK conformance
suite does not pin it for the same reason: those cases assert one behavior for all seven
runners, and an SDK that hands back the canonical error cannot answer differently for a body it
never types. Go's own tests carry it (`go/pkg/basecamp/event_feed_test.go`), including the
totality as two tables of off-contract bodies — the error shapes and the page envelope — a body
that grew a member, and that the refusal is statusless and carries the response's request id.

### Provenance `[manual]`

Everything bc3-derived in this section was drafted against bc3 `8be5c67de5` (pre-merge;
lineage `ee19670c02`) and is now verified against the **shipped** contract:
`doc/api/sections/event_feed.md` on bc3 `master`, which the feed's merged code matches.
The feed shipped with more than the pre-merge branch carried — the srv2 digest scheme,
the `performers` / `exclude_performers` / `actor_types` dimensions, `performed_by_id` and
`details` on every event, a push-only `actor_type`, the inbox lane, and a 410 `resume`
that re-enters at the epoch rather than the present — and each of those is reflected
below. One re-verification step is still owed and keeps the class-1 literals
**PROVISIONAL**: bc3's wire transcripts have not been regenerated against the shipped
head, so the literal error-body shapes below are doc-verified, not transcript-frozen.
The material comes in two classes with different re-verification mechanics:

**Class 1 — wire literals**, frozen when bc3 regenerates transcripts against the shipped
head:

- disconnect reason strings `unauthorized`, `remote`, `invalid_event_stream_command`;
- the poll body envelope keys `events` / `position` / `next` (the `X-Feed-Position` and
  `Link: rel="next"` response headers echo the latter two and are never bound);
- the event keys — `id`, `kind`, `action`, `event_type`, `bucket_id`, `creator_id`,
  `performed_by_id` (null when the action was not delegated), `recording_id`,
  `created_at`, and `details` for the types that publish one;
- the 409 body's digest keys `position_digest` / `filters_digest`;
- the 410 body's keys `epoch_after_id` / `resume`;
- the 400-position and 400-filter error-body shapes (the discriminating matrix, as
  captured in the transcripts);
- the published srv2 digest vectors (Checkpoint Identity below);
- the mint response body `{ticket, expires_in, url}`;
- the subscribe identifier literals — channel `EventsChannel`, filter param spellings
  `types` / `buckets` / `creators` / `performers` / `exclude_performers` /
  `actor_types`, comma-joined values.

One literal in that list carries a different verification basis: `remote` has **no
transcript capture** (none exists in the provisional delivery, and the connection-outcome
scenarios don't produce it) — it is source-verified against the pinned Rails and the
branch. Its freeze at the merge-time gate rides bc3's re-verification of the disconnect
matrix (plus the single requested capture frame), not transcript regeneration.

**Class 2 — semantic behavior**, equally provisional; transcript diffs cannot prove these,
so each is re-verified at the gate as its own row (against the rebased source and docs):

- present-entry semantics — `since=now` and the bare entry are equivalent, mint the cursor
  at the newest visible event id, and permanently exclude an in-flight lower id that
  commits after entry (the Entry Boundary section's premise);
- the best-effort, position-relative ~30-second safety-horizon bound;
- the frozen-head `next` predicate (when a walk continues vs. terminates);
- 409/410 re-entry semantics, including that a 410 `resume` URL re-enters **at the
  epoch** with the canonical filter set preserved — positioned in served history, so the
  servable history above the fence is not skipped;
- the srv2 canonicalization algorithm itself (not just its vectors), and that the
  server resolves the `self` performer literal to an id before digesting;
- ticket statelessness and replayability, and the ~120-second TTL;
- the 3-second server heartbeat cadence (the input to the SDK's staleness policy);
- the 400 split's recovery semantics — a malformed-position 400 is recoverable by `since=`
  re-entry, a malformed-filter 400 is not;
- the subscribe retransmit contract — identical resubscribes silently absorbed, different
  ones rejected;
- the push payload's shape, including the presence asymmetry of its two transport-only
  fields, `actor_type` and `visible_to_clients` (push rows carry them, poll rows omit
  them), and that null-valued fields are present on the wire;
- the disconnect matrix's completeness at the verified head, including that `unauthorized`
  arrives only pre-welcome.

**The in-band renewal's literals** (In-Band Renewal below) were drafted against bc3's
renewal design and its open change (bc3 #14143) rather than a merged head, so they sit
outside both lists until that change merges: class 1 — `stream_expires_at` (an RFC 3339
instant, millisecond precision) on `welcome` and on `renewed`, the `renew` command with its
`identifier` and `ticket` members, and the reply types `renewed` and `renew_refused` on the
subscription's `identifier`; class 2 — the deadline is the redeemed token's expiry, a
renewal is redeemed exactly as a handshake and must name its token, a refusal leaves the
deadline where it was, at most one renewal per 30 seconds, the reply goes to the renewing
socket alone, and the lease's close is the `remote` disconnect. Both are re-verified, row
by row, when that change merges.

**SDK-owned contract** — normative as written, not gated on bc3: the state inventory and
transitions, the ownership cut and the conjunctive save-ordering invariant (they *respond
to* class-2 semantics — the premises re-verify at the gate; the discipline stands), the
semantic-handler contract, the dedupe rule, timer kinds and the virtual-advance algorithm,
the checkpoint-identity structure with origin canonicalization and the `srv2-` namespace
prefix, continuation/resume-URL validation, the staleness detection policy (7500ms), the
in-band renewal's schedule, retry and fallback, the options surface, and the security
invariants.

### Classification: Infrastructure, Not a Composite `[manual]`

The connector is hand-written, spec-normative infrastructure in the same class as §14
(Download), §15 (Webhooks), and §16 (OAuth Utilities). It is **not** a §18 composite:
composites are stateless multi-call orchestrations over generated operations; this is a
long-lived stateful transport with its own liveness contract. §18's composite rules
(read-overlay-write, `METHOD_NAME_OVERRIDES`, raw-path reachability) do not apply here;
what does carry over is the spirit of §18 rule 1 — no hand-written wire I/O. Every mint and
poll flows through a generated operation behind a seam; the one non-HTTP wire act the
connector owns is `CableTransport.dial(mint.url)`, verbatim, as sanctioned. The connector
never assembles cable topology (scheme, host, path, account prefix) client-side — the
mint's `url` is connected to exactly as returned.

### Consumer Surface

The connector is consumed as a serial stream of deduplicated events plus lifecycle
observability. The delivery idiom is language-native (Go `iter.Seq2[Event, error]`
range-over-func is the reference; TypeScript/Python async iterators, Kotlin `Flow`, Swift
`AsyncSequence`, Ruby a blocking enumerator are the expected adaptations), but the contract
is shared:

- **Serial back-pressure is structural.** The consumer's processing *is* the loop body; the
  connector does not advance, monitor, or reconnect while the consumer is processing. Timers
  that fire mid-delivery are observed when control returns; a stale socket is then detected
  before any further delivery **from the live socket**. (Draining's replay of
  already-admitted buffered events is a bounded in-memory completion, not socket delivery —
  it finishes first; see the deferred-consumption note under the state machine.)
- **Events only.** The iteration element is the event. Gap, caught-up, and position-rejected
  notifications are Observer callbacks; semantic dispositions live exclusively in the signal
  handler (below). Neither is ever an in-band union element.
- **Typed terminal errors end iteration** as exactly one final error element carrying a
  `TerminalReason`. Cancellation, `close()`, and a consumer break end iteration with **no**
  error element — a clean stop; the feed is resumable by design.
- **Single-shot.** A second consumption of the same connector is the `usage` terminal —
  the one `usage` condition that surfaces as an iteration error element. Construction does
  no I/O (validation only); construction-time validation failures (a filter violation, a
  configured store with an empty consumer namespace) surface as **language-native
  construction errors** carrying the `usage` code, before any iteration exists — never as
  iteration elements, and with zero wire attempts. First I/O happens on first iteration,
  which keeps hosts and tests deterministic.
- **`close()`** is idempotent and callable from any context: it abandons, never drains.
  Undelivered buffered events are abandoned — the next run re-serves from the last **usable**
  checkpoint (see the exclusion under Entry Boundary). Cancellation is visible before it
  returns; it does **not** wait for the run to unwind, because every consumer callback runs
  on the run's own execution context and waiting there would deadlock on the caller.
- **`close()` does not order a second connector over the same checkpoint store, and cannot.**
  A save decided just before the close is still written after it. That is intended: the
  position was accepted and its events delivered before the close, so dropping the write
  would silently re-deliver them. **The save therefore runs under a context detached from
  the run's cancellation** — carrying the run's context values, but not its cancellation.
  Passing the live run context instead makes the guarantee conditional on the store: one
  that ignores its context writes anyway, and one that honors it — which this contract
  permits, and says nothing against — sees a cancelled context and drops the position. The
  trade is explicit: a store that blocks indefinitely delays the run's exit, and therefore
  `wait()`, rather than being released by `close()`. That is bounded by the store's own
  behavior, where a dropped position is unbounded re-delivery with nothing recording it. **`wait()`** is the quiescence point — it blocks
  until the run has exited, after which no save can be in flight. A consumer that owns the
  iteration needs nothing extra, since the iteration terminating is the same guarantee.
  Await termination — or `wait()` — before opening a second connector over the same store.
  `wait()` is not callable from anything the run is waiting on — a consumer callback, or a
  seam, store, or clock implementation the run is synchronously awaiting — for the reason
  `close()` does not wait.
- A consumer break takes the identical teardown path; the in-flight page's checkpoint is
  **not** saved.
- All Observer callbacks fire on the consumer's execution context, never concurrently with a
  delivery.

Feed rows are wake-up signals — enough to route, not enough to act. Consumers refetch the
referenced recording through canonical resource APIs before acting; feed payloads are never
current resource state.

```
RECORD Event
  id                 : Integer
  kind               : String
  event_type         : String
  action             : String
  created_at         : String       -- ISO 8601
  bucket_id          : Integer
  creator_id         : Integer
  performed_by_id    : Integer?     -- the agent that carried out a delegated action; null
                                    -- (present on the wire) for a direct action. The
                                    -- EFFECTIVE PERFORMER is this id when set, else creator_id
  recording_id       : Integer
  details            : Object?      -- verbatim, only for the types that publish one
                                    -- (`card.moved`: column_id, previous_column_id;
                                    -- `boost.created`: boost_id, boosted_event_id,
                                    -- boosted_event_type); retained undecoded so ids keep
                                    -- §10's 64-bit fidelity and new keys survive
  actor_type         : String?      -- push-only transport field: push payloads carry it,
                                    -- poll rows omit it. "agent" | "person" today; the
                                    -- vocabulary is server-owned and, like the type
                                    -- catalog, never client-validated on the way in
  visible_to_clients : Boolean?     -- presence-bearing: push payloads carry it, poll rows
                                    -- omit it; absent ≠ false. Never a defaulted boolean.
END

RECORD Filters
  types              : List<String>?    -- cataloged event types only
  buckets            : List<Integer>?   -- ≤ 100 ids
  creators           : List<Integer>?   -- ≤ 100 ids
  performers         : List<Integer>?   -- ≤ 100 ids; matched against the effective performer
  exclude_performers : List<Integer>?   -- ≤ 100 ids; the loop guard for an acting agent
  actor_types        : List<String>?    -- "agent" | "person"; opt-in, never a default
  reasons            : List<String>?    -- inbox lane only: mentioned | assigned | subscribed |
                                        -- watched | pinged | boosted
END
```

All id fields carry §10's 64-bit integer contract; no new type spelling is introduced for
it.

**The `self` literal is resolved by the caller, not the connector.** The server accepts
`self` in `performers` / `exclude_performers` — the request's effective actor: the agent on
a delegated (agent-linked) token, otherwise the authenticated person — and resolves it to
that principal's id before filtering and before digesting, so continuation URLs and
digests carry the id, never the literal. The connector takes ids only: it performs no wire
I/O of its own with which to resolve a principal, and the checkpoint key IS the server
digest, which is defined over the resolved id. A caller wanting the loop guard
(`exclude_performers=self`, the documented way for an acting agent to avoid hearing its
own performances without suppressing all agent activity) resolves its own id once through
the identity surface and passes it as an id; the server treats the two spellings
identically. The generated `PollEvents` operation accepts the literal directly for one-off
polls outside the connector.

Filter validation is client-side and fail-closed `[conformance]`: ids must be positive; type,
actor-type and reason strings non-empty with no commas, whitespace, or quotes; each id list
capped at 100. Vocabulary membership — the type catalog, the two actor types, the six
reasons — is server-owned and never client-validated: an unknown value forms a well-defined
filter key and draws the server's filter 400 on the first poll. The
capacity options are validated the same way: `dedupeCapacity` and `liveBufferCapacity`
must be positive (there is no dedupe-disabled mode — a zero capacity would silently break
the deduplicated-surface promise) **and at most `EVENT_FEED_MAX_CAPACITY` = 1,000,000**
`[static]`. That ceiling is a resource bound rather than a domain one, and it binds every
SDK's construction-time validation, not the Go reference alone: a capacity is a sizing hint
an implementation may honor eagerly — the reference sizes the dedupe index's map by it the
moment a run starts — so a caller's typo, or a number that meant bytes rather than events,
is an allocation the process cannot decline rather than a slow run. An SDK that accepts
2,147,483,647 is not being more permissive, it is shipping a different contract. The same
number is the conformance schema's `maximum` for both fields
(`conformance/event-feed/schema.json`), so no fixture can ask for what the consumer surface
refuses. The schema and the Go reference are held together by a test — the tier-2 loader's
bound is the exported constant by declaration, and the schema's `maximum` is compared
against it — but this sentence and Appendix A's row are hand-maintained, like every other
`EVENT_FEED_*` row and for the reason given there, so moving the ceiling means moving all
three. A
violation is a `usage`-coded construction error (Consumer Surface above) — zero wire
attempts. Positions are filter-bound; changing filters starts a new checkpoint lineage (the
server enforces this with 409).

### State Machine `[conformance]`

The connector is **11 states and 26 labeled transitions**, plus one universal edge to
`Closed` from each of the 9 non-absorbing states. This inventory is published as the
cross-language contract; each SDK's state code encodes this table.

States: `Idle`, `Backoff`, `Minting`, `Connecting`, `AwaitingWelcome`,
`AwaitingConfirmation`, `CatchingUp`, `Draining`, `Streaming`, `Terminal` (absorbing; the
typed error element is emitted), `Closed` (absorbing; no error element).

| # | From | To | Trigger / action |
|---|------|----|------------------|
| 1 | Idle | Minting | first iteration (initial connect is immediate; no backoff) |
| 2 | Backoff | Minting | `backoff` timer fired (a fresh ticket is ALWAYS minted next) |
| 3 | Minting | Connecting | ticket minted; dial the mint's `url` verbatim |
| 4 | Minting | Backoff | mint transient/throttled (Retry-After honored as the floor of the next delay), or an unauthorized mint (401/403) below the shared-counter threshold (`unauthorized` carries no `retry_after`, so the `backoff` draw alone governs — §6 "What 'retry' means here") |
| 5 | Minting | Terminal(`authorization_failed`) | 3rd consecutive connection-level authorization failure (shared counter across unauthorized mints, `unauthorized` disconnects, and unauthorized polls; resets only on a successful poll page) |
| 6 | Connecting | AwaitingWelcome | dial ok; frame pump started (`handshake-deadline` was armed on entry to Connecting, before `dial` — a stalled dial expires it) |
| 7 | Connecting | Backoff | dial failed, or `handshake-deadline` expired mid-dial (the pending dial is cancelled). A dial refused by cable-URL policy is NOT this edge — it is Terminal(`invalid_cable_url`), below the table |
| 8 | AwaitingWelcome | AwaitingConfirmation | `welcome` → send subscribe; re-arm as `confirmation-deadline` (10s) |
| 9 | AwaitingWelcome | Backoff | socket error/close, staleness expiry, or handshake deadline lapsed (full teardown first) |
| 10 | AwaitingWelcome | Terminal(`authorization_failed`) | 3rd consecutive connection-level authorization failure (reason-string dispatch on the literal `unauthorized`; shared counter with unauthorized mints) |
| 11 | AwaitingConfirmation | CatchingUp | `confirm_subscription` → cancel deadline; reset the attempt counter (the authorization counter resets only on a successful poll page); select entry cursor |
| 12 | AwaitingConfirmation | Terminal(`subscription_rejected`) | `reject_subscription` → cancel deadline, **close the socket**, ZERO reconnects |
| 13 | AwaitingConfirmation | Terminal(`protocol_fatal`) | raw disconnect frame `reason=invalid_event_stream_command, reconnect=false` |
| 14 | AwaitingConfirmation | Backoff | confirmation deadline lapsed → dispose conn + pump + ALL of the attempt's timers, then jittered fresh-ticket retry |
| 15 | AwaitingConfirmation | Backoff | socket dropped, staleness expiry, or disconnect with `reconnect ≠ false` (includes `remote`) |
| 16 | CatchingUp | CatchingUp | page fetched → deliver events → save + announce checkpoint → follow `next` |
| 17 | CatchingUp | CatchingUp **or** Terminal(`feed_gap`) | 410 → dispatch `FeedGap` signal (Semantic Signals below): a registered handler returning Accept re-enters via the provided resume URL; Terminate — or no handler — is Terminal(`feed_gap`). `Observer.gap` fires as observability either way. A 410 never silently auto-continues. |
| 18 | CatchingUp | CatchingUp | 400-position → re-enter `since=<last poll-served id>` (or, with none, `since="now"` — a present-class entry, Entry Boundary below); `Observer.position_rejected(position_invalid)` |
| 19 | CatchingUp | CatchingUp | 409 → discard the held position → re-enter `since=<last poll-served id>` (or, with none, `since="now"` — a present-class entry); `Observer.position_rejected(filter_changed)` |
| 20 | CatchingUp | Terminal(`filter_invalid`) | 400-filter: configuration error; a position reset won't help |
| 21 | CatchingUp | Backoff | socket died mid-walk, or staleness expiry (per-page checkpoints already saved are kept) |
| 22 | CatchingUp | Draining | `next` absent — the walk reached its frozen head → deliver the final page's events → save + announce its checkpoint (position-resume entries) → enter Draining. **Present-class amendment (present-class entries only — Entry Boundary below; position-resume entries unchanged):** the entry poll's returned position is HELD, not saved; the ownership cut — defined under Entry Boundary — is taken after entry into Draining. |
| 23 | Draining | Streaming | buffer replayed through dedupe → `Observer.caught_up` → arm jittered `repair-poll`. **Present-class amendment:** the held entry position is saved only once the conjunctive save-ordering invariant holds; a `BufferOverflow` disposition of Terminate — or no handler — lands in Terminal(`buffer_overflow`) instead, with no Save. (A `FeedGap` cannot arise here: 410s arise from polls, which Draining never performs — a 410 on the entry walk was already dispatched at transition 17.) |
| 24 | Streaming | CatchingUp | `repair-poll` fired → one walk from the connector's current position (in-memory authoritative — Checkpoint discipline below; 60s ± 20%) |
| 25 | Streaming | Backoff | `staleness` fired (7.5s without a frame) / socket error / disconnect `reconnect ≠ false` and not protocol-fatal (includes `remote`) |
| 26 | Streaming | Terminal(`protocol_fatal`) | raw disconnect `invalid_event_stream_command` |
| — | any non-absorbing | Closed | `close()` / cancellation / consumer break (universal edge) |

Semantic-signal dispositions are an **overlay** on this table, not additional numbered
rows: a `FeedGap` signal arises at transition 17; a `BufferOverflow` signal arises whenever
the live buffer drops events (any buffer-holding state) and is dispatched synchronously
before the next Save; a Terminate disposition — or an absent handler — lands in the
corresponding Terminal state from wherever the signal was dispatched. Eight further edges
sit outside the 26 numbered rows for the same reason: the Terminal(`checkpoint_load`) edge
(fires on the first iteration, before the first mint — zero wire attempts); the
Terminal(`usage`) edge (a re-consumed iterator); the Terminal(`invalid_continuation`) edge
(fires between URL validation and the poll call, wherever a `next` continuation or 410
`resume` URL is about to be followed — row 16's follow and row 17's Accept re-entry both
pass through it, as does a redirect `Location` failing per-hop validation inside a poll
seam call (Continuation and Resume URL Validation); zero requests to the failing URL); the Terminal(`poll_failed`) edge (an
`unrecoverable`-kind poll error — Seam Contracts below — from any polling state, carrying
the generated error); the Terminal(`mint_failed`) edge (an `unrecoverable`-kind mint
error, from Minting, carrying the generated error); the Terminal(`invalid_cable_url`)
edge (a policy-refused dial, from Connecting — recurring by construction, so never the
Backoff path); the poll transient/throttle
**self-loop** inside CatchingUp (the `poll-retry` timer — a wait, not a state change); and
the in-band renewal's **self-loop** inside Streaming (`renew-due` → a fresh mint → the renew
command → its reply, under `renew-ack-deadline` — a wait, not a state change; In-Band
Renewal below).
An `unauthorized`-kind poll error rides the reconnect cycle — full teardown → Backoff with
a shared-counter increment (the fresh mint/token cycle is its recovery path) — and the
counter's threshold-3 terminal fires from wherever the third consecutive failure lands.
The published inventory stays 11/26.

Interpretation, pinned:

- **`reject_subscription` is always terminal** — first attempt or reconnect, zero reconnect
  attempts, and the connector must explicitly close the still-open socket (Action Cable
  leaves a rejected socket open; an unhandled one stays registered server-side, receiving
  heartbeats forever while delivering nothing).
- **Connection-level authorization failures retry, then surface — on ONE shared counter.**
  ("Retry" in the connector's sense of re-entering the reconnect cycle; under §6's definition this
  is authorization recovery, not a retry — the `unauthorized` kind carries no `retry_after`, so no
  `Retry-After` reaches the `backoff` draw on this path.)
  Unauthorized mints (401/403), `unauthorized`-reason disconnects at connect
  (pre-welcome — rows 9/10; Disconnect Dispatch pins the arrival point), and
  `unauthorized`-kind poll errors (401/403 after the seam's own refresh/retry budget)
  increment the same consecutive-failure counter; at
  `EVENT_FEED_AUTH_FAILURE_THRESHOLD = 3` the connector surfaces `authorization_failed`
  (a mixed sequence — mint 401, `unauthorized` disconnect, poll 401 — is terminal). A
  single blip must not kill a long-lived agent: a ticket that expired in the mint→dial
  race is indistinguishable from revocation on one sample. **The counter resets only on
  a successful poll page** — never on `confirm_subscription`: a confirmed subscription
  proves the ticket worked, not the bearer, and resetting there would let alternating
  poll-401 → reconnect → confirm cycles hold the counter below threshold forever. A
  connect-level blip still clears promptly — every confirmation is followed by the
  catch-up poll, whose first successful page resets the counter. Only these three
  failure shapes ever increment it.
- **Poll transients and throttles are never terminal.** They retry inside CatchingUp on the
  `poll-retry` timer, with one algorithm: a server-directed `Retry-After` is waited
  exactly, exempt from local caps per §7's rule (implementations may still bound it
  against host limits, as §7 allows); otherwise the wait is full-jitter
  `uniform(0, min(60s, 1s × 2^(k−1)))` over the **consecutive-poll-failure index k** — a
  counter separate from the reconnect-cycle count, starting at 1 on the first consecutive
  failed poll, incremented per consecutive transient/throttled failure, and reset by any
  successful poll page and by socket teardown (after a teardown, the Backoff cycle's own
  counter governs; the poll index starts fresh in the next walk).
- **Checkpoint discipline:** only poll-page acceptance ever calls `save` (transitions 16/22–23
  per their amendments; re-entry walks save through 16 like any other pages). Streaming never
  saves — live event ids never advance the durable position. `save` failure is
  `Observer.checkpoint_save_failed` and the feed continues. The connector's position
  tracking is in-memory and authoritative for resume and repair within a run; the store
  is write-through durability only — a failed `save` never regresses or blanks the live
  cursor. `load` happens exactly once,
  on the first iteration **before the first mint**; its failure is
  Terminal(`checkpoint_load`) with zero wire attempts, because silently starting at the
  present would skip history.
- **The reset cursor is poll-lane-only.** Rows 18/19's `since=<last poll-served id>` is
  the highest event id ever **served by the poll lane** on this lineage — a value tracked
  independently of delivery, dedupe, and the live lane. A live-delivered id is NEVER a
  reset cursor: a live id above the durable position would re-enter past the un-polled
  gap behind it and permanently skip everything in between. Empty pages serve no ids and
  do not advance this value; with no poll-served id at all, the re-entry is present-class.
- **Reconnect discipline:** one path through Backoff → Minting → Connecting; at most one
  in-flight reconnect attempt at any time; the attempt counter increments per failed cycle
  and resets on confirmation. A fresh ticket is minted on **every** pass — the connector
  never stores a mint URL across attempts.

Per-state invariants (asserted by the tier-2 harness as exact sets):

| State | Socket | Allowed timers (exact set) | Delivery? | Save? |
|---|---|---|---|---|
| Idle | none | {} | no | no |
| Backoff | closed | {`backoff`} | no | no |
| Minting | none | {} | no | no |
| Connecting | opening | {`handshake-deadline`} | no | no |
| AwaitingWelcome | open | {`handshake-deadline`, `staleness`} | no | no |
| AwaitingConfirmation | open | {`confirmation-deadline`, `staleness`} | **no** | no |
| CatchingUp | open | {`staleness`} (+ `poll-retry` while a poll wait is pending) | poll pages only | after each page's delivery (held on present-class entry) |
| Draining | open | {`staleness`} | buffered live, deduped | only per the save-ordering invariant |
| Streaming | open | {`staleness`, `repair-poll`} (+ `renew-due` while a renewal is scheduled, or `renew-ack-deadline` while one is in flight — In-Band Renewal; a `repair-poll` that fires during an attempt is held, and so absent, until the attempt ends) | live (deduped) + repair pages | poll positions only — never live ids |
| Terminal / Closed | closed | **{}** | no | no |

Draining is a bounded, in-memory replay — it performs no polls and takes no wire waits, so
it has no failure edge of its own: a staleness expiry or socket failure observed while
draining is consumed at the Streaming boundary (transition 23 completes the drain, then
transition 25 handles the failure). This is the one deliberate deferred-consumption case;
everywhere else a socket-open state's failure edge (9/15/21/25) fires directly, and
staleness expiry is among each of those edges' triggers. **The protocol-fatal disconnect
is carved out of this deferral**: a raw `invalid_event_stream_command` observed during
Draining is Terminal(`protocol_fatal`) immediately (the state-generic rule under
Disconnect Dispatch) — the drain is not completed, the held entry position is NOT saved,
and no `caught_up` is announced; only recoverable failures defer.

**A socket outcome observed while a poll seam call is in flight is deferred to the page
boundary, and the wait for that call is bounded by DETECTION WINDOW + GRACE PHASE.** This
is transition 21 in CatchingUp, the only state that holds a wire call open across a socket
event, and it is normative for every SDK.

The deferral itself is the finish-the-page ordering the rest of §23 already states: the
in-flight page is accepted, delivered and saved, and only then is the socket's outcome
dispatched. It applies to **every** socket outcome, and that expressly includes a staleness
expiry — a socket that goes silently half-open produces no frame and no read error, so its
expiry is the only evidence there will ever be, and an implementation whose in-flight-poll
wait does not observe `staleness` cannot detect that socket at all. Disposing the attempt
where the expiry is observed is NOT conformant: it strands the deliveries and the save of a
page the server had already served.

The two intervals bound the whole sequence, and their sum is the worst case:

- **Detection window** — `EVENT_FEED_STALE_AFTER`, the staleness window, measured from the
  last inbound frame. It is what decides the socket is dead, under the ordinary evaluation
  rule: a firing superseded by a frame the reader took first, or one whose window
  overlapped a blocked hand-off, is not evidence and must not be deferred.
- **Grace phase** — one further `EVENT_FEED_STALE_AFTER`, measured from the deferral, after
  which the seam call is abandoned to the deferred outcome's teardown (the teardown
  cancels it — Seam-Call Semantics). It is a **deadline read from the clock at the instant
  of deferral**, not a window, and it carries two immunities that are the point of naming
  it:
  - **Immune to frame resets.** A frame arriving inside the phase re-arms `staleness` in
    the ordinary way and MUST NOT move the deadline. The phase bounds how long the
    connector waits for an abandoned call, which is unrelated to whether the peer is still
    talking.
  - **Immune to suspension.** The full-queue suspension rule below rests on a full queue
    proving the peer is outrunning a connector that is still consuming. This is the one
    wait that deliberately stops consuming — an outcome already occupies the single
    deferral slot — so the premise is false here by construction, and a suspended
    evaluation MUST NOT extend the phase.

An implementation may wake as often as it likes and from whatever source it has; wakes may
be early or late, and the deadline is what decides. In particular this introduces **no new
timer kind**: the closed set of kinds and the per-state exact timer sets are both unchanged, and an
implementation that re-arms `staleness` purely to obtain a wake keeps CatchingUp's set at
{`staleness`}.

**"Observed" means handed to the state machine, and the boundary is normative.** A frame
the transport reader has taken off the socket but not yet handed over is not observed, and
no implementation is required to find it. That is not a tolerance granted for convenience:
making it observable requires the read to complete inside a critical section the scan can
enter, and the read blocks indefinitely on a quiet socket, so the lock deadlocks the drain
against a peer that simply stopped talking. Sampling a flag the reader sets after its read
does not close it either — the flag is published after the read returns, and the scan reads
it after its own check of the queue, so a frame can arrive and the flag clear between the
two. What every implementation MUST cover is everything handed over, **plus the one frame a
blocked hand-off is holding** — the reader is a single goroutine, so there is exactly one,
and it is why the scan's budget is pump depth + 1 rather than pump depth.

### Disconnect Dispatch `[conformance]`

Action Cable's `disconnect` is a **text frame**, not a WebSocket close frame, and stock
Action Cable discards the reason before subscription callbacks fire. The transport seam's
verbatim raw frames exist so the connector can read it. Dispatch is on the **reason
string** — never on the `reconnect:false` flag alone, since `unauthorized` and
`invalid_event_stream_command` share `reconnect:false` and demand opposite responses. The
matrix — complete over every reason the server emits at the verified head:

| Failure | Wire signal | Connector response |
|---|---|---|
| Handshake failure (bad `Origin`, missing ticket) | HTTP upgrade failure — **no frame** | Backoff → fresh mint (transitions 7/9) |
| Invalid/expired ticket at connect | `{"type":"disconnect","reason":"unauthorized","reconnect":false}`, then close | retriable **with a fresh ticket** (9 → Backoff); Terminal(`authorization_failed`) after 3 consecutive on the shared counter (10) |
| Mid-connection revocation / server-initiated disconnect | `{"type":"disconnect","reason":"remote","reconnect":true}` | maps into the existing `reconnect ≠ false` → Backoff transitions (15/25) — no new state, no new transition: re-mint and reconnect. A genuinely revoked user's next mint fails, and that mint-failure path into `authorization_failed` (5) **is** the designed revocation detection — revocation is not wire-distinguishable at disconnect time |
| Protocol violation (malformed/oversized/uncorrelatable command) | `{"type":"disconnect","reason":"invalid_event_stream_command","reconnect":false}` | Terminal(`protocol_fatal`) (13/26) — surface, never retry into it |

Reason strings are provisional wire literals (Provenance above). The reason-level dispatch
rule itself — and the threshold-3 `authorization_failed` — are SDK-owned and final.

Two dispatch clarifications, pinned:

- **`unauthorized` arrives only pre-welcome on the wire** — the server rejects the ticket
  at connect, before any `welcome` (the TTL+ε capture shows the disconnect with no
  preceding welcome), which is why the inventory routes it through transitions 9/10 and no
  other row admits it. An `unauthorized`-reason disconnect observed in any later
  socket-open state (wire-impossible at the verified head) is treated as a **socket drop**
  — the current state's "socket error/close" failure edge (15/21/25) — with **no** counter
  increment. Nothing is lost by that: the reconnect cycle re-mints, and a genuinely
  revoked user's mint then fails 401/403 and increments the shared counter — the same
  detection path the `remote` row relies on. No out-of-inventory edge exists.
- **An unrecognized reason string is treated as a socket drop** — the current state's
  "socket error/close" failure edge (9/15/21/25), whatever its `reconnect` flag says — and
  never increments the authorization counter; only the literal `unauthorized` does.
  Unknown reasons must not be guessed into either terminal class.
- **The protocol-fatal disconnect is terminal from EVERY socket-open state.** The
  inventory numbers it where the connector is actively commanding (rows 13 and 26); a
  raw `invalid_event_stream_command` frame read in AwaitingWelcome, CatchingUp, or
  Draining — the pump runs throughout — is the same reason-level dispatch applied
  state-generically: Terminal(`protocol_fatal`), never Backoff. An explicitly
  non-retryable protocol rejection must not reconnect from any state.

### Cable Protocol Details `[conformance]`

- The subscribe command is built once per connection as an exact byte string:
  `{"command":"subscribe","identifier":"<json-escaped identifier>"}`, where the identifier
  is the JSON-encoded string of an **ordered** object
  `{"channel":"EventsChannel"[,"types":"a,b"][,"buckets":"1,2"][,"creators":"3"][,"performers":"4"][,"exclude_performers":"5"][,"actor_types":"agent"]}`
  — comma-joined values, fixed key order, absent filters omitted, hand-built rather than
  map-marshaled so any retransmit is byte-identical. Subscription parameters mirror the
  poll filters with the same caps; `self` is resolved by the caller (Consumer Surface). The server absorbs identical
  retransmits and rejects different ones.
- Subscribe is sent on the `welcome` that opens each connection — Action Cable sends exactly
  one, before any other frame; a later frame of that type is liveness only, never a second
  handshake (a mid-connection resubscribe would race the one already confirmed). Confirm/reject
  correlation is exact string
  equality against the connector's identifier; frames carrying other identifiers are
  ignored.
- Ping parsing accepts both `{"type":"ping"}` and `{"type":"ping","message":<epoch>}`.
  Unknown frame types — parseable JSON whose `type` the connector doesn't recognize —
  update liveness and are otherwise ignored.
- The connection's first `welcome` MAY carry the socket's stream deadline,
  `"stream_expires_at":"<RFC 3339>"`, which is the server's offer of in-band renewal
  (In-Band Renewal below). The renewal's members are the ones a selected frame kind reads
  LENIENTLY — this advert, a `renewed` reply's deadline, and a renewal reply's
  `identifier`: an absent, `null`, wrong-typed or unparseable value is no advert, no usable
  deadline, or no correlation, never the invalid-frame class, because not renewing is
  always correct, an unusable reply leaves the attempt to its own deadline and retry, and a
  fatal advert would reconnect every client into the same welcome indefinitely. `renewed` and `renew_refused` are recognized
  types; outside a renewal attempt whose command has been sent they are liveness only. A
  `reject_subscription` after confirmation is liveness too, save one: on the
  subscription's own identifier while a renewal's command is out, it is that renewal
  refused (In-Band Renewal below) — never the subscription.
- **An invalid inbound frame is a peer protocol violation, dispatched as a socket
  failure** `[conformance]` — three shapes, one disposition: a frame that fails to parse
  as JSON; a frame exceeding `EVENT_FEED_MAX_FRAME_BYTES`; and a correlated `message`
  frame whose payload fails to decode as an Event (a missing required key, a wrong-typed
  id). Each triggers full teardown through the current state's socket-failure edge
  (9/15/21/25 → Backoff; the reconnect cycle recovers — the fresh walk repairs anything
  the discarded stream carried), with `Observer.disconnected` carrying an invalid-frame
  indication; never an untyped decoder error escaping, never a silent skip. Never
  terminal — a garbled frame is transport-level corruption, unlike the server's own
  `invalid_event_stream_command` verdict. The size check binds inside the transport (the
  `max_frame_bytes` dial parameter — an over-limit message is rejected during the read,
  never materialized); the parse and decode checks are the connector's. **In Draining,
  this class defers like any other recoverable socket failure** (the deferred-consumption
  rule): the already-admitted retained set is intact and unimplicated, so the drain
  completes and transition 25 handles the failure — only the protocol-fatal disconnect,
  where the server itself declares the session dead, terminates mid-drain. Never terminal — a
  garbled frame is transport-level corruption, unlike the server's own
  `invalid_event_stream_command` verdict — and never silently ignored: continuing to read
  a stream that has stopped parsing invites silent divergence.
- **Every** inbound frame, of any kind, resets the `staleness` timer
  (`EVENT_FEED_STALE_AFTER = 7500ms`: two missed 3-second server heartbeats plus 25% grace —
  the server contract leaves detection policy to the SDK; the SDK pins and publishes this
  one). **The reset happens pump-side, at frame receipt** — not at state-machine dequeue —
  so frame-vs-deadline ordering is well-defined at the transport boundary regardless of
  queue depth or consumer latency: a fired staleness deadline observed on return from a
  slow delivery is authoritative, and frames still
  queued at that moment were received before the firing and already reset the timer then.
  **Staleness is suspended while the pump is blocked on a full hand-off queue** — a full
  queue proves the peer was sending faster than the connector consumed, the opposite of
  a dead peer, and a pump that isn't reading cannot observe resets, so absence of a
  reset is not evidence. Suspension is realized **at evaluation, not arming**: the timer
  stays armed throughout (the per-state exact-set invariants are unchanged — `staleness`
  remains in every socket-open state's set), and a firing whose window overlapped a
  pump-blocked interval is disregarded and re-armed rather than dispatched. A firing
  whose window the pump spent reading is authoritative.
- **The frame pump's hand-off queue is bounded and never drops.** The pump reads frames
  from the transport and hands them to the state machine over a queue of small fixed depth
  (implementation-chosen; the Go reference uses 256). At capacity the pump **blocks** —
  back-pressure propagates to the socket and TCP — rather than dropping: the
  state-machine-owned live buffer is the only place a frame can ever be dropped, and its
  overflow signal is the only drop signal. **The retention ceiling below is the GO
  REFERENCE IMPLEMENTATION'S**, stated in its own terms — two goroutines, a
  `json.RawMessage` copy, a copying decoder — **and it presumes a transport with
  bounded reads**. Every SDK's cable lane inherits the shape (bounded queue, blocking
  hand-off, single deferral slot, the buffer as the only drop point) but re-derives its
  own weights, and one recorded divergence already breaks the per-item premise
  elsewhere: TypeScript's default global-`WebSocket` lane cannot pre-bound a read, so a
  single oversized message is allocated whole at receipt, before the
  `EVENT_FEED_MAX_FRAME_BYTES` check drops it — the scenario-lane table in Appendix F
  records that as an accepted divergence, and no universal cross-SDK byte ceiling is
  published here. The ceiling also counts FRAMES, not errors: exactly one non-frame item
  can ride the queue or the deferral slot — the read error that ends the pump, at most
  one per attempt because the pump exits by sending it — and its SIZE is
  transport-authored, unbounded by the seam contract. The built-in transport's errors
  are bounded by construction (fixed shapes whose renderings are configured text or
  placeholders, never server bytes); a custom transport's error is its author's to
  bound. In the Go reference the accounting SPLITS, because two kinds of memory answer
  different questions.

  **RETAINED storage is what a consumer sizes against** — raw frames and buffered
  events held across blocking points, an enumeration by HOLDER, which is what closes
  the count: the hand-off queue (≤ pump depth), the live buffer
  (≤ `EVENT_FEED_LIVE_BUFFER_CAPACITY`), the single deferral slot (≤ 1), and one
  in-hand frame for each of the exactly two goroutines that touch frames. The retained
  worst case is
  (pump depth + 3 + `EVENT_FEED_LIVE_BUFFER_CAPACITY`) × `EVENT_FEED_MAX_FRAME_BYTES`
  (≈ 10 GiB at the defaults' extreme, reached only if every slot holds a maximum-size
  frame) — even under a slow consumer. The **+ 3** is three frame-sized retentions the
  queue's depth does not count, held by different parties at the same time:
  - the **pump's own in-flight frame** — the pump is a single reader, so it may hold exactly
    one frame it has already READ and not yet handed off. One rather than an unbounded
    number for that reason: one reader holds at most one frame outside the queue.
  - the **state machine's in-hand frame** — the protocol-fatal scan's dequeue is the very
    receive that lets a blocked pump refill the queue, so while the scan still holds that
    frame — examining, admitting, or parking it — the queue is full again and the pump may
    already hold its next read. A single consumer, so one frame in hand, for the pump's
    own reason.
  - the **deferred socket outcome** — the single slot the in-flight-poll servicing and the
    drain's scan park one receive in. It is retained while the queue behind it refills, so it
    is concurrent with a full queue and with both in-hand frames, not an alternative to
    any of them.

  **TRANSIENT decode-time allocation rides on top, per frame, in the state machine's
  hands alone** (the pump never parses), bounded by a small implementation-topology
  multiple of the frame being decoded rather than by a published constant. The multiple
  covers the decode chain's representations — the wire bytes, `parseFrame`'s envelope
  `json.RawMessage` copy, `decodeMessageEvent`'s per-field
  `map[string]json.RawMessage`, the decoded `Event`'s strings — plus decoder overhead
  proportional to member count: map bucket storage and copied keys, which a frame of
  many tiny members inflates past any per-representation count. That is exactly why
  the multiplier is NOT published: it is implementation topology, not contract — it
  moved when the exact-spelling per-field decode was coded in, and pinning a number
  would turn every decoder refactor into a spec change. What IS contract: transients
  exist only between a frame's dequeue and its decode returning, one frame at a time,
  so **peak frame-payload retention is the retained formula plus ONE frame's
  transient allocation** — never a per-slot or per-queue multiplier. Payload, not
  process memory: the equality deliberately excludes the two things it cannot
  bound — the single transport-authored error item, whose size is its author's
  (stated above), and runtime metadata (channel and `pumpItem` storage, slice and
  map headers), which scales with the configured capacities, not with frame
  bytes.

  The retained enumeration cannot grow by a further party being noticed: every
  retained frame is in one of the three counted structures or in the hands of the pump
  or the state machine. The live buffer's weight is one per slot: a buffered `Event`
  retains only the chain's LAST representation — its strings are copies, since Go's
  decoder never aliases its input buffer, and its `details` bytes are the decoder's own
  clone of that member (a bounded slice of the frame, retained per slot alongside the
  strings; never the frame itself) — so no transient survives admission, and a slot's
  weight is the decoded event, details included.

  The formula is the cable lane's retention, and only that — every counted item is a
  raw socket frame or a buffered live event. The poll lane sits outside it on purpose:
  `PollSource.Poll` returns one page decoded whole, and the walk retains that page
  until its rows are delivered. What bounds it is shape, not size: pages are fetched
  sequentially, so a walk holds at most one live page (a superseded attempt's in-flight
  poll may briefly hold another before its result is discarded), but the page's SIZE is
  the server's pagination decision — `EVENT_FEED_MAX_FRAME_BYTES` governs socket
  frames and says nothing about an HTTP body the generated layer decodes. A
  total-connector memory bound would need a poll-page cap this contract deliberately
  does not impose.

  The drain's protocol-fatal scan is budgeted at `pump depth + 1` and not at this figure,
  which is not an inconsistency: the budget counts what the scan may DEQUEUE — the queue plus
  the pump's held frame — while the ceiling counts what may be RETAINED, and the deferral slot
  is retained without being dequeued by that scan. Implementations MAY additionally impose a
  total byte cap on the live buffer; if they do, eviction routes through the same overflow
  signal, never a silent drop.
- The transport negotiates subprotocol `actioncable-v1-json`, sends no `Origin` header
  (non-browser clients), and passes the mint URL through untouched, query string included.

### In-Band Renewal `[conformance]`

A server MAY bound a ticket stream by the token behind its ticket: the stream's deadline is
that token's expiry, and at the deadline the server closes the socket with
`{"type":"disconnect","reason":"remote","reconnect":true}` — the existing `remote` row,
which the reconnect cycle recovers (re-mint, re-dial, catch-up walk). Such a server
advertises the deadline in the socket's welcome and lets the client move it without
reconnecting, by sending a freshly minted ticket over the open socket. The server redeems
that ticket exactly as a handshake would — same account, person and performer, a ticket
that names its token — and moves the deadline to the new token's expiry, never to "now
plus" anything. Renewal is a reconnect that keeps the socket: it grants nothing a reconnect
would not, so every way it can fail falls back to the path an unrenewed socket already
takes. That is why nothing in this section is terminal.

**Wire (class 1 — PROVISIONAL until the bc3 renewal change merges; Provenance above):**

- Advert: the first `welcome` carries `"stream_expires_at":"<RFC 3339>"` (Cable Protocol
  Details, read leniently). A duplicate welcome advertises nothing.
- Command, hand-built as an exact byte string like the subscribe:
  `{"command":"renew","identifier":"<json-escaped identifier>","ticket":"<json-escaped ticket>"}`,
  where the identifier is the subscription's own, byte-identical to the one the subscribe
  sent. Carrying it is what makes a misrouted renewal harmless: a server that will not
  take the command — one that predates renewal, or a stream it does not renew —
  correlates it to the claimed subscription and answers `reject_subscription` for that
  identifier, which is the renewal refused and never the subscription (Cable Protocol
  Details), where an uncorrelatable command would draw the protocol-fatal disconnect.
- Replies, to the renewing socket only, on the subscription's identifier:
  `{"identifier":"…","type":"renewed","stream_expires_at":"<RFC 3339>"}` or
  `{"identifier":"…","type":"renew_refused","reason":<server text>}`. A reply on any other
  identifier answers nothing. The reason is never read: a refusal leaves the deadline where
  it was whatever it says (bc3 documents `too_soon`, `unauthorized`, `no_token`,
  `different_principals`, `not_later` and `unavailable`, and every one of them is a
  refusal this rule set retries once), and the observer is told its kind.

**Rules (SDK-owned):**

1. **Renew only where the welcome advertised.** A socket whose first welcome carried no
   usable `stream_expires_at` is never renewed. The rule is per socket, so a fleet running
   mixed server versions is safe socket by socket, and a server that stops advertising
   (a revert) stops being sent renewals.
2. **Schedule.** `renew-due` targets the deadline − `EVENT_FEED_RENEW_LEAD` (3 min) +
   uniform(−`EVENT_FEED_RENEW_JITTER`, +`EVENT_FEED_RENEW_JITTER`) (±30 s), measured
   against the Clock (Clock, Timers, and Virtual Time: the one absolute comparison the
   connector makes); a target already behind the clock fires at once. The lead sits
   inside the 5-minute window in which a host token provider that refreshes lazily ahead
   of expiry has already replaced the token the stream was opened with
   (`TOKEN_REFRESH_BUFFER`, Appendix A), so the attempt's mint carries a token whose expiry
   is later — the one thing the server's renewal requires.
3. **Streaming only.** `renew-due` is armed only in Streaming: it is stopped when a repair
   walk leaves Streaming and re-armed for the remainder of the same target when the walk
   returns (the target is held, never redrawn), so CatchingUp and Draining keep their
   timer sets.
4. **One attempt.** When `renew-due` fires — after the same expired-staleness arbitration
   the repair cadence takes — the connector arms `renew-ack-deadline`
   (`EVENT_FEED_RENEW_ACK_DEADLINE`, 10 s), mints one ticket through `TicketMinter` (one
   fully-governed seam call, cancellable; the stream keeps delivering while it is in
   flight), writes the renew command, and awaits the reply. The deadline bounds all
   three, and it is AUTHORITATIVE: a mint's ticket, a write's completion or a reply that
   is ready together with a deadline that has already fired is the deadline's, whichever
   the implementation happens to observe first — the handshake and confirmation
   deadlines' ordering rule, applied to the attempt (an implementation whose timers can be
   stopped decides it by the stop's result). The deadline's own firing is in turn
   outranked, as every arm is, by Close and by an expired staleness window. While an
   attempt is in flight the repair cadence is HELD, not stopped: a `repair-poll` that
   fires meanwhile is taken when the attempt ends, so a reply is only ever awaited from
   Streaming.
5. **Outcomes.**
   - `renewed` carrying a usable deadline later than the current one: the deadline moves,
     the failure count resets, the next `renew-due` is drawn from the new deadline — never
     sooner than `EVENT_FEED_RENEW_MIN_INTERVAL` (30 s) from now, the server's own
     one-renewal-per-30-s floor — and `Observer.renewed(expires_at)` fires.
   - A failure: `renew_refused`, or `reject_subscription` on the subscription's identifier
     (`refused`); `renewed` without a usable deadline later than
     the current one (`invalid_reply`); a mint that fails, of ANY kind, or has not
     produced a ticket when the deadline lapses (`mint_failed` — the outstanding mint is
     cancelled and JOINED, so a panic it raises on cancellation reaches the consumer as
     every seam panic does, and a Close or a staleness expiry during the join still
     outranks the failure); a command written and unanswered at the deadline
     (`no_reply`). `Observer.renew_failed(kind, retrying)` fires. The first
     failure against a deadline is retried once, `EVENT_FEED_RENEW_MIN_INTERVAL` later
     (`EVENT_FEED_RENEW_ATTEMPTS` = 2); the second gives that deadline up, and the socket
     runs to the server's lease.
   - The renew command's write is the socket's: a write that fails takes transition 25's
     socket-failure edge, and so does a write still outstanding when the deadline lapses —
     the peer is not reading; the teardown returns that write, which is then joined as the
     mint is. A write whose completion is merely not yet observed when the deadline is
     handled is not outstanding: its outcome is taken first.
6. **Never terminal, never counted.** No renewal outcome ends iteration, and none touches
   the shared authorization counter — an unauthorized renewal mint is a failed attempt
   and nothing more. An unrenewed socket closes with `remote`, and the reconnect cycle's
   own mint is what judges the bearer. Renewal never touches the position, the
   checkpoint, delivery, or dedupe.
7. **Replies attach to the attempt in flight, once its command's write has begun** — a
   server can answer a frame before the client observes its write complete, and that
   answer is the attempt's. "Once" is judged when the frame is OBSERVED, which is when it
   is handed to the state machine (State Machine above), not when the state machine
   dequeues it: a reply already queued when the command went out — a previous attempt's
   late answer — is not this attempt's. (One read AFTER the command went out cannot be
   told apart, since the server does not correlate its replies; mistaking it costs at most
   that deadline, which the lease and the reconnect cycle recover.) It is acted on only
   once the write's outcome is in: a reply
   that beats it is PARKED until then, so a write that then fails is still the socket's
   failure, a write that never completes still meets the deadline, and no attempt ever
   ends with its write unobserved — the next attempt never writes beside one that did not
   return. At any other time a reply is liveness: on a socket that advertised nothing,
   between attempts, before the write, or after the attempt ended. A late `renewed` is NOT
   adopted — the attempt it answered was already counted, and the worst that follows is
   the lease closing a socket the connector stopped renewing.
8. **Timer surgery order.** Ending an attempt that schedules another (a renewal, or a first
   failure) arms the next `renew-due` BEFORE it stops `renew-ack-deadline`, so the settled
   set never passes through {`staleness`, `repair-poll`} — the set a renewal that gave up
   leaves — on the way to a retry.
9. **Teardown** disposes the renewal with the attempt: both timers stopped, the mint
   cancelled and a write in flight returned by the socket's close — neither awaited, as a
   superseded poll seam call and an in-flight subscribe write are not, so a panic either
   raises on its way out of a disposed attempt is not propagated — and a disposed attempt
   leaves exactly {`backoff`} (or {} after a terminal) as ever. Only the attempt's own
   deadline, which ends the attempt but not the run, joins what it cancels (rule 5).
10. **The command carries a bearer credential.** It is written to the socket and nowhere
    else: never logged, never rendered into an error, never an observer argument
    (Security Invariants).

Required tier-2 coverage (fixtures 36–41): a renewal acknowledged twice on one socket with
no reconnect, `renew-due` stopped across a repair walk and re-armed for its remainder; a
refusal retried once and then the lease's `remote` close recovered by the reconnect cycle;
a `reject_subscription` answer (a server that will not take the command) read as the
renewal refused — never the subscription — retried, and the retry acknowledged; no renewal on a
socket whose welcome advertised nothing usable, and a `renewed` there treated as liveness;
an attempt in flight torn down by a severed socket leaving exactly {`backoff`}; and
unauthorized renewal mints that never reach the shared counter.

### Entry Boundary and Save Ordering `[conformance]`

`since=now` — and the bare present entry, which the server treats identically — mints the
cursor at the newest **visible** event id. An in-flight transaction that drew a lower id N
before entry and commits after it falls permanently behind that cursor: the poll lane never
serves N, because the repair bound covers ids **above** the position, position-relative,
never wall-clock. The live buffer is therefore the only carrier of an in-flight-at-entry
straggler, which creates a client-side ordering obligation and a durability boundary this
section states honestly rather than papers over.

**Present-class entries, defined.** The amendment below applies to every entry whose
cursor resolves at the server's present head — the class, used by this name throughout
this section and the state table: the zero Cursor (bare present entry); `since="now"`;
and a 400-position/409 re-entry that falls back to the present because no poll-served id
exists (the reset cursor is poll-lane-only — a live-delivered id never positions a
re-entry). Entries positioned in served history — `position=`, `since=<id>`, `since=0`,
and a 410 reset's `resume` URL (the server documents it as re-entering **at the epoch**
with the canonical filter set preserved, so the servable history above the fence is not
skipped; the inbox lane's re-enters at `since=0`, the earliest retained item) — are
**position-resume class** and keep the unamended per-page save discipline: every event
between such an entry and the present is poll-served, so nothing behind it depends on
the live buffer.

**Entry sequencing (present-class entries only):** hold the entry poll's returned
position → take the **ownership cut** → fix the snapshot → drain-and-accept → only then
`save`.

**The ownership cut, defined:** after accepting the entry-poll response, the state machine
performs **one bounded admission pass** — receiving from the frame pump's queue without
blocking until the queue is momentarily empty OR the pass has **dequeued**
`EVENT_FEED_LIVE_BUFFER_CAPACITY` frames of any kind, whichever comes first. The cut is
the completion of that pass. The bound counts dequeued frames, not admitted events: pings,
control frames, and unknown types are dequeued without being admitted, and an
event-counting bound would let a heartbeat-replenished queue spin the pass forever. The
pass is deliberately **not** a drain-until-empty barrier: unbounded
draining races a concurrent sender, and under sustained arrival at or above the dequeue
rate it never completes — the cut must be reachable in bounded time or the entry position
never saves. The frame bound keeps the pass finite without weakening the retained set:
admitted events never exceed dequeued frames, and any admission beyond capacity would
evict retained pre-acceptance events anyway.
"Observed" means **admitted into the state-machine-owned buffer at or before the cut**; a
frame the transport had read but the state machine had not yet admitted at the cut does
not count. **The snapshot** is the pre-cut contents of the state-machine-owned buffer,
fixed at the cut; "pre-cut events" and "post-snapshot stragglers" below are defined against
it.

**The published delivery promise is the CONJUNCTIVE save-ordering invariant, and nothing
stronger:**

> `save(P)` only after ALL retained pre-cut events have been accepted AND every pre-cut
> loss condition has been explicitly accepted. Terminate — or no handler — means no `save`.

A disjunctive form ("accepted, or its signal handled") would let an accepted overflow
bypass delivery of the other retained events; the conjunction is the invariant.

**Explicitly excluded: crash or cancellation before the first usable checkpoint.** On a
first present entry there is no older durable cursor, and on a 410 reset the old cursor is
unusable — so an event admitted pre-cut and lost to a crash before delivery and `save` is
unrecoverable, with no signal. Client-side ordering cannot manufacture durability the
server does not offer. No blanket loss-prevention or global delivery-completeness claim is
published anywhere in this section — such a claim would contradict this exclusion. What is
published is the save-ordering invariant above, scoped to the defined observation point.

**Overflow invalidates completeness before checkpoint.** A dropped lower-ID event behind
the present position is **not** poll-repairable — the repair bound covers ids above the
position only. Overflow during the entry window therefore invalidates completeness, and its
signal must be handled (or be terminal) before any `save`. This supersedes any reading of
overflow as safe-because-the-poll-lane-repairs.

**Post-snapshot lower-id stragglers** (N arrives on the live lane after the snapshot) are
the server's documented best-effort case: delivered live, deduplicated, never a position
regression. Completeness-critical work corroborates against canonical resource APIs.

### Semantic Signals `[conformance]`

Conditions that change what the feed can promise get a **separate synchronous handler with
an explicit disposition** — never a fire-and-forget callback, and never an overloaded
epoch-shaped callback:

```
Signal = BufferOverflow | FeedGap        -- two DISTINCT types, a closed union

RECORD BufferOverflow
  dropped_ids   : List<Integer>   -- exact ids dropped: "dropped" is unambiguous
  dropped_count : Integer
END

RECORD FeedGap
  epoch_after_id : Integer   -- 0 on the inbox lane, whose 410 carries none: the fixed
                             -- value for "no epoch"; the inbox's fence is its retention
  resume_url     : String
END

SignalHandler : (Signal) → Accept | Terminate
```

- **No handler registered ⇒ typed terminal:** `buffer_overflow` for an overflow, `feed_gap`
  for a 410 gap. An unhandled semantic signal cannot disappear, and **a 410 never silently
  auto-continues**.
- **Accept on `FeedGap`** resumes via the provided resume URL (it preserves the canonical
  filter set and re-enters at the epoch — a position-resume entry, Entry Boundary above). **Accept on `BufferOverflow`** means the consumer owns the acknowledged
  incompleteness — and acceptance is not license to skip retained deliveries (the
  conjunctive invariant above still gates the `save`).
- **A registered handler is invoked exactly once per semantic signal, synchronously, on the
  consumer's execution context, before its disposition takes effect.** Skipping a
  registered handler and applying the default-terminal path is a conformance violation:
  the fixtures assert exact handler-invocation records `{kind, disposition}`, and the
  default-terminal fixtures assert **zero** invocations. (The visible outcome of
  handler-Terminate is otherwise identical to no-handler-terminal; the invocation record is
  what distinguishes them.)
- `Observer.gap` and `Observer.buffer_overflow` remain observability-only notifications.
  The semantic disposition lives exclusively in the handler.
- **Dispatch timing:** a semantic signal is dispatched at the first consumer-context
  opportunity after its condition arises, with "before the next `save`" as the outer
  bound. Drop-time dispatch is therefore the normative expectation fixtures may rely
  on — an implementation must not defer the signal to a later cut that may never come.

**Only event-bearing frames are admitted to the live buffer** — pings, control frames, and
unknown frame types update liveness and are discarded, never buffered — so the buffer is
denominated in events and every dropped entry has an id. On overflow the connector drops
the oldest buffered events; the signal carries their exact ids and count. The live
buffer's capacity is its own option (`EVENT_FEED_LIVE_BUFFER_CAPACITY`, default 10,000
events), deliberately decoupled from the dedupe capacity.

### Dedupe `[conformance]`

The connector keeps a bounded LRU (default 10,000 entries) of **actually-delivered keys
in the lane's identity** — event ids on the account lane, addressing ids on the inbox lane
(`Event.key()`; The Inbox Lane below) — never position ordering. The rule is symmetric
across lanes: **every delivery — poll page, drain, or streaming — checks the LRU before
delivering and records the delivered key.** Poll-vs-push duplication is expected in both
directions (pushes arrive instantly and polls re-serve the same events once they clear the
safety horizon; a repair poll can equally re-serve what streaming already delivered), so
duplicates are suppressed by key regardless of which lane delivered first; on the inbox,
one event addressing the principal under two ids is two deliveries.

Two sharp edges, pinned:

- **A buffered live event with an id ≤ the current position is still delivered** — it was
  never served by poll. Discarding live ids at or below the position is the named mutant
  this rule exists to kill.
- A duplicate suppressed during poll delivery still counts toward the page's checkpoint:
  the position advances regardless — it is a poll position, not an event acknowledgment.

### Terminal and Continuable Outcomes `[conformance]`

Terminal reasons end iteration with exactly one typed error element:

| TerminalReason | Trigger |
|---|---|
| `subscription_rejected` | `reject_subscription` — always terminal, first attempt or reconnect; zero reconnect attempts |
| `protocol_fatal` | raw disconnect `reason=invalid_event_stream_command` |
| `filter_invalid` | 400-filter from a poll; the server's message naming the offending list is preserved |
| `authorization_failed` | 3rd consecutive connection-level authorization failure on the shared counter (unauthorized mint, `unauthorized` disconnect, or unauthorized poll) |
| `checkpoint_load` | `CheckpointStore.load` failed at start |
| `usage` | re-consumed iterator (the only `usage` condition that surfaces as an iteration element — construction-time validation failures raise language-native construction errors carrying the same code) |
| `buffer_overflow` | live-buffer overflow with no registered handler, or a handler returning Terminate |
| `feed_gap` | 410 with no registered handler, or a handler returning Terminate |
| `invalid_continuation` | a `next` or 410 `resume` URL failed same-origin/downgrade validation (Continuation and Resume URL Validation below), or a redirect `Location` that fails the same validation; no request is issued to the failing URL |
| `poll_failed` | an `unrecoverable`-kind poll error — a generated-operation outcome outside the feed's 400/409/410 matrix and the retryable classes (e.g. 404, 405, an unexpected shape) — passed through with the generated error attached |
| `mint_failed` | an `unrecoverable`-kind mint error — a non-retryable `CreateStreamTicket` outcome other than 401/403 (e.g. 404, 422, a malformed success) — passed through with the generated error attached |
| `invalid_cable_url` | the mint's `url` violates cable-URL policy (non-`wss://` outside localhost or a configured development host, a redirect on dial, unparseable) — recurring by construction on every re-mint, so it is surfaced, never retried into |

`auth_revoked` is deliberately **reserved, not used**: the wire carries no distinct
revocation signal — revocation is one possible cause of repeated unauthorized failures, and
the error name must not claim certainty the wire cannot substantiate. It comes into
existence only if bc3 ships an observable revocation contract.

Continuable — none of these end iteration: mint transients and throttles (Retry-After
floors the next reconnect delay), poll transients and throttles (Retry-After waited
exactly) — server-directed waits exempt from local caps per §7 in both lanes — dial
failures, socket drops, `remote` disconnects, `unauthorized`-kind poll errors below the
shared-counter threshold (recovery rides the reconnect cycle),
`unauthorized` failures below the threshold, staleness, 400-position (re-enter `since=`),
409 (discard the held position, re-enter `since=`), and a 410 whose registered handler
returns Accept (resume via the provided URL).

### Seam Contracts

Five seams isolate the connector from wire I/O, time, and persistence. `CableTransport` and
`Clock` are **product surface, not test hooks** — they are the documented extension points
for custom WebSocket stacks and embedded runtimes, and the reason the conformance harness
is deterministic.

```
INTERFACE TicketMinter
  mint_stream_ticket(cancellation) → StreamTicket
  -- One fully-governed generated CreateStreamTicket call. `cancellation` is the same
  -- language-native channel the dial seam takes (Go context, TS AbortSignal, …): the
  -- connector triggers it on close(), caller cancellation, any teardown of the
  -- attempt the call belongs to, and — for an in-band renewal's mint — the end of the
  -- renewal attempt (its acknowledgement deadline), and a triggered call MUST
  -- return promptly — the universal edge to Closed cannot wait out a stalled request.
END

RECORD StreamTicket
  ticket     : String    -- opaque bearer credential; never logged
  expires_in : Integer   -- seconds (~120); server-owned, NEVER used for client scheduling
  url        : String    -- connect verbatim; never assemble cable topology client-side
END
-- Mint errors carry a kind: transient | throttled(retry_after) | unauthorized |
-- unrecoverable(error). The adapter maps every §6/§7 outcome onto exactly one kind:
-- retryable outcomes exhausted inside the seam → throttled(retry_after) when the last
-- response carried a parsed Retry-After, at ANY status, else transient (§6 "What
-- 'retry' means here"); 401/403 → unauthorized (shared counter); anything else
-- non-retryable (404, 422, a malformed success) → unrecoverable → Terminal(mint_failed),
-- generated error attached.

INTERFACE PollSource
  poll(cursor: Cursor, filters: Filters, cancellation) → PollPage
  -- One fully-governed generated call of the LANE's operation: PollEvents on the account
  -- lane, PollInbox on the inbox lane (The Inbox Lane below); `cancellation` as on TicketMinter —
  -- triggered on close(), caller cancellation, AND any teardown of the attempt the call
  -- belongs to (mid-walk socket failure, staleness, a terminal): a superseded poll must
  -- not stall reconnection or return into a disposed attempt. Prompt return required.
  -- The connector's own side of that is bounded rather than trusting: an outcome observed
  -- while the call is in flight is awaited for the grace phase and then abandoned to the
  -- teardown (detection window + grace phase, under the state machine above).
END

RECORD Cursor           -- exactly one field set; the zero Cursor is the bare present entry
  position : String?    -- resume/repair token (in-memory authoritative within a run;
                        -- durable via write-through when saves succeed)
  since    : String?    -- "now", "0", or a decimal event id (a signed 64-bit integer on
                        -- the wire; out of range draws the position 400, not an empty page)
  page_url : String?    -- absolute URL: a `next` continuation OR a 410 resume URL.
                        -- Same-origin + no-downgrade validated BEFORE any poll call
                        -- (Continuation and Resume URL Validation)
END

RECORD PollPage         -- the body envelope IS the contract; never bind to response headers
                        -- (X-Feed-Position and Link rel="next" merely echo position/next)
  events   : List<Event> -- in strict order of the lane's identity: event id on the account
                        -- lane; addressing id on the inbox lane, each row carrying its
                        -- Addressing (the inbox adapter maps an item onto an Event)
  position : String     -- the ONLY thing that ever advances the checkpoint
  next     : String?    -- continuation URL; absent = the walk reached its frozen head.
                        -- Bound to that walk; NEVER persisted.
END
-- Poll errors carry a kind: transient | throttled(retry_after) | position_invalid |
-- filter_invalid(server message) | filter_changed(position_digest, filters_digest) |
-- gone(epoch_after_id, resume_url) |
-- unauthorized | redirect_refused(location_origin) | unrecoverable(error).
-- The adapter maps every §6/§7 outcome of the generated call onto exactly one kind:
-- 429/503 and §7-retryable outcomes exhausted inside the seam → throttled(retry_after)
-- when the last response carried a parsed Retry-After, at ANY status, else transient;
-- the poll lanes' 400/409/410 matrix → its four kinds: the 400 keyed by its `reason`
-- (`invalid_position` → position_invalid, `invalid_filter` → filter_invalid) and, when the
-- server sent none, by the only signal it gives — its message — never by guessing; the
-- 409 → filter_changed; the two 410 shapes → gone, with the feed's epoch or the inbox's
-- none (0); 401/403 (after the seam's own token
-- refresh and retry budget) → unauthorized; a 3xx whose Location fails the per-hop
-- same-origin/no-downgrade validation (auto-follow is disabled — Continuation and
-- Resume URL Validation) → redirect_refused, carrying the refused Location redacted to
-- its origin — or, in its place, the fixed token `unparsable` when the Location yielded
-- no complete origin (§9) and `unrecorded` when the hop was refused but the adapter
-- could not attribute the origin to the call; the refusal and its zero egress never
-- depend on that attribution, and the two tokens are never interchanged, since one
-- reports what the server sent and the other what the adapter failed to keep
-- → Terminal(`invalid_continuation`), NEVER unrecoverable; anything else
-- non-retryable (404, 405, unexpected shapes) → unrecoverable, carrying the generated
-- error verbatim. No Location is followed inside the seam, same-origin included: the API
-- never redirects a feed call, and a continuation is followed by re-issuing the
-- operation, never by a hop.

INTERFACE CableTransport
  dial(ws_url, cancellation, max_frame_bytes) → CableConn
  -- Dials exactly one connection per call. MUST NOT auto-reconnect. MUST NOT interpret,
  -- filter, or swallow application text frames. Negotiates subprotocol
  -- "actioncable-v1-json". Refuses redirects (§23 Security Invariants).
  -- `cancellation` is the language-native cancellation channel (Go context, TS
  -- AbortSignal, Kotlin coroutine cancellation, Swift task cancellation, a Python/Ruby
  -- cancel token): the connector triggers it on handshake-deadline expiry and on
  -- close(), and a triggered dial MUST return promptly — a dial that cannot be
  -- interrupted violates this contract.
  -- `max_frame_bytes`: the transport MUST enforce this limit WHILE reading (e.g. a
  -- read-limit on the socket), rejecting an over-limit message without materializing it
  -- — the security cap has to bind inside the WebSocket stack, or the allocation happens
  -- before the connector can measure anything. The rejection surfaces from read_frame as
  -- an error and takes the frame-violation socket-failure dispatch (Cable Protocol
  -- Details).
  -- Dial errors carry a kind: transient | policy(reason). `policy` is a PERMANENT
  -- refusal the transport detected (a redirect encountered; a scheme the invariants
  -- forbid; an unparseable URL) → Terminal(`invalid_cable_url`), never Backoff — a
  -- fresh mint returns the same unusable URL. Everything else is `transient` →
  -- transition 7. The connector performs the scheme/parse checks it can before dialing;
  -- only the transport can see a redirect.
END

INTERFACE CableConn
  read_frame() → String  -- the next raw text frame VERBATIM — including
                         -- {"type":"disconnect",...}: the terminal/non-terminal
                         -- distinction lives only in this raw frame. Byte-level
                         -- representation is language-native (Go []byte); verbatim-ness
                         -- is the contract. Peer close surfaces as CloseError{code, reason}.
  write_frame(String)    -- close()/cancellation MUST unblock an in-progress write; a
                         -- write failure takes the current state's socket-failure path
  close(code, reason)    -- idempotent, safe from any context, unblocks read_frame AND
                         -- write_frame
END

INTERFACE Clock
  now() → reading                      -- WALL time, comparable with the server's RFC 3339
                                       -- instants; used for deltas, never persisted; its
                                       -- one absolute comparison is the in-band renewal's
                                       -- schedule against the server's deadline
  new_timer(duration, kind) → Timer    -- kind-labelled, cancellable, enumerable
  outstanding() → List<kind>           -- kinds of live (unfired, unstopped) timers
END
-- Product seam, registry included: the system clock keeps the same enumerable registry
-- the test clocks rely on, which is what makes "no timer survives teardown" an exact-set
-- assertion (`outstanding()`) rather than a test-only artifact.

INTERFACE CheckpointStore
  load(key: CheckpointKey) → Loaded(position) | Missing | Failed(error)
  save(key: CheckpointKey, position: String) → Saved | Failed(error)
  -- Tri-state by contract — a boolean/void shape cannot express the failures this
  -- section dispatches on. Missing proceeds to a present-class entry (no stored cursor
  -- is not an error). Failed on load is Terminal(`checkpoint_load`) with zero wire
  -- attempts; collapsing it to Missing would silently start at the present and skip
  -- history. Failed on save is `Observer.checkpoint_save_failed` with the feed
  -- continuing — subsequent saves are still attempted (no save circuit-breaker).
END

RECORD CheckpointKey
  origin             : String   -- canonicalized (Checkpoint Identity below)
  account_id         : String
  consumer_namespace : String   -- required whenever a store is configured
  filter_key         : String   -- "srv2-" + bare server digest
  lane               : String   -- "" on the account lane, "inbox" on the inbox lane: inbox
                                -- positions are never interchangeable with feed positions,
                                -- so one namespace and filter set are two lineages across lanes
END
```

Frame-parsing ownership: **the connector parses every frame; the transport moves bytes.**
Application-level `{"type":"ping"}` frames are connector business (staleness);
WebSocket-level ping/pong control frames stay inside the transport implementation. This
split is what makes the protocol-fatal disconnect interceptable by contract rather than by
library-specific hacks.

### Seam-Call Semantics `[conformance]`

**One seam call (`mint_stream_ticket`, `poll`) is one fully-governed generated call.** The
generated operation keeps its full §7 contract *inside* the seam — internal retry budget,
declared `retry_on` gate, backoff, Retry-After. `CreateStreamTicket` is safe-to-retry (a
stateless mint — deliberately not a claim of identical responses), so §7 retry applies
inside a mint seam call. The connector **never adds a second per-request retry layer**: its
backoff and Retry-After logic governs **reconnect cycles and poll-walk resumption only**,
and treats seam errors as post-retry outcomes. Conformance mint/connect/poll counts count
seam calls, never wire attempts.

### Continuation and Resume URL Validation `[conformance]`

The two absolute URLs the poll lane follows — the envelope's `next` continuation and a 410
body's `resume` URL — carry the caller's `Authorization` bearer when followed. Before a
`poll(Cursor{page_url})` call is made, the connector validates the URL against the
configured base origin with §8's Same-Origin Validation Algorithm, and rejects a protocol
downgrade (HTTPS → HTTP) — the same rule, for the same reason, as §8's pagination `Link`
rejection: a cross-origin or downgraded URL in a response body must never redirect an
authenticated request (SSRF and token leakage). A URL that fails validation is
Terminal(`invalid_continuation`) — no request is issued to the failing URL, and the error
names only the violation class: no component of the rejected URL is rendered, because a
hostile continuation is precisely the case where every component is hostile text and the
server can reflect the caller's bearer into a scheme or host label as easily as into a
path (§9 "Credential-Bearing Values Are Never Rendered"). The refused Location of a
redirect reaches the seam's `redirect_refused` kind reduced to its origin as DATA, never a
rendering. There is no retry and no handler for this condition: a hostile continuation is
not an operable feed state.

**Prevalidation does not cover redirects, so the poll seam must.** The underlying HTTP
stacks auto-follow redirects (Go strips `Authorization` on a cross-origin hop but still
egresses), which would falsify the zero-foreign-egress guarantee the moment a validated
same-origin URL answers 3xx with a foreign `Location`. The Layer-1 adapter therefore
**answers every 3xx to a feed operation itself and follows none**: a 3xx from a validated
URL yields its `Location` reduced to its origin, with the hop refused — foreign,
downgraded and same-origin alike, since the API never redirects a feed call and a
continuation is followed by re-issuing the operation — → Terminal(`invalid_continuation`)
with zero egress to the foreign origin.

The mint's cable `url` is deliberately **not** under this rule: it is server-directed
cable topology, cross-host by design, dialed verbatim with its own credential (the
short-lived ticket rides in the URL itself; no `Authorization` header is attached), and
governed by its own invariants — `wss://` outside localhost and configured development hosts (§9), redirects refused, never
logged (Security Invariants below).

Required tier-2 coverage: a hostile cross-origin `next` mid-walk, a hostile 410
`resume` URL, and a validated same-origin `next` answering 302 with a cross-origin
`Location` each terminate with `invalid_continuation`, are not retried, and issue no
further poll; store-failure coverage proves Failed(load) terminates with zero wire
attempts and Failed(save) continues with the observer signal and a subsequent save
attempt.

**Zero egress to the foreign origin splits at the seam.** For the hostile `next` and
`resume` cases the target is connector-visible and tier 2 owns the coverage: a
connector that follows one hands the URL to the poll seam, which the driver observes
and fails — fixtures 26/27 assert zero requests to those hosts, structurally (no step
ever serves them, and the harness's servers own only their own origins). For the
redirect the obligation is Layer-1's, and this paragraph used to require it at tier 2:
the poll lane IS the seam, so the driver reduces the `Location` to its origin and
hands the connector a refusal verdict. The connector never sees a `Location` and never
decides whether to follow one, which makes the foreign origin unreachable by
construction of the harness — a harness that asserted no request reached it would be
asserting something about itself. That obligation belongs to the Layer-1 seam
adapter's own 302 test, where a real generated `PollEvents` call meets a real redirect
against an adapter whose client refuses the hop: the Go adapters (`eventfeed.NewLive`)
compose a guard over their client's transport that answers every 3xx at the wire —
the `Location` reduced to its origin for the seam and stripped, with the body, before
the HTTP stack, the operation hooks or any log sees it; no hop is followed, same-origin
included, since the API never redirects a feed call — and their 302 test proves zero
egress against a sentinel listener behind the foreign `Location`
(`conformance/event-feed/README.md`, row 15).

### Clock, Timers, and Virtual Time `[conformance]`

**Every delay the connector itself takes flows through the injected Clock** — no native
timer or sleep may bypass it. Delays *inside* a seam call are outside this rule: a
generated operation's §7 retry backoff is the operation's own machinery (native, as
shipped), which is exactly why conformance counts seam calls rather than wire attempts —
scenarios never depend on advancing seam-internal time. There are exactly eight timer kinds, kebab-case:

| Kind | Armed | Duration |
|---|---|---|
| `handshake-deadline` | on entry to Connecting, BEFORE `dial` is invoked — it spans dial-to-`welcome`, so a stalled TCP connect or HTTP upgrade cannot hang the connector | `EVENT_FEED_HANDSHAKE_DEADLINE` (10s) |
| `confirmation-deadline` | on `welcome` → subscribe (transition 8) | `EVENT_FEED_CONFIRMATION_DEADLINE` (10s default, configurable) |
| `backoff` | on entry to Backoff | full-jitter: `uniform(0, min(60s, 1s × 2^(n−1)))` for failed-cycle count n; Retry-After floors it, and wins outright when it exceeds the cap (server-directed waits are exempt, §7) |
| `staleness` | at socket open; re-armed per inbound frame of any kind | 7500ms |
| `repair-poll` | on entry to Streaming; re-armed per cycle | 60s ± 20% jitter per cycle |
| `poll-retry` | on a transient/throttled poll inside CatchingUp | Retry-After when present (exact, cap-exempt per §7); else full-jitter `uniform(0, min(60s, 1s × 2^(k−1)))` on the consecutive-poll-failure index k (reset by a successful poll or socket teardown) |
| `renew-due` | in Streaming, while an in-band renewal is scheduled — on entry, on return from a repair walk, and when an attempt ends with another scheduled (In-Band Renewal) | the remainder to the target, floored at 0: the deadline − 3 min ± 30 s; after a renewal never under 30 s; a retry exactly 30 s |
| `renew-ack-deadline` | when `renew-due` fires — it bounds the attempt's mint, write and reply | `EVENT_FEED_RENEW_ACK_DEADLINE` (10s) |

The connector's reconnect backoff is deliberately **not** the §7 per-request formula: it is
full-jitter delay *selection* over the whole range (the §7 formula saturates its backoff
term at `MAX_BACKOFF_DELAY_MS` = 30s and adds jitter on top; this one draws uniformly from
`[0, min(60s, 1s × 2^(n−1)))` with no added term). The two govern different things — §7
governs attempts inside a seam call; this governs cycles between them. The same 60s cap
bounds `poll-retry`'s locally computed jitter draw; a server-directed `Retry-After` is
exempt from both caps, per §7.

**Composition (§6 "Composition is per-loop"): these two timers answer differently, and both
answers are in the table above.** `backoff` takes `Retry-After` as a **floor** —
`max(draw, retryAfter)` — so it wins only where it is the longer wait, and wins outright
above the 60s cap. `poll-retry` takes it as an **exact** wait, replacing the draw. Nothing
here is new behaviour; §6 supplies no default composition, so the connector states its own,
and it needs two rows because the two timers are not doing the same job. `backoff` spaces
whole reconnect cycles apart after repeated failure: a 1s header against a 50s draw waits
50s, because a server naming one second has said nothing about whether the condition that
failed the last several cycles has cleared, and the connector has no cheaper way to find
out than to keep the gap it selected. `poll-retry` paces the re-send of one throttled poll
against the same origin that just answered it, which is the §7 situation exactly, so it
gets the §7 answer. Both are still `Retry-After` honoured at a status that was going to be
retried anyway — only the composition differs.

**Saturate before exponentiating** — §7's overflow rule applies to both formulas: an
implementation MUST compare the failure index (n or k) against the cap-crossing exponent
before evaluating `2^(n−1)`/`2^(k−1)` (for base 1s and cap 60s, any index above 7 already
saturates the range at 60s). Evaluating the power first overflows fixed-width integers
after a long genuine outage (~64 consecutive failures), producing exactly the tight-loop
or crash failure §7's saturation rules exist to prevent.

**The renewal schedule is the Clock's one absolute comparison**, and it is why `now()` must
read wall time: a custom clock whose epoch is not wall time (one counting from boot) mistimes
every renewal, harmlessly but uselessly. Every other reading is a delta. `renew-due`'s target is the server's `stream_expires_at` less the lead, so its delay
is that instant minus `now()`. On the system clock that is wall time, and a host whose clock
is skewed renews early or late by the skew: early enough that the host has not yet replaced
its token draws `refused` on the attempt and on the retry, late enough that the lease
closed the socket first costs a reconnect, and either way the lease and the reconnect cycle
recover exactly as for a client that never renews. A test clock's reading is its virtual
time, which is how fixtures pin the schedule: a driver renders every deadline it serves as
an offset from its clock's reading at the instant it serves the frame.

**Virtual-advance algorithm (normative).** Every language's test clock must honor the same
semantics, so a tier-2 script means the same thing everywhere: *advancing virtual time
fires due timers in deadline order, re-evaluating after each fire; timers scheduled during
the advance whose deadlines land inside the window also fire; ties break by creation
order.* A harness may additionally fire a named timer without advancing the clock,
asserting its scheduled delay against a `{min, max}` envelope — that is how jitter is
asserted without a cross-language RNG seam. Each language's test clock passes a shared
semantics checklist (deadline order, creation-order tie-break) before its tier-2 results
count.

**The reentrant clause is normative for the algorithm and forbidden as a fixture
dependency.** It stays in the algorithm because a clock that ignored it would fire the
wrong set. But it is UNSCRIPTABLE wherever the connector runs concurrently with the
driver: whether a timer armed during the window lands inside it depends on when the
connector's goroutine, thread, or task got scheduled, which no fixture can pin. So **no
fixture may rely on it, and every driver MUST REJECT an `advance` whose window would fire
any timer**, naming `fireTimer` as the deterministic alternative.

The test is what would FIRE, decided from the clock's state before time moves — not what
gets ARMED. Arming happens on the connector's schedule, so a driver can only look for it
by waiting and then assuming nothing further is coming, which is a heuristic wearing a
MUST and passes a late arm in silence. Firing is one atomic read under the same lock the
advance selects under. The inversion is sound because a test clock releases that lock only
across a firing's aftermath — so an advance that fires nothing never wakes anything and
cannot cause an arm, leaving nothing to detect. It is stricter than an arming rule (a
firing that replaces nothing is rejected too) and that is the trade: a script wanting that
firing writes `fireTimer` and names the timer. The due-set read also needs a settled set
to read — an action's completion can precede the timer arms its transition causes — so
every `advance` must be the scenario's first step or immediately follow the two-step
rendezvous `expectState` then `expectTimers`, enforced at fixture load (an empty
rendezvous set is rejected with it — it orders nothing). Neither step alone settles: a
set match can coincide with a transient mid-surgery set (timer surgery spans clock
acquisitions), and an announcement can precede a tail arm. Together they do — the
announcement bounds the surgery, and any timer still unarmed at the announcement is
exactly what the exact-set match then waits for, both blocking under the watchdog so
wrong authorship fails loudly on every schedule where the stale pair no longer holds —
a pre-action pair can pass on the schedule where the action is not yet processed, so a
wrong script is at worst flaky, never stably green; the settled guarantee is for
correctly authored pairs. A transition that announces no state change, or only
rearms a timer of the same kind and count, is invisible to this rendezvous — a served
live frame's pump-side `staleness` rearm is the concrete case. Such a script overrides
`stalenessMs` large so no deadline, old or new, sits inside a window it advances (the
schema's own guidance, and what the suite's one advance does), or uses `fireTimer` for
the firing it actually wants. `conformance/event-feed/schema.json`'s
`$defs.advance` states both, and the driver obligation is enforced there.

Teardown discipline: disposing a connection attempt — deadline lapse, staleness, socket
death, terminal — cancels the frame pump, **cancels any in-flight seam call belonging to
the attempt** (a stalled poll must not delay the reconnect cycle or return into a
superseded attempt), closes the connection, and stops **all** of that
attempt's timers before the next state is entered. After a confirmation-deadline teardown,
the exact outstanding-timer set is `{backoff}`; after a terminal, it is `{}`. Exact-set
timer assertions are what make a leaked deadline timer, ghost watchdog, or duplicated
backoff a hard failure rather than a heuristic.

### Checkpoint Identity `[conformance]`

Checkpoint identity is `{origin, account_id, consumer_namespace, filter_key, lane}` — all
five, always (a custom store that keys by the first four collides an account lineage with
an inbox lineage under one namespace and filter set, and the two overwrite each other's
positions):

- Server positions are bound to `{account, filter set}` but carry **no consumer identity**;
  two independent consumers in one account would otherwise share a lineage and silently
  skip each other's work. `consumer_namespace` is therefore a required input whenever a
  store is configured (a configured store with an empty namespace fails construction with
  a `usage`-coded language-native error — Consumer Surface above).
- `origin` is included because the SDK supports configurable base URLs; a server-side
  cursor-domain key is not a safe client persistence key on its own. **Origin
  canonicalization:** lowercase scheme and host; omit the default port (`:443` for https,
  `:80` for http); no path, query, fragment, or trailing slash — canonical form exactly
  `scheme "://" host [":" nondefault-port]`. Hosts are used as configured after lowercasing
  (no IDN/punycode transformation).
- `filter_key = "srv2-" + <bare 16-lowercase-hex server digest>`. The **server wire format
  is the bare hex** — exactly what the 409 body's `position_digest`/`filters_digest` carry;
  the server never emits the `srv2-` prefix. It is the SDK-side checkpoint-lineage
  namespace only. `srv2` names the scheme version; any change to the canonicalization or
  algorithm ships as `srv3` with new vectors, and the namespace moves with it so an old
  lineage goes cold rather than resuming under a digest that no longer means the same
  filter set. (`srv1`, the pre-merge positional-array scheme, never shipped.)

**srv2 canonicalization (the published server contract; the SDK implements it as
published, not as a mirror of server internals):**

```
digest = lowercase_hex(SHA-256(UTF-8(canonical_json)))[0:16]   -- 16 hex chars = first 8 bytes
canonical_json = a JSON OBJECT keyed by dimension name, PRESENT dimensions only, keys
  sorted bytewise (actor_types, buckets, creators, exclude_performers, performers,
  reasons, types), compact: no whitespace anywhere, no trailing newline
  string dimensions (types, actor_types, reasons): a JSON array of the strings, deduped,
      sorted bytewise-ascending over their UTF-8 encodings
  id dimensions (buckets, creators, performers, exclude_performers): a JSON array of
      integers: base-10 coerced, deduped AFTER coercion ("1" and "01" are one id),
      numerically ascending, canonical integer rendering (no sign for positives, no
      leading zeros, no fraction, no exponent); the `self` literal is resolved to the
      effective actor's id BEFORE digesting and never appears in canonical JSON
  absent dimension ⇒ no member at all; empty filter set ⇒ the input is exactly {}
  string escaping: RFC 8259 minimal — only ", \, and control characters U+0000–U+001F;
  NO HTML escaping; no \uXXXX for non-control characters
```

Keying by name is what makes the scheme extension-stable: an absent dimension
contributes no bytes, so a filter dimension introduced later never moves the digest of
any filter set that does not use it.

The canonical bytes are hand-built (string builder plus a minimal escape helper) — no
language's default JSON emitter is load-bearing, because several HTML-escape by default.
**The algorithm is total over every client-validated input, and the SDK computes it for
any filter set that passes construction validation** — vocabulary membership is
deliberately NOT client-validated (the catalog is server-owned and grows), and the
checkpoint key must form before the first poll can answer. A syntactically valid but
uncataloged type therefore gets a well-defined `filter_key` and its `load` runs normally;
the first poll then draws the server's filter 400 (Terminal(`filter_invalid`)) and that
lineage simply never advances — harmless. The *server-side* srv2 domain is the cataloged
type strings, the actor-type strings `agent` and `person`, the six addressing reasons,
and integer ids: the server rejects unknown values with the filter 400 before computing
any digest, which is why bc3 publishes no quoted-string or non-ASCII vectors.

Published srv2 vectors (the conformance vector source, `conformance/event-feed-digest/`;
the doc calls them stable):

| Input | Canonical JSON | Digest |
|---|---|---|
| no filters | `{}` | `44136fa355b3678a` |
| `types=message.created` | `{"types":["message.created"]}` | `38b223c13c89dc89` |
| `types=todo.completed,message.created&buckets=2,1` | `{"buckets":[1,2],"types":["message.created","todo.completed"]}` | `90108e436c72bfd1` |
| `types=todo.completed,message.created&buckets=2,1&creators=9` | `{"buckets":[1,2],"creators":[9],"types":["message.created","todo.completed"]}` | `5d0b83594d8e5630` |
| `buckets=01` (also `buckets=1,01` — post-coercion dedup) | `{"buckets":[1]}` | `e545e11ffb55966a` |
| `buckets=1,...,100` (the cap boundary) | `{"buckets":[1,2,...,100]}` | `e2acd9c77b72cd99` |
| `performers=9` (also `performers=self` when the effective actor is person 9) | `{"performers":[9]}` | `97c45ef5d7ed59c2` |
| `exclude_performers=9` | `{"exclude_performers":[9]}` | `e52acfcd22b34d9e` |
| `actor_types=agent` | `{"actor_types":["agent"]}` | `cfcc84d9873823db` |
| `reasons=mentioned` (inbox) | `{"reasons":["mentioned"]}` | `a68353156f17c45a` |
| `reasons=mentioned,assigned&performers=9&types=comment.created` | `{"performers":[9],"reasons":["assigned","mentioned"],"types":["comment.created"]}` | `99b78eea305639b8` |

The one built-in store is a file store: a single JSON file keyed by the compact RFC 8259
JSON array of the identity strings — the four, e.g.
`["https://3.basecampapi.com","5951425","openclaw","srv2-9f2ab04e5c11d3a7"]`, with the
lane as a fifth element only when it is set (`…,"inbox"]`) — written
atomically (temp + rename, 0600), documented as single-process (a server-side advisory
checkpoint API is deliberately deferred until a multi-host connector needs a shared
cursor). No `delete` method exists: after a 409 the connector re-enters via `since=` and
the next page's `save` overwrites under the same key, and after a filter change the key
itself changed, so the old lineage simply goes cold.

Checkpoints only move forward; an access grant does not replay history behind them.
Inspecting a newly granted bucket's past activity is an explicit caller choice: rewind to
an older stored position, reset via `since=`, or (preferred for agents) fetch canonical
resources.

### Options and Per-Language Naming `[static]`

Following the §16 device-flow precedent (injectable clock, per-language option idiom), the
connector's options map per language as follows. Go uses functional options; TypeScript an
options object with optional fields; Python and Ruby keyword arguments (Ruby with
`DEFAULT_…` constants); Kotlin constructor parameters; Swift initializer parameters; Rust
`snake_case` builder methods. The Rust column is the naming contract only: the §23 connector is
deferred past the first Rust landing (Appendix F), and the `event-feed` feature that will carry it
ships off.

| Concern (default) | Go option | TS field | Python / Ruby kwarg | Kotlin / Swift parameter | Rust builder |
|---|---|---|---|---|---|
| Filters (none) | `WithFilters` | `filters?` | `filters` | `filters` | `filters` |
| Lane (account; also inbox — The Inbox Lane below) | `WithLane` | `lane?` | `lane` | `lane` | `lane` |
| Entry mode (resume: stored position if any, else present; also present / beginning / after(id) / at-position(token)) | `WithStart` | `start?` | `start` | `start` | `start` |
| Cable transport (default WebSocket impl) | `WithTransport` | `transport?` | `transport` | `transport` | `transport` |
| Clock (system monotonic) | `WithClock` | `clock?` | `clock` | `clock` | `clock` |
| Checkpoint store (none) | `WithCheckpointStore` | `checkpointStore?` | `checkpoint_store` | `checkpointStore` | `checkpoint_store` |
| Consumer namespace (required with a store) | `WithConsumerNamespace` | `consumerNamespace?` | `consumer_namespace` | `consumerNamespace` | `consumer_namespace` |
| Confirmation deadline (10s) | `WithConfirmationDeadline` | `confirmationDeadlineMs?` | `confirmation_deadline` | `confirmationDeadline` | `confirmation_deadline` |
| Repair interval (60s ± 20%) | `WithRepairInterval` | `repairIntervalMs?` | `repair_interval` | `repairInterval` | `repair_interval` |
| Dedupe capacity (10,000) | `WithDedupeCapacity` | `dedupeCapacity?` | `dedupe_capacity` | `dedupeCapacity` | `dedupe_capacity` |
| Live buffer capacity (10,000) | `WithLiveBufferCapacity` | `liveBufferCapacity?` | `live_buffer_capacity` | `liveBufferCapacity` | `live_buffer_capacity` |
| Signal handler (none ⇒ default-terminal) | `WithSignalHandler` | `signalHandler?` | `signal_handler` | `signalHandler` | `signal_handler` |
| Observer (none) | `WithObserver` | `observer?` | `observer` | `observer` | `observer` |

The two lifecycle methods take each language's native spelling of the same two acts: Go
`Close()` / `Wait()`, TypeScript `close()` / `wait()`, Python and Ruby `close` / `wait`,
Kotlin `close()` / `join()`, Swift `close()` / `wait()`. Where the language's streaming
idiom already exposes the run's completion — a Kotlin `Job`, a Swift `Task` — that handle
IS `wait()` and no second method is added; what must exist is a way to observe the run's
exit that is not `close()`.

The Observer is a struct of optional callbacks in the `httptrace.ClientTrace` style —
extensible without breaking implementers: `connecting(attempt, delay)`, `connected()`,
`confirmed()`, `disconnected(reason, error)`, `catch_up_started(cursor)`,
`page_delivered(count, position)`, `checkpoint(position)` (after that page's events were
accepted), `checkpoint_save_failed(error)`, `caught_up()`, `gap(epoch_after_id,
resume_url)`, `position_rejected(kind)`, `filter_conflict(position_digest, filters_digest)`
(a 409's two bare srv2 digests — the one the refused position was minted for and the one
the request's filters hashed to; a `filters_digest` that differs from the SDK's own
`Filters.digest()` for the same set means the local canonicalization has drifted from the
server's), `stale_connection(since_last_frame)`,
`buffer_overflow(dropped_count)`, and the in-band renewal's three:
`stream_deadline(expires_at)` (a welcome advertised the socket's deadline),
`renewed(expires_at)` (a renewal moved it), and `renew_failed(kind, retrying)` (one attempt
failed — `refused` | `no_reply` | `mint_failed` | `invalid_reply`, a closed vocabulary that
never carries the server's reason; `retrying` says whether another attempt is scheduled
against the same deadline). All are observability-only; none carries a disposition.

### Security Invariants `[static]`

- **Never log the ticket or the mint URL's query string** — the ticket rides in it, which
  makes the mint URL one of the credential-bearing values §9 "Credential-Bearing
  Values Are Never Rendered" names. A dial failure names the policy class it violated
  from a closed vocabulary, never any component of the URL, and never chains the
  transport's own error where a caller or runtime would render it. Poll and resume URLs
  are not credentials — polls authenticate with the bearer header — but they are
  server-chosen text arriving on a logging surface, so `gap(resume_url)` and
  `catch_up_started(cursor)` carry them reduced to their origin (a fixed placeholder for a
  cross-origin or unparsable one); the `FeedGap` signal hands the handler the resume URL
  whole, since its disposition is a decision about which URL to follow.
- **Never log the renew command.** It carries a freshly minted ticket — the same credential
  class as the mint URL's query string — so it is written to the socket and nowhere else:
  no error, observer argument or log line renders it, and a renewal failure is reported
  by kind alone.
- **Bound the inbound frame size** (`EVENT_FEED_MAX_FRAME_BYTES`, 1 MiB default) and
  bound/truncate any error rendering of frame contents (§9's `MAX_ERROR_MESSAGE_LENGTH`
  applies).
- **Require `wss://`** for the cable URL, with the §9 localhost/loopback carve-out and configured development hosts (§9 "Development Hosts").
- **Refuse mint-URL redirects** — a redirect on dial is a hard error, never followed.
- **Validate every continuation and resume URL** before following it — §8's same-origin
  algorithm plus downgrade rejection, terminal `invalid_continuation` on failure
  (Continuation and Resume URL Validation above). Authenticated poll requests never
  follow a cross-origin URL.

### Constants

The connector's constants live in Appendix A (the `EVENT_FEED_*` rows): handshake deadline
10s; confirmation deadline 10s; repair interval 60s ± 20% jitter per cycle; reconnect
backoff base 1s, ×2, cap 60s, full-jitter (the same cap bounds `poll-retry`'s jitter draw;
server-directed `Retry-After` is exempt from local caps per §7); server
heartbeat cadence 3s; staleness 7500ms; authorization-failure threshold 3; dedupe capacity
10,000 ids; live buffer capacity 10,000 events; maximum capacity 1,000,000 (the inclusive
ceiling both configurable capacities are validated against); ticket TTL ~120s (server-owned —
`expires_in` is never used for client-side scheduling; expiry is arbitrated by the server
and the connector always mints fresh); maximum inbound frame 1 MiB; in-band renewal lead
3 min, ± 30 s jitter, acknowledgement deadline 10 s, minimum interval (and retry delay)
30 s, two attempts per deadline.

### The Inbox Lane `[conformance]`

`GET /inbox.json` is the principal's **addressed items** — the low-noise "someone
addressed you" lane, its own resource rather than a filter over the account feed, served
to **agent principals only** (any other principal's polls answer `403`). The connector
consumes it with the same protocol as the account feed, selected by the lane option, and
everything in this section holds unless a row below says otherwise:

- **Identity is the addressing id.** An item is a first-class delivery: the same event can
  address the principal for several reasons, and each reason is its own item. The lane
  deduplicates by `addressing_id`, never by event id — the feed's rule would discard every
  reason but one — and the same key positions the reset cursor (`since` walks item ids
  there), names the ids in a `BufferOverflow` signal, and is what `Event.key()` returns.
  Every delivered event carries an `Addressing {addressing_id, reason, addressed_at}`;
  account-lane events carry none.

```
RECORD Addressing
  addressing_id : Integer   -- the item id: the lane's identity and its strict order
  reason        : String    -- mentioned | assigned | subscribed | watched | pinged | boosted
  addressed_at  : String    -- ISO 8601
END
```

- **Dimensions.** The inbox filters by `reasons`, narrowed by `types` and `buckets`, and
  nothing else: `creators`, `performers`, `exclude_performers` and `actor_types` are
  refused at construction on the inbox lane (a `usage` error), as `reasons` is on the
  account lane. Items are never self-addressed, so the lane needs no loop guard. The srv2
  digest is the same scheme with `reasons` as its own dimension; inbox positions are bound
  to the account, the principal and the filter set and are never interchangeable with feed
  positions, so the checkpoint identity carries the lane — `flat_key` gains a fifth element
  `"inbox"`, and the account lane's four-element key is unchanged. The principal is not a
  key component: the connector performs no wire I/O with which to learn who it is, so the
  consumer namespace carries that identity — two principals sharing one store need two
  namespaces, exactly as two consumers do — and the seam's `unauthorized` kind (below) is
  what a position minted for another principal draws.
- **The live subscription** is `EventsChannel` with `"inbox":true` — a JSON boolean, right
  after the channel key — plus `types`, `buckets` and `reasons` in that fixed order:
  `{"channel":"EventsChannel","inbox":true[,"types":"a,b"][,"buckets":"1,2"][,"reasons":"mentioned"]}`.
  An inbox subscription replaces the account streams for its connection rather than adding
  to them. Each live frame is one item in the poll shape — the four envelope keys around an
  event decoded to the poll row's contract (the nine keys both lanes carry required; the
  push-only transport fields accepted when present). A frame that is not an item is the
  invalid-frame class's decode shape, as on the account lane.
- **The poll envelope** is `{items, position, next}` — `items` in place of `events`, oldest
  first in strict item-id order; the `PollSource` seam is unchanged, and an inbox adapter
  (over the generated `PollInbox` operation) maps each item onto an `Event` with its
  `Addressing` set. `since=0` replays the earliest items still retained (30 days);
  `since=now` and `position=` behave as on the feed.
- **410 is the retention window**, not the epoch: the position fell behind the retained
  backlog, and `resume` re-enters at `since=0`, the earliest retained item — exactly-once
  continuation for a stale position that has seen none of it. Same `FeedGap` signal, same
  handler contract, same position-resume class as the feed's 410 (Entry Boundary); the
  default terminal's message names the retention window rather than the epoch.
- **403** for a non-agent principal is the seam's `unauthorized` kind and rides the shared
  authorization counter to Terminal(`authorization_failed`): a person's token on the inbox
  lane is a configuration error the connector cannot distinguish from a revoked one on the
  wire, and three cycles surface it.
- **Brakes.** Agent-to-agent delivery on the inbox carries server-side brakes the
  connector neither sees nor compensates for — a per-account delivery budget, a circuit
  breaker on runs of agent-performed deliveries, an operator kill switch. A braked event is
  counted, not delivered; a quiet inbox under a burst is that, not a connector fault.

Required tier-2 coverage: the subscription spelling and the `items` envelope, delivery of
two items over one event with a repeated addressing id suppressed across the poll and live
lanes, and the accepted retention 410 followed as a position-resume entry (fixtures 32/33).

### Verification

Verification is three tiers with disjoint responsibilities:

| Tier | What it proves | Where it lives |
|---|---|---|
| 1 — poll-lane wire behavior | request/response contract of the generated `PollEvents` as ordinary operation-dispatch cases | `conformance/tests/` — deferred to the generated layer's landing |
| 2 — connector protocol scenarios | the cross-lane state machine, frame-level cable behavior, mint/connect/poll interleave, virtual time | `conformance/event-feed/` fixture family + per-SDK native scenario drivers |
| 3 — per-language internals | what data fixtures cannot express: LRU bounds, jitter formula, single-flight under real concurrency, real transport adapter contract, test-clock semantics | per-SDK unit/integration tests against the seams |

The tier-2 family has its own schema and README; scenarios are strictly-ordered interleaved
scripts (an unexpected mint, poll, connect, or outbound frame fails the scenario), with
time consumed through the Clock seam per the virtual-advance algorithm above. Four
acceptance behaviors are cross-language contracts: **(a)** fresh-ticket reconnect — after a
severed socket past the ticket TTL, the reconnect presents a newly minted ticket URL;
**(b)** confirmation gating — zero deliveries, zero polls, zero saves before
`confirm_subscription`; **(c)** deadline teardown — the disposed attempt leaves exactly
`{backoff}` outstanding; **(d)** terminal rejection — the connector closes the open socket,
zero reconnect attempts, no armed retry timer survives. Handler-invocation records and the
present-class-entry fixtures pin the Entry Boundary and Semantic Signals contracts;
mint/connect/poll counts in fixtures count seam calls per Seam-Call Semantics. The
fixture-by-fixture inventory lives in the family's own README — following the
oauth/oauth-token precedent, parallel fixture families are documented at their consuming
section and directory, not in §19's operation-dispatch category table or Appendix D.
Per-SDK scenario-lane divergences (Swift's fake-transport lane, Kotlin's jvmTest-only
consumption) are recorded in Appendix F with their compensating tier-3 tests.

---

## §24. Server-Provided Links

### What This Is

Basecamp hands out URLs for acting on a resource: a recording's `bookmark_url`,
a notification's `unread_url`, a to-do's `completion_url`. Native apps drive
many actions through them rather than through ids — some (`bookmark_url`,
`unread_url`) carry an opaque signed id (`readable_sgid`) a client has no other
way to address. An SDK that accepted only ids left those apps hand-writing the
requests. This section makes them first-class: a link is a typed value on the
model, and each kind of link has a closed set of generated methods that send
one operation's method, body and response contract to it.

Mapping an arbitrary Basecamp URL (a deep link, an `app_url`) to the resource it
names is §25's resolver, not this section. It answers a different question (what
is this URL?) than a link does (what can I do with it?), and never sends the URL.

### Model `[static]`

Two traits in `spec/basecamp-traits.smithy`, over one closed enum `LinkKind`:

- `@basecampLink(kind)` on a string member marks it as a link of that kind
  (`x-basecamp-link`).
- `@basecampLinkAction(kind, pathSuffix)` on an operation says the operation
  can be executed against a link of that kind (`x-basecamp-link-action`).

`scripts/check-links.rb` (run by `make check`) holds the invariants: every kind
a member carries has at least one action and every action's kind is carried by
some member; at most one operation per (kind, HTTP method), so a kind's methods
are a closed set; every operation of a kind declares the same `pathSuffix`;
and an action operation takes no `@httpHeader` input and no required
`@httpQuery`, because the link is the whole request target. An optional
`@httpQuery` (`GetSubscription`'s `page`) is the id-addressed method's alone:
the link sibling leaves it out.

| Kind | Members | Methods → operation | Path suffix | Opaque |
|------|---------|---------------------|-------------|--------|
| `Bookmark` | every `bookmark_url` | GET → `GetBookmark`, PUT → `BookmarkReadable`, DELETE → `DeleteBookmark` | `my/bookmarks/*` | yes (sgid) |
| `Unread` | `Notification.unread_url` | POST → `MarkReadableUnread`, DELETE → `MarkReadableRead` | `my/unreads/*` | yes (sgid) |
| `BubbleUp` | `Recording`, `Todolist`, `SearchResult`, `Notification` `bubble_up_url` | POST → `CreateBubbleUp` (`at`), DELETE → `DeleteBubbleUp` | `bubble_up` | no |
| `Star` | `Project`, `Folder`, `FolderWithProjects` `star_url` | POST → `StarBucket`, DELETE → `UnstarBucket` | `stars` | no |
| `Subscription` | every `subscription_url`, `Subscription.url` | GET → `GetSubscription`, POST → `Subscribe`, PUT → `UpdateSubscription`, DELETE → `Unsubscribe` | `subscription` | no |
| `TodoCompletion` | `Todo.completion_url` | POST → `CompleteTodo`, DELETE → `UncompleteTodo` | `todos/*/completion` | no |
| `SubtaskCompletion` | `Subtask.completion_url` | POST → `CompleteSubtask`, DELETE → `UncompleteSubtask` | `subtasks/*/completion` | no |

Inventory, verified against bc3 `8355de35dab4` (jbuilders under
`app/views/api/**` and `app/views/my/**`, routes in `config/routes.rb`):

- `bookmark_url` is `my_bookmark_url(readable_sgid)` everywhere; the route is
  `My::BookmarksController` `show` (`{bookmarked}`), `update` (204) and
  `destroy` (204), the same contract as the recording-scoped
  `Recordings::BookmarksController` that `GetBookmark`/`DeleteBookmark` model.
  There is no POST: `BookmarkReadable` is the PUT.
- `unread_url` is `my_unread_url(reading)` (`Reading#to_param` is the readable
  sgid) → `My::Readings::UnreadsController` `create`/`destroy`, both `head :ok`.
- `bubble_up_url` is `bucket_recording_bubble_up_url` on recordings and
  `my_reading_bubble_up_url` on readings: two controllers, one contract (POST
  with `at` → 204, DELETE → 204), so one kind.
- `star_url` is `bucket_stars_url` → `Buckets::StarsController` (204 both ways;
  403 when the account cannot pin projects).
- `subscription_url` is `bucket_recording_subscription_url` →
  `Recordings::SubscriptionsController`, the controller the id-addressed
  subscription operations reach.
- `completion_url` is split by target: a to-do's reaches
  `Todos::CompletionsController`, a step's `Subtasks::CompletionsController`.
  Two kinds rather than one, so a step's link never runs under a to-do
  operation's name in hooks. `Card.completion_url` and
  `UpcomingAssignable.completion_url` stay untyped: see Known Gaps.

Links not modeled here — collection links (`comments_url`, `todos_url`, …),
`memory_url`, `app_url`, `external_url` (a link announcement's address, usually
outside Basecamp), `download_url` (§14), `status_url` — either name a read the
id-addressed operations already cover, a web page, or a flow with its own
section. A new kind is a spec change: a `LinkKind` value, the members, the
action operations.

### Link Values `[static]`

Each kind has a typed link value, named `<Kind>Link` (`BookmarkLink`,
`SubscriptionLink`, …), holding the URL string exactly as received. A link of
one kind is not accepted where another kind is expected, without an explicit
conversion. Per language:

| SDK | Link value | On the model |
|-----|------------|--------------|
| TypeScript | branded `string` (`string & { [linkKind]: "Bookmark" }`) | the member's type is the branded type; it still reads as a string |
| Go | `type BookmarkLink string` | the struct field keeps its `string`; a method `BookmarkLink()` returns the typed value |
| Ruby | `Basecamp::Links::BookmarkLink` (frozen, `#to_s`) | hashes are unchanged; link methods take the value or a string, and §24 validation decides |
| Python | `NewType("BookmarkLink", str)` | the `TypedDict` member is annotated with the new type |
| Kotlin | `@JvmInline value class BookmarkLink(val url: String)` | the `String` property stays; a `bookmarkLink` property returns the typed value |
| Swift | `struct BookmarkLink: Hashable, Sendable, Codable { let url: String }`, encoded as the bare string | the `String` property stays; a `bookmarkLink` computed property returns the typed value |
| Rust | `pub struct BookmarkLink(String)` | the `String` field stays; a `bookmark_link()` method returns the typed value |

Where the accessor sits beside the string member (Go, Kotlin, Swift, Rust) it is
optional exactly when the member is (`Option` or `?` for an optional member; Go,
which has no optional value, returns the empty link, which every sibling
refuses), the plain value for a required one (`Ping.bookmark_url`,
`Subscription.url`, …). Accessors are named after the kind, not the member, so
`Subscription.url` reads as `subscriptionLink`.

The string member is kept wherever the language can hold both, so no existing
read breaks. Every link value can also be constructed from a string a caller
persisted: storing a link and acting on it later is the point.

### Link Siblings `[conformance]`

Every operation with `x-basecamp-link-action` gets a **link sibling** in all
seven SDKs, named after its id-addressed method with `ByLink` appended in the
language's idiom (`getBookmarkByLink` / `get_bookmark_by_link` /
`GetByLink`), the convention §8's page siblings use with `Page`. A generator
refuses a sibling whose name collides with another method of the service.

The sibling takes the kind's link value in place of every path parameter, the
account id included, plus the operation's body members exactly as the
id-addressed method takes them, and returns what it returns.

```
FUNCTION executeLink(operation, link, body?) → Response
  1. url ← validateLink(link, operation.kind, operation.pathSuffix)   -- below; ⊥ before anything is sent
  2. Send operation.method to url verbatim (its path as written, nothing added),
     with the operation's body, through the operation's ordinary request path:
     the same authentication, headers, request hooks, retry policy (§7, keyed
     by the operation's id), error mapping and response decoding. Operation
     hooks fire with OperationInfo naming the operation (service, operation,
     resource type, mutation flag) as its id-addressed method does; its
     project and resource ids are absent, because a link carries none the SDK
     reads (see "Why the link is sent, not parsed").
  3. → the operation's response.
END
```

**Why the link is sent, not parsed.** The alternative is to parse ids out of the
URL and call the id-addressed operation. That re-introduces exactly the URL
matching the links exist to retire, couples every SDK to bc3's route layout,
and has nothing to parse for the opaque kinds: a bookmark's sgid addresses a
route that takes no id. Sending the URL keeps the server the authority on
where the action lives.

**Why there is no generic follow.** A `follow(url, method, body)` would type
nothing: any method on any URL, the response undecoded. The kind fixes the
method set, the operation fixes the body and the response, so a method the
server does not offer on a link cannot be written.

### Link Validation `[conformance]`

```
FUNCTION validateLink(link, kind, pathSuffix) → URL
  1. Judge the string as written, before any parser repairs it. If it holds
     a character at or below U+0020 (space and every control, leading and
     trailing ones included), U+007F, a non-ASCII character, a `\` before
     the path, or a `%` not followed by two hex digits → ⊥ usage. Then parse
     link as a URL. If it does not parse, is not absolute (no scheme or no
     host), names a port that is not plain decimal digits, or carries
     userinfo, a query or a fragment (an empty `@`, `?` or `#` counts)
     → ⊥ BasecampError(code: "usage"). No link bc3 writes has any of these,
     and parsers disagree on all of them: one trims a space, encodes a tab,
     reads `\` as `/` or `:+443` as 443, where another refuses. Refusing
     them means the request target is exactly the path as written, which
     every HTTP stack sends as given.
  2. If not isSameOrigin(link, config.base_url), and link's origin, read from
     the string by §25 step 1b, is not in
     acceptedOrigins(config.base_url, config.web_origins) (§25)
     → ⊥ BasecampError(code: "usage"). Origins compare as URLs do (scheme
     and host in any letter case, a default port written or not).
  3. Whichever origin link is on, the request goes to config.base_url's
     origin as configured, with link's path as written (the §14 download
     rewrite, narrowed to this client's own Basecamp).
  4. Split the path (as written, before any percent-decoding) on `/`. If any
     segment after the leading one is empty; is `.` or `..` in any letter case
     or percent-encoding (`%2e`, `.%2E`, `%2E%2E`, …); or contains a literal
     `\` or `%5C` in either case → ⊥ usage. A client, proxy or server that
     normalises or decodes before routing could otherwise carry the request
     into another account's path after step 5 has passed.
  5. If the first segment is not the client's account id → ⊥ usage.
  6. Match pathSuffix's segments against the trailing segments AFTER the account
     segment (the account segment never takes part). The last segment matches
     with or without one `.json` extension, judged after removing it; `*`
     matches exactly one segment, which once that extension is gone is neither
     empty nor `.json` (so `.json` and `.json.json` alone match nothing).
     An encoded slash (`%2F`, either case) is allowed only inside a `*`
     that is pathSuffix's LAST segment — the sgid of `my/bookmarks/*` and
     `my/unreads/*`: a readable's sgid is standard Base64, Rails' URL helpers
     write its `/` as `%2F` inside that one segment, and Rails routes on
     the raw path, so it stays one segment on both ends. Even there, no part
     between encoded slashes may be empty, `.` or `..` (Base64 has no
     `.`), so a hop that decodes `%2F` cannot walk out of the account.
     Anywhere else (the account segment, a segment before the suffix, a
     literal suffix segment, a mid-suffix `*` such as a to-do id) → ⊥ usage.
     Fewer segments than the suffix, or any mismatch → ⊥ usage.
  7. → step 3's URL.
END
```

A refusal's message may name the rule a link broke and the link's origin and
path, never its userinfo, query or fragment: a signed URL handed to the wrong
link method must not put its signature in a log (§9).

All checks run before any request and before the operation's hooks, like a
generated method's other client-side validation.

Steps 3–6 go further than §8's continuation check, which checks the origin and
that the path is the one the call would build, and the difference is the method. A continuation is only ever a GET; a link
can carry PUT, POST and DELETE as well. The realistic failure is an accident, not an
attacker — the server writing the links is trusted. A multi-identity app that
hands account A's link to identity B's client would otherwise write into
account A with B's credential wherever B can reach it; step 5 stops exactly
that. A link decoded from the wrong field, or stored and read back under the
wrong kind, would otherwise carry its operation's method to an unrelated
resource on the same origin; step 6 backs up the type-level kind where the
language cannot (Ruby, and any string a caller converts). The cost is that a
route change in bc3 makes the SDK refuse a valid link until the spec follows;
a route change is a spec change anyway, and the refusal is a clear `usage`
error, not a silent misdirection.

Step 2 accepts more than the base URL's origin because bc3 writes some links on
its web host: `api/messages/show.json.jbuilder` renders `bookmark_url` and
`subscription_url` with `api_app_url_options`, so in production `GetMessage`
answers them on `app.basecamp.com`, or on the older `3.basecamp.com`, without
`.json` (registered in `spec/api-gaps/`). The same path is served on the API
host, which is what §14 already relies on for downloads.

**What the origin check is for.** Not for keeping the credential in: step 3 sends
every link to the configured origin whatever step 2 let through, so no origin
that is accepted, listed or forged ever receives a request. It catches an honest
mistake, a link from another environment or another site. Two environments can
hold the same account and recording ids, and a path alone can't say which was
meant, so a staging link acted on by a production client could write to an
unrelated recording. Accepting another origin therefore says only that it is the same Basecamp as
`base_url`.

### Web Origins `[conformance]`

Production needs no configuration: §25's origin family says which hosts are one
Basecamp. Every other pairing is the app's to state, because no rule derives a
web host from an API host and this document publishes no staging or beta host.
A client takes a list of **web origins**, `config.web_origins`: Go
`WithWebOrigins(...)`, TypeScript and Kotlin `webOrigins`, Ruby and Python
`web_origins`, Rust `ClientBuilder::web_origins`, Swift
`BasecampConfig(webOrigins:)`.

- **Opt-in, code only.** Empty by default, and never read from an environment
  variable or a config file.
- **Exact origins.** Each entry passes §25 `acceptedOrigins` step 3: a scheme and
  an authority with no path, matched exactly, port included. No wildcard and no
  subdomain rule. A malformed entry fails construction with `usage`, as a
  malformed development host does (§9).
- **Accepted, never contacted.** It widens which links step 2 takes and which URLs
  §25 resolves, and nothing else: pagination links, redirects, downloads and the
  credential's origin guards do not read it.
- **Development hosts (§9).** An `http` entry is accepted only for localhost or a
  host listed in `development_http_hosts`. A local Basecamp reached over a LAN
  name lists its API host there, and its web host in both. Being a development
  host does not make a host a web origin.
- **Checking an entry first.** As for development hosts (§9), each SDK exposes
  the check its constructor applies to an entry: Go `CheckWebOrigin(origin,
  developmentHTTPHosts...)`, TypeScript `webOriginRefusal(origin,
  developmentHttpHosts)`, Ruby `Basecamp::Config.web_origin_refusal(origin,
  development_http_hosts:)`, Python `Config.web_origin_refusal(origin,
  development_http_hosts)`, Rust `web_origin_refusal(origin,
  development_http_hosts)`, Swift
  `BasecampConfig.refusal(webOrigin:developmentHosts:)`, Kotlin
  `BasecampConfig.webOriginRefusal(origin, developmentHttpHosts)`. The
  development hosts are optional, and only those the development-host check
  accepts count, compared without case, so an app may pass its unfiltered
  candidates and get the answer for the configuration it will build once it
  drops the refused ones. The constructor fails on an entry exactly when this
  check, given the configuration's development hosts, refuses it.

Conformance cases in `links.json` (tag `web-origins`) pin that a link on a listed
origin is sent to the base URL's origin, that a subdomain of a listed origin is
refused, and that a listed origin excuses a link from no other check.

### Known Gaps (informational)

- `Card.completion_url` is built with `completion_bucket_todo_url`, whose
  controller looks the id up among to-dos only, so the link cannot complete a
  card. It stays an untyped string until bc3 emits a working URL.
- `UpcomingAssignable.completion_url` is a to-do's or a step's completion
  depending on the item's `type`; one member cannot carry two kinds, so it
  stays untyped.
- The five operations added for this section (`BookmarkReadable`,
  `MarkReadableUnread`, `MarkReadableRead`, `StarBucket`, `UnstarBucket`) are
  served by bc3 but not documented in `doc/api`.

---

## §25. URL Resolution

### What This Is

Native apps get Basecamp URLs they did not ask for: a tapped deep link, a push
notification's target, an `app_url` in a response, a URL pasted into a message.
For years each app matched them with hand-written patterns, which broke whenever a
route moved and never agreed with each other. The resolver answers one question,
**which modeled read does this URL address?**, offline and without guessing: either
a typed resource reference (the kind, the read's ids, and the generated operation)
or a typed reason it addresses nothing the SDK can read.

It is a different question from §24's. A link says what can be *done* with a URL
the server handed out for that purpose, and is sent verbatim. A resolved URL is
never sent: the caller reads the resource through the named generated operation,
with the ids the resolver returns.

A `Resource` result is the *modeled address* the URL spells, not a promise about
what bc3 will serve there. bc3 redirects some addresses (a recurring entry's bare
path to an occurrence, a Ping's `chats/{id}` to `circles/{id}`), and the record
may since have been moved, trashed or never existed; the generated read is what
finds out.

### Model `[static]`

The routing knowledge lives in the spec, once. A read operation a URL can address
carries `@basecampResourceRoute(kind, paths)` (`spec/basecamp-traits.smithy`,
projected as `x-basecamp-resource-route`):

- `kind` names the resource (`Todo`, `CampfireLine`). Kinds are unique: one
  kind, one read operation. The kind is named for what the read returns:
  `GetTodolistOrGroup`'s kind is `TodolistOrGroup`, because bc3 spells a list
  and a group the same way.
- `paths` lists further URL paths that address it, relative to the account
  segment, in `@http` label syntax: `buckets/{bucketId}/todos/{todoId}`. The
  operation's own `@http` URI, account segment and `.json` removed, always
  addresses it and is not repeated.
- `queryFilters`, true where a query on the URL may change what the read
  returns: an account page or a listing (below), whose collection or report
  the page's query filters or pages. The table carries it as `query_filters`;
  "Unapplied queries" below is what it decides.

A label in a path is one of the operation's own path labels (other than
`accountId`) or the reserved `{bucketId}`, the project the URL is scoped by
(where the operation itself takes `bucketId`, as `GetChatbot` does, it is
both). Every one of the operation's labels appears in every path, so a match
always yields everything the read needs. Two labels may share one segment around a
literal `@` (`buckets/{bucketId}/chats/{campfireId}@{lineId}`, the web app's
"around this line" page, which is a line's `app_url`; a Ping line's
`circles/{bucketId}@{recordingId}` resolves as a `Recording`, because no line
read takes a line without its chat and bc3 documents `GetRecording` for Ping
lines).

`scripts/generate-resource-routes` derives `spec/resource-routes.json` from
`openapi.json` as part of `make generate`: every kind, its operation, its labels
in `@http` order with their types, and its paths, plus the origin families
below. That file is the roster; this section does not restate it. Every SDK
carries it as source, so none reads JSON at runtime:

| SDK | Copy | Emitted by | Held to the table by |
|-----|------|------------|----------------------|
| Go | `go/pkg/basecamp/resource_routes_gen.go` | `scripts/generate-resource-routes` | byte-for-byte regeneration |
| TypeScript | `typescript/src/generated/resource-routes.ts` (also the kind union and each kind's typed params) | `scripts/generate-resource-routes` | byte-for-byte regeneration |
| Ruby | `ruby/lib/basecamp/generated/resource_routes.rb` (also each kind's symbol and each label's keyword) | `scripts/generate-resource-routes` | byte-for-byte regeneration |
| Python | `python/src/basecamp/generated/resource_routes.py` (also each label's keyword) | `scripts/generate-resource-routes` | byte-for-byte regeneration |
| Kotlin | `kotlin/sdk/src/commonMain/kotlin/com/basecamp/sdk/ResourceRoutes.kt` | `scripts/generate-resource-routes` | byte-for-byte regeneration |
| Rust | `rust/basecamp-sdk/src/resource_routes_gen.rs` | `scripts/generate-resource-routes` | byte-for-byte regeneration |
| Swift | `swift/Sources/Basecamp/Generated/ResourceRoutes.swift` (also `ResourceAddress`, one case per kind) | the Swift generator (`make swift-generate`), from `spec/resource-routes.json` | the FNV-1a 64 fingerprint of the table's bytes in its header; `swift-check-drift` holds the rest of the file to the generator |

One invocation, `make resource-routes` (no arguments), writes the table and
every copy but Swift's, which `make generate` emits next; `--out-dir DIR`
writes the same tree under `DIR` instead.
`resource-routes-check` regenerates into scratch that way and compares every
file it wrote with the same path under the root it checks (the checkout, or a
scratch root its self-test builds to make one copy stale at a time), so a copy
added to the generator is checked with nothing else to edit. Swift's copy is
the Generated tree's like the rest of the Swift generator's output; the gate
runs without a Swift toolchain, so it reads only the fingerprint, and
`swift-check-drift` holds the rest of that file to the Swift generator. The matching
algorithm below is the only hand-written part. `scripts/check-resource-routes.rb` (run by
`make check`) holds the invariants:

- the artifact matches regeneration from `openapi.json`;
- every trait sits on a GET with no request body whose only required input is
  its path labels; kinds are unique; every path's labels are exactly the operation's
  labels, plus optional `{bucketId}`, in the operation's order (bc3's routes
  name no label, so order is what binds a documented position to a name);
  every label is an integer id or an ISO 8601 date (today only
  `GetScheduleEntryOccurrence`'s `date`);
- no two paths, of one kind or two, can match the same URL path under the matching
  rules below, so match order never matters;
- every path, an operation's own included, is a GET route bc3 documents
  (`spec/bc3-routes.json`, a label read as `:id`) or is listed in
  `spec/resource-route-allowlist.yml` with the `config/routes.rb` draw that
  serves it and the bc3 revision that was read. A `bc3-route-parity` waiver is
  not evidence: an operation's own path that parity waives needs a documented
  route or an allowlisted draw like any other.

Where the paths come from (bc3 `config/routes.rb`, the `route` methods of
`app/models/**`, and the response examples in `doc/api/sections`): an `app_url`
is usually `readable_url`/`recordable_url`, which spells a recording
`buckets/:bucket_id/<plural>/:id` unless its recordable overrides `route`
(Campfire lines, gauge needles, timesheet entries, hill versions, …); the flat
paths the spec's operations use are bc3's "canonical unscoped routes" to the same
controllers; and most `url`s bc3 renders in API responses are still the
bucket-scoped spelling with `.json`.

### Result `[conformance]`

```
UNION ResolvedUrl
  Resource(kind, operation, account_id, bucket_id?, params, anchor?, has_unapplied_query)
      kind        : ResourceKind     -- generated closed enum, one value per kind
      operation   : String           -- the operation id, e.g. "GetTodo"
      account_id  : String           -- as bc3 writes it in a path: decimal, zero-padded to 7 digits
      bucket_id   : Int?             -- from {bucketId}; absent otherwise (a Project's id is its projectId param)
      params      : ordered (label → Int | Date)  -- the operation's labels other than
                                                    -- accountId, in @http order
      anchor      : Int?             -- an unverified focus id from "#__recording_<id>"
      has_unapplied_query : Bool     -- the URL's query may have filtered the read, and was not applied
  OtherAccount(account_id)           -- an address in an account other than this client's
  Unrecognized(account_id?)          -- this client's Basecamp, but no modeled read
  Foreign                            -- not one of this client's Basecamp origins
  Invalid                            -- not a URL the resolver will read (step 1)
END
```

`Int` is an id from 1 to 2^53 − 1 in every SDK. Basecamp's ids are far below
that; the bound is the largest every SDK's generated reads take without rounding
(TypeScript's take `number`, §10), so all seven return one result for one URL,
and a larger id is `Unrecognized`, never rounded. `Date` is a calendar date,
written ISO 8601 `YYYY-MM-DD` wherever the SDK holds it as a string, which is the
`date` `GetScheduleEntryOccurrence` takes. `params` keeps the operation's
label names (`todoId`, `campfireId`) so a caller passes them straight to the
generated method; where that method takes them under another spelling, the SDK
also gives them in it, emitted with the table (Ruby's `params` are keyed by
its keywords, `todo_id:`; Python's `ResourceRef.kwargs`). An occurrence's
identity is the pair `(entryId, date)`.

`anchor` is the recording a page was opened scrolled to. bc3 writes a comment's,
a step's, a client or inbox reply's and an approval response's `app_url` as its
parent's page with `#__recording_<id>` (a hill chart progress update's goes on
its to-do set's versions page, `HillChartVersions`; as bc3 writes it, that
anchor is the `versionId` `GetHillChartVersion` takes beside the page's
`todosetId`). The anchored recording's kind is not
knowable from the URL, and nothing checks that it exists or belongs to the page:
it is a focus id, not a reference, and the resolver names no operation for it. A
caller that needs it reads it with `GetRecording`. Any other fragment
(`#__event_<id>` on a completion, a heading) is ignored, not refused.

A browser's "copy link to highlight" appends a fragment directive to the
fragment: `#__recording_3:~:text=Thanks`. The directive starts at the first
`:~:`, is not part of the fragment the page sees (the browser strips it before
scrolling, [URL Fragment Text Directives](https://wicg.github.io/scroll-to-text-fragment/)), and
names text, not a recording, so the anchor is read from what comes before it
and the rest is ignored. Nothing else is cut: `#__recording_3x` and
`#__recording_3:text=…` hold no anchor, because what follows the digits is not
a directive and the resolver does not guess where an id ends.

### Resolution Algorithm `[conformance]`

```
FUNCTION resolveUrl(url, origins?) → ResolvedUrl
  0. accepted ← acceptedOrigins(config.base_url, config.web_origins ∪ origins),
     which may throw for a bad `origins` before url is read at all.
  1. Read the string as written; no URL parser repairs or decodes it.
     a. If it holds a character at or below U+0020, U+007F, a non-ASCII
        character, or a `\` → Invalid.
     b. It must begin with `https://` or `http://` (scheme in any case).
        Split the rest at the first `/`, `?` or `#`: before is the authority,
        after is the remainder. The authority is a host, optionally `:` and a
        port: the host one or more dot-separated labels of ASCII letters, digits
        and `-` (no label empty, none starting or ending with `-`), the port 1 to
        5 ASCII digits from 1 to 65535. Anything else (empty, `@`, `%`, `[`,
        a second `:`) → Invalid.
     c. Split the remainder at the first `#` (fragment after it), then at the
        first `?` (query after it, read only by step 8). What is left is the path, which is
        empty or starts with `/`. Any `%` in the path not followed by two hex
        digits → Invalid.
  2. origin ← (lowercased scheme, lowercased host, port or the scheme's default).
     If origin is not in accepted → Foreign.
  3. If the path is empty or `/` → Unrecognized(⊥). Drop one trailing `/`.
     Split on `/` after the leading one. If any segment is empty, is `.` or `..`
     in any letter case or percent-encoding, or contains `%2F` or `%5C` in
     either case → Invalid.
  4. The first segment is the account slug, as bc3's `AccountSlug` reads it: seven
     or more ASCII digits. If it is not → Unrecognized(⊥). If its decimal value
     is zero → Unrecognized(⊥). account_id ← that value zero-padded to seven
     digits, the slug bc3 writes for it (`AccountSlug`'s `%07d`: `0001234`
     stays `0001234`, `007654321` is `7654321`), so a client built from it
     addresses the same account. If its value ≠ config.account_id's, compared as
     decimal values → OtherAccount(account_id).
  5. If the last segment ends in `.json`, remove that once and remember it.
  6. Match the remaining segments against every path in the table:
     - a literal segment matches itself exactly, letter case included;
     - `{label}` matches a whole segment; `{a}@{b}` matches a segment holding
       exactly one `@`, each side matched as a label;
     - an integer label matches ASCII digits with no leading zero naming 1 to
       2^53 − 1;
     - the `date` label matches `YYYYMMDD` (what bc3 writes) or `YYYY-MM-DD`
       (what `Date.parse` also reads) naming a real date in the proleptic
       Gregorian calendar, years 0001 to 9999, and yields it as `YYYY-MM-DD`;
     - a path with an `@` segment matches only without `.json`: bc3 serves
       `chats/:id@:line.json` as the Campfire, not the line, and nothing writes
       that spelling, so it is `Unrecognized`.
     No path matches → Unrecognized(account_id). The table is unambiguous, so at
     most one does.
  7. focus ← the fragment up to its first `:~:` (the fragment directive), or the
     whole fragment when it has none. anchor ← the id when focus is exactly
     `__recording_` followed by an integer label's digits; otherwise absent.
  8. has_unapplied_query ← the query is not empty and the kind's query_filters
     is true.
     → Resource(kind, operation, account_id, bucket_id, params, anchor,
                has_unapplied_query).
END

FUNCTION acceptedOrigins(base_url, origins) → Set<Origin>
  1. S ← { origin(base_url) }.
  2. For each origin family in spec/resource-routes.json that contains origin(base_url)
     exactly (scheme, host and port), add every origin of the family.
  3. For each of `origins`: it must be exactly a scheme, `://` and an
     authority as in step 1b, with no path (a lone trailing `/` is allowed), and
     pass the same scheme rule as config.base_url (§9: HTTPS, or a localhost or
     configured development host); add it. An origin that fails →
     ⊥ BasecampError(code: "usage") before anything is resolved: `origins` is
     the program's own configuration, not data.
  4. → S
END
```

The query never chooses the address: web links carry tracking and view
parameters, and no address in the table is chosen by one. A view parameter can change what a page shows
around the address (`chats/1@2?before_recording_id=3` opens the Campfire at
another window) but not the address, which is what the result names.
bc3 reads an account slug only as seven or more digits, and pads a smaller id to
seven when it writes one, so the resolver returns the padded form: a client for
such an account must be built with it, since a path of `/1234/` reaches no
account.

The host grammar of step 1b admits names and dotted IPv4 literals; an IPv6
literal (`http://[::1]:3000`) is `Invalid`, so a base URL on one contributes
no origin and its client resolves only URLs on `config.web_origins` and the caller's
`origins`. A config.account_id that is not a decimal number equals no slug, so for
such a client every account path is `OtherAccount`.

The one origin family today is production during bc3's domain migration
(`lib/bc3.rb` `DUAL_DOMAIN_API_HOSTS` and `APP_DOMAINS`): `https://3.basecampapi.com`,
`https://api.basecamp.com`, `https://3.basecamp.com`, `https://app.basecamp.com`.
A client configured for any of them accepts URLs on all four. No rule derives an
app host from an API host: an app that talks to staging, beta or a local bc3
lists its web origins in the client's configuration (§24 "Web Origins"), or passes
them as `origins` to a call. §24 accepts a link on this same set of origins.

**Why results, not errors.** §24 refuses a bad link with `usage`, because a link
handed to the wrong method is a programming error. A URL handed to the resolver is
data from outside the program, and "not ours" is an ordinary answer, so every
outcome is a value; only a malformed `origins` argument throws. The resolver
sends nothing, reads nothing and calls no hook.

**Why other accounts are not resolved.** A multi-account app routes a URL for
account B to B's client. `OtherAccount` gives it B's id to do that; resolving the
resource against A's client would invite reading it with A's credential, which is
the cross-account accident §24 step 5 exists to stop.

**Why the table, not the URL's shape.** A path such as `/buckets/1/todos/2` looks
self-describing, and the earlier route matchers (below) read it that way: strip the
bucket, take the last number, guess the type from the segment before it. That is
right until it is not — `chats/1@2` is a line, `todos/1#__recording_3` is the
to-do scrolled to a recording of unknown kind, `inbox_replies/4` addresses no
read at all — and every guess is wrong in silence. The table names exactly the paths bc3 serves for each read,
and anything else is `Unrecognized`.

**Not addressed, on purpose:** a path whose read needs an id the path lacks
(`buckets/:bucket/inbox_replies/:id` — `GetForwardReply` needs the forward;
`buckets/:bucket/client/replies/:id` — `GetClientReply` needs the parent
recording, and `GetRecording` is not offered as a fallback for either, because
the URL would then resolve as a `Recording` where its own read exists);
collection and filter pages, but for the listings below; `edit`, `new` and
every other action page; the legacy redirect spellings (`card_tables/tables/:id`,
`columns/cards/:id`); singletons no read is modeled for (`client/board`; a
project's `gauge`, which the spec only writes, `PUT projects/:id/gauge.json`);
the `my/…` and `reports/…` pages that are not account pages (below): one
no read answers (`my/settings`), one whose read needs a query the URL lacks
(`my/schedules/upcoming` and `reports/schedules/upcoming` need their window),
and the web app's navigation fragments under `my/navigation/` but for the
note's; a project's `dock` (`buckets/:bucket/dock.json`,
which no read is modeled for: `GetProject` carries the dock); a template
library's `boardsets/:id`, likewise unmodeled; the bare `buckets/:id`, which
bc3's `buckets#show` redirects to whatever the bucket holds (a project, a
template, a Ping's circle, …), so the URL does not say which read applies;
paths bc3 serves nothing at (`card_tables/lists/:id`: bc3 draws
`resources :lists, only: []`, so only a column's `cards` and `subscription`
live under that spelling, and a column's own address is
`card_tables/columns/:id`, which `Kanban::List#route` writes); and addresses
no response carries (`embeds/:sgid`: bc3 returns an embed's `sgid`, never a URL
to it, and its label would be an opaque token rather than an id or a date).
Each is `Unrecognized`, and a caller opens it in a web view.

**Listings.** A collection read is addressed only at a page bc3 writes as a
record's own address (its `route`, or the `app_url` it serializes), so that a
URL a client was handed names it, or at an account page (below). Being linked from a response is not enough:
`cards_url` and `todolists_url` are linked too.
`projects/:id/timesheet` is the project Timesheet recording's `route`
(`app/models/timesheet.rb`), read by `GetProjectTimesheet` (`ProjectTimesheet`);
`buckets/:bucket/todosets/:id/hills/versions` is the page a progress update's
`app_url` anchors (`direct :threadable` in `config/routes.rb`), read by
`ListHillChartVersions` (`HillChartVersions`, whose own path is the canonical
`todosets/:id/hills/versions`; a hill chart also links the bare page, as
`app_versions_url` and as its `.json` `versions_url`, and the anchor is optional). A page bc3 links to for a record
that is not that record's address stays `Unrecognized`: a recording's
timesheet (`projects/:p/recordings/:id/timesheet`, which the recording's menu
links through `project_recording_timesheet_path` and logging time redirects to
through `timesheet_url`; given the project Timesheet's own id it serves the
whole ledger, whose address is `projects/:id/timesheet`), a column's
`cards_url`, a to-do set's `todolists_url`.

**Singletons.** A route whose read takes no label but the account addresses a
page with no id, and resolves with empty `params`. Two are in the table:
`my/notes` and the note's `app_url`
`my/navigation/notes` as `GetMyNote` (`MyNote`), `my/preferences` as
`GetMyPreferences` (`MyPreferences`). Both are pages bc3 writes as the
record's own `url` and `app_url` (`my_notes.md`, `people.md`). The caller's
profile, `my/profile` as `GetMyProfile` (`MyProfile`), is an account page.

**Account pages.** A page that is no record's address, and whose whole content
one read answers at that same path, resolves as that read: bc3 draws the page
and the API at one route, so the address names exactly what the read returns,
and no other address names it. They are the caller's own pages under `my/`
(`my/profile`, `my/assignments`, `my/readings`, …), the account's reports
under `reports/` (`reports/todos/overdue`, `reports/todos/assigned/:person_id`,
`reports/users/progress/:person_id`, …), and a project's activity timeline,
`projects/:id/timeline` (`GetProjectTimeline`, `ProjectTimeline`), each at its
read's own path alone; `spec/resource-routes.json` lists them. A collection
inside a record is not one (a column's `cards_url`, a question's
`answers/by/:person_id`): the record's own address is the page. Nor is a page
whose read needs a query the URL does not carry, or a navigation fragment the
web app loads into its menus (`my/navigation/…`, the Internal service's
reads). On an account page, as everywhere, the query never chooses the
address, but it may filter what the read returns: a timesheet for chosen
dates, `my/assignments/due?scope=…`, a progress report for chosen projects,
`my/readings?limit_bubble_ups=true`. The result does not carry it; it names
the page's read and says a query went unapplied ("Unapplied queries" below),
and a caller holding the URL applies the query itself or opens the page. The web page at such a path may show more than the read returns, or
redirect (bc3 sends a browser from `reports/todos/overdue` to
`reports/tasks/overdue`, a report no read models); as everywhere, the result
names the read the address spells.

**Unapplied queries.** `has_unapplied_query` is true exactly when the URL's
query, everything between the first `?` and the first `#`, is not empty and
the kind's `queryFilters` is true. Those kinds are the account pages and the
listings whose read answers a collection or a report: every account page but
`my/profile`, which answers one person, and `ProjectTimesheet`,
`HillChartVersions` and `Subscription`. A timesheet link for October resolves as
`GetTimesheetReport` with the flag set, so an app that would otherwise show
the default report knows the link asked for something narrower. The flag says
that a query was dropped, never what it held: the result copies no query
text, which may carry anything a link was given, and the resolver does not
judge which parameters bc3 reads (some it filters by are not modeled, so no
list of names could follow it). A caller that can apply the query (it holds
the URL) does; one that cannot opens the URL instead of the read.

The rule is narrower than "any query" on purpose. On a record's address a
query is tracking or a view (`?utm_source=…`, `chats/1@2?before_recording_id=3`)
and the read returns the same record whatever it says, so a flag there would
fire on most links from email and teach callers to ignore it. The one record
read that takes a query, `GetTodolistOrGroup`'s `expanded`, is an API option
the caller chooses for its own screen: it changes how much of the list comes
back, never which list, and no web link carries it, so it sets no flag. It is a
property of the kind, not of the URL's shape, so a new account page or listing
sets `queryFilters` on its trait, and `scripts/check-resource-routes.rb`
refuses a paginated read without it, since a `page` query alone changes what
that read returns. Every other outcome carries no flag.

A kind is added by adding the trait to its read and regenerating.

### Surface `[static]`

`resolveUrl` is a method of the AccountClient (TypeScript: the client; Python:
both `AccountClient` and `AsyncAccountClient`, synchronous in both), because it
needs the configured base URL and account id. It is pure and synchronous.

Every SDK returns the same core shape. The result is one of the five outcomes,
and the account the path names (`account_id`, for `Resource`, `OtherAccount`
and an `Unrecognized` that named this client's account) is readable on the
result whatever its outcome. A `Resource` carries a `ResourceRef`: `kind`,
`operation`, `bucket_id`, `params` (the labels in `@http` order),
`anchor` and `has_unapplied_query` (Go `HasUnappliedQuery`; TypeScript
`hasUnappliedQuery`, present only when true; Ruby `has_unapplied_query` and
`has_unapplied_query?`; Python `has_unapplied_query`; Kotlin and Swift
`hasUnappliedQuery`; Rust `has_unapplied_query()`); where `params` is a list, `id(name)` and `date(name)` look one
up. Swift's and Rust's `ResourceRef` also carry `accountId`, since their
`resource` case holds the ref alone. Each SDK adds only what its idiom calls
for, listed below.

| SDK | Method | Result | Kind | Idiomatic extras |
|-----|--------|--------|------|------------------|
| Go | `(*AccountClient).ResolveURL(rawURL string, opts ...ResolveOption) (ResolvedURL, error)` (error only for a bad `WithOrigins`) | struct: `Outcome` (`ResolvedResource`, `ResolvedOtherAccount`, `ResolvedUnrecognized`, `ResolvedForeign`, `ResolvedInvalid`), `AccountID string`, `Resource *ResourceRef` | `type ResourceKind string` constants | |
| TypeScript | `client.resolveUrl(url, { origins? })` (throws `BasecampError` `usage` only for a bad origin) | union discriminated on `outcome`, with `accountId` and `resource: ResourceRef` | string-literal union | `ResourceRef` is a union discriminated on `kind`, whose `params` object is typed per kind (`ResourceParams`) |
| Ruby | `account.resolve_url(url, origins: nil)` (raises `Basecamp::UsageError` only for a bad origin) | `Basecamp::ResolvedUrl` (frozen `Data`: `#outcome` symbol, `#account_id`, `#resource`) | snake_case symbols (`:campfire_line`), listed in `Basecamp::ResourceRoutes::KINDS` | `#resource?` … `#invalid?`; `ResourceRef#params` keyed by the generated read's keywords, so `account.todos.get(**ref.params)` |
| Python | `account.resolve_url(url, *, origins=None)` (raises `UsageError` only for a bad origin) | frozen dataclasses, one per outcome: `ResolvedResource(account_id, resource: ResourceRef)`, `ResolvedOtherAccount`, `ResolvedUnrecognized`, `ResolvedForeign`, `ResolvedInvalid` | `ResourceKind(StrEnum)` | `ResourceRef.kwargs`: the read's path parameters keyed by the generated method's keywords (`params` keeps the labels) |
| Kotlin | `account.resolveUrl(url, origins = emptyList())` (throws `BasecampException.Usage` only for a bad origin) | `sealed interface ResolvedUrl` (`accountId` on every outcome): `Resource(accountId, resource: ResourceRef)`, `OtherAccount`, `Unrecognized`, `Foreign`, `Invalid` | `enum class ResourceKind` (each entry carries its `operation`) | `params: List<ResourceParam>` (`Id` or `Date`) |
| Swift | `account.resolveURL(_:origins:) throws` (`BasecampError.usage` only for a bad origin), in the product `BasecampURLResolution`, which depends on `BasecampSDKCore` alone | `enum ResolvedURL` (`.resource(ResourceRef)`, `.otherAccount`, `.unrecognized`, `.foreign`, `.invalid`; `accountId` on the enum) | `enum ResourceKind: String` | `ResourceRef.address`, a generated `enum ResourceAddress` with one case per kind carrying its labels typed |
| Rust | `account.resolve_url(url, origins) -> Result<ResolvedUrl, Error>` (a `usage` error only for a bad origin) | `enum ResolvedUrl` (`Resource(ResourceRef)`, `OtherAccount`, `Unrecognized`, `Foreign`, `Invalid`; `account_id()`) | `#[non_exhaustive] enum ResourceKind` (`as_str()`, `operation()`) | |

**Which configuration it reads.** config.base_url is the base URL the client
was built with, read only for its origin, and config.account_id is the account
it acts for. Where an SDK's base URL carries the account path (TypeScript's
`baseUrl` defaults to `https://3.basecampapi.com/{accountId}`, and a caller's
override usually spells one), that path is not read: the account compared is
the one the client was created with. origin(base_url) is read from the text as
configured, by one rule every SDK applies, not by its URL parser: the scheme
(`http` or `https`, any case); the authority, up to the first `/`, `?` or
`#`, with any userinfo dropped through its last `@`; the host by step 1b's
grammar, lowercased but otherwise as written (no SDK decodes `%33` or folds the
IP literal `127.1`, which no URL being resolved gets either); and the port as a
decimal number of any width (`:000443` is 443) or the scheme's default. An
authority holding a character step 1a refuses, a host outside the grammar, or a
port that is not digits or is out of range gives no origin, and the client then
accepts only `config.web_origins` and the caller's `origins`. A parser would read some of those as
another host (the one after a backslash, a decoded `%33`, a port it drops as
unreadable), and the resolver must not borrow that host's family. A caller's
`origins` entry is judged for plain http on its host as written; Rust matches
its development hosts as its transport does (`ClientBuilder::development_http_hosts`
normalizes them), so an entry spelled `10.1` matches a host configured as
`10.0.0.1`, an origin its own transport would also reach over plain http.
The production family already contains the app hosts; a staging or local app
origin comes only from `config.web_origins` and `origins`. The cases in `conformance/vectors/url-resolution-base-urls.json` hold every SDK to
this rule; an SDK whose client refuses to be built with one of those base URLs
passes a case expecting `foreign` or marked `client_may_refuse`.

### Classification

Infrastructure, not a composite (§18): it calls no operation, builds no request
path and sends nothing. It reads a route table the generators emit from the spec.

### Earlier Route Matchers

Go's `Router` (`go/pkg/basecamp/url.go`, over `url-routes.json`) and Rust's
`Router` (`rust/basecamp-sdk/src/url.rs`) recognize the path shape of any modeled
operation, for any method, and check no origin or account. Go's also falls back to
structural guesses for web paths. They stay, unchanged, for the callers that use
them to name an operation from a path; they are not resolvers in this section's
sense, and new code resolving a URL from outside uses `resolveUrl`.

### Conformance

`conformance/vectors/url-resolution.json` holds the cases, with each expected
outcome written out by hand, and every SDK's unit tests run all of them (and
the base-URL cases of `url-resolution-base-urls.json`, "Which configuration it
reads" above):

- every distinct shape of Basecamp `url` and `app_url` in bc3's response
  examples (ids replaced), renumbered with synthetic ids, each with its outcome
  written by hand, `url`s with no `app_url` beside them (a folder's, a
  filing's) included. `scripts/extract-url-pairs` (`make url-pairs-check`, at
  each repin, since CI has no bc3) reads the examples at the revision
  `spec/api-provenance.json` pins and fails on a documented shape with no vector,
  on a vector for a shape no longer documented, and on an example it cannot parse
  that has no recorded disposition, so a new shape in the documentation is a new
  decision, not a silent pass;
- every path in the table, with and without `.json`. These restate the table, so
  they hold each SDK's emitted copy and matcher to it rather than check the table;
- each origin of the production family, a caller-supplied development origin, an
  invalid `origins` entry, and foreign hosts (`app.basecamp.com.evil.example`,
  `3.basecamp.com@evil.example`, a percent-encoded host, a production host on a
  non-default port);
- another account, a padded account slug, a slug under seven digits, a
  non-numeric first segment, the account root;
- every step-1 and step-3 refusal, one and two trailing slashes, a query, an
  unknown fragment, an anchor before and without a fragment directive, an id
  with a leading zero or past 2^53 − 1, both date spellings and an impossible date, and `chats/1@2` with and without `.json`;
- `has_unapplied_query`, written only where it is true: a filtered account
  page and listing, one with `.json`, one whose query ends at a fragment;
  and false for an empty query, a `?` inside the fragment, a query on
  `my/profile` and one on a record.

### Status

Every SDK implements it. Go is the reference (`go/pkg/basecamp/resolve.go`); the
others port it: TypeScript `typescript/src/resolve-url.ts`, Ruby
`ruby/lib/basecamp/url_resolver.rb`, Python `python/src/basecamp/resolve.py`,
Kotlin `kotlin/sdk/src/commonMain/kotlin/com/basecamp/sdk/ResolveUrl.kt`, Swift
`swift/Sources/Basecamp/URLResolution.swift` and Rust
`rust/basecamp-sdk/src/resolve.rs`. Each runs every case in
`conformance/vectors/url-resolution.json` in its unit tests and checks its
emitted table against `spec/resource-routes.json`.

---

## Appendix A: Constants Reference

All magic numbers in one place, derived from shipping SDK code (not `rubric-audit.json`).

Only `API_VERSION` is gated (`<!-- @api-version -->`, checked by `make doc-constants-check`). The other 21 pre-§23 rows are hand-maintained (the four `FRESH_AFTER_*` rows are contract-first, from §13 "Read-Your-Writes Tokens", and join this discipline as the SDKs that implement them are read against it; the two `CACHE_*` rows came with the code they cite): 13 were read against their cited sources on 2026-08-03 — all 13 matched — `MAX_BACKOFF_DELAY` joined with #592 under that PR's own six-SDK verification (the sentence previously said 13 rows while the table carried 14), and `MAX_RETRY_AFTER_SECONDS` joined with the Retry-After convergence, read against all seven parsers as that work landed. The `EVENT_FEED_*` block below them is different in kind and marked so: those rows are contract-first — their source is §23's normative text, connector code ships in later PRs, and the two server-owned values are provisional until bc3's merge-time gate; when the connector lands, they join the read-against-source discipline. They are not gated because each is asserted of several SDKs at once in a different spelling per language (Go `1 * time.Second`, Python `1.0`, Ruby `1.0`, Kotlin `30.seconds`, Swift `1_000`), so a checker would need a per-row, per-language extraction rule rather than the one-value-one-source substitution the marker convention is built on. The name in the table is the concept, not a symbol to grep: `MAX_ERROR_MESSAGE_LENGTH` is `MaxErrorMessageBytes` in Go and `MAX_ERROR_MESSAGE_BYTES` in Ruby, and `TOKEN_REFRESH_BUFFER` is the literal `300` in `creds.ExpiresAt-300` (`go/pkg/basecamp/auth.go`) rather than a named constant at all. If one of these starts moving, gate that row rather than the appendix.

| Constant | Value | Unit | Source |
|----------|-------|------|--------|
| `MAX_RESPONSE_BODY_BYTES` | 52,428,800 (50 MiB) | bytes | `go/pkg/basecamp/security.go`, `ruby/lib/basecamp/security.rb`, `rust/basecamp-sdk/src/config.rs`; Go/Ruby/Rust enforce; TS/Kotlin/Swift do not |
| `MAX_ERROR_BODY_BYTES` | 1,048,576 (1 MiB) | bytes | `go/pkg/basecamp/security.go`, `ruby/lib/basecamp/security.rb`, `rust/basecamp-sdk/src/error.rs` |
| `MAX_ERROR_MESSAGE_LENGTH` | 500 | bytes (Go/Ruby/Python/Rust) or code units (TS/Swift/Kotlin) | All seven SDKs |
| `DEFAULT_BASE_URL` | `https://3.basecampapi.com` | — | All seven SDKs |
| `DEFAULT_TIMEOUT` | 30 | seconds | All seven SDKs |
| `DEFAULT_CONNECT_TIMEOUT` | 10 | seconds | `ruby/lib/basecamp/http.rb` (Faraday open_timeout); recommended default, not a required config field |
| `DEFAULT_MAX_RETRIES` | 3 | — | All seven SDKs |
| `DEFAULT_BASE_DELAY` | 1000 | milliseconds | All seven SDKs |
| `DEFAULT_MAX_JITTER` | 100 | milliseconds | All seven SDKs |
| `MAX_BACKOFF_DELAY` | 30,000 (30s) | milliseconds | All seven SDKs; ceiling on the §7 backoff term, jitter added on top. Was Go's generated `RetryConfig.MaxDelay` before #577 generalized it |
| `MAX_RETRY_AFTER_SECONDS` | 2,147,483,647 | seconds | §6 Retry-After Parsing Algorithm — the value a parsed `Retry-After` saturates at, in both wire forms; a representability bound (the narrowest `retry_after` integer any SDK ships, and §16's shared ceiling), not a policy cap. All seven SDKs — `maxRetryAfterSeconds` (Go hand-written and generated, Swift), `MAX_RETRY_AFTER_SECONDS` (TypeScript, Python, Ruby, Kotlin, Rust) |
| `DEFAULT_MAX_PAGES` | 10,000 | — | All seven SDKs |
| `MAX_CACHE_ENTRIES` | 1000 | entries | `typescript/src/client.ts` |
| `MAX_TOKEN_HASH_ENTRIES` | 100 | entries | `typescript/src/client.ts` |
| `CACHE_UNUSED_DAYS` | 7 | days | `go/pkg/basecamp/cache.go` |
| `CACHE_SWEEP_BUDGET` | 100 | milliseconds | `go/pkg/basecamp/cache.go` |
| `API_VERSION` | `2026-11-29` | — | `openapi.json` `info.version` <!-- @api-version --> |
| `TOKEN_REFRESH_BUFFER` | 300 | seconds | Go OAuth token refresh threshold (5-minute buffer); Ruby refreshes only on expiry (no buffer); TS/Kotlin/Swift delegate expiry to caller |
| `FRESH_AFTER_TTL` | 15 | seconds | §13 Read-Your-Writes Tokens — how long a captured token stays live in the jar (the server allows the same, from the token's issue time) |
| `FRESH_AFTER_MAX_TOKENS` | 4 | tokens | §13 Read-Your-Writes Tokens — the jar's capacity, and the most a read's `Fresh-After` carries |
| `FRESH_AFTER_MAX_TOKEN_LENGTH` | 512 | characters | §13 Read-Your-Writes Tokens — the longest token the SDK captures or absorbs |
| `FRESH_AFTER_MAX_HEADER_BYTES` | 2,048 | bytes | §13 Read-Your-Writes Tokens — the longest request `Fresh-After` the SDK sends; the oldest tokens are left off until it fits |
| `EVENT_FEED_HANDSHAKE_DEADLINE` | 10 | seconds | §23 timers — dial-to-`welcome` deadline |
| `EVENT_FEED_CONFIRMATION_DEADLINE` | 10 | seconds | §23 (configurable; default) |
| `EVENT_FEED_REPAIR_INTERVAL` | 60, ± 20% jitter per cycle | seconds | §23 (configurable; default) |
| `EVENT_FEED_BACKOFF_BASE` | 1 | seconds | §23 — full-jitter base for both the reconnect-cycle and `poll-retry` formulas |
| `EVENT_FEED_BACKOFF_CAP` | 60 | seconds | §23 — caps the locally computed reconnect-cycle and `poll-retry` delays (server-directed `Retry-After` is exempt, §7); deliberately distinct from `MAX_BACKOFF_DELAY` above (§7's `MAX_BACKOFF_DELAY_MS`, 30s), which governs attempts inside a seam call |
| `EVENT_FEED_PING_INTERVAL` | 3 | seconds | server heartbeat cadence (bc3; provisional until the merge-time gate); input to `EVENT_FEED_STALE_AFTER` |
| `EVENT_FEED_STALE_AFTER` | 7500 | milliseconds | §23 — two missed 3s heartbeats + 25% grace; SDK-pinned detection policy |
| `EVENT_FEED_AUTH_FAILURE_THRESHOLD` | 3 | consecutive failures | §23 disconnect dispatch (one shared counter) |
| `EVENT_FEED_DEDUPE_CAPACITY` | 10,000 | delivered keys (event ids on the account lane, addressing ids on the inbox) | §23 (configurable; default) |
| `EVENT_FEED_LIVE_BUFFER_CAPACITY` | 10,000 | events | §23 (configurable; default; decoupled from the dedupe capacity; only event-bearing frames are buffered) |
| `EVENT_FEED_MAX_CAPACITY` | 1,000,000 | events / delivered keys | §23 — inclusive ceiling on BOTH configurable capacities, refused at construction with the `usage` code; a resource bound (a capacity may be honored eagerly), not a domain one. Also `conformance/event-feed/schema.json`'s `maximum` for `liveBufferCapacity` and `dedupeCapacity`, and the Go tier-2 loader's bound by declaration |
| `EVENT_FEED_TICKET_TTL` | ~120 | seconds | server-owned (`expires_in`; provisional until the merge-time gate); never used for client scheduling |
| `EVENT_FEED_MAX_FRAME_BYTES` | 1,048,576 (1 MiB) | bytes | §23 security invariants |
| `EVENT_FEED_RENEW_LEAD` | 180 | seconds | §23 In-Band Renewal — `renew-due` targets the advertised deadline less this; inside `TOKEN_REFRESH_BUFFER`'s 300 s window |
| `EVENT_FEED_RENEW_JITTER` | ± 30 | seconds | §23 In-Band Renewal — uniform jitter on each renewal's target |
| `EVENT_FEED_RENEW_ACK_DEADLINE` | 10 | seconds | §23 `renew-ack-deadline` — bounds one attempt's mint, write and reply |
| `EVENT_FEED_RENEW_MIN_INTERVAL` | 30 | seconds | §23 In-Band Renewal — the one retry's delay, and the floor on the next renewal after one; matches the server's one-renewal-per-30-s refusal |
| `EVENT_FEED_RENEW_ATTEMPTS` | 2 | attempts per deadline | §23 In-Band Renewal — the renewal and one retry |

---

## Appendix B: Canonical Service Surface

Repeated from §5 for quick reference.

**Client-level (1):** authorization

**AccountClient-level (`59`):** <!-- @service-count -->
<!-- @account-scoped-services:begin -->
account, attachments, bookmarks, boosts, bubbleUps, calendars, campfires, cardColumns, cardSteps, cardTables, cards, checkins, clientApprovals, clientCorrespondences, clientReplies, clientVisibility, cloudFiles, comments, documents, doors, drafts, embeds, eventFeed, events, everything, folders, forwards, gauges, googleDocuments, hillCharts, internal, lineup, messageBoards, messageTypes, messages, myAssignments, myNotes, myNotifications, people, pings, projects, recordings, reports, schedules, search, subscriptions, subtasks, templates, timeline, timesheets, todolistGroups, todolists, todos, todosets, tools, uploads, vaults, webhooks, wormholes
<!-- @account-scoped-services:end -->

---

## Appendix C: Rubric Criteria Cross-Reference

| Rubric ID | Spec Section | Summary |
|-----------|-------------|---------|
| 1A.1 | §18, §21 | Smithy model validates |
| 1A.2 | §18, §21 | OpenAPI derived from Smithy |
| 1A.6 | §18, §23 | No hand-written wire methods; conformance-tested composites permitted; the §23 cable dial is the one sanctioned non-HTTP wire act |
| 1B.2 | §18 | Types generated from OpenAPI schema |
| 1B.4 | §10 | Optional fields use language optionals |
| 1B.5 | §10 | Date fields use ISO 8601 / native types, typed by OpenAPI `format` |
| 1B.6 | §10 | 64-bit integer precision |
| 1C.1 | §3 | API paths verified against upstream |
| 1C.3 | §3, §18 | No manual path construction |
| 2A.1 | §6 | Structured error type |
| 2A.3 | §6 | HTTP status → error code mapping |
| 2A.5 | §6, §7 | Retry-After header parsed (integer + HTTP-date) |
| 2A.6 | §9 | Error body truncation |
| 2B.1 | §7 | Retry middleware exists |
| 2B.3 | §7 | Idempotent methods retried |
| 2B.4 | §7 | POST not retried unless idempotent |
| 2B.5 | §7 | 403 not retried |
| 2C.1 | §8 | Auto-pagination via Link headers |
| 2C.2 | §8 | X-Total-Count header exposed |
| 2C.3 | §8 | maxPages safety cap |
| 2C.4 | §8 | maxItems early-stop |
| 2C.5 | §8 | Cross-origin Link header rejected |
| 2C.6 | §8 | Truncation metadata exposed |
| 2D.5 | §7 | Per-operation retry config |
| 3A.3 | §4, §13 | Bearer token in Authorization header |
| 3A.4 | §16 | OAuth PKCE discovery |
| 3A.5 | §16 | OAuth PKCE code exchange |
| 3A.6 | §4 | Token auto-refresh with expiry buffer |
| 3C.1 | §9 | HTTPS enforcement |
| 3C.2 | §9 | Response body size limit |
| 3C.3 | §9 | Error message truncation |
| 3C.4 | §9 | Authorization header redacted |
| 3C.6 | §8 | Same-origin pagination validation |
| 4A.1 | §21 | Smithy → OpenAPI freshness check |
| 4B.5 | External governance (AGENTS.md) | Tests for every operation |
| 4C.4 | External governance (AGENTS.md) | Release workflows idempotent |

Internal operations (§5 "Internal Operations") are scored like any other: every
criterion above applies to them, and a rubric count of operations or services
includes them. What the rubric should additionally look for is the boundary,
not the operations: an internal operation reachable from a public service, or a
public one inside `Internal`, fails 1A.6's generated-surface intent even when
every wire call is generated, and the fail-closed generators plus
`make check-internal-visibility` are the evidence that it cannot happen.

---

## Appendix D: Conformance Test → Spec Section Mapping

Every tracked fixture under `conformance/tests/` appears on at least one row.
Rows are curated summaries and may bundle several cases, so the coverage is
what `make doc-constants-check` asserts — not a case-by-case index.

<!-- @fixture-section-map:begin -->
| Test file | Test name | Primary section |
|-----------|----------|----------------|
| `project_logo.json` | GetProject preserves the optional authenticated project logo URL | §10 |
| `typed_values.json` | typed values: an unknown project status decodes, and re-encodes as the value the server sent | §10 |
| `typed_values.json` | typed values: a known project status decodes and re-encodes unchanged | §10 |
| `typed_values.json` | typed values: an unknown recording type and a known namespaced one decode and round-trip | §10 |
| `attachments_upload.json` | AttachmentsUpload creates a direct upload, then PUTs the bytes and their `Content-MD5` to its sgid route, decoding the browser's whole create answer | §18 |
| `attachments_upload.json` | AttachmentsUpload sends the bytes to the configured origin, never to `direct_upload.url` | §18 |
| `attachments_upload.json` | AttachmentsUpload: 507 on the create is `limit_exceeded` with its hint, and no PUT follows | §18, §6 |
| `attachments_upload.json` | AttachmentsUpload: 404 on the PUT is `not_found` with the closed-upload hint | §18, §6 |
| `attachments_upload.json` | AttachmentsUpload: 403 on the PUT is `forbidden` with the already-uploaded hint | §18, §6 |
| `attachments_upload.json` | UploadDirectUpload makes exactly one PUT to the sgid route, body, Content-Type and the caller's `Content-MD5` intact | §18 |
| `attachments_upload.json` | CreateDirectUpload makes one POST with the blob and decodes the target | §18 |
| `auth.json` | Bearer token injected | §4, §13 |
| `links.json` | Link siblings send the operation to the link verbatim: GET, PUT, POST with body, DELETE, a link without `.json`, an sgid carrying `%2F`, error mapping | §24 |
| `links.json` | A link off the API origin, for another account, of another kind, relative, with a dot segment (literal or percent-encoded), an encoded backslash, an encoded slash outside the wildcard segment, or a query, or whose wildcard segment is only `.json`, is refused before sending | §24, §9 |
| `auth.json` | User-Agent header present | §13 |
| `auth.json` | Bearer token value matches | §4 |
| `auth.json` | Content-Type on POST | §13 |
| `error-mapping.json` | 401 → auth_required | §6 |
| `error-mapping.json` | 403 → forbidden | §6 |
| `error-mapping.json` | 404 → not_found | §6 |
| `error-mapping.json` | 400 → validation | §6 |
| `error-mapping.json` | 422 → validation | §6 |
| `error-mapping.json` | 422 field-keyed errors flatten into the message | §6 |
| `error-mapping.json` | 422 field-keyed errors sort and join multi-message fields | §6 |
| `error-mapping.json` | 422 field-keyed errors append to a top-level error message | §6 |
| `error-mapping.json` | 422 field-keyed errors survive a non-string top-level error | §6 |
| `error-mapping.json` | 422 field-keyed errors append after a message-key fallback | §6 |
| `error-mapping.json` | 422 field-keyed errors treat `__proto__` as an ordinary field name | §6 |
| `error-mapping.json` | 422 field-keyed errors keep valid entries beside malformed ones | §6 |
| `error-mapping.json` | 400 bare field-map body flattens into the message | §6 |
| `error-mapping.json` | 400 bare field-map body sorts and joins multi-message fields | §6 |
| `error-mapping.json` | 400 bare field-map body treats `__proto__` as an ordinary field name | §6 |
| `error-mapping.json` | 400 body with a string error key keeps the flat message | §6 |
| `error-mapping.json` | 429 → rate_limit | §6 |
| `error-mapping.json` | 500 → api_error | §6 |
| `error-mapping.json` | 502 → api_error (retryable) | §6 |
| `error-mapping.json` | 503 → api_error (retryable) | §6 |
| `error-mapping.json` | 504 → api_error (retryable) | §6 |
| `error-mapping.json` | X-Request-Id extracted | §6 |
| `error-mapping.json` | Retry-After surfaces as `retry_after` on a 503 api_error | §6 |
| `idempotency.json` | PUT retries on 503 | §7 (Gate 1) |
| `idempotency.json` | DELETE retries on 503 | §7 (Gate 1) |
| `idempotency.json` | POST does NOT retry | §7 (Gate 2) |
| `idempotency_key.json` | A create carries a key and is attempted once while support is unknown; a probe after an ambiguous failure; an origin that honours keys retries a create with one key; the refusals and the outcome-unknown error | §13 (Idempotency Keys), §7 (Gate 2) |
| `read_your_writes.json` | A write's Fresh-After token rides on the next read; a stale read is never stored; require fails a read not confirmed fresh | §13 (Read-Your-Writes Tokens), §17 |
| `retry.json` | GET retries on 503 | §7 |
| `retry.json` | GET retries on 429 with Retry-After | §7 |
| `retry.json` | POST does NOT retry (503) | §7 (Gate 2) |
| `retry.json` | POST does NOT retry (429) | §7 (Gate 2) |
| `retry.json` | 404 not retried | §7 (Gate 3) |
| `retry.json` | 403 not retried | §7 (Gate 3) |
| `retry.json` | Retry-After HTTP-date in the past falls through to backoff | §6, §7 |
| `retry.json` | Retry-After of 0, and a negative value, rejected | §6, §7 |
| `retry.json` | Partly numeric Retry-After rejected (`1*DIGIT`) | §6, §7 |
| `retry.json` | GET retries on 503 with Retry-After (honoured at every declared status) | §6, §7 |
| `retry.json` | Retry-After HTTP-date in the future is honoured (`{{httpdate+Ns}}`) | §6, §7, §19 |
| `request_options.json` | Caller headers and the probe value reach every retry attempt | §13, §7 |
| `request_options.json` | Caller headers and the probe value reach every page of a walk | §13, §8 |
| `request_options.json` | A single-resource read carries request options | §13 |
| `request_options.json` | A mutation carries request options | §13 |
| `request_options.json` | A no-content operation carries request options | §13 |
| `request_options.json` | A caller Authorization header is refused before any request | §13, §6 |
| `request_options.json` | A caller User-Agent header is refused before any request | §13, §6 |
| `request_options.json` | A caller header value carrying a line break is refused before any request | §13, §6 |
| `request_options.json` | A caller Host header is refused before any request | §13, §6 |
| `request_options.json` | A caller transfer-encoding header is refused before any request | §13, §6 |
| `security.json` | Cross-origin Link rejected | §8, §9 |
| `security.json` | HTTPS enforced (non-localhost) | §9 |
| `security.json` | HTTP allowed for localhost | §9 |
| `security.json` | Development hosts: HTTPS exemption for listed hosts only, never an origin exemption | §9 |
| `security.json` | Same-origin pagination | §8 |
| `security.json` | Protocol downgrade rejected | §8, §9 |
| `security.json` | A same-origin redirect of an API read keeps the credential | §13 |
| `security.json` | A same-origin redirect of an API write is not followed | §13 |
| `pagination.json` | First page with Link header | §8 |
| `pagination.json` | X-Total-Count accessible | §8 |
| `pagination.json` | Auto-pagination follows links | §8 |
| `pagination.json` | maxPages safety cap | §8 |
| `pagination.json` | Missing X-Total-Count → 0 | §8 |
| `pagination.json` | maxItems caps results | §8 |
| `pagination.json` | maxItems exact landing not truncated | §8 |
| `pagination.json` | Walk given page 0 or less sends no `page` (`requestQueryAbsent`) | §8 |
| `pagination.json` | Walk after a same-origin redirect never reaches a foreign next link and fails (`foreignRequestCount`, `errorRaised`) | §8, §9 |
| `pagination.json` | Walk refuses a next link on the origin a redirect landed on | §8, §9 |
| `pagination.json` | Page read: one request, next continuation, relative link resolved, last page | §8 |
| `pagination.json` | Page read: continuation followed verbatim | §8 |
| `pagination.json` | Page read: continuation for another path, operation or account refused | §8 |
| `pagination.json` | Page read: cross-origin Link and continuation refused | §8, §9 |
| `pagination.json` | Page read: wrapped response | §8 |
| `pagination.json` | Page read: a walk-required query argument sent on the first page and carried on by its next link, absent beside a continuation (sent as the continuation carries it), and absent with none (usage error, no request) | §8 |
| `status-codes.json` | GET → 200 | §11 |
| `status-codes.json` | PUT → 200 | §11 |
| `status-codes.json` | POST create → 201 | §11 |
| `status-codes.json` | DELETE → 204 | §11 |
| `status-codes.json` | 4xx/5xx surfaced as errors | §11 |
| `status-codes.json` | Non-retryable not retried | §7, §11 |
| `integer-precision.json` | Large integer IDs preserved | §10 |
| `paths.json` | Path construction | §3 |
| `downloads.json` | DownloadURL auth'd first hop 302s to signed URL | §14 |
| `downloads.json` | DownloadURL direct 2xx body | §14 |
| `downloads.json` | DownloadURL retries on 503 at the auth'd first hop | §14, §7 |
| `downloads.json` | DownloadURL retries hop 1 on a network error | §14, §7 |
| `downloads.json` | DownloadURL does not retry hop 1 on 500 | §14, §7 |
| `downloads.json` | DownloadURL honors Retry-After on 429 at the auth'd first hop | §14, §7 |
| `downloads.json` | DownloadURL honors Retry-After on 502, 503 and 504 at the auth'd first hop | §14, §6 |
| `downloads.json` | DownloadURL surfaces redirect with no Location | §14 |
| `downloads.json` | DownloadURL refuses a redirect on the signed second hop | §14 |
| `network-retry.json` | Network error on a non-idempotent POST is not retried | §7 (Gate 2) |
| `network-retry.json` | Network error on an idempotent POST is retried then succeeds | §7 (Gate 2) |
| `uploads_download.json` | UploadsDownload delegates through DownloadURL primitive | §14, §18 |
| `uploads_download.json` | UploadsDownload errors when upload has no download_url | §14, §18 |
| `recording_summary.json` | RecordingsSummarize: comment.created routes to one typed read and reports mentioned person ids; every other routed event type — every action the feed catalogues plus the planned `card.moved`, not only `.created`; the planned `*.updated` actions route by subject in Go but are not pinned until bc3 emits them — and every routed recording type, the `Chat::Lines::*` path through Campfire discovery included: the full routing matrix, each projecting type, id, status, title, app_url, content, mentions, the nested bucket/creator/parent/assignee identities and updated_at (34 cases); boost.created refused with no request and its own error identity; a chat line found under the second visible Campfire after the dock and the Ping read both 404; a Ping's line found under its Campfire with no listing; "unresolved" as an identity distinct from a candidate's 403; a truncated Campfire listing as `campfire_discovery_incomplete`; a recording type outside the routing table; a read that answered from another bucket — with the canonical CODE pinned alongside the identity on all five; and the depth of the nested decode (card 39) — a wrong-typed string, bool, company member, parent member, bucket member and parent bucket each failing the read, a malformed member of an assignee PAST THE FIRST failing it too, against three cases pinning the other direction so the rule cannot be satisfied by refusing too much: an unknown key dropped, a `bucket` key ignored on a `TodoParent`, and a person id read as the `FlexibleInt64` it is and EMITTED decoded; and the two id readers kept apart — a parent's and a nested bucket's are plain `int64` where a person's is flexible (56 cases in all) | §18, Appendix F |
| `recording_summary.json` | CommentsCreateWithMentions: people read before the POST, mention written from attachable_sgid inside the first block (1 case) | §18, Appendix F |
| `recordings_filing_wait.json` | RecordingsMoveAndWait and RecordingsCopyAndWait: the start sent once, then GetFiling polled until the filing completes and names its destination recording; a failed filing, a refused start that polls nothing, and a 503 start never resent, each with its own error identity; a 409 or 410 about the start's key read as may have started; a start resent under one key where the origin honours keys (8 cases) | §18, Appendix F |
| `uploads_write.json` | create-version presence states (unaddressed / clear / set) | §5 (Cards, Uploads), §18 |
| `uploads_write.json` | update presence states (unaddressed / clear) | §5 (Cards, Uploads), §18 |
| `uploads_write.json` | list-versions decodes the version payload | §10 (One Renderer, One Schema) |
| `uploads_write.json` | 507 → limit_exceeded, not retried | §6 |
| `uploads_write.json` | create-upload publishes a staged attachment; its 404 and 507 keep their status; a 503 and a lost answer are attempted once | §6, §7 (Gate 2), §18 (Attachment Uploads) |
| `todos_write.json` | update-single-request / edit-clear / edit-sparse / edit-noop / edit-in-place / update-repetition / edit-repetition / update-dates / edit-dates / replace-omission-clears / replace-repetition / uncomplete-todo / reposition-todo | §5 (Todos), §18 |
| `documents_write.json` | update-single-request / update-version / update-stale / replace-version / replace-stale / edit-clear / edit-sparse / edit-version / edit-stale / replace-omission-clears | §5 (Documents), §6 (Content Version Conflicts), §18 |
| `messages_write.json` | update-unversioned / update-version / update-stale | §6 (Content Version Conflicts) |
| `cloud_files_write.json` | update-sparse: an unset title or description stays off the wire (2 cases) | §5 (Cloud Files and Google Documents) |
| `google_documents_write.json` | update-sparse: an unset title or description stays off the wire (2 cases) | §5 (Cloud Files and Google Documents) |
| `todolists_write.json` | update-single-request / update-track / edit-clear / edit-sparse / edit-track / replace-omission-clears / replace-track / create-todolist / reposition-todolist / create-group / update-group-color / reposition-group | §5 (Todolists), §18 |
| `timeline_read.json` | GetProgressReport / GetProjectTimeline / GetPersonProgress decode an event whose bucket has no type; GetProgressReport sends a range of days as `since` and `until`, or one day as `date` | §10 |
| `todolists_read.json` | list-read / group-read / group-list-read (one flat shape decodes for both variants) | §5 (Todolists) |
| `cards_write.json` | Presence-aware update composite (5 cases: unaddressed fields stay off the wire, verbatim raw path, explicit `due_on` clear as `""`, explicit empty content/assignees) | §5 (Cards), §18 |
| `schedule_entries_write.json` | replace/update/edit, plus the create-side #641 fields (17 cases: replace's explicit clears beside an unaddressed participant list, join link and highlight; update as a read and one PUT of the set fields, its explicit empties sent, and a recurring entry refused after the read; edit sending only what the block assigned, a same-value assignment sent, and a recurring or another entry's read refused before any PUT; `url`/`highlighted`/`status` present-when-set vs absent-when-unset on `CreateScheduleEntry`, and a bare all-day date on create) | §5 (Schedule Entries), §18 |
| `upcoming_schedule_merged.json` | ReportsUpcomingMerged and ReportsMyUpcomingScheduleMerged: one read, entries and occurrences merged in bc3's upcoming-first order (started-before-window last, then start as an instant with a bare date at midnight UTC, then id), occurrences sharing an id kept apart, assignables untouched; a caller's zone moving both the window's first midnight and an all-day element's start; a malformed window start or an unknown zone refused before any request; the read's 404 passed through (6 cases) | §18 |
| `upcoming_schedule.json` | The reduced calendar projection: entry, recurring occurrence, assignable, empty envelope, bound forms, an occurrence's offset bounds (6 cases) | §10 (Type Fidelity) |
| `search.json` | The polymorphic search projection: the generic recording envelope plus all four special branches, and the file-attachment branch in isolation (2 cases) | §10 (Type Fidelity) |
| `template_library.json` | Per-kind library reads, card table template creation, copy creation, completed-copy decoding for both kinds, and people-confirmation validation (8 cases) | §3, §6, §10, §11 |
| `templatifications.json` | Templatifying a recording into the library: the synchronous to-do list template create, the asynchronous templatification, its unaddressed-body wire shape, explicitly-false settings, and the completed result (5 cases) | §3, §10, §11 |
| `event_feed.json` | Poll envelope decode (null `performed_by_id`, verbatim boost and card-move details), walk end without `next`, 400 with and without `reason`, 409 and epoch 410 on the feed; inbox envelope, one page despite a continuation, reasoned 400, agents-only bodyless 403, retention 410; bodyless stream-ticket mint and its 401 (13 cases) | §23, §6, §11 |
| `pings.json` | The Pings service: the unpaginated list decoded in order and empty, disabled Pings as `forbidden`, creation with `user_ids` and `new_group` answering 201, `new_group` omitted when unset, and a bodiless 422 as `validation` (6 cases) | §3, §6, §10, §11 |
| `project_constructions.json` | Project construction from a template: attributes nested under the `project` envelope, `start_date` carried when given and absent when omitted (2 cases) | §3, §10, §11 |
| `boosts_write.json` | Updating a boost: the flat `PUT /boosts/{id}` route with `content` alone, and 403, 404 and a bodiless 422 mapped to their codes (4 cases) | §6, §11 |
| `doors.json` | External links (doors): the bucket-scoped list and create paths and the flat get, update and delete paths, the documented create and update requests sent exactly (fields under `door`, `visible_to_clients` beside it), a create without visibility and an update of visibility alone sent without what was not given, a 404 and a 422 (Rails' default body, no field errors) mapped to their codes, a create not retried on 503, and a 204 delete (10 cases) | §3, §6, §7, §11 |
| `embeds.json` | The Embeds service: a create with `url` alone answering 200 for a new pending embed and for an existing active one, a 422 as `validation` with the server's message, a 429 surfacing on the first attempt as `rate_limit`, a read by sgid, and a 404 (6 cases) | §6, §7, §11 |
| `hill_chart_versions.json` | A hill chart's progress updates: the list path, a read by id decoding the documented example, a dot whose todolist is gone (`id` null, no `url`), a 404, and posting an update: the documented request sent exactly, an empty one sent as `{}`, a 422 as `validation` with the server's message, and a 503 not retried (8 cases) | §3, §6, §7, §10 |
| `recordings_get.json` | Reading any recording by id: the flat path, `type`, `parent` and `bucket` decoded from the shared fixture, a dock tool with no `parent`, and a 404 (3 cases) | §3, §6, §10 |
| `live-my-surface.json` | Live schema validation of the read surface (opt-in via `BASECAMP_LIVE`) | External governance (CONTRIBUTING.md, live canary) |
<!-- @fixture-section-map:end -->

---

## Appendix E: behavior-model.json Schema

### Structure

```
{
  "$schema": "https://basecamp.com/schemas/behavior-model.json",
  "version": "1.0.0",
  "generated": true,
  "operations": {
    "<OperationId>": {
      "idempotent": true,           ← optional; only present when true
      "retry": {
        "max": 3,                   ← total attempts (including first)
        "base_delay_ms": 1000,      ← initial delay before first retry
        "backoff": "exponential",   ← always "exponential" in practice
        "retry_on": [429, 503]      ← HTTP statuses that trigger retry ([503] for UpdateProjectClientAccess, CreateEmbed and CreateLinkPreview)
      }
    }
  },
  "redaction": { "<TypeName>": ["$.fieldPath", ...] },
  "sensitiveTypes": ["AvatarUrl", "EmailAddress", ...]
}
```

The `redaction` and `sensitiveTypes` sections are used for PII handling and are not part of the retry/idempotency contract. They appear in the schema snippet above for completeness but are out of scope for retry/idempotency semantics.

### Field Semantics

| Field | Meaning |
|-------|---------|
| `idempotent` | When `true`, the operation is safe to retry even if it's a POST. Absent (or `false`) means POST must not be retried. |
| `retry.max` | Total number of attempts. `max: 3` means 1 initial + 2 retries. |
| `retry.base_delay_ms` | Base delay for exponential backoff. First retry waits `base_delay_ms`, second waits `base_delay_ms * 2`, etc. |
| `retry.retry_on` | HTTP status codes that trigger retry. Always `[429, 503]` in the current model. |

### Inert Retry Block on Non-Idempotent POSTs

Every operation has a `retry` block, including non-idempotent POSTs. For non-idempotent POSTs, the `retry` block is **inert metadata** — it describes what parameters WOULD apply if the operation were retryable, but the absence of `idempotent: true` prevents retry activation. This is the Gate 2 mechanism from §7.

### Operation Counts

- Total operations: `346` <!-- @operation-count -->
- Idempotent: `124` (flagged with `idempotent: true`) <!-- @idempotent-count -->
- Non-idempotent: all the others (no `idempotent` field)
- All operations use `retry_on: [429, 503]`, except `UpdateProjectClientAccess`, `CreateEmbed` and `CreateLinkPreview` (`[503]`)

---

## Appendix F: Known Cross-SDK Divergences

### Advertised-Issuer Address Policy (§16)

§16's SSRF requirement 5 — judging the *address* an advertised
`authorization_servers[]` entry resolves to, at connection time — is implemented
in Go only. This is a deliberate Go-first move, not an oversight in the other
six: the enforcement seam it needs (a dial-time `Control` hook, plus a shared
classification table) exists cheaply in Go and does not in the others.
Extending enforcement to the remaining SDKs is tracked in #818 (umbrella;
per-SDK #814/#815/#816/#817, upstream `surfguard` #24/#25).

| SDK | Advertised-issuer hop |
|-----|----------------------|
| Go | `oauth.DefaultIssuerPolicy()` — `surfguard.Policy{}.IANASpecialUse().AllowAllPorts()` — installed on a separate client that carries only that hop. Refused as hard `invalid_issuer_origin`, non-retryable, on both selection paths. Overrides: `WithIssuerPolicy`, `WithIssuerHTTPClient`, `WithoutIssuerPolicy` |
| TypeScript, Ruby, Python, Kotlin, Rust | Requirements 1–4 only: origin-root syntax gate, HTTPS, bounded timeout, suppressed redirects, bounded body. An advertised issuer naming a private address is still dialed |
| Swift | Not applicable — ships no OAuth discovery implementation |

Two consequences are worth stating rather than discovering. First, this is a
behavioral tightening, not a pure addition: a Go consumer whose BC5 issuer is
advertised on loopback or in RFC 1918 space, and which worked before, now needs
`WithIssuerPolicy`. Second, `Allow(prefix)` does **not** re-admit RFC 1918 under
`IANASpecialUse()` — those tables outrank `Allow`, and `AllowLoopback()` is the
only derivation that pierces them — so an on-premises policy is built as
`surfguard.Policy{}.AllowAllPorts().Allow(...)` instead.

### Device and Token Endpoint Address Policy (§16)

§16's SSRF requirement 6 — judging the address of the `token_endpoint` and
`device_authorization_endpoint` the selected metadata names, at connection
time, on every credential-bearing POST — is likewise implemented in Go only,
with the same policy and the same override shape as the issuer hop. The
per-SDK state, and the seam each SDK would need, so the follow-ups are
specified rather than rediscovered (tracked in #818; per-SDK
#814/#815/#816/#817):

| SDK | Device-authorization and token endpoint POSTs |
|-----|-----------------------------------------------|
| Go | `oauth.DefaultIssuerPolicy()` on the device flow's and `Exchanger`'s default client, shared with the issuer hop. Refused as `api_error`, non-retryable; the poll loop terminates on the first attempt. Overrides: `WithDevicePolicy` / `WithDeviceHTTPClient`; `WithExchangerPolicy` / a non-nil `NewExchanger` client. A caller-supplied client is the caller's, enforcement included |
| Ruby | Scheme gate, bounded timeout, suppressed redirects, bounded body. The `surfguard` gem (the shared classification tables, resolve-only by design) exists; enforcement would mean pinning a resolved address into `Net::HTTP#ipaddr=` under the default `Fetcher` transport, which the injected-Faraday lane cannot do |
| TypeScript | Scheme gate, bounded timeout, `redirect: "manual"`, bounded body. No classification tables in the ecosystem; the seam is an undici `Agent` with a `connect.lookup` hook, which the SDK's global-`fetch` contract does not reach |
| Python | Scheme gate, bounded timeout, `follow_redirects=False` (httpx default), bounded body. No classification tables; the seam is a custom `httpx` transport over a resolving `httpcore` backend |
| Kotlin | Scheme gate, bounded timeout, `followRedirects = false`, bounded body. No classification tables; the JVM seam is OkHttp's `Dns` interface (OkHttp connects to exactly the addresses it returns, so filtering there is connect-time judgement), with no multiplatform equivalent |
| Rust | Scheme gate, bounded timeout, no redirects, bounded body. No classification tables; the seam is a custom `HttpClient` implementation |
| Swift | Not applicable — ships no OAuth device flow or discovery |

Four things now hold in every SDK with an exchange path, policy or not, and
are not what this divergence is about: the scheme gate, the bounded body, the
bounded timeout, and redirect suppression. The last two were the exchange
path's own divergence — the same cross-SDK shape #805 had on the download's
signed hop before #809 closed it there — until §16 "Token-Endpoint Transport
Policy" closed it here: every token-exchange/refresh POST refuses the five
redirect statuses with a typed `api_error` carrying the real status, and
every default lane runs under the shared 30 s default / 3600 s ceiling
(Go's `AuthManager` refresh keeps its operator-configured client's timeout
and refuses redirects like every other credential POST).

One earlier claim in this section deserves a retraction rather than a silent
edit: previous revisions said Kotlin's `exchangeCode`/`refreshToken` followed
redirects, reasoned from the absence of `followRedirects = false` in the
source. They never followed — Ktor's `HttpRedirect` plugin defaults
`checkHttpMethod = true` (only GET/HEAD follow) and the CIO engine does not
follow at engine level. Kotlin's real defects were adjacent: a 3xx was thrown
through the generic error branch as `BasecampException.Auth` with the real
status lost, the default exchange client carried no `HttpTimeout`, and an
injected client was used verbatim, leaving redirect behavior to the engine
the caller happened to pick. All three are closed by the same policy above.

The behavioral tightening is the same as the issuer hop's, and it reaches one
more consumer shape: a Go caller that hand-configures a loopback or RFC 1918
authorization server and relied on `NewExchanger(nil)` or a device-flow call
with no `WithDeviceHTTPClient` now needs `WithExchangerPolicy` /
`WithDevicePolicy` (with `AllowLoopback()` for local development), or passes
`http.DefaultClient` to restore the old behavior outright. A caller that
already passes its own client — `basecamp-cli` passes its general-purpose
client to all three entry points — sees no change, and is also not protected
by this: the policy lives in the transport, and that consumer owns its
transport.

The same boundary holds one function further out, and is worth recording so
nobody infers otherwise: Go's `AuthManager.refreshLocked` posts a stored
refresh token to `Credentials.TokenEndpoint` on the client `NewAuthManager`
was handed, and the documented device-login bridge stores
`result.Config.TokenEndpoint` — a discovered endpoint — into those
credentials. Later automatic refreshes therefore do NOT receive the new
default policy; the endpoint re-enters the SDK as caller configuration on a
caller-owned client, and the enforcement is that client's to compose (§16
requirement 6).

### Recording Summaries and Mention Helpers

A compact recording projection resolved from an event pointer, and the mention
read/write pair over `<bc-attachment>` sgids, are implemented in all seven
SDKs, Go first as the reference the others ported against:
`RecordingsService.Summarize` (`go/pkg/basecamp/recording_summary.go`),
`MentionedPersonIDs` / `PersonIDFromSGID` / `MentionMarkup` / `WithMentions`
(`go/pkg/basecamp/mentions.go`), and `CommentsService.ExpandMentions` /
`CreateWithMentions`. They are hand-written composition over the Go service
wrappers — every request is a generated operation under its own hook identity,
no path is constructed, and no wire operation the spec lacks is introduced —
and they are composites in §18's sense — multi-call orchestrations over
generated operations — held to its rules: no hand-written wire I/O (1),
composition only (2), native hook identities (3), fixture coverage (4), and
placement in `go/pkg/basecamp/` (5), Go's designated hand-written layer;
rule 6 does not arise, since no generated method name is taken over. What
sets them apart from the write composites is that they shipped in
Go first — the consumers are the Go agent connector and the two Go MCP
servers, which must read one projection so they cannot disagree about its
shape — with the six ports following against the shared fixture, and that
the chat line path carries state (per-bucket dock-or-Ping and per-account
listing caches on the client, ten minutes each) that the other composites do not.

That state is shared only on the SDK's own stack, where the client's own
credential defines whose view a read is. Under an app executor (§13), which
authenticates each request itself and may choose the identity from state the
SDK never sees (a value it routes on, a "current account" global, a per-thread
session), every `summarize` discovers through an index of its own, made for
that call and dropped with it: a Campfire list one identity loaded would
otherwise steer, or hide a line from, the next identity's call. On the SDK's
own stack, so does a call whose request options (§13) carry any per-call value,
a `configure` (which can replace the credential), a non-default cache policy
or a caller `Cache-Control` (either of which changes how fresh a read may be);
other headers share the index. In Go, whose per-call values ride `ctx` and
whose `configure` is a caller's transport (documented to read those values and
change any request), the index is shared only where the SDK built the whole
transport stack itself: a client built `WithTransport`, `WithTransportWrapper` or
`WithHTTPClient` is not the SDK's own stack either. The rule reads
whether an executor and these options are present, never a value, so it needs no identity key. The price is
a dock read, and sometimes a listing, per `summarize` under an app executor.

| SDK | Recording summary and mention helpers |
|-----|---------------------------------------|
| Go | `RecordingsService.Summarize(ctx, RecordingRef)` routes on the feed event type (`comment.*`, `message.*`, `todo.*`, `card.*`, `chat.line.*`) or the BC3 recording type to the one typed read that serves it — a deliberate set exposed by `SummarizableRecordingTypes()` / `SummarizableEventTypes()` and held to the README by a test; anything else is `ErrUnknownRecordingType` by design; refuses `boost.*` with `ErrNoRecordingType`; discovers a chat line's Campfire from the bucket's own Campfire first — the project dock, or for a bucket that is not a project the Ping read, `GetPing` (a Ping's bucket is a Circle, and BC3's listing holds only dock-positioned Campfires) — and the account-wide listing second (each cached ten minutes, refreshed on a miss no more than once per 30 s), under one candidate budget, and reports `ErrRecordingUnresolved` — distinct from any read failure and from `ErrCampfireDiscoveryIncomplete` — only when every visible candidate answered 404. Mentions are read by decoding the sgid envelope structurally (Marshal or JSON, both Rails layouts; unsigned) and parsing the gid whole, and written from `attachable_sgid`. Conformance-covered per §18 rule 4: `conformance/tests/recording_summary.json` (`RecordingsSummarize`, `CommentsCreateWithMentions`), executed by the Go runner, with the projection's shape and the request sequence pinned there and the rest in native Go tests. |
| TypeScript | `client.recordings.summarize(ref)` and `client.comments.expandMentions` / `createWithMentions`, ported from the Go contract against the shared fixture: the same routing tables and deliberate type set (`summarizableRecordingTypes()` / `summarizableEventTypes()`), the same two-source Campfire discovery under the same TTL, refresh floor, candidate budget and listing cap, and the same separation of a candidate's non-404 answer from "under no Campfire you can see". The composites live in `typescript/src/services/recordings-extensions.ts` and `comments-extensions.ts`, wired in `client.ts` (§18 rule 5), with the sgid decoding and `<bc-attachment>` walk in `typescript/src/services/mentions.ts`. The conclusions that are not one read's HTTP answer are `RecordingSummaryError` subclasses carrying a `kind` (`no_recording_type`, `unknown_recording_type`, `recording_unresolved`, `campfire_discovery_incomplete`, `bucket_mismatch`) — matched rather than parsed, and statusless, so a consumer can tell `recording_unresolved` from a 404 a read returned. **Payload typing is reproduced at every field of every nested identity** (`PERSON_STRING_FIELDS` and its siblings in `recordings-extensions.ts`), with four residues this runtime cannot close, and four further differences of a different kind — eight in all, each named below rather than folded into the claim, ahead of the composite's two unrelated deliberate divergences at the end of this row. Card 39 closed it: `nestedIdentity` used to check only that the slot held an object and carry the member verbatim, under a doc comment claiming that a shape Go's decoder refuses fails the read here too — true of the container and false of every field inside it. The table is transcribed from `generated`, so `system_label` stays an ignored unknown key and a `TodoParent`'s `bucket` stays one too. The same change closed the accepting-direction half this port had alone: a person id is the one `FlexibleInt64` in the model and the reference EMITS it decoded, so `"007"` now reaches a caller as `7` rather than as the string every other SDK renders as a number. An adversarial review of that change found the first attempt still short in four places — the int64 window dropped from the number branch of the person-id reader, a parent's id and a nested bucket's id never typed at all, and a `??` fallback that read as if it handled a null assignee and could not be reached — each of which is now closed and pinned. **Residues that stay declared, because this runtime cannot close them:** `7.0` is accepted as `7`, since `JSON.parse` cannot see the fraction that Go's decoder refuses (Ruby and Python both refuse it; this port cannot); `created_at` / `updated_at` inside a person are checked for type and not parsed as instants, the same residue Ruby's row declares; a person id past `Number.MAX_SAFE_INTEGER` is REFUSED where the reference accepts and carries it exactly, because `Number(BigInt("9223372036854775807"))` is 2^63 and handing a caller a person id naming someone else is worse than refusing — deliberately stricter than `summary.id` and `parent.id`, which emit the rounded value under retained waiver 1B.6, and stated as an inconsistency rather than smoothed over; and `9223372036854775807` as a PARENT or BUCKET id is refused for the same parse reason, an over-refusal at one literal value at the top of the int64 window, in the refusing direction. **A fifth, and not this composite's:** `normalizePersonIds` (`typescript/src/services/base.ts`) rewrites the id of any object carrying `personable_type` before a composite sees the body, turning an out-of-safe-range numeric string into `0` plus a `system_label` the reference never emits. Every real person carries `personable_type`, so that pre-pass — not the reader above — governs a realistic body. It is SDK-wide rather than local to the summary and is recorded on card 39 for the person-id work. **A sixth, on a different axis and pre-existing:** an all-zero nested member is emitted as `{}` here where Go's emptiness rule (`Id != 0 || Name != ""`) and Ruby's drop the key; that is the projection's shape rather than its typing, and is not closed by this change. **A seventh and an eighth, on the emission side and both shared with Ruby:** a parent's nested `bucket` is typed — a wrong-typed one fails the read, as the generated decode does — and then emitted whole with its id undecoded, where the reference's conversion builds a `Parent` without a bucket and emits no such key; and an assignee's null `name` is emitted as `null` where the reference emits `""`. A null nested LABEL on the other three members (`creator.name`, `parent.title`, `bucket.name`) is no longer on this list: it was emitted as `null` where Go and Ruby give `""`, and is now written back and pinned. The recording's own unread top-level fields stay declared, identical to Python's and Ruby's. Two further deliberate divergences from Go, neither observable through the fixture: the discovery cache is keyed on the bucket alone and lives on the memoized service, since a TypeScript client is bound to one account and one credential; and the single-flight load has no caller-cancellation attribution to make, because a `summarize` whose request options carry a signal, a cache policy, any `values`, a `configure` or a caller `Cache-Control` (any of which can change whose view, or how fresh a view, the shared index would hold) discovers through a call-local index rather than the shared one, so no caller sharing the cache carries a signal and a failed load's rejection is simply shared by everyone awaiting it. |
| Ruby | `recordings.summarize(bucket_id:, recording_id:, event_type:, recording_type:)` routes the same deliberate set — exposed by `summarizable_recording_types` / `summarizable_event_types` — to the one generated read that serves it; anything else raises `Basecamp::RecordingRoutingError` (`kind` `unknown_recording_type`, or `no_recording_type` for `boost.*`, before any request). Chat line discovery is the same two sources in the same order — the bucket's own Campfire (the project dock, or the Ping read when the bucket is not a project), then the account-wide listing — cached on the `Client` (`Basecamp::CampfireIndex`, ten minutes each, refreshed on a miss no more than once per 30 s) and shared by every `AccountClient` it hands out, under the same candidate budget; `Basecamp::UnresolvedRecordingError` is raised only when every visible candidate answered 404, and `Basecamp::CampfireDiscoveryIncompleteError` when candidates were left unsearched. Those identities are error CLASSES carrying `#kind`, not new `ErrorCode` values: §6's table is the HTTP-status taxonomy and has no room for a composite's own verdicts, so each class documents the canonical `code` it reports under. Mentions live in `Basecamp::Mentions`, whose five public helpers are `mentioned_person_ids`, `person_id_from_sgid`, `mention_markup`, `with_mentions` and `bc_attachment_sgids` — the last public here where the reference keeps its equivalent unexported, for a caller deduplicating its own writes. It is `person_id_from_sgid` that decodes the sgid envelope structurally, through a restricted Marshal reader — never `Marshal.load`, which would instantiate arbitrary objects out of rich text other people wrote. `comments.expand_mentions` / `create_with_mentions` resolve every id through `people.get` and deduplicate on the exact `attachable_sgid` that read returned. Placement per §18 rule 5: zeitwerk `prepend` modules (`ruby/lib/basecamp/services/recordings_extensions.rb`, `comments_extensions.rb`) wired by the `on_load` hooks in `ruby/lib/basecamp.rb`, so the accessor's class stays the generated constant exactly. Conformance-covered per §18 rule 4: every case of `conformance/tests/recording_summary.json` executes on the Ruby runner. **Payload typing is reproduced at every field of every nested identity**, not only at the three values the projection reads (`Basecamp::Services::RecordingsExtensions::PERSON_STRING_FIELDS` and its siblings). That was card 39: this port used to type the member, its id and its label and pass the rest through, declaring the remainder as the whole-body-decode limit — a defensible line, and the minority one, since four of the seven SDKs reproduce the whole nested decode for free through a typed decoder and cannot stop short of it. The table is transcribed from `generated`, not from the hand-written wrapper types: the Go service wrapper hands the body to the generated client and converts afterwards, so `system_label` is an unknown key the reference IGNORES and a person id is a `FlexibleInt64` where a parent's and a bucket's are plain `int64`. **The residue that stays declared**, enumerated once on `#project`: the recording's own unread top-level fields — `url`, `visible_to_clients`, `bookmark_url`, `created_at`, `content_attachments` — which the reference decodes whole and this projection never reads, closing which is the whole-recording decoder across every routed type and a different unit of work; `updated_at`, on the recording and on a person, alongside a person's `created_at`, where the type is checked and the instant is not parsed; an assignee's null `name`, emitted as nil where the reference emits `""`, because the label write-back reaches a creator, a parent and a bucket but not `#read_assignees` (TypeScript matches); and a parent's nested `bucket`, typed and then emitted whole with its id undecoded, where the reference emits no such key. **One retained divergence, declared rather than fixed:** the sgid gid's AUTHORITY is parsed by Ruby's `URI`, which is stricter than the reference's `net/url`, so Ruby refuses a mention the reference reads — measured at 7 of 208 hand-built authorities and 14 of 20,000 documents that corrupt one character of a real payload, which is the reachable route, since a corrupted payload decodes to an arbitrary host. Every measured case is now the refusing direction, so it fails closed: a mention is dropped, never misattributed, and on the write side `mention_markup` raises rather than mints a tag for the wrong person. **It was not, until the review of this waiver found otherwise:** the RFC 3986 IPvFuture authority `[v7.x]` resolved in Ruby and is refused by the reference — an accepting-direction case, sitting in the source comment this waiver cites while the waiver asserted none existed. By the rule stated below, that one was CLOSED rather than declared (`Basecamp::Mentions::IPVFUTURE_AUTHORITY`, seven shapes, with the valid IPv6 authorities pinned alongside so the rule cannot be satisfied by refusing too much), and every corpus was then swept for any other accepting row across both stages — 1,917 sgids decoded individually and 33,745 rich-text documents walked, 35,662 in all: none. The residue is a SHAPE rather than a list, and this waiver deliberately does not enumerate it: every attempt to enumerate this same disagreement in the source comment was wrong — a count, then a set of categories, then an absolute that a single shape falsified — and the enumeration that stood here was itself missing an entire class (multi-colon authorities such as `bc3:80:90`, where the reference takes the LAST colon as the port boundary and leaves earlier ones in the hostname, while Ruby refuses the authority outright) until a sibling port measured it. Classes seen so far, as examples and not as a set: raw non-ASCII and `" < > ]` in the host; the IPv6 zone-id; multi-colon authorities; and a malformed percent-escape in the QUERY, which the reference never unescapes and therefore accepts (2 of the 14 query rows in a 64-row sweep, while the fragment is clean at 0 of 27, both sides unescaping it while parsing). The authority on what the residue contains is the differential harness rather than this paragraph; the reference's own accepted sets (host, userinfo, port) were read off it one raw byte at a time and are recorded at `Basecamp::Mentions::HOST_ASCII_ESCAPE`. Closing it means replacing the URL parser, which in a sibling port's first attempt closed 4,167 divergences and opened 1,282 in the ACCEPTING direction — the one outcome worse than the residue, since the write side's only authenticity-adjacent check is whether an sgid names the person it was given. It is therefore its own unit of work, per port, held to zero divergence against the Go oracle in both directions before it lands, and not folded into a change about anything else. Swift has closed it; Ruby has not, and the two differ deliberately until that work is done. |
| Python | Ported. `recordings.summarize(bucket_id=, recording_id=, event_type=, recording_type=)` (`python/src/basecamp/services/recordings.py`), the mention helpers `mentioned_person_ids` / `person_id_from_sgid` / `mention_markup` / `with_mentions` (`python/src/basecamp/mentions.py`), and `comments.expand_mentions` / `create_with_mentions` (`python/src/basecamp/services/comments.py`). Placement is rule 5's Python extension point: service subclasses re-exported by `client.py` and `async_client.py`, sync and async. The projection is a `RecordingSummary` `TypedDict` — the dict shape every other Python read returns — and `updated_at` is the API's own string, not a parsed instant. The composite's refusals are their own exception types (`NoRecordingTypeError`, `UnknownRecordingTypeError`, `RecordingUnresolvedError`, `CampfireDiscoveryIncompleteError`, `BucketMismatchError`, `CampfireIndexLoadAbortedError`), and **identity is the class while `code` stays inside `ErrorCode`** — the split `DeviceFlowError` already uses in `oauth/errors.py`, where the precise outcome lives in `reason` and the coarse code is derived from it, and the one Go uses by construction (sentinel errors with no code slot, matched by its runner with `errors.Is` before any fall-through to `.Code`). §6 declares that enum closed, so a name outside it would be a violation rather than an extension, and `exit_code` maps an unknown code to `ExitCode.API` — which had every one of these reporting "server-side error", including the two refused from the caller's own arguments before any request. Derived per identity: the routing refusals and `bucket_mismatch` are `usage`, `recording_unresolved` is `not_found`, and `campfire_discovery_incomplete` is `usage` and non-retryable (settled for every port on card 40; this port shipped `api_error` and changed). Every verdict is `usage` but `recording_unresolved`, and none is retryable. The Campfire index lives on the `Client` as `campfire_index`, dock-then-listing, ten minutes each with a 30 s refresh floor, single-flight per key and bounded by entry count. Conformance-covered per rule 4: the Python runner executes every case in `conformance/tests/recording_summary.json`. **Payload typing is reproduced at the fields this composite reads, and — since card 39 settled the cross-port fork — at every field of every nested identity. This port already did; Ruby has now closed to it exactly on TYPING, and TypeScript to within the runtime residues its own row names.** That is typing only. On EMISSION this port has not had the pass the other two did, and is now the outlier there: a null nested id reaches a caller as `None` where Go, Ruby and TypeScript give `0`, a null nested label as `None` where they give `""`, and an all-zero creator as `{}` where Go and Ruby drop the key (card 44). Python's generated services return `dict`, so nothing typed sits between the composite and the wire; the port therefore does Go's `json.Unmarshal` work itself at every field this composite reads, and reproduces BOTH of its answers. A `null` is a no-op at any depth — null body, null `dock`, null element, null `id` — yielding the zero value and a read that continues, so refusing it would reject a body the contract accepts. Anything else of the wrong type is a decode error that fails the WHOLE response: an id of `true`, `"7"`, `7.0` or past `int64` fails the read rather than skipping its entry, because a skipped candidate spends none of the discovery budget and so reaches a different VERDICT — "found under no Campfire you can see" where Go says "I could not finish looking". The VALUE rules are Go's per site and differ between them: the dock skips `0` and keeps a negative (`item.ID != 0`); the account listing screens only the bucket id and appends the campfire id with no test, so a null or absent `id` is the candidate `0` and gets its request; the projection passes the id through unchanged. Go decodes the ENTIRE typed model, so a field the composite never reads -- `url`, `visible_to_clients`, `created_at` -- still fails its read and not this one; that residue is the divergence that remains. `_check_bucket` reads its id through the same decode, because `2085958499.0 == 2085958499` is true in Python and an untyped id would otherwise wave a recording from another project through the one check that exists to stop it. |
| Kotlin | Ported. `RecordingsService.summarize(RecordingRef)` and `CommentsService.expandMentions` / `createWithMentions` (`kotlin/sdk/src/commonMain/kotlin/com/basecamp/sdk/services/`), with the mention helpers as top-level functions in `Mentions.kt` — `mentionedPersonIds` / `personIdFromSgid` / `mentionMarkup` / `withMentions`. Placement is the §18 rule-5 extension point for this SDK: the two services are registered in the generator's `EXTENSIBLE_SERVICES` / `HAND_WRITTEN_SERVICES` (`kotlin/generator/.../Config.kt`), so regeneration emits them as `open class` and wires the accessor to the hand-written subclass rather than forking it. Same routing table, same deliberate type set (`summarizableRecordingTypes()` / `summarizableEventTypes()`), same two-source Campfire discovery with the caches on `BasecampClient` — `forAccount` hands out a fresh account client per call, so the index cannot live on one. The error identities are `BasecampException.RecordingSummaryFailure`, whose `reason` carries the fixture's own vocabulary (`no_recording_type`, `unknown_recording_type`, `recording_unresolved`, `campfire_discovery_incomplete`, `bucket_mismatch`) and is the thing to branch on. `reason` is NOT the exception's `code`: §6's table is closed and holds none of those tokens, so `code` is DERIVED from `reason` the way `DeviceFlow` and `DiscoverySelection` already derive theirs — `not_found` for `recording_unresolved`, `usage` for the other four. The conformance runner reads `reason` for `errorType` and answers `errorCode` from the derived `code`, so a fixture pins both and neither can be satisfied by the other; Swift's runner draws the same line through `RecordingSummaryError.canonicalCode`. Executes every case in `conformance/tests/recording_summary.json` on the Kotlin runner but the two nested-decode cases named below, which `KOTLIN_SKIPS` excludes. The nested decode card 39 settled is reproduced here by construction rather than by hand — every routed read decodes the whole typed model — so the top-level residue the three map-based ports declare, fields this composite never reads going unchecked, does not exist in this port: they are decoded, and to the same width as every other field. **But the typed decode is a hair LOOSER than the reference's, in the ACCEPTING direction, and that is this port's real residue:** `kotlinx.serialization` reads a QUOTED NUMBER into any numeric primitive — `"7"` lands in a `Long` with no regard for `isLenient`, which is off here (#598) and does not reach it. The reference refuses that: a `RecordingParent.Id` and a nested `RecordingBucket.Id` are plain `int64` there, and only a `Person.Id` is a `FlexibleInt64`, which is why the flexible case one member over agrees in both. The same lexer serves `Int`, so every integer field this SDK declares outside a flexible serializer — 178 of them (91 `Long`, 81 `Int`, 6 integer lists) across 83 of the 94 generated models, the recording's own fields included — accepts a body the reference rejects, and this composite is only where a fixture finally looked. The two cases that found it are the first entries `KOTLIN_SKIPS` has carried since the port emptied it (§19), rostered rather than left to a green suite; closing it is a strict serializer emitted beside `FlexibleLongSerializer` and applied by the generator to every plain integer field, with its own sweep across the seven runners (card 43), and is not a repair to make inside a change about two other ports. **One further divergence, in the REFUSING direction, recorded rather than closed:** this SDK's generated `Person` declares `system_label`, which the model the reference decodes into does not, so a wrong-typed value there fails the read here and is an ignored unknown key there. Measured from the generated models rather than from a differential run, and left for its own unit of work alongside the other person-id and person-shape questions (card 39, card 34); that one fails toward refusing a body rather than toward misreading one. |
| Swift | Ported (#882 stack). `RecordingsService.summarize(_:)` and the `Mentions` helpers (`swift/Sources/Basecamp/RecordingsServiceExtensions.swift`, `Mentions.swift`, `RubyMarshal.swift`), `CampfireIndex` for the chat-line two-hop (`swift/Sources/Basecamp/CampfireIndex.swift`, held on `BasecampClient` so it outlives the per-call `AccountClient`), and `CommentsService.expandMentions(_:mentioning:)` / `createWithMentions(recordingId:content:mentions:)` (`swift/Sources/Basecamp/CommentsServiceExtensions.swift`). Extensions in the composite targets `BasecampMentions` (the comment composites and mention helpers) and `BasecampRecordingSummaries` (`summarize` and `CampfireIndex`), which `TargetPlan.swift` declares, §18 rule 5. The composite's own failures are a `RecordingSummaryError` rather than a `BasecampError` case, because a closed HTTP-shaped enum cannot express "under no Campfire you can currently see"; a constituent read that fails still throws its own `BasecampError`. The discovery cache is an actor whose load runs in an unstructured task, so it has no owner-attributed failure to re-run — the one deliberate simplification of the Go cache. Executes every case in `conformance/tests/recording_summary.json`. The nested decode card 39 settled is reproduced here by construction rather than by hand — every routed read decodes the whole typed model — so the top-level residue the three map-based ports declare does not exist in this port. **One divergence in the REFUSING direction, recorded rather than closed:** this SDK's generated `Person` declares `system_label`, which the model the reference decodes into does not, so a wrong-typed value there fails the read here and is an ignored unknown key there. Measured from the generated models rather than from a differential run, and left for its own unit of work alongside the other person-id and person-shape questions (card 39, card 34); it fails toward refusing a body rather than toward misreading one. |
| Rust | Ported (#882 stack). `RecordingsService::summarize(&RecordingRef)` routes on the same deliberate sets, published as `summarizable_recording_types()` / `summarizable_event_types()`; refuses `boost.*`; discovers a chat line's Campfire from the bucket's own Campfire first (the project dock, or the Ping read when the bucket is not a project) and the account-wide listing second, each cached ten minutes on the `Client` every `AccountClient` derives from and refreshed on a miss no more than once per 30 s, under one candidate budget; and reports "unresolved" only when every visible candidate answered 404. The composite's own verdicts travel as the typed cause of the returned `Error` — `RecordingSummaryError::of(&error)` — so `recording_unresolved` stays distinct from a read's `forbidden`/`not_found` and from `campfire_discovery_incomplete` without minting a taxonomy code (SPEC §6's set is closed). Mentions are read and written by `basecamp_sdk::mentions`, decoding the sgid envelope structurally (Marshal or JSON, both Rails layouts; unsigned). Placement is `rust/basecamp-sdk/src/services/recordings.rs` and `.../comments.rs` (§18 rule 5), with the discovery cache in `.../campfire_index.rs`. The Rust conformance runner executes every case of `conformance/tests/recording_summary.json`, so its `RUST_SKIPS` is empty. The nested decode card 39 settled is reproduced here by construction rather than by hand: every routed read deserializes the whole typed model, so a wrong-typed member the projection never reads fails the read exactly as it does in the reference, and the top-level residue the three map-based ports declare does not exist in this port. |

**The composite's own verdicts, and the coarse code each is classified under.**
A verdict is not an HTTP answer, so the identity — the sentinel, the exception
class, the `kind`/`reason` token — is what a consumer branches on, and §6's
closed taxonomy is not where it lives. But a CLI still turns something into an
exit status, and the ports reached that answer independently and diverged:
`campfire_discovery_incomplete` shipped as `api_error` in Python, Ruby, Rust and
TypeScript (exit 7) and as `usage` in Kotlin (exit 1), for the same condition,
with all 40 fixture cases green in every one of them — because the fixture
pinned `errorType` and said nothing about the code. Card 40 settled it:

| identity | code | exit | retryable |
|----------|------|------|-----------|
| `no_recording_type` | `usage` | 1 | no |
| `unknown_recording_type` | `usage` | 1 | no |
| `recording_unresolved` | `not_found` | 2 | no |
| `campfire_discovery_incomplete` | `usage` | 1 | no |
| `bucket_mismatch` | `usage` | 1 | no |

`usage` for incomplete discovery is one of only THREE coarse codes no HTTP
response can produce — the status mapping yields `auth_required`, `forbidden`,
`not_found`, `rate_limit`, `validation`, `limit_exceeded` and `api_error`, and
`network` and `ambiguous` are equally unreachable from a status. `usage` is the
one of those three that ALSO describes a call the SDK declined to complete,
which is why it and not the other two. A verdict the composite reached on its
own therefore can never be read back as a constituent read's own answer, which
is the property the composite exists to protect. Never `not_found`: nothing left
unsearched may be reported absent.

Retryability is a SEPARATE field and answers a different question: none of these
five verdicts is retryable, because each is deterministic for the same account
state and a retry loop would re-run the identical search forever. (Python ships
a sixth composite identity, `campfire_index_load_aborted`, which IS retryable
and is not a verdict: it reports a single-flight load abandoned by the caller
that owned it, and the next caller loads again. It exists in no other port.)

`usage` for a bucket mismatch is the second row the ports had to be brought
together on (card 41, after Rust shipped `not_found` and the other four
`usage`). `not_found` says the recording is not there, which is false: the read
FOUND it, in another bucket, and returned it, so nothing is absent. What failed
is the caller's pointer, which named a bucket the recording is not in — and that
is what `usage` means everywhere else in the taxonomy. Four ports already agreed,
but the argument is what settles it.

Go and Swift keep the verdict out of their error taxonomies and expose the
classification beside it (`basecamp.RecordingSummaryCode`,
`RecordingSummaryError.canonicalCode`), so a consumer of those SDKs gets the
same answer without the verdict becoming an HTTP-shaped error. Both are now
total over the five verdicts: in Swift the accessors are non-optional, so a
verdict added later must be classified or the build fails.

**What the fixture pins, and what it does not.** The fixture pins the code
alongside `errorType` on all five identities, which is what stops the next port
diverging silently: a port can still reach a different answer, but no longer
with a green suite. One thing is deliberately NOT pinned there and should not be
mistaken for covered. RETRYABILITY is not expressible in this fixture at
all: Go and Swift carry no
retryable flag on a composite verdict — the sentinel and the enum have no such
field — so an assertion on it could not be executed by two of the seven runners.
It is pinned instead by a unit test in each of the five SDKs whose verdicts do
carry the flag. A port that shipped one of these retryable would pass the shared
suite; only its own tests would catch it.

The behavioral contract worth restating across a port: the read for a type is
exactly one generated operation and the pointer's bucket is checked against the
read's (`ErrBucketMismatch`); the chat line loop stops at the first non-404
and returns it, so a 401/403/5xx never masquerades as "not here" (a
permission-denied 404 is by construction indistinguishable from absence, so
"unresolved" means "under no Campfire the caller can currently see" and the
error reports which cached candidates the refreshed sources dropped); nothing
left unsearched is ever reported absent; the mention reader counts every
`<bc-attachment>` whose sgid's envelope names a Person, quoted or nested, and
skips file blobs, gids that merely contain a Person gid, and undecodable
sgids; and the writer deduplicates on the exact `attachable_sgid` the people
read returned — never on the person id an existing tag's sgid decodes to.
That is deliberately narrower than "never repeats a person": an sgid's
signature cannot be verified client-side, so an existing tag naming the
right id proves nothing, and treating it as proof would let a forged or
stale tag in caller-supplied content suppress the real mention. A port that
deduplicates by person id reintroduces that defect. The comparison is made
on the attribute's DECODED value, and the decoder's fidelity to the
reference is load-bearing for it: a port can implement the exact-match rule
faithfully, hand the attribute to its platform's HTML5 unescaper, and still
be exploitable — HTML5 drops a C0 control character to the empty string, so
`sgid="<real sgid>&#1;"` in caller-supplied content unescapes to exactly the
real sgid and suppresses the mention (Python's port was, until fixed). The
reference emits the character, so the value differs and the mention is
written; a port's unescaper must do the same, or compare the raw attribute.

### Filing Waits

Moving or copying a recording into another project, and waiting for Basecamp
to finish it, is implemented in all seven SDKs, Go first as the reference the
others ported against (`go/pkg/basecamp/filing_wait.go`). Each SDK's move-and-wait
and copy-and-wait starts the filing with one MoveRecording or CopyRecording
call, because each new copy makes another. That call is a keyed POST like any
other (§13 "Idempotency Keys"), so the SDK resends it only under the call's one
key, to an origin known to honour keys, which can't file it twice; to any other
origin it is sent once. The wait then polls GetFiling with backoff (250 ms
doubling to 2 s) until the filing completes or fails, or a caller-bounded wait
ends (a minute by default). The outcome is one of four, named alike in every SDK
by the fixture vocabulary:
`filing_refused` (a 4xx answer other than a 409 or 410, or a refusal before the
request was sent: nothing was filed, so trying again is safe),
`filing_may_have_started` (a 5xx or a dropped connection on the start, or a 409
or 410, which Basecamp answers a move or copy with only about its key (§13
"Refusals"): it, or an earlier request under its key, may have been filed),
`filing_failed` (Basecamp reported it failed) and `filing_unsettled` (still
pending or processing when the wait ended, or a GetFiling that failed,
carrying the filing so a caller can poll it). Only a refusal lends its cause's
code and retryability: a 404 from a poll or a 503 on a start that may have
filed must not read as an invitation to start again. The outcome is read from
the start's last answer alone, so one gap is open: a start whose first answer was
lost, resent to an origin that honours keys and then refused with another 4xx
(a 403, 404 or 429), reads as `filing_refused` though its first send may have
filed. Each SDK also carries the
table from a recordable type, and its parent's type, to the kind of container
a filing names as `filing_destination_id`, by dock name.

They are composites in §18's sense, held to its rules: every request is a
generated operation under its own hook identity (1, 3), composition only (2),
fixture coverage (4) in `conformance/tests/recordings_filing_wait.json`,
executed by every runner, and placement in each SDK's hand-written layer (5);
rule 6 does not arise. The caller's request options reach the start and every
poll (7), unchanged: a poll follows the write rather than preceding one, so the
revalidating-read override does not apply. The waits are wall-clock bounded and cannot be
expressed as a static fixture, so the wait-ends case is pinned in each SDK's
native tests rather than the fixture. In Go the context bounds a GetFiling in
flight as well; elsewhere the bound is checked between polls, and a poll
already sent finishes under the client's own request timeout and retry
policy, so a wait can run past its bound by at most one poll. Cancelling the caller's
task is cancellation in Python's asyncio and in Kotlin's coroutines, and is
left as the language delivers it rather than converted into `filing_unsettled`:
a caller who needs the filing back passes the wait's own timeout, which ends
in `filing_unsettled` with the filing. Swift's cancellation is an ordinary
thrown error, Go's is the context the wait already watches and TypeScript's is
the call's `signal`, which ends a sleep as well as a poll, so all three report it
as `filing_unsettled`.

| SDK | Filing waits |
|-----|--------------|
| Go | `RecordingsService.MoveAndWait` / `CopyAndWait` with `FilingWaitOptions.Timeout` or the context's deadline; errors `*FilingRefusedError` (unwraps), `*FilingMayHaveStartedError`, `*FilingFailedError`, `*FilingUnsettledError` (neither unwraps); `FilingContainerFor` |
| TypeScript | `client.recordings.moveAndWait` / `copyAndWait` (`typescript/src/services/filing-wait.ts`, wired through `recordings-extensions.ts`), `{ timeoutMs }`; rejects with a `FilingError` subclass carrying `kind` and `cause`, not a `BasecampError`; `filingContainerFor` |
| Ruby | `recordings.move_and_wait` / `copy_and_wait` (prepended in `recordings_extensions.rb`, loop in `Basecamp::FilingWait`), `timeout:` in seconds; raises a `Basecamp::FilingError` subclass, outside `Basecamp::Error`, with the cause as `cause`; `Basecamp::FilingWait.container_for` |
| Python | `recordings.move_and_wait` / `copy_and_wait`, sync and async (`python/src/basecamp/services/filing_wait.py`), `timeout=` in seconds; raises a `FilingError` subclass, outside `BasecampError`, with the cause as `__cause__`; `filing_container_for` |
| Kotlin | `recordings.moveAndWait` / `copyAndWait` (`services/FilingWait.kt`), `timeout: Duration?`; throws `BasecampException.FilingFailure`, whose `reason` is the vocabulary — a subclass because the hierarchy is sealed, as `RecordingSummaryFailure` is; `FilingContainer.of` |
| Swift | `recordings.moveAndWait` / `copyAndWait` (`swift/Sources/Basecamp/FilingWait.swift`, in the `BasecampRecordings` target), `timeout: TimeInterval?`; throws `FilingError` (`refused`, `mayHaveStarted`, `failed`, `unsettled`), not a `BasecampError`; `FilingContainer.of` |
| Rust | `RecordingsService::move_and_wait` / `copy_and_wait` (`services/filing_wait.rs`), `FilingWaitOptions`; an `Error` carrying a `FilingError`, matched with `FilingError::of`, whose only exposed source is a refusal; `FilingContainer::of` |

### Retry Strategy (§7)

| SDK | Retry behavior |
|-----|---------------|
| TypeScript | Three-gate: POST retries only when `idempotent: true`. Retries on `retry_on` set from metadata to each operation's declared `max`, with the retry loop beneath the openapi-fetch middleware chain as the client's custom `fetch`. Network errors retry under the same idempotency gate; caller aborts and request timeouts are terminal. |
| Kotlin | Three-gate for both HTTP status and network-error retries: POST retries only when `idempotent: true`, full exponential backoff. Network errors retry through the same eligibility gate; the whole-request timeout (Ktor's `HttpRequestTimeoutException`) is deliberately not retried. |
| Go | Generated operation path retries operations classified idempotent at generation time — GET/HEAD by method, plus any operation carrying `x-basecamp-idempotent` (naturally-idempotent PUT/DELETE mutations like `UpdateProject`/`TrashProject`, and flagged-idempotent POSTs like `CompleteTodo`) — with exponential backoff; non-idempotent operations (e.g. `CreateTodo`) are single-attempt. The separate hand-written `doRequestURL` helper remains GET-only for ordinary retries, with a mutation-specific single re-attempt after successful 401 token refresh. Both paths run on the same caller cap: `pkg/basecamp` passes `WithMaxRetries` through to the generated client as a `RetryConfig`, with `BaseDelay` clamped at the §7 backoff ceiling (#718). Until it did, the sentence below this table was false for Go's **retry-eligible** typed operations — they used `min(3, op_max)`, the generated default, whatever the caller asked for. Non-idempotent operations were never affected: `doWithRetry` forces one attempt for them before it reads the config at all. |
| Ruby | Simplified: only GET retries. All non-GET methods never retry. Governed GETs gate status retries on the declared `retryOn` and bound attempts by `min(config.max_retries, operation max)`; ungoverned traffic (no operation ID: `get_absolute`, OAuth) keeps the taxonomy-driven status contract, under the same floored caller cap. |
| Python | Three-gate, sync and async: `_mutation()` retries only when `behavior-model` metadata classifies the operation retryable, so non-idempotent POSTs are single-attempt; GETs always retry. Gate 3 uses the operation's declared `retry_on` and `max`. Non-Smithy traffic (`get_absolute()`, Launchpad authorization) passes no operation id and keeps the pre-Smithy contract. |
| Swift | Three-gate: retries when the method is naturally idempotent (GET/HEAD/PUT/DELETE) or the operation is marked `idempotent: true`; non-idempotent POSTs make a single attempt. Gate covers both HTTP status and network-error retries, so Swift *does* retry network errors, gated by idempotency. |
| Rust | Three-gate, driven by the generated route table: each operation's full `(max, base_delay_ms, backoff, retry_on)` tuple and idempotency flag reach the transport, so POST retries only when `idempotent: true` and status retries run to the declared set and ceiling. Network errors retry under the same idempotency gate; a per-attempt transport timeout is terminal. The caller's `max_retries` is a total-attempt cap floored at one and intersected with the operation's `max`. |

The table above describes **Gate 1 and Gate 2** — *whether* an operation retries. Gate 3's parameters
are tracked separately: all seven SDKs gate status retry on the declared `retryOn` (Ruby for governed
GETs), and every SDK with a numeric caller cap — Go, Python, Kotlin, Ruby, and Rust — honors a caller
asking for *fewer* attempts than an operation declares; TypeScript and Swift expose no such cap.
See the Gate 3 consumption table in §7 above.

### Integer Precision (§10)

| SDK | Precision |
|-----|----------|
| Go | Full 64-bit (`int64`) |
| Rust | Full 64-bit (`i64`) |
| Ruby | Full arbitrary precision (Ruby Integer) |
| Kotlin | Full 64-bit (`Long`) |
| Swift | Platform-width `Int` (64-bit on all supported platforms). Generated models use `Int`, not `Int64`. |
| TypeScript | 53-bit (`Number`). Node >=22.12 can decode larger IDs losslessly as `bigint`, but that would break the number-typed API surface; waiver 1B.6 retains the limitation. |

### Pagination Metadata (§8)

| SDK | ListResult | total_count | truncated |
|-----|-----------|------------|-----------|
| TypeScript | `ListResult<T>` extends Array | yes | yes |
| Kotlin | `ListResult<T>` | yes | yes |
| Swift | `ListResult<T>` | yes | yes |
| Go | Typed `*XxxListResult` with `Meta ListMeta` | yes | yes |
| Python | `ListResult(list)` with `meta ListMeta` | yes | yes |
| Ruby | Lazy `ListEnumerator` (Enumerator subclass) with `meta ListMeta` | yes | yes (final after enumeration completes) |
| Rust | `ListResult<T>` with `meta: ListMeta` (`total_count`, `truncated`, `next_url`); the per-page cursor on `Page<T>` | yes | yes |

### Error Message Truncation Unit (§9)

| SDK | Unit | Method |
|-----|------|--------|
| Go | bytes | `len(s)` |
| Ruby | bytes | `s.bytesize` |
| Rust | bytes | `s.len()`, cut back to a char boundary |
| TypeScript | UTF-16 code units | `s.length` |
| Swift | Character count | `s.count` |
| Kotlin | UTF-16 code units | `s.length` |

For ASCII text (all conformance test fixtures today), these are equivalent.

### Client Topology (§3)

| SDK | Structure |
|-----|----------|
| Go | `Client` → `AccountClient` → Services (two-tier) |
| Ruby | `Client` → `AccountClient` → Services (two-tier) |
| Kotlin | `Client` → `AccountClient` → Services (two-tier) |
| Swift | `Client` → `AccountClient` → Services (two-tier) |
| Rust | `Client` → `AccountClient` → Services (two-tier) |
| TypeScript | Flat — all services on a single `BasecampClient` object (valid language adaptation) |

### Service Coverage (§5)

Counts are of accessors actually wired onto the client, against §5's canonical
roster. The Kotlin and Swift rows are marked, because §5's roster is derived from
exactly those two files and a restatement of a gated value has to be gated too.
Of the other five, Python's, Ruby's and TypeScript's are each held by that SDK's
own accessor-roster test, which derives the roster from its generated services
directory and fails both when an accessor is missing and when one outlives its
service; Go's and Rust's are read by `make check-service-inventory-parity` — Go's
including the three carve-outs its row states, which that gate fails if they
stop applying, and Rust's from its generated `accessors.rs`, so there is no
hand-written wiring for a roster test to check.
The parity gate reads the generated service directories, which is what each
generator emitted rather than what the client exposes: reachability is the axis
the per-SDK tests add, and it is per-SDK by nature, the thing checked being that
SDK's own hand-written file.

| SDK | Account-scoped services |
|-----|------------------------|
| Swift | `59` — full canonical set (`Generated/Accessors/`, one generated file per service target; one of §5's two sources) <!-- @service-count --> |
| Kotlin | `59` — full canonical set (`ServiceAccessors.kt`, generated; §5's other source). Eight accessors expose handwritten composites that subclass their generated service — `cards`, `comments`, `documents`, `recordings`, `schedules`, `todolists`, `todos`, `uploads`, per the generator's `HAND_WRITTEN_SERVICES` — and the rest are the generated classes directly. The accessor set is identical either way, which is why §5 derives from this file regardless <!-- @service-count --> |
| Ruby | 59 — full canonical set. Held by its own accessor-roster test (`ruby/test/basecamp/accessor_inventory_test.rb`, added in #755) deriving the roster from `lib/basecamp/generated/services/`, so the next unwired service fails rather than going unnoticed. The seven hand-written composites are `prepend`ed onto their generated classes rather than subclassing them, so every accessor's class is the generated constant exactly — the five write composites, plus `recordings` and `comments` for the recording-summary and mention helpers (Appendix F), which is the count `ruby/lib/basecamp.rb`'s `on_load` hooks hold. |
| TypeScript | 59 — full canonical set, on the flat client alongside `authorization` (no `AccountClient` tier; see Client Topology above). Held by its own accessor-roster tests (`typescript/tests/accessor-inventory.test.ts` and `tests/types/accessor-inventory.test-d.ts`, added in #755) deriving the roster from `src/generated/services/`. Four hand-maintained renderings, so two instruments: the imports and `defineService` calls are resolved on a constructed client, the `index.ts` export blocks get their own assertion (a missing export is invisible at runtime to an in-repo importer and only bites a consumer), and the `BasecampClient` interface is asserted type-level, the factory returning `client as BasecampClient` so no runtime check can see it. Eight accessors expose hand-written composites that subclass their generated service, which the class assertions allow for: `todos`, `todolists`, `cards`, `documents`, `uploads`, `schedules`, and — since the recording-summary port — `comments` and `recordings`. Named rather than counted, because a count is stale the moment a composite is added and nobody re-reads an inventory row to notice. |
| Go | 58 accessors. One service is folded rather than missing: `clientVisibility`'s sole operation is `RecordingsService.SetClientVisibility`. `timesheets` is spelled `Timesheet` (singular). Capability is 59/59; the surface is not. Hand-written service wrappers around the generated OpenAPI client — not fully generated. |
| Python | 59 — full canonical set. `gauges` and `my_notifications` were a wiring gap rather than a fold, and were wired in #732; the same change added an accessor-inventory test (`python/tests/test_client.py`) deriving its roster from `generated/services/`, so the next unwired service fails rather than going unnoticed. Sync and async agree exactly. |
| Rust | 59 — full canonical set; `accessors.rs`, generated, read by `make check-service-inventory-parity` |

No row rests on a dated hand-verification any more. The 2026-08-13 sweep of the
accessor declarations (Go `AccountClient` methods, Ruby `Client#for_account`
accessors, TS `defineService` calls) was the backstop for Ruby and TypeScript,
and #755 retired it: both rosters are now re-derived from their generated
directories on every `make rb-check` and `make ts-check`, as #732 did for Python
on `make py-check`. A dated number is a constant that rots, and each of these
seven counts is now restated by something that recomputes it.

### ETag Caching (§17)

Opt-in everywhere it exists, and absent from three SDKs by design rather than by omission (§17 says a new implementation may defer it).

| SDK | Status |
|-----|--------|
| TypeScript, Go, Swift | Implemented; key formats differ per §17 "Cache Key" |
| Ruby, Kotlin | Not implemented (Ruby callers add `faraday-http-cache` to the injected Faraday stack) |
| Rust | Not in the first landing; tracked as a follow-up. The §17 constants apply unchanged when it lands |

### Event Feed Connector Scenario Lane (§23)

Tier-2 scenarios drive the real transport adapter over an in-process loopback cable server
wherever a lightweight one exists, with only the Clock faked; divergences are compensated
by named tier-3 tests.

| SDK | Tier-2 scenario lane | Compensation / note |
|-----|----------------------|---------------------|
| Go | Real default transport against an in-process loopback ws server; fixtures consumed as data | Full-jitter formula additionally pinned exactly via an injected deterministic rand source (tier 3) |
| TypeScript | Real transport under MSW `ws` interception | Default transport must use the global `WebSocket` (Node ≥ 22), never the `ws` package. The global API exposes no read limit, so the `max_frame_bytes` cap is enforced at message receipt — before any parse, decode, or queueing — rather than during the read: the allocation itself cannot be pre-bounded on this lane (accepted, documented divergence); an injected `transport` MAY provide true bounded reads |
| Python | Real transport over an in-process `websockets` loopback | Connector transport ships under an optional `stream` extra |
| Ruby | Real transport over a `websocket-driver` loopback | `websocket-driver` becomes a runtime dependency |
| Kotlin | jvmTest-only: real ktor ws client against a test-scoped server (`MockEngine` cannot mock WebSockets) | State machine mirrored in commonTest tier 3 for the four acceptance scenarios |
| Swift | Fake-transport-driven scenarios (no in-process ws server without adding SwiftNIO) | macOS-gated tier-3 `URLSessionWebSocketTask` adapter contract test proves the real adapter honors the transport contract (verbatim frames, close mapping) |
| Rust | Deferred — the §23 connector is not in the first Rust landing; the `event-feed` feature exists (off) so enabling it later is additive | Tracked as a follow-up card |

Outside Go, jitter is asserted only as a `{min, max}` envelope — a degenerate RNG
(always-0 is legal full-jitter output) is caught only by Go's formula pin. Documented
divergence, accepted.
