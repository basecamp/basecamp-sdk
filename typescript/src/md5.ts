/**
 * MD5 (RFC 1321), incremental, and the `Content-MD5` header value it yields
 * (RFC 1864). A direct upload's PUT carries `Content-MD5` (SPEC §18
 * "Attachment Uploads"). Where the runtime has `node:crypto` (Node, Bun,
 * Deno) its MD5 does the work; WebCrypto has no MD5, so a browser uses the
 * implementation here. MD5 is used only to name a file's bytes to bc3, never
 * for security.
 */

/** Per-round left-rotate amounts. */
const SHIFTS = [
  7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
  5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
  4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
  6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
];

/** K[i] = floor(abs(sin(i + 1)) * 2^32), as RFC 1321 tabulates them. */
const K = Int32Array.from({ length: 64 }, (_, i) => Math.floor(Math.abs(Math.sin(i + 1)) * 0x100000000) | 0);

/** 2^29: a byte count past this many has a bit length past 2^32. */
const BYTES_PER_BIT_WORD = 0x20000000;

/**
 * The 8 bytes that end MD5's padding: the message's length in bits, as a
 * 64-bit little-endian integer. The count is a Number of bytes, so the bit
 * length is split into words without 32-bit arithmetic, which would wrap a
 * length past 2^32 bits (512 MiB).
 */
export function md5LengthBytes(byteLength: number): Uint8Array {
  const low = (byteLength % BYTES_PER_BIT_WORD) * 8;
  const high = Math.floor(byteLength / BYTES_PER_BIT_WORD);
  const out = new Uint8Array(8);
  const view = new DataView(out.buffer);
  view.setUint32(0, low, true);
  view.setUint32(4, high, true);
  return out;
}

/** An incremental MD5: `update` with the bytes in any number of pieces, then `digest` once. */
export class Md5 {
  #state = Int32Array.of(0x67452301, 0xefcdab89 | 0, 0x98badcfe | 0, 0x10325476);
  #block = new Uint8Array(64);
  #words = new Int32Array(16);
  #buffered = 0;
  #length = 0;

  update(data: Uint8Array): this {
    this.#length += data.byteLength;
    let offset = 0;
    if (this.#buffered > 0) {
      const take = Math.min(64 - this.#buffered, data.byteLength);
      this.#block.set(data.subarray(0, take), this.#buffered);
      this.#buffered += take;
      offset = take;
      if (this.#buffered < 64) return this;
      this.#compress(this.#block, 0);
      this.#buffered = 0;
    }
    for (; offset + 64 <= data.byteLength; offset += 64) this.#compress(data, offset);
    if (offset < data.byteLength) {
      this.#block.set(data.subarray(offset), 0);
      this.#buffered = data.byteLength - offset;
    }
    return this;
  }

  /** The 16-byte digest. The hash takes no more input afterwards. */
  digest(): Uint8Array {
    const length = this.#length;
    // A 0x80 byte, zeros to 56 bytes into a block, then the bit length.
    const padding = new Uint8Array(((this.#buffered < 56 ? 56 : 120) - this.#buffered));
    padding[0] = 0x80;
    this.update(padding);
    this.update(md5LengthBytes(length));
    const out = new Uint8Array(16);
    const view = new DataView(out.buffer);
    for (let i = 0; i < 4; i++) view.setInt32(i * 4, this.#state[i]!, true);
    return out;
  }

  #compress(bytes: Uint8Array, offset: number): void {
    const x = this.#words;
    for (let i = 0; i < 16; i++) {
      const at = offset + i * 4;
      x[i] = bytes[at]! | (bytes[at + 1]! << 8) | (bytes[at + 2]! << 16) | (bytes[at + 3]! << 24);
    }
    const state = this.#state;
    let a = state[0]!;
    let b = state[1]!;
    let c = state[2]!;
    let d = state[3]!;
    for (let i = 0; i < 64; i++) {
      let f: number;
      let g: number;
      if (i < 16) {
        f = (b & c) | (~b & d);
        g = i;
      } else if (i < 32) {
        f = (d & b) | (~d & c);
        g = (5 * i + 1) & 15;
      } else if (i < 48) {
        f = b ^ c ^ d;
        g = (3 * i + 5) & 15;
      } else {
        f = c ^ (b | ~d);
        g = (7 * i) & 15;
      }
      const sum = (a + f + K[i]! + x[g]!) | 0;
      const shift = SHIFTS[i]!;
      a = d;
      d = c;
      c = b;
      b = (b + ((sum << shift) | (sum >>> (32 - shift)))) | 0;
    }
    state[0] = (state[0]! + a) | 0;
    state[1] = (state[1]! + b) | 0;
    state[2] = (state[2]! + c) | 0;
    state[3] = (state[3]! + d) | 0;
  }
}

/** An incremental MD5, the platform's or {@link Md5}. */
export interface Md5Hasher {
  update(data: Uint8Array): unknown;
  digest(): Uint8Array;
}

interface NodeCrypto {
  createHash(algorithm: "md5"): Md5Hasher;
}

let nodeCrypto: Promise<NodeCrypto | undefined> | undefined;

/**
 * `node:crypto`, where the runtime names itself as one that has it. It is
 * imported only then, so a browser never evaluates the import, and a bundler
 * that stubs it out leaves the fallback in charge.
 */
function loadNodeCrypto(): Promise<NodeCrypto | undefined> {
  const proc = (globalThis as { process?: { versions?: { node?: string } } }).process;
  nodeCrypto ??= proc?.versions?.node
    ? import("node:crypto").then(
        (mod) => (typeof mod.createHash === "function" ? (mod as unknown as NodeCrypto) : undefined),
        () => undefined,
      )
    : Promise.resolve(undefined);
  return nodeCrypto;
}

/**
 * A fresh MD5: `node:crypto`'s where the runtime has it, else {@link Md5}.
 * A FIPS-mode Node refuses MD5 at `createHash`, and gets the fallback too.
 */
export async function createMd5(): Promise<Md5Hasher> {
  const crypto = await loadNodeCrypto();
  if (crypto) {
    try {
      return crypto.createHash("md5");
    } catch {
      // MD5 disabled (FIPS): the implementation here names the same bytes.
    }
  }
  return new Md5();
}

/** Standard base64, with padding, in browsers and Node alike (`btoa` is in both). */
export function base64(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary);
}

/** The `Content-MD5` value (RFC 1864) of `bytes`. */
export async function contentMD5(bytes: Uint8Array): Promise<string> {
  const hash = await createMd5();
  hash.update(bytes);
  return base64(hash.digest());
}

/** How much of a Blob is read at once when the platform gives it no `stream()`. */
const BLOB_SLICE = 64 * 1024;

/**
 * A Blob's `Content-MD5`, read as a stream, or in bounded slices where the
 * platform gives Blob no `stream()`: either way a large file is never held
 * whole.
 */
export async function blobContentMD5(blob: Blob): Promise<string> {
  if (typeof blob.stream === "function") return streamContentMD5(blob.stream());
  const hash = await createMd5();
  for (let at = 0; at < blob.size; at += BLOB_SLICE) {
    hash.update(new Uint8Array(await blob.slice(at, at + BLOB_SLICE).arrayBuffer()));
  }
  return base64(hash.digest());
}

/** The `Content-MD5` of a stream, read to its end in whatever chunks it yields. */
export async function streamContentMD5(stream: ReadableStream<Uint8Array>): Promise<string> {
  const hash = await createMd5();
  const reader = stream.getReader();
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      hash.update(value);
    }
  } finally {
    reader.releaseLock();
  }
  return base64(hash.digest());
}
