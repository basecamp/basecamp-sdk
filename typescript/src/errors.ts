/**
 * Structured error types for the Basecamp SDK.
 *
 * Provides typed errors with error codes, hints, and exit codes
 * for CLI-friendly error handling.
 *
 * @example
 * ```ts
 * import { BasecampError, Errors } from "@37signals/basecamp";
 *
 * try {
 *   await client.todos.get(todoId);
 * } catch (err) {
 *   if (err instanceof BasecampError) {
 *     if (err.code === 'not_found') {
 *       console.log('Todo not found');
 *     } else if (err.retryable) {
 *       // Implement retry logic
 *     }
 *     process.exit(err.exitCode);
 *   }
 *   throw err;
 * }
 * ```
 */

/**
 * Maximum length for error messages to prevent information leakage and memory issues.
 */
const MAX_ERROR_MESSAGE_LENGTH = 500;

/**
 * Truncates a string to maxLen characters, appending "..." if truncated.
 * Exported for internal use in error messages that embed caller-supplied
 * values (e.g. URLs); not part of the public API surface.
 */
export function truncateErrorMessage(s: string, maxLen: number = MAX_ERROR_MESSAGE_LENGTH): string {
  if (s.length <= maxLen) return s;
  return s.slice(0, maxLen - 3) + "...";
}

/**
 * Error codes for categorizing Basecamp API errors.
 */
export type ErrorCode =
  | "auth_required"
  | "forbidden"
  | "not_found"
  | "rate_limit"
  | "validation"
  | "ambiguous"
  | "network"
  | "api_error"
  | "usage"
  | "limit_exceeded"
  | "cache_miss";

/** A person whose destination-project access requires confirmation. */
export interface TemplateLibraryConfirmationPerson {
  id: number;
  name: string;
  avatarUrl: string;
}

/**
 * Options for creating a BasecampError.
 */
export interface BasecampErrorOptions {
  /** User-friendly hint for resolving the error */
  hint?: string;
  /** HTTP status code that caused the error */
  httpStatus?: number;
  /** Whether the operation can be retried */
  retryable?: boolean;
  /** Original error that caused this error */
  cause?: Error;
  /** Number of seconds to wait before retrying (for rate limits) */
  retryAfter?: number;
  /** Request ID from the server for debugging */
  requestId?: string;
  /** Field-keyed validation messages from a 400/422 body, wrapped ({"errors": {field: [messages]}}) or bare ({field: [messages]}) */
  fieldErrors?: Record<string, string[]>;
  /** The `Idempotency-Key` a create sent, when it failed (SPEC §13 "The key on an ambiguous failure") */
  idempotencyKey?: string;
}

/**
 * Exit codes for CLI applications, mapped from error codes.
 * Follows common Unix conventions where possible.
 */
export const EXIT_CODES: Record<ErrorCode, number> = {
  usage: 1, // Usage error (invalid arguments, config)
  not_found: 2, // Not found
  auth_required: 3, // Authentication error
  forbidden: 4, // Permission denied
  rate_limit: 5, // Rate limited
  network: 6, // Network error
  api_error: 7, // API error
  ambiguous: 8, // Multiple matches found
  validation: 9, // Validation error (HTTP 400/422)
  limit_exceeded: 10, // Account limit reached (HTTP 507)
  cache_miss: 11, // A cache-only read found nothing (SPEC §6, §13); not retryable
};

/**
 * Responses that answered a request carrying `Cache-Control: only-if-cached`,
 * marked at the send boundary from the headers actually sent (after caller
 * headers and configure). A 504 among them is RFC 9111's "nothing stored"
 * answer, which SPEC §6 step 10 maps to `cache_miss` and no loop retries.
 */
const onlyIfCachedResponses = new WeakSet<Response>();

/** True when `headers` carries the `only-if-cached` request directive. */
export function carriesOnlyIfCached(headers: Headers): boolean {
  const value = headers.get("Cache-Control");
  if (!value) return false;
  return value
    .split(",")
    .some((directive) => directive.split("=")[0]!.trim().toLowerCase() === "only-if-cached");
}

/**
 * Records that `response` answered a request whose headers were `sent`, so
 * the status mapper and the retry loops can tell an only-if-cached 504 apart.
 * Returns the response.
 */
export function noteCacheDirective(sent: Headers, response: Response): Response {
  if (carriesOnlyIfCached(sent)) onlyIfCachedResponses.add(response);
  return response;
}

/**
 * Whether `response` answered a request that carried `only-if-cached` as it
 * was sent, after the caller's headers and configure: on a read, an answer
 * from a store and never the origin's (SPEC §13 "Cache Policy and Reactive
 * Reads"), however the directive got there.
 */
export function answeredOnlyIfCached(response: Response): boolean {
  return onlyIfCachedResponses.has(response);
}

/** A 504 answering an only-if-cached request: a cache miss, never retried. */
export function isOnlyIfCachedMiss(response: Response): boolean {
  return response.status === 504 && onlyIfCachedResponses.has(response);
}

/**
 * Structured error class for Basecamp API errors.
 *
 * Extends the native Error class with additional metadata
 * useful for error handling, logging, and CLI exit codes.
 */
export class BasecampError extends Error {
  /** Error category code */
  readonly code: ErrorCode;

  /** User-friendly hint for resolving the error */
  readonly hint?: string;

  /** HTTP status code that caused the error */
  readonly httpStatus?: number;

  /** Whether the operation can be retried */
  readonly retryable: boolean;

  /** Number of seconds to wait before retrying (for rate limits) */
  readonly retryAfter?: number;

  /** Request ID from the server for debugging */
  readonly requestId?: string;

  /**
   * Field-keyed validation messages from a 422 body of the form
   * `{"errors": {"field": ["msg", ...]}}` — the Rails RecordInvalid rendering —
   * or the same map with no wrapper at all (`{"field": ["msg", ...]}`), which
   * some controllers emit. Undefined for every other error shape. The flattened
   * form is also folded into `message`; this slot preserves the raw, untruncated
   * per-field messages.
   */
  readonly fieldErrors?: Record<string, string[]>;

  /**
   * The `Idempotency-Key` the request sent, when it was a create that carries
   * one (a POST of an operation that is not idempotent; SPEC §13 "The key on
   * an ambiguous failure"): the caller's, or the one the SDK minted. A person
   * or agent resending by hand within the server's window resends under it,
   * passing it back as the `Idempotency-Key` request header. Undefined on
   * every other request.
   */
  readonly idempotencyKey?: string;

  /** Original error that caused this error (ES2022+) */
  declare readonly cause?: Error;

  constructor(code: ErrorCode, message: string, options?: BasecampErrorOptions) {
    super(message);
    this.name = "BasecampError";
    this.code = code;
    this.hint = options?.hint;
    this.httpStatus = options?.httpStatus;
    this.retryable = options?.retryable ?? false;
    this.retryAfter = options?.retryAfter;
    this.requestId = options?.requestId;
    this.fieldErrors = options?.fieldErrors;
    if (options?.idempotencyKey !== undefined) this.idempotencyKey = options.idempotencyKey;

    // Set cause if provided (ES2022+)
    if (options?.cause) {
      this.cause = options.cause;
    }

    // Maintain proper stack trace in V8 (Node.js, Chrome)
    if (Error.captureStackTrace) {
      Error.captureStackTrace(this, BasecampError);
    }
  }

  /**
   * Exit code for CLI applications.
   * Different error types map to different exit codes.
   */
  get exitCode(): number {
    return EXIT_CODES[this.code];
  }

  /**
   * Returns a JSON-serializable representation of the error.
   */
  toJSON(): Record<string, unknown> {
    return {
      name: this.name,
      code: this.code,
      message: this.message,
      hint: this.hint,
      httpStatus: this.httpStatus,
      retryable: this.retryable,
      retryAfter: this.retryAfter,
      requestId: this.requestId,
      fieldErrors: this.fieldErrors,
      idempotencyKey: this.idempotencyKey,
    };
  }
}

/**
 * A create that may or may not have happened (SPEC §13 "The outcome-unknown
 * error"): the server refused its `Idempotency-Key` without running the
 * request, because an earlier attempt under it failed after it may have
 * committed (409 `idempotency_outcome_unknown`), succeeded with an answer it
 * cannot replay (409 `idempotency_unreplayable`), or because the key is older
 * than the server's window (410 `idempotency_key_expired`).
 *
 * Check whether the create happened, or resend it under {@link idempotencyKey}
 * (the value the request sent). Never retryable. A {@link BasecampError} whose
 * `code` is `api_error` (exit code 7), as these statuses always mapped, so
 * existing handling of a 409 or 410 still sees it; match it by class.
 */
export class OutcomeUnknownError extends BasecampError {
  declare readonly idempotencyKey: string;
  declare readonly httpStatus: number;

  constructor(
    message: string,
    idempotencyKey: string,
    httpStatus: number,
    options?: Pick<BasecampErrorOptions, "hint" | "requestId" | "retryAfter">,
  ) {
    super("api_error", message, {
      hint: "Check whether the create happened, or resend it under the same Idempotency-Key",
      ...options,
      httpStatus,
      retryable: false,
      idempotencyKey,
    });
    this.name = "OutcomeUnknownError";
  }
}

/**
 * The `Idempotency-Key` each response's request sent as a keyed create,
 * recorded at the send boundary from the headers actually sent, so the
 * status mapper can name it on the error (SPEC §13).
 */
const keyedResponses = new WeakMap<Response, string>();

/** Records that `response` answered a keyed create that sent `key`. Returns the response. */
export function noteIdempotencyKey(response: Response, key: string | null | undefined): Response {
  if (key) keyedResponses.set(response, key);
  return response;
}

/** The key the request `response` answered sent as a keyed create, if it was one. */
export function idempotencyKeyOf(response: Response): string | undefined {
  return keyedResponses.get(response);
}

/**
 * Adds a keyed create's `key` to `error`, the error it failed with, when that
 * is the SDK's own and carries none yet (the same instance, which keeps its
 * type and code). Anything else passes as it is.
 */
export function withIdempotencyKey<T>(error: T, key: string | null | undefined): T {
  if (key && error instanceof BasecampError && error.idempotencyKey === undefined) {
    Object.defineProperty(error, "idempotencyKey", { value: key, enumerable: true, configurable: true });
  }
  return error;
}

/**
 * A keyed create's transport failure, as the network error carrying the key
 * it sent (SPEC §13 "The key on an ambiguous failure"), its cause kept. Not
 * retryable: a blind resend duplicates on a server that does not honour keys,
 * so only a resend under this key, to one that does, is safe. The caller's
 * own cancellation passes through as it is; the client's request timeout is
 * a lost answer like any other. The SDK's own error gains the key.
 */
export function keyedTransportError(error: unknown, key: string | null, callerSignal: AbortSignal | undefined): unknown {
  if (!key || callerSignal?.aborted) return error;
  if (error instanceof BasecampError) return withIdempotencyKey(error, key);
  const cause = error instanceof Error ? error : new Error(renderThrown(error), { cause: error });
  const timedOut = error instanceof DOMException && (error.name === "TimeoutError" || error.name === "AbortError");
  return new BasecampError("network", timedOut ? "The request timed out" : `Network error: ${cause.message}`, {
    cause,
    retryable: false,
    idempotencyKey: key,
    hint: "The create may or may not have happened: check, or resend it under the same Idempotency-Key",
  });
}

/**
 * A keyed create's failure after its 2xx arrived, as the error carrying the
 * key that request sent (SPEC §13 "Support, per origin": a response whose
 * body fails is an answer lost). A body that would not parse is the
 * malformed-response `api_error`, not retryable, its parse error kept as the
 * cause; a body that failed partway is a lost answer, as
 * {@link keyedTransportError} gives it; the SDK's own error (a decode
 * refusal) gains the key. Nothing is resent or probed for: only the key is
 * carried.
 */
export function keyedBodyFailure(error: unknown, key: string, callerSignal: AbortSignal | undefined): unknown {
  if (typeof error === "object" && error !== null && (error as { name?: unknown }).name === "SyntaxError") {
    return new BasecampError("api_error", truncateErrorMessage(`Failed to parse response: ${(error as Error).message}`), {
      cause: error as Error,
      retryable: false,
      idempotencyKey: key,
      hint: "The create may have happened: check, or resend it under the same Idempotency-Key",
    });
  }
  return keyedTransportError(error, key, callerSignal);
}

/**
 * A template copy requires confirmation before granting project access to these people.
 */
export class PeopleConfirmationRequiredError extends BasecampError {
  readonly people: TemplateLibraryConfirmationPerson[];

  constructor(
    message: string,
    people: TemplateLibraryConfirmationPerson[],
    options?: Omit<BasecampErrorOptions, "retryable">,
  ) {
    super("validation", message, { ...options, retryable: false });
    this.name = "PeopleConfirmationRequiredError";
    this.people = people;
  }

  override toJSON(): Record<string, unknown> {
    return { ...super.toJSON(), people: this.people };
  }
}

/**
 * An update carried the `content_version` of a read, and the message or
 * document has been edited since (HTTP 409, BC3 #15108). Nothing was saved.
 *
 * Read the record again, reapply the change to what is there now, and send that
 * read's version. Do not resend the same update with {@link contentVersion}:
 * that overwrites the edit the conflict protected.
 */
export class ContentVersionConflictError extends BasecampError {
  /** The version Basecamp holds now. */
  readonly contentVersion: string;

  constructor(message: string, contentVersion: string, options?: Omit<BasecampErrorOptions, "retryable">) {
    super("api_error", message, { httpStatus: 409, ...options, retryable: false });
    this.name = "ContentVersionConflictError";
    this.contentVersion = contentVersion;
  }

  override toJSON(): Record<string, unknown> {
    return { ...super.toJSON(), contentVersion: this.contentVersion };
  }
}

/**
 * Factory functions for creating common error types.
 *
 * @example
 * ```ts
 * // Create an auth error
 * throw Errors.auth("Token expired");
 *
 * // Create a not found error
 * throw Errors.notFound("Todo", 12345);
 *
 * // Create a rate limit error with retry info
 * throw Errors.rateLimit(30);
 * ```
 */
export const Errors = {
  /**
   * Creates an authentication error (401).
   */
  auth: (hint?: string, cause?: Error): BasecampError =>
    new BasecampError("auth_required", "Authentication required", {
      hint: hint ?? "Check your access token or refresh it if expired",
      httpStatus: 401,
      cause,
    }),

  /**
   * Creates a forbidden error (403).
   */
  forbidden: (hint?: string, cause?: Error): BasecampError =>
    new BasecampError("forbidden", "Access denied", {
      hint: hint ?? "You do not have permission to access this resource",
      httpStatus: 403,
      cause,
    }),

  /**
   * Creates a not found error (404).
   */
  notFound: (resource: string, id?: number | string): BasecampError =>
    new BasecampError(
      "not_found",
      id ? `${resource} ${id} not found` : `${resource} not found`,
      { httpStatus: 404 }
    ),

  /**
   * Creates a rate limit error (429).
   */
  rateLimit: (retryAfter?: number, cause?: Error): BasecampError =>
    new BasecampError("rate_limit", "Rate limit exceeded", {
      retryable: true,
      httpStatus: 429,
      hint: retryAfter ? `Retry after ${retryAfter} seconds` : "Please slow down requests",
      retryAfter,
      cause,
    }),

  /**
   * Creates a validation error (400/422).
   */
  validation: (message: string, hint?: string): BasecampError =>
    new BasecampError("validation", message, {
      httpStatus: 400,
      hint,
    }),

  /**
   * Creates an ambiguous match error.
   */
  ambiguous: (resource: string, matches: string[]): BasecampError => {
    const hint = matches.length > 0 && matches.length <= 5
      ? `Did you mean: ${matches.join(", ")}`
      : "Be more specific";
    return new BasecampError("ambiguous", `Ambiguous ${resource}`, { hint });
  },

  /**
   * Creates a network error.
   */
  network: (message: string, cause?: Error): BasecampError =>
    new BasecampError("network", message, {
      retryable: true,
      hint: "Check your network connection",
      cause,
    }),

  /**
   * Creates a usage error — invalid arguments, missing configuration.
   */
  usage: (message: string, hint?: string): BasecampError =>
    new BasecampError("usage", message, { hint }),

  /**
   * Creates a generic API error.
   */
  apiError: (
    message: string,
    httpStatus?: number,
    options?: Pick<BasecampErrorOptions, "hint" | "retryable" | "requestId" | "cause">
  ): BasecampError =>
    new BasecampError("api_error", message, {
      httpStatus,
      ...options,
    }),
};

/**
 * Creates a BasecampError from an HTTP response.
 * Useful for mapping API responses to typed errors.
 */
export async function errorFromResponse(
  response: Response,
  requestId?: string
): Promise<BasecampError> {
  let body: unknown;
  try {
    body = await response.json();
  } catch {
    // Body is not JSON or empty, use status text
    body = undefined;
  }
  return errorFromParsedBody(response, body, requestId);
}

/**
 * Creates a BasecampError from an HTTP response whose body has already been
 * read and parsed (e.g. by openapi-fetch, which consumes the error body before
 * the service layer sees the response — re-reading it would throw and lose the
 * server's message).
 */
export function errorFromParsedBody(
  response: Response,
  body: unknown,
  requestId?: string,
  // The parsed Retry-After, when the caller already holds it: a retry loop
  // hands over the value that governs the sleep it is about to take, so the
  // error §7 step 3i gives on_retry carries that number and not a second
  // parse of an HTTP-date, which can round to one second less across a
  // whole-second boundary. Absent, the header is parsed here.
  retryAfter: number | undefined = parseRetryAfter(response.headers.get("Retry-After"))
): BasecampError {
  const error = mapStatus(response, body, requestId, retryAfter);
  return withIdempotencyKey(error, keyedResponses.get(response));
}

/** The refusals that leave a keyed create's outcome unknown (SPEC §13 "Refusals"). */
function isOutcomeUnknownRefusal(status: number, body: unknown): boolean {
  const code = typeof body === "object" && body !== null ? (body as { code?: unknown }).code : undefined;
  return (status === 409 && (code === "idempotency_outcome_unknown" || code === "idempotency_unreplayable"))
    || (status === 410 && code === "idempotency_key_expired");
}

function mapStatus(response: Response, body: unknown, requestId: string | undefined, retryAfter: number | undefined): BasecampError {
  const httpStatus = response.status;

  // Try to extract error message from the parsed body. The fallback is the
  // fixed code-bearing phrase (SPEC §6 step 5), never response.statusText —
  // the wire reason phrase does not exist under HTTP/2 and is empty for an
  // unregistered code.
  let message = `Request failed (HTTP ${httpStatus})`;
  let serverMessage: string | undefined;
  let hint: string | undefined;
  let fieldErrors: Record<string, string[]> | undefined;
  let confirmationPeople: TemplateLibraryConfirmationPerson[] | undefined;

  // A 3xx's body is not an API error message, and may echo the Location it
  // points at, whose query can be signed: its message is the fixed phrase.
  const redirect = httpStatus >= 300 && httpStatus <= 399;
  if (!redirect && typeof body === "object" && body !== null) {
    if ("error" in body && typeof body.error === "string") {
      // Truncate error messages to prevent information leakage and unbounded memory growth
      serverMessage = truncateErrorMessage(body.error);
      message = serverMessage;
    } else if ("message" in body && typeof body.message === "string") {
      // SPEC §6 step 4: "message" is the fallback for APIs that use it
      // instead of "error".
      serverMessage = truncateErrorMessage(body.message);
      message = serverMessage;
    }
    if ("error_description" in body && typeof body.error_description === "string") {
      hint = truncateErrorMessage(body.error_description);
    }
    if (httpStatus === 400 || httpStatus === 422) {
      fieldErrors = parseFieldErrors(body);
      if (httpStatus === 422) {
        confirmationPeople = parseTemplateLibraryConfirmationPeople(body);
      }
      if (fieldErrors) {
        const flat = flattenFieldErrors(fieldErrors);
        // Appended in parentheses after a top-level message, standing alone
        // otherwise; truncated after flattening so the tail is capped too.
        message = truncateErrorMessage(serverMessage ? `${serverMessage} (${flat})` : flat);
      }
    }
  }

  const key = keyedResponses.get(response);
  if (key !== undefined && isOutcomeUnknownRefusal(httpStatus, body)) {
    return new OutcomeUnknownError(
      serverMessage ?? "The create may or may not have happened",
      key,
      httpStatus,
      { requestId, retryAfter, ...(hint ? { hint } : {}) },
    );
  }

  switch (httpStatus) {
    case 401:
      return new BasecampError("auth_required", message, { httpStatus, hint, requestId, retryAfter });
    case 403:
      return new BasecampError("forbidden", message, { httpStatus, hint, requestId, retryAfter });
    case 404:
      return new BasecampError("not_found", message, { httpStatus, hint, requestId, retryAfter });
    case 429:
      return new BasecampError("rate_limit", message, {
        httpStatus,
        retryable: true,
        retryAfter,
        hint: retryAfter ? `Retry after ${retryAfter} seconds` : hint,
        requestId,
      });
    case 400:
      return new BasecampError("validation", message, { httpStatus, hint, requestId, fieldErrors, retryAfter });
    case 422:
      if (confirmationPeople) {
        return new PeopleConfirmationRequiredError(message, confirmationPeople, {
          httpStatus,
          hint,
          requestId,
          fieldErrors,
          retryAfter,
        });
      }
      return new BasecampError("validation", message, { httpStatus, hint, requestId, fieldErrors, retryAfter });
    case 409: {
      // Another endpoint's 409 (the event feed's) names no content_version and
      // stays a plain api_error.
      const contentVersion = parseContentVersion(body);
      if (contentVersion !== undefined) {
        return new ContentVersionConflictError(message, contentVersion, { httpStatus, hint, requestId, retryAfter });
      }
      return new BasecampError("api_error", message, { httpStatus, retryable: false, hint, requestId, retryAfter });
    }
    case 507:
      // A 5xx status carrying a client fact: the account is out of storage, or
      // at its webhook ceiling. Retrying cannot satisfy it, so this must be
      // decided before the 5xx catch-all below.
      return new BasecampError("limit_exceeded", message, {
        httpStatus,
        retryable: false,
        hint,
        requestId,
        retryAfter,
      });
    case 504:
      // SPEC §6 step 10: a 504 answering only-if-cached is RFC 9111's "nothing
      // stored", not a gateway failure. The request asked not to reach the
      // origin, so a resend cannot change the answer.
      if (onlyIfCachedResponses.has(response)) {
        return new BasecampError("cache_miss", message, {
          httpStatus,
          retryable: false,
          hint: "Nothing is cached for this request; read it with the default cache policy to fetch it.",
          requestId,
          retryAfter,
        });
      }
      return new BasecampError("api_error", message, { httpStatus, retryable: true, hint, requestId, retryAfter });
    default:
      // 5xx errors are retryable
      const retryable = httpStatus >= 500 && httpStatus < 600;
      // retryAfter rides along at every status (SPEC §6 "HTTP Status Mapping
      // Algorithm"): one parse feeds both the retry loop's sleep and this
      // field, so an exhausted 503 reports the wait the origin named.
      return new BasecampError("api_error", message, {
        httpStatus,
        retryable,
        hint,
        requestId,
        retryAfter,
      });
  }
}

function parseContentVersion(body: unknown): string | undefined {
  if (typeof body !== "object" || body === null) return undefined;
  const version = (body as { content_version?: unknown }).content_version;
  return typeof version === "string" && version.length > 0 ? version : undefined;
}

function parseTemplateLibraryConfirmationPeople(
  body: object,
): TemplateLibraryConfirmationPerson[] | undefined {
  const people = (body as { people?: unknown }).people;
  if (!Array.isArray(people) || people.length === 0) return undefined;

  const parsed: TemplateLibraryConfirmationPerson[] = [];
  for (const value of people) {
    if (typeof value !== "object" || value === null || Array.isArray(value)) return undefined;
    const person = value as Record<string, unknown>;
    if (
      typeof person.id !== "number" ||
      !Number.isSafeInteger(person.id) ||
      person.id <= 0 ||
      typeof person.name !== "string" ||
      person.name.length === 0 ||
      typeof person.avatar_url !== "string" ||
      person.avatar_url.length === 0
    ) {
      return undefined;
    }
    parsed.push({ id: person.id, name: person.name, avatarUrl: person.avatar_url });
  }
  return parsed;
}

/**
 * Extracts the field-keyed validation errors map from a parsed error body —
 * the Rails RecordInvalid rendering `{"errors": {"field": ["msg", ...]}}`.
 * Entries whose value is not an array are skipped, non-string elements are
 * dropped, and a map with no usable entries is treated as absent (undefined).
 *
 * A body with no `errors` key falls through to `parseBareFieldErrors` for the
 * unwrapped rendering.
 */
function parseFieldErrors(body: object): Record<string, string[]> | undefined {
  const errors = (body as { errors?: unknown }).errors;
  if (Array.isArray(errors)) return parseRowErrors(errors);
  if (typeof errors !== "object" || errors === null) {
    return parseBareFieldErrors(body);
  }
  // Null prototype so an untrusted field name like "__proto__" becomes an
  // ordinary own property instead of invoking the legacy prototype setter
  // (which would both drop the entry and mutate the map's prototype).
  const fieldErrors: Record<string, string[]> = Object.create(null);
  let found = false;
  for (const [field, value] of Object.entries(errors)) {
    if (!Array.isArray(value)) continue;
    const messages = value.filter((m): m is string => typeof m === "string");
    if (messages.length === 0) continue;
    fieldErrors[field] = messages;
    found = true;
  }
  return found ? fieldErrors : undefined;
}

/**
 * Extracts a row-keyed errors list — the batch-invite rendering
 * `{"errors": [{"email_address": "...", "messages": ["..."]}, ...]}` (SPEC §6
 * step 1b), where each element is one rejected row. Rows are keyed by their
 * `email_address` when it is a non-empty string, else by an integer `index`,
 * else by their position in the list; a repeated key appends. All-or-nothing:
 * one element without a usable `messages` array means this is some other
 * list, and the slot stays absent.
 */
function parseRowErrors(rows: unknown[]): Record<string, string[]> | undefined {
  if (rows.length === 0) return undefined;
  const fieldErrors: Record<string, string[]> = Object.create(null);
  for (const [position, row] of rows.entries()) {
    if (typeof row !== "object" || row === null || Array.isArray(row)) return undefined;
    const { email_address, index, messages } = row as { email_address?: unknown; index?: unknown; messages?: unknown };
    if (!Array.isArray(messages)) return undefined;
    const usable = messages.filter((m): m is string => typeof m === "string" && m.length > 0);
    if (usable.length === 0) return undefined;
    const key =
      typeof email_address === "string" && email_address.length > 0
        ? email_address
        : Number.isInteger(index)
          ? String(index)
          : String(position);
    fieldErrors[key] = [...(fieldErrors[key] ?? []), ...usable];
  }
  return fieldErrors;
}

/**
 * Extracts an unwrapped field map — the `render json: @webhook.errors`
 * rendering, where the whole body is `{"field": ["msg", ...]}`. The gate is
 * all-or-nothing by design (SPEC §6 step 2): with no `errors` key to declare
 * intent, only shape distinguishes a field map from any other JSON object, so
 * a single non-conforming member means this is not one. Returns undefined
 * unless every member is a non-empty array of non-empty strings.
 */
function parseBareFieldErrors(body: object): Record<string, string[]> | undefined {
  if (Array.isArray(body)) return undefined;
  // Only "errors" is structurally reserved (it belongs to step 1). "error" and
  // "message" are not excluded by name: a flat body carries them as strings,
  // which the shape gate below already rejects.
  if ("errors" in body) return undefined;

  const entries = Object.entries(body);
  if (entries.length === 0) return undefined;

  // Null prototype, for the same reason as the wrapped map: field names are
  // data, and "__proto__" must land as an ordinary own property.
  const fieldErrors: Record<string, string[]> = Object.create(null);
  for (const [field, value] of entries) {
    if (!Array.isArray(value) || value.length === 0) return undefined;
    if (!value.every((m) => typeof m === "string" && m.length > 0)) return undefined;
    fieldErrors[field] = value as string[];
  }
  return fieldErrors;
}

/**
 * Flattens a field-keyed errors map as "field: msg1; msg2, other: msg" —
 * fields sorted lexicographically, a field's messages joined with "; ",
 * fields joined with ", ". This shape is shared by all six SDKs; change it
 * everywhere or nowhere.
 */
function flattenFieldErrors(fieldErrors: Record<string, string[]>): string {
  return Object.entries(fieldErrors)
    .sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0))
    .map(([field, messages]) => `${field}: ${messages.join("; ")}`)
    .join(", ");
}

/**
 * `delay-seconds` per RFC 9110: `1*DIGIT`, unsigned ASCII digits and nothing
 * else. A leading sign is malformed (SPEC §6's parsing table), even though an
 * earlier revision accepted one on the precedent of the stdlib integer parsers
 * that do. Surrounding whitespace is trimmed by the caller before the test.
 */
const DELAY_SECONDS = /^\d+$/;

/**
 * SPEC §6 `MAX_RETRY_AFTER_SECONDS`: the value a parsed Retry-After saturates
 * at, in both wire forms. A representability bound pinned once for all six
 * SDKs — the narrowest `retry_after` integer any of them ships, and the same
 * ceiling §16 already names — not a policy cap. Compared against the digit
 * string's width before any conversion, so a 400-digit value never becomes
 * Infinity on its way to the comparison.
 */
export const MAX_RETRY_AFTER_SECONDS = 2_147_483_647;
const MAX_RETRY_AFTER_DIGITS = String(MAX_RETRY_AFTER_SECONDS).length;

function saturateRetryAfter(seconds: number): number {
  return seconds > MAX_RETRY_AFTER_SECONDS ? MAX_RETRY_AFTER_SECONDS : seconds;
}


/**
 * IMF-fixdate per RFC 7231 — `Sun, 06 Nov 1994 08:49:37 GMT`. A shape gate
 * only: `Date.parse` still does the calendar arithmetic below, and still
 * rejects an impossible day or hour by returning NaN.
 *
 * The obsolete RFC 850 and asctime forms are deliberately not accepted. That
 * matches Ruby (`Time.httpdate`) and Swift (`DateFormatter`), but it does NOT
 * make all six agree: Go's `http.ParseTime` takes all three forms, Python's
 * `parsedate_to_datetime` is broadly lenient, and Kotlin's ktor parser takes a
 * family of variants of its own (an earlier revision of this comment claimed
 * Kotlin was strict, which was wrong — `PaginationTest` now pins what it really
 * accepts). So this gate leaves TypeScript stricter than three of the five.
 * Recorded against #775 with the rest of the Retry-After divergence; the
 * direction is the safe one, since a form nobody is permitted to send simply
 * falls through to backoff.
 */
const IMF_FIXDATE =
  /^(?:Mon|Tue|Wed|Thu|Fri|Sat|Sun), \d{2} (?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec) \d{4} \d{2}:\d{2}:\d{2} GMT$/;

/*
 * No timer bound is applied here, deliberately. An earlier revision clamped the
 * parsed value at the largest delay `setTimeout` can serve, which quietly
 * truncated the PUBLIC `BasecampError.retryAfter` — documented as "number of
 * seconds to wait" and taken straight from this function by
 * `errorFromParsedBody` — so a server saying 3000000 was reported to the caller
 * as 2147483, and the hint said so in words. SPEC §6 defines parsing; the
 * platform's timer ceiling is a property of *scheduling* a wait, not of reading
 * the header. It now lives at the two sites that actually call `setTimeout`,
 * via `timerSafeDelayMs` in `retry.ts`.
 */

/**
 * Parses the Retry-After header value (SPEC §6, "Retry-After Parsing
 * Algorithm"): integer seconds when > 0, else an RFC 7231 HTTP-date reduced to
 * `max(0, date - now())` seconds when that is > 0, else `undefined` — which
 * means "no server-directed delay", and every caller falls through to the
 * backoff formula.
 *
 * This is the SDK's ONE implementation of that algorithm. The retry loop
 * (`retry.ts`) and the multipart upload loop (`services/base.ts`) each carried
 * their own `parseInt` copy until #564; both were missing the date branch, and
 * one of them honoured `Retry-After: 0` as a zero-millisecond delay, which
 * collapsed the backoff outright. Exported for those two callers rather than
 * re-derived — it is deliberately NOT re-exported from `index.ts`, so this
 * stays off the package's public surface.
 *
 * Both steps validate the SHAPE of the whole value before converting it,
 * because the JavaScript conversions are far wider than the wire grammar and
 * TypeScript was the only SDK of six that inherited their leniency. `parseInt`
 * reads a prefix, so `120junk` was 120 seconds where `strconv.Atoi`, `int()`,
 * `Integer(exception: false)`, `Int()` and `toIntOrNull()` all reject it; and
 * `Date.parse` accepts ISO-8601, `Jan 1 2099` and a bare year, so a malformed
 * header could name a date centuries out. The two are one fix, not two:
 * tightening step 1 alone would hand `3000junk` to step 2 as the year 3000,
 * turning a 50-minute delay into a ~975-year one.
 */
export function parseRetryAfter(value: string | null): number | undefined {
  if (!value) return undefined;
  const trimmed = value.trim();

  // Step 1 — the whole value as integer seconds, honoured when > 0. The
  // safe-integer bound is not pedantry: a 400-digit value becomes Infinity, and
  // setTimeout CLAMPS an out-of-range delay to 1ms, so the longest possible
  // instruction would become a tight retry loop against a server already
  // answering 429 (SPEC §7's backoff ceiling exists for exactly this).
  if (DELAY_SECONDS.test(trimmed)) {
    const digits = trimmed.replace(/^0+/, "");
    if (digits.length > MAX_RETRY_AFTER_DIGITS) return MAX_RETRY_AFTER_SECONDS;
    const seconds = Number(digits);
    return seconds > 0 ? saturateRetryAfter(seconds) : undefined;
  }

  // Step 2 — an HTTP-date, reduced to the seconds remaining and honoured when
  // that is positive. A past date returns undefined rather than 0: handing back
  // 0 would mean "retry immediately", the opposite instruction. A far-future date
  // yields a correspondingly huge value; bounding it to what a timer can serve
  // is the caller's business, not this function's.
  if (IMF_FIXDATE.test(trimmed)) {
    const date = Date.parse(trimmed);
    if (!isNaN(date)) {
      const diffMs = date - Date.now();
      if (diffMs > 0) {
        return saturateRetryAfter(Math.ceil(diffMs / 1000));
      }
    }
  }

  return undefined;
}

/**
 * Type guard to check if an error is a BasecampError.
 */
export function isBasecampError(error: unknown): error is BasecampError {
  return error instanceof BasecampError;
}

/**
 * Type guard to check if an error is a specific type of BasecampError.
 */
export function isErrorCode(error: unknown, code: ErrorCode): error is BasecampError {
  return isBasecampError(error) && error.code === code;
}

/**
 * A thrown value as text, best-effort: `String` throws for a value with no
 * `toString` (`Object.create(null)`) or one whose conversion throws, and a
 * failure to describe a failure must never replace it. Such a value renders
 * as a fixed phrase; callers keep the value itself as `cause`.
 */
export function renderThrown(value: unknown): string {
  try {
    return String(value);
  } catch {
    return "a thrown value that cannot be rendered as text";
  }
}

/**
 * Renders a value for an error message without ever throwing.
 *
 * An error path must not fail while explaining a failure. `JSON.stringify`
 * raises `TypeError` on a circular structure, and a value can carry a `toJSON`
 * that throws. The type name is always available; the rendering is a bonus,
 * capped per SPEC §9 and dropped if it fails. Internal: not exported from the
 * package index.
 */
export function describeValue(value: unknown): string {
  const kind = value === null ? "null" : Array.isArray(value) ? "array" : typeof value;
  try {
    const rendered = JSON.stringify(value);
    return rendered === undefined ? kind : `${kind} ${truncateErrorMessage(rendered)}`;
  } catch {
    return kind;
  }
}

/**
 * Builds the malformed-response error, with the message capped per SPEC §9.
 *
 * `api_error`, not `usage`: the value arrived in a successful API response, so
 * nothing the caller passed is at fault. Statusless (the transport succeeded,
 * so there is no HTTP status to attribute) and non-retryable, because
 * re-requesting cannot repair a malformed body. Internal: not exported from the
 * package index.
 */
export function malformedResponse(message: string, hint: string): BasecampError {
  return Errors.apiError(truncateErrorMessage(message), undefined, { hint, retryable: false });
}
