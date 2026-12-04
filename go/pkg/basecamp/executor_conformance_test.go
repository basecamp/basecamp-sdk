package basecamp_test

import (
	"bufio"
	"bytes"
	"context"
	"errors"
	"io"
	"net"
	"net/http"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/executortest"
)

func defaultExecutor() *basecamp.DefaultExecutor {
	return basecamp.NewDefaultExecutor(&basecamp.Config{BaseURL: "https://3.basecampapi.com"},
		&basecamp.StaticTokenProvider{Token: "conformance"},
		basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond))
}

func TestExecutorConformance_DefaultExecutor(t *testing.T) {
	report := executortest.Run(t, defaultExecutor())
	if len(report.Cases) != 6 {
		t.Fatalf("%d cases, want 6", len(report.Cases))
	}
	if !report.Passed() {
		t.Log(report.String())
	}
}

// retryingExecutor resends a 503 once, even when the request is not idempotent.
type retryingExecutor struct{ inner basecamp.Executor }

func (r retryingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	resp, err := r.inner.Execute(ctx, req)
	if err == nil && resp.StatusCode == http.StatusServiceUnavailable {
		_ = resp.Body.Close()
		return r.inner.Execute(ctx, req)
	}
	return resp, err
}

// throwingExecutor turns a 404 into an error.
type throwingExecutor struct{ inner basecamp.Executor }

func (x throwingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	resp, err := x.inner.Execute(ctx, req)
	if err == nil && resp.StatusCode == http.StatusNotFound {
		_ = resp.Body.Close()
		return nil, errors.New("not found")
	}
	return resp, err
}

// headerDroppingExecutor loses the caller's headers.
type headerDroppingExecutor struct{ inner basecamp.Executor }

func (x headerDroppingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	clone := *req
	clone.Header = req.Header.Clone()
	clone.Header.Del("X-Conformance-Caller")
	return x.inner.Execute(ctx, &clone)
}

// acceptAppendingExecutor's stack adds its own Accept to the SDK's rather
// than replacing it, as an interceptor that appends does.
type acceptAppendingExecutor struct{ inner basecamp.Executor }

func (x acceptAppendingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	clone := *req
	clone.Header = req.Header.Clone()
	clone.Header.Add("Accept", "*/*")
	return x.inner.Execute(ctx, &clone)
}

// userAgentAppendingExecutor sends a second User-Agent line beside the SDK's.
// net/http writes only a header's first User-Agent value, so it writes the
// request to the wire itself.
type userAgentAppendingExecutor struct{}

func (userAgentAppendingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	hr, err := req.NewHTTPRequest(ctx)
	if err != nil {
		return nil, err
	}
	var buf bytes.Buffer
	if err := hr.Write(&buf); err != nil {
		return nil, err
	}
	raw := buf.Bytes()
	line := bytes.Index(raw, []byte("\r\n")) + 2
	wire := append(append(append([]byte(nil), raw[:line]...), "User-Agent: app-stack/1.0\r\n"...), raw[line:]...)
	conn, err := (&net.Dialer{}).DialContext(ctx, "tcp", hr.URL.Host)
	if err != nil {
		return nil, err
	}
	defer func() { _ = conn.Close() }()
	if _, err := conn.Write(wire); err != nil {
		return nil, err
	}
	resp, err := http.ReadResponse(bufio.NewReader(conn), hr)
	if err != nil {
		return nil, err
	}
	body, err := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	resp.Body = io.NopCloser(bytes.NewReader(body))
	return resp, err
}

// replacingExecutor sends the app's own User-Agent with the SDK's token
// appended, as SPEC §13 recommends: allowed.
type replacingExecutor struct{ inner basecamp.Executor }

func (x replacingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	clone := *req
	clone.Header = req.Header.Clone()
	clone.Header.Set("User-Agent", "ExampleApp/5.1 "+req.Header.Get("User-Agent"))
	return x.inner.Execute(ctx, &clone)
}

func (x replacingExecutor) SupportsUploadProgress() bool { return true }

// silentExecutor never reports progress and declares none: allowed.
type silentExecutor struct{ inner basecamp.Executor }

func (x silentExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	clone := *req
	if req.Body != nil {
		body := *req.Body
		body.OnProgress = nil
		clone.Body = &body
	}
	return x.inner.Execute(ctx, &clone)
}

// boastingExecutor declares progress it never reports.
type boastingExecutor struct{ silentExecutor }

func (boastingExecutor) SupportsUploadProgress() bool { return true }

func TestExecutorConformance_AllowedVariations(t *testing.T) {
	for name, e := range map[string]basecamp.Executor{
		"replaces User-Agent":                replacingExecutor{defaultExecutor()},
		"declares no progress, reports none": silentExecutor{defaultExecutor()},
	} {
		t.Run(name, func(t *testing.T) {
			if report := executortest.Check(e); !report.Passed() {
				t.Fatalf("an allowed executor failed:\n%s", report.String())
			}
		})
	}
	if !basecamp.ExecutorSupportsUploadProgress(defaultExecutor()) || basecamp.ExecutorSupportsUploadProgress(silentExecutor{}) {
		t.Fatal("declared capabilities")
	}
}

// cancelIgnoringExecutor sends on a context that is never cancelled.
type cancelIgnoringExecutor struct{ inner basecamp.Executor }

func (x cancelIgnoringExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	resp, err := x.inner.Execute(context.WithoutCancel(ctx), req)
	if err != nil {
		return nil, errors.New("send failed")
	}
	return resp, nil
}

func TestExecutorConformance_CatchesBrokenExecutors(t *testing.T) {
	cases := []struct {
		name     string
		executor basecamp.Executor
		fails    string
	}{
		{"retries a non-idempotent 503", retryingExecutor{defaultExecutor()}, executortest.CaseNonIdempotentOnce},
		{"throws on 404", throwingExecutor{defaultExecutor()}, executortest.CaseStatusesPassThrough},
		{"drops caller headers", headerDroppingExecutor{defaultExecutor()}, executortest.CaseSendsAsGiven},
		{"ignores cancellation", cancelIgnoringExecutor{defaultExecutor()}, executortest.CaseCancellation},
		{"appends a second Accept", acceptAppendingExecutor{defaultExecutor()}, executortest.CaseSendsAsGiven},
		{"appends a second User-Agent", userAgentAppendingExecutor{}, executortest.CaseSendsAsGiven},
		{"declares progress it never reports", boastingExecutor{silentExecutor{defaultExecutor()}}, executortest.CaseStreamingBody},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			report := executortest.Check(tc.executor)
			c, ok := report.Case(tc.fails)
			t.Log(c.Failures)
			if !ok || c.Passed {
				t.Fatalf("case %s passed for a broken executor:\n%s", tc.fails, report.String())
			}
		})
	}
}
