---
gap: recording-bubble-up-write
status: absorbed-in-sdk
detected: 2026-09-02
sdk_demand: medium
bc3_pr: 15046
smithy_refs:
  - "CreateBubbleUp operation"
  - "DeleteBubbleUp operation"
  - "CreateBubbleUpInput.at member"
  - "GetBubbleUp operation"
  - "BubbleUpStatus structure"
bc3_refs:
  introduced_in: master
  routes:
    - POST /:account_id/recordings/:recording_id/bubble_up.json
    - DELETE /:account_id/recordings/:recording_id/bubble_up.json
    - GET /:account_id/recordings/:recording_id/bubble_up.json
  controllers:
    - app/controllers/recordings/bubble_ups_controller.rb
  related_existing_api:
    - GetBubbleUps (the /my/readings/bubble_ups.json list — see bubble-ups-surface)
    - CreateBookmark (the per-recording bookmark toggle this write surface mirrors)
---

# Recording Bubble Up write surface (create / delete, with scheduled `at`)

## What's missing

The per-recording **write** side of Bubble Up — bubbling a recording up (the
BC5 successor to "save") and popping it back down — had no SDK coverage.
[[bubble-ups-surface]] absorbed only the **read** side (the account-user
`GET /my/readings/bubble_ups.json` list and the notification counts); it did not
touch the per-recording actions. Two operations, both answering **204 No
Content** with no body from `Recordings::BubbleUpsController`:

- **`POST /recordings/{id}/bubble_up.json`** — bubbles the recording up for the
  current user. Takes an **`at`** body field controlling timing: `"now"`
  bubbles up immediately, and a scheduling keyword (`"today"`, `"tomorrow"`,
  `"weekend"`, `"next_week"`) or an ISO8601 date (e.g. `"2026-09-10"`) schedules
  it. **bc3 currently requires `at`**: `Reading::Bubbleupable#bubble_up`
  routes `"now"` to `bubble_up_now`, but any other value (including a nil from
  an omitted param) flows to `Reading::BubbleUpSchedule#bubble_up_at=`, whose
  `else` branch calls `Date.iso8601(value)` — and `Date.iso8601(nil)` raises.
  So callers must send `"now"` for the immediate case; the SDK models `at`
  optional (not `@required`) so a future bc3 `params[:at] ||= "now"` makes
  omission mean "now" with no SDK change. Idempotent: re-bubbling an
  already-bubbled recording is set-membership and still returns 204.
- **`DELETE /recordings/{id}/bubble_up.json`** — pops the current user's
  bubble-up. Idempotent: popping an absent bubble-up also returns 204.

`bubble_up` is drawn in `concern :recording_actions` (config/routes.rb:232),
included flat at the CANONICAL `resources :recordings` (:276) and separately
bucket-scoped at :918 — the same family as `resource :position` / `:spotlight`
/ `:pin`, all of which the SDK already models flat.

## The per-recording status GET (absorbed)

`GET /recordings/{id}/bubble_up.json` (the `show` action) was the remaining
gap. `Recordings::BubbleUpsController#show` rendered
`app/views/recordings/bubble_ups/show.json.jbuilder`, outside `app/views/api/`.
bc3's API boundary is not route scope: `api_request?` keys on the API host, and
`restrict_view_paths_to_api_root` then limits view lookup to `app/views/api/`,
so the API host answered an empty `204` though a to-do list's JSON hands out
that URL as `bubble_up_url`.

BC3 #15046 (`7bb7af54bed`) added
`app/views/api/recordings/bubble_ups/show.json.jbuilder` and its `_state`
partial, rendering the same body on both hosts:

```json
{ "bubbled": false, "bubble_up_at": null }
```

`bubbled` is always present (false when the user has no reading of the
recording); `bubble_up_at` is the ISO8601 time a scheduled bubble-up resurfaces
it, or `null`. A recording bubbled up now answers `true`/`null`, one scheduled
for later `false`/its time. The shape this entry once guessed,
`{ "bubbled_up": … }`, was not what bc3 renders.

## Why it matters

Bubble Up is the BC5 successor to the BC4 "save forever" `memories` collection.
Without the write ops a custom integration cannot bubble a recording up (nor
schedule one) or pop it back down, and there is no client-side workaround — the
relationship is private per-user and only reachable through these actions.

## Suggested API shape

- `CreateBubbleUp` → `POST /recordings/{recordingId}/bubble_up.json`, `204`,
  optional `at: String` body field, `@basecampIdempotent` (re-bubbling is
  set-membership; safe to retry).
- `DeleteBubbleUp` → `DELETE /recordings/{recordingId}/bubble_up.json`, `204`,
  no body, `@basecampIdempotent` (delete-of-absent is also `204`).
- `GetBubbleUp` → `GET /recordings/{recordingId}/bubble_up.json`, `200`,
  `BubbleUpStatus { bubbled, bubble_up_at }`.

## Implementation notes for BC3

Shipped: create and destroy (`head :no_content`) and, since BC3 #15046, the
API-root render path for `show`. Documenting the three in `doc/api/` would let
`check-bc3-route-parity` drop the `sdk_routes_absent_from_bc3_docs` waivers
these operations carry.

## SDK absorption plan when this lands

**Absorbed.** `BubbleUpsService` models `CreateBubbleUp` (with the optional
`at`), `DeleteBubbleUp` and `GetBubbleUp`; the `BubbleUps` tag resolves to
`BubbleUpsService` in every generator via the default fallback (zero
overrides). Both mutations are flagged idempotent and covered by idempotency
conformance cases; `GetBubbleUp` is readonly. The Go wrapper's
`AccountClient.BubbleUps()` has `Create`, `Delete` and `Get`, and `paths.json`
carries cases for create (with and without `at`), delete and get, dispatched in
all seven runners.

`GetBubbleUp` is also a `BubbleUp` link action, so every SDK reads a
`bubble_up_url` with a `GetBubbleUpByLink` sibling. A recording's link
(`Recording`, `Todolist`, `SearchResult`) answers it. A notification's names a
reading (`my_reading_bubble_up_url`), and `My::Readings::BubbleUpsController`
has no `show`, so that link answers the read `404 Not Found`; POST and DELETE
work on both.

The three flat routes are waived in `spec/bc3-route-allowlist.yml`
(`sdk_routes_absent_from_bc3_docs`), since bc3's `doc/api` documents none of
them yet.
