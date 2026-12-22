package basecamp

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"math"
	"net/http"
	"net/url"
	"sort"
	"strconv"
	"strings"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
	"github.com/basecamp/basecamp-sdk/go/pkg/types"
)

// dateString renders a generated calendar date (format: date) for a wrapper's
// string field. nil and the zero Date both render as "", never "0001-01-01":
// the wrapper fields are omitempty strings, and an absent date must stay
// absent when the wrapper is re-encoded.
func dateString(d *types.Date) string {
	if d == nil {
		return ""
	}
	return d.String()
}

// requestDate parses a caller's YYYY-MM-DD for a request body whose generated
// member is a types.Date. "" is refused too: ParseDate reads it as the zero
// Date, which would marshal as null, so a required date can never silently
// become "date": null. Anything refused is a usage error naming the field,
// raised before a request is sent. The parsed Date re-renders the identical
// string, since ParseDate accepts only the zero-padded layout.
func requestDate(field, s string) (types.Date, error) {
	d, err := types.ParseDate(s)
	if err != nil || d.IsZero() {
		return types.Date{}, ErrUsage(fmt.Sprintf("%s must be a date in YYYY-MM-DD format (got %q)", field, s))
	}
	return d, nil
}

// optionalRequestDate is requestDate for an optional member: "" leaves it nil
// (omitted), anything else must parse.
func optionalRequestDate(field, s string) (*types.Date, error) {
	if s == "" {
		return nil, nil
	}
	d, err := requestDate(field, s)
	if err != nil {
		return nil, err
	}
	return &d, nil
}

// marshalBody encodes a map as JSON and returns an io.Reader suitable for the
// generated client's *WithBodyWithResponse methods. It returns a *bytes.Reader
// so net/http snapshots it into req.GetBody, which the generated client's
// doWithRetry uses to replay the body across retry attempts (these SDK-owned
// serialized bodies must stay retryable — see the naturally-idempotent PUT/
// DELETE conformance case).
//
// This is the marshaling seam of the SPEC §18 rule 1 carve-out, and its
// client list is deliberately short: each sends a clear spelled with "" that
// the generated member cannot produce (#653):
//
//   - CardsService.UpdateVerbatim  ("due_on": "" clear)
//   - CardStepsService.Update      ("due_on": "" clear)
//   - MessagesService.Update       ("category_id": "" clear)
//   - TodosService.Replace and Edit ("due_on"/"starts_on": "" clears;
//     withExplicitTodoClears, todoPartialBody)
//
// A *types.Date has three spellings — absent (nil pointer), null (zero Date),
// and a real date — and a *int64 category_id has two — absent (nil) and an
// integer; none of them is "". Null is never the clear: it would violate the
// §18 body-compaction rule. For the two due_on clears the "" spelling is the
// one all six SDKs send identically (five strip nulls before the wire). The
// category_id clear follows the same rule: the spec marks it
// x-basecamp-clearable, Rust's generated request spells it, and the other
// generated SDKs still type it as an integer. BC3 blank-casts "" to nil in
// both cases (basecamp/bc3#12521). TestDatePointerCannotSpellEmptyDueOnClear
// proves that exhaustion for the date clears.
//
// Every other caller builds its generated request type (marshalJSON), a
// partial update its generated <Op>PartialRequestContent; a new caller needs
// a wire encoding the generated type provably cannot express.
func marshalBody(m map[string]any) (io.Reader, error) {
	return marshalJSON(m)
}

// marshalJSON encodes a request body, typically a generated request type, as
// JSON for the generated client's *WithBodyWithResponse methods, as a
// *bytes.Reader so the body stays replayable across retries (see marshalBody).
func marshalJSON(v any) (io.Reader, error) {
	b, err := json.Marshal(v)
	if err != nil {
		return nil, fmt.Errorf("failed to marshal request body: %w", err)
	}
	return bytes.NewReader(b), nil
}

// checkResponse converts HTTP response errors to SDK errors for non-2xx responses.
// Used by all service methods that call the generated client.
// The body parameter is the raw response body bytes (already read by the generated
// client). If the body contains a JSON object with an "error" key, that message is
// used instead of the generic default.
func checkResponse(resp *http.Response, body []byte) error {
	if resp == nil {
		return nil
	}
	if resp.StatusCode >= 200 && resp.StatusCode < 300 {
		// A FreshnessRequire read the server did not confirm fresh fails
		// here, after its response was captured and before anything decodes
		// it (SPEC §13 "Read-Your-Writes Tokens").
		return requireFresh(resp.Request, resp.StatusCode, resp.Header)
	}
	// A keyed POST's error carries the key it sent, and its server's
	// refusals of that key map by the body's code (SPEC §13 "Idempotency
	// Keys").
	if key := sentIdempotencyKey(resp.Request); key != "" {
		serverMsg, _, _ := parseErrorBody(body)
		if err := outcomeUnknownError(resp.StatusCode, errorBodyCode(body), serverMsg,
			key, resp.Header.Get(requestIDHeader), parseRetryAfter(resp.Header.Get("Retry-After"))); err != nil {
			return err
		}
		return withIdempotencyKey(statusError(resp, body), key)
	}
	return statusError(resp, body)
}

// statusError is checkResponse's §6 mapping of a status that is not a 2xx.
func statusError(resp *http.Response, body []byte) error {
	requestID := resp.Header.Get(requestIDHeader)
	serverMsg, serverHint, fieldErrors := parseErrorBody(body)
	// Parsed once and carried on every arm (SPEC §6 "HTTP Status Mapping
	// Algorithm"): the retry loops read it off a 429 or 503, and a caller
	// rescheduling the work themselves reads it off whatever came back.
	retryAfter := parseRetryAfter(resp.Header.Get("Retry-After"))

	if generated.IsCacheMissResponse(resp.Request, resp) {
		return errCacheMissStatus(requestID, retryAfter)
	}
	if resp.StatusCode >= 300 && resp.StatusCode < 400 {
		return unfollowedRedirectError(resp, requestID, retryAfter)
	}

	switch resp.StatusCode {
	case http.StatusBadRequest, http.StatusUnprocessableEntity:
		return validationErrorFromBody(serverMsg, serverHint, fieldErrors, resp.StatusCode, requestID, retryAfter, body)
	case http.StatusUnauthorized:
		return &Error{Code: CodeAuth, Message: msgOrDefault(serverMsg, "authentication required"), Hint: serverHint, HTTPStatus: 401, RetryAfter: retryAfter, RequestID: requestID}
	case http.StatusForbidden:
		return &Error{Code: CodeForbidden, Message: msgOrDefault(serverMsg, "access denied"), Hint: serverHint, HTTPStatus: 403, RetryAfter: retryAfter, RequestID: requestID}
	case http.StatusNotFound:
		return &Error{Code: CodeNotFound, Message: msgOrDefault(serverMsg, "resource not found"), Hint: serverHint, HTTPStatus: 404, RetryAfter: retryAfter, RequestID: requestID}
	case http.StatusTooManyRequests:
		return &Error{Code: CodeRateLimit, Message: msgOrDefault(serverMsg, "rate limited - try again later"), Hint: serverHint, HTTPStatus: 429, Retryable: true, RetryAfter: retryAfter, RequestID: requestID}
	case http.StatusInsufficientStorage:
		// A 5xx status carrying a client fact: the account is out of storage, or
		// at its webhook ceiling. Retrying cannot satisfy it, so this must be
		// decided before the 5xx catch-all below.
		return &Error{Code: CodeLimitExceeded, Message: msgOrDefault(serverMsg, "account limit reached"), Hint: serverHint, HTTPStatus: 507, Retryable: false, RetryAfter: retryAfter, RequestID: requestID}
	default:
		retryable := resp.StatusCode >= 500 && resp.StatusCode < 600
		// SPEC §6 step 5: the fixed code-bearing phrase, never resp.Status —
		// the wire reason phrase does not exist under HTTP/2 and a platform's
		// table is empty for an unregistered code.
		apiErr := &Error{Code: CodeAPI, Message: msgOrDefault(serverMsg, fmt.Sprintf("Request failed (HTTP %d)", resp.StatusCode)), Hint: serverHint, HTTPStatus: resp.StatusCode, Retryable: retryable, RetryAfter: retryAfter, RequestID: requestID}
		return withContentVersionConflict(apiErr, body)
	}
}

// rawRefusal answers a 401, 403 or 404 on the raw path with Basecamp's own
// message and hint, each when its body names it, read as checkResponse reads
// them for the generated services, and with fallback's otherwise. Basecamp's
// message also replaces fallback's hint, which guessed at a cause Basecamp
// has now named.
func rawRefusal(resp *http.Response, fallback *Error, requestID string) *Error {
	body, _ := limitedReadAll(resp.Body, MaxErrorBodyBytes)
	serverMsg, serverHint, _ := parseErrorBody(body)
	if serverMsg != "" {
		fallback.Message = serverMsg
		fallback.Hint = serverHint
	}
	if serverHint != "" {
		fallback.Hint = serverHint
	}
	return fallback.withRequestID(requestID).withRetryAfter(resp.Header.Get("Retry-After"))
}

// maxErrorMessageLen caps server error messages to prevent unbounded memory growth.
const maxErrorMessageLen = 500

// parseErrorBody tries to extract "error" (falling back to "message"),
// "error_description", and the field-keyed errors map from a JSON response
// body — either wrapped in an "errors" key or, for the controllers that render
// ActiveModel::Errors with no wrapper, as the body itself. Returns empty values
// if the body is not JSON or missing those keys.
func parseErrorBody(body []byte) (message, hint string, fieldErrors map[string][]string) {
	if len(body) == 0 {
		return "", "", nil
	}
	// Members decode independently (SPEC §6: a key is used only when its
	// value is a string) so a malformed scalar sibling — e.g.
	// {"error": {}, "errors": {...}} — cannot discard a usable field map.
	var parsed struct {
		Error       json.RawMessage `json:"error"`
		Description json.RawMessage `json:"error_description"`
		Message     json.RawMessage `json:"message"`
		Errors      json.RawMessage `json:"errors"`
	}
	if err := json.Unmarshal(body, &parsed); err != nil {
		return "", "", nil
	}
	message = truncate(stringFromRaw(parsed.Error))
	if message == "" {
		// SPEC §6 step 4: "message" is the fallback for APIs that use it
		// instead of "error".
		message = truncate(stringFromRaw(parsed.Message))
	}
	hint = truncate(stringFromRaw(parsed.Description))

	fieldErrors = parseFieldErrors(parsed.Errors)
	if fieldErrors == nil && len(parsed.Errors) == 0 {
		// SPEC §6 step 2: no "errors" wrapper — the body may be the field map
		// itself. A flat {"error": "..."} body needs no exclusion here: its
		// member is a string, which the all-members gate rejects on shape.
		fieldErrors = parseBareFieldErrors(body)
	}
	return message, hint, fieldErrors
}

// parseTemplateLibraryConfirmationPeople decodes a complete people-confirmation projection.
func parseTemplateLibraryConfirmationPeople(body []byte) []TemplateLibraryConfirmationPerson {
	var payload struct {
		People []TemplateLibraryConfirmationPerson `json:"people"`
	}
	if err := json.Unmarshal(body, &payload); err != nil || len(payload.People) == 0 {
		return nil
	}
	for _, person := range payload.People {
		if person.ID <= 0 || person.Name == "" || person.AvatarURL == "" {
			return nil
		}
	}
	return payload.People
}

// stringFromRaw decodes a JSON value as a string, returning "" for absent or
// non-string values.
func stringFromRaw(raw json.RawMessage) string {
	if len(raw) == 0 {
		return ""
	}
	var s string
	if err := json.Unmarshal(raw, &s); err != nil {
		return ""
	}
	return s
}

// parseFieldErrors decodes the field-keyed validation errors map — the Rails
// RecordInvalid rendering {"errors": {"field": ["msg", ...]}}. Entries whose
// value is not an array are skipped, non-string elements are dropped, and a map
// with no usable entries is treated as absent (nil).
//
// Callers reach the unwrapped rendering through parseErrorBody, which falls
// through to parseBareFieldErrors when there is no "errors" key.
func parseFieldErrors(raw json.RawMessage) map[string][]string {
	if len(raw) == 0 {
		return nil
	}
	var rows []json.RawMessage
	if err := json.Unmarshal(raw, &rows); err == nil {
		return parseRowErrors(rows)
	}
	var entries map[string]json.RawMessage
	if err := json.Unmarshal(raw, &entries); err != nil {
		return nil
	}
	fieldErrors := make(map[string][]string, len(entries))
	for field, value := range entries {
		var values []any
		if err := json.Unmarshal(value, &values); err != nil {
			continue
		}
		messages := make([]string, 0, len(values))
		for _, v := range values {
			if s, ok := v.(string); ok {
				messages = append(messages, s)
			}
		}
		if len(messages) > 0 {
			fieldErrors[field] = messages
		}
	}
	if len(fieldErrors) == 0 {
		return nil
	}
	return fieldErrors
}

// parseRowErrors decodes a row-keyed errors list — the batch-invite rendering
// {"errors": [{"email_address": "...", "messages": ["..."]}, ...]} (SPEC §6
// step 1b), one element per rejected row. Rows are keyed by their email_address
// when it is a non-empty string, else by an integer index, else by their
// position in the list; a repeated key appends. All-or-nothing: one element
// without a usable messages array means this is some other list, and the slot
// stays absent (nil).
func parseRowErrors(rows []json.RawMessage) map[string][]string {
	if len(rows) == 0 {
		return nil
	}
	fieldErrors := make(map[string][]string, len(rows))
	for position, raw := range rows {
		// Members decode independently: only "messages" decides whether this
		// is a row list, and a wrong-typed selector falls through to the next
		// one rather than discarding the list.
		var row map[string]json.RawMessage
		if err := json.Unmarshal(raw, &row); err != nil {
			return nil
		}
		var values []any
		if err := json.Unmarshal(row["messages"], &values); err != nil {
			return nil
		}
		messages := make([]string, 0, len(values))
		for _, v := range values {
			if s, ok := v.(string); ok && s != "" {
				messages = append(messages, s)
			}
		}
		if len(messages) == 0 {
			return nil
		}
		key := strconv.Itoa(position)
		var index int64
		switch {
		case stringFromRaw(row["email_address"]) != "":
			key = stringFromRaw(row["email_address"])
		case len(row["index"]) > 0 && json.Unmarshal(row["index"], &index) == nil:
			key = strconv.FormatInt(index, 10)
		}
		fieldErrors[key] = append(fieldErrors[key], messages...)
	}
	return fieldErrors
}

// parseBareFieldErrors decodes an unwrapped field map — the
// `render json: @webhook.errors` rendering, where the whole body is
// {"field": ["msg", ...]}. The gate is all-or-nothing by design (SPEC §6 step
// 2): with no "errors" key to declare intent, only shape distinguishes a field
// map from any other JSON object, so a single non-conforming member means this
// is not one. Returns nil unless every member is a non-empty array of non-empty
// strings.
//
// Only "errors" is structurally reserved (it belongs to step 1). "error" and
// "message" are not excluded by name: a flat body carries them as strings,
// which the shape gate already rejects, so a validated field genuinely named
// "message" is still recognized.
func parseBareFieldErrors(body []byte) map[string][]string {
	var members map[string]json.RawMessage
	if err := json.Unmarshal(body, &members); err != nil || len(members) == 0 {
		return nil
	}
	fieldErrors := make(map[string][]string, len(members))
	for field, raw := range members {
		var elems []any
		// A JSON null decodes into a slice without error, leaving it nil — the
		// length check below is what rejects it.
		if err := json.Unmarshal(raw, &elems); err != nil || len(elems) == 0 {
			return nil
		}
		messages := make([]string, 0, len(elems))
		for _, elem := range elems {
			s, ok := elem.(string)
			if !ok || s == "" {
				return nil
			}
			messages = append(messages, s)
		}
		fieldErrors[field] = messages
	}
	return fieldErrors
}

// flattenFieldErrors renders a field-keyed errors map as
// "field: msg1; msg2, other: msg" — fields sorted lexicographically, a field's
// messages joined with "; ", fields joined with ", ". This shape is shared by
// all six SDKs; change it everywhere or nowhere.
func flattenFieldErrors(fieldErrors map[string][]string) string {
	if len(fieldErrors) == 0 {
		return ""
	}
	fields := make([]string, 0, len(fieldErrors))
	for field := range fieldErrors {
		fields = append(fields, field)
	}
	sort.Strings(fields)
	parts := make([]string, 0, len(fields))
	for _, field := range fields {
		parts = append(parts, field+": "+strings.Join(fieldErrors[field], "; "))
	}
	return strings.Join(parts, ", ")
}

// composeValidationMessage merges the top-level server message with the
// flattened field-keyed errors: appended in parentheses when both are present,
// standing alone when only the field errors are. The composed result is
// truncated after flattening so the appended tail is capped too.
func composeValidationMessage(serverMsg string, fieldErrors map[string][]string) string {
	flat := flattenFieldErrors(fieldErrors)
	switch {
	case flat == "":
		return serverMsg
	case serverMsg == "":
		return truncate(flat)
	default:
		return truncate(serverMsg + " (" + flat + ")")
	}
}

// validationError builds the 400/422 error: the composed message, the raw
// field map, and the hint. Both the generated service layer (checkResponse) and
// the raw Client escape hatch (doRequest) construct it here, so the composition
// rules cannot drift between the two paths.
func validationError(serverMsg, serverHint string, fieldErrors map[string][]string, status int, requestID string) *Error {
	return &Error{
		Code:        CodeValidation,
		Message:     msgOrDefault(composeValidationMessage(serverMsg, fieldErrors), "validation error"),
		Hint:        serverHint,
		FieldErrors: fieldErrors,
		HTTPStatus:  status,
		RequestID:   requestID,
	}
}

func validationErrorFromBody(serverMsg, serverHint string, fieldErrors map[string][]string, status int, requestID string, retryAfter int, body []byte) error {
	validation := validationError(serverMsg, serverHint, fieldErrors, status, requestID)
	validation.RetryAfter = retryAfter
	if status != http.StatusUnprocessableEntity {
		return validation
	}
	people := parseTemplateLibraryConfirmationPeople(body)
	if len(people) == 0 {
		return validation
	}
	return &PeopleConfirmationRequiredError{ValidationError: validation, People: people}
}

// withContentVersionConflict types a 409 whose body names the content_version
// Basecamp holds now (SPEC §6 "Content Version Conflicts"). Any other error,
// another endpoint's 409 included, comes back as it is.
func withContentVersionConflict(err *Error, body []byte) error {
	if err.HTTPStatus != http.StatusConflict {
		return err
	}
	fields, ok := jsonObject(body, "")
	if !ok {
		return err
	}
	version, ok := requiredString(fields, "content_version")
	if !ok || version == "" {
		return err
	}
	return &ContentVersionConflictError{Err: err, ContentVersion: version}
}

// msgOrDefault returns msg if non-empty, otherwise fallback.
func msgOrDefault(msg, fallback string) string {
	if msg != "" {
		return msg
	}
	return fallback
}

// truncate caps s at maxErrorMessageLen bytes. If s exceeds the limit, the
// last 3 bytes are replaced with "..." so the result is at most
// maxErrorMessageLen long (SPEC §9; byte-level truncation may split a
// multi-byte codepoint, which §9 documents as accepted behavior).
func truncate(s string) string {
	if len(s) <= maxErrorMessageLen {
		return s
	}
	return s[:maxErrorMessageLen-3] + "..."
}

// Pointer helpers for the generated-optional-pointer contract (SPEC.md §10):
// generated optional fields are pointers (absence = nil); the hand-written SDK
// surface keeps ergonomic value types where absence collapsing to the zero
// value is acceptable for reads.

// deref safely dereferences an optional-field pointer, returning the zero
// value when the field was absent.
//
// The internal spelling of the exported [Deref], kept as the vocabulary the
// hundreds of existing conversion sites already read in. Forwarding rather than
// reimplementing keeps one definition, so the contract callers get cannot drift
// from the contract this package relies on.
func deref[T any](p *T) T {
	return Deref(p)
}

// omitzero converts a value-typed wrapper option to a generated request's
// optional pointer, preserving omit-when-zero wire behavior: the zero value
// means "not provided" and maps to nil (field omitted on the wire).
func omitzero[T comparable](v T) *T {
	var zero T
	if v == zero {
		return nil
	}
	return &v
}

// clearable is a text member with a separate clear flag, for an update that
// keeps what it omits: clearIt sends "" (and wins), a non-empty value is sent,
// and an empty one is left off the wire.
func clearable(value string, clearIt bool) *string {
	if clearIt {
		empty := ""
		return &empty
	}
	return omitzero(value)
}

// ptr returns a pointer to v, for optional fields where the value — zero
// included — must be sent.
//
// The internal spelling of the exported [Ptr]; see deref for why it forwards
// rather than reimplements.
func ptr[T any](v T) *T {
	return Ptr(v)
}

// mapSlice converts a generated list to its SDK form, preserving the
// difference between an absent list and an empty one. A nil input (the key was
// absent or null) stays nil; a non-nil input — including the empty slice
// encoding/json decodes from a server-sent [] — yields a non-nil slice of the
// same length, so the SDK hands callers [] where the API sent [] and, paired
// with an omitzero tag, marshals it back as [].
//
// Converters whose element conversion is a plain function use this helper;
// the few with inline loop bodies guard with x != nil instead. Neither guards
// with len(x) > 0, which collapsed [] to nil (and then to null, or a dropped
// key, on marshal). empty_lists_test.go holds every converter to this.
func mapSlice[G, T any](in []G, f func(G) T) []T {
	if in == nil {
		return nil
	}
	out := make([]T, len(in))
	for i, g := range in {
		out[i] = f(g)
	}
	return out
}

// intPtrFrom converts an optional generated int32 pointer to the SDK's *int,
// preserving nil. Widening through deref would manufacture a pointer to zero
// and destroy the absence the pointer exists to carry.
//
// Constrained to ~int32 deliberately: int is 32-bit on some Go targets, so
// admitting ~int64 here would silently truncate. Every generated field this
// converts is an int32; a future int64 one needs its own range-checked
// conversion rather than a wider constraint.
func intPtrFrom[T ~int32](p *T) *int {
	if p == nil {
		return nil
	}
	v := int(*p)
	return &v
}

// ListMeta contains pagination metadata from list operations.
type ListMeta struct {
	// TotalCount is the total number of items available (from X-Total-Count header).
	// Zero if the header was not present or could not be parsed.
	TotalCount int `json:"total_count"`
	// Truncated is true when results were capped by MaxPages or Limit, either
	// because more pages are available on the server or because items were
	// dropped within a page due to the limit.
	Truncated bool `json:"truncated"`
}

// pageParam narrows a wrapper's Page option to the *int32 the generated params
// carry. A page number too large to survive the narrowing is a usage error
// rather than a silent wraparound into a negative page on the wire.
//
// The result is a pointer because generated optional query params are pointers
// (#560): nil is absence, and callers only reach here once Page is positive, so
// a successful call always yields a non-nil page.
//
// Under a step 2c probe the page is never sent, so an out-of-range one is
// left out instead of refused (see probingPath).
func pageParam(ctx context.Context, page int) (*int32, error) {
	if probingPath(ctx) && page > math.MaxInt32 {
		return nil, nil
	}
	if page > math.MaxInt32 {
		return nil, ErrUsage("page is out of range")
	}
	return ptr(int32(page)), nil // #nosec G115 -- bounded above by the MaxInt32 guard
}

// hasNextPage reports whether a response advertises a further page.
//
// The page-selected path uses it: a positive Page returns exactly the page the
// caller asked for, and the rel="next" Link this SDK deliberately does not
// follow is what makes that result truncated under SPEC §8's ListMeta ("true
// only when items beyond those returned were available").
func hasNextPage(resp *http.Response) bool {
	if resp == nil {
		return false
	}
	return parseNextLink(resp.Header.Get("Link")) != ""
}

// pageCap reports how many items a page-selected result keeps and whether it
// is truncated.
//
// Page selection returns exactly the page the caller asked for, so the
// per-operation DEFAULT limits (DefaultTodoLimit and friends) must not apply
// here — only a Limit the caller set explicitly, which is the same composition
// max_items has with a pinned page in the other five SDKs (SPEC §8). Truncated
// is true when that cap dropped items, or when the page advertised a further
// page this SDK deliberately did not follow.
func pageCap(count, limit int, resp *http.Response) (keep int, truncated bool) {
	if limit > 0 && count > limit {
		return limit, true
	}
	return count, hasNextPage(resp)
}

// isFirstPageTruncated returns true when items were capped on the first page
// (either the page had more items than limit, or more pages are available).
func isFirstPageTruncated(resp *http.Response, itemCount, limit int) bool {
	if limit <= 0 {
		if resp == nil {
			return false
		}
		return parseNextLink(resp.Header.Get("Link")) != ""
	}
	if itemCount > limit {
		return true
	}
	if resp == nil {
		return false
	}
	return parseNextLink(resp.Header.Get("Link")) != ""
}

// parseTotalCount extracts the total count from X-Total-Count header.
// Returns 0 if the header is missing or cannot be parsed.
func parseTotalCount(resp *http.Response) int {
	if resp == nil {
		return 0
	}
	header := resp.Header.Get("X-Total-Count")
	if header == "" {
		return 0
	}
	count, err := strconv.Atoi(header)
	if err != nil || count < 0 {
		return 0
	}
	return count
}

// unfollowedRedirectError maps a 3xx that answered an API request and was not
// followed (no Location, a hop budget spent, a status the stack doesn't follow,
// or a 304 the SDK's own cache did not revalidate) to api_error (SPEC §13
// "Redirect Handling"). The message names the Location's origin only: its path
// and query may be signed. The body is not read for a message, since a
// redirect page commonly echoes the whole Location.
func unfollowedRedirectError(resp *http.Response, requestID string, retryAfter int) *Error {
	msg := fmt.Sprintf("Request failed (HTTP %d)", resp.StatusCode)
	if origin := redirectOrigin(resp); origin != "" {
		msg += ": redirect to " + origin + " not followed"
	}
	return &Error{Code: CodeAPI, Message: msg, HTTPStatus: resp.StatusCode, RetryAfter: retryAfter, RequestID: requestID}
}

// redirectOrigin is scheme://host[:port] of resp's Location, resolved against
// the request URL; empty when there is none or it doesn't parse.
func redirectOrigin(resp *http.Response) string {
	loc := resp.Header.Get("Location")
	if loc == "" {
		return ""
	}
	u, err := url.Parse(loc)
	if err != nil {
		return ""
	}
	if resp.Request != nil && resp.Request.URL != nil {
		u = resp.Request.URL.ResolveReference(u)
	}
	if u.Scheme == "" || u.Host == "" {
		return ""
	}
	return (&url.URL{Scheme: u.Scheme, Host: u.Host}).String()
}
