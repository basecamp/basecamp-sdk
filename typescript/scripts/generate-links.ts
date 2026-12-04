/**
 * Generates the server-provided link values (SPEC section 24 "Link Values")
 * and brands the link members of the generated schema with them.
 *
 * Usage: npx tsx scripts/generate-links.ts
 *
 * Reads src/generated/openapi-stripped.json and, keyed on the OpenAPI
 * extensions alone (never a hand list):
 *
 *   1. writes src/generated/links.ts: one branded string type per kind found in
 *      `x-basecamp-link` (members) and `x-basecamp-link-action` (operations),
 *      `<Kind>Link`, and its constructor `<kind>Link(url)` for a persisted string;
 *   2. patches src/generated/schema.d.ts so every member carrying
 *      `x-basecamp-link` is typed as its kind's link value. A branded string
 *      still reads as a string, so existing reads compile unchanged.
 *
 * Runs after openapi-typescript (and patch-flexible-ids) in `npm run generate`.
 * Fails on any link member it cannot find exactly once in schema.d.ts, and on a
 * link marker anywhere but a top-level property of a component schema, rather
 * than leaving a member unbranded.
 */
import { readFileSync, writeFileSync } from "fs";
import { resolve, dirname } from "path";
import { fileURLToPath } from "url";

const __dirname = dirname(fileURLToPath(import.meta.url));
const generatedDir = resolve(__dirname, "../src/generated");
const specPath = resolve(generatedDir, "openapi-stripped.json");
const schemaPath = resolve(generatedDir, "schema.d.ts");
const linksPath = resolve(generatedDir, "links.ts");

interface LinkMember {
  schema: string;
  member: string;
  kind: string;
}

interface LinkAction {
  operationId: string;
  method: string;
  kind: string;
  pathSuffix: string;
}

const KIND_RE = /^[A-Z][A-Za-z0-9]*$/;

function fail(message: string): never {
  console.error(`ERROR: generate-links.ts: ${message}`);
  process.exit(1);
}

function byCodeUnit(a: string, b: string): number {
  return a < b ? -1 : a > b ? 1 : 0;
}

// eslint-disable-next-line @typescript-eslint/no-explicit-any
const spec = JSON.parse(readFileSync(specPath, "utf-8")) as any;

// --- Inventory ---------------------------------------------------------------

const members: LinkMember[] = [];
for (const [schema, def] of Object.entries<any>(spec.components?.schemas ?? {})) {
  for (const [member, prop] of Object.entries<any>(def?.properties ?? {})) {
    const ext = prop?.["x-basecamp-link"];
    if (ext === undefined) continue;
    if (typeof ext?.kind !== "string" || !KIND_RE.test(ext.kind)) {
      fail(`${schema}.${member}: x-basecamp-link has no valid kind: ${JSON.stringify(ext)}`);
    }
    if (prop.type !== "string") {
      fail(`${schema}.${member}: x-basecamp-link on a non-string member (${JSON.stringify(prop.type)})`);
    }
    members.push({ schema, member, kind: ext.kind });
  }
}

// Every marker in the document must be one of the members above: a marker on a
// nested inline object or a parameter would otherwise go unbranded silently.
const totalMarkers = (JSON.stringify(spec).match(/"x-basecamp-link":/g) ?? []).length;
if (totalMarkers !== members.length) {
  fail(`found ${totalMarkers} x-basecamp-link markers but only ${members.length} on top-level component schema properties`);
}

const actions: LinkAction[] = [];
for (const [, pathItem] of Object.entries<any>(spec.paths ?? {})) {
  for (const [method, op] of Object.entries<any>(pathItem ?? {})) {
    const ext = op?.["x-basecamp-link-action"];
    if (ext === undefined) continue;
    if (typeof ext?.kind !== "string" || !KIND_RE.test(ext.kind) || typeof ext?.pathSuffix !== "string") {
      fail(`${op.operationId}: malformed x-basecamp-link-action ${JSON.stringify(ext)}`);
    }
    actions.push({ operationId: op.operationId, method: method.toUpperCase(), kind: ext.kind, pathSuffix: ext.pathSuffix });
  }
}

const kinds = [...new Set([...members.map((m) => m.kind), ...actions.map((a) => a.kind)])].sort(byCodeUnit);
if (kinds.length === 0) fail("no link kinds found in openapi-stripped.json");

// --- links.ts ------------------------------------------------------------------

function lowerFirst(s: string): string {
  return s.charAt(0).toLowerCase() + s.slice(1);
}

const out: string[] = [];
out.push(`/**`);
out.push(` * Server-provided link values (SPEC section 24 "Link Values").`);
out.push(` *`);
out.push(` * @generated from OpenAPI spec (x-basecamp-link, x-basecamp-link-action) - do not edit directly`);
out.push(` */`);
out.push(``);
out.push(`import { BasecampError } from "../errors.js";`);
out.push(``);
out.push(`/** The brand carried by every link value; a type-level marker with no runtime value. */`);
out.push(`declare const linkKind: unique symbol;`);
out.push(``);
out.push(`/** Every kind of server-provided link. */`);
out.push(`export type LinkKind =`);
kinds.forEach((k, i) => out.push(`  | "${k}"${i === kinds.length - 1 ? ";" : ""}`));
out.push(``);
out.push(`/**`);
out.push(` * A server-provided link of kind \`K\`: the URL string exactly as received,`);
out.push(` * branded so a link of one kind is not accepted where another is expected,`);
out.push(` * and a plain string only through its kind's constructor.`);
out.push(` */`);
out.push(`export type Link<K extends LinkKind> = string & { readonly [linkKind]: K };`);
out.push(``);
out.push(`/** Every link kind, in code-unit order. */`);
out.push(`export const LINK_KINDS: readonly LinkKind[] = Object.freeze([${kinds.map((k) => `"${k}"`).join(", ")}]);`);
out.push(``);
out.push(`function brand<K extends LinkKind>(url: string, kind: K): Link<K> {`);
out.push(`  if (typeof url !== "string") {`);
out.push(`    throw new BasecampError("usage", \`A \${kind} link must be a string, got \${typeof url}\`);`);
out.push(`  }`);
out.push(`  return url as Link<K>;`);
out.push(`}`);

for (const kind of kinds) {
  const carriers = members.filter((m) => m.kind === kind).map((m) => `${m.schema}.${m.member}`).sort(byCodeUnit);
  const acts = actions.filter((a) => a.kind === kind).sort((a, b) => byCodeUnit(a.operationId, b.operationId));
  out.push(``);
  out.push(`/**`);
  out.push(` * A ${kind} link.`);
  if (carriers.length > 0) out.push(` * Carried by: ${carriers.join(", ")}.`);
  if (acts.length > 0) {
    out.push(` * Acted on by: ${acts.map((a) => `${a.method} ${a.operationId}`).join(", ")}`);
    // Spaced so a `*` segment can never close the comment (`todos/*/completion`).
    out.push(` * Path suffix: ${acts[0]!.pathSuffix.split("/").join(" / ")}.`);
  }
  out.push(` */`);
  out.push(`export type ${kind}Link = Link<"${kind}">;`);
  out.push(``);
  out.push(`/**`);
  out.push(` * A ${kind}Link from a string, e.g. one persisted from an earlier response.`);
  out.push(` * The URL is kept exactly as given; it is validated when a link method uses it.`);
  out.push(` */`);
  out.push(`export function ${lowerFirst(kind)}Link(url: string): ${kind}Link {`);
  out.push(`  return brand(url, "${kind}");`);
  out.push(`}`);
}
out.push(``);
writeFileSync(linksPath, out.join("\n"));

// --- schema.d.ts -------------------------------------------------------------

const lines = readFileSync(schemaPath, "utf-8").split("\n");
const schemasStart = lines.findIndex((l) => l === "    schemas: {");
if (schemasStart < 0) fail("components.schemas block not found in schema.d.ts");

function escapeRe(s: string): string {
  return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}

let patched = 0;
for (const { schema, member, kind } of members) {
  const opener = `        ${schema}: {`;
  const starts = lines.flatMap((l, i) => (i > schemasStart && l === opener ? [i] : []));
  if (starts.length !== 1) fail(`schema ${schema}: expected one block in schema.d.ts, found ${starts.length}`);
  const start = starts[0]!;
  let end = start + 1;
  while (end < lines.length && lines[end] !== "        };") end++;
  if (end >= lines.length) fail(`schema ${schema}: block never closes in schema.d.ts`);

  const re = new RegExp(`^(            ${escapeRe(member)}\\??: )string( \\| null)?;$`);
  const hits: number[] = [];
  for (let i = start + 1; i < end; i++) if (re.test(lines[i]!)) hits.push(i);
  if (hits.length !== 1) {
    fail(`${schema}.${member}: expected one \`string\` member in schema.d.ts, found ${hits.length}`);
  }
  lines[hits[0]!] = lines[hits[0]!]!.replace(re, `$1import("./links.js").${kind}Link$2;`);
  patched++;
}

writeFileSync(schemaPath, lines.join("\n"));
console.log(`Generated ${kinds.length} link kinds in links.ts; branded ${patched} link members in schema.d.ts`);
