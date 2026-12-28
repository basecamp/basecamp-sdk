import { describe, it, expect } from "vitest";
import { generateExampleArgs } from "../../scripts/generate-services.js";

type Op = Parameters<typeof generateExampleArgs>[0];

function op(queryParams: Array<{ name: string; type: string; required: boolean }>): Op {
  return {
    operationId: "Example",
    internal: false,
    methodName: "example",
    httpMethod: "GET",
    path: "/example.json",
    description: "",
    pathParams: [],
    queryParams,
    bodyProperties: [],
    bodyRequired: false,
    returnsArray: false,
    returnsVoid: false,
    isMutation: false,
    resourceType: "example",
    hasPagination: false,
    serviceName: "Example",
  } as unknown as Op;
}

// A required list query parameter (GetMatchingPingGroups' `person_ids[]`) once
// rendered as its name in quotes, an example that fails to type-check against
// the generated `number[]` parameter.
describe("generateExampleArgs — required query parameters", () => {
  it("renders a list for a list parameter", () => {
    expect(generateExampleArgs(op([{ name: "person_ids", type: "number[]", required: true }]), false)).toBe("[1234]");
  });

  it("renders a number for a number parameter", () => {
    expect(generateExampleArgs(op([{ name: "page", type: "number", required: true }]), false)).toBe("123");
  });

  it("leaves optional parameters out", () => {
    expect(generateExampleArgs(op([{ name: "person_ids", type: "number[]", required: false }]), false)).toBe("");
  });
});

describe("generateExampleArgs — a JSON body", () => {
  function bodyOp(bodyProperties: Array<{ name: string; type: string; required: boolean }>): Op {
    return { ...op([]), bodyProperties } as unknown as Op;
  }

  it("shows the required fields and leaves the optional ones out", () => {
    const fields = [
      { name: "type", type: "string", required: false },
      { name: "content", type: "string", required: true },
    ];
    expect(generateExampleArgs(bodyOp(fields), true)).toBe('{ content: "Hello world" }');
  });

  it("shows the first field when none is required", () => {
    const fields = [
      { name: "content", type: "string", required: false },
      { name: "type", type: "string", required: false },
    ];
    expect(generateExampleArgs(bodyOp(fields), true)).toBe('{ content: "Hello world" }');
  });

  // Basecamp reads a bubble-up's `at` as a keyword or a date, and fails on any other text.
  it("shows a time Basecamp accepts", () => {
    expect(generateExampleArgs(bodyOp([{ name: "at", type: "string", required: false }]), true)).toBe('{ at: "now" }');
  });
});
