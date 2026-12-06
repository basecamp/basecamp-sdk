---
gap: campfire-line-update-response
status: absorbed-in-sdk
detected: 2026-11-29
sdk_demand: low
bc3_pr: 14536
smithy_refs:
  - UpdateCampfireLine
  - UpdateCampfireLineOutput
  - CampfireLine
bc3_refs:
  introduced_in: "Answer a JSON chat line update the way other recording updates do (BC3 #14536, merged 1a03a561b77)"
  routes:
    - PUT /:account_id/chats/:chat_id/lines/:id.json
  controllers:
    - app/controllers/chats/lines_controller.rb
  related_existing_api:
    - UpdateCampfireLine
---

# `UpdateCampfireLine` answers `200` with the line

> **Absorbed in the SDK.** `UpdateCampfireLine` declares `code: 200` and
> returns `line: CampfireLine`; every SDK's update now returns the line. The Go
> wrapper `CampfiresService.UpdateLine` returns `(*CampfireLine, error)`, a
> breaking change recorded in MIGRATING.md. The sections below describe the
> state before absorption.

## What's missing

BC3 #14536 changes the answer to a JSON Campfire line update from
`204 No Content` to `200 OK` with the line's representation, and
`campfires.md` documents it. `UpdateCampfireLine` still declares `code: 204`
and an empty output, so no SDK returns the updated line.

## Why it matters

The generated calls return nothing and the declared status is wrong. A caller
who wants the updated line reads it again with `GetCampfireLine`.

## Suggested API shape

`code: 200` and `line: CampfireLine` on `UpdateCampfireLineOutput`. The return
type changes in every SDK, so it needs a MIGRATING.md entry.

## Implementation notes for BC3

Nothing further.

## SDK absorption plan when this lands

A spec PR changes the operation, regenerates, and updates the Go wrapper, the
conformance cases and the tests that answer `204`.
