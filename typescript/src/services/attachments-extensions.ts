/**
 * `AttachmentsService.upload` — a file to an `attachable_sgid` in one call
 * (SPEC §18 "Attachment Uploads").
 *
 * Hand-written composition over the two generated direct-upload operations:
 * `createDirectUpload` stages an attachment awaiting its file and answers its
 * sgid, then `uploadDirectUpload` PUTs the bytes to that sgid's route. Both are
 * generated calls, so hooks see `CreateDirectUpload` and `UploadDirectUpload`
 * under their own names (§18 rule 3) and the caller's request options reach
 * each (rule 7). It lives in `src/services/*-extensions.ts` and is wired in
 * `client.ts`, the placement §18 rule 5 designates for TypeScript.
 *
 * The PUT is addressed by sgid on the client's own base URL. The create also
 * answers a `direct_upload.url`; the composite never follows it, so the
 * `Authorization` header never leaves the configured origin.
 *
 * The PUT carries `Content-MD5` (RFC 1864). Once bc3 has stored a direct
 * upload's file, it answers a repeat PUT 204 only when that header names the
 * stored file, and 403 otherwise, so the header is what makes a resend safe
 * after an answer was lost. A caller of the generated `uploadDirectUpload`
 * computes nothing for free: it passes `Content-MD5` in its request options'
 * `headers` to make its own resends safe the same way.
 */

import { BasecampError, Errors } from "../errors.js";
import { AttachmentsService as GeneratedAttachmentsService } from "../generated/services/attachments.js";
import { markSentOnce, type RequestBody } from "../executor.js";
import { markSdkSetHeaders, snapshotRequestOptions, type RequestOptions } from "../request-options.js";
import { blobContentMD5, contentMD5, streamContentMD5 } from "../md5.js";

/**
 * A stream of a file's bytes, with the length bc3 needs before the first byte
 * is sent. `stream` is best given as a function that opens a fresh stream:
 * the PUT is idempotent and may be resent (§7), each time from byte zero. A
 * `ReadableStream` itself can be read once, so a resend of one fails.
 *
 * A function is also opened once more, before anything is sent, to compute
 * the PUT's `Content-MD5`. A bare `ReadableStream` cannot be read twice
 * without holding the whole file, so its PUT goes without that header.
 */
export interface UploadStreamSource {
  stream: ReadableStream<Uint8Array> | (() => ReadableStream<Uint8Array>);
  /** The stream's exact length in bytes. */
  size: number;
}

/** What `upload` reads a file from. A `File` names itself. */
export type UploadSource = Uint8Array | ArrayBuffer | Blob | UploadStreamSource;

/** Options for {@link AttachmentsService.upload}. */
export interface UploadAttachmentOptions {
  /** The file's name. Defaults to a `File`'s own name; required for bytes, a plain `Blob` or a stream. */
  filename?: string;
  /** The file's MIME type; `""` counts as unset. Defaults to a `Blob`'s own non-empty type, then the type the filename's extension names, else `application/octet-stream`. */
  contentType?: string;
  /**
   * Upload progress: bytes sent so far and the total. A stream reports each
   * chunk as it goes out; bytes and a `Blob`, which the platform sends whole,
   * report once, on completion. A throwing callback never fails the upload.
   */
  onProgress?: (sent: number, total: number) => void;
}

/** The hints §18's error table supplies, word for word in every SDK. */
export const UPLOAD_HINTS = {
  storageFull: "The account has reached its storage limit. Free up space or upgrade before uploading.",
  uploadGone: "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload.",
  uploadTaken: "This direct upload already holds a file, or you can't upload to it. Start a new upload.",
} as const;

/** An uploaded file, ready to embed in rich text by its sgid. */
export class UploadedAttachment {
  constructor(
    readonly attachableSgid: string,
    readonly filename: string,
    readonly contentType: string,
    readonly byteSize: number,
    readonly previewable?: boolean,
    readonly previewStatusUrl?: string,
  ) {}

  /**
   * The `<bc-attachment>` tag that embeds this file in rich text, with a
   * caption when one is given. Each attribute value is escaped for an HTML
   * attribute. Content embedding the tag saves only once the upload's PUT has
   * answered: bc3 refuses rich text naming an attachment still awaiting its
   * file (422).
   */
  richTextTag(caption?: string): string {
    const captionAttr = caption === undefined ? "" : ` caption="${escapeAttribute(caption)}"`;
    return `<bc-attachment sgid="${escapeAttribute(this.attachableSgid)}"${captionAttr}></bc-attachment>`;
  }
}

/** Escapes a value for a double-quoted HTML attribute: `&` `<` `>` `"` `'`. */
function escapeAttribute(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

/** Content types by extension, for a caller that names none. bc3 sniffs the type itself, so a miss is harmless. */
const CONTENT_TYPES: Readonly<Record<string, string>> = {
  png: "image/png",
  jpg: "image/jpeg",
  jpeg: "image/jpeg",
  gif: "image/gif",
  webp: "image/webp",
  svg: "image/svg+xml",
  heic: "image/heic",
  heif: "image/heif",
  bmp: "image/bmp",
  tif: "image/tiff",
  tiff: "image/tiff",
  ico: "image/vnd.microsoft.icon",
  pdf: "application/pdf",
  txt: "text/plain",
  md: "text/markdown",
  csv: "text/csv",
  html: "text/html",
  htm: "text/html",
  css: "text/css",
  js: "text/javascript",
  json: "application/json",
  xml: "application/xml",
  zip: "application/zip",
  gz: "application/gzip",
  tar: "application/x-tar",
  rtf: "application/rtf",
  doc: "application/msword",
  docx: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
  xls: "application/vnd.ms-excel",
  xlsx: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
  ppt: "application/vnd.ms-powerpoint",
  pptx: "application/vnd.openxmlformats-officedocument.presentationml.presentation",
  key: "application/vnd.apple.keynote",
  pages: "application/vnd.apple.pages",
  numbers: "application/vnd.apple.numbers",
  mp3: "audio/mpeg",
  m4a: "audio/mp4",
  wav: "audio/wav",
  mp4: "video/mp4",
  m4v: "video/x-m4v",
  mov: "video/quicktime",
  webm: "video/webm",
};

/** The type `filename`'s extension names, if the table knows it. */
export function contentTypeForFilename(filename: string): string | undefined {
  const dot = filename.lastIndexOf(".");
  if (dot < 0) return undefined;
  const extension = filename.slice(dot + 1).toLowerCase();
  // Own keys only: "notes.constructor" must not read Object.prototype.
  return Object.hasOwn(CONTENT_TYPES, extension) ? CONTENT_TYPES[extension] : undefined;
}

/** A source resolved to what the two requests need. */
interface ResolvedSource {
  body: RequestBody["source"];
  byteSize: number;
  name?: string;
  type?: string;
  /** Reads the source once more for its `Content-MD5`; undefined for a source that can be read only once. */
  digest?: () => Promise<string>;
}

function isBlob(value: unknown): value is Blob {
  return typeof Blob !== "undefined" && value instanceof Blob;
}

function isStreamSource(value: unknown): value is { stream: unknown; size?: unknown } {
  return typeof value === "object" && value !== null && "stream" in value && !isBlob(value);
}

function resolveSource(source: UploadSource): ResolvedSource {
  if (source instanceof Uint8Array) {
    return { body: source, byteSize: source.byteLength, digest: () => contentMD5(source) };
  }
  if (source instanceof ArrayBuffer) {
    const bytes = new Uint8Array(source);
    return { body: bytes, byteSize: source.byteLength, digest: () => contentMD5(bytes) };
  }
  if (isBlob(source)) {
    const name = (source as Partial<File>).name;
    return {
      body: source,
      byteSize: source.size,
      digest: () => blobContentMD5(source),
      ...(typeof name === "string" && name !== "" ? { name } : {}),
      ...(source.type ? { type: source.type } : {}),
    };
  }
  if (isStreamSource(source)) {
    const size = source.size;
    if (typeof size !== "number" || !Number.isSafeInteger(size) || size < 0) {
      throw Errors.usage(
        "attachments.upload needs a stream's exact size: pass { stream, size } with a non-negative integer size",
      );
    }
    const stream = source.stream;
    if (typeof stream !== "function" && !(typeof ReadableStream !== "undefined" && stream instanceof ReadableStream)) {
      throw Errors.usage("attachments.upload needs { stream, size } whose stream is a ReadableStream or a function opening one");
    }
    // A factory opens one more stream for the digest; a bare stream, read
    // once by the PUT, has none.
    return {
      body: openerFor(stream as UploadStreamSource["stream"]),
      byteSize: size,
      ...(typeof stream === "function" ? { digest: () => streamContentMD5(stream()) } : {}),
    };
  }
  if (typeof ReadableStream !== "undefined" && (source as unknown) instanceof ReadableStream) {
    throw Errors.usage("attachments.upload needs a stream's exact size: pass { stream, size }");
  }
  throw Errors.usage("attachments.upload takes a Uint8Array, an ArrayBuffer, a Blob or File, or { stream, size }");
}

/**
 * A stream factory for the body. A bare stream opens once, so its PUT is sent
 * once: never retried, never resent across a redirect, and the answer to it
 * (a 503 and its Retry-After, say) reaches the caller as §6 maps it. A resend
 * that reached it anyway would fail rather than send nothing.
 */
function openerFor(stream: UploadStreamSource["stream"]): () => ReadableStream<Uint8Array> {
  if (typeof stream === "function") return stream;
  let opened = false;
  const open = () => {
    if (opened) {
      throw Errors.usage("attachments.upload cannot resend a ReadableStream; pass { stream: () => openStream(), size } to allow it");
    }
    opened = true;
    return stream;
  };
  markSentOnce(open);
  return open;
}

/**
 * A copy of the caller's options for the PUT alone, carrying `Content-MD5`:
 * any caller header of that name, in any case, is replaced, and everything
 * else (values, configure, signal) is kept. `call` is the snapshot taken at
 * the upload's entry, which the create is sent with as it is.
 */
function withContentMD5(call: RequestOptions | undefined, md5: string): RequestOptions {
  const headers: Record<string, string> = {};
  for (const [name, value] of Object.entries(call?.headers ?? {})) {
    if (asciiLowerCase(name) !== "content-md5") headers[name] = value;
  }
  headers["Content-MD5"] = md5;
  const put: RequestOptions = { ...call, headers };
  // The header is the SDK's, not the caller's, whoever named it first.
  markSdkSetHeaders(put, ["Content-MD5"]);
  return put;
}

/** Lower-cases ASCII letters only, as header names compare. */
function asciiLowerCase(value: string): string {
  return value.replace(/[A-Z]/g, (letter) => letter.toLowerCase());
}

/** Supplies a §18 hint to an error that carries none, keeping its code, status and class. */
function supplyHint(err: unknown, status: number, hint: string): unknown {
  if (err instanceof BasecampError && err.httpStatus === status && !err.hint) {
    (err as { hint?: string }).hint = hint;
  }
  return err;
}

/** AttachmentsService with the `upload` composite over the generated direct-upload operations. */
export class AttachmentsService extends GeneratedAttachmentsService {
  /**
   * Uploads a file: `createDirectUpload` with its name, size and type, then
   * `uploadDirectUpload` with its bytes, addressed by the returned sgid on
   * this client's origin.
   *
   * The PUT carries the bytes' `Content-MD5`, so a resend of it (§7, or the
   * caller's after a lost answer) is answered 204 rather than refused. It is
   * computed before the create, so a source that cannot be read fails before
   * anything is staged: bytes and a `Blob` are hashed as they are, and a
   * `{ stream: () => ReadableStream }` factory is opened once for the hash
   * (reporting no progress) and again for the PUT. A `{ stream: ReadableStream }`
   * can be read only once, and is not held in memory to hash it, so its PUT
   * goes without `Content-MD5`.
   *
   * @param source - The bytes, a `Blob` or `File`, or `{ stream, size }`
   * @param options - `filename` (required unless `source` is a `File`), `contentType`, `onProgress`
   * @param requestOptions - Per-call request options (SPEC §13), passed to both requests: to the create
   *   as given, and to the PUT as a copy carrying `Content-MD5` in place of any caller header of that name
   * @returns The uploaded attachment, with its `attachableSgid` and `richTextTag`
   * @throws {BasecampError} `usage` before any request for a missing filename or a stream without a size;
   *   `api_error` before the PUT when the create answers no `attachable_sgid`;
   *   `limit_exceeded` when the account's storage is full; `not_found` or `forbidden` when the PUT is refused
   *
   * @example
   * ```ts
   * const file = input.files[0];
   * const attachment = await client.attachments.upload(file, { onProgress: (sent, total) => bar.update(sent / total) });
   * await client.messages.create(boardId, { subject: "Logo", content: attachment.richTextTag("The new logo") });
   * ```
   */
  async upload(
    source: UploadSource,
    options: UploadAttachmentOptions = {},
    requestOptions?: RequestOptions,
  ): Promise<UploadedAttachment> {
    // The call's options as they stand now, before the first await (SPEC §13):
    // a caller editing its headers or values while the source is hashed must
    // not change what either request sends.
    const call = snapshotRequestOptions(requestOptions);
    const resolved = resolveSource(source);
    const filename = options.filename ?? resolved.name;
    if (filename === undefined || filename === "") {
      throw Errors.usage("attachments.upload needs a filename for bytes, a Blob or a stream");
    }
    const contentType =
      (options.contentType || undefined) ?? resolved.type ?? contentTypeForFilename(filename) ?? "application/octet-stream";
    const byteSize = resolved.byteSize;
    // Hashed once per upload, before anything is staged; every attempt of the
    // PUT carries the same value.
    const md5 = resolved.digest ? await resolved.digest() : undefined;
    const putOptions = md5 === undefined ? call : withContentMD5(call, md5);

    let created;
    try {
      created = await this.createDirectUpload(
        { blob: { filename, byte_size: byteSize, content_type: contentType } },
        call,
      );
    } catch (err) {
      throw supplyHint(err, 507, UPLOAD_HINTS.storageFull);
    }
    // The answer is not decoded, so a null or non-object body reaches here as is.
    const answer: unknown = created;
    if (typeof answer !== "object" || answer === null || Array.isArray(answer)) {
      throw Errors.apiError("CreateDirectUpload answered without a direct upload object");
    }
    const sgid: unknown = created.attachable_sgid;
    if (typeof sgid !== "string" || sgid === "") {
      // Without it there is nothing to PUT to: never address /direct_uploads/undefined.
      throw Errors.apiError("CreateDirectUpload answered without an attachable_sgid");
    }

    // Completion is forwarded exactly once. The transport reports a whole body
    // after every PUT attempt, so a retried PUT would report it twice; nothing
    // is forwarded once it has been. And it is reported after the PUT unless
    // the transport already did: a zero-byte stream pulls no chunk, and an app
    // executor may never call onProgress at all.
    const onProgress = options.onProgress;
    let completed = false;
    const report = (sent: number, total: number) => {
      if (completed) return;
      if (sent === total) completed = true;
      try {
        onProgress?.(sent, total);
      } catch {
        // A progress callback never fails the upload.
      }
    };
    const body: RequestBody = {
      source: resolved.body,
      length: byteSize,
      ...(onProgress ? { onProgress: (sent: number, total: number | undefined) => report(sent, total ?? byteSize) } : {}),
    };
    try {
      await this.uploadDirectUpload(sgid, body, contentType, putOptions);
    } catch (err) {
      throw supplyHint(supplyHint(err, 404, UPLOAD_HINTS.uploadGone), 403, UPLOAD_HINTS.uploadTaken);
    }
    if (onProgress && !completed) report(byteSize, byteSize);

    return new UploadedAttachment(
      sgid,
      created.filename ?? filename,
      created.content_type ?? contentType,
      created.byte_size ?? byteSize,
      created.previewable,
      created.preview_status_url,
    );
  }
}
