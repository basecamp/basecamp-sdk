import { describe, it, expect } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient } from "../../src/client.js";
import { BasecampError } from "../../src/errors.js";
import {
  FilingMayHaveStartedError,
  FilingRefusedError,
  FilingUnsettledError,
  filingContainerFor,
  filingContainerTakesFolders,
} from "../../src/services/filing-wait.js";

const BASE_URL = "https://3.basecampapi.com/12345";
const filing = (status: string) => ({
  id: 4,
  status,
  type: "Copy",
  source_recording_id: 3001,
  url: `${BASE_URL}/filings/4.json`,
});

describe("RecordingsService.copyAndWait", () => {
  const recordings = () =>
    createBasecampClient({ accountId: "12345", accessToken: "test-token" }).recordings;

  it("ends the wait with the filing still processing", async () => {
    let starts = 0;
    server.use(
      http.post(`${BASE_URL}/recordings/3001/copies.json`, () => {
        starts++;
        return HttpResponse.json(filing("pending"), { status: 201 });
      }),
      http.get(`${BASE_URL}/filings/4.json`, () => HttpResponse.json(filing("processing"))),
    );

    const err = await recordings()
      .copyAndWait(3001, { filingDestinationId: 789 }, { timeoutMs: 600 })
      .catch((e: unknown) => e);
    expect(err).toBeInstanceOf(FilingUnsettledError);
    expect((err as FilingUnsettledError).filing).toMatchObject({ id: 4, status: "processing" });
    expect(err).not.toBeInstanceOf(BasecampError);
    expect(starts).toBe(1);
  });

  it("reports a failed poll as unsettled, not as a refusal", async () => {
    server.use(
      http.post(`${BASE_URL}/recordings/3001/copies.json`, () =>
        HttpResponse.json(filing("pending"), { status: 201 }),
      ),
      http.get(`${BASE_URL}/filings/4.json`, () =>
        HttpResponse.json({ status: 404, error: "Not Found" }, { status: 404 }),
      ),
    );

    const err = await recordings()
      .copyAndWait(3001, { filingDestinationId: 789 })
      .catch((e: unknown) => e);
    expect(err).toBeInstanceOf(FilingUnsettledError);
    expect(((err as FilingUnsettledError).cause as BasecampError).httpStatus).toBe(404);
  });
});

describe("RecordingsService.copyAndWait whose start may have filed", () => {
  // A 409 or 410 is about the start's Idempotency-Key, whose earlier request may
  // have filed (SPEC §13 "Refusals"), so it is no refusal.
  it.each([500, 503, 409, 410])("sends a start answered %i once", async (status) => {
    let starts = 0;
    server.use(
      http.post(`${BASE_URL}/recordings/3001/copies.json`, () => {
        starts++;
        return HttpResponse.json({}, { status });
      }),
    );

    const err = await createBasecampClient({ accountId: "12345", accessToken: "test-token" })
      .recordings.copyAndWait(3001, { filingDestinationId: 789 })
      .catch((e: unknown) => e);
    expect(err).toBeInstanceOf(FilingMayHaveStartedError);
    expect(((err as FilingMayHaveStartedError).cause as BasecampError).httpStatus).toBe(status);
    expect(starts).toBe(1);
  });
});

describe("RecordingsService.moveAndWait request options", () => {
  it("reach the move and every poll", async () => {
    const seen: (string | null)[] = [];
    let polls = 0;
    server.use(
      http.post(`${BASE_URL}/recordings/3001/moves.json`, ({ request }) => {
        seen.push(request.headers.get("X-Trace"));
        return HttpResponse.json(filing("pending"), { status: 201 });
      }),
      http.get(`${BASE_URL}/filings/4.json`, ({ request }) => {
        seen.push(request.headers.get("X-Trace"));
        polls++;
        return HttpResponse.json(
          polls < 2
            ? filing("processing")
            : { ...filing("completed"), destination_recording: { id: 900, type: "Message" } },
        );
      }),
    );

    const done = await createBasecampClient({ accountId: "12345", accessToken: "test-token" })
      .recordings.moveAndWait(3001, { filingDestinationId: 789 }, undefined, {
        headers: { "X-Trace": "t1" },
      });
    expect(done.status).toBe("completed");
    expect(seen).toEqual(["t1", "t1", "t1"]);
  });

  it.each(["moveAndWait", "copyAndWait"] as const)("keep the values %s was called with", async (method) => {
    const seen: (string | null)[] = [];
    const requestOptions = { headers: { "X-Trace": "t1" } };
    server.use(
      http.post(`${BASE_URL}/recordings/3001/:verb`, ({ request }) => {
        seen.push(request.headers.get("X-Trace"));
        requestOptions.headers["X-Trace"] = "changed";
        return HttpResponse.json(filing("pending"), { status: 201 });
      }),
      http.get(`${BASE_URL}/filings/4.json`, ({ request }) => {
        seen.push(request.headers.get("X-Trace"));
        return HttpResponse.json({
          ...filing("completed"),
          destination_recording: { id: 900, type: "Message" },
        });
      }),
    );

    await createBasecampClient({ accountId: "12345", accessToken: "test-token" })
      .recordings[method](3001, { filingDestinationId: 789 }, undefined, requestOptions);
    expect(seen).toEqual(["t1", "t1"]);
  });

  it("the SDK refuses are a refused filing that sends nothing", async () => {
    const err = await createBasecampClient({ accountId: "12345", accessToken: "test-token" })
      .recordings.copyAndWait(3001, { filingDestinationId: 789 }, undefined, {
        headers: { "Idempotency-Key": "" },
      })
      .catch((e: unknown) => e);
    expect(err).toBeInstanceOf(FilingRefusedError);
    expect(((err as FilingRefusedError).cause as BasecampError).code).toBe("usage");
  });
});

describe("RecordingsService.copyAndWait with a malformed poll", () => {
  it("keeps the filing it last read", async () => {
    server.use(
      http.post(`${BASE_URL}/recordings/3001/copies.json`, () =>
        HttpResponse.json(filing("pending"), { status: 201 }),
      ),
      http.get(`${BASE_URL}/filings/4.json`, () => HttpResponse.json([])),
    );

    const err = await createBasecampClient({ accountId: "12345", accessToken: "test-token" })
      .recordings.copyAndWait(3001, { filingDestinationId: 789 })
      .catch((e: unknown) => e);
    expect(err).toBeInstanceOf(FilingUnsettledError);
    expect((err as FilingUnsettledError).filing.id).toBe(4);
  });
});

describe("filingContainerFor", () => {
  it.each([
    ["Kanban::Card", "Kanban::Triage", "kanban_board"],
    ["Kanban::Column", "Kanban::Board", "kanban_board"],
    ["Message", "Message::Board", "message_board"],
    ["Document", "Vault", "vault"],
    ["Upload", "Vault", "vault"],
    ["CloudFile", "Vault", "vault"],
    ["GoogleDocument", "Vault", "vault"],
    ["Vault", "Vault", "vault"],
    ["Schedule::Entry", "Schedule", "schedule"],
    ["Question", "Questionnaire", "questionnaire"],
    ["Inbox::Forward", "Inbox", "inbox"],
    ["Todolist", "Todoset", "todoset"],
    ["Todolist", "Todolist", "todolist"],
    ["Todo", "Todolist", "todolist"],
    ["Vault", "", undefined],
    ["Message::Board", "", undefined],
    ["Kanban::Triage", "Kanban::Board", undefined],
    ["Comment", "Message", undefined],
    ["Question::Answer", "Question", undefined],
  ])("%s under %s files into %s", (recording, parent, want) => {
    const got = filingContainerFor(recording, parent);
    expect(got).toBe(want);
    if (got) expect(filingContainerTakesFolders(got)).toBe(got === "vault");
  });
});
