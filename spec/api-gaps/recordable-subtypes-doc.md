---
gap: recordable-subtypes-doc
status: partial-coverage
detected: 2026-05-01
sdk_demand: medium
smithy_refs:
  - "GetCloudFile operation"
  - "ListCloudFiles operation"
  - "CreateCloudFile operation"
  - "UpdateCloudFile operation"
  - "CloudFile structure"
  - "CloudFileService structure"
  - "GetGoogleDocument operation"
  - "ListGoogleDocuments operation"
  - "CreateGoogleDocument operation"
  - "UpdateGoogleDocument operation"
  - "GoogleDocument structure"
bc3_refs:
  introduced_in: five
  bc3_plan_phase: 3a
  routes:
    - "GET /:account_id/cloud_files/:id.json (absorbed — GetCloudFile)"
    - "PUT /:account_id/cloud_files/:id.json (absorbed — UpdateCloudFile)"
    - "POST /:account_id/buckets/:bucket_id/vaults/:vault_id/cloud_files.json (absorbed — CreateCloudFile)"
    - "GET /:account_id/vaults/:vault_id/cloud_files.json (absorbed ahead of BC3 #15309 — ListCloudFiles)"
    - "GET /:account_id/vaults/:vault_id/google_documents.json (absorbed ahead of BC3 #15309 — ListGoogleDocuments)"
    - "GET /:account_id/google_documents/:id.json (absorbed — GetGoogleDocument)"
    - "PUT /:account_id/google_documents/:id.json (absorbed — UpdateGoogleDocument)"
    - "POST /:account_id/buckets/:bucket_id/vaults/:vault_id/google_documents.json (absorbed — CreateGoogleDocument)"
    - "(Journal / Journal::Entry routes — NOT shipped; dropped from the BC5 API train)"
    - "(plus polymorphic surfacing in existing Recording responses — no new GET routes)"
  controllers:
    - app/controllers/cloud_files_controller.rb
    - app/controllers/google_documents_controller.rb
    - app/controllers/journals_controller.rb
    - app/controllers/journals/entries_controller.rb
  related_existing_api:
    - ListRecordings (polymorphic by recording_type)
---

# Recordable subtypes — doc + Smithy ops + create

## What's missing

Split outcome from the BC5 API train (2026-07-18..21), tracked in this single
brief (no split into per-subtype briefs):

- **Shipped and absorbed:** `CloudFile` (linked external file: Google Drive,
  Dropbox, etc.) and `GoogleDocument` (specifically a Google Docs link, distinct
  from CloudFile) landed via BC3 **#12320** — `doc/api/sections/cloud_files.md`
  and `doc/api/sections/google_documents.md` are on `master`. SDK absorption
  landed in #551: six operations (get/create/update per subtype) plus the
  `CloudFile`, `CloudFileService`, and `GoogleDocument` structures.

  Note the create route: it is nested under the **vault**, and bucket-scoped —
  `POST /buckets/:bucket_id/vaults/:vault_id/cloud_files.json`. The earlier
  entry in this brief spelled it `POST /buckets/:bucket_id/cloud_files.json`,
  which BC3 does not draw for JSON creates; `config/routes.rb` nests
  cloud_files/google_documents under `resources :vaults` inside the bucket
  scope, and bc3's own API test drives `bucket_vault_cloud_files_url`. The
  get/update pair, by contrast, is flat and unscoped
  (`resources :cloud_files, only: %i[ show update ]`), with the bucket-scoped
  spelling accepted as a documented legacy alias.
- **Absorbed ahead of bc3:** the per-folder lists. #12320 left listing out, "by
  design: listing stays on the vault endpoints", but those return only documents,
  uploads and subfolders, so no API read listed either type. BC3 **#15309** adds
  `GET /vaults/:vault_id/cloud_files.json` and
  `GET /vaults/:vault_id/google_documents.json`, paginated like the documents
  list. The SDK models them as `ListCloudFiles` and `ListGoogleDocuments`. Both
  answer 404 until that PR deploys, and the provenance pin is not moved for them.
- **Did NOT ship:** `Journal` and `Journal::Entry`. BC3 **#11629**'s "Drop
  journal doc generation" commit removed the journal JSON API coverage from
  the train — no product surface, no traffic. The journal routes remain
  undocumented; treat them as out of API scope until BC3 revisits.

The status stays `partial-coverage`, but the split has moved: the CloudFile /
GoogleDocument half is now absorbed, and what remains uncovered is Journal /
Journal::Entry, which has no JSON contract to model. The brief closes when BC3
either gives journals a contract or the family is formally descoped.

**Door** was previously excluded from standalone API coverage here (covered only
as a string-typed `type` value on existing Recording responses). BC3 **#12375**
(merged `60a7f598`, 2026-07-22) has since documented a door-specific list
endpoint (full shape), a bespoke create path, and dock-tool get/rename/trash —
so Door now has its own tracked surface. Its absorption is tracked under
[[external-links-doors]], not here.

## Why it matters

SDK consumers iterating through Recording-shaped responses (Search, Activity,
etc.) currently see opaque payloads when the underlying Recording is one of
these subtypes. Adding typed shapes lets them pattern-match on `type` and
render appropriately.

## Suggested API shape

For the shipped pair, follow the merged docs:

- `CloudFile` — per `doc/api/sections/cloud_files.md` (create route plus the
  documented wire shape).
- `GoogleDocument` — per `doc/api/sections/google_documents.md` (create route
  plus the documented wire shape).

Confirm the exact `type` discriminator values against the merged docs'
captured examples at absorption time. No shape is proposed for Journal /
Journal::Entry — there is no contract to model.

## Implementation notes for BC3

- CloudFile + GoogleDocument: shipped and absorbed — nothing pending.
- Journal: if BC3 later gives journals a product surface and JSON contract,
  that is net-new API work (routes, jbuilder views, doc section); this brief
  then updates its scope.

## SDK absorption plan when this lands

- New Smithy structures: `CloudFile`, `GoogleDocument`; new operations:
  `CreateCloudFile`, `CreateGoogleDocument` — inputs/outputs per the merged
  docs.
- New service registrations: `CloudFilesService`, `GoogleDocumentsService`
  (or consolidated, matching BC3's controller namespacing).
- No `Journal` / `JournalEntry` shapes or operations — dropped from the train;
  do not model ahead of a BC3 contract.
- Where Recording is polymorphic, extend the discriminated structure with the
  new `type` values.
- `CloudFile` and `GoogleDocument` are rich-text emitters: their responses
  carry their own `*_attachments` companion arrays (see
  [[rich-text-attachments-coverage]]). Model those members alongside the base
  shapes at absorption time so the rich-text projection stays complete — a
  newly-absorbed subtype must not silently drop its companion array.
- Door now has its own documented surface (list/create/get/rename/trash) and is
  tracked under [[external-links-doors]] — model it there, not here. It still
  also appears as a string `type` value on generic Recording responses.
- Canary: extend the `Search` and `Activity` fixture coverage to include
  recordings of these new types if test data permits. Create operations not
  covered by canary (read-only canary scope).

## As of bc3 `984d570baf8`: two chat-line announcement kinds render instead of 500ing

Related rendering fact, recorded here because this is the brief about
recordable subtypes surfacing in JSON: the chat lines API dispatches to a
per-kind partial, and the JSON view directory never had partials for the two
announcement kinds a ping records when it is renamed or its image changes —
any page of lines holding one raised `MissingTemplate` and the whole request
500'd. bc3 `984d570baf8` adds `_renaming.json.jbuilder` and
`_reimaging.json.jbuilder` mirroring their ERB counterparts, so those pages
now render. No documented shape changed and no SDK action is needed; the SDK's
chat-line coverage simply stops tripping over such pages.
