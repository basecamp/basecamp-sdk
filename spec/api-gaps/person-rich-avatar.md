---
gap: person-rich-avatar
status: no-json-contract
detected: 2026-12-12
sdk_demand: medium
bc3_refs:
  introduced_in: master
  routes:
    - "GET /:account_id/people/:person_id/rich_avatar.json"
  controllers:
    - app/controllers/people/rich_avatars_controller.rb
  views:
    - app/views/people/rich_avatars/show.json.jbuilder
  related_existing_api:
    - GetPerson (the person, with avatar_url but none of what the rich avatar adds)
---

# A person's rich avatar has no JSON on the API host

## What's missing

Basecamp's iOS app shows a person's card when their avatar is tapped, read from
`GET /people/:person_id/rich_avatar.json`. bc3 draws the route
(`config/routes.rb:484`) and renders JSON for it, but only for the web host: the
one JSON view is `app/views/people/rich_avatars/show.json.jbuilder`. On the API
host, view paths are limited to `app/views/api`
(`restrict_view_paths_to_api_root`), where there is no such view, nor is there one
under `gems/*/app/views/api`, and no API test covers the route. Read at bc3 master
`950b677d62`.

So the SDK, which talks to the API host, has nothing to model.

## Why it matters

It is one of the reads the mobile apps still make outside the SDK. Until bc3
serves it, the app keeps calling the web host for it.

## Suggested API shape

`GET /{accountId}/people/{personId}/rich_avatar.json` → 200, an object with the
fields the web view renders today, unless bc3 finds one that only makes sense
there.

## Implementation notes for BC3

- Add `app/views/api/people/rich_avatars/show.json.jbuilder` and an API test that
  reads it on the API host.
- Document it in `doc/api/sections/people.md`.

## SDK absorption plan when this lands

Model the read on the People service, with a shared fixture taken from the
documented example.
