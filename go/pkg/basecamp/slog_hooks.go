package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"log/slog"
	"net/url"
	"strings"
	"sync"
	"time"
)

// SlogHooks is a Hooks implementation that logs to a *slog.Logger.
// It provides structured logging for all SDK operations (both semantic and HTTP).
//
// It logs a request URL as its route (logURL) and an error as its type, kind,
// code and status (errorAttrs), never the error's text or the URL's own path
// values and query. Other hooks receive RequestInfo and errors unchanged.
type SlogHooks struct {
	logger *slog.Logger
	level  slog.Level
}

// Ensure SlogHooks implements Hooks at compile time.
var _ Hooks = (*SlogHooks)(nil)

// SlogHooksOption configures a SlogHooks instance.
type SlogHooksOption func(*SlogHooks)

// WithLevel sets the log level for SlogHooks.
// Default is slog.LevelDebug.
func WithLevel(level slog.Level) SlogHooksOption {
	return func(h *SlogHooks) {
		h.level = level
	}
}

// NewSlogHooks creates a new SlogHooks that logs to the given logger.
// If logger is nil, uses slog.Default().
func NewSlogHooks(logger *slog.Logger, opts ...SlogHooksOption) *SlogHooks {
	if logger == nil {
		logger = slog.Default()
	}
	h := &SlogHooks{
		logger: logger,
		level:  slog.LevelDebug,
	}
	for _, opt := range opts {
		opt(h)
	}
	return h
}

// OnOperationStart logs the start of a semantic SDK operation.
func (h *SlogHooks) OnOperationStart(ctx context.Context, op OperationInfo) context.Context {
	h.logger.Log(ctx, h.level, "basecamp operation start",
		slog.String("service", op.Service),
		slog.String("operation", op.Operation),
		slog.String("resource_type", op.ResourceType),
		slog.Bool("is_mutation", op.IsMutation),
	)
	return ctx
}

// OnOperationEnd logs the completion of a semantic SDK operation.
func (h *SlogHooks) OnOperationEnd(ctx context.Context, op OperationInfo, err error, duration time.Duration) {
	attrs := []slog.Attr{
		slog.String("service", op.Service),
		slog.String("operation", op.Operation),
		slog.Duration("duration", duration),
	}

	if err != nil {
		attrs = append(attrs, errorAttrs(err, 0)...)
		h.logger.LogAttrs(ctx, h.level, "basecamp operation failed", attrs...)
	} else {
		h.logger.LogAttrs(ctx, h.level, "basecamp operation complete", attrs...)
	}
}

// OnRequestStart logs the start of an HTTP request.
func (h *SlogHooks) OnRequestStart(ctx context.Context, info RequestInfo) context.Context {
	h.logger.Log(ctx, h.level, "basecamp request start",
		slog.String("method", info.Method),
		slog.String("url", logURL(info.URL)),
		slog.Int("attempt", info.Attempt),
	)
	return ctx
}

// OnRequestEnd logs the completion of an HTTP request.
func (h *SlogHooks) OnRequestEnd(ctx context.Context, info RequestInfo, result RequestResult) {
	attrs := []slog.Attr{
		slog.String("method", info.Method),
		slog.String("url", logURL(info.URL)),
		slog.Duration("duration", result.Duration),
	}

	if result.Error != nil {
		attrs = append(attrs, errorAttrs(result.Error, result.StatusCode)...)
		attrs = append(attrs, slog.Bool("retryable", result.Retryable))
		h.logger.LogAttrs(ctx, h.level, "basecamp request failed", attrs...)
	} else {
		attrs = append(attrs,
			slog.Int("status", result.StatusCode),
			slog.Bool("from_cache", result.FromCache),
		)
		h.logger.LogAttrs(ctx, h.level, "basecamp request complete", attrs...)
	}
}

// OnRetry logs a retry attempt.
func (h *SlogHooks) OnRetry(ctx context.Context, info RequestInfo, attempt int, err error) {
	attrs := append([]slog.Attr{
		slog.String("method", info.Method),
		slog.String("url", logURL(info.URL)),
		slog.Int("attempt", attempt),
	}, errorAttrs(err, 0)...)
	h.logger.LogAttrs(ctx, h.level, "basecamp request retry", attrs...)
}

// logURL is a request URL as the shipped loggers print it (SlogHooks, and the
// debug lines of WithLogger): its origin, then its path as a route. A path
// segment that, less a trailing ".json", is a literal segment of some route
// in the generated route table is kept; any other is "*", keeping a ".json"
// suffix: /999/buckets/1/todos/2.json logs as /*/buckets/*/todos/*.json, and
// /999/my/unreads/<sgid> as /*/my/unreads/*. A segment the caller or the
// server supplied (an account, an id, a signed global id) never appears, nor
// do the user info, query and fragment. With no route table to read, only the
// origin. RequestInfo.URL itself is left whole for other hooks.
func logURL(rawURL string) string {
	u, err := url.Parse(rawURL)
	if err != nil {
		return "unparsable"
	}
	origin := (&url.URL{Scheme: u.Scheme, Host: u.Host}).String()
	literals := routeLiterals()
	if len(literals) == 0 {
		return origin
	}
	// The path as sent (RawPath, when it differs from Path's default form),
	// so a "/" inside a segment stays inside it. A segment is printed only
	// when it equals a literal, and every literal is plain text.
	path := u.RawPath
	if path == "" {
		path = u.Path
	}
	segments := strings.Split(path, "/")
	for i, segment := range segments {
		if segment == "" {
			continue
		}
		name, suffix := segment, ""
		if strings.HasSuffix(name, ".json") {
			name, suffix = strings.TrimSuffix(name, ".json"), ".json"
		}
		if _, ok := literals[name]; !ok {
			segments[i] = "*" + suffix
		}
	}
	return origin + strings.Join(segments, "/")
}

// routeLiterals is the set of literal path segments across the generated route
// table (url-routes.json): what logURL may print of a path.
var routeLiterals = sync.OnceValue(func() map[string]struct{} {
	literals := map[string]struct{}{}
	var table routeTable
	if err := json.Unmarshal(routeTableJSON, &table); err != nil {
		return literals
	}
	for _, route := range table.Routes {
		for _, segment := range strings.Split(route.Pattern, "/") {
			segment = strings.TrimSuffix(segment, ".json")
			if segment != "" && !strings.ContainsAny(segment, "{}") {
				literals[segment] = struct{}{}
			}
		}
	}
	return literals
})

// errorAttrs describes err for the shipped loggers (SlogHooks, and the debug
// lines of WithLogger) without its text: an error's text can carry a
// credential (a signed global id in a path, a query value, a token a
// transport names) in spellings the SDK cannot reliably find, so none of it
// is logged. What is logged instead:
//
//   - error_type: err's Go type; for a *url.Error, its cause's type too, as
//     "url.Error / *net.OpError". Its Op is never printed: a transport of the
//     caller's can build a *url.Error with any Op.
//   - error_kind: the SDK's own name for the failure, where it knows one
//     (see errorKind); absent otherwise.
//   - error_code: an *Error's code, when it is one of the SDK's codes.
//   - status: the HTTP status the failure carries, when it carries one.
//
// The caller has the error itself: the call returns it, and every hook
// receives it unchanged.
func errorAttrs(err error, status int) []slog.Attr {
	if err == nil {
		return nil
	}
	kind, code, errStatus := errorKind(err)
	if status == 0 {
		status = errStatus
	}
	attrs := []slog.Attr{slog.String("error_type", errorType(err))}
	if kind != "" {
		attrs = append(attrs, slog.String("error_kind", kind))
	}
	if code != "" {
		attrs = append(attrs, slog.String("error_code", code))
	}
	if status != 0 {
		attrs = append(attrs, slog.Int("status", status))
	}
	return attrs
}

// errorType is err's Go type, and for a *url.Error its cause's type.
func errorType(err error) string {
	if e, ok := err.(*url.Error); ok && e != nil { //nolint:errorlint // the top-level type is what is named
		return fmt.Sprintf("url.Error / %T", e.Err)
	}
	return fmt.Sprintf("%T", err)
}

// Kinds of failure errorKind names.
const (
	errorKindCanceled   = "canceled"
	errorKindTimeout    = "timeout"
	errorKindHTTPStatus = "http status"
)

// errorWalkLimit bounds how many errors errorKind looks at: an error's chain
// is the caller's to build, and may be cyclic.
const errorWalkLimit = 16

// errorKind is the SDK's name for err's failure, and an *Error's code and
// status, from a walk of at most errorWalkLimit errors through Unwrap. It
// compares against the SDK's own sentinels and types alone, and calls no
// caller-defined Is or As method (errors.Is and errors.As do, and follow an
// Unwrap chain without limit), so a cyclic or self-exposing error ends it.
// Timeout is asked only of a leaf, an error that unwraps to nothing (no
// Unwrap, or one that returns nil, as a *net.DNSError's usually does): a
// wrapper's Timeout may ask its cause in turn (*url.Error's does), without
// limit. A
// panic in a caller's method ends the walk with what it found. The first
// kind found in this order wins: canceled, timeout, http status.
func errorKind(err error) (kind, code string, status int) {
	var canceled, timeout bool
	func() {
		defer func() { _ = recover() }()
		queue := []error{err}
		for seen := 0; len(queue) > 0 && seen < errorWalkLimit; seen++ {
			e := queue[0]
			queue = queue[1:]
			if e == nil {
				continue
			}
			switch e {
			case context.Canceled:
				canceled = true
			case context.DeadlineExceeded, ErrExecutorTimeout:
				timeout = true
			}
			if t, ok := e.(*Error); ok && t != nil { //nolint:errorlint // one node of a bounded walk
				if status == 0 && t.HTTPStatus != 0 {
					status = t.HTTPStatus
				}
				if code == "" && isErrorCode(t.Code) {
					code = t.Code
				}
			}
			leaf := true
			switch u := e.(type) { //nolint:errorlint // one node of a bounded walk
			case interface{ Unwrap() error }:
				if cause := u.Unwrap(); cause != nil {
					queue = append(queue, cause)
					leaf = false
				}
			case interface{ Unwrap() []error }:
				if members := u.Unwrap(); len(members) > 0 {
					queue = append(queue, members[:min(len(members), errorWalkLimit)]...)
					leaf = false
				}
			}
			if t, ok := e.(interface{ Timeout() bool }); ok && leaf && t.Timeout() {
				timeout = true
			}
		}
	}()
	switch {
	case canceled:
		kind = errorKindCanceled
	case timeout:
		kind = errorKindTimeout
	case status != 0:
		kind = errorKindHTTPStatus
	}
	return kind, code, status
}

// isErrorCode reports whether code is one of the SDK's error codes: an
// *Error's Code is a string anyone can fill.
func isErrorCode(code string) bool {
	switch code {
	case CodeUsage, CodeNotFound, CodeAuth, CodeForbidden, CodeRateLimit,
		CodeNetwork, CodeAPI, CodeValidation, CodeAmbiguous, CodeLimitExceeded,
		CodeCacheMiss:
		return true
	}
	return false
}
