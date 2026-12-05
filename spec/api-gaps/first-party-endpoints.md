---
gap: first-party-endpoints
status: absorbed-in-sdk
detected: 2026-12-03
sdk_demand: medium
bc3_pr: 14803
smithy_refs:
  - "GetNavigationPings operation (internal)"
  - "GetNavigationAssignments operation (internal)"
  - "NavigationPingUnread structure"
  - "NavigationPingRecent structure"
  - "ListPingAutocompletables operation"
  - "PingAutocompletable structure"
  - "UngroupTodolistGroup operation"
  - "GetMyUpcomingSchedule operation"
  - "basecampVisibility trait"
bc3_refs:
  introduced_in: "BC3 #14803, branch sdk-internal-endpoints (merged 2026-12-05 as b3bce3c1, after the pin)"
  routes:
    - GET /:account_id/my/navigation/pings.json
    - GET /:account_id/my/navigation/assignment.json
    - GET /:account_id/autocompletables/circles/people.json
    - DELETE /:account_id/todolists/:todolist_id/groups/:id.json?ungroup=true
    - GET /:account_id/my/schedules/upcoming.json
  controllers:
    - app/controllers/my/navigation/pings_controller.rb
    - app/controllers/my/navigation/assignments_controller.rb
    - app/controllers/autocompletables/circles/people_controller.rb
    - app/controllers/todolists/groups_controller.rb
    - app/controllers/my/schedules/upcoming_controller.rb
    - app/controllers/concerns/first_party_only.rb
  related_existing_api:
    - GetMyAssignments (GetNavigationAssignments reuses its MyAssignment shape)
    - GetPing / ListPings (the navigation Ping projections extend the Ping shape)
    - ListPingablePeople (/circles/people.json, a different endpoint)
    - GetUpcomingSchedule (GetMyUpcomingSchedule reuses its output shapes)
    - RepositionTodolistGroup / TrashTodolistGroup (the sibling group writes)
---

# First-party endpoints and the routes they ride with

## What's missing

Absorbed ahead of bc3: the SDK models these five operations against BC3
**#14803** (branch `sdk-internal-endpoints`, read at `27572e83`), which merged on 2026-12-05 as `b3bce3c1`. None of them is
served at the revision the provenance pin names, and every call 404s until that
merge deploys. The provenance pin is not moved for them here; it moves at the
next sync past #14803's merge.

What #14803 adds:

- **`GET /my/navigation/pings.json`** and **`GET /my/navigation/assignment.json`**
  gain `serves_api_requests`, and their views move to `app/views/api/my/navigation/`
  so the API host's view-path restriction can render them. Both also gain
  `serves_first_party_clients_only` (`FirstPartyOnly`), which answers 404 to any
  signed-in caller that is not a first-party client: browser sessions, the
  native apps, the CLI and legacy Launchpad tokens from trusted clients pass;
  personal access tokens, agents and third parties are refused.
  The SDK marks both `x-basecamp-visibility: internal` (SPEC.md §5, "Internal
  Operations") and generates them only into the Internal service.
- **`GET /autocompletables/circles/people.json`** gains `serves_api_requests`. It is
  not gated to first-party clients, so the SDK models it as a public Pings
  operation (`ListPingAutocompletables`).
- **`DELETE /todolists/:todolist_id/groups/:id.json`** is drawn flat (`only: %i[ index
  create destroy ]`). With `ungroup=true` it moves the group's to-dos into the list
  and trashes the group (or keeps it, emptied, when it has comments); without it
  the same route archives the group with its to-dos. The SDK models only the
  ungroup form, with the query literal fixed in the URI.
- **`GET /my/schedules/upcoming.json`** is new: the upcoming-schedule report's shape
  scoped to the current person, as `My::Schedules::DisplaysController` scopes
  their calendar. It replaces the iOS app's `GET /my/schedules/display.json`.

## Why it matters

Basecamp's own apps read the navigation menus' Pings and assignments, the Ping
composer's people picker and the person's own calendar window. Giving them
generated operations lets the native apps and first-party tools drop their
hand-built requests, and the internal marking keeps the two navigation reads
out of every public service.

## Suggested API shape

As modeled: the navigation responses reuse the Ping and MyAssignment shapes;
the autocompletables list keeps its per-type `value` as raw JSON; the upcoming
schedule reuses `GetUpcomingSchedule`'s output shapes; ungroup is a DELETE whose
URI fixes `?ungroup=true` so no caller can send the archive form by mistake.

## Implementation notes for BC3

#14803 leaves `doc/api` silent on the two navigation endpoints,
which are first-party only, and documents the other five. The gate admits every first-party client except
personal access tokens (settled for #1144: the native apps, the CLI, browser
sessions and legacy Launchpad tokens). `ungroup` is read by presence.
`people_only` is cast as a boolean like its two siblings (settled for #1144),
so `people_only=false` includes existing Pings; true drops them but keeps the
groups built from the offered people.

## SDK absorption plan when this lands

Repin provenance past #14803's merge, and drop the five entries
this registers from `spec/bc3-route-allowlist.yml` as bc3's docs or the
allowlist's evidence catch up. Nothing in the SDK's surface changes.

## Related

`GetHome` (`/home.json`) and `ListProjectsDirectory` (`/projects/directory.json`)
were absorbed in the same change but are already served on `master`
(`HomeController` and `Projects::DirectoriesController` both `serves_api_requests`,
with `app/views/api/home/show.json.jbuilder` and `app/views/api/projects/directories/`);
they are waived in `spec/bc3-route-allowlist.yml` as undocumented, not registered
here. `GetHome`'s `stacks` are the folders of [folders-api](folders-api.md), each
with a `bookmarked` flag only this response carries, and its pinned projects are
the home grid that [recent-projects](recent-projects.md) notes the recent-visit
list does not apply.
