package basecamp

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// fakeExecutor records every request and answers with respond.
type fakeExecutor struct {
	mu      sync.Mutex
	reqs    []*ExecutorRequest
	ctxs    []context.Context
	bodies  [][]byte
	respond func(n int, req *ExecutorRequest) (*http.Response, error)
}

func (f *fakeExecutor) Execute(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
	f.mu.Lock()
	n := len(f.reqs)
	f.reqs = append(f.reqs, req)
	f.ctxs = append(f.ctxs, ctx)
	var body []byte
	if req.Body != nil && req.Body.Bytes != nil {
		body = append([]byte(nil), req.Body.Bytes...)
	}
	f.bodies = append(f.bodies, body)
	f.mu.Unlock()
	return f.respond(n, req)
}

func (f *fakeExecutor) count() int {
	f.mu.Lock()
	defer f.mu.Unlock()
	return len(f.reqs)
}

func answer(status int, body string, header ...string) *http.Response {
	h := http.Header{}
	for i := 0; i+1 < len(header); i += 2 {
		h.Add(header[i], header[i+1])
	}
	if body != "" && h.Get("Content-Type") == "" {
		h.Set("Content-Type", "application/json")
	}
	return &http.Response{StatusCode: status, Header: h, Body: io.NopCloser(strings.NewReader(body))}
}

// always answers every request with the same status, body and headers.
func always(status int, body string, header ...string) func(int, *ExecutorRequest) (*http.Response, error) {
	return func(int, *ExecutorRequest) (*http.Response, error) { return answer(status, body, header...), nil }
}

func executorAccount(t *testing.T, e Executor, tp TokenProvider, opts ...ClientOption) (*Client, *AccountClient) {
	t.Helper()
	c := NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, tp, append([]ClientOption{WithExecutor(e)}, opts...)...)
	return c, c.ForAccount("1")
}

func asError(t *testing.T, err error) *Error {
	t.Helper()
	var e *Error
	if !errors.As(err, &e) {
		t.Fatalf("want *Error, got %T %v", err, err)
	}
	return e
}

// One send, whatever the answer (SPEC §13 "Request Executor", rule 2).

func TestExecutor_GET503_IsOneExecute(t *testing.T) {
	f := &fakeExecutor{respond: always(503, "", "Retry-After", "0")} //nolint:bodyclose // the SDK under test closes each answer
	c, account := executorAccount(t, f, nil, WithBaseDelay(time.Millisecond))

	_, err := account.Projects().List(context.Background(), nil)
	if e := asError(t, err); e.HTTPStatus != 503 || !e.Retryable {
		t.Fatalf("want a retryable 503, got %+v", e)
	}
	if n := f.count(); n != 1 {
		t.Fatalf("typed GET answered 503: %d executes, want 1", n)
	}

	_, err = c.Get(context.Background(), "/1/projects.json")
	if e := asError(t, err); e.HTTPStatus != 503 {
		t.Fatalf("raw GET: %+v", e)
	}
	if n := f.count(); n != 2 {
		t.Fatalf("raw GET answered 503: %d executes in total, want 2", n)
	}
}

func TestExecutor_PUT503_IsOneExecute(t *testing.T) {
	f := &fakeExecutor{respond: always(503, "")} //nolint:bodyclose // the SDK under test closes each answer
	c, account := executorAccount(t, f, nil, WithBaseDelay(time.Millisecond))

	_, err := account.Projects().Update(context.Background(), 7, &UpdateProjectRequest{Name: "x"})
	asError(t, err)
	if n := f.count(); n != 1 {
		t.Fatalf("typed PUT answered 503: %d executes, want 1", n)
	}
	if !f.reqs[0].Idempotent || f.reqs[0].OperationID != "UpdateProject" {
		t.Fatalf("PUT request: idempotent=%v op=%q", f.reqs[0].Idempotent, f.reqs[0].OperationID)
	}

	_, err = c.Put(context.Background(), "/1/projects/7.json", map[string]string{"name": "x"})
	asError(t, err)
	if n := f.count(); n != 2 {
		t.Fatalf("raw PUT answered 503: %d executes in total, want 2", n)
	}
}

func TestExecutor_401WithRefreshableProvider_IsNotReplayed(t *testing.T) {
	t.Setenv("BASECAMP_TOKEN", "")
	t.Setenv("BASECAMP_NO_KEYRING", "1")
	var refreshes atomic.Int64
	ts := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		refreshes.Add(1)
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]any{"access_token": "new", "refresh_token": "r2", "expires_in": 3600})
	}))
	defer ts.Close()
	store := &CredentialStore{useKeyring: false, fallbackDir: t.TempDir()}
	_ = store.Save(NormalizeBaseURL(ts.URL), &Credentials{AccessToken: "old", RefreshToken: "r1", ExpiresAt: time.Now().Add(time.Hour).Unix(), TokenEndpoint: ts.URL + "/token"})
	am := NewAuthManagerWithStore(&Config{BaseURL: ts.URL}, ts.Client(), store)
	// The refresh itself works: a client without an executor would replay.
	if err := am.Refresh(context.Background()); err != nil {
		t.Fatalf("precondition: refresh: %v", err)
	}
	refreshes.Store(0)

	f := &fakeExecutor{respond: always(401, `{"error":"expired"}`)} //nolint:bodyclose // the SDK under test closes each answer
	c, account := executorAccount(t, f, am)

	_, err := c.Get(context.Background(), "/1/projects.json")
	if e := asError(t, err); e.Code != CodeAuth {
		t.Fatalf("raw GET 401: %+v", e)
	}
	_, err = c.Post(context.Background(), "/1/projects.json", map[string]string{"name": "x"})
	if e := asError(t, err); e.Code != CodeAuth {
		t.Fatalf("raw POST 401: %+v", e)
	}
	_, err = account.Projects().List(context.Background(), nil)
	if e := asError(t, err); e.Code != CodeAuth {
		t.Fatalf("typed GET 401: %+v", e)
	}
	if n := f.count(); n != 3 {
		t.Fatalf("three calls answered 401: %d executes, want 3", n)
	}
	if n := refreshes.Load(); n != 0 {
		t.Fatalf("the SDK refreshed the token %d times under an executor, want 0", n)
	}
	for i, r := range f.reqs {
		if r.Header.Get("Authorization") != "" {
			t.Fatalf("request %d carried Authorization", i)
		}
	}
}

func TestExecutor_NetworkError_IsOneExecute(t *testing.T) {
	dial := errors.New("dial tcp: connection refused")
	f := &fakeExecutor{respond: func(int, *ExecutorRequest) (*http.Response, error) { return nil, dial }}
	c, account := executorAccount(t, f, nil, WithBaseDelay(time.Millisecond))

	_, err := account.Projects().List(context.Background(), nil)
	e := asError(t, err)
	if e.Code != CodeNetwork || !e.Retryable || !errors.Is(err, dial) {
		t.Fatalf("want a retryable network error carrying the cause, got %+v", e)
	}
	_, err = c.Get(context.Background(), "/1/projects.json")
	if e := asError(t, err); e.Code != CodeNetwork || !errors.Is(err, dial) {
		t.Fatalf("raw GET: %+v", e)
	}
	if n := f.count(); n != 2 {
		t.Fatalf("two calls failing to send: %d executes, want 2", n)
	}
}

func TestExecutor_TypedOutcomes(t *testing.T) {
	cases := []struct {
		name      string
		err       error
		code      string
		retryable bool
	}{
		{"cache miss", ErrCacheMiss, CodeCacheMiss, false},
		{"wrapped cache miss", errors.Join(errors.New("disk"), ErrCacheMiss), CodeCacheMiss, false},
		{"timeout", ErrExecutorTimeout, CodeNetwork, true},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			f := &fakeExecutor{respond: func(int, *ExecutorRequest) (*http.Response, error) { return nil, tc.err }}
			_, account := executorAccount(t, f, nil)
			_, err := account.Projects().List(context.Background(), nil)
			e := asError(t, err)
			if e.Code != tc.code || e.Retryable != tc.retryable || e.HTTPStatus != 0 || !errors.Is(err, tc.err) {
				t.Fatalf("got %+v", e)
			}
			if f.count() != 1 {
				t.Fatalf("%d executes", f.count())
			}
		})
	}
	if ExitCodeFor(CodeCacheMiss) != 11 {
		t.Fatalf("cache_miss exit code %d, want 11", ExitCodeFor(CodeCacheMiss))
	}
}

func TestExecutor_CancellationPropagatesUnwrapped(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	f := &fakeExecutor{respond: func(int, *ExecutorRequest) (*http.Response, error) {
		cancel()
		return nil, ctx.Err()
	}}
	c, account := executorAccount(t, f, nil)
	_, err := account.Projects().List(ctx, nil)
	var e *Error
	if !errors.Is(err, context.Canceled) || errors.As(err, &e) {
		t.Fatalf("typed: want bare context.Canceled, got %T %v", err, err)
	}
	_, err = c.Get(ctx, "/1/projects.json")
	if !errors.Is(err, context.Canceled) || errors.As(err, &e) {
		t.Fatalf("raw: want bare context.Canceled, got %T %v", err, err)
	}
}

func TestExecutor_OnlyIfCached504_IsCacheMiss(t *testing.T) {
	f := &fakeExecutor{respond: always(504, "")} //nolint:bodyclose // the SDK under test closes each answer
	c, account := executorAccount(t, f, nil)
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Cache-Control": {"only-if-cached"}}})

	_, err := account.Projects().List(ctx, nil)
	if e := asError(t, err); e.Code != CodeCacheMiss || e.HTTPStatus != 504 || e.Retryable {
		t.Fatalf("typed: %+v", e)
	}
	_, err = c.Get(ctx, "/1/projects.json")
	if e := asError(t, err); e.Code != CodeCacheMiss || e.HTTPStatus != 504 || e.Retryable {
		t.Fatalf("raw: %+v", e)
	}
	// Without the directive a 504 is the usual retryable api_error.
	_, err = account.Projects().List(context.Background(), nil)
	if e := asError(t, err); e.Code != CodeAPI || !e.Retryable {
		t.Fatalf("plain 504: %+v", e)
	}
}

func TestDefaultStack_OnlyIfCached504_IsNotRetried(t *testing.T) {
	var hits atomic.Int64
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		w.WriteHeader(http.StatusGatewayTimeout)
	}))
	defer srv.Close()
	c := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Cache-Control": {"max-age=0, Only-If-Cached"}}})
	_, err := c.Get(ctx, "/1/projects.json")
	if e := asError(t, err); e.Code != CodeCacheMiss || e.HTTPStatus != 504 || e.Retryable {
		t.Fatalf("raw: %+v", e)
	}
	if n := hits.Load(); n != 1 {
		t.Fatalf("raw GET: %d requests, want 1", n)
	}
}

func TestExecutor_RequestShape(t *testing.T) {
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		if req.Method == http.MethodPost && req.OperationID == "CreateProject" {
			return answer(201, `{"id":5,"name":"x"}`), nil
		}
		if req.OperationID == "CompleteTodo" {
			return answer(204, ""), nil
		}
		return answer(200, "[]"), nil
	}}
	_, account := executorAccount(t, f, nil)
	type ctxKey struct{}
	ctx := context.WithValue(context.Background(), ctxKey{}, "opaque")
	ctx = WithRequestOptions(ctx, RequestOptions{Header: http.Header{"X-Trace": {"abc"}}})

	if _, err := account.Projects().List(ctx, nil); err != nil {
		t.Fatal(err)
	}
	if _, err := account.Projects().Create(ctx, &CreateProjectRequest{Name: "x"}); err != nil {
		t.Fatal(err)
	}
	if err := account.Todos().Complete(ctx, 9); err != nil {
		t.Fatal(err)
	}

	list, create, complete := f.reqs[0], f.reqs[1], f.reqs[2]
	if list.Method != "GET" || list.URL.String() != "https://3.basecampapi.com/1/projects.json" {
		t.Fatalf("list: %s %s", list.Method, list.URL)
	}
	if list.OperationID != "ListProjects" || !list.Idempotent || list.Operation.Service != "Projects" || list.Operation.Operation != "List" {
		t.Fatalf("list operation: %+v", list)
	}
	if create.OperationID != "CreateProject" || create.Idempotent || !create.Operation.IsMutation {
		t.Fatalf("create operation: %+v", create)
	}
	if complete.Method != "POST" || !complete.Idempotent {
		t.Fatalf("CompleteTodo is a POST marked idempotent: %+v", complete)
	}
	for i, r := range f.reqs {
		if r.Header.Get("Authorization") != "" {
			t.Fatalf("request %d carried Authorization", i)
		}
		if r.Header.Get("User-Agent") != DefaultUserAgent || r.Header.Get("Accept") != "application/json" {
			t.Fatalf("request %d descriptive headers: %v", i, r.Header)
		}
		if r.Header.Get("X-Trace") != "abc" || r.RequestOptions.Header.Get("X-Trace") != "abc" {
			t.Fatalf("request %d lost the caller header", i)
		}
		if f.ctxs[i].Value(ctxKey{}) != "opaque" {
			t.Fatalf("request %d lost the opaque context value", i)
		}
	}
	if create.Body == nil || create.Body.ContentType != "application/json" || create.Header.Get("Content-Type") != "application/json" {
		t.Fatalf("create body: %+v", create.Body)
	}
	var sent map[string]any
	if err := json.Unmarshal(f.bodies[1], &sent); err != nil || sent["name"] != "x" {
		t.Fatalf("create body bytes %q: %v", f.bodies[1], err)
	}
	if list.Body != nil {
		t.Fatalf("GET carried a body")
	}
}

func TestExecutor_RefusedHeaderSendsNothing(t *testing.T) {
	f := &fakeExecutor{respond: always(200, "[]")} //nolint:bodyclose // the SDK under test closes each answer
	c, account := executorAccount(t, f, nil)
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Authorization": {"Bearer x"}}})
	_, err := account.Projects().List(ctx, nil)
	if e := asError(t, err); e.Code != CodeUsage {
		t.Fatalf("typed: %+v", e)
	}
	_, err = c.Get(ctx, "/1/projects.json")
	if e := asError(t, err); e.Code != CodeUsage {
		t.Fatalf("raw: %+v", e)
	}
	if f.count() != 0 {
		t.Fatalf("%d executes for refused calls", f.count())
	}
}

func TestExecutor_WalkIsOneExecutePerPage(t *testing.T) {
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		switch n {
		case 0:
			return answer(200, `[{"id":1,"name":"a"}]`, "Link", `<https://3.basecampapi.com/1/projects.json?page=2>; rel="next"`), nil
		case 1:
			return answer(200, `[{"id":2,"name":"b"}]`, "Link", `<https://3.basecampapi.com/1/projects.json?page=3>; rel="next"`), nil
		}
		return answer(200, `[{"id":3,"name":"c"}]`), nil
	}}
	_, account := executorAccount(t, f, nil)
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"X-Trace": {"walk"}}})
	res, err := account.Projects().List(ctx, nil)
	if err != nil {
		t.Fatal(err)
	}
	if len(res.Projects) != 3 || f.count() != 3 {
		t.Fatalf("%d projects over %d executes, want 3 and 3", len(res.Projects), f.count())
	}
	for i, r := range f.reqs {
		if r.Header.Get("X-Trace") != "walk" || r.Operation.Service != "Projects" || !r.Idempotent {
			t.Fatalf("page %d: %+v", i+1, r)
		}
	}
	if f.reqs[2].URL.String() != "https://3.basecampapi.com/1/projects.json?page=3" {
		t.Fatalf("page 3 URL %s", f.reqs[2].URL)
	}
}

func TestExecutor_WalkRefusesForeignNextLink(t *testing.T) {
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		return answer(200, `[{"id":1,"name":"a"}]`, "Link", `<https://evil.example/1/projects.json?page=2>; rel="next"`), nil
	}}
	_, account := executorAccount(t, f, nil)
	if _, err := account.Projects().List(context.Background(), nil); err == nil {
		t.Fatal("want the foreign next link refused")
	}
	if f.count() != 1 {
		t.Fatalf("%d executes", f.count())
	}
}

// execRecordingHooks counts every hook call.
type execRecordingHooks struct {
	mu                    sync.Mutex
	opStart, opEnd, retry int
	reqStart, reqEnd      int
	attempts              []int
	gateErr               error
}

func (h *execRecordingHooks) OnOperationStart(ctx context.Context, _ OperationInfo) context.Context {
	h.mu.Lock()
	h.opStart++
	h.mu.Unlock()
	return ctx
}
func (h *execRecordingHooks) OnOperationEnd(context.Context, OperationInfo, error, time.Duration) {
	h.mu.Lock()
	h.opEnd++
	h.mu.Unlock()
}
func (h *execRecordingHooks) OnRequestStart(ctx context.Context, info RequestInfo) context.Context {
	h.mu.Lock()
	h.reqStart++
	h.attempts = append(h.attempts, info.Attempt)
	h.mu.Unlock()
	return ctx
}
func (h *execRecordingHooks) OnRequestEnd(context.Context, RequestInfo, RequestResult) {
	h.mu.Lock()
	h.reqEnd++
	h.mu.Unlock()
}
func (h *execRecordingHooks) OnRetry(context.Context, RequestInfo, int, error) {
	h.mu.Lock()
	h.retry++
	h.mu.Unlock()
}

type gatingRecordingHooks struct{ *execRecordingHooks }

func (g gatingRecordingHooks) OnOperationGate(ctx context.Context, _ OperationInfo) (context.Context, error) {
	return ctx, g.gateErr
}

func TestExecutor_Hooks(t *testing.T) {
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		if n == 0 {
			return answer(200, `[{"id":1,"name":"a"}]`, "Link", `<https://3.basecampapi.com/1/projects.json?page=2>; rel="next"`), nil
		}
		return answer(503, ""), nil
	}}
	h := &execRecordingHooks{}
	c, account := executorAccount(t, f, nil, WithHooks(h), WithBaseDelay(time.Millisecond))
	_, _ = account.Projects().List(context.Background(), nil)
	_, _ = c.Get(context.Background(), "/1/projects.json")

	if h.opStart != 1 || h.opEnd != 1 {
		t.Fatalf("operation hooks %d/%d, want 1/1", h.opStart, h.opEnd)
	}
	if h.reqStart != f.count() || h.reqEnd != f.count() || f.count() != 3 {
		t.Fatalf("request hooks %d/%d for %d executes, want 3 each", h.reqStart, h.reqEnd, f.count())
	}
	for _, a := range h.attempts {
		if a != 1 {
			t.Fatalf("attempts %v, want all 1", h.attempts)
		}
	}
	if h.retry != 0 {
		t.Fatalf("OnRetry fired %d times under an executor", h.retry)
	}

	// A gate still gates.
	g := gatingRecordingHooks{&execRecordingHooks{gateErr: ErrBulkheadFull}}
	f2 := &fakeExecutor{respond: always(200, "[]")} //nolint:bodyclose // the SDK under test closes each answer
	_, account2 := executorAccount(t, f2, nil, WithHooks(g))
	if _, err := account2.Projects().List(context.Background(), nil); !errors.Is(err, ErrBulkheadFull) {
		t.Fatalf("gate: %v", err)
	}
	if f2.count() != 0 {
		t.Fatalf("a gated call executed")
	}
}

func TestExecutor_ConstructionRefusals(t *testing.T) {
	f := &fakeExecutor{respond: always(200, "[]")} //nolint:bodyclose // the SDK under test closes each answer
	cases := map[string]func(){
		"WithTransport": func() {
			NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, nil, WithExecutor(f), WithTransport(http.DefaultTransport))
		},
		"WithHTTPClient": func() {
			NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, nil, WithHTTPClient(&http.Client{}), WithExecutor(f))
		},
		"WithCache": func() {
			NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, nil, WithExecutor(f), WithCache(NewCache(t.TempDir())))
		},
		"WithTransportWrapper": func() {
			NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, nil, WithExecutor(f), WithTransportWrapper(nopWrapper{}))
		},
		"Config.CacheEnabled": func() {
			NewClient(&Config{BaseURL: "https://3.basecampapi.com", CacheEnabled: true, CacheDir: t.TempDir()}, nil, WithExecutor(f))
		},
		"NewDefaultExecutor+WithExecutor": func() { NewDefaultExecutor(&Config{BaseURL: "https://3.basecampapi.com"}, nil, WithExecutor(f)) },
	}
	for name, build := range cases {
		t.Run(name, func(t *testing.T) {
			defer func() {
				p := recover()
				e, ok := p.(*Error)
				if !ok || e.Code != CodeUsage || !strings.Contains(e.Message, strings.Split(name, "+")[0]) && name != "NewDefaultExecutor+WithExecutor" {
					t.Fatalf("want a usage *Error panic naming %s, got %v", name, p)
				}
			}()
			build()
		})
	}
	// No token is needed to construct or call.
	_, account := executorAccount(t, f, nil)
	if _, err := account.Projects().List(context.Background(), nil); err != nil {
		t.Fatalf("nil token provider: %v", err)
	}
}

type nopWrapper struct{}

func (nopWrapper) WrapTransport(inner http.RoundTripper) http.RoundTripper { return inner }

func TestExecutor_CompositeCarriesOptionsOnEveryRequest(t *testing.T) {
	todo := `{"id":9,"title":"t","content":"old","description":"","assignees":[],"completion_subscribers":[],"due_on":null,"starts_on":null}`
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		return answer(200, todo), nil
	}}
	_, account := executorAccount(t, f, nil)
	type ctxKey struct{}
	ctx := context.WithValue(context.Background(), ctxKey{}, "steer")
	ctx = WithRequestOptions(ctx, RequestOptions{Header: http.Header{"Cache-Control": {"no-cache"}}})
	if _, err := account.Todos().Update(ctx, 9, &UpdateTodoRequest{Content: "new"}); err != nil {
		t.Fatal(err)
	}
	if f.count() != 2 || f.reqs[0].Method != "GET" || f.reqs[1].Method != "PUT" {
		t.Fatalf("want GET then PUT, got %d requests", f.count())
	}
	for i, r := range f.reqs {
		if r.RequestOptions.Header.Get("Cache-Control") != "no-cache" || r.Header.Get("Cache-Control") != "no-cache" || f.ctxs[i].Value(ctxKey{}) != "steer" {
			t.Fatalf("constituent request %d lost the call's options", i)
		}
	}
}

func TestExecutor_DownloadHop1ThroughExecutor(t *testing.T) {
	var hop2 atomic.Int64
	storage := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hop2.Add(1)
		if r.Header.Get("Authorization") != "" {
			t.Errorf("hop 2 carried Authorization")
		}
		_, _ = io.WriteString(w, "file bytes")
	}))
	defer storage.Close()

	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		return answer(302, "", "Location", storage.URL+"/signed?sig=1"), nil
	}}
	_, account := executorAccount(t, f, nil)
	res, err := account.DownloadURL(context.Background(), "https://3.basecampapi.com/1/blobs/x/download/a.txt")
	if err != nil {
		t.Fatal(err)
	}
	body, _ := io.ReadAll(res.Body)
	_ = res.Body.Close()
	if string(body) != "file bytes" || f.count() != 1 || hop2.Load() != 1 {
		t.Fatalf("body %q, %d executes, %d hop-2 requests", body, f.count(), hop2.Load())
	}
	if f.reqs[0].Header.Get("Authorization") != "" || f.reqs[0].Header.Get("User-Agent") == "" {
		t.Fatalf("hop 1 headers %v", f.reqs[0].Header)
	}

	// An executor that followed the redirect itself returns the file.
	f2 := &fakeExecutor{respond: always(200, "direct", "Content-Type", "text/plain")} //nolint:bodyclose // the SDK under test closes each answer
	_, account2 := executorAccount(t, f2, nil)
	res, err = account2.DownloadURL(context.Background(), "https://3.basecampapi.com/1/blobs/x/download/a.txt")
	if err != nil {
		t.Fatal(err)
	}
	body, _ = io.ReadAll(res.Body)
	_ = res.Body.Close()
	if string(body) != "direct" || f2.count() != 1 {
		t.Fatalf("direct: %q, %d executes", body, f2.count())
	}

	// A 503 on hop 1 is answered once.
	f3 := &fakeExecutor{respond: always(503, "")} //nolint:bodyclose // the SDK under test closes each answer
	_, account3 := executorAccount(t, f3, nil, WithBaseDelay(time.Millisecond))
	if _, err := account3.DownloadURL(context.Background(), "https://3.basecampapi.com/1/blobs/x/download/a.txt"); err == nil || f3.count() != 1 {
		t.Fatalf("hop-1 503: err=%v, %d executes", err, f3.count())
	}
}

func TestExecutor_StreamingUploadHandsOverTheBody(t *testing.T) {
	var opens atomic.Int64
	body := StreamBody("application/octet-stream", 4, func() (io.ReadCloser, error) {
		opens.Add(1)
		return io.NopCloser(strings.NewReader("abcd")), nil
	})
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		return answer(201, `{"attachable_sgid":"sg"}`), nil
	}}
	_, account := executorAccount(t, f, nil)
	res, err := account.Attachments().CreateFromBody(context.Background(), "a.bin", body)
	if err != nil {
		t.Fatal(err)
	}
	if res.AttachableSGID != "sg" || f.reqs[0].Body != body || opens.Load() != 0 {
		t.Fatalf("executor got body %p (want %p); SDK opened it %d times", f.reqs[0].Body, body, opens.Load())
	}
	if f.reqs[0].Header.Get("Content-Type") != "application/octet-stream" || f.reqs[0].Idempotent {
		t.Fatalf("upload request %+v", f.reqs[0])
	}
}

func TestDefaultStack_StreamingUpload(t *testing.T) {
	data := bytes.Repeat([]byte("0123456789abcdef"), 1<<16) // 1 MiB
	var gotLen, gotCL int64
	var gotTE []string
	var same bool
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		b, _ := io.ReadAll(r.Body)
		gotLen, gotCL, gotTE, same = int64(len(b)), r.ContentLength, r.TransferEncoding, bytes.Equal(b, data)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		_, _ = io.WriteString(w, `{"id":1,"content":"x"}`)
	}))
	defer srv.Close()
	c := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"})
	account := c.ForAccount("1")

	var last, opens atomic.Int64
	body := StreamBody("application/octet-stream", int64(len(data)), func() (io.ReadCloser, error) {
		opens.Add(1)
		return io.NopCloser(bytes.NewReader(data)), nil
	})
	body.OnProgress = func(sent, total int64) {
		last.Store(sent)
		if total != int64(len(data)) {
			t.Errorf("progress total %d", total)
		}
	}
	if _, err := account.Campfires().CreateUploadFromBody(context.Background(), 3, "a.bin", body); err != nil {
		t.Fatal(err)
	}
	if gotLen != int64(len(data)) || !same || gotCL != int64(len(data)) || len(gotTE) != 0 {
		t.Fatalf("server got %d bytes (same=%v), Content-Length %d, TE %v", gotLen, same, gotCL, gotTE)
	}
	if last.Load() != int64(len(data)) || opens.Load() != 1 {
		t.Fatalf("last progress %d, opens %d", last.Load(), opens.Load())
	}

	// Unknown length is sent chunked, whole.
	body2 := StreamBody("application/octet-stream", 0, func() (io.ReadCloser, error) { return io.NopCloser(bytes.NewReader(data)), nil })
	// The server answers a campfire line, so the attachment result is not checked.
	_, _ = account.Attachments().CreateFromBody(context.Background(), "b.bin", body2)
	if gotLen != int64(len(data)) || !same || len(gotTE) == 0 {
		t.Fatalf("unknown length: %d bytes, same=%v, TE %v", gotLen, same, gotTE)
	}

	// File source.
	path := t.TempDir() + "/f.bin"
	if err := writeFile(path, data); err != nil {
		t.Fatal(err)
	}
	fb, err := FileBody("application/octet-stream", path)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := account.Campfires().CreateUploadFromBody(context.Background(), 3, "f.bin", fb); err != nil {
		t.Fatal(err)
	}
	if gotLen != int64(len(data)) || !same || gotCL != int64(len(data)) {
		t.Fatalf("file: %d bytes same=%v CL %d", gotLen, same, gotCL)
	}
}

func TestRequestBody_Validation(t *testing.T) {
	_, account := executorAccount(t, &fakeExecutor{respond: always(201, "{}")}, nil) //nolint:bodyclose // the SDK under test closes each answer
	for name, b := range map[string]*RequestBody{
		"nil":          nil,
		"no source":    {ContentType: "a/b"},
		"two sources":  {ContentType: "a/b", Bytes: []byte("x"), Path: "/tmp/x"},
		"empty bytes":  {ContentType: "a/b", Bytes: []byte{}},
		"content type": {Bytes: []byte("x")},
	} {
		if _, err := account.Attachments().CreateFromBody(context.Background(), "a", b); asError(t, err).Code != CodeUsage {
			t.Fatalf("%s: %v", name, err)
		}
	}
}

func writeFile(path string, data []byte) error { return os.WriteFile(path, data, 0o600) }
