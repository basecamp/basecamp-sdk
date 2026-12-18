import { describe, it, expect, beforeEach } from "vitest";
import {
  generateMethod,
  generateService,
  parseOperation,
  setSchemas,
  type Operation,
  type Schema,
} from "../../scripts/generate-services.js";

// Pins the generator's reading of x-basecamp-write-semantics explicitClears /
// explicitClearDefaults (SPEC section 18): each listed member the caller leaves
// unset is sent as its type's clear ("" / [] / false, never null), a default
// member's value stands in for the clear when set, nothing is filled when the
// caller set no member at all, and anything the generator can't spell a clear
// for stops the run naming the field. Beside each such replace the generator
// emits a protected partial sibling that sends exactly the members it is given,
// for the update/edit composites.

const schemas: Record<string, Schema> = {
  ReplaceWidgetRequestContent: {
    type: "object",
    required: ["name"],
    properties: {
      name: { type: "string" },
      note: { type: "string" },
      tag_ids: { type: "array", items: { type: "integer" } },
      pinned: { type: "boolean" },
      kept: { type: "boolean" },
      notify: { type: "boolean" },
      due_on: { type: "string" },
      starts_on: { type: "string" },
      shape: { $ref: "#/components/schemas/WidgetShape" },
      size: { type: "integer" },
    },
  },
  ReplaceGadgetRequestContent: {
    type: "object",
    properties: { title: { type: "string" }, body: { type: "string" } },
  },
  WidgetShape: { type: "object", properties: { sides: { type: "integer" } } },
  Widget: { type: "object", properties: { id: { type: "integer" } } },
};

beforeEach(() => setSchemas(schemas));

function op(writeSemantics: unknown, body = "ReplaceWidgetRequestContent", extra: Record<string, unknown> = {}): Operation {
  return {
    operationId: body === "ReplaceWidgetRequestContent" ? "ReplaceWidget" : "ReplaceGadget",
    requestBody: { required: true, content: { "application/json": { schema: { $ref: `#/components/schemas/${body}` } } } },
    responses: { "200": { description: "ok", content: { "application/json": { schema: { $ref: "#/components/schemas/Widget" } } } } },
    "x-basecamp-write-semantics": writeSemantics,
    ...extra,
  } as unknown as Operation;
}

const parse = (o: Operation) => parseOperation("/widgets/{widgetId}.json", "put", o);
const emit = (o: Operation) => generateMethod(parse(o), "Widgets").join("\n");

const semantics = {
  mode: "replace",
  explicitClears: ["note", "tag_ids", "pinned", "due_on", "starts_on"],
  explicitClearDefaults: { due_on: "starts_on" },
};

describe("explicit clears in the generator", () => {
  it("fills each listed member with its type's clear, gated on any member being set", () => {
    const code = emit(op(semantics));
    expect(code).toContain(`note: req.note ?? (sendClears ? "" : undefined),`);
    expect(code).toContain(`tag_ids: req.tagIds ?? (sendClears ? [] : undefined),`);
    expect(code).toContain(`pinned: req.pinned ?? (sendClears ? false : undefined),`);
    expect(code).toContain(`starts_on: req.startsOn ?? (sendClears ? "" : undefined),`);
    // The default member stands in for the clear before it.
    expect(code).toContain(`due_on: req.dueOn ?? req.startsOn ?? (sendClears ? "" : undefined),`);
    // The gate tests every body member, not only the clearable ones.
    for (const m of ["name", "note", "tagIds", "pinned", "kept", "notify", "dueOn", "startsOn", "shape", "size"]) {
      expect(code).toMatch(new RegExp(`const sendClears = \\[[^\\]]*\\breq\\.${m}\\b`, "s"));
    }
    expect(code).toContain(`].some((v) => v != null);`);
  });

  it("leaves required members, carve-outs, directives and unlisted members verbatim", () => {
    const code = emit(op(semantics));
    for (const line of [
      "name: req.name,",
      "kept: req.kept,",
      "notify: req.notify,",
      "shape: req.shape,",
      "size: req.size,",
    ]) {
      expect(code).toContain(line);
    }
    // Never a null clear: the only null in the method is the gate's own `!= null`.
    expect(code.match(/null/g)).toEqual(["null"]);
    expect(code).not.toContain("||");
  });

  it("emits nothing for an operation without explicit clears", () => {
    const code = emit(op({ mode: "replace" }));
    expect(code).not.toContain("sendClears");
    expect(code).toContain("note: req.note,");
    expect(emit(op(undefined))).not.toContain("sendClears");
  });

  it("emits the same fill into a link sibling", () => {
    const parsed = parse(op(semantics, "ReplaceWidgetRequestContent", {
      "x-basecamp-link-action": { kind: "Widget", pathSuffix: "widgets/*" },
    }));
    parsed.serviceName = "Widgets";
    const file = generateService({
      name: "Widgets",
      className: "WidgetsService",
      description: "",
      operations: [parsed],
      types: new Map(),
    });
    const at = file.indexOf("ByLink(link: WidgetLink");
    expect(at).toBeGreaterThan(-1);
    const sibling = file.slice(at);
    expect(sibling).toContain("const sendClears = [");
    expect(sibling).toContain(`due_on: req.dueOn ?? req.startsOn ?? (sendClears ? "" : undefined),`);
  });

  for (const [what, ws, message] of [
    ["a member the body lacks", { explicitClears: ["missing"] }, /ReplaceWidget\.missing: .*does not have/],
    ["a required member", { explicitClears: ["name"] }, /ReplaceWidget\.name: .*required/],
    ["a $ref member", { explicitClears: ["shape"] }, /ReplaceWidget\.shape: .*no clear spelling/],
    ["an integer member", { explicitClears: ["size"] }, /ReplaceWidget\.size: .*no clear spelling for type integer/],
    ["a default not in explicitClears", { explicitClears: ["note"], explicitClearDefaults: { due_on: "starts_on" } }, /ReplaceWidget\.due_on: .*not in explicitClears/],
    ["a default from a missing member", { explicitClears: ["due_on"], explicitClearDefaults: { due_on: "nope" } }, /ReplaceWidget\.due_on: .*source nope/],
    ["a default from itself", { explicitClears: ["due_on"], explicitClearDefaults: { due_on: "due_on" } }, /ReplaceWidget\.due_on: .*source due_on/],
    ["a malformed list", { explicitClears: "note" }, /ReplaceWidget: malformed explicitClears/],
  ] as const) {
    it(`refuses ${what}`, () => {
      expect(() => parse(op(ws))).toThrow(message);
    });
  }

  describe("the partial sibling", () => {
    const service = (o: Operation) => {
      const parsed = parse(o);
      parsed.serviceName = "Widgets";
      return generateService({
        name: "Widgets",
        className: "WidgetsService",
        description: "",
        operations: [parsed],
        types: new Map(),
      });
    };
    const partialOf = (file: string) => {
      const at = file.indexOf("replaceWidgetPartial(");
      expect(at).toBeGreaterThan(-1);
      return file.slice(file.lastIndexOf("/**", at), file.indexOf("\n  }\n", at) + 4);
    };

    it("is emitted protected beside the public replace, taking a Partial of its request", () => {
      const file = service(op(semantics));
      expect(file).toContain(
        "protected async replaceWidgetPartial(req: Partial<ReplaceWidgetWidgetRequest>, requestOptions?: RequestOptions)",
      );
      // The public method keeps its signature, clears and required check.
      expect(file).toContain("  async replaceWidget(req: ReplaceWidgetWidgetRequest, requestOptions?: RequestOptions)");
      const pub = file.slice(file.indexOf("async replaceWidget("), file.indexOf("replaceWidgetPartial("));
      expect(pub).toContain(`if (!req.name) {`);
      expect(pub).toContain(`due_on: req.dueOn ?? req.startsOn ?? (sendClears ? "" : undefined),`);
    });

    it("sends exactly the members it is given: no clears, no default fill, no required check", () => {
      const code = partialOf(service(op(semantics)));
      for (const line of [
        "name: req.name,",
        "note: req.note,",
        "tag_ids: req.tagIds,",
        "pinned: req.pinned,",
        "kept: req.kept,",
        "notify: req.notify,",
        "due_on: req.dueOn,",
        "starts_on: req.startsOn,",
        "shape: req.shape,",
        "size: req.size,",
      ]) {
        expect(code).toContain(line);
      }
      expect(code).not.toContain("sendClears");
      expect(code).not.toContain("??");
      expect(code).not.toContain("is required");
      expect(code).not.toContain("null");
      expect(code).toContain(`} as components["schemas"]["ReplaceWidgetRequestContent"],`);
    });

    it("keeps a set member's format check, passing an unset or empty one", () => {
      const withDates = {
        ...schemas,
        ReplaceWidgetRequestContent: {
          ...schemas.ReplaceWidgetRequestContent,
          properties: {
            ...schemas.ReplaceWidgetRequestContent.properties,
            name: { type: "string", format: "date" },
            due_on: { type: "string", format: "date" },
          },
        },
      };
      setSchemas(withDates);
      const file = service(op(semantics));
      const code = partialOf(file);
      expect(code).toContain("if (req.dueOn && !isCalendarDate(req.dueOn)) {");
      // A required member's check is presence-guarded here, unlike the public method's.
      expect(code).toContain("if (req.name && !isCalendarDate(req.name)) {");
      expect(file).toContain("if (!isCalendarDate(req.name)) {");
    });

    it("has the public method's hook identity", () => {
      const code = partialOf(service(op(semantics)));
      expect(code).toContain(`service: "Widgets",`);
      expect(code).toContain(`operation: "ReplaceWidget",`);
      expect(code).toContain(`isMutation: true,`);
    });

    it("is not emitted for an operation without explicit clears", () => {
      expect(service(op({ mode: "replace" }))).not.toContain("Partial(");
      expect(service(op(undefined))).not.toContain("Partial(");
    });
  });

  it("fills an operation with no required member, still gated on any member being set", () => {
    const code = emit(op({ explicitClears: ["title", "body"] }, "ReplaceGadgetRequestContent"));
    expect(code).toContain(`const sendClears = [req.title, req.body].some((v) => v != null);`);
    expect(code).toContain(`title: req.title ?? (sendClears ? "" : undefined),`);
    expect(code).toContain(`body: req.body ?? (sendClears ? "" : undefined),`);
  });
});
