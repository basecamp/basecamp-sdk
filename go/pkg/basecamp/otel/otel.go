// Package otel provides OpenTelemetry integration for the Basecamp SDK.
//
// It implements the basecamp.Hooks interface to provide distributed tracing
// and metrics for all HTTP operations.
//
// # Usage
//
//	import (
//	    "github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
//	    basecampotel "github.com/basecamp/basecamp-sdk/go/pkg/basecamp/otel"
//	)
//
//	hooks := basecampotel.NewHooks()
//	client := basecamp.NewClient(cfg, tokenProvider, basecamp.WithHooks(hooks))
package otel

import (
	"context"
	"strconv"
	"strings"
	"time"

	"go.opentelemetry.io/otel"
	"go.opentelemetry.io/otel/attribute"
	"go.opentelemetry.io/otel/codes"
	"go.opentelemetry.io/otel/metric"
	"go.opentelemetry.io/otel/trace"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/projection"
)

const (
	// instrumentationName is the name used for the tracer and meter.
	instrumentationName = "github.com/basecamp/basecamp-sdk/go"

	// Semantic convention attributes for Basecamp operations
	attrBasecampService      = "basecamp.service"
	attrBasecampOperation    = "basecamp.operation"
	attrBasecampResourceType = "basecamp.resource_type"
	attrBasecampIsMutation   = "basecamp.is_mutation"
	attrBasecampMethod       = "basecamp.method"
	attrBasecampURL          = "basecamp.url"
	attrBasecampAttempt      = "basecamp.attempt"
	attrBasecampStatus       = "basecamp.status"
	attrBasecampCached       = "basecamp.cached"
	attrBasecampErrorKind    = "basecamp.error_kind"
	attrBasecampErrorCode    = "basecamp.error_code"
	attrHTTPMethod           = "http.method"
	attrHTTPStatusCode       = "http.status_code"
	attrErrorType            = "error.type"
	attrExceptionType        = "exception.type"
)

// Hooks implements basecamp.Hooks using OpenTelemetry for tracing and metrics.
//
// Spans record a request URL as its route (basecamp.url: the origin, then
// each path segment that isn't a literal of some API route as "*", no query)
// and an error as its type, kind, code and status (error.type,
// basecamp.error_kind, basecamp.error_code, basecamp.status), never the
// error's text or the URL's own path values and query: either can carry a
// credential in spellings the SDK cannot reliably find. The call still returns
// the error, and other hooks receive it and RequestInfo.URL unchanged.
type Hooks struct {
	tracer            trace.Tracer
	meter             metric.Meter
	operationDuration metric.Float64Histogram
	requestDuration   metric.Float64Histogram
	requests          metric.Int64Counter
	retries           metric.Int64Counter
}

// operationSpanKey is the context key for operation spans.
type operationSpanKey struct{}

// Ensure Hooks implements basecamp.Hooks at compile time.
var _ basecamp.Hooks = (*Hooks)(nil)

// Option configures Hooks.
type Option func(*Hooks)

// WithTracerProvider sets a custom TracerProvider.
func WithTracerProvider(tp trace.TracerProvider) Option {
	return func(h *Hooks) {
		h.tracer = tp.Tracer(instrumentationName)
	}
}

// WithMeterProvider sets a custom MeterProvider.
func WithMeterProvider(mp metric.MeterProvider) Option {
	return func(h *Hooks) {
		h.meter = mp.Meter(instrumentationName)
	}
}

// NewHooks creates a new OpenTelemetry-based Hooks implementation.
// Uses the global TracerProvider and MeterProvider by default.
func NewHooks(opts ...Option) *Hooks {
	h := &Hooks{
		tracer: otel.Tracer(instrumentationName),
		meter:  otel.Meter(instrumentationName),
	}

	for _, opt := range opts {
		opt(h)
	}

	// Initialize metrics
	var err error

	h.operationDuration, err = h.meter.Float64Histogram(
		"basecamp.operation.duration",
		metric.WithDescription("Duration of Basecamp SDK operations in seconds"),
		metric.WithUnit("s"),
	)
	if err != nil {
		otel.Handle(err)
	}

	h.requestDuration, err = h.meter.Float64Histogram(
		"basecamp.request.duration",
		metric.WithDescription("Duration of Basecamp HTTP requests in seconds"),
		metric.WithUnit("s"),
	)
	if err != nil {
		otel.Handle(err)
	}

	h.requests, err = h.meter.Int64Counter(
		"basecamp.requests",
		metric.WithDescription("Total number of Basecamp HTTP requests"),
		metric.WithUnit("{request}"),
	)
	if err != nil {
		otel.Handle(err)
	}

	h.retries, err = h.meter.Int64Counter(
		"basecamp.retries",
		metric.WithDescription("Total number of Basecamp request retries"),
		metric.WithUnit("{retry}"),
	)
	if err != nil {
		otel.Handle(err)
	}

	return h
}

// spanKey is the context key for the span.
type spanKey struct{}

// OnOperationStart creates a new span for the semantic SDK operation.
func (h *Hooks) OnOperationStart(ctx context.Context, op basecamp.OperationInfo) context.Context {
	spanName := op.Service + "." + op.Operation
	ctx, span := h.tracer.Start(ctx, spanName,
		trace.WithSpanKind(trace.SpanKindClient),
		trace.WithAttributes(
			attribute.String(attrBasecampService, op.Service),
			attribute.String(attrBasecampOperation, op.Operation),
			attribute.String(attrBasecampResourceType, op.ResourceType),
			attribute.Bool(attrBasecampIsMutation, op.IsMutation),
		),
	)

	if op.ProjectID != 0 {
		span.SetAttributes(attribute.Int64("basecamp.project_id", op.ProjectID))
	}

	if op.ResourceID != 0 {
		span.SetAttributes(attribute.Int64("basecamp.resource_id", op.ResourceID))
	}

	return context.WithValue(ctx, operationSpanKey{}, span)
}

// OnOperationEnd records the operation result and ends the span.
func (h *Hooks) OnOperationEnd(ctx context.Context, op basecamp.OperationInfo, err error, duration time.Duration) {
	span, ok := ctx.Value(operationSpanKey{}).(trace.Span)
	if !ok || span == nil {
		return
	}
	defer span.End()

	if err != nil {
		recordError(span, projection.Describe(err, 0))
	} else {
		span.SetStatus(codes.Ok, "")
	}

	// Record operation duration metric
	if h.operationDuration != nil {
		h.operationDuration.Record(ctx, duration.Seconds(), metric.WithAttributes(
			attribute.String(attrBasecampService, op.Service),
			attribute.String(attrBasecampOperation, op.Operation),
		))
	}
}

// OnRequestStart creates a new span for the HTTP request.
func (h *Hooks) OnRequestStart(ctx context.Context, info basecamp.RequestInfo) context.Context {
	ctx, span := h.tracer.Start(ctx, "basecamp.request",
		trace.WithSpanKind(trace.SpanKindClient),
		trace.WithAttributes(
			attribute.String(attrHTTPMethod, info.Method),
			attribute.String(attrBasecampMethod, info.Method),
			attribute.String(attrBasecampURL, projection.URL(info.URL)),
			attribute.Int(attrBasecampAttempt, info.Attempt),
		),
	)

	return context.WithValue(ctx, spanKey{}, span)
}

// OnRequestEnd records the request result and ends the span.
func (h *Hooks) OnRequestEnd(ctx context.Context, info basecamp.RequestInfo, result basecamp.RequestResult) {
	span, ok := ctx.Value(spanKey{}).(trace.Span)
	if !ok || span == nil {
		return
	}
	defer span.End()

	// Add result attributes
	attrs := []attribute.KeyValue{
		attribute.Bool(attrBasecampCached, result.FromCache),
	}

	if result.StatusCode > 0 {
		attrs = append(attrs, attribute.Int(attrHTTPStatusCode, result.StatusCode))
		attrs = append(attrs, attribute.Int(attrBasecampStatus, result.StatusCode))
	}

	span.SetAttributes(attrs...)

	// Record error if present
	if result.Error != nil {
		recordError(span, projection.Describe(result.Error, result.StatusCode))
	} else {
		span.SetStatus(codes.Ok, "")
	}

	// Record metrics
	metricAttrs := metric.WithAttributes(
		attribute.String(attrHTTPMethod, info.Method),
		attribute.Bool(attrBasecampCached, result.FromCache),
	)

	if h.requestDuration != nil {
		h.requestDuration.Record(ctx, result.Duration.Seconds(), metricAttrs)
	}

	if h.requests != nil {
		statusAttr := attribute.Int(attrHTTPStatusCode, result.StatusCode)
		if result.Error != nil && result.StatusCode == 0 {
			statusAttr = attribute.String("error", "connection_failed")
		}
		h.requests.Add(ctx, 1, metric.WithAttributes(
			attribute.String(attrHTTPMethod, info.Method),
			statusAttr,
		))
	}
}

// OnRetry records a retry attempt.
func (h *Hooks) OnRetry(ctx context.Context, info basecamp.RequestInfo, attempt int, err error) {
	span, ok := ctx.Value(spanKey{}).(trace.Span)
	if ok && span != nil {
		attrs := []attribute.KeyValue{attribute.Int("attempt", attempt)}
		if err != nil {
			attrs = append(attrs, errorAttributes(projection.Describe(err, 0))...)
		}
		span.AddEvent("retry", trace.WithAttributes(attrs...))
	}

	if h.retries != nil {
		h.retries.Add(ctx, 1, metric.WithAttributes(
			attribute.String(attrHTTPMethod, info.Method),
			attribute.Int("attempt", attempt),
		))
	}
}

// errorAttributes are what a span records of an error in place of its text.
func errorAttributes(d projection.Error) []attribute.KeyValue {
	attrs := []attribute.KeyValue{attribute.String(attrErrorType, d.Type)}
	if d.Kind != "" {
		attrs = append(attrs, attribute.String(attrBasecampErrorKind, d.Kind))
	}
	if d.Code != "" {
		attrs = append(attrs, attribute.String(attrBasecampErrorCode, d.Code))
	}
	if d.Status != 0 {
		attrs = append(attrs, attribute.Int(attrBasecampStatus, d.Status))
	}
	return attrs
}

// recordError marks span failed with d: its attributes, an "exception" event
// carrying the error's type alone (span.RecordError would add its text), and
// an Error status described by d's kind, code and status, or else its type.
func recordError(span trace.Span, d projection.Error) {
	span.SetAttributes(errorAttributes(d)...)
	span.AddEvent("exception", trace.WithAttributes(attribute.String(attrExceptionType, d.Type)))
	span.SetStatus(codes.Error, statusDescription(d))
}

// statusDescription is d as a span status description: "timeout",
// "http status, api_error, 503", or the error's type when the SDK knows
// nothing more of it.
func statusDescription(d projection.Error) string {
	var parts []string
	if d.Kind != "" {
		parts = append(parts, d.Kind)
	}
	if d.Code != "" {
		parts = append(parts, d.Code)
	}
	if d.Status != 0 {
		parts = append(parts, strconv.Itoa(d.Status))
	}
	if len(parts) == 0 {
		return d.Type
	}
	return strings.Join(parts, ", ")
}
