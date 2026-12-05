---
gap: recording-menu-permissions
status: absorbed-in-sdk
detected: 2026-11-29
sdk_demand: low
bc3_pr: 14599
smithy_refs:
  - Todo
  - Todolist
  - Todoset
  - CardTable
  - CardColumn
  - SearchResult
bc3_refs:
  introduced_in: "Tell API clients which menu actions the viewer can use (BC3 #14599, merged c320ba8c409)"
  routes:
    - GET /:account_id/todos/:id.json
    - GET /:account_id/todolists/:id.json
    - GET /:account_id/todosets/:id.json
    - GET /:account_id/card_tables/:id.json
    - GET /:account_id/card_tables/columns/:id.json
  views:
    - app/views/api/todos/_todo.json.jbuilder
    - app/views/api/todolists/_todolist.json.jbuilder
    - app/views/api/todosets/_todoset.json.jbuilder
    - app/views/api/kanban/card_tables/_card_table.json.jbuilder
    - app/views/api/kanban/lists/_list.json.jbuilder
  related_existing_api:
    - GetTodo
    - GetTodolist
    - GetTodoset
    - GetCardTable
    - GetCardColumn
---

# Menu permissions and archive counts on to-dos and card tables

> **Absorbed in the SDK.** The permission and archive-count fields are
> optional members of `Todo`, `Todolist` (which also models groups), `Todoset`,
> `CardTable` and `CardColumn`, and `archived_cards_count` of `SearchResult`'s
> kanban-list branch. The sections below describe the state before absorption.

## What's missing

BC3 #14599 adds what the current user can do with a recording, and how much is
archived in it:

| Resource | Fields |
|---|---|
| To-do | `can_move`, `can_archive_or_trash`, `can_share_publicly` |
| To-do list | the three above, `archived_todos_count`, `archived_groups_count` |
| To-do list group | `can_move`, `can_archive_or_trash`, `can_share_publicly` |
| To-do set | `can_move`, `can_share_publicly`, `archived_todos_count`, `archived_todolists_count` |
| Card table | `can_move`, `can_share_publicly`, `archived_columns_count` |
| Card table list | `archived_cards_count`; a `Kanban::Column` also `can_move`, `can_archive_or_trash` |

The permission keys are emitted only by the endpoints that pass
`permissions: true`, so the same to-do carries them from `GET /todos/:id` and
not from, for example, a report. The SDK models none of the fields.

## Why it matters

Without them a client cannot know before the call whether a move, archive or
trash will answer `403`. Low demand: the write itself still reports it.

## Suggested API shape

Optional Boolean and Integer members on the structures above. They must be
optional: which endpoint answered decides whether the permission keys exist.

## Implementation notes for BC3

Nothing further.

## SDK absorption plan when this lands

A spec PR adds the members, regenerates, and extends the fixtures. No route
changes, so the route allowlist is untouched.
