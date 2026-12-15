package basecamp

import (
	"context"
	"log/slog"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/projection"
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
// debug lines of WithLogger), and as the otel package records it: its origin,
// then its path as a route (projection.URL). /999/buckets/1/todos/2.json logs
// as /*/buckets/*/todos/*.json, and /999/my/unreads/<sgid> as
// /*/my/unreads/*. RequestInfo.URL itself is left whole for other hooks.
func logURL(rawURL string) string { return projection.URL(rawURL) }

// errorAttrs describes err for the shipped loggers (SlogHooks, and the debug
// lines of WithLogger) without its text (projection.Describe):
//
//   - error_type: err's Go type; for a *url.Error, its cause's type too, as
//     "url.Error / *net.OpError".
//   - error_kind: the SDK's own name for the failure, where it knows one:
//     timeout, canceled or http status; absent otherwise.
//   - error_code: an *Error's code, when it is one of the SDK's codes.
//   - status: the HTTP status the failure carries, when it carries one.
//
// The caller has the error itself: the call returns it, and every hook
// receives it unchanged.
func errorAttrs(err error, status int) []slog.Attr {
	if err == nil {
		return nil
	}
	d := projection.Describe(err, status)
	attrs := []slog.Attr{slog.String("error_type", d.Type)}
	if d.Kind != "" {
		attrs = append(attrs, slog.String("error_kind", d.Kind))
	}
	if d.Code != "" {
		attrs = append(attrs, slog.String("error_code", d.Code))
	}
	if d.Status != 0 {
		attrs = append(attrs, slog.Int("status", d.Status))
	}
	return attrs
}

func init() {
	projection.Register(routeTableJSON, inspectError)
}

// inspectError is what one error of a chain says in the SDK's own terms, for
// projection's walk: ErrExecutorTimeout is a timeout, and an *Error carries
// its status, and its code when that is one of the SDK's codes.
func inspectError(e error) (code string, status int, timeout bool) {
	if e == ErrExecutorTimeout { //nolint:errorlint // one node of a bounded walk
		timeout = true
	}
	if t, ok := e.(*Error); ok && t != nil { //nolint:errorlint // one node of a bounded walk
		status = t.HTTPStatus
		if isErrorCode(t.Code) {
			code = t.Code
		}
	}
	return code, status, timeout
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
