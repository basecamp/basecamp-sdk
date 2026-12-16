package otel_test

import (
	"context"
	"fmt"
	"strings"
	"testing"
	"time"

	"go.opentelemetry.io/otel/attribute"
	"go.opentelemetry.io/otel/codes"
	sdkmetric "go.opentelemetry.io/otel/sdk/metric"
	"go.opentelemetry.io/otel/sdk/metric/metricdata"
	sdktrace "go.opentelemetry.io/otel/sdk/trace"
	"go.opentelemetry.io/otel/sdk/trace/tracetest"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/projectiontest"
	basecampotel "github.com/basecamp/basecamp-sdk/go/pkg/basecamp/otel"
)

// recorded is everything one set of Hooks exported: its spans and metrics.
type recorded struct {
	spans   tracetest.SpanStubs
	metrics metricdata.ResourceMetrics
}

// record runs f against Hooks over an in-memory span exporter and a manual
// metric reader, and returns what they recorded.
func record(t *testing.T, f func(*basecampotel.Hooks)) recorded {
	t.Helper()
	exporter := tracetest.NewInMemoryExporter()
	tp := sdktrace.NewTracerProvider(sdktrace.WithSyncer(exporter))
	reader := sdkmetric.NewManualReader()
	mp := sdkmetric.NewMeterProvider(sdkmetric.WithReader(reader))
	defer func() {
		_ = tp.Shutdown(context.Background())
		_ = mp.Shutdown(context.Background())
	}()
	f(basecampotel.NewHooks(basecampotel.WithTracerProvider(tp), basecampotel.WithMeterProvider(mp)))
	var rec recorded
	rec.spans = exporter.GetSpans()
	if err := reader.Collect(context.Background(), &rec.metrics); err != nil {
		t.Fatalf("collecting metrics: %v", err)
	}
	return rec
}

// strings is every string rec carries that a backend would store: each
// span's name, attributes, events (names and attributes) and status
// description, and each metric data point's attributes, each labelled with
// where it came from.
func (rec recorded) strings() []string {
	var out []string
	attrs := func(where string, kvs []attribute.KeyValue) {
		for _, kv := range kvs {
			out = append(out, fmt.Sprintf("%s %s=%s", where, kv.Key, kv.Value.Emit()))
		}
	}
	for _, s := range rec.spans {
		out = append(out, "span name "+s.Name, "span "+s.Name+" status "+s.Status.Description)
		attrs("span "+s.Name, s.Attributes)
		for _, e := range s.Events {
			out = append(out, "span "+s.Name+" event "+e.Name)
			attrs("span "+s.Name+" event "+e.Name, e.Attributes)
		}
		for _, l := range s.Links {
			attrs("span "+s.Name+" link", l.Attributes)
		}
	}
	for _, sm := range rec.metrics.ScopeMetrics {
		for _, m := range sm.Metrics {
			where := "metric " + m.Name
			switch d := m.Data.(type) {
			case metricdata.Histogram[float64]:
				for _, p := range d.DataPoints {
					attrs(where, p.Attributes.ToSlice())
				}
			case metricdata.Sum[int64]:
				for _, p := range d.DataPoints {
					attrs(where, p.Attributes.ToSlice())
				}
			default:
				out = append(out, fmt.Sprintf("%s: unchecked data %T", where, d))
			}
		}
	}
	return out
}

// sum is the total of rec's int64 sum metric name.
func (rec recorded) sum(name string) int64 {
	var n int64
	for _, sm := range rec.metrics.ScopeMetrics {
		for _, m := range sm.Metrics {
			if d, ok := m.Data.(metricdata.Sum[int64]); ok && m.Name == name {
				for _, p := range d.DataPoints {
					n += p.Value
				}
			}
		}
	}
	return n
}

// metricPoints counts the data points rec's metrics carry.
func (rec recorded) metricPoints() int {
	n := 0
	for _, sm := range rec.metrics.ScopeMetrics {
		for _, m := range sm.Metrics {
			switch d := m.Data.(type) {
			case metricdata.Histogram[float64]:
				n += len(d.DataPoints)
			case metricdata.Sum[int64]:
				n += len(d.DataPoints)
			}
		}
	}
	return n
}

// The otel Hooks record no error's text and no URL's path values or query:
// for each of the shared cases (the table SlogHooks runs too), no span name,
// attribute, event or status description and no metric attribute carries any
// part of the secret, a failed span says so in its status, a request span
// names the route, and every call returns. Each case runs through the hooks
// directly, and through a client whose transport fails with it, or whose token
// provider does.
func TestHooksRecordNoErrorTextOrURLValues(t *testing.T) {
	cases := projectiontest.Cases()
	if len(cases) != 14 {
		t.Fatalf("the shared table has %d cases, want 14", len(cases))
	}
	const route = projectiontest.Origin + "/*/my/unreads/*"
	for name, caseErr := range cases {
		t.Run(name, func(t *testing.T) {
			if !strings.Contains(caseErr.Error(), "SECRET") {
				t.Fatalf("probe: the error should carry the secret: %v", caseErr)
			}
			check := func(where string, rec recorded, wantRoute bool) {
				t.Helper()
				if len(rec.spans) == 0 {
					t.Fatalf("%s: no span was recorded", where)
				}
				if rec.metricPoints() == 0 {
					t.Errorf("%s: no metric was recorded", where)
				}
				failed, routed := false, false
				for _, s := range rec.spans {
					failed = failed || s.Status.Code == codes.Error
					for _, kv := range s.Attributes {
						routed = routed || (kv.Key == "basecamp.url" && kv.Value.AsString() == route)
					}
				}
				if !failed {
					t.Errorf("%s: no span's status is Error", where)
				}
				if wantRoute && !routed {
					t.Errorf("%s: no span names the route %s", where, route)
				}
				for _, s := range rec.strings() {
					if strings.Contains(s, "SECRET") {
						t.Errorf("%s: recorded the secret: %s", where, s)
					}
				}
			}

			info := basecamp.RequestInfo{Method: "GET", URL: projectiontest.ProbeURL, Attempt: 1}
			op := basecamp.OperationInfo{Service: "Authorization", Operation: "GetInfo"}
			var rec recorded
			projectiontest.FinishesWithin(t, "hooks", func() {
				rec = record(t, func(h *basecampotel.Hooks) {
					ctx := h.OnOperationStart(context.Background(), op)
					reqCtx := h.OnRequestStart(ctx, info)
					h.OnRetry(reqCtx, info, 2, caseErr)
					h.OnRequestEnd(reqCtx, info, basecamp.RequestResult{Error: caseErr, Duration: time.Millisecond})
					h.OnOperationEnd(ctx, op, caseErr, time.Millisecond)
				})
			})
			check("hooks", rec, true)
			for _, s := range rec.spans {
				if s.Name == "basecamp.request" && !hasEvent(s, "retry") {
					t.Errorf("hooks: the request span has no retry event")
				}
			}

			// Through a real client: Authorization.GetInfo against the secret
			// URL, whose transport fails with the case's error, and whose token
			// provider does; and a GET whose transport fails, which retries.
			for _, via := range []string{"transport", "token provider", "retried GET"} {
				var rec recorded
				projectiontest.FinishesWithin(t, "client via "+via, func() {
					rec = record(t, func(h *basecampotel.Hooks) {
						cfg := basecamp.DefaultConfig()
						cfg.BaseURL = projectiontest.Origin
						opts := []basecamp.ClientOption{
							basecamp.WithHooks(h),
							basecamp.WithMaxRetries(2), basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond),
						}
						var tokens basecamp.TokenProvider = &basecamp.StaticTokenProvider{Token: "t"}
						if via == "token provider" {
							tokens = projectiontest.FailingTokenProvider{Err: basecamp.ErrNetwork(caseErr)}
						} else {
							opts = append(opts, basecamp.WithTransport(projectiontest.CaseTransport{Err: caseErr}))
						}
						client := basecamp.NewClient(cfg, tokens, opts...)
						var err error
						if via == "retried GET" {
							_, err = client.ForAccount("999").Get(context.Background(), projectiontest.ProbePath+projectiontest.ProbeQuery)
						} else {
							_, err = client.Authorization().GetInfo(context.Background(), &basecamp.GetInfoOptions{Endpoint: projectiontest.ProbeURL})
						}
						if err == nil {
							t.Errorf("client via %s: the call should fail", via)
						}
					})
				})
				check("client via "+via, rec, via != "token provider")
				if via == "retried GET" && rec.sum("basecamp.retries") == 0 {
					t.Errorf("client via %s: no retry was recorded", via)
				}
			}
		})
	}
}

func hasEvent(s tracetest.SpanStub, name string) bool {
	for _, e := range s.Events {
		if e.Name == name {
			return true
		}
	}
	return false
}
