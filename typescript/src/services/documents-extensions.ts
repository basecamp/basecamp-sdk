import { DocumentsService as GeneratedDocumentsService } from "../generated/services/documents.js";
import { snapshotRequestOptions, type RequestOptions } from "../request-options.js";
import type { Document } from "../generated/services/documents.js";
import { editReadOptions, recordAssignments, setMembers } from "./edit-fields.js";

/**
 * Request parameters for update. Both fields are optional: a field you leave
 * out is not sent, and Basecamp keeps it as it is. `""` clears.
 */
export interface UpdateDocumentRequest {
  /** Plain-text title. Omit to leave unchanged; `""` clears it. */
  title?: string;
  /** Rich text body (HTML). Omit to leave unchanged; `""` clears it. */
  content?: string;
  /**
   * The `content_version` of the read this update is based on. When the
   * document has been edited since, the update is refused with a
   * `ContentVersionConflictError` and nothing is saved. Send the version you
   * read, never one fetched just to send: a fresh version always matches, and
   * the update then erases the edit it should have stopped at. Omit to update
   * unchecked.
   */
  contentVersion?: string;
}

/**
 * A document's writable fields, handed to the `edit` callback and seeded from
 * the read. Only the fields the callback assigns are sent; Basecamp keeps the
 * rest. Clearing a field means assigning it `""`.
 */
export interface DocumentFields {
  /** Plain-text title. Assign `""` to clear — the document then reads back as "Untitled". */
  title: string;
  /** Rich text body (HTML). Assign `""` to clear. */
  content: string;
}

/** The members `update` and `edit` may send. */
const MEMBERS = ["title", "content"] as const;

/**
 * DocumentsService with `update` and `edit` on top of the generated surface
 * (`get`, `replace`, ...).
 *
 * Basecamp keeps every field a document update leaves out (bc3#15113), so both
 * send only what the caller set, through the replace operation: hooks observe
 * `ReplaceDocument` (after `GetDocument`, for `edit`). `replace` is the write
 * of the whole writable state.
 *
 * Publishing a draft (`status: "active"`) is not part of this surface: the
 * spec models only `title` and `content`.
 */
export class DocumentsService extends GeneratedDocumentsService {
  /**
   * Sets the given fields on a document in one PUT. A field you leave out is
   * not sent, and Basecamp keeps it; `""` clears. A request that sets nothing
   * is sent as it is, an empty body.
   *
   * It reads nothing, so without `contentVersion` it overwrites an edit someone
   * saved after your read. Pass the `content_version` of that read to have the
   * update refused instead.
   *
   * @param documentId - The document ID
   * @param req - Fields to set; fields left out are kept
   * @param requestOptions - Per-call request options (SPEC §13)
   * @returns The updated Document
   * @throws {ContentVersionConflictError} If the document was edited after the `contentVersion` sent
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * // Retitle without touching the body.
   * await client.documents.update(123, { title: "Q3 Plan" });
   * ```
   */
  async update(documentId: number, req: UpdateDocumentRequest, requestOptions?: RequestOptions): Promise<Document> {
    return this.replacePartial(documentId, { ...setMembers(req, MEMBERS), ...setMembers(req, ["contentVersion"]) }, snapshotRequestOptions(requestOptions));
  }

  /**
   * Edits a document through a callback: GETs the document, hands the
   * callback its writable fields seeded from the read, and PUTs only the
   * fields the callback assigned or changed in place. Assigning the value the
   * read returned still sends it. A callback that assigns nothing sends no PUT, and `edit` returns
   * the document it read. If the callback throws (or rejects), nothing is
   * written.
   *
   * The PUT carries the `content_version` the GET read. If anyone edits the
   * title or content between the two, `edit` throws a
   * `ContentVersionConflictError` and saves nothing, whichever field the
   * callback assigned. Call `edit` again to run the callback on the document as
   * it is now; `edit` never does so by itself.
   *
   * @param documentId - The document ID
   * @param fn - Callback that assigns the fields to change
   * @param requestOptions - Per-call request options (SPEC §13), passed to the read and the write
   * @returns The updated Document, or the document as read when nothing was assigned
   * @throws {ContentVersionConflictError} If the document was edited between the read and the write
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * await client.documents.edit(123, (d) => {
   *   d.title = `🚨 ${d.title}`;
   *   d.content = ""; // clears the body
   * });
   * ```
   */
  async edit(
    documentId: number,
    fn: (d: DocumentFields) => void | Promise<void>,
    requestOptions?: RequestOptions,
  ): Promise<Document> {
    // The call's one frozen snapshot, used by the read and the write.
    requestOptions = snapshotRequestOptions(requestOptions);
    const current = await this.get(documentId, editReadOptions(requestOptions));
    const fields: DocumentFields = { title: current.title ?? "", content: current.content ?? "" };
    const { view, edited } = recordAssignments(fields);
    await fn(view);
    const assigned = edited();
    if (!MEMBERS.some((key) => assigned.has(key))) return current;
    const body = { ...setMembers(fields, MEMBERS, assigned), contentVersion: current.content_version ?? undefined };
    return this.replacePartial(documentId, body, requestOptions);
  }
}
