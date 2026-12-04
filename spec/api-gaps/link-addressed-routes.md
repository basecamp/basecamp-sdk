---
gap: link-addressed-routes
status: partial-coverage
detected: 2026-12-04
sdk_demand: high
smithy_refs:
  - "BookmarkReadable operation"
  - "MarkReadableUnread operation"
  - "MarkReadableRead operation"
  - "StarBucket operation"
  - "UnstarBucket operation"
bc3_refs:
  introduced_in: master
  routes:
    - PUT /:account_id/my/bookmarks/:id.json
    - POST /:account_id/my/unreads/:sgid.json
    - DELETE /:account_id/my/unreads/:sgid.json
    - POST /:account_id/buckets/:bucket_id/stars.json
    - DELETE /:account_id/buckets/:bucket_id/stars.json
  controllers:
    - app/controllers/my/bookmarks_controller.rb
    - app/controllers/my/readings/unreads_controller.rb
    - app/controllers/buckets/stars_controller.rb
  related_existing_api:
    - GetBookmark / DeleteBookmark (the recording-scoped bookmark routes)
    - MarkAsRead (the batch form of MarkReadableRead)
---

# Link-addressed routes: bookmarks by sgid, unreads by sgid, bucket stars

## What's missing

The routes every `bookmark_url`, `unread_url` and `star_url` names are served
by bc3 (`serves_api_requests`, JSON branches answering 204 or `head :ok`) but
are not documented in `doc/api`. Verified against bc3 `8355de35dab4`:

- `My::BookmarksController` `show`/`update`/`destroy`, the readable found by
  `Readable.from_readable_sgid!(params[:id])`. There is no `create`: a
  bookmark by sgid is a PUT.
- `My::Readings::UnreadsController` `create` (mark unread) and `destroy`
  (mark read), both `head :ok`.
- `Buckets::StarsController` `create`/`destroy`, 204, or 403 when the account
  cannot pin projects.

## Why it matters

Native apps act on these links (bookmark toggles, mark read/unread from the
Hey! menu, starring projects). The SDK models them so the links of SPEC §24
have operations to execute.

## Suggested API shape

Document the five routes in `doc/api` (bookmarks, my notifications, projects sections) with the contracts above; no wire change.

## Implementation notes for BC3

Doc-only. The JSON branches already exist.

## SDK absorption plan when this lands

Already modeled. When the docs land, set this entry `absorbed-in-sdk` with the bc3 PR, and recheck the responses against the documented examples.

## SDK coverage today

Modeled as the five operations above and executed through link siblings
(SPEC §24). Closes when bc3 documents the routes in `doc/api`.
