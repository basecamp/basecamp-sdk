import { describe, it, expect } from "vitest";
import {
  linkSiblingNames,
  parseOperation,
  type Operation,
  type ServiceDefinition,
} from "../../scripts/generate-services.js";

// Pins the generator's link-sibling rules (SPEC section 24 "Link Siblings"):
// a sibling is named after its id-addressed method with ByLink appended, and a
// name that collides with another method of the service stops generation
// rather than emitting a class where one definition silently replaces another.
// The trait is read from parsed JSON, so the malformed cases are cast in.

function op(operationId: string, linkAction?: unknown): Operation {
  const operation: Record<string, unknown> = { operationId, responses: {} };
  if (linkAction !== undefined) operation["x-basecamp-link-action"] = linkAction;
  return operation as unknown as Operation;
}

function service(...ops: Operation[]): ServiceDefinition {
  return {
    name: "Widgets",
    className: "WidgetsService",
    description: "",
    operations: ops.map((o) => parseOperation(`/widgets/{id}`, "delete", o)),
    types: new Map(),
  };
}

describe("link siblings in the generator", () => {
  it("names the sibling after the id method", () => {
    const names = linkSiblingNames(service(op("DeleteWidget", { kind: "Widget", pathSuffix: "widgets/*" })));
    expect([...names]).toEqual([["DeleteWidget", "deleteWidgetByLink"]]);
  });

  it("emits nothing for an operation without the trait", () => {
    expect(linkSiblingNames(service(op("DeleteWidget"))).size).toBe(0);
  });

  it("refuses a sibling name another method already has", () => {
    expect(() =>
      linkSiblingNames(service(
        op("DeleteWidget", { kind: "Widget", pathSuffix: "widgets/*" }),
        op("DeleteWidgetByLink"),
      )),
    ).toThrow(/deleteWidgetByLink collides/);
  });

  for (const [what, trait] of [
    ["a non-object", "Widget"],
    ["a missing kind", { pathSuffix: "widgets/*" }],
    ["a lowercase kind", { kind: "widget", pathSuffix: "widgets/*" }],
    ["a missing suffix", { kind: "Widget" }],
    ["an empty suffix", { kind: "Widget", pathSuffix: "" }],
    ["false", false],
  ] as Array<[string, unknown]>) {
    it(`refuses a malformed trait: ${what}`, () => {
      expect(() => parseOperation("/widgets/{id}", "delete", op("DeleteWidget", trait)))
        .toThrow(/malformed x-basecamp-link-action/);
    });
  }
});
