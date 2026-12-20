package basecamp_test

import (
	"bufio"
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptrace"
	"net/url"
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
	want := []string{
		executortest.CaseSendsAsGiven,
		executortest.CaseStatusesPassThrough,
		executortest.CaseNonIdempotentOnce,
		executortest.CaseWriteRedirectNotFollowed,
		executortest.CaseCacheMiss,
		executortest.CaseRevalidation,
		executortest.CaseErrorKeepsStored,
		executortest.CaseRedirectedReadWhole,
		executortest.CaseStreamingBody,
		executortest.CaseCancellation,
		executortest.CaseReadYourWrites,
		executortest.CaseFreshAfterStore,
		executortest.CaseLate304,
		executortest.CaseErrorsPassThrough,
	}
	names := make([]string, 0, len(report.Cases))
	for _, c := range report.Cases {
		names = append(names, c.Name)
	}
	if !slices.Equal(names, want) {
		t.Fatalf("cases %q, want %q", names, want)
	}
	if c, ok := report.Case(executortest.CaseErrorsPassThrough); !ok || report.Cases[len(want)-1].Name != executortest.CaseErrorsPassThrough || !c.Passed {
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
// A resolved 304 refreshes the entry it validated, and only while that entry
// is still the one stored (SPEC §17 step 2).
type etagCachingExecutor struct {
	inner   basecamp.Executor
	resolve bool
	// answersCacheOnly answers a cacheOnly GET from the store, or misses,
	// without sending it.
	answersCacheOnly bool
	// late304Unconditional (wrong) stores a resolved 304's refresh even when
	// a newer entry was stored since its request went out.
	late304Unconditional bool
	// stepsAsideForFreshAfter (wrong, bc3-ios's allowlist) sends a GET
	// carrying Fresh-After past the store: no validators, nothing stored.
	stepsAsideForFreshAfter bool
	// keepsFreshnessClaims (wrong) stores a 200's headers whole, Freshness
	// and Fresh-After included, and answers a 304 with them.
	keepsFreshnessClaims bool
	// stripsClaimsFromAnswer (wrong) hands back a 200 it stored without the
	// Freshness and Fresh-After the server answered it with.
	stripsClaimsFromAnswer bool
	mu                     sync.Mutex
	stored                 map[string]stored200
	sentINM                int
	// revalidated counts the 304s resolved to a stored 200, by path.
	revalidated map[string]int
}

// freshnessClaims are the response headers that describe one exchange, which
// a store never keeps (SPEC §13 "Reads that carry Fresh-After").
var freshnessClaims = []string{"Freshness", "Fresh-After"}

func withoutFreshnessClaims(h http.Header) http.Header {
	for _, name := range freshnessClaims {
		h.Del(name)
	}
	return h
}

type stored200 struct {
	header http.Header
	body   []byte
}

func (x *etagCachingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	if req.Method != http.MethodGet || x.stepsAsideForFreshAfter && req.Header.Get("Fresh-After") != "" {
		return x.inner.Execute(ctx, req)
	}
	key := req.URL.String()
	x.mu.Lock()
	entry, ok := x.stored[key]
	x.mu.Unlock()
	if x.answersCacheOnly && req.RequestOptions.CachePolicy == basecamp.CachePolicyCacheOnly {
		if !ok {
			return nil, basecamp.ErrCacheMiss
		}
		return &http.Response{StatusCode: http.StatusOK, Header: entry.header.Clone(), Body: io.NopCloser(bytes.NewReader(entry.body))}, nil
	}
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
		x.mu.Lock()
		if x.revalidated == nil {
			x.revalidated = map[string]int{}
		}
		x.revalidated[req.URL.Path]++
		// The refresh goes over the entry this 304 validated, never over
		// one stored since its request went out.
		if live, still := x.stored[key]; x.late304Unconditional || (still && live.header.Get("ETag") == entry.header.Get("ETag")) {
			x.stored[key] = entry
		}
		x.mu.Unlock()
		// The 304's own Freshness and Fresh-After, never a stored one.
		header := entry.header.Clone()
		for _, name := range freshnessClaims {
			if values := resp.Header.Values(name); len(values) > 0 {
				header[name] = values
			}
		}
		return &http.Response{StatusCode: http.StatusOK, Header: header, Body: io.NopCloser(bytes.NewReader(entry.body))}, nil
	// Never a Freshness: stale answer (SPEC §13 "Read-Your-Writes Tokens").
	case resp.StatusCode == http.StatusOK && resp.Header.Get("ETag") != "" && resp.Header.Get("Freshness") != "stale":
		body, err := io.ReadAll(resp.Body)
		_ = resp.Body.Close()
		if err != nil {
			return nil, err
		}
		x.mu.Lock()
		if x.stored == nil {
			x.stored = map[string]stored200{}
		}
		kept := resp.Header.Clone()
		if !x.keepsFreshnessClaims {
			withoutFreshnessClaims(kept)
		}
		x.stored[key] = stored200{kept, body}
		x.mu.Unlock()
		if x.stripsClaimsFromAnswer {
			withoutFreshnessClaims(resp.Header)
		}
		resp.Body = io.NopCloser(bytes.NewReader(body))
	}
	return resp, nil
}

// passThroughExecutor sends with net/http as given: no validators, no cache.
// It follows a read's redirects, as net/http does, and returns a write's
// (SPEC §13 "Request Executor" rule 4).
type passThroughExecutor struct{}

var readsOnlyFollowing = &http.Client{CheckRedirect: func(_ *http.Request, via []*http.Request) error {
	if m := via[0].Method; m != http.MethodGet && m != http.MethodHead {
		return http.ErrUseLastResponse
	}
	return nil
}}

func (passThroughExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	hr, err := req.NewHTTPRequest(ctx)
	if err != nil {
		return nil, err
	}
	return readsOnlyFollowing.Do(hr)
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

// late304Path is the URL the late-304 case reads.
const late304Path = "/late-304/plain.json"

// late304Case runs every case against e and returns late-304's result.
func late304Case(t *testing.T, e basecamp.Executor) (executortest.CaseResult, executortest.Report) {
	t.Helper()
	report := executortest.Check(e)
	c, ok := report.Case(executortest.CaseLate304)
	if !ok {
		t.Fatalf("no late-304 case:\n%s", report.String())
	}
	return c, report
}

// notModifiedCounter is a transport that counts the 304s the origin sent
// for one path.
type notModifiedCounter struct {
	path string
	mu   sync.Mutex
	n    int
}

func (x *notModifiedCounter) RoundTrip(r *http.Request) (*http.Response, error) {
	resp, err := http.DefaultTransport.RoundTrip(r)
	if err == nil && resp.StatusCode == http.StatusNotModified && r.URL.Path == x.path {
		x.mu.Lock()
		x.n++
		x.mu.Unlock()
	}
	return resp, err
}

func (x *notModifiedCounter) count() int {
	x.mu.Lock()
	defer x.mu.Unlock()
	return x.n
}

// oneAtATime sends one request at a time, each networkOnly read with a
// short timeout of its own: a held read gives up while the next waits behind
// it, as an app's single connection with a read timeout would.
type oneAtATime struct {
	inner   basecamp.Executor
	timeout time.Duration
	mu      sync.Mutex
}

func (x *oneAtATime) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	if req.RequestOptions.CachePolicy == basecamp.CachePolicyCacheOnly {
		return x.inner.Execute(ctx, req)
	}
	x.mu.Lock()
	defer x.mu.Unlock()
	if req.RequestOptions.CachePolicy == basecamp.CachePolicyNetworkOnly {
		var cancel context.CancelFunc
		ctx, cancel = context.WithTimeout(ctx, x.timeout)
		defer cancel()
	}
	resp, err := x.inner.Execute(ctx, req)
	if err != nil || resp.Body == nil {
		return resp, err
	}
	// Read whole while the timeout still holds, so the body outlives it.
	body, err := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if err != nil {
		return nil, err
	}
	resp.Body = io.NopCloser(bytes.NewReader(body))
	return resp, nil
}

func TestExecutorConformance_Late304(t *testing.T) {
	t.Run("a store that refreshes only the entry its 304 validated passes, having reached the late 304", func(t *testing.T) {
		store := &etagCachingExecutor{inner: defaultExecutor(), resolve: true, answersCacheOnly: true}
		c, report := late304Case(t, store)
		if !c.Passed {
			t.Fatalf("late-304 failed:\n%s", report.String())
		}
		if !report.Passed() {
			t.Fatalf("the store failed another case:\n%s", report.String())
		}
		if n := store.revalidated[late304Path]; n != 1 {
			t.Fatalf("the store resolved %d 304s for %s, want 1: the late one", n, late304Path)
		}
	})

	t.Run("the same store writing a late 304's refresh back over the newer entry fails", func(t *testing.T) {
		store := &etagCachingExecutor{inner: defaultExecutor(), resolve: true, answersCacheOnly: true, late304Unconditional: true}
		c, report := late304Case(t, store)
		want := []string{"outside a walk: after a 304 for version 1 arrived late, the cache-only read answered version 1, not version 2"}
		if c.Passed || !slices.Equal(c.Failures, want) {
			t.Fatalf("late-304 failures %q, want %q:\n%s", c.Failures, want, report.String())
		}
		if n := store.revalidated[late304Path]; n != 1 {
			t.Fatalf("the store resolved %d 304s for %s, want 1", n, late304Path)
		}
	})

	t.Run("a store whose held read times out before the release passes: no 304 reaches it", func(t *testing.T) {
		// A gives up while B waits behind it; B then stores version 2 before
		// the release. The knob is on: had a 304 reached A, it would fail.
		store := &etagCachingExecutor{inner: defaultExecutor(), resolve: true, answersCacheOnly: true, late304Unconditional: true}
		c, report := late304Case(t, &oneAtATime{inner: store, timeout: 500 * time.Millisecond})
		if !c.Passed {
			t.Fatalf("late-304 failed:\n%s", report.String())
		}
		if n := store.revalidated[late304Path]; n != 0 {
			t.Fatalf("the store resolved %d 304s for %s, want 0: A ended before the release", n, late304Path)
		}
		// B stored version 2 while A was out: the case went past B, to A.
		var newer bool
		for key, entry := range store.stored {
			newer = newer || (strings.HasSuffix(key, late304Path) && string(entry.body) == `{"fetched":2}`)
		}
		if !newer {
			t.Fatalf("B never stored version 2, so the case never reached the release")
		}
	})

	t.Run("a store that sends no validators passes: read A comes back without a 304", func(t *testing.T) {
		store := &storingExecutor{mode: keepsWhatTheOriginSent}
		if c, report := late304Case(t, store); !c.Passed {
			t.Fatalf("late-304 failed:\n%s", report.String())
		}
		// Only the cache-only read after version 1: read A, networkOnly,
		// went to the origin with no validator and came back a 200.
		if n := store.storeAnswers(late304Path); n != 1 {
			t.Fatalf("the store answered %d reads of %s, want 1", n, late304Path)
		}
	})

	t.Run("an executor that stores nothing passes", func(t *testing.T) {
		for name, e := range map[string]basecamp.Executor{"default": defaultExecutor(), "pass-through": passThroughExecutor{}} {
			if c, report := late304Case(t, e); !c.Passed {
				t.Fatalf("%s: late-304 failed:\n%s", name, report.String())
			}
		}
	})

	t.Run("the default executor with its ETag cache passes, having reached the late 304", func(t *testing.T) {
		origin := &notModifiedCounter{path: late304Path}
		executor := &cacheOnlyRecorder{inner: basecamp.NewDefaultExecutor(&basecamp.Config{BaseURL: "https://3.basecampapi.com"},
			&basecamp.StaticTokenProvider{Token: "conformance"},
			basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond),
			basecamp.WithCache(basecamp.NewCache(t.TempDir())), basecamp.WithTransport(origin))}
		if c, report := late304Case(t, executor); !c.Passed {
			t.Fatalf("late-304 failed:\n%s", report.String())
		}
		// The held reply, released as a 304, is the only one the origin sent.
		if n := origin.count(); n != 1 {
			t.Fatalf("the origin sent %d 304s for %s, want 1: the late one", n, late304Path)
		}
		// Version 1 after the first read, version 2 before and after the late
		// 304: all three from the store.
		if got := executor.statuses(late304Path); !slices.Equal(got, []int{200, 200, 200}) {
			t.Fatalf("cache-only reads answered %v, want the store's 200 three times", got)
		}
	})
}

// fasPath is the URL the fresh-after-store case reads.
const fasPath = "/fresh-after-store/plain.json"

// freshAfterStoreCase runs every case against e and returns
// fresh-after-store's result.
func freshAfterStoreCase(t *testing.T, e basecamp.Executor) (executortest.CaseResult, executortest.Report) {
	t.Helper()
	report := executortest.Check(e)
	c, ok := report.Case(executortest.CaseFreshAfterStore)
	if !ok {
		t.Fatalf("no fresh-after-store case:\n%s", report.String())
	}
	return c, report
}

// failsAlone fails t unless fresh-after-store failed with exactly want and
// every other case came out as it does in baseline.
func failsAlone(t *testing.T, c executortest.CaseResult, report, baseline executortest.Report, want []string) {
	t.Helper()
	if c.Passed || !slices.Equal(c.Failures, want) {
		t.Fatalf("fresh-after-store failures %q, want %q:\n%s", c.Failures, want, report.String())
	}
	for _, other := range report.Cases {
		if other.Name == executortest.CaseFreshAfterStore {
			continue
		}
		if was, _ := baseline.Case(other.Name); was.Passed != other.Passed {
			t.Fatalf("%s came out %v, %v for the conforming store:\n%s", other.Name, other.Passed, was.Passed, report.String())
		}
	}
}

func TestExecutorConformance_FreshAfterStore(t *testing.T) {
	t.Run("a store that revalidates and stores a read carrying Fresh-After, keeping no claim, passes", func(t *testing.T) {
		store := &etagCachingExecutor{inner: defaultExecutor(), resolve: true, answersCacheOnly: true}
		c, report := freshAfterStoreCase(t, store)
		if !c.Passed || !report.Passed() {
			t.Fatalf("failed:\n%s", report.String())
		}
		// Steps 2 and 6 were 304s the store resolved, so the case went
		// through its validators both times.
		if n := store.revalidated[fasPath]; n != 2 {
			t.Fatalf("the store resolved %d 304s for %s, want 2", n, fasPath)
		}
	})

	t.Run("a store that answers reads from storage but sends one carrying Fresh-After to the origin passes", func(t *testing.T) {
		store := &storingExecutor{mode: keepsWhatTheOriginSent}
		if c, report := freshAfterStoreCase(t, store); !c.Passed {
			t.Fatalf("failed:\n%s", report.String())
		}
		// Steps 3 and 5, cacheOnly, from the store; nothing else.
		if n := store.storeAnswers(fasPath); n != 2 {
			t.Fatalf("the store answered %d reads of %s, want 2", n, fasPath)
		}
	})

	t.Run("the default executor with its ETag cache passes, from its store", func(t *testing.T) {
		origin := &notModifiedCounter{path: fasPath}
		executor := &cacheOnlyRecorder{inner: basecamp.NewDefaultExecutor(&basecamp.Config{BaseURL: "https://3.basecampapi.com"},
			&basecamp.StaticTokenProvider{Token: "conformance"},
			basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond),
			basecamp.WithCache(basecamp.NewCache(t.TempDir())), basecamp.WithTransport(origin))}
		if c, report := freshAfterStoreCase(t, executor); !c.Passed {
			t.Fatalf("failed:\n%s", report.String())
		}
		if n := origin.count(); n != 2 {
			t.Fatalf("the origin sent %d 304s for %s, want 2 (steps 2 and 6)", n, fasPath)
		}
		if got := executor.statuses(fasPath); !slices.Equal(got, []int{200, 200}) {
			t.Fatalf("cache-only reads answered %v, want the store's 200 in steps 3 and 5", got)
		}
	})

	t.Run("an executor that stores nothing passes", func(t *testing.T) {
		for name, e := range map[string]basecamp.Executor{"default": defaultExecutor(), "pass-through": passThroughExecutor{}} {
			if c, report := freshAfterStoreCase(t, e); !c.Passed {
				t.Fatalf("%s: failed:\n%s", name, report.String())
			}
		}
	})

	conforming := executortest.Check(&etagCachingExecutor{inner: defaultExecutor(), resolve: true, answersCacheOnly: true})

	t.Run("a store that steps aside for a read carrying Fresh-After fails", func(t *testing.T) {
		store := &etagCachingExecutor{inner: defaultExecutor(), resolve: true, answersCacheOnly: true, stepsAsideForFreshAfter: true}
		c, report := freshAfterStoreCase(t, store)
		failsAlone(t, c, report, conforming, []string{
			`step 4: a read carrying Fresh-After reached the server with If-None-Match "", want "\"fresh-after-store-1\"": a store sends it the validators it sends for any read of the URL`,
			"step 5: the cache-only read answered version 1, not version 2: the store skipped the read carrying Fresh-After, and still holds the body from before the write",
			`step 6: a read carrying Fresh-After reached the server with If-None-Match "", want "\"fresh-after-store-2\"", the ETag of the 200 stored in step 4`,
		})
	})

	t.Run("a store that keeps Freshness and Fresh-After and answers a 304 with them fails", func(t *testing.T) {
		store := &etagCachingExecutor{inner: defaultExecutor(), resolve: true, answersCacheOnly: true, keepsFreshnessClaims: true}
		c, report := freshAfterStoreCase(t, store)
		failsAlone(t, c, report, conforming, []string{
			`step 5: the cache-only read answered carrying Freshness ["fresh"] and Fresh-After ["v1.conformance-fresh-after-store"]: a store never keeps either header, which describes one exchange`,
			`step 6: the answer to a bare 304 carried Freshness ["fresh"] and Fresh-After ["v1.conformance-fresh-after-store"]: a 304 answered from the store carries the 304's own Freshness and Fresh-After, never the stored response's`,
		})
	})

	t.Run("a store that strips Freshness and Fresh-After from the answer it returns fails", func(t *testing.T) {
		store := &etagCachingExecutor{inner: defaultExecutor(), resolve: true, answersCacheOnly: true, stripsClaimsFromAnswer: true}
		c, report := freshAfterStoreCase(t, store)
		failsAlone(t, c, report, conforming, []string{
			`step 4: the read carrying Fresh-After came back with Freshness [] and Fresh-After [], want "fresh" and "v1.conformance-fresh-after-store": the answer is the server's 200, both headers included, which the SDK captures and require reads`,
		})
	})

	t.Run("a store that answers a default-policy read carrying Fresh-After from storage fails", func(t *testing.T) {
		store := &storingExecutor{mode: keepsWhatTheOriginSent, answersFreshAfterFromStore: true}
		c, report := freshAfterStoreCase(t, store)
		failsAlone(t, c, report, executortest.Check(&storingExecutor{mode: keepsWhatTheOriginSent}), []string{
			"step 4: a read carrying Fresh-After never reached the server (it answered 200 with version 1): a store never answers one, since its copy predates the write",
			"step 4: the read carrying Fresh-After answered 200 with version 1, want the server's 200 with version 2",
			"step 5: the cache-only read answered version 1, not version 2: the store skipped the read carrying Fresh-After, and still holds the body from before the write",
		})
	})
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
// asked for while the origin served a full fetch. Any other request,
// a networkOnly read's no-cache included, it sends as given.
type cacheStrippingExecutor struct{ inner basecamp.Executor }

func (x cacheStrippingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	if req.Header.Get("Cache-Control") != "only-if-cached" && req.RequestOptions.Header.Get("Cache-Control") != "only-if-cached" {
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

// followsRedirects follows every redirect its inner executor returns, writes
// included, with the same method, headers and body: what a CheckRedirect that
// allows every hop (or a loop of an app's own) does to a PUT.
type followsRedirects struct{ inner basecamp.Executor }

func (x followsRedirects) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	current := req
	resp, err := x.inner.Execute(ctx, current)
	for hops := 0; err == nil && resp.StatusCode >= 300 && resp.StatusCode <= 399 && hops < 5; hops++ {
		location, perr := url.Parse(resp.Header.Get("Location"))
		if perr != nil || resp.Header.Get("Location") == "" {
			break
		}
		_, _ = io.Copy(io.Discard, resp.Body)
		_ = resp.Body.Close()
		next := *current
		next.URL = current.URL.ResolveReference(location)
		current = &next
		resp, err = x.inner.Execute(ctx, current)
	}
	return resp, err
}

// cacheOnlyRecorder records the status of every cacheOnly GET its inner
// executor answers, by path.
type cacheOnlyRecorder struct {
	inner basecamp.Executor
	mu    sync.Mutex
	seen  map[string][]int
}

func (x *cacheOnlyRecorder) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	resp, err := x.inner.Execute(ctx, req)
	if err == nil && req.Method == http.MethodGet && req.RequestOptions.CachePolicy == basecamp.CachePolicyCacheOnly {
		x.mu.Lock()
		if x.seen == nil {
			x.seen = map[string][]int{}
		}
		x.seen[req.URL.Path] = append(x.seen[req.URL.Path], resp.StatusCode)
		x.mu.Unlock()
	}
	return resp, err
}

func (x *cacheOnlyRecorder) statuses(path string) []int {
	x.mu.Lock()
	defer x.mu.Unlock()
	return slices.Clone(x.seen[path])
}

// storeMode is what a storingExecutor keeps.
type storeMode int

const (
	// keepsWhatTheOriginSent keeps a 2xx or 3xx as the origin sent it; a 5xx
	// leaves the entry.
	keepsWhatTheOriginSent storeMode = iota
	// storesEveryStatus (wrong) keeps whatever came back, a 5xx included.
	storesEveryStatus
	// dropsOnError (wrong) removes the entry on any status but a 2xx or 3xx.
	dropsOnError
	// keepsRedirectsAs200 (wrong) keeps a 3xx as a 200 with the 3xx's
	// (empty) body.
	keepsRedirectsAs200
)

// storedAnswer is one response a storingExecutor holds.
type storedAnswer struct {
	status int
	header http.Header
	body   []byte
}

func (a storedAnswer) response() *http.Response {
	return &http.Response{
		StatusCode: a.status, Status: http.StatusText(a.status),
		Header: a.header.Clone(), Body: io.NopCloser(bytes.NewReader(a.body)), ContentLength: int64(len(a.body)),
	}
}

// storingExecutor is an app executor with a store of its own, keyed by URL,
// over an HTTP client that follows no redirect. A GET under cacheOnly is
// answered from the store or misses; under networkOnly it goes to the
// origin; under default the store answers when it holds the URL, unless the
// GET carries Fresh-After. What it stores is its mode's, never a Freshness or
// Fresh-After header.
type storingExecutor struct {
	mode storeMode
	// answersFreshAfterFromStore (wrong) answers a default-policy GET
	// carrying Fresh-After from the store, as any other: it keys on the
	// policy in its options and ignores the request's Cache-Control, so the
	// SDK's no-cache doesn't reach it. A conforming store sends it to the
	// origin as networkOnly.
	answersFreshAfterFromStore bool
	mu                         sync.Mutex
	store                      map[string]storedAnswer
	answered                   map[string]int
}

var followsNothing = &http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}

func (x *storingExecutor) storeAnswers(path string) int {
	x.mu.Lock()
	defer x.mu.Unlock()
	return x.answered[path]
}

func (x *storingExecutor) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	policy := req.RequestOptions.CachePolicy
	if req.Header.Get("Fresh-After") != "" && !x.answersFreshAfterFromStore {
		// SPEC §13 "Reads that carry Fresh-After": networkOnly, whatever its
		// policy.
		policy = basecamp.CachePolicyNetworkOnly
	}
	key := req.URL.String()
	if req.Method == http.MethodGet && policy != basecamp.CachePolicyNetworkOnly {
		x.mu.Lock()
		hit, ok := x.store[key]
		if ok {
			if x.answered == nil {
				x.answered = map[string]int{}
			}
			x.answered[req.URL.Path]++
		}
		x.mu.Unlock()
		if ok {
			return hit.response(), nil
		}
		if policy == basecamp.CachePolicyCacheOnly {
			return nil, basecamp.ErrCacheMiss
		}
	}
	hr, err := req.NewHTTPRequest(ctx)
	if err != nil {
		return nil, err
	}
	resp, err := followsNothing.Do(hr)
	if err != nil {
		return nil, err
	}
	body, err := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if err != nil {
		return nil, err
	}
	answer := storedAnswer{resp.StatusCode, resp.Header.Clone(), body}
	if req.Method == http.MethodGet {
		// What it stores keeps no Freshness or Fresh-After; this read's
		// answer does.
		stored := storedAnswer{resp.StatusCode, withoutFreshnessClaims(resp.Header.Clone()), body}
		kept := resp.StatusCode >= 200 && resp.StatusCode <= 399
		x.mu.Lock()
		if x.store == nil {
			x.store = map[string]storedAnswer{}
		}
		switch x.mode {
		case keepsWhatTheOriginSent:
			if kept {
				x.store[key] = stored
			}
		case storesEveryStatus:
			x.store[key] = stored
		case dropsOnError:
			if kept {
				x.store[key] = stored
			} else {
				delete(x.store, key)
			}
		case keepsRedirectsAs200:
			switch {
			case resp.StatusCode >= 200 && resp.StatusCode <= 299:
				x.store[key] = stored
			case resp.StatusCode >= 300 && resp.StatusCode <= 399:
				x.store[key] = storedAnswer{http.StatusOK, stored.header, stored.body}
			}
		}
		x.mu.Unlock()
	}
	return answer.response(), nil
}

const (
	storedProjectPath = "/1/projects/9.json"
	downloadHop1Path  = "/download/hop1"
)

func TestExecutorConformance_FollowingAWritesRedirectFailsWriteRedirectNotFollowed(t *testing.T) {
	report := executortest.Check(followsRedirects{defaultExecutor()})
	c, _ := report.Case(executortest.CaseWriteRedirectNotFollowed)
	for _, prefix := range []string{"PUT answered 302", "POST answered 307", "client:"} {
		if !slices.ContainsFunc(c.Failures, func(f string) bool {
			return strings.HasPrefix(f, prefix) && strings.Contains(f, "was followed")
		}) {
			t.Fatalf("no %q failure saying the redirect was followed:\n%s", prefix, report.String())
		}
	}
	t.Log(c.Failures)
}

func TestExecutorConformance_DefaultExecutorWithItsStoreAnswersFromItThroughA5xx(t *testing.T) {
	executor := &cacheOnlyRecorder{inner: basecamp.NewDefaultExecutor(&basecamp.Config{BaseURL: "https://3.basecampapi.com"},
		&basecamp.StaticTokenProvider{Token: "conformance"},
		basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond),
		basecamp.WithCache(basecamp.NewCache(t.TempDir())))}
	report := executortest.Check(executor)
	for _, name := range []string{executortest.CaseErrorKeepsStored, executortest.CaseRedirectedReadWhole, executortest.CaseReadYourWrites} {
		if c, _ := report.Case(name); !c.Passed {
			t.Fatalf("%s failed:\n%s", name, report.String())
		}
	}
	if got := executor.statuses(storedProjectPath); !slices.Equal(got, []int{200, 200, 200}) {
		t.Fatalf("cache-only reads answered %v, want the store's 200 before and after each 5xx", got)
	}
}

func TestExecutorConformance_StoringExecutorPassesFromItsStore(t *testing.T) {
	executor := &storingExecutor{mode: keepsWhatTheOriginSent}
	report := executortest.Check(executor)
	for _, name := range []string{executortest.CaseWriteRedirectNotFollowed, executortest.CaseErrorKeepsStored, executortest.CaseRedirectedReadWhole} {
		if c, _ := report.Case(name); !c.Passed {
			t.Fatalf("%s failed:\n%s", name, report.String())
		}
	}
	if n := executor.storeAnswers(storedProjectPath); n != 3 {
		t.Fatalf("the store answered %d cache-only reads of %s, want 3", n, storedProjectPath)
	}
	if n := executor.storeAnswers(downloadHop1Path); n != 2 {
		t.Fatalf("the store answered %d reads of %s, want 2 (reads 2 and 3, the stored 302)", n, downloadHop1Path)
	}
}

// A store that keeps every 200 with an ETag keeps the Freshness: stale answer
// too, and the cache-only read after it is a hit: read-your-writes fails it.
func TestExecutorConformance_StoringAStaleAnswerFailsReadYourWrites(t *testing.T) {
	report := executortest.Check(&storingExecutor{mode: keepsWhatTheOriginSent})
	c, ok := report.Case(executortest.CaseReadYourWrites)
	if !ok || c.Passed {
		t.Fatalf("read-your-writes passed an executor that stores a stale answer:\n%s", report.String())
	}
	if !strings.Contains(strings.Join(c.Failures, "\n"), "stored a Freshness: stale response") {
		t.Fatalf("read-your-writes failed for another reason: %q", c.Failures)
	}
}

// reencodesCacheOnlyHits hands back a cache-only hit of the stored project
// re-encoded at the same length (a tab for the first space, still valid JSON
// decoding to the same project): a store that serves anything but the bytes
// the origin sent.
type reencodesCacheOnlyHits struct{ inner basecamp.Executor }

func (x reencodesCacheOnlyHits) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	resp, err := x.inner.Execute(ctx, req)
	if err != nil || req.RequestOptions.CachePolicy != basecamp.CachePolicyCacheOnly || req.URL.Path != storedProjectPath {
		return resp, err
	}
	body, err := io.ReadAll(resp.Body)
	_ = resp.Body.Close()
	if err != nil {
		return nil, err
	}
	resp.Body = io.NopCloser(strings.NewReader(strings.Replace(string(body), ": ", ":\t", 1)))
	return resp, nil
}

func TestExecutorConformance_ReencodedStoredBodyFailsErrorKeepsStored(t *testing.T) {
	report := executortest.Check(reencodesCacheOnlyHits{&storingExecutor{mode: keepsWhatTheOriginSent}})
	c, _ := report.Case(executortest.CaseErrorKeepsStored)
	want := []string{
		"the cache-only read after the first read came back with a body other than the one the server sent",
		"503: the cache-only read after it came back with a body other than the stored copy's",
		"500: the cache-only read after it came back with a body other than the stored copy's",
	}
	if len(c.Failures) != len(want) {
		t.Fatalf("error-keeps-stored failures %q, want %d starting %q:\n%s", c.Failures, len(want), want, report.String())
	}
	for i, prefix := range want {
		if !strings.HasPrefix(c.Failures[i], prefix) {
			t.Fatalf("failure %d is %q, want it to start %q", i, c.Failures[i], prefix)
		}
	}
}

func TestExecutorConformance_WrongStoresFailTheirCases(t *testing.T) {
	cases := []struct {
		name  string
		mode  storeMode
		fails string
		says  []string
	}{
		{"stores a 5xx", storesEveryStatus, executortest.CaseErrorKeepsStored, []string{
			"503: the cache-only read after it surfaced api_error (HTTP 503): the 503 replaced the stored copy",
			"500: the cache-only read after it surfaced api_error (HTTP 500): the 500 replaced the stored copy",
		}},
		{"drops its entry on a 5xx", dropsOnError, executortest.CaseErrorKeepsStored, []string{
			"503: the cache-only read after it missed: the 503 removed the stored copy, which a 5xx leaves alone",
			"500: the cache-only read after it missed: the 500 removed the stored copy, which a 5xx leaves alone",
		}},
		{"keeps a redirect as an empty 200", keepsRedirectsAs200, executortest.CaseRedirectedReadWhole, []string{
			"read 2: returned 200 with 0 bytes that are not the file; a redirect's empty body kept as a 200 is handed to the caller as the file",
			"read 3: returned 200 with 0 bytes that are not the file; a redirect's empty body kept as a 200 is handed to the caller as the file",
		}},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			report := executortest.Check(&storingExecutor{mode: tc.mode})
			c, _ := report.Case(tc.fails)
			if !slices.Equal(c.Failures, tc.says) {
				t.Fatalf("%s failures %q, want %q:\n%s", tc.fails, c.Failures, tc.says, report.String())
			}
		})
	}
}

// slowRetrying is an app executor with a read-retry policy of its own (SPEC
// §13 rule 2): an idempotent request answered 500 to 599 is resent up to
// three more times, after real waits of 100, 200 and 400 ms, as Ktor's
// HttpRequestRetry does at seconds. A cache-only request is never resent: its
// 504 is the miss, and cache-miss allows one send. It counts what it sends to
// the origin (cache-only reads aside) by path.
type slowRetrying struct {
	inner basecamp.Executor
	mu    sync.Mutex
	sent  map[string]int
}

var slowRetryWaits = []time.Duration{100 * time.Millisecond, 200 * time.Millisecond, 400 * time.Millisecond}

func (x *slowRetrying) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	for attempt := 0; ; attempt++ {
		if req.RequestOptions.CachePolicy != basecamp.CachePolicyCacheOnly {
			x.mu.Lock()
			if x.sent == nil {
				x.sent = map[string]int{}
			}
			x.sent[req.URL.Path]++
			x.mu.Unlock()
		}
		resp, err := x.inner.Execute(ctx, req)
		cacheOnly := req.RequestOptions.CachePolicy == basecamp.CachePolicyCacheOnly ||
			strings.Contains(req.Header.Get("Cache-Control"), "only-if-cached")
		if err != nil || !req.Idempotent || cacheOnly || resp.StatusCode < 500 || resp.StatusCode > 599 || attempt == len(slowRetryWaits) {
			return resp, err
		}
		_ = resp.Body.Close()
		select {
		case <-time.After(slowRetryWaits[attempt]):
		case <-ctx.Done():
			return nil, ctx.Err()
		}
	}
}

func (x *slowRetrying) sentTo(path string) int {
	x.mu.Lock()
	defer x.mu.Unlock()
	return x.sent[path]
}

// A retry policy that waits between resends of a read's 5xx changes no
// verdict: every case comes out as it does for the storing executor bare
// (statuses-pass-through's and non-idempotent-once's client reads of a 500 or
// 503 pay the waits too), error-keeps-stored from its store, under the
// default budget.
func TestExecutorConformance_SlowRetryingStoringExecutorPasses(t *testing.T) {
	bare := executortest.Check(&storingExecutor{mode: keepsWhatTheOriginSent})
	store := &storingExecutor{mode: keepsWhatTheOriginSent}
	retrying := &slowRetrying{inner: store}
	report := executortest.Check(retrying)
	for _, b := range bare.Cases {
		if c, _ := report.Case(b.Name); c.Passed != b.Passed {
			t.Errorf("%s: passed %t retrying, %t bare:\n%s", b.Name, c.Passed, b.Passed, report.String())
		}
	}
	for _, name := range []string{executortest.CaseStatusesPassThrough, executortest.CaseNonIdempotentOnce} {
		if c, _ := report.Case(name); !c.Passed {
			t.Errorf("%s failed retrying:\n%s", name, report.String())
		}
	}
	if c, _ := report.Case(executortest.CaseErrorKeepsStored); !c.Passed {
		t.Fatalf("error-keeps-stored failed:\n%s", report.String())
	}
	if n := store.storeAnswers(storedProjectPath); n != 3 {
		t.Fatalf("the store answered %d cache-only reads of %s, want 3", n, storedProjectPath)
	}
	// 1 first read, then 4 sends each for the 503 and the 500.
	if n := retrying.sentTo(storedProjectPath); n < 9 {
		t.Fatalf("%d sends of %s, want at least 9: the retries never happened", n, storedProjectPath)
	}
}

// The same waits under a budget shorter than them fail error-keeps-stored
// by the budget, saying so.
func TestExecutorConformance_SlowRetryingPastItsBudgetFailsTheCase(t *testing.T) {
	report := executortest.CheckWith(&slowRetrying{inner: &storingExecutor{mode: keepsWhatTheOriginSent}}, executortest.WithCaseTimeout(300*time.Millisecond))
	c, _ := report.Case(executortest.CaseErrorKeepsStored)
	if c.Passed || !slices.Contains(c.Failures, "did not finish within 300ms, the case's budget (WithCaseTimeout)") ||
		!slices.ContainsFunc(c.Failures, func(f string) bool { return strings.Contains(f, "context deadline exceeded") }) {
		t.Fatalf("error-keeps-stored failures %q, want the budget's and a deadline exceeded:\n%s", c.Failures, report.String())
	}
}

// The budget is one deadline for the whole case, not one for each call: 1 s
// holds either failing read's 700 ms of waits, not both together.
func TestExecutorConformance_BudgetSpansTheWholeCase(t *testing.T) {
	report := executortest.CheckWith(&slowRetrying{inner: &storingExecutor{mode: keepsWhatTheOriginSent}}, executortest.WithCaseTimeout(time.Second))
	c, _ := report.Case(executortest.CaseErrorKeepsStored)
	// The deadline exceeded is the second read cut off by the first's
	// deadline; a fresh deadline per call would let both finish.
	if c.Passed || !slices.Contains(c.Failures, "did not finish within 1s, the case's budget (WithCaseTimeout)") ||
		!slices.ContainsFunc(c.Failures, func(f string) bool { return strings.Contains(f, "context deadline exceeded") }) {
		t.Fatalf("error-keeps-stored failures %q, want the budget's and a deadline exceeded:\n%s", c.Failures, report.String())
	}
}

// A nonpositive budget restores the default, even after a shorter one in
// the same options: the waits that ran out of 300 ms pass.
func TestExecutorConformance_NonpositiveBudgetRestoresTheDefault(t *testing.T) {
	report := executortest.CheckWith(&slowRetrying{inner: &storingExecutor{mode: keepsWhatTheOriginSent}},
		executortest.WithCaseTimeout(300*time.Millisecond), executortest.WithCaseTimeout(0))
	if c, _ := report.Case(executortest.CaseErrorKeepsStored); !c.Passed {
		t.Fatalf("error-keeps-stored failed under the default budget:\n%s", report.String())
	}
}

// Retrying hides no wrong store: one that keeps a 5xx, or drops its entry on
// one (on each failed attempt, the intermediate ones included), fails
// error-keeps-stored retrying exactly as it does bare, not by the budget.
func TestExecutorConformance_WrongStoresFailRetryingAsBare(t *testing.T) {
	for _, mode := range []storeMode{storesEveryStatus, dropsOnError} {
		bare, _ := executortest.Check(&storingExecutor{mode: mode}).Case(executortest.CaseErrorKeepsStored)
		retrying, _ := executortest.Check(&slowRetrying{inner: &storingExecutor{mode: mode}}).Case(executortest.CaseErrorKeepsStored)
		if bare.Passed || !slices.Equal(retrying.Failures, bare.Failures) {
			t.Fatalf("mode %d: retrying failures %q, want bare's %q", mode, retrying.Failures, bare.Failures)
		}
	}
}

// writeRedirectAsError says a write's 3xx as the SDK's api_error carrying
// that status, or, wrong, as an error of its own.
type writeRedirectAsError struct {
	inner basecamp.Executor
	own   bool
}

func (x writeRedirectAsError) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	resp, err := x.inner.Execute(ctx, req)
	if err != nil || req.Method == http.MethodGet || resp.StatusCode < 300 || resp.StatusCode > 399 || req.Operation.Service != "Conformance" {
		return resp, err
	}
	_ = resp.Body.Close()
	if x.own {
		return nil, errors.New("redirected")
	}
	return nil, basecamp.ErrAPI(resp.StatusCode, "Request failed")
}

func TestExecutorConformance_WriteRedirectAsTheSDKsAPIError(t *testing.T) {
	report := executortest.Check(writeRedirectAsError{inner: defaultExecutor()})
	if c, _ := report.Case(executortest.CaseWriteRedirectNotFollowed); !c.Passed {
		t.Fatalf("api_error with the 3xx's status failed:\n%s", report.String())
	}
	report = executortest.Check(writeRedirectAsError{inner: defaultExecutor(), own: true})
	c, _ := report.Case(executortest.CaseWriteRedirectNotFollowed)
	want := []string{
		"PUT answered 302: Execute returned an error instead of the 302: redirected",
		"POST answered 307: Execute returned an error instead of the 307: redirected",
	}
	if !slices.Equal(c.Failures, want) {
		t.Fatalf("failures %q, want %q", c.Failures, want)
	}
}

// rewritesHop1 answers download hop 1 with a redirect other than the one the
// server sent: a 302 to another path, or the right Location under a 307.
type rewritesHop1 struct {
	status   int
	location string
	// userinfo, when set, makes the Location the file's whole absolute URL
	// with userinfo added.
	userinfo bool
}

func (x rewritesHop1) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	if req.Operation.Service != "Account" || req.Operation.Operation != "DownloadURL" {
		return defaultExecutor().Execute(ctx, req)
	}
	location := x.location
	if x.userinfo {
		location = "http://conformance@" + req.URL.Host + "/download/file?sig=conformance"
	}
	return &http.Response{StatusCode: x.status, Header: http.Header{"Location": {location}}, Body: http.NoBody}, nil
}

// nilRedirectBody hands back every 3xx with a nil Body, as an executor that
// builds a redirect response itself may.
type nilRedirectBody struct{ inner basecamp.Executor }

func (x nilRedirectBody) Execute(ctx context.Context, req *basecamp.ExecutorRequest) (*http.Response, error) {
	resp, err := x.inner.Execute(ctx, req)
	if err == nil && resp.StatusCode >= 300 && resp.StatusCode <= 399 {
		_ = resp.Body.Close()
		resp.Body = nil
	}
	return resp, err
}

func TestExecutorConformance_RedirectWithNoBodyReadsAsEmpty(t *testing.T) {
	report := executortest.Check(nilRedirectBody{defaultExecutor()})
	for _, name := range []string{executortest.CaseWriteRedirectNotFollowed, executortest.CaseRedirectedReadWhole} {
		if c, _ := report.Case(name); !c.Passed {
			t.Fatalf("%s failed on a nil-bodied redirect:\n%s", name, report.String())
		}
	}
}

func TestExecutorConformance_RedirectedReadWholeRefusesAddedUserinfo(t *testing.T) {
	report := executortest.Check(rewritesHop1{status: http.StatusFound, userinfo: true})
	c, _ := report.Case(executortest.CaseRedirectedReadWhole)
	if len(c.Failures) != 3 {
		t.Fatalf("failures %q, want one per read:\n%s", c.Failures, report.String())
	}
	for i, f := range c.Failures {
		if !strings.HasPrefix(f, fmt.Sprintf("read %d: returned 302 with Location http://conformance@", i+1)) ||
			!strings.HasSuffix(f, "/download/file?sig=conformance, not the redirect the server sent") {
			t.Fatalf("failure %q does not name the userinfo Location", f)
		}
	}
}

func TestExecutorConformance_RedirectedReadWholeWantsTheRedirectAsSent(t *testing.T) {
	for _, tc := range []rewritesHop1{
		{status: http.StatusFound, location: "/elsewhere/download/file?sig=conformance"},
		{status: http.StatusFound, location: "/download/file"},
		{status: http.StatusTemporaryRedirect, location: "/download/file?sig=conformance"},
	} {
		report := executortest.Check(tc)
		c, _ := report.Case(executortest.CaseRedirectedReadWhole)
		var want []string
		for read := 1; read <= 3; read++ {
			want = append(want, fmt.Sprintf("read %d: returned %d with Location %s, not the redirect the server sent", read, tc.status, tc.location))
		}
		if !slices.Equal(c.Failures, want) {
			t.Fatalf("%d %s: failures %q, want %q", tc.status, tc.location, c.Failures, want)
		}
	}
}
