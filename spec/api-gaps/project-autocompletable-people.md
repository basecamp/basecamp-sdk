---
gap: project-autocompletable-people
status: absorbed-in-sdk
detected: 2026-12-14
sdk_demand: medium
bc3_pr: 15048
smithy_refs:
  - "ListProjectAutocompletables operation"
  - "PingAutocompletable structure"
bc3_refs:
  routes:
    - GET /:account_id/autocompletables/buckets/:bucket_id/people.json
  controllers:
    - app/controllers/autocompletables/buckets/people_controller.rb
  related_existing_api:
    - ListPingAutocompletables (the same item shape, for pings)
    - ListProjectPeople
    - ListAssignablePeople
---

# People and groups to mention or assign in a project

## What's missing

Nothing now; this is what was.


The people a composer offers for a project, with the groups among them, their
mentionable sgids, and the people who could still be admitted. Basecamp's apps
read them from `GET /autocompletables/buckets/:bucket_id/people.json`.

This entry first said the API host refused the call because
`Autocompletables::Buckets::PeopleController` didn't declare
`serves_api_requests`. That was wrong: `serves_api_requests` gates writes, and
the read already answered on the API host, as any read does. What it lacked was
a declaration, an API test and documentation, which BC3 #15048 (`fe027a85670`)
added: `serves_api_requests`, `test/api/autocompletables/buckets/people_controller_api_test.rb`,
and "Get people to mention or assign on a project" in
`doc/api/sections/people.md`.

## Why it matters

A native client needs one read to fill its mention and assignee pickers.
`ListProjectPeople` has no groups and leaves out people who could be admitted.
`ListAssignablePeople` lists everyone assignable in the account, not in one
project.

## Suggested API shape

The shape BC3 #15048 documented:


`GET /autocompletables/buckets/:bucket_id/people.json` takes `people_scope`
(`users`, the default, or `team_users`), and `include_groups`,
`exclude_agents` and `mentionable`, each true only as the string `"true"`. It
answers the items `ListPingAutocompletables` answers, as `person` and `group`
entries only. `404` without access to the project; `403` for an owner not yet
on an invite-only project; reading it joins a project open to the reader.

## Implementation notes for BC3

None left. The controller needed no change to answer on the API host; BC3
#15048 declared it, tested it and documented it.

## SDK absorption plan when this lands

**Absorbed.** `ListProjectAutocompletables`, tagged People because bc3
documents it beside the people of a project and it is scoped to one, reuses
`PingAutocompletableList`. The Go wrapper is `PeopleService.ProjectAutocompletables`.
Fixtures, a conformance case dispatched in all seven runners, and a test in each
SDK cover it. The route is waived in `spec/bc3-route-allowlist.yml` until the
repin past BC3 #15048, whose `doc/api` documents it.
