/**
 * Lets each clearable integer request member in schema.d.ts take the "" that
 * clears it (SPEC.md §18).
 *
 * openapi-typescript renders the member as `category_id?: number`, which can
 * leave the stored id or set one but cannot spell the clear. Every optional
 * integer member that carries `x-basecamp-clearable` becomes `number | ""`
 * here, so both the raw client and the generated services check against a type
 * that can say all three. A clearable string (a date) already takes "". Driven
 * by the extension in openapi-stripped.json, and refuses unless it widened
 * exactly the members the document declares.
 */
import { readFileSync, writeFileSync } from "fs";
import { resolve, dirname } from "path";
import { fileURLToPath } from "url";

interface MemberSchema {
  type?: string;
  "x-basecamp-clearable"?: unknown;
}

interface ObjectSchema {
  properties?: Record<string, MemberSchema>;
  required?: string[];
}

/**
 * True when the member needs a type wider than its schema's to spell the ""
 * clear: a clearable integer. False for a member that isn't clearable, or is a
 * string. Throws for any other clearable, and for a required one, which could
 * never be left alone.
 */
export function isClearableId(schemaName: string, member: string, schema: MemberSchema, required: boolean): boolean {
  if (schema["x-basecamp-clearable"] === undefined) return false;
  if (required) {
    throw new Error(
      `${schemaName}.${member}: x-basecamp-clearable on a required member, which can never be left alone`,
    );
  }
  if (schema.type === "string") return false;
  if (schema.type === "integer") return true;
  throw new Error(`${schemaName}.${member}: x-basecamp-clearable is supported on a string or an integer only`);
}

/** Widens every clearable id of `schemas` in the text of schema.d.ts. */
export function widenClearableIds(
  content: string,
  schemas: Record<string, ObjectSchema>,
): { content: string; widened: string[] } {
  const widened: string[] = [];
  for (const [name, schema] of Object.entries(schemas)) {
    for (const [member, prop] of Object.entries(schema.properties ?? {})) {
      if (!isClearableId(name, member, prop, schema.required?.includes(member) ?? false)) continue;

      const open = `\n        ${name}: {\n`;
      const start = content.indexOf(open);
      const end = content.indexOf("\n        };", start);
      const block = start < 0 || end < 0 ? "" : content.slice(start, end);
      const line = `\n            ${member}?: number;`;
      if (block.split(line).length !== 2) {
        throw new Error(
          `expected exactly one "${member}?: number" in ${name} in schema.d.ts; openapi-typescript's output may have changed format`,
        );
      }
      const patched = block.replace(line, `\n            ${member}?: number | "";`);
      content = content.slice(0, start) + patched + content.slice(end);
      widened.push(`${name}.${member}`);
    }
  }
  return { content, widened };
}

function main(): void {
  const generatedDir = resolve(dirname(fileURLToPath(import.meta.url)), "../src/generated");
  const schemaPath = resolve(generatedDir, "schema.d.ts");
  const spec = JSON.parse(readFileSync(resolve(generatedDir, "openapi-stripped.json"), "utf-8"));
  try {
    const { content, widened } = widenClearableIds(readFileSync(schemaPath, "utf-8"), spec.components?.schemas ?? {});
    writeFileSync(schemaPath, content);
    console.log(`Widened ${widened.length} clearable ids in schema.d.ts: ${widened.join(", ")}`);
  } catch (error) {
    console.error(`ERROR: patch-clearable-ids.ts: ${(error as Error).message}`);
    process.exit(1);
  }
}

// Only run when invoked directly (not when imported by tests).
if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main();
}
