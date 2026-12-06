---
gap: search-custom-date-range
status: absorbed-in-sdk
detected: 2026-11-29
sdk_demand: low
bc3_pr: 14236
smithy_refs:
  - SearchInput
  - SearchSinceField
bc3_refs:
  introduced_in: "Search by a custom date range (BC3 #14236, dab1d431874)"
  routes:
    - GET /:account_id/search.json
  controllers:
    - app/models/search/time_filter.rb
  related_existing_api:
    - Search
---

# Search by a custom date range

> **Absorbed in the SDK.** `SearchInput` takes `from` and `to` as
> `ISO8601Date` query members, and `SearchSinceField` documents `custom`. The
> sections below describe the state before absorption.

## What's missing

BC3 #14236 accepts `since=custom` with `from` and `to` (`YYYY-MM-DD`, both days
included, in UTC). `custom` matches when a recording was created, where the
presets match when it was last updated, and `sort=recency` now orders by the
same date the filter matches on. If either date is missing or unreadable the
search covers all time.

`SearchInput` has no `from` or `to`, so no SDK can send the range.
`SearchSinceField` documents the five earlier values.

## Why it matters

A caller who sends `since=custom` alone silently searches all time.

## Suggested API shape

`from` and `to` as `ISO8601Date` query members of `SearchInput`, and `custom`
in `SearchSinceField`'s documentation.

## Implementation notes for BC3

Nothing further.

## SDK absorption plan when this lands

A spec PR adds the two query members, regenerates, and adds tests for the
query they produce. No route changes, so the route allowlist is untouched.
