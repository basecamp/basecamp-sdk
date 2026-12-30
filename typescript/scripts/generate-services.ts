#!/usr/bin/env node
/**
 * Generates TypeScript service classes from OpenAPI spec.
 *
 * Usage: npx tsx scripts/generate-services.ts [--openapi ../openapi.json] [--output src/generated/services]
 *
 * This generator produces Go-SDK-quality output:
 * 1. Type exports for response and request types
 * 2. Documented interfaces for requests/options
 * 3. Clean method signatures with proper types
 * 4. Rich JSDoc documentation
 */

import * as fs from "fs";
import * as path from "path";
import { pathToFileURL } from "url";
import { generatedVerbs, operationsOf } from "./path-items.js";
import { collapseOpenEnums } from "./open-enum-collapse.js";
import { isClearableId } from "./patch-clearable-ids.js";

// =============================================================================
// Types
// =============================================================================

interface OpenAPISpec {
  openapi: string;
  info: { title: string; version: string };
  paths: Record<string, PathItem>;
  components: {
    schemas: Record<string, Schema>;
  };
}

interface PathItem {
  [method: string]: Operation | undefined;
}

interface Operation {
  operationId: string;
  description?: string;
  summary?: string;
  tags?: string[];
  parameters?: Parameter[];
  requestBody?: RequestBody;
  responses?: Record<string, Response>;
  "x-basecamp-pagination"?: {
    style: string;
    maxPageSize?: number;
    totalCountHeader?: string;
    key?: string;
  };
  "x-basecamp-multipart"?: {
    field: string;
  };
  "x-basecamp-visibility"?: unknown;
  "x-basecamp-link-action"?: {
    kind: string;
    pathSuffix: string;
  };
  "x-basecamp-empty-answer"?: unknown;
  "x-basecamp-write-semantics"?: unknown;
}

interface Parameter {
  name: string;
  in: "path" | "query" | "header";
  description?: string;
  required?: boolean;
  deprecated?: boolean;
  "x-deprecated-reason"?: string;
  schema: Schema;
}

interface RequestBody {
  content?: {
    "application/json"?: { schema: Schema };
    "application/octet-stream"?: { schema: Schema };
    "multipart/form-data"?: { schema: Schema };
  };
  required?: boolean;
}

interface Response {
  description: string;
  content?: {
    "application/json"?: { schema: Schema };
  };
}

interface Schema {
  type?: string;
  format?: string;
  description?: string;
  $ref?: string;
  properties?: Record<string, Schema>;
  required?: string[];
  items?: Schema;
  enum?: unknown[];
  "x-go-type"?: string;
  deprecated?: boolean;
  "x-deprecated-reason"?: string;
  "x-basecamp-clearable"?: unknown;
}

interface ParsedOperation {
  operationId: string;
  /** Marked x-basecamp-visibility: internal (SPEC.md section 5, "Internal Operations"). */
  internal: boolean;
  methodName: string;
  httpMethod: "GET" | "POST" | "PUT" | "DELETE" | "PATCH";
  path: string;
  description: string;
  pathParams: PathParam[];
  queryParams: QueryParam[];
  bodySchemaRef?: string;
  bodyProperties: BodyProperty[];
  bodyRequired: boolean;
  bodyContentType?: "json" | "octet-stream" | "multipart";
  responseSchemaRef?: string;
  returnsArray: boolean;
  returnsVoid: boolean;
  /** Marked x-basecamp-empty-answer: may succeed with no body, and returns undefined then. */
  mayBeEmpty: boolean;
  isMutation: boolean;
  resourceType: string;
  hasPagination: boolean;
  paginationKey?: string;
  multipartField?: string;
  /** SPEC section 24: the link kind this operation acts on, and its path suffix. */
  linkAction?: { kind: string; pathSuffix: string };
  /**
   * From `x-basecamp-write-semantics`: the body members (wire names) a replace
   * sends cleared when the caller leaves them unset, each with the literal that
   * spells its clear, or the member whose value stands in for it when set.
   */
  explicitClears?: ExplicitClear[];
  serviceName: string;
}

interface ExplicitClear {
  /** Wire name of the body member. */
  name: string;
  /** TypeScript literal of its clear: `""`, `[]` or `false`. */
  clear: string;
  /** Wire name of the member whose value is sent in its place when that one is set. */
  defaultFrom?: string;
}

interface PathParam {
  name: string;
  type: string;
  description?: string;
}

interface QueryParam {
  /** Public identifier source (trailing `[]` stripped from the wire name). */
  name: string;
  /** Raw OpenAPI parameter name, used verbatim as the query wire key. */
  wireName: string;
  type: string;
  required: boolean;
  description?: string;
  deprecated?: boolean;
  /** Normalized deprecation reason (see scripts/check-deprecation-parity). */
  deprecationReason?: string;
}

interface BodyProperty {
  name: string;
  type: string;
  required: boolean;
  description?: string;
  formatHint?: string;
  schema?: Schema;
  /** An `x-basecamp-clearable` integer: typed `number | ""`, "" being the clear (SPEC.md section 18). */
  clearableId?: boolean;
}

interface ServiceDefinition {
  name: string;
  className: string;
  description: string;
  operations: ParsedOperation[];
  types: Map<string, TypeDefinition>;
}

interface TypeDefinition {
  name: string;
  schemaRef: string;
  description?: string;
  isArray?: boolean;
}

// =============================================================================
// Configuration
// =============================================================================

/**
 * Tag to service name mapping overrides.
 */
const TAG_TO_SERVICE: Record<string, string> = {
  "Card Tables": "CardTables",
  Campfire: "Campfires",
  Todos: "Todos",
  Messages: "Messages",
  Files: "Files",
  Forwards: "Forwards",
  Schedule: "Schedules",
  People: "People",
  Projects: "Projects",
  ClientFeatures: "ClientFeatures",
  Boosts: "Boosts",
  Subtasks: "Subtasks",
  Pings: "Pings",
  Embeds: "Embeds",
  Untagged: "Miscellaneous",
};

/**
 * Service split configuration - some tags map to multiple service classes.
 */
const SERVICE_SPLITS: Record<string, Record<string, string[]>> = {
  Campfire: {
    Campfires: [
      "GetCampfire", "ListCampfires",
      "ListChatbots", "CreateChatbot", "GetChatbot", "UpdateChatbot", "DeleteChatbot",
      "ListCampfireLines", "CreateCampfireLine", "GetCampfireLine", "UpdateCampfireLine", "DeleteCampfireLine",
      "ListCampfireUploads", "CreateCampfireUpload",
    ],
  },
  "Card Tables": {
    CardTables: ["GetCardTable"],
    Cards: ["GetCard", "UpdateCard", "MoveCard", "AssignCard", "CreateCard", "ListCards"],
    CardColumns: [
      "GetCardColumn", "UpdateCardColumn", "SetCardColumnColor",
      "EnableCardColumnOnHold", "DisableCardColumnOnHold",
      "CreateCardColumn", "MoveCardColumn",
      "SubscribeToCardColumn", "UnsubscribeFromCardColumn",
    ],
    CardSteps: [
      "GetCardStep", "CreateCardStep", "UpdateCardStep", "SetCardStepCompletion",
      "RepositionCardStep",
    ],
    Wormholes: ["CreateWormhole", "UpdateWormhole", "DeleteWormhole"],
  },
  Files: {
    Attachments: ["CreateAttachment", "CreateDirectUpload", "UploadDirectUpload"],
    Uploads: ["GetUpload", "UpdateUpload", "ListUploads", "CreateUpload", "ListUploadVersions", "CreateUploadVersion"],
    Vaults: ["GetVault", "UpdateVault", "ListVaults", "CreateVault"],
    Documents: ["GetDocument", "ReplaceDocument", "ListDocuments", "CreateDocument"],
    CloudFiles: ["GetCloudFile", "ListCloudFiles", "CreateCloudFile", "UpdateCloudFile"],
    GoogleDocuments: ["GetGoogleDocument", "ListGoogleDocuments", "CreateGoogleDocument", "UpdateGoogleDocument"],
  },
  Dock: {
    Tools: ["GetTool", "UpdateTool", "DeleteTool", "CreateTool", "EnableTool", "DisableTool", "RepositionTool"],
    Doors: ["ListDoors", "GetDoor", "CreateDoor", "UpdateDoor", "DeleteDoor"],
  },
  Recordings: {
    Events: ["ListEvents"],
  },
  Messages: {
    Messages: ["GetMessage", "UpdateMessage", "CreateMessage", "ListMessages", "PinMessage", "UnpinMessage"],
    MessageBoards: ["GetMessageBoard"],
    MessageTypes: ["ListMessageTypes", "CreateMessageType", "GetMessageType", "UpdateMessageType", "DeleteMessageType"],
    Comments: ["GetComment", "UpdateComment", "ListComments", "CreateComment"],
  },
  People: {
    People: ["GetMyProfile", "ListPeople", "GetPerson", "ListProjectPeople", "UpdateProjectAccess", "ListPingablePeople", "ListAssignablePeople"],
    Subscriptions: ["GetSubscription", "Subscribe", "Unsubscribe", "UpdateSubscription"],
  },
  Schedule: {
    Schedules: [
      "GetSchedule", "UpdateScheduleSettings", "ListScheduleEntries",
      "CreateScheduleEntry", "GetScheduleEntry", "ReplaceScheduleEntry", "GetScheduleEntryOccurrence", "ReplaceScheduleEntryOccurrence",
    ],
    Timesheets: ["GetRecordingTimesheet", "GetProjectTimesheet", "GetTimesheetReport", "GetTimesheetEntry", "CreateTimesheetEntry", "UpdateTimesheetEntry", "DestroyTimesheetEntry"],
  },
  ClientFeatures: {
    ClientApprovals: ["ListClientApprovals", "GetClientApproval"],
    ClientCorrespondences: ["ListClientCorrespondences", "GetClientCorrespondence"],
    ClientReplies: ["ListClientReplies", "GetClientReply"],
    ClientVisibility: ["SetClientVisibility"],
  },
  Todos: {
    Todos: ["ListTodos", "CreateTodo", "CreateTodosetTodo", "ListTodosetTodos", "GetTodo", "ReplaceTodo", "CompleteTodo", "UncompleteTodo"],
    Todolists: ["GetTodolistOrGroup", "UpdateTodolistOrGroup", "ListTodolists", "CreateTodolist", "RepositionTodolist"],
    Todosets: ["GetTodoset"],
    HillCharts: ["GetHillChart", "UpdateHillChartSettings", "ListHillChartVersions", "GetHillChartVersion", "CreateHillChartVersion"],
    TodolistGroups: ["ListTodolistGroups", "CreateTodolistGroup", "UpdateTodolistGroup", "RepositionTodolistGroup", "UngroupTodolistGroup"],
  },
  Untagged: {
    Timeline: ["GetProjectTimeline"],
    Reports: ["GetProgressReport", "GetUpcomingSchedule", "GetAssignedTodos", "GetOverdueTodos", "GetPersonProgress"],
    Checkins: [
      "GetQuestionReminders", "ListQuestionAnswerers", "GetAnswersByPerson",
      "UpdateQuestionNotificationSettings", "PauseQuestion", "ResumeQuestion",
    ],
    Todos: ["RepositionTodo"],
    People: ["ListAssignablePeople"],
    CardColumns: ["SubscribeToCardColumn", "UnsubscribeFromCardColumn"],
  },
};

/**
 * Verb extraction patterns for operationId → method name mapping.
 */
const VERB_PATTERNS = [
  { prefix: "Subscribe", method: "subscribe" },
  { prefix: "Unsubscribe", method: "unsubscribe" },
  { prefix: "List", method: "list" },
  { prefix: "Get", method: "get" },
  { prefix: "Create", method: "create" },
  { prefix: "Update", method: "update" },
  { prefix: "Replace", method: "replace" },
  { prefix: "Delete", method: "delete" },
  { prefix: "Trash", method: "trash" },
  { prefix: "Archive", method: "archive" },
  { prefix: "Unarchive", method: "unarchive" },
  { prefix: "Complete", method: "complete" },
  { prefix: "Uncomplete", method: "uncomplete" },
  { prefix: "Enable", method: "enable" },
  { prefix: "Disable", method: "disable" },
  { prefix: "Reposition", method: "reposition" },
  { prefix: "Move", method: "move" },
  { prefix: "Clone", method: "clone" },
  { prefix: "Set", method: "set" },
  { prefix: "Pin", method: "pin" },
  { prefix: "Unpin", method: "unpin" },
  { prefix: "Pause", method: "pause" },
  { prefix: "Resume", method: "resume" },
  { prefix: "Search", method: "search" },
];

/**
 * Method name overrides for specific operationIds.
 */
const RESOURCE_TYPE_OVERRIDES: Record<string, string> = {
  SpotlightRecording: "recording",
  UnspotlightRecording: "recording",
  MoveRecordingToVault: "recording",
  MoveRecording: "recording",
  CopyRecording: "recording",
  UpdateHillChartSettings: "hill_chart",
  // "Assign" is not a verb pattern; the assignee is card state.
  AssignCard: "card",
  // The whole family reports "bookmark"; the inferred "my_bookmark" would
  // split the list operation into its own telemetry category.
  ListMyBookmarks: "bookmark",
  // "Poll" is not a verb pattern, so inference falls through to the generic
  // "resource"; the feed's rows are feed events, the inbox's are inbox items.
  PollEvents: "feed_event",
  PollInbox: "inbox_item",
  // Creates and returns a Todo; the inferred "todoset_todo" would split
  // loose-to-do operations into their own telemetry category.
  CreateTodosetTodo: "todo",
  ListTodosetTodos: "todo",
  // "Destroy" is not a verb pattern, so inference falls through to the generic
  // "resource" and would split this delete away from the get/update siblings
  // that report "timesheet_entry".
  DestroyTimesheetEntry: "timesheet_entry",
  // The whole family reports "project" (as the Go wrapper does); the inferred
  // "recent_project" would split the list operation into its own telemetry
  // category, and "Record" is not a verb pattern, so the visit would fall
  // through to the generic "resource".
  ListRecentProjects: "project",
  RecordProjectVisit: "project",
  // "Join" is not a verb pattern either; the join is project state.
  JoinProject: "project",
  // "Snooze" is not a verb pattern either; it acts on the notifications.
  SnoozeMyNotifications: "my_notification",
  // Client access is the client-side counterpart of UpdateProjectAccess, which
  // reports "project_access"; the inferred "project_client_access" would split
  // the pair. The enablement toggle is project state, as the Go wrapper reports.
  UpdateProjectClientAccess: "project_access",
  EnableProjectClients: "project",
  DisableProjectClients: "project",
  // "Remove" is not a verb pattern, so inference falls through to the generic
  // "resource" and would split the removal from the upload, which reports
  // "project_wallpaper".
  RemoveProjectWallpaper: "project_wallpaper",
  RemoveProjectLogo: "project_logo",
};

const METHOD_NAME_OVERRIDES: Record<string, string> = {
  SpotlightRecording: "spotlight",
  UnspotlightRecording: "unspotlight",
  MoveRecordingToVault: "moveToVault",
  CopyRecording: "copy",
  GetFiling: "getFiling",
  GetMyProfile: "me",
  // "bookmark(id)" reads as the action; keep the getter explicit.
  GetBookmark: "getBookmark",
  // "bubbleUp(id)" reads as the action CreateBubbleUp performs; keep the getter explicit.
  GetBubbleUp: "getBubbleUp",
  // "folder(id)" reads as a noun with no verb; the rest of the family is
  // listFolders/createFolder/updateFolder/deleteFolder, and Ruby and Python
  // already emit get_folder. Keep all six SDKs on one name.
  GetFolder: "getFolder",
  // "myNote()" reads oddly; keep the getter explicit.
  GetMyNote: "getMyNote",
  // "calendar(id)" is ambiguous with the service noun; keep the getter explicit.
  GetCalendar: "getCalendar",
  GetTodolistOrGroup: "get",
  // The plain `update` name belongs to the update composite in
  // services/todolists-extensions.ts. The raw PUT, which sends an unset
  // description cleared (explicitClears), stays reachable under a name that
  // says what it does.
  UpdateTodolistOrGroup: "replace",
  SetCardColumnColor: "setColor",
  EnableCardColumnOnHold: "enableOnHold",
  DisableCardColumnOnHold: "disableOnHold",
  RepositionCardStep: "reposition",
  CreateCardStep: "create",
  UpdateCardStep: "update",
  // The plain `update` name belongs to the presence-aware composite in
  // services/cards-extensions.ts, whose `dueOn` also accepts null and encodes
  // an explicit clear as `"due_on": ""`. The generated shape cannot express
  // that: its `dueOn` is a plain optional string, and since bc3#12521 an
  // omitted `due_on` means "leave unchanged" rather than "clear". The raw
  // single-PUT path stays reachable under a name that says what it does.
  UpdateCard: "updateVerbatim",
  SetCardStepCompletion: "setCompletion",
  GetQuestionnaire: "getQuestionnaire",
  GetQuestion: "getQuestion",
  GetAnswer: "getAnswer",
  ListQuestions: "listQuestions",
  ListAnswers: "listAnswers",
  CreateQuestion: "createQuestion",
  CreateAnswer: "createAnswer",
  UpdateQuestion: "updateQuestion",
  UpdateAnswer: "updateAnswer",
  GetQuestionReminders: "reminders",
  GetAnswersByPerson: "byPerson",
  ListQuestionAnswerers: "answerers",
  UpdateQuestionNotificationSettings: "updateNotificationSettings",
  PauseQuestion: "pause",
  ResumeQuestion: "resume",
  GetSearchMetadata: "metadata",
  Search: "search",
  CreateProjectFromTemplate: "createProject",
  GetProjectConstruction: "getConstruction",
  GetTemplateLibraryTodolists: "getLibraryTodolists",
  GetTemplateLibraryCardTables: "getLibraryCardTables",
  CreateTemplateLibraryCardTable: "createLibraryCardTable",
  CreateTemplateLibraryTodolist: "createLibraryTodolist",
  GetTemplatification: "getTemplatification",
  CreateTemplateLibraryCopy: "createLibraryCopy",
  GetTemplateLibraryCopy: "getLibraryCopy",
  GetRecordingTimesheet: "forRecording",
  GetProjectTimesheet: "forProject",
  GetTimesheetReport: "report",
  GetTimesheetEntry: "get",
  CreateTimesheetEntry: "create",
  UpdateTimesheetEntry: "update",
  DestroyTimesheetEntry: "destroy",
  GetProgressReport: "progress",
  GetUpcomingSchedule: "upcoming",
  GetAssignedTodos: "assigned",
  GetOverdueTodos: "overdue",
  GetPersonProgress: "personProgress",
  SubscribeToCardColumn: "subscribeToColumn",
  UnsubscribeFromCardColumn: "unsubscribeFromColumn",
  ListRecordingBoosts: "listForRecording",
  CreateRecordingBoost: "createForRecording",
  ListEventBoosts: "listForEvent",
  CreateEventBoost: "createForEvent",
  SetClientVisibility: "setVisibility",
  GetCampfire: "get",
  ListCampfires: "list",
  ListChatbots: "listChatbots",
  CreateChatbot: "createChatbot",
  GetChatbot: "getChatbot",
  UpdateChatbot: "updateChatbot",
  DeleteChatbot: "deleteChatbot",
  ListCampfireLines: "listLines",
  CreateCampfireLine: "createLine",
  GetCampfireLine: "getLine",
  UpdateCampfireLine: "updateLine",
  DeleteCampfireLine: "deleteLine",
  ListCampfireUploads: "listUploads",
  CreateCampfireUpload: "createUpload",
  GetForward: "get",
  ListForwards: "list",
  GetForwardReply: "getReply",
  ListForwardReplies: "listReplies",
  GetInbox: "getInbox",
  GetUpload: "get",
  UpdateUpload: "update",
  ListUploads: "list",
  CreateUpload: "create",
  ListUploadVersions: "listVersions",
  CreateUploadVersion: "createVersion",
  GetMessage: "get",
  UpdateMessage: "update",
  CreateMessage: "create",
  ListMessages: "list",
  PinMessage: "pin",
  AssignCard: "assign",
  UnpinMessage: "unpin",
  GetMessageBoard: "get",
  GetMessageType: "get",
  UpdateMessageType: "update",
  CreateMessageType: "create",
  ListMessageTypes: "list",
  DeleteMessageType: "delete",
  GetComment: "get",
  UpdateComment: "update",
  CreateComment: "create",
  ListComments: "list",
  ListProjectPeople: "listForProject",
  ListPingablePeople: "listPingable",
  ListAssignablePeople: "listAssignable",
  GetSchedule: "get",
  UpdateScheduleSettings: "updateSettings",
  GetScheduleEntry: "getEntry",
  // The plain `updateEntry` name belongs to the update composite; the raw
  // single-PUT path keeps a name that says what it does. Without the override
  // the algorithm yields a bare `replace` (scheduleentry is a SIMPLE_RESOURCE),
  // which reads as "replace the schedule". See #547.
  ReplaceScheduleEntry: "replaceEntry",
  CreateScheduleEntry: "createEntry",
  ListScheduleEntries: "listEntries",
  GetScheduleEntryOccurrence: "getEntryOccurrence",
  ReplaceScheduleEntryOccurrence: "replaceEntryOccurrence",
  GetHillChart: "get",
  UpdateHillChartSettings: "updateSettings",
  ListHillChartVersions: "listVersions",
  GetHillChartVersion: "getVersion",
  CreateHillChartVersion: "createVersion",
};

/**
 * Maps actual OpenAPI schema names to friendly type names.
 * Format: SchemaName -> [TypeAlias, kind]
 * These are the actual entity schemas, not ResponseContent wrappers.
 */
const TYPE_ALIASES: Record<string, [string, "response" | "request" | "entity"]> = {
  // Core entity types (matching actual OpenAPI schema names)
  Todo: ["Todo", "entity"],
  Person: ["Person", "entity"],
  Project: ["Project", "entity"],
  Message: ["Message", "entity"],
  Comment: ["Comment", "entity"],
  Card: ["Card", "entity"],
  CardTable: ["CardTable", "entity"],
  CardColumn: ["CardColumn", "entity"],
  // Formerly CardStep. The CardStep component survives in openapi.json as a
  // deprecated $ref to Subtask, exported beside it as a deprecated alias.
  Subtask: ["Subtask", "entity"],
  Wormhole: ["Wormhole", "entity"],
  Campfire: ["Campfire", "entity"],
  CampfireLine: ["CampfireLine", "entity"],
  Chatbot: ["Chatbot", "entity"],
  Webhook: ["Webhook", "entity"],
  Vault: ["Vault", "entity"],
  Document: ["Document", "entity"],
  Upload: ["Upload", "entity"],
  UploadVersion: ["UploadVersion", "entity"],
  CloudFile: ["CloudFile", "entity"],
  Door: ["Door", "entity"],
  GoogleDocument: ["GoogleDocument", "entity"],
  Schedule: ["Schedule", "entity"],
  ScheduleEntry: ["ScheduleEntry", "entity"],
  Recording: ["Recording", "entity"],
  Template: ["Template", "entity"],
  // No TodolistGroup entry: #544 folded it and the TodolistOrGroup union into
  // the one flat Todolist, so the TodolistGroups service's list/create carry
  // Todolist. Every lookup here is keyed by a literal schema name resolved from
  // the OpenAPI document, and that name no longer exists in it.
  Todolist: ["Todolist", "entity"],
  Todoset: ["Todoset", "entity"],
  Questionnaire: ["Questionnaire", "entity"],
  Question: ["Question", "entity"],
  QuestionAnswer: ["Answer", "entity"], // Schema is QuestionAnswer, type alias is Answer
  Subscription: ["Subscription", "entity"],
  Bookmark: ["Bookmark", "entity"],
  BookmarkStatus: ["BookmarkStatus", "entity"],
  BubbleUpStatus: ["BubbleUpStatus", "entity"],
  Folder: ["Folder", "entity"],
  FolderWithProjects: ["FolderWithProjects", "entity"],
  Draft: ["Draft", "entity"],
  ProjectDirectoryEntry: ["ProjectDirectoryEntry", "entity"],
  PingAutocompletable: ["PingAutocompletable", "entity"],
  MyNote: ["MyNote", "entity"],
  Calendar: ["Calendar", "entity"],
  Forward: ["Forward", "entity"],
  ForwardReply: ["ForwardReply", "entity"],
  Inbox: ["Inbox", "entity"],
  MessageBoard: ["MessageBoard", "entity"],
  MessageType: ["MessageType", "entity"],
  Event: ["Event", "entity"],
  Tool: ["Tool", "entity"],
  LineupMarker: ["LineupMarker", "entity"],
  ClientApproval: ["ClientApproval", "entity"],
  ClientCorrespondence: ["ClientCorrespondence", "entity"],
  ClientReply: ["ClientReply", "entity"],
  TimelineEvent: ["TimelineEvent", "entity"],
  Notification: ["Notification", "entity"],
  Boost: ["Boost", "entity"],
  EverythingFile: ["EverythingFile", "entity"],
  BucketTodosGroup: ["BucketTodosGroup", "entity"],
  BucketCardsGroup: ["BucketCardsGroup", "entity"],
  TimesheetEntry: ["TimesheetEntry", "entity"],
};

/**
 * Human-friendly descriptions for common body/query property names.
 * Used when the OpenAPI spec has no description for a field.
 */
const PROPERTY_HINTS: Record<string, string> = {
  content: "Text content",
  description: "Rich text description (HTML)",
  name: "Display name",
  title: "Title",
  subject: "Subject line",
  summary: "Summary text",
  notify: "Whether to send notifications to relevant people",
  position: "Position for ordering (1-based)",
  status: "Status filter",
  assignee_ids: "Person IDs to assign to",
  completion_subscriber_ids: "Person IDs to notify on completion",
  subscriber_ids: "Person IDs to subscribe",
  due_on: "Due date",
  starts_on: "Start date",
  start_date: "Start date",
  end_date: "End date",
  color: "Color value",
  icon: "Icon identifier",
  enabled: "Whether this is enabled",
  parent_id: "Parent resource ID to move under",
  admissions: "Access policy for the project",
  schedule_attributes: "Schedule date range settings",
};

/**
 * Description enrichments for common method description patterns.
 * Applied as post-processing to strip implementation details and add context.
 */
function enrichDescription(desc: string): string {
  // Strip "(returns 204 No Content)" — implementation detail, not useful for devs
  let result = desc.replace(/\s*\(returns \d+ [^)]+\)/g, "");
  // Add behavioral context for trash operations
  if (/^Trash /i.test(result) && !/can be recovered/i.test(result)) {
    result += ". Trashed items can be recovered.";
  }
  return result;
}

// =============================================================================
// Schema Utilities
// =============================================================================

let globalSchemas: Record<string, Schema> = {};

function setSchemas(schemas: Record<string, Schema>) {
  globalSchemas = schemas;
}

function resolveRef(ref: string): string {
  return ref.split("/").pop() || "";
}

const DEPRECATED_ALIAS_KEYS = ["$ref", "deprecated", "description", "x-deprecated-reason"];

/**
 * A component that is nothing but a deprecated `$ref`: a rename kept for
 * compatibility, e.g. `CardStep` -> `Subtask`. `deprecated` must be the JSON
 * boolean `true`, as in every other generator.
 */
function isDeprecatedAlias(schema: Schema | undefined): boolean {
  return schema !== undefined && schema.deprecated === true && typeof schema.$ref === "string"
    && Object.keys(schema).every((k) => DEPRECATED_ALIAS_KEYS.includes(k));
}

/**
 * Every deprecated alias component, alias -> target. Throws on one no generator
 * can place — a missing target, an alias of an alias (rejected, not resolved),
 * a target that is not an object model — so the spec fails here exactly as it
 * fails in the other six generators.
 */
function deprecatedAliasComponents(): Map<string, string> {
  const aliases = new Map<string, string>();
  for (const name of Object.keys(globalSchemas).sort(byCodeUnit)) {
    const schema = globalSchemas[name];
    if (!isDeprecatedAlias(schema)) continue;
    const target = resolveRef(schema.$ref!);
    const targetSchema = globalSchemas[target];
    let problem: string | null = null;
    if (!targetSchema) problem = "target schema does not exist";
    else if (isDeprecatedAlias(targetSchema)) problem = `target is itself a deprecated alias; point ${name} at the model directly`;
    else if (targetSchema.type !== "object" || Object.keys(targetSchema.properties ?? {}).length === 0) problem = "target is not an object model";
    if (problem) throw new Error(`deprecated alias ${name} -> ${target}: ${problem}`);
    aliases.set(name, target);
  }
  return aliases;
}

/** Locale-independent ordering, so the output is the same on every machine. */
function byCodeUnit(a: string, b: string): number {
  return a < b ? -1 : a > b ? 1 : 0;
}

/**
 * Deprecated former names of a component, as [alias, reason], sorted.
 */
function deprecatedAliasesOf(schemaName: string): Array<[string, string]> {
  return Object.entries(globalSchemas)
    .filter(([, s]) => isDeprecatedAlias(s) && resolveRef(s.$ref!) === schemaName)
    .map(([name, s]): [string, string] => [name, s["x-deprecated-reason"] || "deprecated"])
    .sort(([a], [b]) => byCodeUnit(a, b));
}

/** Aliases some service file exported; main() refuses any alias left out. */
const emittedAliases = new Set<string>();

/**
 * Text safe inside a single-line JSDoc comment: a `*\/` would end the comment
 * early and turn the rest into code, and a line break would leave the
 * continuation outside any `*` line.
 */
function jsdocText(text: string): string {
  return text.replace(/\*\//g, "*\\/").replace(/\r\n|\r|\n/g, " ");
}

function getSchemaProperties(schemaRef: string): { properties: Record<string, Schema>; required: string[] } {
  const schema = globalSchemas[schemaRef];
  if (!schema) return { properties: {}, required: [] };
  return {
    properties: schema.properties || {},
    required: schema.required || [],
  };
}

function schemaToTsType(schema: Schema, forInterface = false): string {
  if (schema.$ref) {
    const refName = resolveRef(schema.$ref);
    // For interface properties, use full component reference since we don't import all types
    return forInterface ? `components["schemas"]["${refName}"]` : refName;
  }
  switch (schema.type) {
    case "integer":
      return "number";
    case "boolean":
      return "boolean";
    case "array":
      return schema.items ? `${schemaToTsType(schema.items, forInterface)}[]` : "unknown[]";
    case "object":
      return "Record<string, unknown>";
    default:
      return "string";
  }
}

function getFormatHint(schema: Schema): string | undefined {
  if (schema["x-go-type"] === "types.Date") return "YYYY-MM-DD";
  if (schema["x-go-type"] === "time.Time" || schema["x-go-type"] === "types.DateTime") {
    return "RFC3339 (e.g., 2024-12-15T09:00:00Z)";
  }
  if (schema.format === "date") return "YYYY-MM-DD";
  if (schema.format === "date-time") return "RFC3339";
  return undefined;
}

/**
 * Detect pipe-separated enum descriptions like "active|archived|trashed"
 * and return a TypeScript union type string, or null if not an enum pattern.
 */
function parsePipeEnum(description: string | undefined): string | null {
  if (!description) return null;
  // Must match pattern: word|word (with optional more |word segments)
  // Words can contain colons (e.g., "Kanban::Card") and underscores
  const parts = description.split("|");
  if (parts.length < 2) return null;
  // Each part must be a non-empty value without spaces
  if (!parts.every((p) => p.length > 0 && !p.includes(" "))) return null;
  return parts.map((p) => `"${p}"`).join(" | ");
}

// =============================================================================
// Parsing Functions
// =============================================================================

function extractMethodName(operationId: string): string {
  if (METHOD_NAME_OVERRIDES[operationId]) {
    return METHOD_NAME_OVERRIDES[operationId];
  }

  for (const { prefix, method } of VERB_PATTERNS) {
    if (operationId.startsWith(prefix)) {
      const remainder = operationId.slice(prefix.length);
      if (!remainder) return method;
      const resource = remainder.charAt(0).toLowerCase() + remainder.slice(1);
      if (isSimpleResource(resource)) return method;
      return method === "get" ? resource : method + remainder;
    }
  }

  return operationId.charAt(0).toLowerCase() + operationId.slice(1);
}

function isSimpleResource(resource: string): boolean {
  const simpleResources = [
    "todo", "todos", "todolist", "todolists", "todoset",
    "message", "messages", "comment", "comments",
    "card", "cards", "cardtable", "cardcolumn", "cardstep", "column", "step",
    "project", "projects", "person", "people",
    "campfire", "campfires", "chatbot", "chatbots",
    "webhook", "webhooks", "vault", "vaults", "document", "documents",
    "upload", "uploads", "schedule", "scheduleentry", "scheduleentries",
    "event", "events", "recording", "recordings", "template", "templates",
    "attachment", "question", "questions", "answer", "answers", "questionnaire",
    "subscription", "forward", "forwards", "inbox", "messageboard",
    "messagetype", "messagetypes", "tool", "lineupmarker",
    "clientapproval", "clientapprovals", "clientcorrespondence", "clientcorrespondences",
    "clientreply", "clientreplies", "forwardreply", "forwardreplies",
    "campfireline", "campfirelines", "todolistgroup", "todolistgroups",
    "todolistorgroup", "uploadversions",
    "boost", "boosts",
    "subtask", "subtasks",
    "ping", "pings",
    "embed", "embeds",
    "hillchart", "hillcharts",
    "wormhole", "wormholes",
    "door", "doors",
  ];
  return simpleResources.includes(resource.toLowerCase());
}

function extractResourceType(operationId: string): string {
  if (RESOURCE_TYPE_OVERRIDES[operationId]) {
    return RESOURCE_TYPE_OVERRIDES[operationId];
  }
  for (const { prefix } of VERB_PATTERNS) {
    if (operationId.startsWith(prefix)) {
      const remainder = operationId.slice(prefix.length);
      if (!remainder) return "resource";
      const snakeCase = remainder
        .replace(/([A-Z])/g, "_$1")
        .toLowerCase()
        .replace(/^_/, "");
      return snakeCase.replace(/([^s])s$/, "$1");
    }
  }
  return "resource";
}

function convertPath(path: string): string {
  return path.replace(/^\/{accountId}/, "");
}

function isVoidResponse(responses: Record<string, Response> | undefined): boolean {
  if (!responses) return true;
  const successResponse = responses["200"] || responses["201"] || responses["204"];
  if (!successResponse) return true;
  return !successResponse.content?.["application/json"];
}

function parseOperation(
  path: string,
  method: string,
  operation: Operation,
): ParsedOperation {
  const httpMethod = method.toUpperCase() as "GET" | "POST" | "PUT" | "DELETE" | "PATCH";
  const operationId = operation.operationId;
  const methodName = extractMethodName(operationId);
  const description = operation.description || operation.summary || `${methodName} operation`;

  // Path parameters
  const pathParams: PathParam[] = (operation.parameters || [])
    .filter((p) => p.in === "path" && p.name !== "accountId")
    .map((p) => ({
      name: p.name,
      type: p.schema.type === "integer" ? "number" : "string",
      description: p.description,
    }));

  // Query parameters
  const queryParams: QueryParam[] = (operation.parameters || [])
    .filter((p) => p.in === "query")
    .map((p) => {
      const enumUnion = parsePipeEnum(p.description) || parsePipeEnum(p.schema.description);
      // Bracketed array wire names (e.g. `bucket_ids[]`) carry the `[]` only on
      // the wire key; the public identifier strips it. See Approach A.
      const wireName = p.name;
      const name = wireName.replace(/\[\]$/, "");
      return {
        name,
        wireName,
        type: enumUnion || schemaToTsType(p.schema),
        required: p.required || false,
        description: p.description,
        deprecated: p.deprecated || p.schema.deprecated || false,
        deprecationReason: p["x-deprecated-reason"] || p.schema["x-deprecated-reason"],
      };
    });

  // Request body
  let bodySchemaRef: string | undefined;
  let bodyProperties: BodyProperty[] = [];
  let bodyRequired = false;
  let bodyContentType: "json" | "octet-stream" | "multipart" | undefined;

  if (operation.requestBody?.content?.["application/json"]?.schema) {
    const schema = operation.requestBody.content["application/json"].schema;
    bodyRequired = operation.requestBody.required || false;
    bodyContentType = "json";
    if (schema.$ref) {
      bodySchemaRef = resolveRef(schema.$ref);
      const { properties, required } = getSchemaProperties(bodySchemaRef);
      bodyProperties = Object.entries(properties).map(([name, prop]) => {
        const enumUnion = parsePipeEnum(prop.description);
        // A bare `$ref` member (an open enum such as ProjectPurpose) carries no
        // description of its own; read it off the referenced schema, as the
        // Python generator does. A sibling description still wins.
        const description =
          prop.description ?? (prop.$ref ? globalSchemas[resolveRef(prop.$ref)]?.description : undefined);
        const clearableId = isClearableId(bodySchemaRef!, name, prop, required.includes(name));
        const type = enumUnion || schemaToTsType(prop, true); // forInterface=true to use full schema refs
        return {
          name,
          type: clearableId ? `${type} | ""` : type,
          required: required.includes(name),
          description,
          formatHint: getFormatHint(prop),
          schema: prop, // preserve original schema/$ref for example rendering
          clearableId,
        };
      });
    }
  } else if (operation.requestBody?.content?.["multipart/form-data"]?.schema) {
    bodyRequired = operation.requestBody.required || false;
    bodyContentType = "multipart";
  } else if (operation.requestBody?.content?.["application/octet-stream"]?.schema) {
    bodyRequired = operation.requestBody.required || false;
    bodyContentType = "octet-stream";
  }

  // Response
  let responseSchemaRef: string | undefined;
  let returnsArray = false;
  const successResponse = operation.responses?.["200"] || operation.responses?.["201"];
  if (successResponse?.content?.["application/json"]?.schema) {
    const schema = successResponse.content["application/json"].schema;
    if (schema.$ref) {
      responseSchemaRef = resolveRef(schema.$ref);
      // Check if the referenced schema is an array type
      const resolvedSchema = globalSchemas[responseSchemaRef];
      if (resolvedSchema?.type === "array") {
        returnsArray = true;
      }
    }
    if (schema.type === "array") {
      returnsArray = true;
    }
  }

  const returnsVoid = isVoidResponse(operation.responses);
  const isMutation = httpMethod !== "GET";
  const resourceType = extractResourceType(operationId);
  // Auto-pagination is the "link" style alone. The generated method follows
  // Link: rel="next" and flattens the whole walk into one array, which is right
  // when the only thing a page carries is more items.
  //
  // The "cursor" style (the event feed's PollEvents/PollInbox) is declared so
  // the catalogue and behavior model describe the operation honestly, and
  // deliberately generates no auto-pagination: each call returns ONE page
  // carrying its own opaque `position`, which is the durable checkpoint a
  // consumer persists after accepting that page. Flattening the walk would
  // swallow every intermediate position and leave a crashed consumer with
  // nothing to resume from.
  // Presence is tested explicitly rather than by truthiness, exactly as Swift
  // does. A truthy guard exempts a present-but-falsy trait — `false`, `0`, `""` —
  // from the refusal and reads it as unpaginated, which is the silent pass this
  // branch exists to close. The declared type says this is always an object or
  // absent, but the value comes from parsed JSON, so read it as unknown and
  // narrow: absent and a literal null are unpaginated; anything else is
  // declared, and a declared trait that is not an object has no style to accept.
  const paginationValue: unknown = operation["x-basecamp-pagination"];
  const paginationDeclared = paginationValue !== undefined && paginationValue !== null;
  const paginationTrait =
    typeof paginationValue === "object" && paginationValue !== null
      ? (paginationValue as { style?: unknown; key?: unknown })
      : undefined;
  const paginationStyle = typeof paginationTrait?.style === "string" ? paginationTrait.style : undefined;
  // Only "link" and "cursor" are implemented. Anything else — a typo, or the
  // "page" style the trait used to advertise — must fail loudly: read as "not
  // paginated" it would silently ship a method that never walks.
  if (paginationDeclared && paginationStyle !== "link" && paginationStyle !== "cursor") {
    throw new Error(
      `${operationId}: unsupported pagination style ${JSON.stringify(paginationStyle)} (expected "link" or "cursor")`
    );
  }
  const hasPagination = paginationStyle === "link";
  // The key belongs to the link walk alone. Type resolution unwraps an envelope
  // whenever it is set — `findUnderlyingEntitySchema` turns `{events: [...],
  // position}` into the item type — and several of those consumers never check
  // `hasPagination`. A cursor operation must be typed as its envelope, so the
  // key never reaches them rather than every consumer having to remember.
  const paginationKey =
    paginationStyle === "link" && typeof paginationTrait?.key === "string" ? paginationTrait.key : undefined;
  const multipartField = operation["x-basecamp-multipart"]?.field;
  const linkAction = parseLinkAction(operationId, operation);
  const explicitClears = parseExplicitClears(operationId, operation, bodyProperties);

  return {
    operationId,
    internal: operation["x-basecamp-visibility"] === "internal",
    methodName,
    httpMethod,
    path: convertPath(path),
    description,
    pathParams,
    queryParams,
    bodySchemaRef,
    bodyProperties,
    bodyRequired,
    bodyContentType,
    responseSchemaRef,
    returnsArray,
    returnsVoid,
    mayBeEmpty: "x-basecamp-empty-answer" in operation,
    isMutation,
    resourceType,
    hasPagination,
    paginationKey,
    multipartField,
    linkAction,
    explicitClears,
    serviceName: "", // filled in by groupOperations
  };
}

/** The clear each member type spells (SPEC section 18: never null). */
const CLEAR_LITERALS: Record<string, string> = { string: '""', array: "[]", boolean: "false" };

/**
 * Reads `explicitClears` / `explicitClearDefaults` from
 * `x-basecamp-write-semantics`: the members a replace sends cleared when the
 * caller leaves them unset, so the replace still clears them on a server that
 * keeps what a body omits. Every listed member must be an optional member
 * of the JSON body whose schema type spells a clear;
 * anything else stops the run, naming the field, rather than emitting a fill
 * that sends the wrong value or none.
 */
function parseExplicitClears(
  operationId: string,
  operation: Operation,
  bodyProperties: BodyProperty[],
): ExplicitClear[] {
  const value: unknown = operation["x-basecamp-write-semantics"];
  if (value === undefined || value === null) return [];
  if (typeof value !== "object" || Array.isArray(value)) {
    throw new Error(`${operationId}: malformed x-basecamp-write-semantics ${JSON.stringify(value)}`);
  }
  const ws = value as { explicitClears?: unknown; explicitClearDefaults?: unknown };
  if (ws.explicitClears === undefined && ws.explicitClearDefaults === undefined) return [];
  const names = ws.explicitClears ?? [];
  if (!Array.isArray(names) || !names.every((n): n is string => typeof n === "string")) {
    throw new Error(`${operationId}: malformed explicitClears ${JSON.stringify(ws.explicitClears)}`);
  }
  const defaults = ws.explicitClearDefaults ?? {};
  if (
    typeof defaults !== "object" || defaults === null || Array.isArray(defaults) ||
    !Object.values(defaults).every((v) => typeof v === "string")
  ) {
    throw new Error(`${operationId}: malformed explicitClearDefaults ${JSON.stringify(ws.explicitClearDefaults)}`);
  }
  const member = (name: string) => bodyProperties.find((p) => p.name === name);

  const clears = names.map((name): ExplicitClear => {
    const prop = member(name);
    if (!prop) throw new Error(`${operationId}.${name}: explicitClears names a member the request body does not have`);
    if (prop.required) throw new Error(`${operationId}.${name}: explicitClears names a required member`);
    const type = prop.schema?.type;
    const clear = type === undefined ? undefined : CLEAR_LITERALS[type];
    if (clear === undefined) {
      throw new Error(`${operationId}.${name}: explicitClears has no clear spelling for type ${type ?? prop.schema?.$ref ?? "unknown"}`);
    }
    return { name, clear };
  });
  for (const [name, source] of Object.entries(defaults as Record<string, string>)) {
    const clear = clears.find((c) => c.name === name);
    if (!clear) throw new Error(`${operationId}.${name}: explicitClearDefaults key is not in explicitClears`);
    if (source === name || !member(source)) {
      throw new Error(`${operationId}.${name}: explicitClearDefaults source ${source} is not another member of the request body`);
    }
    clear.defaultFrom = source;
  }
  return clears;
}

/**
 * Reads `x-basecamp-link-action` (SPEC section 24). Presence is tested
 * explicitly, as for pagination: a present-but-malformed trait stops the run
 * rather than reading as "no link sibling".
 */
function parseLinkAction(operationId: string, operation: Operation): { kind: string; pathSuffix: string } | undefined {
  const value: unknown = operation["x-basecamp-link-action"];
  if (value === undefined || value === null) return undefined;
  const trait = typeof value === "object" ? (value as { kind?: unknown; pathSuffix?: unknown }) : {};
  if (typeof trait.kind !== "string" || !/^[A-Z][A-Za-z0-9]*$/.test(trait.kind) ||
      typeof trait.pathSuffix !== "string" || trait.pathSuffix === "") {
    throw new Error(`${operationId}: malformed x-basecamp-link-action ${JSON.stringify(value)}`);
  }
  return { kind: trait.kind, pathSuffix: trait.pathSuffix };
}

const EMITTABLE_VERBS = generatedVerbs();

// =============================================================================
// Internal operations (SPEC.md section 5, "Internal Operations")
// =============================================================================

/** The one service internal operations generate into, and the only thing in it. */
const INTERNAL_SERVICE = "Internal";

/** Said on every internal method and on the Internal service itself. */
const INTERNAL_NOTICE =
  "Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.";

/**
 * Fail closed on visibility. An operation marked x-basecamp-visibility:
 * internal must land in the Internal service and nothing else may, so a marked
 * operation can never surface on a public service and an unmarked one never
 * hides among the internal ones. Any value but "internal" is refused rather
 * than read as public: a typo must not publish an operation.
 */
function assertVisibility(operation: Operation, serviceName: string): void {
  const id = String(operation.operationId);
  const visibility = operation["x-basecamp-visibility"];
  if (visibility !== undefined && visibility !== "internal") {
    throw new Error(
      `${id}: x-basecamp-visibility must be "internal" or absent, got ${JSON.stringify(visibility)}`,
    );
  }
  const internal = visibility === "internal";
  if (internal && serviceName !== INTERNAL_SERVICE) {
    throw new Error(
      `${id} is marked x-basecamp-visibility: internal but would generate into the public ${serviceName} service; ` +
        `internal operations belong to the ${INTERNAL_SERVICE} service (tag them ${INTERNAL_SERVICE})`,
    );
  }
  if (!internal && serviceName === INTERNAL_SERVICE) {
    throw new Error(
      `${id} would generate into the ${INTERNAL_SERVICE} service but is not marked x-basecamp-visibility: internal`,
    );
  }
}

function groupOperations(spec: OpenAPISpec): Map<string, ServiceDefinition> {
  const services = new Map<string, ServiceDefinition>();

  // Discovery is total (operationsOf reads a path item by excluding its closed
  // set of non-operation fields). EMITTABLE_VERBS bounds what this generator
  // can RENDER and comes from the one declaration every SDK generator reads;
  // an operation on any other verb stops the run by name rather than
  // disappearing from the client, which is the failure basecamp-sdk#925 closed.
  for (const [path, pathItem] of Object.entries(spec.paths)) {
    for (const [method, operation] of operationsOf<Operation>(path, pathItem, EMITTABLE_VERBS)) {
      const tag = operation.tags?.[0] || "Untagged";
      const parsed = parseOperation(path, method, operation);

      // Determine service: a split tag routes the operation to the first
      // sub-service that names it, and anything unlisted falls to the tag's
      // own service.
      const split = SERVICE_SPLITS[tag];
      const splitService = split
        ? Object.entries(split).find(([, opIds]) => opIds.includes(operation.operationId))?.[0]
        : undefined;
      const serviceName = splitService ?? (TAG_TO_SERVICE[tag] || tag.replace(/\s+/g, ""));
      assertVisibility(operation, serviceName);

      if (!services.has(serviceName)) {
        services.set(serviceName, {
          name: serviceName,
          className: `${serviceName}Service`,
          description: `Service for ${serviceName} operations`,
          operations: [],
          types: new Map(),
        });
      }

      const service = services.get(serviceName)!;
      parsed.serviceName = serviceName;
      service.operations.push(parsed);

      // Collect types used by this service
      if (parsed.responseSchemaRef) {
        const entityName = getEntityTypeName(parsed.responseSchemaRef);
        if (entityName) {
          service.types.set(entityName, {
            name: entityName,
            schemaRef: parsed.responseSchemaRef,
            isArray: parsed.returnsArray,
          });
        }
      }
    }
  }

  return services;
}

function getEntityTypeName(schemaRef: string, paginationKey?: string): string | null {
  // Direct entity reference - check if schema is in TYPE_ALIASES
  if (TYPE_ALIASES[schemaRef]) {
    return TYPE_ALIASES[schemaRef][0];
  }

  // For ResponseContent types, resolve to the underlying entity schema
  const entitySchema = findUnderlyingEntitySchema(schemaRef, paginationKey);
  if (entitySchema && TYPE_ALIASES[entitySchema]) {
    return TYPE_ALIASES[entitySchema][0];
  }

  return null;
}

// =============================================================================
// Code Generation
// =============================================================================

function generateService(service: ServiceDefinition): string {
  const lines: string[] = [];
  const serviceName = service.name;

  // File header
  lines.push(`/**`);
  lines.push(` * ${serviceName} service for the Basecamp API.`);
  lines.push(` *`);
  lines.push(` * @generated from OpenAPI spec - do not edit directly`);
  lines.push(` */`);
  lines.push(``);
  lines.push(`import { BaseService } from "../../services/base.js";`);
  lines.push(`import type { components } from "../schema.js";`);
  lines.push(`import type { RequestOptions } from "../../request-options.js";`);
  // The octet-stream uploads also take a caller-built RequestBody (SPEC §13 "Bodies").
  if (service.operations.some((op) => op.bodyContentType === "octet-stream")) {
    lines.push(`import type { RequestBody } from "../../executor.js";`);
  }

  // Import ListResult and PaginationOptions if any operation uses pagination
  const needsPagination = service.operations.some((op) =>
    (op.hasPagination && op.returnsArray) || (op.hasPagination && !op.returnsArray && op.paginationKey)
  );
  if (needsPagination) {
    lines.push(`import { ListResult } from "../../pagination.js";`);
    lines.push(`import type { PaginationOptions } from "../../pagination.js";`);
  }

  // Page siblings (SPEC section 8, "Single-Page Reads"). Refused before any
  // output when a sibling name collides with another method of the service.
  assertNoPageSiblingCollisions(service);
  if (service.operations.some(hasPageSibling)) {
    lines.push(`import type { Page, PageReadOptions } from "../../pagination.js";`);
  }

  // Import Errors if any operation has validation
  const needsValidation = service.operations.some((op) =>
    op.bodyProperties.some((p) => {
      if (!p.required) return p.formatHint === "YYYY-MM-DD";
      const baseType = p.type.replace(/\s*\|.*/g, "").replace(/"/g, "").trim();
      return baseType !== "boolean" && baseType !== "number";
    })
  );
  if (needsValidation) {
    lines.push(`import { Errors } from "../../errors.js";`);
  }
  const needsCalendarDate = service.operations.some((op) =>
    op.bodyProperties.some((p) => p.formatHint === "YYYY-MM-DD")
  );
  if (needsCalendarDate) {
    lines.push(`import { isCalendarDate } from "../../calendar-date.js";`);
  }

  // Link value types for the link siblings (SPEC section 24).
  const linkKinds = [...new Set(service.operations.flatMap((op) => (op.linkAction ? [op.linkAction.kind] : [])))]
    .sort(byCodeUnit);
  if (linkKinds.length > 0) {
    lines.push(`import type { ${linkKinds.map((k) => `${k}Link`).join(", ")} } from "../links.js";`);
  }

  lines.push(``);

  // Type exports
  lines.push(`// =============================================================================`);
  lines.push(`// Types`);
  lines.push(`// =============================================================================`);
  lines.push(``);

  // Collect all unique types needed
  const typeExports = collectTypeExports(service);
  for (const typeExport of typeExports) {
    lines.push(typeExport);
  }

  // Request/Options interfaces
  const requestInterfaces = generateRequestInterfaces(service);
  if (requestInterfaces.length > 0) {
    lines.push(``);
    lines.push(...requestInterfaces);
  }

  // Service class
  lines.push(``);
  lines.push(`// =============================================================================`);
  lines.push(`// Service`);
  lines.push(`// =============================================================================`);
  lines.push(``);
  lines.push(`/**`);
  lines.push(` * Service for ${serviceName} operations.`);
  if (serviceName === INTERNAL_SERVICE) {
    lines.push(` *`);
    lines.push(` * ${INTERNAL_NOTICE}`);
  }
  lines.push(` */`);
  lines.push(`export class ${service.className} extends BaseService {`);

  const siblingNames = linkSiblingNames(service);
  const partialNames = partialSiblingNames(service);
  for (const op of service.operations) {
    lines.push(``);
    lines.push(...generateMethod(op, serviceName));
    const partial = partialNames.get(op.operationId);
    if (partial) {
      lines.push(``);
      lines.push(...generatePartialSibling(op, serviceName, partial));
    }
    if (hasPageSibling(op)) {
      lines.push(``);
      lines.push(...generatePageSiblingMethod(op, serviceName));
    }
    const sibling = siblingNames.get(op.operationId);
    if (sibling) {
      lines.push(``);
      lines.push(...generateLinkSibling(op, serviceName, sibling));
    }
  }

  lines.push(`}`);

  // A deprecated alias named like another export of this file (a request or
  // options interface, the service class) is a duplicate identifier.
  const exported = new Map<string, number>();
  for (const line of lines) {
    const m = /^export (?:type|interface|class) (\w+)/.exec(line);
    if (m) exported.set(m[1], (exported.get(m[1]) ?? 0) + 1);
  }
  for (const [name, count] of exported) {
    if (count > 1 && emittedAliases.has(name)) {
      const target = resolveRef(globalSchemas[name].$ref!);
      throw new Error(`deprecated alias ${name} -> ${target}: ${name} collides with an existing type in the ${serviceName} service`);
    }
  }

  return lines.join("\n");
}

function collectTypeExports(service: ServiceDefinition): string[] {
  const exports: string[] = [];
  const added = new Set<string>();

  // Collect response types
  for (const op of service.operations) {
    if (op.responseSchemaRef && !op.returnsVoid) {
      // Find the underlying entity schema (e.g., "Todo" from "GetTodoResponseContent")
      const entitySchema = findUnderlyingEntitySchema(op.responseSchemaRef, op.paginationKey);
      if (entitySchema && TYPE_ALIASES[entitySchema]) {
        const [typeName] = TYPE_ALIASES[entitySchema];
        if (!added.has(typeName)) {
          exports.push(`/** ${typeName} entity from the Basecamp API. */`);
          exports.push(`export type ${typeName} = components["schemas"]["${entitySchema}"];`);
          added.add(typeName);
          for (const [aliasName, reason] of deprecatedAliasesOf(entitySchema)) {
            if (added.has(aliasName)) {
              throw new Error(`deprecated alias ${aliasName} -> ${entitySchema}: ${aliasName} collides with an existing type in the ${service.name} service`);
            }
            exports.push(`/** @deprecated ${jsdocText(reason)} */`);
            exports.push(`export type ${aliasName} = ${typeName};`);
            added.add(aliasName);
            emittedAliases.add(aliasName);
          }
        }
      }

      // For wrapped pagination, also export other entity types referenced in wrapper fields
      if (op.paginationKey && op.hasPagination && !op.returnsArray) {
        const schema = globalSchemas[op.responseSchemaRef];
        if (schema?.type === "object" && schema.properties) {
          for (const [propName, propSchema] of Object.entries(schema.properties)) {
            if (propName === op.paginationKey) continue;
            if (propSchema.$ref) {
              const refName = resolveRef(propSchema.$ref);
              if (TYPE_ALIASES[refName]) {
                const [typeName] = TYPE_ALIASES[refName];
                if (!added.has(typeName)) {
                  exports.push(`/** ${typeName} entity from the Basecamp API. */`);
                  exports.push(`export type ${typeName} = components["schemas"]["${refName}"];`);
                  added.add(typeName);
                }
              }
            }
          }
        }
      }
    }
  }

  return exports;
}

function findUnderlyingEntitySchema(responseSchemaRef: string, paginationKey?: string): string | null {
  // ResponseContent types often alias entity types
  const schema = globalSchemas[responseSchemaRef];
  if (!schema) return null;

  // Check if it's a direct $ref to a known entity
  if (schema.$ref) {
    const refName = resolveRef(schema.$ref);
    // Only return if it's a known entity type
    if (TYPE_ALIASES[refName]) {
      return refName;
    }
  }

  // If it's an array, get item type (only if it's a known entity)
  if (schema.type === "array" && schema.items?.$ref) {
    const refName = resolveRef(schema.items.$ref);
    if (TYPE_ALIASES[refName]) {
      return refName;
    }
  }

  // If it's an object with a pagination key, resolve the entity type from properties[key].items.$ref
  if (paginationKey && schema.type === "object" && schema.properties?.[paginationKey]) {
    const keyProp = schema.properties[paginationKey];
    if (keyProp.type === "array" && keyProp.items?.$ref) {
      const refName = resolveRef(keyProp.items.$ref);
      if (TYPE_ALIASES[refName]) {
        return refName;
      }
    }
  }

  // Don't fall back to response schema - it may not be a true entity type
  return null;
}

function generateRequestInterfaces(service: ServiceDefinition): string[] {
  const lines: string[] = [];
  const generated = new Set<string>();

  for (const op of service.operations) {
    // Generate request interfaces for create/update operations
    if (op.bodySchemaRef && op.bodyProperties.length > 0) {
      const interfaceName = `${capitalize(op.methodName)}${capitalize(singularize(service.name))}Request`;
      if (generated.has(interfaceName)) continue;
      generated.add(interfaceName);

      lines.push(`/**`);
      lines.push(` * Request parameters for ${op.methodName}.`);
      lines.push(` */`);
      lines.push(`export interface ${interfaceName} {`);

      for (const prop of op.bodyProperties) {
        const optional = prop.required ? "" : "?";
        const isPipeEnum = parsePipeEnum(prop.description) !== null;
        // Use human-readable name when description is a pipe enum (type already shows the values)
        const desc = isPipeEnum ? capitalize(toHumanReadable(prop.name)) : (prop.description || PROPERTY_HINTS[prop.name] || capitalize(toHumanReadable(prop.name)));
        const format = prop.formatHint ? ` (${prop.formatHint})` : "";
        const clear = prop.clearableId ? `. Unset leaves it unchanged, an id sets it, and "" removes it.` : "";
        lines.push(`  /** ${clear ? desc.replace(/\.$/, "") : desc}${format}${clear} */`);
        lines.push(`  ${toCamelCase(prop.name)}${optional}: ${mapPropertyType(prop.type)};`);
      }

      lines.push(`}`);
      lines.push(``);
    }

    // Generate options interfaces for query params (or pagination-only ops)
    const optionalQueryParams = op.queryParams.filter((q) => !q.required);
    const isWrappedPaginated = op.hasPagination && !op.returnsArray && !!op.paginationKey;
    const needsOptionsInterface = optionalQueryParams.length > 0 || (op.hasPagination && op.returnsArray) || isWrappedPaginated;
    if (needsOptionsInterface) {
      const interfaceName = `${capitalize(op.methodName)}${capitalize(singularize(service.name))}Options`;
      if (generated.has(interfaceName)) continue;
      generated.add(interfaceName);

      // Extend PaginationOptions for paginated operations
      const extendsClause = (op.hasPagination && op.returnsArray) || isWrappedPaginated ? " extends PaginationOptions" : "";

      lines.push(`/**`);
      lines.push(` * Options for ${op.methodName}.`);
      lines.push(` */`);
      lines.push(`export interface ${interfaceName}${extendsClause} {`);

      for (const param of optionalQueryParams) {
        const isPipeEnum = parsePipeEnum(param.description) !== null;
        // Use human-readable name when description is a pipe enum (type already shows the values)
        const desc = isPipeEnum ? `Filter by ${toHumanReadable(param.name)}` : (param.description || PROPERTY_HINTS[param.name] || capitalize(toHumanReadable(param.name)));
        // Special-case: bucket param is a CSV array of project IDs
        if (param.name === "bucket" && param.type === "string") {
          lines.push(`  /** Project IDs to filter by */`);
          lines.push(`  ${toCamelCase(param.name)}?: number[];`);
        } else if (param.deprecated) {
          // @deprecated is an editor/static-analysis signal (IDE strikethrough +
          // suggestion diagnostic), not a tsc compile warning. See #406.
          lines.push(`  /**`);
          lines.push(`   * ${desc}`);
          lines.push(`   * @deprecated ${jsdocText(param.deprecationReason || "deprecated")}`);
          lines.push(`   */`);
          lines.push(`  ${toCamelCase(param.name)}?: ${param.type};`);
        } else {
          lines.push(`  /** ${desc} */`);
          lines.push(`  ${toCamelCase(param.name)}?: ${param.type};`);
        }
      }

      lines.push(`}`);
      lines.push(``);
    }

    // The page sibling's options: the walk's, less the item cap a page read
    // does not take, plus the continuation (SPEC section 8, "Single-Page Reads").
    if (hasPageSibling(op)) {
      const walkOptions = `${capitalize(op.methodName)}${capitalize(singularize(service.name))}Options`;
      const interfaceName = `${capitalize(pageSiblingName(op))}${capitalize(singularize(service.name))}Options`;
      if (!generated.has(interfaceName)) {
        generated.add(interfaceName);
        lines.push(`/**`);
        lines.push(` * Options for ${pageSiblingName(op)}: those of ${op.methodName} without \`maxItems\`, plus`);
        lines.push(` * the continuation from an earlier page.`);
        lines.push(` */`);
        // A walk-required query parameter is an optional field here: a
        // continuation carries the query (SPEC section 8, steps 1 and 2d), so
        // it is needed only for the first page.
        const required = op.queryParams.filter((q) => q.required);
        if (required.length === 0) {
          lines.push(`export interface ${interfaceName} extends Omit<${walkOptions}, "maxItems">, PageReadOptions {}`);
        } else {
          lines.push(`export interface ${interfaceName} extends Omit<${walkOptions}, "maxItems">, PageReadOptions {`);
          for (const q of required) {
            lines.push(`  /** ${q.description ? `${q.description} ` : ""}Required unless a continuation is given: it carries the query. */`);
            lines.push(`  ${toCamelCase(q.name)}?: ${q.type};`);
          }
          lines.push(`}`);
        }
        lines.push(``);
      }
    }
  }

  return lines;
}

function mapPropertyType(type: string): string {
  // Map schema types to cleaner TypeScript types
  switch (type) {
    case "Array":
      return "number[]"; // Usually IDs
    default:
      return type;
  }
}

function generateMethod(op: ParsedOperation, serviceName: string): string[] {
  const lines: string[] = [];
  const resourceName = singularize(serviceName);

  // Build param string and types
  const { paramString, hasOptions, hasRequest } = buildMethodSignature(op, resourceName);

  // Return type
  const returnType = buildReturnType(op, serviceName);

  // JSDoc
  lines.push(`  /**`);
  lines.push(`   * ${enrichDescription(op.description.split("\n")[0])}`);
  if (op.internal) {
    lines.push(`   *`);
    lines.push(`   * ${INTERNAL_NOTICE}`);
  }

  // @param tags
  for (const p of op.pathParams) {
    const paramDesc = p.description || `The ${toHumanReadable(p.name)}`;
    lines.push(`   * @param ${p.name} - ${paramDesc}`);
  }
  if (hasRequest) {
    const reqVerb = op.methodName.startsWith("create") || op.methodName === "create" ? "creation" :
      op.methodName.startsWith("update") || op.methodName === "update" ? "update" : "request";
    lines.push(`   * @param req - ${capitalize(op.resourceType)} ${reqVerb} parameters`);
  }
  if (op.bodyContentType === "octet-stream") {
    lines.push(`   * @param data - Binary file data to upload: bytes, a string, or a RequestBody (a Blob or a stream factory, with optional length and onProgress)`);
    lines.push(`   * @param contentType - MIME type of the file (e.g., "image/png", "application/pdf")`);
  }
  if (op.bodyContentType === "multipart") {
    lines.push(`   * @param file - File or Blob to upload`);
    lines.push(`   * @param filename - Display name for the uploaded file`);
  }
  // Required query params
  const requiredQueryParams = op.queryParams.filter((q) => q.required);
  for (const q of requiredQueryParams) {
    const desc = q.description || toHumanReadable(q.name);
    lines.push(`   * @param ${toCamelCase(q.name)} - ${desc}`);
  }
  if (hasOptions) {
    lines.push(`   * @param options - Optional query parameters`);
  }
  lines.push(`   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)`);

  // @returns
  if (op.returnsVoid) {
    lines.push(`   * @returns void`);
  } else if (op.returnsArray && op.hasPagination) {
    const entityType = getEntityTypeName(op.responseSchemaRef || "");
    lines.push(`   * @returns ${entityType ? `Every ${entityType}` : "All results"} across all pages, with .meta.totalCount`);
  } else if (op.hasPagination && !op.returnsArray && op.paginationKey) {
    const entityType = getEntityTypeName(op.responseSchemaRef || "", op.paginationKey);
    lines.push(`   * @returns Wrapper with ${op.paginationKey} as ListResult<${entityType || "unknown"}> across all pages`);
  } else if (op.returnsArray) {
    const entityType = getEntityTypeName(op.responseSchemaRef || "");
    lines.push(`   * @returns Array of ${entityType || "results"}`);
  } else {
    const entityType = getEntityTypeName(op.responseSchemaRef || "");
    lines.push(`   * @returns The ${entityType || op.resourceType}${op.mayBeEmpty ? ", or undefined when there is none" : ""}`);
  }

  // @throws — specific to operation type
  if (op.methodName === "get" || op.methodName.startsWith("get")) {
    lines.push(`   * @throws {BasecampError} If the resource is not found`);
  } else if (op.isMutation) {
    if (op.methodName === "create" || op.methodName.startsWith("create")) {
      lines.push(`   * @throws {BasecampError} If required fields are missing or invalid`);
    } else if (op.methodName === "update" || op.methodName.startsWith("update")) {
      lines.push(`   * @throws {BasecampError} If the resource is not found or fields are invalid`);
    } else {
      lines.push(`   * @throws {BasecampError} If the request fails`);
    }
  }

  // @example on ALL methods
  lines.push(`   *`);
  lines.push(`   * @example`);
  lines.push(`   * \`\`\`ts`);
  const exampleArgs = generateExampleArgs(op, hasRequest);
  const clientCall = `client.${camelCase(serviceName)}.${op.methodName}`;
  if (op.returnsVoid) {
    lines.push(`   * await ${clientCall}(${exampleArgs});`);
  } else {
    lines.push(`   * const result = await ${clientCall}(${exampleArgs});`);
  }
  // For list methods with options, show a second example with options
  if (hasOptions && (op.methodName === "list" || op.methodName.startsWith("list"))) {
    const optionalQueryParams = op.queryParams.filter((q) => !q.required);
    if (optionalQueryParams.length > 0) {
      const firstParam = optionalQueryParams[0];
      // Use correct example value for special-cased bucket param
      const exampleValue = (firstParam.name === "bucket" && firstParam.type === "string")
        ? "[123]"
        : generateExampleValue(firstParam.name, firstParam.type);
      const optionField = toCamelCase(firstParam.name);
      const pathArgs = op.pathParams.map((p) => p.type === "number" ? "123" : '"example"');
      const requiredQueryArgs = op.queryParams.filter((q) => q.required).map((q) =>
        q.type === "number" ? "123" : `"${q.name}"`
      );
      const allPrecedingArgs = [...pathArgs, ...requiredQueryArgs];
      lines.push(`   *`);
      lines.push(`   * // With options`);
      lines.push(`   * const filtered = await ${clientCall}(${[...allPrecedingArgs, `{ ${optionField}: ${exampleValue} }`].join(", ")});`);
    }
  }
  lines.push(`   * \`\`\``);

  lines.push(`   */`);

  // Method signature
  lines.push(`  async ${op.methodName}(${paramString}): Promise<${returnType}${op.mayBeEmpty ? " | undefined" : ""}> {`);

  // Client-side validation for required body fields (defense-in-depth for JS consumers)
  lines.push(...buildBodyValidationLines(op, hasRequest));
  lines.push(...buildExplicitClearLines(op));

  // Method body — use requestPaginated for paginated array responses
  const isPaginated = op.hasPagination && op.returnsArray;
  const isWrappedPaginated = op.hasPagination && !op.returnsArray && !!op.paginationKey;
  const projectParam = op.pathParams.find((p) => p.name === "projectId" || p.name === "bucketId");
  const resourceParam = op.pathParams.findLast((p) => p.name !== "projectId" && p.name !== "bucketId" && (p.name.endsWith("Id") || p.name === "id"));

  // Multipart uploads use requestMultipartUpload — completely different call path
  if (op.bodyContentType === "multipart") {
    const fieldName = op.multipartField || "file";
    const urlPath = op.path.replace(/\{(\w+)\}/g, (_, name: string) => `\${${toCamelCase(name)}}`);
    lines.push(`    const url = \`\${this.baseUrl}\` +`);
    lines.push(`      \`${urlPath}\`;`);
    lines.push(`    return this.requestMultipartUpload(`);
    lines.push(`      {`);
    lines.push(`        service: "${serviceName}",`);
    lines.push(`        operation: "${op.operationId}",`);
    lines.push(`        resourceType: "${op.resourceType}",`);
    lines.push(`        isMutation: true,`);
    if (projectParam) {
      lines.push(projectParam.name === "projectId" ? `        projectId,` : `        projectId: ${projectParam.name},`);
    }
    if (resourceParam) {
      lines.push(`        resourceId: ${resourceParam.name},`);
    }
    lines.push(`      },`);
    lines.push(`      url,`);
    lines.push(`      "${op.httpMethod.toUpperCase()}",`);
    lines.push(`      file,`);
    lines.push(`      "${fieldName}",`);
    lines.push(`      filename,`);
    lines.push(op.queryParams.length > 0 ? `      ${buildQueryObject(op)},` : `      undefined,`);
    lines.push(`      requestOptions,`);
    lines.push(`    );`);
    lines.push(`  }`);
    lines.push(``);
    return lines;
  }

  const wrappedReturnType = isWrappedPaginated ? buildReturnType(op, serviceName) : null;
  // Value-returning calls name the declared model as the type argument: the
  // response is checked against openapi-fetch's view of it, and the method
  // returns the model itself, branded link members included (see
  // ResponseView in services/base.ts).
  const declaredType = returnType === "unknown" || returnType === "unknown[]" ? "" : `<${returnType}>`;
  const elementType = buildPaginationElementType(op);
  const declaredElement = elementType === "unknown" ? "" : `<${elementType}>`;
  if (op.returnsVoid) {
    lines.push(`    await this.request(`);
  } else if (isPaginated) {
    lines.push(`    return this.requestPaginated${declaredElement}(`);
  } else if (isWrappedPaginated) {
    lines.push(`    return this.requestPaginatedWrapped<"${op.paginationKey}", ${elementType}>(`);
  } else {
    lines.push(`    const response = await this.request${declaredType}(`);
  }

  lines.push(...emitOperationCall(op, serviceName));
  // A `page` reaches the walk only where the operation sends one. Elsewhere it
  // would stop the walk after a first page it never asked for (SPEC §8: a page
  // the caller passes is what pins one), so only the item cap goes through.
  const paginationArg = op.queryParams.some((q) => q.name === "page")
    ? "options"
    : "{ maxItems: options?.maxItems }";
  if (isPaginated) {
    // Pass pagination options and request options as args 3 and 4 to requestPaginated
    lines.push(`      , ${paginationArg}, requestOptions`);
  } else if (isWrappedPaginated) {
    // Pass key, pagination options and request options as args 3-5 to requestPaginatedWrapped
    lines.push(`      , "${op.paginationKey}", ${paginationArg}, requestOptions`);
  } else {
    lines.push(`      , requestOptions`);
  }
  if (isWrappedPaginated && wrappedReturnType) {
    lines.push(`    ) as unknown as ${wrappedReturnType};`);
  } else {
    lines.push(`    );`);
  }

  if (!op.returnsVoid && !isPaginated && !isWrappedPaginated) {
    if (op.returnsArray) {
      lines.push(`    return response ?? [];`);
    } else {
      lines.push(`    return response;`);
    }
  }

  lines.push(`  }`);

  return lines;
}

/**
 * The two arguments every generated read hands the base-class runner: the
 * OperationInfo and the first-request closure. The walking method and its page
 * sibling both emit exactly this, so the page sibling's first request is the
 * walk's first request (SPEC section 8, "Single-Page Reads": one code path).
 */
function emitOperationCall(op: ParsedOperation, serviceName: string, bodyCast?: string): string[] {
  const lines: string[] = [];
  const projectParam = op.pathParams.find((p) => p.name === "projectId" || p.name === "bucketId");
  const resourceParam = op.pathParams.findLast((p) => p.name !== "projectId" && p.name !== "bucketId" && (p.name.endsWith("Id") || p.name === "id"));

  lines.push(`      {`);
  lines.push(`        service: "${serviceName}",`);
  lines.push(`        operation: "${op.operationId}",`);
  lines.push(`        resourceType: "${op.resourceType}",`);
  lines.push(`        isMutation: ${op.isMutation},`);

  if (projectParam) {
    lines.push(projectParam.name === "projectId" ? `        projectId,` : `        projectId: ${projectParam.name},`);
  }

  if (resourceParam) {
    lines.push(`        resourceId: ${resourceParam.name},`);
  }

  lines.push(`      },`);
  lines.push(`      (init) =>`);
  lines.push(`        this.client.${op.httpMethod}("${op.path}", {`);
  // A raw body goes through the base's rawBody, which passes bytes and strings
  // as they are and binds a caller-built RequestBody to the request it rides.
  lines.push(op.bodyContentType === "octet-stream" ? `          ...this.rawBody(init, data),` : `          ...init,`);
  // A path key's literal query (UngroupTodolistGroup's `?ungroup=true`) and the
  // serialized parameters are joined into one query by the client's
  // literalQueryMiddleware (src/literal-query.ts), for raw calls too.

  // Params object
  const pathParamNames = op.pathParams.map((p) => p.name);
  const hasPathParams = pathParamNames.length > 0;
  const hasQueryParams = op.queryParams.length > 0;
  const isOctetStream = op.bodyContentType === "octet-stream";
  if (hasPathParams || hasQueryParams || isOctetStream) {
    lines.push(`          params: {`);

    if (hasPathParams) {
      lines.push(`            path: { ${pathParamNames.join(", ")} },`);
    }

    if (hasQueryParams) {
      lines.push(`            query: ${buildQueryObject(op)},`);
    }

    if (isOctetStream) {
      lines.push(`            // eslint-disable-next-line @typescript-eslint/no-explicit-any`);
      lines.push(`            header: { "Content-Type": contentType } as any,`);
    }

    lines.push(`          },`);
  }

  // Body
  if (op.bodySchemaRef && op.bodyContentType === "json") {
    // Convert camelCase request to snake_case API body
    lines.push(`          body: ${buildBodyMapping(op)}${bodyCast ? ` as ${bodyCast}` : ""},`);
  }

  lines.push(`        })`);

  return lines;
}

/**
 * Whether an operation gets a page sibling (SPEC section 8, "Single-Page
 * Reads"): every link-paginated operation, bare-array or wrapped. A
 * link-paginated operation that is neither has no shape a page could take, and
 * is refused rather than silently left without one.
 */
function hasPageSibling(op: ParsedOperation): boolean {
  if (!op.hasPagination) return false;
  if (op.returnsArray || op.paginationKey) return true;
  throw new Error(
    `${op.operationId}: link-paginated operation returns neither an array nor a keyed wrapper, so no page sibling can be generated`,
  );
}

/** The page sibling's method name: the walking method's, with "Page" appended. */
function pageSiblingName(op: ParsedOperation): string {
  return `${op.methodName}Page`;
}

/**
 * Refuses a service whose page sibling names collide with any other method of
 * that service — a walking method, another operation's method, or another
 * sibling. A collision would otherwise emit a duplicate class member, or
 * silently shadow one in a subclass.
 */
function assertNoPageSiblingCollisions(service: ServiceDefinition): void {
  const owners = new Map<string, string>();
  for (const op of service.operations) {
    owners.set(op.methodName, op.operationId);
  }
  for (const op of service.operations) {
    if (!hasPageSibling(op)) continue;
    const name = pageSiblingName(op);
    const owner = owners.get(name);
    if (owner !== undefined) {
      throw new Error(
        `${op.operationId}: page sibling ${name} collides with ${owner === op.operationId ? "itself" : `the method of ${owner}`} in the ${service.name} service`,
      );
    }
    owners.set(name, `${op.operationId} (page sibling)`);
  }
}

/**
 * The page sibling of a link-paginated operation: the walking method's
 * parameters, its options less `maxItems` plus a `continuation`, one request,
 * and a Page (or, wrapped, the walk's wrapper with a Page member).
 */
function generatePageSiblingMethod(op: ParsedOperation, serviceName: string): string[] {
  const lines: string[] = [];
  // Walk-required query parameters move into the options (see the page
  // options interface): a continuation carries the query.
  const requiredQuery = op.queryParams.filter((q) => q.required);
  const siblingOp: ParsedOperation = {
    ...op,
    methodName: pageSiblingName(op),
    queryParams: op.queryParams.map((q) => ({ ...q, required: false })),
  };
  // The walking method's parameters, requestOptions last among them (SPEC
  // section 13): a page read carries the call's options as the walk does.
  const { paramString } = buildMethodSignature(siblingOp, singularize(serviceName));
  const returnType = buildReturnType(op, serviceName, "Page");
  const isWrapped = !op.returnsArray;
  const elementType = buildPaginationElementType(op);

  lines.push(`  /**`);
  lines.push(`   * ${enrichDescription(op.description.split("\n")[0])} — one page.`);
  lines.push(`   *`);
  lines.push(`   * The single-page read of {@link ${op.methodName}}: exactly one request, no`);
  lines.push(`   * Link following. Pass the returned \`${isWrapped ? `${op.paginationKey}.next` : "next"}\` back as`);
  lines.push(`   * \`options.continuation\` to read the page after it.`);
  lines.push(`   *`);
  lines.push(`   * A non-empty continuation wins: this call's filters${op.queryParams.some((q) => q.name === "page") ? " and \`page\`" : ""} are`);
  lines.push(`   * ignored, and the continuation's own query is used. An absent or empty`);
  lines.push(`   * continuation reads the first page.`);
  for (const p of op.pathParams) {
    const paramDesc = p.description || `The ${toHumanReadable(p.name)}`;
    lines.push(`   * @param ${p.name} - ${paramDesc}`);
  }
  lines.push(`   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation`);
  if (requiredQuery.length > 0) {
    const names = requiredQuery.map((q) => `\`${toCamelCase(q.name)}\``).join(", ");
    lines.push(`   *   (${names} is required unless a continuation is given: it carries the query)`);
  }
  lines.push(`   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)`);
  lines.push(isWrapped
    ? `   * @returns Wrapper with ${op.paginationKey} as a Page of this page's items`
    : `   * @returns One page of results, with the continuation for the next`);
  lines.push(`   * @throws {BasecampError} \`usage\` for a continuation that is not an absolute URL on the configured origin,`);
  lines.push(`   *   or whose path is not the one this call's path parameters build${requiredQuery.length > 0 ? ", or for no continuation and a missing required query option" : ""}`);
  lines.push(`   *`);
  lines.push(`   * @example`);
  lines.push(`   * \`\`\`ts`);
  const clientCall = `client.${camelCase(serviceName)}.${siblingOp.methodName}`;
  const leadingArgs = generateExampleArgs(siblingOp, false);
  // A literal union's example is its first member, so the example type-checks.
  const firstOptions = requiredQuery
    .map((q) => `${toCamelCase(q.name)}: "${/^"([^"]*)"/.exec(q.type)?.[1] ?? q.name}"`)
    .join(", ");
  const withOptions = (opts: string) => [leadingArgs, opts].filter((s) => s !== "").join(", ");
  const nextExpr = isWrapped ? `first.${op.paginationKey}.next` : "first.next";
  lines.push(`   * const first = await ${clientCall}(${firstOptions ? withOptions(`{ ${firstOptions} }`) : leadingArgs});`);
  lines.push(`   * if (${nextExpr}) {`);
  lines.push(`   *   const second = await ${clientCall}(${withOptions(`{ continuation: ${nextExpr} }`)});`);
  lines.push(`   * }`);
  lines.push(`   * \`\`\``);
  lines.push(`   */`);
  lines.push(`  async ${siblingOp.methodName}(${paramString}): Promise<${returnType}> {`);
  for (const q of requiredQuery) {
    const name = toCamelCase(q.name);
    lines.push(`    const ${name} = this.requireUnlessContinuation(options?.continuation, "${name}", options?.${name});`);
  }
  lines.push(isWrapped
    ? `    return this.requestPageWrapped<"${op.paginationKey}", ${elementType}>(`
    : `    return this.requestPage${elementType === "unknown" ? "" : `<${elementType}>`}(`);
  lines.push(...emitOperationCall(op, serviceName));
  // The route of the first request, which a continuation's path must match
  // (SPEC section 8, step 2c): the same template and path parameters fn sends.
  const routeParams = op.pathParams.map((p) => p.name).join(", ");
  const route = `{ path: "${op.path}", params: {${routeParams ? ` ${routeParams} ` : ""}} }`;
  lines.push(isWrapped
    ? `      , "${op.paginationKey}", options?.continuation, ${route}, requestOptions`
    : `      , options?.continuation, ${route}, requestOptions`);
  lines.push(isWrapped ? `    ) as unknown as ${returnType};` : `    );`);
  lines.push(`  }`);
  return lines;
}

/**
 * Required string members whose empty string is a value, not a missing one, as
 * "operationId.member". The client-side check refuses them only when absent.
 *
 * UpdateTodolistGroup.color: "" clears the color. The member is required because
 * Basecamp clears a color the body leaves out (SPEC.md §5 "A group's own route").
 */
const EMPTY_STRING_IS_A_VALUE = new Set(["UpdateTodolistGroup.color"]);

/**
 * Client-side validation of required body fields (defense-in-depth for JS
 * consumers), shared by an operation's id-addressed method and its link
 * sibling so both refuse the same bodies.
 */
function buildBodyValidationLines(op: ParsedOperation, hasRequest: boolean): string[] {
  const validationLines: string[] = [];
  if (!hasRequest || op.bodyProperties.length === 0) return validationLines;

  for (const prop of op.bodyProperties) {
    if (!prop.required) continue;
    // Skip booleans and numbers — falsy checks don't work (false, 0 are valid values)
    const baseType = prop.type.replace(/\s*\|.*/g, "").replace(/"/g, "").trim();
    if (baseType === "boolean" || baseType === "number") continue;
    const camelName = toCamelCase(prop.name);
    const snakeName = prop.name;
    const missing = EMPTY_STRING_IS_A_VALUE.has(`${op.operationId}.${snakeName}`)
      ? `req.${camelName} == null`
      : `!req.${camelName}`;
    validationLines.push(`    if (${missing}) {`);
    validationLines.push(`      throw Errors.validation("${capitalize(toHumanReadable(snakeName))} is required");`);
    validationLines.push(`    }`);
  }

  // Date format validation for properties with YYYY-MM-DD format hint
  for (const prop of op.bodyProperties) {
    const camelName = toCamelCase(prop.name);
    if (prop.formatHint === "YYYY-MM-DD") {
      // An optional member left empty is passed through, as it always has
      // been: "" is the documented clear on the clearable members.
      const guard = prop.required ? "" : `req.${camelName} && `;
      validationLines.push(`    if (${guard}!isCalendarDate(req.${camelName})) {`);
      validationLines.push(`      throw Errors.validation("${capitalize(toHumanReadable(prop.name))} must be in YYYY-MM-DD format");`);
      validationLines.push(`    }`);
    }
  }

  return validationLines;
}

/**
 * The link sibling name of every link-action operation of a service (SPEC
 * section 24 "Link Siblings"): the id-addressed method's name with `ByLink`
 * appended. Refuses a sibling whose name collides with any method of the
 * service, or with another sibling, rather than emitting a class where one
 * definition silently replaces the other.
 */
export function linkSiblingNames(service: ServiceDefinition): Map<string, string> {
  const names = new Map<string, string>();
  const taken = new Set(service.operations.map((op) => op.methodName));
  for (const op of service.operations) {
    if (!op.linkAction) continue;
    const sibling = `${op.methodName}ByLink`;
    if (taken.has(sibling)) {
      throw new Error(
        `${op.operationId}: link sibling ${service.className}.${sibling} collides with another method of the service`,
      );
    }
    taken.add(sibling);
    names.set(op.operationId, sibling);
  }
  return names;
}

/**
 * The partial sibling of every operation with explicit clears: the replace
 * method's name with `Partial` appended. Refuses a name that collides with any
 * method of the service rather than emitting a class where one definition
 * silently replaces the other.
 */
export function partialSiblingNames(service: ServiceDefinition): Map<string, string> {
  const names = new Map<string, string>();
  const taken = new Set(service.operations.map((op) => op.methodName));
  for (const op of service.operations) {
    if (!op.explicitClears?.length) continue;
    const sibling = `${op.methodName}Partial`;
    if (taken.has(sibling)) {
      throw new Error(
        `${op.operationId}: partial sibling ${service.className}.${sibling} collides with another method of the service`,
      );
    }
    taken.add(sibling);
    names.set(op.operationId, sibling);
  }
  return names;
}

/**
 * Emits the partial sibling of an operation with explicit clears: a protected
 * method that sends exactly the members it is given. No explicit clears, no
 * `explicitClearDefaults` fill and no required-member check, so a member left
 * unset stays off the wire and Basecamp keeps what it holds (bc3#15113). A set
 * member's format check stays. The request type is `Partial` of the public
 * request, so it can leave out a member the public method requires. Same hook
 * identity and operation name as the public method, which keeps its clears.
 * Protected: the hand-written `update`/`edit` composites reach it; callers
 * don't.
 */
function generatePartialSibling(op: ParsedOperation, serviceName: string, siblingName: string): string[] {
  if (!op.bodySchemaRef || op.bodyContentType !== "json" || op.bodyProperties.length === 0) {
    throw new Error(`${op.operationId}: a partial sibling needs a JSON request body`);
  }
  if (op.queryParams.length > 0 || op.hasPagination) {
    throw new Error(`${op.operationId}: partial siblings support single-request JSON operations only`);
  }
  const resourceName = singularize(serviceName);
  const { requestInterfaceName } = buildMethodSignature(op, resourceName);
  const returnType = buildReturnType(op, serviceName);
  const params = [
    ...op.pathParams.map((p) => `${p.name}: ${p.type}`),
    `req: Partial<${requestInterfaceName}>`,
    `requestOptions?: RequestOptions`,
  ];

  const lines: string[] = [];
  lines.push(`  /**`);
  lines.push(`   * Sends exactly the members \`req\` sets, as ${op.operationId}: nothing unset is`);
  lines.push(`   * filled or cleared, so Basecamp keeps every field the request leaves out. For`);
  lines.push(`   * the SDK's own \`update\`/\`edit\` composites; {@link ${op.methodName}} is the public write.`);
  for (const p of op.pathParams) {
    lines.push(`   * @param ${p.name} - ${p.description || `The ${toHumanReadable(p.name)}`}`);
  }
  lines.push(`   * @param req - The members to send`);
  lines.push(`   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)`);
  lines.push(op.returnsVoid ? `   * @returns void` : `   * @returns What {@link ${op.methodName}} returns`);
  lines.push(`   */`);
  lines.push(`  protected async ${siblingName}(${params.join(", ")}): Promise<${returnType}> {`);
  // A set member's format check, as the public method makes it; an unset or
  // empty one passes, and a required member is not required here.
  for (const prop of op.bodyProperties) {
    if (prop.formatHint !== "YYYY-MM-DD") continue;
    const camelName = toCamelCase(prop.name);
    lines.push(`    if (req.${camelName} && !isCalendarDate(req.${camelName})) {`);
    lines.push(`      throw Errors.validation("${capitalize(toHumanReadable(prop.name))} must be in YYYY-MM-DD format");`);
    lines.push(`    }`);
  }
  const verbatim: ParsedOperation = { ...op, explicitClears: undefined };
  // The cast lets a member the wire schema requires be left out: the server
  // keeps what the body omits.
  const bodyCast = `components["schemas"]["${op.bodySchemaRef}"]`;
  const declaredType = returnType === "unknown" ? "" : `<${returnType}>`;
  lines.push(op.returnsVoid ? `    await this.request(` : `    const response = await this.request${declaredType}(`);
  lines.push(...emitOperationCall(verbatim, serviceName, bodyCast));
  lines.push(`      , requestOptions`);
  lines.push(`    );`);
  if (!op.returnsVoid) lines.push(`    return response;`);
  lines.push(`  }`);
  return lines;
}

/**
 * Emits an operation's link sibling (SPEC section 24): the kind's link value in
 * place of every path parameter (the account included), the body exactly as
 * the id-addressed method takes it, the same return type. It validates the
 * link and the body before anything is sent or any hook fires, then sends the
 * operation's method to the validated URL through BaseService.request, the
 * entry point the id method uses: the same hooks, OperationInfo, per-call
 * request options, error mapping and decoding, and the client's ordinary
 * request path (an app executor, or the default stack with its retry policy
 * keyed by the operation id).
 */
function generateLinkSibling(op: ParsedOperation, serviceName: string, siblingName: string): string[] {
  const link = op.linkAction!;
  if (op.queryParams.some((q) => q.required)) {
    throw new Error(`${op.operationId}: a link action takes no required query parameter (the link owns its query)`);
  }
  if (op.hasPagination || (op.bodyContentType !== undefined && op.bodyContentType !== "json")) {
    throw new Error(`${op.operationId}: link siblings support single-request JSON operations only`);
  }

  const resourceName = singularize(serviceName);
  const { hasRequest, requestInterfaceName } = buildMethodSignature(op, resourceName);
  const returnType = buildReturnType(op, serviceName);
  const linkType = `${link.kind}Link`;
  const params = [`link: ${linkType}`];
  if (hasRequest) params.push(`req: ${requestInterfaceName}`);
  params.push(`requestOptions?: RequestOptions`);

  const lines: string[] = [];
  lines.push(`  /**`);
  lines.push(`   * ${enrichDescription(op.description.split("\n")[0])}`);
  lines.push(`   *`);
  lines.push(`   * Acts through a server-provided link instead of ids (SPEC section 24): the`);
  lines.push(`   * request goes to the link as given, after it is checked against this`);
  lines.push(`   * client's origin and account and the path of a ${link.kind} link.`);
  lines.push(`   * @param link - A ${linkType} read from a model, or rebuilt with \`${link.kind.charAt(0).toLowerCase()}${link.kind.slice(1)}Link(url)\``);
  if (hasRequest) {
    lines.push(`   * @param req - The request body, exactly as {@link ${op.methodName}} takes it`);
  }
  lines.push(`   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)`);
  lines.push(op.returnsVoid ? `   * @returns void` : `   * @returns What {@link ${op.methodName}} returns`);
  lines.push(`   * @throws {BasecampError} With code "usage", before any request, if the link is not a ${link.kind} link of this client's origin and account`);
  lines.push(`   */`);
  lines.push(`  async ${siblingName}(${params.join(", ")}): Promise<${returnType}> {`);
  lines.push(`    const url = this.resolveLink(link, "${link.kind}", "${link.pathSuffix}");`);
  lines.push(...buildBodyValidationLines(op, hasRequest));
  lines.push(...buildExplicitClearLines(op));

  const bodyArg = op.bodySchemaRef && op.bodyContentType === "json" ? `, ${buildBodyMapping(op).replace(/\n {10}/g, "\n        ")}` : "";
  const call = `this.sendLink<${returnType}>("${op.httpMethod}", info, url, init${bodyArg})`;
  lines.push(`    const info = {`);
  lines.push(`      service: "${serviceName}",`);
  lines.push(`      operation: "${op.operationId}",`);
  lines.push(`      resourceType: "${op.resourceType}",`);
  lines.push(`      isMutation: ${op.isMutation},`);
  lines.push(`    };`);
  lines.push(op.returnsVoid ? `    await this.request<void>(` : `    const response = await this.request<${returnType}>(`);
  lines.push(`      info,`);
  lines.push(`      (init) => ${call},`);
  lines.push(`      requestOptions,`);
  lines.push(`    );`);
  if (!op.returnsVoid) {
    lines.push(op.returnsArray ? `    return response ?? [];` : `    return response;`);
  }
  lines.push(`  }`);
  return lines;
}

function buildMethodSignature(op: ParsedOperation, resourceName: string): {
  paramString: string;
  hasOptions: boolean;
  hasRequest: boolean;
  requestInterfaceName: string;
  optionsInterfaceName: string;
} {
  const params: string[] = [];
  let hasOptions = false;
  let hasRequest = false;
  const requestInterfaceName = `${capitalize(op.methodName)}${capitalize(resourceName)}Request`;
  const optionsInterfaceName = `${capitalize(op.methodName)}${capitalize(resourceName)}Options`;

  // Path params
  for (const p of op.pathParams) {
    params.push(`${p.name}: ${p.type}`);
  }

  // Body params (use generated interface)
  if (op.bodySchemaRef && op.bodyProperties.length > 0 && op.bodyContentType === "json") {
    params.push(`req: ${requestInterfaceName}`);
    hasRequest = true;
  }

  // Binary upload
  if (op.bodyContentType === "octet-stream") {
    params.push(`data: ArrayBuffer | Uint8Array | string | RequestBody`);
    params.push(`contentType: string`);
  }

  // Multipart file upload
  if (op.bodyContentType === "multipart") {
    params.push(`file: Blob | File`);
    params.push(`filename?: string`);
  }

  // Query params (required first, then options)
  const requiredQueryParams = op.queryParams.filter((q) => q.required);
  const optionalQueryParams = op.queryParams.filter((q) => !q.required);

  for (const q of requiredQueryParams) {
    params.push(`${toCamelCase(q.name)}: ${q.type}`);
  }

  const isWrappedPaginated = op.hasPagination && !op.returnsArray && !!op.paginationKey;
  if (optionalQueryParams.length > 0 || (op.hasPagination && op.returnsArray) || isWrappedPaginated) {
    params.push(`options?: ${optionsInterfaceName}`);
    hasOptions = true;
  }

  // Per-call request options (SPEC section 13), always last
  params.push(`requestOptions?: RequestOptions`);

  return {
    paramString: params.join(", "),
    hasOptions,
    hasRequest,
    requestInterfaceName,
    optionsInterfaceName,
  };
}

/**
 * The element type to put inside `ListResult<...>` for a paginated operation.
 *
 * Both paginated shapes resolve the same way, one level apart: a bare array
 * response takes its own `items`, a wrapped response takes the `items` of the
 * property named by the pagination key. The name is the friendly alias when the
 * entity has one, otherwise the item's own schema ref — degrading to a schema
 * ref keeps the element concrete where a missing TYPE_ALIASES entry used to
 * cost the whole `ListResult` wrapper (array form) or the element type
 * (wrapped form, which spelled `unknown`). Only a schema that names no element
 * at all reaches `unknown` now.
 *
 * Callers must use this for BOTH the declared return type and the
 * `requestPaginatedWrapped` type argument, which have to agree.
 */
function buildPaginationElementType(op: ParsedOperation): string {
  const responseSchema = op.responseSchemaRef ? globalSchemas[op.responseSchemaRef] : undefined;
  const listSchema = op.returnsArray
    ? responseSchema
    : op.paginationKey
      ? responseSchema?.properties?.[op.paginationKey]
      : undefined;

  const itemRef = listSchema?.items?.$ref ? resolveRef(listSchema.items.$ref) : "";
  if (!itemRef) return "unknown";

  const alias = TYPE_ALIASES[itemRef];
  return alias ? alias[0] : `components["schemas"]["${itemRef}"]`;
}

function buildReturnType(op: ParsedOperation, serviceName: string, container: "ListResult" | "Page" = "ListResult"): string {
  if (op.returnsVoid) return "void";

  // Try to get a friendly type name
  if (op.responseSchemaRef) {
    // Wrapped pagination: build explicit shape like { person: Person; events: ListResult<TimelineEvent> }
    if (op.paginationKey && op.hasPagination && !op.returnsArray) {
      const schema = globalSchemas[op.responseSchemaRef];
      if (schema?.type === "object" && schema.properties) {
        const parts: string[] = [];
        for (const [propName, propSchema] of Object.entries(schema.properties)) {
          if (propName === op.paginationKey) {
            parts.push(`${propName}: ${container}<${buildPaginationElementType(op)}>`);
          } else {
            const propType = propSchema.$ref
              ? (() => {
                  const refName = resolveRef(propSchema.$ref);
                  return TYPE_ALIASES[refName] ? TYPE_ALIASES[refName][0] : `components["schemas"]["${refName}"]`;
                })()
              : schemaToTsType(propSchema);
            parts.push(`${propName}: ${propType}`);
          }
        }
        return `{ ${parts.join("; ")} }`;
      }
    }

    const entityName = getEntityTypeName(op.responseSchemaRef, op.paginationKey);
    if (entityName) {
      if (op.returnsArray && op.hasPagination) {
        return `${container}<${entityName}>`;
      }
      return op.returnsArray ? `${entityName}[]` : entityName;
    }
    // No friendly name: the entity has no TYPE_ALIASES entry. Fall back to the
    // response schema ref — but a paginated array still comes back as a
    // ListResult at runtime (requestPaginated builds one), so the wrapper has to
    // survive the fallback. Only the element name degrades, to its schema ref.
    if (op.returnsArray && op.hasPagination) {
      return `${container}<${buildPaginationElementType(op)}>`;
    }
    return `components["schemas"]["${op.responseSchemaRef}"]`;
  }

  if (op.returnsArray) return "unknown[]";
  return "unknown";
}

function buildQueryObject(op: ParsedOperation): string {
  const queryParts = op.queryParams.map((q) => {
    const camelName = toCamelCase(q.name);
    // Wire key is the raw OpenAPI name (may carry `[]` or `_`); quote unless
    // it is a bare identifier. openapi-fetch emits `bucket_ids[]=…` literal.
    const key = /^[A-Za-z][A-Za-z0-9]*$/.test(q.wireName) ? q.wireName : `"${q.wireName}"`;
    const value = q.required ? camelName : `options?.${camelName}`;
    // Special-case: bucket param is number[] → join as CSV string
    if (q.name === "bucket" && !q.required) {
      return `${key}: options?.${camelName}?.join(",")`;
    }
    // A link-paginated operation's page pin is sent only when positive: 0 and
    // negative mean "no pin" to the walk (isPageSelected) and to its page
    // sibling alike, so neither puts them on the wire (SPEC section 8).
    if (q.name === "page" && !q.required && hasPageSibling(op)) {
      return `${key}: (options?.${camelName} ?? 0) > 0 ? options?.${camelName} : undefined`;
    }
    return `${key}: ${value}`;
  });
  return `{ ${queryParts.join(", ")} }`;
}

/** Name of the local that gates an operation's explicit clears (see buildExplicitClearLines). */
const SEND_CLEARS = "sendClears";

/** A precondition on the write, not something to write: alone it asks for no clears. */
const CONTENT_VERSION = "content_version";

/**
 * Emits, for an operation with explicit clears, the local the body mapping
 * gates them on: true when the caller set any member of the body. A request
 * that sets none, or only a content version, is sent as it is, so a body the server refuses stays
 * refused rather than becoming a request that clears everything. Shared by the
 * id-addressed method and its link sibling, which send the same body.
 */
function buildExplicitClearLines(op: ParsedOperation): string[] {
  if (!op.explicitClears?.length) return [];
  const members = op.bodyProperties.filter((p) => p.name !== CONTENT_VERSION).map((p) => `req.${toCamelCase(p.name)}`);
  const oneLine = `    const ${SEND_CLEARS} = [${members.join(", ")}].some((v) => v != null);`;
  return [
    `    // An unset clearable member is sent cleared (x-basecamp-write-semantics`,
    `    // explicitClears), so the replace clears it whether or not the server`,
    `    // clears what a body omits; a request that sets no member is sent as is.`,
    ...(oneLine.length <= 120
      ? [oneLine]
      : [`    const ${SEND_CLEARS} = [`, ...members.map((m) => `      ${m},`), `    ].some((v) => v != null);`]),
  ];
}

function buildBodyMapping(op: ParsedOperation): string {
  if (!op.bodyProperties.length) return "req";

  // Always emit explicit object mapping - never use "req as any"
  const mappings = op.bodyProperties.map((prop) => {
    const camelName = toCamelCase(prop.name);
    const fill = op.explicitClears?.find((c) => c.name === prop.name);
    if (fill) {
      // `??`, not `||`: a caller's own "", [] or false is a value and is sent.
      const fallback = fill.defaultFrom ? ` ?? req.${toCamelCase(fill.defaultFrom)}` : "";
      return `${prop.name}: req.${camelName}${fallback} ?? (${SEND_CLEARS} ? ${fill.clear} : undefined)`;
    }
    return `${prop.name}: req.${camelName}`;
  });

  return `{\n            ${mappings.join(",\n            ")},\n          }`;
}

function generateExampleValue(
  name: string,
  type: string,
  formatHint?: string,
  schema?: Schema,
  visited: Set<string> = new Set(),
): string {
  if (formatHint === "YYYY-MM-DD") return '"2025-06-01"';
  if (formatHint?.includes("RFC3339")) return '"2025-06-01T09:00:00Z"';

  // Object-valued members (e.g. a `project`/`gauge`/`schedule` envelope) render as a
  // nested object of their required child members, using each child's actual type.
  // Without this, refs fall through to the '"example"' scalar and emit invalid examples
  // like `{ project: "example" }`.
  const resolved = schema?.$ref ? globalSchemas[resolveRef(schema.$ref)] : schema;
  // An enum renders its first known value, not a placeholder outside it.
  if (typeof resolved?.enum?.[0] === "string") return JSON.stringify(resolved.enum[0]);
  if (resolved?.type === "object" && resolved.properties) {
    const refName = schema?.$ref ? resolveRef(schema.$ref) : undefined;
    if (refName && visited.has(refName)) return "{ }"; // guard against recursive $refs
    const nextVisited = refName ? new Set(visited).add(refName) : visited;
    const requiredChildren = resolved.required || [];
    const fields = Object.entries(resolved.properties)
      .filter(([childName]) => requiredChildren.includes(childName))
      .map(([childName, childSchema]) => {
        const childType = parsePipeEnum(childSchema.description) || schemaToTsType(childSchema, true);
        const value = generateExampleValue(
          childName,
          childType,
          getFormatHint(childSchema),
          childSchema,
          nextVisited,
        );
        // Nested schema members serialize with their raw (snake_case) keys — the
        // member is typed as the component schema and forwarded to the wire
        // unchanged. Only the outer service request interface is camel-cased.
        return `${childName}: ${value}`;
      });
    return `{ ${fields.join(", ")} }`;
  }

  if (type.includes("[]") || type === "Array") return "[1234]";
  if (type === "boolean") return "true";
  if (type === "number") return "1";
  // Enum/union types — pick the first value
  if (type.startsWith('"')) {
    const first = type.split("|")[0].trim();
    return first; // Already quoted
  }
  if (name === "at") return '"now"';
  if (name === "content") return '"Hello world"';
  if (name === "name") return '"My example"';
  if (name === "description") return '"Details here"';
  return '"example"';
}

function generateExampleArgs(op: ParsedOperation, hasRequest: boolean): string {
  const args: string[] = [];

  // Path params
  for (const p of op.pathParams) {
    args.push(p.type === "number" ? "123" : '"example"');
  }

  // Request body (JSON) — show required fields with realistic values. With none
  // required, show the first one: an empty body says nothing, and some
  // operations refuse it.
  if (hasRequest) {
    const requiredProps = op.bodyProperties.filter((p) => p.required);
    const shownProps = requiredProps.length > 0 ? requiredProps : op.bodyProperties.slice(0, 1);
    if (shownProps.length === 0) {
      args.push("{ }");
    } else {
      const fields = shownProps.map((p) => {
        const camelName = toCamelCase(p.name);
        const value = generateExampleValue(p.name, p.type, p.formatHint, p.schema);
        return `${camelName}: ${value}`;
      });
      args.push(`{ ${fields.join(", ")} }`);
    }
  }

  // Binary upload
  if (op.bodyContentType === "octet-stream") {
    args.push("fileData");
    args.push('"image/png"');
  }

  // Multipart upload: the File or Blob is required, the filename optional
  if (op.bodyContentType === "multipart") {
    args.push("file");
  }

  // Required query params
  const requiredQueryParams = op.queryParams.filter((q) => q.required);
  for (const q of requiredQueryParams) {
    // A list renders a list, so the example type-checks (`person_ids[]`).
    args.push(q.type === "number" ? "123" : q.type.endsWith("[]") ? "[1234]" : `"${q.name}"`);
  }

  return args.join(", ");
}

// =============================================================================
// Utility Functions
// =============================================================================

function toCamelCase(str: string): string {
  return str.replace(/_([a-z])/g, (_, c) => c.toUpperCase());
}

function camelCase(str: string): string {
  return str.charAt(0).toLowerCase() + str.slice(1);
}

function capitalize(str: string): string {
  return str.charAt(0).toUpperCase() + str.slice(1);
}

/**
 * Naive singularization for service names → interface suffixes.
 * Handles -ies → -y, -ses → -s, and plain -s removal.
 */
function singularize(str: string): string {
  if (str.endsWith("ies")) return str.slice(0, -3) + "y";
  if (str.endsWith("ses")) return str.slice(0, -2);
  if (str.endsWith("s")) return str.slice(0, -1);
  return str;
}

function toHumanReadable(str: string): string {
  if (str.endsWith("Id")) {
    return str.slice(0, -2).replace(/([a-z])([A-Z])/g, "$1 $2").toLowerCase() + " ID";
  }
  return str.replace(/_/g, " ").replace(/([a-z])([A-Z])/g, "$1 $2").toLowerCase();
}

function toKebabCase(str: string): string {
  return str
    .replace(/([a-z])([A-Z])/g, "$1-$2")
    .replace(/([A-Z]+)([A-Z][a-z])/g, "$1-$2")
    .toLowerCase();
}

// =============================================================================
// Main
// =============================================================================

function main() {
  const args = process.argv.slice(2);
  let openapiPath = "../openapi.json";
  let outputDir = "src/generated/services";

  for (let i = 0; i < args.length; i++) {
    if (args[i] === "--openapi" && args[i + 1]) {
      openapiPath = args[++i];
    } else if (args[i] === "--output" && args[i + 1]) {
      outputDir = args[++i];
    }
  }

  const resolvedOpenapiPath = path.resolve(openapiPath);
  const resolvedOutputDir = path.resolve(outputDir);

  if (!fs.existsSync(resolvedOpenapiPath)) {
    console.error(`Error: OpenAPI file not found: ${resolvedOpenapiPath}`);
    process.exit(1);
  }

  const spec: OpenAPISpec = collapseOpenEnums(JSON.parse(fs.readFileSync(resolvedOpenapiPath, "utf-8")));
  setSchemas(spec.components.schemas);

  const services = groupOperations(spec);

  if (!fs.existsSync(resolvedOutputDir)) {
    fs.mkdirSync(resolvedOutputDir, { recursive: true });
  }

  // Render every service before writing any, so a refusal below leaves the
  // committed tree untouched.
  const aliases = deprecatedAliasComponents();
  const renderedServices: Array<[string, string, ServiceDefinition]> = [];
  for (const [name, service] of services) {
    renderedServices.push([`${toKebabCase(name)}.ts`, generateService(service), service]);
  }
  // An alias is exported beside its target's entity type, so an alias whose
  // target no generated service exports as an entity would vanish in silence.
  for (const [alias, target] of aliases) {
    if (!emittedAliases.has(alias)) {
      throw new Error(`deprecated alias ${alias} -> ${target}: target model was not emitted (no generated service exports ${target} as an entity)`);
    }
  }

  const generatedFiles: string[] = [];
  for (const [fileName, code, service] of renderedServices) {
    const filePath = path.join(resolvedOutputDir, fileName);
    fs.writeFileSync(filePath, code);
    generatedFiles.push(fileName);
    console.log(`Generated ${fileName} (${service.operations.length} operations)`);
  }

  // Generate index.ts - only export service classes to avoid duplicate type exports
  // Entity types are available via each service file or directly from schema.js
  const indexLines: string[] = [];
  for (const [name, service] of services) {
    const fileName = toKebabCase(name);
    indexLines.push(`export { ${service.className} } from "./${fileName}.js";`);
  }
  fs.writeFileSync(path.join(resolvedOutputDir, "index.ts"), indexLines.join("\n") + "\n");
  generatedFiles.push("index.ts");
  console.log(`Generated index.ts`);

  // Remove stale generated files that are no longer produced by the current spec
  const generatedSet = new Set(generatedFiles);
  for (const existing of fs.readdirSync(resolvedOutputDir)) {
    if (existing.endsWith(".ts") && !generatedSet.has(existing)) {
      fs.unlinkSync(path.join(resolvedOutputDir, existing));
      console.log(`Removed stale ${existing}`);
    }
  }

  console.log(`\nGenerated ${services.size} services with ${
    Array.from(services.values()).reduce((sum, s) => sum + s.operations.length, 0)
  } operations total.`);
}

// Only run when invoked directly (not when imported by tests).
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main();
}

// Exported for generator regression tests. `generateMethod` is here because
// the declared return type is only half of a wrapped-paginated signature —
// nothing but the emitted method shows the `requestPaginatedWrapped` type
// argument, and the two have to name the same element.
export {
  generateExampleValue,
  generateExampleArgs,
  setSchemas,
  buildReturnType,
  generateMethod,
  parseOperation,
  generateService,
  generatePageSiblingMethod,
  generatePartialSibling,
  assertNoPageSiblingCollisions,
};
export type { Schema, ParsedOperation, Operation, ServiceDefinition };
