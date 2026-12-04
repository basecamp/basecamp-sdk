package basecamp_test

import (
	"context"
	"errors"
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

// headerAppendingExecutor's stack adds its own User-Agent and Accept to the
// SDK's rather than replacing them, as an interceptor that appends does.
// net/http writes only the first User-Agent value, so the second is folded
// into the one line, the way such stacks commonly join it.
type headerAppendingExecutor struct{ inner basecamp.Executor }

func (x headerAppendingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	clone := *req
	clone.Header = req.Header.Clone()
	clone.Header.Set("User-Agent", req.Header.Get("User-Agent")+" app-stack/1.0")
	clone.Header.Add("Accept", "*/*")
	return x.inner.Execute(ctx, &clone)
}

// userAgentAppendingExecutor appends a second User-Agent and nothing else.
type userAgentAppendingExecutor struct{ inner basecamp.Executor }

func (x userAgentAppendingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	clone := *req
	clone.Header = req.Header.Clone()
	clone.Header.Set("User-Agent", req.Header.Get("User-Agent")+", app-stack/1.0")
	return x.inner.Execute(ctx, &clone)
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
		{"appends to User-Agent and Accept", headerAppendingExecutor{defaultExecutor()}, executortest.CaseSendsAsGiven},
		{"appends a second User-Agent", userAgentAppendingExecutor{defaultExecutor()}, executortest.CaseSendsAsGiven},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			report := executortest.Check(tc.executor)
			c, ok := report.Case(tc.fails)
			if !ok || c.Passed {
				t.Fatalf("case %s passed for a broken executor:\n%s", tc.fails, report.String())
			}
		})
	}
}
