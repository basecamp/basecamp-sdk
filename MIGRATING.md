# Migrating

Upgrade notes for consumers of the Basecamp SDKs. One section per release that
breaks something, newest first. Read the section for your version range before
you upgrade, not after.

## What an upgrade may do to your app

- **What we know a release asks of you is in its section here.** A release with
  no section asks nothing that we know of. A patch release (0.64.1) never has
  one: a change you must react to waits for a minor release (0.65.0).
- **Code of yours that sends the SDK's requests gets no new duties before 1.0**,
  with one exception. That code is a request executor, an HTTP engine or
  transport, or a store of saved responses. The exception is a fix for a
  security problem, or for lost or wrong data. It comes in a minor release, and
  its section says what to change.
- **The executor conformance suite can still get stricter** about rules
  [SPEC.md](SPEC.md#request-executor-conformance) already has. If your executor
  fails a new case like that, it has a bug the suite used to miss.

From v0.62.0 on, a section opens with **what no compiler will tell you**, by
language. That list also covers what changes when plain JavaScript runs, or
Python that you don't type-check. The rest of the section explains it, and helps
with the errors a compiler or type checker does give you.

This file exists because the repo generates its release notes from PR labels
(see [CONTRIBUTING.md](CONTRIBUTING.md)). That produces an accurate list of what
merged; it cannot tell you which of those changes your code has to react to, or
what wrong behaviour you get if you ignore one. This file is that half.

---

# Unreleased

**What no compiler will tell you:**

- **Every language**: asking which container a check-in answer files into now
  gives the question kind. It used to give none, because Basecamp refused to move
  or copy an answer. Code that treats "no container" as "can't be filed" starts
  offering answers. In Python, Ruby and plain JavaScript, a branch over the
  container kinds that has no question case falls through.

### Move and copy check-in answers between questions (every SDK)

Basecamp now moves and copies a check-in answer to another question, in the same
project or another (basecamp/bc3#15167). `FilingContainerFor` and its
counterparts return the new `question` kind for `Question::Answer`.

What to change: a `when` in Kotlin or a `switch` in Swift over `FilingContainer`
that has no default needs a question case. So does a TypeScript `switch` or
`Record` that must cover every kind. Rust's enum is already `#[non_exhaustive]`,
so a match there builds as before and takes its `_` arm for a question.

### Change one date of a repeating event (every SDK)

`schedules.replaceEntryOccurrence` changes one date of a recurring schedule
entry, or that date and every later one (basecamp/bc3#14751). Read the
occurrence first and send everything it should keep: Basecamp clears what the
request leaves out. The SDK never resends this request, because a saved change
has already split the series.

What to change: nothing, unless you have a Swift fake of
`SchedulesServiceProtocol` that isn't marked `BasecampFake`: it needs the new
method. Kotlin's `SchedulesApi` gives a fake a throwing default.

### Choose who is notified about an upload (every SDK)

`uploads.create` takes `notify`, as messages and documents do
(basecamp/bc3#14348).

What to change: nothing, unless you build the request by hand.

- **Rust**: `CreateUploadRequestContent` has a new `notify` field, so a struct
  literal needs it. Use `CreateUploadRequestContent::new(...)` or add
  `notify: None`.
- **Go**: `CreateUploadRequest` has a new `Notify` field, as does its `generated`
  counterpart. A literal without field names stops compiling: name the fields.

### See whether the plan can archive and trash projects (every SDK)

The account's `limits` include `can_archive_and_trash_projects`
(basecamp/bc3#14076). When it is false, archiving a project answers 403 and
trashing one deletes it permanently.

What to change: nothing, unless you build the limits by hand, usually in a test.
Go's `AccountLimits` has a new `CanArchiveAndTrashProjects` field, so a literal
without field names stops compiling.

# v0.66.0

### Post a comment as a reply to another comment (every SDK)

`comments.create` takes the ID of the comment being answered, and optionally the
part of it to quote (basecamp/bc3#14768). Basecamp then shows the new comment as
a reply, as it does on the web. If that comment is in the trash or on another
recording, Basecamp answers 404 and posts nothing.

What to change: nothing, unless you build the request by hand.

- **Rust**: `CreateCommentRequestContent` has new `original_id` and `excerpt`
  fields, so a struct literal needs them. For a comment that isn't a reply, use
  `CreateCommentRequestContent::new(content)` or add `original_id: None` and
  `excerpt: None`.
- **Go**: `CreateCommentRequest` has new `OriginalID` and `Excerpt` fields, as
  does its `generated` counterpart. A literal without field names, such as
  `basecamp.CreateCommentRequest{"new"}`, stops compiling: name the field, as in
  `basecamp.CreateCommentRequest{Content: "new"}`.

# v0.65.0

**What no compiler will tell you:**

- **Every language**: creating a chat line answers no line when the message goes
  to a chatbot. Most SDKs raised an error. Check for the line before you read it:
  in Go it is nil with a nil error, so `line.ID` panics. It is `nil` in Ruby,
  `None` in Python and `undefined` in plain JavaScript.
- **Every language**: resolving a subscription's URL that has a query, such as
  `?page=2`, now sets `hasUnappliedQuery`.
- **Plain JavaScript**: `campfires.createUpload` and `subscriptions.get` take
  options of their own before `requestOptions`. A call that still passes
  `requestOptions` there has its `signal` and `headers` ignored.
- **Kotlin, Swift, Rust**: a My Assignments answer no longer decodes if it lacks a
  field that is now required, as JSON a test wrote by hand may. A real answer has
  them all, new or saved, except for a to-do in an old list that has no name. Its
  `parent.title` is null, and the whole answer fails to decode.
- **Go**: a 409 or 410 from `MoveAndWait` or `CopyAndWait` is now a
  `*FilingMayHaveStartedError`, so a check for `*FilingRefusedError` no longer
  matches it.
- **Kotlin**: on the client the SDK builds, a file or stream upload now times out
  when it has stopped moving, not when the whole upload takes too long.

### Move or copy a recording and wait for it (TypeScript, Python, Ruby, Rust, Kotlin, Swift)

Go's `MoveAndWait` and `CopyAndWait` are now in all seven SDKs. Each starts the
move or copy with one call, then polls the filing until Basecamp finishes it, a
minute by default. When it doesn't finish, the error says how far it got, and
only a refused start is safe to try again.

| SDK | Methods | When it doesn't finish |
|-----|---------|------------------------|
| TypeScript | `recordings.moveAndWait` / `copyAndWait` | a `FilingError` subclass, not a `BasecampError` |
| Python | `recordings.move_and_wait` / `copy_and_wait` | a `FilingError` subclass, not a `BasecampError` |
| Ruby | `recordings.move_and_wait` / `copy_and_wait` | a `Basecamp::FilingError` subclass, not a `Basecamp::Error` |
| Rust | `recordings().move_and_wait` / `copy_and_wait` | an `Error` to match with `FilingError::of` |
| Kotlin | `recordings.moveAndWait` / `copyAndWait` | `BasecampException.FilingFailure` |
| Swift | `recordings.moveAndWait` / `copyAndWait` | `FilingError`, not a `BasecampError` |

What to change:

- **Kotlin**: `BasecampException` is sealed, so an exhaustive `when` over it
  needs a branch for `FilingFailure`. Nothing but these two methods throws it.

### A 409 or 410 no longer reads as a refused move or copy (Go)

Since v0.62.0 a move or copy carries an `Idempotency-Key`, and Basecamp can
answer one with a 409 or 410 about that key: an earlier request under it is
still running, or may already have filed. `MoveAndWait` and `CopyAndWait`
returned a `*FilingRefusedError` for these, which says nothing was filed and
trying again is safe, so trying again could make a second copy. They now return
a `*FilingMayHaveStartedError`.

What to change: nothing, if you check for the result after a
`*FilingMayHaveStartedError`. Code that looked for a 409 or 410 inside a
`*FilingRefusedError` finds it in `FilingMayHaveStartedError.Err` instead.

### Comment updates can refuse to overwrite a newer edit (every SDK)

Comments now read back a `content_version`, and `comments.update` takes it, as
messages and documents have since v0.62.0 (basecamp/bc3#15264). Send the version
you read, and if someone has edited the comment since, Basecamp answers 409,
saves nothing, and the SDK reports a content version conflict. Without it, an
update still overwrites that edit without telling anyone.

What to change: nothing, unless you build one of these types by hand.

- **Rust**: `UpdateCommentRequestContent` and `Comment` have a new
  `content_version` field, so a struct literal of either needs it. To update
  without the check, use `UpdateCommentRequestContent::new(content)` or add
  `content_version: None`.
- **Go**: `UpdateCommentRequest` and `Comment` have a new `ContentVersion`
  field, as do their `generated` counterparts. A literal without field names,
  such as `basecamp.UpdateCommentRequest{"new"}`, stops compiling: name the
  fields, as in `basecamp.UpdateCommentRequest{Content: "new"}`.

### Assignments have the fields Basecamp always sends (all SDKs)

These were optional though answers carry them, so typed code had to handle an
absence that doesn't happen, with one exception below:

- **`MyAssignment`**: `app_url`, `content`, `bucket`, `completed`, `type`,
  `assignees`, `comments_count`, `has_description`, `parent` and `children`.
  `starts_on`, `due_on` and `priority_recording_id` stay optional.
- **`MyAssignmentBucket`**: `name` and `app_url`.
- **`MyAssignmentParent`**: `title` and `app_url`. Basecamp still sends a null
  `title` for a to-do in an old list that has no name.
- **The assignments answer**: `priorities` and `non_priorities`.

What to change:

- **Kotlin, Swift, Rust**: drop the null handling. Swift and Rust stop
  compiling where you unwrap one of these; Kotlin warns on a needless `?.` or
  `?:`. Code that builds one of these models by hand, such as a test, must pass
  the new fields. The constructors' parameter order changed too: name the
  arguments in Kotlin, and reorder them in Swift.
- **Swift**: these fields are `let` now, so assigning to one, or appending to
  `priorities`, no longer compiles. Build a new model with the changed value,
  or keep what changes in a type of your own.
- **TypeScript, Python**: types only. Code that builds one of these by hand must
  include the new fields.
- **Go**: the `basecamp` package keeps its field types. In `generated`, the
  fields are values where they were pointers.
- **Ruby**: the types' `required_fields` lists grow. Nothing else changes.

### Posting to chat: files, chatbot commands, and no line back (all SDKs)

Creating a Campfire line can now post one line of several files already
uploaded (`type` of `upload`, with `name` and `sgid`) and a chatbot's command
(`type` of `integration_command`, with `service_name`, `command` and `content`).
Two things change for text:

- **`content` is optional**, because a line of files has none. Text still needs
  it, and Basecamp refuses text without it. A chatbot's command needs it too: it
  is the message as typed, such as `!deploy beta`, where `service_name` is
  `deploy` and `command` is `beta`.
- **The method can answer nothing.** When a message goes to a chatbot (a
  command, or any text in a Ping with one), Basecamp takes it and answers `202`
  with no line. The error most SDKs raised made a sent message look lost. The
  line arrives in the chat soon after.

Uploading a file to a chat takes an optional `uuid`, which the line carries back,
as creating a line does.

What to change:

- **Kotlin**: `createLine` returns `CampfireLine?`. Where it is `null`, show the
  message as sent. `createUpload` takes `options` before `requestOptions`: name
  `requestOptions` if you pass it by position. A hand-written fake of
  `CampfiresApi` must follow both signatures.
- **Swift**: `createLine` returns `CampfireLine?`, with the same meaning.
  `createUpload` takes `options:` before `requestOptions:`; calls are unchanged,
  and a hand-written fake of the protocol must follow both signatures.
  `CreateCampfireLineRequest`'s `content` is a `String?`.
- **Rust**: `create_line` returns `Option<CampfireLine>`. `content` is an
  `Option<String>`, so `CreateCampfireLineRequestContent::new(content)` is gone:
  use `CreateCampfireLineRequestContent { content: Some(…), ..Default::default() }`.
  `create_upload` and `create_upload_with_body` take a
  `&CreateCampfireUploadParams`, which holds the `uuid`, after `name`: pass
  `&Default::default()` for none.
- **TypeScript**: `createLine` resolves to `CampfireLine | undefined`, and leaves
  it to Basecamp to refuse text without `content` (a validation error either way).
  `createUpload` takes its options before `requestOptions`: pass `undefined` for
  them if you pass `requestOptions`.
- **Python, Ruby**: `create_line` can return no line, and `content` is optional.
- **Go**: `CreateLineOptions` has new fields, so a literal without field names
  stops compiling: name them, as in `basecamp.CreateLineOptions{UUID: id}`.
  `CreateUpload` and `CreateUploadFromBody` take an optional
  `*CreateUploadOptions`; an interface that names them needs the new signature.
  In `generated`, `Content` is a pointer.

### Subscribers past the first 50 (all SDKs)

A recording's subscription lists 50 subscribers at a time, and the SDKs could
read only the first 50, though `count` was the full number. Reading one takes a
`page` now. Where your app shows who is subscribed, read pages until one has
nobody on it. Don't wait to have `count` people: when someone unsubscribes while
you read, you never will.

Reading one from a link (`getByLink`) takes no `page` and still answers the first
50. For the rest, call `get` with the recording's id.

What to change:

- **All SDKs, if you resolve URLs**: as before, the result names the read without
  the query, so `get` answers the first page unless you pass `page` yourself.
  `hasUnappliedQuery` tells you so: `has_unapplied_query` in Python, Ruby and
  Rust, `HasUnappliedQuery` in Go.
- **Kotlin**: `subscriptions.get` takes `options` before `requestOptions`: name
  `requestOptions` if you pass it by position. A hand-written fake of
  `SubscriptionsApi` must follow the new signature.
- **Swift**: `get` takes `options:` before `requestOptions:`; calls are
  unchanged, and a hand-written fake of the protocol must follow the new
  signature.
- **Rust**: `subscriptions().get` takes a `&GetSubscriptionParams`; pass
  `&Default::default()` for the first page.
- **TypeScript**: `get` takes its options before `requestOptions`: pass
  `undefined` for them if you pass `requestOptions`.
- **Python, Ruby**: nothing. `page` is a new keyword.
- **Go**: `Get` takes an optional `*SubscriptionGetOptions`; an interface that
  names it needs the new signature.

# v0.64.0

**What no compiler will tell you:**

- **Go**: `Calendar.Color` is a pointer now. `a.Color == b.Color` still
  compiles, and is false for two red calendars. Printing it prints an address.
- **Kotlin, Swift, Rust**: a notification, notifications answer or project that
  your app saved, or a test wrote by hand, no longer decodes if it lacks a field
  that is now required.

### Fields Basecamp always sends are required (all SDKs)

These were optional though every answer carries them, so typed code had to
handle an absence that never happens:

- **`Notification`**: `section`, `unread_count`, `readable_sgid`,
  `readable_identifier`, `title`, `type`, `icon_type`, `bucket_name`,
  `creator`, `app_url`, `unread_url`, `bookmark_url` and `subscribed`.
- **The notifications answer**: `unreads`, `reads`, `memories` and
  `bubble_ups`. `scheduled_bubble_ups` stays optional: `limit_bubble_ups`
  leaves it out.
- **`Project`**: `people`.

What to change:

- **Kotlin, Swift, Rust**: drop the null handling. Swift and Rust stop
  compiling where you unwrap one of these; Kotlin warns on a needless `?.` or
  `?:`. Code that builds one of these models by hand, such as a test, must pass
  the new fields. The constructors' parameter order changed too: name the
  arguments in Kotlin, and reorder them in Swift.
- **Kotlin, Swift, Rust**: an answer without one of these fields now fails to
  decode. Basecamp's own answers have them. JSON written by hand for a test, or
  a notifications answer an app saved before Basecamp began sending `icon_type`
  (June 2026), may not.
- **TypeScript, Python**: types only. Code that builds one of these by hand must
  include the new fields.
- **Go**: the `basecamp` package keeps its field types. In `generated`, the
  fields are values where they were pointers.
- **Ruby**: the types' `required_fields` lists grow. Nothing else changes.

### A calendar's color can be empty (all SDKs)

`Calendar.color` was a required string, but Basecamp sends `null` until someone
picks a color. Kotlin, Swift and Rust failed to read such a calendar, and Go
read `""`. It is now always present and nullable.

- **Kotlin** `String?`, **Swift** `String?`, **Rust** `Option<String>`,
  **Go** `*string`, **TypeScript** `string | null`, **Python** `str | None`.
  Handle the empty case where you read it.

---

# v0.63.0

**What no compiler will tell you:**

- **Go, Kotlin, Rust, Swift**: an upload or attachment with a fractional `width`
  or `height` now decodes, rounded, where it used to fail.
- **Ruby**: the classes in `Basecamp::Types` round a fractional number where they
  used to cut it off. What the services return is unchanged.
- **Every language, whether you upgrade or not**: the activity feed no longer
  applies the filters someone saved on the web. Basecamp changed that, not the
  SDK.

### A fractional pixel dimension rounds instead of failing the read (Go, Kotlin, Rust, Swift, Ruby)

An upload's or attachment's `width` and `height` used to be refused when they
were more than `1e-6` from an integer, and one such record failed the whole
response. Basecamp serves real fractions there (a PDF's page size in points,
`538.125`; a scaled image, `1012.5`). Every finite number now reads as its
nearest integer, ties rounded half away from zero, so `538.125` is `538` and
`1012.5` is `1013`. A value that rounds outside int32 range is still refused.
Ruby's `parse_integer` rounds a Float where it used to truncate it, so
`751.9999999999999` now reads `752`. SPEC.md §10 "Nullable Numeric Dimensions"
has the rule.

What to change:

- Code that relied on a decode error to spot a fractional dimension gets the
  rounded integer instead.
- **Go** `types.FlexIntTolerance` and **Kotlin**
  `FlexibleIntSerializer.TOLERANCE` are deprecated, and stay. Nothing reads
  them any more. Kotlin warns where you read it.

### A message update can remove the category (TypeScript, Python, Ruby, Kotlin, Swift)

Basecamp keeps a message's category when an update leaves `category_id` out,
and removes it when the update sends `"category_id": ""`. These five SDKs could
only leave or set it. They can now remove it too, as Go and Rust already could.
Leaving it unset still keeps the category, and an id still sets it.

| SDK | Removes the category |
|-----|----------------------|
| TypeScript | `client.messages.update(id, { categoryId: "" })` |
| Python | `account.messages.update(message_id=id, category_id="")` |
| Ruby | `account.messages.update(message_id: id, category_id: "")` |
| Kotlin | `account.messages.update(id, UpdateMessageBody(categoryId = IdChange.Clear))` |
| Swift | `account.messages.update(messageId: id, req: UpdateMessageRequest(categoryId: .clear))` |

What breaks, all of it at compile time or in a type checker:

- **TypeScript**: `UpdateMessageRequest["categoryId"]` is now
  `number | "" | undefined`, as is `category_id` on the raw client's
  `UpdateMessageRequestContent`. Code that reads either as a number must
  handle `""`. Code that only sets it is unaffected.
- **Python**: nothing at runtime. `category_id` is typed
  `int | Literal[""] | None` on both clients, and `int | Literal[""]` on the
  `UpdateMessageRequestContent` `TypedDict`. A type checker flags a subclass or
  fake that overrides `update` with the old type, and code that reads the
  `TypedDict` member as an `int`.
- **Ruby**: nothing. Only the documented type changed.
- **Kotlin**: `UpdateMessageBody.categoryId` is an `IdChange?`, not a `Long?`.
  Building one with a `Long` or a `Long?` still compiles, through a second
  constructor. Three uses don't: a literal `null` for the category (name the
  arguments and leave that one out), `copy(categoryId = id)` (write
  `IdChange.To(id)`), and reading the member as a `Long?`.
- **Swift**: `UpdateMessageRequest.categoryId` is an `IdChange?`, not an `Int?`.
  Building one with an `Int`, an `Int?`, a literal or `nil` still compiles,
  through a second initializer. Two uses don't: assigning an `Int` variable to
  the property (write `request.categoryId = .to(id)`; a literal still works),
  and reading it as an `Int?`. JSON you encoded from the old type still
  decodes.

### Activity feed: read a range of days (every SDK)

`GetProgressReport` takes `since` and `until`, the first and last day of a
range, so you can page through several days in one read instead of stepping
`date` back a day at a time. Both days are included, `until` defaults to today,
and events come newest first across the whole range. Days run from midnight to
midnight UTC, for `date` too.

| SDK | The events of August 2026 |
|-----|---------------------------|
| Go | `account.Timeline().Progress(ctx, &basecamp.ProgressOptions{Since: first, Until: last, Limit: -1})`, where `first` and `last` are `basecamp.Date`s |
| TypeScript | `client.reports.progress({ since: "2026-08-01", until: "2026-08-31" })` |
| Python | `account.reports.progress(since="2026-08-01", until="2026-08-31")` |
| Ruby | `account.reports.progress(since: "2026-08-01", until: "2026-08-31")` |
| Kotlin | `account.reports.progress(GetProgressReportOptions(since = "2026-08-01", until = "2026-08-31"))` |
| Swift | `account.reports.progress(options: ProgressReportOptions(since: "2026-08-01", until: "2026-08-31"))` |
| Rust | `account.reports().progress(&GetProgressReportParams { since: Some("2026-08-01".into()), until: Some("2026-08-31".into()), ..Default::default() })` |

Basecamp answers 400 when `until` comes without `since`, `since` is after
`until`, they're more than three months apart, either isn't a real date, or
either is sent with `date`. Go refuses all of those but the three months with a
usage error before sending anything. The other SDKs send what you give them, as
they do for `date`.

While you page through a range that includes today, new events push older ones
onto the next page, so the same event can come back twice. Skip IDs you've
already seen, or end the range yesterday.

What breaks: a Rust `GetProgressReportParams` literal that names every field
needs `since` and `until`, or `..Default::default()`. A Go `ProgressOptions`
literal without field names stops compiling; name the fields. Calls that send
`date`, the filters or nothing make the same requests as before.

### Activity feed: filters saved on the web no longer apply

The v0.62.0 notes below say an omitted project or people list falls back to the
filter the person last saved on the web's activity page, and that a list
matching nothing clears it. Basecamp's API no longer does either. An omitted
list now means every project, or everyone, the caller can see, and a request
leaves the saved filter alone. If you sent a list of every project to get
around the saved filter, you can leave it out. JSON requests to the web's own
host, rather than the API host, still use the saved filter.

Those notes also say to send `filter=everything` so a saved "Starred projects"
view doesn't limit the feed. You don't need to: `filter` has never changed
which events come back, and `filter=starred_projects` doesn't limit the feed to
starred projects. Send their IDs in `project_ids[]` instead. The parameter is
still there, and its docs now say this.

---

# v0.62.0

**What no compiler will tell you:**

- **Every language**: a document `edit` now fails, and saves nothing, when
  someone else changed the document after `edit` read it.
- **Every language**: a create sends an `Idempotency-Key` header, and when its
  response is lost the SDK may send a `GetMyProfile`. A test that expects exact
  requests may fail.
- **Every language but Swift**: a create whose response is lost no longer says it
  can be retried. In Go and TypeScript it is also the SDK's network error now,
  not the transport's own.
- **Every language but Go**: a `configure` hook that adds, removes or changes
  `Idempotency-Key` fails the call. One that sets it only when it is missing now
  does nothing, and your key isn't sent.
- **Every language**: an `Idempotency-Key` you pass yourself is refused if it is
  empty, over 257 characters, or not printable ASCII.
- **Your own executor**, if it stores responses, can fail three new conformance
  cases: `read-your-writes`, `fresh-after-store` and `late-304`.

### Read-your-writes tokens and idempotency keys (breaking)

No signature changed, but two behaviours did, and code that relied on either
needs a change:

1. **A `configure` hook may not touch `Idempotency-Key`** (TypeScript, Ruby,
   Python, Kotlin, Rust and Swift; Go has no hook). The SDK now owns the key,
   as it owns the request's origin and method. A hook that adds, removes or
   changes the header fails the call with a `usage` error before that attempt
   is sent; before, the request went out with whatever key the hook set. To
   send your own key, pass it in the call's request-option `headers`: the SDK
   sends a caller's key exactly as given. One case fails silently: a hook that
   set its key only when the request had none now finds the SDK's key there,
   does nothing, and the create goes out under the SDK's key, not yours. Move
   that key to `headers` too.
2. **A create's lost response is no longer retryable** (every SDK but Swift).
   Code that resent a create because its network error said it was retryable
   should resend it under the key that error carries, or not at all. The
   table below has the details for each SDK.

Against today's Basecamp servers two things differ on the wire:

- Every POST that isn't already safe to resend (a create, an upload, a
  publish) carries `Idempotency-Key: "<uuidv7>"`, which today's servers ignore.
- A client that has had no successful response yet, whose create then fails
  with its response lost (a network error or timeout), sends one
  `GetMyProfile` to ask whether the server honours keys. Today's answer is no,
  and the create's error surfaces as it always did.

No create is resent and nothing is read differently. What changes is a
create's error: each gains the key it sent, and a create's lost response is no
longer marked retryable (in every SDK but Swift, whose `BasecampError.network`
derives it from the case), since a blind resend of a create duplicates it on a
server that doesn't honour keys. Code that resent a create because its network
error said retryable should resend it under the key that error carries, or not
at all. In Go and TypeScript the lost response was the transport's raw error,
which carried no `retryable` at all; it is now the SDK's network error, which
keeps the raw one as its cause.

| SDK | A create's lost response | The key on it |
|-----|--------------------------|---------------|
| Go | `*basecamp.Error`, code `network`, `Retryable` false; it was the transport's raw error, which it now wraps, so `errors.Is` and `errors.As` still reach it but a direct type assertion on it no longer matches | `Error.IdempotencyKey` |
| TypeScript | `BasecampError`, code `network`, `retryable` false; it was the raw fetch rejection (a `TypeError`), now its `cause` | `idempotencyKey` |
| Ruby | `Basecamp::NetworkError`, `retryable?` false (was true) | `idempotency_key` |
| Python | `NetworkError`, `retryable` False (was True) | `idempotency_key` |
| Kotlin | `BasecampException.Network`, `retryable` false (was true) | `idempotencyKey` |
| Rust | `Error` with `ErrorCode::Network`, not retryable (was) | `Error::idempotency_key()` |
| Swift | `BasecampError.network`, unchanged, still `isRetryable` | none: pass your own key |

One more Go-only edge: net/http treats a request carrying `Idempotency-Key` as
safe to resend on its own after a reused connection drops, so the Go client
keeps that resend from a create its server doesn't honour keys for. With a
body it drops the body's replay (and with it the replay on a 307 or 308
redirect, which Basecamp doesn't send for a create); a bodiless create
(`JoinProject`, `PinMessage`, `EnableTool`) goes out with the header named
`idempotency-key` in lower case, the same bytes on the wire, which net/http's
check doesn't count.

Both mechanisms switch on by themselves as the servers ship their halves (SPEC
§13 "Read-Your-Writes Tokens" and "Idempotency Keys").

**Read-your-writes.** A write's response will carry a `Fresh-After` token. The
client keeps each for 15 seconds, up to the four newest (a newer token never
replaces an older one), and sends them, with
`Cache-Control: no-cache`, on its GETs, so a read answered by a lagging replica
either waits for your write or says it didn't (`Freshness: stale`). A stale
answer is never stored in the ETag cache. To confirm a write, read in the
`require` freshness mode: anything short of `Freshness: fresh` fails with a
not-confirmed error instead of handing you an old copy.

Set it per call, with the request options every operation takes:

| SDK | Options | Error |
|-----|---------|-------|
| Go | `basecamp.WithRequestOptions(ctx, basecamp.RequestOptions{Freshness: basecamp.FreshnessRequire})` | `*basecamp.NotConfirmedError` |
| TypeScript | `{ values: { [FRESHNESS_MODE]: "require" } }` | `NotConfirmedError` |
| Ruby | `Basecamp::RequestOptions.new(freshness: :require)` | `Basecamp::NotConfirmedError` |
| Python | `RequestOptions(freshness="require")` | `basecamp.NotConfirmedError` |
| Swift | `RequestOptions().with(FreshnessMode.Key.self, .require)` | `NotConfirmedError` |
| Kotlin | `RequestOptions.with(FreshnessMode.Key, FreshnessMode.Require)` | `NotConfirmedException` |
| Rust | `RequestOptions::new().freshness(FreshnessMode::Require)` | `ErrorCode::NotConfirmed` |

The error is its own type (Swift's and Kotlin's sit outside the closed
`BasecampError`, so exhaustive switches still compile) and carries what the
server said (`stale` or `unknown`). A CLI exits 7 on it, as on
any `api_error`. Until a server sends tokens, `require` always
fails: use it only where you would otherwise hold and re-read. `omit` sends no
token, for background pollers.

The client's jar is reachable for traffic the SDK doesn't send:
`client.freshAfter` (`tokens()`, `absorb(token)`, `clear()`; Go
`client.FreshAfter()`, Ruby and Python `client.fresh_after`, Rust
`client.fresh_after()`). Hand `tokens()` to your own networking or a WebView,
and `absorb` a token it received.

**App executors.** Nothing new to implement: the token goes out in
`ExecutorRequest.headers` and comes back in `ExecutorResponse.headers`. Things
to check in yours, which the executor conformance suite's new
`read-your-writes` and `fresh-after-store` cases check:

- Return the response's headers unchanged (a revalidated 304: the 304's
  `Freshness`), and send the request's as given.
- Don't store a response marked `Freshness: stale`. The server also sends
  `Cache-Control: private, no-store` with it, so a cache that honours
  `no-store` already complies.
- For 15 s after a write every GET carries `Fresh-After`. If your store
  decides what to cache by the request's headers, don't let `Fresh-After`
  turn it off: send that GET to the origin (never answer it from storage),
  with the validators you would send anyway, and store the 200 it brings back.
  A store that steps aside for it keeps the body from before the write, and
  the next cache-first read shows the old state.
- Never store the `Fresh-After` or `Freshness` response headers, and answer a
  304 with the 304's own, not the stored response's. A stored `fresh` would
  confirm a `require` read the server never confirmed.

**Idempotency keys.** Every non-idempotent POST of a generated operation
carries a key: a UUIDv7, minted at the call's first send and the same on every
attempt. A server that honours keys says so with `Idempotency-Key-Honored: ?1`
on its responses, and from then on the client retries a create as it retries
any other request (its declared statuses, network errors, and a 409 meaning
the first attempt is still running), with the same key. A 2xx without that
header withdraws it. The window a server remembers keys for is its own
setting; the SDK reads no number. A key the server has forgotten is one it
refuses, never one it runs again.

When the outcome can't be known, the SDK says so instead of guessing:

- A server's refusal of a key that is too old, or of a resend whose first
  attempt failed midway, raises the outcome-unknown error, which names the
  key: `OutcomeUnknownError` (TypeScript, Ruby, Python, Swift),
  `OutcomeUnknownException` (Kotlin), `outcome_unknown` (Go, Rust). It exits 7.
- Any other error a create fails with keeps its type and carries the key it
  sent (`idempotencyKey`, `IdempotencyKey`, `idempotency_key`), so a person or
  agent can resend under it. Not in Swift, whose closed `BasecampError` can't
  gain a member: pass your own key there. Nor in Go when a create's answer
  isn't the JSON expected: that stays `encoding/json`'s own error.

To resend a create after a restart (an outbox), mint a UUIDv7 at the write's
first send, persist it with the pending record, and pass it as the caller
header every time. The SDK sends a caller's `Idempotency-Key` exactly as
given, so a key you already pass through request options keeps working; it
refuses (`usage`, before sending) only an empty key, one over 257 characters,
or one with a character outside printable ASCII, which earlier versions sent
and no server can honour. A key that isn't a UUIDv7 is honoured for the
server's window and then forgotten, so only a UUIDv7 is safe to resend late.

Pass your key as that header, not from a `configure` hook (not in Go, which
has none). The `Idempotency-Key` is now the SDK's as the origin and method
are: a `configure` that adds, removes or changes it fails with `usage` before
the request is sent, on every attempt. Earlier versions sent whatever a hook
set; a hook that set the key now needs to move it to the caller header.

Under an app executor, a create built while the origin honours keys arrives
with `idempotent: true` and its declared `retryPolicy`; resend it only with
the same key.

### The executor conformance suite checks reads that carry `Fresh-After` (every SDK)

The executor conformance suite in every SDK has a new case,
`fresh-after-store` (SPEC §13 "Cache Policy and Reactive Reads"), after
`read-your-writes`. An app executor with its own store that passed before can
fail it: one that skips its store for a GET carrying `Fresh-After` (sending no
validators and storing nothing), one that answers such a GET from a fresh
entry, or one that keeps `Freshness` or `Fresh-After` from a stored response.
The checklist under "App executors" above says what to do. An executor that
stores nothing passes.

### Message and document updates can refuse to overwrite a newer edit (every SDK)

Messages and documents now read back a `content_version`, and their updates
take it (basecamp/bc3#15108). Send the version you read, and if someone has
edited the record since, in the browser say, Basecamp answers 409, saves
nothing, and the SDK reports a content version conflict carrying the version
Basecamp holds now. Without it, an update still overwrites that edit without
telling anyone.

```ts
const doc = await client.documents.get(123);
const content = await rework(doc.content); // may take minutes
await client.documents.update(123, { content, contentVersion: doc.content_version });
```

On a conflict, read the record again and reapply your change to what is there
now. Don't resend the same update with the version from the error, and don't
read a version just to send it: both always match, and both erase the edit.

**What changes without you asking:**

- **Documents `edit` can now fail with that conflict.** It sends the version its
  own read answered with. An edit saved to the title or content between `edit`'s
  read and its write used to be overwritten if it touched the same field, and
  kept if it didn't. Now `edit` saves nothing in either case. Call it again to
  run your callback on the document as it is now.
- **Swift and Kotlin: the error type has a new case.** An exhaustive `switch`
  over `BasecampError` needs an arm for `contentVersionConflict`, and an
  exhaustive `when` over `BasecampException` needs one for
  `ContentVersionConflict`, unless it has a `default` or `else`.
- **Rust: `UpdateDocumentRequest` and the generated `UpdateMessageRequestContent`
  and `ReplaceDocumentRequestContent` have a new `content_version` field.** A
  struct literal that names every field needs it, or `..Default::default()`.

### Activity feed: read any day, and filter by project and person

Basecamp's account-wide activity feed (`GetProgressReport`) serves one day
per request, today unless told otherwise, and pages within that day. The SDKs
could send only `page`, so no caller could read past midnight. Every SDK now
sends `date`, `project_ids[]` and `people_ids[]`; read history by stepping
`date` back a day at a time. `GetProjectTimeline` and `GetPersonProgress` do
not take them, because Basecamp ignores them there.

Two server behaviours to know before you send the ID lists. An omitted list
is not "all": Basecamp applies the projects or people the user last picked in
the web's activity view. And a list naming no ID the user can see returns no
events and clears that saved web filter, so send only IDs the API just gave
you.

The feed also takes `filter`, which overrides the saved web view's mode for
one request. Send `filter=everything` with `project_ids[]`: a user whose web
view is set to "Starred projects" otherwise gets only starred projects,
whatever IDs you send.

Go's `TimelineService.Progress` takes `*ProgressOptions` instead of
`*TimelineListOptions`, which breaks source that passes options. Rename the
type: `Limit` and `Page` mean what they did. `ProgressOptions` adds `Date`,
`ProjectIDs`, `PeopleIDs` and `Filter`, and `Progress` refuses an impossible
`Date`, a non-positive ID or an unknown `Filter` with a usage error rather
than sending it. Its single-page sibling, `ProgressPage`, takes
`*ProgressOptions` for the same reason and breaks the same way; passing `nil`
still compiles.

Rust's `GetProgressReportParams` gains four public fields, so a struct
literal that names only `page`, such as `GetProgressReportParams { page:
Some(2) }`, stops compiling. Add `..Default::default()` or set `date`,
`project_ids`, `people_ids` and `filter`. `&Default::default()` is
unaffected. The other SDKs only gain optional parameters.

### The executor conformance suite checks a late 304 (every SDK)

The executor conformance suite in every SDK has a new case, `late-304`
(SPEC §13 "Request Executor"), second to last, before `errors-pass-through`.
It checks the rule v0.56.1 gave the SDK's own stores: a 304 refreshes only
the entry its request validated. The suite holds the 304 answering a networkOnly read's revalidation while
another read stores a newer version under another ETag, then releases it; the
next cache-only read must still answer the newer version. In Swift, Kotlin and
TypeScript, an executor that implements `PageWalkStaging` is checked again
with the held read as a begun walk's page, after that walk commits.

Nothing in the SDK changed, but an app executor with its own store that
passed before can fail this case: one that writes a 304's refresh back
regardless of what was stored meanwhile, or holds it for a walk's commit.
Hold or store a 304's refresh only while the stored entry still carries the
ETag the request sent. An executor that stores nothing, or sends no
validators, passes.

### Rust: a message update can clear the category

`UpdateMessageRequestContent.category_id` was `Option<i64>`, which can leave
a message's category alone or set one but never send the `"category_id": ""`
that removes it. It is now `Option<IdChange>`, which breaks source that sets
it. Write `Some(id.into())` where you wrote `Some(id)`, and clear with
`Some(IdChange::Clear)`. `IdChange` is at `basecamp_sdk::IdChange`. `None`
still leaves the category unchanged.

---

# v0.60.0

### Fixes to v0.59.0's `update` and `edit`

No signature changed. Each fix makes the SDK do what v0.59.0 documented; a
caller who leaned on the old behaviour gets a different result, silently.

- **Kotlin: a repetition schedule with no frequency is no longer sent.** Once
  its nulls are dropped, a `repetitionScheduleAttributes` with no
  `schedule.frequency` (`{"schedule": null}`, `{"schedule": {"frequency":
  null}}`, `{"repeats_until": "…"}` alone, or `{}`) went out as
  `{"repetition_schedule_attributes":{}}`, which stopped the to-do repeating.
  It is now left out, as if unset, and the schedule stays. To stop a to-do
  repeating, send `{"schedule":{"frequency":""}}`, the stop the KDoc has
  always named.
- **Swift, Kotlin, Python and Rust: a schedule entry's `notify: false` is no
  longer sent.** Basecamp acts on the key, not its value, so a sent `false`
  rebuilt a drafted entry's subscribers just as `true` does. Now only `true`
  is sent, as TypeScript, Go and Ruby already did. Kotlin's `editEntry` no
  longer refuses `notify = null`.
- **Kotlin: an ID list changed in place inside `edit` is sent.** A change to
  `assigneeIds`, `completionSubscriberIds` or `participantIds` through a cast
  to `MutableList`, or from Java, was dropped. It is now compared against the
  seeded value and sent, as the other SDKs do.
- **Swift: `edit` and `editEntry` run their closure on the caller's actor.**
  They take `isolation: isolated (any Actor)? = #isolation`. A `@MainActor`
  caller's closure used to run on the cooperative pool; it now runs on the
  main actor, so it should not block.

# v0.59.0

### Every SDK: `update` is one PUT, and `edit` sends only what you assign

All seven SDKs. Basecamp now keeps every field an update leaves out
(basecamp/bc3#15113), so the SDK stops defending them. No signature changed.

- **`update`** on to-dos, to-do lists and documents is one PUT of exactly the
  fields you set. It no longer reads the record first, so it no longer races a
  concurrent edit, and it makes one request where it made two. Schedule
  entries' `updateEntry` still reads first, only to refuse a recurring entry
  with `usage` as before; its PUT carries only the fields you set. A field you leave unset is unchanged; `""`, `[]`
  or `false` clears it, as before. Basecamp settles to-do dates itself: a start
  date fills an empty due date, and clearing the due date clears the start
  date.
- **`edit`** still reads, then PUTs only the fields your callback assigned or
  changed. Assigning the value it already had still sends it. A callback that assigns
  nothing sends no PUT, and `edit` returns what it read. In Go and Rust this
  takes a type change; see the next section.
- **Changing a seeded value in place inside `edit`** still sends it:
  `t.assigneeIds.push(7)` (TypeScript), `t.assignee_ids << 7` or
  `t.content << "!"` (Ruby) and `t.assignee_ids.append(7)` (Python) each send
  the field, compared against what was seeded. A change undone before the
  callback returns sends nothing, except in Swift, which counts any mutation of
  a field as assigning it. Kotlin's lists were already read-only.
- **`replace`** is unchanged: it still sends an explicit clear for every field
  you leave unset, so it still writes the whole record.
- **An `update` that sets no field** is sent with an empty body. Basecamp
  answers 400 for a to-do, to-do list or schedule entry, and 200 with no change
  for a document. It used to read and write the record back unchanged. A to-do
  list `update` that sets only `track_todolist` is a 400 too: Basecamp needs
  `name` or `description` beside it.
- **A to-do list `update` or `edit` that sets `name` to `""`** now reaches
  Basecamp, which answers 422, surfaced as the SDK's validation or API error.
  TypeScript, Ruby, Python and Kotlin used to refuse it with `usage` before
  any request, and so did Go's `Edit`; Swift still does, and so does Go's
  `Replace`. The call fails either way, but a handler
  matching `usage` there no longer sees it.
- **Cloud file and Google document `update`** no longer send `""` for an unset
  `title` or `description` (the v0.57.0 change below is undone): an unset one
  is left alone. `url` and `service` (or `document_type`) are still required.
  To clear one, send `""`; in Go, whose plain strings can't tell `""` from
  unset, set the new `ClearTitle` or `ClearDescription` on the request.

If you inspect request bodies, expect the smaller ones: an update carries only
what you set, and an edit only what you assigned.

### Go and Rust: `edit` callbacks set fields through setters

**Breaking, at compile time.** Go's and Rust's `edit` now send only what the
callback set, like the other five SDKs, so the struct the callback gets
records which fields it set. Its fields are private, read through getters and
written through setters; code that reads or assigns them directly no longer
compiles.

Go: `TodoFields`, `TodolistFields`, `DocumentFields` and the rest of
`ScheduleEntryFields` (whose carve-outs already had setters).

| Before | After |
|--------|-------|
| `f.Content = "x"` | `f.SetContent("x")` |
| `f.Content` | `f.Content()` |
| `f.AssigneeIDs = append(f.AssigneeIDs, 7)` | `f.SetAssigneeIDs(append(f.AssigneeIDs(), 7))` |
| `f.DueOn = ""` | `f.SetDueOn("")` |

The same holds for `Description`, `CompletionSubscriberIDs` and `StartsOn` on
a to-do, `Name` and `Description` on a list, `Title` and `Content` on a
document, and `Summary`, `StartsAt`, `EndsAt`, `Description` and `AllDay` on a
schedule entry. A getter returns a copy of a list, so changing it in place
changes nothing; set it back. The send directives stay plain fields:
`TodoFields.Notify`, `TodoFields.RepetitionScheduleAttributes` and
`TodolistFields.TrackTodolist`. A schedule entry's `SetNotify(false)` is no
longer sent, and `SetNotify(true)` goes out only beside a field.

Rust: `TodoFields`, `TodolistFields`, `DocumentFields` and the rest of
`ScheduleEntryFields`, each field behind a getter and a `set_<field>`.

| Before | After |
|--------|-------|
| `f.content = "x".into()` | `f.set_content("x")` |
| `&f.content` | `f.content()` |
| `f.assignee_ids.push(7)` | `let mut ids = f.assignee_ids().to_vec(); ids.push(7); f.set_assignee_ids(ids)` |
| `f.due_on = None` | `f.set_due_on(None)` (sent as `""`) |

The same holds for `description`, `completion_subscriber_ids` and `starts_on`
on a to-do, `name` and `description` on a list, `title` and `content` on a
document, and `summary`, `description`, `all_day`, `starts_at` and `ends_at` on
a schedule entry. The directives stay public fields: `TodoFields::notify`,
`TodoFields::repetition_schedule_attributes` and
`TodolistFields::track_todolist`. A schedule entry's `set_notify(false)` is no
longer sent, and `set_notify(true)` goes out only beside a field.

What else changes in Go's and Rust's `edit`:

- A field the callback leaves alone is not sent, and a callback that sets
  nothing (or only `Notify`) sends no PUT and returns what it read.
- Setting the value a field already had still sends it.
- `edit` no longer settles to-do dates itself; Basecamp does, as for
  `update`.
- Go: a read missing a document's title, or a schedule entry's summary,
  bounds or `all_day`, no longer fails the edit with an API error before the
  callback runs: nothing it read is written back unless the callback sets it.
  Rust still refuses an absent one in the decoder, but no longer refuses a
  blank name, title, summary or bound it read.
- Go's `EditEntry` no longer refuses a callback that sets `StartsAt` or
  `EndsAt` to `""` with `usage`; it sends it, and Basecamp answers, as the
  other SDKs' `editEntry` does. `UpdateEntry` still refuses it.

# v0.57.0

### Every SDK: cloud file and Google document updates send `""` for an unset title or description

All seven SDKs. If you inspect request bodies (a recording executor, a test
double, a proxy), or call these updates expecting an unset field to stay off the
wire, read this.

Cloud files `update` and Google documents `update` are full replacements, like
the four `replace` writes in v0.56.0, and now send their clears the same way:
an unset `title` or `description` goes out as `""` rather than being left out.
`subscriptions`, and a Google document's `status`, are not filled; they stay off
the wire unless set. No signature changed.

What you read back doesn't change: the cloud file or document still reads
"Untitled" with an empty description. What Basecamp stores for the blank does:
`""` where omission stored `NULL`. Basecamp counts the two as different values,
so the first update that clears a field an earlier omission left `NULL` records
one `title_changed` or `description_changed` event and a new version, though
nothing visible changed. The same holds for the v0.56.0 `replace` clears.

# v0.56.0

### Every SDK: `replace` sends explicit clears for the fields you leave unset

All seven SDKs. If you inspect request bodies (a recording executor, a test
double, a proxy), or call a `replace` expecting it to leave a field off the
wire, read this.

The four full-replacement writes, to-dos `replace`, to-do lists `replace`,
documents `replace` and schedule entries `replaceEntry`, used to omit every
field you didn't set and let Basecamp clear it. They now send the clear
themselves: `""` for a string or date, `[]` for an id list, `false` for
`all_day`:

- to-dos: `description`, `due_on`, `starts_on`, `assignee_ids`,
  `completion_subscriber_ids`; an unset `due_on` beside a set `starts_on` is
  sent as the start date, which is what Basecamp stored for it;
- to-do lists: `description`;
- documents: `title`, `content` (a request setting neither is still sent
  empty, and is still the server's 400);
- schedule entries: `summary`, `description`, `all_day`.

The merge-safe `update`/`edit` composites send an empty to-do date as `""`
rather than leaving it out.

What you read back doesn't change: each field reads exactly as it did after
an omission. (An earlier version of this note said the stored value doesn't
change either; for the text fields it does, as the Unreleased note above
explains.) What changes is that the
clear no longer depends on omission, so it keeps working once Basecamp's
updates stop clearing the fields a request leaves out. `notify`, the to-do
repetition schedule, `track_todolist` and the schedule entry's participants,
join link and highlight are not filled; they stay off the wire unless set. No
signature changed.

### Go: `SlogHooks` and `WithLogger` log an error's type and a URL's route

Go only. If you parse these log lines, or alert on their text, update the parser.

`SlogHooks` no longer logs an error's text. Where its "basecamp request failed",
"basecamp request retry" and "basecamp operation failed" lines had `error`,
they now have:

- `error_type`: the error's Go type, such as `*basecamp.Error`, or
  `url.Error / *net.OpError` for a `*url.Error` and its cause;
- `error_kind`, when the SDK knows one: `timeout`, `canceled` or `http status`;
- `error_code`, one of the SDK's codes (`network`, `api_error`, ...);
- `status`, when the failure carries an HTTP status.

The `WithLogger` "retrying request" debug line drops `error` the same way, and
gains `url`.

Every `url` these loggers print, on `SlogHooks` lines and on the `WithLogger`
"http request", "executor request" and "retrying request" lines, is now the
origin and the route: a path segment that isn't a literal of some API route
prints as `*`, and the query is dropped. `/999/buckets/1/todos/2.json?page=2`
logs as `/*/buckets/*/todos/*.json`.

An error's text can carry a value from the request, such as a signed global id
in a path or a query value, in spellings the SDK can't reliably find, so none of
it is logged. You still have the error itself: the call returns it, and a hook
of your own receives it, and `RequestInfo.URL`, unchanged.

### Go: the `otel` hooks record an error's type and a URL's route

Go only. If a dashboard, alert or query reads these span attributes, events or
status descriptions, update it. Metrics are unchanged.

The `go/pkg/basecamp/otel` hooks record the same projection as `SlogHooks`:

- The `basecamp.request` span drops `http.url`. `basecamp.url` is now the origin
  and the route, as `SlogHooks` logs it: `/*/my/unreads/*`, no query.
  (`http.url` names the full URL in OpenTelemetry's conventions, so it is
  dropped rather than given a value it doesn't describe.)
- A failed span's status description is no longer the error's text. It is the
  SDK's kind, code and status where it knows them (`timeout`,
  `http status, api_error, 503`), or else the error's Go type.
- A failed span gains `error.type` (the Go type, as `SlogHooks`'s
  `error_type`), and `basecamp.error_kind`, `basecamp.error_code` and
  `basecamp.status` when the SDK knows them. The operation span gets these too.
- Its `exception` event carries `exception.type` alone, with no
  `exception.message` or stack trace.
- The `retry` event drops `error`, and carries `error.type`,
  `basecamp.error_kind`, `basecamp.error_code` and `basecamp.status` in its place.

You still have the error and the full URL: the call returns the error, and a
hook of your own receives it, and `RequestInfo.URL`, unchanged.

### What chat lines, comments and Docs & Files items carry

New in every SDK, and additive: every member below is optional, and a response
without it still decodes.

- **A chat line** has `uuid`, the string its sender gave when creating it, so a
  client can match a line it sent to its own pending copy. Its files have
  `width`, `height`, `key`, `previewable`, `preview_url`, `thumbnail_url` and,
  while a preview is still being made, `processing_preview`. A gallery is one
  upload line with a file for each picture.
- **A comment** that replies to another has `original_id`, the quoted comment as
  `original`, and an `excerpt` when the reply picked out part of it. `original`
  is absent once the quoted comment is trashed or deleted; `original_id` and
  `excerpt` stay. Listing a recording's comments also gives each comment's
  `boosts`, empty when it has none. Any other read of a comment leaves `boosts`
  out and has `boosts_count` and `boosts_url` alone.
- **A folder, document, upload, cloud file or Google document** has `color`, its
  label in Docs & Files, in the list of every file too. Null and `white` both
  mean no label.
- **A search result** has a schedule entry's `summary` and a to-do list's `name`.

In Go, the structs gained fields, so a composite literal that doesn't name its
fields no longer compiles.

### A late 304 no longer writes an old page over a newer one (Swift, TypeScript)

A fix, with nothing to change in your code. In the SDK's own store, a page
walk's 304 that landed after the page was removed (401, 403, 404, 410) and
then stored again by another read was still held, and the walk's commit wrote
the old body back over the newer one. A 304 now refreshes only the entry its
request validated: when the stored entry no longer carries the ETag the
request sent, the 304 answers its own request and stores nothing, so the walk
commits without that page and the next cache pass stops before it. Outside a
walk, and in Go, a 304 already stored only over the entry it validated.

An app executor with its own store (SPEC §13 "Page walks", §17 step 2) should
follow the same rule: hold or store a 304's refresh only while the stored
entry still carries the ETag the request sent.

# v0.55.0

### Turning notifications on and off, and replying from a push notification

New in every SDK, and additive.

`EnableMyNotifications` and `DisableMyNotifications`, on the my-notifications
service beside the settings read and update, turn the current user's
notifications on and off and return the settings. Turning on ends a snooze or
an off by choice, and changes nothing else: outside the person's scheduled
hours the answered `state` is `off_by_schedule`. Turning off answers
`off_by_choice`. Both are safe to repeat.

`CreateReply`, on the internal service (first-party clients only), is the
reply a person sends from a push notification's `reply_url`: a comment on a
message, a comment beside a comment, or a new line in a Campfire or Ping. It
answers `204` and returns nothing it made, and it is not retried once sent.

| SDK | Turn on / off | Reply from a notification |
|-----|---------------|---------------------------|
| Go | `MyNotifications().Enable(ctx)` / `Disable(ctx)` | `Internal().CreateReply(ctx, recordingID, content)` |
| TypeScript | `myNotifications.enableMyNotifications()` / `disableMyNotifications()` | `internal.createReply(recordingId, { content })` |
| Ruby, Python | `my_notifications.enable_my_notifications` / `disable_my_notifications` | `internal.create_reply(recording_id: …, content: …)` |
| Kotlin | `myNotifications.enableMyNotifications()` / `disableMyNotifications()` | `internal.createReply(recordingId, CreateReplyBody(content))` |
| Swift | `myNotifications.enableMyNotifications()` / `disableMyNotifications()` | `internal.createReply(recordingId:req:)` |
| Rust | `my_notifications().enable_my_notifications()` / `disable_my_notifications()` | `internal().create_reply(recording_id, &CreateReplyRequestContent::new(content))` |

### Snoozing notifications, and what an upload returns

New in every SDK, and additive.

**`SnoozeMyNotifications`**, on the my-notifications service beside the settings
read and update, snoozes the current user's notifications for a number of
seconds and returns the settings: `state` is `snoozed`, and `refresh_at` is when
the snooze ends. Zero or less ends a snooze or an off by choice instead, as
turning notifications on does. A snooze replaces the last one, so a repeat or a
retry makes the one snooze end that much later. An agent can't snooze: that is
the SDK's forbidden error.

| SDK | Call |
|-----|------|
| Go | `MyNotifications().Snooze(ctx, 3600)` |
| TypeScript | `myNotifications.snoozeMyNotifications({ duration: 3600 })` |
| Ruby | `my_notifications.snooze_my_notifications(duration: 3600)` |
| Python | `my_notifications.snooze_my_notifications(duration=3600)` |
| Kotlin | `myNotifications.snoozeMyNotifications(SnoozeMyNotificationsBody(duration = 3600))` |
| Swift | `myNotifications.snoozeMyNotifications(req: SnoozeMyNotificationsRequest(duration: 3600))` |
| Rust | `my_notifications().snooze_my_notifications(&SnoozeMyNotificationsRequestContent::new(3600))` |

**Uploading with `attachments.create` now returns the whole attachment**, not
only its `attachable_sgid`: `id`, `sgid`, `key`, `filename`, `content_type`,
`byte_size`, `width`, `height`, `caption`, `previewable`, `processing_preview`,
and the `status_url`, `download_url`, `preview_url` and `thumbnail_url` links. So
you can show a file as soon as it is uploaded. All are optional, and `caption`,
`width` and `height` can be null. In Go, only an unkeyed literal of
`basecamp.AttachmentResponse` needs the new fields.

### `observePages` never joins pages from two reads (Swift, Kotlin, TypeScript)

`observePages` used to read its cached pages one by one, so after a walk that
failed or was cut short on page 3, the next cache emission joined the new pages
1 and 2 to an older page 3 and called that list `complete`. Now every page of a
walk is tagged with the walk it came from, and the cache emission keeps only
pages of one read (SPEC §13 "Page walks"). A paginated `list` that reads every
page is a walk too. No signature changed.

**On the SDK's own store, nothing to do.** It holds a walk's pages until the walk
ends, so a failed or cancelled walk leaves the last whole list cached, and the
next cache emission shows it.

**With your own executor, cache emissions now show the first page alone until
you opt in.** An executor that answers `cacheOnly` reads without the tag can't
show the SDK which pages belong together, so the SDK stops after page 1 there
and marks the emission incomplete; the network emission is unchanged. To get
the whole list back:

1. **Keep the tag.** When you store or revalidate (a 304) a GET whose request
   options carry the page-walk key, keep its `tag` with the entry, whatever else
   the 304 changes. For a request without the key, a store clears the tag, and so
   does a 304 that changes the entry's `ETag`, `Link`, `X-Total-Count` or URL; a
   304 that changes none of them leaves it. Return the stored tag on a `cacheOnly`
   answer: `ExecutorResponse(…, walkTag:)` in Swift, `walkTag =` in Kotlin,
   `markWalkTag(response, tag)` in TypeScript. Your cache emissions then show
   the newest read's pages, up to the first one it didn't rewrite.
2. **Optionally, stage walks.** Implement `PageWalkStaging` (Swift, Kotlin), or
   give your executor function `beginWalk` and `finishWalk` (TypeScript), on the
   outermost executor the client holds, forwarding to the store. Hold a begun
   walk's writes until `finishWalk(id, commit:)`: write them on `true`, unless a
   walk begun later already wrote that entry; drop them on `false`. Apply
   removals (401, 403, 404, 410) at once. Your cache emissions then keep the last
   whole list through a failed walk, as the SDK's store does.

The executor conformance suites gain `page-walk-tag` and `page-walk-staging`,
which check both; an executor that keeps no tags, or doesn't stage, passes them.

# v0.54.0

### The upcoming schedule's window in your zone, and a folder's gauges as a web page

**The merged upcoming schedule now sends its zone.** `upcomingMerged` and
`myUpcomingScheduleMerged` (in each language's case) already took a time zone
to order the list in. They now also send it on their read, as `time_zone`, so
Basecamp starts and ends the window for timed entries and occurrences at that
zone's midnights instead of UTC's; all-day entries, to-dos and cards are chosen
by date, as before. Before, a caller behind UTC lost timed events late on the
window's last local day and got some from the evening before its first. The
response is rendered as before. Without a zone nothing is sent and nothing changes. A zone your
platform resolves but Basecamp doesn't know is now Basecamp's `400`, raised as
the read's error.

**`GetUpcomingSchedule` and `GetMyUpcomingSchedule` take an optional
`time_zone`.** Where the generated signatures changed, update callers:

| SDK | Before | Now |
|-----|--------|-----|
| TypeScript | `upcoming(start, end, requestOptions?)` | `upcoming(start, end, options?, requestOptions?)`; pass `undefined` or `{ timeZone }` before request options |
| Kotlin | `upcoming(start, end, requestOptions)` | `upcoming(start, end, options: GetUpcomingScheduleOptions? = null, requestOptions)`; a positional request options argument becomes named, and a `ReportsApi` fake overrides the new signature |
| Swift | `upcoming(windowStartsOn:windowEndsOn:requestOptions:)` requirement | `upcoming(windowStartsOn:windowEndsOn:options:requestOptions:)`; callers compile unchanged, a `ReportsServiceProtocol` fake implements the new requirement |
| Rust | `upcoming(start, end)` | `upcoming(start, end, &GetUpcomingScheduleParams { time_zone })`; pass `&Default::default()` for none |
| Go | `UpcomingSchedule(ctx, start, end)` | unchanged; `UpcomingScheduleWithOptions(ctx, start, end, &basecamp.UpcomingScheduleOptions{TimeZone: ...})` beside it |
| Ruby, Python | `upcoming(window_starts_on:, window_ends_on:)` | unchanged; `time_zone:` is a new optional keyword |

The same holds for `myUpcomingSchedule` (`GetMyUpcomingScheduleOptions`,
`MyUpcomingScheduleReportOptions`, `GetMyUpcomingScheduleParams`,
`MyUpcomingScheduleWithOptions`).

**A folder has `gauges_app_url`.** Once Basecamp ships the matching change,
`gauges_url` is always the API's gauges list for the folder's projects
(`ListGauges`, a `.json` link on the API host), where it used to follow the
host you read from. The new `gauges_app_url` is the same gauges as a web page,
Mission Control, for a person to open. **If you open `gauges_url` in a browser
or web view, open `gauges_app_url` instead.** It is optional, last in `Folder` and `FolderWithProjects`, and null
when `gauges_url` is. Additive: in Go, only an unkeyed literal of
`basecamp.Folder` or `basecamp.FolderWithProjects` needs the new field.

# v0.53.0

### A card column's comment count, what search results leave out, and group pings to pick up

New in every SDK, and additive.

**If you read `comments_count` on a card column, switch to `comment_count`.**
Basecamp sends `comment_count` for a list, so `comments_count` was always empty.
It is deprecated, and stays. Kotlin and Rust warn where you read it, which fails
a build that treats warnings as errors. A card carries both keys, with the same
number, and now has both.

In Go, `CardColumn.CommentCount` was always 0, as was `Card.CommentCount`. Both
now hold the count. An unkeyed Go literal of `basecamp.SearchResult` or
`basecamp.SearchResultAttachment` needs the new fields; a keyed one doesn't.

A search result now has what Basecamp sends for each type of record:

- `starts_at`, `ends_at` and `all_day` on a schedule entry. The two bounds are
  bare dates for an all-day entry.
- `completed` on a to-do, card or subtask, and on a to-do list once every to-do
  in it is done.
- `documents_count`, `uploads_count` and `vaults_count` on a folder.
- `caption` on each of its `attachments`, null without one.

`GetMatchingPingGroups`, on the pings service, returns the group pings that
already hold everyone you name, so your app can offer one before it starts
another. Its `forkable` says whether a ping with exactly those people exists.

| SDK | Call |
|-----|------|
| Go | `Pings().MatchingGroups(ctx, personIDs)` |
| TypeScript | `pings.matchingPingGroups(personIds)` |
| Ruby, Python | `pings.get_matching_ping_groups(person_ids: …)` |
| Kotlin | `pings.matchingPingGroups(personIds)` |
| Swift | `pings.matchingPingGroups(personIds:)` |
| Rust | `pings().matching_ping_groups(&person_ids)` |

### A recording's bubble-up status, and a project's people picker

New in every SDK, and additive.

`GetBubbleUp`, on the bubble-ups service, reads whether a recording is bubbled
up for you now (`bubbled`) and when a scheduled bubble-up will resurface it
(`bubble_up_at`, null when none is scheduled). It has a by-link sibling for a
`bubble_up_url`. Use it with a recording's link: a notification's
`bubble_up_url` takes POST and DELETE, but Basecamp answers GET on it with 404.

`ListProjectAutocompletables`, on the people service, returns the people and
groups to pick from in one project, as the same entries the pings picker
returns, without its pings or `rank`. Each flag (`include_groups`,
`exclude_agents`, `mentionable`) is sent only when true, and `people_scope`
narrows the people.

| SDK | Bubble-up status | Project people picker |
|-----|------------------|-----------------------|
| Go | `BubbleUps().Get(ctx, recordingID)` | `People().ProjectAutocompletables(ctx, projectID, opts)` |
| TypeScript | `bubbleUps.getBubbleUp(recordingId)` | `people.listProjectAutocompletables(projectId, options)` |
| Ruby, Python | `bubble_ups.get_bubble_up(recording_id: …)` | `people.list_project_autocompletables(project_id: …, …)` |
| Kotlin | `bubbleUps.getBubbleUp(recordingId)` | `people.listProjectAutocompletables(projectId, options)` |
| Swift | `bubbleUps.getBubbleUp(recordingId:)` | `people.listProjectAutocompletables(projectId:options:)` |
| Rust | `bubble_ups().get_bubble_up(recording_id)` | `people().list_project_autocompletables(project_id, &params)` |

In Swift, `PingAutocompletable` and its two nested models move from
`BasecampPings` to the shared-model module `BasecampSharedPingAutocompletable`,
since two services now return them. `BasecampPings` and `BasecampPeople` both
re-export it, so code that imports either, or `Basecamp`, compiles unchanged.

`RepositionTodolist`'s documentation now says what Basecamp has always done:
it also moves a to-do list group, and given the to-do set as `parent_id` it
turns the group into a list of its own.

# v0.52.0

### A project's color, people and all_access, and what a previewable attachment really carries

New in every SDK, and additive. A project from home, a project list or a single
project now has:

- `color`: the current user's own color for the project on their home screen,
  null until they pick one. It is not the `color` that creating or updating a
  project sets, which belongs to the project and isn't returned.
- `people`: the team, as a `count` and a `sample` of up to 20 people with their
  id, name and avatar.
- `all_access`: whether the project's access policy lets the current user join
  without an invitation.

All three are optional, since BC4 sends no `people` or `all_access`.

A previewable attachment on a notification now has `caption`, `byte_size`,
`download_url`, `preview_url`, `thumbnail_url`, `previewable`,
`processing_preview`, `attachable_sgid`, `sgid`, `status_url` and `key`.

**If you read `url`, `app_url` or `filesize` on one, switch.** Basecamp doesn't
send them there, so they are always empty. They are deprecated, and stay:

| Instead of | Read |
|------------|------|
| `url` | `download_url` for the file, `preview_url` or `thumbnail_url` for an image of it |
| `app_url` | the notification's own `app_url` |
| `filesize` | `byte_size` |

Kotlin and Rust warn where you read one, which fails a build that treats
warnings as errors. In Go, an unkeyed literal of `basecamp.Project` or
`basecamp.PreviewableAttachment` needs the new fields; a keyed one doesn't.

### Kotlin: kotlinx.serialization is back at its 1.12.0 floor

0.51.0 asked for kotlinx.serialization 1.13.0, which the SDK doesn't need, so
Gradle raised an app on 1.12.0. The SDK asks for 1.12.0 again, as it did in
0.50.0. An app that asks for a newer version keeps it. An app that got 1.13.0
only through the SDK gets 1.12.0, unless it declares 1.13.0 itself. Declare it
if your code catches what a custom serializer throws while reading or writing
JSON: 1.12.0 wraps most of those exceptions, and 1.13.0 stopped.

0.51.0 also raised Ktor from 3.6.1 to 3.6.2, and that stays: 3.6.2 fixes
[CVE-2026-142045](https://www.cve.org/CVERecord?id=CVE-2026-142045), a leak
between users through Ktor's shared client cache. The SDK doesn't install that
cache, but your own Ktor client might.

# v0.51.0

### Check a development host or web origin before you configure a client

New in every SDK, and additive. Each SDK now
exposes, as public functions, the checks its client configuration applies to
a `developmentHTTPHosts` / `development_http_hosts` entry and a `webOrigins` /
`web_origins` entry (SPEC.md §9 "Development Hosts", §24 "Web Origins"). Each
returns a refusal, the entry with a reason, or nothing when the entry is
accepted, and the constructor refuses exactly what the check refuses.

One error class changes: in Ruby, a `development_http_hosts` entry that is not
valid UTF-8 (`"\xFF"`) used to escape the constructor as an `ArgumentError`
from the regex match, and is now a `Basecamp::UsageError` like every other
refused entry. Code that rescued `ArgumentError` for it rescues
`Basecamp::UsageError` instead.

| SDK | Development host | Web origin |
|-----|------------------|------------|
| Swift | `BasecampConfig.refusal(developmentHost:)` | `BasecampConfig.refusal(webOrigin:developmentHosts:)` |
| Kotlin | `BasecampConfig.developmentHttpHostRefusal(entry)` | `BasecampConfig.webOriginRefusal(origin, developmentHttpHosts)` |
| Go | `basecamp.CheckDevelopmentHTTPHost(entry)` | `basecamp.CheckWebOrigin(origin, hosts...)` |
| TypeScript | `developmentHttpHostRefusal(entry)` | `webOriginRefusal(origin, developmentHttpHosts)` |
| Ruby | `Basecamp::Config.development_http_host_refusal(entry)` | `Basecamp::Config.web_origin_refusal(origin, development_http_hosts:)` |
| Python | `Config.development_http_host_refusal(entry)` | `Config.web_origin_refusal(origin, development_http_hosts)` |
| Rust | `development_http_host_refusal(entry)` | `web_origin_refusal(origin, development_http_hosts)` |

**If your app keeps its own copy of these rules to filter entries before it
builds a configuration, replace the copy with these calls.** That matters most
in Swift, where `BasecampConfig.init` stops the app with `preconditionFailure`
on a refused entry: a copy looser than the SDK's rule stops the app at launch,
and a stricter one drops an origin the SDK would take. Filter the development
hosts first, then check each web origin against them; the web-origin check
counts only the development hosts the SDK accepts, so passing the unfiltered
list gives the same answer.

```swift
let hosts = candidateHosts.filter { BasecampConfig.refusal(developmentHost: $0) == nil }
let origins = candidateOrigins.filter {
    BasecampConfig.refusal(webOrigin: $0, developmentHosts: Set(hosts)) == nil
}
let config = BasecampConfig(baseURL: api, developmentHTTPHosts: Set(hosts), webOrigins: Set(origins))
```

# v0.50.0

### To-do list and group writes carry every parameter Basecamp takes

New in every SDK, and additive on the wire: a call that sets none of these
sends the body it sent before.

- Creating and updating a to-do list take `track_todolist`, which puts the list
  on the project's hill chart or takes it off. The merge-safe `update` and
  `edit` send it only when you set it, since no response says whether a list is
  tracked.
- `RepositionTodolist` takes `show_completed` and `parent_id`. **Without
  `show_completed`, `position` counts only the incomplete lists**, as it always
  has. An app that shows completed lists among the others and sends what it sees
  must send `true`, or the list lands lower than asked.
- `RepositionTodolistGroup` takes `parent_id`, and `CreateTodolistGroup` takes
  `color`.
- `UpdateTodolistGroup` changes a group's color, and optionally its name.
  `color` is required, because Basecamp clears one that is left out, and sending
  a `name` erases the group's description. To rename a group and keep its
  description, keep using `todolists.update` with the group's id.

In Go, the two repositions take the new members through
`RepositionWithOptions`; `Reposition` is unchanged.

What may stop compiling, in the languages where a new field on a request type
can:

- **Rust:** a literal that names every field of
  `UpdateTodolistOrGroupRequestContent`, `CreateTodolistRequestContent`,
  `CreateTodolistGroupRequestContent`, `RepositionTodolistRequestContent`,
  `RepositionTodolistGroupRequestContent`,
  `services::todolists::UpdateTodolistRequest` or `TodolistFields`. Build the
  generated ones with `new(…)` and struct update, and `UpdateTodolistRequest`
  with `..Default::default()`.
- **Go:** an unkeyed literal of `CreateTodolistRequest`,
  `UpdateTodolistRequest`, `ReplaceTodolistRequest`, `TodolistFields` or
  `CreateTodolistGroupRequest`, or of the generated bodies. Write it keyed.
- **Kotlin:** nothing at the source level, as the new parameters come last with
  defaults. Constructor and `copy` signatures change in the binary, so
  recompile.

### My Tasks by project, and what the caller assigned to others

Five operations are new on `MyAssignments`, in every SDK. Nothing existing
changes.

| Operation | Reads | Go |
|---|---|---|
| `ListMyAssignmentsByProject` | the caller's active assignments outside Up Next, by project, then by list | `AssignmentsByProject` |
| `ListMyAssigningsByProject` | the same for what they assigned to others | `AssigningsByProject` |
| `ListMyOverdueAssignings` | what they assigned to others that is overdue | `OverdueAssignings` |
| `ListMyCompletedAssignings` | what they assigned to others that is completed | `CompletedAssignings` |
| `ListMyCompletedAssignments` | their own completed assignments, a page at a time | `CompletedAssignments` |

Each walks every page, and has a page sibling that reads one (see "Reading one
page at a time" below).

- **A project can repeat in the by-project lists.** Basecamp cuts pages by
  assignments, so a page can end inside a project or a list, and the next one
  starts with the same `id`. The SDK returns the entries as they came, from the
  walk too: merge projects by `id`, then each project's lists by `id`. An item
  limit counts project entries.
- **The overdue list can repeat an assignment** on a later page, when others are
  completed or rescheduled between two requests. Tell them apart by `id`.
- **The by-project and overdue lists take no page number.** Their `next` link
  carries an opaque cursor. Their total count is absent, or 0 where an SDK has
  no way to say absent.
- **`GetMyCompletedAssignments` is unchanged**: it still returns everything in
  one array.

**Go:** code that implements the generated `ClientInterface` /
`ClientWithResponsesInterface` itself (a mock, a fake) must add the five
methods and their `…WithResponse` twins.

**Swift:** a type of your own that conforms to `MyAssignmentsServiceProtocol`
must add the new requirements, or also adopt `BasecampFake`. `RecordingType`
moves to a shared-model module of its own, `BasecampSharedRecordingType`, since
the by-project lists use it too. Code that imports `Basecamp` or a service product
is unaffected; only a name qualified with its old module,
`BasecampSharedRecordingParent.RecordingType`, has to change.

# v0.48.0

### Bearer members render as `[REDACTED]`

A stream ticket and its URL (`CreateStreamTicket`'s answer) and a device's
push token (`Device` and the create and update device bodies) now print as
`[REDACTED]` where an SDK renders its own types: Go's `fmt` verbs and slog
on the generated and hand-written types, Kotlin's `toString`, Swift's
`description`, `debugDescription` and `dump`, and Ruby's `inspect` on
`Basecamp::Types`. Rust already did. In Go, that is the model itself: a
generated `…WithResponse` wrapper still holds the raw body, so log the
decoded model, not the wrapper. TypeScript and Python answer plain
objects and dicts, which render as before. The values themselves, their wire
encoding and equality are unchanged (SPEC.md §9 "Bearer Members Render
Redacted").

Migration: code that read one of these values back out of a rendered string
(a log line, `toString()`, `String(describing:)`, `%v`) gets
`[REDACTED]`; read the member instead.

### A resolved URL says when its query went unapplied

`resolveUrl` still names an account page's read unfiltered when the link
carries a query (a timesheet for October, a progress report for chosen
projects, page 2 of overdue to-dos), but the `ResourceRef` now says so:
`has_unapplied_query` is true when the URL's query is not empty and the
kind is one a query may filter or page, which is every account page but
`my/profile`, plus `ProjectTimesheet` and `HillChartVersions` (SPEC.md §25
"Unapplied queries"). It is false on a record's address, where a query is
tracking or a view. The query itself is not copied into the result. Spelled
`HasUnappliedQuery` in Go, `hasUnappliedQuery` in TypeScript (present only
when true), Kotlin and Swift, `has_unapplied_query` in Python and Ruby (also
`has_unapplied_query?`), and `has_unapplied_query()` in Rust.

Migration: an app that routes resolved links to native screens (a deep-link
router) checks the flag and, where it is set, applies the query from the URL
it holds or opens the URL in a web view, instead of showing the default
report. Nothing else changes: no outcome or kind is added and every existing
field reads as before. Code that builds a `ResourceRef` itself: Kotlin's
constructor gains `hasUnappliedQuery` last, defaulting to `false`, so Kotlin
calls compile unchanged and Java keeps its four-argument constructor; `copy`
gains the parameter like any data class's, so a Java `copy` call passes it,
and code compiled against the previous release is recompiled; Ruby's and Python's take it as a keyword defaulting to false, and Ruby's
array pattern (`in ResourceRef[:todo, _, _, _, _]`) still deconstructs the
five members it did, the flag matching by name only; Go's struct gains a
field, so an unkeyed `ResourceRef{…}` literal stops compiling (write it
keyed, as `go vet` already asks); Swift's
memberwise `init`, internal to the SDK, gains it with no default, which only
`@testable` code sees. Rust's fields are private, as before.

### The executor conformance suite gives each case 60 s and checks a stored body whole

Two changes to the executor conformance suite (SPEC §13 "Executor
conformance"):

- **Each case's budget is 60 s by default, and a parameter.** An executor that
  retries an idempotent read's 5xx with real backoff (Ktor's
  `HttpRequestRetry` defaults: about 10 s a failing read) spent past the old
  budget in `error-keeps-stored`, which reads a 503 and a 500, and failed
  "did not finish within" with its cache behaving correctly. The default was
  15 s in Kotlin and 30 s in Go, TypeScript and Ruby. Kotlin gains
  `ExecutorConformance.check(caseTimeout) { … }` (and, for Java, a
  `check(java.time.Duration, …)` overload) and `run(caseTimeout) { … }`
  beside the existing overloads, and
  `DEFAULT_CASE_TIMEOUT`; Go gains `executortest.CheckWith` and `RunWith`, which take
  `executortest.WithCaseTimeout(d)`, and `DefaultCaseTimeout`; `Check` and
  `Run` keep their signatures. Go's budget is now one deadline for the
  whole case, carried by every context it passes, rather than 30 s for each
  call in it. TypeScript's `caseTimeoutMs` and Ruby's
  `case_timeout:` already existed; TypeScript exports the default as
  `EXECUTOR_CONFORMANCE_CASE_TIMEOUT_MS`, Ruby as `DEFAULT_CASE_TIMEOUT`.
  Python's, Swift's and Rust's suites bound no case, as before.
- **`error-keeps-stored` compares a cache-only hit byte for byte** with the
  body the server sent, where every SDK compared the project's name. A store that hands back its copy re-encoded
  now fails.

Migration: none unless your executor's conformance test changes. A test that
shortened its retry backoff only to fit the old budget can keep doing so (it
is the faster run) or drop it; one that waits longer than 60 s in a case
passes a larger budget. Hand back a stored response's body as it arrived.

# v0.47.0

### The URL resolver reads my pages, reports and a project's timeline

`resolveUrl` now resolves the account pages whose whole content one read
answers at the same path (SPEC.md §25 "Account pages"): the caller's own pages
under `my/` (`my/profile`, `my/assignments`, `my/readings`, …), the
reports under `reports/` (`reports/todos/overdue`,
`reports/todos/assigned/:person_id`, `reports/users/progress/:person_id`, …)
and `projects/:id/timeline`. Each was `Unrecognized` and is now a `Resource`
naming its read. A query on such a link (a timesheet's dates, a
progress report's projects) is not carried: the result names the read
unfiltered, and the caller holding the URL applies the query. The new kinds are `MyProfile`, `MyAssignments`, `MyCompletedAssignments`, `MyDueAssignments`, `MyBookmarks`, `MyDrafts`, `QuestionReminders`, `MyNotifications`, `BubbleUps`, `RecentProjects`, `Gauges`, `ProgressReport`, `TimesheetReport`, `AssignablePeople`, `AssignedTodos`, `OverdueTodos`, `PersonProgress`, `ProjectTimeline`.

Additive, except for code that handles every kind exhaustively, which stops
type-checking until it handles the new ones or adds a default: a Swift
`switch` over `ResourceKind` or `ResourceAddress`, a Kotlin `when` over
`ResourceKind`, a TypeScript `Record<ResourceKind, T>` or exhaustive
`switch`, and a Python `match` checked with `assert_never`. Rust's
`ResourceKind` is `#[non_exhaustive]`, so a `match` there already has a
wildcard arm. Code that treated one of these URLs as `Unrecognized` now gets
the read.

### The executor conformance suite checks redirects and stored answers

The executor conformance suite in every SDK has three new cases (SPEC §13
"Request Executor", rules 3 and 4):

- `write-redirect-not-followed`: an app executor no longer keeps its own
  policy for a write's redirect. A 3xx answering a POST, PUT, PATCH or DELETE
  comes back as that 3xx and nothing is sent to its `Location`, as the SDK's
  own stacks have done since v0.44.0. An executor that follows it (a
  URLSession delegate that hands back every hop, say) now fails.
- `error-keeps-stored`: an executor with a store keeps its copy when a read
  is answered 500 to 599, so the next cache-only read answers what it did
  before. Storing the error, or dropping the entry for it, fails.
- `redirected-read-whole`: a stored answer to a download's hop 1 is the
  redirect as sent or the file it leads to, never the redirect's empty body
  kept as a 200.

Migration: none in your code unless your executor's conformance test now
fails. Then refuse a write's redirect in your redirect handling (return no
request for a method other than GET or HEAD), and store only what the origin
sent for the URL, leaving an entry alone on a 5xx. An executor with no store
passes the two cache cases as it is.

### Kotlin: `AccountClient.reports` returns the hand-written `ReportsService`

`AccountClient.reports` now returns `com.basecamp.sdk.services.ReportsService`,
which extends the generated `com.basecamp.sdk.generated.services.ReportsService`
and adds `upcomingMerged` and `myUpcomingScheduleMerged` (SPEC §18 "Merged
Upcoming Schedule"). Source that calls `reports` compiles unchanged, but the
getter's JVM signature names the new return type, so code compiled against an
earlier release must be recompiled.

### An upcoming-schedule entry carries its schedule as `parent`

`UpcomingScheduleEntry`, the shape of every item in `schedule_entries` and
`recurring_schedule_entry_occurrences` from `GetUpcomingSchedule` and
`GetMyUpcomingSchedule`, gains a required `parent`: the schedule the entry is
filed under, as an `UpcomingAssignableParent` (id and title), the type an
assignable's `parent` already has. Basecamp has sent it on every entry since
September 2026; the SDKs dropped it. A project with two schedules (events and
celebrations, say) can now tell their entries apart.

Migration: reading a response needs nothing. Code that builds an
`UpcomingScheduleEntry` itself, a test double or a fake report, has to pass
one to Swift's memberwise `init` and Kotlin's constructor, which gain a
`parent` argument with no default. Kotlin's `copy` keeps the entry's own
`parent` when you don't name it, so its calls compile unchanged, and `parent`
follows every member the last release had, so each of those keeps its position
and its `componentN`. Only `highlighted`, new in this release as well, comes
after it. Recompile Kotlin consumers: the constructor and `copy`
signatures change at the binary level. Rust code is unaffected at the source level; the struct is
`#[non_exhaustive]`, so it was never built with a literal outside the crate.

A canned entry body without the key, in a recorded fixture or a stubbed
response, now fails to decode in Swift, Kotlin and Rust; add `parent` to it.
Go's `json.Unmarshal` still accepts it and leaves `Parent` zero-valued, and
TypeScript, Ruby and Python don't check response keys.

# v0.45.0

### Link methods take links on Basecamp's web hosts

A `…ByLink` method used to take a link on one web host, guessed from the base
URL (`3.basecampapi.com` gave `3.basecamp.com`), so it refused the links
production now writes on `app.basecamp.com`. A client on a production host now
takes links on all of them (`3.basecampapi.com`, `api.basecamp.com`,
`3.basecamp.com`, `app.basecamp.com`) and sends each to its base URL, as before
(SPEC §24).

Migration: nothing for production. For staging, beta or a local Basecamp, list the
web origin its links are written on: Go `WithWebOrigins`, TypeScript, Swift and
Kotlin `webOrigins`, Ruby and Python `web_origins`, Rust
`ClientBuilder::web_origins`. The URL resolver reads the same list, so an app that
passes `origins` to every `resolveUrl` call can drop that. The old guess is
gone: a base URL on some other `<name>.basecampapi.com` no longer takes links on
`<name>.basecamp.com` unless they are listed.

# v0.44.0

### No SDK follows a redirect of a write

A 3xx answering a POST, PUT, PATCH or DELETE is now an `api_error` carrying
its status and request id in every SDK, on any origin, and nothing is sent to
its `Location` (SPEC §13 "Redirect Handling"). That holds for the SDK's own
redirect policy; a transport or executor your app supplies keeps its own. Basecamp 302s a recurring
schedule entry's PUT to one of its occurrences. TypeScript resent the PUT
there, where Basecamp applies it as a one-off edit of that occurrence; Go
turned it into a GET whose `200` read as the write's success though nothing
was written; Swift followed a write's cross-origin redirect. Python, Ruby and
Rust already followed none, and Kotlin's client followed only GET and HEAD.
In a browser, TypeScript sends every write with `redirect: "manual"` and
raises its redirect as a non-retryable `api_error`; an opaque redirect carries
no status or request id, which the browser hides. A direct upload's PUT
answered by a 307 now fails too, rather than being resent to the new
`Location`.

The merge-safe schedule entry composites (`updateEntry`/`editEntry` and
each SDK's spelling) now refuse, with a `usage` error and before the block
runs or any PUT is sent, a read that carries a non-null `recurrence_schedule`
or an id other than the one addressed: what a stack that follows the GET's redirect
reads for a recurring entry is one occurrence. Where the stack follows no
redirect (Python, Ruby, Rust), the GET's 302 surfaces first, as an
`api_error`; so does a customized TypeScript read in a browser, sent with
`redirect: "error"`, as a `network` error. Read an occurrence with
`getEntryOccurrence`. This route has no write for a recurring entry:
Basecamp answers its PUT with the 302, which `replaceEntry` now surfaces.

Migration: code that relied on a redirected write succeeding catches the
`api_error` instead, carrying the 3xx status (in a browser, TypeScript's
opaque redirect carries none). Code that called `updateEntry` or
`editEntry` on a recurring entry catches the `usage` error where the GET
reaches the guard (Go, TypeScript, Swift, Kotlin), or the GET's own error
where it does not (an `api_error` in Python, Ruby and Rust).

# v0.43.0

### A timeline event's `bucket` is a `TimelineBucket`, with no `type`

`TimelineEvent.bucket`, the project an event in `GetProgressReport`,
`GetProjectTimeline` or `GetPersonProgress` happened in, was typed as the
recording bucket `TodoBucket`, whose `type` is required. Basecamp never sends
`type` there (`app/views/api/timelines/events/_event.json.jbuilder` renders
`id`, `name`, `url` and `app_url`), so the strict decoders (Swift, Kotlin,
Rust) failed on every non-empty timeline read. It is now a `TimelineBucket`:
`id` and `name` (required), `url` and `app_url` (optional).

Migration: code that names the field's type (`TodoBucket`) for a timeline
event's bucket names `TimelineBucket` instead, and code that read
`bucket.type` there drops it; it was never on the wire. Go's
`basecamp.TimelineEvent.Bucket` keeps its `*Bucket` type and gains `URL` and
`AppURL`; its `Type` stays empty, as it always was. Go code that uses the
generated client directly sees `generated.TimelineEvent.Bucket` change to
`generated.TimelineBucket`.

### Messages: `category` is the embedded id, name and icon

Basecamp embeds a message's category as `{id, name, icon}`. The spec typed it
as the full `MessageType`, whose `created_at` and `updated_at` are required,
so Rust failed every categorized message read and write with `malformed
response: missing field 'created_at'`. Swift and Kotlin had the same required
fields. `Message.category` is now `RecordingCategory`, the shape
`Recording.category` already uses, where `icon` is optional.

Rust's `Message.category` is `Option<RecordingCategory>`, Swift's and
Kotlin's are `RecordingCategory?`, Ruby's `Types::Message#category` is a
`Types::RecordingCategory`, and the TypeScript and Python `Message` types name
`RecordingCategory`. This breaks code that named `MessageType` there, read
the category's timestamps, or treated its `icon` as always present. Read a
type's timestamps with the message types `get`. Go's `Message.Category` stays a
`*MessageType`, and its `CreatedAt` and `UpdatedAt` are still always zero. Go
code that uses the generated client directly sees `generated.Message.Category`
change to `*generated.RecordingCategory`.

### Fields Basecamp can send as `null` are typed nullable

Basecamp writes these as JSON `null`, and the spec typed them as a plain value:
`Project.description`, a dock tool's `position`, an assignment's `starts_on`
and `due_on` (`GetMyAssignments`), `Forward.from`, a notification's
`unread_at` and `read_at`, a person's `attachable_sgid` (nil for the
`basecamp` system actor), a timeline event's `target` and `summary_excerpt`,
and `Recording.description`. All stay optional. TypeScript's types add
`| null` and Python's add `Optional[...]`, so code that checked only for
`undefined` or a missing key checks for `null` too (`project.description ?? ""`).
The other SDKs already read a `null` as absent.

### Resolving Basecamp URLs

Additive, in every SDK. An account client's `resolveUrl` maps a Basecamp URL
(a deep link, a push target, an `app_url`) to the read it addresses, offline:
a `Resource` outcome carrying a `ResourceRef` (the kind, the generated
operation, the project it is scoped by, the read's ids and an optional anchor),
or `OtherAccount`, `Unrecognized`, `Foreign` or `Invalid`. The account the
path names is on the result. Only a malformed `origins` entry is an error. It
replaces nothing: Go's `Router` (`DefaultRouter().MatchAPI`) and Rust's
`url::Router` are unchanged, and new code resolving URLs from outside the
program should use the resolver, which checks the origin and account and never
guesses from a path's shape. See SPEC.md §25 and each SDK's README, "Resolving
Basecamp URLs".

#### Go

`AccountClient.ResolveURL(rawURL, WithOrigins(...))` returns a `ResolvedURL`:
`Outcome` (`ResolvedResource`, `ResolvedOtherAccount`,
`ResolvedUnrecognized`, `ResolvedForeign`, `ResolvedInvalid`), `AccountID`
and `Resource *ResourceRef`.

#### TypeScript

`client.resolveUrl(url, { origins })` returns a `ResolvedUrl` discriminated on
`outcome`; a `resource` result's `resource` is discriminated on `kind`, with
`params` typed for that kind's read. The client's `baseUrl` path is not read:
the account compared is the `accountId` it was created with.

#### Ruby

`account.resolve_url(url, origins: nil)` returns a frozen `Basecamp::ResolvedUrl`
(`outcome` a symbol, with `resource?` … `invalid?`). Its `resource` is a
`Basecamp::ResourceRef` whose `kind` is a snake_case symbol and whose `params`
are keyed by the generated read's keywords: `account.todos.get(**ref.params)`.

#### Python

`account.resolve_url(url, *, origins=None)`, on `AccountClient` and
`AsyncAccountClient` (synchronous on both), returns one frozen dataclass per
outcome. `ResolvedResource` holds `account_id` and a `ResourceRef`, whose
`kwargs` key the ids by the generated method's keywords:
`account.todos.get(**result.resource.kwargs)`.

#### Kotlin

`account.resolveUrl(url, origins = emptyList())` returns a `sealed interface
ResolvedUrl` with `accountId` on every outcome; `ResolvedUrl.Resource` holds a
`ResourceRef` (`kind`, `bucketId`, `params`, `anchor`, `operation`,
`id(name)`, `date(name)`).

#### Swift

`account.resolveURL(_:origins:)` is in a new product, `BasecampURLResolution`,
which depends on `BasecampSDKCore` alone (the umbrella `Basecamp` re-exports
it). It returns `enum ResolvedURL`; `ResourceRef.address` is a generated
`ResourceAddress` with one case per kind, its ids typed.

#### Rust

`account.resolve_url(url, &origins)` returns `Result<ResolvedUrl, Error>`;
`ResolvedUrl::Resource(ResourceRef)` and `ResolvedUrl::account_id()`.

### Timesheet report: the date and person filters reach Basecamp

`GetTimesheetReport` (`GET /reports/timesheet.json`) sent `from`, `to` and
`person_id`. Basecamp (BC5) reads none of them: it reads `start_date`,
`end_date`, `people_ids[]` and `bucket_ids[]`, and ignores every other key.
Every filtered call got the unfiltered report for the last month, with no
error. (BC4 read `person_id`; it is no longer served.)

What the SDK now sends:

| Before | Now | Basecamp |
|---|---|---|
| `from` | `start_date` | `YYYY-MM-DD`; requires `end_date`, and answers `400` without it or for a date it can't parse |
| `to` | `end_date` | read only together with `start_date`; alone it is ignored |
| `person_id` | `people_ids[]` (repeated) | one or more people; only team members (not clients) count |
| (none) | `bucket_ids[]` (repeated) | one or more projects |

Basecamp drops ids the caller can't see, and people who aren't team members
(clients), and when none survive it does not filter by that field at all, so
such an id widens the report rather than emptying it. With no dates the report still covers the last month.

The request members are renamed, which breaks source in every typed SDK. Go's
`TimesheetReportOptions` keeps its fields, so keyed literals still compile:

- TypeScript: `from`/`to`/`personId` become `startDate`/`endDate`/`peopleIds`
  (an array); `bucketIds` is new.
- Ruby and Python: `from:`/`to:`/`person_id:` (Python `from_`) become
  `start_date:`/`end_date:`/`people_ids:` (a list); `bucket_ids:` is new.
- Kotlin, Swift and Rust rename the same way (`startDate`, `endDate`,
  `peopleIds`, `bucketIds`; Rust `start_date`, `end_date`, `people_ids`,
  `bucket_ids`).
- Go keeps `TimesheetReportOptions.From`, `To` and `PersonID`, now sent as
  `start_date`, `end_date` and `people_ids[]`, and adds `PersonIDs` and
  `BucketIDs`. `PersonID` and `PersonIDs` combine. Code that set `From`
  without `To` now gets the `400` above instead of a silently unfiltered report.
  The new slice fields break positional (unkeyed) literals and make the struct
  no longer comparable with `==` or usable as a map key. The generated
  `generated.GetTimesheetReportParams` loses `From`, `To` and `PersonId` for
  `StartDate`, `EndDate`, `PeopleIds` and `BucketIds`.

### Project and recording timesheets: the filters are gone

`GetProjectTimesheet` and `GetRecordingTimesheet` also carried `from`, `to`
and `person_id`. Basecamp reads no filter on those routes and always returns
the whole timesheet, so the members are removed in every SDK but Go, where
`Timesheet().ProjectReport` and `Timesheet().RecordingReport` now return a
usage error, before any request, when given `From`, `To`, `PersonID`,
`PersonIDs` or `BucketIDs`. `Limit` and `Page` work as before. To filter
one project's entries by date or person, use the account report with
`bucket_ids[]`.

# v0.42.0

### Swift: `BasecampCore` is now `BasecampSDKCore`

The SDK's shared core module, target and product, new in v0.41.0, is renamed
`BasecampSDKCore`. `BasecampCore` is also the name of Basecamp's own iOS
core package (github.com/basecamp/BasecampCore), and SwiftPM refuses a
package graph in which two packages' targets resolve to the same module name.
An app that already depended on that package could not add the SDK: in
bc3-ios, `moduleAliases` did not get around it on Xcode 27.2 with Swift
6.4.2.

Migration, for the SDK's module only (an app's own `BasecampCore` package and
its imports stay as they are): replace `import BasecampCore` with
`import BasecampSDKCore` in the files that import the SDK's core, and a
`.product(name: "BasecampCore", package: "basecamp-sdk")` dependency with
`.product(name: "BasecampSDKCore", package: "basecamp-sdk")`. Nothing else
moves: code that imports `Basecamp` or a per-service product
(`BasecampTodos`, …) is unaffected, since those re-export the core under
its new name. A type qualified with the SDK's module
(`BasecampCore.BasecampClient`) becomes `BasecampSDKCore.BasecampClient`.

# v0.41.0

### Go: `WithHTTPClient` takes effect

`basecamp.WithHTTPClient(c)` used to be discarded: `NewClient` built its own
`http.Client` over it, so nothing set on `c` (its transport, proxy, TLS
config, timeout or redirect hook) ever applied, and requests went
out on the SDK's default transport. It is now `WithTransport` and
`WithTimeout` in one option: every API request the client makes, download
hop 1 included, goes through `c.Transport`, with the SDK's hooks, logging,
any `WithTransportWrapper` and its redirect policy composed over it, and
`c.Timeout` bounds it. `c` itself is never used or modified.

| Field on `c` | Now |
|---|---|
| `Transport` | carries every API request; `WithTransport`, when also given (even `WithTransport(nil)`), wins; nil means the SDK default. It never follows a redirect to another origin, and never carries the signed download (see below) |
| `Timeout` | bounds every API request unless `WithTimeout` is also given; zero keeps the SDK default, a negative one panics as `WithTimeout`'s does; downloads stay unbounded, as before |
| `Jar` | must be nil: `NewClient` panics with a usage error on a client that has one, rather than drop it silently; send cookie credentials through an `AuthStrategy` |
| `CheckRedirect` | must be nil: `NewClient` panics with a usage error on a client that has one; redirects follow the SDK's policy (SPEC §13 "Redirect Handling") alone |

What to check: a program that passed `WithHTTPClient` and was relying,
unknowingly, on the default transport now gets the client it passed.
Because that transport may add a credential the SDK can't strip (an
`oauth2.Transport` does), a cross-origin redirect of an API request on it is
now refused, surfacing the 3xx as an `api_error`, and download hop 2 always
goes to the signed URL on a transport the SDK builds. Both apply to
`WithTransport` too, which until now followed a cross-origin API redirect
(stripped of the SDK's credentials, not of any its transport added) and sent
hop 2 on itself, and the cross-origin refusal to a client with a
`WithTransportWrapper` (every `eventfeed.NewLive` client has one; its feed
polls already answered every 3xx themselves). A `Location` carrying userinfo is refused on
every transport and every origin, and so is a signed download `Location` carrying
one. A short
`Timeout` on that client now bounds SDK requests where before it did nothing;
add `WithTimeout` to keep the SDK's 30 s. A test whose `WithHTTPClient`
transport only half-works (say `httptest.Server.Client()` for a server other
than `Config.BaseURL`) now fails where it passed by accident. A client carrying a cookie `Jar` now
panics at `NewClient`: drop the jar and authenticate through an `AuthStrategy`.
So does one carrying a `CheckRedirect`: drop the hook, since the SDK's
redirect policy decides every hop.

### Kotlin: every response is typed

Thirty-eight Kotlin operations returned `JsonElement` where the Swift SDK
returns a model. They now return the same models Swift does, decoded by the
same rules: open enums, `Instant` and `CalendarDate` dates, and person ids
labelled by `Person`'s own serializer. An operation whose response is an
inline object, rather than a named schema, returns a model named
`<Operation>ResponseContent` in `com.basecamp.sdk.generated.models`, the
name Swift gives it. The generator now refuses to emit an operation that would
still return `JsonElement`.

Kotlin cannot overload on return type, so there is no source-compatible shim:
code that navigates the result as JSON (`.jsonObject["…"]`, `.jsonArray`,
`.jsonPrimitive`) stops compiling. Read the model's members instead.

| Was | Now |
|---|---|
| `gauges.gaugeNeedle(id).jsonObject["color"]!!.jsonPrimitive.content` | `gauges.gaugeNeedle(id).color` |
| `search.metadata().jsonObject["recording_search_types"]!!.jsonArray` | `search.metadata().recordingSearchTypes` |
| `account.account().jsonObject["name"]!!.jsonPrimitive.content` | `account.account().name` |

The operations and what each returns now:

| Method | Returns |
|---|---|
| `account.account` | `Account` |
| `account.updateAccountName` | `Account` |
| `attachments.create` | `CreateAttachmentResponseContent` |
| `checkins.reminders` | `ListResult<QuestionReminder>` |
| `checkins.updateNotificationSettings` | `UpdateQuestionNotificationSettingsResponseContent` |
| `checkins.pause` | `PauseQuestionResponseContent` |
| `checkins.resume` | `ResumeQuestionResponseContent` |
| `cloudFiles.createCloudFile` | `CloudFile` |
| `cloudFiles.cloudFile` | `CloudFile` |
| `cloudFiles.updateCloudFile` | `CloudFile` |
| `eventFeed.pollEvents` | `PollEventsResponseContent` |
| `eventFeed.createStreamTicket` | `CreateStreamTicketResponseContent` |
| `eventFeed.pollInbox` | `PollInboxResponseContent` |
| `gauges.gaugeNeedle` | `GaugeNeedle` |
| `gauges.updateGaugeNeedle` | `GaugeNeedle` |
| `gauges.listGaugeNeedles` | `ListResult<GaugeNeedle>` |
| `gauges.createGaugeNeedle` | `GaugeNeedle` |
| `gauges.listGauges` | `ListResult<Gauge>` |
| `googleDocuments.createGoogleDocument` | `GoogleDocument` |
| `googleDocuments.googleDocument` | `GoogleDocument` |
| `googleDocuments.updateGoogleDocument` | `GoogleDocument` |
| `myAssignments.myAssignments` | `GetMyAssignmentsResponseContent` |
| `myAssignments.myCompletedAssignments` | `List<MyAssignment>` |
| `myAssignments.myDueAssignments` | `List<MyAssignment>` |
| `myNotifications.myNotifications` | `GetMyNotificationsResponseContent` |
| `people.myPreferences` | `Preferences` |
| `people.updateMyPreferences` | `Preferences` |
| `people.outOfOffice` | `OutOfOffice` |
| `people.enableOutOfOffice` | `OutOfOffice` |
| `people.enableProjectClients` | `ProjectClientEnablement` |
| `people.disableProjectClients` | `ProjectClientEnablement` |
| `people.updateProjectClientAccess` | `ProjectAccessResult` |
| `people.updateProjectAccess` | `ProjectAccessResult` |
| `reports.assigned` | `GetAssignedTodosResponseContent` |
| `reports.overdue` | `GetOverdueTodosResponseContent` |
| `search.metadata` | `SearchMetadata` |
| `templates.createProject` | `ProjectConstruction` |
| `templates.getConstruction` | `ProjectConstruction` |

A `…Page` sibling returns `Page<T>` of the same item type as its walk.

Two behaviours change with the types:

- A body missing a member the spec marks required, or carrying a member of the
  wrong type, now fails the call with the SPEC §6 malformed-body `api_error`,
  where a `JsonElement` accepted anything. A test fixture that stubs one of
  these operations with a partial body needs the required members.
- Unknown keys are still ignored, and a sentinel person id (`"basecamp"`,
  `"campfire"`) still reads as id `0` with its `system_label`, now from
  `Person`'s serializer rather than a rewrite of the parsed tree.

`reports.upcoming` already returned a model, `UpcomingScheduleResult` in
`com.basecamp.sdk.generated.services`. It is now
`GetUpcomingScheduleResponseContent` in the models package, and the old name
stays as a deprecated typealias of it, so source that names it still compiles
(with a deprecation warning and a `ReplaceWith`). Code compiled against the old
class must be recompiled.

### Campfires: updating a line returns the line

Basecamp now answers a JSON Campfire line update with `200 OK` and the updated
line, where it used to answer `204 No Content` (bc3 #14536). The update
operation returns that line in every SDK, so its return type changes:

| SDK | Was | Now |
|---|---|---|
| Go | `CampfiresService.UpdateLine(...) error` | `(*CampfireLine, error)` |
| Go `pkg/generated` | `UpdateCampfireLineResponse` had no `JSON200` | `JSON200 *CampfireLine` |
| TypeScript | `updateLine(...)`: `Promise<void>` | `Promise<CampfireLine>` |
| Ruby | `update_line(...)` returned `nil` | returns the line `Hash` |
| Python | `update_line(...) -> None` (sync and async) | `-> dict[str, Any]` |
| Kotlin | `updateLine(...): Unit` | `: CampfireLine` |
| Swift | `updateLine(...) async throws` | `async throws -> CampfireLine` |
| Rust | `update_line(...) -> Result<(), Error>` | `Result<UpdateCampfireLineResponseContent, Error>` (a `CampfireLine`) |

In Go, `err := campfires.UpdateLine(...)` no longer compiles; write
`_, err := campfires.UpdateLine(...)`, or use the line and drop a follow-up
`GetLine`. In Swift an unused result is a warning. Code in the other SDKs
that ignored the result runs unchanged.

A successful update that comes back with no body is now a decoding error in
Go, Kotlin, Swift and Rust rather than a silent success. Basecamp 5 always
sends the line; Basecamp 4, which still answered 204, no longer serves
production.

### Campfires: replies, safe retries, menu permissions and a custom search range

Additive on the wire, with nothing to change unless you want the new fields,
save for code that builds these types by position (Go, Kotlin and Rust, below):

- A line that replies to another carries `original_id` and `original`, the
  quoted line, in every read and in search results (bc3 #14407). `original` is
  its own `CampfireLineOriginal` shape, not a `CampfireLine`; its `status` and
  `type` are the open `RecordingStatus` and `RecordingType`.
- Creating a line takes `original_id`, `excerpt` and `uuid` (bc3 #14461). A
  repeat with the same `uuid` and `content_type` returns the line the first
  attempt created. The SDK's retry policy for the create is unchanged.
- Menu permissions and archive counts (bc3 #14599), on these models:

  | Model | Permissions | Archive counts |
  |---|---|---|
  | `Todo` | `can_move`, `can_archive_or_trash`, `can_share_publicly` | none |
  | `Todolist` (lists and groups) | `can_move`, `can_archive_or_trash`, `can_share_publicly` | `archived_todos_count`, `archived_groups_count` (lists only) |
  | `Todoset` | `can_move`, `can_share_publicly` | `archived_todos_count`, `archived_todolists_count` |
  | `CardTable` | `can_move`, `can_share_publicly` | `archived_columns_count` |
  | `CardColumn` | `can_move`, `can_archive_or_trash` (`Kanban::Column` only) | `archived_cards_count` |
  | `SearchResult` (a kanban list) | none | `archived_cards_count` |

  All are optional: Basecamp sends the permission keys only from each
  resource's own reads, so a missing key means "not reported", not "no".
- Search takes `from` and `to` with `since: "custom"` (bc3 #14236).
- **Go:** an unkeyed struct literal of a type that gained fields no longer
  compiles: `CreateLineOptions{LineContentTypeHTML}` has too few values now.
  Write it keyed, `CreateLineOptions{ContentType: LineContentTypeHTML}`.
- **Kotlin:** some new properties sit before existing ones (`SearchResult`
  takes the reply fields ahead of `subscribers` and `commentCount`), so a
  positional constructor or `copy` call and a destructuring declaration can
  bind the wrong property without failing to compile. Use named arguments and
  property access.
- **Rust:** the structs that gained fields break a literal that names every
  field, as any added field does in Rust. Build a
  `CreateCampfireLineRequestContent` with `::new(content)` and struct update
  (`..CreateCampfireLineRequestContent::new(content)`); end a `SearchParams` or
  response-model literal with `..Default::default()`.

### Paths ending in an id now carry `.json`

Every operation whose path ended in a parameter (`GET /{accountId}/todos/{todoId}`,
`PUT /{accountId}/projects/{projectId}`, and 99 more) now requests the `.json`
form bc3 documents, `/999/todos/42.json`. bc3 answers both spellings with the
same JSON, so nothing changes on the wire except the URL. Where a resource's
`url` has the same path the SDK requests, an HTTP cache keyed on the URL now
keeps one entry for it instead of two; a `url` bc3 renders under
`/buckets/{id}/` is still a different key from the account-level path.

What your code has to react to:

- **TypeScript `client.raw`.** The typed raw paths are the `openapi.json` keys,
  so `client.raw.GET("/todos/{todoId}", …)` no longer typechecks. Write
  `client.raw.GET("/todos/{todoId}.json", …)`.
- **Test doubles.** A stub or recorded fixture that matches the request path
  exactly must match the `.json` path. One that matched both spellings keeps
  working.
- **A cache you seeded by URL** under the extensionless path misses once, then
  refills under the `.json` path.

### Typed dates and open enums, in every SDK

The OpenAPI document now says which strings are instants (`format: date-time`)
and which are calendar dates (`format: date`), and eleven status and kind sets
are enums: `RecordingStatus` (every recording's `status`), `RecordingType`
(`Recording.type`, `parent.type`), `ProjectStatus`, `ProjectPurpose`,
`AdmissionsPolicy`, `GoogleDocumentType`, `FilingStatus`,
`ProjectConstructionStatus`, `EmbedStatus`, `FirstWeekDay` and
`RecurrenceFrequency` (a schedule entry's repeat, below). Every enum is
open: a value Basecamp adds later decodes, keeps its string and is sent back
unchanged, so nothing here can fail a read that worked before. What changes is
the type your code sees (SPEC.md §10, Date/Time Fields and Open Enums).
Schedule-entry `starts_at`/`ends_at`, a date for an all-day entry and an
instant otherwise, are covered in the next section.

Compare enums with the SDK's constants, or with the raw string where the SDK
gives you one; never match "the unknown case" against a specific string, which
stops matching the day a release names that value.

**Go.** `Status` fields are `basecamp.RecordingStatus` (and `ProjectStatus`,
`ProjectConstructionStatus`, `FilingStatus`, `EmbedStatus` where those apply);
`Type` on `Recording`, `Parent`, `FilingDestinationRecording` and the
webhook recording and parent is `RecordingType`; `Project.Purpose` is
`ProjectPurpose`. They are named string types, aliases of the generated ones,
so comparing with a literal still compiles and `generated` and `basecamp`
values mix freely.

| Was | Now |
|---|---|
| `var s string = todo.Status` | `var s string = string(todo.Status)` |
| `if todo.Status == "archived"` | `if todo.Status == basecamp.RecordingStatusArchived` (the literal still works) |
| `Purpose: flag` (a `string` variable) | `Purpose: basecamp.ProjectPurpose(flag)` |

Request `Purpose`, `Admissions` and `DocumentType` take the named types. In
`generated`, 19 date fields that were `string` are `types.Date`
(`Project.StartDate`/`EndDate`, out-of-office dates, `TimesheetEntry.Date`,
`LineupMarker.Date`, question and project schedule dates, and their request
bodies); the hand-written structs keep `YYYY-MM-DD` strings. The timesheet,
lineup marker, out-of-office, project schedule, question schedule and template
construction calls now return a usage error, without sending anything, for a
date that is not `YYYY-MM-DD`; before, Basecamp answered `422`.

Every enum constant is now named `<Type><Value>`, in `generated` and
`basecamp` alike. The spellings earlier releases shipped still compile, as
deprecated aliases of the same typed value, so a linter flags them:

| Deprecated | Use |
|---|---|
| `generated.Friday` … `generated.Wednesday` | `generated.FirstWeekDayFriday` …, or `basecamp.FirstWeekDayFriday` … |
| `basecamp.FilingCompleted`, `FilingFailed`, `FilingPending`, `FilingProcessing` | `basecamp.FilingStatusCompleted`, `FilingStatusFailed`, `FilingStatusPending`, `FilingStatusProcessing` |

**Rust.** The same fields are the open enums (`RecordingStatus::Active`,
`RecordingType::KanbanCard`, each with `Unknown(String)` and
`#[non_exhaustive]`), and the 19 dates are `types::Date`.
`RecordingSummary.status` is `RecordingStatus`; a default-constructed summary holds
`Unknown("")`, not `Active`.

| Was | Now |
|---|---|
| `todo.status == "active"` | `todo.status == RecordingStatus::Active`, or `todo.status.as_str() == "active"` |
| `purpose: Some("team".into())` | `purpose: Some(ProjectPurpose::Team)`, or `ProjectPurpose::from("new_value")` |
| `date: "2024-02-29".into()` | `date: Date::parse("2024-02-29")?` |

A request struct with a required field no longer implements `Default`, so
`..Default::default()` on it stops compiling rather than sending `1970-01-01`
for an unset date or a made-up value for an unset enum. Build it with `new`,
which takes the required fields in declaration order (a `String` field as
anything `Into<String>`) and leaves every optional field `None`; set optional
fields by struct update. Request structs whose fields are all optional, query
parameter structs and response structs keep `Default`. A required field that may
be `null` is a `new` argument too, taken as an `Option` (`None` sends `null`).
An open enum's `Default` is `Unknown("")`, never a value the API declares;
enums gain `is_known()` and `From<String>`.

| Was | Now |
|---|---|
| `CreateTodoRequestContent { content: c, ..Default::default() }` | `CreateTodoRequestContent::new(c)` |
| `CreateTimesheetEntryRequestContent { date, hours: "1.5".into(), description: Some(d), ..Default::default() }` | `CreateTimesheetEntryRequestContent { description: Some(d), ..CreateTimesheetEntryRequestContent::new(date, "1.5") }` |
| `summary.status` (a `String`, default `""`) | `summary.status` (a `RecordingStatus`, default `RecordingStatus::Unknown("".into())`); name the value you mean |

**Swift.** Response instants are `Date` and calendar dates `CalendarDate`.
Both decode under any `JSONDecoder`, with no date strategy: models code their
instants themselves and write them back as UTC with milliseconds. Enums are
structs over the raw string, with a constant per known value (`.kanbanCard`,
`.companyHq`, `.notFound`), an `init(rawValue:)` that never fails, `allKnown`
and `isKnown`/`isUnknown`. Request bodies keep string dates, so the composites
can still clear one with `""`.

| Was | Now |
|---|---|
| `todo.dueOn == "2024-03-01"` | `todo.dueOn == CalendarDate(year: 2024, month: 3, day: 1)`, or `todo.dueOn?.description` |
| `project.createdAt` (a `String`) | `project.createdAt` (a `Date`) |
| `recording.type == "Kanban::Card"` | `recording.type == .kanbanCard`; `.rawValue` gives the string |
| `CreateProjectRequest(admissions: "team", name: n, purpose: "topic")` | `CreateProjectRequest(admissions: .team, name: n, purpose: .topic)`, or `ProjectPurpose(rawValue: "new_value")` |
| `UpdateGoogleDocumentRequest(documentType: "doc", url: u)` | `UpdateGoogleDocumentRequest(documentType: .doc, url: u)` |

A `switch` over an enum that was already a Swift enum needs a `default`, since
the enum is now a struct, and multi-word names changed. `CalendarDate` is a new
top-level name and can clash with your own.

**Kotlin.** Response instants are `kotlin.time.Instant` (stdlib, stable since
Kotlin 2.3, no opt-in) and calendar dates `com.basecamp.sdk.CalendarDate`, the
SDK's own `YYYY-MM-DD` type; the SDK adds no date library. On the JVM both
convert to java.time: `instant.toJavaInstant()` / `javaInstant.toKotlinInstant()`
(`kotlin.time`), and `date.toJavaLocalDate()` / `localDate.toCalendarDate()`
(`com.basecamp.sdk`; from Java, `CalendarDates.toJavaLocalDate(date)`). Enums are
final classes over the raw string with companion constants, so `when` needs an
`else`; `ProjectPurpose("new_value")` (Java: `ProjectPurpose.of("new_value")`)
keeps a value the SDK doesn't list. From Java the getters keep their names
(`project.getStatus()` now returns a `ProjectStatus`; `.getValue()` is the
string) and the constants are static fields (`ProjectStatus.ACTIVE`). Request
bodies keep string dates.

| Was | Now |
|---|---|
| `val t: String = todo.createdAt` | `val t: Instant = todo.createdAt` (`.toString()` is RFC 3339 in UTC) |
| `project.startDate == "2024-01-01"` | `project.startDate == CalendarDate.parse("2024-01-01")`, or `project.startDate?.toJavaLocalDate()` |
| `Instant.parse(todo.createdAt)` (java.time) | `todo.createdAt.toJavaInstant()` |
| `todo.status == "active"` | `todo.status == RecordingStatus.ACTIVE`; `.value` gives the string |
| `CreateProjectBody(name = n, purpose = "topic")` | `CreateProjectBody(name = n, purpose = ProjectPurpose.TOPIC)`, or `ProjectPurpose("new_value")` |

`RecordingSummary.status` is `RecordingStatus` and `updatedAt` an `Instant`.

**TypeScript.** Dates stay strings. Enum fields in `schema.d.ts` are the literal
union widened with `(string & {})`, so any string still type-checks and the
known values complete; `enums.ts` exports the values (`RecordingStatus.Active`).
The raw client is typed over the new `WirePaths`, where open enums are plain
`string`: if you build your own openapi-fetch client, use
`createClient<WirePaths>` rather than `createClient<paths>`. Lineup marker and
timesheet entry create and update now check `date` before sending, and every
date member now refuses a day that doesn't exist (`2024-02-30`), where it
checked only the `YYYY-MM-DD` shape; an optional date left `""` still goes
through, as the clearable `due_on` members need.

**Python.** No runtime change: values stay `str`. Enum fields are annotated
`X | str` with `X` a `StrEnum` of the known values, dates `DateTimeString` /
`DateString` (aliases of `str`), all importable from `basecamp.generated.types`. The `update_my_profile`
keyword `first_week_day` was wrongly annotated `dict` and is `str`; the
`UpdateMyProfileRequestContent` field is `FirstWeekDay | str`.

**Ruby.** No runtime change: enum values stay `String`, with constants such as
`Basecamp::Types::RecordingType::KANBAN_CARD` and `::ALL`; `Basecamp::Types`
models still parse instants to `Time`, now chosen by `format: date-time`.

### Schedule entry bounds say whether they are a date or an instant

`starts_at` and `ends_at` on `ScheduleEntry`, `UpcomingScheduleEntry` and
`TimelineEventData` are a bare date (`2026-06-08`) for an all-day entry and a
timestamp otherwise. They were a plain string in every SDK but Go and Rust. An
all-day entry runs from the start of its `starts_at` day to the end of its
`ends_at` day, inclusive, on the account's calendar: a one-day entry has both
bounds the same date. The request bounds on `CreateScheduleEntry` and
`ReplaceScheduleEntry` stay strings in every SDK.

**Swift (breaking).** The six fields are `FlexibleTime`. Read `value`
(`.date(CalendarDate)` or `.dateTime(Date)`), or `date` and `instant`,
each nil for the other form; `instant(in: timeZone)` places either on a
timeline, a date at the start of its day in that zone. `wireValue` is the
string Basecamp sent, and it is what encoding writes back. Code that compared
the field to a string compares `.wireValue`. Equality is by value and
spelling: `2026-06-05T06:00:00Z` and `2026-06-05T08:00:00+02:00` are the same
instant but different values. The type is a struct around a `Value` enum
rather than an enum itself, because an enum case cannot also keep the string.

**Kotlin (breaking).** The six fields are `FlexibleTime`, a sealed class:
`FlexibleTime.Date(day: CalendarDate)` or `FlexibleTime.DateTime(at: Instant)`,
with `date` and `instant` on the base (null for the other form), `wireValue`
as above, and `instant(zone: ZoneId)` on the JVM. `FlexibleTime.parse` and
`parseOrNull` read a string.

**Swift, Kotlin and Rust: a value that is neither form fails the decode.**
Rust's `FlexibleTime` already said which form it held through `date()` and
`datetime()`, but its decode took any string. It now refuses one that is
neither an RFC 3339 full-date nor an RFC 3339 date-time, like Swift and Kotlin,
so a response carrying one fails the call where it used to succeed. Basecamp
renders only the two forms. `FlexibleTime::value()` returns a
`FlexibleTimeValue` (`Date` or `DateTime`); `From<Date>` and `From<DateTime>`
build one.

**TypeScript, Python and Ruby** keep the string, as for every other date, and
add a helper that reads it: `parseFlexibleTime` (`{kind: "date", date}` or
`{kind: "dateTime", instant}`), `basecamp.parse_flexible_time` (a `date` or
an aware `datetime`; test for `datetime` first, since it is also a `date`)
and `Basecamp::FlexibleTime.parse` (a `Date` or a `Time`). Each raises on a
value that is neither.

**Go** is unchanged: `types.FlexibleTime` already decoded both forms and
refused anything else.

### Schedule entries: recurrence

Additive on the wire. Creating a schedule entry takes `recurrence_schedule` (a
`frequency`, and `days`, `week_instance`, `week_interval` or `month_interval`
as that frequency needs) and a top-level `recurs_until` date. A `ScheduleEntry`
reads back its `recurrence_schedule` (those members, plus `hour`, `minute`,
`duration`, `start_date` and `end_date`, where `recurs_until` returns), an
occurrence's included. `frequency` is `RecurrenceFrequency`, the eleventh open
enum. Basecamp answers a recurrence it can't use by creating the entry anyway,
non-recurring, with a 201, so check the returned entry's `recurrence_schedule`.
`ReplaceScheduleEntry` takes no recurrence yet.

- **Go:** `CreateEntry` checks the recurrence's own fields before sending and
  refuses, with a `usage` error, one Basecamp would discard for them. It can't
  tell whether the date window leaves room for a second occurrence, and it
  sends a frequency it doesn't know, so check the returned entry here too. `CreateScheduleEntryRequest`
  and `ScheduleEntry` gained fields, so an unkeyed literal of either no longer
  compiles; write it keyed.
- **Rust:** `CreateScheduleEntryRequestContent` gained fields, which breaks a
  literal that names every field: build it with `new` and struct update.
  `ScheduleEntry` gained fields too, but it is `#[non_exhaustive]`, as it was
  in v0.40.0, so no code outside the crate builds one with a literal.
- **Kotlin:** `CreateScheduleEntryBody` takes `recurrenceSchedule` and
  `recursUntil` last, with defaults, and `ScheduleEntry` gains
  `recurrenceSchedule` last, so existing calls compile.

### Ungrouping a to-do list group

New in every SDK: `UngroupTodolistGroup` turns a group back into to-dos. It
takes an optional `parent_id`, the to-do list or group in the same project to
move the group's to-dos into; without it they go to the list that holds the
group. Every SDK joins `parent_id` to the route's `ungroup=true` in one query
string.

| SDK | Call |
|---|---|
| Go | `TodolistGroupsService.Ungroup(ctx, todolistID, groupID, *UngroupOptions)`; `nil` options for the holding list |
| Rust | `ungroup_todolist_group(…, &UngroupTodolistGroupParams)` |
| TypeScript | `ungroupTodolistGroup(todolistId, groupId, options?: { parentId }, requestOptions?)` |
| Kotlin | `ungroupTodolistGroup(todolistId, groupId, options: UngroupTodolistGroupOptions? = null, requestOptions)` |
| Swift | `ungroupTodolistGroup(todolistId:groupId:options:requestOptions:)`, with overloads that leave `options` out |
| Python, Ruby | a `parent_id` keyword |

### To-do lists: the expanded read, to-do set previews and loose to-dos

Three reads Basecamp serves are now modelled, all additive on the wire:

- `GetTodolistOrGroup` takes an optional `expanded` flag. With it, a to-do
  list also carries `remaining_todos`, `plain_text_description`, its
  `groups` (each expanded the same way) and `recently_completed_todos`; a
  group carries `remaining_todos` and `plain_text_description`. Without it
  the read is unchanged.
- `GetTodoset` returns `todolists` (a preview of each list: id, title,
  description, progress and URLs) and, where hill charts are on,
  `hill_chart_url`.
- `ListTodosetTodos` lists the to-dos directly under a project's to-do set,
  outside any list, with the same `status`/`completed` filters as
  `ListTodos`. Like every list that pages by `Link` header, it has a page
  sibling (see "Reading one page at a time" below; Go:
  `TodosService.ListInTodosetPage`).

What you may have to change:

- **Rust:** `TodolistsService::get` takes a second argument,
  `&GetTodolistOrGroupParams`, like every other generated read with query
  parameters. Pass `&GetTodolistOrGroupParams::default()` for the read you had.
- **Go:** `TodolistsService.Get` is unchanged; `GetWithOptions` takes
  `&TodolistGetOptions{Expanded: true}`, and `TodosService.ListInTodoset`
  lists loose to-dos. Code that implements the generated `ClientInterface` /
  `ClientWithResponsesInterface` itself must follow two changes:
  `GetTodolistOrGroup` and `GetTodolistOrGroupWithResponse` take a
  `*GetTodolistOrGroupParams`, and `ListTodosetTodos` /
  `ListTodosetTodosWithResponse` are new.
- **Every SDK:** the to-do set's `app_todolists_url` is deprecated. Basecamp
  has never sent that key; it spells it `app_todoslists_url`, which is now
  modelled. Read `app_todoslists_url` (`AppTodoslistsURL` in Go,
  `appTodoslistsUrl` in Kotlin and Swift). The deprecated member stays, and
  reads empty as it always has.
- **Go:** `basecamp.Todoset` gained the `Todolists` slice, so it is no longer
  comparable: `==` on two `Todoset`s, or a `Todoset` as a map key, stops
  compiling. Compare their `ID`s.
- TypeScript, Ruby, Python, Kotlin and Swift callers need no change: the new
  parameter is an optional argument.

### Reading one page at a time

Additive in every SDK. Each list that pages by `Link` header gains a sibling
that reads exactly one page and hands back where the next one is: the walking
method's name with `Page` appended (`listPage`, `list_page`, `ListPage`,
`personProgressPage`, …). It takes the walking method's arguments, minus the
item cap, plus an optional continuation, and returns a page of items, the next
continuation (null on the last page), `X-Total-Count` as a nullable total, and
whether there is a next page. SPEC.md §8 "Single-Page Reads" is the contract.

```swift
let page = try await account.projects.listPage()
let next = try await account.projects.listPage(continuation: page.next)
```

The continuation is a plain string, the absolute URL of the next page, so you
can persist it and pass it back later. A continuation that isn't an absolute
URL, whose origin isn't the client's configured base URL, or whose path isn't
the one this call builds from its arguments (another operation, project or
account), is refused with a `usage` error before any request is sent.

| SDK | Page type | Example |
|-----|-----------|---------|
| Go | `Page[T]` (`Items`, `Next` empty on the last page, `TotalCount *int`, `HasNext()`) | `ProjectsService.ListPage(ctx, opts, continuation)` |
| TypeScript | `Page<T>` (`items`, `next`, `totalCount`, `hasNext`) | `projects.listPage({ continuation })` |
| Ruby | `Basecamp::Page` (`items`, `next`, `total_count`, `has_next?`) | `projects.list_page(continuation:)` |
| Python | `Page` (`items`, `next`, `total_count`, `has_next`) | `projects.list_page(continuation=...)` |
| Swift | `Page<Item>` (`items`, `next`, `totalCount`, `hasNext`) | `projects.listPage(continuation:)` |
| Kotlin | `Page<T>` (`items`, `next`, `totalCount`, `hasNext`) | `projects.listPage(continuation = ...)` |
| Rust | `PageRead<T>` (`items`, `next`, `total_count`, `has_next()`) | `projects().list_page(&params, continuation)` |

Rust names its type `PageRead` because `basecamp_sdk::Page` is already the
walk's page cursor. Go's person progress sibling is
`TimelineService.PersonProgressPage`, returning `PersonProgressPageResult`.

The walking methods keep their signatures and return the same pages. Their
first request is now the page sibling's, which changes three things on the
wire, the same way in every SDK:

- A `page` of 0 or less pins nothing, as before, and is now left out of the
  request instead of being sent as `page=0` (or `page=-1`).
- A next link is resolved against the URL that answered (after any redirect the
  transport followed) and refused unless it is on the origin of the URL that was
  requested. A redirect to another origin can no longer move the origin the walk
  trusts. Transports that don't follow redirects (Python, Ruby, Rust) already
  behaved this way.
- In Python and Ruby, whose transports don't follow redirects, a page that
  answers with a 3xx now raises `ApiError` carrying that status, in walks and
  page reads alike. It used to be parsed as a page: an empty body failed as a
  parse error, but a JSON body and `Link` were read as items and the walk went
  on. Rust already raised.

One bug fix rides along in Kotlin: a `Link` target without a leading slash used
to resolve under the origin root, and now resolves against the page it came
from, as RFC 3986 says. Basecamp's own links are absolute, so a walk against
Basecamp reads the same pages as before.

### Request options, and bringing your own executor

Every generated operation takes per-call **request options** (SPEC §13 "Per-Call Request
Options"): opaque values for your own transport or executor, extra headers, and, under the
default executor, a `configure` hook (not in Go). Go carries them on the context
(`WithRequestOptions(ctx, opts)`) and Rust on the account client
(`account.with_request_options(opts)`), not as an argument. Callers that pass nothing see no change.

A client can now be built with a **request executor** (SPEC §13 "Request Executor"). The SDK
builds each request (operation, method, URL, headers, body, idempotent flag, the operation's
retry policy, the call's options), and your executor sends it. With an executor, the SDK's own
auth, retry, ETag cache and redirect policy step aside: every call (every page of a walk) is
exactly one `execute`. Your app's auth refresh, retry policy and cache keep working as they
do today, without being stacked under the SDK's. Clients built without an executor keep the
default executor, which is the stack they had before.

Recipe:

1. Implement the executor over your networking layer. The request's headers are the complete
   set: set each one (never append), and add `Authorization` yourself. `Accept` and
   `Content-Type` must arrive once and unchanged. `User-Agent` must arrive once, but it may
   be your app's own; append the SDK's token to it (`BC3 iOS/5.x basecamp-sdk-swift/x.y`)
   so the API can still tell which SDK version sent the request.
2. Return the final response as it came: every status, headers, body. Don't throw on a 4xx or
   5xx. The SDK maps statuses to its errors exactly as it always has. One exception: if your
   cache sends validators, resolve a 304 yourself and return the stored 200. The SDK sent no
   validator, so a raw 304 reaching it is an error.
3. For a cache-only read your cache can't answer, throw the executor's typed cache miss, or
   return the 504 your HTTP cache gives an `only-if-cached` request. The SDK raises
   `cache_miss`, a distinct error your repository can catch. Don't let it arrive as a
   generic I/O failure. Throw the typed timeout when you give up waiting; it surfaces as a
   retryable `network` error. Cancellation propagates unwrapped. Any other error your
   executor throws reaches the caller as itself, the same instance,
   not wrapped as the SDK's `network` error, so a screen over your networking layer sees
   the errors it already knows how to show (SPEC §13 "The executor's own errors are the
   app's"). An SDK error it throws, such as a wrapped default executor's, also passes as
   itself, and so does what your auth strategy or TypeScript `configure` throws inside a
   wrapped default executor. An error shaped like one of the outcomes above (a timeout, a
   cache miss, a cancellation, in the SDK's or the platform's word for it, such as Ruby's
   `Net::ReadTimeout`) reads as that outcome. Two exceptions keep a wrapping: a download's
   first hop surfaces a transport failure as the fixed `network` error, since an executor that
   followed the redirect may have failed on the signed storage URL; and in Rust, where every
   call returns the SDK's `Error`, `ExecutorError::Other(e)` is `network`, with
   `err.executor_error()` returning `e` for `downcast_ref::<YourError>()`, unless `e` is the
   SDK's own `Error`, which passes as itself.
4. Honour `idempotent` and `retryPolicy` if your stack retries, so a non-idempotent write is
   never resent. Redirects are yours too: one that leaves the API origin must carry no
   credential (`Authorization`, `Cookie`, anything your auth adds). The SDK's default
   stack now holds that rule for headers an auth strategy sets, not only `Authorization`.
   If your stack reports upload progress for streamed bodies, declare it
   (`supportsUploadProgress`); otherwise the SDK treats progress as unavailable and never
   waits on it.
5. Run the SDK's executor conformance suite against your executor in your own tests (each
   SDK's README names the entry point).

Sketch, Kotlin over an OkHttp client that has its own cache and authenticator:

```kotlin
val appExecutor = RequestExecutor { request ->
    val okRequest = Request.Builder()
        .url(request.url)
        .apply {
            request.headers.forEach { name, values -> header(name, values.joinToString(", ")) } // header(), not addHeader()
            // The SDK's NetworkOnly no-cache: OkHttp's cache sends no validators for it, max-age=0 does.
            if (request.headers["Cache-Control"] == "no-cache") header("Cache-Control", "max-age=0")
        }
        .method(request.method.value, request.body?.toOkHttpBody()) // your adapter: kotlin/README.md "Over OkHttp"
        .build()
    okHttp.newCall(okRequest).await().use { response -> // await(): your suspending adapter
        if (response.code == 504 && okRequest.cacheControl.onlyIfCached) throw ExecutorException.CacheMiss()
        ExecutorResponse(
            status = response.code,
            headers = Headers.build { response.headers.forEach { (name, value) -> append(name, value) } },
            body = response.body?.bytes() ?: ByteArray(0),
            url = response.request.url.toString(),
            notModified = response.networkResponse?.code == 304 && response.cacheResponse != null,
        )
    }
}
val client = BasecampClient { executor = appExecutor }
```

Sketch, Swift over a URLSession-based networking layer that refreshes tokens and caches:

```swift
struct AppExecutor: RequestExecutor {
    let networker: AppNetworker   // your layer: auth, retry, disk cache
    func execute(_ request: ExecutorRequest) async throws -> ExecutorResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        for (name, value) in request.headers { urlRequest.setValue(value, forHTTPHeaderField: name) } // set, not add
        if request.requestOptions[CachePolicy.Key.self] == .cacheOnly {
            guard let cached = try await networker.cachedResponse(for: urlRequest) else { throw ExecutorError.cacheMiss }
            return ExecutorResponse(status: cached.status, headers: cached.headers, body: cached.body, url: cached.url)
        }
        let (data, response) = try await networker.data(for: urlRequest, body: request.body)
        let http = response as! HTTPURLResponse
        let headers = (http.allHeaderFields as? [String: String]) ?? [:]
        return ExecutorResponse(status: http.statusCode, headers: headers, body: data, url: http.url)
    }
}
let client = try BasecampClient(executor: AppExecutor(networker: networker), userAgent: "MyApp/1.0")
```

A caller that wants every failure catches your executor's own error type beside the SDK's:

```swift
do {
    let project = try await client.forAccount(accountId).projects.get(projectId: id)
} catch let error as AppNetworkError {   // your executor's own
    showOffline(error)
} catch let error as BasecampError {     // statuses, decoding, cache_miss, usage
    show(error)
}
```

These are sketches; each SDK's README has the exact types. `observe` (cached-then-fresh,
SPEC §13 "Cache Policy and Reactive Reads") works over an executor: its cache pass is one
`execute` with the cacheOnly policy, and a cache miss just means no cached emission. Its
network pass is networkOnly (RFC 9111 `no-cache`): your cache revalidates with the origin,
may send validators, and stores the answer. A cache policy only ever reaches your executor on
a GET; on a write the options carry the default policy, so a composite's PUT under cacheOnly is
sent, not refused as a miss. In Kotlin, a client built with an executor creates no Ktor
engine of its own.

`observePages` (Swift, Kotlin and TypeScript) is `observe` for a list read a page at a time:
it takes a page sibling as a closure over a continuation and the options, emits the cached
prefix of the walk (pages read cacheOnly from the first until one misses, with `complete`
saying whether it reached the last page), then the whole walk from the network, with
`notModified` when every page's request was a revalidation. An executor whose cache
revalidated a read says so with the response's `notModified` (SPEC §13 "Revalidated
responses"); each README shows how, and the Kotlin one how to learn it from OkHttp's cache
under a Ktor client.

The merge-safe composites (`todos.update`/`edit` and their siblings) now take request
options too, and their read before a write always sends `Cache-Control: no-cache`, so a
cache can never hand them a stale body to write back over someone else's change.

**What breaks:** a Kotlin or Swift binary built against an earlier version must be
recompiled (generated method signatures gained a parameter). Swift code that switches
exhaustively over `BasecampError` must handle `.cacheMiss`. In other SDKs, code that
matches error codes exhaustively should expect `cache_miss` (exit code 11). A 504
answering an `only-if-cached` request is now `cache_miss` and is no longer retried. A
redirect off the API origin now drops every credential the auth strategy set, and Python and
Ruby now raise an unfollowed 3xx on an API call as the mapped API error instead of failing to
decode its empty body. In Swift, Go and TypeScript a cross-origin redirect now keeps only
`User-Agent`, `Accept` and `Content-Type`, less any of them the auth strategy set. In a browser,
where a redirect's target can't be read, TypeScript sends a request carrying caller headers,
`configure` or a strategy header other than `Authorization` with `redirect: "error"`, and
any other follows the browser's own policy.

Kotlin's `enableCache` (on `BasecampConfig` and the client builder) is deprecated at
`WARNING` level: it never had an effect, since the Kotlin SDK has no ETag store yet, and
setting it now logs one warning per client. A build with `allWarningsAsErrors` that sets it
fails; remove the setting.

Swift gains top-level names that can clash with your own, as `CalendarDate` can: `Page`,
`CachePolicy`, `RequestOptions`, `RequestOptionKey`, `Observed`, `ObservedPages`,
`RequestBody`, `RequestExecutor`, `DefaultExecutor`, `ExecutorRequest`, `ExecutorResponse`,
`ExecutorError` and `ExecutorConformance`. Qualify yours, or the SDK's as `Basecamp.Page`. The
`Transport` protocol gains `data(for:requestOptions:)` and `data(for:body:requestOptions:)`,
both with defaults that call `data(for:)`, so a transport of your own compiles unchanged.

### The SDK's own ETag cache (TypeScript, Go, Swift)

With `enableCache` (Go: `Config.CacheEnabled`) the stores change in three ways, with nothing to
change in your code (SPEC §17):

- An entry is keyed on the URL and every credential header the request carries, not the URL
  alone (Swift) or the `Authorization` token alone (TypeScript, Go), so one client reused
  under another identity never reads the last one's entries.
- A 401, 403, 404 or 410 removes the entry for that request.
- Go stores each entry as `responses/<key>.entry2` under a new key and never reads v0.40.0's
  `.entry` files: the cache starts empty and refills as requests come in. The old files can
  be deleted.

### Swift: the default transport no longer sends over `URLSession.shared`

`URLSessionTransport()`, the transport a client gets when you pass none, was
`init(session: URLSession = .shared)`. It now sends over one session of its own, built from
`URLSessionConfiguration.default` with `urlCache` nil and `.reloadIgnoringLocalCacheData`: a
`URLCache` beneath the SDK answers the origin's 304 with its own stored 200, so the SDK's ETag
cache (`enableCache`) could never see a revalidation and `observe` could never report
`notModified` (SPEC §13 "Revalidated responses"). The session keeps `.default`'s cookie and
credential storage; only the cache goes.

What you may notice:

- SDK requests no longer read or fill `URLCache.shared`.
- A `URLProtocol` registered with `URLProtocol.registerClass` (a test stub, a network
  inspector), which Foundation applies to `URLSession.shared`, no longer sees SDK requests.

To keep a session's cache or protocol classes, pass the session:
`BasecampClient(auth:userAgent:config:hooks:transport: URLSessionTransport(session: .shared))`,
or a session of your own. That session's `URLCache` then answers every request the ETag cache
takes no part in (`enableCache` off, a call with a caller header or `configure`). A request
the ETag cache validates still carries `.reloadIgnoringLocalCacheData` whatever session you
pass, so with `enableCache` on the SDK's store stays the only cache for those.

### Uploading an attachment in one call

Additive in every SDK (SPEC §18 "Attachment Uploads"). `attachments.upload`
(`upload` in Ruby, Python and Rust, `Upload` in Go) takes bytes, a file or a
stream of known length, with a filename (optional for a file, whose name it defaults
to; required for bytes or a stream, refused as `usage` when missing), content type, progress
callback and request options, and returns an `UploadedAttachment` whose
`richTextTag` (`rich_text_tag`, `RichTextTag`) renders the `<bc-attachment>` to
embed. It makes two generated
calls, both new operations: `CreateDirectUpload` stages the attachment, and
`UploadDirectUpload` PUTs the bytes to the staged sgid on the client's own base
URL, never to the `direct_upload.url` the create answers.

The PUT carries `Content-MD5`, so one whose answer was lost can be sent again,
and every SDK but Ruby resends it under its retry policy, from the first byte.
Ruby doesn't retry it (it replays it once only after a 401 that refreshed the
token) and puts the sgid, content type and `Content-MD5` a resend needs on the
error (`error.pending_upload`). For a one-shot stream the SDK computes no
`Content-MD5`, and never resends it.

Swift and Kotlin add prepared requests (SPEC §13 "Prepared Requests") for a
background transfer: `attachments.prepareUpload` makes the create and returns
a `PreparedUpload` whose PUT is unsent, `authorize` rebuilds that PUT with
fresh credentials (a serialized `PreparedUpload` carries none), and
`sendPreparedUpload` sends it in process. Every raw-body operation gains a
`prepare…` sibling returning a `PreparedRequest`. New top-level names:
`UploadedAttachment`, `PreparedUpload` and `PreparedRequest` (in Kotlin the first two in
`com.basecamp.sdk.services`, `PreparedRequest` in `com.basecamp.sdk`), and in Swift
`DirectUploadRedirects`.

### Downloads: which transport carries each hop

A download is two requests: hop 1, the authenticated API GET that answers with a redirect,
and hop 2, the GET of the signed storage URL it names. Hop 1 now goes wherever your other
API requests go; hop 2 never goes through your executor or any layer of yours that could add
a credential, and the SDK's timeout bounds it (SPEC.md §14 "Hop Transports"). No signature
breaks; what changes is which of your objects sees each hop. Kotlin's half shipped with #1184.

- **TypeScript:** hop 1 now goes through your `fetch` option, as a `Request` with
  `redirect: "manual"`; it used to bypass it for `globalThis.fetch`. A `fetch` that
  rebuilds requests must keep that redirect mode. Hop 2 goes on the new `signedDownloadFetch`
  option (default `globalThis.fetch`), never your `fetch`, and is now bounded by
  `requestTimeoutMs` until headers arrive and cancelled by the call's `signal`. A storage
  host slower than `requestTimeoutMs` to answer, which used to wait without limit, now fails
  with `network`. Pass `signedDownloadFetch` to give hop 2 a proxy or undici dispatcher.
- **Python:** `Client(transport=...)` and `AsyncClient(transport=...)` now carry hop 2 too,
  on a fresh client with no `Authorization`, cookies or request options, so your proxy, TLS
  settings and mocks apply to it. The SDK never closes your transport for a download. A
  transport that serves only the API host (a pinned CA, an allowlisting proxy, a WSGI/ASGI
  transport, a mock that knows only API paths) now receives the storage request too: let it
  pass other hosts to `httpx.HTTPTransport()` (`httpx.AsyncHTTPTransport()` under
  `AsyncClient`). A transport that injects a credential itself
  would send it to storage; authenticate in an `AuthStrategy` instead. Under `executor=`
  nothing changes.
- **Ruby:** hop 2 used to run on a bare `Net::HTTP` that ignored `faraday:`. It now runs on
  the adapter, TLS options and proxy you configured there, and on none of your middleware,
  default headers or request options; `Config#timeout` bounds it. A TLS client certificate
  is now shown to the storage host. Suites that stub the API with `Faraday::Adapter::Test`
  or a custom adapter must now answer the storage host too; an unstubbed one surfaces as
  `NetworkError` "Download failed". An adapter you configured to follow redirects follows on
  hop 2 as well. Under an executor, hop 2 runs on `Faraday.default_adapter`.
- **Swift:** hop 2 no longer rides your `Transport`. `Transport` gains
  `signedDownloadTransport`, with a default, so every conformer still compiles, but
  downloads now send hop 2 on the SDK's own `URLSession` with no default headers, cookies,
  credential storage, `URLCache`, `URLProtocol` classes or delegate.
  `URLSessionTransport(session:)` derives that session from your session's configuration,
  so proxy settings, TLS versions and timeouts still apply. A custom `Transport` or test
  double that served hop 2 now sees it go to the network unless it overrides
  `signedDownloadTransport` (return `self` if it adds nothing to a request). A delegate's
  pinning or client certificate no longer reaches hop 2; return a transport on a session
  that has your delegate and adds no credentials. Executor clients name one with the new
  `signedDownloadTransport:` argument of `BasecampClient(executor:…)`.
- **Rust:** hop 2 no longer goes on `ClientBuilder::http_client`. It goes on a client the SDK
  builds with `Config::timeout`, or one you pass to the new
  `ClientBuilder::signed_download_client`. If your `http_client` carries a proxy, private
  roots or pinning that storage needs, build a second `ReqwestClient` from the same settings
  with no default headers and pass it there. A test double given to `http_client` now sees
  hop 1 only; pass it to `signed_download_client` too if it scripts hop 2. Without the
  `reqwest` feature, a download that redirects fails with `usage` (under an executor it used
  to fail as a retryable `network` error) until you name a hop-2 client. `Config::timeout`
  bounds the whole hop-2 transfer, body included, so raise it for large files.

### Server-provided links

Seven kinds of action URL that Basecamp returns on its models are now typed,
and every SDK can act on them directly: `bookmark_url`, `subscription_url`,
`bubble_up_url`, a project's `star_url`, a notification's `unread_url`, and
`completion_url` on todos and on subtasks. Each operation that acts on one gains
a `…ByLink` sibling (`by_link` in Ruby, Python and Rust) that takes the link
instead of ids, refuses a link off the API origin, for another account or of
another kind before sending anything, and otherwise sends the operation to the
link through the ordinary request path. A link on the app host that matches the
configured base URL (`https://3.basecamp.com` for `https://3.basecampapi.com`),
where Basecamp writes `GetMessage`'s `bookmark_url` and `subscription_url`, is
sent to the same path on the API origin; any other host is refused. See SPEC.md §24. Five operations are new
for this: `BookmarkReadable`, `MarkReadableUnread`, `MarkReadableRead`,
`StarBucket` and `UnstarBucket`.

Additive everywhere except in three places:

- **TypeScript:** the link fields on generated model types are branded
  (`BookmarkLink`, `UnreadLink`, …). Reading them as strings still works.
  Code that BUILDS a model object with a plain string in one of those fields (a
  test fixture, a mock) no longer compiles: wrap the string with its
  constructor, `bookmarkLink("https://…")`. The raw openapi-fetch client
  (`client.GET`, `client.raw.GET`) still reads them as plain `string`;
  wrap one the same way before passing it to a `…ByLink` method.
- **Python (type checking only):** the link fields on the generated `TypedDict`
  models are `NewType`s (`BookmarkLink`, `UnreadLink`, …) rather than `str`.
  Nothing changes at runtime, and reading them as strings still type-checks.
  A typed fixture, mock or assignment that puts a plain string in one of those
  fields no longer passes mypy or pyright: wrap the string with its type,
  `BookmarkLink("https://…")`, importable from `basecamp`.
- **Go:** the generated `ClientInterface` / `ClientWithResponsesInterface` gain
  the five new operations and an `…AtURL` variant of each link-addressed
  operation. A mock or fake of your own must add them.

### New operations, the Internal service, and Go's generated interfaces

Seventeen operations are new in this release. Besides those the sections above
describe (the five link operations, `ListTodosetTodos`,
`UngroupTodolistGroup`, `CreateDirectUpload` and `UploadDirectUpload`):

- `UpdateMyAvatar` and `DeleteMyAvatar`, the caller's own avatar;
- `GetHome`, the caller's home screen: its projects, folders and their order;
- `GetMyUpcomingSchedule`, the upcoming schedule scoped to the caller's own
  calendar;
- `ListProjectsDirectory`, every project the caller can see, all-access ones
  not yet joined included;
- `ListPingAutocompletables`, the people, groups and Pings a Ping can be
  started with;
- `GetNavigationAssignments` and `GetNavigationPings`, on the new `Internal`
  service.

`Internal` (`client.internal` in TypeScript, `account.internal` in Ruby and
Python, `internal` on the account client in Kotlin, Swift and Rust,
`AccountClient.Internal()` in Go) holds operations for Basecamp's own apps and
CLI. Basecamp answers them 404 for a personal access token or another OAuth
client, and they carry no stability promise: one may change or disappear in any
release (SPEC §5 "Internal Operations").

**Go:** code that implements the generated `ClientInterface` /
`ClientWithResponsesInterface` itself (a mock, a fake) must add a method, and
its `…WithResponse` twin, for each new operation: `BookmarkReadable`,
`CreateDirectUpload` / `CreateDirectUploadWithBody`, `DeleteMyAvatar`,
`GetHome`, `GetMyUpcomingSchedule`, `GetNavigationAssignments`,
`GetNavigationPings`, `ListPingAutocompletables`, `ListProjectsDirectory`,
`ListTodosetTodos`, `MarkReadableRead`, `MarkReadableUnread`, `StarBucket`,
`UngroupTodolistGroup`, `UnstarBucket`, `UpdateMyAvatarWithBody` and
`UploadDirectUploadWithBody`, plus the `…AtURL` variants "Server-provided
links" lists.

### Ruby, Python, TypeScript and Kotlin: a header value that can't be sent is refused

An auth strategy (or the token behind it) that writes a header value the HTTP library
can't send, such as a token read with a stray line break or a control character, used to
fail with that library's own error, which quoted the whole value: the credential reached
the caller, the error's cause chain and the hooks. The SDK now refuses it itself, before
anything is sent, as `auth_required` with the fixed message "auth strategy set a header
that is not a valid header value", no cause and no HTTP status, so it is never taken for a
401: no token refresh and no replay follow (SPEC.md §12).
Only the values the strategy wrote are judged; anything else the strategy or its token
provider raises reaches you as before.

- **Ruby:** `Basecamp::AuthError` with `http_status` nil, where Net::HTTP raised
  `ArgumentError` (or the default executor surfaced `NetworkError`).
- **Python:** `AuthError`, sync and async, where the SDK raised `NetworkError`
  carrying h11's message, or httpx raised `UnicodeEncodeError` for a non-ASCII value.
- **TypeScript:** `BasecampError` with code `auth_required`, where `Headers.set`'s
  `TypeError` escaped from the strategy.
- **Kotlin:** `BasecampException.Auth`, where Ktor's
  `IllegalHeaderValueException` escaped.

**What breaks:** code that caught the library's error, or `network`, for a malformed
token. Catch `auth_required` with no status instead, and fix the token at its source.

### Ruby and Python: an error's cause no longer carries the request

A security fix. An SDK error that wraps a transport error used to keep it as its
cause, and that error holds the request it failed on, `Authorization` header
included, where an error tracker walking the cause chain would publish it. The
cause is now a stand-in: a fresh instance of the same class with the message
alone.

- **Python:** `err.__cause__` is still the httpx exception's class, but has no
  `.request` (reading it raises) and no traceback or chain of its own.
- **Ruby:** `err.cause` is still the Faraday error's class, with its message
  and backtrace, but no `response` and no wrapped exception.

Code that read the request, response or Faraday env off the cause reads them
elsewhere: the SDK error's own status, request id and `retry_after`, or your
hooks.

### Swift: one library per service, and two renamed models

The Swift package is now one library per service over a shared
`BasecampCore` (renamed `BasecampSDKCore` in the next release; see above), so an app can link only the services it uses (see the
[Swift README](swift/README.md#choosing-products-link-only-what-you-use)). The
`Basecamp` product still exists and still re-exports everything, so
`import Basecamp` code compiles as it did, apart from the two renames below.
To get the size win, depend on the per-service products instead
(`BasecampTodos`, `BasecampProjects`, …).

Two generated models collided with Foundation, so that in any file importing
both, a bare `Calendar` or `Notification` was "ambiguous for type lookup":

| Was | Now |
|---|---|
| `Calendar` (Basecamp's model) | `BasecampCalendar` |
| `Notification` (Basecamp's model) | `BasecampNotification` |

Code that meant Basecamp's type fails to compile. Where it was spelled
`Basecamp.Calendar`, or in a file that doesn't import Foundation, the error
carries a fix-it to the new name. A bare `Calendar` in a file that imports
Foundation now means Foundation's, so the error is a type mismatch where the
value is used: rename it to `BasecampCalendar` (or `BasecampNotification`). The old names are unavailable rather than deprecated on purpose: a
deprecated alias would still be a type named `Calendar`, keeping the ambiguity
for every file that means Foundation's. Code that meant Foundation's now
compiles unqualified. Only Swift changes; the wire, the spec and the other SDKs
keep the schema names.

Smaller changes a Swift consumer can meet:

- A model's module follows which services return it, and may move between
  a shared-model module (`BasecampSharedPerson`, `BasecampSharedProject`, …)
  and a service module as the API changes. The models more than one service
  returns live in those shared-model modules, not in `BasecampCore`. Import
  the services you call (or `Basecamp`), not a model's module: the
  shared-model modules are not products, so a manifest can't name one.
- `RecordingsService.summarize(_:)` is in `BasecampRecordingSummaries`, and
  `Mentions` with `CommentsService.expandMentions` / `createWithMentions` in
  `BasecampMentions`. Both come with `Basecamp`.

### Kotlin: the CIO engine is a separate artifact

`com.basecamp:basecamp-sdk` no longer depends on Ktor's CIO engine. It
depends on the Ktor client API only, so an Android app that uses OkHttp no
longer gets a second engine beside its own. The engine moved to a new artifact, `com.basecamp:basecamp-sdk-cio`,
published with every release at the same version.

Code that builds a client without `engine` or `httpClient`, or calls an OAuth
helper (`discover`, `exchangeCode`, `refreshToken`, the device flow) without
`client`, now needs an engine on the classpath. Without one it fails when the
client is built, with an `IllegalStateException` naming the fix, where before
it worked. Pick one:

| You have | Change |
|---|---|
| A JVM app relying on the bundled engine | `implementation("com.basecamp:basecamp-sdk-cio:VERSION")` in place of `basecamp-sdk` (Maven: `basecamp-sdk-cio-jvm`) |
| An app with its own Ktor engine | nothing, or set `engine = OkHttp.create { ... }` to say which one |
| An app passing `engine` or `httpClient` | nothing |

The SDK also no longer depends on `ktor-client-content-negotiation` or
`ktor-serialization-kotlinx-json`, which it never used. Code of yours that
used them through the SDK must declare them itself.

The SDK now asks for Ktor 3.6.1 and kotlinx.serialization 1.12.0, its
tested floors; 0.40.0 asked for kotlinx.serialization 1.13.0. An app's own
versions at or above those win. An `io.ktor:ktor-bom` platform at the floor gives every
Ktor module in the app's build that floor; an app upgrading Ktor past it
declares `platform("io.ktor:ktor-bom:<version>")` at its own version so the
modules move together.

### Swift and Kotlin: a protocol or interface for every service

Additive: every generated service now conforms to a protocol (Swift,
`<Name>ServiceProtocol`) or implements an interface (Kotlin, `<Name>Api`), so
app tests can hand in a fake instead of stubbing HTTP. Existing call sites
compile unchanged; the `AccountClient` accessors still return the concrete
classes. Page siblings, raw-upload `RequestBody` overloads and `…ByLink`
siblings are members too. See "Testing With Fakes" in the [Swift](swift/README.md#testing-with-fakes)
and [Kotlin](kotlin/README.md#testing-with-fakes) READMEs.

What to know before you write against them:

- **The surfaces grow with the API.** Each release that adds an operation, or
  changes one's signature, changes the protocol and interface too. A Swift
  type that conforms to `<Name>ServiceProtocol` without also conforming to
  `BasecampFake` must witness every requirement, so it stops compiling at the
  next release that adds one. Conform fakes to `BasecampFake`, which answers
  every requirement you leave out by throwing `NotFakedError`. Kotlin
  interface members all have bodies (they throw `NotImplementedError`), so a
  Kotlin fake needs nothing new for an added operation.
- **A fake implements the full signature**, ending in
  `requestOptions: RequestOptions`. In Kotlin, an `override` without it
  matches no member and doesn't compile. In Swift it compiles: a method
  without `requestOptions` satisfies no requirement and only shadows the
  options-less convenience, so a caller holding the protocol type reaches
  the throwing `BasecampFake` default, not your method.
- **New top-level names** can clash with your own: `<Name>ServiceProtocol`,
  `BasecampFake` and `NotFakedError` in Swift, `<Name>Api` in Kotlin.

### openapi.json: open enums are written as `anyOf`, and binary payloads as `binary`

Only for code that reads `openapi.json` itself (a third-party generator, a
schema tool); the seven SDKs' generated output is unchanged. The eleven open enums
(see "Typed dates and open enums" above) are not a bare `enum` list, which
JSON Schema reads as closed: `FirstWeekDay` was one, and the other ten are new
schemas. Each is
`anyOf: [{type: string, enum: [...known values]}, {type: string}]` with
`x-basecamp-open-enum: true`, and no `type` or `enum` beside the `anyOf`.
A tool that read `enum` off those schemas finds it one level down. The five
payloads that were `contentEncoding: byte` are `binary`, which
swift-openapi-generator accepts, as are the two new ones (`UpdateMyAvatar`,
`UploadDirectUpload`). SPEC.md §10 "Open Enums" describes the form.

### TypeScript and Swift: no redirect from https down to http

TypeScript's default transport (outside a browser) and Swift's `URLSessionTransport`
no longer follow a redirect from an `https` URL to an `http` one, which would have
resent the request, and a 307 or 308's body, in plaintext. The 3xx now raises
`api_error` carrying its status, as Go and Kotlin already did (SPEC.md §13, Redirect
Handling). Python, Ruby and Rust never followed one.

**What breaks:** nothing Basecamp sends. A proxy or test server in front of an `https`
base URL that redirects to `http` now fails with the redirect's status; point the
client at the final URL instead.

# v0.40.0

### Recordings: reading any recording by id

`GetRecording` is a new operation, and additive for every caller: the
Recordings service gains `get` (`Get` in Go). It reads any recording by id
without knowing its type. `type` names the kind of recording, `parent` the
recording it sits in, and `bucket` its project. A dock tool, such as a message
board, has no `parent`. A trashed recording is still returned, with `status`
`"trashed"`. A recording that does not exist or is deleted, or whose project you
can neither see nor join, raises the not-found error. One in a project you are
not on but could ask to join raises the forbidden error.

The operation of the same name removed in v0.13.0 (#619) always answered 404,
because Basecamp had no API view for it. Basecamp now serves one. If you scan
`recordings.list` type by type to resolve an id, call `recordings.get`
instead.

It breaks only Go code that implements the generated `ClientInterface` /
`ClientWithResponsesInterface` itself, which gain `GetRecording` and
`GetRecordingWithResponse`. A mock or fake of your own must add them.

# v0.39.0

### Go: `Person.Client` is a `*bool`

A person's `client` flag reached you as a plain `bool` tagged `omitempty`, so
`"client": false` came back as `false` and then vanished when the `Person` was
marshaled again. A consumer re-serializing people (the basecamp CLI's JSON
output, for one) could not tell a person known not to be a client from a
response that never said. `Person.Client` is now `*bool`: `false` stays
`false` and is written back as `"client": false`, `true` stays `true`, and a
response that left the field out leaves it `nil`.

| Was | Now |
|---|---|
| `if p.Client {` | `if p.Client != nil && *p.Client {` |
| `if !p.Client {` (not a client) | `if p.Client != nil && !*p.Client {` |
| `Person{Client: true}` | `Person{Client: basecamp.Ptr(true)}` |

Decide what `nil` means where you read it. Code that treated a missing flag as
"not a client" was failing open; a check that grants something only to
non-clients should require `p.Client != nil && !*p.Client`.
`WebhookEventPerson.Client` is unchanged.

# v0.38.0

### Rust: dates and times are jiff's, not chrono's

chrono's maintainer has wound it down, and RustSec now lists it as unmaintained
(RUSTSEC-2026-0543, recommending jiff or time). The crate moves to
[jiff](https://docs.rs/jiff/1) 1.x, whose 1.0 commits to a stable public API. The
wire format does not change: instants still read RFC 3339 with any offset and
write it in UTC with `Z`, and dates are still `YYYY-MM-DD`.

| Was | Now |
|---|---|
| `basecamp_sdk::chrono` | `basecamp_sdk::jiff` |
| `DateTime` = `chrono::DateTime<Utc>` | `DateTime` = `jiff::Timestamp` |
| `Date(pub chrono::NaiveDate)`, `From<NaiveDate>` | `Date(pub jiff::civil::Date)`, `From<jiff::civil::Date>` |
| `<Date as FromStr>::Err` = `chrono::ParseError` | `jiff::Error` |
| `Token::expires_at: Option<DateTime<Utc>>` | `Option<jiff::Timestamp>` |
| `Token::is_expired_at(now: DateTime<Utc>)`, `parse_retry_after(value, now: DateTime<Utc>)` | `now: jiff::Timestamp` |

- `Utc::now()` is `jiff::Timestamp::now()`. `moment.timestamp()` is
  `moment.as_second()`; `moment + TimeDelta::seconds(n)` is
  `moment.checked_add(jiff::SignedDuration::from_secs(n))`; `later - earlier`
  is a `jiff::SignedDuration`. To see an instant in a zone,
  `moment.to_zoned_datetime(tz)`.
- `Date::new`, `Date::parse` and `Date`'s `Display` keep their signatures and
  output, and `Date::default()` is still 1970-01-01.
- A token stored as JSON by an earlier release reads back unchanged: both
  crates write `expires_at` as RFC 3339 in UTC.
- Instants differ from chrono's only at the edges: a leap second (`23:59:60`)
  reads as `23:59:59`, and more than nine fractional digits is refused rather
  than truncated. jiff also reads a few forms chrono refused, such as a time
  without seconds and an RFC 9557 zone suffix (`[America/Chicago]`).
- Code that keeps chrono at its own boundary converts there:
  `jiff::Timestamp::new(dt.timestamp(), dt.timestamp_subsec_nanos() as i32)?`
  for an instant, `Date::new(d.year(), d.month(), d.day())` for a date, or the
  `jiff-chrono-conversions` crate for both directions.

# v0.37.0

### Reports: the overdue to-dos report comes in pages

Basecamp now pages `GET /reports/todos/overdue.json` (bc3 #14519): 15, 30, 50,
then 100 to-dos, latest first, each page holding the same four lateness groups
with only its own to-dos. Every SDK's overdue report now takes an optional
`page`. No SDK follows the pages for you, because the report is four lists, not
one. Without `page` you get the first page, where you used to get every overdue
to-do, so code that wants them all must ask for page 2, 3 and on until a page
comes back with nothing in it, or, in Go, until `Meta.Truncated` is false.

- **Go.** `ReportsService.OverdueTodos(ctx)` becomes
  `OverdueTodos(ctx, page int32)`; pass 0 for the first page.
  `OverdueTodosResponse` gains `Meta ListMeta`, whose `Truncated` is true while
  a further page exists and whose `TotalCount` is the report's `X-Total-Count`.
- **Rust.** `ReportsService::overdue()` now takes `&GetOverdueTodosParams`.
  Ask for the first page with `overdue(&Default::default())`, and for another
  with `overdue(&GetOverdueTodosParams { page: Some(2) })`.
- **Kotlin.** `ReportsService.overdue` gains a trailing
  `options: GetOverdueTodosOptions? = null`. Calls compile unchanged, but the
  signature changes at the binary level, so recompile.

### Go: list gauges for chosen projects, and archived or trashed templates

`GaugeListOptions.BucketIDs` and `TemplateListOptions.Status` are new. Both are
optional, and a list call that leaves them unset sends what it sent before.
Two Go-only breaks follow from the new fields:

- `BucketIDs` is a slice, so `GaugeListOptions` is no longer comparable. Code
  that compares two of them with `==`, or uses one as a map key, no longer
  compiles. Compare the fields you care about instead.
- Each struct gains a field, so an unkeyed literal of either one
  (`GaugeListOptions{10, 2}`) no longer compiles. Name the fields
  (`GaugeListOptions{Limit: 10, Page: 2}`).

### Project create, update and template construction take more fields

`CreateProject` gained `color`, `purpose`, `admissions`, `timesheet_enabled`
and `wallpaper_mode`; `UpdateProject` gained `color`, `purpose` and
`timesheet_enabled`; a template's project construction gained `admissions` and
`timesheet_enabled`. All are optional on the wire, and a call that leaves them
out sends the same request as before. Only code that builds these structs
without naming fields has to change:

- **Go.** `CreateProjectRequest`, `UpdateProjectRequest` and
  `CreateProjectOptions` have new fields, so an unkeyed literal of any of
  them no longer compiles. Name the fields (`CreateProjectRequest{Name: "x"}`).
- **Rust.** `CreateProjectRequestContent`, `UpdateProjectRequestContent` and
  `ProjectConstructionAttributes` have new public fields, so a struct literal
  that lists every field no longer compiles. Finish it with
  `..Default::default()`.
- **Kotlin.** `CreateProjectBody` and `UpdateProjectBody` gained trailing
  parameters with defaults. Source that names or positions the existing ones
  still compiles; code compiled against the old constructor or `copy` has to
  be recompiled.

# v0.36.0

### Cards: notify assignees on update, and assign people on create

`UpdateCard` gains `notify` and `CreateCard` gains `assignee_ids`, so a card
can be created already assigned, and its existing `notify` now has someone to
notify. Every SDK's card `update` takes a `notify` argument and sends
`"notify": true` only when it is true, so an assignment stays silent unless you
ask, as before. Nothing
changes at runtime for code that doesn't use the new fields. The breaks are all
at compile time, in the languages where adding a field to a request type is one:

- **Go.** `basecamp.CreateCardRequest` gains `AssigneeIDs []int64`, so it is no
  longer comparable: `==` on two of them, or using one as a map key, stops
  compiling. `basecamp.UpdateCardRequest` gains `Notify`,
  `generated.CreateCardRequestContent` gains `AssigneeIds`, and
  `generated.UpdateCardRequestContent` gains `Notify`, which breaks unkeyed
  struct literals of any of the four. Switch to keyed literals.
- **Rust.** `services::cards::UpdateCardRequest` gains `notify: bool`, the
  generated `CreateCardRequestContent` gains `assignee_ids`, and the generated
  `UpdateCardRequestContent` gains `notify`. A struct literal that names every field without
  `..Default::default()` stops compiling; add the new field or end the literal
  with `..Default::default()`.
- **Kotlin.** `CreateCardBody` adds `assigneeIds` before `notify`, so a
  positional `notify` argument must become a named one. `UpdateCardBody` adds
  `notify` as its last parameter, and `CardsService.update` gains a trailing
  `notify: Boolean = false`. Named calls compile unchanged, but the
  constructor, `copy` and `update` signatures change at the binary level, so
  recompile.

### Empty lists stay empty, and every result type marshals in snake_case

A list the API sends as `[]` now reaches you as an empty list, not as nil,
null or a missing key. Absent and null lists are unchanged.

- **Go.** Converters keep a server-sent `[]` as a non-nil empty slice:
  `Subscription.Subscribers`, `OverdueTodosResponse`'s four lists, a to-do's,
  card's or step's `Assignees`, `Steps` and `CompletionSubscribers`, a card
  table's `Lists`, `Subscribers` and `Wormholes`, a project's or template's
  `Dock`, and the rest. Resource types' optional list fields are tagged
  `omitzero` rather than `omitempty`, so `json.Marshal` writes `[]` for them
  and still leaves out a nil list. Lists that were always written (the page
  and result wrappers' lists, `Subscription.Subscribers`, the overdue report's
  buckets) still are: `[]` when the server sent one, `null` when it sent
  none. Code that tested `len(x) == 0` is unaffected; code
  that tested `x == nil` to mean "empty" now has to test the length.
- **Go.** The page and result wrappers (`BubbleUpsResult`, every
  `...ListResult`, `ListMeta`, `PersonProgressResult` and the rest) gained
  snake_case json tags. They used to marshal under their Go names
  (`{"BubbleUps":…,"Meta":{"TotalCount":…}}`); they now marshal as
  `{"bubble_ups":…,"meta":{"total_count":…}}`. If you stored or parsed the old
  spelling, update the reader.
- **Recording summaries, every SDK.** `summarize` on a to-do, card or card
  step whose `assignees` came back `[]` now reports `assignees: []` instead of
  leaving the key off. TypeScript, Ruby, Kotlin, Swift and Go still leave the
  key off when the read carried no list (a comment, say). Python and Rust
  always write `assignees`: Python already did, and Rust's `Vec` can't tell
  "absent" from "empty", so it now writes `[]` rather than dropping a
  server-sent empty list.

# v0.35.0

### External links (doors): a service of their own

`ListDoors`, `GetDoor`, `CreateDoor`, `UpdateDoor` and `DeleteDoor` are new
operations, and additive for every caller: a new Doors service (`Doors()` in
Go, `doors` elsewhere) with `list`, `get`, `create`, `update` and `delete`, and
a `Door` shape. They break only Go code that implements the generated
`ClientInterface` / `ClientWithResponsesInterface` itself, which gain the five
operations, `CreateDoorWithBody` and `UpdateDoorWithBody`, and their
`...WithResponse` forms. A mock or fake of your own must add them.

If you created external links through the web app because the API answered
create with a 302, or read them through `ListRecordings` with `type=Door`, both
still work; the Doors service is now the direct path. A create that leaves out
`visible_to_clients` makes a link private to the team when a team member makes
it; a client's create is always visible to clients.

# v0.34.0

### Hill charts: posting a progress update

`CreateHillChartVersion` is a new operation, and additive for every caller:
the HillCharts service gains `createVersion` (`CreateVersion` in Go,
`create_version` in Python, Ruby and Rust), with the new `HillChartDotPosition`
shape for the dots it moves. It breaks only Go code that implements the
generated `ClientInterface` / `ClientWithResponsesInterface` itself, which gain
`CreateHillChartVersion` and `CreateHillChartVersionWithBody` and their
`...WithResponse` forms. A mock or fake of your own must add them.

# v0.33.0

### Hill charts: reading a chart's progress updates

`ListHillChartVersions` and `GetHillChartVersion` are new operations, and
additive for every caller: the HillCharts service gains `listVersions` and
`getVersion` (`ListVersions` and `GetVersion` in Go, `list_versions` and
`get_version` in Python, Ruby and Rust). They break only Go code that
implements the generated `ClientInterface` / `ClientWithResponsesInterface`
itself, which gain `ListHillChartVersions` and `GetHillChartVersion` and their
`...WithResponse` forms. A mock or fake of your own must add them.

`HillChart` gains an optional `versions_url`, present only when the chart has a
progress update. In Go it is the last field of both `basecamp.HillChart` and
`generated.HillChart`, so only unkeyed struct literals break; switch them to
keyed literals. Kotlin's generated `HillChart` adds `versionsUrl` as its last
constructor parameter, with a default: source that names its arguments, or
passes all of the current ones positionally, still compiles, but the
constructor and `copy` signatures change at the binary level, so recompile.

# v0.30.0

### Go: generated client interfaces gain project-logo methods

`generated.ClientInterface` now requires `UpdateProjectLogoWithBody` and
`RemoveProjectLogo`. `generated.ClientWithResponsesInterface` gains
`UpdateProjectLogoWithBodyWithResponse` and `RemoveProjectLogoWithResponse`.
Custom implementations and test doubles of either interface must implement
those methods or regenerate their mocks. Calls through the concrete generated
clients and `basecamp.ProjectsService` remain source-compatible.

### Go and Kotlin: Project gains an optional logo

Adding `Logo` to both `basecamp.Project` and `generated.Project` breaks Go
unkeyed struct literals. Switch to keyed literals (for example,
`basecamp.Project{ID: id, Name: name}`) so new optional fields do not depend on
field order.

Kotlin's generated `Project` adds `logo` before `clientside`. Positional
constructor and `copy` arguments for `clientside` must become named arguments;
use property access instead of destructuring that component, whose index now
refers to `logo`. Recompile Kotlin consumers: the data-class constructor and
`copy` signatures also change at the binary level. Named calls that omit the
optional logo and existing property reads need no source changes.

### Recordings: moving and copying a recording to another project

`MoveRecording`, `CopyRecording` and `GetFiling` are new operations, and
additive for every caller: the Recordings service gains `move`, `copy` and
`getFiling` (`Move`, `Copy` and `GetFiling` in Go, `move_recording` in Rust,
`get_filing` in Python, Ruby and Rust). They break only Go code that
implements the generated `ClientInterface` / `ClientWithResponsesInterface`
itself, which gain `MoveRecording`, `MoveRecordingWithBody`, `CopyRecording`,
`CopyRecordingWithBody` and `GetFiling` and their `...WithResponse` forms. A
mock or fake of your own must add them.

# v0.28.0

### Go: generated client interfaces gain project-wallpaper methods

`generated.ClientInterface` now requires `UpdateProjectWallpaperWithBody` and
`RemoveProjectWallpaper`. `generated.ClientWithResponsesInterface` gains
`UpdateProjectWallpaperWithBodyWithResponse` and
`RemoveProjectWallpaperWithResponse`. Custom implementations and test doubles
of either interface must implement those methods or regenerate their mocks.
Calls through the concrete generated clients and `basecamp.ProjectsService`
remain source-compatible.

### Rust: card, card step and subtask updates can clear the due date

`UpdateCardRequestContent.due_on`, `UpdateCardStepRequestContent.due_on` and
`UpdateSubtaskRequestContent.due_on` were `Option<Date>`, which can leave a
due date alone or set one but never send the `"due_on": ""` that clears it.
They are now `Option<DateChange>`, which breaks source that sets them. Write
`Some(date.into())` where you wrote `Some(date)`, and clear with
`Some(DateChange::Clear)`. `DateChange` is at `basecamp_sdk::DateChange` and,
as before, `basecamp_sdk::services::DateChange`. `None` still leaves the date
unchanged. `CardsService::update` and its `UpdateCardRequest` are unchanged.

### To-dos, cards and subtasks: who completed one, and when, is `completion`

Basecamp says who completed a to-do, card or subtask, and when, in a
`completion` object of `created_at` and `creator`, present only once the item
is completed. No SDK modeled it, so that information was lost. Cards and
subtasks modeled `completed_at` and `completer` instead, which Basecamp never
sends, so they were always empty.

Every SDK now has `completion` on `Todo`, `Card` and `Subtask`. `completed_at`
and `completer` on cards and subtasks are deprecated, not removed, so reading
them now warns where the language does: Kotlin and Rust at compile time, and
TypeScript and Go in the editor. A build that treats warnings as errors stops
compiling until you read `completion` instead.

Go also fills its deprecated `CompletedAt` and `Completer` from `completion`,
on `Todo` as well as `Card` and `Subtask`, so existing Go callers start getting
real values. In the other SDKs the deprecated fields stay empty.

# v0.25.0

### Check-in questions: update no longer takes `paused`

`UpdateQuestion` accepted a `paused` flag that Basecamp never reads on update:
bc3 permits only `title` and `schedule` there. A paused-only update was
refused with `400`, and `paused` sent alongside a title was dropped while the
call reported success, so the question stayed unpaused. Pause and resume a
question with `PauseQuestion` and `ResumeQuestion`.

`paused` is gone from every SDK's update request type, which breaks source
where it was set: Go's `UpdateQuestionRequest.Paused` is removed. Go's
`UpdateQuestion` also refuses, before the wire, an update carrying neither a
title nor a schedule, which Basecamp would refuse with `400`. Nothing that
worked stops working.

### Lineup markers: create and update return the marker

Basecamp answers a marker create (`201`) and update (`200`) with the saved
marker; the SDKs discarded it. They now return it. Go's
`LineupService.CreateMarker` and `UpdateMarker` return
`(*LineupMarker, error)` instead of `error`, which breaks source; the other
SDKs return the marker where they returned nothing.

### Card columns: a column move targets the card table

`MoveCardColumn`'s `target_id` is the card table the column moves within, the
same id as the path's card table; Basecamp refuses any other destination, a
column included, with `422`. The spec typed and documented it as a column "to
move relative to", so a caller following the docs got `422` every time. The
type is now `CardTableId`, and `position` is documented as the 1-based slot
among the columns, not counting Triage, Not Now or Done. Go's `Move` fills an
unset (zero) `TargetID` with the card table it is called with. No signature
changes.

# v0.23.0

### Check-in questions: create and update take the time of day as `time_of_day`

`CreateQuestion` and `UpdateQuestion` sent the schedule's time as `hour` and
`minute`. Basecamp reads neither on a write: it reads `time_of_day`, a string
such as `"5:00pm"` or `"17:00"`, and permits only `frequency`, `days`,
`time_of_day`, `week_instance` and `start_date` in the schedule. Every create
was refused with `422`, and so was any update that sent a schedule.

Create and update now take a `QuestionScheduleInput` with exactly those five
fields, which breaks source in every typed SDK: Go's `CreateQuestionRequest`
and `UpdateQuestionRequest` take `*QuestionScheduleInput` (set `TimeOfDay`
instead of `Hour` and `Minute`), and the other SDKs' request types drop `hour`,
`minute`, `week_interval`, `month_interval` and `end_date` and gain
`time_of_day`. Nothing that worked stops working.

The response is unchanged: a question's `schedule` still reports `hour` and
`minute`. Go's response-side `QuestionSchedule` is untouched; the generated
type's `Days` is now `[]int32` rather than a pointer, which matters only to code
reading `generated.QuestionSchedule` directly.

Basecamp replaces a question's whole schedule on update, so send every part of
it, not only the one you are changing: a schedule without its `frequency` or
`time_of_day` is refused, and one without its `start_date` re-anchors the
recurrence on today.

# v0.22.0

### Check-in question notification settings: the two fields are `responding` and `subscribed`

`UpdateQuestionNotificationSettings` sent `notify_on_answer` and
`digest_include_unanswered`. Basecamp reads neither: it reads `responding`
(whether you are asked the question) and `subscribed` (whether you are notified
when someone answers), ignores every other key, and answers `200` with your
unchanged settings. Every call made through the old fields did nothing.

The request members are renamed, which breaks source in every typed SDK:

- `notify_on_answer` becomes `subscribed`: Go's `NotifyOnAnswer` is now
  `Subscribed`, TypeScript's `notifyOnAnswer` is now `subscribed`, and Python's
  and Ruby's `notify_on_answer:` keyword is now `subscribed:`. Kotlin, Swift and
  Rust rename the same way.
- `digest_include_unanswered` is gone, since Basecamp has no such setting.
  `responding` takes its place, and it is a different setting: it adds you to or
  removes you from the people the question asks. Turning it on also subscribes
  you, as it does in Basecamp, unless you send `subscribed: false` with it.

The response is unchanged, `{"responding": …, "subscribed": …}`. Compare it with
what you sent if you need to know the change took.

### Recordings: moving a document, upload or vault to another vault (#960)

`MoveRecordingToVault` is a new operation, and additive for every caller: the
Recordings service gains `moveToVault` (`MoveToVault` in Go, `move_to_vault` in
Python, Ruby and Rust). It breaks only Go code that implements the generated
`ClientInterface` / `ClientWithResponsesInterface` itself, which gain
`MoveRecordingToVault` and `MoveRecordingToVaultWithBody` and their
`...WithResponse` forms. The generated client is the only intended implementer;
a mock or fake of your own must add the four methods.

# v0.21.0

### Template library: `GetTemplateLibrary` is renamed, and card table templates arrive

The account's template library holds three kinds of template, but its only
address dated from when to-do lists were the only thing in it. Basecamp now
makes the kind explicit in the URL and serves card table templates alongside.

Two source-breaking changes, both mechanical:

- **`GetTemplateLibrary` is now `GetTemplateLibraryTodolists`**, reading
  `/template_library/todolists.json`. The method renames with it:
  `templates.getLibrary` becomes `templates.getLibraryTodolists`
  (`get_library` becomes `get_library_todolists` in Python and Ruby, `GetLibrary`
  becomes `GetLibraryTodolists` in Go). The response is unchanged. The old
  address still answers with a redirect, but it is no longer modelled, in line
  with every previous rename here shipping without an alias.

- **`TemplateLibrary` is now `TemplateLibraryTodolists`**, since it now has a
  sibling in `TemplateLibraryCardTables`. Members are unchanged. Rename the type
  where you name it: Go's `basecamp.TemplateLibrary`, Rust's (re-exported from
  the crate's `models` module), Kotlin's and Swift's, and TypeScript's
  `components["schemas"]["TemplateLibrary"]`. Python and Ruby return dicts and
  hashes, so nothing changes for them.

Everything else is additive. `TemplatesService` gains `getLibraryCardTables`,
`createLibraryCardTable` and `createLibraryTodolist`, plus
`createTemplatification` and `getTemplatification` for templatifying a to-do
list or card table that already exists in a project. A completed `TemplateLibraryCopy` carries
`destination_card_table` beside `destination_todolist`, exactly one of which is
present once the copy completes. `CardTable` gains `position`, `parent` and
`public_link_url`, all optional and all already served by Basecamp. The copy
request's `template_recording_id` and `destination_parent_id` widen off the
to-do-list-specific id aliases, which changes no signature. The copy request also
gains an optional `destination_project_id`: name the destination project and
Basecamp resolves the container from the template's kind, so a caller needs to
know nothing about docks or to-do sets. Supply that or `destination_parent_id`.

### Card steps: `RepositionCardStep`'s `position` is 1-based, and Go rejects 0

bc3's `card_table_steps.md` said the reposition `position` was "Zero indexed"
until BC3 #12659 corrected it to 1-based (1 = top); the server always counted
from 1 through the same `reposition_to` a to-do uses, so nothing changed on
the wire. The Smithy member doc now says so in every SDK, and Go's
`CardStepsService.Reposition` refuses `position < 1` with a usage error where
it used to refuse only negatives. A caller that sent `0` meaning "first" was
sending a value outside the documented range all along; send `1`.

The same PR is why there is a new `Subtasks` service (`ListSubtasks`,
`GetSubtask`, `CreateSubtask`, `UpdateSubtask`, `CompleteSubtask`,
`UncompleteSubtask`, `RepositionSubtask`, `DeleteSubtask`) and why `Todo`,
`Card` and `Recording` carry `subtasks_count`, `subtasks_completed_count` and
`subtasks_url`. Both are additive: a subtask is the same record as a card
step on the wire, and the `CardSteps` operations keep working at their legacy
card-scoped paths.

### `CardStep` is now `Subtask`; the old name is a deprecated alias

The shape both the `Subtasks` and `CardSteps` services return, and that `Card`
and `Todo` embed under `steps`, is renamed from `CardStep` to `Subtask`,
following bc3's own Step-to-Subtask rename. Nothing changes on the wire (the
`type` is still `"Kanban::Step"`), and no service, method, request type or
route is renamed: `CardStepsService` still speaks the card-scoped `/steps`
routes and now returns `Subtask`.

`CardStep` keeps working as an alias of `Subtask` in every SDK's own language,
so existing code compiles unchanged. The one exception is Java calling the
Kotlin SDK (below). Kotlin and Rust mark the alias with a compiler deprecation
warning, as they do every deprecated site, so a build that promotes warnings
to errors has to switch spellings (or allow that warning) there. Switch to
`Subtask` when convenient; the alias is deprecated and will go in a future
breaking release.

| SDK | new name | old name still works as |
|---|---|---|
| Go | `basecamp.Subtask`, `generated.Subtask` | `type CardStep = Subtask`, with `// Deprecated:` (staticcheck/gopls flag it) |
| TypeScript | `Subtask` | `type CardStep = Subtask`, with `@deprecated` |
| Ruby | `Basecamp::Types::Subtask` | constant `Basecamp::Types::CardStep`, the same class |
| Python | `basecamp.generated.types.Subtask` | `CardStep = Subtask`, the same TypedDict |
| Swift | `Subtask` | `typealias CardStep = Subtask`, deprecated in its doc comment |
| Kotlin | `com.basecamp.sdk.generated.models.Subtask` | `@Deprecated typealias CardStep` (a warning, with `ReplaceWith`) |
| Rust | `models::Subtask` | `#[deprecated] pub type CardStep` (a warning) |

`openapi.json` keeps a `CardStep` component too, as a deprecated `$ref` to
`Subtask`, so a client generated from the spec still resolves the old name.

Three edges the alias cannot cover. Java source cannot see a Kotlin
`typealias`, so a Java caller of the Kotlin SDK that names `CardStep` stops
compiling and must switch to `Subtask`; there is no JVM class called
`CardStep` any more. Kotlin callers are unaffected. In Kotlin and Swift the
alias is source compatibility, not binary: the JVM class and the Swift type
symbol are now `Subtask`, so a library or framework compiled against an
earlier SDK must be rebuilt. And in every SDK, anything that reads the
type's runtime name through the old spelling sees the new one, because the alias is the same
type: Go's `reflect.TypeOf(CardStep{}).Name()`, Ruby's `CardStep.name`,
Python's `CardStep.__name__`, Swift's `String(describing: CardStep.self)`,
Kotlin's `CardStep::class.simpleName` and Rust's
`std::any::type_name::<CardStep>()` all report the `Subtask` name,
module-qualified in Ruby and Rust (`Basecamp::Types::Subtask`,
`basecamp_sdk::generated::types::Subtask`). TypeScript's alias is erased at
compile time, so it has no runtime name to report.

### Go: `Timesheet().Trash` removed — bc3 refuses it for every entry

`TimesheetService.Trash` sent the generic `PUT /recordings/{id}/status/trashed.json`.
Since bc3 #12052, `Timesheet::Entry#trashable?` (and `archivable?`) is `false`,
and `Recordings::StatusController`'s `ensure_trashable` answers **403 for every
timesheet entry**, whoever the caller is. The method could not succeed, so it is
removed rather than deprecated; nothing that works stops working, and the
compiler finds every call.

There is no recoverable removal for a timesheet entry. The one that works is
`Timesheet().Destroy(ctx, entryID)` (`DELETE /timesheet_entries/{id}`), and it
is **permanent**: bc3 marks the entry `deleted`, which never shows in the trash
and is incinerated days later. Do not sed `Trash` into `Destroy` — decide
whether the caller meant to delete for good, and confirm it with the person if
it is acting for one. `Recordings().Trash` and `Recordings().Archive` on a
timesheet entry ID answer the same 403, in every SDK.

The other six SDKs never had a timesheet trash method; only their doc comments
change.

# v0.20.0

### `listLineupMarkers` moves from the Automation service to the Lineup service

`AutomationService` is gone. Its only method, the lineup-marker listing, now hangs
off `LineupService` beside `create`, `update` and `delete`, where the other three
lineup-marker operations already were. The method name does not change — only the
service you reach it through.

| SDK | before | after |
|---|---|---|
| Ruby | `account.automation.list_lineup_markers` | `account.lineup.list_lineup_markers` |
| Python | `account.automation.list_lineup_markers()` | `account.lineup.list_lineup_markers()` |
| TypeScript | `client.automation.listLineupMarkers()` | `client.lineup.listLineupMarkers()` |
| Kotlin | `account.automation.listLineupMarkers()` | `account.lineup.listLineupMarkers()` |
| Swift | `account.automation.listLineupMarkers()` | `account.lineup.listLineupMarkers()` |
| Rust | `account.automation().list_lineup_markers()` | `account.lineup().list_lineup_markers()` |
| Go | `account.Lineup().ListMarkers(...)` | unchanged |

TypeScript also re-exports the `LineupMarker` type from `lineup.js` rather than
`automation.js`; the type itself is unchanged. `AutomationService` is no longer
exported by any SDK.

**Loud, not silent.** Every one of these is a compile error, an `AttributeError`,
or a `NoMethodError` on the first call — there is no version of this that silently
returns the wrong thing. Go is unaffected: it never had an `Automation()` accessor
and has always exposed this operation on `LineupService`.

**Why.** The `Automation` tag was a catch-all over seven unrelated surfaces, and
splitting it into real domains is what the rest of that change does. `AutomationService`
existed only because this one operation fell through the tag's split table while its
three siblings were routed out of it; the tag it was named after no longer exists.

### The `Automation` tag is gone, and two public fields carry it

Splitting that catch-all retags 37 operations into `Templates`, `Webhooks`, `Dock`,
`Lineup`, `Search` and `Checkins`. Two public surfaces restate an operation's tag
verbatim, so both change value for those 37 — **silently, with no compile error.**

*Go's URL router.* `Router.Match(url).Resource` is the route table's resource field,
which is the tag. A URL under `/templates/`, `/webhooks/`, `/dock/tools/`,
`/recordings/{toolId}/position`, `/lineup/markers`, `/search`, `/searches/metadata`,
`/questionnaires/`, `/questions/` or `/question_answers/` used to classify as
`"Automation"` and now classifies as its own domain. A `switch m.Resource` or
`if m.Resource == "Automation"` compiles and stops matching. Match the new label, or
switch on `m.Operation`, which did not change.

*The embedded catalog.* `catalog.Operation.Tag` and the keys of `Catalog.ByTag()`
move the same way for the same 37 operations. A consumer that groups by tag — which
is what the catalog is for — gets six groups where it got one, which is the point of
the change; a consumer that hard-codes `"Automation"` gets nothing.

Nothing else reads the tag. Service names, method names, signatures, URLs and
operation ids are unchanged for all 37; only `ListLineupMarkers` moves service, above.

### Go: the event feed's poll lanes refuse a malformed response instead of typing it

`EventFeedService.PollEvents` and `PollInbox` now decide each response against the
shape the contract declares. A body that does not carry it is returned as the SDK's
malformed-response error — `Code: api_error`, non-retryable, and **statusless** —
rather than as the typed recovery value or the canonical status error. Only Go is
affected: the other SDKs surface the canonical error for these bodies and type
nothing.

This is the fix for a defect, not a tightening for its own sake. A 409 whose digests
were `"x"` used to arrive as `*FeedFilterMismatchError`, which tells a consumer to
discard its held position and re-enter; a 400 carrying a `reason` nobody defined fell
through to the message classifier that is only valid when `reason` is ABSENT, where
`Unrecognized position` bought the same reset. Both are now refused before the value
reaches a caller.

**What changes, all of it silent.**

| Response | before | after |
|---|---|---|
| 409 without two bare 16-lowercase-hex `srv2` digests | `*FeedFilterMismatchError`, or a canonical `*Error` with `HTTPStatus: 409` | malformed, `HTTPStatus: 0` |
| 400 whose `reason` is present and not `invalid_position` / `invalid_filter` | `*FeedRequestError` with that `Reason` | malformed, `HTTPStatus: 0` |
| 400 / 409 / 410 missing a required member, or whose body is not a JSON object | canonical `*Error` with its status | malformed, `HTTPStatus: 0` |
| 200 whose envelope lacks `position` or its rows, or that does not decode | an empty position, or the JSON decoder's own error | malformed |
| any decoded string — cursors, a 410 `resume`, a row's `kind`/`action`/`event_type`, the inbox's `reason`, or a member name at any depth — carrying U+FFFD | returned as substituted | malformed |

*Silent, all of it.* Nothing here is a compile error. A caller that switches on
`err.(*basecamp.Error).HTTPStatus`, or on `errors.As(err, &mismatch)`, simply stops
matching for these bodies — which is the point, since matching was what drove the
position reset. Handle the refusal as a terminal condition and report it; the
canonical error rides as `Cause` if you need the status for a log line, and the
response's request id and `Retry-After` are carried on the refusal itself.

**What has NOT changed.** A 400 with no `reason` at all — including an explicit
`null`, since the member is optional — is still `*FeedRequestError` with an empty
`Reason`, the documented undifferentiated case. A member the contract does not declare
is still ignored: a response that grows a member is not malformed. Statuses with no
typed body are untouched — a 500 behind an HTML error page is still a retryable 500.

The `eventfeed` connector needs no change: a refusal maps to `PollUnrecoverable`, which
is terminal and leaves the held position alone, where the values it used to be handed
drove a reset.

# v0.19.0

### Rust changes the exit code for `bucket_mismatch`, Swift's classification accessors stop being optional

A recording pointer that names a bucket the recording is not in is reported as
`bucket_mismatch` in every SDK. Rust classified that verdict as `not_found`
(exit 2) where Python, Ruby, Kotlin and TypeScript classified it as `usage`
(exit 1), and Go and Swift classified it as nothing. It is now `usage`
everywhere.

| SDK | before | after |
|---|---|---|
| Rust | `not_found` — exit 2 | `usage` — exit 1 |
| Python, Ruby, Kotlin, TypeScript | `usage` — exit 1 | unchanged |
| Go, Swift | classified as nothing | `usage` — exit 1 |

**Three breaks, two of them silent.**

*Rust, silent.* `RecordingSummaryError::code()` and the `Error` built from it
change from `ErrorCode::NotFound` to `ErrorCode::Usage`, and the CLI exit status
from 2 to 1. A `match` on `ErrorCode::NotFound`, or a script testing `$? -eq 2`,
stops matching — with a clean build. Match the verdict instead:
`RecordingSummaryError::of(&err)` and the `BucketMismatch` variant, which did
not change.

*Go, silent.* `basecamp.RecordingSummaryCode(err)` now returns `("usage", true)`
for `ErrBucketMismatch` where it returned `("", false)`. A caller shaped like
`if code, ok := RecordingSummaryCode(err); ok { os.Exit(ExitCodeFor(code)) }`
used to fall through to its own handling for this verdict and now exits 1. If
you had your own answer for it, that answer is now unreachable.

*Swift, loud.* `RecordingSummaryError.canonicalCode` becomes `String` from
`String?`, and `.exitCode` becomes `Int` from `Int?`. `if let code =
err.canonicalCode` no longer compiles, and `err.canonicalCode ?? "x"` /
`err.exitCode ?? 7` become warnings. Drop the unwrap: every verdict is now
classified, and the switch is total, so a verdict added later has to be
classified or the build fails. That is the point of the change.

**Retryability did not change** for any verdict in any SDK.

### Four SDKs change the exit code for `campfire_discovery_incomplete`, and the change is silent

A chat line whose Campfire discovery could not be carried to a conclusion is
reported as `campfire_discovery_incomplete` in every SDK. The coarse SPEC §6
code that verdict is classified under — and therefore the CLI exit status — was
decided independently by each port, and they did not agree. It is now `usage`
(exit 1) everywhere.

| SDK | before | after |
|---|---|---|
| Python, Ruby, Rust, TypeScript | `api_error` — exit 7 | `usage` — exit 1 |
| Kotlin | `usage` — exit 1 | unchanged |
| Go, Swift | classified as nothing | `usage` — exit 1, through a new accessor |

**Wrong behaviour you get if you ignore it, and it is silent in all four.**
Nothing stops compiling and nothing starts throwing. A script that branches on
the CLI's exit status — `if [ $? -eq 7 ]`, a retry wrapper that treats 7 as a
server fault worth trying again — stops matching on Python, Ruby, Rust and
TypeScript, and starts matching wherever it tested for 1. Code that switches on
the error's `code` field (`err.code == "api_error"`, `ErrorCode::ApiError`,
`error.code === "api_error"`) takes the same change with a clean build.

**What to react to.** Branch on the IDENTITY, not the coarse code: the exception
class in Python and Ruby (`CampfireDiscoveryIncompleteError`), `kind` in
TypeScript, `reason` in Kotlin, `RecordingSummaryError::of(&err)` in Rust,
`errors.Is(err, basecamp.ErrCampfireDiscoveryIncomplete)` in Go, and the enum
case in Swift. Those did not change and will not: the coarse code is derived
from them, and the whole point of this change is that the derivation is now the
same in all seven.

**Retryability did not change.** It was `false` in every SDK that carries the
field before this change and is `false` after. Only the code moved.

Go and Swift still keep the verdict out of their error taxonomies — the sentinel
and the enum are what you match — and gained a read-only classification beside
it, `basecamp.RecordingSummaryCode(err)` and
`RecordingSummaryError.canonicalCode`, so a CLI built on either picks the same
exit status as every other SDK instead of inventing one. In Go, **read the
second return value**: `code, _ := RecordingSummaryCode(err)` yields `""` for
anything unclassified, and `ExitCodeFor("")` is 7.

### Go: `Event` and `WebhookEvent` gain `PerformedBy` (#898)

**The compile error, if you get one:** an unkeyed composite literal of
`basecamp.Event` or `basecamp.WebhookEvent` no longer compiles — each struct
gained an exported `PerformedBy` field (the agent that carried out a delegated
action; nil for a direct one), inserted after `Creator`, so the old value count
is now too short. Same class of break as `Error.RetryAfter` (#795) and
`Error.FieldErrors` (#541), and the remedy is the same, and permanent: use keyed
fields.

```go
// before
e := basecamp.Event{id, recordingID, "created", 0, "", nil, createdAt, &creator}
// after — and it will not break again
e := basecamp.Event{ID: id, RecordingID: recordingID, Action: "created", CreatedAt: createdAt, Creator: &creator}
```

`apidiff` reports the fields as compatible, and it is right about what it
measures: they are additive to the exported API surface. Unkeyed literals are a
source-compatibility hazard the tool does not model, which is why this note
exists. Keyed literals, and every decode path, are unaffected; the field is
`nil`/absent unless BC3 sent `performed_by`.

**Swift: a Smithy document now renders as `JSONValue?`, not `String?`.** The
generator mapped an untyped document member to `String?`, which cannot decode
the object BC3 sends; `WebhookEvent.details` (and the new `FeedEvent.details`)
are `JSONValue?` now, and `JSONValue` gained `Encodable`. A caller that typed
`event.details` as `String?` needs `if case .object(let details)? = event.details`.
Numbers in a `JSONValue` are `Double`.

**Kotlin has the same hazard in a different spelling.** The generated `Event`
and `WebhookEvent` data classes gain `performedBy: Person? = null` inserted
before `boostsCount`/`boostsUrl` and before `copy` respectively, so a positional
constructor call with values in the old order, and a positional destructuring
(`val (id, recordingId, …) = event`) that reaches past `creator`, shift by one
component. Use named arguments and property access; the decoders are unaffected.

**TypeScript and Python: `Person`'s `email_address`, `title`, `bio`, `tagline`
and `location` are typed nullable.** BC3's person partial always writes the five
keys and writes `null` when there is no value — routinely so for an `Agent`
performer, whose `email_address` and `title` are null — so the generated types
now say `string | null` / `str | None` where they said `string` / `str`. Code
that narrowed on `!== undefined` alone needs `!= null`; Go, Kotlin, Swift and
Rust already rendered these as optional-nullable and are unchanged.

The same change adds the account event feed's wire layer (`PollEvents`,
`PollInbox`, `CreateStreamTicket` on the `EventFeed` tag, service `eventFeed`)
to every SDK. Those are new operations and new generated interface methods —
additive for every caller, breaking only for Go code that implements the
generated `ClientInterface` / `ClientWithResponsesInterface` itself, which the
generated client is the only intended implementer of.

### Event feed: the poll lanes' error shapes settled before their first release (#912)

Labelled breaking, and **nothing to migrate**: the `EventFeed` operations reach
a tagged release for the first time in this one. `PollEvents`' 410 is now its
own type carrying the epoch to re-enter at, distinct from `PollInbox`'s, which
re-enters at `since=0`; the 400 gained a dedicated type with an optional
`reason` naming which remedy applies. Those replaced shapes existed only on
`main`, never in v0.18.0 or earlier, so no released code can be holding them.

The note is here because the release notes are generated from labels: #912 will
appear under ⚠️ Breaking Changes, and a reader who goes looking for what to do
about it should find this rather than nothing.

### Python: a malformed list body is now an `ApiError`, and two of those changes are silent

A list response the SDK could not read used to leave the Python SDK in one of
four ways, none of them the SDK's own: a body of JSON `null` crashed with a bare
`TypeError` (or `AttributeError`, on the envelope-shaped read), `0` and `false`
crashed the same way, a truncated body escaped as `json.JSONDecodeError`, and a
wrong-typed body was **silently accepted and turned into fabricated rows**. All
of them now answer in the SDK's taxonomy: a statusless, non-retryable `ApiError`
— except a null body at a bare-array site, which is an empty listing.

This reaches **every list operation in the SDK**, sync and async. Every cell of
both tables below is generated, not typed: `python/scripts/measure_list_body_migration.py`
builds a scratch copy of the package for each of two revisions and drives every
body shape through a real operation against both. Re-run it rather than editing
the tables:

    python scripts/measure_list_body_migration.py --base d57bcf1d --head HEAD
    python scripts/measure_list_body_migration.py --base d57bcf1d --head HEAD --check

`d57bcf1d` is `main` before this change. Only the base is pinned — a document
cannot name the SHA of the commit that contains it — and neither column reads a
working tree, so the measurement is reproducible by anyone with that one SHA.
The second form verifies that every number below still matches the behaviour
rather than printing, so this section cannot drift from the code without failing.

The tables merge the two bare-array families where they agree and gloss some
cells in prose; the script emits the measurements, not the prose. `--check` is
what binds the two.

**The 60 paginated list operations** and **the 9 unpaginated ones** take the same
change. Measured on `bookmarks.list_my_bookmarks` and `folders.list_folders`
respectively; both columns are identical for the two, and for their async twins:

| body | before | after |
|---|---|---|
| `null` | `TypeError` | `[]` — an empty listing |
| `{}` | `[]` | `ApiError` |
| `{"id": 1}` | `['id']` — the object's **keys** as items | `ApiError` |
| `"abc"` | `['a', 'b', 'c']` — the string's **characters** as items | `ApiError` |
| `0` / `false` | `TypeError` | `ApiError` |
| `[{"id": 1` (truncated) | paginated: `ApiError`; unpaginated: `json.JSONDecodeError` | `ApiError`, decoder in `.cause` |

**Wrong behaviour you get if you ignore it.** Three of these are loud — an
exception where you had none. Two are not:

- **`except ValueError:` stops catching, on the 9 unpaginated operations.**
  `json.JSONDecodeError` subclasses `ValueError`; `ApiError` does not. A handler
  that absorbed a truncated body now lets it through, and nothing at the call
  site announces that. Catch `basecamp.errors.ApiError`, or `BasecampError` for
  every SDK refusal. (The paginated operations already raised `ApiError` here, so
  this row is theirs alone.)
- **`except TypeError:` around a null body now sees a success.** Where you used
  to get a crash you get `[]`, indistinguishable from a genuinely empty
  collection. That is the fix this change exists for, but if you were catching
  the crash to detect a bad response, that detection is gone.

And the rows that *used to succeed* are worth reading as more than a withdrawn
capability: `['id']` and `['a', 'b', 'c']` were wrong answers presented as
successes. If you were consuming them, the new refusal is telling you something
your code was previously acting on.

The 9 unpaginated operations, sync and async: `automation.list_lineup_markers`
(the accessor as it stood at v0.19.0; it is `lineup.list_lineup_markers` from the
Unreleased section above onward),
`everything.get_everything_overdue_cards`,
`everything.get_everything_overdue_todos`, `folders.list_folders`,
`my_assignments.get_my_completed_assignments`,
`my_assignments.get_my_due_assignments`, `people.list_assignable`,
`projects.list_recent_projects`, `timesheets.report`. The 60 paginated ones are
every other `list`/`get`-shaped collection read.

**The wrapped read, `reports.person_progress`, is stricter and differs from the
rule above.** Per SPEC §6 its `events` member is required, so at that one
operation a **null body is an `ApiError`, not an empty listing** — the
null-is-empty rule stops at the envelope's door. Before and after:

| body | before | after |
|---|---|---|
| `null` | `AttributeError` | `ApiError` |
| `{"person": …}`, `events` absent | `[]` | `ApiError` |
| `{"events": null, "person": …}` | `TypeError` | `ApiError` |
| `{"events": "abc", "person": …}` | `['a', 'b', 'c']` | `ApiError` |
| `{"events": {"a": 1}, "person": …}` | `['a']` | `ApiError` |
| `"abc"` or `[]` (body not an object) | `AttributeError` | `ApiError` |

### Python: three errors accept a `retryable` keyword they used to crash on, and now ignore it (#906)

`RateLimitError`, `NetworkError` and `LimitExceededError` each forwarded
`**kwargs` to the base constructor *alongside* a fixed `retryable=`, so passing
the keyword raised a bare `TypeError: got multiple values for keyword argument
'retryable'` — an error from outside the SDK's own taxonomy, on a call the
`**kwargs: Any` signature and mypy both reported as legal. They now accept it.

| call | before | after |
|---|---|---|
| `RateLimitError(retryable=False)` | `TypeError` | `.retryable` is `True` |
| `NetworkError(retryable=False)` | `TypeError` | `.retryable` is `True` |
| `LimitExceededError(retryable=True)` | `TypeError` | `.retryable` is `False` |
| `ApiError(retryable=…)` | honoured | honoured, unchanged |

The keyword is **accepted and discarded**: these three classes fix their own
retryability and the class wins, the same call `CampfireDiscoveryIncompleteError`,
`CampfireIndexLoadAbortedError` and `DeviceFlowError` already make. A 429 and a
transport failure are retryable; a 507 never is, because no amount of backoff
frees storage. `ApiError` still honours the caller, and is not an exception to
that rule but the other half of it — it fixes no retryability (500 is retryable,
418 is not), so there is nothing for a caller's value to contradict.

**Wrong behaviour you get if you ignore it:** none for working code — every one
of these calls raised 100% of the time, on every input, so nothing that ran
before behaves differently now, and no value this SDK produces has moved. This
section exists for the one thing that is *silent*: code written against the
crash. If you were passing `retryable=` to one of the three — in a test that
asserted the `TypeError`, or in a call you had never actually reached — you now
get an object back whose `.retryable` is the class's answer rather than yours,
with no signal that your argument was dropped. Read `.retryable` back after
constructing rather than assuming the value you passed. Reaching for `ApiError`
instead is not the remedy: it changes the error's identity, taking `code` from
`rate_limit`/`network`/`limit_exceeded` to `api_error` and `exit_code` from
5/6/10 to 7. (`retry_after` still reaches `ApiError` through `**kwargs` and is
carried. What it loses is specific to `RateLimitError`, which declares
`retry_after` as a real parameter: on `ApiError` it is an undeclared passenger,
so nothing type-checks it. `NetworkError` and `LimitExceededError` never
declared it either.)

### Rust: new SDK

A seventh SDK, not a breaking change for anyone. The `basecamp-sdk` crate on
crates.io (library name `basecamp_sdk`, MSRV 1.88, Tokio async, pre-1.0 semver
with `0.MINOR` for breaking and `0.x.PATCH` for additive) ships the generated
service surface, retry, pagination, hooks, structured errors, OAuth, and
webhook verification; ETag caching and the §23 Event Feed connector are
follow-ups. See [`rust/basecamp-sdk/README.md`](rust/basecamp-sdk/README.md).

### Swift: `BasecampError.api` gains a sixth associated value (#775)

`.api(message:httpStatus:hint:requestId:decodeFailure:)` is now
`.api(message:httpStatus:hint:requestId:decodeFailure:retryAfterSeconds:)`, carrying
the response's parsed `Retry-After` at every `api_error` status so an exhausted 503
reports the wait the origin named (SPEC §6). Every `case .api(...)` pattern needs one
more `_`, and every constructor call one more argument (`retryAfterSeconds: nil` where
no response is involved). Read it through the new `retryAfterSeconds` property, which
also covers `.rateLimit`, rather than by matching the case. Swift also drops the
86,400-second clamp on a server-directed sleep: the parser now saturates at
`BasecampError.maxRetryAfterSeconds` (2,147,483,647), so a `Retry-After` between a day
and that ceiling is waited in full — cancel the `Task` to abandon it.

### All SDKs: `Retry-After` parsing converges on SPEC §6's table (#799)

A signed value (`+5`) is malformed and falls through to the local backoff in every
SDK (Ruby, Python, Kotlin and Swift used to honour it as 5). A value above
2,147,483,647 seconds saturates there instead of being refused (TypeScript, Kotlin,
Swift) or raising on the retry path (Python's `OverflowError`, Ruby's `RangeError`).
Kotlin's `BasecampException` gains a base-class `retryAfterSeconds`, populated on
`Api` and `RateLimit`. `Api`'s six-argument constructor is unchanged; a second
overload takes `retryAfterSeconds: Int?` as a required seventh parameter (name it
from Kotlin). Every existing call compiles unchanged, in Kotlin and Java. What
does not: an untyped constructor reference — `::Api`, `BasecampException::Api` —
which used to resolve to the sole public constructor and is now ambiguous between
the two; give it an expected function type, or wrap the call in a lambda.

### Gauges: `UpdateGaugeNeedle` requires its payload, `GaugeNeedle` gains a required `comment_count`, and Go's `Gauge.PreviousNeedlePosition` is a pointer (#731)

Five drifts between the gauges spec and what bc3 serves, in one PR. Three
are source-breaking.

- **`gauge_needle`, and its `description`, are required on
  `UpdateGaugeNeedle`.** bc3's `needle_params` opens with
  `params.require(:gauge_needle)`, which rejects a missing wrapper and an
  empty one alike, and `description` is the only member the update accepts —
  so a body without either was always a 400, never a no-op; the spec just
  let you send one. What changes per SDK:
  - TypeScript: `updateGaugeNeedle(id, { gaugeNeedle: { description } })`
    types both members required, and a missing `gaugeNeedle` is refused
    before the wire as a `validation` error.
  - Python and Ruby: `update_gauge_needle(needle_id=, gauge_needle=)` /
    `update_gauge_needle(needle_id:, gauge_needle:)` drop the `None` / `nil`
    default, so an **omitted** argument is a signature error. An explicit
    `None` / `nil` is still compacted off the body and gets the server's 400,
    as before; the dict-shaped SDKs do no runtime validation of the payload.
  - Kotlin: `UpdateGaugeNeedleBody(gaugeNeedle)` takes a non-null
    `JsonObject`.
  - Swift: `UpdateGaugeNeedleRequest(gaugeNeedle:)` takes a non-optional
    `GaugeNeedleUpdatePayload`, whose initializer is now
    `init(description:)` with no default.
  - Go: `UpdateGaugeNeedleRequest.Description` stays `*string`, but `nil` is
    refused before the request as a usage error; it never left the
    description untouched, it produced the 400.
  - Rust: `UpdateGaugeNeedleRequestContent { gauge_needle }` (re-exported
    from the crate's `types` module) takes a
    `GaugeNeedleUpdatePayload` rather than an `Option`, and its
    `description` is a `String` rather than an `Option<String>`.
- **`GaugeNeedle.comment_count` is required.** bc3 emits the singular key
  unconditionally (distinct from the envelope's plural `comments_count`), so
  the spec models it `@required`: Swift's public `GaugeNeedle` initializer
  gains a required `commentCount:` parameter, TypeScript's and Python's
  model types gain a required member, Go's `GaugeNeedle` gains
  `CommentCount int32`, and Rust's gains `comment_count: i32`. Code that
  constructs these values by hand has to supply it; code that decodes them
  from the wire gets it for free.
- **Go: `Gauge.PreviousNeedlePosition` is `*int32`, not `int32`.** bc3 emits
  the key as JSON `null` for a gauge whose only needle is its first, and the
  value type decoded that to `0` — the same value as a genuine move from
  position 0. `nil` now means "no previous position". Value-receiver methods
  do not help here; dereference after a nil check:

  ```go
  // Before
  moved := g.PreviousNeedlePosition != g.LastNeedlePosition

  // After
  moved := g.PreviousNeedlePosition != nil && *g.PreviousNeedlePosition != g.LastNeedlePosition
  ```

  The OpenAPI member is `nullable: true` now, so TypeScript types it
  `number | null | undefined` and Python's `Gauge` TypedDict types it
  `NotRequired[Optional[int]]` — a key-presence check no longer narrows it to
  `int`, so check for `None` too. Kotlin, Swift and Rust already typed it
  optional.

Not breaking, in the same PR: `ToggleGauge` declares `NotFoundError` for an
unknown project, and the `notify` documentation on `CreateGaugeNeedle`
names the values bc3 actually accepts — `everyone`, `default`, `custom` —
where it used to name a `working_on` that silently notified nobody.

---

# v0.18.0

### Go: `TemplatesService.CreateProject` takes a variadic options argument (#856)

`CreateProject(ctx, templateID, name, description)` gains a trailing
`opts ...*CreateProjectOptions`, the carrier for the new `start_date` on
project construction (`CreateProjectOptions{StartDate: "2026-09-01"}`; empty
is omitted from the wire). Every existing call compiles unchanged. What does
not: code that holds the method as a func value of the old type, or an
interface of your own that names the old signature — both must add the
variadic parameter. The other five SDKs take the project attributes as a
struct or map and gain the optional field with no signature change.

---

# v0.17.0

### All SDKs: project client access and client enablement (#847)

The People service gains `UpdateProjectClientAccess`, `EnableProjectClients`,
and `DisableProjectClients`, the client-side counterparts of
`UpdateProjectAccess`. Go's generated client interfaces (`ClientInterface` and
`ClientWithResponsesInterface`) gain those three operations plus
`UpdateProjectClientAccessWithBody` and the `...WithResponse` forms;
implementations of those interfaces must add the methods.

Two contract traits differ from `UpdateProjectAccess`, and both change what
your error handling sees:

- **The seat-limit 429 is not retried.** `UpdateProjectClientAccess` declares
  `retry_on: [503]` where every other operation declares `[429, 503]`,
  because its 429 (new distinct addresses that would exceed the account's
  user limit) carries no `Retry-After` and re-asking cannot change the
  answer. The error surfaces on the **first** attempt, still as the
  status-mapped rate-limit error (`rate_limit` code, HTTP 429) in every SDK.
  A retry wrapper of your own that treats every rate-limit error as
  transient will loop on this one; key on the operation, not the code.
- **The row-keyed 422 now populates the field-error slot.** An invalid
  `create` row answers `{"errors": [{"email_address": ..., "messages":
  [...]}]}`, which every SDK previously dropped as a bare `Request failed
  (HTTP 422)`. The rows now reach the shared field-error slot — Go
  `Error.FieldErrors`, TypeScript `fieldErrors`, Ruby and Python
  `field_errors`, Kotlin and Swift `fieldErrors` — keyed by each row's
  `email_address`, else its integer `index`, else its position in the list,
  and the composed message reads `not-an-address: Email address must be
  valid`. Code that matched on the old bare message must update, and code
  that assumed the slot's keys are always field names can now see addresses
  and decimal indexes there. Detection is by shape, so any endpoint that
  renders the same row list gets the same treatment.

### Go: the generated `AuthTransport` attaches the credential only to the API origin

`generated.AuthTransport` used to set `Authorization` inside `RoundTrip` on
every hop, so a redirect from the API origin to another host carried the
bearer token with it. It now consults a new `Origin OriginProvider` field on
every round trip and attaches the credential only when the request's scheme
and host match it.

- `WithAuthTransport` wires `Origin` to the client's `Server`, so a later
  `WithBaseURL` is honoured. It also stops replacing a caller-supplied
  `http.Client` wholesale: the client is cloned, its `CheckRedirect`,
  `Timeout`, and `Jar` survive, and one without a `CheckRedirect` gets the
  same strict same-origin `Authorization` strip `pkg/basecamp` already
  installs.
- Direct constructors — `&generated.AuthTransport{TokenProvider: ...,
  Base: ...}` — must set `Origin`, typically
  `generated.StaticOrigin(baseURL)`. A nil `Origin` attaches the credential
  to **no** request.

The hand-written `basecamp.Client` (`pkg/basecamp`) has its own bearer
strategy and same-origin redirect strip and is unchanged.

**Wrong behaviour you get if you ignore it:** a hand-built `AuthTransport`
without `Origin` sends every request unauthenticated and every call fails
with 401 — silently correct-looking construction, uniformly wrong result. A
retry wrapper that re-asks `UpdateProjectClientAccess` on `rate_limit` never
gets a different answer; a 422 handler that string-matched `Request failed
(HTTP 422)` stops matching.

# v0.16.0

### All SDKs: account-wide to-do list template library

The Templates service now reads the account template library, starts an
asynchronous copy into a project, and polls that copy through completion. Go's
generated client interfaces gain `GetTemplateLibrary`,
`CreateTemplateLibraryCopy`, and `GetTemplateLibraryCopy`; implementations of
those interfaces must add the three methods.

A copy that needs to grant destination-project access raises a specialized
validation error carrying the affected people. Existing validation-error
handlers continue to match in Go (`errors.As`), Python, Ruby, and Kotlin.
TypeScript receives `PeopleConfirmationRequiredError`; Swift receives the new
`BasecampError.peopleConfirmationRequired` enum case, so exhaustive Swift
switches must add that case. The error keeps the canonical `validation` code
and HTTP 422 status in every SDK.

### All SDKs: token exchange and refresh no longer follow redirects, and every default lane is timeout-bounded (#813)

The token-exchange/refresh POST carries the highest-value credentials the SDK
ever sends — the authorization code, the client secret, or the refresh token —
and it was the last response-steerable hop that still followed redirects
anywhere (SPEC §16 "Token-Endpoint Transport Policy"; §14 established the
rule on the download's signed hop in #809). Go's `Exchanger` followed up to
ten hops (a 307/308 re-POSTs the form), TypeScript's `exchangeCode`/
`refreshToken` up to twenty, and Go's `AuthManager.Refresh` followed on
whatever client it was handed. Kotlin never actually followed — Ktor only
follows GET/HEAD by default — but threw a 3xx as `BasecampException.Auth`
with the real status lost. Python and Ruby's default lanes never followed.

All five SDKs with an exchange path now refuse uniformly. A 301, 302, 303,
307 or 308 — any other 3xx stays the generic non-2xx failure — surfaces as
the SDK's typed API error carrying that status (`*basecamp.Error` with
`HTTPStatus: 302`, `BasecampException.Api(httpStatus = 302)`, `BasecampError`
with `httpStatus: 302`, `OAuthError`/`OauthError` with `http_status=302`)
with a message saying the redirect is **not followed**, and the `Location` is
never dialled. This applies on injected clients too: your client keeps its
transport and address policy, but never re-enables following. There is no
knob.

Timeouts converged on the same numbers as every other credential POST — 30 s
default, 3600 s ceiling, invalid values normalize to the default:

- **Go**: `doTokenRequest` was unbounded unless the caller's context carried a
  deadline. `Exchange`/`Refresh` now run under a 30 s per-request timeout by
  default; `WithExchangerTimeout` adjusts it. `AuthManager.Refresh` gains no
  timeout (it runs on the operator-configured API client) but now refuses
  redirects like every other credential POST.
- **Kotlin**: the exchange's default client carried no `HttpTimeout`; it now
  bounds each token request at 30 s, on injected clients too (engine re-wrap,
  the device-flow pattern). A 3xx is `Api` with the real status where it was
  `Auth` — update any `catch` that relied on the old taxonomy. The re-wrap
  governs Ktor's client-level redirect plugin, not the engine: an injected
  engine must not have opted into engine-level following (no Ktor engine
  does by default) — the Kotlin counterpart of Ruby's adapter-only rule.
- **TypeScript**: `timeoutMs` was passed to `setTimeout` unclamped, so `NaN`
  or `Infinity` disabled or instant-fired the abort; it now normalizes to
  30 s, and a custom `fetch` that ignores its `AbortSignal` can no longer
  hold the exchange past the deadline. In a browser, where `redirect:
  "manual"` yields an `opaqueredirect` whose status the browser hides, the
  refusal is the same `api_error` with the "not followed" message but **no**
  `httpStatus` — match on the message substring, not the status, if your
  code must run in both runtimes.
- **Ruby**: the `Exchange` constructor's `timeout:` is normalized (ceiling
  3600 s), the default lane moved to the headers-first `Fetcher.stream_http`
  transport, and an injected Faraday client is now vetted for redirect
  middleware and bounded by a wall-clock deadline — a slow-drip body can no
  longer hold the request open. The legacy `OauthTokenProvider` refresh,
  previously unbounded, gets the full 30 s contract and redirect refusal.
  One taxonomy break rides along: an oversized token response from
  `Exchange`, size-checked post hoc before, now trips the streaming cap as
  `Basecamp::Oauth::OauthError` (`api_error`) — a
  `rescue Basecamp::ApiError` that caught it must rescue the OAuth error
  class instead, matching discovery and the device flow.

**Wrong behaviour you get if you ignore it:** a token endpoint behind a
redirecting front — a CDN, an http→https rewrite, a host consolidation — now
fails with the redirect's status instead of silently re-POSTing credentials
to wherever it pointed. The fix is to configure the endpoint URL that
actually answers.

# v0.15.0

### Go: device-flow and token-exchange requests are address-policed by default (#806)

**The compile error, if you get one:** none for direct calls. `NewExchanger`
gained a variadic `...ExchangerOption`, which is source-compatible everywhere
except a function value — `var f func(*http.Client) *oauth.Exchanger =
oauth.NewExchanger` no longer compiles. `apidiff` reports it as incompatible
for that reason.

**The behaviour change:** `PerformDeviceLogin`, `RequestDeviceAuthorization`,
`PollDeviceToken`, and an `Exchanger` built with a nil client used to post on
`http.DefaultClient`. They now post on a client that judges the endpoint's
literal address at dial time against `oauth.DefaultIssuerPolicy()` — the same
policy #804 put on the advertised-issuer metadata fetch — because the
`token_endpoint` and `device_authorization_endpoint` those requests target may
be the ones a discovered issuer's metadata named, and nothing constrains those
to the issuer's origin. An endpoint in loopback, RFC 1918, link-local, CGNAT,
or IANA special-purpose space is refused before any connection opens, with a
non-retryable `*basecamp.Error` (`api_error`) that also matches
`errors.Is(err, surfguard.ErrBlocked)`. In the poll loop the refusal ends the
flow on the first attempt; it is not a timeout and is never backed off.

**Wrong behaviour you get if you ignore it:** a login or exchange against a
hand-configured authorization server on `localhost` or a private address fails
where it used to succeed, and the error names the address policy. Three
remedies, in order of preference:

```go
// Re-admit exactly the space you need. AllowLoopback is the only derivation
// that pierces the IANASpecialUse tables; for RFC 1918 build without them.
oauth.PerformDeviceLogin(ctx, cfg, clientID, display,
    oauth.WithDevicePolicy(oauth.DefaultIssuerPolicy().AllowLoopback()))
oauth.NewExchanger(nil, oauth.WithExchangerPolicy(
    surfguard.Policy{}.AllowAllPorts().Allow(netip.MustParsePrefix("10.4.0.0/16"))))

// Carry the requests on your own client — yours, enforcement included.
oauth.PerformDeviceLogin(ctx, cfg, clientID, display, oauth.WithDeviceHTTPClient(hc))
oauth.NewExchanger(hc)

// Restore the old behaviour outright.
oauth.NewExchanger(http.DefaultClient)
```

**If you already pass your own client, nothing changed for you — including
the protection.** A client handed to `WithDeviceHTTPClient` or `NewExchanger`
is used as given; the policy is not layered on top, because it lives in the
transport's dialer. Compose it in yourself where you can:
`&http.Client{Transport: oauth.DefaultIssuerPolicy().RoundTripper()}`.

### Go: resource-first discovery judges the advertised issuer's address (#804)

**The compile error, if you get one:** none for direct calls. `NewDiscoverer`
gained a variadic `...DiscovererOption` — a stored function value
(`var f func(*http.Client) *oauth.Discoverer = oauth.NewDiscoverer`) no longer
compiles, the same shape as #806's `NewExchanger` above.

**The behaviour change:** `DiscoverFromResource`'s second hop — the metadata
fetch of the issuer a protected-resource document *advertised* — used to ride
the client you gave `NewDiscoverer`. It now rides a shared client built from
`oauth.DefaultIssuerPolicy()` that judges the endpoint's literal address at
dial time: an advertised issuer in loopback, RFC 1918, link-local, CGNAT, or
any IANA special-purpose space is refused before a connection opens, with a
**non-retryable** `ErrInvalidIssuerOrigin` that also matches
`errors.Is(err, surfguard.ErrBlocked)`. The policy applies on both selection
paths, `WithExpectedIssuer` included — deliberately no exemption. Hop 1,
`Discover`, and `DiscoverLaunchpad` are unchanged: your client, loopback
included.

**Wrong behaviour you get if you ignore it:** resource-first discovery against
an authorization server on `localhost` or private space fails where it used to
succeed — and, quieter, your custom TLS roots, instrumented transport, or
proxy no longer carry that one hop (the policy client sets `Proxy: nil` by
construction), so a proxied consumer's discovery hop 2 egresses direct unless
redirected back. Remedies, in order of how much policy they keep — split by
address class, because they do not reach the same space:
`WithIssuerPolicy(oauth.DefaultIssuerPolicy().AllowLoopback())` re-admits
loopback and nothing else; for RFC 1918 or other special-use space, `Allow`
does not pierce the IANA tables — build the policy without them and admit
exactly what you mean,
`WithIssuerPolicy(surfguard.Policy{}.AllowAllPorts().Allow(netip.MustParsePrefix("10.4.0.0/16")))`;
then `WithIssuerHTTPClient(hc)` to supply your own client; then
`WithoutIssuerPolicy()` to opt out entirely.

### All SDKs: the signed download hop no longer follows redirects (#805)

`DownloadURL` (`downloadURL`, `download_url`, `UploadsService.Download` and its
siblings) is two hops: an authenticated GET to the API host, which answers with
a 302 to a presigned storage URL, then an unauthenticated GET of that URL. The
first hop never followed redirects — the SDK reads `Location` itself. The
second hop did, in Go (net/http's default, ten hops), TypeScript (`fetch`'s
default, twenty), Python (`follow_redirects=True`, written out) and Swift (the
redirect-following `Transport` entry point). Kotlin and Ruby never did.

All six now refuse. A redirect — 301, 302, 303, 307 or 308; any other 3xx
is the generic non-2xx failure — from the storage host surfaces as the SDK's API
error carrying that status — `*basecamp.Error` with `HTTPStatus: 302`,
`BasecampError` with `code: "api_error"` and `httpStatus: 302`, `ApiError`
with `http_status=302`, and so on — with a message saying the redirect is
**not followed**, and the `Location` it named is never dialled. SPEC §14
"Hop-2 Redirect Policy" states the rule and the evidence behind it: Basecamp's
storage tier answers presigned GETs from a single endpoint, and two SDKs have
shipped a non-following second hop since the download path existed.

**Wrong behaviour you get if you ignore it:** none against Basecamp. Against
another API host whose storage does redirect — a CDN in front of an object
store, a multi-region bucket answering with a region redirect — downloads that
used to succeed now fail with the redirect's status. There is no knob to re-enable
following; the fix is for that host to return the storage URL it actually
serves from.

### `BasecampError.api` gained a fifth associated value (#750)

**Swift only, and it is a compile error** — the one shape of break you cannot
miss.

```swift
case .api(let message, let status, _, _, _):      // one more `_`
    print("API error (\(status ?? 0)): \(message)")

// …or better, stop matching the case:
if let decodeFailure = error.decodeFailure {
    print("Basecamp sent a body this SDK could not decode: \(decodeFailure)")
}
```

The case is now
`api(message: String, httpStatus: Int?, hint: String?, requestId: String?, decodeFailure: (any Error & Sendable)?)`.
Add one more `_` to every match and `decodeFailure: nil` to every construction —
or better, stop matching the case and read the new `error.decodeFailure`
property, defined on every `BasecampError` (nil for all other shapes), which will
not move again when a case gains a sixth value. A bare `case .api` match, and a
`switch` with a `default`, keep compiling untouched.

**What the slot means.** It is the response decoder's own refusal, and it is set
on exactly two things: the SPEC §6 statusless `api_error` raised for a 2xx body
the model would not decode, and the merge-safe composites' restatement of that
same failure with their escape hatch attached. It is nil everywhere else —
including the *other* statusless `.api`, the pagination same-origin guard, which
is a deliberate refusal and not a bad body. The value is a `DecodingError` for a
typed decode and a `CocoaError` for a body that is not JSON at all, so match the
concrete type if you need to tell those apart.

**Why the break was worth taking.** Swift used to answer "is this a malformed
response body?" by looking for the phrase `"returned a body that does not
decode"` inside the message, through an `@_spi(Conformance)` helper whose own
docstring named the reason: `.api` had no slot to answer it structurally, and
statuslessness alone would also match the pagination guard. That made the
*wording of a sentence* the contract — rewording the message moved the answer,
and a caller composing their own `.api` around the phrase produced one. Kotlin
has answered the same question structurally since #730. The helper, the phrase
constant and the SPI are gone.

**Wrong behaviour you get if you ignore it:** you cannot ignore it — it does not
build. Once it does, nothing else changed: the message still carries the
decoder's account of the failure, and the classification (`api_error`, statusless,
non-retryable) is unchanged.

**Related, non-breaking, in the other five SDKs.** The same question now has the
same structural answer everywhere, and none of it needs anything from you:
Kotlin's `BasecampException.Api.decodeFailure` became a public read-only property
(it was `internal`, invisible to a separate Gradle module); Go's two composite
decode refusals set `Cause`, so `errors.As` reaches `*json.UnmarshalTypeError`
and `*json.SyntaxError` through `Unwrap`; Ruby's paginated-page parse failure
carries the `JSON::ParserError` in `cause`; Python's `BasecampError` grew a
`cause` property over `__cause__`, which its refusal sites already set.

**TypeScript has one behaviour change.** A followed pagination page whose body is
not JSON used to escape as a bare `SyntaxError` — no code, no hint,
indistinguishable from a bug in your own code. It is now the same statusless,
non-retryable `api_error` Ruby and Python already raised there, with the
`SyntaxError` in `cause` and the page number in the message. A `catch` for
`SyntaxError` around a paginated call stops matching; a `catch` on
`BasecampError` starts.

### TypeScript: four paginated methods now declare the `ListResult` they already returned (#737)

```typescript
// before
async listGauges(options?: ListGaugesGaugeOptions): Promise<components["schemas"]["ListGaugesResponseContent"]>
// after
async listGauges(options?: ListGaugesGaugeOptions): Promise<ListResult<components["schemas"]["Gauge"]>>
```

`search.search`, `gauges.listGauges`, `gauges.listGaugeNeedles` and
`checkins.reminders` are paginated, and at runtime every one has always
returned the `ListResult` the pagination loop builds — their own JSDoc already
promised `.meta.totalCount`. But the generator resolved element type names
only through the hand-maintained `TYPE_ALIASES` map, and these four entities
(`SearchResult`, `Gauge`, `GaugeNeedle`, `QuestionReminder`) were not in it,
so the declared type fell back to the bare `*ResponseContent` array and
dropped the wrapper. `result.meta.totalCount` was a type error on exactly
these four methods while every sibling allowed it. The fix is the fallback
becoming pagination-aware rather than the map growing four entries, so the
next unaliased paginated entity cannot repeat this.

**Wrong behaviour you get if you ignore it:** none at runtime — the returned
object did not change, only the type telling the truth about it. What can stop
compiling: a test double or wrapper typed to the old declared signature no
longer satisfies the service's, since a bare array is not a `ListResult`.
Reading code only gains: `.meta` is reachable without the `instanceof`
laundering the old signature forced, and `ListResult<T>` extends `Array<T>`,
so existing array-typed reads keep compiling.

### Swift: every generated model now has a `public init` (#735)

**Not a break — 35 models stop being unconstructible.** Swift's implicit
memberwise initializer is `internal`, and the model emitter wrote an explicit
`public init` only for structs with at least one required member. An
all-optional model got none, so no code outside the module could construct
one — which made two operations unusable, in different ways.
`updateGaugeNeedle`'s outer request was constructible — request models get
their `public init` from a second emitter that always wrote one; `gaugeNeedle`
itself is optional and nil-defaulted — but its all-optional
`GaugeNeedleUpdatePayload` was not, so the only
callable shape was `UpdateGaugeNeedleRequest(gaugeNeedle: nil)` — sending the
empty `{}` bc3 rejects with a 400. `updateMyPreferences` could not be called
from outside the module at all: its outer request *requires* a
`PreferencesPayload`, and that payload was unconstructible.

Every generated model now carries the same-shaped `public init` the
required-member models always had — required parameters take no default,
optional ones default to `nil` — and no existing initializer changed its
signature, so there is nothing to migrate. This entry exists because the fix
is consumer-visible where the SDK's own test suite could not see it: every
test file that imports the SDK module imports it `@testable`, which raises
`internal` to visible, so
constructing these models passed in tests against a surface no consumer had.
A plain-`import` consumer target now builds in CI to keep it that way.

### TypeScript and Ruby: the validated `maxPages` cap can no longer be replaced after construction (`1919e77f7`)

Four SDKs already stored the validated pagination cap where nothing can
replace it after construction — Go's unexported options copy, Kotlin's `val`,
Swift's `let`, Python's frozen dataclass. The other two only looked capped:

- **TypeScript**: `maxPages` was `protected readonly`, which is compile-time
  only, so `(svc as any).maxPages = Infinity` replaced the validated cap and
  made the pagination bound unreachable. The cap now lives in a native
  `#private` field read directly by both pagination loops, with a `protected`
  getter preserving the supported subclass read. The escape hatch stops
  working: in strict-mode code the assignment throws a `TypeError` (the
  property is a getter with no setter), and in sloppy mode it is silently
  ignored — `[[Set]]` on an inherited getter-only accessor creates no own
  property.
- **Ruby**: `Config#max_pages` was a bare `attr_accessor`, and the HTTP layer
  reads the config live at every page boundary, so `config.max_pages = -1`
  took effect on the next page fetch. The writer now validates with the same
  predicate `validate!` uses, so an invalid assignment raises `ArgumentError`
  immediately. Assigning a *valid* cap still works — the config deliberately
  stays mutable for the builder-style `from_file` → `load_from_env` flow.

**Wrong behaviour you get if you ignore it:** none, unless you were mutating
the cap through one of those two holes to defeat the bound — pass the value
at construction (`maxPages` in the service options, `max_pages` on the config
before use) instead.

### Ruby: three crash classes on server-supplied URLs became `ApiError` refusals (`2f21c9de7`, `328153020`, `478514642`)

Three bare commits, one class: a malformed or non-dialable server-supplied
URL used to escape as a raw exception from inside `URI`/`Net::HTTP` instead
of being refused. Pagination's `<mailto:>; rel="next"` Link header and a
`Location: mailto:` redirect raised `URI::InvalidComponentError`; a signed
download whose hop-2 target was `mailto:` raised the same thing one frame
later; a hostless `http:foo` redirect `Location` crashed with a raw
`ArgumentError` ("no host component for URI") from `Net::HTTP::Get`. All
three now raise the SDK's `ApiError` with a legible refusal message,
matching the refusals Go and TypeScript already surfaced on their dial
paths. No request is ever made *to the rejected target* — each error fires
before that follow-up is sent, so this was illegibility, not exposure. The
request that returned the offending header has of course already happened,
and still counts in hooks and request tallies.

**Wrong behaviour you get if you ignore it:** none, but a `rescue` for the
raw classes (`URI::InvalidComponentError`, `ArgumentError`) around
pagination or downloads stops seeing them raised from those paths — rescue
`Basecamp::ApiError` instead.

### TypeScript: `Retry-After` parsing is strict, and values it used to honour now back off instead (#564)

**Nothing to change, but a throttled client may now wait differently** — usually
by waiting a sane amount where it previously waited an absurd one.

SPEC §6 says a `Retry-After` is either `delay-seconds` (RFC 9110's `1*DIGIT`) or
an RFC 7231 HTTP-date. TypeScript reached that contract through `parseInt` and
`Date.parse`, both of which are far wider than the grammar, so four classes of
malformed header used to buy a delay. They are now rejected and fall through to
the ordinary exponential backoff:

Two things read this header and they did **not** behave the same before, so the
table splits them: the **retry wait** (both retry loops, which used a bare
`parseInt` with no date branch at all) and the **`error.retryAfter`** value
exposed on a `BasecampError` (which used the compliant parser, `Date.parse`
included). Both now come from one parser.

| header | retry waited | `error.retryAfter` was | both are now |
|---|---|---|---|
| `120junk` | 120 s — `parseInt` reads a prefix | 120 | backoff (~1s) / undefined |
| `2099-01-01` | 2099 s — read as the *number* 2099 | 2099 | backoff / undefined |
| `3000junk` | 3000 s | 3000 | backoff / undefined |
| `Jan 1 2099` | backoff — `parseInt` gave `NaN` | ~2.3 billion s, via `Date.parse` | backoff / undefined |
| `9007199254740993` | ~9.0×10¹⁵ s | same | backoff / undefined |
| a 400-digit value | `Infinity` | `Infinity` | backoff / undefined |

Note that only the last row ever reached `Infinity`: an integer merely past
`Number.MAX_SAFE_INTEGER` stayed finite and was honoured as an absurd but real
wait. And `Jan 1 2099` never bought a long *wait* — the loops could not see
dates at all — though it did report one to any caller reading `error.retryAfter`.

A leading sign and surrounding whitespace are still accepted (`+120` is 120),
because every other SDK's integer parser consumes them.

**A valid but enormous wait is now clamped, not collapsed.** A `Retry-After`
above **2,147,483 seconds (~24.85 days)** — whether spelled as seconds or as a
far-future HTTP-date — is capped at that value. It is the largest delay a
32-bit millisecond timer can serve, and above it `setTimeout` does not wait
longer: it clamps to **1ms**. So a server asking for a month used to get
retried in 2ms; it now gets the longest wait the platform can actually
schedule. `oauth/device.ts` already bounded its own `Retry-After` at the same
number.

**Wrong behaviour you get if you ignore it:** none, but waits move in **both**
directions and it is worth knowing which is which.

*Shorter*, for **rejected** values: a malformed header that used to buy 120 or
3000 seconds now costs the ordinary ~1s backoff.

*Longer*, for **valid** ones: `0` and negatives used to retry instantly and now
back off ~1s, and — the big one — a genuinely oversized `Retry-After` used to
retry after about **1ms** and now waits up to **24.85 days**. That is not a
regression, it is the point: above the 32-bit bound `setTimeout` does not sleep
longer, it clamps to 1ms, so the longest instruction a server could send
collapsed into a tight retry loop against an origin already answering 429 —
precisely the failure SPEC §7's backoff ceiling exists to prevent. If your code
assumed a retry would always come back quickly, that assumption was resting on
the bug.

One clarification, because it changes who is affected: the retry loops never
had a date branch before this PR, so an HTTP-date could not make the SDK
*sleep* for decades. It could only be reported that way through
`BasecampError.retryAfter`, which is metadata — so anything that read that
property and slept on it saw the decades; anything that let the SDK retry saw
backoff.

**If you were relying on the old leniency** — e.g. an internal service emitting
`Retry-After: 30s` or an ISO-8601 timestamp — send `1*DIGIT` seconds or an
IMF-fixdate (`Sun, 06 Nov 1994 08:49:37 GMT`) instead. The obsolete RFC 850 and
asctime date forms are not accepted, matching Ruby and Swift; Go, Python and
Kotlin remain more permissive there, so a date form one of them takes may still
be refused here.

### Kotlin: `Retry-After` now honours the HTTP-date form it used to ignore (#564)

**A behaviour gain, and worth knowing if you compensated for the gap.**

`parseRetryAfter` was `toIntOrNull()` and nothing else, so Kotlin was the one SDK
of six that ignored SPEC §6 step 2 entirely. A `Retry-After` that names an
*instant* rather than a count of seconds — the IMF-fixdate form, shaped like
`Sun, 06 Nov 1994 08:49:37 GMT` — parsed as nothing however far in the future
that instant was, and the client backed off ~1s instead of waiting until it. It
now parses that form and waits `max(0, date - now())` seconds whenever the
instant is still ahead, matching the other five. A date already in the past
still yields no delay, in Kotlin as everywhere else — that is step 2 working,
not the old gap.

This reaches every consumer of the parser at once — the shared HTTP client, the
service base, and both download hops — since they all routed through the one
function already.

**Wrong behaviour you get if you ignore it:** none, but a caller that added its
own `Retry-After` handling to work around the gap will now double-count the
delay: the SDK sleeps the server-directed interval *and* your wrapper sleeps it
again. Drop the workaround. Note the parsed value is also attached to the raised
exception on any status, while only a **429** turns it into the SDK's sleep —
which statuses honour it is divergent across the six SDKs and is tracked
separately in #775.

### Go: typed operations now honour `WithMaxRetries`, and `0` is a legal cap (#718)

Two changes to the same knob, one of them a bug fix you may feel in production.

**`initGeneratedClient` never passed the client's retry settings to the
generated client.** It was constructed with only `WithHTTPClient` and
`WithRequestEditorFn`, so its retry loop ran on
`generated.DefaultRetryConfig{MaxRetries: 3}` regardless of what
`WithMaxRetries(n)` said. Only the raw `Get`/`GetAll` and download paths, which
run the hand-written loop, honoured the setting — so `WithMaxRetries`' doc
comment promised "GET requests" and delivered a subset of them.

**Scope: retry-eligible typed operations only.** `doWithRetry` forces
`maxAttempts` to 1 for a non-idempotent operation *before* consulting the retry
config, and then clamps to the operation's `x-basecamp-retry` ceiling. So
`CreateTodo` and every other non-idempotent POST always made exactly one
attempt and are untouched by this, and the eleven `max: 2` operations were
capped at two rather than three. What was wrong is that eligible operations used
`min(3, op_max)` — the *generated* default — where they should have used
`min(your_cap, op_max)`.

```go
// Before: three attempts on a 503, despite the cap. After: one.
c := basecamp.NewClient(cfg, tp, basecamp.WithMaxRetries(1))
_, err := c.ForAccount("999").Projects().Get(ctx, 12345)
```

**Wrong behaviour you get if you ignore it:** none to fix — this makes the SDK
obey a setting it was already documented to obey. But if you lowered the cap to
fail fast and tuned timeouts around the attempts you were actually getting, your
effective worst-case latency just dropped on those operations, and a caller
relying on the accidental extra attempts to ride out flapping upstreams will now
see the first failure surface sooner. Raise the cap deliberately if you want the
old count.

`BaseDelay` carries over too, **clamped at `MaxBackoffDelay` (30s)** — the
generated loop uses it verbatim for its first sleep and applies `MaxDelay` only
after multiplying, so an unclamped `WithBaseDelay(10*time.Minute)` would have
stalled a typed operation for ten minutes, against SPEC §7's rule that no single
computed backoff exceeds the ceiling. A `BaseDelay` of 0 now reaches typed
operations as 0 rather than being replaced by the generated 1s default.
`MaxDelay` and `Multiplier` keep the generated defaults, `HTTPOptions` having no
counterpart for either.

**`WithMaxRetries(0)` no longer panics.** `NewClient` accepted only `n >= 1`
and panicked `"basecamp: max retries must be at least 1"`. Zero is now legal and
means "no retries — exactly one attempt", which is what the other SDKs with a
numeric cap already did and what SPEC §14's attempt-budget table already
described; the GET and download loops floor the cap at one attempt so a request
is always made. Only a negative cap now panics, with a new message:
`"basecamp: max retries must not be negative"`. Code matching on the old string
(a `recover` that inspects the message, as the conformance runner did) needs
updating; code that simply never passed `0` is unaffected.

### Go: `Error` gained `RetryAfter` mid-struct, and raw GETs now sleep it (#795)

**The compile error, if you get one:** an unkeyed composite literal
`basecamp.Error{code, msg, hint, fieldErrors, status, retryable, reqID, cause}`
no longer compiles — the field is inserted between `Retryable` and `RequestID`,
so the eight-value form is now too short. Same break `FieldErrors` caused in
#541 (below, under Go → Behavioural); the remedy is the same, and permanent:
use keyed fields.

```go
// before
err := &basecamp.Error{basecamp.CodeRateLimit, "Rate limited", "", nil, 429, true, "", nil}
// after — and it will not break again
err := &basecamp.Error{Code: basecamp.CodeRateLimit, Message: "Rate limited", HTTPStatus: 429, Retryable: true}
```

`apidiff` reports this as compatible, and it is right about what it measures:
the field is additive to the *exported API surface*. Unkeyed literals are a
source-compatibility hazard the tool does not model, which is why this note
exists rather than the gate catching it.

**The behaviour change:** `Client.Get`/`GetAll` and the raw escape hatch used to
back off on their own local curve after a 429 even when the server named a
delay, because the loop read that delay off a type nothing in the package ever
constructed. They now sleep the server's `Retry-After` — both wire forms,
delta-seconds and HTTP-date — in place of the backoff, with no jitter and no
ceiling beyond what the host can represent: a value the parser holds but the
host cannot schedule saturates at 2147483647 seconds (~68 years) rather than
wrapping negative, and that figure does not vary by architecture. Every
over-ceiling digit string saturates there, including one too large for the
parser's own `int64` — the earlier two-tier rule (unrepresentable → malformed,
unschedulable → saturate) is gone from every Go parser. #857 later converged
the other five SDKs on the same saturation.

**Two behaviours changed for `DownloadURL` and the rate-limiter hook as well**,
because all three paths share `parseRetryAfter`: an HTTP-date's sub-second
remainder now rounds up instead of truncating, so a date less than a second
away yields a one-second wait where it used to yield "no value" and fall onto
the backoff curve; and a delta-seconds above the schedulable ceiling saturates
instead of wrapping. The wire operations those paths perform are unchanged, and they
already honoured the header on 429 — it is what the header parses to that
moved. Typed service methods run the generated retry loop, which has its own
copy of the parse; its clamping landed with #855 (the defect was #798).

**Wrong behaviour you get if you ignore it:** none, but the wait between
attempts on a throttled account can now be seconds or minutes where it used to
be milliseconds, so a caller that sized a `context` timeout against the old
backoff may now hit it. The wait observes cancellation — the loop selects on
`ctx.Done()` — so cancelling is the escape. If you would rather reschedule the
work yourself, the `*Error` carries `RetryAfter` — but the loop wraps it with
`fmt.Errorf` on exhaustion, even at a cap of one attempt, so a type assertion
on the returned error fails. Extract it with `errors.As`:

```go
var apiErr *basecamp.Error
if errors.As(err, &apiErr) && apiErr.RetryAfter > 0 {
    // reschedule after apiErr.RetryAfter seconds
}
```

### Go: a body that never arrived is no longer stamped as permanently malformed (#773)

**Nothing to change, but two error classifications move** on the paths that
read a response body by hand: `Documents.Get` and the merge-safe `Update`/
`Edit` built on it, and `Schedules.GetEntry` and the carve-out-aware
`UpdateEntry`/`EditEntry` built on that — direct getter calls are in scope,
not just the composites.

Go streams response bodies, so the `io.ReadAll` inside the generated parser is
where a truncated body, a reset connection or an expired deadline actually
surfaces — and these paths rendered every parser failure as the SPEC §6
malformed-body shape: a statusless `*basecamp.Error` with `CodeAPI` and
`Retryable: false`. A transient network failure read as a permanently
malformed body. The body read is now marked at the transport layer, and a
failure there returns the transport's own error verbatim — the way every
other transport failure on these paths already did.

**Wrong behaviour you get if you ignore it:** none, but two things you may
have matched on move. `errors.As(err, &apiErr)` no longer matches a mid-body
network failure on these paths — reach for `net.Error`,
`context.DeadlineExceeded` or `io.ErrUnexpectedEOF`, whichever you actually
mean — and a retry policy keyed on the SDK error's `Retryable` field no
longer sees a hard `false` for a failure that was never the body's fault. A
genuinely malformed body is unchanged: still the statusless `api_error`, with
the JSON error reachable through `Cause`.

### Go: an absent expiry reads as absent, not as an instant (#662)

Two silent behavior changes on `AuthorizationInfo.ExpiresAt` (`FlexTime`), and
neither gives you a compile error:

- **A wire `expires_at: 0` now decodes to the zero time.** Previously it
  decoded to `time.Unix(0, 0)` — a *valid* 1970 date with `IsZero() == false`,
  so "no expiry" read as "expired 56 years ago". No production issuer has ever
  sent `0` (BC3 tokens validate presence; legacy Signal tokens self-default an
  expiry), so this is hardening against the RFC 7591 collision — `0` means
  "never expires" in bc3's own `client_secret_expires_at` — not a live-bug fix.
  Code that deliberately round-tripped `0` through `FlexTime` gets the zero
  time back instead.
- **A zero `FlexTime` marshals as `null`.** Previously it marshaled as the
  fabricated instant `"0001-01-01T00:00:00Z"`, indistinguishable from data the
  server sent. If you re-serialize `AuthorizationInfo` and consume `expires_at`
  downstream, expect `null` where that sentinel used to be.

New, not breaking: `info.Expiry() (time.Time, bool)` is the documented front
door — `ok` is false when the document stated no expiry (absent field, explicit
`null`, or a wire `0` alike; all defensive, per the above — no production
issuer emits any of them). Prefer it over reading `ExpiresAt` directly.

### Go: `TimelineEventData.StartsAt`/`EndsAt` became `*types.FlexibleTime`

The same class as v0.13.0's [four Go pointer entries](#go): the generated
counterpart is `*types.FlexibleTime` (the bounds are required-and-nullable —
`schedule_entry_*` events always carry them, but the value may be `null`), and
the hand-written struct flattened them to value types, fabricating
`0001-01-01T00:00:00Z` for a null bound on re-marshal.

**This compiles unchanged and panics at runtime on the wrong payload.** Go
promotes value-receiver methods through the pointer, so
`ev.Data.StartsAt.IsZero()` still builds — and nil-panics when the API sent
`null`. Nil-check first:

```go
// Before
if !ev.Data.StartsAt.IsZero() { start := ev.Data.StartsAt.Time; ... }

// After
if ev.Data.StartsAt != nil { start := ev.Data.StartsAt.Time; ... }
```

A nil bound re-marshals as `null` (the key stays, matching the wire contract);
a null bound previously decoded to the zero time, so `IsZero()`-based absence
checks translate to nil checks.

### Kotlin: `search.search` returns `ListResult<SearchResult>`, not `ListResult<JsonElement>` (#717)

```kotlin
// before
suspend fun search(q: String, options: SearchOptions? = null): ListResult<JsonElement>
// after
suspend fun search(q: String, options: SearchOptions? = null): ListResult<SearchResult>
```

Kotlin was the last tier where the search projection was untyped, which meant
the special-branch modelling in [#651](#searchresult-lost-five-required-members-and-gained-the-special-branch-keys-651)
enforced nothing here: a `JsonElement` decodes any body whatsoever, so a spec
that lied about the shape could not fail. `SearchResult` and
`SearchResultAttachment` are now generated into
`com.basecamp.sdk.generated.models`.

Every `.jsonObject["…"]` navigation over a search hit stops compiling — the
same break `reports.upcoming` took at v0.13.0, and taken for the same reason.
Read the members instead:

```kotlin
// before
val title = hit.jsonObject["title"]?.jsonPrimitive?.contentOrNull
// after
val title = hit.title
```

**Wrong behaviour you get if you ignore it:** none silently — this is a compile
error at every call site that inspected a hit. The runtime change is the one
worth knowing about: `SearchResult` declares `content` and `description` as
required-and-nullable (no default), so a body omitting either now throws
`MissingFieldException` where the untyped surface accepted it. bc3 cannot
produce such a body — `api/searches/show.json.jbuilder` nil-overwrites both on
every branch, attachment hits included — so this is class B by this document's
rule.

Two member-level traps, both consequences of #651 rather than of the retype:
`id`, `title`, `type`, `url` and `app_url` are **nullable**, because the
file-attachment branch omits all five; and `width`/`height` decode through
`FlexibleIntSerializer`, because bc3 may float-spell them (`1920.0`).

### `Tool.name` and `Tool.enabled` are not on the wire at all; the seven keys that are emitted are now modeled (#650)

A dock tool's projection is the **bare** `recordings/recording` partial —
`app/views/api/docks/tools/show.json.jbuilder` renders it and adds nothing.
That partial emits no `name` and no `enabled`. Sibling dock-tool projections
(`Todoset`, `Questionnaire`) do carry a `name`, but from their own recordable
partial, which tools do not have; the `name`/`enabled` pair the tools docs
describe belongs to the **project dock array**, which the SDK already models
separately and correctly as `DockItem`.

Both were `@required`. In Swift that made `Tool` undecodable: `GetTool`,
`CreateTool` and `UpdateTool` threw `DecodingError.keyNotFound` on **every**
real response. Both are now optional, and the seven keys bc3 does emit are
modeled: `type`, `visible_to_clients`, `inherits_status`, `bookmark_url`,
`subscription_url`, `parent` and `creator`. Derive the member delta from the
spec rather than trusting this prose:

```bash
git show v0.14.0:openapi.json | jq '.components.schemas.Tool | {required, props: (.properties|keys|length)}'
jq '.components.schemas.Tool | {required, props: (.properties|keys|length)}' openapi.json
```

Three of the emitted keys are conditional on the wire — two of the seven new
ones (`subscription_url`, `parent`) plus `position`, which the spec modeled
before this change — and the conditions are not guesses: they are the
partial's own `if`s:

- **`subscription_url`** — only when the recordable is subscribable.
  `Chat::Transcript`, `Todoset` and `Kanban::Board` override
  `Recordable#subscribable?`; `Vault`, `Message::Board`, `Schedule`, `Inbox`
  and `Questionnaire` do not, and get no key.
- **`position`** — only when `recording.positioned?`. A tool disabled in the
  dock is removed from it, not deleted, so `position` is **absent**. That is
  what replaces `enabled: false`, which never existed. Positioning is
  independent of dockedness, though, so the inference runs only in that
  direction: a nested vault is not docked and is still positioned.
- **`parent`** — only when `!recording.docked?`. A docked tool has none, but
  the dock-tool lookup scopes by recordable *type* rather than dock membership,
  so a vault nested inside another vault resolves through
  `GET /dock/tools/:id` and does carry a parent.

| SDK | was | now |
|---|---|---|
| Go `pkg/generated` | `Name string`, `Enabled bool` | `*string`, `*bool` — value use is a compile error; plus `Creator Person`, `Type`, `VisibleToClients`, `InheritsStatus` (value) and `BookmarkUrl`, `SubscriptionUrl`, `Parent` (pointers) |
| Go `pkg/basecamp` | `Name string`, `Enabled bool` on the wrapper | `*string`, `*bool`, **always nil** — value use is a compile error. Deliberately not value-typed with `omitempty`: `""`/`false` would read like a real answer. Wrapper gains the same seven |
| Swift | `let name: String`, `let enabled: Bool` | `var name: String?`, `var enabled: Bool?` — **decoding a real response now succeeds instead of throwing**. New non-optional `creator`, `type`, `visibleToClients`, `inheritsStatus`; the memberwise `init` argument list changed |
| TypeScript | `name: string`, `enabled: boolean` | `name?: string`, `enabled?: boolean` — the read itself still compiles, at type `string \| undefined`; only *using* one where a concrete `string`/`boolean` is required needs a guard or a default. `type`, `visible_to_clients`, `inherits_status`, `creator` are now required |
| Python | `name`/`enabled` required in the `TypedDict` | `NotRequired[...]`; `type`, `visible_to_clients`, `inherits_status`, `creator` required — type-checker-visible only, nothing changes at runtime |
| Ruby | `Types::Tool.required_fields` included `:enabled`, `:name` | returns `[:created_at, :creator, :id, :inherits_status, :title, :type, :updated_at, :visible_to_clients]`; readers for every new key |
| Kotlin | `val name: String`, `val enabled: Boolean` | `String?`/`Boolean?` (defaulted null); new **non-null** `visibleToClients`, `inheritsStatus`, `type`, `creator` |

**Wrong behaviour you get if you ignore it:** in Swift, none — but that is not
the same as no work. Reading a `Tool` gets strictly better (the fix removes a
throw that fired on every call, leaving two optionals you could never read
anyway), while *constructing* one is a compile error until you pass the four
new non-defaulted arguments the memberwise `init` gained: `creator`, `type`,
`visibleToClients`, `inheritsStatus`. Test doubles and fixtures are where that
lands. Everywhere else the trap is `enabled`, and it does not
look the same in each SDK, because the key was never sent at all:

- **Go** reads `false` for every tool, enabled or not — the wrapper's `Enabled`
  is now `*bool` precisely so this reads as nil instead.
- **Ruby** reads `nil` (`Types::Tool#enabled`, and `result["enabled"]` on the
  raw hash).
- **Python** services return the raw response dict, so `result["enabled"]`
  **raises `KeyError`** — it is `result.get("enabled")` that returns `None`.
- **TypeScript** reads `undefined`.

**For a docked tool, use the absence of `position`** — or the project's `dock`
array, which really does carry `enabled` — to tell a disabled tool from an
enabled one.

Kotlin's four new non-null members are class B by this document's rule: a
response omitting one fails to deserialize. It needs a payload bc3 cannot
produce — the partial emits all four unconditionally, and the five sibling
dock-tool projections have modeled them `@required` all along — but a
hand-written test stub that predates this change will hit it, which is the
realistic way to meet it.

### Kotlin and Swift: a malformed 2xx body raises an SDK error, not the decoder's (#604)

**Class B — compiles, then raises a different error type on the wrong payload.**

Both SDKs ran encode → URL build → auth → transport → status check → decode
inside one `try`/`do` per request primitive, with a terminal catch that mapped
nothing. A response that did not decode therefore arrived as the decoder's own
exception — indistinguishable from the auth strategy throwing or the socket
dropping, and invisible to a caller catching the SDK's error type. Only the
decode expression is wrapped now, in **every request primitive** — so every
operation's response decode, not just the §18 composites that already did this by
hand.

| SDK | was | now |
|---|---|---|
| Kotlin | `kotlinx.serialization.SerializationException` (incl. `MissingFieldException`) | `BasecampException.Api` with `httpStatus == null`, `retryable == false`, and the `SerializationException` in `decodeFailure` — the discriminator (#750); mirrored in `cause`, which is explicitly not one |
| Swift | `DecodingError` — and, on the wrapped-list path, a raw `NSError` from `JSONSerialization` for a body that is not JSON at all | `BasecampError.api(message:httpStatus:hint:requestId:decodeFailure:)` with `httpStatus == nil` (so `isRetryable == false`), the underlying error's description interpolated into `message` and the error itself in `decodeFailure` (see above) |
| Go, TypeScript, Ruby, Python | unchanged | unchanged |

**Wrong behaviour you get if you ignore it:** a `catch (e: SerializationException)`
or `catch let error as DecodingError` around an SDK call stops matching. The
statusless `api_error` shape is the one SPEC §6 already defined for a malformed
2xx body, so code that switches on the SDK's own error type needs no change —
and now sees a failure it previously missed entirely.

What did **not** move: an auth-strategy throw, a transport failure and a
*request-body* encoding failure all still surface exactly as before. In Kotlin
that distinction is load-bearing — the request body is serialized inside the
same `try`, and throws the same `SerializationException` type the decoder does.

`BasecampError.api` did gain a slot in the end, and it is a compile break — see
[`BasecampError.api` gained a fifth associated value](#basecamperrorapi-gained-a-fifth-associated-value-750)
above. It ships in this same release, so there is one migration to do, not two.

**`GetPersonProgress` is included (#728).** Every malformed wrapper now raises
the statusless `api_error`. What it raised *before* differs per body and per SDK
far more than a sentence can carry, so here is the whole thing — one row per
body, taken from the tests in `DecodeIsolationTest.kt` and
`DecodeIsolationTests.swift`, each of which was run against the pre-change code
to get the left-hand columns:

| body | Kotlin, before | Swift, before |
|---|---|---|
| `events` absent, `person` valid | `NullPointerException` | **succeeded, `events: []`** |
| `person` absent, `events` valid | `NullPointerException` | raw `DecodingError.keyNotFound` |
| `person` wrong-typed | raw `SerializationException` | raw `DecodingError.typeMismatch` |
| `events` a JSON object | `IllegalArgumentException` | already the `api_error`; the message did not name `events` |
| `events` a scalar | `IllegalArgumentException` | **uncaught `NSInvalidArgumentException`** — not a Swift error, no `catch` reaches it |
| body not a JSON object | `IllegalArgumentException` | raw `DecodingError.typeMismatch` from the wrapper decode |

Two rows are the ones to read closely, because they are not merely a changed
error type. **Swift row 1 is the only silent success in this whole issue:** with
`person` valid and only `events` absent, nothing downstream objected, so the SDK
reported a zero-event read of a response it had not understood. **Swift row 5
was not an error at all but a process abort**, because a scalar is not valid
input to `JSONSerialization.data(withJSONObject:)`.

Two mechanisms produced the rest, and they are worth telling apart. The `person`
decode ran *outside* the boundary — generated code, after the primitive returned
— so nothing could have mapped it, in either SDK. The `events` parse always ran
*inside* it, and Kotlin leaked anyway, because `["events"]!!.jsonArray` throws
`NullPointerException` and `IllegalArgumentException` and the mapping catches
neither, on purpose: catching them would swallow every `!!` and `require()` in
the SDK.

BC3 settles which reading is right:
`app/views/api/users/timelines/show.json.jbuilder` writes `person` and `events`
unconditionally, so an absent one is a malformed body and never an empty result.

**`GetPersonProgressResponseContent.person` and `.events` became required.** The
model now says what the jbuilder does. Kotlin and Swift already enforced it at
runtime; the model is where the other four have to say it, because Go
typed-decodes this envelope but `encoding/json` has no notion of a required
member, and TypeScript, Ruby and Python do not typed-decode it at all.

**Class B, and in more places than construction.** `person?`/`events?` →
`person`/`events` in TypeScript's `schema.d.ts` and in Python's `TypedDict`
(`NotRequired` gone); `Person *Person` → `Person Person` in Go; `var …?` with a
zero-argument `init` → `let` with a two-argument one in Swift. What can stop
compiling, or stop type-checking:

| | breaks on |
|---|---|
| TypeScript | an object literal typed as this schema that omits either key |
| Python | a `TypedDict` literal missing either key, under a type checker |
| Go | `resp.JSON200.Person != nil`, `*resp.JSON200.Person`, or assigning a `*Person` |
| Swift | `GetPersonProgressResponseContent()`, `if let`/`?.` on either member, or assigning after construction (they are `let` now) |
| Ruby | nothing — its generated types carry no per-member optionality |

The SDKs' own `PersonProgress` surfaces are unchanged, Go's included: it still
returns `*Person`.

**Only if you subclass `BaseService` directly:** `requestPaginatedWrapped` no
longer hands back the first page's raw body for you to decode afterwards. It
takes the wrapper decode as a trailing closure and returns whatever that closure
returns, which is what puts the decode inside the mapping above. Generated
services are its only callers in this repo.

### `SearchResult` lost five required members and gained the special-branch keys (#651)

BC3's search projection special-cases four result branches — chat lines,
kanban (card table) lists, file attachments and gauge needles — and the
file-attachment branch writes its own projection with **none of the top-level
`id`/`title`/`type`/`url`/`app_url` keys**. Those five are now optional, and
the branches' keys are modeled: the attachment branch's ten file keys
(`filename` … `app_download_url`), the kanban list's (`subscribers`, `color`,
`cards_count`, `comment_count`, `cards_url`, `on_hold`), the gauge needle's
(`color`, `position`, `comment_count`), the chat line kinds' (`language`,
`image_url`, `sound_url`), the shared envelope's (`subscription_url`,
`position`, `comments_count`/`_url`, `boosts_count`/`_url`), and a typed
`attachments` array. Derive the member delta from the spec rather than
trusting this prose:

```bash
git show v0.14.0:openapi.json | jq '.components.schemas.SearchResult | {required, props: (.properties|keys|length)}'
jq '.components.schemas.SearchResult | {required, props: (.properties|keys|length)}' openapi.json
```

`content` and `description` stay required-and-nullable — the show template
nil-overwrites them on every branch, attachment hits included.

| SDK | was | now |
|---|---|---|
| Go `pkg/generated` | `Id int64`; `Title`, `Type`, `Url`, `AppUrl string` | `*int64` / `*string` — value use is a compile error |
| Go `pkg/basecamp` | value fields on the wrapper | unchanged types, zero-valued on a file-attachment hit; new fields + `SearchResultAttachment` |
| Swift | `let id: Int`; `let title/type/url/appUrl: String` | optionals — non-optional use is a compile error |
| TypeScript | `id: number`, `title/type/url/app_url: string` | `id?: number`, … — compile error under `strictNullChecks` |
| Python | `id`/`title`/`type`/`url`/`app_url` required in the `TypedDict` | `NotRequired[...]` — type-checker-visible only, nothing changes at runtime |
| Ruby | `Types::SearchResult.required_fields` returned all seven | returns `[:content, :description]`; readers for every new key |
| Kotlin | untyped (`JsonElement`) | typed — see [#717 above](#kotlin-searchsearch-returns-listresultsearchresult-not-listresultjsonelement-717), which lands in the same release |

**Wrong behaviour you get if you ignore it:** code that renders search hits by
`id`/`title`/`type` shows a file-attachment hit as a blank row (Go wrapper,
Ruby, Python — nothing raises), or crashes on a nil unwrap (Swift force-unwraps,
Go `pkg/generated` derefs). Recognize a file-attachment hit by the absence of
`type` and the presence of `filename`.

**The `attachments` key was previously documented away as redundant — that was
wrong for chat upload lines.** A chat *upload* line's `attachments` is a bespoke
six-key aggregate (`title`, `url`, `filename`, `content_type`, `byte_size`,
`download_url`) that does **not** match `RichTextAttachment` — no `id`, no
`sgid`, no preview fields. The new `SearchResultAttachment` element type is the
optional-field superset of both wire variants, with only the four keys both
always emit required.

### `MyAssignmentAssignee` / `OutOfOfficePerson`: `name` and `avatar_url` became required (#659)

Both shapes model bc3's `people/_person_minimal.json.jbuilder`, which renders
`id`, `name` and `avatar_url` unconditionally — the same partial
`UpcomingSchedulePerson` already models with all three required. Only `id` was
required here; now all three are.

| SDK | was | now |
|---|---|---|
| Go `pkg/generated` | `Name`, `AvatarUrl *string` | `string` — pointer use (`*a.Name`, nil-checks) is a compile error |
| Go `pkg/basecamp` | own decode structs | unchanged |
| Swift | `var name: String?`, `var avatarUrl: String?` | `let name: String`, `let avatarUrl: String` — optional-chaining and the old memberwise `init(id:avatarUrl:name:)` with defaulted nils are compile errors; decode of a payload missing either key now throws |
| TypeScript | `name?: string`, `avatar_url?: string` | `name: string`, `avatar_url: string` — removes the need for `!`/guards; only breaks code *constructing* the type |
| Python | `NotRequired[str]` | `str` (required in the `TypedDict`) — type-checker-visible only |
| Ruby | `required_fields` returned `[:id]` | returns `[:avatar_url, :id, :name]` |
| Kotlin | untyped (`JsonElement`) | unchanged |

The Swift decode-throw is the only runtime face, and it needs a response bc3
cannot produce (the partial has no conditional keys) — class B by this
document's rule.

# v0.14.0

Breaking in Go and in the shape every SDK decodes from
`GET /uploads/{id}/versions.json`.

**Operation inventory: 249 → 250** — `CreateUploadVersion`. Derive both ends
rather than trusting either number:

```bash
git show v0.13.0:openapi.json | jq '[.paths[]|keys[]]|length'
jq '[.paths[]|keys[]]|length' openapi.json
```

### `ListUploadVersions` returns versions, not uploads (#649)

The endpoint has always returned **events**. The spec declared
`uploads: UploadList` anyway, and **11 of `Upload`'s 14 required members are
absent from every response** — which is why the CLI's versions command and the
MCP server's `list_upload_versions` printed blank fields rather than failing.
The output is now `versions: UploadVersionList`.

| SDK | was | now |
|---|---|---|
| Go | `UploadVersionListResult.Versions []Upload` | `[]UploadVersion` |
| TypeScript | `ListResult<Upload>` | `ListResult<UploadVersion>` |
| Swift | `ListResult<Upload>` | `ListResult<UploadVersion>` |
| Kotlin | `ListResult<Upload>` | `ListResult<UploadVersion>` |
| Ruby / Python | parsed body, unchanged at runtime | fields differ, see below |

The four typed SDKs keep their `ListResult` wrapper, so `.meta.totalCount` and
the pagination surface are untouched; only the element type changes. Member
access moves with it — `version.filename` becomes `version.upload?.filename`,
and the event's own `action`, `createdAt` and `creator` sit alongside.

**In Ruby and Python the compiler will not catch this.** Nothing changes in the
type; what changes is which keys are actually there. Code reading
`version["filename"]` was reading a key the server never sent and getting nil —
it now reads `version["upload"]["filename"]`, and the event's own metadata
(`action`, `created_at`, `creator`) is available where it previously looked like
a partly-empty upload.

A version carries `upload` only when its recordable still resolves; a deleted
file leaves the event behind with no `upload` at all. Check before dereferencing.
`action` is `created`, `active` (the publication) or `blob_changed` (a file
replacement). To list the file's **past** versions, take the entries that carry
an `upload` with `current == false` — not the ones with `action == "blob_changed"`,
which drops the original (it arrives as `created` or `active`) and keeps the
current file. The per-version `download_url` serves **that** version's bytes; the
upload's own always serves the latest.

### Go: `UpdateUploadRequest.Description` became `*string`

Tri-state, following `UpdateGaugeNeedleRequest.Description` (#560): nil leaves
it untouched, `basecamp.Ptr("")` clears it, `basecamp.Ptr(v)` sets it.
Previously a plain `string` behind a zero-value guard, so `""` read as *unset*
and clearing a description through `Update` was unreachable — the divergence
SPEC §5 documented.

```go
// Before — compiled, and silently did nothing to the description.
svc.Update(ctx, id, &UpdateUploadRequest{Description: ""})

// After — clears it.
svc.Update(ctx, id, &UpdateUploadRequest{Description: basecamp.Ptr("")})

// After — leaves it alone.
svc.Update(ctx, id, &UpdateUploadRequest{BaseName: "renamed"})
```

The compiler catches this one: `Description: "text"` no longer type-checks. Wrap
it in `basecamp.Ptr`.

`BaseName` is deliberately still a plain `string` on both this and
`CreateUploadVersionRequest`. `Upload#base_name=` guards on
`new_base_name.present?`, so `""` and absent are the same write server-side —
there is no third state for a pointer to express.

### New: `UploadsService.CreateVersion` and a 507 error code

Not breaking, but the reason for the above. `POST /uploads/{id}/versions.json`
replaces an upload's file in place, keeping the recording's id, URL and
comments, so a published link keeps working — which `CreateUpload` cannot do.

A `507 Insufficient Storage` now maps to the new `limit_exceeded` code (exit
code 10) instead of `api_error`. **If you branch on `api_error` to decide
whether to back off, a limit failure no longer lands in that branch** — which is
the point: it was reported as retryable, and no retry can satisfy a plan limit.

The mapping is by **status**, not by operation, so it reaches every 507 the spec
declares — all eight, across three different limits:

| Operations | Limit | Error shape |
|---|---|---|
| `CreateUpload`, `CreateUploadVersion`, `CreateAttachment`, `CreateCampfireUpload` | file storage | `StorageLimitError` (new) |
| `CreateProject`, `UnarchiveProject` | project count | `ProjectLimitError` (v0.13.0) |
| `CreateWebhook`, `UpdateWebhook` | webhook count | `WebhookLimitError` (pre-existing) |

Only the first row is new surface. The other four operations already returned
507 and already reported it as a retryable `api_error`; they are reclassified
here too, so **webhook and project callers need the same new branch even though
nothing about those endpoints changed**. Derive the list rather than trusting
it:

```bash
jq -r '.paths[]|to_entries[]|select(.value.responses."507")|.value.operationId' openapi.json
```

### The new error code is source-breaking in four SDKs

Adding a member to a closed type breaks exhaustive handling, so this is not
merely behavioural:

| SDK | what changed | how it breaks |
|---|---|---|
| TypeScript | `ErrorCode` union gains `"limit_exceeded"` | a `Record<ErrorCode, T>` map, or a `switch` the compiler checks for exhaustiveness, stops compiling until it has a branch |
| Swift | `BasecampError` gains `case limitExceeded` | a `switch` over the enum without a `default` stops compiling |
| Kotlin | `BasecampException` gains `LimitExceeded` | a `when` over the sealed class used as an expression stops compiling |
| Python | `ErrorCode` (a `StrEnum`) gains `LIMIT_EXCEEDED` | a `match` over it ending in `typing.assert_never` stops type-checking — mypy reports the new member as unhandled |

Python's break needs a type-checker to surface, not an interpreter: the module
imports and runs either way. If your CI runs mypy — this package does — it fails
there rather than at import, which makes it easier to miss in review and no less
of a break.

Go and Ruby take a new constant rather than a new variant, so neither breaks a
build — which is exactly why they need reading for: a `case` or `when` falling
through to a default arm now routes storage and project limits wherever that
default goes.

Add a `limit_exceeded` branch that surfaces the limit to the user and does not
retry. This SDK's own Kotlin test suite hit the compile error, which is what the
exhaustive `when` in `ErrorTest` exists to produce.

---

# v0.13.0

Breaking across all six SDKs — Go, TypeScript, Python, Ruby, Kotlin, Swift.

**Read [Breaks your compiler will not catch](#breaks-your-compiler-will-not-catch)
first.** A large share of this release survives a clean build. Most of that
share gives you no signal at all — the call keeps working against a live server
and does something different. A smaller part compiles and then panics or raises,
but only on a payload of one particular shape — and the shape is not the same
one in every SDK. The four Go entries need a field to be **absent**; Ruby's and
Kotlin's need theirs to be **present**, and both stay quiet when it is nil. A
fixture built for one direction proves nothing about the other, and either way
it passes your tests and fails in production.

| SDK | no signal at all | fails at runtime |
|---|---:|---:|
| [Go](#go) | **12** | **4** |
| [Swift](#swift) | **10** | 0 |
| [TypeScript](#typescript) | 9 | 0 |
| [Python](#python) | 8 | 0 |
| [Ruby](#ruby) | 10 | 1 |
| [Kotlin](#kotlin) | 6 | 1 |

61 breaks the compiler will not catch, across the six: 55 with no signal at all
and 6 that fail at runtime. These are counts at `9a819e44d` — the last commit of
release content, and the baseline every count here was measured against, not the
commit the tag is cut from. v0.13.0 is tagged from `main` after this guide
merges, so the tagged tree contains this file; the counts carry over unchanged
because nothing described here is still in flight.

#637 does **not** add a row to either column, despite landing after the first
draft of this table. It made `Todolist.color` and `.comments_app_url` required —
but neither member existed on `Todolist` at v0.12.0 in any SDK. Both arrived
earlier in this same release with #628, so from a v0.12.0 consumer's position
there is no member that changed from optional to required; there are two new
members that happen to be required from the start. It reshapes the #628 break
rather than adding one, and that is where this guide documents it.

#681 **does** break TypeScript, and it is the one change here measured past
the baseline this document states. It adds nothing to either column — it is
five required-to-optional field relaxations, which `tsc` catches under
`strictNullChecks` — so the 61/55/6 totals below are unmoved. See
[Five `Identity` and `AuthorizedAccount` fields became optional](#five-identity-and-authorizedaccount-fields-became-optional-681).

Every claim below was read out of `git diff v0.12.0..main`, not out of a PR
body.

> **As of `9a819e44d`.** Base `v0.12.0` = `7e2925d25`. Every count in this
> document is a measurement at that commit, not a constant. If you are reading
> this from a later tag, re-run the derivations below — they are cheap, and a
> hand-incremented count is how these go wrong. The release spans 64 merged
> pull requests, 16 of them labelled `breaking`:
>
> ```bash
> # Ask which PRs are IN the range, rather than counting commits in it. Two
> # traps this avoids, both of which produced a wrong number here first:
> #
> #   1. A merge-TIMESTAMP filter is off by one at the boundary. #556's squash
> #      commit IS `7e2925d25`, the commit v0.12.0 tags, and its `mergedAt`
> #      lands a moment after that commit's own timestamp — so
> #      `mergedAt > tag_time` credits this release with a PR that shipped in
> #      the last one.
> #   2. `git log v0.12.0..HEAD | wc -l` counts COMMITS, which equals PRs only
> #      while every commit is a squash merge. The release-prep commit is
> #      pushed directly to main and is not a PR, so that count runs one high
> #      from the moment the version is bumped.
> #
> #   3. Too small a `--limit`. `gh pr list` orders by CREATED, not merged, so
> #      a long-open PR that merged late sits far down the list. At `--limit
> #      300` an old-but-recently-merged PR drops off the end and is silently
> #      uncounted. Ask for more than you need; the filtering is done below.
> #
> # Reachable from origin/main and not from v0.12.0 is the definition; apply it
> # to merge commits of PRs and none of the three traps applies. Read from
> # origin/main rather than HEAD — a stale checkout reported an inventory two
> # operations behind what was actually on main.
> gh pr list --repo basecamp/basecamp-sdk --state merged --limit 1000 \
>   --json mergeCommit --jq '.[].mergeCommit.oid' |
>   while read sha; do
>     git merge-base --is-ancestor "$sha" origin/main 2>/dev/null &&
>     ! git merge-base --is-ancestor "$sha" v0.12.0 2>/dev/null && echo "$sha"
>   done | wc -l
>
> # Same rule for the breaking subset.
> gh pr list --repo basecamp/basecamp-sdk --state merged --label breaking \
>   --limit 1000 --json mergeCommit --jq '.[].mergeCommit.oid' |
>   while read sha; do
>     git merge-base --is-ancestor "$sha" origin/main 2>/dev/null &&
>     ! git merge-base --is-ancestor "$sha" v0.12.0 2>/dev/null && echo "$sha"
>   done | wc -l
> ```
>
> A labelled PR is not the same unit as an entry below: one PR can break four
> SDKs and one SDK can carry two entries from the same PR, which is why the
> per-SDK columns are larger than 16.

## What shipped

**Operation inventory: 238 → 249.** Derive both ends rather than trusting
either number:

```bash
# at the tip
python3 -c "import json;d=json.load(open('openapi.json'));\
print(sum(1 for p,v in d['paths'].items() for m in v if m in ('get','post','put','patch','delete')))"

# at the previous release, without checking it out
git show v0.12.0:openapi.json | python3 -c "import json,sys;d=json.load(sys.stdin);\
print(sum(1 for p,v in d['paths'].items() for m in v if m in ('get','post','put','patch','delete')))"
```

Sixteen operation IDs added, five removed. At the level of *capability* that is
fourteen additions, three removals and two renames:

| | |
|---|---|
| **Added (14)** | Folders — `ListFolders`, `GetFolder`, `CreateFolder`, `UpdateFolder`, `DeleteFolder` (#593); `DestroyTimesheetEntry` (#626); cloud files — `GetCloudFile`, `CreateCloudFile`, `UpdateCloudFile` (#629); Google documents — `GetGoogleDocument`, `CreateGoogleDocument`, `UpdateGoogleDocument` (#629); project status — `ArchiveProject`, `UnarchiveProject` (#679) |
| **Renamed (2)** | `UpdateDocument` → `ReplaceDocument` (#601); `UpdateScheduleEntry` → `ReplaceScheduleEntry` (#632). Same route, same verb, honest name. |
| **Removed (3)** | `GetRecording`, `TrashTodo`, `CreateForwardReply` (#619) |

The Folders operations are worth a second look before you assume the name maps
to the route: they are drawn at `/{accountId}/stacks(.json)`, not `/folders`.

**Eleven operations kept their ID and moved route.** Nine gained a
`/buckets/{bucketId}` prefix (#619); `ListForwards` and
`RepositionTodolistGroup` had their spelling corrected (#586). The inventory
count is unchanged and every caller breaks. See
[Route corrections](#route-corrections).

Three `update` methods stopped being sparse PUTs and became read-modify-write
composites — the largest behavioural change in the release. See
[Merge-safe composites](#merge-safe-composites).

No surviving operation's retry, idempotency or pagination *configuration*
changed. `page` changed meaning; the metadata behind it did not.

**The pagination cap is now validated at construction (#678, #680).** This is
**not** one of the 61, and it adds nothing to any per-SDK column above. Those
count breaks the compiler will not catch: class A is silent, and class B needs a
particular server response before it fails. This is neither. It fails at
construction, deterministically, before any request is made, on a value you
wrote literally, with a named configuration error that says what was wrong. You
find out on the first line, every time, in development.

What newly raises depends on the SDK, because they did not start from the same
place:

| SDK | newly rejected at construction |
|---|---|
| TypeScript | `0`, negatives, `NaN`, `Infinity`, fractional caps, `Number.MAX_VALUE` and anything else `≥ 2 ** 53` |
| Kotlin | `0` and negatives (`IllegalArgumentException` via `require`) |
| Swift | `0` and negatives — `precondition`, which **traps**; `BasecampConfig.init` is public and non-throwing, so it has no way to return an error |
| Python | non-integers such as `float("inf")` and `2.5`, and `True` |
| Go, Ruby | nothing — both already rejected a non-positive cap at v0.12.0 |

Python's `0` and negatives already raised at v0.12.0; only the type check is
new. Go already panicked and Ruby already raised `ArgumentError`, so neither
moves.

The one that will actually bite is **`maxPages: Infinity` in TypeScript**, and
it is why #678 carries the `breaking` label. At v0.12.0 there was no validation
at all, so writing `Infinity` to mean "no cap" *ran* — and did exactly what it
said, following `rel="next"` without a bound. It now throws. If that was your
idiom, pass a real number.

An **absent** cap is unchanged, and that includes an explicit `null`: both
`undefined` and `null` fall through to the default 10,000, in the client factory
and in a directly-constructed service alike. #680 fixed a disagreement between
those two doors that would otherwise have shipped — the factory rejected `null`
where the service defaulted it.

**Coverage was corrected and re-scoped, not completed.** Five of the six routes
tracked as gaps turned out to be phantoms — already modelled at their flat
spelling — and both dock-door creation and schedule-recurrence writes were
deferred. Net coverage moved by one operation. See
[Coverage: corrected and re-scoped](#coverage-corrected-and-re-scoped).

## Before you upgrade — operator checklist

Four items here are invisible to a compiler and to a test suite that mocks the
network. Two of them are production incidents if you skip them.

### 1. Operation allowlists and denylists will start denying — or start passing

The merge-safe composites changed the operation identity your hooks observe. A
gating hook keyed on the old identity **denies the call** after upgrade; a
denylist keyed on it **stops blocking**. Nothing in your build catches this.

Every SDK reports operation identity differently. Use your own row.

**Go** and **Ruby** expose a short verb:

| SDK | v0.12.0 emitted | v0.13.0 emits |
|---|---|---|
| Go | `{Todolists, Update}` | `{Todolists, Get}` then `{Todolists, Replace}` |
| Go | `{Documents, Update}` | `{Documents, Get}` then `{Documents, Replace}` |
| Go | `{Schedules, UpdateEntry}` | `{Schedules, GetEntry}` then `{Schedules, ReplaceEntry}` |
| Ruby | `{todolists, update}` | `{todolists, get}` then `{todolists, replace}` |
| Ruby | `{documents, update}` | `{documents, get}` then `{documents, replace}` |
| Ruby | `{schedules, update_entry}` | `{schedules, get_entry}` then `{schedules, replace_entry}` |

**TypeScript, Python, Kotlin and Swift** put the wire operation ID in the same
field, so their strings differ:

| v0.12.0 emitted | v0.13.0 emits |
|---|---|
| `UpdateTodolistOrGroup` | `GetTodolistOrGroup` then `UpdateTodolistOrGroup` |
| `UpdateDocument` | `GetDocument` then `ReplaceDocument` |
| `UpdateScheduleEntry` | `GetScheduleEntry` then `ReplaceScheduleEntry` |

Two traps in that second table. The todolist pair kept its *names* — the
operation ID `UpdateTodolistOrGroup` did not change — so an allowlist
containing it keeps working for the write and **denies the new read**, which
fails the call just as completely. And `UpdateDocument` / `UpdateScheduleEntry`
no longer exist anywhere: an allowlist entry for either is now dead text.

Three operation IDs were also removed outright and will never match again:
`TrashTodo`, `GetRecording`, `CreateForwardReply`.

**Cards move the opposite way, and an allowlist is not automatically safe.**
[The cards fix](#cards-the-due-date-fix) is in this release: `cards.update` stops
issuing its `GetCard` and collapses to a single `UpdateCard`. Nothing starts being
denied — but if your allowlist names the write and deliberately omits the read,
that omission used to reject `cards.update` at its first request and now does
not. The same applies to a denylist on `GetCard`. Audit for gates that were
stopping a write **by way of** the read it used to make; those stop holding, and
no denial appears in your logs to tell you.

### 2. Request counts and rate-limit budget move

Each merge-safe `update` is now two HTTP requests. `downloadURL`'s first hop
retries up to three times (#563). Recount any per-call budget, request-count
assertion, or single-shot mock.

### 3. Path-keyed infrastructure needs repointing

Eleven operations emit a different URL. Proxy and WAF allowlists, log and APM
dashboards keyed on path, VCR/WebMock/MSW/nock/respx/`URLProtocol` handlers,
and recorded cassettes all match on the old spelling and will not match the new
one. Depending on the tool that is a passthrough, a wrong-fixture pass, or an
unrelated-looking failure.

### 4. `max_retries` of 0 or 1 breaks token refresh (#571)

If you run a **refreshable** token provider with `max_retries` set to 0 or 1,
an expired token on a read now raises an auth error instead of refreshing.
Raise it to at least 2. The default of 3 is unaffected, and a static token
provider is unaffected. Full detail in [Retry and transport](#retry-and-transport).

### 5. Clearing a card's due date is already broken in production

**This one is not caused by upgrading. It is true of the version you are
running right now**, and it is the reason to upgrade rather than a hazard of
doing so.

Every released SDK encodes "clear this card's due date" by **omitting**
`due_on` from the update body. That worked because bc3 built its card update
params as `{ due_on: nil }.merge(card_params)`, so an omitted key erased the
date. bc3 changed that: on the JSON representation an omitted key is now left
**unchanged**. The change deployed before any SDK release could match it.

So today, against production:

- `cards.update(...)` asking to clear a due date is a **silent no-op**. The
  request succeeds, returns 200, and the due date is still there.
- The same call has stopped being destructive in the other direction, which is
  the good half: a sparse update that never mentioned `due_on` used to erase it
  and no longer does.

**v0.13.0 is the release that fixes it.** `cards.update` now encodes a clear as
`"due_on": ""`, which bc3 blank-casts to nil — see
[Cards: the due-date fix](#cards-the-due-date-fix) for the SDK-side shape and
what it costs you in hook events. There is nothing to configure. Until you are on
this release, treat "clear a card due date" as unavailable and verify by reading
the card back.

---

# Breaks your compiler will not catch

Everything in this section survives a clean build. That is the only property
all of it shares, and it is why the section exists: the rest of the guide is
work your toolchain will find for you, and this is not.

Within it there are two classes, and they fail differently enough that mixing
them would be misleading:

**Class A — no signal at all (55).** Running your existing code against a live
Basecamp server, nothing tells you: it does not fail to compile, does not
raise, does not fail to decode, and does not change the shape of what you get
back. The call keeps working and does something different. These are the
dangerous ones, because there is no moment at which you find out.

**Class B — fails at runtime, on the wrong payload (6).** Compiles, then panics
or raises. You do get a signal; you get it late, from a stack trace, and only
sometimes.

**These six are classified for the payload that fails.** That is a real
limitation of the scheme and worth stating rather than hiding: class B is not a
property of the call, it is a property of the call *plus a response*. The same
method, against a response of the other shape, does not break at all — it
behaves exactly as it did at v0.12.0. So "is this class B?" has no answer until
you say which response you mean, and every entry below names its trigger.

That is also why the two classes need **opposite** test fixtures, and why "we
tested it against realistic data" is not evidence:

- **Absent-field triggers** (all four Go entries). A pointer that is nil
  because the server omitted the key. A fixture that populates every field never
  trips these — and against a fully-populated response they are not breaks.
- **Populated-field triggers** (the Ruby entry and the Kotlin one). Ruby's is a
  value that is now a `Time` rather than a `String`, so the failure needs the
  field to be *present*. Kotlin's is narrower still: the field must be present
  **and carry a JSON number or boolean where the model declares a string**. A
  fixture that leaves either nil never trips them — and against an absent field
  the behaviour is unchanged, because both versions did the same thing there.

Class A has no dependency on a *field's* presence — but that is not the same as
"every response", and the distinction matters when you go looking for one. Most
class-A entries do fire on every call of the affected method: the URL
corrections (#586), the `page` selector (#617), the merge-safe composites (#574,
#601, #632), the cards composite collapsing the other way (#647), the
empty-slice marshalling change (#560). Three groups do not, and their
precondition is a property of the *response* or of your *configuration*, not of
a field you can populate:

- **The error-message and validation entries (#541, #549)** need an error status
  to reach the code at all — a 2xx never composes an error message — and the
  field-map half additionally needs the body to be of a particular shape
  (recognition is all-or-nothing; see the Python entry). A suite that only
  exercises happy paths sees none of it.
- **`downloadURL`'s hop-1 retry (#563)** changes nothing until a network error
  or one of `{429, 502, 503, 504}` actually occurs. Against a healthy server it
  is indistinguishable from v0.12.0.
- **Ruby's floored attempt cap (#656)** is reachable only when you have set
  `max_retries` to 0 *and* the GET carries no operation ID. Every other
  configuration is bit-identical to v0.12.0 — see
  [the Ruby entry](#max_retries-0-now-sends-one-request-where-it-sent-none-656)
  before you go auditing.

| SDK | class A | class B |
|---|---:|---:|
| Go | 12 | 4 |
| Swift | 10 | 0 |
| TypeScript | 9 | 0 |
| Python | 8 | 0 |
| Ruby | 10 | 1 |
| Kotlin | 6 | 1 |

**How these are counted**, so the number can be checked against a rule rather
than an impression:

- One entry per distinct change, per SDK, counted in the SDK where it bites.
  A change that is a compile error in one SDK and silent in another appears
  only under the second.
- A change counts as class A if **any ordinary call-site shape** stays silent,
  even when another shape is compile-caught — annotated with which is which.
  Go's `Documents().Update` is the type case: silent for `pkg/basecamp`
  consumers, compile-caught only for direct `pkg/generated` importers.
- Where one change has a second face — a marshalling difference, a reformatted
  string — that face is annotated in place as *class-A residue* and counted
  once, against its parent change, not separately.
- Entries that raise only on a malformed or unusual **server** response are
  class B, not class A.

That rule-first stance is the contract for every number here: a count appears
in this document only with a stated derivation rule.

Neither class is a property of your **test suite**. Several class-A breaks
*will* fail loudly in a suite that pins request paths — a URL correction stops
matching a `WebMock`/`MSW`/`respx` stub, and a strict double raises on the
unregistered request. That is the good case, and it is called out where it
applies. It is not a contradiction: the break is silent in production, and your
mocks are the one thing that might catch it first. A suite that stubs loosely,
or matches on method and host only, catches nothing.

## Hits every SDK

### 1. `page` now selects one page instead of starting a walk (#617)

**Applies to TypeScript, Python, Ruby, Kotlin and Swift. Go changed
differently — [see below](#go-is-the-exception).**

At v0.12.0 in those five, seventeen already-paginated operations treated `page`
as a **starting offset**: the SDK put `page=N` on the first request and then
followed `Link: rel="next"` to the end of the collection. Now a positive `page`
means one request and no link-following, and `meta.truncated` reports whether a
further page existed.

**Wrong behaviour you get:** a job that read `page: 3` and processed
"everything from page 3 onward" now processes one page and reports success. If
that job drives a sync, the sync silently stops covering most of the
collection.

The seventeen: `ListMyBookmarks`, `ListMyDrafts`, `GetBubbleUps`, and the
fourteen auto-paginated `Everything*` readers (completed / no-due-date /
not-now / open / unassigned cards, checkins, comments, files, forwards,
messages, completed / no-due-date / open / unassigned todos).
`GetMyNotifications` also took `page` but never auto-paginated, so its meaning
is unchanged.

Fix: drop `page` entirely to get the old walk (cap it with
`maxItems`/`max_items`), or drive the page loop yourself and stop when
`meta.truncated` is false. Absent, `0` and negative all still walk the
collection.

#### Go is the exception

**Do not apply the fix above to Go.** At v0.12.0 a positive `Page` in Go
already meant *one request* — the wrapper returned before `followPagination`
whenever `Page > 0`. Dropping `Page` in Go does not restore old behaviour; it
converts a bounded, single-request call into a full traversal of the
collection.

What changed for Go is narrower, and splits in two:

- **Where the page number was already honoured** — `Bookmarks().List`,
  `Drafts().List`, the `Everything*` readers — v0.12.0 sent `page=N` and
  returned that page. **Nothing about the request changed.** `Meta.Truncated`
  is now populated where it used to be left false.
- **Where the page number was silently ignored** — the options structs whose
  v0.12.0 doc read *"Page, if non-zero, disables pagination and returns only
  the first page. NOTE: The page number itself is not yet honored due to
  OpenAPI client limitations."* Those built their params without `Page` at
  all, so they sent no `page` and returned **page 1's rows** under any
  positive `Page`. They now send `page=N` and return page N. Fourteen services
  carried that doc at v0.12.0: `cards`, `checkins`, `comments`, `events`,
  `forwards`, `messages`, `people`, `projects`, `recordings`, `schedules`,
  `timeline`, `todolists`, `todos`, `vaults`.

`Gauges().List` and `ListNeedles` are in neither group — they took no options
and no `page` at all at v0.12.0, so gaining both is purely additive.

So Go's break here is **wrong page returned**, not **walk collapsed**. A Go
job that passed `Page: 3` and quietly processed page 1 for months now processes
page 3 — which is what it always asked for, and a different set of rows than it
has been handling. Audit for code that compensated for the old behaviour.

#561 brought `page` to the rest of the list surface (18 → 56 parameter
structs). That half is purely additive.

### 2. Two operations emit a different URL under an unchanged signature (#586)

```
PUT  /{account}/todolists/{groupId}/position.json   →  /{account}/todolists/groups/{groupId}/position.json
GET  /{account}/inboxes/{inboxId}/forwards.json     →  /{account}/inboxes/{inboxId}/inbox_forwards.json
```

Same method name, same arguments, same return type, in all six SDKs. Both old
paths 404'd against bc3, so no working call is being taken away — but a test
double registered on the old path stops matching. Repoint mocks, cassettes,
proxy allowlists and path-keyed dashboards.

The nine #619 bucket-scoping rewrites also change URLs, but they additionally
change the call signature, so you will at least be looking at the code. These
two give you nothing.

### 3. Error message text changed, on more error shapes than you would expect (#541, #549)

400 and 422 responses now fold field detail into the message: `"color: is not a
valid color"`, or `"Invalid record (color: is not a valid color)"` when the body
also carries a top-level message. Fields sort lexicographically, a field's
messages join with `"; "`, fields join with `", "`. A bare unwrapped field map
(`{"content": ["can't be blank"]}`, no `errors` wrapper) is recognised too,
all-or-nothing by shape.

Separately, a top-level `"message"` key is now honoured as a general fallback at
**every** status, not just validation — so not-found, forbidden, auth and
generic API errors can carry different text than before.

**Wrong behaviour you get:** `if (e.message === "…")`, a regex over the message,
or an error-grouping key derived from it silently stops matching. The branch it
guarded stops running, and your error dashboard grows a new bucket.

Fix: branch on the error case or the HTTP status, and read the new structured
field map — `error.FieldErrors` (Go), `error.fieldErrors` (TypeScript, Kotlin,
Swift), `e.field_errors` (Python, Ruby). It is raw and untruncated; the message
is capped at 500 characters.

TypeScript users: this is bigger for you than for the others. At v0.12.0 *every*
error from a generated service call carried the HTTP status text, never the
server's message. See the [TypeScript](#typescript) section.

### 4. `update` on todolists, documents and schedule entries is a read-modify-write (#574, #601, #632)

Same method name, same request shape in most SDKs, same return type. What
changed:

- **Two HTTP requests, not one.**
- **Not atomic.** A concurrent write inside the GET→PUT window is overwritten.
  Last write wins on the whole representation.
- **Omission no longer clears.** Passing nothing for `description`/`content`
  used to erase it, because bc3 rebuilds the recordable from the permitted
  params it receives. Now it is preserved. To clear, pass `""` explicitly, or
  use the new `replace`.
- **Hook operation identity changed** — see the
  [operator checklist](#1-operation-allowlists-and-denylists-will-start-denying--or-start-passing).
- **Malformed read-backs are refused, not written through.** A GET body that is
  not an object, or a writable field that is not the type the spec claims,
  aborts before the PUT with a statusless API error.

## Go — 12 class A, 4 class B

Go carries every *panic*-shaped class-B break in the release; Ruby's and
Kotlin's raise instead. All four Go entries come from #560/#615/#658's
pointerization, and all four share one shape: Go auto-dereferences a pointer
for a field selector and for a value-receiver method call, so the old code
compiles untouched and panics **only when the server omits that field**.

### Class B — panics at runtime, on the wrong payload

1. **Five optional timestamps became `*time.Time` (#615).**
   `hc.UpdatedAt.IsZero()` still compiles and panics on nil. Fields:
   `HillChart.UpdatedAt`, `Notification.ReadAt`, `Notification.UnreadAt`,
   `SearchResult.CreatedAt`, `SearchResult.UpdatedAt`.
   *Class-A residue:* the two `SearchResult` tags also gained `omitempty`, so
   marshalling one now omits the key where it used to emit a fabricated
   `0001-01-01T00:00:00Z`. That half never raises — check persisted output and
   downstream strict decoders.
2. **Five *more* wrapper timestamps became `*time.Time` (#658).** #615's five
   were not the whole set — a second sweep found five that its `omitempty`-keyed
   check could not see. Fields: `QuestionReminder.RemindAt`,
   `ClientApprovalResponse.CreatedAt`, `ClientApprovalResponse.UpdatedAt`,
   `TimelineEvent.CreatedAt`, `WebhookDelivery.CreatedAt`. Identical failure
   shape to entry 1, so **audit ten wrapper fields, not five**.
   *Class-A residue:* all five gained `omitempty`, which none of them carried
   before, so marshalling now omits the key instead of emitting
   `0001-01-01T00:00:00Z`.
3. **~107 optional fields in `pkg/generated` with struct or named types became
   pointers (#560).** `a.Limits.CanUploadFiles` and `t.DueOn.String()` both
   compile and both panic. Of 653 value→pointer flips, 527 scalars and 19
   slices break at compile time; these ~107 do not.
4. **`Question.Schedule.Hour` and `.Minute` can now be nil (#560).** The one
   flip in the release running guaranteed-non-nil → nil, so
   `*q.Schedule.Hour` that was unconditionally safe now panics.
   *Class-A residue:* `WeekInstance`, `WeekInterval` and `MonthInterval` moved
   the other way — nil → non-nil pointer to 0 — so a `!= nil` presence test on
   those now fires where it did not, silently.

### Class A — no signal at all

1. **Nested optional objects switched to pointer presence (#560).** 34 guards
   across 17 files flipped from content-inference to `!= nil`. A
   present-but-empty object that used to yield nil now yields a non-nil struct.
2. **A non-nil empty slice now reaches the wire (#560).** `Types: []string{}`
   used to be a no-op; it now sends `{"types":[]}` and clears the list.
3. **`CardColumns().Move` always sends `position`, including 0 (#560).**
4. **`Page` is a selector (#561, #617)** — see cross-SDK #1, and the
   [Go carve-out](#go-is-the-exception).
5. **`Todolists().Update` is read-modify-write (#574)** — see cross-SDK #4.
6. **400/422 from the raw `Client`/`AccountClient` escape hatch now report
   `CodeValidation`, not `CodeAPI` (#549).**
7. **`pkg/generated` `Parse*Response` went lenient on 4xx/5xx (#541).**
8. **Two URLs changed (#586)** — see cross-SDK #2.
9. **`Documents().Update` is a read-modify-write emitting `ReplaceDocument`
   (#601).** The method signature and `UpdateDocumentRequest` are both
   unchanged, so every `pkg/basecamp` call site compiles untouched and silently
   becomes GET+PUT with preserve-on-omission and two hook events. Only direct
   `pkg/generated` importers get a compile error, from the `UpdateDocument*`
   symbols disappearing.
10. **Validation `Message` text and hint composition changed (#541).**
    `parseErrorBody` now decodes each member independently as `json.RawMessage`,
    so `{"error": {}, "error_description": "…"}` yields the hint where it
    previously yielded nothing. Typed service methods already returned
    `CodeValidation` for 400 and 422, so for most callers the *text* is the only
    thing that moved — and any string match on it is dead.
11. **`Cards().Update` dropped its preservation `GetCard` (#647).** The
    signature and `UpdateCardRequest` are unchanged, so every call site compiles
    untouched; what moves is the request count, the hook sequence and the
    encoding of a clear. See [Cards: the due-date fix](#cards-the-due-date-fix).
12. **`Schedules().CreateEntry` stopped validating `StartsAt`/`EndsAt` as
    RFC3339 (#664).** `CreateScheduleEntryRequest`'s two fields were already
    `string` and still are, so nothing about the call site changes — but the
    local `ErrUsage` guard is gone and the value goes on the wire verbatim. A
    bare date now creates an all-day entry where v0.12.0 refused it before the
    request left, and a genuinely malformed value now reaches bc3 instead of
    failing locally with `CodeUsage`. Code that used that error as its input
    validation has no validation.

One more is *partly* compiler-visible: `Error` gaining `FieldErrors` mid-struct
breaks unkeyed composite literals and nothing else. `Schedules().UpdateEntry` is
**not** in this class — `UpdateScheduleEntryRequest`'s fields became pointers, so
any `pkg/basecamp` call site that set even one field fails to compile. It is in
[Compile errors](#updatescheduleentryrequest-fields-became-pointers-632).

## Swift — 10 class A

1. **Error `message` recomposed at every status (#541).** The v0.12.0 fallback
   was `HTTPURLResponse.localizedString(forStatusCode:)` — measured on Darwin:
   400 → `"bad request"`, 422 → `"client error"`, 404 → `"not found"`. Lowercase
   and locale-dependent. Any string match on `error.message` is dead.
2. **`documents.update` became merge-safe under an identical signature (#601).**
   The generated `UpdateDocumentRequest` was renamed `ReplaceDocumentRequest`
   and a hand-written `UpdateDocumentRequest` with a character-identical public
   shape took the name.
3. **`schedules.updateEntry` became merge-safe under a superset signature
   (#632).** The new init's labels are a strict superset with pre-existing order
   preserved, so v0.12.0 call sites compile untouched.
4. **Two URLs changed (#586)** — `forwards.list` emits
   `/inbox_forwards.json`, and `todolistGroups.reposition` emits
   `/todolists/groups/{id}/position.json`. A regex stub on
   `todolists/\d+/position\.json` cannot match the new path and fails open.
5. **`todolists.update` is a merge-safe composite (#574, #628).** Mostly a
   compile error — but `try await account.todolists.update(id: 1, req:
   .init(name: "x"))` compiles unchanged, because leading-dot inference resolves
   `.init` against whichever type the parameter has and both expose
   `init(description:name:)`. That idiomatic shape silently becomes two requests
   with preserve-on-omission semantics. Call sites naming
   `UpdateTodolistOrGroupRequest` explicitly do get a type error.
6. **`page` selects a page (#617).** `BookmarksService`, `DraftsService`,
   `EverythingService` and `MyNotificationsService` all carried `page` at
   v0.12.0 and already appended `?page=`. What they did not do was stop
   link-following.
7. **A custom `Transport` that throws `BasecampError.network` is now retried
   (#592).** v0.12.0 failed any `BasecampError` from the transport on sight: one
   request, no `onRetry`, no backoff.
8. **A cancelled request now throws raw `URLError(.cancelled)` /
   `CancellationError` (#568).** `catch let error as BasecampError` no longer
   matches; the error escapes to your next handler.
9. **`downloadURL`'s first hop retries three times (#563).**
10. **`cards.update` dropped its preservation `GetCard` (#647).** The signature
    is byte-identical — `DueDate.preserve` still exists and still means "leave it
    alone", it just omits the key now instead of fetching and resending. One
    request, one hook event. See
    [Cards: the due-date fix](#cards-the-due-date-fix).

## TypeScript — 9 class A

1. **Every error message from a generated service call was previously the HTTP
   status text (#541).** At v0.12.0 `BaseService.handleError` discarded the body
   openapi-fetch had already parsed and re-read a spent `Response`, which throws,
   is swallowed, and falls back to `statusText`. So `403 {"error":"You are not
   allowed"}` gave `"Forbidden"`. On main the server's text reaches `message` at
   every status. **Any `e.message === "<statusText>"` comparison is now dead
   code.**
2. **Two operations emit different URLs under an unchanged signature (#586)**
   — see cross-SDK #2. The nine #619 bucket-scoping rewrites also move URLs but
   are compile errors here (TS2345 on `clientCorrespondences.list`, not TS2554),
   so they are in [Compile errors](#nine-operations-gain-a-leading-bucketid-619).
3. **Operation IDs seen by hooks were renamed, removed and doubled.**
   `OperationInfo.operation` is a plain `string`, so a stale comparison compiles
   and never matches again — an audit hook that was gating writes silently stops
   gating them.
4. **`page` selects a page (#617)** — see cross-SDK #1.
5. **`client.downloadURL()` now retries hop 1 (#563).** Single-shot mocks
   misbehave; if you wrapped `downloadURL` in your own retry loop you now have
   nested retry.
6. **`todolists.update()` is merge-safe (#574).** Nothing to change to compile;
   two requests per call and omission no longer clears. It additionally throws
   `Errors.usage` locally for `{ name: "" }`, which v0.12.0 sent and let bc3
   422 — not a happy path, so it does not disqualify the entry.
7. **`documents.update()` is merge-safe (#601).** `UpdateDocumentRequest` keeps
   its exact shape, so call sites are untouched.
8. **`schedules.updateEntry()` is merge-safe with a four-field carve-out
   (#632).** The request type was renamed, but the merge-safe type is a superset
   of the old field set, so an inline object literal — the common shape —
   compiles unchanged and changes semantics.
9. **`cards.update()` dropped its preservation `GetCard` (#647).**
   `UpdateCardRequest` is unchanged and every call site compiles untouched. One
   request instead of two, one hook event instead of two, and `dueOn: null` now
   goes on the wire as `""` rather than triggering a read-and-resend. See
   [Cards: the due-date fix](#cards-the-due-date-fix).

## Python — 8 class A

1. **`ValidationError` text changed and `field_errors` is new (#541, #549).**
   `str(e)` went from `"Validation failed"` to `"color: is not a valid color"`,
   and a bare unwrapped field map now populates `field_errors` too. Recognition
   is all-or-nothing by shape: one member that is not a non-empty list of
   non-empty strings disqualifies the whole body, so never assume a 400/422
   yields a field map.
2. **Two URLs changed (#586)** — see cross-SDK #2.
3. **`account.download_url`'s first hop retries and dropped its `Accept` header
   (#563).** v0.12.0 sent one request with `Accept: application/json` and raised
   on a 503. Main sends no `Accept` at all and retries `{429, 502, 503, 504}`
   plus network errors. Cassettes matching on `Accept` stop matching.
4. **`page` selects a page (#617)** — see cross-SDK #1. Measured with a mock
   transport that always returns a next link: v0.12.0
   `get_everything_open_todos(page=3)` issued 10,000 requests (the `max_pages`
   cap) starting at `?page=3`; main issues exactly one.
5. **`todolists.update()` is a merge-safe GET+PUT (#574).** Signature identical.
6. **`documents.update()` is a merge-safe GET+PUT (#601).**
7. **`schedules.update_entry()` is merge-safe (#632).** Every v0.12.0 keyword
   still binds.
8. **`cards.update()` dropped its preservation `get` (#647).** Keyword set
   identical. One request instead of two, one hook event instead of two, and
   `due_on=""` is now the clear encoding. See
   [Cards: the due-date fix](#cards-the-due-date-fix).

All three merge-safe composites keep byte-identical keyword sets, raise nothing
on the happy path, and produce no type-checker complaint — Python has no compile
step, so nothing anywhere warns you. The cards collapse is the same shape in
reverse, and just as quiet.

## Ruby — 10 class A, 1 class B

### Class A — no signal at all

1. **`page:` selects a page (#617)** — see cross-SDK #1. Measured against a
   4-page stub: v0.12.0 issued three requests and returned three items for
   `page: 2`; main issues one and returns one.
2. **`ValidationError#message` changed and `#field_errors` is new (#541, #549).**
   `e.message == "Request failed"` stops matching.
3. **Two URLs changed (#586)** — see cross-SDK #2. Loud in a stubbed suite,
   because WebMock raises on an unregistered request; silent against live bc3.
4. **`account.download_url`'s first hop retries and dropped its `Accept` header
   (#563).** v0.12.0 called `http.get_no_retry`, which sent
   `Accept: application/json` and did not retry. Main calls `get_download`,
   which is `request_with_retry(:get, url, retry_on: DOWNLOAD_RETRY_ON,
   accept: nil)` — so no `Accept` header at all, and up to three attempts on
   `{429, 502, 503, 504}` plus network errors. Cassettes matching on `Accept`
   stop matching, and single-shot download stubs see more requests.
5. **List methods request eagerly and return `ListEnumerator` (#557).**
   `enum = account.projects.list` is byte-identical source that now costs a
   request at call time. See [the detail below](#list-methods-now-request-eagerly-and-return-listenumerator-557)
   — errors move, and hook pairs no longer match per-iteration.
6. **`todolists.update` is a merge-safe GET+PUT (#574).**
7. **`documents.update` is a merge-safe GET+PUT (#601).**
8. **`schedules.update_entry` is a merge-safe GET+PUT (#632).** None of the
   three `update` keyword sets changed — only `replace`/`replace_entry`
   tightened — so every call site binds unchanged and behaves differently.
9. **`cards.update` dropped its preservation `get` (#647).** Keyword set
   identical. One request instead of two, one hook event instead of two, and
   `due_on: ""` is now the clear encoding. See
   [Cards: the due-date fix](#cards-the-due-date-fix).
10. **`max_retries: 0` now sends one request where it sent none (#656)** — see
    [the entry below](#max_retries-0-now-sends-one-request-where-it-sent-none-656).
    Narrow: only an *ungoverned* GET, only at `max_retries` 0.

### Class B — raises at runtime, on the wrong payload

1. **`Draft#scheduled_posting_at` and `MyNote#created_at`/`#updated_at` decode
   to `Time`, not `String` (#560).** `.start_with?` raises `NoMethodError` and
   `Time.parse(…)` raises `TypeError` — but only on a record where the field is
   populated, so a fixture that leaves it nil never trips either.
   `#iso8601` gets the old string back.
   *Class-A residue:* bare interpolation raises nothing and silently changes
   format from `"2026-01-02T03:04:05Z"` to `"2026-01-02 03:04:05 UTC"`, so
   anything writing that value into a log line, a cache key or an external
   payload changes what it emits with no error at all.

## Kotlin — 6 class A, 1 class B

1. **`documents.update` quietly stopped erasing omitted fields (#601).**
   `UpdateDocumentBody` was removed from the generator and re-declared by hand
   **in the same package with a character-identical public shape**, and
   `documents.update(id, body): Document` kept its exact signature. The call site
   compiles untouched and does something different.
2. **Two URLs changed (#586)** — see cross-SDK #2.
3. **Error message composition changed at every status (#541, #549)** — see
   cross-SDK #3. The same parser now backs `account.downloadURL`, so download
   failure messages moved too.

4. **`page` selects a page (#617)** — see cross-SDK #1. Seventeen operations,
   no build-time signal.
5. **`downloadURL` retries hop 1 (#563).** `DOWNLOAD_RETRY_ON = {429, 502, 503,
   504}` plus network errors, gated on `config.enableRetry` (default true). A
   single-shot 503 mock now sees three requests; 500 is deliberately not
   retried.
6. **`cards.update` dropped its preservation `get` (#647).** The signature is
   unchanged. One request instead of two, one hook event instead of two, and
   `dueOn = ""` is now the clear encoding. See
   [Cards: the due-date fix](#cards-the-due-date-fix).

### Class B — raises at runtime, on the wrong payload

1. **The client decoder stopped coercing a wrong-typed scalar into a `String`
   (#660).** No type, field or method signature moved — the only change is that
   the client-wide `Json` no longer sets `isLenient`. At v0.12.0 a response
   carrying `"description": 42` or `"title": false` decoded to `"42"` / `"false"`
   for any `String`/`String?` member on any model; it now throws a raw
   `kotlinx.serialization.SerializationException`.
   Two properties worth planning around. The trigger is a field that is
   **present and populated with a JSON number or boolean** — absence and explicit
   null are unaffected, so a fixture that omits the field never trips it. And the
   throw happens in the *response* decode, so on a write the mutation has already
   landed: `cards.update` issues its PUT, the card changes, and then the decode
   raises. `catch (e: BasecampException)` does not see it —
   `todolists.update`/`edit` are the exception and wrap it as
   `BasecampException.Api`.

Kotlin's other two merge-safe composites are **not** in class A because the
compiler does catch them: `todolists.update` takes a different body type and
`UpdateScheduleEntryBody` no longer exists. Only `documents.update` survives the
build, via the hand-written same-package shim, and that is class-A entry 1.

---

# Route corrections

Operations that declared URLs bc3 does not serve. **Read the removals carefully
— one of them was serving.**

## #586 — two spellings corrected, no signature change

Covered above as [class-A break #2](#2-two-operations-emit-a-different-url-under-an-unchanged-signature-586).
Both old paths were 404s.

## #619 — nine operations gained a bucket scope

Five campfire chatbot operations, `ListClientApprovals`,
`ListClientCorrespondences`, `ListClientReplies` and `GetClientReply` gained a
required leading bucket (project) ID and a `/buckets/{bucketId}` path prefix.

All nine flat paths were verified against bc3's `config/routes.rb`, not against
its documentation: the flat `chats` resource nests only `lines` and `uploads`
(no `integrations`), and the flat `client` namespace is `only: %i[show]` and
draws neither `recordings` nor `replies`. **Every prior call was a 404**, so
nothing that worked stops working. `GetClientApproval` and
`GetClientCorrespondence` are correctly flat and are untouched.

## #619 — three operations removed

`GetRecording` and `CreateForwardReply` were 404s too:

- **`GetRecording`** — bc3 draws `resources :recordings, only: []`, so the flat
  show does not exist. The bucket-scoped show is drawn, but
  `app/views/api/recordings/` holds only partials, so it cannot render on the API
  host either. There is no correct path in any shape. See
  [Recordings: reading any recording by id](#recordings-reading-any-recording-by-id).
- **`CreateForwardReply`** — the flat create was never drawn
  (`resources :inbox_forwards, only: %i[show]`). The bucket-scoped create exists
  but is undocumented with no upstream coverage, so it was not substituted in.
  No SDK replacement.

**`TrashTodo` is the exception, and the reassurance above does not cover it.**
`DELETE /{account}/todos/{todoId}` was drawn (`resources :todos, only: %i[show
edit update destroy]`), returned 204, and mutated data. It is the one removal
that takes away a call that worked.

What it did was not what its name said. `TodosController#destroy` writes
`destroy_status_param`, which **defaults to `"archived"`**; bc3's own test
asserts `archived?` after a bare DELETE. Every caller was archiving, not
trashing. It was removed rather than renamed so that this decision cannot be
skipped:

| you want | call |
|---|---|
| the behaviour you actually had | `recordings.archive(<todo id>)` |
| what the old name promised | `recordings.trash(<todo id>)` |

The compiler catches the removal. Nothing catches the wrong choice — do not sed
one into the other.

---

# Merge-safe composites

Three `update` methods were sparse PUTs. bc3 rebuilds the recordable from the
permitted params it receives, so a field you did not send was **erased**, with a
200 and no warning.

| Method | What omission used to erase |
|---|---|
| `todolists.update` (#574) | the list's description |
| `documents.update` (#601) | the document's content; an omitted title read back as "Untitled" |
| `schedules.updateEntry` (#632) | summary, start/end, description, and the all-day flag |

Each now issues a GET, overlays the fields you addressed, and PUTs the full
representation. The one-shot destructive PUT survives under an honest name —
`replace`, `replaceEntry` — and `edit` blocks give read-modify-write in one
call.

Schedule entries carry a **carve-out set** deliberately kept off the wire:
`participantIds`, `url` (the join link), `highlighted` and `notify` reach the
server only when the caller addresses them, because bc3 seeds them from the
existing recordable on omission. Echoing a stale read into those fields would be
wrong. Addressedness is key *presence*, not truthiness — `url: ""` is an explicit
clear.

#597 extends the same guards to the two composites that already existed.
Previously `todos.update` coalesced a `false` content to `""` and wrote it back
— erasing a field on a call that never mentioned it — and `cards.update` both
dropped a falsey non-string `due_on` (which is how bc3 erases a due date) and
forwarded a truthy non-string one.

---

# Cards: the due-date fix

Cards move the opposite way to the three composites above: `cards.update` was a
read-modify-write and becomes a **single PUT**. The reason is that the server
bug it existed to defend against is gone — bc3 became presence-aware on the card
JSON representation, so an omitted key is now left alone and there is nothing
left for a composite to protect.

The consequence for anyone still on an older SDK is
[operator checklist item 5](#5-clearing-a-cards-due-date-is-already-broken-in-production):
the released encoding for "clear the due date" is omission, and omission no
longer clears.

**Status:** shipped. #647 merged as `46b7f8225`, in all six SDKs.

It touches no schema — not `openapi.json`, not `spec/basecamp.smithy`, not
`go/pkg/generated`. An earlier draft of this guide said the fix would have to go
Smithy-first because `UpdateCardStepRequestContent.DueOn` could not express
`""`; that generated field did change from `types.Date` to `*types.Date` across
this release, but by #560's blanket pointerization, not by #647, and the card-step
wrapper never used that struct — it hand-builds a `map[string]any`. The two
changes rhyme and are unrelated.

### The wire encoding of an explicit clear changes

```
clear a due date:   omit "due_on"        →   "due_on": ""
```

bc3 blank-casts `""` to nil on the date attribute, so `""` clears. `null` is not
an option: it violates the body-compaction rule in SPEC §18, and five of the six
SDKs strip nulls before the wire, so `""` is the only clear encoding every SDK
can express identically.

### `UpdateStepRequest.DueOn` becomes `*string`

```go
// leave the step's due date alone
ac.CardSteps().Update(ctx, stepID, &basecamp.UpdateStepRequest{Title: "Draft"})

// clear it
ac.CardSteps().Update(ctx, stepID, &basecamp.UpdateStepRequest{DueOn: basecamp.Ptr("")})

// set it
ac.CardSteps().Update(ctx, stepID, &basecamp.UpdateStepRequest{DueOn: basecamp.Ptr("2026-08-14")})
```

Presence is `!= nil`, matching `UpdateCardRequest`. `Title` changes with it:
an empty `Title` now leaves the title unchanged rather than being sent, because
bc3 made title optional on update in the same change.

### The hook and request sequence collapses

`Cards().Update` no longer issues a `GetCard` first. In Go it is now literally
`return s.UpdateVerbatim(ctx, cardID, req)`.

**The v0.12.0 read was conditional, which narrows who is affected.** All six
SDKs took the GET only when the caller left `due_on` **unaddressed** — Go's
`if req.DueOn == nil`, Python's `current = self.get(...) if due_on is None`,
Kotlin's `dueOn == null ->`, and the equivalents in Ruby, TypeScript and Swift.
A call that named `dueOn` explicitly was already a single PUT and is unchanged.
The table below is therefore the *unaddressed-`due_on`* path:

| | v0.12.0 (`due_on` unaddressed) | v0.13.0 |
|---|---|---|
| wire operations | `GetCard` then `UpdateCard` | `UpdateCard` |
| Go `OperationInfo` | `{Cards, Get}` then `{Cards, UpdateVerbatim}` | `{Cards, UpdateVerbatim}` |
| requests per call | 2 | 1 |
| lost-update window | yes — a concurrent due-date change between GET and PUT was overwritten | none |

This is the **inverse** of the `{Todolists, Update}` split in
[operator checklist item 1](#1-operation-allowlists-and-denylists-will-start-denying--or-start-passing),
so do not reason about it by analogy. There the added read could be *denied*;
here the removed read means a gate that used to fire no longer does. **Audit
both lists — an allowlist is not safe just because nothing new appears on it.**

- **An allowlist can silently open.** Nothing starts being denied, which is the
  part that misleads. But if your allowlist names `UpdateCard` /
  `{Cards, UpdateVerbatim}` and deliberately omits `GetCard` / `{Cards, Get}`,
  then `cards.update` used to be rejected **at its read** and never reached the
  write. Collapsed to a single call, it is permitted end to end. A gate you were
  relying on stops holding, and no denial appears in your logs to tell you.
- **A denylist can silently open the same way.** If you blocked
  `{Cards, Get}` / `GetCard` to stop reads, that denial used to take
  `cards.update` down with it. It no longer does.
- **Audit trails lose a record.** Anything reconciling reads against writes, or
  billing per operation, sees one event where it saw two.

Those first two are the **same** hole seen from two policy shapes, which is why
reading only one is dangerous: in both, the thing actually stopping the write was
the *read*, expressed once as an omission from an allowlist and once as an entry
on a denylist. Remove the read and both stop working, for identical reasons.

The general rule, which is easy to get backwards: removing an operation from a
composite cannot cause a *denial*, but it can remove a denial you were depending
on. Gate on the write you actually mean to stop, not on a read that happened to
accompany it.

### A defended defect class leaves the Cards surface

Removing the preservation GET also removes what that GET was validated against.
Three `errorRaised` conformance kill cases go with it:

```
update-kill: an array due_on is refused before the replacement PUT
update-kill: an empty-object due_on is refused, not coerced or dropped
update-kill: a date-shaped array due_on is refused where the format check is blind
```

Those pinned the behaviour that a malformed `due_on` **read back from the
server** was refused rather than coerced or forwarded into the write. With no
read, there is no read-back to validate, so the guarantee is not weakened — it
stops being reachable on this surface. `cards_write.json` goes from 8 cases to 5,
and its `errorRaised` count from 3 to 0.

**The class itself is not retired.** It stays pinned on Todos, which still does
a real read-modify-write: `todos_write.json` carries 3 `errorRaised` cases — the
array and empty-object kills it already had, plus a bare-scalar kill added by
#660. If you were relying on Cards to be the canary for malformed-read-back
handling, it is not one any more — Todos is, and it now covers one shape more
than Cards ever did.

---

# Retry and transport

- **#571 — the 401 refresh replay now counts against the attempt budget, and the
  budget is checked *before* `refresh()` is invoked.** Consumers running a
  refreshable token provider with `max_retries` of 0 or 1 now get an auth error
  where the token used to refresh silently. Raise it to at least 2; the default
  of 3 is unaffected. Reads only — mutations keep the uncounted replay. Even at
  ≥2 the replay spends an attempt, so a token rotation consumes a retry you may
  have been relying on for a following 429 or 503.
- **#563 — the authenticated download hop retries** under a declared set (`429,
  502, 503, 504` plus network errors; never 500) in every SDK. Downloads that
  used to fail fast now recover, and single-shot download mocks now see up to
  three requests. **Python and Ruby** additionally stopped sending
  `Accept: application/json` on hop 1 — `accept=None` in
  `python/src/basecamp/_http.py`, `accept: nil` in `ruby/lib/basecamp/http.rb` —
  so a VCR cassette or WebMock stub that matches on `Accept` stops matching. The
  other four never sent it on that hop, at v0.12.0 or now, so nothing moved
  there.
- **#592 — the backoff formula gained a 30 s ceiling** in all six SDKs. Swift
  additionally retries a custom `Transport`'s own `BasecampError.network`
  instead of failing on sight.
- **#568 — Swift classifies cancellation as terminal** and rethrows it raw, so a
  cancelled request no longer burns the retry budget and no longer arrives as a
  `BasecampError`.
- **#557 — Ruby's list enumerators carry pagination metadata and accept
  `max_items`.** Page 1 is now fetched inside the call rather than on first
  iteration: errors surface at construction, and `meta.total_count` is available
  before you iterate.

---

# Go

Go has the most invasive changes in this release. Sixteen survive a clean
build: twelve give no signal at all, and four compile and then panic — see
[Go — 12 class A, 4 class B](#go--12-class-a-4-class-b) for the split.

The scale, so you can size the work before starting: `pkg/basecamp`'s exported
surface now carries **300 pointer-typed fields** — `*string` ×81, `*bool` ×23,
`*time.Time` ×16, 14 pointer-to-slice, and the rest struct pointers. Derive it
yourself with:

```bash
rg -N '^\s{1,2}[A-Z]\w*\s+\*[\w.\[\]]+\s' go/pkg/basecamp/*.go \
  | rg -v '_test\.go' | wc -l
```

Both halves of that round trip have an exported helper as of #643 — you do not
need to hand-roll one:

```go
basecamp.Ptr(v)   // func Ptr[T any](v T) *T   — set an optional field
basecamp.Deref(p) // func Deref[T any](p *T) T — read one, zero value when nil
```

`Ptr` never collapses `false` or `""` to nil: sending an explicit zero is the
whole reason these fields are pointers. `T` is inferred from the argument, so a
field whose type is not an untyped literal's default needs the conversion
written out — `basecamp.Ptr(int32(5))` for an `*int32` field, not
`basecamp.Ptr(5)`.

`Deref` is total, which makes it the wrong tool where absence carries meaning:
collapsing "the server omitted this" into `""` is only safe when your code
cannot tell the two apart. Compare against nil where it can. See
[Optional Fields](go/README.md#optional-fields) in the Go README.

## Silent

### Five optional timestamps became `*time.Time` (#615)

```go
// v0.12.0 — all five were value time.Time
if !hc.UpdatedAt.IsZero() { fmt.Println(hc.UpdatedAt.Format(time.RFC3339)) }
for _, n := range notifications {
    if n.ReadAt.IsZero() { unread = append(unread, n) }
}
```

```go
// main — the same lines COMPILE and panic on a nil pointer
if hc.UpdatedAt != nil && !hc.UpdatedAt.IsZero() { … }
for _, n := range notifications {
    if n.ReadAt == nil { unread = append(unread, n) }
}
```

Go inserts the dereference for a value-receiver method call on a pointer, so
`hc.UpdatedAt.IsZero()` is rewritten to `(*hc.UpdatedAt).IsZero()` and builds
clean. Assignments (`var t time.Time = n.ReadAt`) and arguments typed `time.Time`
**do** fail to compile; only selector-and-method access is silent.

Grep the five field names and audit every `.IsZero()`, `.Format(`, `.Before(`,
`.After(`, `.Sub(`, `.Unix()`, `.Year()`. To keep the old zero-value semantics
verbatim:

```go
t := basecamp.Deref(n.ReadAt)   // time.Time{} when the field is absent
```

That is exactly the old behaviour, because the old value field was the zero
time when absent. Only reach for it where absence and a genuine zero are
interchangeable to your code — `if n.ReadAt == nil` is the honest test when
they are not.

Two consequences past the panic: absence used to read as
`0001-01-01T00:00:00Z` and now reads as nil, and `json.Marshal` of a
`SearchResult` now omits `created_at`/`updated_at` when absent. Check persisted
serialization and downstream strict decoders.

### Five *more* wrapper timestamps became `*time.Time` (#658)

#615's five were not the whole set, and the check it shipped could not tell you
so: `TestNoValueTypedOptionalTimestamps` keyed on the `,omitempty` tag, and these
five did not carry one. A second sweep pairs each wrapper field against its
generated counterpart by struct name and json key, and found five more:

| File | Struct | Field |
|---|---|---|
| `go/pkg/basecamp/checkins.go` | `QuestionReminder` | `RemindAt` |
| `go/pkg/basecamp/client_approvals.go` | `ClientApprovalResponse` | `CreatedAt` |
| `go/pkg/basecamp/client_approvals.go` | `ClientApprovalResponse` | `UpdatedAt` |
| `go/pkg/basecamp/timeline.go` | `TimelineEvent` | `CreatedAt` |
| `go/pkg/basecamp/webhooks.go` | `WebhookDelivery` | `CreatedAt` |

The failure is identical to #615's — `ev.CreatedAt.Format(time.RFC3339)`
compiles, and panics when the server omits `created_at`. **So the audit is ten
fields, not five.** Watch the near-miss siblings, which did *not* change and are
easy to sed by accident: `Webhook.CreatedAt`/`UpdatedAt`,
`QuestionAnswer.CreatedAt`/`UpdatedAt`, and `ClientApproval.CreatedAt`/
`UpdatedAt` — note that the last pair is on `ClientApproval`, while the pair that
*did* move is on `ClientApprovalResponse`.

All five also gained `,omitempty`, which none of them carried before, so
`json.Marshal` now drops the key instead of emitting `0001-01-01T00:00:00Z`.

### `pkg/generated`: ~107 struct- and time-typed optional fields became pointers (#560)

```go
// both lines still COMPILE on main, and BOTH panic when the field is nil
_ = a.Limits.CanUploadFiles     // Account.Limits is now *AccountLimits
fmt.Println(t.DueOn.String())   // Todo.DueOn is now *types.Date
```

The method call is no safer than the field selector. `types.Date.String` has a
**value** receiver (`func (d Date) String() string`, `go/pkg/types/date.go`), so
Go rewrites `t.DueOn.String()` to `(*t.DueOn).String()` and the dereference of a
nil pointer panics before `String` is entered. The same holds for every
value-receiver method on these types — `IsZero`, `Before`, `After`, `Weekday` on
`types.Date`; `Format`, `Sub`, `Unix`, `Year` on `time.Time`. Only a
*pointer*-receiver method would survive a nil receiver, and it would then have to
handle nil in its own body; none of these do. Audit the method calls with the
same care as the field selectors.

Of 653 value→pointer flips in `pkg/generated`, 527 scalars and 19 slices break
at compile time. The other ~107 have a named or struct type with fields or
methods, so Go auto-dereferences for a field selector and for a value-receiver
method call: `types.Date` (24), `time.Time` (16), `Person` (15),
`RecordingParent` (7), `RecordingBucket` (7), `types.FlexInt` (2),
`types.FlexibleTime` (2), `TodoBucket` (2), `QuestionSchedule` (2), plus ~30
singletons (`EventDetails`, `MessageType`, `Project`, `Recording`,
`ClientCompany`, `CardColumnOnHold`, `TimelineEventData`, `WebhookCopy`, …).

This only affects you if you import
`github.com/basecamp/basecamp-sdk/go/pkg/generated` directly — no exported
`pkg/basecamp` function or field mentions a generated type.

### Nested optional objects switched to pointer presence (#560)

```go
// v0.12.0 — presence was inferred from CONTENT
if ge.Details.AddedPersonIds != nil || ge.Details.RemovedPersonIds != nil { … }
if gf.Parent.Id != 0 || gf.Parent.Title != "" { … }
if !gc.CompletedAt.IsZero() { … }
```

```go
// main — presence IS the pointer
if ge.Details != nil { … }
if gf.Parent != nil { … }
if gc.CompletedAt != nil { … }
```

34 guards across 17 files: `client_approvals` (4); `todolist_groups`, `search`,
`recordings`, `everything`, `cards` (3 each); `webhooks`, `timeline`, `reports`,
`boosts` (2 each); `vaults`, `tools`, `timesheet`, `templates`, `projects`,
`people`, `messages` (1 each).

The flip always runs the same direction — a present-but-empty or
present-but-zero object that used to yield nil now yields a non-nil struct. The
canonical fixture emits `"details": {}` for events with no membership change.
Sharpest: `Card.CompletedAt` and `CardStep.CompletedAt`, where a present zero
timestamp now reads as "completed". So stop treating a non-nil nested pointer as
"this thing happened":

```go
if e.Details != nil && (len(e.Details.AddedPersonIDs) > 0 || len(e.Details.RemovedPersonIDs) > 0) {
    log.Printf("membership changed on %d", e.RecordingID)
}
```

Audit every `x.Parent != nil`, `x.Bucket != nil`, `x.Creator != nil`,
`x.Category != nil`, `x.CompletedAt != nil`, `x.DueOn != nil`,
`x.Schedule != nil`.

### `Question.Schedule.Hour` and `.Minute` can now be nil (#560)

```go
// v0.12.0: Hour/Minute were ALWAYS non-nil whenever Schedule was set
if q.Schedule != nil {
    fmt.Printf("%02d:%02d\n", *q.Schedule.Hour, *q.Schedule.Minute)  // always safe
}

// main: the generated nil is carried through — this panics
if q.Schedule != nil && q.Schedule.Hour != nil && q.Schedule.Minute != nil { … }
```

The only flip in the release running guaranteed-non-nil → nil. In the same hunk,
`WeekInstance`, `WeekInterval` and `MonthInterval` moved the *other* way: they
used to be nil when the server sent 0 and are now a non-nil pointer to 0, so a
`!= nil` presence test on those now fires where it did not.

### A non-nil empty slice now reaches the wire (#560)

```go
// v0.12.0 guards were len()-based
ac.Webhooks().Update(ctx, id, &basecamp.UpdateWebhookRequest{Types: []string{}})
// → PUT with no "types" key: the webhook's event list was left alone

// main guards are nil-based and the generated field is *[]T
ac.Webhooks().Update(ctx, id, &basecamp.UpdateWebhookRequest{Types: []string{}})
// → PUT {"types":[]}: the webhook's event list is CLEARED
```

nil now means "leave it alone"; `[]T{}` means "set it to empty". If you build a
slice with `make([]T, 0)` and append conditionally, a zero-match filter now
clears the server-side list. Affected: `Webhooks().Update` (Types),
`Gauges().CreateNeedle` (Subscriptions), `Todos().Create`/`CreateInTodoset`
(AssigneeIDs, CompletionSubscriberIDs), `CardSteps().Create` (AssigneeIDs),
`Schedules().CreateEntry` (ParticipantIDs), `People().UpdateProjectAccess`
(Grant, Revoke, Create), `QuestionSchedule.Days`. `Todos().Update`/`Replace`
already used the nil guard.

### `CardColumns().Move` always sends `position` (#560)

`MoveColumnRequest.Position` lost `omitempty`, and the value is range-checked
then sent unconditionally: `POST {"source_id":a,"target_id":b,"position":0}`
where the key used to be absent. bc3 does `params[:position].to_i` so the server
outcome is unchanged, but body-exact stubs and any payload you marshal yourself
both change. A `Position` above `2147483647` is now
`ErrUsage("position must be between 0 and 2147483647")` instead of a silent wrap
to a negative int32.

### `Page` is a page selector (#561, #617)

```go
// v0.12.0 doc: "Page, if non-zero, disables pagination and returns only the
// first page. NOTE: the page number itself is not yet honored."
res, _ := ac.Todos().List(ctx, todolistID, &basecamp.TodoListOptions{Page: 3})
// → GET .../todos.json — page 1's rows, Meta.Truncated always false

// main
res, _ := ac.Todos().List(ctx, todolistID, &basecamp.TodoListOptions{Page: 3})
// → GET .../todos.json?page=3 — page 3's rows, Meta.Truncated populated
```

If you passed `Page` purely to mean "one request, don't auto-paginate", you now
get page N. A positive `Limit` alongside a positive `Page` trims that page.
`Page > 2147483647` is now `ErrUsage("page is out of range")`.

18 → 56 params structs carry `Page`; 38 wrapper call sites now pass one.

### `Todolists().Update` is now read-modify-write (#574)

Signature unchanged; the data-loss bug is fixed for free. Three things move: two
round-trips per call; non-atomic last-write-wins; and hooks now observe
`{Todolists, Get}` then `{Todolists, Replace}` — **no `{Todolists, Update}` is
emitted anywhere on main.**

```go
ac.Todolists().Update(ctx, id, &basecamp.UpdateTodolistRequest{Name: "Q3"})  // merge-safe
ac.Todolists().Edit(ctx, id, func(f *basecamp.TodolistFields) error { f.Description = ""; return nil })
ac.Todolists().Replace(ctx, id, &basecamp.ReplaceTodolistRequest{Name: "Q3"}) // verbatim, clears description
```

`Update` cannot clear a field — an empty string still reads as "unaddressed".
Use `Edit` or `Replace`.

### Raw escape-hatch 400/422 now report `CodeValidation` (#549)

If you already handle errors from the raw `Client`/`AccountClient`
`Get`/`Post`/`Put`/`Delete` methods, the code moved:

```go
if apiErr, ok := err.(*basecamp.Error); ok {
    switch apiErr.Code {
    case basecamp.CodeAPI:        // a 422 used to land here
    case basecamp.CodeValidation: // it lands here now, with FieldErrors populated
    }
}
```

Only those four changed; typed service methods already returned
`CodeValidation` for both statuses. Match on `apiErr.HTTPStatus` if you need
the old grouping.

This entry documents a change to an existing surface. It is **not** a
suggestion to reach for the raw client — see
[no raw-wire migrations](#there-is-no-raw-wire-migration-path).

### `pkg/generated` `Parse*Response` went lenient on 4xx/5xx (#541)

`if err := json.Unmarshal(...); err != nil { return nil, err }` became
`if err == nil { response.JSONxxx = &dest }` across all 1058 status arms. A nil
`resp.JSONxxx` no longer means "the status did not occur" — it can also mean
"the body did not decode". Check `resp.HTTPResponse.StatusCode` and `resp.Body`.
For `pkg/basecamp` users,
`if apiErr, ok := err.(*basecamp.Error); ok { … } else { /* parse error */ }`
now takes the first branch for malformed error bodies.

### Two URLs changed (#586)

`RepositionTodolistGroup` and `ListForwards`. Go call sites are byte-identical.

### `Cards().Update` dropped its preservation `GetCard` (#647)

`UpdateCardRequest` and the method signature are unchanged, so nothing in your
build moves. `Update` is now literally `return s.UpdateVerbatim(ctx, cardID, req)`
— one request where a call leaving `DueOn` nil used to make two, one
`OperationInfo` where there were two, and `DueOn: basecamp.Ptr("")` as the clear
encoding. Full detail, including what it does to allowlists and denylists, in
[Cards: the due-date fix](#cards-the-due-date-fix).

### `Schedules().CreateEntry` no longer validates the timestamps (#664)

```go
req := &basecamp.CreateScheduleEntryRequest{Summary: "Offsite",
    StartsAt: "2026-06-01", EndsAt: "2026-06-01"}

// v0.12.0 — never reached the wire
_, err := ac.Schedules().CreateEntry(ctx, scheduleID, req)
// err.Code == CodeUsage: "schedule entry starts_at must be in RFC3339 format …"

// main — sent verbatim, creates an all-day entry
_, err := ac.Schedules().CreateEntry(ctx, scheduleID, req)
```

`CreateScheduleEntryRequest.StartsAt` and `.EndsAt` were `string` at v0.12.0 and
still are; only the set of values they accept widens. bc3 takes a bare date for
an all-day entry and a timestamp otherwise, and the client-side
`time.Parse(time.RFC3339, …)` guard rejected the first — so the fix is
unambiguously in the right direction. What is silent is the other half: **a
genuinely malformed value now reaches bc3** instead of failing locally with
`CodeUsage`, and code that leaned on that error as its own input validation has
none. The `""`-is-required guards survive.

## Compile errors

### Nine operations gained a leading `bucketID` (#619)

```go
// before                                    // after
ac.Campfires().ListChatbots(ctx, cid, nil)   ac.Campfires().ListChatbots(ctx, bucketID, cid, nil)
ac.Campfires().GetChatbot(ctx, cid, bid)     ac.Campfires().GetChatbot(ctx, bucketID, cid, bid)
ac.Campfires().CreateChatbot(ctx, cid, req)  ac.Campfires().CreateChatbot(ctx, bucketID, cid, req)
ac.Campfires().UpdateChatbot(ctx, cid, b, r) ac.Campfires().UpdateChatbot(ctx, bucketID, cid, b, r)
ac.Campfires().DeleteChatbot(ctx, cid, bid)  ac.Campfires().DeleteChatbot(ctx, bucketID, cid, bid)
ac.ClientApprovals().List(ctx, nil)          ac.ClientApprovals().List(ctx, bucketID, nil)
ac.ClientCorrespondences().List(ctx, nil)    ac.ClientCorrespondences().List(ctx, bucketID, nil)
ac.ClientReplies().List(ctx, rid, nil)       ac.ClientReplies().List(ctx, bucketID, rid, nil)
ac.ClientReplies().Get(ctx, rid, replyID)    ac.ClientReplies().Get(ctx, bucketID, rid, replyID)
```

The bucket ID is `project.ID` / `Bucket.ID` on any recording you already hold.
`GetClientApproval` and `GetClientCorrespondence` are correctly flat and
untouched. `pkg/generated` users: the same nine gained the parameter across 55
signature sites.

### `Todos().Trash` removed (#619) — and it never trashed

```go
err := ac.Todos().Trash(ctx, todoID)        // gone
err := ac.Recordings().Archive(ctx, todoID) // what you were ACTUALLY getting
err := ac.Recordings().Trash(ctx, todoID)   // what the name promised
```

See [Route corrections](#619--three-operations-removed). The compiler catches
the removal; nothing catches the wrong choice.

### `Recordings().Get` removed (#619)

Use `Recordings().List(ctx, recordingType, opts)` and filter, or the
type-specific service. See [Recordings: reading any recording by id](#recordings-reading-any-recording-by-id).

### `Forwards().CreateReply` and `CreateForwardReplyRequest` removed (#619)

There is no supported replacement — see
[Known gaps](#there-is-no-raw-wire-migration-path). Reads are unaffected:
`Forwards().ListReplies` and `Forwards().GetReply` remain.

### `UpdateScheduleEntryRequest` fields became pointers (#632)

```go
_, err := ac.Schedules().UpdateEntry(ctx, entryID, &basecamp.UpdateScheduleEntryRequest{
    Summary:        basecamp.Ptr("Standup"),
    StartsAt:       basecamp.Ptr("2026-01-01T09:00:00Z"),
    EndsAt:         basecamp.Ptr("2026-01-01T09:15:00Z"),
    ParticipantIDs: basecamp.Ptr([]int64{7, 9}),
    Notify:         basecamp.Ptr(true),
})
```

The pointers are load-bearing: nil means "leave the fetched value alone", a
pointer to the zero value means "set it to empty" —
`Description: basecamp.Ptr("")` clears it. Two new fields: `URL` (the join link)
and `Highlighted`. `AllDay` was already `*bool`. **`StartsAt`/`EndsAt` are no
longer RFC3339-validated client-side** — a malformed timestamp now reaches the
server instead of failing locally, so bc3's bare-date all-day rendering
round-trips.

**The sharpest one to get wrong is `ParticipantIDs *[]int64`,** where nil and
empty are different instructions rather than degrees of the same one:

```go
ParticipantIDs: nil,                        // leave the participants alone
ParticipantIDs: basecamp.Ptr([]int64{}),    // remove EVERY participant
ParticipantIDs: basecamp.Ptr([]int64{7,9}), // set the participants to 7 and 9
```

A `[]int64` you build by filtering is `basecamp.Ptr(ids)` either way — so a
filter that matches nothing clears the entry's participant list instead of
leaving it untouched. Guard on `len(ids) > 0` if you meant "leave it alone".

### `Gauges().List` and `ListNeedles` gained options and a result struct (#617)

```go
res, err := ac.Gauges().List(ctx, nil)                    // *GaugeListResult
nres, err := ac.Gauges().ListNeedles(ctx, projectID, nil) // *GaugeNeedleListResult
fmt.Println(len(res.Gauges), res.Meta.TotalCount, res.Meta.Truncated)
```

`nil` opts reproduces v0.12.0 behaviour exactly (uncapped Link-header
pagination).

### `TodolistGroups().Update` removed in favour of `Replace` (#574)

**Do not blind-rename.** `ReplaceTodolistGroupRequest.Description` has
`omitempty`, and bc3 rebuilds the recordable from the permitted params — a
`Replace` that omits `Description` **erases the group's description**. For
merge-safe behaviour, route group writes through the todolists endpoint, which
is the same `PUT /{accountId}/todolists/{id}`:

```go
ac.Todolists().Update(ctx, groupID, &basecamp.UpdateTodolistRequest{Name: "Design"})
```

There is deliberately no `TodolistGroups().Update` or `.Edit`.

### `UpdateGaugeNeedleRequest.Description` became `*string` (#560)

Tri-state: nil leaves it untouched, `basecamp.Ptr("")` clears it. At v0.12.0 an empty
string was indistinguishable from unset and could not clear.

### `UpdateStepRequest.DueOn` became `*string` (#647)

```go
// leave the step's due date alone
ac.CardSteps().Update(ctx, stepID, &basecamp.UpdateStepRequest{Title: "Draft"})

// clear it
ac.CardSteps().Update(ctx, stepID, &basecamp.UpdateStepRequest{DueOn: basecamp.Ptr("")})

// set it
ac.CardSteps().Update(ctx, stepID, &basecamp.UpdateStepRequest{DueOn: basecamp.Ptr("2026-08-14")})
```

Presence is `!= nil`, matching `UpdateCardRequest`, whose `DueOn` was already
`*string` at v0.12.0 and did not move. `Title` changes with it: an empty `Title`
now leaves the title unchanged rather than being sent, because bc3 made title
optional on update in the same change. This is the one part of #647 the compiler
finds for you; the rest is [class A](#go--12-class-a-4-class-b).

### `UpcomingSchedule` returns reduced types, and `Assignable` is gone (#648)

`GetUpcomingSchedule` declared the full `ScheduleEntry` schema while bc3 renders
it through a reduced calendar partial, so the SDK promised fields the endpoint
never sends and its converters zero-filled them silently. The response type is
now a set of aliases onto purpose-built shapes:

```go
type (
    UpcomingScheduleResponse     = generated.GetUpcomingScheduleResponseContent
    UpcomingScheduleEntry        = generated.UpcomingScheduleEntry
    UpcomingAssignable           = generated.UpcomingAssignable
    UpcomingScheduleBucket       = generated.UpcomingScheduleBucket
    UpcomingSchedulePerson       = generated.UpcomingSchedulePerson
    UpcomingAssignableParent     = generated.UpcomingAssignableParent
    UpcomingAssignableCompletion = generated.UpcomingAssignableCompletion
)
```

`ReportsService.UpcomingSchedule(ctx, startDate, endDate)` keeps its signature;
everything else about the result moves, and every move is a build failure:

- **`basecamp.Assignable` and `generated.Assignable` are deleted.**
- **`Assignable.Title` is now `UpcomingAssignable.Content`.** bc3 has always
  emitted `content` and never `title`, so the field you were reading was
  permanently the zero value. This is the correction, not a regression.
- **`UpcomingScheduleResponse.RecurringOccurrences` → `RecurringScheduleEntryOccurrences`.**
- Because the aliases publish generated names, the initialisms flip: `ID`→`Id`,
  `URL`→`Url`, `AppURL`→`AppUrl`.
- `DueOn`/`StartsOn` go `string` → `*types.Date`; `Bucket` and `Parent` become
  the narrowed value types `UpcomingScheduleBucket{Id, Name}` and
  `UpcomingAssignableParent{Id, Title}`; `Assignees` becomes
  `[]UpcomingSchedulePerson`. `UpcomingScheduleEntry` drops fourteen members the
  partial never rendered and gains `Recurring`.
- `StartsAt`/`EndsAt` on the entry are `types.FlexibleTime`, which is what
  `basecamp.ScheduleEntry` already used — not a change for readers.

Also new and loud: an empty `startDate` or `endDate` is now
`ErrUsage("window_starts_on is required")` rather than a bc3 400.

### `pkg/generated` only

- **546 optional scalar and slice fields became pointers (#560),** enforced by
  `scripts/check-go-optional-pointers` in `make check`. Two silent holes remain
  even for scalars: `fmt.Println(a.OwnerName)` compiles and prints a pointer
  address, and `%v`/`%s` on a `*string` yields the address.
- **22 read operations gained a `params *XxxParams` argument (#561)** — 128
  signature sites. Pass `nil` to keep the old wire behaviour. The argument goes
  last among the fixed parameters, before the variadic `reqEditors`. Affected:
  `GetAnswersByPerson`, `GetPersonProgress`, `GetProgressReport`,
  `GetProjectTimeline`, `GetQuestionReminders`, `ListAnswers`, `ListCampfires`,
  `ListCards`, `ListClientReplies`, `ListComments`, `ListDocuments`,
  `ListEventBoosts`, `ListEvents`, `ListForwardReplies`, `ListGaugeNeedles`,
  `ListPeople`, `ListProjectPeople`, `ListQuestions`, `ListRecordingBoosts`,
  `ListTodolistGroups`, `ListUploads`, `ListVaults`.
- **`ClientInterface` and `ClientWithResponsesInterface` each lost 8 methods and
  gained 12.** Any hand-written mock asserting
  `var _ generated.ClientInterface = (*fake)(nil)` fails until you add
  `CreateFolder`, `CreateFolderWithBody`, `DeleteFolder`,
  `DestroyTimesheetEntry`, `GetFolder`, `ListFolders`, `ReplaceDocument`,
  `ReplaceDocumentWithBody`, `ReplaceScheduleEntry`,
  `ReplaceScheduleEntryWithBody`, `UpdateFolder`, `UpdateFolderWithBody`.
  Consider embedding the interface.
- **`UpdateMyNoteResponse.JSON422` and `UpdateMyPreferencesResponse.JSON422`
  changed type** to `*FieldValidationErrorResponseContent` (#549). These are the
  only type-changed fields that are not a plain pointer flip, so a mechanical
  migration misses them.
- **`CreateScheduleEntryRequestContent.StartsAt` and `.EndsAt` went `time.Time`
  → `string` (#664),** and so did `CreateScheduleEntryJSONRequestBody`, its
  alias. A `time.Time` in one of those literals no longer compiles; pass the
  string you actually want on the wire. The sibling
  `ReplaceScheduleEntryRequestContent` carries `string` too, but it is a *new*
  type as of #632 — there is nothing to migrate there from v0.12.0. The public
  `basecamp.CreateScheduleEntryRequest` is untouched; see
  [the silent half](#schedulescreateentry-no-longer-validates-the-timestamps-664).
- **Two of the eight new `Todolist` members are required, and they are typed
  asymmetrically (#628, #637).** `Color` is `*string` with the json tag
  `"color"` and **no** `omitempty`, because the field is required but nullable —
  so marshalling a `Todolist` always emits the key, `"color": null` included.
  `CommentsAppUrl` is a plain `string`, not a pointer, because it is required
  and never null on the wire; it is the one field in this release that does not
  follow #560's blanket pointerization, and dereferencing it does not compile.
  Neither member existed at v0.12.0, so for a Go consumer this is additive —
  it only changes what `json.Marshal` emits, which the eight-new-fields note
  above already covers.
- **The `TodolistOrGroup` union and `generated.TodolistGroup` are gone (#628).**
  `resp.JSON200` is a `Todolist` directly. In `pkg/basecamp`, `TodolistGroup` is
  now a true alias: `type TodolistGroup = Todolist`. All 24 old fields survive
  with byte-identical types and json tags; the type gains 8 (`Description`,
  `DescriptionAttachments`, `GroupsURL`, `GroupPositionURL`, `BoostsCount`,
  `BoostsURL`, `Color`, `CommentsAppURL`). Two edges break: a type switch
  carrying both `case Todolist:` and `case TodolistGroup:` is now a duplicate
  case, and `json.Marshal` of a `TodolistGroup` emits up to 8 more keys.

## Behavioural

- **`Documents().Update` is read-modify-write; the wire operation is
  `ReplaceDocument` (#601).** Hooks see `{Documents, Get}` then
  `{Documents, Replace}`. `UpdateDocumentRequest` is unchanged. `pkg/generated`
  users lose the `UpdateDocument*` symbols outright. New failure mode:
  `Update`/`Edit` abort with a `CodeAPI` error if the GET returns a blank title.
- **`Schedules().UpdateEntry` is read-modify-write; the wire operation is
  `ReplaceScheduleEntry` (#632).** Hooks see `{Schedules, GetEntry}` then
  `{Schedules, ReplaceEntry}`. `ScheduleEntryFields` splits its state:
  `Summary`, `StartsAt`, `EndsAt`, `Description`, `AllDay` are resent every
  time; `URL`, `Highlighted`, `ParticipantIDs`, `Notify` are behind setters and
  only reach the wire if you call the setter, because bc3 preserves those on
  omission. Recurring entries surface as a decode error on the GET.
- **`Error` gained `FieldErrors` mid-struct (#541).** An unkeyed composite
  literal `basecamp.Error{code, msg, hint, status, retryable, reqID, cause}` no
  longer compiles. Validation `Message` text changed. `parseErrorBody` now
  decodes each member independently as `json.RawMessage`, so
  `{"error": {}, "error_description": "…"}` yields the hint where it previously
  yielded nothing.

---

# Swift

Swift carries ten breaks with no signal at all — second only to Go's twelve —
because three of its request types were replaced by same-named hand-written
ones, and two of its retry and error policies changed under unchanged
signatures.

One soft edge to know before you start: optional → non-optional breaks `if let`,
`guard let` and `?.` hard, but `x ?? default` only **warns**. A consumer whose
entire usage is `??` sees nothing.

## Silent

All ten are in [class A](#swift--10-class-a). Two deserve code here, and a
third — `todolists.update`'s leading-dot `.init` shape — is under
[Compile errors](#todolistsupdate-is-a-merge-safe-composite-574-628) because
every other shape of that call does fail to build.

### A cancelled request now throws raw (#568)

```swift
do { _ = try await account.projects.list() }
catch let error as BasecampError { report(error) }   // no longer matches
catch is CancellationError { … }
catch let error as URLError where error.code == .cancelled { … }
```

The classifier looks *through* `BasecampError.network(cause:)`, bounded to 8
links, so a custom `Transport` that wraps `URLError(.cancelled)` in `.network`
is treated as cancellation too — and that wrapped shape, which used to be
retried, is now terminal. The upside: cancellation no longer burns the retry
budget on a request the caller abandoned.

### A custom `Transport`'s own `.network` error is now retried (#592)

v0.12.0 failed any `BasecampError` out of the transport on sight. Main routes
`.network` to the retry branch: up to `maxAttempts` calls where you previously
got one, and the final error is your own rather than a re-wrapped
`BasecampError.network(message: "Network error", cause:)`. To keep an error
terminal, throw a non-network case. A single backoff sleep is now capped at 30 s
plus jitter.

## Compile errors

### `BasecampError.validation` gained a fifth associated value (#549)

```swift
case .validation(let message, let status, _, _, let fieldErrors):
    print("Validation (\(status)): \(message)")
    for (field, messages) in fieldErrors ?? [:] { … }
```

The case is now
`validation(message: String, httpStatus: Int, hint: String?, requestId: String?, fieldErrors: [String: [String]]?)`.
Add one more `_` to every match and every construction — or better, stop matching
the case and read the new `error.fieldErrors` property, defined on every
`BasecampError` (nil for all other shapes), which will not move again when a case
gains a sixth value.

### `TodolistGroup` and `TodolistOrGroup` are gone (#628)

```swift
let list = try await account.todolists.get(id: 987654)   // Todolist, not an envelope
if list.groupPositionUrl != nil { /* …and it is a group */ }
```

`Todolist` is a strict superset of `TodolistGroup`'s 24 members. The old
arm-unwrapping code was already dead: `TodolistOrGroup` was
`struct { var todolist: Todolist?; var group: TodolistGroup? }` with synthesized
`Codable`, so decoding bc3's flat body found neither key, left both nil via
`decodeIfPresent`, and reported success. Both arms were nil for every real
response.

### `Todolist.description` is now `let description: String` (#628)

Drop the optional handling; a description-less list reads back as `""`. In
`Todolist` literals, `description:` moves up into the required block (the emitter
sorts required members first) and loses its default. Add `"description"` to any
`URLProtocol` stub or cassette or decoding throws. One new member is optional and
purely additive: `groupPositionUrl`. The other two new members, `color` and
`commentsAppUrl`, are required — see the next section.

### `Todolist.color` and `.commentsAppUrl` are new *and* required (#637)

```swift
public let color: String?           // required, but nullable
public let commentsAppUrl: String   // required and non-optional
```

Neither member existed on `Todolist` at v0.12.0 — both arrived with #628 earlier
in this release, and #637 landed them in the required block rather than the
defaulted one. So this is not an optional member turning required; it is two new
members every `Todolist(...)` literal must pass from the start. The wire is
unchanged: bc3 has always emitted both keys, which is why they are required.

The decoder distinction matters for fixtures. `color` is required **and
nullable**, so the generator emits `try container.decode(String?.self, forKey:
.color)` — an explicit `"color": null` decodes fine, and only a **missing** key
throws. `commentsAppUrl` is required and non-nullable
(`decode(String.self, forKey:)`), so it rejects both null and absence. Fixtures
rendering `"color": null` need no change; fixtures omitting either key do.

### `UpdateTodolistOrGroupRequest.name` is required (#574)

Not a new wire restriction — bc3 presence-validates the attribute, so a body
omitting `name` was always a 422. If you do not have the current name to hand,
that is the signal to use the merge-safe path.

### `todolists.update` is a merge-safe composite (#574, #628)

```swift
let merged = try await account.todolists.update(id: 987654, req: UpdateTodolistRequest(name: "Launch Tasks"))
let replaced = try await account.todolists.replace(id: 987654,
    req: UpdateTodolistOrGroupRequest(description: current.description, name: "Launch Tasks"))
let edited = try await account.todolists.edit(id: 987654) { $0.name = "🚨 " + $0.name }
```

**One shape stays silent:**
`_ = try await account.todolists.update(id: 1, req: .init(name: "x"))` compiles
unchanged, because leading-dot inference resolves `.init` against whichever type
the parameter has and both expose `init(description:name:)`. That call silently
becomes two requests with preserve-on-omission semantics.

New pre-write failures on `update`/`edit`: a read-back that does not decode is
wrapped as `BasecampError.api`, and a read-back with an empty `name` throws
before any write.

### `ScheduleEntry.allDay`, `.endsAt`, `.startsAt` are non-optional (#632)

Remove the optional binding. All three move into the required init block and
lose their defaults. New optional members: `highlighted` and `joinUrl` — the join
link. **The request spells the same thing `url`.**

### `reports.upcoming` takes two required arguments and returns reduced types (#648)

```swift
// v0.12.0
let r = try await account.reports.upcoming(options: UpcomingReportOptions(windowStartsOn: a))
if let entries = r.scheduleEntries { … }

// v0.13.0
let r = try await account.reports.upcoming(windowStartsOn: a, windowEndsOn: b)
for entry in r.scheduleEntries { … }        // no longer optional
```

Four separate build failures, and they land in this order:

- **`UpcomingReportOptions` no longer exists** — it was a `public struct`
  declared inline in `ReportsService.swift`, not under `Models/`, so grep for the
  name rather than for a file. Both window bounds are now required positional
  labels; bc3 has always required them.
- **`Assignable` is deleted** (`Generated/Models/Assignable.swift` is gone), and
  its replacement `UpcomingAssignable` spells the field `content`, not `title`.
  `assignable.title` is *value of type 'UpcomingAssignable' has no member
  'title'* — not a silent nil. bc3 never sent `title`; the old model was fiction.
- **The three envelope arrays went `var … ?` to `let …`** —
  `scheduleEntries`, `recurringScheduleEntryOccurrences` and `assignables` are
  non-optional, so `if let` on any of them is *initializer for conditional
  binding must have Optional type*.
- **Five more new models** carry the reduced shapes:
  `UpcomingScheduleEntry`, `UpcomingScheduleBucket`, `UpcomingSchedulePerson`,
  `UpcomingAssignableParent`, `UpcomingAssignableCompletion`.

This is a fix in the strict sense: at v0.12.0 the call threw
`DecodingError.keyNotFound` on `bucket.type` for *any* non-empty window, so the
old signature could not return a populated result at all.

### Nine operations gained `bucketId:` (#619), three were removed (#619)

`campfires.{listChatbots, getChatbot, createChatbot, updateChatbot,
deleteChatbot}`, `clientApprovals.list`, `clientCorrespondences.list`,
`clientReplies.{get, list}` all take a leading `bucketId: Int`.
`clientApprovals.get(approvalId:)` and
`clientCorrespondences.get(correspondenceId:)` stay flat.

Removed: `recordings.get(recordingId:)` (no replacement — see
[Recordings: reading any recording by id](#recordings-reading-any-recording-by-id)),
`todos.trash(todoId:)` (→ `recordings.archive(recordingId:)` to preserve
behaviour, `recordings.trash(recordingId:)` to actually trash), and
`forwards.createReply` with `CreateForwardReplyRequest` (no supported
replacement — see [Known gaps](#there-is-no-raw-wire-migration-path);
`listReplies`/`getReply` are unaffected).

## Behavioural

- **`documents.update` and `schedules.updateEntry` are merge-safe composites** —
  see Silent. For schedule entries, the two-tier rule is: full-state fields
  (`summary`, `startsAt`, `endsAt`, `description`, `allDay`) are resent from the
  read-back when you pass nil, so nil means untouched — but what an explicit
  value does is per field, not a uniform clear. `description` is the only one
  `""` clears; `""` on `summary` is accepted and reads back `"Untitled"`;
  `startsAt`/`endsAt` cannot be cleared at all (bc3
  `validates_presence_of :starts_at, :ends_at`) and take a bare date or a
  timestamp to match `allDay`, which is a `Bool?` — `*bool` in Go, `boolean`
  in TypeScript — so `""` does not typecheck for it in any SDK. Carve-outs
  (`participantIds`, `url`, `highlighted`) are omitted entirely when nil so bc3
  preserves them, and `[]`, `""` and `false` clear them respectively; the
  fourth, `notify`, is a send directive rather than state — omitted when nil,
  nothing to clear. Recurring entries are out of reach on this route — bc3
  302-redirects both show and update for them.
- **`downloadURL`'s first hop now makes three attempts (#563)**, retrying network
  errors plus `{429, 502, 503, 504}` — never 500. Every attempt is
  authenticated; the signed second hop is still exempt. There is no public
  numeric knob: `DownloadURL` is deliberately absent from `behavior-model.json`.
  `enableRetry: false` collapses it to one attempt.
- **`cards.update` is a single PUT (#647).** The signature is byte-identical and
  `DueDate.preserve` still exists — it now omits the key instead of fetching the
  card and resending the value, so a call that used to make two requests and emit
  two hook events makes and emits one. `.clear` sends `"due_on": ""`. See
  [Cards: the due-date fix](#cards-the-due-date-fix).

---

# TypeScript

TypeScript catches most of this at build time. The exception is the error path —
at v0.12.0 every error from a generated service call carried the HTTP status text
rather than the server's message, and fixing that silently changed every message
string you might be matching on.

## Silent

See [class A](#typescript--9-class-a). Two details on `fieldErrors`
that bite:

```ts
catch (e) {
  // fieldErrors is a NULL-PROTOTYPE object
  e.fieldErrors.hasOwnProperty("color");   // TypeError: not a function
  Object.hasOwn(e.fieldErrors, "color");   // use this
  for (const [field, messages] of Object.entries(e.fieldErrors ?? {})) markInvalid(field, messages);
}
```

It is `undefined` for every status other than 400/422 even when the body carries
an `errors` key, and `BasecampError.toJSON()` gained a `fieldErrors` key — a diff
in serialised-error snapshot tests.

## Compile errors

### Nine operations gain a leading `bucketId` (#619)

```ts
await client.campfires.listChatbots(bucketId, campfireId);
await client.campfires.createChatbot(bucketId, campfireId, { serviceName: "deploybot" });
await client.campfires.getChatbot(bucketId, campfireId, chatbotId);
await client.campfires.updateChatbot(bucketId, campfireId, chatbotId, { … });
await client.campfires.deleteChatbot(bucketId, campfireId, chatbotId);
await client.clientApprovals.list(bucketId);
await client.clientCorrespondences.list(bucketId, { sort: "created_at" });
await client.clientReplies.list(bucketId, recordingId);
await client.clientReplies.get(bucketId, recordingId, replyId);
```

Watch `clientCorrespondences.list` — the old options object slides into the new
`bucketId` slot and reports TS2345, not TS2554. `campfires.list/get/listLines/
createLine` and the two flat client-side reads are deliberately untouched.

### `todos.trash()`, `recordings.get()` and `forwards.createReply()` removed (#619)

```ts
await client.recordings.archive(todoId);  // what todos.trash actually did
await client.recordings.trash(todoId);    // what its name promised
const recordings = await client.recordings.list("Todo", { bucket: [projectId] });
```

Drop the `CreateReplyForwardRequest` import — tsc suggests `CreateUploadRequest`,
which is unrelated noise. `forwards.createReply()` has no supported replacement;
see [Known gaps](#there-is-no-raw-wire-migration-path).

### One flat `Todolist` replaces `Todolist`, `TodolistGroup` and the `TodolistOrGroup` envelope (#628)

```ts
// before
const r = await client.todolists.get(id);
const list = "todolist" in r ? r.todolist : r.group;

// after
const list = await client.todolists.get(id);   // Todolist
const isGroup = list.group_position_url !== undefined;  // a list has groups_url instead
```

Only the *else* arm errors: `"todolist" in r` narrows `r` to
`Todolist & Record<"todolist", unknown>`, so `r.todolist` typechecks as `unknown`
and is silent.

The v0.12.0 envelope was fiction — bc3 has always returned the flat record, so
`"todolist" in r` was already false at runtime and `r.group` was already
`undefined`. Nobody's narrowing ever worked.

If you *build* group objects, the flat `Todolist` is a strict superset of the old
`TodolistGroup`, but it requires two members `TodolistGroup` did not have: add
`description: ""` and `description_attachments: []`.

### `Todolist.description` is now required (#628)

Construction sites only (TS2741). Readers are unaffected. Also new and optional:
`group_position_url`.

### `Todolist.color` and `.comments_app_url` are new *and* required (#637)

Construction sites only, again — TS2741 for each missing member, on top of the
`description` one above. Both members are new in this release (#628) and
required from the start (#637), so nothing you wrote against v0.12.0 referenced
them. Readers gain certainty rather than losing it: `comments_app_url` is
`string`, and `color` is `string | null`, so it is always **present** but may be
null. `null` is the
ordinary case for a group, so `list.color.toUpperCase()` still throws — narrow
with `list.color?.toUpperCase()` or an explicit null check. The wire is
unchanged; bc3 has always emitted both keys.

### `UpdateEntryScheduleRequest` → two types (#632)

`UpdateScheduleEntryRequest` (merge-safe; every field optional, plus `url?` and
`highlighted?`) and `ReplaceEntryScheduleRequest` (full replace; `startsAt` **and**
`endsAt` required, guarded by `Errors.validation("Starts at is required")` before
the request leaves). Most callers want the first — it is a superset of the old
field set, so the object literals need no change.

### `ScheduleEntry.starts_at`, `.ends_at`, `.all_day` are required (#632)

Construction sites only. New optional members: `join_url` (the video-call link —
read this, **not** `url`, which is the entry's own API URL) and `highlighted`.
Note `starts_at` is a bare date (`"2026-06-01"`) for an all-day entry and a full
timestamp otherwise; round-trip it verbatim.

### `reports.upcoming()` takes two required arguments and returns reduced types (#648)

```ts
// v0.12.0
const r = await client.reports.upcoming({ windowStartsOn: a, windowEndsOn: b });

// v0.13.0
const r = await client.reports.upcoming(a, b);
```

`upcoming()` with no arguments is TS2554 (*Expected 2 arguments, but got 0*);
passing the old object literal is TS2345, because the first parameter is now a
`string`. **`UpcomingReportOptions` is deleted** — it was exported from
`src/generated/services/reports.ts` but never re-exported from `src/index.ts`, so
only a deep import references it by name.

`components["schemas"]["Assignable"]` is gone, replaced by `UpcomingAssignable`
(and `UpcomingScheduleEntry`, `UpcomingScheduleBucket`, `UpcomingSchedulePerson`,
`UpcomingAssignableParent`, `UpcomingAssignableCompletion`). Two consequences:

- `assignable.title` no longer exists — the field is `content`. bc3 has always
  sent `content`, so this is the model catching up with the wire, not a loss.
  TypeScript reports it; **plain JS or a value you widened to `any` gets
  `undefined`, exactly as it already did at v0.12.0.**
- The three envelope arrays — `schedule_entries`,
  `recurring_schedule_entry_occurrences`, `assignables` — went from optional to
  required, so `r.schedule_entries?.map(…)` still compiles but the `?.` is now
  dead, and code that narrowed on their absence has an unreachable branch.

### The exported `paths` type lost nine route keys and re-typed two 422 bodies (#619, #586, #549)

Only affects code that types itself off the root `paths` export. The trap is the
five **removed operation slots** (`TrashTodo`, `GetRecording`,
`CreateForwardReply`, `UpdateDocument`, `UpdateScheduleEntry`): their path keys
survive because a sibling verb still lives there, so
`paths["/todos/{todoId}"]["delete"]` resolves to `never | undefined` and compiles
clean. Grep for those five names rather than trusting tsc. The 422 re-tags are
exactly `UpdateMyNote` and `UpdateMyPreferences`.

### Five `Identity` and `AuthorizedAccount` fields became optional (#681)

Five fields went from required `string` to optional:
`Identity.firstName`, `.lastName`, `.emailAddress`, `AuthorizedAccount.product`
and `AuthorizedAccount.appHref`. Under `strictNullChecks`, anything assigning one
to a `string` or calling a method on it is now a compile error:

```ts
// v0.12.0 — compiled
const email: string = info.identity.emailAddress;
const initial = info.identity.firstName.charAt(0);

// main — TS2322 / TS18048 ("possibly undefined")
const email: string = info.identity.emailAddress ?? "";
const initial = info.identity.firstName?.charAt(0) ?? "";
```

This is a **correction, not a restriction.** Those fields are Launchpad's. bc3
serves its own `GET /authorization.json` from a different template, and it emits
`identity.id` and nothing else of the identity, and no `product` or `app_href` on
accounts. You reach that document by passing `endpoint:` to
`authorization.getInfo()` — the documented way to point at a BC5 issuer — and at
v0.12.0 all five were typed `string` and arrived `undefined`. The type was
lying; it now describes both issuers.

`appHref` is the one to grep for rather than reason about. `discoverIdentity()`
coerced a missing `app_href` to `""` while `AuthorizationService` typed it
required — so at v0.12.0 the same field was already reaching consumers as an
empty string from one call site and as `undefined` from the other, and only the
latter was a type error waiting to happen. It is now honestly optional on both.

`AuthorizedAccount.resource` (the RFC 8707 indicator, BC5 only) and a top-level
`AuthorizationInfo.scope` are new and optional, so they break nothing.

The same change lands on `discoverIdentity()`, which returns the same
`AuthorizationInfo`. It had already drifted from `AuthorizationService`'s copy of
this mapping — `app_href` was optional in one and required in the other — and
both now share one parser in `oauth/authorization-document.ts`.

Two behavioural changes ride along, neither of which the compiler will flag:

- **`expires_at` is read as epoch seconds when it arrives as a number.** bc3
  renders `@token.expires_at.to_i`. v0.12.0 passed that integer straight to
  `new Date()`, which reads it as *milliseconds* — so a token expiring in 2036
  parsed as a date in **1970**, and every "is my token still valid" check said
  no. A string is still parsed as ISO-8601, unchanged.
- **`filterProduct` no longer empties the list when the filter cannot apply.**
  A BC5 document carries no `product` on any account, so
  `getInfo({ filterProduct: "bc3" })` matched nothing and returned `[]` — while
  the accounts it was meant to filter existed and were what you needed the
  `href` from. When the document carries at least one account and *none* of them
  carries a `product`, the filter is now reported inapplicable: every account is
  returned and the new `AuthorizationInfo.productFilterApplied` is `false`. When
  at least one account does carry a `product` the filter applies exactly as
  before, so an empty result still means "nothing matched". An **empty** account
  list — what Launchpad returns for an identity with no currently accessible
  accounts — reports `applied: true`: the list is empty either way, and an empty
  list is no evidence that the issuer omits `product`.

Go gets the same `filterProduct` correction and the same two additive fields
(`AuthorizedAccount.Resource`, `AuthorizationInfo.Scope`, plus
`ProductFilterApplied`); its timestamp already decoded both spellings via
`FlexTime`. Nothing there is a compile break — Go's fields were already
zero-valued rather than required. Ruby and Python return the raw document
unchanged. See `spec/api-gaps/bc5-authorization-document-shape.md`.

## Behavioural

- **`todolists.update()` is merge-safe; the one-shot replace is
  `todolists.replace()` (#574).** Nothing to change to compile. Four decisions:
  two requests per call; pass `description: ""` if you relied on
  omission-clears (`replace()` requires `name`); `update`/`edit` now throw a
  statusless `BasecampError` with code `api_error` on a malformed read-back; and
  `update(id, { name: "" })` — which v0.12.0 happily PUT and let bc3 422 — now
  throws `Errors.usage("todolist name must not be empty")` locally.
- **`documents.update()` is merge-safe; `documents.replace()` is the one-shot
  (#601).** `UpdateDocumentRequest` keeps its exact shape.
- **`schedules.updateEntry()` is merge-safe with a four-field carve-out (#632).**
  Full state, always resent: `summary`, `startsAt`, `endsAt`, `description`,
  `allDay`. Carve-outs, sent only when the key is present on your object:
  `participantIds`, `url`, `highlighted`, `notify`. **Addressedness is property
  presence, not truthiness** — the runtime test is
  `Object.prototype.hasOwnProperty.call`, so a `{...maybeUndefined}` spread
  carrying an explicit `undefined` counts as addressed. `editEntry` tracks
  carve-outs by *setter invocation* via a Proxy, so `e.url = e.url` does send the
  join link.
- **`todos.update()` and `todos.edit()` now throw on a malformed read-back
  (#597).** v0.12.0's `?? ""` coalesced only null/undefined; a wrong-typed field
  rode into the replacement PUT. The new error is statusless,
  `code === "api_error"`, `retryable === false`, and never reaches the wire.
  `cards.update()` was in this set and is no longer — see the next bullet.
- **`cards.update()` is a single PUT (#647).** `UpdateCardRequest` is unchanged
  and nothing in your build moves. A call leaving `dueOn` unaddressed used to
  fetch the card first; it no longer does, so it costs one request and one hook
  event instead of two, and `dueOn: null` goes on the wire as `""`. This also
  retires the #597 guard on this method — `writableString` is not invoked for
  Cards any more, because there is no read-back to validate. See
  [Cards: the due-date fix](#cards-the-due-date-fix).

---

# Python

Python has no compile step: every one of these lands at runtime, in production,
on the first call that takes that branch. The package ships `py.typed`, so
mypy/pyright catch the signature changes if you type-check — untyped code finds
out on the call.

## Silent

See [class A](#python--8-class-a), which now includes the three merge-safe
composites and the cards collapse — all four have byte-identical keyword sets
and no signal of any kind.

One correction worth knowing if you saw an earlier draft: at v0.12.0, a body like
`{"error": {"code": 7}}` did not "hand you the dict" — it raised
`AttributeError: 'dict' object has no attribute 'encode'` inside
`error_from_response` on 400/422/404 and the generic else. Only 401/403 returned
the dict. On main all of those return the clean default. That half is a crash
fix.

## Runtime errors

### Nine operations now require `bucket_id` (#619)

```python
bots      = account.campfires.list_chatbots(bucket_id=project_id, campfire_id=campfire_id)
approvals = account.client_approvals.list(bucket_id=project_id, sort="created_at")
reply     = account.client_replies.get(bucket_id=project_id, recording_id=rec_id, reply_id=reply_id)
```

`TypeError: missing a required argument: 'bucket_id'` on all nine and their async
twins. `client_approvals.get(approval_id=…)` and
`client_correspondences.get(correspondence_id=…)` are unchanged — do not add
`bucket_id` there.

### `todos.trash()` removed — and it archived (#619)

```python
account.recordings.archive(recording_id=todo_id)  # preserves what you had
account.recordings.trash(recording_id=todo_id)    # a real change to your data
```

Decide per call site; do not sed one into the other.

### `recordings.get()` removed (#619)

No generic recording read remains. Use `account.todos.get(todo_id=…)` /
`messages.get` / `documents.get`, or enumerate with
`account.recordings.list(type="Todo", …)`. See
[Recordings: reading any recording by id](#recordings-reading-any-recording-by-id).

### `forwards.create_reply()` removed, with `CreateForwardReplyRequestContent` (#619)

No supported replacement — see
[Known gaps](#there-is-no-raw-wire-migration-path). Reads are unaffected:
`forwards.list_replies` and `forwards.get_reply` remain.

### `TodolistGroup` is gone (#628)

```python
from basecamp.generated.types import Todolist

def render(item: Todolist) -> str:
    if "group_position_url" in item:   # a group; a plain list carries groups_url
        return group_label(item)
    return item["description"]         # now required and never null
```

Discriminate structurally, never on `type` — it reads `"Todolist"` for a group
and a list alike. `description` moved from `NotRequired[str]` to required `str`;
the `.get(..., "")` guard is dead. `description_attachments` did **not** change —
it was already required.

Two more members are required, but unlike `description` they are also new:
`color` (`str | None`) and `comments_app_url` (`str`) did not exist on the
v0.12.0 `Todolist`, arriving with #628 and landed as required by #637. Note the
asymmetry — `color` is always **present** but may be `None`, so `item["color"]`
is safe while `item["color"].upper()` is not.

Everything else about this is silent in Python: `basecamp/generated/types.py` is
imported by nothing in the SDK and every generated service method is annotated
`-> dict[str, Any]`. There is no decoder to throw.

### `reports.upcoming()` requires both window bounds (#648)

```python
# v0.12.0
def upcoming(self, *, window_starts_on: str | None = None, window_ends_on: str | None = None) -> dict[str, Any]
# v0.13.0
def upcoming(self, *, window_starts_on: str, window_ends_on: str) -> dict[str, Any]
```

Both are now required keyword-only arguments, on the sync method and its async
twin. A call that omits either raises
`TypeError: upcoming() missing 1 required keyword-only argument: 'window_ends_on'`
at call time — where v0.12.0 reached bc3 and came back a 400. bc3 has always
required both.

The return type is unchanged (`dict[str, Any]`; Python never decodes into the
TypedDicts at runtime), so **nothing about reading the result changes at
runtime.** What changes is the static picture: `Assignable` is deleted from
`basecamp.generated.types` and replaced by `UpcomingAssignable` and five
siblings, and the envelope's three members went `NotRequired[list[...]]` to
required. `from basecamp.generated.types import Assignable` is an `ImportError`;
everything else here is mypy/pyright-only. In particular
`result["assignables"][0]["title"]` was already a `KeyError` at v0.12.0 — bc3
never sent `title` — so #648 changes nothing about it.

### With `max_retries` 0 or 1, a 401 no longer refreshes the token on reads (#571)

```python
# v0.12.0: the refresh replay lived inside _single_request and was UNCOUNTED
client = Client(token_provider=oauth_provider, config=Config(max_retries=1))
account.projects.get(project_id=1)   # 401 → refresh → replay → 200

# main: the replay is a request on the attempt budget, checked BEFORE refresh()
client = Client(token_provider=oauth_provider, config=Config(max_retries=2))
account.projects.get(project_id=1)   # 401 → refresh → replay → 200
```

Measured on main: `max_retries=0` → `AuthError`, refreshes=0, one request.
`max_retries=1` → same. `2` and `3` → OK, refreshes=1. At v0.12.0 all four
succeeded.

If you set `max_retries` (or `BASECAMP_MAX_RETRIES`) to 0 or 1 **and** use a
refreshable token provider, raise it to at least 2. Reads only: mutations bypass
the retry loop and keep the uncounted replay.

## Behavioural

- **`todolists.update()` is a merge-safe GET+PUT (#574).** Signature identical.
  Hooks now observe `GetTodolistOrGroup` then `UpdateTodolistOrGroup`. Four
  things move: two round-trips; `ApiError` when the GET body is not a dict or
  `name`/`description` is absent/null/non-string/(for name) empty; `UsageError`
  (not `ApiError`) when *you* pass a non-string, because `_caller_string` owns
  caller provenance and `_writable_string` owns response provenance; and
  clear-by-omission no longer works — pass `description=""`.
  `replace(id=…, name=…)` is the destructive PUT and `name` is now mandatory.
- **`documents.update()` is a merge-safe GET+PUT (#601).** `replace()` keeps both
  params optional here, so omitting `title` is not a 422 but a 200 that leaves
  the document reading back as "Untitled".
- **`schedules.update_entry()` is merge-safe (#632).** Every v0.12.0 keyword still
  binds. Two new keywords: `url=` (the join link) and `highlighted=`. Those two
  plus `participant_ids` and `notify` are addressed-only carve-outs: they reach
  the wire only if you pass them, and `""`/`[]`/`False` is an explicit clear.
  **Asymmetry:** you write the join link as `url=` but read it back as
  `join_url` — the response's own `url` is the entry's API URL, and echoing it
  into `url=` overwrites the join link. `replace_entry` now requires `starts_at`
  and `ends_at`.
- **`page` selects a page (#617).** Proven with a mock transport that always
  returns a next link: v0.12.0 `get_everything_open_todos(page=3)` issued 10,000
  requests (the `max_pages` cap) starting at `?page=3`; main issues exactly one
  and reports `meta.truncated=True`. Scope is 17 sync methods and their async
  twins. `page=True` is explicitly rejected as a selector (bool subclasses int).
- **`cards.update()` is a single PUT (#647).** Keyword set identical. A call
  leaving `due_on` unaddressed used to run `self.get(card_id=card_id)` first and
  no longer does — one request and one hook event instead of two — and
  `due_on=""` is now the clear encoding. The #597 `writable_string` guard is no
  longer reached on this method, because there is no read-back to validate. See
  [Cards: the due-date fix](#cards-the-due-date-fix).

---

# Ruby

Ruby's breaks are all runtime, and one of them changes when your list methods hit
the network — `list` now performs a request at call time instead of on first
iteration, so a `rescue` placed around only the loop stops catching.

## Silent

### `page:` returns exactly that page (#617)

```ruby
# v0.12.0, against a 4-page stub
drafts = account.drafts.list_my_drafts(page: 2).to_a
#   requests: ?page=2, ?page=3, ?page=4      items: [{id=>2},{id=>3},{id=>4}]

# main, same stub
drafts = account.drafts.list_my_drafts(page: 2).to_a
#   requests: ?page=2                        items: [{id=>2}]
```

There is no single call for "everything from page 2 onward" any more. Drop
`page:` and slice, or drive the loop yourself. Note that six list methods gained
only `max_items:` and no `page:` at all: `campfires.list_chatbots`,
`checkins.answerers`, `message_types.list`, `people.list_pingable`,
`uploads.list_versions`, `webhooks.list`.

### `max_retries: 0` now sends one request where it sent none (#656)

```ruby
# v0.12.0 — max_attempts was @config.max_retries, i.e. 0, so the loop broke
# before single_request was ever called
client = Basecamp::Client.new(..., max_retries: 0)
client.get_absolute(url)
#   requests: (none)   raises Basecamp::ApiError, "Request failed after 0 attempts"

# main — the cap is floored at one attempt on every path
client.get_absolute(url)
#   requests: 1
```

**Narrow, and worth reading the scope before auditing anything.** Two conditions
have to hold together:

- `max_retries` must be **0**. For any value ≥ 1 the new expression
  `[@config.max_retries, 1].max` is byte-identical to the old one.
- The GET must be **ungoverned** — carrying no operation ID. Every one of the
  249 operations in `metadata.json` declares a retry block, so this is not "an
  operation without a policy"; it is a call site that passes no `operation:`.
  In practice that means `Http#get_absolute` and the Launchpad authorization
  fetch it backs, plus `AccountClient#get` / `Http#get` when *you* call them
  without naming an operation.

Mutations were never affected — they never entered the retry loop — and the
download hop was already floored. If you had `max_retries: 0` standing in for a
kill switch on those escape hatches, it is not one any more.

### `ValidationError#message` changed; `#field_errors` is new (#541, #549)

`e.message == "Request failed"` stops matching. Ruby is unaffected by the
cross-SDK "400 now maps to validation" note — `Basecamp.error_from_response(400, …)`
returned `ValidationError` on both trees. A latent bug also disappears: a 422
whose body was a bare JSON array used to raise
`TypeError: no implicit conversion of String into Integer` out of
`error_from_response`; it now yields a clean `ValidationError`. A
`rescue TypeError` around error handling is dead code.

### `Draft#scheduled_posting_at` and `MyNote#created_at`/`#updated_at` decode to `Time` (#560)

```ruby
draft.scheduled_posting_at.start_with?("2026")  # NoMethodError
Time.parse(draft.scheduled_posting_at)          # TypeError
"#{draft.scheduled_posting_at}"                 # "2026-01-02 03:04:05 UTC", was "2026-01-02T03:04:05Z"
draft.scheduled_posting_at.iso8601              # the old string
```

These are the only three decoder changes in the window. `parse_datetime` silently
rescues to nil, so there is no decode failure to catch. Blast radius is narrow —
no service method returns a `Basecamp::Types::` object.

## Runtime errors

### `bucket_id:` on nine operations (#619)

```ruby
account.campfires.list_chatbots(bucket_id: 2085958499, campfire_id: 1069479351)
account.campfires.create_chatbot(bucket_id: …, campfire_id: …, service_name: "deploybot", command_url: …)
account.campfires.get_chatbot(bucket_id: …, campfire_id: …, chatbot_id: …)
account.campfires.update_chatbot(bucket_id: …, campfire_id: …, chatbot_id: …, service_name: …)
account.campfires.delete_chatbot(bucket_id: …, campfire_id: …, chatbot_id: …)
account.client_approvals.list(bucket_id: …, sort: "created_at")
account.client_correspondences.list(bucket_id: …)
account.client_replies.list(bucket_id: …, recording_id: …)
account.client_replies.get(bucket_id: …, recording_id: …, reply_id: …)
```

`ArgumentError: missing keyword: :bucket_id` the first time each line executes —
so a call site behind a rarely-taken branch stays broken until it runs.
`client_approvals.get(approval_id:)` and
`client_correspondences.get(correspondence_id:)` stay flat.

### Three removals (#619)

`account.todos.trash` → `account.recordings.archive(recording_id:)` to preserve
behaviour, or `recordings.trash(recording_id:)` to actually trash.
`account.recordings.get` → the type-specific getter or `recordings.list(type:)`.
`account.forwards.create_reply` → nothing; there is no supported replacement
(see [Known gaps](#there-is-no-raw-wire-migration-path)) and `list_replies` is
unaffected.

### `Basecamp::Types::TodolistGroup` no longer exists (#628)

`NameError` at first reference. Use `Basecamp::Types::Todolist`;
`Todolist.required_fields` gained `:description`, plus `:color` and
`:comments_app_url` — the latter two being members #628 added and #637 landed as
required, neither present at v0.12.0. `#to_h` changed with them: it used to end
in `.compact`, dropping every nil member, and now keeps `color` even when nil,
so a serialized todolist carries `"color" => nil` rather than omitting the key. Two parallel changes bite
identical code: `ScheduleEntry.required_fields` gained `:all_day`, `:ends_at`,
`:starts_at`, and `ScheduleEntry` gained `#highlighted` and `#join_url`. Blast
radius is narrow — **no SDK service method returns a `Types::` object**; the
service layer returns raw Hashes. This only bites code that constructs these
value objects itself.

### `reports.upcoming` requires both window bounds (#648)

```ruby
# v0.12.0
def upcoming(window_starts_on: nil, window_ends_on: nil)
# v0.13.0
def upcoming(window_starts_on:, window_ends_on:)
```

`account.reports.upcoming` with either omitted raises
`ArgumentError: missing keywords: :window_starts_on, :window_ends_on` at call
time. bc3 has always required both, so v0.12.0's defaults produced a 400.

The return value is unchanged — a raw `Hash` — so **reading the result behaves
exactly as it did.** `result["assignables"][0]["title"]` was `nil` at v0.12.0
because bc3 sends `content`, and it is `nil` now for the same reason.
`Basecamp::Types::Assignable` is deleted (`NameError` at first reference) in
favour of `Basecamp::Types::UpcomingAssignable` and five siblings, but as with
the other `Types::` classes, no service method returns one — this only bites code
that constructs them itself.

### A refreshable 401 no longer replays when `max_retries` is 0 or 1 (#571)

```ruby
config = Basecamp::Config.new(max_retries: 2)   # was 1
client = Basecamp::Client.new(config: config, token_provider: oauth_provider)
```

Measured against a stub that 401s once then 200s: v0.12.0 succeeded at
`max_retries` 0, 1, 2 and 3 alike (two requests, one refresh). Main raises
`Basecamp::AuthError` with zero refreshes at 0 and 1, and succeeds from 2 up.
Only bites a refreshing provider (`OauthTokenProvider` or your own
`refreshable?`-true provider); `StaticTokenProvider` is unaffected and the
default is 3. Reads only — mutations bypass the retry loop.

## Behavioural

### List methods now request eagerly and return `ListEnumerator` (#557)

```ruby
# v0.12.0: fully lazy — 0 requests, 0 hooks until you iterate
enum = account.projects.list
begin
  enum.each { |p| … }          # auth/404 errors surfaced HERE
rescue Basecamp::NotFoundError => e
end

# main: page 1 is fetched inside the call
begin
  enum = account.projects.list  # 1 request, hooks=[start, page:1]; errors surface HERE
  enum.meta.total_count         # X-Total-Count, available already
  enum.each { |p| … }
rescue Basecamp::NotFoundError => e
end
```

Move the `begin` above the list call. Stop building enumerators you may not
iterate — construction now costs a request and emits an `on_operation_start` that
never gets a matching `on_operation_end` if you never iterate.
`ListEnumerator < Enumerator`, so `each`/`next`/`take`/`first`/`lazy`/`to_a` are
unchanged; only `.class` assertions move. The total request count for a full
traversal is **unchanged** (page 1 is fetched once either way). Hook-driven
metrics need the most care: a re-enumerated list used to emit one start/end pair
per pass and now emits one pair total.

### Three merge-safe composites

- **`todolists.update` is GET+PUT (#574).** Wire trace on main:
  `GET /1/todolists/3` then
  `PUT /1/todolists/3 {"name":"New name","description":"<div>keep me</div>"}`.
  `todolists.replace` is the old destructive PUT and `name:` is now required.
  `todolists.edit(id:) { |list| … }` is the read-modify-write form. New:
  `ApiError` when the GET body is not a Hash or `name`/`description` is
  missing/null/non-String/(for name) empty. Doc correction: `description` is
  writable for a todolist **group** too, contrary to v0.12.0's doc.
- **`documents.update` is GET+PUT (#601).** `documents.replace` carries the old
  signature exactly. `title` goes through `required_writable_string` (absent,
  null, non-String **or whitespace-only** is refused); `content` through
  `writable_string`.
- **`schedules.update_entry` is GET+PUT (#632).** Full-state fields resent:
  `summary`, `starts_at`, `ends_at`, `description`, `all_day`. Carve-outs omitted
  unless addressed: `participant_ids`, `url`, `highlighted`, `notify`. **Read the
  join link back as `join_url`, never as `url`** — `fields_from_entry` seeds its
  `url` member from `join_url` because the response's own `url` is the entry's
  API URL. Omitting `all_day:` no longer resets it to false. `replace_entry` now
  requires `starts_at:` and `ends_at:`.

### `todos.update`/`edit` refuse a malformed read-back (#597)

v0.12.0's `todo["content"] || ""` turned a `false` content into `""` and wrote it
back — erasing the field on a call that never mentioned it. It now raises
`Basecamp::ApiError` (statusless, `retryable: false`) before the PUT. Should
never fire against a healthy server; it fires instead of silently corrupting the
record when one misbehaves. `cards.update` was in this set at the time #597
landed and is no longer — see the next entry.

### `cards.update` is a single PUT and no longer reads first (#647)

Keyword set identical, so every call site binds unchanged. A call that left
`due_on` unaddressed used to fetch the card first; it no longer does, so it costs
one request and one hook event instead of two, and `due_on: ""` is now the clear
encoding — `compact_params` is `kwargs.compact`, so the empty string survives to
the wire where a `nil` would not. `MergeSafe.writable_string` is not reached on
this method any more, because there is no read-back to validate. See
[Cards: the due-date fix](#cards-the-due-date-fix).

### Two URLs changed (#586)

Loud in a stubbed suite (WebMock raises on an unregistered request), silent
against live bc3.

### `download_url`'s first hop retries and no longer sends `Accept` (#563)

```ruby
# v0.12.0 — one request, Accept: application/json, raised on a 503
response = http.get_no_retry(rewritten_url)

# main — up to three attempts, no Accept header at all
def get_download(url)
  request_with_retry(:get, url, retry_on: DOWNLOAD_RETRY_ON, accept: nil)
end
```

`DOWNLOAD_RETRY_ON` is `{429, 502, 503, 504}` plus network errors — never 500.
Two consequences, both silent against a live server:

- **Cassettes and stubs that match on `Accept` stop matching**, because the
  header is no longer sent at all. `accept: nil` is load-bearing:
  `request_headers` only sets `Accept` when it is non-nil.
- **Single-shot download stubs see more requests than they expect.** A stub that
  returns one 503 used to surface as an error and now gets retried.

The signed second hop is unaffected. This is the same change Python got, and it
is the one download-hop entry that does **not** apply to Go — Go's download path
already retried at v0.12.0.

---

# Kotlin

Kotlin catches the type work at compile time. The things to watch are decoder
throws on payloads your fixtures may not carry — including one that no signature
change announces at all — and one silent semantic change hidden behind a
hand-written compatibility shim.

## Silent

### `documents.update` stopped erasing omitted fields (#601)

`UpdateDocumentBody` was removed from the generator's `Types.kt` and re-declared
by hand in the **same package** (`com.basecamp.sdk.generated.services`, file
`generated-compat/UpdateDocumentBody.kt`) with the identical two nullable fields,
and `documents.update(id, body): Document` kept its exact signature. Your call
site compiles untouched and now issues `GetDocument` then `ReplaceDocument`.
`UpdateDocument` is gone from `generated/Metadata.kt`. Test doubles that stub
only the PUT now fail on the unstubbed GET.

```kotlin
import com.basecamp.sdk.generated.services.ReplaceDocumentBody
account.documents.replace(documentId, ReplaceDocumentBody(title = "Q3 plan"))  // old behaviour
account.documents.edit(documentId) { title = "🚨 $title" }
```

New failure mode: `update`/`edit` throw `BasecampException.Api` if the fetched
document has a blank title.

### `cards.update` stopped fetching the card first (#647)

The signature is unchanged. A call leaving `dueOn` null used to run
`get(cardId).dueOn` first and no longer does — one request and one hook event
instead of two — and `dueOn = ""` is now the clear encoding, since the generated
body builder drops only nulls. See
[Cards: the due-date fix](#cards-the-due-date-fix).

### Two URLs changed (#586), error composition changed (#541, #549)

See [class A](#kotlin--6-class-a-1-class-b). Two source-compatible widenings
ship alongside the error work: `BasecampException.Api(httpStatus: Int)` became
`Int? = null`, and `Validation` gained a trailing `fieldErrors` parameter with a
default — every existing construction still binds.

## Runtime errors

### `Todolist.description` became required and non-null (#628)

```
kotlinx.serialization.MissingFieldException: Fields [description, description_attachments]
are required for type with serial name 'com.basecamp.sdk.generated.models.Todolist',
but they were missing at path: $
```

That is the real message, captured by decoding v0.12.0's own group fixture
against main's model. Note it is **two** fields, not one:
`description_attachments` was already required on `Todolist` at v0.12.0, and the
old `TodolistGroup` had neither member — so a captured *group* payload is missing
both.

Re-record group payloads with `"description"` (a string, `""` for empty) and
`"description_attachments"` (an array, `[]` for none). Plain *todolist* fixtures
usually need nothing — v0.12.0's own `spec/fixtures/todolists/get.json` already
carried `"description": ""`.

**Two further members are required**, `color` and `commentsAppUrl`, both
declared without a default (#628 added them, #637 made them required before the
release shipped — neither existed at v0.12.0). They differ in nullability, and
the difference is exactly what your fixtures hit: `color` is `String?`, so an explicit
`"color": null` is accepted and only a *missing* key raises
`MissingFieldException`; `commentsAppUrl` is `String`, so it rejects null and
absence alike. A fixture already rendering `"color": null` is fine as-is.

A missing key gives `MissingFieldException`; an explicit `"description": null`
gives `JsonDecodingException`, because `description` is required and **not**
nullable. The client's `coerceInputValues = true` rescues neither. The throw
escapes as a raw `SerializationException` from
`todolists.get/replace/list/create` and `todolistGroups.list/create` —
`catch (e: BasecampException)` does not see it. The merge-safe
`todolists.update`/`edit` are the exception; they wrap it into
`BasecampException.Api`.

### A wrong-typed scalar no longer decodes into a `String` (#660)

```kotlin
// v0.12.0 — isLenient = true on the client-wide Json
// {"description": 42}     -> description == "42"
// {"description": false}  -> description == "false"

// v0.13.0 — isLenient is gone
// kotlinx.serialization.SerializationException
```

**Nothing in your build tells you.** No type, field or method signature moved;
the only change is one line of `Json { }` configuration in `BasecampClient`. That
`Json` backs every response decode in the SDK, so the scope is every
`String`/`String?` member on every model, not a named list of fields. `isLenient`
also relaxed other RFC-4627 rules — unquoted literals — so a body relying on that
laxity now fails too. Structural mismatches (`[]` or `{}` where a string is
declared) were already refused and are unchanged, as is `coerceInputValues`,
which stays: it rewrites an explicit null to a declared default and has nothing
to say about a scalar's type.

Two things to plan around:

- **The trigger is a present, populated, wrong-typed field.** Absence and
  explicit null behave exactly as they did, so a fixture that omits the field
  proves nothing. Re-record any cassette carrying a number or boolean in a string
  slot.
- **On a write, the mutation has already happened.** The throw is in the
  *response* decode, so `cards.update` issues its PUT, the card changes, and
  *then* it raises. And it raises a raw `SerializationException`, not a
  `BasecampException` — `catch (e: BasecampException)` does not cover it. The
  merge-safe `todolists.update`/`edit` are the exception; they wrap it as
  `BasecampException.Api`.

This is the fix for a real corruption path: under `isLenient`, a merge-safe
composite read `"description": 42`, got the string `"42"`, and wrote that
fabricated value back to a full-replace endpoint on a call that never mentioned
the field. The per-composite guard that fixed Python, Ruby and TypeScript in #597
could not see it, because the coercion happened inside the decoder.

### `ScheduleEntry.allDay`, `.startsAt`, `.endsAt` became required and moved (#632)

Same decoder throw for payloads that omitted them. The SDK's own
`spec/fixtures/schedules/entry_get.json` already carried all three, so this bites
hand-built JSON and cassettes recorded from reduced renderings, not the shipped
recordings.

The three fields also **moved from the tail of the constructor to positions
13–15**, so positional construction of a `ScheduleEntry` (test fakes) and
`componentN` destructuring past position 12 break at compile time. Switch to
named arguments. Treat `startsAt`/`endsAt` as opaque strings — a bare date for an
all-day entry, a full timestamp otherwise.

## Compile errors

### `TodolistGroup` is gone (#628)

```kotlin
import com.basecamp.sdk.generated.models.Todolist

val groups: ListResult<Todolist> = account.todolistGroups.list(todolistId)
val created: Todolist = account.todolistGroups.create(todolistId, CreateTodolistGroupBody(name = "Phase 1"))
```

The accessor, the method names and `CreateTodolistGroupBody` are unchanged.

### `todolists.get` returns `Todolist`, not `JsonElement` (#628)

Delete the hand-rolled `jsonObject[...]!!.jsonPrimitive.content` digging. There
is no `JsonElement` escape hatch on this method any more.

### `todolists.update` takes a different body; `replace` is the destructive PUT (#574, #628)

```kotlin
import com.basecamp.sdk.generated.services.UpdateTodolistBody

account.todolists.update(todolistId, UpdateTodolistBody(name = "Hardware"))     // merge-safe
account.todolists.edit(todolistId) { name = "🚨 $name" }
account.todolists.replace(todolistId, UpdateTodolistOrGroupBody(name = "Hardware", description = ""))
```

Same field names, both nullable, but null now means "leave alone".
`UpdateTodolistOrGroupBody.name` also became non-null and required, so
`UpdateTodolistOrGroupBody(description = "x")` no longer compiles. Hooks see
`GetTodolistOrGroup` then `UpdateTodolistOrGroup` — the wire operation name did
not change, so a hook keyed on those keeps firing but fires twice as often, and
an allowlist that omits `GetTodolistOrGroup` now denies the read half.

### `UpdateScheduleEntryBody` no longer exists (#632)

```kotlin
account.schedules.updateEntry(entryId, summary = "Weekly sync")
account.schedules.editEntry(entryId) { summary = "Weekly sync" }
account.schedules.replaceEntry(entryId, ReplaceScheduleEntryBody(
    summary = "Weekly sync",
    startsAt = "2026-08-10T09:00:00.000Z",   // now mandatory
    endsAt   = "2026-08-10T10:00:00.000Z",
))
```

Flatten the old body's fields into named arguments; declared order is `summary,
startsAt, endsAt, description, allDay, participantIds, url, highlighted, notify`.
Every argument is nullable and null means "do not address", so a call that used
to erase participants by omission now preserves them — clear deliberately with
`participantIds = emptyList()`, `url = ""`, `highlighted = false`.

### Nine operations gained a leading `bucketId` (#619)

`campfires.{listChatbots, createChatbot, getChatbot, updateChatbot,
deleteChatbot}`, `clientApprovals.list`, `clientCorrespondences.list`,
`clientReplies.{list, get}`. The new parameter is a `Long` in first position, so
a call passing the same number of arguments can bind wrongly and fail on a
*later* parameter — check each site rather than trusting the error text.
`listChatbots` did not gain a second overload, so the ambiguity break below does
not apply to it.

### Three operations removed (#619)

`recordings.get` (no replacement — see
[Recordings: reading any recording by id](#recordings-reading-any-recording-by-id)), `todos.trash`
(→ `recordings.trash(todoId)`, which is what the name promised;
`recordings.archive` is what the old call actually did), `forwards.createReply`
(no supported substitute — see
[Known gaps](#there-is-no-raw-wire-migration-path); `CreateForwardReplyBody` is
gone from `Types.kt` with no compat shim).

### `reports.upcoming` takes two required arguments and returns a typed result (#648)

```kotlin
// v0.12.0
suspend fun upcoming(options: GetUpcomingScheduleOptions? = null): JsonElement
// v0.13.0
suspend fun upcoming(windowStartsOn: String, windowEndsOn: String): UpcomingScheduleResult
```

Three build failures. `upcoming()` no longer has a default argument, so a bare
call is unresolved; `GetUpcomingScheduleOptions` is deleted from
`generated/services/Types.kt` (and from `options-param-order.json`); and the
return type is no longer `JsonElement`, so every `.jsonObject["schedule_entries"]`
navigation stops compiling. `assignable.title` is an unresolved reference — the
member is `content`, which is what bc3 has always sent.

`UpcomingScheduleResult` and its six models are `@Serializable` with
non-nullable required members, so a body missing any of them now throws
`MissingFieldException` where v0.12.0 handed back a `JsonElement` unconditionally.
That is deliberate, and it is the same fixture hazard as the two entries above.

### Untyped callable references to 22 list methods are now ambiguous (#617)

```kotlin
val fetch = account.documents::list   // Overload resolution ambiguity

val fetch: suspend (Long, PaginationOptions?) -> ListResult<Document> = account.documents::list
```

Each method now has two overloads: a primary taking the operation's own
`List…Options` (which carries `page`, non-nullable, no default) and a
source-compatibility overload keeping `PaginationOptions? = null`. Ordinary calls
— `list(id)`, `list(id, null)`, `list(id, PaginationOptions(maxItems = 50))` —
resolve unchanged. The 22: `boosts.listForRecording`, `boosts.listForEvent`,
`campfires.list`, `cards.list`,
`checkins.{reminders, listQuestions, listAnswers, byPerson}`,
`clientReplies.list`, `comments.list`, `documents.list`, `events.list`,
`forwards.listReplies`, `gauges.listGaugeNeedles`, `people.{list, listForProject}`,
`reports.{progress, personProgress}`, `timeline.projectTimeline`,
`todolistGroups.list`, `uploads.list`, `vaults.list`.

## Behavioural

- **`page` selects a page (#617)** — 17 operations, no build-time signal.
- **`downloadURL` retries hop 1 (#563)** — `DOWNLOAD_RETRY_ON = {429, 502, 503,
  504}` plus network errors, gated on `config.enableRetry` (default true) with
  `maxRetries` (default 3). A single-shot 503 mock now sees three requests. 500 is
  deliberately not retried.

---

# Coverage: corrected and re-scoped

**This section is about what did *not* ship.** The coverage work landed a revised
scope, not the originally planned one.

## #581/#582 — one route modelled, five retired as phantoms (#626)

Of the six routes tracked, only `DELETE /timesheet_entries/{id}` was a real gap.
It ships as `DestroyTimesheetEntry` (204, naturally idempotent; 403 when the
caller may not archive or trash the entry). The other five were **already
modelled at their flat spelling and were never missing**:

| Route | Already modelled as |
|---|---|
| `GET/PUT/DELETE /projects/{id}/gauge/needles/{id}` | `GetGaugeNeedle` / `UpdateGaugeNeedle` / `DestroyGaugeNeedle` |
| `GET /projects/{id}/recordings/{id}/timesheet` | `GetRecordingTimesheet` |
| `POST /projects/{id}/recordings/{id}/timesheet/…` | `CreateTimesheetEntry` |

bc3 draws each of those twice, both draws name the same controller action, and
bc3's own API tests assert the two return identical data. They surfaced in the
gap ledger only because the comparison key collapses a leading `/buckets/{id}`
and nothing else. Tracking them was a promise to ship six duplicate operations
across six SDKs for no reachable capability.

They now carry a `modeled_as:` disposition in `spec/bc3-route-allowlist.yml`, and
the disposition is **checked rather than asserted** — "we already model that at
the other spelling" is precisely the claim that shipped `ListForwards` and
`RepositionTodolistGroup` as 404s. The gate requires the named operation to
exist, share the verb, sit elsewhere, be documented at that elsewhere in bc3's
route table, and have this path with a *leading* scope removed — a suffix test,
not a subset test.

**Net: coverage moved by one operation, not by six.**

## Dock-door creation: deferred (#627)

`POST /buckets/{id}/dock/doors` is a real API route and keeps its registry
disposition. The blockers are cost, unchanged — now recorded as a closed decision
rather than an open question. It is **not modelled in v0.13.0**.

Its sibling, `GET /buckets/{id}/dock/doors/{id}`, moved to `out_of_scope`: it is
a redirector (`redirect_to @recording.door.url`), so modelling it would make a
credentialed client follow a redirect to a user-supplied third-party URL in four
of six transports that follow redirects by default — for a value
`ListRecordings` already returns as a plain field.

## Schedule-recurrence writes: deferred (#627)

What shipped is the pre-modelling gate, not the modelling. Recurrence writes
remain **unmodelled**. Reading the source at the pin corrected the ledger entry
twice: bc3 #12362 does not produce a wire-visible validation error — it makes
`valid?` false and the record takes the pre-existing silent-discard path, so
`week_instance: 0` returns 201 with a non-recurring entry — and the read side
does **not** already model `recurrence_schedule`; there is no such shape in
`spec/basecamp.smithy` or `openapi.json`, so absorption must add the output
structure too. The decision is now approvable rather than blocked.

---

# Known gaps

## There is no raw-wire migration path

`CreateForwardReply` was removed with nothing behind it. The flat route it
declared was never drawn; a bucket-scoped create does exist upstream, but it is
undocumented and has no upstream coverage, so it is not modelled here.

**Do not reach for the raw client to reinstate it.** Hand-building a path and
calling `Client`/`AccountClient` `Get`/`Post`/`Put`/`Delete` — or the equivalent
in any other SDK — gives up everything the generated operation owns: the path
and verb, the observability hooks, the retry and idempotency configuration,
response decoding, and the error mapping described throughout this guide. It
also pins your code to a route nothing in this repository tests, so it can break
without any signal from a release. The repository holds its own contributors to
the same rule ([AGENTS.md](AGENTS.md), "Never Do These" §4 and §5: never
construct API paths manually, never bypass the SDK).

If you need this operation, the fix is to model it: open an issue, or add the
bucket-scoped route to `spec/basecamp.smithy` and regenerate. That is a change
to the SDK, not a workaround inside your application.

The same applies to any other removal in this release. Where a supported
replacement exists — `recordings.archive` for `todos.trash`, the type-specific
getters for `recordings.get` — it is named in the per-SDK section. Where none
exists, that is stated plainly and no substitute is implied.

## Binary compatibility on the JVM and in Swift was not assessed

Everything in this guide is about **source** compatibility. Nobody measured
whether a binary compiled against v0.12.0 links against v0.13.0.

For Kotlin, [`kotlin/README.md`](kotlin/README.md) has always disclaimed binary
compatibility — default-argument and data-class synthetics make it infeasible to
promise. This release gives that disclaimer plenty of work: data-class `copy` and
`componentN` signatures changed, and `ScheduleEntry` moved three constructor
parameters into positions 13–15. **Recompile. Do not drop a v0.13.0 jar under a
binary built against v0.12.0** — you can hit `NoSuchMethodError` at runtime where
the source would have compiled clean.

That README's *source*-compatibility wording did change in this release, because
v0.13.0 broke it. It previously promised that 0.x public APIs evolve append-only,
so code compiles unchanged across minor versions, with one carve-out for
endpoints Basecamp withdraws. This release violates that repeatedly and
deliberately — `TodolistGroup` and `UpdateScheduleEntryBody` removed,
`Todolist.description` and three `ScheduleEntry` members made required, a leading
`bucketId` added to nine operations — and none of it is a withdrawn endpoint.
Each is a correction to a model that described bc3 wrongly. The policy now says
what the project actually does: append-only by default, but a minor version may
break source compatibility to fix the model, and when it does the breaks are
documented here and the release carries the `breaking` label.

There is deliberately no binary-compatibility-validator `.api` dump in `kotlin/`;
adding one would imply a guarantee the project does not make.

Swift has no equivalent written policy. The same caution applies for the same
reason: member ordering changed on `Todolist` and `ScheduleEntry`, memberwise
initializers moved parameters between the required and defaulted blocks, and the
SDK is distributed as source through SPM, so the ordinary consumer recompiles
anyway. If you vend a prebuilt `.framework` or an `.xcframework` built against
v0.12.0, rebuild it.

For a 0.x release this is an acceptable position — but it is a position, not an
oversight, and it should be stated rather than assumed.

---

# Not in this release

Every change the v0.15.0 section describes was merged by `fa15fc126`,
and the in-flight set below was surveyed at that commit; the historical
sections' counts keep the baselines they themselves state (v0.13.0's totals
were measured at `9a819e44d`, as that section says). In flight at
that commit, and therefore **not** in this release: the event-feed connector
stack (#777, #705, #778 — SPEC §23's Go reference implementation and its
conformance driver) and two long-running drafts (#802, SPEC §9's
peer-derived-text boundary; #238, the API-disabled 404 `Reason` header). The
record below dates from this guide's v0.13.0 drafts and remains true as
written.

For the record, since the earlier drafts named them and reviewers may be looking
for them:

- **#647 — Cards: the due-date fix** (`46b7f8225`). Folded into
  [Cards: the due-date fix](#cards-the-due-date-fix) and into a class-A entry for
  all six SDKs, plus a Go compile-error entry for
  [`UpdateStepRequest.DueOn`](#updatesteprequestdueon-became-string-647). One
  draft claimed it would have to go Smithy-first; the merged commit touches no
  schema at all, and the `UpdateCardStepRequestContent.DueOn` pointerization that
  prompted that claim came from #560.
- **#648 — the `GetUpcomingSchedule` projection** (#635, #641, #644 —
  `e0431a722`). One compile-or-runtime entry per SDK. It adds **no** class-A or
  class-B entry anywhere: bc3's response body is byte-identical before and after,
  so nothing that used to be populated silently stops being so, and every rename
  and retype is caught statically in Go, Swift, TypeScript and Kotlin and raised
  immediately in Python and Ruby. The operation inventory does not move — 247 on
  both sides, same 14 added / 5 removed / 11 route-moved delta from v0.12.0.
  It does **not** fix `ScheduleEntry.join_url`/`.highlighted`, which were optional
  only *because* `GetUpcomingSchedule` shared the shape; #648 retires that reason
  without tightening them, so they are now under-modelled rather than correctly
  modelled. Tightening touches five other operations and every inline stub in six
  SDKs, so it is deliberately its own diff. #641's three additive members on
  `CreateScheduleEntry` — `url`, `highlighted`, `status` — ride along; the
  read/write spelling split stands, write `url` and read `join_url`.
- **#652 — the projected-example gate** (#638 — `fd939d0bb`). Repository-internal:
  it validates the projected examples against the schema the projection
  publishes. Nothing consumer-visible, no operations added.

Between them #648 and #652 took `make check` from **41 targets to 43**
(`smithy-mapper-test`, then `check-projected-examples`). Derive it with:

```bash
sed -n 's/^check-targets: *//p' Makefile | tr ' ' '\n' | grep -c .
```

**Six PRs landed after this guide's first draft.** All are merged, all are
inside the counts above, and none is pending. They are listed because a reviewer
comparing the guide against `git log` will find them and should not have to work
out which ones mattered:

- **#676 — Python entered the security tooling** (`b0567a77e`). Repository-internal:
  CodeQL, Trivy and ruff's flake8-bandit cover Python for the first time. No
  consumer-visible change and no operations.
- **#679 — bc3 repin plus project archive/unarchive** (`a5bcb3fb2`). Adds
  `ArchiveProject` and `UnarchiveProject`, taking the inventory from 247 to 249.
  It adds no class-A and no class-B entry, for the reason new operations never
  do: there was no v0.12.0 caller of an operation that did not exist.
- **#678 — Link-header parsing** (`a6aa8a1c2`). All six SDKs parsed `Link`
  wrongly, in two different directions, and that part is a fix rather than a
  break. Its `breaking` label is earned by the `maxPages` validation it also
  introduced — see [What shipped](#what-shipped).
- **#645 — event-feed conformance** (`7a32b22c3`). Conformance families and the
  SPEC §23 G-SD repair. Test-suite scope only; it moves no SDK surface, and it
  adds conformance families rather than `make check` targets, so the 43 above
  still holds.
- **#610 — Actions group bump** (`9f0ebad16`). CI only.
- **#680 — two `maxPages` guards that disagreed with their siblings**
  (`9a819e44d`). Fixes, not breaks: Python stopped accepting `max_pages=True`,
  and the TypeScript factory stopped rejecting a `null` that a directly
  constructed service defaulted. Both are described under
  [What shipped](#what-shipped).

Also folded in rather than listed: **#637** (`Todolist.color` and
`comments_app_url` required — `0fd25079c`), **#643** (`basecamp.Ptr` and
`basecamp.Deref` — `51d0d86cf`), **#629** (bare field-map error bodies plus the
cloud-file and Google-document operations — `a373b004c`, which took the inventory
from 241 to 247), **#656** (Ruby's floored attempt cap — `0fa8b461f`), **#658**
(five more Go wrapper timestamps — `6a8a833b3`), **#660** (Kotlin's decoder
strictness — `a3174cf3e`) and **#664** (bare dates on schedule-entry creation —
`2afc97707`).
