/**
 * Fields BC3 serves on chat lines, comments and Docs & Files items, read
 * through the generated services. vitest strips types without checking them;
 * `npm run typecheck` is what proves each member is declared.
 */
import { beforeEach, describe, expect, it } from "vitest";
import { http, HttpResponse } from "msw";
import { server } from "../setup.js";
import { createBasecampClient, type BasecampClient } from "../../src/client.js";
import galleryLines from "../../../spec/fixtures/campfires/gallery_lines.json" with { type: "json" };
import playAndCodeLines from "../../../spec/fixtures/campfires/play_and_code_lines.json" with { type: "json" };
import uploadLine from "../../../spec/fixtures/campfires/upload_line_get.json" with { type: "json" };
import cardTable from "../../../spec/fixtures/cards/card_table.json" with { type: "json" };
import cloudFile from "../../../spec/fixtures/cloud_files/get.json" with { type: "json" };
import comment from "../../../spec/fixtures/comments/get.json" with { type: "json" };
import replies from "../../../spec/fixtures/comments/replies_list.json" with { type: "json" };
import document from "../../../spec/fixtures/documents/get.json" with { type: "json" };
import files from "../../../spec/fixtures/everything/files.json" with { type: "json" };
import googleDocument from "../../../spec/fixtures/google_documents/get.json" with { type: "json" };
import personalAgent from "../../../spec/fixtures/people/get-personal-agent.json" with { type: "json" };
import searchResults from "../../../spec/fixtures/search/results.json" with { type: "json" };
import todo from "../../../spec/fixtures/todos/get.json" with { type: "json" };
import upload from "../../../spec/fixtures/uploads/get.json" with { type: "json" };
import vault from "../../../spec/fixtures/vaults/get.json" with { type: "json" };

describe("served reads", () => {
  let client: BasecampClient;

  beforeEach(() => {
    client = createBasecampClient({ accountId: "12345", accessToken: "test-token", enableRetry: false });
  });

  const serving = (path: string, body: object) =>
    server.use(http.get(`https://3.basecampapi.com/12345${path}`, () => HttpResponse.json(body)));

  // title and type are optional, and BC3 sent neither before #15104.
  const withoutTitleAndType = replies.map((reply) =>
    reply.original ? { ...reply, original: { ...reply.original, title: undefined, type: undefined } } : reply
  );

  it.each([
    ["as served", replies, "Re: We won Leto!", "Comment"],
    ["without title and type on the original", withoutTitleAndType, undefined, undefined],
  ])("lists comments with their boosts and replies, %s", async (_name, body, title, type) => {
    serving("/recordings/1/comments.json", body);
    const [boosted, reply, orphan] = await client.comments.list(1);

    expect(boosted!.boosts!.map((boost) => boost.booster!.name)).toEqual(
      replies[0]!.boosts.map((boost) => boost.booster.name)
    );
    expect(boosted!.boosts).toHaveLength(2);
    expect([boosted!.original_id, boosted!.excerpt, boosted!.original]).toEqual([undefined, undefined, undefined]);

    expect(reply!.boosts).toEqual([]);
    expect([reply!.original_id, reply!.excerpt]).toEqual([boosted!.id, "Super excited to get going!"]);
    const original = reply!.original!;
    expect([original.id, original.status, original.created_at, original.url, original.app_url]).toEqual([
      boosted!.id,
      "active",
      boosted!.created_at,
      boosted!.url,
      boosted!.app_url,
    ]);
    expect([original.content, original.creator.name]).toEqual([boosted!.content, boosted!.creator.name]);
    expect([original.title, original.type]).toEqual([title, type]);
    expect(original.content_attachments).toHaveLength(1);

    expect([orphan!.original_id, orphan!.excerpt, orphan!.original]).toEqual([1069479370, "Great job", undefined]);
  });

  it("reads a comment sent without boosts or an original", async () => {
    serving("/comments/1.json", comment);
    const read = await client.comments.get(1);
    expect([read.boosts, read.original_id, read.excerpt, read.original]).toEqual(Array(4).fill(undefined));
  });

  it("lists chat lines with their uuid and file fields", async () => {
    serving("/chats/1/lines.json", galleryLines);
    const [gallery, text, reply] = await client.campfires.listLines(1);

    expect([gallery!.uuid, text!.uuid, reply!.uuid]).toEqual(["gallery-4f1c", null, "reply-9b2e"]);
    expect(gallery!.title).toBe("Leto hinges");
    const attachments = gallery!.attachments!;
    expect(attachments.map((a) => [a.byte_size, a.width, a.height])).toEqual([
      [204800, 1024, 768],
      [5242880, null, null],
      [512, null, null],
    ]);
    expect(attachments.map((a) => [a.key, a.previewable, a.processing_preview])).toEqual([
      ["sample-key-hinge", true, undefined],
      ["sample-key-demo", true, true],
      ["sample-key-parts", false, undefined],
    ]);
    expect([attachments[0]!.preview_url, attachments[0]!.thumbnail_url]).toEqual([
      "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full",
      "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card",
    ]);
    expect(reply!.original!.attachments![0]!.key).toBe("sample-key-hinge");
  });

  it("reads a chat line sent without a uuid or file fields", async () => {
    serving("/chats/1/lines/2.json", uploadLine);
    const line = await client.campfires.getLine(1, 2);
    expect(line.uuid).toBeUndefined();
    const { width, height, key, previewable } = line.attachments![0]!;
    expect([width, height, key, previewable]).toEqual(Array(4).fill(undefined));
  });

  it.each([
    ["/vaults/1.json", vault, "blue", (c: BasecampClient) => c.vaults.get(1)],
    ["/documents/1.json", document, "green", (c: BasecampClient) => c.documents.get(1)],
    ["/uploads/1.json", upload, "orange", (c: BasecampClient) => c.uploads.get(1)],
    ["/cloud_files/1.json", cloudFile, "aqua", (c: BasecampClient) => c.cloudFiles.cloudFile(1)],
    ["/google_documents/1.json", googleDocument, "purple", (c: BasecampClient) => c.googleDocuments.googleDocument(1)],
  ])("reads the color at %s", async (path, body, color, get) => {
    serving(path, body);
    expect((await get(client)).color).toBe(color);
    serving(path, { ...body, color: null });
    expect((await get(client)).color).toBeNull();
    serving(path, { ...body, color: undefined });
    expect((await get(client)).color).toBeUndefined();
  });

  it("lists every file with its color", async () => {
    serving("/files.json", files);
    const read = await client.everything.everythingFiles();
    expect(read.map((file) => file.color)).toEqual(["orange", null, undefined]);
  });

  it("lists the previews of an attached file", async () => {
    serving("/files.json", files);
    const read = await client.everything.everythingFiles();
    expect(read.map((file) => [file.previewable, file.preview_url, file.thumbnail_url])).toEqual([
      [undefined, undefined, undefined],
      [undefined, undefined, undefined],
      [
        true,
        "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full",
        "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card",
      ],
    ]);
  });

  it("reads the caption of a file in a to-do's notes", async () => {
    serving("/todos/1.json", todo);
    const { description_attachments } = await client.todos.get(1);
    expect(description_attachments.map((file) => file.caption)).toEqual(["The locator board, front side", null]);
  });

  it("lists the sound, picture and language of a chat line", async () => {
    serving("/chats/1/lines.json", playAndCodeLines);
    const [play, code] = await client.campfires.listLines(1);

    expect([play!.sound_url, play!.image_url, play!.content, play!.language]).toEqual([
      "https://3.basecamp.com/sounds/nyan.mp3",
      "https://3.basecamp.com/images/nyan.gif",
      undefined,
      undefined,
    ]);
    expect([play!.original!.language, play!.original!.sound_url, play!.original!.image_url]).toEqual([
      "ruby",
      undefined,
      undefined,
    ]);
    expect([code!.language, code!.sound_url, code!.image_url]).toEqual(["ruby", undefined, undefined]);
    expect([code!.original!.sound_url, code!.original!.image_url]).toEqual([
      "https://3.basecamp.com/sounds/trombone.mp3",
      "https://3.basecamp.com/images/trombone.gif",
    ]);
  });

  it("reads who a personal agent works for", async () => {
    serving("/people/1.json", personalAgent);
    expect((await client.people.get(1)).boss).toEqual({ id: 1049715915, name: "Victor Cooper" });
  });

  it("reads a message's category in search results", async () => {
    serving("/search.json", searchResults);
    const [message, todo] = await client.search.search("leto");
    expect(message!.category).toEqual({ id: 1069479340, name: "Announcement", icon: "📢" });
    expect(todo!.category).toBeUndefined();
  });

  it("reads a card table's stream name", async () => {
    serving("/card_tables/1.json", cardTable);
    expect((await client.cardTables.get(1)).signed_stream_name).toBe(cardTable.signed_stream_name);
  });
});
