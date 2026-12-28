import { describe, it, expect, beforeEach } from "vitest";
import {
  assertNoPageSiblingCollisions,
  generateMethod,
  generatePageSiblingMethod,
  generateService,
  setSchemas,
  type ParsedOperation,
  type Schema,
  type ServiceDefinition,
} from "../../scripts/generate-services.js";

// Page siblings (SPEC section 8, "Single-Page Reads"): every link-paginated
// operation gets one, named after its walking method with "Page" appended, and a
// name that collides with another method of the service refuses generation.

const schemas: Record<string, Schema> = {
  ListWidgetsResponseContent: {
    type: "array",
    items: { $ref: "#/components/schemas/Todo" },
  },
  TimelineReportResponseContent: {
    type: "object",
    properties: {
      person: { $ref: "#/components/schemas/Person" },
      events: { type: "array", items: { $ref: "#/components/schemas/TimelineEvent" } },
    },
  },
  Todo: { type: "object", properties: { id: { type: "integer" } } },
  Person: { type: "object", properties: { id: { type: "integer" } } },
  TimelineEvent: { type: "object", properties: { id: { type: "integer" } } },
};

const operation = (overrides: Partial<ParsedOperation>): ParsedOperation => ({
  operationId: "ListWidgets",
  methodName: "list",
  httpMethod: "GET",
  path: "/buckets/{projectId}/widgets.json",
  description: "List widgets",
  pathParams: [{ name: "projectId", type: "number" }],
  queryParams: [
    { name: "status", wireName: "status", type: "string", required: false },
    { name: "page", wireName: "page", type: "number", required: false },
  ],
  bodyProperties: [],
  bodyRequired: false,
  responseSchemaRef: "ListWidgetsResponseContent",
  returnsArray: true,
  returnsVoid: false,
  mayBeEmpty: false,
  isMutation: false,
  resourceType: "widget",
  hasPagination: true,
  serviceName: "Widgets",
  internal: false,
  ...overrides,
});

const wrapped = operation({
  operationId: "GetWidgetProgress",
  methodName: "progress",
  path: "/reports/users/progress/{personId}.json",
  pathParams: [{ name: "personId", type: "number" }],
  queryParams: [{ name: "page", wireName: "page", type: "number", required: false }],
  responseSchemaRef: "TimelineReportResponseContent",
  returnsArray: false,
  paginationKey: "events",
});

const service = (operations: ParsedOperation[]): ServiceDefinition => ({
  name: "Widgets",
  className: "WidgetsService",
  description: "",
  operations,
  types: new Map(),
});

/** The emitted first-request closure: from `() =>` through the `})` closing the call. */
function closure(lines: string[]): string {
  const text = lines.join("\n");
  const start = text.indexOf("      {\n        service:");
  const end = text.indexOf("        })", start);
  return text.slice(start, end);
}

beforeEach(() => setSchemas(schemas));

describe("page sibling generation", () => {
  it("emits a bare-array sibling returning Page and passing the continuation and request options", () => {
    const text = generatePageSiblingMethod(operation({}), "Widgets").join("\n");

    expect(text).toContain(
      "async listPage(projectId: number, options?: ListPageWidgetOptions, requestOptions?: RequestOptions): Promise<Page<Todo>> {",
    );
    expect(text).toContain("return this.requestPage<Todo>(");
    expect(text).toContain("operation: \"ListWidgets\",");
    // The call's request options ride the page read, last, as the walk's do (SPEC section 13).
    expect(text).toMatch(/, options\?\.continuation, \{ path: "[^"]+", params: \{[^}]*\} \}, requestOptions$/m);
    // The walk's options are never handed to the page runner, so a JS caller's
    // maxItems cannot reach it.
    expect(text).not.toMatch(/,\s*options\s*$/m);
  });

  it("emits a wrapped sibling returning the wrapper with a Page member", () => {
    const text = generatePageSiblingMethod(wrapped, "Widgets").join("\n");

    expect(text).toContain(
      "async progressPage(personId: number, options?: ProgressPageWidgetOptions, requestOptions?: RequestOptions): Promise<{ person: Person; events: Page<TimelineEvent> }> {",
    );
    expect(text).toContain("return this.requestPageWrapped<\"events\", TimelineEvent>(");
    expect(text).toMatch(/, "events", options\?\.continuation, \{ path: "[^"]+", params: \{[^}]*\} \}, requestOptions$/m);
    expect(text).toContain(") as unknown as { person: Person; events: Page<TimelineEvent> };");
  });

  it("builds the sibling's first request exactly as the walk builds it", () => {
    for (const op of [operation({}), wrapped]) {
      expect(closure(generatePageSiblingMethod(op, "Widgets"))).toBe(closure(generateMethod(op, "Widgets")));
    }
  });

  it("emits a sibling and its options interface for every link-paginated operation", () => {
    const code = generateService(service([operation({}), wrapped, operation({
      operationId: "GetWidget",
      methodName: "get",
      hasPagination: false,
      returnsArray: false,
      queryParams: [],
    })]));

    expect(code).toContain("import type { Page, PageReadOptions } from \"../../pagination.js\";");
    expect(code).toContain(
      "export interface ListPageWidgetOptions extends Omit<ListWidgetOptions, \"maxItems\">, PageReadOptions {}",
    );
    expect(code).toContain(
      "export interface ProgressPageWidgetOptions extends Omit<ProgressWidgetOptions, \"maxItems\">, PageReadOptions {}",
    );
    expect(code).toContain("async listPage(");
    expect(code).toContain("async progressPage(");
    expect(code).not.toContain("async getPage(");
  });

  it("emits no sibling for an unpaginated or cursor-style operation", () => {
    // A cursor operation parses to hasPagination: false (pagination-style.test.ts).
    const code = generateService(service([operation({ hasPagination: false, returnsArray: false, responseSchemaRef: undefined })]));
    expect(code).not.toContain("Page(");
    expect(code).not.toContain("PageReadOptions");
  });
});

describe("page sibling collision refusal", () => {
  it("refuses a sibling name that another operation's method already has", () => {
    const clash = operation({ operationId: "ListWidgetPages", methodName: "listPage", hasPagination: false });
    expect(() => assertNoPageSiblingCollisions(service([operation({}), clash]))).toThrow(
      "ListWidgets: page sibling listPage collides with the method of ListWidgetPages in the Widgets service",
    );
    expect(() => generateService(service([operation({}), clash]))).toThrow(/page sibling listPage collides/);
  });

  it("refuses two siblings with the same name", () => {
    // Two walks both named `list` already collide; the sibling check names the
    // second one's sibling against the first's.
    const other = operation({ operationId: "ListOtherWidgets" });
    expect(() => assertNoPageSiblingCollisions(service([operation({}), other]))).toThrow(/page sibling listPage collides/);
  });

  it("refuses a link-paginated operation with no shape a page could take", () => {
    const shapeless = operation({ returnsArray: false, paginationKey: undefined });
    expect(() => assertNoPageSiblingCollisions(service([shapeless]))).toThrow(
      "ListWidgets: link-paginated operation returns neither an array nor a keyed wrapper, so no page sibling can be generated",
    );
  });

  it("accepts a service whose siblings collide with nothing", () => {
    expect(() => assertNoPageSiblingCollisions(service([operation({}), wrapped]))).not.toThrow();
  });
});
