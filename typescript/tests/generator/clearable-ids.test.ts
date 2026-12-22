import { readFileSync } from "fs";
import { beforeEach, describe, expect, it } from "vitest";
import {
  generateMethod,
  generateService,
  parseOperation,
  setSchemas,
  type Operation,
  type Schema,
} from "../../scripts/generate-services.js";
import { widenClearableIds } from "../../scripts/patch-clearable-ids.js";

// Pins how the generators read x-basecamp-clearable (SPEC section 18): an
// optional integer member gains the "" that clears it, in schema.d.ts and in
// the service's request type alike; a string already has it and keeps its type.

const clearable = { "x-basecamp-clearable": {} };

function schemas(properties: Record<string, Schema>, required: string[] = []): Record<string, Schema> {
  return {
    UpdateWidgetRequestContent: { type: "object", properties, required },
    Widget: { type: "object", properties: { id: { type: "integer" } } },
  };
}

const widget = schemas({
  owner_id: { type: "integer", format: "int64", ...clearable },
  shelf_id: { type: "integer", format: "int64" },
  due_on: { type: "string", format: "date", ...clearable },
});

const operation = {
  operationId: "UpdateWidget",
  requestBody: {
    required: true,
    content: { "application/json": { schema: { $ref: "#/components/schemas/UpdateWidgetRequestContent" } } },
  },
  responses: {
    "200": { description: "ok", content: { "application/json": { schema: { $ref: "#/components/schemas/Widget" } } } },
  },
} as unknown as Operation;

const parse = () => ({ ...parseOperation("/widgets/{widgetId}.json", "put", operation), serviceName: "Widgets" });

beforeEach(() => setSchemas(widget));

describe("clearable ids in the service generator", () => {
  it('types a clearable integer number | "" and leaves the other members alone', () => {
    const file = generateService({
      name: "Widgets",
      className: "WidgetsService",
      description: "",
      operations: [parse()],
      types: new Map(),
    });
    expect(file).toContain(
      `  /** Owner id. Unset leaves it unchanged, an id sets it, and "" removes it. */\n  ownerId?: number | "";`,
    );
    expect(file).toContain("  shelfId?: number;");
    expect(file).toContain("  dueOn?: string;");
  });

  it("sends the member as given, with no cast", () => {
    expect(generateMethod(parse(), "Widgets").join("\n")).toContain("owner_id: req.ownerId,");
  });

  it("refuses a clearable member that is required, or neither a string nor an integer", () => {
    setSchemas(schemas({ owner_id: { type: "integer", ...clearable } }, ["owner_id"]));
    expect(parse).toThrow(/UpdateWidgetRequestContent\.owner_id: .*required/);
    setSchemas(schemas({ pinned: { type: "boolean", ...clearable } }));
    expect(parse).toThrow(/UpdateWidgetRequestContent\.pinned: .*string or an integer/);
  });
});

describe("clearable ids in schema.d.ts", () => {
  const block = (name: string, owner: string) =>
    `\n        ${name}: {\n            /** Format: int64 */\n            owner_id?: ${owner};\n            shelf_id?: number;\n        };`;

  it("widens the marked member of the marked schema only", () => {
    const before = block("CreateWidgetRequestContent", "number") + block("UpdateWidgetRequestContent", "number");
    const { content, widened } = widenClearableIds(before, widget);
    expect(content).toBe(
      block("CreateWidgetRequestContent", "number") + block("UpdateWidgetRequestContent", 'number | ""'),
    );
    expect(widened).toEqual(["UpdateWidgetRequestContent.owner_id"]);
  });

  it("refuses when the member's line isn't there to widen", () => {
    expect(() => widenClearableIds(block("UpdateWidgetRequestContent", "string"), widget)).toThrow(/owner_id/);
    expect(() => widenClearableIds("", widget)).toThrow(/UpdateWidgetRequestContent/);
  });

  it("widened every clearable integer openapi.json declares", () => {
    const spec = JSON.parse(readFileSync(new URL("../../../openapi.json", import.meta.url), "utf-8"));
    const schemaDts = readFileSync(new URL("../../src/generated/schema.d.ts", import.meta.url), "utf-8");
    const declared = Object.values(spec.components.schemas as Record<string, Schema>).flatMap((s) =>
      Object.values(s.properties ?? {}).filter((p) => p["x-basecamp-clearable"] && p.type === "integer"),
    );
    expect(declared.length).toBeGreaterThan(0);
    expect(schemaDts.match(/\?: number \| "";/g)).toHaveLength(declared.length);
  });
});
