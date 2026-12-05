/**
 * MD5 for the upload PUT's Content-MD5 (SPEC §18 "Attachment Uploads"),
 * against the shared vectors every SDK checks: the platform's (node:crypto,
 * which this test runtime has) and the RFC 1321 fallback a browser uses.
 */
import { describe, it, expect } from "vitest";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { base64, contentMD5, createMd5, Md5, md5LengthBytes, streamContentMD5, type Md5Hasher } from "../src/md5.js";

interface Vector {
  name: string;
  utf8?: string;
  repeat?: { byte: string; count: number };
  contentMD5: string;
}

const vectors = (
  JSON.parse(readFileSync(resolve(__dirname, "../../conformance/vectors/content-md5.json"), "utf-8")) as { cases: Vector[] }
).cases;

function input(vector: Vector): Uint8Array<ArrayBuffer> {
  return vector.repeat
    ? new Uint8Array(vector.repeat.count).fill(vector.repeat.byte.charCodeAt(0))
    : new TextEncoder().encode(vector.utf8!);
}

/** The input whole, one byte at a time, and in uneven chunks (7, then 64, then the rest). */
const feeds: [string, (bytes: Uint8Array) => Uint8Array[]][] = [
  ["whole", (bytes) => [bytes]],
  ["byte at a time", (bytes) => Array.from({ length: bytes.length }, (_, i) => bytes.subarray(i, i + 1))],
  ["7, 64, rest", (bytes) => [bytes.subarray(0, 7), bytes.subarray(7, 71), bytes.subarray(71)]],
];

const hashers: [string, () => Promise<Md5Hasher>][] = [
  ["node:crypto", createMd5],
  ["the RFC 1321 fallback", async () => new Md5()],
];

describe("MD5 against conformance/vectors/content-md5.json", () => {
  it("loads every case", () => {
    expect(vectors.length).toBeGreaterThanOrEqual(20);
  });

  it("uses node:crypto where the runtime has it", async () => {
    expect(await createMd5()).not.toBeInstanceOf(Md5);
  });

  for (const [hasherName, make] of hashers) {
    describe(hasherName, () => {
      for (const [feedName, feed] of feeds) {
        it(`matches every vector fed ${feedName}`, async () => {
          for (const vector of vectors) {
            const hash = await make();
            for (const chunk of feed(input(vector))) hash.update(chunk);
            expect(base64(hash.digest()), vector.name).toBe(vector.contentMD5);
          }
        });
      }
    });
  }

  it("hashes bytes, a stream of many chunks and a Blob larger than one chunk", async () => {
    const vector = vectors.find((v) => v.repeat?.count === 1000003)!;
    const bytes = input(vector);
    expect(await contentMD5(bytes)).toBe(vector.contentMD5);
    let at = 0;
    const stream = new ReadableStream<Uint8Array>({
      pull(controller) {
        if (at >= bytes.length) return controller.close();
        controller.enqueue(bytes.slice(at, at + 65_536));
        at += 65_536;
      },
    });
    expect(await streamContentMD5(stream)).toBe(vector.contentMD5);
    expect(await streamContentMD5(new Blob([bytes]).stream())).toBe(vector.contentMD5);
  });
});

describe("md5LengthBytes", () => {
  // The bit length, 64-bit little-endian, without wrapping past 2^32 bits.
  it.each<[number, number[]]>([
    [0, [0, 0, 0, 0, 0, 0, 0, 0]],
    [3, [24, 0, 0, 0, 0, 0, 0, 0]],
    [2 ** 29 - 1, [0xf8, 0xff, 0xff, 0xff, 0, 0, 0, 0]],
    [2 ** 29, [0, 0, 0, 0, 1, 0, 0, 0]],
    [2 ** 29 + 1, [8, 0, 0, 0, 1, 0, 0, 0]],
    [2 ** 32, [0, 0, 0, 0, 8, 0, 0, 0]],
    [2 ** 40 + 5, [40, 0, 0, 0, 0, 8, 0, 0]],
  ])("encodes %d bytes", (bytes, expected) => {
    expect([...md5LengthBytes(bytes)]).toEqual(expected);
  });
});
