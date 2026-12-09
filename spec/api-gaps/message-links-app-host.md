---
gap: message-links-app-host
status: partial-coverage
detected: 2026-12-04
sdk_demand: medium
smithy_refs:
  - "Message structure (bookmark_url, subscription_url)"
bc3_refs:
  introduced_in: master
  routes:
    - GET /:account_id/buckets/:bucket_id/messages/:id.json
  controllers:
    - app/views/api/messages/show.json.jbuilder
  related_existing_api:
    - GetMessage
---

# GetMessage writes its action links on the app host

## What's missing

`app/views/api/messages/show.json.jbuilder` renders `bookmark_url` and
`subscription_url` with `api_app_url_options` (host: the app host), so
`GetMessage` answers them as `https://app.basecamp.com/…` (once
`https://3.basecamp.com/…`) without `.json`. Every
other jbuilder writes these links with `api_url_options` on the API host.
`doc/api/sections/messages.md` shows both forms. Verified against bc3
`8355de35dab4`.

## Why it matters

A client that follows the link as given sends API credentials to the app host.
SPEC §24 "Link Validation" sends such a link to the configured base URL's origin
(the §14 download rewrite): on production's hosts with no setup, and on any other
web host once the app lists it (`webOrigins`, "Web Origins"). So the SDKs work
today; the fix belongs upstream: `api_url_options` in that jbuilder.

## Suggested API shape

`bookmark_url` and `subscription_url` on the API host with `.json`, as `api/recordings/_recording.json.jbuilder` writes them.

## Implementation notes for BC3

Pass `api_url_options` instead of `api_app_url_options` in `app/views/api/messages/show.json.jbuilder` (and add the options `api/recordings/show.json.jbuilder` omits, which drops `.json`).

## SDK absorption plan when this lands

Nothing to regenerate: the rewrite stays for older servers. Mark the entry `absorbed-in-sdk` once the fixture examples in `doc/api` show API-host links.

## SDK coverage today

Handled by the rewrite. Closes when bc3 emits API-host links.
