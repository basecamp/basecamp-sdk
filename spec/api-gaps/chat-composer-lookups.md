---
gap: chat-composer-lookups
status: ambiguous
detected: 2026-12-27
sdk_demand: medium
bc3_refs:
  introduced_in: "Web endpoints bc3 never declared part of the API; read at bc3 master 14b85bf273"
  routes:
    - "GET /:account_id/autocompletables/integrations.json"
    - "GET /:account_id/embeds/patterns.json"
  controllers:
    - app/controllers/autocompletables/integrations_controller.rb
    - app/controllers/embeds/patterns_controller.rb
  related_existing_api:
    - ListChatbots
    - CreateEmbed
---

# What a chat composer looks up: chatbots to command, links to embed

## What's missing

Two lists a chat composer needs, which Basecamp's web composer reads:

- `GET /autocompletables/integrations.json`: the chatbots in the account that
  take commands, for completing `!name`. `ListChatbots` says which ones take
  commands (`command_url`) only to an administrator.
- `GET /embeds/patterns.json`: the regular expressions of links Basecamp can
  embed, which tell a composer whether to offer a preview for a pasted link.

The API host answers both today, because it refuses only writes from controllers
that aren't part of the API. But neither controller declares
`serves_api_requests`, and neither route has an API test or a page in `doc/api`.
They could change or go away with no notice, so the SDK doesn't model them.

## Why it matters

Both mobile apps' composers read the chatbots, and iOS reads the patterns. Until
these are part of the API, each app keeps its own request for them.

## Suggested API shape

Both can stay as they are; what is missing is bc3 saying so:

- the chatbots with the fields a person has in other lists, plus the command name
- the patterns as `[{ "source": "…", "options": "…" }]`, documented as JavaScript
  regular expressions, or an answer to "can Basecamp embed this URL?" instead,
  which no client has to run a regular expression for

## Implementation notes for BC3

Declare `serves_api_requests` on both controllers, add API tests and document
them.

## SDK absorption plan when this lands

`ListCommandableChatbots` on `Campfires` and `ListEmbedPatterns` on `Embeds`,
both plain reads with no pagination.
