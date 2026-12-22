# API Gap Registry

Each markdown file in this directory describes a BC5 user-visible feature or
contract that ships without (or with incomplete) JSON API coverage. The
registry is the SDK side of the [SDK ↔ BC3 coordination](../../COORDINATION.md):
the BC3 parity plan owns server-side delivery; entries here track each gap
from detection through absorption. Status changes flow through git history,
making the absorption journey publicly auditable.

## Lifecycle

1. **Detect**: a gap is identified — by the API gap detector
   (`make detect-api-gaps`), by editorial review of the BC3 parity plan, or
   by an SDK consumer raising a request. A starter entry gets generated or
   authored.
2. **Address**: BC3 ships a JSON API contract for the gap. Entry frontmatter
   updates to `addressed-in-bc3-pr-N`.
3. **Absorb**: SDK opens a follow-up PR adding the Smithy operations and
   regenerated SDK code. Frontmatter updates to `absorbed-in-sdk` with
   Smithy structure refs. Surfaces the architecture deliberately keeps
   outside the OpenAPI spec (OAuth, SPEC §16) can never take this step —
   they close as `covered-outside-spec` instead, pointing at the covering
   hand-written surface via `bc3_refs.related_existing_api`.
   An entry may reach `absorbed-in-sdk` ahead of step 2 when the SDK models
   a contract from an open BC3 PR: the status says what the SDK has done,
   and the entry's `bc3_pr` and its "What's missing" section say what callers
   get until that PR deploys: a 404 for the new routes of
   [first-party-endpoints](first-party-endpoints.md), and today's events for a
   range in [activity-timeline-filters](activity-timeline-filters.md).
4. **Archive**: entries more than a year past `absorbed-in-sdk` may be moved
   to `archive/` for tidiness; they remain readable as historical record.

## Statuses

| Status | Meaning |
|---|---|
| `no-json-contract` | Detected gap; no JSON API exists yet. |
| `partial-coverage` | Some elements exist (partial, render path) but doc and/or Smithy are missing. |
| `ambiguous` | BC3 has not yet classified whether this is API-shaped or UI-only. |
| `confirmed-not-api-resource` | BC3 confirmed UI-only / not part of the API surface; entry retained as classification record. |
| `addressed-in-bc3-pr-N` | BC3 has shipped a JSON API contract; SDK absorption pending. |
| `absorbed-in-sdk` | SDK has absorbed the contract via Smithy + regenerated code. |
| `covered-outside-spec` | Terminal. Contract shipped upstream and covered by the SDK's sanctioned hand-written surface (`bc3_refs.related_existing_api`); deliberately outside the OpenAPI spec, so `absorbed-in-sdk` can never apply. |

## Entries (current)

| Gap | Status | BC3 plan phase | SDK demand |
|---|---|---|---|
| [calendar](calendar.md) | absorbed-in-sdk | 3b | medium |
| [scratchpad](scratchpad.md) | absorbed-in-sdk | 3b | medium |
| [step-top-level](step-top-level.md) | absorbed-in-sdk | 3b | low |
| [everything-aggregates](everything-aggregates.md) | absorbed-in-sdk | 3c | high |
| [activity-timeline](activity-timeline.md) | absorbed-in-sdk | 3d | high |
| [activity-timeline-filters](activity-timeline-filters.md) | absorbed-in-sdk | n/a | high |
| [recordable-subtypes-doc](recordable-subtypes-doc.md) | partial-coverage | 3a | medium |
| [stack-doc-and-smithy](stack-doc-and-smithy.md) | confirmed-not-api-resource | 3b | medium |
| [search-filter-additions](search-filter-additions.md) | absorbed-in-sdk | 3e | medium |
| [rich-text-project-attachable](rich-text-project-attachable.md) | no-json-contract | 3e | low |
| [recording-bubbleupable-field](recording-bubbleupable-field.md) | no-json-contract | 3e | low |
| [todoset-completed-list-visibility](todoset-completed-list-visibility.md) | ambiguous | 3a | low |
| [memories-emptied-regression](memories-emptied-regression.md) | absorbed-in-sdk | launch | high |
| [campfire-line-edit](campfire-line-edit.md) | absorbed-in-sdk | post-train | medium |
| [todoset-direct-todo-create](todoset-direct-todo-create.md) | absorbed-in-sdk | post-train | medium |
| [schedule-recurrence-writes](schedule-recurrence-writes.md) | partial-coverage | post-train | medium |
| [dock-tool-create-contract](dock-tool-create-contract.md) | absorbed-in-sdk | launch | medium |
| [upload-new-version](upload-new-version.md) | absorbed-in-sdk | post-train | medium |
| [upload-create-subscriptions](upload-create-subscriptions.md) | addressed-in-bc3-pr-14348 | n/a | low |
| [todolist-reposition](todolist-reposition.md) | absorbed-in-sdk | pre-BC5 | medium |
| [rich-text-attachments-coverage](rich-text-attachments-coverage.md) | absorbed-in-sdk | n/a | medium |
| [visible-to-clients-on-creates](visible-to-clients-on-creates.md) | absorbed-in-sdk | post-train | medium |
| [external-links-doors](external-links-doors.md) | partial-coverage | post-train | low |
| [my-bookmarks](my-bookmarks.md) | absorbed-in-sdk | master | medium |
| [my-drafts](my-drafts.md) | absorbed-in-sdk | master | medium |
| [my-assignments-priorities](my-assignments-priorities.md) | absorbed-in-sdk | master | medium |
| [dock-tool-visible-to-clients](dock-tool-visible-to-clients.md) | absorbed-in-sdk | post-train | low |
| [card-table-wormholes](card-table-wormholes.md) | absorbed-in-sdk | post-train | medium |
| [bubble-ups-surface](bubble-ups-surface.md) | absorbed-in-sdk | launch | high |
| [everything-boosts-withdrawn](everything-boosts-withdrawn.md) | no-json-contract | post-train | medium |
| [everything-todo-card-filters](everything-todo-card-filters.md) | absorbed-in-sdk | post-train | medium |
| [folders-api](folders-api.md) | absorbed-in-sdk | master | medium |
| [event-feed](event-feed.md) | absorbed-in-sdk | master | high |
| [project-archive-unarchive](project-archive-unarchive.md) | absorbed-in-sdk | master | medium |
| [recording-spotlights](recording-spotlights.md) | absorbed-in-sdk | master | medium |
| [notifications-sort-pings-first](notifications-sort-pings-first.md) | partial-coverage | master | low |
| [bc5-authorization-document-shape](bc5-authorization-document-shape.md) | covered-outside-spec | master | medium |
| [subtasks-canonical-rename](subtasks-canonical-rename.md) | absorbed-in-sdk | master | medium |
| [recent-projects](recent-projects.md) | absorbed-in-sdk | master | medium |
| [link-addressed-routes](link-addressed-routes.md) | partial-coverage | master | high |
| [message-links-app-host](message-links-app-host.md) | partial-coverage | master | medium |
| [card-completion-url](card-completion-url.md) | partial-coverage | master | low |
| [todolist-expanded-read](todolist-expanded-read.md) | absorbed-in-sdk | master | medium |
| [template-library](template-library.md) | absorbed-in-sdk | master | high |
| [template-library-card-tables](template-library-card-tables.md) | absorbed-in-sdk | master | high |
| [delegated-events-performed-by](delegated-events-performed-by.md) | absorbed-in-sdk | master | low |
| [recording-bubble-up-write](recording-bubble-up-write.md) | absorbed-in-sdk | master | medium |
| [project-client-users](project-client-users.md) | absorbed-in-sdk | master | high |
| [recording-show-unscoped](recording-show-unscoped.md) | absorbed-in-sdk | master | medium |
| [recording-backlinks](recording-backlinks.md) | addressed-in-bc3-pr-13121 | master | medium |
| [account-people-enrollment](account-people-enrollment.md) | addressed-in-bc3-pr-9962 | master | medium |
| [pings](pings.md) | absorbed-in-sdk | master | high |
| [hill-chart-progress-updates](hill-chart-progress-updates.md) | absorbed-in-sdk | master | medium |
| [project-join-admission](project-join-admission.md) | absorbed-in-sdk | master | medium |
| [vault-view-preference](vault-view-preference.md) | addressed-in-bc3-pr-13372 | master | low |
| [embeds](embeds.md) | absorbed-in-sdk | master | medium |
| [account-limits-archive-trash](account-limits-archive-trash.md) | addressed-in-bc3-pr-14076 | master | medium |
| [campfire-line-replies](campfire-line-replies.md) | absorbed-in-sdk | master | medium |
| [campfire-line-update-response](campfire-line-update-response.md) | absorbed-in-sdk | master | low |
| [recording-menu-permissions](recording-menu-permissions.md) | absorbed-in-sdk | master | low |
| [search-custom-date-range](search-custom-date-range.md) | absorbed-in-sdk | master | low |
| [first-party-endpoints](first-party-endpoints.md) | absorbed-in-sdk | n/a | medium |
| [my-tasks-by-project](my-tasks-by-project.md) | absorbed-in-sdk | master | high |
| [todo-repetition-schedule](todo-repetition-schedule.md) | absorbed-in-sdk | n/a | high |
| [upcoming-schedule-highlighted](upcoming-schedule-highlighted.md) | absorbed-in-sdk | n/a | medium |
| [person-rich-avatar](person-rich-avatar.md) | no-json-contract | n/a | medium |
| [project-autocompletable-people](project-autocompletable-people.md) | absorbed-in-sdk | n/a | medium |

> Statuses reflect how BC3's **BC5 API train** actually shipped (8 PRs merged
> to `master`, 2026-07-18..21); BC3 #10947 closed unmerged, superseded by the
> train. Entries with plan phase `post-train` track contracts documented
> after the train (BC3 #12359, merged 2026-07-22). `memories-emptied-regression` is a *subtractive* delta (a field BC4
> populates that BC5 emptied), settled as **permanently empty by documented
> contract** (codified by BC3 #11628) and closed out `absorbed-in-sdk` —
> `GetMyNotificationsOutput.memories` models the settled contract; the flip
> was docs-only, no repopulation; see the entry.
> `stack-doc-and-smithy` is retained as a `confirmed-not-api-resource`
> classification record of the **launch** decision, and is now **superseded by
> [`folders-api`](folders-api.md)**: Stacks — renamed Folders in the product,
> though the wire `type` is still `Stack` — were web-only at launch, but BC3
> **#12384** (`dc6cd10714`) has since shipped full CRUD JSON on `master`
> (`GET`/`POST /stacks.json`, `GET`/`PUT`/`DELETE /stacks/{id}.json`), live in
> production with public docs at `basecamp/bc-api` #420 (`401c8ebcc9`). Read
> `folders-api.md`, not the superseded entry, for the contract. All five
> routes are now modelled (`FoldersService`), so `folders-api` is
> `absorbed-in-sdk`; `stack-doc-and-smithy` keeps its
> `confirmed-not-api-resource` status deliberately — it records a decision that
> was correct when made, and rewriting it would destroy the history the
> supersession note exists to preserve.
> `everything-boosts-withdrawn` is likewise *subtractive*: it records BC5
> withdrawing the account-wide `/boosts.json` feed (BC3 #12464, reintroduction
> tracked in #12463) and the SDK's matching removal of `GetEverythingBoosts`;
> its `no-json-contract` is literal — the feed has no JSON API today.
>
> The provenance pin is `e759e8f2749` (2026-11-29). <!-- @bc3-pin -->
> That line is checked by `make doc-constants-check` and deliberately *not*
> rewritten by `make sync-api-version`: this file is in
> `spec/doc-constants.json` `.writerExcludes`, because the pin sentence heads
> the range triage below and cannot advance without that triage advancing too.
> The ranges themselves are settled history and stay unmarked.
>
> The `6ceece6f69b..e759e8f2749` range is **1056 commits** (238 merges) by
> `git log`, read from a local bc3 checkout. Fifteen files under `doc/api` and
> 29 under `app/views/api` change, and the vendored route table moves from 434
> routes to 436 across the same 73 sections. The two new routes:
>
> - BC3 **#14716** (`e759e8f2749`, the commit this repin moves to) —
>   `PUT` and `DELETE /my/avatar.json`, documented in `people.md`.
>   **Absorbed** in this change as `UpdateMyAvatar` and `DeleteMyAvatar` on the
>   `People` service. The same commit makes `PUT /my/profile.json` take `bio`,
>   which `UpdateMyProfile` already models, as the tagline.
>
> Five contracts are **registered**, not absorbed:
>
> - BC3 **#14407** (`ff09c6b1359`) and **#14461** (`303c527d1b2`) — Campfire
>   line replies: [`campfire-line-replies.md`](campfire-line-replies.md).
> - BC3 **#14536** (`1a03a561b77`) — a line update answers `200` with the line:
>   [`campfire-line-update-response.md`](campfire-line-update-response.md).
> - BC3 **#14599** (`c320ba8c409`) — menu permissions and archive counts:
>   [`recording-menu-permissions.md`](recording-menu-permissions.md).
> - BC3 **#14236** (`dab1d431874`) — search by a custom date range:
>   [`search-custom-date-range.md`](search-custom-date-range.md).
> - BC3 **#14348** (`e85d2b1c80b`) — `notify` and `subscriptions` on upload
>   create: [`upload-create-subscriptions.md`](upload-create-subscriptions.md).
>
> Two were **absorbed ahead of this repin**: paging on the overdue to-dos report
> (`d5a6e05ca83`, `GetOverdueTodos.page`), and `assignee_ids` and `notify` on
> card create and update (BC3 **#14457**, `2fc8087a6d5`).
>
> The other API changes add no route and no field the SDK would model, and are
> **recorded, not registered**:
>
> - BC3 **#14708** (`2d789347c47`) — a profile update refuses an `avatar` that
>   isn't a multipart file, and documents uploading one as `person[avatar]`.
>   `UpdateMyProfile` is JSON and names no avatar; `UpdateMyAvatar` covers it.
> - BC3 **#14696** (`14332f18aba`) — `signed_stream_name` on a card table, which
>   `card_tables.md` says only Basecamp's own clients can subscribe with.
> - BC3 **#14553** (`63ea870f442`) — deleting a boost that is already gone
>   answers `204`.
> - BC3 **#14352** (`1436aedbf43`) — an email address can't be changed with a
>   `bc_at_` token (`403`, which `UpdateMyProfile` lists), and **#14494**
>   (`9c4b3f3a38e`) — the project access API skips clients. Documentation and
>   server behavior, with no change to a shape.
> - BC3 **#14576** (`825f5f8c7bc`) — `bookmarked` in the projects directory,
>   which the SDK does not model, counts only starred projects.
> - BC3 **#14425** (`e1eabb06b40`) — excerpts in drafts and search results are
>   plain text; same fields.
> - BC3 **#14710** (`89f6bb0142d`) and **#14545** (`a46ccef12f4`) — cache keys
>   only under `app/views/api`.
>
> The `bc3-four` compatibility pin does not move: this sync re-verifies only
> `master`.
>
> The `4303f1dafd4..6ceece6f69b` range is **368 commits** (83 merges) by
> `git log`, read from a local bc3 checkout. Two files under `doc/api` and
> three under `app/views/api` change, and the vendored route table moves from
> 431 routes to 434 across the same 73 sections: four new routes and one
> that leaves the table.
>
> - BC3 **#14314** (`6ceece6f69b`, the commit this repin moves to) —
>   `GET /buckets/:id/dock/doors.json`, and `GET`, `PUT` and
>   `DELETE /dock/doors/:id.json`, the external links (doors) API, documented
>   in `external_links.md`. **Absorbed** in this change as `ListDoors`,
>   `GetDoor`, `UpdateDoor` and `DeleteDoor` (with `CreateDoor` on the
>   already-documented `POST /buckets/:id/dock/doors.json`) on the `Doors`
>   service. Their four direction 1 waivers, which carried them ahead of the
>   pin, are deleted. The bucket-scoped `GET /buckets/:id/dock/doors/:id`
>   leaves the table: `external_links.md` now describes it as the redirector
>   to the outside address, not a JSON read, and it stays unmodelled.
>
> The other two API changes add no route and no field and are **recorded, not
> registered**:
>
> - BC3 **#14147** (`04be5799fef`) restricts which tokens may authenticate an
>   event feed connection in the handshake's `Authorization` header to
>   Basecamp's own apps and personal access tokens (`event_feed.md`); any
>   other client's token is refused with `"reconnect":false`. The SDK's
>   connectors authenticate with a stream ticket (`CreateStreamTicket`), so no
>   modelled operation or behavior changes.
> - BC3 **#13195** (`ed1ed7f9c69`) bumps the cache key of
>   `my/readings/_reading.json.jbuilder` with a comment line; the rendered
>   shape is unchanged.
>
> The `2a47a419594..4303f1dafd4` range is **85 commits** (23 merges) by
> `git log`, read from a local bc3 checkout. Nine files under `doc/api` and
> one under `app/views/api` change, and the vendored route table moves from 430
> routes to 431 across the same 73 sections. The one new route:
>
> - BC3 **#14214** (`4303f1dafd4`, the commit this repin moves to) —
>   `POST /todosets/:id/hills/versions.json`, posting a hill chart progress
>   update, documented in `hill_charts.md`. **Absorbed** in this change as
>   `CreateHillChartVersion` on the `HillCharts` service. Its direction 1
>   waiver, which carried it ahead of the pin, is deleted.
>
> The other two API changes add no route and no field and are **recorded, not
> registered**:
>
> - BC3 **#14191** (`1e58633714d`) answers `422` when a comment, card, to-do,
>   check-in answer or to-do list group is created under a recording that's in
>   the trash, and has a move bring a trashed recording, card, column or to-do
>   out of the trash as if it had been restored (`recordings.md`,
>   `card_table_cards.md`, `card_table_columns.md`, `comments.md`,
>   `question_answers.md`, `todolist_groups.md`, `todos.md`). Every one of
>   those create operations already lists `ValidationError`, and the restore is
>   server behavior with no change to a request or response shape.
> - BC3 **#14176** (`6a3bfc50c0e`) puts a `reply_token` on the `callback_url`
>   of a chatbot command sent from a Ping the chatbot isn't in, and documents
>   in `chatbots.md` that the URL must be used whole and that other Pings
>   answer `404`. The SDK models managing chatbots, not receiving their
>   commands or posting lines by a chatbot key, so no modelled operation or
>   shape changes.
>
> The `bc3-four` compatibility pin does not move: this sync re-verifies only
> `master`.
>
> The `4958288166a..2a47a419594` range is **962 commits** (202 merges) by
> `git log`, read from a local bc3 checkout. Fifteen files under `doc/api`
> change, and the vendored route table moves from 417 routes across 72 sections
> to 430 across 73. The thirteen new routes, every one accounted for:
>
> - BC3 **#14136** (`4e3b68921c3`) — `POST /recordings/:id/moves.json`,
>   `POST /recordings/:id/copies.json`, their two bucket-scoped aliases, and
>   `GET /filings/:id.json`. **Absorbed** ahead of this repin as
>   `MoveRecording`, `CopyRecording` and `GetFiling` (#1053). Their three
>   direction 1 waivers are deleted. BC3 **#14188** (`2a47a419594`) then files
>   to-dos and to-do list groups through the same routes, answers `403` for
>   recordings that only move with their parent, and documents both in
>   `recordings.md`, `todos.md`, `card_table_cards.md` and
>   `card_table_wormholes.md`. **Absorbed** in this change as documentation on
>   `MoveRecording`, `CopyRecording`, `MoveCard` and `RepositionTodo`; no
>   operation or shape changes.
> - BC3 **#13962** (`c329da98a81`) — `POST /embeds.json` and
>   `GET /embeds/:sgid.json`, a new `embeds.md` section. **Absorbed** ahead of
>   this repin as `CreateEmbed` and `GetEmbed` ([`embeds.md`](embeds.md)).
>   Their two direction 1 waivers are deleted.
> - BC3 **#14062** (`0c09123502a`) — project wallpaper, three routes. `PUT` and
>   `DELETE` were **absorbed** ahead of this repin as `UpdateProjectWallpaper`
>   and `RemoveProjectWallpaper`; their two waivers are deleted.
> - BC3 **#14174** (`87d66c9730b`) — project logo, three routes. `PUT` and
>   `DELETE` were **absorbed** ahead of this repin as `UpdateProjectLogo` and
>   `RemoveProjectLogo` (#1057); their two waivers are deleted.
> - The two `GET`s, `/projects/:id/logo` and `/projects/:id/wallpaper`, are
>   302 redirectors to the image in storage. They are `out_of_scope` in
>   `spec/bc3-route-allowlist.yml`, not registered: `GetProject` already
>   carries the same URLs as `logo.url` and `wallpaper.url`, and
>   `PROJECT-LOGOS.md` has every SDK fetch them with its authenticated download
>   helper.
>
> One doc change is a field the SDK does not model. BC3 **#14076**
> (`587912956e4`) adds `limits.can_archive_and_trash_projects` to the account,
> and documents that when it is `false`, archiving a project answers `403` and
> trashing one deletes it permanently. **Registered**:
> [`account-limits-archive-trash.md`](account-limits-archive-trash.md),
> `addressed-in-bc3-pr-14076`.
>
> One is a behavior change the SDK had documented the other way. BC3
> **#14122** (`dae0c00d9b9`) counts trashed items as content before deleting a
> spare dock tool, so such a tool is now disabled and its trashed items stay
> restorable. `DeleteTool` said trashed items don't count; **absorbed** in this
> change as a correction to that doc.
>
> The event feed's in-band renewal, BC3 **#14143** (`453d1c7e365`), merged in
> this range. The Go connector absorbed it ahead of the merge (#1044). The
> merged `event_feed.md` carries the class 1 literals SPEC §23 drafted against
> the open change: `stream_expires_at` on `welcome` and `renewed`, the `renew`
> command with `identifier` and `ticket`, and `renewed` and `renew_refused` on
> the subscription's identifier. It does not name the disconnect reason a
> lease's end sends, saying only that it is "the same `"reconnect":true`
> disconnect as a drop". The row-by-row re-verification SPEC §23 promises at
> the merge, and moving those literals into its verified lists, is its own
> PR. The same file's notes that a ticket is bound to the token that minted it
> (BC3 #14107), that an agent's stream re-checks its token as it delivers
> (#14113), and that revoking a token drops its person's live streams while a
> connection authenticated by a token directly is leased to it (#14126), are
> behavior the connector already meets by reconnecting on `"reconnect":true`.
>
> The remaining doc changes add no route and no field and are **recorded, not
> registered**. A Ping's Campfire and its lines answer `403` to the generic
> recording, subscription and tool-position writes, and `404` on the dock tool
> routes (BC3 #14171, in `recordings.md`, `pings.md`, `subscriptions.md` and
> `tools.md`). An agent's own token joins a project as a person does
> (`people.md`). Deleting an external link does not trash it and destroys it
> about five days later, which `DeleteTool` already says
> (`external_links.md`). `rich_text.md` adds inserting an embed by its `sgid`,
> which the embeds absorption covers. The API README rewrites the agent section
> from a list of permitted endpoints to team-member parity with stated
> exceptions, and indexes Embeds. Under `app/views/api`, list pages answer
> `304` before rendering (BC3 #13979), remote images carry `alt`, and the
> project's dock leaves out a tool that moved to another project (#14188);
> none changes a modelled shape. Controllers added without a `doc/api` section,
> such as agent installations, are undocumented and outside the modelled
> surface; a documented contract is the trigger. The `bc3-four` compatibility
> pin does not move: this sync re-verifies only `master`.
>
> The `b1f18fd182b..4958288166a` range is two files under `doc/api` and one new
> route. BC3 **#13945** documents `PUT /boosts/:id.json` in
> `boosts.md` ("Update a boost"), replacing a boost's `content`: creator only
> (admins included get `403`, as does a boosted recording with comments
> closed), `404` for a deleted recording or another account, a bodiless `422`
> for missing, blank or invalid `content`, and `200` with the boost. The flat
> route only; the legacy bucket-scoped boost routes get no update. **Absorbed**
> in the same change as this repin, as `UpdateBoost` on the `Boosts` service, so
> there is nothing to register. The same range rewords `CreateBoost`: the docs
> no longer state the 191-character limit and the `422` for too long, and say
> instead that the web app limits boosts to 16 characters and that `422` means
> a missing `content`. That supersedes the 191-character note recorded in the
> range below. The SDK keeps the `@length(max: 16)` it already puts on both
> create inputs and gives `UpdateBoost` the same annotation; no SDK enforces it client side. The `README.md` change adds
> that an agent may update a boost it created.
>
> The `66d387b62fb..b1f18fd182b` range is **1634 commits** by `git log`, read
> from a local bc3 checkout. Twenty-five files under `doc/api` change, and the
> vendored route table moves from 403 routes across 70 sections to 416 across
> 72. The thirteen new routes, every one accounted for:
>
> - BC3 **#13943** — Pings, three routes
>   (`GET`/`POST /circles.json`, `GET /circles/:id.json`), **absorbed** ahead of
>   this repin as the `Pings` service ([`pings.md`](pings.md)). The three
>   temporary `sdk_routes_absent_from_bc3_docs` waivers that carried them are
>   deleted.
> - BC3 **#13049** (`95cd1d290f`) and **#13058** (`188b97cab7`) — the event
>   feed, three routes (`GET /events.json`, `GET /inbox.json`, `POST
>   /events/stream_ticket.json`), absorbed ahead of this repin
>   ([`event-feed.md`](event-feed.md)). Their three direction 1 waivers are
>   deleted.
> - BC3 **#13644** (`4312abe566`) — `POST /recordings/:id/filing.json` and its
>   bucket-scoped alias, moving a document, upload or vault between vaults, absorbed ahead of this repin as
>   `MoveRecordingToVault`. Its direction 1 waiver is deleted.
> - BC3 **#13620** (`fd7f569808`) — hill chart progress updates, two routes.
>   **Registered**: [`hill-chart-progress-updates.md`](hill-chart-progress-updates.md),
>   `addressed-in-bc3-pr-13620`.
> - BC3 **#13623** (`c579a5a18c`) — `POST /buckets/:id/admissions.json`, joining
>   an all-access project. **Registered**:
>   [`project-join-admission.md`](project-join-admission.md),
>   `addressed-in-bc3-pr-13623`.
> - BC3 **#13372** (`1b5ac5ea73`) — `PUT /vaults/:id/view_preference.json` and
>   its bucket-scoped alias.
>   **Registered**: [`vault-view-preference.md`](vault-view-preference.md),
>   `addressed-in-bc3-pr-13372`.
>
> The remaining doc changes add no route and are **recorded, not registered**:
> field and behavior notes on operations the SDK already models, which this
> repin does not absorb and the route gate cannot see. They are `boss` on a
> personal agent's person, the `Person types` and agent-access sections in the
> API README, `parent` on schedule entries in the reports, `respondents` on
> creating and updating a question, a 191-character limit and `422` on
> `CreateBoost`, the broader move-a-card rule for `column_id` within a project,
> a `performed_by` that may be a `Tombstone`, and `download_url` examples moving
> from the storage host to the API host. `GET /chats.json` is documented as
> listing project Campfires only, which is the premise of the Ping discovery
> fix. The rest is rich text tag list, webhook visibility, template library and
> card table template example reordering, and wording. Absorbing any of them is
> its own PR. The `bc3-four` compatibility pin does not move: this sync
> re-verifies only `master`.
>
> The `5daa0911d33..66d387b62fb` range is **217 commits** (14 merges, 203
> non-merge). Twelve non-merge commits touch `doc/api` or `app/views/api`, and
> the vendored route table moves from 398 routes across 68 sections to 403
> across 70.
>
> The substantive API addition is the per-kind template library and
> templatifications, absorbed here in all seven SDKs. `4baa3931385` routes
> to-do list templates by kind; `e9302173649`, `33cc345aafc` and `66a0bb79df9`
> add card table template reads, template creation and templatification;
> `4ca4595e131` names the destination project on a copy; and `e83bec21754`
> rejects a destination that cannot hold the copied kind. The related view
> commits add the card table template container and widen copies to both kinds,
> all covered by `TemplateLibraryCardTables`, `TemplateLibraryCopy` and
> `Templatification`. [`template-library-card-tables.md`](template-library-card-tables.md)
> closes `absorbed-in-sdk` at this repin.
>
> The remainder is wire-neutral for the modelled surface. BC3 #13317's
> authorization-document parity remains covered outside the Smithy spec;
> agents, embeds, membership chat lines, and circle API views add no newly
> documented modelled route or field. The `bc3-four` compatibility pin does not
> move: this sync re-verifies only `master`.
>
> The previous `c680233ba0e..5daa0911d33` range was **249 commits** (44 merges, 205
> non-merge), read from a local bc3 checkout. Eleven non-merge commits touch
> `doc/api` or `app/views/api`, and the vendored route table moves from 382
> routes across 66 sections to 398 across 68 — sixteen routes, every one
> accounted for below:
>
> - BC3 **#12659** (`e8f0d765ba6`) — the `Subtask` API, **absorbed** in this
>   repin as the `Subtasks` service: `ListSubtasks`, `GetSubtask`,
>   `CreateSubtask`, `UpdateSubtask`, `CompleteSubtask`, `UncompleteSubtask`,
>   `RepositionSubtask`, `DeleteSubtask` (eight routes, all flat; the wire shape
>   stays `CardStep` with `type: "Kanban::Step"`), plus `subtasks_count`,
>   `subtasks_completed_count` and `subtasks_url` on `Todo`, `Card` and the
>   generic `Recording` projection — which is also every `everything.md`,
>   `reports.md` and `my_assignments.md` example delta. The same commit
>   corrected `card_table_steps.md`'s reposition `position` from "Zero
>   indexed" to 1-based; the server always counted from 1, so
>   `RepositionCardStep`'s member doc and the Go wrapper's lower bound moved
>   with it (MIGRATING). [`subtasks-canonical-rename.md`](subtasks-canonical-rename.md)
>   closes `absorbed-in-sdk`.
> - BC3 **#13098** (`1d8d4ce95d5`) — client users and client enablement, three
>   routes, **absorbed ahead of this repin** as
>   [`project-client-users.md`](project-client-users.md); the repin ratifies
>   it.
> - BC3 **#10158** (`87a3d3603c1`) — the unscoped `GET /recordings/:id.json`
>   and its bucket-scoped alias, now rendered under `app/views/api` and
>   documented. **Registered**, not absorbed:
>   [`recording-show-unscoped.md`](recording-show-unscoped.md),
>   `addressed-in-bc3-pr-10158`. This is the operation removed as
>   `GetRecording` in v0.13.0 (#584) for lacking exactly that template.
> - BC3 **#13121** (`b6ab4d76b1b`) — `GET /recordings/:id/backlinks.json`
>   and its alias, a new `backlinks.md` section. **Registered**:
>   [`recording-backlinks.md`](recording-backlinks.md),
>   `addressed-in-bc3-pr-13121`.
> - BC3 **#9962** (`368a9b6edb9`; sync coalesced by **#13134**) —
>   `POST /account/enrollments/people.json`, bulk account enrollment.
>   **Registered**:
>   [`account-people-enrollment.md`](account-people-enrollment.md),
>   `addressed-in-bc3-pr-9962`.
> - BC3 **#13259** (`3a151536f80`) — documents `start_date` on project
>   construction. Already modelled (`ProjectConstructionAttributes.start_date`,
>   from the template-library work); doc-only here.
> - `f3437f5c732` (direct to master) — `PUT /my/unreads.json` refuses more
>   than 500 `readables` with **422** before any per-item work. Absorbed as
>   member documentation, `@length(max: 500)` on `MarkAsReadInput.readables`,
>   and `ValidationError` on `MarkAsRead`, which had no 422 branch before.
> - BC3 **#9949** (`74320ef45b3`) — circle creation over JSON, with
>   `app/views/api/circles/` partials. Undocumented (no `doc/api` section,
>   so absent from the route table) and pings/circles are outside the modelled
>   surface; recorded, not registered — a documented contract is the trigger.
> - `a4a1e8216c9` (BC3 #13182) — a `membership_change` chat-line JSON partial
>   ahead of group pings, the same kind of per-kind partial
>   [`recordable-subtypes-doc.md`](recordable-subtypes-doc.md) tracks; no
>   documented shape change. `efb589a02be`/`a84586b8670` are a revert pair
>   touching an API view path with no net diff.
>
> The controller-only remainder is wire-neutral for the modelled surface:
> `cbb836a37d6`/`200de59e81d`/`18b2dd53ffa`/`fa00363125c` (BC3 #13226) tighten
> who may archive or trash a recording through a status update — a **403**
> SPEC §6 already maps generically, on operations that already declare
> `ForbiddenError`; `993f2bf0abe`, `46880ebb1b5` and `4753e432204` turn
> malformed message params from 500s into 4xx responses (`CreateMessage`
> already declares `ValidationError`); `fdee08f5e1c` honours an exact
> `window_starts_on` in `Calendar::WindowScopedEntries`, which only the
> calendar display and card frames include — the documented
> `GET /reports/schedules/upcoming.json` (`GetUpcomingSchedule`) reads the
> same-named parameter through its own controller and is untouched; the rest
> is hotcell, filing, sidebar, billing and web UI. The `bc3-four`
> compatibility pin does not move: this sync re-verifies only `master`.
>
> The previous `88549ca619e..c680233ba0e` range was **111 commits** (15 merges, 96
> non-merge). The complete raw diff was inspected because GitHub's compare
> response exceeded its file cap. Three non-merge commits touch `doc/api` or
> `app/views/api`:
>
> - BC3 **#12953** (`58911921e7b`) ships the to-do list template library API,
>   absorbed in this repin as [`template-library.md`](template-library.md):
>   `GET /template_library.json`, `POST /template_library/copies.json`, and
>   `GET /template_library/copies/{id}.json`. The Smithy model includes the
>   library envelope, asynchronous copy states, the completed destination
>   to-do list, and the `422` people-confirmation response.
> - `b202fe2e771` documents that only the person who started a copy can retrieve
>   it; other callers receive `404`. `GetTemplateLibraryCopy` already includes
>   `NotFoundError`, so the clarification requires no additional shape.
> - BC3 **#12639** (`e6408768f52`) freezes `Kanban::Step` as the public wire
>   discriminator while the application model remains `Subtask`, and renders
>   webhook kinds through `Event#api_kind`. The existing `CardStep` and `Event`
>   contracts already carry those stable wire values; the settled guarantee is
>   recorded in [`subtasks-canonical-rename.md`](subtasks-canonical-rename.md).
>
> The remaining controller and route changes are wire-neutral for the modeled
> API. The step/subtask route declarations switch controller namespaces while
> preserving every documented `/steps` path and compatibility alias. Template
> library web routes already existed; #12953 adds their JSON renderers and
> public documentation. Other controller changes cover HTML, client approval,
> chat integrations, exports, bulk actions, and authorization refactors without
> adding documented JSON routes or changing API view shapes. The route table
> moves from 379 routes across 65 sections to 382 across 66: exactly the three
> template-library routes. The `bc3-four` compatibility pin does not move: this
> sync re-verifies only `master`.
>
> The previous `824013d672d..88549ca619e` range is **49 commits** (8 merges, 41
> non-merge). Four non-merge commits touch `doc/api` or `app/views/api`:
>
> - BC3 **#13043** — the recently visited projects family, absorbed in this
>   repin as [`recent-projects.md`](recent-projects.md): `GET
>   /my/recent_projects.json` (the project projection plus `bookmarked`, most
>   recent visit first, capped at 50, unpaginated) and the newly documented
>   `POST /projects/{id}/recent_visit.json` (`204`, naturally idempotent).
> - BC3 **#13042** (`abdcdc61ef`) and **#13037** (`98856df9aa`) — `starred`
>   beside `bookmarked`, and the accepted `status=active` alias — were both
>   absorbed ahead of this repin (SDK #835 and #834). The previous range's
>   correction discussed #13042 as if it sat inside
>   `71b43f3d9fa..824013d672d`; it in fact lands here, which changes nothing
>   about the absorption.
> - BC3 **#13040** (`4c8b81b9d6`) — the delegated-events `performed_by`
>   person, documented in the mirror by bc-api #436 and ported back into
>   `doc/api/`. **Registered**, not absorbed:
>   [`delegated-events-performed-by.md`](delegated-events-performed-by.md),
>   `addressed-in-bc3-pr-13040` — `Event` has no `performed_by` member yet.
>
> The rest of the range is wire-neutral for the modeled surface: #12995 gates
> recoloring a docked recording behind project edit (the colors routes are
> undocumented and unmodeled), #12958 turns over-long enrollment input into a
> 422 on the signup surface (not API-renderable), #13026 filters the Schedule
> calendar's HTML frames server-side, #13034 caps exports in job internals,
> #13032/#13000 touch Action Cable sign-out and the 2FA reset admin flow, and
> the remainder is hotcell/image infra, chat/web UI, and tests. The route
> table moves from 377 routes across 65 sections to 379 across 65: exactly
> the two recent-projects routes. The `bc3-four` compatibility pin does not
> move: this sync re-verifies only `master`.
>
> The previous `71b43f3d9fa..824013d672d` range was **1,109 commits** (156 merges, 953
> non-merge). It adds exactly one documented API family: BC3 #12860
> (`06edca6f0b`), the two recording Spotlight state transitions absorbed in
> [`recording-spotlights.md`](recording-spotlights.md). `POST`
> `/recordings/{id}/spotlight.json` returns the ordinary recording projection
> with 201 and is naturally idempotent; `DELETE` on the same path returns 204
> and is also naturally idempotent. The bucket-scoped spellings remain legacy
> aliases, and the undocumented position route remains web-only.
>
> The rest of the final `doc/api` delta is wire-neutral. `questions.md` now
> states that a client may update only a question they created and otherwise
> receives 403; `UpdateQuestion` already includes `ForbiddenError`.
> `schedule_entries.md` now states that a failed create returns 422 with an
> `errors` payload; `CreateScheduleEntry` already includes `ValidationError`.
> `doc/api/README.md` only links the new Spotlights page.
>
> The final `app/views/api` delta was also inspected rather than inferred from
> the docs alone. Authorization accounts switch their implementation from the
> Queenbee identifier to the account's public identifier and construct `href`
> from the API origin, without changing either field's JSON type or meaning.
> Three new attachment render partials prevent missing-template failures while
> emitting HTML inside already-modelled rich-text/search strings. The internal
> Help Scout bridge is cookie-only and undocumented. Project dock JSON now
> excludes unreleased recordable types (including the abandoned separate
> Spotlight-record design), preserving the documented dock contract; the
> recording partial emits boost links only for actually boostable recordings,
> whose polymorphic members were already optional. None requires another
> Smithy member or operation.
>
> One correction to that disposition, not a new range: BC3 #13042
> (`abdcdc61ef`), inside this range, made `GET /projects.json` emit `starred`
> beside `bookmarked` and `GET /projects/{id}.json` emit both; the triage
> above read the projects partial's dock filter and missed the two members —
> `bookmarked` and `starred` — the index and show templates add around it.
> `Project` now carries the newly emitted `starred`, plus `star_url`, which
> the partial itself always emitted but the spec never modeled. Both are
> optional, like `bookmarked` and `bookmark_url`, and the fixtures pin the
> one combination that tells the flags apart: a star is a flag on a pin, so
> `starred` implies `bookmarked` and pinned-but-unstarred is the case a
> conflating decoder gets wrong.
>
> Controller and route drift was checked through the pinned route-table
> regeneration and bidirectional route parity, not treated as API merely
> because a Rails controller changed. The table moves from 373 routes across
> 64 sections to 377 across 65: exactly the Spotlight canonical pair and their
> documented compatibility aliases. The `bc3-four` compatibility pin does not move: this sync
> re-verifies only `master`.
>
> The previous `b5d8c9df8d..71b43f3d9fa` range was **213 commits** (29 merges, 184
> non-merge), and this repin absorbs no operations: openapi.json's operation
> set is untouched, and the only Smithy diff is member documentation (item 3).
> Two UI programs dominate the bulk — the unified sidebar (BC3 #12279, 79
> non-merge commits including its #12397 sub-branch) and the server-rendered
> calendar (BC3 #12405, 40) — and neither changes a documented payload. Under
> `--full-history`, exactly **six** non-merge commits touch `doc/api` or
> `app/views/api`; a default `git log` over those paths shows only four,
> because two are tree-same twins (item 4) — a path-filtered log is not a
> complete triage instrument for this range. Six more commits change
> API-reachable behavior from the controller layer with no doc or view diff
> (items 6–9). `gems/*/app/views/api` is untouched.
>
> 1. BC3 **#12646** (`71b43f3d9fa`) — **already closed; this repin ratifies
>    it.** `/authorization.json`'s `expires_at` becomes ISO 8601 — it was the
>    only integer-epoch timestamp in bc3's public JSON API — and
>    `doc/api/sections/authentication.md` gains a "Get authorization from
>    Basecamp" section documenting the endpoint bc3 has served since #9471.
>    [`bc5-authorization-document-shape.md`](bc5-authorization-document-shape.md)
>    recorded both halves and closed `covered-outside-spec` before this repin
>    landed (the hand-written-lane consequences were absorbed by SDK #703 and
>    the fixture work in #709). What the repin adds is the pin containing the
>    commit, and a reasoning refresh on `spec/bc3-route-allowlist.yml`'s
>    `GET /authorization` entry, which was silent on the endpoint now being
>    documented.
> 2. BC3 **#12544** (`4547876f10b`) — **registered** as
>    [`subtasks-canonical-rename.md`](subtasks-canonical-rename.md),
>    `partial-coverage`. Step is renamed Subtask: the canonical route
>    declarations are `/subtasks` now and undocumented, every documented
>    `/steps` form is re-declared as a permanent alias pinned by bc3's
>    `route_aliases_test.rb`, and the wire is byte-identical (`json.steps`,
>    type `"Kanban::Step"`, 100%-renamed partial). All five modelled
>    operations keep working — four via the aliases, and
>    `RepositionCardStep`'s positions path never contained "steps", so it is
>    still canonical. Cross-referenced with
>    [`step-top-level.md`](step-top-level.md), which stays the record of how
>    the `/steps` spellings were absorbed.
> 3. `2b1225848c6` (direct to master) — `command_url` becomes **admin-only**
>    in chat-integration JSON, joining the already-gated `lines_url`, and
>    `chatbots.md` now documents both as admin-only plus the fact that
>    command payloads are unauthenticated. **Absorbed as documentation
>    only**: both Smithy `Chatbot` members were already un-required and now
>    carry a member doc noting admin-only visibility. No shape change, no
>    route delta.
> 4. BC3 #12279's `83eb14da06c` + `f127e52c1f5` — **tree-same twins of the
>    registered #12396 work; zero wire delta.** The sidebar branch carried
>    its own copies of the pings-sort-preference commits (as did its #12397
>    sub-branch: `817fdb9c50c`, `e0b54c027c1`, `54c96fc0de0`), including a
>    rename-migration route #12396 had abandoned. #12396 merged first,
>    before the previous pin, so these merged tree-same — which is also why
>    default log path filtering hides them. `sort_pings_first` was already
>    on the wire at the previous pin and stays registered-not-absorbed in
>    [`notifications-sort-pings-first.md`](notifications-sort-pings-first.md),
>    which gains an as-of note resolving the twin spellings to one contract.
> 5. BC3 **#12614** (`984d570baf8`) — the chat lines API's per-kind partial
>    dispatch gains JSON partials for the two announcement kinds a ping
>    records on rename or image change; a page of lines holding one
>    previously 500'd on `MissingTemplate`. No documented shape changes;
>    as-of note on
>    [`recordable-subtypes-doc.md`](recordable-subtypes-doc.md).
> 6. `a1be6ef581f` / `898939aae37` / `266e2257d63` (direct to master) —
>    Admin Pro Pack enforcement reaches modelled operations:
>    `UpdateTimesheetEntry` gains a reachable **403** it never had (under the
>    communication-editing limit), `DestroyTimesheetEntry`'s existing 403
>    re-keys from the archive-and-trash check to the same comment-style
>    rules, and `DestroyGaugeNeedle` gains one under the archive-and-trash
>    limit (as do unmodelled subtask and hill-chart-version destroys).
>    SPEC §6 already maps 403 generically, so
>    no per-operation Smithy errors — the same treatment as every other
>    permission gate. One **operator trap**: the shared guard's third branch
>    (recording carries descendants created by others) answers
>    `redirect_back_or_to` with no `respond_to`, so a JSON `DELETE` on such
>    a needle gets a **302** to an HTML URL rather than the 403 the other
>    two branches return.
> 7. BC3 **#12624** (`c059aaedd91`) — a cookie-authenticated request that
>    also carries an unverifiable bearer token no longer 500s populating the
>    OAuth cache; the clean **401** the authorizer already produced stands.
>    Recorded; 500-class behavior was never contract.
> 8. `74ac283a0e8` (direct to master) — template-copy requests missing their
>    template or destination now raise `RecordNotFound` (**404**) instead of
>    dying on a nil several layers down (**500**). Recorded; same reasoning.
> 9. BC3 **#12561** (`7785168089b`) — removes the iOS unreads endpoint,
>    which rendered under `app/views/internal`, not `app/views/api`; never
>    SDK surface. Recorded.
>
> **The wire-neutral remainder, accounted.** The 65 non-merge commits outside
> the two programs: the ten in items 1–3 and 5–9; two that touch controllers
> without touching API contract — `77f6cd669b3` guards the admin-only HTML
> person-merge confirmation flow, and `bd52b4f3b58` moves
> `GET /my/readings.json`'s native-app unreads cap into the query
> (`user_agent.native? && json_request?` only, so SDK callers never enter the
> branch; where it applies, a response may now return fewer than the cap —
> an undocumented sizing behavior, not a payload change); **six** gems-only
> commits (Trek and saas admin); **four** infra; and **43**
> web/model/test-only. Inside the programs, the sidebar's only API-surface
> contact is item 4's twins, and the calendar program's two
> `config/routes.rb` commits draw HTML agenda/display frames with no
> `app/views/api` template, so they are not API-renderable under bc3's own
> API-ness test.
>
> **The route table does not move at all.** `make bc3-routes` at the new pin
> writes 373 routes across 64 sections with only its `revision` line
> changing. #12646's new documentation normalizes onto the existing
> `GET /authorization` row — authentication.md was already that row's
> section and both evidence classes were already present — and the
> chatbots.md edit reorders example fields without adding a bullet or
> marker. That nil delta is the mechanical confirmation that items 2 and
> 4–9 are undocumented or documentation-free, and it is why item 2 is a
> registry entry rather than a Smithy change.
>
> The `bc3-four` compatibility pin does not move: advancing `master`
> re-verifies nothing about the `four` branch's API surface, and no
> re-verification of that branch happened here.
>
> Earlier pins, kept as the triage record. Each names the pin it was written
> against, in the past tense, because that is what it is — a range triaged
> once, at the repin that set its end. Only the sentence above is a claim
> about today.
>
> The pin was `b5d8c9df8d` (2026-08-05). The `7fe1c63ab3..b5d8c9df8d` range was **one commit**, and it was the companion
> to the absorption that repin carried: BC3 **#12565** (`b5d8c9df8d`) settled the
> input contract of the replacement endpoint #12555 shipped. It documents
> `notify` and `subscriptions` — `Subscribers#notify_param` defaults to
> `"custom"`, so an audience arrives either through `notify` naming a mode or
> through a bare `subscriptions` array, and the web form already relied on the
> second — and it removes `visible_to_clients` from the endpoint's reachable
> surface. That parameter never set the recording's visibility; it only widened
> `Subscribers`' audience, so a request could announce a client-invisible file to
> a project's clients. It also pins `""` as a description clear on both the
> replacement and `PUT /uploads/{id}.json`, which is the spelling the SDKs can
> express — five of six strip nulls structurally before the wire.
>
> Absorbed here as `CreateUploadVersion`, `UploadVersion` / `UploadVersionFile`
> and `StorageLimitError`, closing [`upload-new-version`](upload-new-version.md)
> and basecamp-sdk#649. The `POST /uploads/:id/versions` waivers the previous
> repin added to `spec/bc3-route-allowlist.yml` are **deleted** by that
> absorption, which is what the gate demands — a waiver matching nothing is a
> hard failure, not a shrug.
>
> One correction to the previous range's disposition, not a new finding: that
> triage recorded the 507 as needing "its own error shape", which it got
> (`StorageLimitError`, distinct from `ProjectLimitError` as required). What it
> did not record is that **neither** shape was classified correctly. SPEC §6 had
> no 507 step, so both fell through to `status >= 500` and surfaced as
> `api_error` with `retryable: true` — a plan limit reported as a transient
> server error. §6 now maps 507 to `limit_exceeded`, non-retryable, ahead of the
> 5xx catch-all, which fixes `ProjectLimitError` as well as the new shape.
>
> The `4e34dc83eb..7fe1c63ab3` range (71 commits) contains exactly **six**
> API-contract or API-documentation changes. Three touch `doc/api`; the other
> three change the wire, or a payload's backing field, without a documentation or
> route diff — which is why the sweep below is a classification of all 71 commits
> and not a glob over three paths. Only **two** of the three `doc/api` commits move
> the route table; the third is prose on an endpoint already documented.
>
> 1. BC3 **#12550** (`6f4781bbd4`) — **absorbed here.** `Projects::StatusController`
>    gains the `respond_to` it never had, so `active`/`archived`/`trashed` answer
>    a JSON request with `head :no_content` instead of a **302** to an HTML URL
>    that then returned **406**. The routes are not new; the contract is. Adds 32
>    lines to `doc/api/sections/projects.md` ("Archive a project", "Unarchive a
>    project"). Absorbed as `ArchiveProject` / `UnarchiveProject` and the shared
>    507 `ProjectLimitError`, recorded in
>    [`project-archive-unarchive.md`](project-archive-unarchive.md).
> 2. BC3 **#12555** (`a26c2e479f`) — **registered, absorbed elsewhere.** Upload
>    file replacement over the API: `POST /uploads/:id/versions.json` flat and
>    bucket-scoped, an index alongside it, new version fields including
>    `current`, and a **507 storage-limit** response. It closes the write side
>    [`upload-new-version.md`](upload-new-version.md) already describes, so its
>    registration is a status flip to `addressed-in-bc3-pr-12555`, not a new
>    brief. Absorption belongs to the `upload-versions-api` branch; that repin
>    only made the pin honest about the contract existing. Its routes therefore
>    arrive in `spec/bc3-routes.json` with no operation behind them and carry
>    `registry:` dispositions in `spec/bc3-route-allowlist.yml`.
> 3. BC3 **#12396** (`98eb24b22f`, `pings-sort-preference`) — **registered.** A
>    new `sort_pings_first` field on the notification *settings* payload
>    (`app/views/api/my/notifications/show.json.jbuilder`) plus an update action
>    to persist it, across `5561c42106`, `0e015cacd6` and four migrations
>    (`9cf4e17817`, `09ff95f35d`, `8c5af3956f`, `2480131f78`). bc3 documents none
>    of it, so no route-table row moves, but it renders under `app/views/api`, so
>    it is API surface. Registered as
>    [`notifications-sort-pings-first.md`](notifications-sort-pings-first.md),
>    `partial-coverage`.
> 4. BC3 **#9471** (`eac8b2b476`) — the modern OAuth 2.1 stack; **two halves,
>    two dispositions.** The discovery half **matches, no action**: bc3's new
>    `.well-known/oauth-authorization-server` (RFC 8414) and
>    `.well-known/oauth-protected-resource` (RFC 9728) are the exact paths the
>    SDK's hand-written discovery already fetches — `go/pkg/basecamp/oauth/discovery.go:24-25`,
>    `typescript/src/oauth/discovery.ts:400,514`, `python/src/basecamp/oauth/discovery.py:223,301`,
>    `ruby/lib/basecamp/oauth/discovery.rb:88`. The **authorization-document half
>    diverges** and is registered as
>    [`bc5-authorization-document-shape.md`](bc5-authorization-document-shape.md):
>    bc3 now draws `resource :authorization, only: :show` and renders it from
>    `app/views/api/authorizations/show.json.jbuilder`, whose shape is *not*
>    Launchpad's — `identity` carries only `id`, accounts carry `resource` but
>    neither `product` nor `app_href`, and `expires_at` is integer epoch seconds
>    rather than an ISO-8601 string. That document is reachable from the SDK
>    today: `Http#get_authorization_document` binds to the discovered BC5 issuer
>    and fetches `{issuer_origin}/authorization.json`. OAuth is deliberately
>    outside the OpenAPI spec, so this is a hand-written-lane gap, and
>    `spec/bc3-route-allowlist.yml`'s `GET /authorization` entry keeps its
>    `out_of_scope` disposition with its reasoning corrected — bc3 serves that
>    route itself now, and the claim that it does not was true when written.
> 5. `5c0e774b0d`, with `84569d7a92`, `d2f17f4489` and `25633614d3` — **no SDK
>    action, recorded because it is invisible to every path-based filter.**
>    Selecting completions through the denormalized column reroutes
>    `Recording.completed` to `completed_recently_first`
>    (`reorder("completions.created_at DESC")`) in
>    `app/controllers/concerns/everything/{cards,todos}/recordings.rb` and both
>    `app/controllers/my/assign{ings,ments}/completed_controller.rb`. Three
>    modelled operations reorder — `GetEverythingCompletedTodos`,
>    `GetEverythingCompletedCards`, `GetMyCompletedAssignments` — with no field
>    added, removed or retyped. None of the three declares an ordering in its
>    Smithy documentation, so there is no claim to correct. The paired
>    `my/assignings` and `my/assignments` controllers are **not** a rename: both
>    exist before and after the range, one line changed in each, so no modelled
>    path moved.
> 6. BC3 **#12566** (`7fe1c63ab3`) — **registered, no SDK action, and it ratifies
>    a decision that repin's absorption had already made.** Two added lines of prose in
>    `doc/api/sections/projects.md` stating that a project's `status` is read-only
>    on Update a project: passing one has no effect and still answers **200**, and
>    the note points callers at Archive, Unarchive and Trash instead. No route, no
>    bullet, no payload field — `spec/bc3-routes.json` regenerates at 373 routes
>    with only its `revision` line changing, which is the mechanical proof this is
>    documentation and not contract. It is registered rather than absorbed because
>    there is nothing to absorb: the SDK deliberately does **not** model `status`
>    as writable on `UpdateProject` (it is absent from `create_project_params`, so
>    bc3 silently drops it), and that omission was inferred from the permit list
>    when [`project-archive-unarchive.md`](project-archive-unarchive.md) was
>    written. #12566 makes it bc3's documented contract, so the SDK's silence is
>    now backed by upstream prose rather than by reading a controller.
>
> **The wire-neutral sweep, earned.** All 71 commits classified by touched path,
> residual bucket empty. Beyond the six above: `eac8b2b476` also adds
> `app_url_options` to `app/controllers/concerns/api_request.rb` — the API
> boundary concern itself — but it is a **20-line addition of a new private
> method** that computes web-host URL options for OAuth's HTML redirects;
> `api_request?` and `restrict_view_paths_to_api_root` are untouched, so what
> counts as an API route is unchanged. `9a162bca80` (#12475) registers `Gallery`
> as a recordable and adds it to the `dock_tools` group, so a gallery can appear
> in a project dock — additive only, because `DockItem.name` is modelled as a
> plain `String`, not an enum, and no `app/views/api/galleries` template exists,
> so galleries are not themselves API-renderable. `c76eceeec9` (#12529) makes
> OAuth consent proofs single-use, inside the OAuth stack's own controllers.
> `b41cae851b`, `625d3db323`, `8015fea19e` and `72bf7118ca` are model-layer
> changes behind no `app/views/api` template: a recordings account association,
> a timesheet-entry recording window, jump-menu project search by client name,
> and an email-pattern validation. `a4cc23cc48` casts a ChatChannel room number
> before SQL — Action Cable, not the §23 event-feed contract. `4536d5952a`
> keeps the cable server's `Origin` whitelist from arriving empty, a
> configuration guard on the cable host the §23 connector dials, with no change
> to the dial contract. The `gems/saas/**` commits are Trek admin UI
> (`057d7783e8`, `02eee3163e`, `03d591b5cd`, `f0c279424a`, `c4a95e15bf`), invite
> spam classification (`7fe9f8c139`, `1de902f11c`, `893af26c1c`, `ef40bb5fcc`)
> and a reverted Help Scout beacon signature (`b0eb1f4119`, `7bbca0ccea`,
> `683e021d1c`); `gems/saas`'s only appearance in an absorbed contract is
> #12550's own 507 test. The remaining commits are merges, iOS auto-scroll
> refactoring, web-only view changes, host maintenance and schema dumps.
>
> **The route table moved for two of the three `doc/api` commits.**
> `make bc3-routes` at that pin landed 373 routes across 64 sections and added
> exactly four rows: the two project-status PUTs, which the absorption models, and
> #12555's flat and bucket-scoped upload-version POSTs, which carried a `registry:`
> disposition. #12566 added none, because it documents an endpoint the table
> already carries — a `doc/api` diff is necessary but not sufficient for a route
> delta, and the distinction is the whole reason this paragraph reads the
> regenerated diff instead of asserting a row count. Nothing else moved, which is
> the mechanical confirmation that items 3–5 are undocumented and item 4's OAuth
> routes are not drawn under `doc/api`.
>
> The pin was `4e34dc83eb` (2026-08-03). The `4dd2926f8a..4e34dc83eb` range (2 commits) contained exactly **one**
> API-contract change, and it was the one that repin existed to absorb: BC3
> **#12521** (`4e34dc83eb`) made card and card table step updates
> presence-aware on the **JSON representation only** — `card_update_params`
> returned bare `card_params` under `request.format.json?` instead of merging
> over `{ due_on: nil }`, and `steps#update` changed the existing recordable
> rather than rebuilding it, replacing assignees only when an assignee key was
> present. An omitted field is now left unchanged; `"due_on": null` or `""`
> clears; `"assignee_ids": []` removes everyone; `title` became optional on
> step update. The HTML/turbo_stream leg kept `with_defaults(due_on: nil)`,
> so this was a representation-level fork invisible to web callers.
> It was the only commit in the range touching `doc/api` (2 lines in
> `card_table_cards.md`, 8 in `card_table_steps.md`) and it touched neither
> `config/routes.rb` nor any view under `app/views/api`, so
> `spec/bc3-routes.json` regenerated with no route delta — the change was to an
> omission rule on already-modelled endpoints, absorbed there as the
> `"due_on": ""` clear encoding across all six SDKs and the removal of the
> Cards preservation GET. That repin was **reactive, not preventive**: the
> commit reached production before the compatibility release, so every released
> SDK's explicit card due-date clear silently no-opped until the absorption
> landed. The other commit was a single HTML view change hiding the boost emoji
> picker on narrow columns; it touched no `doc/api`, no `config/routes.rb` and
> no API view.
>
> The pin was `4dd2926f8a` (2026-08-03). The `2c0dafba13..4dd2926f8a` range (6 commits) contained exactly **one**
> API-contract change, and it was the one that repin absorbed: BC3
> **#12502** (`4dd2926f8a`) preserved a schedule entry's join link and
> highlight across a sparse update — `PRESERVED_ON_OMISSION = %i[ url
> highlighted ]` in `Schedules::EntriesController`, plus the other half, which
> was *emitting* them: `highlighted`, and the join link as **`join_url`** under
> a non-colliding key, in `api/schedules/entries/_entry.json.jbuilder` and
> `api/schedules/entries/occurrences/show.json.jbuilder`. It was the only commit
> in the range touching `doc/api` (8 added lines in
> `schedule_entries.md`) or `config/routes.rb` (none), so `spec/bc3-routes.json`
> regenerated with no route delta — the change was to a payload and an omission
> rule on an already-modelled endpoint, absorbed here as `ReplaceScheduleEntry`
> and its `preservedOnOmission` carve-out. The remaining five commits were one
> mail-infrastructure map, two CSS-only, one account-calendar authorization
> reassessment on profile change, and one authentication-cache crash fix; none
> touched `doc/api`, `config/routes.rb`, or an API view.
>
> The pin was `2c0dafba13` (2026-08-02). The `d0edc1283b..2c0dafba13` range (11 commits) contained exactly **one**
> API-contract change: BC3 **#12384** (`dc6cd10714`, the Folders API),
> absorbed here as `FoldersService` and recorded in
> [`folders-api.md`](folders-api.md). BC3 **#12494** (`344581a379`) and
> **#12501** (`2c0dafba13`) preserve a draft's subscribers when an update does
> not address them — behaviour fixes to already-modelled endpoints that add
> prose to five `doc/api` sections without adding a route or changing a payload
> shape, confirmed by regenerating `spec/bc3-routes.json`, whose only delta is
> the five `/stacks` routes. BC3 **#12488** (`19956c5579`) reads alarming
> because it deletes a `request.format.json?` branch, but it moves the **web**
> deprioritize path onto the exact-target contract the JSON API has had since
> bc3#12483 (absorbed in SDK #528): the removed branch returned `nil` for JSON,
> and the replacement returns the same recording's own assignment, so
> `DELETE /my/priorities/{id}.json` still targets exactly the id in the URL and
> still answers `204`. The remaining seven commits are four dev-tooling, two
> Turbo-morph web-only, and one push-notification backend swap.
>
> The pin was `d0edc128` (2026-07-31). The `e83b2733..d0edc128` range was
> triaged at the Up Next priority-writes repin (SDK #528): the only `doc/api`
> or routes change in it is `my_assignments.md`'s exact-target Deprioritize
> contract (BC3 **#12483**), absorbed by that PR and recorded in
> [`my-assignments-priorities.md`](my-assignments-priorities.md); everything
> else (BC3 #12478/#12479/#12480/#12481/#12444, a completion-lock race fix and
> relay-revocation ops tooling) is wire-neutral internals.
>
> The pin was `e83b2733` (2026-07-30); the `dffa7e11..e83b2733` range (96
> commits) contains exactly two API-contract changes, both handled:
> BC3 **#12464** (`b06acfac1`, boosts-feed withdrawal — absorbed by the SDK's
> removal, recorded in `everything-boosts-withdrawn.md`) and BC3 **#12442**
> (`b238a0743`, `assignee_ids[]`/`due` filters on the everything to-do/card
> API — registered in `everything-todo-card-filters.md`). The only other
> route changes are BC3 #12339's removal of the bare `/todos` and `/cards`
> flat routes (HTML shells, never API contract — see
> `everything-aggregates.md`'s standing exclusions) and two non-API engine
> mounts; the remainder of the range is UI/CSS/mobile/infra with no
> `doc/api` impact.
>
> The note below records the triage that accompanied the earlier `c3086931`
> (2026-07-26) repin. The earlier
> `ca1d34bc..d7bc88da` sub-range — 30 commits — is a reviewed no-op for the SDK:
> **26** UI/CSS/JS/lexxy commits (including their PR merge commits
> #12208/#12399/#12400/#12401); the **3** duplicate-cookie migration code commits
> (`88cb86d2a`, `52f1e9974`, `7d86f1d06`) that touch only
> `app/controllers/concerns/authenticate/by_cookie.rb` (a session-cookie concern)
> and its test; and the **1** merge commit of the cookie PR (#12335, `d7bc88da`).
> The `d7bc88da..640389c2` step is a **single** commit — BC3 **#12383** ("Add My
> Bookmarks JSON API", `640389c2`) — a real, net-new API surface (paginated
> `GET /my/bookmarks.json` plus `GET`/`POST`(201)/`DELETE`(204)
> `/recordings/{id}/bookmark.json`, the two mutations idempotent), registered in
> [`my-bookmarks.md`](my-bookmarks.md). The final `640389c2..c3086931` step is
> **two** net-new API commits, both registered (not absorbed here):
> BC3 **#12381** ("Add My Drafts API", `123b2320`) — paginated
> `GET /my/drafts.json` returning a flat draft envelope across the user's active
> projects — in [`my-drafts.md`](my-drafts.md); and BC3 **#12380** ("My Tasks:
> harden Up Next reorder and document the assignment API", `c3086931`) — the
> Up Next priority-management writes `POST /my/priorities.json`,
> `DELETE /my/priorities/{id}.json`, and `POST /my/priority_moves.json` (all
> `204`, the reorder with a documented 400/422/404 error contract) — in
> [`my-assignments-priorities.md`](my-assignments-priorities.md). SDK absorption
> of all three is tracked as follow-ups. The pin **date advances** to 2026-07-26,
> so the SDK spec/API version bumps with this sync.

The detector also maintains [`allowlist.yml`](allowlist.yml) for routes
classified as not-an-API-resource or absorbed under another entry. Allowlist
records are lighter-weight than entries and serve a different purpose:
entries preserve the *investigation history* of candidates that warranted
SDK-side review; allowlist records cover routes that should never have
warranted an entry in the first place. Pick one per candidate, never both.

## Validating

```
make validate-api-gaps
```

Validates frontmatter on every entry against [`schema.json`](schema.json)
and the allowlist against [`allowlist-schema.json`](allowlist-schema.json).
Wired into `make check`.

## Detecting new gaps (planned)

Today, entries are added by hand when a gap is identified. Automated
detection — diffing routes between BC3 master and the active branch,
classifying each new route against multi-signal heuristics, and emitting
starter entries for human review — will arrive in a later PR. The intended
invocation will be:

```
BC3_REPO_PATH=~/Work/basecamp/bc3 make detect-api-gaps
```

The `detect-api-gaps` Make target does not yet exist; running this now will
error.
