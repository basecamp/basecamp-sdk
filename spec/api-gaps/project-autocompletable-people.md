---
gap: project-autocompletable-people
status: no-json-contract
detected: 2026-12-14
sdk_demand: medium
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

The people a composer offers for a project, with the groups among them, their
mentionable sgids, and the people who could still be admitted. Basecamp's apps
read them from `GET /autocompletables/buckets/:bucket_id/people.json`.

`Autocompletables::Buckets::PeopleController` doesn't declare
`serves_api_requests` and has no API test, so the API host refuses the call. Its
sibling for pings, `Autocompletables::Circles::PeopleController`, declares it
since BC3 #14803 and is `ListPingAutocompletables` here.

## Why it matters

A native client needs one read to fill its mention and assignee pickers.
`ListProjectPeople` has no groups and leaves out people who could be admitted.
`ListAssignablePeople` lists everyone assignable in the account, not in one
project.

## Suggested API shape

`GET /autocompletables/buckets/:bucket_id/people.json` as it is, taking
`people_scope`, `mentionable`, `include_groups` and `exclude_agents`, and
answering the items `ListPingAutocompletables` answers.

## Implementation notes for BC3

Declare `serves_api_requests` and add an API test, as #14803 did for the pings
controller.

## SDK absorption plan when this lands

One operation that reuses `PingAutocompletable`'s fields, with fixtures and a
test in each SDK.
