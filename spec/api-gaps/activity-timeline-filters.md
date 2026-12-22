---
gap: activity-timeline-filters
status: absorbed-in-sdk
detected: 2026-10-23
sdk_demand: high
smithy_refs:
  - "GetProgressReportInput.date (spec/basecamp.smithy)"
  - "GetProgressReportInput.projectIds (spec/basecamp.smithy)"
  - "GetProgressReportInput.peopleIds (spec/basecamp.smithy)"
  - "GetProgressReportInput.filter (spec/basecamp.smithy)"
bc3_refs:
  introduced_in: "BC4-era timeline; params read by Timeline::Filters"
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
  related_existing_api:
    - GetProgressReport
---

# Activity timeline: the day, project, people and mode parameters

## What's missing

`GET /reports/progress.json` reads four query parameters that
`doc/api/sections/timeline.md` does not mention: `date`, `project_ids[]`,
`people_ids[]` and `filter`. The first three are what the web's activity view
sends for its date stepper and its "Showing [All projects] by [Everyone]"
dropdowns. Read in bc3 at `9c09e30bc9` (master, 2026-10-23); `filter` read at
`a106b8d150b` (master, 2026-12-21). Not yet documented there.

- **`date`.** `Timeline::Filters#set_filter` passes it to `Timeline::Filter`
  as `from_date`, and `to_date` defaults to the same day, so the endpoint
  serves **one day per request**. Without it the day is `Date.current`. Paging
  stays inside the day: unfiltered paging runs out at midnight and later pages
  are empty. `Timeline::DateParsing#parse_date` reads `today` or any value
  `Date.parse` rejects as today, silently.
- **`project_ids[]`, `people_ids[]`.** `set_filter_settings` copies each onto
  the filter settings, `Array(...).map(&:to_i)`, so only the bracketed
  repeated form arrives as an array. Both combine, and `page` composes with
  them.
- **`filter`.** The saved setting's mode, one of `everything`, `people`,
  `projects` or `starred_projects` (`User::ActivityTimelineSetting`).
  `set_filter_settings` sets it from the parameter for this request only;
  nothing saves it, and a value outside the four reads as `everything`.

Three server behaviours every caller has to know:

1. **Omitted is not "everything".** `Timeline::ActivityViewScoped` builds the
   settings from the caller's saved `User::ActivityTimelineSetting`, and each
   parameter overrides only its own dimension. A call with no `project_ids[]`
   gets the projects the caller last picked in the web's dropdown.
2. **No visible ID clears the saved filter.** `set_filter_projects` and
   `set_filter_people` call `reset_later` when the filter names IDs and none
   of them is visible to the caller. That enqueues
   `User::Settings::ResetActivityTimelineJob`, which empties both saved
   lists. The request that triggered it returns no events. A GET with a stale
   ID therefore changes the user's web view.
3. **A saved "Starred projects" view ignores `project_ids[]`.** `set_filter`
   passes `starred_projects: @filter_settings.filter.starred_projects?`, and
   `Timeline::Filter#eligible_buckets` checks that before the project list,
   so with that mode the feed serves the caller's active starred projects
   whatever `project_ids[]` says. Sending `filter=everything` lifts it. It is
   the only mode that changes the result: people and project narrowing come
   from the ID lists alone, so `everything`, `people` and `projects` read
   alike. Read at `a106b8d150b`.

`GetProjectTimeline` and `GetPersonProgress` do not read these parameters, so
they stay on `GetProgressReport` only.

## Why it matters

Without `date` an SDK caller can read only today's activity. The CLI's TUI
activity feed hits exactly this: it pages to midnight and stops. Without the
two ID lists a caller can't narrow the feed the way the web does, and gets
whatever the user last saved in the web instead. Without `filter`, a user
whose saved web view is "Starred projects" gets only starred projects, even
when the caller names others.

## Suggested API shape

What the controller already does, documented on `GET /reports/progress.json`:

- `date` (`YYYY-MM-DD`, optional, default today): the day to return.
- `project_ids[]` (repeated, optional): only events in these projects.
- `people_ids[]` (repeated, optional): only events created by these people.
- `filter` (optional, `everything|people|projects|starred_projects`): the
  mode for this request, default the saved one.
- That omitted ID lists fall back to the saved web filter, that a list
  with no visible ID clears it, and that a saved starred-projects mode
  ignores `project_ids[]`.

## Implementation notes for BC3

Add the four parameters, and the three behaviours above, to the "Get timeline"
section of `doc/api/sections/timeline.md`. The second behaviour is arguably a
bug for API callers, since a read resets stored state; worth deciding whether
the reset should be limited to HTML requests.

## SDK absorption plan when this lands

Absorbed ahead of the bc3 doc, since the route is already documented and
modelled and only its query parameters are new.

- `GetProgressReportInput` gains `date` (`ISO8601Date`), `projectIds`
  (`ProjectIdList`, wire name `project_ids[]`), `peopleIds`
  (`PersonIdList`, wire name `people_ids[]`) and `filter`
  (`ActivityTimelineFilter`, a string documented as the four modes, as the
  spec's other closed query sets are), regenerated into all seven SDKs. Each
  member's doc carries the server behaviours that touch it.
- Go: `TimelineService.Progress` takes a new `*ProgressOptions` (Limit, Page,
  Date, ProjectIDs, PeopleIDs, Filter) in place of `*TimelineListOptions`,
  which `ProjectTimeline` and `PersonProgress` keep. It refuses an impossible
  `Date`, a non-positive ID and an unknown `Filter` with a usage error before
  the wire, the inputs bc3 would misread as today, as a filter-clearing ID or
  as `everything`. See `MIGRATING.md`.
- Tests assert the decoded wire query in Go, TypeScript, Ruby, Python, Rust,
  Kotlin and Swift, and that an unfiltered call sends no query.
