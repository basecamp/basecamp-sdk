import { describe, expect, it } from "vitest";
import { expectedRawBytes, requestBodyRawFailure, requestHeaderSameFailure, requestHeaderValueFailure } from "./request-wire.js";

const utf8 = (s: string) => new TextEncoder().encode(s);

describe("requestBodyRawFailure", () => {
  it("passes on the same bytes, utf8 by default", () => {
    expect(requestBodyRawFailure(utf8("hello upload"), "hello upload", undefined)).toBeUndefined();
    expect(requestBodyRawFailure(utf8("hello upload"), "hello upload", "utf8")).toBeUndefined();
  });

  it("decodes base64", () => {
    expect(requestBodyRawFailure(new Uint8Array([0, 255, 10]), "AP8K", "base64")).toBeUndefined();
    expect(requestBodyRawFailure(new Uint8Array([0, 255, 11]), "AP8K", "base64")).toMatch(/AP8L/);
  });

  it("fails on different or extra bytes", () => {
    expect(requestBodyRawFailure(utf8("hello upload!"), "hello upload", undefined)).toBeDefined();
    expect(requestBodyRawFailure(utf8("hello"), "hello upload", undefined)).toBeDefined();
  });

  it("compares a missing body as zero bytes", () => {
    expect(requestBodyRawFailure(undefined, "", undefined)).toBeUndefined();
    expect(requestBodyRawFailure(undefined, "x", undefined)).toBeDefined();
  });

  it("rejects malformed base64 instead of decoding it to fewer bytes", () => {
    expect(() => expectedRawBytes("not base64!", "base64")).toThrow(/not canonical base64/);
    expect(() => expectedRawBytes("!!!", "base64")).toThrow(/not canonical base64/);
    expect(() => requestBodyRawFailure(undefined, "!!!", "base64")).toThrow(/not canonical base64/);
    expect(() => expectedRawBytes("AP8", "base64")).toThrow(/not canonical base64/);
    expect(() => expectedRawBytes("AP9K", "base64")).not.toThrow();
    expect(() => expectedRawBytes("AQ==", "base64")).not.toThrow();
    expect(() => expectedRawBytes("AR==", "base64")).toThrow(/not canonical base64/);
    expect(expectedRawBytes("", "base64")).toEqual(new Uint8Array());
  });

  it("refuses an expected value that is not a string", () => {
    expect(() => requestBodyRawFailure(undefined, 12, undefined)).toThrow(/must be a string/);
    expect(() => requestBodyRawFailure(undefined, undefined, undefined)).toThrow(/must be a string/);
  });

  it("rejects an unknown encoding", () => {
    expect(() => expectedRawBytes("x", "hex")).toThrow(/unknown encoding/);
  });
});

describe("requestHeaderValueFailure", () => {
  const headers = { "content-type": "image/png" };

  it("matches the name case-insensitively and the value exactly", () => {
    expect(requestHeaderValueFailure(headers, "Content-Type", "image/png")).toBeUndefined();
    expect(requestHeaderValueFailure(headers, "content-type", "image/png")).toBeUndefined();
    expect(requestHeaderValueFailure(headers, "Content-Type", "image/PNG")).toBeDefined();
    expect(requestHeaderValueFailure(headers, "Content-Type", "image/png; charset=utf-8")).toBeDefined();
  });

  it("refuses an expected value that is not a string", () => {
    expect(() => requestHeaderValueFailure(headers, "Content-Type", 12)).toThrow(/must be a string/);
  });

  it("fails a repeated header, which fetch joins with a comma", () => {
    expect(requestHeaderValueFailure({ "x-a": "one, two" }, "X-A", "one")).toBeDefined();
  });

  it("fails on a missing header", () => {
    expect(requestHeaderValueFailure(headers, "X-Missing", "")).toMatch(/missing/);
  });
});

describe("requestHeaderSameFailure", () => {
  const key = (value: string) => ({ "idempotency-key": value });

  it("passes when the values are equal and expected to be", () => {
    expect(requestHeaderSameFailure(key('"a"'), key('"a"'), "Idempotency-Key", true)).toBeUndefined();
  });

  it("passes when the values differ and expected to", () => {
    expect(requestHeaderSameFailure(key('"a"'), key('"b"'), "Idempotency-Key", false)).toBeUndefined();
  });

  it("fails when equality is not what was expected, either way", () => {
    expect(requestHeaderSameFailure(key('"a"'), key('"b"'), "Idempotency-Key", true)).toMatch(/same on both/);
    expect(requestHeaderSameFailure(key('"a"'), key('"a"'), "Idempotency-Key", false)).toMatch(/differ/);
  });

  it("fails when the header is missing from either request, whatever expected says", () => {
    for (const expected of [true, false]) {
      expect(requestHeaderSameFailure({}, key('"a"'), "Idempotency-Key", expected)).toMatch(/first request/);
      expect(requestHeaderSameFailure(key('"a"'), {}, "Idempotency-Key", expected)).toMatch(/other request/);
      expect(requestHeaderSameFailure({}, {}, "Idempotency-Key", expected)).toBeDefined();
    }
  });

  it("matches the name case-insensitively", () => {
    expect(requestHeaderSameFailure(key('"a"'), key('"a"'), "IDEMPOTENCY-KEY", true)).toBeUndefined();
  });

  it("refuses a repeated header on either request, whatever expected says", () => {
    for (const expected of [true, false]) {
      expect(requestHeaderSameFailure(key('"a", "a"'), key('"a", "a"'), "Idempotency-Key", expected)).toMatch(/once on the first request, but it was repeated/);
      expect(requestHeaderSameFailure(key('"a"'), key('"a", "b"'), "Idempotency-Key", expected)).toMatch(/once on the other request, but it was repeated/);
    }
  });

  it("refuses a non-boolean expected", () => {
    expect(() => requestHeaderSameFailure(key('"a"'), key('"a"'), "Idempotency-Key", "true")).toThrow(/boolean/);
  });
});
