package basecamp_test

import (
	"bufio"
	"bytes"
	"context"
	"errors"
	"io"
	"net"
	"net/http"
	"net/http/httptrace"
	"slices"
	"strings"
	"sync"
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
	if len(report.Cases) != 8 {
		t.Fatalf("%d cases, want 8", len(report.Cases))
	}
	if c, ok := report.Case(executortest.CaseErrorsPassThrough); !ok || report.Cases[7].Name != executortest.CaseErrorsPassThrough || !c.Passed {
		t.Fatalf("errors-pass-through is not the last case or failed:\n%s", report.String())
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

// foldingExecutor sends the app's User-Agent and the SDK's folded onto one
// comma-separated line: two values, broken.
type foldingExecutor struct{ inner basecamp.Executor }

func (x foldingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	clone := *req
	clone.Header = req.Header.Clone()
	clone.Header.Set("User-Agent", "app-stack/1.0, "+req.Header.Get("User-Agent"))
	return x.inner.Execute(ctx, &clone)
}

// commentingExecutor's User-Agent carries a comma inside a comment: one
// value, allowed.
type commentingExecutor struct{ inner basecamp.Executor }

func (x commentingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	clone := *req
	clone.Header = req.Header.Clone()
	clone.Header.Set("User-Agent", "ExampleApp/5.1 (Macintosh; build 7, \\) beta) "+req.Header.Get("User-Agent"))
	return x.inner.Execute(ctx, &clone)
}

func (x commentingExecutor) SupportsUploadProgress() bool { return true }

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

// etagCachingExecutor keeps each GET's 200 and revalidates it with
// If-None-Match; resolve says whether it turns a 304 into the stored 200.
type etagCachingExecutor struct {
	inner   basecamp.Executor
	resolve bool
	mu      sync.Mutex
	stored  map[string]stored200
	sentINM int
}

type stored200 struct {
	header http.Header
	body   []byte
}

func (x *etagCachingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	if req.Method != http.MethodGet {
		return x.inner.Execute(ctx, req)
	}
	key := req.URL.String()
	x.mu.Lock()
	entry, ok := x.stored[key]
	x.mu.Unlock()
	clone := *req
	clone.Header = req.Header.Clone()
	if ok {
		clone.Header.Set("If-None-Match", entry.header.Get("ETag"))
		x.mu.Lock()
		x.sentINM++
		x.mu.Unlock()
	}
	resp, err := x.inner.Execute(ctx, &clone)
	if err != nil {
		return nil, err
	}
	switch {
	case resp.StatusCode == http.StatusNotModified && ok && x.resolve:
		_ = resp.Body.Close()
		return &http.Response{StatusCode: http.StatusOK, Header: entry.header.Clone(), Body: io.NopCloser(bytes.NewReader(entry.body))}, nil
	case resp.StatusCode == http.StatusOK && resp.Header.Get("ETag") != "":
		body, err := io.ReadAll(resp.Body)
		_ = resp.Body.Close()
		if err != nil {
			return nil, err
		}
		x.mu.Lock()
		if x.stored == nil {
			x.stored = map[string]stored200{}
		}
		x.stored[key] = stored200{resp.Header.Clone(), body}
		x.mu.Unlock()
		resp.Body = io.NopCloser(bytes.NewReader(body))
	}
	return resp, nil
}

// passThroughExecutor sends with net/http as given: no validators, no cache.
type passThroughExecutor struct{}

func (passThroughExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	hr, err := req.NewHTTPRequest(ctx)
	if err != nil {
		return nil, err
	}
	return http.DefaultClient.Do(hr)
}

func TestExecutorConformance_Revalidation(t *testing.T) {
	if r := executortest.Check(passThroughExecutor{}); !r.Passed() {
		t.Fatalf("a pass-through executor failed:\n%s", r.String())
	}
	caching := &etagCachingExecutor{inner: defaultExecutor(), resolve: true}
	if r := executortest.Check(caching); !r.Passed() {
		t.Fatalf("a caching executor that resolves its 304 failed:\n%s", r.String())
	}
	if caching.sentINM == 0 {
		t.Fatal("the caching executor never revalidated, so it proved nothing")
	}
	broken := &etagCachingExecutor{inner: defaultExecutor(), resolve: false}
	r := executortest.Check(broken)
	c, _ := r.Case(executortest.CaseRevalidation)
	if c.Passed || !strings.Contains(strings.Join(c.Failures, " "), "304") {
		t.Fatalf("an executor handing back its raw 304 passed revalidation:\n%s", r.String())
	}
	t.Log(c.Failures)
}

func TestExecutorConformance_AllowedVariations(t *testing.T) {
	for name, e := range map[string]basecamp.Executor{
		"replaces User-Agent":                replacingExecutor{defaultExecutor()},
		"comma inside a User-Agent comment":  commentingExecutor{defaultExecutor()},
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

// policyRetryingExecutor retries the statuses in RetryPolicy.RetryOn up to
// three times, ignoring MaxAttempts and Idempotent.
type policyRetryingExecutor struct{ inner basecamp.Executor }

func (x policyRetryingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	for attempt := 1; ; attempt++ {
		resp, err := x.inner.Execute(ctx, req)
		if err != nil || attempt == 3 || !slices.Contains(req.RetryPolicy.RetryOn, resp.StatusCode) {
			return resp, err
		}
		_ = resp.Body.Close()
	}
}

// missRetryingExecutor sends a cache-only miss to the origin again.
type missRetryingExecutor struct{ inner basecamp.Executor }

func (x missRetryingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	resp, err := x.inner.Execute(ctx, req)
	if err == nil && resp.StatusCode == http.StatusGatewayTimeout {
		_ = resp.Body.Close()
		return x.inner.Execute(ctx, req)
	}
	return resp, err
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
		{"retries by RetryOn, ignoring MaxAttempts", policyRetryingExecutor{defaultExecutor()}, executortest.CaseNonIdempotentOnce},
		{"sends a cache-only miss twice", missRetryingExecutor{defaultExecutor()}, executortest.CaseCacheMiss},
		{"appends a second Accept", acceptAppendingExecutor{defaultExecutor()}, executortest.CaseSendsAsGiven},
		{"appends a second User-Agent", userAgentAppendingExecutor{}, executortest.CaseSendsAsGiven},
		{"folds a second User-Agent onto one line", foldingExecutor{defaultExecutor()}, executortest.CaseSendsAsGiven},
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

// cacheStrippingExecutor sends a cache-only request as an ordinary read,
// throws the origin's 200 away and reports a miss: the caller sees what it
// asked for while the origin served a full fetch.
type cacheStrippingExecutor struct{ inner basecamp.Executor }

func (x cacheStrippingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	if req.Header.Get("Cache-Control") == "" && req.RequestOptions.Header.Get("Cache-Control") == "" {
		return x.inner.Execute(ctx, req)
	}
	clone := *req
	clone.Header = req.Header.Clone()
	clone.Header.Del("Cache-Control")
	clone.RequestOptions = basecamp.RequestOptions{} // the default stack would set it again from here
	resp, err := x.inner.Execute(ctx, &clone)
	if err != nil {
		return nil, err
	}
	_, _ = io.Copy(io.Discard, resp.Body)
	_ = resp.Body.Close()
	return nil, basecamp.ErrCacheMiss
}

// detachedExecutor sends on a context the caller cannot cancel and, when the
// caller cancels, returns context.Canceled at once while the send runs on.
// sends tracks those sends so the test can see them finish.
type detachedExecutor struct {
	inner basecamp.Executor
	sends *sync.WaitGroup
}

func (x detachedExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	type result struct {
		resp *http.Response
		err  error
	}
	ch := make(chan result, 1)
	x.sends.Add(1)
	go func() {
		defer x.sends.Done()
		resp, err := x.inner.Execute(context.WithoutCancel(ctx), req) //nolint:bodyclose // the caller closes it, or the drainer once the caller has gone
		ch <- result{resp, err}
	}()
	select {
	case r := <-ch:
		return r.resp, r.err
	case <-ctx.Done():
		x.sends.Add(1)
		go func() {
			defer x.sends.Done()
			if r := <-ch; r.resp != nil {
				_, _ = io.Copy(io.Discard, r.resp.Body)
				_ = r.resp.Body.Close()
			}
		}()
		return nil, ctx.Err()
	}
}

// hedgingExecutor answers a GET from its first send unless the caller cancels
// first. Then it hedges: it sends the request a second time, and once that
// second send is on the wire it cancels only the first, returning
// context.Canceled while the second runs on, detached, until the server
// answers it. sends tracks the detached work so the test can see it finish.
type hedgingExecutor struct {
	inner basecamp.Executor
	sends *sync.WaitGroup
}

// cancelOnClose ends the first send's context once the caller closes the body.
type cancelOnClose struct {
	io.ReadCloser
	cancel context.CancelFunc
}

func (c cancelOnClose) Close() error {
	defer c.cancel()
	return c.ReadCloser.Close()
}

func (x hedgingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	if req.Method != http.MethodGet || req.Body != nil {
		return x.inner.Execute(ctx, req)
	}
	type result struct {
		resp *http.Response
		err  error
	}
	drain := func(ch <-chan result) {
		x.sends.Add(1)
		go func() {
			defer x.sends.Done()
			if r := <-ch; r.resp != nil {
				_, _ = io.Copy(io.Discard, r.resp.Body)
				_ = r.resp.Body.Close()
			}
		}()
	}
	firstCtx, cancelFirst := context.WithCancel(context.WithoutCancel(ctx))
	first := make(chan result, 1)
	go func() {
		resp, err := x.inner.Execute(firstCtx, req) //nolint:bodyclose // the caller closes it, or drain does
		first <- result{resp, err}
	}()
	select {
	case r := <-first:
		if r.resp == nil {
			cancelFirst()
			return nil, r.err
		}
		r.resp.Body = cancelOnClose{r.resp.Body, cancelFirst}
		return r.resp, r.err
	case <-ctx.Done():
	}
	wrote := make(chan struct{})
	var wroteOnce sync.Once
	trace := &httptrace.ClientTrace{WroteRequest: func(httptrace.WroteRequestInfo) {
		wroteOnce.Do(func() { close(wrote) })
	}}
	second := make(chan result, 1)
	x.sends.Add(1)
	go func() {
		defer x.sends.Done()
		resp, err := x.inner.Execute(httptrace.WithClientTrace(context.WithoutCancel(ctx), trace), req) //nolint:bodyclose // drain closes it
		second <- result{resp, err}
	}()
	// Cancel the first send only once the second is on the wire and has had
	// time to reach the server, so the server holds both.
	select {
	case <-wrote:
		time.Sleep(500 * time.Millisecond)
	case <-time.After(time.Second):
	}
	cancelFirst()
	drain(first)
	drain(second)
	return nil, ctx.Err()
}

// doubleSendingExecutor sends a streamed body twice, reopening it, and
// answers with the first response.
type doubleSendingExecutor struct{ inner basecamp.Executor }

func (x doubleSendingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	if req.Body == nil || req.Body.Open == nil {
		return x.inner.Execute(ctx, req)
	}
	first, err := x.inner.Execute(ctx, req)
	if err != nil {
		return nil, err
	}
	body, err := io.ReadAll(first.Body)
	_ = first.Body.Close()
	if err != nil {
		return nil, err
	}
	first.Body = io.NopCloser(bytes.NewReader(body))
	if second, err := x.inner.Execute(ctx, req); err == nil {
		_, _ = io.Copy(io.Discard, second.Body)
		_ = second.Body.Close()
	}
	return first, nil
}

// Each executor here is the default one broken in a single way that the case
// it fails once passed: it fails that case alone, with the message naming
// the break.
func TestExecutorConformance_CatchesExecutorsThatLookRight(t *testing.T) {
	var detachedSends sync.WaitGroup
	cases := []struct {
		name     string
		executor basecamp.Executor
		fails    string
		// says holds every failure the case must report: one per half
		// where the executor breaks both, so each half's check is held.
		says []string
	}{
		{"strips only-if-cached and reports a miss", cacheStrippingExecutor{defaultExecutor()}, executortest.CaseCacheMiss, []string{
			"Execute: /999/projects.json?never=fetched reached the server without only-if-cached",
			"client: /999/projects.json reached the server without only-if-cached",
		}},
		{"returns on cancel but leaves the send running", detachedExecutor{defaultExecutor(), &detachedSends}, executortest.CaseCancellation, []string{
			"Execute: cancelling the call left the request open at the server",
			"client: cancelling the call left the request open at the server",
		}},
		{"hedges the held request and cancels only the first send", hedgingExecutor{defaultExecutor(), &detachedSends}, executortest.CaseCancellation, []string{
			"Execute: cancelling the call left the request open at the server",
			"client: cancelling the call left the request open at the server",
		}},
		{"sends a streamed body twice", doubleSendingExecutor{defaultExecutor()}, executortest.CaseStreamingBody, []string{"the upload reached the server 2 times, not once"}},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			report := executortest.Check(tc.executor)
			c, ok := report.Case(tc.fails)
			t.Log(c.Failures)
			if !ok || c.Passed {
				t.Fatalf("case %s passed for a broken executor:\n%s", tc.fails, report.String())
			}
			for _, says := range tc.says {
				if !strings.Contains(strings.Join(c.Failures, "\n"), says) {
					t.Fatalf("case %s failed without saying %q:\n%s", tc.fails, says, report.String())
				}
			}
			for _, other := range report.Cases {
				if other.Name != tc.fails && !other.Passed {
					t.Fatalf("broken in more than one way: %s failed too:\n%s", other.Name, report.String())
				}
			}
		})
	}
	// The detached sends were released when the cancellation case ended.
	joined := make(chan struct{})
	go func() {
		detachedSends.Wait()
		close(joined)
	}()
	select {
	case <-joined:
	case <-time.After(10 * time.Second):
		t.Fatal("the detached sends never finished")
	}
}

// panickingExecutor panics on every request.
type panickingExecutor struct{}

func (panickingExecutor) Execute(context.Context, *basecamp.ExecutorRequest) (*http.Response, error) {
	panic("executor defect")
}

// A panicking executor fails its cases; it never takes the caller's test
// binary down, the cancellation case's goroutine included.
func TestExecutorConformance_PanickingExecutorFailsItsCases(t *testing.T) {
	report := executortest.Check(panickingExecutor{})
	c, ok := report.Case(executortest.CaseCancellation)
	if !ok || c.Passed {
		t.Fatalf("cancellation passed for a panicking executor:\n%s", report.String())
	}
}
