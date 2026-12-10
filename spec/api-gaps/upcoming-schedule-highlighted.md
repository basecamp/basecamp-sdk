---
gap: upcoming-schedule-highlighted
status: partial-coverage
detected: 2026-12-10
sdk_demand: medium
bc3_pr: 14912
bc3_refs:
  routes:
    - GET /:account_id/reports/schedules/upcoming.json
    - GET /:account_id/my/schedules/upcoming.json
  controllers:
    - app/controllers/reports/schedules/upcoming_controller.rb
    - app/controllers/my/schedules/upcoming_controller.rb
    - app/views/api/schedules/calendar/_entry.json.jbuilder
  related_existing_api:
    - GetUpcomingSchedule
    - GetMyUpcomingSchedule
    - "GetScheduleEntry / GetScheduleEntryOccurrence (already carry highlighted, BC3 #12502)"
---

# `highlighted` on the upcoming schedule's entries

> **BC3 #14912 addresses this**, and was open, not yet merged or deployed, when
> this entry was written. It adds `highlighted` to the calendar entry partial
> both routes render. Until it ships, neither route sends the key, so the entry
> stays `partial-coverage` (the routes are modeled, this one key is not) and
> moves to `addressed-in-bc3-pr-14912` once #14912 is deployed and the key is
> live, not on merge alone.

## What's missing

`GetUpcomingSchedule` and `GetMyUpcomingSchedule` render each entry in
`schedule_entries` and `recurring_schedule_entry_occurrences` through
`app/views/api/schedules/calendar/_entry.json.jbuilder`. That partial writes
`summary` and `all_day` from the recordable, but not `highlighted`.

BC3 #12502 (merged 2026-08-03) added `highlighted` to the per-entry read
(`schedules/entries/_entry.json.jbuilder`) and the occurrence read
(`schedules/entries/occurrences/show.json.jbuilder`), which `ScheduleEntry`
models. It did not touch the calendar partial. So knowing whether an upcoming
event is highlighted takes another read: one per entry, or `ListScheduleEntries`
on each schedule in view (it renders the same per-entry partial), matched by
entry id across its pages.

`UpcomingScheduleEntry`'s own doc comment in `spec/basecamp.smithy` already
lists `highlighted` among the keys this partial drops.

## Why it matters

The mobile apps' My Stuff shows upcoming events and marks the highlighted ones.
Today it reads `GET /my/schedules/display` on the web host, whose web calendar
partial (`schedules/calendar/_entry_core.jbuilder`) writes `highlighted`. That
route has no API-host template. `GetMyUpcomingSchedule` is its API-host
equivalent, and it can't replace the web route while it lacks the one field My
Stuff reads that the API partial doesn't write.

This entry tracks only the missing field. The API route is not otherwise a
drop-in for the web one: among other differences, it splits recurring
occurrences into their own array and takes its date bounds differently (see
BC3's `doc/api/sections/my_schedule.md`). A client switching routes adapts to
the API route's documented contract as a whole.

## Suggested API shape

One more key in the calendar entry partial, beside `summary` and `all_day`, as
`entries/_entry` writes it:

```ruby
json.(recording.recordable, :summary, :all_day, :highlighted)
```

A boolean, never null (`schedule_entries.highlighted` is NOT NULL, default
false). A recurring occurrence reports its entry's highlight, as the occurrence
read does: the report renders a copy of the entry's recordable for each
occurrence (`Recording::Recurrable#initialize_duplicate_for_occurrence`).

## Implementation notes for BC3

BC3 #14912 makes exactly that one-line change, tests both arrays (including a
realized occurrence) and the cache path through an API update, and documents
the key in `reports.md` and `my_schedule.md`. The partial's template digest
changes, so cached upcoming responses miss once on deploy. The public bc-api
mirror sync follows the merge.

## SDK absorption plan when this lands

Add `highlighted: Boolean` to `UpcomingScheduleEntry`, optional rather than
`@required`: a server without #14912 omits the key, and this structure's
history is a `@required` member a real response lacked making Swift fail to
decode. Drop `highlighted` from the doc comment's list of dropped keys.
Regenerate, add the key to the shared fixture, and test that it decodes in all
seven SDKs. The absorption waits on #14912's merge and deploy, and flips this
entry to `absorbed-in-sdk`.

Not part of this gap: the partial also writes `parent` (`{id, title}`, the
schedule an entry belongs to). It arrived in BC3 `3ebbaf29015` (2026-09-23),
before the current pin, and `UpcomingScheduleEntry` doesn't model it yet. It
needs no BC3 change, so it is absorbed separately rather than held behind
#14912's deploy.
