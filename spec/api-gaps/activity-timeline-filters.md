---
gap: activity-timeline-filters
status: absorbed-in-sdk
detected: 2026-10-23
sdk_demand: high
bc3_pr: "15219, 15220"
smithy_refs:
  - "GetProgressReportInput.date (spec/basecamp.smithy)"
  - "GetProgressReportInput.since (spec/basecamp.smithy)"
  - "GetProgressReportInput.until (spec/basecamp.smithy)"
  - "GetProgressReportInput.projectIds (spec/basecamp.smithy)"
  - "GetProgressReportInput.peopleIds (spec/basecamp.smithy)"
  - "GetProgressReportInput.filter (spec/basecamp.smithy)"
bc3_refs:
  introduced_in: "date and the filters: BC4-era timeline, read by Timeline::Filters. since and until: BC3 #15220, open, stacked on #15219, also open"
  routes:
    - GET /:account_id/reports/progress.json
  controllers:
    - app/controllers/timelines_controller.rb
    - app/controllers/concerns/timeline/filters.rb
    - app/controllers/concerns/timeline/date_parsing.rb
    - app/controllers/concerns/timeline/activity_view_scoped.rb
  models:
    - app/models/user/activity_timeline_setting.rb
    - app/models/timeline/filter.rb
    - app/models/timeline/aggregator.rb
  related_existing_api:
    - GetProgressReport
---

# Activity timeline: the day, range, project, people and mode parameters

## What's missing

`GET /reports/progress.json` reads `date`, `project_ids[]`, `people_ids[]` and
`filter`, and `doc/api/sections/timeline.md` on bc3's master mentions none of
them. Two open bc3 PRs change what it reads and document it. The SDK models
the endpoint as it is after both, absorbed ahead of them:

- **BC3 #15219** (branch `api-ignore-saved-activity-filters`, read at
  `0ca1492922b`): on the API host, only the filters in the request apply.
- **BC3 #15220** (branch `api-activity-feed-range`, stacked on #15219, read at
  `e5e8d0743f2`): adds `since` and `until`, and documents every parameter but
  `filter`.

**Neither was merged when this was written (2026-12-22).** Until #15220 deploys
the server ignores `since` and `until` and answers a range with today's events
and a 200, so a caller can't tell. Until #15219 deploys, omitted lists still
fall back to the caller's saved web filters. Don't release an SDK with this
change before both are in production. The provenance pin is not moved for them;
it moves at the next sync past their merges.

What the endpoint does after both:

- **`date`.** One day, today when omitted. `Timeline::DateParsing#parse_date`
  reads `today`, or any value `Date.parse` rejects, as today, silently.
- **`since`, `until`.** The first and last day of a range, both included. A
  blank or omitted `until` is today. Pages run across the whole range, newest
  first. `TimelinesController#set_date_range` answers 400 with an `error`
  message when `until` comes without `since`, `since` is after `until`, they're
  more than three months apart, either isn't a whole `YYYY-MM-DD` date, or
  either comes with `date`. A blank value is the same as none.
- **Days are UTC days**, for `date` and for a range.
- **`project_ids[]`, `people_ids[]`.** `set_filter_settings` copies each onto
  the filter settings, `Array(...).map(&:to_i)`, so only the bracketed
  repeated form arrives as an array. Both combine. IDs the caller can't see are
  dropped, so a list with none left returns no events. An omitted list is
  everything the caller can see.
- **The filters saved on the web** are neither applied nor cleared on the API
  host. JSON requests to the web's own host still apply them, and still clear
  them when a list names nothing the caller can see.
- **`filter`.** Read, but it changes nothing in the JSON feed, before or after
  these PRs. `starred_projects` reaches `Timeline::Filter`, where only
  `#eligible_buckets` looks at it, and the web's HTML page is what uses that.
  The JSON feed goes through `Timeline::Aggregator` with `Timeline::Filter#apply_to`,
  which narrows by people, projects and days only. A live check agreed: 50
  events across 7 projects, with the parameter and without. An earlier version
  of this entry said a saved or sent `starred_projects` limits the feed and
  makes the server ignore `project_ids[]`; it does neither.

`GetProjectTimeline` and `GetPersonProgress` do not read these parameters, so
they stay on `GetProgressReport` only.

## Why it matters

Without `date` an SDK caller can read only today's activity: the CLI's TUI
activity feed paged to midnight and stopped. Without a range, reading a month
takes at least one request per day. Without the two ID lists a caller can't
narrow the feed the way the web does.

## Suggested API shape

What the two PRs do, documented on `GET /reports/progress.json` in
`doc/api/sections/timeline.md`.

## Implementation notes for BC3

- Merge and deploy #15219, then #15220.
- `filter` stays undocumented there. Either make `starred_projects` narrow the
  JSON feed or leave it out of the docs, since it does nothing today.

## SDK absorption plan when this lands

Absorbed ahead of the merges, since the route is already documented and
modelled and only its query parameters are new.

- `GetProgressReportInput` has `date`, `since` and `until` (`ISO8601Date`),
  `projectIds` (`ProjectIdList`, wire name `project_ids[]`), `peopleIds`
  (`PersonIdList`, wire name `people_ids[]`) and `filter`
  (`ActivityTimelineFilter`, a string documented as the four modes),
  regenerated into all seven SDKs. Each member's doc says what the server does
  with it.
- Go: `TimelineService.Progress` and `ProgressPage` take `*ProgressOptions`,
  and refuse with a usage error, before the wire, what bc3 would misread (an
  impossible date, a non-positive ID, an unknown `Filter`) and the combinations
  it always refuses (`Until` without `Since`, `Since` after `Until`, `Date`
  with either). The three-month limit is left to bc3. See `MIGRATING.md`.
- Ruby: `until` is a keyword, so the generated body reads the `until:` argument
  through the binding (`read_param` in `ruby/scripts/generate-services.rb`).
- Tests assert the decoded wire query in Go, TypeScript, Ruby, Python, Rust,
  Kotlin and Swift, and that an unfiltered call sends no query.
  `conformance/tests/timeline_read.json` holds the range and the single day.
- When both PRs merge: compare what merged with this entry, replace the two
  branch heads above with the merge commits, and drop the "not merged" note
  here and in `README.md`'s lifecycle.
