---
gap: campfire-line-replies
status: absorbed-in-sdk
detected: 2026-11-29
sdk_demand: medium
bc3_pr: 14407
smithy_refs:
  - CampfireLine
  - CampfireLineOriginal
  - CreateCampfireLineInput
  - SearchResult
bc3_refs:
  introduced_in: "Carry a reply's original in the API line JSON (BC3 #14407, merged ff09c6b1359); let chat lines created through the API be replies and be retried safely (BC3 #14461, merged 303c527d1b2)"
  routes:
    - POST /:account_id/chats/:chat_id/lines.json
    - GET /:account_id/chats/:chat_id/lines.json
    - GET /:account_id/chats/:chat_id/lines/:id.json
    - GET /:account_id/chats/:chat_id/uploads.json
    - GET /:account_id/search.json
  controllers:
    - app/controllers/chats/lines_controller.rb
  views:
    - app/views/api/chats/lines/_line.json.jbuilder
    - app/views/api/chats/lines/_original.json.jbuilder
    - app/views/api/searches/_chat_line.json.jbuilder
  related_existing_api:
    - CreateCampfireLine
    - GetCampfireLine
    - ListCampfireLines
    - ListCampfireUploads
    - Search
---

# Campfire line replies

> **Absorbed in the SDK.** `CampfireLine` and `SearchResult` carry `original_id`
> and `original`, a new `CampfireLineOriginal` structure (the quoted line has no
> `parent`, `bucket` or `updated_at`, so it cannot be a `CampfireLine`), and
> `CreateCampfireLineInput` takes `original_id`, `excerpt` and `uuid`. The
> create's retry policy is unchanged; making a create that carries a `uuid`
> retryable is left for a later change. The `202 Accepted` an integration Ping
> answers was absorbed later: `CreateCampfireLine` returns no line then. The sections below describe the state before
> absorption.

## What's missing

BC3 #14407 gives a Campfire line that replies to another line two keys:
`original_id`, the quoted line's ID, and `original`, the quoted line itself
(`id`, `status`, `title`, `created_at`, `type`, `url`, `app_url`, `creator`,
`excerpt` when the reply picked one out, and the line's own content fields).
Once the quoted line is deleted, `original_id` stays and `original` is absent.
Lines carry them wherever they are returned, Pings and search results
included; in search, `original` also has `plain_text_content`.

BC3 #14461 lets `POST` create one: `original_id`, `excerpt` and `uuid`. A
repeat with the same `uuid` and `content_type` answers `201` with the existing
line, so a create that carries a `uuid` can be retried. In a Ping with an
integration the create answers `202 Accepted` with no line.

`CampfireLine` models none of the read keys and `CreateCampfireLineInput`
none of the write ones.

## Why it matters

An SDK consumer can neither read what a line replies to nor post a reply, and
a create that times out cannot be retried without risking a duplicate.

## Suggested API shape

`original_id` and `original` as optional members of `CampfireLine`;
`original_id`, `excerpt` and `uuid` on `CreateCampfireLineInput`. Whether a
create carrying a `uuid` becomes retryable in the behavior model is a decision
for the absorption.

## Implementation notes for BC3

Nothing further.

## SDK absorption plan when this lands

A spec PR adds the members, regenerates, and extends the Campfire and search
fixtures and tests. No route changes, so the route allowlist is untouched.
