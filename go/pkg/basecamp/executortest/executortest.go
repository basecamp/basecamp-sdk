// Package executortest is the executor conformance suite (SPEC §13
// "Request Executor"): an app runs it against its own basecamp.Executor to
// show the executor sends what the SDK built, answers every status as a
// response, sends a non-idempotent request once, reports a cache-only miss
// without sending the request to the origin as an ordinary read, resolves its
// own revalidation, streams a body whole and once, and honours cancellation by
// abandoning the request at the server, and that the SDK it runs against hands
// an executor's own error to the caller unwrapped.
//
// Check needs no test framework and returns a Report; Run adapts it to
// testing.TB. Both start a loopback HTTP server, so the executor must be able
// to send to http://127.0.0.1 (basecamp.NewDefaultExecutor can: loopback is
// exempt from its HTTPS and origin checks).
package executortest

import (
	"bytes"
	"context"
	"crypto/sha256"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
)

// The case names, in the order Check runs them.
const (
	CaseSendsAsGiven        = "sends-as-given"
	CaseStatusesPassThrough = "statuses-pass-through" // #nosec G101 -- a case name, not a credential
	CaseNonIdempotentOnce   = "non-idempotent-once"
	CaseCacheMiss           = "cache-miss"
	CaseRevalidation        = "revalidation"
	CaseStreamingBody       = "streaming-body"
	CaseCancellation        = "cancellation"
	CaseErrorsPassThrough   = "errors-pass-through" // #nosec G101 -- a case name, not a credential
)

// accountID is the account the client-level checks address.
const accountID = "999"

// caseTimeout bounds each case, so an executor that hangs fails the case
// rather than the suite. It covers the default executor's own retries of an
// idempotent 503 at its default backoff.
const caseTimeout = 30 * time.Second

// cancelGrace is how long a cancelled call may take to return.
const cancelGrace = 3 * time.Second

// CaseResult is one case's outcome.
type CaseResult struct {
	Name     string
	Passed   bool
	Failures []string
}

// Report is every case's outcome.
type Report struct {
	Cases []CaseResult
}

// Passed reports whether every case passed.
func (r Report) Passed() bool {
	for _, c := range r.Cases {
		if !c.Passed {
			return false
		}
	}
	return true
}

// Case returns the named case's result.
func (r Report) Case(name string) (CaseResult, bool) {
	for _, c := range r.Cases {
		if c.Name == name {
			return c, true
		}
	}
	return CaseResult{}, false
}

// String renders the report, one line per case and failure.
func (r Report) String() string {
	var b strings.Builder
	for _, c := range r.Cases {
		status := "PASS"
		if !c.Passed {
			status = "FAIL"
		}
		fmt.Fprintf(&b, "%s %s\n", status, c.Name)
		for _, f := range c.Failures {
			fmt.Fprintf(&b, "    %s\n", f)
		}
	}
	return b.String()
}

// Run runs Check against e and reports each failed case through t.
func Run(t testing.TB, e basecamp.Executor) Report {
	t.Helper()
	report := Check(e)
	for _, c := range report.Cases {
		for _, f := range c.Failures {
			t.Errorf("executor conformance %s: %s", c.Name, f)
		}
	}
	return report
}

// Check runs every case against e and returns the report.
func Check(e basecamp.Executor) Report {
	cases := []struct {
		name string
		fn   func(*suite)
	}{
		{CaseSendsAsGiven, (*suite).sendsAsGiven},
		{CaseStatusesPassThrough, (*suite).statusesPassThrough},
		{CaseNonIdempotentOnce, (*suite).nonIdempotentOnce},
		{CaseCacheMiss, (*suite).cacheMiss},
		{CaseRevalidation, (*suite).revalidation},
		{CaseStreamingBody, (*suite).streamingBody},
		{CaseCancellation, (*suite).cancellation},
		{CaseErrorsPassThrough, (*suite).errorsPassThrough},
	}
	var report Report
	for _, c := range cases {
		s := newSuite(e)
		func() {
			defer s.close()
			defer func() {
				if p := recover(); p != nil {
					s.failf("panicked: %v", p)
				}
			}()
			c.fn(s)
		}()
		report.Cases = append(report.Cases, CaseResult{Name: c.name, Passed: len(s.failures) == 0, Failures: s.failures})
	}
	return report
}

// suite is one case's server, executor and findings.
type suite struct {
	e        basecamp.Executor
	srv      *httptest.Server
	mu       sync.Mutex
	handler  http.HandlerFunc
	hits     atomic.Int64
	failures []string
}

func newSuite(e basecamp.Executor) *suite {
	s := &suite{e: e}
	s.srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		s.hits.Add(1)
		s.mu.Lock()
		h := s.handler
		s.mu.Unlock()
		if h == nil {
			http.NotFound(w, r)
			return
		}
		h(w, r)
	}))
	return s
}

func (s *suite) close() { s.srv.Close() }

func (s *suite) serve(h http.HandlerFunc) {
	s.mu.Lock()
	s.handler = h
	s.mu.Unlock()
	s.hits.Store(0)
}

func (s *suite) failf(format string, args ...any) {
	s.failures = append(s.failures, fmt.Sprintf(format, args...))
}

func (s *suite) url(pathAndQuery string) *url.URL {
	u, err := url.Parse(s.srv.URL + pathAndQuery)
	if err != nil {
		panic(err)
	}
	return u
}

func (s *suite) request(method, pathAndQuery string, idempotent bool, body *basecamp.RequestBody) *basecamp.ExecutorRequest {
	h := http.Header{}
	h.Set("User-Agent", basecamp.DefaultUserAgent)
	h.Set("Accept", "application/json")
	if body != nil {
		h.Set("Content-Type", body.ContentType)
	}
	// The policy the SDK sends with such a request: one attempt for a
	// non-idempotent one, whatever its RetryOn says. The base delay is a
	// millisecond rather than the SDK's default second: an executor that
	// honours it (the default one does) would otherwise make each retry
	// check wait seconds.
	policy := basecamp.RetryPolicy{
		MaxAttempts: 3,
		RetryOn:     []int{http.StatusTooManyRequests, http.StatusBadGateway, http.StatusServiceUnavailable, http.StatusGatewayTimeout},
		BaseDelay:   time.Millisecond,
		Backoff:     "exponential",
	}
	if !idempotent {
		policy.MaxAttempts = 1
	}
	return &basecamp.ExecutorRequest{
		Method:      method,
		URL:         s.url(pathAndQuery),
		Header:      h,
		Body:        body,
		Idempotent:  idempotent,
		RetryPolicy: policy,
	}
}

// execute calls the executor directly, under the case timeout, and returns
// the response with its body read.
// answered is what a case reads of a response: execute has already read and
// closed the body.
type answered struct {
	StatusCode int
	Header     http.Header
}

func (s *suite) execute(ctx context.Context, req *basecamp.ExecutorRequest) (*answered, []byte, error) {
	ctx, cancel := context.WithTimeout(ctx, caseTimeout)
	defer cancel()
	resp, err := s.e.Execute(ctx, req)
	if err != nil {
		if resp != nil && resp.Body != nil {
			_ = resp.Body.Close()
		}
		return nil, nil, err
	}
	if resp == nil {
		return nil, nil, errors.New("executor returned neither a response nor an error")
	}
	defer func() { _ = resp.Body.Close() }()
	body, err := io.ReadAll(resp.Body)
	return &answered{StatusCode: resp.StatusCode, Header: resp.Header}, body, err
}

// countingExecutor counts the client's calls into the executor under test.
type countingExecutor struct {
	inner basecamp.Executor
	calls atomic.Int64
}

func (c *countingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	c.calls.Add(1)
	return c.inner.Execute(ctx, req)
}

// account returns an account client on the executor under test, wrapped to
// count executes.
func (s *suite) account() (*basecamp.AccountClient, *countingExecutor) {
	counter := &countingExecutor{inner: s.e}
	// The client fills each request's retry policy from its own settings, and
	// an executor honouring it waits that long: a millisecond keeps the
	// suite's retry checks quick.
	client := basecamp.NewClient(&basecamp.Config{BaseURL: s.srv.URL}, nil, basecamp.WithExecutor(counter),
		basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond))
	return client.ForAccount(accountID), counter
}

func (s *suite) sendsAsGiven() {
	type seen struct {
		method, requestURI string
		header             http.Header
		body               []byte
	}
	// The handler runs on the server's goroutine; the case reads what it saw
	// under gotMu, so an executor that answers before the handler finishes
	// is a failed case, not a data race in the caller's suite.
	var (
		gotMu    sync.Mutex
		seenOnce seen
		gotOnce  bool
	)
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		b, _ := io.ReadAll(r.Body)
		gotMu.Lock()
		if !gotOnce {
			seenOnce, gotOnce = seen{r.Method, r.RequestURI, r.Header.Clone(), b}, true
		}
		gotMu.Unlock()
		w.Header().Set("X-Conformance-Echo", "echo value")
		w.Header().Set("Content-Type", "text/plain; charset=utf-8")
		w.WriteHeader(http.StatusCreated)
		_, _ = io.WriteString(w, "response body \u00e9")
	})

	payload := []byte(`{"name":"conformance","n":1}`)
	req := s.request(http.MethodPost, "/999/sends/as-given.json?b=2&a=one%20two&a=3", false, basecamp.BytesBody("application/json", payload))
	req.Header.Set("X-Conformance-Caller", "caller value")
	req.Header.Add("X-Conformance-Multi", "first")
	req.Header.Add("X-Conformance-Multi", "second")
	want := req.Header.Clone() // the executor may not change what it was given

	resp, body, err := s.execute(context.Background(), req)
	if err != nil {
		s.failf("Execute returned an error: %v", err)
		return
	}
	gotMu.Lock()
	got := seenOnce
	gotMu.Unlock()
	if got.method != http.MethodPost {
		s.failf("server saw method %q, want POST", got.method)
	}
	if want := "/999/sends/as-given.json?b=2&a=one%20two&a=3"; got.requestURI != want {
		s.failf("server saw %q, want %q", got.requestURI, want)
	}
	for name, values := range want {
		if name == "User-Agent" {
			continue // the executor may send the app's own; checked below
		}
		if have := got.header.Values(name); strings.Join(have, "\x00") != strings.Join(values, "\x00") {
			s.failf("server saw header %s = %q, want %q", name, have, values)
		}
	}
	// The headers are the complete set: the executor sets them, never
	// appends (SPEC §13 "Headers are the complete set"). Accept and
	// Content-Type arrive exactly once and unchanged; User-Agent exactly
	// once, and may be the app's own (ideally with the SDK's token appended).
	for _, name := range []string{"Accept", "Content-Type"} {
		if have := got.header.Values(name); len(have) != 1 || have[0] != want.Get(name) {
			s.failf("server saw %s %q, want exactly once %q", name, have, want.Get(name))
		}
	}
	if have := got.header.Values("User-Agent"); len(have) != 1 || have[0] == "" {
		s.failf("server saw User-Agent %q, want exactly one", have)
	} else if n := userAgentCount(have[0]); n != 1 {
		s.failf("server saw User-Agent %q, %d values folded onto one line, want exactly one", have[0], n)
	}
	if !bytes.Equal(got.body, payload) {
		s.failf("server saw body %q, want %q", got.body, payload)
	}
	if resp.StatusCode != http.StatusCreated {
		s.failf("response status %d, want 201", resp.StatusCode)
	}
	if v := resp.Header.Get("X-Conformance-Echo"); v != "echo value" {
		s.failf("response header X-Conformance-Echo = %q, want %q", v, "echo value")
	}
	if string(body) != "response body \u00e9" {
		s.failf("response body %q, want %q", body, "response body \u00e9")
	}
	if s.hits.Load() != 1 {
		s.failf("server saw %d requests, want 1", s.hits.Load())
	}
}

// statusCases are the statuses that must come back as responses, and the
// error code a client on the executor maps each to (SPEC §6).
var statusCases = []struct {
	status int
	code   string
}{
	{http.StatusNotModified, basecamp.CodeAPI},
	{http.StatusUnauthorized, basecamp.CodeAuth},
	{http.StatusForbidden, basecamp.CodeForbidden},
	{http.StatusNotFound, basecamp.CodeNotFound},
	{http.StatusUnprocessableEntity, basecamp.CodeValidation},
	{http.StatusTooManyRequests, basecamp.CodeRateLimit},
	{http.StatusInternalServerError, basecamp.CodeAPI},
	{http.StatusServiceUnavailable, basecamp.CodeAPI},
}

func (s *suite) statusesPassThrough() {
	var status atomic.Int64
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		code := int(status.Load())
		if code == http.StatusTooManyRequests {
			w.Header().Set("Retry-After", "7")
		}
		if code == http.StatusNotModified {
			w.WriteHeader(code)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(code)
		_, _ = io.WriteString(w, `{"error":"conformance status"}`)
	})

	for _, sc := range statusCases {
		status.Store(int64(sc.status))

		// Directly: a POST, so a resend of the executor's own is unsafe and
		// the status is the answer.
		resp, _, err := s.execute(context.Background(), s.request(http.MethodPost, "/999/projects.json", false, basecamp.BytesBody("application/json", []byte(`{"name":"x"}`))))
		switch {
		case err != nil:
			s.failf("%d: Execute returned an error, want the response: %v", sc.status, err)
		case resp.StatusCode != sc.status:
			s.failf("%d: response status %d", sc.status, resp.StatusCode)
		case sc.status == http.StatusTooManyRequests && resp.Header.Get("Retry-After") != "7":
			s.failf("429: Retry-After %q, want %q", resp.Header.Get("Retry-After"), "7")
		}

		// Through a client on the executor.
		account, _ := s.account()
		ctx, cancel := context.WithTimeout(context.Background(), caseTimeout)
		_, err = account.Projects().Create(ctx, &basecamp.CreateProjectRequest{Name: "conformance"})
		cancel()
		var sdkErr *basecamp.Error
		switch {
		case !errors.As(err, &sdkErr):
			s.failf("%d: client returned %v, want a *basecamp.Error", sc.status, err)
		case sdkErr.Code != sc.code:
			s.failf("%d: client error code %q, want %q", sc.status, sdkErr.Code, sc.code)
		case sdkErr.HTTPStatus != sc.status:
			s.failf("%d: client error HTTPStatus %d", sc.status, sdkErr.HTTPStatus)
		case sc.status == http.StatusTooManyRequests && sdkErr.RetryAfter != 7:
			s.failf("429: client error RetryAfter %d, want 7", sdkErr.RetryAfter)
		}
	}
}

func (s *suite) nonIdempotentOnce() {
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		w.WriteHeader(http.StatusServiceUnavailable)
	})
	resp, _, err := s.execute(context.Background(), s.request(http.MethodPost, "/999/projects.json", false, basecamp.BytesBody("application/json", []byte(`{"name":"x"}`))))
	if err != nil {
		s.failf("Execute returned an error for a 503, want the response: %v", err)
	} else if resp.StatusCode != http.StatusServiceUnavailable {
		s.failf("response status %d, want 503", resp.StatusCode)
	}
	if n := s.hits.Load(); n != 1 {
		s.failf("a non-idempotent request answered 503 reached the server %d times, want 1", n)
	}

	account, counter := s.account()
	ctx, cancel := context.WithTimeout(context.Background(), caseTimeout)
	defer cancel()
	_, err = account.Projects().List(ctx, nil)
	var sdkErr *basecamp.Error
	if !errors.As(err, &sdkErr) || sdkErr.HTTPStatus != http.StatusServiceUnavailable {
		s.failf("client List on a 503 returned %v, want a 503 *basecamp.Error", err)
	}
	if n := counter.calls.Load(); n != 1 {
		s.failf("client made %d executes for one idempotent call answered 503, want 1", n)
	}
}

// revalidation: the server answers a read with 200 and an ETag, and the same
// read carrying If-None-Match with 304. A client on the executor reads it
// twice and both reads succeed with the body. The SDK sends no validator, so
// an executor that sends its own must resolve the 304 to its stored 200; a
// raw 304 handed back is api_error.
func (s *suite) revalidation() {
	const etag = `"v1"`
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("ETag", etag)
		if r.Header.Get("If-None-Match") == etag {
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"id":7,"name":"revalidated"}`)
	})
	account, counter := s.account()
	for read := 1; read <= 2; read++ {
		ctx, cancel := context.WithTimeout(context.Background(), caseTimeout)
		project, err := account.Projects().Get(ctx, 7)
		cancel()
		switch {
		case err != nil:
			s.failf("read %d: %v", read, err)
		case project.Name != "revalidated":
			s.failf("read %d returned name %q, want %q", read, project.Name, "revalidated")
		}
	}
	if n := counter.calls.Load(); n != 2 {
		s.failf("two reads made %d executes, want 2", n)
	}
}

// onlyIfCached reports whether h's Cache-Control carries the only-if-cached
// directive, on any of its lines.
func onlyIfCached(h http.Header) bool {
	for _, line := range h.Values("Cache-Control") {
		for _, directive := range strings.Split(line, ",") {
			if strings.EqualFold(strings.TrimSpace(directive), "only-if-cached") {
				return true
			}
		}
	}
	return false
}

// cacheMiss checks a cache-only request comes back as a miss, sent at most
// once. An executor may answer it from its own store without sending, but
// every request that does reach the server must carry only-if-cached:
// otherwise the origin answers an ordinary read, and a miss reported over it
// hides a full fetch the caller asked not to make.
func (s *suite) cacheMiss() {
	type arrival struct {
		uri     string
		carried bool
	}
	var (
		arrivedMu sync.Mutex
		arrived   []arrival
	)
	// checkArrivals fails each request this half sent without the directive,
	// then forgets them for the next half.
	checkArrivals := func(half string) {
		arrivedMu.Lock()
		seen := arrived
		arrived = nil
		arrivedMu.Unlock()
		for _, a := range seen {
			if !a.carried {
				s.failf("%s: %s reached the server without only-if-cached", half, a.uri)
			}
		}
	}
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		carried := onlyIfCached(r.Header)
		arrivedMu.Lock()
		arrived = append(arrived, arrival{r.URL.RequestURI(), carried})
		arrivedMu.Unlock()
		// An origin, or a cache in front of it, answers only-if-cached for
		// something it never stored with 504 (RFC 9111 §5.2.1.7).
		if carried {
			w.WriteHeader(http.StatusGatewayTimeout)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, "[]")
	})

	req := s.request(http.MethodGet, "/999/projects.json?never=fetched", true, nil)
	req.Header.Set("Cache-Control", "only-if-cached")
	req.RequestOptions = basecamp.RequestOptions{Header: http.Header{"Cache-Control": {"only-if-cached"}}}
	resp, _, err := s.execute(context.Background(), req)
	switch {
	case err != nil && !errors.Is(err, basecamp.ErrCacheMiss):
		s.failf("Execute returned %v, want basecamp.ErrCacheMiss or a 504", err)
	case err == nil && resp.StatusCode != http.StatusGatewayTimeout:
		s.failf("Execute answered %d, want basecamp.ErrCacheMiss or a 504", resp.StatusCode)
	}
	if n := s.hits.Load(); n > 1 {
		s.failf("a cache-only request reached the server %d times, want at most 1", n)
	}
	checkArrivals("Execute")
	s.hits.Store(0)

	account, counter := s.account()
	ctx, cancel := context.WithTimeout(context.Background(), caseTimeout)
	defer cancel()
	ctx = basecamp.WithRequestOptions(ctx, basecamp.RequestOptions{Header: http.Header{"Cache-Control": {"only-if-cached"}}})
	_, err = account.Projects().List(ctx, nil)
	var sdkErr *basecamp.Error
	switch {
	case !errors.As(err, &sdkErr):
		s.failf("client returned %v, want a cache_miss *basecamp.Error", err)
	case sdkErr.Code != basecamp.CodeCacheMiss:
		s.failf("client error code %q, want %q", sdkErr.Code, basecamp.CodeCacheMiss)
	case sdkErr.Retryable:
		s.failf("client cache_miss is retryable, want not")
	}
	if n := counter.calls.Load(); n != 1 {
		s.failf("client made %d executes for one cache-only call, want 1", n)
	}
	if n := s.hits.Load(); n > 1 {
		s.failf("a client cache-only call reached the server %d times, want at most 1", n)
	}
	checkArrivals("client")
}

// streamSize is the streaming case's body length: 1 MiB.
const streamSize = 1 << 20

func streamPattern() []byte {
	b := make([]byte, streamSize)
	for i := range b {
		b[i] = byte((i*31 + i/251) % 256)
	}
	return b
}

// chunkedReader yields its bytes a few at a time, as a stream would.
type chunkedReader struct {
	data []byte
	pos  int
}

func (c *chunkedReader) Read(p []byte) (int, error) {
	if c.pos >= len(c.data) {
		return 0, io.EOF
	}
	n := min(len(p), 7919, len(c.data)-c.pos)
	copy(p, c.data[c.pos:c.pos+n])
	c.pos += n
	return n, nil
}

func (c *chunkedReader) Close() error { return nil }

// streamingBody checks a streamed POST reaches the server whole, in order and
// exactly once: it is not idempotent, so a second send is a second upload.
func (s *suite) streamingBody() {
	data := streamPattern()
	want := sha256.Sum256(data)
	var (
		gotMu  sync.Mutex
		sawSum [32]byte
		sawLen int64
	)
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		h := sha256.New()
		n, _ := io.Copy(h, r.Body)
		gotMu.Lock()
		copy(sawSum[:], h.Sum(nil))
		sawLen = n
		gotMu.Unlock()
		w.WriteHeader(http.StatusCreated)
	})

	var lastSent, reports atomic.Int64
	body := basecamp.StreamBody("application/octet-stream", streamSize, func() (io.ReadCloser, error) {
		return &chunkedReader{data: data}, nil
	})
	body.OnProgress = func(sent, total int64) {
		reports.Add(1)
		lastSent.Store(sent)
	}
	resp, _, err := s.execute(context.Background(), s.request(http.MethodPost, "/999/attachments.json?name=stream.bin", false, body))
	if err != nil {
		s.failf("Execute returned an error: %v", err)
		return
	}
	if n := s.hits.Load(); n != 1 {
		s.failf("the upload reached the server %d times, not once", n)
	}
	if resp.StatusCode != http.StatusCreated {
		s.failf("response status %d, want 201", resp.StatusCode)
	}
	gotMu.Lock()
	gotSum, gotLen := sawSum, sawLen
	gotMu.Unlock()
	if gotLen != streamSize {
		s.failf("server received %d bytes, want %d", gotLen, streamSize)
	} else if gotSum != want {
		s.failf("server received the body's length but not its bytes in order")
	}
	// Progress is a declared capability (SPEC §13 "Bodies"): checked only
	// when the executor says it reports.
	if !basecamp.ExecutorSupportsUploadProgress(s.e) {
		return
	}
	if reports.Load() == 0 {
		s.failf("the executor declares upload progress and never called OnProgress")
	} else if lastSent.Load() != streamSize {
		s.failf("last progress report sent=%d, want %d", lastSent.Load(), streamSize)
	}
}

// cancellation checks a call cancelled while the server holds its answer
// returns context.Canceled promptly, and that the request itself ends: the
// server sees every exchange the call opened closed while it still holds the
// reply. An executor that answers the caller but leaves a send running holds
// a connection, and whatever the request does, past the cancel.
func (s *suite) cancellation() {
	release := make(chan struct{})
	// heldRun is one run's tally: each exchange takes the current run as it
	// arrives, so an earlier run's late arrival or close cannot answer for a
	// later one, and every exchange that arrived must close, not just one.
	type heldRun struct {
		received, ended chan struct{}
		arrived, closed atomic.Int32
	}
	var current atomic.Pointer[heldRun]
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		run := current.Load()
		if run != nil {
			run.arrived.Add(1)
			select {
			case run.received <- struct{}{}:
			default:
			}
		}
		select {
		case <-r.Context().Done():
			if run != nil {
				run.closed.Add(1)
				select {
				case run.ended <- struct{}{}:
				default:
				}
			}
		case <-release:
		case <-time.After(caseTimeout):
		}
		w.WriteHeader(http.StatusOK)
	})
	// Released only once both runs have their verdicts, so a request an
	// executor left open is still held when the case looks for its end; the
	// release then lets that send finish rather than leak past the case.
	defer close(release)

	run := func(label string, call func(ctx context.Context) error) {
		held := &heldRun{received: make(chan struct{}, 1), ended: make(chan struct{}, 1)}
		current.Store(held)
		ctx, cancel := context.WithCancel(context.Background())
		done := make(chan error, 1)
		go func() {
			// A panic here would end the caller's test binary: Check's own
			// recover sees only its goroutine. Report it as the call's error.
			defer func() {
				if p := recover(); p != nil {
					done <- fmt.Errorf("panicked: %v", p)
				}
			}()
			done <- call(ctx)
		}()
		select {
		case <-held.received:
		case err := <-done:
			cancel()
			s.failf("%s: returned before the server answered: %v", label, err)
			return
		case <-time.After(caseTimeout):
			cancel()
			s.failf("%s: the request never reached the server", label)
			return
		}
		cancel()
		select {
		case err := <-done:
			var sdkErr *basecamp.Error
			switch {
			case !errors.Is(err, context.Canceled):
				s.failf("%s: returned %v, want context.Canceled", label, err)
			case errors.As(err, &sdkErr):
				s.failf("%s: cancellation surfaced as a %s *basecamp.Error, want it unwrapped", label, sdkErr.Code)
			}
		case <-time.After(cancelGrace):
			s.failf("%s: did not return within %s of its context being cancelled", label, cancelGrace)
		}
		// Returning is not enough: every exchange the call opened must end at
		// the server too, counted against the arrivals at the verdict.
		deadline := time.After(cancelGrace)
		for open := true; open && held.closed.Load() < held.arrived.Load(); {
			select {
			case <-held.ended:
			case <-deadline:
				s.failf("%s: cancelling the call left the request open at the server", label)
				open = false
			}
		}
	}

	run("Execute", func(ctx context.Context) error {
		resp, err := s.e.Execute(ctx, s.request(http.MethodGet, "/999/projects.json", true, nil))
		if resp != nil && resp.Body != nil {
			_, _ = io.Copy(io.Discard, resp.Body)
			_ = resp.Body.Close()
		}
		if err == nil {
			return errors.New("no error (status " + strconv.Itoa(resp.StatusCode) + ")")
		}
		return err
	})
	account, _ := s.account()
	run("client", func(ctx context.Context) error {
		_, err := account.Projects().List(ctx, nil)
		return err
	})
}

// suiteError is the error type only this suite can make.
type suiteError struct{ n int }

func (e *suiteError) Error() string {
	return "executortest: the suite's own executor error " + strconv.Itoa(e.n)
}

// errorsPassThrough checks the SDK side of the seam (SPEC §13 "The executor's
// own errors are the app's"): a client on an executor that returns an error of
// the suite's own type surfaces that same instance, unwrapped. The suite
// supplies the throwing executor, so the executor under test is not called;
// what this proves is the version of the SDK the app links.
func (s *suite) errorsPassThrough() {
	thrown := &suiteError{n: 1}
	throwing := basecamp.ExecutorFunc(func(context.Context, *basecamp.ExecutorRequest) (*http.Response, error) {
		return nil, thrown
	})
	client := basecamp.NewClient(&basecamp.Config{BaseURL: s.srv.URL}, nil, basecamp.WithExecutor(throwing))
	ctx, cancel := context.WithTimeout(context.Background(), caseTimeout)
	defer cancel()
	_, err := client.ForAccount(accountID).Projects().List(ctx, nil)
	var sdkErr *basecamp.Error
	switch {
	case err == nil:
		s.failf("the call succeeded, want the executor's error")
	case errors.As(err, &sdkErr):
		s.failf("the executor's error surfaced as a %s *basecamp.Error, want it unwrapped", sdkErr.Code)
	case err != error(thrown):
		s.failf("the call returned %T %v, want the executor's own instance", err, err)
	}
}

// userAgentCount is how many User-Agent values v holds once split on the
// commas a fold would add. RFC 9110 §10.1.5's grammar has no comma outside a
// comment, and a comment may nest and escape with a backslash, so a comma
// inside parentheses is the value's own.
func userAgentCount(v string) int {
	count, depth, escaped, empty := 1, 0, false, true
	for i := 0; i < len(v); i++ {
		switch b := v[i]; {
		case escaped:
			escaped = false
		case depth > 0 && b == '\\':
			escaped = true
		case b == '(':
			depth++
		case b == ')' && depth > 0:
			depth--
		case b == ',' && depth == 0:
			if !empty {
				count++
			}
			empty = true
			continue
		}
		if v[i] != ' ' && v[i] != '\t' {
			empty = false
		}
	}
	if empty && count > 1 {
		count-- // a trailing comma folds in nothing
	}
	return count
}
