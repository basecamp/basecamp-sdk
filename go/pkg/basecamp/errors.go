// Package basecamp provides a Go SDK for the Basecamp API.
package basecamp

import (
	"errors"
	"fmt"
)

// Resilience errors for circuit breaker, bulkhead, and rate limiting.
var (
	// ErrCircuitOpen is returned when the circuit breaker is open.
	ErrCircuitOpen = errors.New("circuit breaker is open")
	// ErrBulkheadFull is returned when the bulkhead has no available slots.
	ErrBulkheadFull = errors.New("bulkhead is full")
	// ErrRateLimited is returned when the rate limiter rejects a request.
	ErrRateLimited = errors.New("rate limit exceeded")
)

// Error codes for API responses.
const (
	CodeUsage      = "usage"
	CodeNotFound   = "not_found"
	CodeAuth       = "auth_required"
	CodeForbidden  = "forbidden"
	CodeRateLimit  = "rate_limit"
	CodeNetwork    = "network"
	CodeAPI        = "api_error"
	CodeValidation = "validation"
	CodeAmbiguous  = "ambiguous"
	// CodeLimitExceeded is a 507: an account limit blocks the request (file
	// storage, webhooks). Not retryable — no backoff can satisfy a plan limit.
	CodeLimitExceeded = "limit_exceeded"
	// CodeCacheMiss is a cache-only read that found nothing: a request
	// executor's ErrCacheMiss, or a 504 answering a request whose
	// Cache-Control carried only-if-cached (SPEC §6, §13 "Request Executor").
	// Not retryable — the request asked not to reach the origin.
	CodeCacheMiss = "cache_miss"
	// CodeOutcomeUnknown is a create the server refused to run under its
	// Idempotency-Key because an earlier attempt's outcome is unknown, can't
	// be replayed, or the key is older than the server's window (SPEC §13
	// "Refusals"): it may or may not have happened. Never retryable; the
	// error carries the key in IdempotencyKey. Not a §6 status mapping.
	CodeOutcomeUnknown = "outcome_unknown"
)

// Exit codes for CLI tools.
const (
	ExitOK         = 0  // Success
	ExitUsage      = 1  // Invalid arguments or flags
	ExitNotFound   = 2  // Resource not found
	ExitAuth       = 3  // Not authenticated
	ExitForbidden  = 4  // Access denied (scope issue)
	ExitRateLimit  = 5  // Rate limited (429)
	ExitNetwork    = 6  // Connection/DNS/timeout error
	ExitAPI        = 7  // Server returned error
	ExitAmbiguous  = 8  // Multiple matches for name
	ExitValidation = 9  // Validation error (422)
	ExitLimit      = 10 // Account limit reached (507)
	ExitCacheMiss  = 11 // A cache-only read found nothing
)

// requestIDHeader is the response header carrying the server-issued request ID.
const requestIDHeader = "X-Request-Id"

// Error is a structured error with code, message, and optional hint.
type Error struct {
	Code    string
	Message string
	Hint    string
	// FieldErrors carries the field-keyed messages from a validation (400/422)
	// body — either {"errors": {"field": ["msg", ...]}}, the Rails
	// RecordInvalid rendering, or the same map with no wrapper at all
	// ({"field": ["msg", ...]}), which some controllers emit. Nil for every
	// other error shape. The flattened form is also folded into Message; this
	// slot preserves the raw, untruncated per-field messages.
	FieldErrors map[string][]string
	HTTPStatus  int
	Retryable   bool
	// RetryAfter is the server-specified delay in seconds from the response's
	// Retry-After header, resolved from either wire form (delta-seconds or
	// HTTP-date) and carried at every status (SPEC §6). Zero when the server
	// named no delay. The GET retry loop sleeps this instead of its backoff
	// curve when it is positive; callers that give up and reschedule the work
	// themselves read it off the returned error.
	//
	// Never negative, and never large enough that `time.Duration(RetryAfter) *
	// time.Second` overflows: both doors onto the field — the wire parser and
	// ErrRateLimit — run it through clampRetryAfterSeconds.
	RetryAfter int
	// OAuthError is the RFC 6749 §5.2 `error` code an OAuth token or device
	// authorization endpoint refused with — "invalid_grant",
	// "too_many_requests" — so a caller acts on the server's own verdict
	// rather than on Message. Empty for every other error, and for a refusal
	// whose body named no code (SPEC §16).
	OAuthError string
	// OAuthErrorDescription is the RFC 6749 §5.2 `error_description` beside
	// OAuthError, as the message renders it (truncated, never any other part
	// of the body — SPEC §9). Empty when the refusal named none.
	OAuthErrorDescription string
	RequestID             string
	Cause                 error
	// IdempotencyKey is the Idempotency-Key a POST that is not idempotent
	// sent, the caller's or the one the SDK minted, on the error it failed
	// with: a person, an agent or an outbox resending the create by hand
	// within the server's window resends it under this key (SPEC §13
	// "Idempotency Keys"). Empty on every other request's error, and on an
	// error an app's executor returned, which passes through as itself.
	IdempotencyKey string
}

// PeopleConfirmationRequiredError reports the people who need destination-project access before a template copy can start.
type PeopleConfirmationRequiredError struct {
	ValidationError *Error
	People          []TemplateLibraryConfirmationPerson
}

// Error returns the validation message supplied by Basecamp.
func (e *PeopleConfirmationRequiredError) Error() string {
	return e.ValidationError.Error()
}

// Unwrap exposes the canonical validation error for errors.Is and errors.As.
func (e *PeopleConfirmationRequiredError) Unwrap() error {
	return e.ValidationError
}

// ContentVersionConflictError is the 409 for an update that carried the
// ContentVersion of a read, when the message, document or comment has been
// edited since (BC3 #15108, #15264). Nothing was saved.
//
// Read the record again, reapply the change to what is there now, and send that
// read's ContentVersion. Do not resend the same request with ContentVersion
// below: that overwrites the edit the conflict protected.
type ContentVersionConflictError struct {
	// Err is the canonical SDK error (code api_error, HTTPStatus 409).
	Err *Error
	// ContentVersion is the version Basecamp holds now.
	ContentVersion string
}

// Error returns the server's message.
func (e *ContentVersionConflictError) Error() string { return e.Err.Error() }

// Unwrap exposes the canonical error for errors.Is and errors.As.
func (e *ContentVersionConflictError) Unwrap() error { return e.Err }

// Error implements the error interface.
func (e *Error) Error() string {
	if e.Hint != "" {
		return fmt.Sprintf("%s: %s", e.Message, e.Hint)
	}
	return e.Message
}

// Unwrap returns the underlying cause for errors.Is/As support.
func (e *Error) Unwrap() error {
	return e.Cause
}

// withRequestID returns a shallow copy of the error with RequestID set.
// Returns the receiver unchanged when it is nil or when requestID is empty.
func (e *Error) withRequestID(requestID string) *Error {
	if e == nil || requestID == "" {
		return e
	}
	errCopy := *e
	errCopy.RequestID = requestID
	return &errCopy
}

// withHTTPStatus returns a shallow copy of the error carrying the HTTP status
// that answered. The exported constructors it pairs with (ErrNotFound,
// ErrAuth) stay statusless for the errors the SDK reaches without a response.
func (e *Error) withHTTPStatus(status int) *Error {
	if e == nil {
		return nil
	}
	errCopy := *e
	errCopy.HTTPStatus = status
	return &errCopy
}

// withRetryAfter returns a copy carrying the delay a Retry-After header names,
// parsed per SPEC §6. Every status-mapped error carries it (SPEC §6 "HTTP
// Status Mapping Algorithm"), not only the ones a retry loop reads it off, so
// a caller rescheduling the work themselves sees what the origin said whatever
// the status. A header that names no delay leaves the error untouched.
func (e *Error) withRetryAfter(header string) *Error {
	retryAfter := parseRetryAfter(header)
	if e == nil || retryAfter == 0 {
		return e
	}
	errCopy := *e
	errCopy.RetryAfter = retryAfter
	return &errCopy
}

// ExitCode returns the appropriate exit code for this error.
func (e *Error) ExitCode() int {
	return ExitCodeFor(e.Code)
}

// ExitCodeFor returns the exit code for a given error code.
func ExitCodeFor(code string) int {
	switch code {
	case CodeUsage:
		return ExitUsage
	case CodeNotFound:
		return ExitNotFound
	case CodeAuth:
		return ExitAuth
	case CodeForbidden:
		return ExitForbidden
	case CodeRateLimit:
		return ExitRateLimit
	case CodeNetwork:
		return ExitNetwork
	case CodeAPI:
		return ExitAPI
	case CodeValidation:
		return ExitValidation
	case CodeAmbiguous:
		return ExitAmbiguous
	case CodeLimitExceeded:
		return ExitLimit
	case CodeCacheMiss:
		return ExitCacheMiss
	case CodeOutcomeUnknown:
		return ExitAPI
	default:
		return ExitAPI
	}
}

// ErrUsage creates a usage error.
func ErrUsage(msg string) *Error {
	return &Error{Code: CodeUsage, Message: msg}
}

// ErrUsageHint creates a usage error with a hint.
func ErrUsageHint(msg, hint string) *Error {
	return &Error{Code: CodeUsage, Message: msg, Hint: hint}
}

// ErrNotFound creates a not-found error.
func ErrNotFound(resource, identifier string) *Error {
	return &Error{
		Code:    CodeNotFound,
		Message: fmt.Sprintf("%s not found: %s", resource, identifier),
	}
}

// ErrNotFoundHint creates a not-found error with a hint.
func ErrNotFoundHint(resource, identifier, hint string) *Error {
	return &Error{
		Code:    CodeNotFound,
		Message: fmt.Sprintf("%s not found: %s", resource, identifier),
		Hint:    hint,
	}
}

// ErrAuth creates an authentication error.
func ErrAuth(msg string) *Error {
	return &Error{
		Code:    CodeAuth,
		Message: msg,
	}
}

// ErrForbidden creates a forbidden error.
func ErrForbidden(msg string) *Error {
	return &Error{
		Code:       CodeForbidden,
		Message:    msg,
		HTTPStatus: 403,
	}
}

// ErrForbiddenScope creates a forbidden error due to insufficient scope.
func ErrForbiddenScope() *Error {
	return &Error{
		Code:       CodeForbidden,
		Message:    "Access denied: insufficient scope",
		Hint:       "Re-authenticate with full scope",
		HTTPStatus: 403,
	}
}

// ErrRateLimit creates a rate-limit error.
func ErrRateLimit(retryAfter int) *Error {
	// Normalize before either the hint or the field reads it. This is an
	// exported constructor taking a bare int, so it is the one door onto
	// RetryAfter that the wire parser does not guard: a negative value would
	// contradict the field's documented "zero means no delay", and a value
	// whose seconds→Duration conversion overflows would make the retry loop
	// wait a negative delay, i.e. not wait at all. The hint already treated
	// non-positive as absent; now the field agrees with it.
	retryAfter = clampRetryAfterSeconds(int64(retryAfter))

	hint := "Try again later"
	if retryAfter > 0 {
		hint = fmt.Sprintf("Try again in %d seconds", retryAfter)
	}
	return &Error{
		Code:       CodeRateLimit,
		Message:    "Rate limited",
		Hint:       hint,
		HTTPStatus: 429,
		Retryable:  true,
		RetryAfter: retryAfter,
	}
}

// ErrNetwork creates a network error.
func ErrNetwork(cause error) *Error {
	return &Error{
		Code:      CodeNetwork,
		Message:   "Network error",
		Hint:      cause.Error(),
		Retryable: true,
		Cause:     cause,
	}
}

// ErrAPI creates an API error with an HTTP status code.
func ErrAPI(status int, msg string) *Error {
	return &Error{
		Code:       CodeAPI,
		Message:    msg,
		HTTPStatus: status,
	}
}

// ErrAmbiguous creates an ambiguous match error.
func ErrAmbiguous(resource string, matches []string) *Error {
	hint := "Be more specific"
	if len(matches) > 0 && len(matches) <= 5 {
		hint = fmt.Sprintf("Did you mean: %v", matches)
	}
	return &Error{
		Code:    CodeAmbiguous,
		Message: fmt.Sprintf("Ambiguous %s", resource),
		Hint:    hint,
	}
}

// AsError attempts to convert an error to an *Error.
// If the error is not an *Error, it wraps it in one.
func AsError(err error) *Error {
	if e, ok := errors.AsType[*Error](err); ok {
		return e
	}
	return &Error{
		Code:    CodeAPI,
		Message: err.Error(),
		Cause:   err,
	}
}
