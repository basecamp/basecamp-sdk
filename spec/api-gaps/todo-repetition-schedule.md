---
gap: todo-repetition-schedule
status: absorbed-in-sdk
detected: 2026-12-04
sdk_demand: high
bc3_pr: 14824
bc3_refs:
  introduced_in: "BC3 #14824 (f7fb86a2fc), merged to master 2026-12-05: wraps repetition_schedule_attributes, keeps a schedule a JSON update omits, documents both"
  routes:
    - PUT /:account_id/buckets/:bucket_id/todos/:id.json
    - POST /:account_id/buckets/:bucket_id/todolists/:todolist_id/todos.json
  controllers:
    - app/controllers/todos_controller.rb
  related_existing_api:
    - ReplaceTodo
    - CreateTodo
    - CreateTodosetTodo
    - GetTodo
smithy_refs:
  - Todo
  - RecurrenceSchedule
  - TodoRepetitionScheduleAttributes
  - TodoRepetitionPattern
  - ReplaceTodo
  - CreateTodo
  - CreateTodosetTodo
---

# A to-do's repetition schedule: rendered, not documented, and lost on every API update

## What's missing

Nothing, as of BC3 #14824 (`f7fb86a2fc`, merged 2026-12-05) and its absorption here. Before it,
BC3 rendered a repeating to-do's `repetition_schedule` (`app/views/api/todos/_todo.json.jbuilder`)
and `TodosController` permitted `repetition_schedule_attributes` on create and update, but
`doc/api/sections/todos.md` named neither and the spec modeled neither.

`wrap_parameters :todo` listed `Todo.attribute_names` plus the two id lists, which left
`repetition_schedule_attributes` out of `params[:todo]` for a flat JSON body. Since
`TodosController#update` rebuilds the `Todo` from the request, a flat JSON PUT could never
carry a schedule, and every one ended a repeating to-do's repetition.

The other fields a partial body clears (`description`, `starts_on`, `due_on`,
`assignee_ids`, `completion_subscriber_ids`) are the documented contract, not this gap.
The doc says "Pass all existing parameters… Omitting a parameter will clear its value", and
the merge-safe composites already carry each of those fields.

## Why it matters

The documented rule couldn't be followed for a parameter the doc didn't name and the server
wouldn't read. Every API client ended repetitions on edit. For the SDK, it broke the §5
promise of the merge-safe `update` and `edit` composites that an omitted field is
untouched: they round-tripped every documented field, and the server still ended the repetition.
Mobile clients reading to-dos through the SDK also lost the schedule itself, so a repeating
to-do showed no recurrence.

## Suggested API shape

What BC3 #14824 shipped:

- `repetition_schedule_attributes` is wrapped, so a flat JSON create or update carries it:
  `schedule` (`frequency`, `days`, `week_instance`, `week_interval`,
  `month_interval`) plus `repeats_until`.
- An update keeps the current schedule when the body doesn't mention it, a named exception to
  omission clearing. Sending it decides the schedule, and `null` or a blank `frequency` stops it.
- Both are documented on create and update.

## Implementation notes for BC3

Done in #14824. A kept schedule follows the dates the update leaves, and it stops when the
update clears both dates.

## SDK absorption plan when this lands

Absorbed:

- `Todo.repetition_schedule` reads the ten-key `RecurrenceSchedule` schedule entries read
  (`RecurrenceSchedule#as_json` serves both), not a second shape.
- `CreateTodo`, `CreateTodosetTodo` and `ReplaceTodo` take `repetition_schedule_attributes`
  (`TodoRepetitionScheduleAttributes`), and `ReplaceTodo` declares it
  `preservedOnOmission`.
- The merge-safe composites never send the schedule back. `update` takes it as an explicit
  member and `edit`'s `TodoFields` as a write-only directive like `notify`, sent only when the
  caller sets it. A blank `frequency` is the stop every SDK can send, since a composite never
  puts `null` on the wire. It is not a read-modify-write member: the server keeps an omitted
  schedule, so echoing the read shape back would only risk a write the caller didn't ask for.
- Conformance: `todos_write.json` (`update-repetition`, `edit-repetition`,
  `replace-repetition`, and the `update-merge` and `edit-clear` cases that pin the schedule is
  not sent back).
- The provenance pin predates #14824. This absorption models a merged contract past it and
  leaves the repin, which triages the whole range, to the next sync.
