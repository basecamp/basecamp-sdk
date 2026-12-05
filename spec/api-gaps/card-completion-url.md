---
gap: card-completion-url
status: partial-coverage
detected: 2026-12-04
sdk_demand: low
smithy_refs:
  - "Card structure (completion_url)"
bc3_refs:
  introduced_in: master
  routes:
    - POST /:account_id/buckets/:bucket_id/todos/:id/completion.json
  controllers:
    - app/views/api/kanban/cards/_card.json.jbuilder
    - app/controllers/todos/completions_controller.rb
  related_existing_api:
    - SetCardStepCompletion
---

# Card completion_url points at the to-do completion route

## What's missing

`api/kanban/cards/_card.json.jbuilder` renders `completion_url` with
`completion_bucket_todo_url`. `Todos::CompletionsController` finds its recording
with `Current.account.recordings.not_deleted.todos.find(params[:id])`, which
holds only `Todo` recordables, so the link answers 404 for a card. Verified
against bc3 `8355de35dab4` by reading the code, not by a live request.

## Why it matters

The SDK cannot type the member as a completion link (SPEC §24) while it
names a route that cannot complete a card, so `Card.completion_url` stays an
untyped string.

## Suggested API shape

A card `completion_url` that completes the card (a card-scoped completion route), or no `completion_url` on cards.

## Implementation notes for BC3

Either route `completion` for cards to a controller that finds `Kanban::Card` recordings, or render the key only for to-dos.

## SDK absorption plan when this lands

Type `Card.completion_url` with a link kind (a new `CardCompletion` kind if the route is new) and add its action operations, per SPEC §24.

## SDK coverage today

None. Closes when bc3 emits a card completion URL that works, or drops the key.
