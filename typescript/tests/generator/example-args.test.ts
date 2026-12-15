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
