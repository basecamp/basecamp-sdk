---
gap: todo-repetition-schedule
status: partial-coverage
detected: 2026-12-04
sdk_demand: high
bc3_refs:
  routes:
    - PUT /:account_id/buckets/:bucket_id/todos/:id.json
    - POST /:account_id/buckets/:bucket_id/todolists/:todolist_id/todos.json
  controllers:
    - app/controllers/todos_controller.rb
  related_existing_api:
    - ReplaceTodo
    - CreateTodo
    - GetTodo
---

# A to-do's repetition schedule: rendered, not documented, and lost on every API update

## What's missing

BC3 renders a repeating to-do's `repetition_schedule` (`app/views/api/todos/_todo.json.jbuilder`).
`TodosController` permits `repetition_schedule_attributes` on create and update. But
`doc/api/sections/todos.md` names neither, and the spec models neither.

`wrap_parameters :todo` lists `Todo.attribute_names` plus the two id lists, which leaves
`repetition_schedule_attributes` out of `params[:todo]` for a flat JSON body. Since
`TodosController#update` rebuilds the `Todo` from the request, a flat JSON PUT can never
carry a schedule, and every one ends a repeating to-do's repetition.

The other fields a partial body clears (`description`, `starts_on`, `due_on`,
`assignee_ids`, `completion_subscriber_ids`) are the documented contract, not this gap.
The doc says "Pass all existing parameters… Omitting a parameter will clear its value", and
the merge-safe composites already carry each of those fields.

## Why it matters

The documented rule can't be followed for a parameter the doc doesn't name and the server
won't read. Every API client ends repetitions on edit. For the SDK, it breaks the §5
promise of the merge-safe `update` and `edit` composites that an omitted field is
untouched: they round-trip every documented field, and the server still ends the repetition.

## Suggested API shape

- Wrap `repetition_schedule_attributes` so a flat JSON create or update can carry it:
  `schedule` (`frequency`, `days`, `week_instance`, `week_interval`,
  `month_interval`) plus `repeats_until`.
- On update, keep the current schedule when the body doesn't mention it. This is a named
  exception to omission clearing. No client could have sent the schedule back, so none can
  depend on omission clearing it. Sending it decides the schedule, and `null` or a blank
  `frequency` stops it.
- Document both on create and update.

## Implementation notes for BC3

BC3 #14824 (open) does all three. Once it merges, this entry moves to
`addressed-in-bc3-pr-14824`. A kept schedule follows the dates the update leaves, and it
stops when the update clears both dates.

## SDK absorption plan when this lands

- The composites keep schedules with no change, because they never send the member.
  Conformance pins that (`todos_write.json`).
- Model `repetition_schedule_attributes` on `CreateTodo` and `ReplaceTodo`, and as an
  explicit member of the update request. Setting it decides the schedule, and leaving it
  unset sends nothing.
- Model the read member `repetition_schedule` on `Todo`. Use the ten-key
  `RecurrenceSchedule` shape that schedule entries read back (`RecurrenceSchedule#as_json`
  serves both) once #1138 lands it, rather than a second shape.
- Don't add it to `TodoFields` as a read-modify-write member. The server keeps an omitted
  schedule, so echoing the read shape back would only risk a write the caller didn't ask for.
