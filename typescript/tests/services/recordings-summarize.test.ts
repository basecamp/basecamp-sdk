/**
 * Tests for the `recordings.summarize` composite
 * (src/services/recordings-extensions.ts).
 *
 * The conformance fixture (conformance/tests/recording_summary.json) pins the
 * routing matrix, the projection's shape and the request sequence across all
 * runners. These tests carry what a static fixture cannot: the discovery
 * caches' lifetime and refresh floor, the candidate budget, the listing cap,
 * and the error identities those produce.
 */
import { describe, it, expect, beforeEach, vi } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import type { BasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import {
  RecordingsService,
  CampfireDiscoveryIncompleteError,
  UnresolvedRecordingError,
  BucketMismatchError,
  RecordingRoutingError,
  CAMPFIRE_INDEX_TTL_MS,
  MAX_CAMPFIRE_CANDIDATES,
  MAX_CAMPFIRE_LISTING,
  summarizableEventTypes,
  summarizableRecordingTypes,
} from "../../src/index.js";
import type { RecordingReadSources } from "../../src/index.js";
import { personSGID, legacySGID } from "../helpers/sgid.js";

const BASE_URL = "https://3.basecampapi.com/12345";
const BUCKET = 2085958499;
const OTHER_BUCKET = 2085958500;
const VICTOR = 1049715914;

/** The recording columns every routed read shares. */
const recording = (id: number, type: string, extra: Record<string, unknown> = {}) => ({
  id,
  status: "active",
  visible_to_clients: false,
  created_at: "2022-10-28T15:25:00.000Z",
  updated_at: "2022-10-28T15:25:00.000Z",
  title: `Recording ${id}`,
  inherits_status: true,
  type,
  url: `${BASE_URL}/recordings/${id}.json`,
  app_url: `https://3.basecamp.com/12345/buckets/${BUCKET}/recordings/${id}`,
  bucket: { id: BUCKET, name: "The Leto Laptop", type: "Project" },
  creator: { id: VICTOR, name: "Victor Cooper" },
  ...extra,
});

const campfire = (id: number, bucketId: number) => ({
  ...recording(id, "Chat::Transcript"),
  id,
  bucket: { id: bucketId, name: `Project ${bucketId}`, type: "Project" },
});

/** Records every path MSW served, in order. */
function trackRequests(): string[] {
  const paths: string[] = [];
  server.events.removeAllListeners("request:start");
  server.events.on("request:start", ({ request }) => {
    paths.push(new URL(request.url).pathname);
  });
  return paths;
}

describe("recordings.summarize", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({
      accountId: "12345",
      accessToken: "test-token",
      enableRetry: false,
    });
    // A bucket whose project read 404s is next read as a Ping. Most tests mean
    // "neither", so that is the default; a test about a Ping overrides it.
    server.use(
      http.get(`${BASE_URL}/circles/:pingId.json`, () =>
        HttpResponse.json({ error: "Record not found" }, { status: 404 }),
      ),
    );
  });

  describe("routing", () => {
    // One row per routed key: the pointer the caller holds, and the single
    // generated read it must reach. The fixture pins the same matrix across
    // every runner; this is the native mirror, and it is the thing a new
    // routing entry has to be added to.
    const ROUTES: [string, { eventType?: string; recordingType?: string }, string, Record<string, unknown>][] = [
      ["comment.created", { eventType: "comment.created" }, "/comments/1.json", recording(1, "Comment", { content: "hi" })],
      ["message.created", { eventType: "message.created" }, "/messages/1.json", recording(1, "Message", { subject: "S", content: "hi" })],
      ["todo.completed", { eventType: "todo.completed" }, "/todos/1.json", recording(1, "Todo", { content: "T", description: "d" })],
      ["card.moved", { eventType: "card.moved" }, "/card_tables/cards/1.json", recording(1, "Kanban::Card", { content: "c" })],
      ["Comment", { recordingType: "Comment" }, "/comments/1.json", recording(1, "Comment", { content: "hi" })],
      ["Document", { recordingType: "Document" }, "/documents/1.json", recording(1, "Document", { content: "d" })],
      ["Upload", { recordingType: "Upload" }, "/uploads/1.json", recording(1, "Upload", { filename: "f.png", description: "d" })],
      ["Schedule::Entry", { recordingType: "Schedule::Entry" }, "/schedule_entries/1.json", recording(1, "Schedule::Entry", { summary: "s", description: "d" })],
      ["Question", { recordingType: "Question" }, "/questions/1.json", recording(1, "Question")],
      ["Question::Answer", { recordingType: "Question::Answer" }, "/question_answers/1.json", recording(1, "Question::Answer", { content: "a" })],
      ["Todolist", { recordingType: "Todolist" }, "/todolists/1.json", recording(1, "Todolist", { name: "n", description: "d" })],
      ["Vault", { recordingType: "Vault" }, "/vaults/1.json", recording(1, "Vault")],
      ["Inbox::Forward", { recordingType: "Inbox::Forward" }, "/inbox_forwards/1.json", recording(1, "Inbox::Forward", { subject: "s", content: "c" })],
      ["Client::Approval", { recordingType: "Client::Approval" }, "/client/approvals/1.json", recording(1, "Client::Approval", { subject: "s", content: "c" })],
      ["Client::Correspondence", { recordingType: "Client::Correspondence" }, "/client/correspondences/1.json", recording(1, "Client::Correspondence", { subject: "s", content: "c" })],
      ["GoogleDocument", { recordingType: "GoogleDocument" }, "/google_documents/1.json", recording(1, "GoogleDocument", { description: "d" })],
      ["CloudFile", { recordingType: "CloudFile" }, "/cloud_files/1.json", recording(1, "CloudFile", { description: "d" })],
      ["Kanban::Step", { recordingType: "Kanban::Step" }, "/card_tables/steps/1.json", recording(1, "Kanban::Step")],
      ["Questionnaire", { recordingType: "Questionnaire" }, "/questionnaires/1.json", recording(1, "Questionnaire", { name: "n" })],
      ["Schedule", { recordingType: "Schedule" }, "/schedules/1.json", recording(1, "Schedule")],
      ["Todoset", { recordingType: "Todoset" }, "/todosets/1.json", recording(1, "Todoset", { name: "n" })],
      ["Message::Board", { recordingType: "Message::Board" }, "/message_boards/1.json", recording(1, "Message::Board")],
      ["Kanban::Board", { recordingType: "Kanban::Board" }, "/card_tables/1.json", recording(1, "Kanban::Board")],
      ["Kanban::Column", { recordingType: "Kanban::Column" }, "/card_tables/columns/1.json", recording(1, "Kanban::Column", { description: "d" })],
      ["Inbox", { recordingType: "Inbox" }, "/inboxes/1.json", recording(1, "Inbox")],
      ["Chat::Transcript", { recordingType: "Chat::Transcript" }, "/chats/1.json", recording(1, "Chat::Transcript")],
    ];

    it.each(ROUTES)("routes %s to one typed read", async (_label, ref, path, body) => {
      const paths = trackRequests();
      server.use(http.get(`${BASE_URL}${path}`, () => HttpResponse.json(body)));

      const summary = await client.recordings.summarize({ bucketId: BUCKET, recordingId: 1, ...ref });

      expect(paths).toEqual([`/12345${path}`]);
      expect(summary.id).toBe(1);
      expect(summary.bucket?.id).toBe(BUCKET);
      expect(summary.creator?.id).toBe(VICTOR);
      expect(summary.mentioned_person_ids).toEqual([]);
    });

    it("prefers the recording type over the event type", async () => {
      const paths = trackRequests();
      server.use(http.get(`${BASE_URL}/documents/1.json`, () => HttpResponse.json(recording(1, "Document"))));

      await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        eventType: "comment.created",
        recordingType: "Document",
      });

      expect(paths).toEqual(["/12345/documents/1.json"]);
    });

    it("reads a chat line subtype through discovery, whichever subtype it is", async () => {
      for (const subtype of ["Chat::Lines::Text", "Chat::Lines::RichText", "Chat::Lines::Code"]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
            HttpResponse.json({ id: BUCKET, dock: [{ id: 77, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" }] }),
          ),
          http.get(`${BASE_URL}/chats/77/lines/9.json`, () => HttpResponse.json(recording(9, subtype, { content: "hello" }))),
        );
        const summary = await fresh.recordings.summarize({ bucketId: BUCKET, recordingId: 9, recordingType: subtype });
        expect(summary.campfire_id).toBe(77);
      }
    });

    it("lists what it routes, and does not claim boost", () => {
      expect(summarizableRecordingTypes()).toContain("Chat::Lines::*");
      expect(summarizableRecordingTypes()).toContain("Kanban::Card");
      expect(summarizableEventTypes()).toEqual(["card.*", "chat.line.*", "comment.*", "message.*", "todo.*"]);
    });
  });

  describe("projection", () => {
    it("reads the mentions out of the recording's rich text", async () => {
      const sgid = personSGID(VICTOR);
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.json(
            recording(1, "Comment", { content: `<div><bc-attachment sgid="${sgid}"></bc-attachment> hi</div>` }),
          ),
        ),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Comment",
      });

      expect(summary.mentioned_person_ids).toEqual([VICTOR]);
      expect(summary.content).toContain("bc-attachment");
      // Absent, not `[]`, when there is nothing to report: the key appears only
      // on the payloads where the mention list is actually short.
      expect("unnameable_mention_ids" in summary).toBe(false);
    });

    it("still reads a recording whose rich text carries an unnameable mention", async () => {
      // THE AVAILABILITY CASE, and the reason mentionedPersonIds skips instead
      // of throwing. `content` here is whatever some Basecamp user typed, and
      // the sgid's signature is never verified on this path -- globalIDFromSGID
      // takes a bare unsigned envelope -- so the person id inside it is chosen
      // by the comment's author, not by BC3.
      //
      // While this threw, that made one crafted <bc-attachment> a denial of
      // read: the summary, the content, the title and the creator all went with
      // the one mention that could not be named. Anyone who could write a
      // comment could make the recording unreadable to this SDK.
      const crafted = legacySGID("gid://bc3/Person/9007199254740993");
      const real = personSGID(VICTOR);
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.json(
            recording(1, "Comment", {
              content:
                `<div><bc-attachment sgid="${crafted}"></bc-attachment>` +
                `<bc-attachment sgid="${real}"></bc-attachment> hi</div>`,
            }),
          ),
        ),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Comment",
      });

      // The read completes, and the mention it CAN name still arrives -- the
      // crafted one sits first in document order, so an early exit would have
      // lost the real person behind it as well.
      expect(summary.mentioned_person_ids).toEqual([VICTOR]);
      expect(summary.content).toContain("bc-attachment");
      expect(summary.id).toBe(1);

      // AND THE SKIP IS NOT SILENT. The short list is distinguishable from a
      // genuinely shorter text, which is the whole objection to skipping: the
      // id it could not name is reported as the decimal string it arrived as,
      // because reporting it as a number is exactly what it cannot do.
      expect(summary.unnameable_mention_ids).toEqual(["9007199254740993"]);
    });

    it("reports no unnameable mention for a chat line BC3 never read as markup", async () => {
      // A plain-text line mentions nobody, so it cannot mention someone this SDK
      // is unable to name either. The rich-text walk runs over `content` before
      // the projection learns the line is plain text; the key it would have set
      // has to go with the list it belongs to, or the summary reports a short
      // mention list where there is no list at all.
      const crafted = legacySGID("gid://bc3/Person/9007199254740993");
      const line = `<bc-attachment sgid="${crafted}"></bc-attachment>`;
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({ id: BUCKET, dock: [{ id: 77, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" }] }),
        ),
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: line })),
        ),
      );

      const text = await client.recordings.summarize({ bucketId: BUCKET, recordingId: 9, recordingType: "Chat::Lines::Text" });
      expect(text.mentioned_person_ids).toEqual([]);
      expect("unnameable_mention_ids" in text).toBe(false);
    });

    it("reports no mentions for a chat line BC3 never read as markup", async () => {
      // A Text line's content is HTML-escaped on the way out, so a literal
      // bc-attachment in it mentions nobody — only RichText and Integration
      // lines carry rich text.
      const sgid = personSGID(VICTOR);
      const line = `<bc-attachment sgid="${sgid}"></bc-attachment>`;
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({ id: BUCKET, dock: [{ id: 77, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" }] }),
        ),
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: line })),
        ),
      );

      const text = await client.recordings.summarize({ bucketId: BUCKET, recordingId: 9, recordingType: "Chat::Lines::Text" });
      expect(text.mentioned_person_ids).toEqual([]);

      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::RichText", { content: line })),
        ),
      );
      const rich = await fresh.recordings.summarize({ bucketId: BUCKET, recordingId: 9, recordingType: "Chat::Lines::RichText" });
      expect(rich.mentioned_person_ids).toEqual([VICTOR]);
    });

    it("defaults a required scalar the read omitted to Go's zero value", async () => {
      // Three mutants of these defaults survived the whole suite — including
      // reverting updated_at to "", which is what it was before it was found to
      // be wrong. A default nothing asserts is a silent-regression candidate,
      // and this file has already lost one test that way.
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          // No `id` either: it is a required scalar like the rest, and the
          // first pass at these defaults left it out while the comment above
          // them stated the rule.
          HttpResponse.json({
            content: "hi",
            bucket: { id: BUCKET, name: "B", type: "Project" },
            creator: { id: VICTOR, name: "Victor Cooper" },
          }),
        ),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Comment",
      });

      expect(summary.id).toBe(0);
      expect(summary.status).toBe("");
      expect(summary.type).toBe("");
      expect(summary.app_url).toBe("");
      expect(summary.title).toBe("");
      // Not "": the Go field is a time.Time, whose zero marshals as the zero
      // instant.
      expect(summary.updated_at).toBe("0001-01-01T00:00:00Z");
      // And the key is present rather than dropped, which is the point.
      // Round-tripped through JSON, because the point is the shape a consumer
      // sees: an undefined value still lists under Object.keys but vanishes
      // from the serialized object, which is the failure this guards.
      const serialized = JSON.parse(JSON.stringify(summary)) as Record<string, unknown>;
      for (const key of ["id", "status", "type", "title", "app_url", "content", "updated_at"]) {
        expect(Object.keys(serialized), `${key} survives serialization`).toContain(key);
      }
    });

    it("carries the assignees of an assignable type and omits them elsewhere", async () => {
      server.use(
        http.get(`${BASE_URL}/todos/1.json`, () =>
          HttpResponse.json(recording(1, "Todo", { content: "T", assignees: [{ id: VICTOR, name: "Victor Cooper" }] })),
        ),
        http.get(`${BASE_URL}/comments/2.json`, () => HttpResponse.json(recording(2, "Comment", { content: "" }))),
      );

      const todo = await client.recordings.summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Todo" });
      expect(todo.assignees?.[0]?.id).toBe(VICTOR);

      const comment = await client.recordings.summarize({ bucketId: BUCKET, recordingId: 2, recordingType: "Comment" });
      expect(comment.assignees).toBeUndefined();
    });

    it("keeps a server-sent empty assignee list as [] and leaves an absent one off", async () => {
      server.use(
        http.get(`${BASE_URL}/todos/1.json`, () => HttpResponse.json(recording(1, "Todo", { content: "T", assignees: [] }))),
        http.get(`${BASE_URL}/todos/2.json`, () => HttpResponse.json(recording(2, "Todo", { content: "T" }))),
      );

      const empty = await client.recordings.summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Todo" });
      expect(empty.assignees).toEqual([]);
      expect(JSON.parse(JSON.stringify(empty)).assignees).toEqual([]);

      const absent = await client.recordings.summarize({ bucketId: BUCKET, recordingId: 2, recordingType: "Todo" });
      expect(absent.assignees).toBeUndefined();
    });

    it("prefers a to-do's title over its content, and projects the description as the rich text", async () => {
      server.use(
        http.get(`${BASE_URL}/todos/1.json`, () =>
          HttpResponse.json(recording(1, "Todo", { title: "", content: "Ship it", description: "<div>with care</div>" })),
        ),
      );
      const summary = await client.recordings.summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Todo" });
      expect(summary.title).toBe("Ship it");
      expect(summary.content).toBe("<div>with care</div>");
    });
  });

  describe("refusals", () => {
    it("refuses boost.created before any request", async () => {
      const paths = trackRequests();
      await expect(
        client.recordings.summarize({ bucketId: BUCKET, recordingId: 1, eventType: "boost.created" }),
      ).rejects.toThrow(/names no recording type/);
      expect(paths).toEqual([]);

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1, eventType: "boost.created" })
        .catch((e: unknown) => e);
      expect(err).toBeInstanceOf(RecordingRoutingError);
      expect((err as RecordingRoutingError).kind).toBe("no_recording_type");
      expect((err as RecordingRoutingError).code).toBe("usage");
    });

    it("refuses a type outside the routed set, and a string that is not a feed type", async () => {
      const paths = trackRequests();
      for (const ref of [
        { recordingType: "Timesheet::Entry" },
        { recordingType: "Client::Reply" },
        { eventType: "widget.created" },
        { eventType: "comment" },
        { eventType: "comment." },
        {},
      ]) {
        const err = await client.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, ...ref })
          .catch((e: unknown) => e);
        expect((err as RecordingRoutingError).kind).toBe("unknown_recording_type");
      }
      expect(paths).toEqual([]);
    });

    it("refuses a type that names an Object.prototype member, before any request", async () => {
      // The routing tables take an untrusted string off a feed row, and a plain
      // object literal answers for every Object.prototype member — which would
      // route "constructor" to something that is not a read at all.
      const paths = trackRequests();
      for (const ref of [
        { recordingType: "constructor" },
        { recordingType: "toString" },
        { recordingType: "__proto__" },
        { eventType: "constructor.created" },
        { eventType: "valueOf.created" },
      ]) {
        const err = await client.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, ...ref })
          .catch((e: unknown) => e);
        expect(err).toBeInstanceOf(RecordingRoutingError);
        expect((err as RecordingRoutingError).kind).toBe("unknown_recording_type");
      }
      expect(paths).toEqual([]);
    });

    it("refuses a pointer with no usable ids", async () => {
      const paths = trackRequests();
      for (const ref of [
        { bucketId: 0, recordingId: 1 },
        { bucketId: BUCKET, recordingId: 0 },
        { bucketId: -1, recordingId: 1 },
      ]) {
        const err = await client.recordings
          .summarize({ ...ref, recordingType: "Comment" })
          .catch((e: unknown) => e);
        expect((err as BasecampError).code).toBe("usage");
      }
      expect(paths).toEqual([]);
    });

    it("refuses a read that returned a recording from another bucket", async () => {
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.json({
            ...recording(1, "Comment", { content: "" }),
            bucket: { id: OTHER_BUCKET, name: "Elsewhere", type: "Project" },
          }),
        ),
      );

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
        .catch((e: unknown) => e);

      expect(err).toBeInstanceOf(BucketMismatchError);
      expect((err as BucketMismatchError).kind).toBe("bucket_mismatch");
      // The CODE too. Settled for every SDK on card 41 after Rust shipped
      // `not_found` where this port and three others shipped `usage`:
      // https://app.basecamp.com/2914079/buckets/48699913/card_tables/cards/10308966794
      // `not_found` says the recording is not there, which is false — the read
      // FOUND it, in another bucket, and returned it. The shared fixture now
      // pins this code per identity, so a seventh answer fails a case rather
      // than needing a cross-SDK check to notice it.
      expect((err as BasecampError).code).toBe("usage");
      expect((err as BasecampError).retryable).toBe(false);
      expect((err as BasecampError).httpStatus).toBeUndefined();
      // The code's observable consequence, which is what a divergence actually
      // costs: `exitCode` derives from it, so this verdict exited 2 in Rust
      // before card 41, where it has always exited 1 here. Asserted because the code string alone is a
      // name; the exit status is what a script branches on.
      expect((err as BasecampError).exitCode).toBe(1);

      // The other identities' codes, ASSERTED rather than described: the
      // comment here used to promise four and check one, which is the same
      // claim-wider-than-the-guard this branch has spent the night closing.
      // The cross-SDK reading behind each is in the README table.
      const routing = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1 })
        .catch((e: unknown) => e);
      expect((routing as BasecampError).code).toBe("usage");
      expect((routing as BasecampError).exitCode).toBe(1);
      expect((err as BucketMismatchError).bucketId).toBe(OTHER_BUCKET);
      // Statusless: the transport succeeded, so no status describes the verdict.
      expect((err as BucketMismatchError).httpStatus).toBeUndefined();
    });

    it("accepts a read whose bucket carries no id, as Go's zero value does", async () => {
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.json({
            ...recording(1, "Comment", { content: "" }),
            bucket: { name: "Nameless", type: "Project" },
          }),
        ),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Comment",
      });
      expect(summary.id).toBe(1);
    });

    it("fails the read on a bucket id Go's decoder would refuse, and skips a null one", async () => {
      // Three versions of this check, each fixing the last and each still
      // wrong: `!== undefined` read a malformed id as "no bucket"; `typeof`
      // compared a FRACTION and could report the recording as living in bucket
      // 1.5; `isInteger` stopped fabricating that verdict but still answered
      // "no bucket identified" for a string, a boolean, an array or an object —
      // and that answer is the dangerous one, because it lets a recording in
      // ANOTHER project pass the check as a match. Measured: only `null`
      // decodes into TodoBucket.Id, as zero; every other shape fails the read.
      for (const badBucketId of ['"2085958499"', "true", "false", "[1]", "{}", "1.5"]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/comments/1.json`, () =>
            HttpResponse.text(
              `{"id":1,"title":"t","content":"c","bucket":{"id":${badBucketId},"name":"B","type":"Project"}}`,
              { headers: { "content-type": "application/json" } },
            ),
          ),
        );

        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
          .catch((e: unknown) => e);

        expect(err, badBucketId).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, badBucketId).toBe("api_error");
        expect((err as BasecampError).httpStatus, badBucketId).toBeUndefined();
        // Not a BucketMismatchError: the point is that the check could not be
        // made, not that it failed.
        expect(err, badBucketId).not.toBeInstanceOf(BucketMismatchError);
      }

      // A bucket id past 2^53 is COMPARED, not refused: the safe-integer rule
      // belongs to the sites that build a URL from an id, and nothing is
      // addressed here. JSON.parse rounds it, `ref.bucketId` is a `number` that
      // rounds the same way, and Go raises a mismatch on this body — so a
      // mismatch is what comes back, rather than a failed read invented out of
      // a limitation SPEC waiver 1B.6 already documents.
      const big = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(
            `{"id":1,"title":"t","content":"c","bucket":{"id":9007199254740993,"name":"B","type":"Project"}}`,
            { headers: { "content-type": "application/json" } },
          ),
        ),
      );
      const mismatch = await big.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
        .catch((e: unknown) => e);
      expect(mismatch).toBeInstanceOf(BucketMismatchError);

      // A null id is Go's zero, which its own check skips — the recording is
      // returned rather than refused, and no mismatch is invented.
      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(`{"id":1,"title":"t","content":"c","bucket":{"id":null,"name":"B"}}`, {
            headers: { "content-type": "application/json" },
          }),
        ),
      );
      const summary = await fresh.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Comment",
      });
      expect(summary.id).toBe(1);
    });

    it("reads the projection's own id through the same type rule as every other field", async () => {
      // The one number field the id sweep left on a bare `??` while sweeping
      // the three discovery sites and every string beside it. Measured through
      // generated.Comment: `"1"`, 1.5 and an object are decode errors, null is
      // zero. Without the rule, `{"id":"1"}` came back as the STRING "1" in a
      // field typed `number` — a shape no other SDK can produce.
      for (const id of ['"1"', "1.5", '{"a":1}', "true", "[1]"]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/comments/1.json`, () =>
            HttpResponse.text(`{"id":${id},"title":"t","content":"c"}`, {
              headers: { "content-type": "application/json" },
            }),
          ),
        );
        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
          .catch((e: unknown) => e);
        expect(err, id).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, id).toBe("api_error");
      }

      // And an id past 2^53 is EMITTED, not refused: nothing is addressed with
      // it, JSON.parse has already rounded it, and refusing it would turn
      // waiver 1B.6 into a failed read. Go decodes it and emits it.
      const big = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(`{"id":9007199254740993,"title":"t","content":"c"}`, {
            headers: { "content-type": "application/json" },
          }),
        ),
      );
      const summary = await big.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Comment",
      });
      expect(summary.id).toBe(9007199254740992); // rounded by JSON.parse, per waiver 1B.6
    });

    it("refuses a caller id it could only address after rounding, per id and per reason", async () => {
      // Two ids, two different reasons, and only one of them was covered: the
      // comment argued the comparison sites, which read `bucketId`, while
      // `recordingId` is INTERPOLATED into every read — a rounded value fetches
      // a different recording and reports it as the one asked for. Reverting
      // that half to `isInteger` left the whole suite green.
      const paths = trackRequests();
      // Handlers for the ROUNDED ids, so the request-count assertion is what
      // fails if the guard goes: without them the leaked read dies on MSW's
      // unhandled-request error and the earlier assertion speaks instead,
      // which would make the interesting line decorative.
      server.use(
        http.get(`${BASE_URL}/comments/9007199254740992.json`, () =>
          HttpResponse.json(recording(9007199254740992, "Comment", { content: "" })),
        ),
        http.get(`${BASE_URL}/projects/9007199254740992.json`, () => HttpResponse.json({ id: 1, dock: [] })),
      );
      for (const ref of [
        { bucketId: BUCKET, recordingId: 9007199254740993, recordingType: "Comment" as const },
        { bucketId: 9007199254740993, recordingId: 1, recordingType: "Comment" as const },
      ]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        const err = await fresh.recordings.summarize(ref).catch((e: unknown) => e);
        // The request count FIRST, because it is the assertion that carries the
        // claim: with the guard gone, the read goes out and the two lines below
        // fail on the returned summary, so this one would never be reached to
        // say what actually went wrong. An earlier version put it after the
        // loop with a comment claiming the opposite.
        expect(paths, JSON.stringify(ref)).toEqual([]);
        expect(err, JSON.stringify(ref)).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, JSON.stringify(ref)).toBe("usage");
      }
    });

    it("pins the int64 window where nothing else masks it", async () => {
      // `wireInteger`'s window is masked at the two sites that call it through
      // `numericId` — the dock item and the listing entry — whose safe-integer
      // clause refuses an out-of-range value
      // first — which is why the row beside that clause could not tell the two
      // apart. It is NOT masked everywhere: three call sites reach it directly
      // (the listing's bucket id, this cross-check, and the projection's own
      // id), and the listing row already pinned the bound by feeding 1e20,
      // which the commit that added this row got wrong when it said otherwise.
      // This keeps a second, narrower pin — 9223372036854775808 is a decode
      // error in Go and JSON.parse holds it as exactly 2^63 — at the site whose
      // failure mode is a fabricated verdict rather than a dropped candidate.
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(
            `{"id":1,"title":"t","content":"c","bucket":{"id":9223372036854775808,"name":"B","type":"Project"}}`,
            { headers: { "content-type": "application/json" } },
          ),
        ),
      );

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
        .catch((e: unknown) => e);

      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("api_error");
      expect(err).not.toBeInstanceOf(BucketMismatchError);
      // The hint names the read that failed. `wireInteger` hard-coded the
      // discovery wording until now, so this path — a recording read — told the
      // caller no Campfire could be read from it.
      expect((err as BasecampError).hint).toContain("recording");
      expect((err as BasecampError).hint).not.toContain("Campfire");

      // The window's LOWER end, at the same unmasked site. Go refuses -1e20,
      // and without the clause a bucket id of -1e20 comes back as a
      // bucket_mismatch naming a bucket that cannot exist — which is what
      // `wireInteger`'s comment says the window prevents. At the dock this row
      // would prove nothing: `numericId` refuses it one layer earlier, the same
      // mask that hid the upper bound.
      const low = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(
            `{"id":1,"title":"t","content":"c","bucket":{"id":-1e20,"name":"B","type":"Project"}}`,
            { headers: { "content-type": "application/json" } },
          ),
        ),
      );
      const belowRange = await low.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
        .catch((e: unknown) => e);
      expect(belowRange).toBeInstanceOf(BasecampError);
      expect((belowRange as BasecampError).code).toBe("api_error");
      expect(belowRange).not.toBeInstanceOf(BucketMismatchError);
    });

    it("does not let rounding pass a recording from another project as a match", async () => {
      // The defect this replaces was argued for in a comment: two ids "round
      // identically", so comparing the rounded values was said to still mean
      // something. It does not — rounding is not injective, and 2^53+1 and 2^53
      // are one bucket apart and the same double. A recording from bucket
      // …993 came back as a MATCH for a request against …992, which is the one
      // thing this check exists to prevent.
      //
      // Go compares int64s, so a read whose bucket id is past 2^53 is a
      // different bucket there. Saying mismatch here is the same answer.
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(
            `{"id":1,"title":"t","content":"c","bucket":{"id":9007199254740993,"name":"Other","type":"Project"}}`,
            { headers: { "content-type": "application/json" } },
          ),
        ),
      );

      const err = await client.recordings
        .summarize({ bucketId: 9007199254740992, recordingId: 1, recordingType: "Comment" })
        .catch((e: unknown) => e);

      // The caller's own id is past 2^53 too, so this one is refused before any
      // read: every rule downstream compares it to a value JSON.parse has
      // already rounded.
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("usage");

      // With a caller id this runtime can hold, the read's rounded bucket is a
      // mismatch rather than a match.
      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(
            `{"id":1,"title":"t","content":"c","bucket":{"id":9007199254740993,"name":"Other","type":"Project"}}`,
            { headers: { "content-type": "application/json" } },
          ),
        ),
      );
      const mismatch = await fresh.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
        .catch((e: unknown) => e);
      expect(mismatch).toBeInstanceOf(BucketMismatchError);
    });

    it("names the read that failed in every hint, in both directions", async () => {
      // The hint was fixed in the container helpers and left wrong one helper
      // along: `wireInteger` and `numericId` still hard-coded the discovery
      // wording, so a malformed id on a RECORDING read advised the caller about
      // Campfires. And only the recording direction was asserted, so the mirror
      // — a discovery error naming the recording read — could have shipped the
      // same way.
      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(`{"id":"1","title":"t","content":"c"}`, {
            headers: { "content-type": "application/json" },
          }),
        ),
      );
      const recordingSide = await fresh.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
        .catch((e: unknown) => e);
      expect((recordingSide as BasecampError).hint).toContain("recording");
      expect((recordingSide as BasecampError).hint).not.toContain("Campfire");

      const other = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.text(`{"id":${BUCKET},"dock":[{"id":"77","name":"chat"}]}`, {
            headers: { "content-type": "application/json" },
          }),
        ),
      );
      const discoverySide = await other.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);
      expect((discoverySide as BasecampError).hint).toContain("Campfire");

      // Every helper on the discovery path, not just the one the last fix
      // reached: a dock item's NAME goes through `recordingText`, which
      // hard-coded the recording hint, and a listing entry's bucket id goes
      // through `wireInteger`, whose default nothing asserted. Each row below
      // fails if its helper's hint is flipped, which is what "both directions"
      // has to mean to be worth writing.
      for (const [body, path] of [
        [`{"id":${BUCKET},"dock":[{"id":77,"name":5}]}`, `/projects/${BUCKET}.json`],
      ] as const) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}${path}`, () =>
            HttpResponse.text(body, { headers: { "content-type": "application/json" } }),
          ),
        );
        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
          .catch((e: unknown) => e);
        expect((err as BasecampError).hint, body).toContain("Campfire");
        expect((err as BasecampError).hint, body).not.toContain("summarized");
      }

      // And the listing's bucket id, the one `wireInteger` call that keeps the
      // discovery default.
      const listing = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({ error: "Record not found" }, { status: 404 }),
        ),
        http.get(`${BASE_URL}/chats.json`, () =>
          HttpResponse.text(`[{"id":70,"bucket":{"id":1.5,"name":"B"}}]`, {
            headers: { "content-type": "application/json" },
          }),
        ),
      );
      const listingSide = await listing.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);
      expect((listingSide as BasecampError).hint).toContain("Campfire");
    });

    it("refuses a nested identity Go's decoder refuses, and reads null as absent", async () => {
      // The container sweep stopped at `bucket` while `creator`, `parent` and
      // `assignees` sat three lines away with no rule at all. Measured through
      // generated.Comment and generated.Todo: a number, a string, a boolean or
      // an array in any of those slots is a decode error; null and {} are the
      // zero value.
      for (const [field, value] of [
        ["creator", "42"], ["creator", '"nope"'], ["creator", "[1]"], ["creator", "true"],
        ["parent", "42"], ["parent", '"nope"'], ["parent", "[1]"],
      ] as const) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/comments/1.json`, () =>
            HttpResponse.text(`{"id":1,"title":"t","content":"c","${field}":${value}}`, {
              headers: { "content-type": "application/json" },
            }),
          ),
        );
        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
          .catch((e: unknown) => e);
        expect(err, `${field}=${value}`).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, `${field}=${value}`).toBe("api_error");
      }

      // A non-array assignees list, and a non-object element in one.
      for (const value of ["42", '"nope"', "[42]"]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/todos/1.json`, () =>
            HttpResponse.text(`{"id":1,"title":"t","content":"c","assignees":${value}}`, {
              headers: { "content-type": "application/json" },
            }),
          ),
        );
        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Todo" })
          .catch((e: unknown) => e);
        expect(err, value).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, value).toBe("api_error");
        // The hint belongs to the read that failed. These helpers are shared
        // with Campfire discovery, and for a while a malformed `assignees` on a
        // to-do advised the caller about Campfires — the same "sends a reader
        // hunting for the wrong thing" the value vocabulary was fixed for.
        expect((err as BasecampError).hint, value).not.toContain("Campfire");
        expect((err as BasecampError).hint, value).toContain("recording");
      }

      // And null in any of them is Go's zero value: the key is omitted, not
      // emitted as null, which is what `omitempty` does there.
      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(
            `{"id":1,"title":"t","content":"c","bucket":null,"creator":null,"parent":null}`,
            { headers: { "content-type": "application/json" } },
          ),
        ),
      );
      const summary = await fresh.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Comment",
      });
      const rendered = JSON.parse(JSON.stringify(summary)) as Record<string, unknown>;
      expect("bucket" in rendered).toBe(false);
      expect("creator" in rendered).toBe(false);
      expect("parent" in rendered).toBe(false);
    });

    // Card 39: the container check used to be the whole of it, so
    // `{"creator":{"name":7}}` produced a summary whose `name` was a number in
    // a field the contract declares a string. Every field rather than a sample,
    // and written out as LITERALS rather than imported from the source tables,
    // which is what this protects and what it does not: a row DELETED from
    // PERSON_STRING_FIELDS goes red here, because the literal still sends it;
    // a row ADDED to the source is invisible here, because nothing sends it.
    // The first is the regression card 39 exists to stop, under-typing, and an
    // earlier version of this comment claimed the second protection instead.
    const PERSON_STRINGS = [
      "attachable_sgid", "avatar_url", "bio", "created_at", "email_address", "location",
      "name", "personable_type", "tagline", "time_zone", "title", "tombstoned_at", "updated_at",
    ];
    const PERSON_BOOLS = [
      "admin", "can_access_hill_charts", "can_access_timesheet", "can_manage_people",
      "can_manage_projects", "can_ping", "client", "employee", "owner",
    ];

    const summarizeBody = async (body: string, recordingType = "Comment", path = "comments") => {
      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/${path}/1.json`, () =>
          HttpResponse.text(body, { headers: { "content-type": "application/json" } }),
        ),
      );
      return await fresh.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1, recordingType })
        .catch((e: unknown) => e);
    };

    const BUCKET_JSON = `"bucket":{"id":${BUCKET},"name":"B","type":"Project"}`;

    it("types every field of a nested member, not only the container", async () => {
      const bodies: [string, string][] = [
        ...PERSON_STRINGS.map((f): [string, string] => [
          `creator.${f}`,
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","${f}":7}}`,
        ]),
        ...PERSON_BOOLS.map((f): [string, string] => [
          `creator.${f}`,
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","${f}":"yes"}}`,
        ]),
        ...["title", "type", "url", "app_url"].map((f): [string, string] => [
          `parent.${f}`,
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"parent":{"id":2,"title":"T","${f}":7}}`,
        ]),
        ...["name", "type"].map((f): [string, string] => [
          `bucket.${f}`,
          `{"id":1,"title":"t","content":"c","bucket":{"id":${BUCKET},"name":"B","type":"Project","${f}":7}}`,
        ]),
        // A person's company, both levels. Its id takes the PLAIN reader, not
        // the flexible one the person's own id takes.
        ["creator.company", `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","company":7}}`],
        ["creator.boss", `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","boss":7}}`],
        ["creator.company.name", `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","company":{"id":1,"name":7}}}`],
        ["creator.company.id", `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","company":{"id":"1","name":"N"}}}`],
        // A person's dates away: an object of three strings.
        ["creator.out_of_office", `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","out_of_office":7}}`],
        ...["start_date", "end_date", "back_on_date"].map((f): [string, string] => [
          `creator.out_of_office.${f}`,
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","out_of_office":{"${f}":7}}}`,
        ]),
        // A RecordingParent's bucket, which is a typed struct there — all
        // THREE of its fields. The id had no coverage in any port: a nested
        // bucket has no second reader, where the TOP-LEVEL bucket's id is read
        // again by the cross-project check, and that is what hid it.
        ["parent.bucket", `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"parent":{"id":2,"title":"T","bucket":7}}`],
        ["parent.bucket.name", `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"parent":{"id":2,"title":"T","bucket":{"id":1,"name":7}}}`],
        ["parent.bucket.type", `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"parent":{"id":2,"title":"T","bucket":{"id":1,"type":7}}}`],
        ...['"7"', "true", "7.5", "1e20"].map((bad): [string, string] => [
          `parent.bucket.id ${bad}`,
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"parent":{"id":2,"title":"T","bucket":{"id":${bad},"name":"N"}}}`,
        ]),
        // A parent's own id is a PLAIN int64, not the FlexibleInt64 a person's
        // is: `"7"` resolves for a creator and fails the read here.
        ...['"7"', "true", "7.5", "1e20"].map((bad): [string, string] => [
          `parent.id ${bad}`,
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"parent":{"id":${bad},"title":"T"}}`,
        ]),
      ];
      for (const [label, body] of bodies) {
        const err = await summarizeBody(body);
        expect(err, label).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, label).toBe("api_error");
        expect((err as BasecampError).hint, label).not.toContain("Campfire");
      }
    });

    it("refuses no body the reference accepts", async () => {
      // NULL is a no-op at any depth in Go's decoder, so a present null is not
      // a wrong type at any of these positions.
      for (const field of [...PERSON_STRINGS, ...PERSON_BOOLS, "out_of_office"]) {
        const summary = await summarizeBody(
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","${field}":null}}`,
        );
        expect(summary, `creator.${field}`).not.toBeInstanceOf(BasecampError);
      }

      // `system_label` is NOT a field of generated.Person — the reference
      // ignores it as an unknown key. Typing it here (it IS a field of the
      // hand-written wrapper Person) would refuse a body the reference accepts,
      // which is the direction that matters.
      for (const key of ["system_label", "zzz_unknown"]) {
        const summary = await summarizeBody(
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9,"name":"A","${key}":7}}`,
        );
        expect(summary, key).not.toBeInstanceOf(BasecampError);
      }

      // A todo carries a TodoParent, which has no `bucket` field at all, so the
      // very body that fails on a comment is accepted here.
      const todo = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"parent":{"id":2,"title":"T","bucket":7}}`,
        "Todo",
        "todos",
      );
      expect(todo).not.toBeInstanceOf(BasecampError);

      // And the declared residue: the recording's own unread top-level fields
      // are NOT typed here, where Go's whole-body decode refuses them.
      const residue = await summarizeBody(`{"id":1,"title":"t","content":"c","url":7,${BUCKET_JSON}}`);
      expect(residue).not.toBeInstanceOf(BasecampError);
    });

    it("emits a person id decoded, as the FlexibleInt64 it is", async () => {
      // The conversion, not only the validation. Go's decode turns "007" into
      // 7 and the non-numeric sentinel into 0, so emitting the raw string left
      // this port's `creator.id` a string where every other SDK gives a number.
      const seven = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":"007","name":"A"}}`,
      );
      expect((seven as { creator?: { id?: unknown } }).creator?.id).toBe(7);

      const sentinel = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":"basecamp","name":"A"}}`,
      );
      expect((sentinel as { creator?: { id?: unknown } }).creator?.id).toBe(0);

      // A shape FlexibleInt64 refuses outright fails the read. The int64
      // WINDOW applies to a number as well as to a string: an earlier spelling
      // bounded the string branch and left the number branch on a bare
      // `Number.isInteger`, so `1e20` — which Go, Ruby and Python all refuse —
      // came back as a person id of 10^20.
      for (const value of ["{}", "true", "7.5", '"9223372036854775808"', "1e20", "-1e300", "9223372036854775808"]) {
        const err = await summarizeBody(
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":${value},"name":"A"}}`,
        );
        expect(err, value).toBeInstanceOf(BasecampError);
      }

      // An id this runtime cannot hold EXACTLY is refused rather than rounded.
      // The reference accepts these and carries them exactly; JavaScript
      // cannot, and `Number(BigInt("9223372036854775807"))` is 2^63 — the very
      // value the overflow guard one line above exists to reject. Refusing is
      // the direction that does not hand a caller a person id naming someone
      // else.
      for (const value of ['"9223372036854775807"', '"9007199254740993"']) {
        const err = await summarizeBody(
          `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":${value},"name":"A"}}`,
        );
        expect(err, value).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).message, value).toContain("exactly");
      }

      // The largest id that IS exact still resolves, so the guard above cannot
      // be satisfied by refusing every large id.
      const safe = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":"9007199254740991","name":"A"}}`,
      );
      expect((safe as { creator?: { id?: unknown } }).creator?.id).toBe(9007199254740991);

      // And the pre-pass no longer NARROWS that. `normalizePersonIds` rewrites
      // the id of anything carrying `personable_type` before a composite sees
      // the body, and it used to turn every id past 2^53 into 0-plus-system_label
      // -- the SYSTEM ACTOR, for a real person Go reads exactly -- so this same id
      // came back as person 0 when tagged while the untagged spelling above was
      // refused. That collapse was a defect, fixed in #908: the pre-pass now
      // reads the id Go reads and, unable to hold it in a number, leaves the
      // string in place for the reader, which refuses it exactly as it does
      // above. Tagged and untagged agree, and neither names the system actor.
      const prepassed = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":"9223372036854775807","name":"A","personable_type":"User"}}`,
      );
      expect(prepassed).toBeInstanceOf(BasecampError);
      expect((prepassed as BasecampError).message).toContain("exactly");
    });

    it("emits a parent's and a bucket's id decoded, as the plain int64 they are", async () => {
      // A null id is the zero value in Go and reaches a caller as 0 there and
      // in Ruby. Reading it and then emitting the member verbatim left it as
      // `null` in a field typed `number` — the same read-one-way-emit-another
      // defect this file already fixed on a person id, one member over.
      const summary = await summarizeBody(
        `{"id":1,"title":"t","content":"c","bucket":{"id":null,"name":"B","type":"Project"},"parent":{"id":null,"title":"P"}}`,
      );
      expect(summary).not.toBeInstanceOf(BasecampError);
      expect((summary as { parent?: { id?: unknown } }).parent?.id).toBe(0);
      expect((summary as { bucket?: { id?: unknown } }).bucket?.id).toBe(0);

      // An ABSENT id is still not invented, for a parent or for a creator.
      const absentParent = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"parent":{"title":"P"}}`,
      );
      expect("id" in ((absentParent as { parent?: object }).parent ?? {})).toBe(false);

      const absentCreator = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"name":"A"}}`,
      );
      expect("id" in ((absentCreator as { creator?: object }).creator ?? {})).toBe(false);
    });

    it("emits a null nested label as the empty string, as Go and Ruby do", async () => {
      // `Person.name` and `RecordingBucket.name` are `string` and
      // `RecordingParent.title` is `string`, so a JSON null is Go's zero value
      // and reaches a caller as "" there and in Ruby. Passing the member
      // through left it as `null` in a field typed `string` — the same
      // read-one-way-emit-another defect the id tests above close, on the one
      // other field the emptiness rule reads. Ruby pins its side in
      // `test_a_null_nested_label_is_emitted_as_an_empty_string`.
      const cases: [string, string, string][] = [
        ["creator", "name", `${BUCKET_JSON},"creator":{"id":9,"name":null}`],
        ["parent", "title", `${BUCKET_JSON},"parent":{"id":9,"title":null}`],
        ["bucket", "name", `"bucket":{"id":${BUCKET},"name":null,"type":"Project"}`],
      ];
      for (const [member, label, json] of cases) {
        const summary = await summarizeBody(`{"id":1,"title":"t","content":"c",${json}}`);
        expect(summary, `${member}.${label}`).not.toBeInstanceOf(BasecampError);
        const emitted = (summary as Record<string, Record<string, unknown> | undefined>)[member];
        expect(emitted?.[label], `${member}.${label}`).toBe("");
      }

      // An ABSENT label is not invented: the write-back is for a present null.
      const absent = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"creator":{"id":9}}`,
      );
      expect("name" in ((absent as { creator?: object }).creator ?? {})).toBe(false);
    });

    it("types every assignee exactly as it types the creator", async () => {
      // Go decodes `[]Person`, so the rule reaches every element — including
      // one past the first, which is where a short-circuit would hide.
      const err = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"assignees":[{"id":1,"name":"A"},{"id":2,"name":"B","avatar_url":7}]}`,
        "Todo",
        "todos",
      );
      expect(err).toBeInstanceOf(BasecampError);

      // And the flexible id converts at that level too.
      const summary = await summarizeBody(
        `{"id":1,"title":"t","content":"c",${BUCKET_JSON},"assignees":[{"id":"007","name":"A"}]}`,
        "Todo",
        "todos",
      );
      expect((summary as { assignees?: { id?: unknown }[] }).assignees?.[0]?.id).toBe(7);
    });

    it("reads updated_at as the time.Time it is, not as one more string", async () => {
      // Its Go type is not a string, and its rules are not the string rules.
      // Measured through generated.Comment: null is the zero instant and no
      // error, while "", "not-a-date", "2024-01-02 03:04:05", "2024-02-30T…",
      // a lowercase t or z, and a +0200 offset are all decode errors. Reading
      // it as a string and defaulting with `||` painted "" with the zero
      // instant — a body the reference refuses, coming back with a plausible
      // timestamp instead of a visibly empty one.
      for (const updated of ['""', '"not-a-date"', '"2024-01-02 03:04:05"', '"2024-02-30T03:04:05Z"',
                             '"2024-01-02t03:04:05Z"', '"2024-01-02T03:04:05z"', '"2024-01-02T25:04:05Z"',
                             '"2024-01-02T03:04:05+0200"', "42",
                             // The far side of each range the rows above pin:
                             // one past the offset hour and minute Go allows,
                             // a year with five digits, a February 29th in a
                             // common year, and a bare instant with no zone —
                             // the last of which nothing held before.
                             '"2024-01-02T03:04:05+25:00"', '"2024-01-02T03:04:05+00:61"',
                             '"10000-01-01T00:00:00Z"', '"2023-02-29T03:04:05Z"',
                             '"2024-01-02T03:04:05"', '"2024-01-02T03:04:05.5,5Z"',
                             // And the hour is the ONLY variable-width field:
                             // a single-digit month, day, minute, second or
                             // offset component is refused, so `\d{1,2}`
                             // belongs there and nowhere else.
                             '"2024-1-02T03:04:05Z"', '"2024-01-2T03:04:05Z"',
                             '"2024-01-02T03:4:05Z"', '"2024-01-02T03:04:5Z"',
                             '"2024-01-02T03:04:05+5:30"', '"2024-01-02T03:04:05+05:3"',
                             '"2024-01-02T003:04:05Z"',
                             // A separator with no digits after it: Go refuses
                             // both spellings, and nothing held that until now
                             // — inside the clause the comment cites as fixed.
                             '"2024-01-02T03:04:05.Z"', '"2024-01-02T03:04:05,Z"']) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/comments/1.json`, () =>
            HttpResponse.text(`{"id":1,"title":"t","content":"c","updated_at":${updated}}`, {
              headers: { "content-type": "application/json" },
            }),
          ),
        );
        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
          .catch((e: unknown) => e);
        expect(err, updated).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, updated).toBe("api_error");
        expect((err as BasecampError).httpStatus, updated).toBeUndefined();
      }

      for (const [updated, expected] of [
        ["null", "0001-01-01T00:00:00Z"],
        // The zero instant itself, which an earlier version of this rule
        // REFUSED: `Date.UTC(1, …)` means 1901, so the two-digit-year mapping
        // rejected the very string the null row above returns. A rule that
        // cannot accept its own output is wrong on its face, and years 0000
        // through 0099 went with it.
        ['"0001-01-01T00:00:00Z"', "0001-01-01T00:00:00Z"],
        ['"0000-01-01T00:00:00Z"', "0000-01-01T00:00:00Z"],
        ['"0099-12-31T23:59:59Z"', "0099-12-31T23:59:59Z"],
        // A COMMA is a legal decimal separator to Go's parser (it re-marshals
        // it as a dot); refusing it failed a read the reference completes.
        ['"2024-01-02T03:04:05,5Z"', "2024-01-02T03:04:05,5Z"],
        // And the offset range is wider than a clock: hour 24 and minute 60
        // are both accepted there, measured, so this must not "fix" them.
        ['"2024-01-02T03:04:05+24:00"', "2024-01-02T03:04:05+24:00"],
        ['"2024-01-02T03:04:05+00:60"', "2024-01-02T03:04:05+00:60"],
        ['"9999-12-31T23:59:59Z"', "9999-12-31T23:59:59Z"],
        ['"2024-02-29T03:04:05Z"', "2024-02-29T03:04:05Z"],
        // The HOUR is the one field Go parses at variable width (`stdHour`
        // calls `getnum` with fixed=false), so this decodes there and
        // re-marshals as T03. Refusing it was the same defect as refusing the
        // comma, found by the sweep that was supposed to have covered it.
        ['"2024-01-02T3:04:05Z"', "2024-01-02T3:04:05Z"],
        ['"2024-01-02T3:04:05+05:30"', "2024-01-02T3:04:05+05:30"],
        ['"2024-01-02T03:04:05Z"', "2024-01-02T03:04:05Z"],
        ['"2024-01-02T03:04:05.123456789Z"', "2024-01-02T03:04:05.123456789Z"],
        ['"2024-01-02T03:04:05-07:00"', "2024-01-02T03:04:05-07:00"],
      ] as const) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/comments/1.json`, () =>
            HttpResponse.text(`{"id":1,"title":"t","content":"c","updated_at":${updated}}`, {
              headers: { "content-type": "application/json" },
            }),
          ),
        );
        const summary = await fresh.recordings.summarize({
          bucketId: BUCKET,
          recordingId: 1,
          recordingType: "Comment",
        });
        expect(summary.updated_at, updated).toBe(expected);
      }
    });

    it("refuses a wrong-typed fallback candidate the projection never reaches", async () => {
      // `firstNonEmpty` used to short-circuit, so a bad SECOND candidate was
      // never looked at — while Go's decoder refuses the field whether or not
      // the projection goes on to use it. `{"title":"T","subject":42}` is a
      // failed read there and was a 200 with title "T" here.
      server.use(
        http.get(`${BASE_URL}/messages/1.json`, () =>
          HttpResponse.text(`{"id":1,"title":"T","subject":42,"content":"c"}`, {
            headers: { "content-type": "application/json" },
          }),
        ),
      );
      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Message" })
        .catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("api_error");
      // The message names the field that is wrong, not whichever field the
      // helper was first written for: a card's bad content is not "a title".
      expect((err as BasecampError).message).toContain("a message title");
    });

    it("refuses a wrong-typed text field, and reads a null one as Go's zero value", async () => {
      // One level in from the body check. Measured through generated.Comment:
      // `content: 42`, `true` and `[]` are decode errors; `content: null` is the
      // zero value and no error. Without the refusal, 42 reached
      // mentionedPersonIds and threw a raw TypeError out of summarize.
      for (const content of ["42", "true", "[]", "{}"]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/comments/1.json`, () =>
            HttpResponse.text(`{"id":1,"title":"t","content":${content}}`, {
              headers: { "content-type": "application/json" },
            }),
          ),
        );

        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
          .catch((e: unknown) => e);

        expect(err, content).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, content).toBe("api_error");
        expect((err as BasecampError).httpStatus, content).toBeUndefined();
        // `recordingText`'s own default, which nothing asserted until a review
        // flipped it and the suite stayed green.
        expect((err as BasecampError).hint, content).toContain("recording");
        expect((err as BasecampError).hint, content).not.toContain("Campfire");
      }

      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text(`{"id":1,"title":null,"content":null}`, {
            headers: { "content-type": "application/json" },
          }),
        ),
      );
      const summary = await fresh.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Comment",
      });
      expect(summary).toMatchObject({ id: 1, title: "", content: "" });
    });

    it("falls back past a null title, as Go's zero-value string does", async () => {
      // `{"title":null,"subject":"S"}` decodes in Go with an empty title, so the
      // subject is what the summary carries. Reading null as PRESENT returned it
      // instead, and the caller's `?? ""` turned that into "" — the fallback
      // silently lost and the message summarized under no title at all.
      server.use(
        http.get(`${BASE_URL}/messages/1.json`, () =>
          HttpResponse.text(`{"id":1,"title":null,"subject":"Kickoff","content":"c"}`, {
            headers: { "content-type": "application/json" },
          }),
        ),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Message",
      });
      expect(summary.title).toBe("Kickoff");
    });

    it("refuses a read whose body is not a recording, and reads a null body as Go's zero value", async () => {
      // Measured by decoding each body into generated.Comment: `"hello"`, `[]`,
      // `[{…}]`, `42` and `true` are decode errors that fail the read, and a
      // JSON `null` is a no-op that yields the ZERO recording with no error.
      // Both halves matter here. The refusal is not cosmetic: the arms
      // dereference the body, so a bare string projected every scalar to its
      // default AND left `bucket` absent — which is how a recording in another
      // project came back as a match rather than a bucket_mismatch. The null is
      // the shape that used to throw a raw TypeError out of the SDK.
      for (const body of ['"hello"', "[]", '[{"id":1}]', "42", "true"]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/comments/1.json`, () =>
            HttpResponse.text(body, { headers: { "content-type": "application/json" } }),
          ),
        );

        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
          .catch((e: unknown) => e);

        expect(err, body).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, body).toBe("api_error");
        expect((err as BasecampError).httpStatus, body).toBeUndefined();
      }

      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/comments/1.json`, () =>
          HttpResponse.text("null", { headers: { "content-type": "application/json" } }),
        ),
      );
      const summary = await fresh.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 1,
        recordingType: "Comment",
      });
      expect(summary).toMatchObject({ id: 0, status: "", type: "", title: "", content: "" });
    });

    it("refuses a read whose bucket is not an object, rather than reading it as absent", async () => {
      // The other half of the same defect, and the one with teeth: a bucket
      // that is a string or an array leaves `?.id` undefined, the cross-project
      // check finds nothing to disagree with, and a recording from ANOTHER
      // project is returned as a match. Go fails the read on both bodies.
      // 0, false and "" are in the list because the projection assigns this key
      // on TRUTHINESS: they never became a key at all, so a guard reading
      // `!== undefined` never saw them and they read as "no bucket identified"
      // — the answer that lets a recording in another project pass as a match.
      for (const bucket of ['"nope"', '["x"]', "0", "false", '""', "42"]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/comments/1.json`, () =>
            HttpResponse.text(`{"id":1,"title":"t","content":"c","bucket":${bucket}}`, {
              headers: { "content-type": "application/json" },
            }),
          ),
        );

        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" })
          .catch((e: unknown) => e);

        expect(err, bucket).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, bucket).toBe("api_error");
        expect((err as BasecampError).httpStatus, bucket).toBeUndefined();
      }
    });

    it("explains itself when the service was built without the client's reads", async () => {
      const bare = new RecordingsService(client.raw);
      await expect(
        bare.summarize({ bucketId: BUCKET, recordingId: 1, recordingType: "Comment" }),
      ).rejects.toThrow(/createBasecampClient/);
    });
  });

  describe("chat line discovery", () => {
    const dock = (...campfireIds: number[]) =>
      HttpResponse.json({
        id: BUCKET,
        dock: campfireIds.map((id) => ({ id, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" })),
      });

    const notFound = () => HttpResponse.json({ error: "Record not found" }, { status: 404 });

    const line = (id: number) => recording(id, "Chat::Lines::Text", { content: "hello" });

    it("reads the project dock first and stops at the Campfire that answers", async () => {
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => dock(77)),
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () => HttpResponse.json(line(9))),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });

      expect(paths).toEqual([`/12345/projects/${BUCKET}.json`, "/12345/chats/77/lines/9.json"]);
      expect(summary.campfire_id).toBe(77);
    });

    const ping = (bucketId: number, roomUrl: string) => ({
      id: bucketId,
      title: "Launch crew",
      named: true,
      room_url: roomUrl,
      people: [],
    });
    const roomUrl = (bucketId: number, campfireId: number) =>
      `${BASE_URL}/buckets/${bucketId}/chats/${campfireId}.json`;

    it("finds a ping's line under its Ping's Campfire, and caches the Ping like a dock", async () => {
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/circles/${BUCKET}.json`, () => HttpResponse.json(ping(BUCKET, roomUrl(BUCKET, 88)))),
        http.get(`${BASE_URL}/chats/88/lines/:lineId.json`, ({ params }) => HttpResponse.json(line(Number(params.lineId)))),
      );

      const first = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });
      expect(paths).toEqual([
        `/12345/projects/${BUCKET}.json`,
        `/12345/circles/${BUCKET}.json`,
        "/12345/chats/88/lines/9.json",
      ]);
      expect(first.campfire_id).toBe(88);

      await client.recordings.summarize({ bucketId: BUCKET, recordingId: 10, eventType: "chat.line.created" });
      expect(paths.slice(3)).toEqual(["/12345/chats/88/lines/10.json"]);
    });

    it("never reads a Ping for a project", async () => {
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => dock(77)),
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () => HttpResponse.json(line(9))),
      );
      await client.recordings.summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" });
      expect(paths).toEqual([`/12345/projects/${BUCKET}.json`, "/12345/chats/77/lines/9.json"]);
    });

    it("passes a failed Ping read through, never as unresolved", async () => {
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/circles/${BUCKET}.json`, () =>
          HttpResponse.json({ error: "Pings have been disabled" }, { status: 403 }),
        ),
      );
      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect(err).not.toBeInstanceOf(UnresolvedRecordingError);
      expect((err as BasecampError).code).toBe("forbidden");
      expect((err as BasecampError).httpStatus).toBe(403);
      expect(paths).toEqual([`/12345/projects/${BUCKET}.json`, `/12345/circles/${BUCKET}.json`]);
    });

    it("gives a Ping whose room_url names no Campfire no candidates", async () => {
      for (const url of ["", `${BASE_URL}/buckets/${BUCKET}/todos/5.json`, `${BASE_URL}/chats/5/lines.json`]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
          http.get(`${BASE_URL}/circles/${BUCKET}.json`, () => HttpResponse.json(ping(BUCKET, url))),
          http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json([])),
        );
        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
          .catch((e: unknown) => e);
        expect(err, url).toBeInstanceOf(UnresolvedRecordingError);
        expect((err as UnresolvedRecordingError).campfireIds, url).toEqual([]);
      }
    });

    it("refuses a Ping whose room_url is not text, rather than caching it as no Campfire", async () => {
      for (const bad of [42, {}, false, ["x"]]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        let listings = 0;
        server.use(
          http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
          http.get(`${BASE_URL}/circles/${BUCKET}.json`, () => HttpResponse.json({ ...ping(BUCKET, ""), room_url: bad })),
          http.get(`${BASE_URL}/chats.json`, () => {
            listings++;
            return HttpResponse.json([]);
          }),
        );
        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
          .catch((e: unknown) => e);
        const label = JSON.stringify(bad);
        expect(err, label).toBeInstanceOf(BasecampError);
        expect(err, label).not.toBeInstanceOf(UnresolvedRecordingError);
        expect((err as BasecampError).message, label).toContain("room_url");
        expect((err as BasecampError).hint, label).toContain("Campfire");
        expect(listings, label).toBe(0);
      }
    });

    it("reads the Ping's Campfire id from either room_url spelling", async () => {
      for (const url of [roomUrl(BUCKET, 88), `${BASE_URL}/chats/88.json`, `${BASE_URL}/buckets/${BUCKET}/chats/88`]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
          http.get(`${BASE_URL}/circles/${BUCKET}.json`, () => HttpResponse.json(ping(BUCKET, url))),
          http.get(`${BASE_URL}/chats/88/lines/9.json`, () => HttpResponse.json(line(9))),
        );
        const summary = await fresh.recordings.summarize({
          bucketId: BUCKET,
          recordingId: 9,
          eventType: "chat.line.created",
        });
        expect(summary.campfire_id, url).toBe(88);
      }
    });

    it("falls back to the account listing, filtered to the bucket, in listing order", async () => {
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () =>
          HttpResponse.json([campfire(50, OTHER_BUCKET), campfire(60, BUCKET), campfire(70, BUCKET)]),
        ),
        http.get(`${BASE_URL}/chats/60/lines/9.json`, () => notFound()),
        http.get(`${BASE_URL}/chats/70/lines/9.json`, () => HttpResponse.json(line(9))),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });

      // The Campfire in the other bucket is never tried.
      expect(paths).toEqual([
        `/12345/projects/${BUCKET}.json`,
        `/12345/circles/${BUCKET}.json`,
        "/12345/chats.json",
        "/12345/chats/60/lines/9.json",
        "/12345/chats/70/lines/9.json",
      ]);
      expect(summary.campfire_id).toBe(70);
    });

    it("reads a malformed dock or listing CONTAINER the way Go's decoder reads it", async () => {
      // The id sweep covered the id field at three sites and not the container
      // around it. Measured through generated.Project and []generated.Campfire:
      // a dock that is not an array, and an entry that is not an object, are
      // decode errors that fail the read; a JSON null is the ZERO struct, whose
      // empty name and zero ids each filter already skips. TypeScript did
      // neither — a non-object entry was read for fields it does not have and
      // dropped in silence, and `[null]` threw a raw TypeError out of the SDK
      // on a body the reference reads happily.
      for (const dock of ["5", '"x"', "{}", "true", "[5]", '["x"]', "[[1]]"]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
            HttpResponse.text(`{"id":${BUCKET},"dock":${dock}}`, {
              headers: { "content-type": "application/json" },
            }),
          ),
          http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json([])),
        );

        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
          .catch((e: unknown) => e);

        expect(err, dock).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, dock).toBe("api_error");
        expect((err as BasecampError).httpStatus, dock).toBeUndefined();
        // The container helpers' own defaults, the other two that a flip left
        // green: this is a discovery read and must say so.
        expect((err as BasecampError).hint, dock).toContain("Campfire");
        expect((err as BasecampError).hint, dock).not.toContain("summarized");
      }

      // `null` in either container is Go's zero value, and the search goes on.
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.text(`{"id":${BUCKET},"dock":[null,{"id":77,"name":"chat"}]}`, {
            headers: { "content-type": "application/json" },
          }),
        ),
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );
      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });
      expect(summary.campfire_id).toBe(77);
      expect(paths).toEqual([`/12345/projects/${BUCKET}.json`, "/12345/chats/77/lines/9.json"]);

      // And a null listing entry, which used to throw on `campfire.bucket`.
      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      const listingPaths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () =>
          HttpResponse.text(`[null,${JSON.stringify(campfire(70, BUCKET))}]`, {
            headers: { "content-type": "application/json" },
          }),
        ),
        http.get(`${BASE_URL}/chats/70/lines/9.json`, () => HttpResponse.json(line(9))),
      );
      const found = await fresh.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });
      expect(found.campfire_id).toBe(70);
      expect(listingPaths).toContain("/12345/chats/70/lines/9.json");
    });

    it("omits campfire_id when the line resolved under a zero id, as Go's omitempty does", async () => {
      // The listing keeps an entry whose own id is null as a candidate, so
      // campfire 0 can answer 200 — and Go's `campfire_id,omitempty` drops a
      // zero from the JSON. Setting it unconditionally made TypeScript the one
      // SDK emitting a key the others do not.
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () =>
          HttpResponse.json([{ ...campfire(50, BUCKET), id: null }]),
        ),
        http.get(`${BASE_URL}/chats/0/lines/9.json`, () => HttpResponse.json(line(9))),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });

      expect(summary.id).toBe(9);
      expect("campfire_id" in summary).toBe(false);
      expect(JSON.parse(JSON.stringify(summary))).not.toHaveProperty("campfire_id");
    });

    it("keys the listing on a bucket id past 2^53 instead of failing the read", async () => {
      // The value rule at this site is Go's `c.Bucket.ID == 0` and a map key —
      // the id is never addressed, only compared, so the safe-integer clause
      // that belongs to the URL-building sites does not. Borrowing it failed a
      // listing Go reads: an account whose bucket id is past 2^53 lost every
      // Campfire in it, including the healthy entries beside it.
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () =>
          HttpResponse.text(
            `[{"id":70,"bucket":{"id":9007199254740993,"name":"Other","type":"Project"}},` +
              `{"id":71,"bucket":{"id":${BUCKET},"name":"B","type":"Project"}}]`,
            { headers: { "content-type": "application/json" } },
          ),
        ),
        http.get(`${BASE_URL}/chats/71/lines/9.json`, () => HttpResponse.json(line(9))),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });

      expect(summary.campfire_id).toBe(71);
      // The out-of-range bucket belongs to another project and is not tried.
      expect(paths).not.toContain("/12345/chats/70/lines/9.json");
    });

    it("refuses a dock entry whose name is not a string, rather than reading it as not-a-chat", async () => {
      // Go: `cannot unmarshal number into …dock.0.name of type string`. Here
      // the filter simply found it was not "chat", dropped it, and let
      // discovery conclude — a composite verdict standing in for a failed read,
      // which is the thing the comment three lines above that filter warns
      // against. The id beside it was already guarded; the name was not.
      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.text(`{"id":${BUCKET},"dock":[{"id":77,"name":42}]}`, {
            headers: { "content-type": "application/json" },
          }),
        ),
      );

      const err = await fresh.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);

      // Order matters: the `kind` assertion below never fired, because the
      // mutation it was written for fails the `code` assertion first. It is
      // kept ahead of the code check so it is the one that speaks — what this
      // row is really about is that a malformed dock does not become the
      // composite's own "unresolved" verdict.
      expect((err as { kind?: string }).kind, "a failed read must not become a composite verdict").toBeUndefined();
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("api_error");
    });

    it("refuses a listing entry whose bucket is not an object, rather than dropping it", async () => {
      // Go fails the listing read on all three; dropping the entry instead
      // turns a failed read into "the line is under no Campfire you can see".
      for (const bucket of ["5", '"x"', "[1]", "true"]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
          http.get(`${BASE_URL}/chats.json`, () =>
            HttpResponse.text(`[{"id":70,"bucket":${bucket}}]`, {
              headers: { "content-type": "application/json" },
            }),
          ),
        );

        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
          .catch((e: unknown) => e);

        expect(err, bucket).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code, bucket).toBe("api_error");
        expect((err as BasecampError).httpStatus, bucket).toBeUndefined();
        expect((err as BasecampError).retryable, bucket).toBe(false);
        // `toBeTruthy` was what this said, which is why flipping
        // `sourceObject`'s default hint left the suite green: a wrong hint is
        // truthy too. This is a listing entry's bucket, read while discovering
        // Campfires, and the hint has to say so.
        expect((err as BasecampError).hint, bucket).toContain("Campfire");
        expect((err as BasecampError).hint, bucket).not.toContain("summarized");
        // And the message says what the value IS. The id vocabulary — "out of
        // safe integer range", "not whole" — was reused at sites reading no id,
        // which sent a reader hunting for an oversized id given `"bucket": 0`.
        expect((err as BasecampError).message, bucket).not.toContain("safe integer range");
      }
    });

    it("refuses a listing entry whose id or bucket id is not a whole number, as Go's decoder does", async () => {
      // The second and third id-reading sites. A sibling port found the same
      // defect shape in its own language and reported it as "a fix at one site
      // and a miss at two others", which is exactly what this test is here to
      // rule out: the dock had been enumerated and the listing had not. Both
      // ids decode into an int64 in Go — Campfire.ID and its bucket's — so
      // every shape below fails the campfires read there and takes the whole
      // listing with it. A fraction reaching the search here would have issued
      // GET /chats/1.5/lines/9.
      for (const field of ["id", "bucket"] as const) {
        for (const badId of [true, false, "60", 1.5, 1e20, [1], {}]) {
          const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
          const entry =
            field === "id"
              ? { ...campfire(60, BUCKET), id: badId }
              : { ...campfire(60, BUCKET), bucket: { id: badId, name: "B", type: "Project" } };
          server.use(
            http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
            http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json([entry])),
          );

          const err = await fresh.recordings
            .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
            .catch((e: unknown) => e);

          expect(err, `${field} = ${JSON.stringify(badId)}`).toBeInstanceOf(BasecampError);
          expect((err as BasecampError).code).toBe("api_error");
          expect((err as BasecampError).httpStatus).toBeUndefined();
          expect((err as BasecampError).retryable).toBe(false);
        }
      }
    });

    it("reads a listing entry's null ids the way Go's zero values read", async () => {
      // The one shape that decodes rather than failing, and the two sides of it
      // differ: a null BUCKET id is zero, matches no bucket, and the entry is
      // dropped before it can become a candidate; a null CAMPFIRE id is zero
      // too, and Go filters this source on the bucket alone — so the zero id
      // stays a candidate, spends budget, and is read. Dropping it here would
      // be a quieter search than the reference's.
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () =>
          HttpResponse.json([
            { ...campfire(50, BUCKET), bucket: { id: null, name: "B", type: "Project" } },
            { ...campfire(60, BUCKET), id: null },
            campfire(70, BUCKET),
          ]),
        ),
        http.get(`${BASE_URL}/chats/0/lines/9.json`, () => notFound()),
        http.get(`${BASE_URL}/chats/70/lines/9.json`, () => HttpResponse.json(line(9))),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });

      expect(summary.campfire_id).toBe(70);
      // The entry with no bucket id is never tried; the one with no campfire id is.
      expect(paths).toEqual([
        `/12345/projects/${BUCKET}.json`,
        `/12345/circles/${BUCKET}.json`,
        "/12345/chats.json",
        "/12345/chats/0/lines/9.json",
        "/12345/chats/70/lines/9.json",
      ]);
    });

    it("returns a candidate's non-404 answer as that read's error, and stops there", async () => {
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json([campfire(60, BUCKET), campfire(70, BUCKET)])),
        http.get(`${BASE_URL}/chats/60/lines/9.json`, () => HttpResponse.json({ error: "Access denied" }, { status: 403 })),
        http.get(`${BASE_URL}/chats/70/lines/9.json`, () => HttpResponse.json(line(9))),
      );

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);

      expect((err as BasecampError).code).toBe("forbidden");
      expect(paths).not.toContain("/12345/chats/70/lines/9.json");
    });

    it("reports a line under no visible Campfire as unresolved, not as a failed read", async () => {
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json([campfire(60, BUCKET), campfire(70, BUCKET)])),
        http.get(`${BASE_URL}/chats/:campfireId/lines/9.json`, () => notFound()),
      );

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);

      expect(err).toBeInstanceOf(UnresolvedRecordingError);
      const unresolved = err as UnresolvedRecordingError;
      expect(unresolved.kind).toBe("recording_unresolved");
      expect(unresolved.campfireIds).toEqual([60, 70]);
      expect(unresolved.refreshed).toBe(false);
      // Statelessly distinguishable from a read's own 404: same code, no status.
      // The code is unanimous across Python, Kotlin and Rust, and exit 2 is
      // what a script sees — asserted because the code name is a label and the
      // status is the consequence.
      expect(unresolved.code).toBe("not_found");
      expect(unresolved.exitCode).toBe(2);
      expect(unresolved.httpStatus).toBeUndefined();
    });

    it("reports a budget spent before the listing was consulted as incomplete", async () => {
      // The dock alone exhausts the budget, so the account listing is never
      // reached: candidates may exist there unsearched, and nothing unsearched
      // is ever reported absent.
      const ids = Array.from({ length: MAX_CAMPFIRE_CANDIDATES + 5 }, (_, i) => 100 + i);
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => dock(...ids)),
        http.get(`${BASE_URL}/chats/:campfireId/lines/9.json`, () => notFound()),
      );

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);

      expect(err).toBeInstanceOf(CampfireDiscoveryIncompleteError);
      expect((err as CampfireDiscoveryIncompleteError).kind).toBe("campfire_discovery_incomplete");
      // The code and the status it decides. The merged ports diverged here —
      // Python, Ruby, Rust and this one said `api_error` (exit 7), Kotlin said
      // `usage` (exit 1) — and card 40 settled it as `usage`, non-retryable,
      // for every SDK:
      // https://app.basecamp.com/2914079/buckets/48699913/card_tables/cards/10308122086
      // `usage` is one of only three coarse codes no HTTP response can produce
      // (with `network` and `ambiguous`), and the one of those three that also
      // describes a call the SDK declined to complete, so this verdict can never
      // be read back as a constituent read's own answer.
      expect((err as BasecampError).code).toBe("usage");
      expect((err as BasecampError).exitCode).toBe(1);
      // The other half of that decision, and the half a code change could
      // otherwise carry away with it: both reasons are deterministic for the
      // same account state, so a retry loop would re-run the identical search.
      expect((err as BasecampError).retryable).toBe(false);
      // Statusless: no single read's status describes this verdict.
      expect((err as BasecampError).httpStatus).toBeUndefined();
      expect((err as CampfireDiscoveryIncompleteError).reason).toBe(
        `the candidate budget of ${MAX_CAMPFIRE_CANDIDATES} was spent before the account listing was consulted`,
      );
    });

    it("does not fetch a listing that cannot help, so its failure cannot mask the verdict", async () => {
      // The regression this boundary exists for. With the budget already spent,
      // fetching the listing costs a request that can return no candidate this
      // call may try — and a failure on it would replace a deterministic
      // "incomplete" with a transient error a consumer retries forever.
      const paths = trackRequests();
      const ids = Array.from({ length: MAX_CAMPFIRE_CANDIDATES + 5 }, (_, i) => 100 + i);
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => dock(...ids)),
        http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json({ error: "boom" }, { status: 500 })),
        http.get(`${BASE_URL}/chats/:campfireId/lines/9.json`, () => notFound()),
      );

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);

      expect(err).toBeInstanceOf(CampfireDiscoveryIncompleteError);
      expect(paths).not.toContain("/12345/chats.json");
    });

    it("reports a bucket with more visible Campfires than the budget as incomplete, never absent", async () => {
      // The other side of the boundary: the listing WAS consulted, and ran out
      // of budget partway through its candidates. The verdict is still
      // incomplete, but for the other reason, and the messages say which.
      const campfires = Array.from({ length: MAX_CAMPFIRE_CANDIDATES + 5 }, (_, i) =>
        campfire(100 + i, BUCKET),
      );
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json(campfires)),
        http.get(`${BASE_URL}/chats/:campfireId/lines/9.json`, () => notFound()),
      );

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);

      expect(err).toBeInstanceOf(CampfireDiscoveryIncompleteError);
      expect((err as CampfireDiscoveryIncompleteError).reason).toBe(
        `more than ${MAX_CAMPFIRE_CANDIDATES} visible campfires in the bucket`,
      );
    });

    it("passes a listing failure that is not an overflow through as that read's error", async () => {
      // Only a listing OVER ITS CAP is incomplete. A 403 is not a settled
      // verdict about where the line is, and turning it into one would tell a
      // consumer that discovery finished when the source never answered. One
      // widened catch is all it takes.
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () =>
          HttpResponse.json({ error: "Access denied" }, { status: 403 }),
        ),
      );

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);

      expect((err as BasecampError).code).toBe("forbidden");
      expect(err).not.toBeInstanceOf(CampfireDiscoveryIncompleteError);
      expect(err).not.toBeInstanceOf(UnresolvedRecordingError);
    });

    it("reports a listing past its cap as incomplete, and does not cache it", async () => {
      const paths = trackRequests();
      const overflowing = Array.from({ length: MAX_CAMPFIRE_LISTING + 1 }, (_, i) => campfire(1000 + i, OTHER_BUCKET));
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json(overflowing)),
      );

      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);
      expect(err).toBeInstanceOf(CampfireDiscoveryIncompleteError);
      expect((err as CampfireDiscoveryIncompleteError).reason).toBe(
        "campfire listing exceeds MaxCampfireListing",
      );

      // A failed load leaves nothing behind: the next call reads the listing
      // again rather than serving a half-built snapshot.
      paths.length = 0;
      await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch(() => undefined);
      expect(paths).toContain("/12345/chats.json");
    });

    it("skips a dock item with no id, as Go's zero value does", async () => {
      // An absent key and a JSON null both decode to Go's zero value and are
      // skipped at its own filter. An earlier fix here turned both into a hard
      // error, which failed the whole summarize on a dock entry Go simply
      // ignores — and deleted the test that covered it. This is that test back.
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({
            id: BUCKET,
            dock: [
              { name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" },
              { id: null, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" },
              { id: 77, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" },
            ],
          }),
        ),
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });

      expect(summary.campfire_id).toBe(77);
      expect(paths).toEqual([`/12345/projects/${BUCKET}.json`, "/12345/chats/77/lines/9.json"]);
    });

    it("refuses a dock id it can only address after rounding, though Go decodes it", async () => {
      // The one row that separates the two clauses. Everything else in the list
      // above is refused by the int64 window, which arrived later and quietly
      // took over the whole test — a revert of the SAFE-INTEGER clause left the
      // suite green because 1e20 is past 2^63 and never reached it.
      //
      // 2^53+1 is the value that reaches it: JSON.parse rounds it to
      // 9007199254740992, and Go decodes the literal and would read the line
      // under 9007199254740993. A rounded id addresses a DIFFERENT Campfire, so
      // this is the one place the port refuses a body the reference accepts,
      // per SPEC waiver 1B.6 — and it says so rather than reading some other
      // Campfire's line and calling it this one.
      const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.text(
            `{"id":${BUCKET},"dock":[{"id":9007199254740993,"name":"chat","title":"C","enabled":true}]}`,
            { headers: { "content-type": "application/json" } },
          ),
        ),
      );

      const err = await fresh.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);

      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).toBe("api_error");
      expect((err as BasecampError).message).toContain("out of safe integer range");
      // And nothing was read under the rounded id.
      expect(paths.some((path) => path.includes("9007199254740992"))).toBe(false);
    });

    it("refuses a dock item whose id is not a whole number, as Go's decoder does", async () => {
      // Go never reaches its `item.ID != 0` filter for a malformed id:
      // json.Unmarshal fails and the project read's own error is what surfaces.
      // Dropping the item instead would let discovery go on and report the line
      // unresolved — a composite verdict standing in for a failed read, which is
      // the distinction this whole path exists to protect.
      // Every JSON shape but a whole number in range, measured against Go's own
      // decoders rather than enumerated from what occurred to me: `true`,
      // `false`, a string, a fraction, a number past int64, an array and an
      // object all fail json.Unmarshal into DockItem.ID and take the whole
      // project read with them. (`null` is the one that decodes, to 0, and the
      // test above covers it.) A fraction reaching the search would have issued
      // GET /chats/1.5/lines/{id}; a `true` reaching it, GET /chats/true/....
      // 2^63 is in this list for the int64 window, whose two ends are not
      // symmetric after rounding: 9223372036854775808 rounds to exactly 2^63
      // and is caught, while -9223372036854775809 rounds to exactly -2^63,
      // which is a legal value and cannot be told from it here. Neither LITERAL
      // boundary is
      // PINNED at this call site, and the reason is the mask: `numericId`'s
      // safe-integer clause refuses both before `wireInteger`'s window sees
      // them, so a revert of the window alone is invisible here. The row that
      // does pin it feeds a bucket id, at one of the three sites that call
      // `wireInteger` without `numericId` in front of it. "The one site" is
      // what this said until a review counted them: the correction landed in
      // the sibling comment and not in this one, which is the same fix-in-one-
      // place-only that produced the finding it was correcting.
      for (const badId of [true, false, "77", 1.5, 1e20, [1], {}, 9223372036854775808]) {
        const fresh = createBasecampClient({ accountId: "12345", accessToken: "t", enableRetry: false });
        server.use(
          http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
            HttpResponse.json({
              id: BUCKET,
              dock: [{ id: badId, name: "chat", title: "C", enabled: true, url: "", app_url: "" }],
            }),
          ),
        );

        const err = await fresh.recordings
          .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
          .catch((e: unknown) => e);

        expect(err).toBeInstanceOf(BasecampError);
        expect((err as BasecampError).code).toBe("api_error");
        expect((err as BasecampError).httpStatus).toBeUndefined();
        expect((err as BasecampError).retryable).toBe(false);
        // The message's two complaints are different and were asserted by
        // nothing: a fraction is in range and was carried faithfully, so what
        // is wrong with it is that it is not whole; a value past 2^53 has
        // already been rounded by JSON.parse, so quoting it would report a
        // number the response never carried.
        const message = (err as BasecampError).message;
        if (typeof badId === "number" && !Number.isInteger(badId)) {
          expect(message, String(badId)).toContain(`${badId}, which is not whole`);
        } else if (typeof badId === "number") {
          expect(message, String(badId)).toContain("out of safe integer range");
        }
        expect((err as BasecampError).message).toContain("project dock item");
        expect(err).not.toBeInstanceOf(UnresolvedRecordingError);
      }
    });

    it("skips a zero dock id without failing, as Go's filter does", async () => {
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({
            id: BUCKET,
            dock: [
              { id: 0, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" },
              { id: 77, name: "chat", title: "Campfire", enabled: true, url: "", app_url: "" },
            ],
          }),
        ),
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );

      const summary = await client.recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });

      expect(summary.campfire_id).toBe(77);
      expect(paths).toEqual([`/12345/projects/${BUCKET}.json`, "/12345/chats/77/lines/9.json"]);
    });

    it("does not read a statusless not_found as \"the line is not in this Campfire\"", async () => {
      // `not_found` is also the code an UnresolvedRecordingError carries, and
      // that one is deliberately statusless. A verdict reaching discovery from
      // a hook, a middleware or a caller-supplied read source must surface, not
      // be counted as a candidate saying "not here" and end as unresolved.
      const verdict = new BasecampError("not_found", "a composite's own conclusion");
      const recordings = new RecordingsService(
        client.raw,
        undefined,
        undefined,
        undefined,
        undefined,
        undefined,
        () =>
          ({
            ...client,
            campfires: {
              ...client.campfires,
              getLine: () => Promise.reject(verdict),
            },
          }) as unknown as RecordingReadSources,
      );
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({ id: BUCKET, dock: [{ id: 77, name: "chat", title: "C", enabled: true, url: "", app_url: "" }] }),
        ),
      );

      await expect(
        recordings.summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" }),
      ).rejects.toBe(verdict);
    });

    it("treats a bucket that is not a project as having no dock, and raises any other dock failure", async () => {
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => HttpResponse.json({ error: "nope" }, { status: 500 })),
      );
      const err = await client.recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);
      expect(err).toBeInstanceOf(BasecampError);
      expect((err as BasecampError).code).not.toBe("recording_unresolved");
      expect((err as BasecampError).httpStatus).toBe(500);
    });
  });

  describe("discovery caching", () => {
    /** A service with a clock the test drives, wired to the real client's reads. */
    function serviceWithClock(clock: { ms: number }): RecordingsService {
      return new RecordingsService(
        client.raw,
        undefined,
        undefined,
        undefined,
        undefined,
        undefined,
        () => client,
        () => clock.ms,
      );
    }

    const notFound = () => HttpResponse.json({ error: "Record not found" }, { status: 404 });

    it("reuses the dock snapshot across calls within the TTL, then re-reads it", async () => {
      const clock = { ms: 0 };
      const recordings = serviceWithClock(clock);
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({ id: BUCKET, dock: [{ id: 77, name: "chat", title: "C", enabled: true, url: "", app_url: "" }] }),
        ),
        http.get(`${BASE_URL}/chats/77/lines/:lineId.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );

      await recordings.summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" });
      clock.ms += 60_000;
      await recordings.summarize({ bucketId: BUCKET, recordingId: 10, eventType: "chat.line.created" });
      expect(paths.filter((p) => p === `/12345/projects/${BUCKET}.json`)).toHaveLength(1);

      clock.ms += CAMPFIRE_INDEX_TTL_MS;
      await recordings.summarize({ bucketId: BUCKET, recordingId: 11, eventType: "chat.line.created" });
      expect(paths.filter((p) => p === `/12345/projects/${BUCKET}.json`)).toHaveLength(2);
    });

    it("reuses a Ping's Campfire within the TTL, then re-reads project and Ping", async () => {
      const clock = { ms: 0 };
      const recordings = serviceWithClock(clock);
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => notFound()),
        http.get(`${BASE_URL}/circles/${BUCKET}.json`, () =>
          HttpResponse.json({ id: BUCKET, room_url: `${BASE_URL}/buckets/${BUCKET}/chats/88.json`, people: [] }),
        ),
        http.get(`${BASE_URL}/chats/88/lines/:lineId.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );

      await recordings.summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" });
      clock.ms += 60_000;
      await recordings.summarize({ bucketId: BUCKET, recordingId: 10, eventType: "chat.line.created" });
      expect(paths.filter((p) => p === `/12345/circles/${BUCKET}.json`)).toHaveLength(1);
      expect(paths.filter((p) => p === `/12345/projects/${BUCKET}.json`)).toHaveLength(1);

      clock.ms += CAMPFIRE_INDEX_TTL_MS;
      await recordings.summarize({ bucketId: BUCKET, recordingId: 11, eventType: "chat.line.created" });
      expect(paths.filter((p) => p === `/12345/circles/${BUCKET}.json`)).toHaveLength(2);
      expect(paths.filter((p) => p === `/12345/projects/${BUCKET}.json`)).toHaveLength(2);
    });

    it("re-reads the cached sources before concluding unresolved, but not more often than the floor", async () => {
      const clock = { ms: 0 };
      const recordings = serviceWithClock(clock);
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => HttpResponse.json({ id: BUCKET, dock: [] })),
        http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json([campfire(60, BUCKET)])),
        http.get(`${BASE_URL}/chats/:campfireId/lines/:lineId.json`, () => notFound()),
      );

      // First call: both sources are loaded during the call, so there is
      // nothing older to refresh.
      const first = (await recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e)) as UnresolvedRecordingError;
      expect(first.refreshed).toBe(false);

      // Still inside the floor: the sources are not re-read, and the verdict
      // says so rather than claiming to have looked again.
      clock.ms += 1_000;
      const paths = trackRequests();
      const throttled = (await recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e)) as UnresolvedRecordingError;
      expect(throttled.refreshed).toBe(false);
      expect(paths).not.toContain(`/12345/projects/${BUCKET}.json`);

      // Past the floor: both sources are re-read before the same conclusion.
      clock.ms += 60_000;
      paths.length = 0;
      const refreshed = (await recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e)) as UnresolvedRecordingError;
      expect(refreshed.refreshed).toBe(true);
      expect(paths).toContain(`/12345/projects/${BUCKET}.json`);
      expect(paths).toContain("/12345/chats.json");
    });

    it("gives the dock's refresh its say before the listing is fetched", async () => {
      // The ordering the reference argues for at length: a listing that is down
      // must never stand between a project's line and the one project read that
      // finds it. Here the refreshed dock holds the Campfire and the listing
      // would fail — if the fetch came first, the call would surface a 500.
      const clock = { ms: 0 };
      const recordings = serviceWithClock(clock);
      let dockIds: number[] = [];
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({
            id: BUCKET,
            dock: dockIds.map((id) => ({
              id,
              name: "chat",
              title: "C",
              enabled: true,
              url: "",
              app_url: "",
            })),
          }),
        ),
        http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json({ error: "boom" }, { status: 500 })),
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );

      // First call: empty dock, listing down, so the line is not found and the
      // listing's failure surfaces.
      const first = await recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e);
      expect((first as BasecampError).httpStatus).toBe(500);

      // The Campfire appears, and the clock passes the refresh floor.
      dockIds = [77];
      clock.ms += 60_000;
      const paths = trackRequests();
      const summary = await recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });

      expect(summary.campfire_id).toBe(77);
      expect(paths).not.toContain("/12345/chats.json");
    });

    it("names the candidates the refreshed sources no longer list", async () => {
      const clock = { ms: 0 };
      const recordings = serviceWithClock(clock);
      let visible = [campfire(60, BUCKET), campfire(70, BUCKET)];
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => HttpResponse.json({ id: BUCKET, dock: [] })),
        http.get(`${BASE_URL}/chats.json`, () => HttpResponse.json(visible)),
        http.get(`${BASE_URL}/chats/:campfireId/lines/:lineId.json`, () => notFound()),
      );

      await recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch(() => undefined);

      // 70 goes out of view between the two calls: the second conclusion says
      // visibility changed, rather than silently reporting the same absence.
      visible = [campfire(60, BUCKET)];
      clock.ms += 60_000;
      const err = (await recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e)) as UnresolvedRecordingError;

      expect(err.refreshed).toBe(true);
      expect(err.staleCampfireIds).toEqual([70]);
    });

    /**
     * A service whose dock read is the test's own function, so a loader can
     * fail in ways MSW cannot produce — synchronously, or with an AbortError.
     */
    function serviceWithDockRead(get: () => Promise<{ id: number; dock?: unknown[] }>): RecordingsService {
      return new RecordingsService(
        client.raw,
        undefined,
        undefined,
        undefined,
        undefined,
        undefined,
        () =>
          ({ ...client, projects: { ...client.projects, get } }) as unknown as RecordingReadSources,
      );
    }

    const chatDock = { id: BUCKET, dock: [{ id: 77, name: "chat", title: "C", enabled: true, url: "", app_url: "" }] };

    it("releases the single-flight slot when a loader throws synchronously", async () => {
      // The slot is taken after the wrapper promise exists and its release
      // handler is attached, so no exit can leave a key marked in flight — and
      // a leaked key would park every later caller forever, since a waiter
      // waits with no timeout. This test would hang rather than fail if that
      // ordering were ever inverted.
      let calls = 0;
      const recordings = serviceWithDockRead(() => {
        calls++;
        if (calls === 1) throw new Error("the loader died before it returned a promise");
        return Promise.resolve(chatDock);
      });
      server.use(
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );

      await expect(
        recordings.summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" }),
      ).rejects.toThrow("the loader died");

      const summary = await recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });
      expect(summary.campfire_id).toBe(77);
      expect(calls).toBe(2);
    });

    it("shares one failed load with every waiter rather than re-running it", async () => {
      // An aborted fetch rejects with an AbortError whether a request timeout
      // or a caller's cancellation fired the signal, so a waiter that decided
      // anything from the rejection could not tell a dead caller from a slow
      // server — and would re-run a load Go shares, once per waiter. Nothing
      // reads the rejection: every waiter gets the same object, and the load
      // ran once.
      const aborted = Object.assign(new Error("This operation was aborted"), { name: "AbortError" });
      let calls = 0;
      const recordings = serviceWithDockRead(() => {
        calls++;
        return calls === 1 ? Promise.reject(aborted) : Promise.resolve(chatDock);
      });
      server.use(
        http.get(`${BASE_URL}/chats/77/lines/9.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );

      const outcomes = await Promise.allSettled([
        recordings.summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" }),
        recordings.summarize({ bucketId: BUCKET, recordingId: 10, eventType: "chat.line.created" }),
        recordings.summarize({ bucketId: BUCKET, recordingId: 11, eventType: "chat.line.created" }),
      ]);

      expect(calls).toBe(1);
      for (const outcome of outcomes) {
        expect(outcome.status).toBe("rejected");
        expect((outcome as PromiseRejectedResult).reason).toBe(aborted);
      }

      // And the slot is free afterwards: the next call loads for itself.
      const summary = await recordings.summarize({
        bucketId: BUCKET,
        recordingId: 9,
        eventType: "chat.line.created",
      });
      expect(summary.campfire_id).toBe(77);
      expect(calls).toBe(2);
    });

    it("reads a clock a wall-clock jump cannot move", async () => {
      // The discovery caches time themselves on performance.now(), which is
      // monotonic. On Date.now() a backwards step would keep an entry past its
      // TTL, decline a refresh that was due, and quietly cost the refreshed /
      // stale-candidate signal in the unresolved verdict.
      const paths = trackRequests();
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({ id: BUCKET, dock: [{ id: 77, name: "chat", title: "C", enabled: true, url: "", app_url: "" }] }),
        ),
        http.get(`${BASE_URL}/chats/77/lines/:lineId.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );

      await client.recordings.summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" });

      const wallClock = vi.spyOn(Date, "now").mockReturnValue(Date.now() + 24 * 60 * 60 * 1000);
      try {
        await client.recordings.summarize({ bucketId: BUCKET, recordingId: 10, eventType: "chat.line.created" });
      } finally {
        wallClock.mockRestore();
      }

      // A day of wall clock is far past the TTL; the snapshot is still served.
      expect(paths.filter((path) => path === `/12345/projects/${BUCKET}.json`)).toHaveLength(1);
    });

    it("is unresolved, not incomplete, when a spent budget consulted both sources", async () => {
      // The third property of the budget boundary, and the one that produces a
      // WRONG VERDICT rather than a wasted request. Everything was searched and
      // every candidate answered 404, so nothing is unsearched: the answer is
      // recording_unresolved, which a consumer treats as settled, not
      // campfire_discovery_incomplete, which tells it to look again.
      //
      // The same case makes property 1 observable. The clock is past the
      // refresh floor, so a dock refresh guarded only on `dock.cached` WOULD
      // fire a request here; guarded on the spent budget as well, it does not.
      const clock = { ms: 0 };
      const recordings = serviceWithClock(clock);
      const dockIds = Array.from({ length: MAX_CAMPFIRE_CANDIDATES - 1 }, (_, i) => 200 + i);
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () =>
          HttpResponse.json({
            id: BUCKET,
            dock: dockIds.map((id) => ({
              id,
              name: "chat",
              title: "C",
              enabled: true,
              url: "",
              app_url: "",
            })),
          }),
        ),
        http.get(`${BASE_URL}/chats.json`, () =>
          HttpResponse.json([campfire(300, BUCKET), campfire(400, OTHER_BUCKET)]),
        ),
        http.get(`${BASE_URL}/chats/:campfireId/lines/9.json`, () => notFound()),
      );

      // First call fills both caches and spends the budget exactly: 49 dock
      // candidates and the one the listing adds, with none left over.
      const first = (await recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e)) as UnresolvedRecordingError;
      expect(first).toBeInstanceOf(UnresolvedRecordingError);
      expect(first.campfireIds).toHaveLength(MAX_CAMPFIRE_CANDIDATES);

      // Second call, past the refresh floor, with both sources cached.
      clock.ms += 60_000;
      const paths = trackRequests();
      const err = (await recordings
        .summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" })
        .catch((e: unknown) => e)) as UnresolvedRecordingError;

      expect(err).toBeInstanceOf(UnresolvedRecordingError);
      expect(err).not.toBeInstanceOf(CampfireDiscoveryIncompleteError);
      expect(err.kind).toBe("recording_unresolved");
      expect(err.campfireIds).toHaveLength(MAX_CAMPFIRE_CANDIDATES);
      expect(err.refreshed).toBe(false);
      // Neither source is re-read once the budget is spent.
      expect(paths).not.toContain(`/12345/projects/${BUCKET}.json`);
      expect(paths).not.toContain("/12345/chats.json");
    });

    it("loads a source once for concurrent callers", async () => {
      const paths = trackRequests();
      let listings = 0;
      server.use(
        http.get(`${BASE_URL}/projects/${BUCKET}.json`, () => HttpResponse.json({ id: BUCKET, dock: [] })),
        http.get(`${BASE_URL}/chats.json`, () => {
          listings++;
          return HttpResponse.json([campfire(60, BUCKET)]);
        }),
        http.get(`${BASE_URL}/chats/60/lines/:lineId.json`, () =>
          HttpResponse.json(recording(9, "Chat::Lines::Text", { content: "hi" })),
        ),
      );

      await Promise.all([
        client.recordings.summarize({ bucketId: BUCKET, recordingId: 9, eventType: "chat.line.created" }),
        client.recordings.summarize({ bucketId: BUCKET, recordingId: 10, eventType: "chat.line.created" }),
        client.recordings.summarize({ bucketId: BUCKET, recordingId: 11, eventType: "chat.line.created" }),
      ]);

      expect(listings).toBe(1);
      expect(paths.filter((p) => p === `/12345/projects/${BUCKET}.json`)).toHaveLength(1);
    });
  });
});
