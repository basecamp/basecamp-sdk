---
gap: todolist-expanded-read
status: absorbed-in-sdk
detected: 2026-12-03
sdk_demand: medium
smithy_refs:
  - "GetTodolistOrGroupInput.expanded"
  - "Todolist.plain_text_description, remaining_todos, groups, recently_completed_todos"
  - "Todoset.todolists, hill_chart_url, app_todoslists_url"
  - "TodosetTodolist structure"
  - "ListTodosetTodos operation"
bc3_refs:
  routes:
    - "GET /:account_id/todolists/:id.json?expanded=true"
    - "GET /:account_id/buckets/:project_id/todosets/:todoset_id/todos.json"
    - "GET /:account_id/todosets/:id.json"
  controllers:
    - app/controllers/todolists_controller.rb
    - app/controllers/todos_controller.rb
  related_existing_api:
    - GetTodolistOrGroup
    - GetTodoset
    - ListTodos
    - CreateTodosetTodo
---

# To-do reads the SDK did not model

Read contracts that BC3 renders today and the spec left out: two that
`doc/api/sections/` does not describe (the `expanded` to-do list read and
the loose to-do list), and to-do set members it documents but the spec never
modelled. Verified against bc3 `master` at `8355de35dab` (2026-12-03), and
unchanged from the revision `spec/api-provenance.json` currently pins, so the
SDK absorbs them without a repin.

## What's missing

### The expanded to-do list read

`todolists#show` casts `params[:expanded]` to a boolean
(`app/controllers/todolists_controller.rb:23`) and hands it to
`todolists/_todolist.json.jbuilder`, which, when it is true, adds:

- `plain_text_description`, when the list has a description;
- `remaining_todos`, the list's incomplete to-dos in position order;
- for a to-do list (not a group), `groups`, rendered through
  `_todolist_children.json.jbuilder` with `expanded: true`, so each group
  carries its own `remaining_todos`;
- for a to-do list, `recently_completed_todos`.

`doc/api/sections/todolists.md` does not mention `expanded`. That is the
documentation gap; the contract itself is in the jbuilder.

### The to-do set's list previews and hill chart URL

`todosets/_todoset.json.jbuilder` renders a `todolists` array (each element:
`id`, `title`, `description`, the shared progress partial's `completed` and
`completed_ratio`, `url`, `app_url`) and, when hill charts are active or
enabled on the set, `hill_chart_url`. `description` is the recordable's
description and is `null` for a list without one. Both appear in the example
in `doc/api/sections/todosets.md`; the spec had not modelled them.

### `app_todoslists_url`, BC3's spelling

The same partial emits the app URL for the set's lists as
`app_todoslists_url`, an extra "s", and the documented example shows the
same key. The spec modelled the intended spelling, `app_todolists_url`,
which BC3 has never sent, so every SDK read it as absent.

### Listing loose to-dos

`todos_controller.rb` serves `index` under the to-do set as well as under a
list (BC3 routes `todosets/:todoset_id/todos` inside the bucket scope only),
with the same `status`/`completed` parameters, Link-header pagination and
`X-Total-Count`. BC3 #12359 documented the create form on that route
(`CreateTodosetTodo`, see [todoset-direct-todo-create](todoset-direct-todo-create.md))
but not the list.

## Why it matters

The expanded read gives a client a list's open to-dos, its groups and its
recent completions in one request, where the documented surface takes one
list read plus a to-do list read per group. The previews let a client draw a
to-do set's lists without reading each one. Loose to-dos had no list
operation at all, so a client could create one but never read it back except
one recording at a time.

## Suggested API shape

Document what BC3 already serves: the `expanded` parameter in
`todolists.md`, and `GET /buckets/:bucket_id/todosets/:todoset_id/todos.json`
in `todos.md` beside the create form. Rename `app_todoslists_url` to
`app_todolists_url`, ideally emitting both for a while.

## Implementation notes for BC3

- The cache key includes the `expanded` flag, so an expanded and an
  unexpanded read never share a cached body.
- No other route that renders a Todolist passes `expanded`, and
  `todosets#show` ignores it.
- The typo lives in `app/views/api/todosets/_todoset.json.jbuilder` and in
  the example in `doc/api/sections/todosets.md`.

## SDK absorption plan when this lands

Already absorbed. The spec models `expanded` on `GetTodolistOrGroup` alone
(`GetTodoset` gets no parameter), the four expanded members as optional
`Todolist` members with `groups` recursive, `Todoset.todolists`
(`TodosetTodolist`) and `hill_chart_url`, and `ListTodosetTodos`.
`app_todoslists_url` is modelled and `app_todolists_url` kept as a
deprecated member; if BC3 renames the key, the deprecated member starts
carrying it and the misspelt one can be deprecated in turn.

Not absorbed here:

- `can_move`, `can_share_publicly`, `archived_todos_count` and
  `archived_todolists_count` on the to-do set are modelled by #1137.
- `repetition_schedule` on a repeating to-do waits on the
  `RecurrenceSchedule` shape in #1138.
