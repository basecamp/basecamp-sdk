package basecamp

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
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

	// The executor's own error reaches the caller unchanged (SPEC §13), and
	// is still answered once.
	_, err := account.Projects().List(context.Background(), nil)
	if err != dial {
		t.Fatalf("want the executor's own error, got %T %v", err, err)
	}
	_, err = c.Get(context.Background(), "/1/projects.json")
	if err != dial {
		t.Fatalf("raw GET: got %T %v", err, err)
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
	if _, err := account.Todos().Edit(ctx, 9, func(f *TodoFields) error { f.SetContent("new"); return nil }); err != nil {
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

// SPEC §13: ExecutorRequest.RetryPolicy is the operation's own §7 policy.
func TestExecutor_RetryPolicyArrives(t *testing.T) {
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		if req.Method == http.MethodPost {
			return answer(201, `{"id":5,"name":"x"}`), nil
		}
		return answer(200, `{"id":9,"content":"t"}`), nil
	}}
	_, account := executorAccount(t, f, nil)
	if _, err := account.Todos().Get(context.Background(), 9); err != nil {
		t.Fatal(err)
	}
	if _, err := account.Projects().Create(context.Background(), &CreateProjectRequest{Name: "x"}); err != nil {
		t.Fatal(err)
	}
	get, create := f.reqs[0].RetryPolicy, f.reqs[1].RetryPolicy
	if get.MaxAttempts != 3 || fmt.Sprint(get.RetryOn) != "[429 503]" || get.BaseDelay != time.Second || get.Backoff != "exponential" {
		t.Fatalf("GetTodo policy %+v", get)
	}
	if create.MaxAttempts != 1 {
		t.Fatalf("CreateProject is not idempotent: policy %+v", create)
	}
	if f.count() != 2 {
		t.Fatalf("%d executes", f.count())
	}
}

// Every operation's policy matches behavior-model.json, the per-operation
// source the default stack's tables are generated from.
func TestRetryPolicyMatchesBehaviorModel(t *testing.T) {
	raw, err := os.ReadFile("../../../behavior-model.json")
	if err != nil {
		t.Fatal(err)
	}
	var model struct {
		Operations map[string]struct {
			Retry *struct {
				Max         int    `json:"max"`
				BaseDelayMs int    `json:"base_delay_ms"`
				Backoff     string `json:"backoff"`
				RetryOn     []int  `json:"retry_on"`
			} `json:"retry"`
		} `json:"operations"`
	}
	if err := json.Unmarshal(raw, &model); err != nil {
		t.Fatal(err)
	}
	checked, varied := 0, 0
	for id, op := range model.Operations {
		if op.Retry == nil {
			continue
		}
		idempotent := generated.IsIdempotent(id)
		p := retryPolicyFor(id, idempotent)
		want := op.Retry.Max
		if !idempotent {
			want = 1
		}
		if p.MaxAttempts != want || fmt.Sprint(p.RetryOn) != fmt.Sprint(op.Retry.RetryOn) ||
			p.BaseDelay != time.Duration(op.Retry.BaseDelayMs)*time.Millisecond || p.Backoff != op.Retry.Backoff {
			t.Errorf("%s: policy %+v, model %+v (idempotent %v)", id, p, *op.Retry, idempotent)
		}
		if idempotent && op.Retry.Max != 3 {
			varied++
		}
		checked++
	}
	if checked < 300 || varied == 0 {
		t.Fatalf("checked %d operations, %d with a non-default max; is the model being read?", checked, varied)
	}
}

// cachingExecutor is an app executor with its own response cache: it answers
// a GET from the cache unless the request carries Cache-Control: no-cache.
type cachingExecutor struct {
	mu          sync.Mutex
	cache       map[string]string
	origin      string // the todo as the origin holds it now
	originGets  int
	putBodies   []map[string]any
	cacheHeader []string
}

func (c *cachingExecutor) Execute(_ context.Context, req *ExecutorRequest) (*http.Response, error) {
	c.mu.Lock()
	defer c.mu.Unlock()
	key := req.URL.String()
	switch req.Method {
	case http.MethodGet:
		c.cacheHeader = append(c.cacheHeader, req.Header.Get("Cache-Control"))
		if body, ok := c.cache[key]; ok && !strings.Contains(req.Header.Get("Cache-Control"), "no-cache") {
			return answer(200, body), nil
		}
		c.originGets++
		c.cache[key] = c.origin
		return answer(200, c.origin), nil
	case http.MethodPut:
		var m map[string]any
		_ = json.Unmarshal(req.Body.Bytes, &m)
		c.putBodies = append(c.putBodies, m)
		return answer(200, c.origin), nil
	}
	return answer(404, ""), nil
}

func TestExecutor_EditReadRevalidatesWhateverTheCachePolicy(t *testing.T) {
	todo := func(desc string) string {
		return `{"id":9,"content":"t","description":"` + desc + `","assignees":[],"completion_subscribers":[]}`
	}
	e := &cachingExecutor{cache: map[string]string{}, origin: todo("old")}
	_, account := executorAccount(t, e, nil)
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{
		"Cache-Control": {"max-age=600"},
		"X-Request-Tag": {"merge"},
	}})

	// A plain read primes the app's cache, and keeps the caller's policy.
	if got, err := account.Todos().Get(ctx, 9); err != nil || got.Description != "old" {
		t.Fatalf("prime: %v %v", got, err)
	}
	// Another client changes the description at the origin.
	e.origin = todo("fresh")
	// A read-only call still comes from the app's cache.
	if got, _ := account.Todos().Get(ctx, 9); got.Description != "old" {
		t.Fatalf("read-only call bypassed the cache: %q", got.Description)
	}

	if _, err := account.Todos().Edit(ctx, 9, func(f *TodoFields) error { f.SetContent("new"); return nil }); err != nil {
		t.Fatal(err)
	}
	if e.originGets != 2 {
		t.Fatalf("the edit's read was served from the app cache: %d origin GETs, want 2", e.originGets)
	}
	if fmt.Sprint(e.cacheHeader) != "[max-age=600 max-age=600 no-cache]" {
		t.Fatalf("Cache-Control per GET %q", e.cacheHeader)
	}
	if len(e.putBodies) != 1 || len(e.putBodies[0]) != 1 || e.putBodies[0]["content"] != "new" {
		t.Fatalf("write-back %v", e.putBodies)
	}

	// Every Edit composite's read carries no-cache, and so does UpdateEntry's,
	// which reads only to refuse a recurring entry. The other Updates read nothing.
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		return answer(200, `{"id":9,"title":"t","content":"c","name":"n","description":"d","summary":"s","all_day":false,"participants":[],"assignees":[],"completion_subscribers":[],"starts_at":"2024-01-01T00:00:00Z","ends_at":"2024-01-01T01:00:00Z"}`), nil
	}}
	_, account2 := executorAccount(t, f, nil)
	// Each callback sets one field, so each edit writes.
	_, err1 := account2.Todos().Edit(ctx, 9, func(f *TodoFields) error { f.SetContent("c"); return nil })
	_, err2 := account2.Todolists().Edit(ctx, 9, func(f *TodolistFields) error { f.SetName("n"); return nil })
	_, err3 := account2.Documents().Edit(ctx, 9, func(f *DocumentFields) error { f.SetTitle("t"); return nil })
	_, err4 := account2.Schedules().EditEntry(ctx, 9, func(f *ScheduleEntryFields) error { f.SetSummary("s"); return nil })
	_, err5 := account2.Schedules().UpdateEntry(ctx, 9, &UpdateScheduleEntryRequest{Summary: new("s")})
	for i, err := range []error{err1, err2, err3, err4, err5} {
		if err != nil {
			t.Fatalf("composite %d: %v", i+1, err)
		}
	}
	gets, puts := 0, 0
	for i, r := range f.reqs {
		if r.Header.Get("X-Request-Tag") != "merge" {
			t.Fatalf("request %d (%s %s) lost the caller's header", i, r.Method, r.URL)
		}
		switch r.Method {
		case http.MethodGet:
			gets++
			if v := r.Header.Values("Cache-Control"); len(v) != 1 || v[0] != "no-cache" || r.RequestOptions.Header.Get("Cache-Control") != "no-cache" {
				t.Fatalf("edit read %s sent Cache-Control %q", r.URL, v)
			}
		case http.MethodPut:
			puts++
			if r.Header.Get("Cache-Control") != "max-age=600" {
				t.Fatalf("the write %s changed: Cache-Control %q", r.URL, r.Header.Get("Cache-Control"))
			}
		}
	}
	if gets != 5 || puts != 5 {
		t.Fatalf("%d reads and %d writes, want 5 and 5", gets, puts)
	}
}

func TestClient_SupportsUploadProgress(t *testing.T) {
	plain := NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, &StaticTokenProvider{Token: "t"})
	silent, _ := executorAccount(t, &fakeExecutor{}, nil)
	declared, _ := executorAccount(t, NewDefaultExecutor(&Config{BaseURL: "https://3.basecampapi.com"}, &StaticTokenProvider{Token: "t"}), nil)
	if !plain.SupportsUploadProgress() || silent.SupportsUploadProgress() || !declared.SupportsUploadProgress() {
		t.Fatalf("default stack %v, undeclared executor %v, DefaultExecutor %v",
			plain.SupportsUploadProgress(), silent.SupportsUploadProgress(), declared.SupportsUploadProgress())
	}
}

// Review finding: an app executor's own auth_required *Error marked
// retryable must not make the raw mutation path replay.
func TestExecutor_RetryableAuthErrorIsNotReplayed(t *testing.T) {
	f := &fakeExecutor{respond: func(int, *ExecutorRequest) (*http.Response, error) {
		return nil, &Error{Code: CodeAuth, Message: "token refreshed by the app", Retryable: true}
	}}
	h := &execRecordingHooks{}
	c, _ := executorAccount(t, f, nil, WithHooks(h))
	_, err := c.Post(context.Background(), "/1/projects.json", map[string]string{"name": "x"})
	if e := asError(t, err); e.Code != CodeAuth || e.Message != "token refreshed by the app" {
		t.Fatalf("want the executor's error, got %+v", e)
	}
	if f.count() != 1 || h.retry != 0 {
		t.Fatalf("%d executes and %d OnRetry, want 1 and 0", f.count(), h.retry)
	}
}

// Review finding: a walk resolves each page's relative next link against the
// URL the executor says it finally fetched, not the URL it was asked for.
func TestExecutor_WalkResolvesAgainstTheFinalURL(t *testing.T) {
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		moved, _ := url.Parse(fmt.Sprintf("https://3.basecampapi.com/1/hop%d/projects.json", n+1))
		moved.RawQuery = req.URL.RawQuery
		resp := answer(200, fmt.Sprintf(`[{"id":%d,"name":"p"}]`, n+1))
		if n < 2 {
			resp.Header.Set("Link", fmt.Sprintf(`<projects.json?page=%d>; rel="next"`, n+2))
		}
		resp.Request = &http.Request{Method: req.Method, URL: moved}
		return resp, nil
	}}
	_, account := executorAccount(t, f, nil)
	res, err := account.Projects().List(context.Background(), nil)
	if err != nil {
		t.Fatal(err)
	}
	if len(res.Projects) != 3 || f.count() != 3 {
		t.Fatalf("%d projects over %d executes", len(res.Projects), f.count())
	}
	if got := f.reqs[1].URL.String(); got != "https://3.basecampapi.com/1/hop1/projects.json?page=2" {
		t.Fatalf("second execute %s", got)
	}
	if got := f.reqs[2].URL.String(); got != "https://3.basecampapi.com/1/hop2/projects.json?page=3" {
		t.Fatalf("third execute %s, want it resolved against the second page's final URL", got)
	}
}

// SPEC cb525c34: a walk's next link must be on the API origin even when the
// executor reports a final URL on another origin.
func TestExecutor_WalkStaysOnTheAPIOrigin(t *testing.T) {
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		resp := answer(200, `[{"id":1,"name":"p"}]`, "Link", `<https://mirror.example.com/1/projects.json?page=2>; rel="next"`)
		resp.Request = &http.Request{Method: req.Method, URL: mustParseURL("https://mirror.example.com/1/projects.json")}
		return resp, nil
	}}
	_, account := executorAccount(t, f, nil)
	_, err := account.Projects().List(context.Background(), nil)
	if f.count() != 1 {
		t.Fatalf("%d executes; the walk followed a link to %s", f.count(), f.reqs[len(f.reqs)-1].URL)
	}

	// Refused as the default stack refuses it (SPEC §8), not silently ended.
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Link", `<https://mirror.example.com/1/projects.json?page=2>; rel="next"`)
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `[{"id":1,"name":"p"}]`)
	}))
	defer srv.Close()
	_, defaultErr := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}).ForAccount("1").Projects().List(context.Background(), nil)
	if defaultErr == nil || !strings.Contains(defaultErr.Error(), "different origin") {
		t.Fatalf("default stack: %v, want the cross-origin refusal", defaultErr)
	}
	if err == nil || err.Error() != defaultErr.Error() {
		t.Fatalf("executor walk returned %v, want the default stack's %v", err, defaultErr)
	}
	// The relative form resolves against the foreign final URL, too.
	f2 := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		resp := answer(200, `[{"id":1,"name":"p"}]`, "Link", `<projects.json?page=2>; rel="next"`)
		resp.Request = &http.Request{Method: req.Method, URL: mustParseURL("https://mirror.example.com/1/projects.json")}
		return resp, nil
	}}
	_, account2 := executorAccount(t, f2, nil)
	_, err = account2.Projects().List(context.Background(), nil)
	if f2.count() != 1 {
		t.Fatalf("relative link: %d executes, the second to %s", f2.count(), f2.reqs[len(f2.reqs)-1].URL)
	}
	if err == nil || !strings.Contains(err.Error(), "pagination Link header points to different origin: https://mirror.example.com/") {
		t.Fatalf("relative link: %v, want the cross-origin refusal", err)
	}
}

// H7: every control byte net/http refuses is a usage error before sending.
func TestExecutor_ControlBytesInHeaderValuesAreUsage(t *testing.T) {
	f := &fakeExecutor{respond: always(200, "[]")} //nolint:bodyclose // the SDK under test closes each answer
	_, account := executorAccount(t, f, nil)
	for _, b := range []byte{0x01, 0x08, 0x0b, 0x1f, 0x7f} {
		ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"X-Tag": {"a" + string(rune(b)) + "b"}}})
		_, err := account.Projects().List(ctx, nil)
		if e := asError(t, err); e.Code != CodeUsage {
			t.Fatalf("byte %#x: %+v", b, e)
		}
	}
	if f.count() != 0 {
		t.Fatalf("%d executes for refused headers", f.count())
	}
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"X-Tag": {"a\tb"}}})
	if _, err := account.Projects().List(ctx, nil); err != nil {
		t.Fatalf("a horizontal tab is allowed: %v", err)
	}
}

// M2.1: the typed sentinels map even when the call's deadline has passed.
func TestExecutor_TypedSentinelsMapPastTheDeadline(t *testing.T) {
	for _, tc := range []struct {
		err  error
		code string
	}{{ErrExecutorTimeout, CodeNetwork}, {ErrCacheMiss, CodeCacheMiss}} {
		ctx, cancel := context.WithTimeout(context.Background(), time.Millisecond)
		f := &fakeExecutor{respond: func(int, *ExecutorRequest) (*http.Response, error) {
			<-ctx.Done()
			return nil, tc.err
		}}
		_, account := executorAccount(t, f, nil)
		_, err := account.Projects().List(ctx, nil)
		cancel()
		var e *Error
		if !errors.As(err, &e) || e.Code != tc.code || !errors.Is(err, tc.err) {
			t.Fatalf("%v past the deadline: got %T %v, want %s", tc.err, err, err, tc.code)
		}
	}
}

// L2: OnRetry on a download hop shows the display URL, never the query.
func TestDefaultExecutor_DownloadRetryHidesTheQuery(t *testing.T) {
	var n atomic.Int64
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if n.Add(1) == 1 {
			w.WriteHeader(503)
			return
		}
		_, _ = io.WriteString(w, "ok")
	}))
	defer srv.Close()
	h := &execRecordingHooks{}
	urls := &retryURLHooks{execRecordingHooks: h}
	e := NewDefaultExecutor(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}, WithHooks(urls), WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	resp, err := e.Execute(markDownloadRequest(context.Background()), &ExecutorRequest{Method: "GET", URL: mustParseURL(srv.URL + "/1/blobs/x/download/a.txt?sig=SECRET"), Header: http.Header{}, Idempotent: true})
	if err != nil {
		t.Fatal(err)
	}
	_ = resp.Body.Close()
	if len(urls.retryURLs) != 1 || strings.Contains(urls.retryURLs[0], "SECRET") {
		t.Fatalf("OnRetry URLs %q", urls.retryURLs)
	}
}

type retryURLHooks struct {
	*execRecordingHooks
	retryURLs []string
}

func (r *retryURLHooks) OnRetry(ctx context.Context, info RequestInfo, attempt int, err error) {
	r.retryURLs = append(r.retryURLs, info.URL)
}

func TestExecutorRequest_NewHTTPRequestWithoutURL(t *testing.T) {
	if _, err := (&ExecutorRequest{Method: "GET"}).NewHTTPRequest(context.Background()); err == nil {
		t.Fatal("want an error for a request with no URL")
	}
}

// walkCase drives one of the SDK's next-Link walks on an account.
type walkCase struct {
	name string
	body string
	walk func(c *Client, a *AccountClient) error
}

var walkCases = []walkCase{
	{"followPagination", `[{"id":1,"name":"p"}]`, func(_ *Client, a *AccountClient) error {
		_, err := a.Projects().List(context.Background(), nil)
		return err
	}},
	{"GetAll", `[{"id":1}]`, func(c *Client, _ *AccountClient) error {
		_, err := c.GetAll(context.Background(), "/1/projects.json")
		return err
	}},
	{"PersonProgress", `{"person":{"id":1,"name":"x"},"events":[]}`, func(_ *Client, a *AccountClient) error {
		_, err := a.Timeline().PersonProgress(context.Background(), 1, nil)
		return err
	}},
}

// defaultStackWalkErr is the error the default stack gives the walk for a
// next link to target.
func defaultStackWalkErr(t *testing.T, wc walkCase, target string) error {
	t.Helper()
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Link", "<"+target+">; rel=\"next\"")
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, wc.body)
	}))
	defer srv.Close()
	c := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"})
	err := wc.walk(c, c.ForAccount("1"))
	if err == nil {
		t.Fatalf("%s: the default stack followed a link to %s", wc.name, target)
	}
	return err
}

// pages answers request n with the n'th page: its final URL and its Link.
func pages(body string, finals, links []string) func(int, *ExecutorRequest) (*http.Response, error) {
	return func(n int, req *ExecutorRequest) (*http.Response, error) {
		var resp *http.Response
		if n < len(links) && links[n] != "" {
			resp = answer(200, body, "Link", "<"+links[n]+">; rel=\"next\"")
		} else {
			resp = answer(200, body)
		}
		final := req.URL
		if n < len(finals) && finals[n] != "" {
			final = mustParseURL(finals[n])
		}
		resp.Request = &http.Request{Method: req.Method, URL: final}
		return resp, nil
	}
}

// SPEC §13 walk rule: a next link resolves against the page's final URL and
// must be on the configured base URL's origin, refused as the default stack
// refuses it.
func TestExecutor_WalksResolveAgainstFinalURLAndCheckTheAPIOrigin(t *testing.T) {
	for _, wc := range walkCases {
		t.Run(wc.name+"/relative link resolves against each page's final URL", func(t *testing.T) {
			finals := []string{"https://3.basecampapi.com/1/moved/first.json", "https://3.basecampapi.com/1/elsewhere/second.json"}
			f := &fakeExecutor{respond: pages(wc.body, finals, []string{"next.json?page=2", "after.json?page=3"})} //nolint:bodyclose // the SDK under test closes each answer
			c, a := executorAccount(t, f, nil)
			if err := wc.walk(c, a); err != nil {
				t.Fatal(err)
			}
			if f.count() != 3 {
				t.Fatalf("%d executes, want 3", f.count())
			}
			if got := f.reqs[1].URL.String(); got != "https://3.basecampapi.com/1/moved/next.json?page=2" {
				t.Fatalf("request 2 went to %s", got)
			}
			if got := f.reqs[2].URL.String(); got != "https://3.basecampapi.com/1/elsewhere/after.json?page=3" {
				t.Fatalf("request 3 went to %s", got)
			}
		})
		t.Run(wc.name+"/absolute link back to the API origin is followed", func(t *testing.T) {
			links := []string{"https://3.basecampapi.com/1/projects.json?page=2"}
			f := &fakeExecutor{respond: pages(wc.body, []string{"https://mirror.example.com/1/first.json"}, links)} //nolint:bodyclose // the SDK under test closes each answer
			c, a := executorAccount(t, f, nil)
			if err := wc.walk(c, a); err != nil {
				t.Fatal(err)
			}
			if f.count() != 2 || f.reqs[1].URL.String() != "https://3.basecampapi.com/1/projects.json?page=2" {
				t.Fatalf("%d executes, last to %s", f.count(), f.reqs[f.count()-1].URL)
			}
		})
		for _, link := range []string{"next.json?page=2", "https://mirror.example.com/1/next.json?page=2"} {
			t.Run(wc.name+"/link on the final URL's foreign origin is refused: "+link, func(t *testing.T) {
				f := &fakeExecutor{respond: pages(wc.body, []string{"https://mirror.example.com/1/first.json"}, []string{link})} //nolint:bodyclose // the SDK under test closes each answer
				c, a := executorAccount(t, f, nil)
				err := wc.walk(c, a)
				want := defaultStackWalkErr(t, wc, "https://mirror.example.com/1/next.json?page=2")
				if err == nil || err.Error() != want.Error() {
					t.Fatalf("walk returned %v, want the default stack's %v", err, want)
				}
				if f.count() != 1 {
					t.Fatalf("%d executes, the second to %s", f.count(), f.reqs[1].URL)
				}
			})
		}
	}
}

type errHooks struct {
	*execRecordingHooks
	mu        sync.Mutex
	endErrs   []error
	retryErrs []error
}

func (h *errHooks) OnRequestEnd(_ context.Context, _ RequestInfo, r RequestResult) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.endErrs = append(h.endErrs, r.Error)
}

func (h *errHooks) OnRetry(_ context.Context, _ RequestInfo, _ int, err error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.retryErrs = append(h.retryErrs, err)
}

// A download hop 1 canceled under an app executor never shows the signed
// query, to the hooks or the caller, and is still context.Canceled.
func TestExecutor_DownloadCancellationHidesTheQuery(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	f := &fakeExecutor{respond: func(_ int, req *ExecutorRequest) (*http.Response, error) {
		cancel()
		return nil, &url.Error{Op: "Get", URL: req.URL.String() + "&sig=SECRET", Err: context.Canceled}
	}}
	h := &errHooks{execRecordingHooks: &execRecordingHooks{}}
	_, account := executorAccount(t, f, nil, WithHooks(h))
	_, err := account.DownloadURL(ctx, "https://3.basecampapi.com/1/blobs/x/download/a.txt")
	if err != context.Canceled { //nolint:errorlint // SPEC §13: cancellation propagates unwrapped
		t.Fatalf("got %v, want the bare context.Canceled", err)
	}
	if strings.Contains(fmt.Sprintf("%v %+v", err, err), "SECRET") {
		t.Fatalf("caller's error shows the query: %v", err)
	}
	for _, e := range h.endErrs {
		if e != nil && strings.Contains(e.Error(), "SECRET") {
			t.Fatalf("OnRequestEnd error shows the query: %v", e)
		}
	}
}

// DefaultExecutor's transport error on a download hop never shows the query
// to OnRetry or the caller.
func TestDefaultExecutor_DownloadTransportErrorHidesTheQuery(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		conn, _, err := w.(http.Hijacker).Hijack()
		if err == nil {
			_ = conn.Close()
		}
	}))
	defer srv.Close()
	h := &errHooks{execRecordingHooks: &execRecordingHooks{}}
	e := NewDefaultExecutor(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}, WithHooks(h), WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	resp, err := e.Execute(markDownloadRequest(context.Background()), &ExecutorRequest{Method: "GET", URL: mustParseURL(srv.URL + "/1/blobs/x/download/a.txt?sig=SECRET"), Header: http.Header{}, Idempotent: true})
	if resp != nil {
		_ = resp.Body.Close()
	}
	if err == nil || strings.Contains(err.Error(), "SECRET") {
		t.Fatalf("Execute returned %v", err)
	}
	if len(h.retryErrs) == 0 {
		t.Fatal("no retry: the case needs a retried transport error")
	}
	for _, re := range h.retryErrs {
		if re != nil && strings.Contains(re.Error(), "SECRET") {
			t.Fatalf("OnRetry error shows the query: %v", re)
		}
	}
}

// Operation hooks fire exactly once per call, whatever the outcome, on the
// default stack and under an app executor.
func TestOperationHooksFireOncePerCall(t *testing.T) {
	calls := map[string]func(context.Context, *AccountClient) error{
		"Get": func(ctx context.Context, a *AccountClient) error {
			_, err := a.Projects().Get(ctx, 7)
			return err
		},
		"List": func(ctx context.Context, a *AccountClient) error {
			_, err := a.Projects().List(ctx, nil)
			return err
		},
		"Create": func(ctx context.Context, a *AccountClient) error {
			_, err := a.Projects().Create(ctx, &CreateProjectRequest{Name: "x"})
			return err
		},
	}
	bodies := map[string]string{"Get": `{"id":7,"name":"p"}`, "List": `[{"id":7,"name":"p"}]`, "Create": `{"id":7,"name":"p"}`}
	outcomes := []string{"success", "404", "transport", "canceled"}

	check := func(t *testing.T, h *execRecordingHooks, err error, outcome string) {
		t.Helper()
		if (outcome == "success") != (err == nil) {
			t.Fatalf("err = %v", err)
		}
		if outcome == "canceled" && !errors.Is(err, context.Canceled) {
			t.Fatalf("err = %v, want context.Canceled", err)
		}
		h.mu.Lock()
		defer h.mu.Unlock()
		if h.opStart != 1 || h.opEnd != 1 {
			t.Fatalf("OnOperationStart %d, OnOperationEnd %d, want 1 and 1", h.opStart, h.opEnd)
		}
		// Request hooks pair on every outcome; a cancellation is one
		// request, started and ended once.
		if h.reqStart != h.reqEnd || h.reqStart == 0 {
			t.Fatalf("OnRequestStart %d, OnRequestEnd %d, want them paired", h.reqStart, h.reqEnd)
		}
		if outcome == "canceled" && h.reqStart != 1 {
			t.Fatalf("OnRequestStart %d on a cancellation, want 1", h.reqStart)
		}
	}

	for name, call := range calls {
		for _, outcome := range outcomes {
			t.Run("default/"+name+"/"+outcome, func(t *testing.T) {
				ctx, cancel := context.WithCancel(context.Background())
				defer cancel()
				srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
					switch outcome {
					case "success":
						w.Header().Set("Content-Type", "application/json")
						if r.Method == http.MethodPost {
							w.WriteHeader(http.StatusCreated)
						}
						_, _ = io.WriteString(w, bodies[name])
					case "404":
						w.WriteHeader(http.StatusNotFound)
					case "transport":
						if conn, _, err := w.(http.Hijacker).Hijack(); err == nil {
							_ = conn.Close()
						}
					case "canceled":
						// Read the body first: the server notices the
						// client going away only once it has.
						_, _ = io.Copy(io.Discard, r.Body)
						cancel()
						select {
						case <-r.Context().Done():
						case <-time.After(5 * time.Second):
						}
					}
				}))
				defer srv.Close()
				h := &execRecordingHooks{}
				c := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}, WithHooks(h), WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
				check(t, h, call(ctx, c.ForAccount("1")), outcome)
			})
			t.Run("executor/"+name+"/"+outcome, func(t *testing.T) {
				ctx, cancel := context.WithCancel(context.Background())
				defer cancel()
				f := &fakeExecutor{respond: func(_ int, req *ExecutorRequest) (*http.Response, error) {
					switch outcome {
					case "success":
						status := http.StatusOK
						if req.Method == http.MethodPost {
							status = http.StatusCreated
						}
						return answer(status, bodies[name]), nil
					case "404":
						return answer(http.StatusNotFound, ""), nil
					case "transport":
						return nil, errors.New("connection reset")
					}
					cancel()
					return nil, ctx.Err()
				}}
				h := &execRecordingHooks{}
				_, a := executorAccount(t, f, nil, WithHooks(h))
				check(t, h, call(ctx, a), outcome)
			})
		}
	}
}

// SPEC §13: a canceled download, either hop, on the default stack returns the
// bare context sentinel, and so renders no URL.
func TestDownloadCancellationIsTheBareSentinel(t *testing.T) {
	for _, hop := range []int{1, 2} {
		t.Run(fmt.Sprintf("hop %d", hop), func(t *testing.T) {
			ctx, cancel := context.WithCancel(context.Background())
			defer cancel()
			block := func(r *http.Request) {
				cancel()
				select {
				case <-r.Context().Done():
				case <-time.After(5 * time.Second):
				}
			}
			signed := httptest.NewServer(http.HandlerFunc(func(_ http.ResponseWriter, r *http.Request) { block(r) }))
			defer signed.Close()
			api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if hop == 1 {
					block(r)
					return
				}
				http.Redirect(w, r, signed.URL+"/blob?sig=SECRET", http.StatusFound)
			}))
			defer api.Close()
			c := NewClient(&Config{BaseURL: api.URL}, &StaticTokenProvider{Token: "t"})
			_, err := c.ForAccount("1").DownloadURL(ctx, api.URL+"/1/blobs/x/download/a.txt")
			if err != context.Canceled { //nolint:errorlint // SPEC §13: cancellation propagates unwrapped
				t.Fatalf("got %v, want the bare context.Canceled", err)
			}
		})
	}
}

// SPEC §13 "A final status, 200 to 599": a status outside it is the
// executor's defect, refused as usage naming the status before §6 maps it;
// the hooks still pair.
func TestExecutor_StatusOutsideTheFinalRangeIsUsage(t *testing.T) {
	for _, status := range []int{100, 103, 199, 200, 599, 600} {
		t.Run(strconv.Itoa(status), func(t *testing.T) {
			f := &fakeExecutor{respond: always(status, `{"id":7,"name":"p"}`)} //nolint:bodyclose // the SDK under test closes each answer
			h := &execRecordingHooks{}
			_, a := executorAccount(t, f, nil, WithHooks(h))
			_, err := a.Projects().Get(context.Background(), 7)
			refused := status < 200 || status > 599
			var e *Error
			switch {
			case refused && (!errors.As(err, &e) || e.Code != CodeUsage || !strings.Contains(e.Message, strconv.Itoa(status))):
				t.Fatalf("status %d: got %v, want a usage error naming it", status, err)
			case !refused && errors.As(err, &e) && e.Code == CodeUsage:
				t.Fatalf("status %d refused: %v", status, err)
			case status == 200 && err != nil:
				t.Fatalf("status 200: %v", err)
			}
			h.mu.Lock()
			defer h.mu.Unlock()
			if h.reqStart != 1 || h.reqEnd != 1 || h.opStart != 1 || h.opEnd != 1 {
				t.Fatalf("hooks: request %d/%d, operation %d/%d, want 1/1 each", h.reqStart, h.reqEnd, h.opStart, h.opEnd)
			}
		})
	}
}

// passingExecutor wraps another executor and records the statuses it saw.
type passingExecutor struct {
	inner    Executor
	mu       sync.Mutex
	statuses []int
}

func (p *passingExecutor) Execute(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
	resp, err := p.inner.Execute(ctx, req)
	if resp != nil {
		p.mu.Lock()
		p.statuses = append(p.statuses, resp.StatusCode)
		p.mu.Unlock()
	}
	return resp, err
}

// Download hop 1 never follows a redirect, even through an app executor that
// wraps the default one: the SDK's hop 2 fetches the Location, without
// credentials.
func TestDefaultExecutor_WrappedNeverFollowsDownloadHop1(t *testing.T) {
	var signedAuth atomic.Value
	signedAuth.Store("unset")
	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/signed/a.txt" {
			signedAuth.Store(r.Header.Get("Authorization"))
			_, _ = io.WriteString(w, "file")
			return
		}
		http.Redirect(w, r, srv.URL+"/signed/a.txt?sig=x", http.StatusFound)
	}))
	defer srv.Close()
	cfg := &Config{BaseURL: srv.URL}
	wrapper := &passingExecutor{inner: NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"})}
	c := NewClient(cfg, nil, WithExecutor(wrapper))
	res, err := c.ForAccount("1").DownloadURL(context.Background(), srv.URL+"/1/blobs/x/download/a.txt")
	if err != nil {
		t.Fatal(err)
	}
	_ = res.Body.Close()
	if len(wrapper.statuses) != 1 || wrapper.statuses[0] != http.StatusFound {
		t.Fatalf("hop 1 answered the wrapper %v, want [302]", wrapper.statuses)
	}
	if v := signedAuth.Load(); v != "" {
		t.Fatalf("the signed URL was fetched with Authorization %q", v)
	}
}

// SPEC §14 "Hop-1 Retry": a wrapper around the default executor gets the
// download set {429, 502, 503, 504} on hop 1. A 500 is answered once.
func TestDefaultExecutor_WrappedDownloadHop1DoesNotRetry500(t *testing.T) {
	var hits atomic.Int64
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		w.WriteHeader(http.StatusInternalServerError)
	}))
	defer srv.Close()
	cfg := &Config{BaseURL: srv.URL}
	wrapper := &passingExecutor{inner: NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))}
	c := NewClient(cfg, nil, WithExecutor(wrapper))
	_, err := c.ForAccount("1").DownloadURL(context.Background(), srv.URL+"/1/blobs/x/download/a.txt")
	if err == nil {
		t.Fatal("a 500 on hop 1 succeeded")
	}
	if n := hits.Load(); n != 1 {
		t.Fatalf("hop 1 answering 500 was sent %d times, want 1", n)
	}
}

// A 503 on hop 1 is retried by the wrapped default executor, and the SDK then
// fetches hop 2 from the redirect.
func TestDefaultExecutor_WrappedDownloadHop1Retries503(t *testing.T) {
	var hop1 atomic.Int64
	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/signed/a.txt" {
			_, _ = io.WriteString(w, "file")
			return
		}
		if hop1.Add(1) == 1 {
			w.WriteHeader(http.StatusServiceUnavailable)
			return
		}
		http.Redirect(w, r, srv.URL+"/signed/a.txt?sig=x", http.StatusFound)
	}))
	defer srv.Close()
	cfg := &Config{BaseURL: srv.URL}
	wrapper := &passingExecutor{inner: NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))}
	c := NewClient(cfg, nil, WithExecutor(wrapper))
	res, err := c.ForAccount("1").DownloadURL(context.Background(), srv.URL+"/1/blobs/x/download/a.txt")
	if err != nil {
		t.Fatal(err)
	}
	body, _ := io.ReadAll(res.Body)
	_ = res.Body.Close()
	if hop1.Load() != 2 || string(body) != "file" {
		t.Fatalf("hop 1 sent %d times, body %q; want 2 and the signed file", hop1.Load(), body)
	}
}

// An app executor is handed §14's download set on hop 1.
func TestExecutor_DownloadHop1CarriesTheDownloadRetrySet(t *testing.T) {
	f := &fakeExecutor{respond: func(int, *ExecutorRequest) (*http.Response, error) {
		return answer(http.StatusInternalServerError, `{}`), nil
	}}
	c, _ := executorAccount(t, f, nil)
	_, _ = c.ForAccount("1").DownloadURL(context.Background(), "https://3.basecampapi.com/1/blobs/x/download/a.txt")
	if f.count() != 1 {
		t.Fatalf("%d executes", f.count())
	}
	p := f.reqs[0].RetryPolicy
	if fmt.Sprint(p.RetryOn) != "[429 502 503 504]" || p.MaxAttempts < 2 {
		t.Fatalf("hop 1 retry policy %+v, want RetryOn [429 502 503 504] and retries allowed", p)
	}
}

// The default executor retries the set the request carries: a wrapper that
// narrows it is obeyed.
func TestDefaultExecutor_RetriesTheRequestsOwnSet(t *testing.T) {
	var hits atomic.Int64
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		w.WriteHeader(http.StatusServiceUnavailable)
	}))
	defer srv.Close()
	cfg := &Config{BaseURL: srv.URL}
	inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	narrowing := ExecutorFunc(func(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
		req.RetryPolicy.RetryOn = []int{http.StatusTooManyRequests}
		return inner.Execute(ctx, req)
	})
	a := NewClient(cfg, nil, WithExecutor(narrowing)).ForAccount("1")
	_, _ = a.Projects().Get(context.Background(), 7)
	if n := hits.Load(); n != 1 {
		t.Fatalf("a 503 outside the request's set was sent %d times, want 1", n)
	}
}

// fiveOhThree is a server answering every request 503, counting them.
func fiveOhThree(t *testing.T) (*httptest.Server, *atomic.Int64) {
	t.Helper()
	var hits atomic.Int64
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		w.WriteHeader(http.StatusServiceUnavailable)
	}))
	t.Cleanup(srv.Close)
	return srv, &hits
}

// SPEC §13 item 2: the default executor honours the whole policy it is
// handed. A wrapper that caps attempts at 1 gets one request.
func TestDefaultExecutor_HonoursTheRequestsMaxAttempts(t *testing.T) {
	srv, hits := fiveOhThree(t)
	cfg := &Config{BaseURL: srv.URL}
	inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	capping := ExecutorFunc(func(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
		req.RetryPolicy.MaxAttempts = 1
		return inner.Execute(ctx, req)
	})
	_, _ = NewClient(cfg, nil, WithExecutor(capping), WithBaseDelay(time.Millisecond)).ForAccount("1").Projects().Get(context.Background(), 7)
	if n := hits.Load(); n != 1 {
		t.Fatalf("a policy capped at 1 attempt sent %d requests", n)
	}
}

// The delay is the policy's too: a wrapper that shortens it is obeyed over
// the inner client's own WithBaseDelay.
func TestDefaultExecutor_HonoursTheRequestsDelay(t *testing.T) {
	srv, hits := fiveOhThree(t)
	cfg := &Config{BaseURL: srv.URL}
	inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(3*time.Second), WithMaxJitter(time.Millisecond))
	quick := ExecutorFunc(func(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
		req.RetryPolicy.BaseDelay = time.Millisecond
		req.RetryPolicy.Backoff = "constant"
		return inner.Execute(ctx, req)
	})
	start := time.Now()
	_, _ = NewClient(cfg, nil, WithExecutor(quick)).ForAccount("1").Projects().Get(context.Background(), 7)
	if took := time.Since(start); took > 2*time.Second || hits.Load() != 3 {
		t.Fatalf("%d requests in %v; want 3 at the policy's 1ms delay, not the inner client's 3s", hits.Load(), took)
	}
}

// The SDK fills the policy under the calling client's retry settings, so a
// client that lowered its cap has it honoured by a default executor beneath.
func TestExecutor_PolicyIsFilledUnderTheClientsCap(t *testing.T) {
	srv, hits := fiveOhThree(t)
	cfg := &Config{BaseURL: srv.URL}
	inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	var seen RetryPolicy
	spy := ExecutorFunc(func(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
		seen = req.RetryPolicy
		return inner.Execute(ctx, req)
	})
	_, _ = NewClient(cfg, nil, WithExecutor(spy), WithMaxRetries(1), WithBaseDelay(time.Millisecond)).ForAccount("1").Projects().Get(context.Background(), 7)
	if seen.MaxAttempts != 1 || seen.BaseDelay != time.Millisecond || hits.Load() != 1 {
		t.Fatalf("policy %+v, %d requests; want 1 attempt at the client's 1ms", seen, hits.Load())
	}
}

// Unchanged: a 503 is retried to the cap with no executor, under the default
// executor unwrapped, and under a wrapper that hands the policy on as is.
func TestDefaultExecutor_UnmodifiedPolicyRetriesAsBefore(t *testing.T) {
	for name, mk := range map[string]func(cfg *Config) *Client{
		"no executor": func(cfg *Config) *Client {
			return NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
		},
		"default executor": func(cfg *Config) *Client {
			inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
			return NewClient(cfg, nil, WithExecutor(inner), WithBaseDelay(time.Millisecond))
		},
		"passing wrapper": func(cfg *Config) *Client {
			inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
			return NewClient(cfg, nil, WithExecutor(&passingExecutor{inner: inner}), WithBaseDelay(time.Millisecond))
		},
	} {
		t.Run(name, func(t *testing.T) {
			srv, hits := fiveOhThree(t)
			_, err := mk(&Config{BaseURL: srv.URL}).ForAccount("1").Projects().Get(context.Background(), 7)
			if e := asError(t, err); e.HTTPStatus != 503 || hits.Load() != 3 {
				t.Fatalf("%d requests, error %+v; want 3 and the 503", hits.Load(), e)
			}
		})
	}
}

// A request built by hand, with no policy (MaxAttempts 0), keeps the default
// executor's own settings: the operation's set under its client's cap.
func TestDefaultExecutor_HandBuiltRequestKeepsItsOwnSettings(t *testing.T) {
	srv, hits := fiveOhThree(t)
	u, _ := url.Parse(srv.URL + "/1/projects/7.json")
	inner := NewDefaultExecutor(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}, WithMaxRetries(2), WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	resp, err := inner.Execute(context.Background(), &ExecutorRequest{Method: http.MethodGet, URL: u, Header: http.Header{}, Idempotent: true})
	if err != nil {
		t.Fatal(err)
	}
	_ = resp.Body.Close()
	if hits.Load() != 2 {
		t.Fatalf("%d requests, want the inner client's 2", hits.Load())
	}
}

func TestRetryPolicy_Delay(t *testing.T) {
	for _, tc := range []struct {
		backoff string
		attempt int
		want    time.Duration
	}{
		{"exponential", 1, time.Second}, {"exponential", 3, 4 * time.Second},
		{"linear", 1, time.Second}, {"linear", 3, 3 * time.Second},
		{"constant", 3, time.Second}, {"", 3, 4 * time.Second},
		{"exponential", 40, MaxBackoffDelay}, {"linear", 1000, MaxBackoffDelay},
	} {
		p := RetryPolicy{BaseDelay: time.Second, Backoff: tc.backoff}
		if got := p.delay(tc.attempt); got != tc.want {
			t.Errorf("%s attempt %d: %v, want %v", tc.backoff, tc.attempt, got, tc.want)
		}
	}
}

// SPEC §13 item 2: a hand-built request with no policy gets its operation's
// declared one. GetTodo retries {429, 503}: a 502 is answered once, a 503 is
// retried.
func TestDefaultExecutor_HandBuiltRequestGetsItsOperationsSet(t *testing.T) {
	if got, ok := generated.GetOperationRetryOn("GetTodo"); !ok || fmt.Sprint(got) != "[429 503]" {
		t.Fatalf("GetTodo declares %v (%v); the test needs a set without 502", got, ok)
	}
	for _, tc := range []struct {
		status int
		want   int64
	}{{http.StatusBadGateway, 1}, {http.StatusServiceUnavailable, 3}} {
		var hits atomic.Int64
		srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			hits.Add(1)
			w.WriteHeader(tc.status)
		}))
		u, _ := url.Parse(srv.URL + "/1/todos/9.json")
		inner := NewDefaultExecutor(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
		resp, err := inner.Execute(context.Background(), &ExecutorRequest{
			OperationID: "GetTodo", Method: http.MethodGet, URL: u, Header: http.Header{}, Idempotent: true,
		})
		srv.Close()
		if err != nil {
			t.Fatal(err)
		}
		_ = resp.Body.Close()
		if hits.Load() != tc.want {
			t.Errorf("hand-built GetTodo answering %d: %d requests, want %d", tc.status, hits.Load(), tc.want)
		}
	}
}

// Its attempts are the operation's ceiling under the client's cap:
// DeleteMyAvatar declares 2, below the client's 3.
func TestDefaultExecutor_HandBuiltRequestGetsItsOperationsCeiling(t *testing.T) {
	if m, ok := generated.GetOperationRetryMax("DeleteMyAvatar"); !ok || m != 2 {
		t.Fatalf("DeleteMyAvatar declares max %d (%v); the test needs 2", m, ok)
	}
	var hits atomic.Int64
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		w.WriteHeader(http.StatusServiceUnavailable)
	}))
	defer srv.Close()
	u, _ := url.Parse(srv.URL + "/1/my/avatar")
	inner := NewDefaultExecutor(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}, WithMaxRetries(3), WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	resp, err := inner.Execute(context.Background(), &ExecutorRequest{
		OperationID: "DeleteMyAvatar", Method: http.MethodDelete, URL: u, Header: http.Header{}, Idempotent: true,
	})
	if err != nil {
		t.Fatal(err)
	}
	_ = resp.Body.Close()
	if hits.Load() != 2 {
		t.Fatalf("hand-built DeleteMyAvatar: %d requests, want its ceiling of 2", hits.Load())
	}
}

// countingAPI answers every request with body and counts what reached it.
func countingAPI(t *testing.T, body string) (*httptest.Server, *atomic.Int32) {
	t.Helper()
	var hits atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		hits.Add(1)
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, body)
	}))
	t.Cleanup(srv.Close)
	return srv, &hits
}

// A page read under an executor checks its next link against the API origin,
// as the walks do: a final URL on another origin does not vouch for a link
// on that origin.
func TestExecutor_PageReadsCheckTheNextLinkAgainstTheAPIOrigin(t *testing.T) {
	reads := map[string]struct {
		body string
		read func(*AccountClient) error
	}{
		"ListPage": {`[{"id":1,"name":"p"}]`, func(a *AccountClient) error {
			_, err := a.Projects().ListPage(context.Background(), nil, "")
			return err
		}},
		"PersonProgressPage": {`{"person":{"id":1,"name":"x"},"events":[]}`, func(a *AccountClient) error {
			_, err := a.Timeline().PersonProgressPage(context.Background(), 1, nil, "")
			return err
		}},
	}
	for name, rc := range reads {
		for _, link := range []string{"next.json?page=2", "https://mirror.example.com/1/next.json?page=2"} {
			t.Run(name+"/"+link, func(t *testing.T) {
				f := &fakeExecutor{respond: pages(rc.body, []string{"https://mirror.example.com/1/first.json"}, []string{link})} //nolint:bodyclose // the SDK under test closes each answer
				_, a := executorAccount(t, f, nil)
				err := rc.read(a)
				if err == nil || !strings.Contains(err.Error(), "different origin") {
					t.Fatalf("page read returned %v, want the cross-origin Link refused", err)
				}
			})
		}
	}
}

// A cache-only miss on the default executor is cache_miss, not a retryable
// 504, even when the caller's own Cache-Control replaced only-if-cached.
func TestDefaultExecutor_CacheOnlyMissUnderCallerCacheControlIsCacheMiss(t *testing.T) {
	srv, hits := countingAPI(t, `{"id":1,"name":"p"}`)
	cfg := &Config{BaseURL: srv.URL}
	e := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	c := NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithExecutor(e))
	ctx := WithRequestOptions(context.Background(), RequestOptions{
		CachePolicy: CachePolicyCacheOnly,
		Header:      http.Header{"Cache-Control": {"max-age=60"}},
	})
	_, err := c.ForAccount("1").Projects().Get(ctx, 1)
	if e := asError(t, err); e.Code != CodeCacheMiss || e.Retryable {
		t.Fatalf("want a non-retryable cache_miss, got %+v", e)
	}
	if n := hits.Load(); n != 0 {
		t.Fatalf("%d requests reached the API, want 0", n)
	}
}

// The request's options are what the default executor obeys: a wrapper that
// changes them is obeyed even when the call's context carries the caller's.
func TestDefaultExecutor_ObeysTheRequestsOptionsOverTheContexts(t *testing.T) {
	srv, hits := countingAPI(t, `{"id":1,"name":"p"}`)
	cfg := &Config{BaseURL: srv.URL}
	inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	wrapper := ExecutorFunc(func(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
		req.RequestOptions.CachePolicy = CachePolicyNetworkOnly
		req.Header.Del("Cache-Control")
		return inner.Execute(ctx, req)
	})
	c := NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithExecutor(wrapper))
	ctx := WithRequestOptions(context.Background(), RequestOptions{CachePolicy: CachePolicyCacheOnly})
	if _, err := c.ForAccount("1").Projects().Get(ctx, 1); err != nil {
		t.Fatal(err)
	}
	if n := hits.Load(); n != 1 {
		t.Fatalf("%d requests reached the API, want 1", n)
	}
}

// Request options don't reach a download (SPEC §13): a cache-only context
// still sends hop 1 on an executor with a cache.
func TestDefaultExecutor_DownloadIgnoresTheCachePolicy(t *testing.T) {
	srv, hits := countingAPI(t, "file")
	cfg := &Config{BaseURL: srv.URL}
	e := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	var seen RequestOptions
	spy := ExecutorFunc(func(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
		seen = req.RequestOptions
		return e.Execute(ctx, req)
	})
	c := NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithExecutor(spy))
	ctx := WithRequestOptions(context.Background(), RequestOptions{CachePolicy: CachePolicyCacheOnly})
	_, _ = c.ForAccount("1").DownloadURL(ctx, srv.URL+"/1/blobs/x/download/a.txt")
	if n := hits.Load(); n != 1 {
		t.Fatalf("%d requests reached the API, want hop 1 sent", n)
	}
	if seen.CachePolicy != CachePolicyDefault || seen.Header != nil {
		t.Fatalf("download hop 1 carried request options %+v", seen)
	}
}

// WithMaxJitter(0) means no jitter, not a panic on the first retry.
func TestDefaultExecutor_ZeroMaxJitterRetries(t *testing.T) {
	var hits atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		if hits.Add(1) == 1 {
			w.WriteHeader(http.StatusServiceUnavailable)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"id":1,"name":"p"}`)
	}))
	defer srv.Close()
	cfg := &Config{BaseURL: srv.URL}
	opts := []ClientOption{WithMaxJitter(0), WithBaseDelay(time.Millisecond)}
	clients := map[string]*Client{
		"client":   NewClient(cfg, &StaticTokenProvider{Token: "t"}, opts...),
		"executor": NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithExecutor(NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, opts...))),
	}
	for name, c := range clients {
		hits.Store(0)
		if _, err := c.ForAccount("1").Projects().Get(context.Background(), 1); err != nil {
			t.Fatalf("%s: %v", name, err)
		}
	}
}
