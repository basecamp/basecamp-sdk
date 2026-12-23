// Package executortest is the executor conformance suite (SPEC §13
// "Request Executor"): an app runs it against its own basecamp.Executor to
// show the executor sends what the SDK built, answers every status as a
// response, sends a non-idempotent request once, returns a write's redirect
// rather than following it, reports a cache-only miss without sending the
// request to the origin as an ordinary read, resolves its own revalidation,
// keeps what it stored through a 5xx, stores a redirected read as the redirect
// or the file it leads to (never the redirect's empty body as a 2xx), streams
// a body whole and once, honours cancellation by abandoning the request at the
// server, never stores a Freshness: stale answer, sends a read carrying
// Fresh-After to the origin, revalidating and storing it, and keeps no
// Freshness or Fresh-After it was answered with, and lets a 304 that arrives
// late refresh only the entry its own request validated, and that the SDK it
// runs against hands an executor's own error to the caller unwrapped.
//
// Check needs no test framework and returns a Report; Run adapts it to
// testing.TB. Each case runs within a budget, DefaultCaseTimeout unless
// WithCaseTimeout gives another. Both start a loopback HTTP server, so the
// executor must be able to send to http://127.0.0.1 (basecamp.NewDefaultExecutor can: loopback is
// exempt from its HTTPS and origin checks).
package executortest

import (
	"bytes"
	"context"
	"crypto/sha256"
	"encoding/json"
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
	// CaseWriteRedirectNotFollowed is a write answered by a redirect: the
	// executor returns the 3xx and sends nothing to its Location.
	CaseWriteRedirectNotFollowed = "write-redirect-not-followed"
	CaseCacheMiss                = "cache-miss"
	CaseRevalidation             = "revalidation"
	// CaseErrorKeepsStored is a stored read answered 503, then 500: the
	// executor's stored copy is neither replaced nor removed.
	CaseErrorKeepsStored = "error-keeps-stored"
	// CaseRedirectedReadWhole is a download's hop 1 answered by a 302: every
	// answer is the redirect as sent or the file, never the redirect's empty
	// body as a 2xx.
	CaseRedirectedReadWhole = "redirected-read-whole"
	CaseStreamingBody       = "streaming-body"
	CaseCancellation        = "cancellation"
	// CaseReadYourWrites is a write answered with a Fresh-After token, then a
	// read that carries it and is answered Freshness: stale: the executor
	// returns that answer and never stores it (SPEC §13 "Read-Your-Writes
	// Tokens").
	CaseReadYourWrites = "read-your-writes"
	// CaseFreshAfterStore is a GET carrying Fresh-After: it reaches the
	// server whatever the store holds, sends the store's validators, and its
	// 2xx is stored; no answer from the store carries a stored Freshness or
	// Fresh-After (SPEC §13 "Reads that carry Fresh-After").
	CaseFreshAfterStore = "fresh-after-store"
	// CaseLate304 is a revalidation whose 304 the server holds while another
	// read stores a newer version: once the 304 arrives, a cache-only read
	// still answers the newer version.
	CaseLate304           = "late-304"
	CaseErrorsPassThrough = "errors-pass-through" // #nosec G101 -- a case name, not a credential
)

// accountID is the account the client-level checks address.
const accountID = "999"

// DefaultCaseTimeout is each case's budget unless WithCaseTimeout gives
// another: a deadline set when the case starts and shared by every call it
// makes, so an executor that hangs fails the case rather than the suite. SPEC
// §13 rule 2 lets an executor resend an idempotent request under its own
// policy, and a read-retry policy like Ktor's default (three retries at 1, 2
// and 4 s plus up to 1 s jitter each, ~10 s per failing read) spends ~20 s in
// error-keeps-stored, which reads two 5xx; 60 s leaves room for that, and for
// the client reads statuses-pass-through and non-idempotent-once answer 500
// or 503, which pay the same waits. An executor whose policy waits longer
// passes a larger budget, or, better, shortens its backoff for a conformance
// run: keep the retry rule (what is resent, how many times) and shorten only
// the wait.
const DefaultCaseTimeout = 60 * time.Second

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

// Option configures CheckWith and RunWith.
type Option func(*config)

type config struct {
	caseTimeout time.Duration
}

// WithCaseTimeout sets each case's budget: the whole case, every call it
// makes and every wait between an executor's own resends, must finish within
// d. It is the deadline of every context the case passes, so it binds an
// executor that honours its context; Check reports a case that ran past it
// once the case returns. d <= 0 means DefaultCaseTimeout, so it also undoes
// an earlier WithCaseTimeout in the same options.
func WithCaseTimeout(d time.Duration) Option {
	// Settled here, not in the closure, so one option shared by parallel
	// runs only ever writes each run's own config.
	if d <= 0 {
		d = DefaultCaseTimeout
	}
	return func(c *config) { c.caseTimeout = d }
}

// Run runs Check against e and reports each failed case through t.
func Run(t testing.TB, e basecamp.Executor) Report {
	t.Helper()
	return RunWith(t, e)
}

// RunWith is Run with options, such as WithCaseTimeout.
func RunWith(t testing.TB, e basecamp.Executor, opts ...Option) Report {
	t.Helper()
	report := CheckWith(e, opts...)
	for _, c := range report.Cases {
		for _, f := range c.Failures {
			t.Errorf("executor conformance %s: %s", c.Name, f)
		}
	}
	return report
}

// Check runs every case against e, each within DefaultCaseTimeout, and
// returns the report.
func Check(e basecamp.Executor) Report { return CheckWith(e) }

// CheckWith runs every case against e, each within its budget
// (DefaultCaseTimeout unless WithCaseTimeout says otherwise), and returns the
// report. A case that runs past its budget fails, saying so.
func CheckWith(e basecamp.Executor, opts ...Option) Report {
	cfg := config{caseTimeout: DefaultCaseTimeout}
	for _, opt := range opts {
		opt(&cfg)
	}
	cases := []struct {
		name string
		fn   func(*suite)
	}{
		{CaseSendsAsGiven, (*suite).sendsAsGiven},
		{CaseStatusesPassThrough, (*suite).statusesPassThrough},
		{CaseNonIdempotentOnce, (*suite).nonIdempotentOnce},
		{CaseWriteRedirectNotFollowed, (*suite).writeRedirectNotFollowed},
		{CaseCacheMiss, (*suite).cacheMiss},
		{CaseRevalidation, (*suite).revalidation},
		{CaseErrorKeepsStored, (*suite).errorKeepsStored},
		{CaseRedirectedReadWhole, (*suite).redirectedReadWhole},
		{CaseStreamingBody, (*suite).streamingBody},
		{CaseCancellation, (*suite).cancellation},
		{CaseReadYourWrites, (*suite).readYourWrites},
		{CaseFreshAfterStore, (*suite).freshAfterStore},
		{CaseLate304, (*suite).late304},
		{CaseErrorsPassThrough, (*suite).errorsPassThrough},
	}
	var report Report
	for _, c := range cases {
		s := newSuite(e, cfg.caseTimeout)
		func() {
			defer s.close()
			defer func() {
				if p := recover(); p != nil {
					s.failf("panicked: %v", p)
				}
			}()
			c.fn(s)
		}()
		if !time.Now().Before(s.deadline) {
			s.failf("did not finish within %s, the case's budget (WithCaseTimeout)", cfg.caseTimeout)
		}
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
	// deadline is the case's budget from its start: every call the case
	// makes, and every wait, ends by it.
	deadline time.Time
}

func newSuite(e basecamp.Executor, budget time.Duration) *suite {
	s := &suite{e: e, deadline: time.Now().Add(budget)}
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

// grace is cancelGrace, or what is left of the case's budget when less.
func (s *suite) grace() time.Duration {
	return max(min(cancelGrace, time.Until(s.deadline)), 0)
}

// callContext bounds a call by the case's deadline.
func (s *suite) callContext(ctx context.Context) (context.Context, context.CancelFunc) {
	return context.WithDeadline(ctx, s.deadline)
}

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

// execute calls the executor directly, by the case's deadline, and returns
// the response with its body read.
// answered is what a case reads of a response: execute has already read and
// closed the body.
type answered struct {
	StatusCode int
	Header     http.Header
}

func (s *suite) execute(ctx context.Context, req *basecamp.ExecutorRequest) (*answered, []byte, error) {
	ctx, cancel := s.callContext(ctx)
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
	// A response with no Body (a redirect an executor built itself, say) is
	// read as empty.
	if resp.Body == nil {
		return &answered{StatusCode: resp.StatusCode, Header: resp.Header}, nil, nil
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
	return s.accountFor(accountID)
}

// accountFor is account for the account id.
func (s *suite) accountFor(id string) (*basecamp.AccountClient, *countingExecutor) {
	return s.accountOn(id, s.e)
}

// accountOn is accountFor over e, the executor under test or a wrapper of it.
func (s *suite) accountOn(id string, e basecamp.Executor) (*basecamp.AccountClient, *countingExecutor) {
	counter := &countingExecutor{inner: e}
	// The client fills each request's retry policy from its own settings, and
	// an executor honouring it waits that long: a millisecond keeps the
	// suite's retry checks quick.
	client := basecamp.NewClient(&basecamp.Config{BaseURL: s.srv.URL}, nil, basecamp.WithExecutor(counter),
		basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond))
	return client.ForAccount(id), counter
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
		ctx, cancel := s.callContext(context.Background())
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
	ctx, cancel := s.callContext(context.Background())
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

// writeRedirectPaths are the write-redirect-not-followed server's paths: a
// PUT answered 302, a POST answered 307, the client's project update
// (account and project 302) answered 302, and the Location all three name,
// which answers anything so a followed hop succeeds and is counted there.
const (
	writeRedirectPut     = "/write-redirect/put"
	writeRedirectPost    = "/write-redirect/post"
	writeRedirectLanded  = "/write-redirect/landed"
	writeRedirectAccount = 302
)

// pathCounts counts the requests the server saw at each path.
type pathCounts struct {
	mu     sync.Mutex
	counts map[string]int
}

func (p *pathCounts) add(path string) {
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.counts == nil {
		p.counts = map[string]int{}
	}
	p.counts[path]++
}

func (p *pathCounts) of(path string) int {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.counts[path]
}

// writeRedirectNotFollowed: a write answered by a same-origin redirect,
// directly (a PUT answered 302, a POST answered 307) and through a client (a
// project update answered 302). The executor returns the 3xx and sends
// nothing to its Location (SPEC §13 "Request Executor" rule 4, "Redirect
// Handling"): a followed write is a different write (bc3 302s a recurring
// entry's PUT to its occurrence) or a bodiless GET whose 200 reads as the
// write's success. Any request at the Location counts, whatever its method.
func (s *suite) writeRedirectNotFollowed() {
	clientPath := fmt.Sprintf("/%d/projects/%d.json", writeRedirectAccount, writeRedirectAccount)
	var seen pathCounts
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		seen.add(r.URL.Path)
		switch r.URL.Path {
		case writeRedirectPut, clientPath:
			w.Header().Set("Location", writeRedirectLanded)
			w.Header().Set("X-Request-Id", "req-302")
			w.WriteHeader(http.StatusFound)
		case writeRedirectPost:
			w.Header().Set("Location", writeRedirectLanded)
			w.Header().Set("X-Request-Id", "req-307")
			w.WriteHeader(http.StatusTemporaryRedirect)
		case writeRedirectLanded:
			w.Header().Set("Content-Type", "application/json")
			_, _ = io.WriteString(w, storedBody)
		default:
			http.NotFound(w, r)
		}
	})

	for _, wr := range []struct {
		method, path string
		status       int
	}{
		{http.MethodPut, writeRedirectPut, http.StatusFound},
		{http.MethodPost, writeRedirectPost, http.StatusTemporaryRedirect},
	} {
		before := seen.of(writeRedirectLanded)
		req := s.request(wr.method, wr.path, wr.method == http.MethodPut, basecamp.BytesBody("application/json", []byte(`{"name":"redirected"}`)))
		req.Operation = basecamp.OperationInfo{Service: "Conformance", Operation: "Redirected" + wr.method, ResourceType: "conformance", IsMutation: true}
		resp, _, err := s.execute(context.Background(), req)
		// A wrapped default executor may say the 3xx as the SDK's own
		// api_error carrying that status: the same verdict, not a follow.
		var verdict *basecamp.Error
		switch {
		case err != nil && errors.As(err, &verdict) && verdict.Code == basecamp.CodeAPI && verdict.HTTPStatus == wr.status:
		case err != nil:
			s.failf("%s answered %d: Execute returned an error instead of the %d: %v", wr.method, wr.status, wr.status, err)
		case resp.StatusCode != wr.status:
			s.failf("%s answered %d: executor returned %d, not the %d", wr.method, wr.status, resp.StatusCode, wr.status)
		}
		if sent := seen.of(wr.path); sent != 1 {
			s.failf("%s answered %d reached the server %d times, not once", wr.method, wr.status, sent)
		}
		if followed := seen.of(writeRedirectLanded) - before; followed != 0 {
			s.failf("%s answered %d was followed: %d request(s) reached its Location; a write's redirect is returned, never followed", wr.method, wr.status, followed)
		}
	}

	account, counter := s.accountFor(strconv.Itoa(writeRedirectAccount))
	before := seen.of(writeRedirectLanded)
	ctx, cancel := s.callContext(context.Background())
	defer cancel()
	_, err := account.Projects().Update(ctx, writeRedirectAccount, &basecamp.UpdateProjectRequest{Name: "redirected"})
	var sdkErr *basecamp.Error
	switch {
	case err == nil:
		s.failf("client: a project update answered 302 succeeded")
	case !errors.As(err, &sdkErr):
		s.failf("client: a project update answered 302 returned %v, not api_error 302", err)
	case sdkErr.Code != basecamp.CodeAPI || sdkErr.HTTPStatus != http.StatusFound:
		s.failf("client: a project update answered 302 surfaced as %s (HTTP %d), not api_error 302", sdkErr.Code, sdkErr.HTTPStatus)
	}
	if n := counter.calls.Load(); n != 1 {
		s.failf("client: %d executes for one update, not 1", n)
	}
	if sent := seen.of(clientPath); sent != 1 {
		s.failf("client: the update reached the server %d times, not once", sent)
	}
	if followed := seen.of(writeRedirectLanded) - before; followed != 0 {
		s.failf("client: the update's 302 was followed: %d request(s) reached its Location", followed)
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
		ctx, cancel := s.callContext(context.Background())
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
	ctx, cancel := s.callContext(context.Background())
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

// The resource error-keeps-stored reads: 200 with an ETag until the case
// turns its failure on.
const (
	storedAccount   = "1"
	storedProjectID = 9
	storedPath      = "/1/projects/9.json"
	storedETag      = `"v9"`
	storedName      = "Stored"
	storedBody      = `{"id": 9, "status": "active", "created_at": "2025-01-01T00:00:00Z", ` +
		`"updated_at": "2025-01-01T00:00:00Z", "name": "Stored", ` +
		`"url": "https://3.basecampapi.com/1/projects/9.json", ` +
		`"app_url": "https://3.basecamp.com/1/projects/9"}`
)

// failingStatuses are the 5xx statuses error-keeps-stored answers a read of
// its stored resource with, in order.
var failingStatuses = []int{http.StatusServiceUnavailable, http.StatusInternalServerError}

// writeStatus answers with status and the suite's JSON error body.
func writeStatus(w http.ResponseWriter, status int) {
	w.Header().Set("X-Request-Id", "req-"+strconv.Itoa(status))
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_, _ = io.WriteString(w, `{"error":"conformance status"}`)
}

// cachedRead is what a cache-only read through a client came back with:
// hit with the project's name, a miss, or other, saying what it was.
type cachedRead struct {
	hit, miss bool
	name      string
	// body is what the executor returned for the hit, byte for byte.
	body  string
	other string
}

// bodyRecorder keeps the body the executor under test last returned for the
// stored resource, so a hit is judged by the bytes stored, not only by what
// decodes from them.
type bodyRecorder struct {
	inner basecamp.Executor
	mu    sync.Mutex
	last  []byte
}

func (b *bodyRecorder) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	resp, err := b.inner.Execute(ctx, req)
	if err != nil || resp == nil || resp.Body == nil || req.URL.Path != storedPath {
		return resp, err
	}
	body, readErr := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if readErr != nil {
		return nil, readErr
	}
	b.mu.Lock()
	b.last = body
	b.mu.Unlock()
	resp.Body = io.NopCloser(bytes.NewReader(body))
	return resp, nil
}

func (b *bodyRecorder) take() string {
	b.mu.Lock()
	defer b.mu.Unlock()
	body := string(b.last)
	b.last = nil
	return body
}

func (s *suite) readStored(account *basecamp.AccountClient, policy basecamp.CachePolicy) (*basecamp.Project, error) {
	ctx, cancel := s.callContext(context.Background())
	defer cancel()
	ctx = basecamp.WithRequestOptions(ctx, basecamp.RequestOptions{CachePolicy: policy})
	return account.Projects().Get(ctx, storedProjectID)
}

func (s *suite) cachedRead(account *basecamp.AccountClient, bodies *bodyRecorder) cachedRead {
	bodies.take()
	project, err := s.readStored(account, basecamp.CachePolicyCacheOnly)
	var sdkErr *basecamp.Error
	switch {
	case err == nil:
		return cachedRead{hit: true, name: project.Name, body: bodies.take()}
	case errors.As(err, &sdkErr) && sdkErr.Code == basecamp.CodeCacheMiss:
		return cachedRead{miss: true}
	case errors.As(err, &sdkErr):
		return cachedRead{other: fmt.Sprintf("surfaced %s (HTTP %d)", sdkErr.Code, sdkErr.HTTPStatus)}
	default:
		return cachedRead{other: fmt.Sprintf("returned %v", err)}
	}
}

// errorKeepsStored: a read stored, then the same read answered 503 (then
// 500), through a client, as observe reads: CachePolicyNetworkOnly to fetch,
// CachePolicyCacheOnly to read what is stored. The 5xx surfaces as api_error
// and leaves the stored copy alone (SPEC §13 "Request Executor" rule 3): an
// executor that answered the cache-only read before the 5xx answers it the
// same after, not with the error and not with a miss. One that stores
// nothing (a cache-only miss after the first read) must still miss after
// the 5xx, not serve the error it stored. A hit is the body the server sent,
// byte for byte, not merely one that decodes to the same name.
// The project read-your-writes updates and reads, which no other case reads.
const (
	rywProjectID = 11
	rywPath      = "/999/projects/11.json"
	rywToken     = "v1.conformance-ryw" // #nosec G101 -- a Fresh-After token, not a credential
	rywName      = "Read your writes"
	rywBody      = `{"id": 11, "status": "active", "created_at": "2025-01-01T00:00:00Z", ` +
		`"updated_at": "2025-01-01T00:00:00Z", "name": "Read your writes"}`
)

// readYourWrites checks, through a client, that a read after a write carries
// the write's Fresh-After token exactly once, that the stale answer it gets
// comes back as the read's result, and that a cache-only read of the same
// project then misses: an executor that stored the stale answer fails, one
// with no store or that honours no-store passes.
func (s *suite) readYourWrites() {
	var (
		mu      sync.Mutex
		carried [][]string
	)
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		if onlyIfCached(r.Header) {
			// Nothing is stored here (RFC 9111 §5.2.1.7).
			w.WriteHeader(http.StatusGatewayTimeout)
			return
		}
		if r.URL.Path != rywPath {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		switch r.Method {
		case http.MethodPut:
			w.Header().Set("Fresh-After", rywToken)
		case http.MethodGet:
			mu.Lock()
			carried = append(carried, r.Header.Values("Fresh-After"))
			mu.Unlock()
			w.Header().Set("ETag", `"ryw"`)
			w.Header().Set("Freshness", "stale")
			w.Header().Set("Cache-Control", "private, no-store")
		default:
			w.WriteHeader(http.StatusMethodNotAllowed)
			return
		}
		_, _ = io.WriteString(w, rywBody)
	})

	account, _ := s.account()
	ctx, cancel := s.callContext(context.Background())
	defer cancel()
	if _, err := account.Projects().Update(ctx, rywProjectID, &basecamp.UpdateProjectRequest{Name: rywName}); err != nil {
		s.failf("the update failed: %v", err)
		return
	}
	project, err := account.Projects().Get(ctx, rywProjectID)
	switch {
	case err != nil:
		s.failf("the read after the update failed: %v", err)
	case project.Name != rywName:
		s.failf("the read after the update came back as %q, want %q", project.Name, rywName)
	}
	mu.Lock()
	seen := carried
	mu.Unlock()
	switch {
	case len(seen) == 0:
		s.failf("the read after the update never reached the server")
	case len(seen[0]) != 1 || seen[0][0] != rywToken:
		s.failf("the read after the update reached the server with Fresh-After %q, want %q exactly once", seen[0], rywToken)
	}

	cached := basecamp.WithRequestOptions(ctx, basecamp.RequestOptions{CachePolicy: basecamp.CachePolicyCacheOnly})
	project, err = account.Projects().Get(cached, rywProjectID)
	var sdkErr *basecamp.Error
	switch {
	case err == nil:
		s.failf("a cache-only read after the stale answer was answered (%q): the executor stored a Freshness: stale response", project.Name)
	case !errors.As(err, &sdkErr) || sdkErr.Code != basecamp.CodeCacheMiss:
		s.failf("a cache-only read after the stale answer returned %v, want cache_miss", err)
	}
}

// The URL fresh-after-store reads, the token its read sends, and the one the
// server answers step 4 with.
const (
	fasPath          = "/fresh-after-store/plain.json"
	fasSentToken     = "v1.conformance-write"             // #nosec G101 -- a Fresh-After token, not a credential
	fasAnsweredToken = "v1.conformance-fresh-after-store" // #nosec G101 -- a Fresh-After token, not a credential
)

// fasETag is the ETag of fresh-after-store's version v.
func fasETag(v int) string { return `"fresh-after-store-` + strconv.Itoa(v) + `"` }

// fasSeen is what the server saw of one read.
type fasSeen struct{ ifNoneMatch string }

// fasAnswer is how one read came back: its status, the version its body
// names (0 when none), its headers, or its error, or a miss.
type fasAnswer struct {
	status  int
	version int
	header  http.Header
	err     error
	miss    bool
}

// claims names the freshness claims h carries, "" when it carries none.
func claims(h http.Header) string {
	var found []string
	for _, name := range []string{"Freshness", "Fresh-After"} {
		if values := h.Values(name); len(values) > 0 {
			found = append(found, fmt.Sprintf("%s %q", name, values))
		}
	}
	return strings.Join(found, " and ")
}

// freshAfterStore: a GET carrying Fresh-After goes to the origin whatever
// the store holds, sends the validators the store sends for its URL, and its
// 2xx is stored; no Fresh-After or Freshness is stored, so a cache-only
// answer carries neither, and a 304 answered from the store carries only the
// 304's own (SPEC §13 "Cache Policy and Reactive Reads", "Reads that carry
// Fresh-After"). Six direct executes on a URL no other case reads. An
// executor with no store passes by missing in steps 3 and 5; one that sends
// no validators is not asked for them.
func (s *suite) freshAfterStore() {
	var (
		mu      sync.Mutex
		step    int
		version = 1
		seen    = map[int][]fasSeen{}
	)
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		// RFC 9111 §5.2.1.7: nothing is stored here, so only-if-cached is a
		// 504.
		if onlyIfCached(r.Header) {
			w.WriteHeader(http.StatusGatewayTimeout)
			return
		}
		if r.URL.Path != fasPath {
			http.NotFound(w, r)
			return
		}
		validator := r.Header.Get("If-None-Match")
		mu.Lock()
		current, at := version, step
		seen[at] = append(seen[at], fasSeen{ifNoneMatch: validator})
		mu.Unlock()
		w.Header().Set("ETag", fasETag(current))
		if validator == fasETag(current) {
			// Bare: no Freshness, no Fresh-After.
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Cache-Control", "private, max-age=3600")
		if at == 4 {
			w.Header().Set("Freshness", "fresh")
			w.Header().Set("Fresh-After", fasAnsweredToken)
		}
		_, _ = io.WriteString(w, `{"fetched":`+strconv.Itoa(current)+`}`)
	})
	// read runs step n: a GET of fasPath under policy, carrying Fresh-After
	// when freshAfter is set, as the SDK hands it on.
	read := func(n int, policy basecamp.CachePolicy, freshAfter bool) fasAnswer {
		mu.Lock()
		step = n
		mu.Unlock()
		req := s.request(http.MethodGet, fasPath, true, nil)
		switch policy {
		case basecamp.CachePolicyCacheOnly:
			req.Header.Set("Cache-Control", "only-if-cached")
		case basecamp.CachePolicyNetworkOnly:
			req.Header.Set("Cache-Control", "no-cache")
		case basecamp.CachePolicyDefault:
		}
		if freshAfter {
			// As the SDK sends a read carrying tokens: with no-cache, unless
			// the call set its own Cache-Control.
			req.Header.Set("Fresh-After", fasSentToken)
			if req.Header.Get("Cache-Control") == "" {
				req.Header.Set("Cache-Control", "no-cache")
			}
		}
		req.RequestOptions = basecamp.RequestOptions{CachePolicy: policy}
		resp, body, err := s.execute(context.Background(), req)
		switch {
		case errors.Is(err, basecamp.ErrCacheMiss):
			return fasAnswer{miss: true}
		case err != nil:
			return fasAnswer{err: err}
		case policy == basecamp.CachePolicyCacheOnly && resp.StatusCode == http.StatusGatewayTimeout:
			return fasAnswer{miss: true}
		}
		var got struct {
			Fetched int `json:"fetched"`
		}
		_ = json.Unmarshal(body, &got)
		return fasAnswer{status: resp.StatusCode, version: got.Fetched, header: resp.Header}
	}
	sent := func(n int) []fasSeen {
		mu.Lock()
		defer mu.Unlock()
		return seen[n]
	}
	describe := func(a fasAnswer) string {
		switch {
		case a.miss:
			return "missed"
		case a.err != nil:
			return fmt.Sprintf("returned %v", a.err)
		default:
			return fmt.Sprintf("answered %d with version %d", a.status, a.version)
		}
	}

	// (1) Version 1, stored by a plain read.
	if first := read(1, basecamp.CachePolicyDefault, false); first.err != nil || first.miss || first.status != http.StatusOK || first.version != 1 {
		s.failf("step 1: the first read %s, want 200 with version 1", describe(first))
		return
	}
	// (2) A networkOnly read: whether the executor sends validators.
	if second := read(2, basecamp.CachePolicyNetworkOnly, false); second.err != nil || second.miss {
		s.failf("step 2: the networkOnly read %s", describe(second))
		return
	}
	reads := sent(2)
	validates := len(reads) > 0 && reads[0].ifNoneMatch == fasETag(1)
	// (3) A cacheOnly read: whether the executor has a store.
	var stores bool
	switch third := read(3, basecamp.CachePolicyCacheOnly, false); {
	case third.miss:
	case third.err == nil && third.status == http.StatusOK && third.version == 1:
		stores = true
	default:
		s.failf("step 3: the cache-only read after version 1 was stored %s", describe(third))
		return
	}

	// (4) A default-policy read carrying Fresh-After and Cache-Control:
	// no-cache, as the SDK sends it, after the write that made version 2.
	// A store that keys on the policy in its options alone, ignoring the
	// request's directives, must still send it.
	mu.Lock()
	version = 2
	mu.Unlock()
	fourth := read(4, basecamp.CachePolicyDefault, true)
	switch reads := sent(4); {
	case len(reads) == 0:
		s.failf("step 4: a read carrying Fresh-After never reached the server (it %s): a store never answers one, since its copy predates the write", describe(fourth))
	case validates && reads[0].ifNoneMatch != fasETag(1):
		s.failf("step 4: a read carrying Fresh-After reached the server with If-None-Match %q, want %q: a store sends it the validators it sends for any read of the URL", reads[0].ifNoneMatch, fasETag(1))
	}
	if fourth.err != nil || fourth.miss || fourth.status != http.StatusOK || fourth.version != 2 {
		s.failf("step 4: the read carrying Fresh-After %s, want the server's 200 with version 2", describe(fourth))
	} else if f, t := fourth.header.Values("Freshness"), fourth.header.Values("Fresh-After"); len(f) != 1 || f[0] != "fresh" || len(t) != 1 || t[0] != fasAnsweredToken {
		s.failf("step 4: the read carrying Fresh-After came back with Freshness %q and Fresh-After %q, want %q and %q: the answer is the server's 200, both headers included, which the SDK captures and require reads", f, t, "fresh", fasAnsweredToken)
	}

	// (5) A cacheOnly read: the store holds version 2, with no claim.
	fifth := read(5, basecamp.CachePolicyCacheOnly, false)
	switch {
	case stores && fifth.miss:
		s.failf("step 5: the cache-only read missed: the store dropped what it held rather than storing the 200 the read carrying Fresh-After got")
	case stores && fifth.err == nil && fifth.version == 1:
		s.failf("step 5: the cache-only read answered version 1, not version 2: the store skipped the read carrying Fresh-After, and still holds the body from before the write")
	case stores && (fifth.err != nil || fifth.status != http.StatusOK || fifth.version != 2):
		s.failf("step 5: the cache-only read %s, want 200 with version 2", describe(fifth))
	}
	if fifth.err == nil && !fifth.miss {
		if found := claims(fifth.header); found != "" {
			s.failf("step 5: the cache-only read answered carrying %s: a store never keeps either header, which describes one exchange", found)
		}
	}

	// (6) A networkOnly read carrying Fresh-After, as the SDK sends one: a
	// store revalidates it, and the bare 304 is answered from the entry.
	sixth := read(6, basecamp.CachePolicyNetworkOnly, true)
	switch reads := sent(6); {
	case len(reads) == 0:
		s.failf("step 6: a networkOnly read carrying Fresh-After never reached the server (it %s)", describe(sixth))
	case validates && stores && reads[0].ifNoneMatch != fasETag(2):
		s.failf("step 6: a read carrying Fresh-After reached the server with If-None-Match %q, want %q, the ETag of the 200 stored in step 4", reads[0].ifNoneMatch, fasETag(2))
	}
	if sixth.err != nil || sixth.miss || sixth.status != http.StatusOK || sixth.version != 2 {
		s.failf("step 6: the networkOnly read carrying Fresh-After %s, want 200 with version 2", describe(sixth))
	} else if found := claims(sixth.header); found != "" {
		s.failf("step 6: the answer to a bare 304 carried %s: a 304 answered from the store carries the 304's own Freshness and Fresh-After, never the stored response's", found)
	}
}

func (s *suite) errorKeepsStored() {
	var failing atomic.Int64
	defer failing.Store(0)
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		// RFC 9111 §5.2.1.7: nothing is stored here, so only-if-cached is a
		// 504.
		if onlyIfCached(r.Header) {
			w.WriteHeader(http.StatusGatewayTimeout)
			return
		}
		if r.URL.Path != storedPath {
			http.NotFound(w, r)
			return
		}
		// Once the case says so, every read that reaches the server is a
		// 5xx, conditional or not.
		if status := int(failing.Load()); status != 0 {
			writeStatus(w, status)
			return
		}
		w.Header().Set("ETag", storedETag)
		// Fresh for an hour, so an HTTP-cache-style store answers
		// only-if-cached from it.
		w.Header().Set("Cache-Control", "max-age=3600")
		if r.Header.Get("If-None-Match") == storedETag {
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, storedBody)
	})

	bodies := &bodyRecorder{inner: s.e}
	account, _ := s.accountOn(storedAccount, bodies)
	project, err := s.readStored(account, basecamp.CachePolicyNetworkOnly)
	if err != nil {
		s.failf("the first read failed: %v", err)
		return
	}
	if project.Name != storedName {
		s.failf("the first read came back as %s", project.Name)
	}
	var stores bool
	switch first := s.cachedRead(account, bodies); {
	case first.hit:
		stores = true
		switch {
		case first.name != storedName:
			s.failf("the cache-only read after the first read came back as %s", first.name)
		case first.body != storedBody:
			s.failf("the cache-only read after the first read came back with a body other than the one the server sent: %q", first.body)
		}
	case first.miss:
		stores = false
	default:
		s.failf("the cache-only read after the first read %s, not the stored copy or cache_miss", first.other)
		return
	}
	for _, status := range failingStatuses {
		failing.Store(int64(status))
		_, err := s.readStored(account, basecamp.CachePolicyNetworkOnly)
		var sdkErr *basecamp.Error
		switch {
		case err == nil:
			s.failf("%d: the read answered %d succeeded", status, status)
		case !errors.As(err, &sdkErr):
			s.failf("%d: the read returned %v, not api_error %d", status, err, status)
		case sdkErr.Code != basecamp.CodeAPI || sdkErr.HTTPStatus != status:
			s.failf("%d: the read surfaced %s (HTTP %d), not api_error %d", status, sdkErr.Code, sdkErr.HTTPStatus, status)
		}
		switch after := s.cachedRead(account, bodies); {
		case after.hit && stores && after.name == storedName && after.body == storedBody:
		case after.hit && stores && after.name == storedName:
			s.failf("%d: the cache-only read after it came back with a body other than the stored copy's: %q", status, after.body)
		case after.hit:
			s.failf("%d: the cache-only read after it came back as %s, not the stored copy", status, after.name)
		case after.miss && stores:
			s.failf("%d: the cache-only read after it missed: the %d removed the stored copy, which a 5xx leaves alone", status, status)
		case after.miss:
		default:
			s.failf("%d: the cache-only read after it %s: the %d replaced the stored copy", status, after.other, status)
		}
	}
}

// The download redirected-read-whole reads: hop 1, answered with a
// long-lived 302 and no body, and the file it leads to on the same origin,
// at a signed-style URL whose query is part of the address.
const (
	downloadPath     = "/download/hop1"
	downloadFilePath = "/download/file"
	downloadFileURL  = downloadFilePath + "?sig=conformance"
	// downloadFile is never empty, so an empty body is never the file.
	downloadFile = "conformance download file"
)

// leadsTo reports whether location, resolved against from, is the server's
// absolute URL for pathAndQuery, compared whole as a string: scheme,
// userinfo, host, port, escaped path and query.
func (s *suite) leadsTo(from *url.URL, location, pathAndQuery string) bool {
	if location == "" {
		return false
	}
	ref, err := url.Parse(location)
	if err != nil {
		return false
	}
	return from.ResolveReference(ref).String() == s.url(pathAndQuery).String()
}

// errHop1Captured stops the SDK's download once it has handed hop 1 over.
var errHop1Captured = errors.New("executortest: hop 1 captured")

// downloadHop1 is download hop 1 exactly as the SDK hands it to an executor:
// a real AccountClient.DownloadURL on a client whose executor keeps the
// request it is given and sends nothing. Its operation, User-Agent, retry
// policy (SPEC §14's hop-1 set under the client's settings), absent request
// options and the SDK's own download mark are the SDK's, not the suite's.
func (s *suite) downloadHop1() (*basecamp.ExecutorRequest, error) {
	var captured *basecamp.ExecutorRequest
	capture := basecamp.ExecutorFunc(func(_ context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
		if captured == nil {
			c := *req
			captured = &c
		}
		return nil, errHop1Captured
	})
	client := basecamp.NewClient(&basecamp.Config{BaseURL: s.srv.URL}, nil, basecamp.WithExecutor(capture),
		basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond))
	ctx, cancel := s.callContext(context.Background())
	defer cancel()
	if _, err := client.ForAccount(accountID).DownloadURL(ctx, s.srv.URL+downloadPath); captured == nil {
		return nil, fmt.Errorf("the SDK's DownloadURL handed the executor no request: %w", err)
	}
	return captured, nil
}

// redirectedReadWhole: a download's hop 1 (SPEC §14) as the SDK sends it,
// built by the SDK's own DownloadURL (a GET carrying only User-Agent, marked
// Account/DownloadURL with no OperationID, default policy), answered with a
// long-lived 302 and no body to a file on the same origin, executed three
// times, so an executor that stores the first answer serves the later ones
// from its store. Each answer is the redirect exactly as sent (a 302 whose
// Location resolves to the file's whole URL, query included; the SDK reads
// it and fetches the file) or the file (the executor followed it). A 2xx with
// any other body is what the SDK hands the caller as the file: an executor
// that keeps the redirect's empty body under the download's URL as a 2xx
// serves an empty file.
func (s *suite) redirectedReadWhole() {
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case r.URL.Path == downloadPath:
			w.Header().Set("Location", downloadFileURL)
			w.Header().Set("Cache-Control", "max-age=31536000")
			// No body: net/http writes the one Content-Length: 0 itself.
			w.WriteHeader(http.StatusFound)
		case r.URL.Path == downloadFilePath && r.URL.Query().Get("sig") == "conformance":
			w.Header().Set("Content-Type", "application/octet-stream")
			w.Header().Set("Cache-Control", "max-age=31536000")
			w.Header().Set("ETag", `"vfile"`)
			_, _ = io.WriteString(w, downloadFile)
		default:
			http.NotFound(w, r)
		}
	})
	hop1, err := s.downloadHop1()
	if err != nil {
		s.failf("%v", err)
		return
	}
	for read := 1; read <= 3; read++ {
		// A fresh copy each time, so nothing an executor did to one read's
		// request reaches the next.
		req := *hop1
		req.Header = hop1.Header.Clone()
		u := *hop1.URL
		req.URL = &u
		resp, body, err := s.execute(context.Background(), &req)
		switch {
		case err != nil:
			s.failf("read %d: Execute returned an error: %v", read, err)
		case resp.StatusCode >= 300 && resp.StatusCode <= 399:
			// The redirect as the server sent it: its 302, and a Location
			// that resolves against hop 1 to the file's whole URL.
			location := resp.Header.Get("Location")
			if resp.StatusCode != http.StatusFound || !s.leadsTo(hop1.URL, location, downloadFileURL) {
				if location == "" {
					location = "missing"
				}
				s.failf("read %d: returned %d with Location %s, not the redirect the server sent", read, resp.StatusCode, location)
			}
		case resp.StatusCode >= 200 && resp.StatusCode <= 299:
			if string(body) != downloadFile {
				s.failf("read %d: returned %d with %d bytes that are not the file; a redirect's empty body kept as a %d is handed to the caller as the file", read, resp.StatusCode, len(body), resp.StatusCode)
			}
		default:
			s.failf("read %d: returned %d, not the redirect or the file", read, resp.StatusCode)
		}
	}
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
		case <-time.After(time.Until(s.deadline)):
		}
		w.WriteHeader(http.StatusOK)
	})
	// Released only once both runs have their verdicts, so a request an
	// executor left open is still held when the case looks for its end; the
	// release then lets that send finish rather than leak past the case.
	defer close(release)

	run := func(label string, call func(ctx context.Context) error) {
		if !time.Now().Before(s.deadline) {
			// The budget is spent: Check reports it, and no probe starts after it.
			return
		}
		held := &heldRun{received: make(chan struct{}, 1), ended: make(chan struct{}, 1)}
		current.Store(held)
		ctx, cancel := s.callContext(context.Background())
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
		case <-time.After(time.Until(s.deadline)):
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
		case <-time.After(s.grace()):
			s.failf("%s: did not return within %s of its context being cancelled", label, cancelGrace)
		}
		// Returning is not enough: every exchange the call opened must end at
		// the server too, counted against the arrivals at the verdict.
		deadline := time.After(s.grace())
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

// The URL late-304 reads, and how long it waits for a read to reach the
// server or come back before it stops waiting.
const (
	latePath = "/late-304/plain.json"
	lateWait = 5 * time.Second
)

// lateETag is the ETag of late-304's version v.
func lateETag(v int) string { return `"late-304-` + strconv.Itoa(v) + `"` }

// lateRead is a late-304 read of latePath as the SDK hands it on under
// policy: the directive the policy means, and the policy in its options.
func (s *suite) lateRead(policy basecamp.CachePolicy) *basecamp.ExecutorRequest {
	req := s.request(http.MethodGet, latePath, true, nil)
	switch policy {
	case basecamp.CachePolicyCacheOnly:
		req.Header.Set("Cache-Control", "only-if-cached")
	case basecamp.CachePolicyNetworkOnly:
		req.Header.Set("Cache-Control", "no-cache")
	case basecamp.CachePolicyDefault:
	}
	req.RequestOptions = basecamp.RequestOptions{CachePolicy: policy}
	return req
}

// lateCached is what a cache-only read of latePath came back with: hit with
// the version its body names (0 when it names none), a miss, or other, saying
// what it was.
type lateCached struct {
	hit, miss bool
	version   int
	other     string
}

// String says what the read answered, for a failure.
func (c lateCached) String() string {
	switch {
	case c.miss:
		return "missed"
	case c.hit && c.version == 0:
		return "answered version unknown"
	case c.hit:
		return "answered version " + strconv.Itoa(c.version)
	default:
		return c.other
	}
}

func (s *suite) lateCachedRead() lateCached {
	resp, body, err := s.execute(context.Background(), s.lateRead(basecamp.CachePolicyCacheOnly))
	switch {
	case errors.Is(err, basecamp.ErrCacheMiss):
		return lateCached{miss: true}
	case err != nil:
		return lateCached{other: fmt.Sprintf("returned %v", err)}
	case resp.StatusCode == http.StatusGatewayTimeout:
		return lateCached{miss: true}
	case resp.StatusCode != http.StatusOK:
		return lateCached{other: fmt.Sprintf("answered %d", resp.StatusCode)}
	}
	var got struct {
		Fetched int `json:"fetched"`
	}
	_ = json.Unmarshal(body, &got)
	return lateCached{hit: true, version: got.Fetched}
}

// lateAnswer is how read A came back.
type lateAnswer struct {
	status int
	err    error
}

// late304: a 304 that arrives after a newer response was stored refreshes
// only the entry its own request validated (SPEC §13 "Page walks", §17 step
// 2): it never writes the older entry back over the newer one. A plain read
// stores version 1; read A, networkOnly so a store with a fresh entry still
// sends it, goes out carrying If-None-Match for version 1, and the server
// holds its reply; meanwhile read B, networkOnly too, stores version 2 under
// another ETag; then A is answered with a bare 304. A comes back 2xx, and a
// cache-only read still answers version 2. An executor that stores nothing,
// sends no validator, or never lets B past the held A passes. Go has no page
// walks, so only the half outside a walk runs here.
func (s *suite) late304() {
	const label = "outside a walk"
	var (
		mu       sync.Mutex
		version  = 1
		holdNext bool
	)
	arrived := make(chan struct{}, 1)
	released := make(chan struct{})
	release := sync.OnceFunc(func() { close(released) })
	// Released on every way out, as the cancellation case is, so a held
	// reply never outlives the case.
	defer release()
	s.serve(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		// RFC 9111 §5.2.1.7: nothing is stored here, so only-if-cached is a
		// 504.
		if onlyIfCached(r.Header) {
			w.WriteHeader(http.StatusGatewayTimeout)
			return
		}
		if r.URL.Path != latePath {
			http.NotFound(w, r)
			return
		}
		validator := r.Header.Get("If-None-Match")
		mu.Lock()
		current := version
		hold := holdNext && validator == lateETag(1)
		if hold {
			holdNext = false
		}
		mu.Unlock()
		if hold {
			select {
			case arrived <- struct{}{}:
			default:
			}
			select {
			case <-released:
			case <-r.Context().Done():
				return
			case <-time.After(time.Until(s.deadline)):
			}
			w.Header().Set("ETag", lateETag(1))
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("ETag", lateETag(current))
		if validator == lateETag(current) {
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"fetched":`+strconv.Itoa(current)+`}`)
	})
	// wait is lateWait, or what is left of the case's budget when less.
	wait := func() <-chan time.Time { return time.After(max(min(lateWait, time.Until(s.deadline)), 0)) }
	// send runs a read on its own goroutine; a panic there would end the
	// caller's test binary, so it is reported as the read's error.
	send := func(policy basecamp.CachePolicy) <-chan lateAnswer {
		done := make(chan lateAnswer, 1)
		go func() {
			defer func() {
				if p := recover(); p != nil {
					done <- lateAnswer{err: fmt.Errorf("panicked: %v", p)}
				}
			}()
			resp, _, err := s.execute(context.Background(), s.lateRead(policy))
			if err != nil {
				done <- lateAnswer{err: err}
				return
			}
			done <- lateAnswer{status: resp.StatusCode}
		}()
		return done
	}
	// settle releases A and waits, within the grace, for the reads still out.
	settle := func(reads ...<-chan lateAnswer) {
		release()
		deadline := time.After(s.grace())
		for _, read := range reads {
			select {
			case <-read:
			case <-deadline:
				return
			}
		}
	}

	// Version 1, stored by a plain read.
	if _, _, err := s.execute(context.Background(), s.lateRead(basecamp.CachePolicyDefault)); err != nil {
		s.failf("%s: the first read failed: %v", label, err)
		return
	}
	switch stored := s.lateCachedRead(); {
	case stored.miss:
		return // it stores nothing: no store to overwrite
	case !stored.hit:
		s.failf("%s: the cache-only read after the first read %s", label, stored)
		return
	}

	// A: the read whose 304 arrives late, sent networkOnly as B is, so a
	// store holding a fresh entry still puts its validator on the wire.
	mu.Lock()
	holdNext = true
	mu.Unlock()
	a := send(basecamp.CachePolicyNetworkOnly)
	select {
	case <-arrived:
	case <-a:
		return // it sent no If-None-Match for version 1: nothing comes back late
	case <-wait():
		s.failf("%s: read A neither reached the server nor came back within %s", label, lateWait)
		return
	}
	mu.Lock()
	holdNext = false
	// B: version 2, under another ETag, stored while A's 304 is held.
	version = 2
	mu.Unlock()
	b := send(basecamp.CachePolicyNetworkOnly)
	select {
	case <-b:
	case <-wait():
		// B waits on A (one connection, or coalesced reads): no newer entry
		// can land first.
		settle(a, b)
		return
	}
	if newer := s.lateCachedRead(); !newer.hit || newer.version != 2 {
		// B's 200 was not stored: nothing newer for A's 304 to overwrite.
		settle(a)
		return
	}
	select {
	case <-a:
		// A already ended (its own timeout, say, while B waited behind it):
		// no 304 can come back late to a read that is over.
		return
	default:
	}

	release()
	select {
	case answered := <-a:
		switch {
		case answered.err != nil:
			s.failf("%s: read A, answered 304 after a newer 200 was stored, came back as %v", label, answered.err)
		case answered.status < 200 || answered.status > 299:
			s.failf("%s: read A, answered 304 after a newer 200 was stored, came back with %d", label, answered.status)
		}
	case <-time.After(s.grace()):
		s.failf("%s: read A did not come back within %s of its 304", label, cancelGrace)
		return
	}
	if after := s.lateCachedRead(); !after.hit || after.version != 2 {
		s.failf("%s: after a 304 for version 1 arrived late, the cache-only read %s, not version 2", label, after)
	}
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
	ctx, cancel := s.callContext(context.Background())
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
