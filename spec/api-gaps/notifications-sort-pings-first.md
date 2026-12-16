---
gap: notifications-sort-pings-first
status: partial-coverage
detected: 2026-08-05
sdk_demand: low
bc3_pr: 12396
bc3_refs:
  introduced_in: "pings-sort-preference (BC3 #12396, merged 98eb24b22f)"
  routes:
    - GET /:account_id/my/notifications.json
    - PUT /:account_id/my/notifications.json
    - POST /:account_id/my/notifications.json
    - DELETE /:account_id/my/notifications.json
    - PUT /:account_id/my/notifications/snooze.json
  controllers:
    - app/controllers/my/notifications_controller.rb
    - app/controllers/my/notifications/snoozes_controller.rb
  views:
    - app/views/api/my/notifications/show.json.jbuilder
  related_existing_api:
    - GetMyNotifications (a DIFFERENT endpoint — /my/readings.json, the feed)
    - UpdateQuestionNotificationSettings (the only notification-settings operation modelled, unrelated)
---

# The notification settings resource, and its new `sort_pings_first` field

## What's missing

**`GetMyNotifications` is not this endpoint.** Read that first, because the name
collision is the whole trap here. The SDK's `GetMyNotifications` points at
**`/{accountId}/my/readings.json`** (`spec/basecamp.smithy`) — the notification
*feed*, a list of things that happened. The endpoint BC3 #12396 changed is the
separate notification *settings* resource, **`/{accountId}/my/notifications.json`**,
which is a single object describing how the user wants to be notified. The SDK
modelled **nothing** for it when this was detected (see "Absorbed in part" below).
The only other notification-settings
operation in the spec is `UpdateQuestionNotificationSettings`, which is about a
single question's check-in subscribers and is unrelated. Anyone matching on the
operation name will conclude this is already covered; it is not.

The settings resource has existed for a while and was never modelled. What
#12396 adds is a new field on it and a way to write that field:

- **`sort_pings_first`** (boolean) on the payload, alongside the existing
  `state`, `hide_badge_counts`, and the conditional `refresh_in` / `refresh_at`
  pair — `app/views/api/my/notifications/show.json.jbuilder`.
- **`My::NotificationsController#update`**, which persists exactly that one
  field: `@notifications_setting.update! sort_pings_first:
  params.require(:sort_pings_first)`, then renders `show`. `require` means the
  key is mandatory, not optional.

The controller also already had `create` (turn notifications on) and `destroy`
(turn them off), both rendering the same `show` payload for JSON. Neither of
those two is modelled.

bc3 documents **none** of this — there is no `doc/api/sections` entry for the
notification settings resource, so no row appears in `spec/bc3-routes.json` and
the route-parity gate sees nothing. But it renders under `app/views/api`, which
is the second half of bc3's API-ness test (drawn *and* renderable under
`restrict_view_paths_to_api_root`), so it is real API surface. That combination —
renderable but undocumented — is exactly `partial-coverage`.

## Why it matters

Low demand, recorded for correctness rather than urgency. The reason it is worth
a brief at all is the name collision: `GetMyNotifications` reads like coverage of
`/my/notifications.json` and is not, so a future reader triaging notification
work can easily mis-scope it. Writing that down is the point.

The field itself is a genuine user preference — whether pings sort above other
notifications — and an integration that manages a person's notification setup
(onboarding automation, a preferences-sync tool) could not read or set it, or
read the notification on/off state, through the SDK.

## Suggested API shape

bc3 should document the resource before the SDK models it; the shape below is
what the controller and view already do, not a proposal for new behaviour.

- `GET /{accountId}/my/notifications.json` → 200, an object with `state`,
  `hide_badge_counts`, `sort_pings_first`, and `refresh_in` / `refresh_at`
  present only while notifications are snoozed.
- `PUT /{accountId}/my/notifications.json` with `{"sort_pings_first": true}` →
  200 and the full settings object. The key is required.
- `POST` (on) and `DELETE` (off) both return the same object for JSON callers.

Note the conditional pair: `refresh_in` and `refresh_at` are emitted only when
`off_until` is set, so both must be modelled optional. `hide_badge_counts` is
the *negation* of the underlying `show_badge_counts?` — model the wire spelling,
not the column.

## Implementation notes for BC3

- Document the resource in `doc/api/sections/`, most naturally a new section or
  an addition to the existing "my" surface, covering all four verbs and the
  conditional snooze fields. Without a `doc/api` bullet the route stays invisible
  to `spec/bc3-routes.json` and so to the SDK's parity gate.
- Consider whether `update` should accept a sparse body. `params.require` makes
  `sort_pings_first` mandatory, so a caller cannot PUT the resource to change
  nothing, and a future second writable field would need a decision about
  omission semantics rather than inheriting one.
- The migration history is worth noting for anyone reading the range: the column
  arrived as `sort_pings_and_mentions_first` (`9cf4e17817`), was split
  (`09ff95f35d`), renamed (`0e015cacd6`), then re-landed as `sort_pings_first`
  outright (`8c5af3956f`) with the default flipped after the rename
  (`2480131f78`). Only the final name is on the wire.
- As of the 2026-08-11 repin: the bullet above is the route that
  reached master, but it is not the only spelling of these commits in history —
  the same work was carried in parallel on `unify-pings-notifications` (BC3
  #12279: `83eb14da06c` twin of `5561c42106`, `f127e52c1f5` near-twin of
  `0e015cacd6`, still carrying the rename-migration route that `8c5af3956f`
  abandoned) and on `sidebar-sort-server-preference` (BC3 #12397:
  `817fdb9c50c`, `e0b54c027c1`, `54c96fc0de0`). Both merged after #12396 had
  already landed identical content, so they reached master tree-same: zero wire
  delta, and default `git log` path filtering hides them. Anyone tracing these
  SHAs should resolve them to this entry, not to a second contract.

## SDK absorption plan when this lands

- Model the settings resource as its own operations — `GetMyNotificationSettings`
  and `UpdateMyNotificationSettings` are the names that do not collide with
  `GetMyNotifications`. Do **not** extend `GetMyNotifications`; it is a different
  path returning a different kind of thing.
- Tag them in `spec/overlays/tags.smithy`. `MyNotificationsService` already
  exists as a generated service for the readings family, so the tag can reuse it
  — but say so deliberately in review, because grouping settings with the feed is
  the same conflation this brief exists to prevent.
- `hide_badge_counts` and the optional `refresh_in`/`refresh_at` need fixtures
  covering both the snoozed and not-snoozed shapes; a fixture that only ever
  shows the snoozed form would make two optional fields look required.
- Update the counts in `SPEC.md`, `SECURITY.md` and
  `scripts/check-idempotency-parity` — a PUT is naturally idempotent and lands in
  both the idempotent and union counts.

## Absorbed in part (2026-12-12)

The read and the update are modelled: `GetMyNotificationSettings` and
`UpdateMyNotificationSettings`, with the shape above, on `MyNotificationsService`.
Grouping them with the feed is deliberate: callers look for both under
notifications, and the operation names and docs keep the two apart. `state` is an
open enum, `NotificationSettingsState`.

This was deferred on 2026-08-06 until bc3 documented the resource, because an
undocumented route needs a `sdk_routes_absent_from_bc3_docs` waiver. It went ahead
without that because the Basecamp iOS app needs the read now, and the evidence is
checkable without docs: bc3's own API tests cover both actions on the API host
(`test/api/my/notifications_controller_api_test.rb`). The waivers cite them.

## Absorbed: on and off (2026-12-15)

`POST` (turn on) and `DELETE` (turn off) are modelled as `EnableMyNotifications`
and `DisableMyNotifications`, on the same service, for the Basecamp Android app.
Both answer the same settings object. bc3's API test covers neither action;
`test/controllers/my/notifications_controller_test.rb` drives both ("enable
notifications", "disable notifications"), and the waivers cite it.

## Absorbed: the snooze (2026-12-15)

`PUT /my/notifications/snooze.json` is modelled as `SnoozeMyNotifications`, on
the same service, for the Basecamp Android app. It takes `duration` in seconds
and answers the settings object. BC3 #15096 opens the route to every API client
(before it, only to trusted first-party ones), and brings the `doc/api` section
and the API test; the waiver cites it.

Still open, hence `partial-coverage`:

- The `doc/api` section above comes with BC3 #15096. When it lands, delete the
  five waivers.
