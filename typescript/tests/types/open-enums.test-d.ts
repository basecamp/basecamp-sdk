/**
 * Type-level coverage for open enums (SPEC.md §10, Open Enums). Checked by
 * `npm run typecheck` (tsconfig.test.json), not by vitest, which strips types.
 * The @ts-expect-error lines are the control: if this file were not
 * typechecked, or the unions were closed again, they would stop being errors
 * and tsc would report the unused directive.
 */
import type { components, paths } from "../../src/generated/schema.js";
import type { RawClient, UnbrandedLinks } from "../../src/client.js";
import {
  ProjectStatus,
  RecordingType,
  type CreateProjectRequest,
  type Project,
  type Recording,
} from "../../src/index.js";
import type { UpdateMyProfilePeopleRequest } from "../../src/generated/services/people.js";

type Expect<T extends true> = T;
type Same<A, B> = [A] extends [B] ? ([B] extends [A] ? true : false) : false;
type Includes<U, V> = V extends U ? true : false;

// A value BC3 adds later is assignable on reads and requests alike.
const unknownStatus: Project["status"] = "incinerated";
const unknownType: Recording["type"] = "Kanban::Future";
const unknownPurpose: CreateProjectRequest["purpose"] = "future_purpose";
const unknownWeekDay: UpdateMyProfilePeopleRequest["firstWeekDay"] = "Someday";

// A known value is still its literal, so an editor completes it.
const known: Project["status"] = ProjectStatus.Archived;
const namespaced: Recording["type"] = RecordingType.ChatLinesText;

// @ts-expect-error a number is not a status
const notAString: Project["status"] = 42;
// @ts-expect-error an unknown key is not a constant
void RecordingType.KanbanFuture;

type CampfireLineOriginal = components["schemas"]["CampfireLineOriginal"];

type ProjectGet = paths["/projects/{projectId}.json"]["get"]["responses"][200]["content"]["application/json"];

// The raw openapi-fetch client sees an open enum as plain string (wire-paths.ts):
// (string & {}) does not survive openapi-fetch's Readable/Writable mapping.
declare const raw: RawClient;
export async function rawClientReads(): Promise<string[]> {
  const { data } = await raw.GET("/projects/{projectId}.json", { params: { path: { projectId: 1 } } });
  const status: string = data!.status;
  const purpose: string | undefined = data!.purpose;
  // The raw result still satisfies the service layer's model, open union and
  // all, once its link members are read as the plain strings the raw client
  // gives them (client.ts, UnbrandedLinks; SPEC section 24 "Link Values").
  const model: UnbrandedLinks<Project> = data!;
  await raw.POST("/projects.json", { body: { name: "n", purpose: "future_purpose" } });
  return [status, purpose ?? "", model.status];
}

export type OpenEnumAssertions = [
  Expect<Same<typeof RecordingType.KanbanCard, "Kanban::Card">>,
  Expect<Same<typeof ProjectStatus.Archived, "archived">>,
  Expect<Includes<components["schemas"]["RecordingType"], "Chat::Lines::Text">>,
  Expect<Includes<components["schemas"]["RecordingType"], "Some::New::Type">>,
  Expect<Same<ProjectStatus, components["schemas"]["ProjectStatus"]>>,
  // schema.d.ts carries the widened union (the raw client sees plain string; see wire-paths.ts).
  Expect<Includes<ProjectGet["status"], "incinerated">>,
  // The known literal survives as its own member: this is false if the union collapses to string.
  Expect<Same<Extract<Project["status"], "archived">, "archived">>,
  Expect<Same<Extract<ProjectGet["status"], "archived">, "archived">>,
  // The line a campfire reply quotes carries the recording's own status and type.
  // Same<> cannot tell a bare string from an open union (string is assignable to
  // string & {}), so these ask for a known literal, which a bare string lacks.
  Expect<Same<Extract<CampfireLineOriginal["status"], "active">, "active">>,
  Expect<Same<Extract<CampfireLineOriginal["type"], "Chat::Lines::Text">, "Chat::Lines::Text">>,
  // Dates stay strings.
  Expect<Same<Project["created_at"], string>>,
  Expect<Same<Project["start_date"], string | undefined>>,
];

export const used = [unknownStatus, unknownType, unknownPurpose, unknownWeekDay, known, namespaced, notAString];
