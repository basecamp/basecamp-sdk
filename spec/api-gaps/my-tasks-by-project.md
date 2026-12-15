---
gap: my-tasks-by-project
status: absorbed-in-sdk
detected: 2026-12-13
sdk_demand: high
bc3_pr: "14782, 14807"
smithy_refs:
  - "ListMyAssignmentsByProject operation"
  - "ListMyAssigningsByProject operation"
  - "ListMyOverdueAssignings operation"
  - "ListMyCompletedAssignings operation"
  - "ListMyCompletedAssignments operation"
  - "MyAssignmentProject structure"
  - "MyAssignmentProjectList structure"
bc3_refs:
  introduced_in: "BC3 #14782 (read at 2c73ae8b, merged as d06fedf8) and #14807, stacked on it (read at f9db4e73, merged at d30a4f9e as 852a8b03); both deployed to production in 71e58681 on 2026-12-15"
  routes:
    - GET /:account_id/my/assignments/buckets.json
    - GET /:account_id/my/assignings/buckets.json
    - GET /:account_id/my/assignings/overdue.json
    - GET /:account_id/my/assignings/completed.json
    - GET /:account_id/my/assignments/completed.json?page=N
  controllers:
    - app/controllers/my/assignments/buckets_controller.rb
    - app/controllers/my/assignings/buckets_controller.rb
    - app/controllers/my/assignings/overdue_controller.rb
    - app/controllers/my/assignings/completed_controller.rb
    - app/controllers/my/assignments/completed_controller.rb
    - app/controllers/concerns/assignments/sliced_buckets.rb
  related_existing_api:
    - GetMyAssignments (Up Next and the rest in one array; these reuse its MyAssignment shape)
    - GetMyCompletedAssignments (the same route without a page)
    - GetMyDueAssignments
---

# My Tasks by project, and what I've assigned

## What's missing

The SDK modeled these operations against two PRs while they were open,
BC3 **#14782** (read at `2c73ae8b`) and **#14807**, stacked on it (read at
`f9db4e73`). #14782 merged as `d06fedf8` and #14807 as `852a8b03`, and both
reached production in `71e58681` on 2026-12-15. Between the heads read and the
merges, nothing changed in the controllers, presenters, views or
`doc/api/sections/my_assignments.md` that serve them. The provenance pin is not
moved for them here; it moves at the next sync past their merges, which also
deletes the four route allowlist entries this registers.

What the PRs add:

- **`GET /my/assignments/buckets.json`** (#14782): the current user's active
  assignments outside Up Next, grouped by project, then by list.
- **`GET /my/assignings/buckets.json`** (#14807): the same shape for the
  to-dos and cards they assigned to others.
- **`GET /my/assignings/overdue.json`** (#14807): those that are overdue, as a
  flat array.
- **`GET /my/assignings/completed.json`** (#14807): those that are completed.
- **`GET /my/assignments/completed.json?page=N`** (#14807): one page of the
  completed assignments. Without `page` the response is still every one of
  them in one array.

The by-project and overdue lists page by an opaque cursor in the `Link`
header's `page` and send no `X-Total-Count`; the completed ones page by number
and send it. Pages are cut by
assignments, so a project or a list can end one page and start the next.

## Why it matters

It is what the mobile apps' Tasks screens read. Today they can only fetch every
assignment at once (`GetMyAssignments`) and group them themselves, and nothing
lists what the user assigned to others.

## Suggested API shape

As modeled:

- `MyAssignmentProject` (`id`, `name`, `app_url`, `starred`, `lists`) and
  `MyAssignmentProjectList` (`id`, `type`, `title`, `app_url`, `assignments`) hold
  the existing `MyAssignment`. Every key is sent always, so every one is
  required.
- The cursor-paged operations declare no `page` input: a caller passes back the
  continuation a page read returned.
- The SDK returns the entries as they came and doesn't merge a project that
  repeats. Merging in the walk would make its entries differ from the pages'
  own, so the operations' docs tell callers to merge by `id`.
- `GetMyCompletedAssignments` keeps its return type. Paging it would change
  that type in most SDKs, so `ListMyCompletedAssignments` is a second
  operation on the route, with `page=1` fixed in its URI as
  `UngroupTodolistGroup` fixes `ungroup=true`.

## Implementation notes for BC3

A list's `id` can be a to-do set, a to-do list or group, a card table column or an
on hold section, and `type` (#14782) says which, as a recording's parent does.
Both by-project lists send it from one shared view.

The overdue list's cursor favors repeating a task over skipping one: when tasks
are completed or rescheduled between two page requests, the next page can list
one again, and `doc/api/sections/my_assignments.md` tells callers to go by `id`.
One that moves before the cut can still be missed until the next read, which
#14807 records as a known limit. The operation's docs say both.

## SDK absorption plan when this lands

1. Compare both PRs as merged with the shapes above, `MyAssignmentProjectList`
   first, and with `doc/api/sections/my_assignments.md`.
2. Repin provenance past both merges and delete the four entries this registers
   from `spec/bc3-route-allowlist.yml`.
3. Once deployed, add live conformance cases beside `GetMyAssignments` in
   `conformance/tests/live-my-surface.json`.

## Related

[my-assignments-priorities](my-assignments-priorities.md) covers Up Next, which
these lists leave out.
