#!/usr/bin/env bash
#
# Enhance OpenAPI spec with Go-specific type extensions for oapi-codegen.
#
# Type mappings:
#   - format: date-time → time.Time (full timestamps)
#   - format: date → types.Date (date-only)
#   - x-basecamp-date-or-date-time (schedule entry bounds), response side →
#     types.FlexibleTime (handles date-only for all-day events)
#   Formats come from the Smithy model (basecamp.traits#wireFormat), not from
#   field-name suffixes; query/path parameters stay string.
#   - width/height fields → types.FlexInt (accepts float-encoded integers from API)
#
# Optional-pointer policy (SPEC.md §10): optional fields are pointers — the
# oapi-codegen default, no prefer-skip-optional-pointer — because a value type
# cannot represent absence. The single x-go-type-skip-optional-pointer pass
# below keeps optional NON-NULLABLE ARRAYS on response-shaped schemas as native
# []T (nil already represents absence; *[]T would be churn with no semantic
# gain). Request-shaped arrays stay pointers so an explicit empty array is
# sendable (omitempty drops a len-0 slice), and nullable arrays stay pointers
# to distinguish present-null. make go-check-optional-pointers guards the
# generated output.
#
# Usage: ./enhance-openapi-go-types.sh [input.json] [output.json]
#        ./enhance-openapi-go-types.sh               # defaults to openapi.json in-place

set -euo pipefail

# EDITING NOTE: the jq programs below are single-quoted shell strings. An
# apostrophe anywhere inside them — including in a comment, e.g. "the pass's
# condition" — terminates the string and produces a confusing shell syntax
# error (or, worse, a jq compile error that leaves the output unenhanced).
# Write comments without apostrophes. `bash -n` catches it; so does running
# this script and checking its exit status, which is the only reliable signal.
#
# SECOND EDITING NOTE: in jq, `index(.)` and friends evaluate their argument
# against the value being indexed, NOT against the surrounding element. Inside
# `map(...)` or after `to_entries[]`, always bind first — `. as $x | select($arr
# | index($x))`. This has silently broken membership tests in this file more
# than once; the symptom is a filter that quietly matches nothing.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

INPUT_FILE="${1:-$PROJECT_ROOT/openapi.json}"
OUTPUT_FILE="${2:-$INPUT_FILE}"

if [[ ! -f "$INPUT_FILE" ]]; then
    echo "Error: Input file not found: $INPUT_FILE" >&2
    exit 1
fi

# Compute the request-body reachability closure ONCE, here, and hand it to both
# consumers via --argjson: the enhancement pass below and its self-check further
# down. The two used to inline their own copies, which had already drifted apart
# in formatting — and a self-check computing a different closure than the pass
# it validates is worse than no self-check.
REQUEST_REACHABLE=$(jq -c '
  ( .components.schemas ) as $all
  # Every $ref reachable from an operation requestBody. Two forms are handled:
  # a direct schema ref, and the reusable-component indirection
  # (#/components/requestBodies/X), whose component is resolved and its own
  # schema refs collected. An unused component contributes nothing, which is
  # the correct outcome rather than an error.
  | ( .components.requestBodies // {} ) as $bodies
  | ( [ .paths[]?[]? | objects | .requestBody? | objects
        | [.. | objects | select(has("$ref")) | .["$ref"]] | .[]
        | select(type == "string") ] | unique ) as $initial_refs
  # Follow requestBodies refs TRANSITIVELY: a component may alias another
  # component, and stopping after one hop silently drops the schemas behind the
  # chain, marking their arrays response-only.
  | ( { seen: [], frontier: $initial_refs }
      | until(.frontier | length == 0;
          . as $s
          | ( $s.seen + $s.frontier | unique ) as $seen_next
          | ( [ $s.frontier[] | select(startswith("#/components/requestBodies/"))
                | sub("^#/components/requestBodies/"; "") as $n
                | ($bodies[$n] // {})
                | [.. | objects | select(has("$ref")) | .["$ref"]] | .[]
                | select(type == "string") ] | unique ) as $discovered
          # Bind the element: index(.) inside map would evaluate . against the
          # ARRAY being indexed, not against the element under test.
          | { seen: $seen_next,
              frontier: ( $discovered | map(. as $r | select($seen_next | index($r) | not)) ) }
        )
      | .seen ) as $all_body_refs
  | ( [ $all_body_refs[] | select(startswith("#/components/schemas/"))
        | sub("^#/components/schemas/"; "") ] | unique ) as $seeds
  | ( { seen: ($seeds | map({key: ., value: true}) | from_entries), frontier: $seeds }
      | until(.frontier | length == 0;
          . as $s
          | ( [ $s.frontier[] | ($all[.] // {}) | [.. | objects | select(has("$ref")) | .["$ref"]] ]
              | flatten
              | map(select(type == "string" and startswith("#/components/schemas/"))
                    | sub("^#/components/schemas/"; ""))
              | unique ) as $next
          | ( $next | map(select($s.seen[.] | not)) ) as $new
          | { seen: ($s.seen + ($new | map({key: ., value: true}) | from_entries)), frontier: $new }
        )
      | .seen ) | keys
' "$INPUT_FILE")

# An empty closure is only suspicious when some request body actually REFERENCES
# a component. Three shapes legitimately reach nothing and must not abort:
# a spec with no request bodies, one whose requestBodies components are all
# unreferenced, and one whose bodies carry INLINE schemas (no $ref at all).
BODY_COMPONENT_REFS=$(jq -r '
  [ .paths[]?[]? | objects | .requestBody? | objects
    | [.. | objects | select(has("$ref")) | .["$ref"]] | .[]
    | select(type == "string" and startswith("#/components/")) ] | length' "$INPUT_FILE")

if [[ "$BODY_COMPONENT_REFS" -gt 0 && ( -z "$REQUEST_REACHABLE" || "$REQUEST_REACHABLE" == "[]" ) ]]; then
    echo "Error: request bodies carry $BODY_COMPONENT_REFS component reference(s) but the reachability closure is empty — the walker is broken." >&2
    exit 1
fi

jq --argjson request_reachable "$REQUEST_REACHABLE" '
# normalize_deprecation_reason strips exactly one leading "Deprecated:"
# (case-insensitive) plus following whitespace and trims, so oapi-codegen can
# prepend its own "// Deprecated: " once instead of producing a doubled
# "// Deprecated: Deprecated: ..." marker. Mirrors the resolver rule shared by
# every SDK generator (see scripts/check-deprecation-parity).
def normalize_deprecation_reason:
  (. // "")
  | sub("^\\s*Deprecated:\\s*"; ""; "i")
  | sub("^\\s+"; "")
  | sub("\\s+$"; "");

# mark_deprecated_query_param hoists deprecated + normalized x-deprecated-reason
# onto a single query parameter object (a no-op for non-deprecated params).
def mark_deprecated_query_param:
  if (.in == "query") and ((.deprecated == true) or (.schema.deprecated == true)) then
    .deprecated = true
    | .["x-deprecated-reason"] = ((.description // .schema.description // "deprecated") | normalize_deprecation_reason)
  else . end;

# First pass: add x-go-type extensions for timestamps and dates, keyed off the
# OpenAPI format the Smithy model declares (basecamp.traits#wireFormat, projected
# by WireFormatSchemaMapper) rather than off a field-name suffix:
#
#   format: date-time               -> time.Time
#   format: date                    -> types.Date
#   x-basecamp-date-or-date-time    -> types.FlexibleTime, on response-side
#                                      schemas only (request bounds stay string;
#                                      see the Fifth-a1 note below)
#
# Query parameters are left as the plain string they always were: the parameter
# pass further down pins them, because oapi-codegen would otherwise read
# format: date as openapi_types.Date and retype every generated params struct.
#
# No skip-optional-pointer: optional temporal fields are *time.Time/*types.Date
# like every other optional value type (IsZero() is a zero-value sentinel,
# not a representation of absence). A schema that already names an x-go-type
# (the jsonAdd overrides in smithy-build.json) keeps it.
def is_string_schema:
  (.type == "string") or ((.type | type) == "array" and ((.type | index("string")) != null));
walk(
  if type == "object" and (has("x-go-type") | not) and is_string_schema then
    if .format == "date-time" then
      . + {
        "x-go-type": "time.Time",
        "x-go-type-import": {"path": "time"}
      }
    elif .format == "date" then
      . + {
        "x-go-type": "types.Date",
        "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
      }
    else
      .
    end
  else
    .
  end
)
|
# First-b pass: query, path and header parameters stay string (see above).
.paths |= map_values(map_values(
  if type == "object" and has("parameters") then
    .parameters |= map(
      if (.schema.format == "date" or .schema.format == "date-time") then
        .schema |= (del(.["x-go-type-import"]) | . + {"x-go-type": "string"})
      else
        .
      end
    )
  else
    .
  end
))
|
# First-c pass: response-side date-or-date-time members -> types.FlexibleTime.
# The API returns a bare date ("2006-01-02") for an all-day schedule entry,
# which time.Time cannot parse; FlexibleTime reads RFC3339, RFC3339Nano and
# date-only, and re-renders the form it decoded (#633). Request-reachable
# schemas are skipped: a request bound is never decoded, so it stays the string
# the caller wrote (Fifth-a1 below).
( $request_reachable ) as $reachable_for_time
|
.components.schemas |= with_entries(
  .key as $schema_name
  | if ($reachable_for_time | index($schema_name) | not) and (.value.properties | type == "object") then
      .value.properties |= map_values(
        if (.["x-basecamp-date-or-date-time"] == true) and (has("x-go-type") | not) then
          . + {
            "x-go-type": "types.FlexibleTime",
            "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
          }
        else
          .
        end
      )
    else
      .
    end
)
|
# Second pass: optional non-nullable ARRAYS on response-shaped schemas keep
# native []T (skip the optional pointer). A nil slice already represents
# absence; *[]T adds a deref layer with no semantic gain. Excluded on purpose:
#   * REQUEST-REACHABLE schemas — *[]T is required to SEND an explicit empty
#     array (omitempty drops a len-0 slice), e.g. Create* subscriptions where
#     nil (server default) and [] (subscribe nobody) differ. Reachability is
#     the transitive $ref closure from every *RequestContent schema, NOT a name
#     match: nested shapes like QuestionSchedule (referenced by
#     Create/UpdateQuestion bodies) are request-reachable without carrying the
#     suffix, and a name-only test silently made their arrays unsendable-empty.
#   * nullable arrays — kept pointer-shaped so an explicit JSON null can be
#     MARSHALLED (a non-nil pointer to a nil slice emits `null`). Note the
#     honest limit: on DECODE, encoding/json maps both an omitted key and an
#     explicit null to a nil pointer, so *[]T cannot tell them apart. No schema
#     currently pairs optional with nullable on an array — verified empty — so
#     nothing depends on that distinction today; a future one would need a
#     different representation (a wrapper type with an explicit presence flag),
#     not this pass.
# $request_reachable is computed once in the shell above (see the preamble for
# why the seed comes from the operations rather than a name convention) and
# injected with --argjson.
( $request_reachable ) as $reachable_names
|
.components.schemas |= with_entries(
  # NOTE: bind the key before the membership test — `index(.key)` would
  # evaluate `.key` against the ARRAY being indexed, not against this entry.
  .key as $schema_name
  | if ($reachable_names | index($schema_name) | not) then
    .value |= (
      if type == "object" and .type == "object" and .properties then
        (.required // []) as $required |
        .properties |= with_entries(
          .key as $propName |
          if .value.type == "array" and (.value.nullable != true) and ($required | index($propName) | not) then
            .value += { "x-go-type-skip-optional-pointer": true }
          else
            .
          end
        )
      else
        .
      end
    )
  else
    .
  end
)
|
# Fourth pass: Upload width/height → types.FlexInt
# The BC3 API serializes pixel dimensions as floats (1024.0); Go rejects
# those into int fields. Scoped to the Upload schema to avoid surprising
# any future integer width/height elsewhere in the spec.
.components.schemas.Upload.properties |= (
  (.width // empty) += {
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  } |
  (.height // empty) += {
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  }
)
|
# Fourth-b pass: RichTextAttachment width/height → nullable *types.FlexInt
# Same float-encoded-integer wire format as Upload (1024.0), but here the
# dimensions are nullable (the key is always emitted but the value is null for
# non-image blobs). The optional pointer (now the default) plus nullable lets
# the static types across SDKs capture the present-null value: Go
# *types.FlexInt, TypeScript `number | null`, Python `Optional[int]`.
.components.schemas.RichTextAttachment.properties |= (
  (.width // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  } |
  (.height // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  }
)
|
# Fourth-b1 pass: the CreateAttachment answer comes through the same
# attachments/_attachment + blobs/_blob partials that RichTextAttachment models
# (BC3 #15097). Same treatment as Fourth-b.
.components.schemas.CreateAttachmentResponseContent.properties |= (
  (.width // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  } |
  (.height // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  }
)
|
# Fourth-c pass: SearchResult / SearchResultAttachment width/height → nullable
# *types.FlexInt. The search file-attachment branch emits blob pixel dimensions
# at the top level of the hit, and the `attachments` elements of a search
# result come through the same attachments/_attachment + blobs/_blob partials
# that RichTextAttachment models — float-spelled (1024.0) and null for
# non-image blobs either way. Same treatment as Fourth-b.
.components.schemas.SearchResult.properties |= (
  (.width // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  } |
  (.height // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  }
)
|
.components.schemas.SearchResultAttachment.properties |= (
  (.width // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  } |
  (.height // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  }
)
|
# Fourth-d pass: SearchResult.color is nullable-when-present. The kanban-list
# and gauge-needle search branches emit `json.color recording.color`
# unconditionally, and the recording color enum is null when unset (the same
# wire behavior Wormhole.color documents). The member is optional — only those
# two branches carry it — so plain `nullable: true` suffices, the same
# optional-and-nullable treatment as the Fifth-g date passes below.
.components.schemas.SearchResult.properties.color += { "nullable": true }
|
.components.schemas.Embed.properties.image_url += { "nullable": true }
|
# Fifth pass: TimelineEventData starts_at/ends_at are required-and-nullable.
# The schedule_entry_* timeline events carry their bounds date-or-timestamp
# (types.FlexibleTime from the First-c pass). BC3 emits all three members
# unconditionally when the data object is present (so they are @required for
# presence), but starts_at/ends_at may be JSON null (starts_at_date_or_time
# returns nil for an entry with no bound). These are @required, so
# `nullable: true` alone would NOT nullable them in Kotlin/Swift (a required
# field stays non-null `String`, and a null bound fails decode). Encode the
# value nullability as a `type: ["string","null"]` union — the required-and-
# nullable treatment used for Wormhole.destination_url / SearchType.key — so
# every static SDK models them required-but-nullable (`string | null`). In Go
# these generate as *types.FlexibleTime (required-and-nullable takes a pointer),
# and FlexibleTime itself decodes a JSON null to the zero time.
#
# The ScheduleEntry, UpcomingScheduleEntry and schedule-entry request-body
# passes that used to live here (Fifth, Fifth-a1, Fifth-a2) are gone: the
# First-c pass derives the same answer from x-basecamp-date-or-date-time, and
# request bounds stay string because nothing in the first pass types them.
# The reasoning #634 recorded for the request side still holds: a request
# bound is caller-supplied and must reach the wire verbatim, and an all-day
# entry is a bare date that time.Time cannot send.
.components.schemas.TimelineEventData.properties.starts_at += {
  "type": ["string", "null"]
}
|
.components.schemas.TimelineEventData.properties.ends_at += {
  "type": ["string", "null"]
}
|
# Fifth-c pass: TimelineAttachment width/height → nullable *types.FlexInt
# The attachment/blob variant serializes pixel dimensions float-spelled (1024.0)
# and null for non-image blobs, exactly like RichTextAttachment. Keep the
# optional pointer and mark nullable so the present-null value types faithfully.
.components.schemas.TimelineAttachment.properties |= (
  (.width // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  } |
  (.height // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  }
)
|
# Fifth-d pass: EverythingFile width/height → nullable *types.FlexInt
# The /files.json feed mixes uploads and attachments whose pixel dimensions are
# float-spelled (1024.0) and null for non-image blobs, exactly like
# RichTextAttachment/TimelineAttachment. Keep the optional pointer and mark
# nullable so the present-null value types faithfully.
.components.schemas.EverythingFile.properties |= (
  (.width // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  } |
  (.height // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  }
)
|
# Fifth-e pass: CampfireLineAttachment width/height → nullable *types.FlexInt
# A chat upload line renders its files through the same blobs/_blob partial that
# RichTextAttachment models (bc3 PR 14763). Same treatment as Fourth-b.
.components.schemas.CampfireLineAttachment.properties |= (
  (.width // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  } |
  (.height // empty) += {
    "nullable": true,
    "x-go-type": "types.FlexInt",
    "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
  }
)
|
# Fifth-g pass: Todo/Card date fields are nullable-when-present.
# BC3 renders due_on (and, for to-dos, starts_on) through the shared todos/_todo
# and cards/_card partials with a JSON null value when the record has no date
# (documented across the resource docs and the account-wide feeds, e.g.
# /todos/no_due_date.json). Mark them nullable so a null value is accepted by the
# schema (AJV) and typed as such by the static SDKs, instead of the types lying
# that the value is always a non-null string. These stay OPTIONAL in the schema
# (not @required): the static SDKs type them `string | null | undefined`, which
# also tolerates a partial payload that omits the key. Go types them
# *types.Date (optional-pointer default), and types.Date decodes JSON null to
# the zero Date.
.components.schemas.Todo.properties.due_on += { "nullable": true }
|
.components.schemas.Todo.properties.starts_on += { "nullable": true }
|
.components.schemas.Card.properties.due_on += { "nullable": true }
|
# Same treatment for the upcoming-schedule report reduced projection. Its
# calendar partial writes both keys unconditionally for to-dos, cards and steps
# alike, and Kanban::Card and Step each define starts_on as a literal nil to
# duck-type Todo — so a null value is the common case here, not the edge one.
.components.schemas.UpcomingAssignable.properties.due_on += { "nullable": true }
|
.components.schemas.UpcomingAssignable.properties.starts_on += { "nullable": true }
|
# Fifth-h pass: Gauge.previous_needle_position is nullable-when-present.
# app/views/api/gauges/_gauge.json.jbuilder emits it with the other needle keys
# whenever the gauge has needles, and a gauge whose only needle is its first
# has no previous position, so the value is JSON null (gauges.md shows exactly
# that). Optional (not @required, like its siblings) and nullable, so the
# static SDKs type it `integer | null | undefined` and Go takes the optional
# pointer, whose nil is distinguishable from a genuine "moved from 0".
.components.schemas.Gauge.properties.previous_needle_position += { "nullable": true }
|
# Fifth-i pass: the six RecurrenceSchedule frequency- and window-dependent keys
# are nullable-when-present. RecurrenceSchedule#as_json always emits all ten
# keys, and the frequency-gated readers (week_instance, week_interval,
# month_interval) return nil outside their frequencies, days may be nil for
# every_day/every_weekday, duration is nil without an end and end_date is nil
# for an indefinite recurrence. Optional and nullable, like the Fifth-g dates.
# days also drops the optional-slice marker the generic pass gave it before
# it was nullable: SPEC section 10 keeps nullable arrays as pointers, so a
# present null stays distinguishable from an absent key and from [].
.components.schemas.RecurrenceSchedule.properties.days |= ((. + { "nullable": true }) | del(.["x-go-type-skip-optional-pointer"]))
|
.components.schemas.RecurrenceSchedule.properties.week_instance += { "nullable": true }
|
.components.schemas.RecurrenceSchedule.properties.week_interval += { "nullable": true }
|
.components.schemas.RecurrenceSchedule.properties.month_interval += { "nullable": true }
|
.components.schemas.RecurrenceSchedule.properties.end_date += { "nullable": true }
|
.components.schemas.RecurrenceSchedule.properties.duration += { "nullable": true }
|
# Fifth-j pass: fields a local-bc3 decode sweep saw arrive as JSON null, each
# traced to the bc3 view or column that can write it. All stay optional, as
# they were; nullable only lets the schema (AJV) accept the null and the static
# SDKs type it, the way Fifth-g does for the to-do dates.
#   Project.description: projects/_project.json.jbuilder writes
#     project.description, a nullable text column.
#   DockItem.position: the same partial writes recording.positioning.try(:position),
#     nil for a tool with no positioning row.
#   MyAssignment.starts_on/due_on: my/assignments/_assignable.json.jbuilder
#     writes an explicit nil when the recordable has no such date, or none at all.
#   Forward.from: inboxes/forwards/_forward.json.jbuilder writes the nullable
#     from column of the forward.
#   Notification.unread_at/read_at: my/readings/_reading.json.jbuilder writes
#     both columns, and a reading has only one of them set: unread_at is nil on
#     a read reading, read_at on an unread one (spec/fixtures/my_notifications
#     already carried the read_at null).
#   Person.attachable_sgid: people/_person.json.jbuilder writes it for every
#     person, and LocalPerson (the "basecamp" system actor that creates
#     reminders) returns nil.
#   TimelineEvent.target/summary_excerpt: timelines/events/_event.json.jbuilder
#     writes what its helpers return, nil for an event kind they do not name or
#     one with no recording.
#   LinkPreview.image: the picture an unfurled page names, or nil.
#   TimeZoneSuggestion.parts_on/difference: nil when the two clocks already differ.
#   Recording.description: the door shape writes doors.description, nullable.
#   Recording.excerpt/excerpt_highlight: recordings/backlinks/index.json.jbuilder
#     writes both, nil when the link is not in the text of the recording.
#   Project.color: projects/_project.json.jbuilder writes bucket_color, nil until
#     the current user picks a color for the project.
#   RichTextAttachment.caption, PreviewableAttachment.caption,
#   SearchResultAttachment.caption and CreateAttachmentResponseContent.caption:
#     attachments/_attachment.json.jbuilder writes attachment.try(:caption), nil
#     for a file without one.
#   Folder.gauges_app_url and FolderWithProjects.gauges_app_url:
#     api/stacks/_stack.json.jbuilder writes nil when none of the stack
#     projects is gauged (bc3 PR 15089), as it does gauges_url.
#   Vault, Document, Upload, CloudFile, GoogleDocument and EverythingFile.color:
#     each partial writes recording.color, nil for an item without a color label
#     (bc3 PR 14775).
#   CampfireLine.uuid: chats/lines/_line.json.jbuilder writes the line uuid
#     column, nil when its sender gave none (bc3 PR 14759).
#   Notification.external_url: my/readings/readables/bulletins/_link.json.jbuilder
#     (gems/saas) writes the url of a link announcement, a nullable column
#     nothing validates.
#   SearchResult.summary: schedules/entries/_entry.json.jbuilder writes the entry
#     summary, a nullable column nothing validates.
.components.schemas.Project.properties.description += { "nullable": true }
|
.components.schemas.DockItem.properties.position += { "nullable": true }
|
.components.schemas.MyAssignment.properties.starts_on += { "nullable": true }
|
.components.schemas.MyAssignment.properties.due_on += { "nullable": true }
|
.components.schemas.Forward.properties.from += { "nullable": true }
|
.components.schemas.Notification.properties.unread_at += { "nullable": true }
|
.components.schemas.Notification.properties.read_at += { "nullable": true }
|
.components.schemas.Notification.properties.external_url += { "nullable": true }
|
.components.schemas.Person.properties.attachable_sgid += { "nullable": true }
|
.components.schemas.TimelineEvent.properties.target += { "nullable": true }
|
.components.schemas.TimelineEvent.properties.summary_excerpt += { "nullable": true }
|
.components.schemas.LinkPreview.properties.image += { "nullable": true }
|
.components.schemas.TimeZoneSuggestion.properties.parts_on += { "nullable": true }
|
.components.schemas.TimeZoneSuggestion.properties.difference += { "nullable": true }
|
.components.schemas.Recording.properties.description += { "nullable": true }
|
.components.schemas.Recording.properties.excerpt += { "nullable": true }
|
.components.schemas.Recording.properties.excerpt_highlight += { "nullable": true }
|
.components.schemas.Project.properties.color += { "nullable": true }
|
.components.schemas.RichTextAttachment.properties.caption += { "nullable": true }
|
.components.schemas.PreviewableAttachment.properties.caption += { "nullable": true }
|
.components.schemas.SearchResultAttachment.properties.caption += { "nullable": true }
|
.components.schemas.CreateAttachmentResponseContent.properties.caption += { "nullable": true }
|
.components.schemas.Folder.properties.gauges_app_url += { "nullable": true }
|
.components.schemas.FolderWithProjects.properties.gauges_app_url += { "nullable": true }
|
.components.schemas.Vault.properties.color += { "nullable": true }
|
.components.schemas.Document.properties.color += { "nullable": true }
|
.components.schemas.Upload.properties.color += { "nullable": true }
|
.components.schemas.CloudFile.properties.color += { "nullable": true }
|
.components.schemas.GoogleDocument.properties.color += { "nullable": true }
|
.components.schemas.EverythingFile.properties.color += { "nullable": true }
|
.components.schemas.CampfireLine.properties.uuid += { "nullable": true }
|
.components.schemas.SearchResult.properties.summary += { "nullable": true }
|
# Sixth pass: Person.id → types.FlexibleInt64
# The API sometimes returns person IDs as JSON strings (e.g. in notification
# responses); Go rejects those into int64 fields. Scoped to Person schema only.
.components.schemas.Person.properties.id += {
  "x-go-type": "types.FlexibleInt64",
  "x-go-type-import": {"path": "github.com/basecamp/basecamp-sdk/go/pkg/types"}
}
|
# (The seventh pass, which appended .json to one path ending in a label, is
# now JsonExtensionPathMapper in spec/smithy-bare-arrays, for every such path.)
# Ninth pass: hoist normalized x-deprecated-reason so oapi-codegen (v2.8.0) emits
# a precise "// Deprecated: <reason>" godoc instead of its generic fallback. Data-
# driven, not keyed on specific names:
#   * query params — any deprecated query param (deprecated on the param or its
#     schema). Reason priority: param.description -> schema.description -> generic.
#   * component schemas — any deprecated component. Reason: its own description.
#   * $ref-sibling deprecated properties — reason resolves to the referenced
#     component description (the property carries no local description).
# See scripts/check-deprecation-parity for the shared cross-SDK contract.
( .components.schemas ) as $schemas
|
.paths |= map_values(
  # Path-item-level (shared) parameters — inherited by every method on the path.
  ( if (.parameters | type == "array") then
      .parameters |= map(mark_deprecated_query_param)
    else . end )
  |
  # Operation-level parameters (the .parameters array is skipped here since it is
  # not an object, so it is not double-processed).
  map_values(
    if (type == "object") and (.parameters | type == "array") then
      .parameters |= map(mark_deprecated_query_param)
    else . end
  )
)
|
.components.schemas |= map_values(
  ( if .deprecated == true then
      .["x-deprecated-reason"] = ((.description // "deprecated") | normalize_deprecation_reason)
    else . end )
  |
  ( if (.properties? // {} | length) > 0 then
      .properties |= map_values(
        if .deprecated == true then
          .["x-deprecated-reason"] = (
            ( .description
              // ( if has("$ref") then ($schemas[(.["$ref"] | sub(".*/"; ""))].description) else null end )
              // "deprecated"
            ) | normalize_deprecation_reason )
        else . end
      )
    else . end )
)
|
# The answer with no body that x-basecamp-empty-answer names, as a response any
# OpenAPI reader understands: Smithy models one success, the one with a body.
walk(
  if type == "object" and has("x-basecamp-empty-answer") and has("responses") then
    (.["x-basecamp-empty-answer"].status | tostring) as $status
    | .responses[$status] = { description: "\(.operationId) \($status) response, with no body" }
  else . end
)
' "$INPUT_FILE" > "${OUTPUT_FILE}.tmp"

# Self-verify the array policy. The Go guard (check-go-optional-pointers)
# enforces nil-CAPABILITY, which a native []T satisfies — so it cannot catch a
# request-reachable array regressing to native and becoming unsendable-empty.
# That invariant is only checkable here, against the spec, so assert it where
# the data is: no schema reachable from an operation requestBody may carry
# x-go-type-skip-optional-pointer on an optional array.
leaked=$(jq -r --argjson request_reachable "$REQUEST_REACHABLE" '
  ( .components.schemas ) as $all
  | ( $request_reachable ) as $reachable
  | [ $all | to_entries[]
      | .key as $schema
      | select($reachable | index($schema)) | select(.value | type == "object")
      | ((.value.required // []) | select(type == "array")) as $req
      | ((.value.properties // {}) | select(type == "object")) | to_entries[]
      | select(.value | type == "object")
      | .key as $prop
      | select(.value.type == "array" and .value["x-go-type-skip-optional-pointer"] == true)
      | select($req | index($prop) | not)
      | "\($schema).\($prop)" ] | .[]
' "${OUTPUT_FILE}.tmp")

if [[ -n "$leaked" ]]; then
    echo "Error: request-reachable optional array(s) kept native []T — an explicit empty array would be unsendable:" >&2
    echo "$leaked" | sed 's/^/  /' >&2
    rm -f "${OUTPUT_FILE}.tmp"
    exit 1
fi

# ...and the other direction. Checking only the first half would let the pass
# silently stop marking anything: every optional array would become *[]T, which
# is not wrong but is exactly the churn the policy avoids — and a self-check
# that still passes when the pass does nothing is not a self-check.
unmarked=$(jq -r --argjson request_reachable "$REQUEST_REACHABLE" '
  ( $request_reachable ) as $reachable
  | [ .components.schemas | to_entries[]
      | .key as $schema
      | select($reachable | index($schema) | not) | select(.value | type == "object")
      # Mirror the entry condition of the marking pass exactly. That pass only
      # descends into schemas that declare `"type": "object"` AND carry
      # properties; a checker with a looser guard would flag a schema the pass
      # deliberately skipped, turning a legitimate spec into a spurious
      # generation failure.
      | select(.value.type == "object") | select(.value.properties)
      | ((.value.required // []) | select(type == "array")) as $req
      | ((.value.properties // {}) | select(type == "object")) | to_entries[]
      | select(.value | type == "object")
      | .key as $prop
      | select(.value.type == "array" and (.value.nullable != true)
               and (.value["x-go-type-skip-optional-pointer"] != true))
      | select($req | index($prop) | not)
      | "\($schema).\($prop)" ] | .[]
' "${OUTPUT_FILE}.tmp")

if [[ -n "$unmarked" ]]; then
    echo "Error: response-only optional array(s) NOT kept native []T — the skip-optional-pointer pass did not reach them:" >&2
    echo "$unmarked" | sed 's/^/  /' >&2
    rm -f "${OUTPUT_FILE}.tmp"
    exit 1
fi

# Only now is the output known-good. Publishing before validating would leave a
# spec that violates the policy in place for the next generator to consume.
mv "${OUTPUT_FILE}.tmp" "$OUTPUT_FILE"

# Count enhancements
timestamp_count=$(jq '[.. | objects | select(.["x-go-type"] == "time.Time")] | length' "$OUTPUT_FILE")
date_count=$(jq '[.. | objects | select(.["x-go-type"] == "types.Date")] | length' "$OUTPUT_FILE")
flexint_count=$(jq '[.. | objects | select(.["x-go-type"] == "types.FlexInt")] | length' "$OUTPUT_FILE")
flexibleint64_count=$(jq '[.. | objects | select(.["x-go-type"] == "types.FlexibleInt64")] | length' "$OUTPUT_FILE")
native_array_count=$(jq '[.. | objects | select(.["x-go-type-skip-optional-pointer"] == true and .type == "array")] | length' "$OUTPUT_FILE")

flexible_time_count=$(jq '[.. | objects | select(.["x-go-type"] == "types.FlexibleTime")] | length' "$OUTPUT_FILE")

echo "Enhanced OpenAPI spec with Go type extensions:"
echo "  Timestamp fields (time.Time): $timestamp_count"
echo "  FlexibleTime fields (types.FlexibleTime): $flexible_time_count"
echo "  Date fields (types.Date): $date_count"
echo "  Dimension fields (types.FlexInt): $flexint_count"
echo "  Flexible ID fields (types.FlexibleInt64): $flexibleint64_count"
echo "  Native optional arrays ([]T, skip-optional-pointer): $native_array_count"
