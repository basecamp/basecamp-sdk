package basecamp

import (
	"bytes"
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strconv"
	"sync"
	"sync/atomic"
	"testing"
)

// storeServer answers GETs with an ETag, 304 to a matching If-None-Match, and
// records what each request carried. next, when set, answers request n
// instead.
type storeServer struct {
	*httptest.Server
	mu     sync.Mutex
	inm    []string
	cc     []string
	etag   atomic.Value
	status atomic.Int64
}

func newStoreServer(t *testing.T) *storeServer {
	t.Helper()
	s := &storeServer{}
	s.etag.Store(`"v1"`)
	s.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		s.mu.Lock()
		if r.Method == http.MethodGet {
			s.inm = append(s.inm, r.Header.Get("If-None-Match"))
			s.cc = append(s.cc, r.Header.Get("Cache-Control"))
		}
		s.mu.Unlock()
		if code := int(s.status.Load()); code != 0 && r.Method == http.MethodGet {
			w.WriteHeader(code)
			return
		}
		etag := s.etag.Load().(string)
		if r.Method == http.MethodGet && r.Header.Get("If-None-Match") == etag {
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("ETag", etag)
		_, _ = io.WriteString(w, `{"id":7,"name":"p","content":"c","status":"active"}`)
	}))
	t.Cleanup(s.Close)
	return s
}

func (s *storeServer) lastINM() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.inm[len(s.inm)-1]
}

// switchingCookieAuth authenticates with a session cookie only.
type switchingCookieAuth struct{ session atomic.Value }

func (a *switchingCookieAuth) Authenticate(_ context.Context, req *http.Request) error {
	req.Header.Set("Cookie", "session="+a.session.Load().(string))
	return nil
}

// SPEC §13 store: the key carries every credential the request carries, so a
// cookie session is cached, and never shares an entry with another.
func TestETagStore_KeysOnCookieCredentials(t *testing.T) {
	s := newStoreServer(t)
	auth := &switchingCookieAuth{}
	auth.session.Store("A")
	c := NewClient(&Config{BaseURL: s.URL}, nil, WithAuthStrategy(auth), WithCache(NewCache(t.TempDir())))
	a := c.ForAccount("1")
	ctx := context.Background()
	if _, err := a.Projects().Get(ctx, 7); err != nil {
		t.Fatal(err)
	}
	if _, err := a.Projects().Get(ctx, 7); err != nil {
		t.Fatal(err)
	}
	if got := s.lastINM(); got != `"v1"` {
		t.Fatalf("session A's second read sent If-None-Match %q, want its stored \"v1\"", got)
	}
	auth.session.Store("B")
	if _, err := a.Projects().Get(ctx, 7); err != nil {
		t.Fatal(err)
	}
	if got := s.lastINM(); got != "" {
		t.Fatalf("session B's read sent session A's validator %q", got)
	}
}

// A call carrying any caller header steps the store aside: no validator,
// nothing stored.
func TestETagStore_CallerHeaderStepsAside(t *testing.T) {
	for _, h := range []http.Header{
		{"Accept-Language": {"fr"}},
		{"If-None-Match": {`"theirs"`}},
		{"Cache-Control": {"no-cache"}},
	} {
		t.Run(strconv.Quote(headerName(h)), func(t *testing.T) {
			s := newStoreServer(t)
			c := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
			a := c.ForAccount("1")
			if _, err := a.Projects().Get(context.Background(), 7); err != nil {
				t.Fatal(err)
			}
			s.etag.Store(`"v2"`)
			ctx := WithRequestOptions(context.Background(), RequestOptions{Header: h})
			_, _ = a.Projects().Get(ctx, 7)
			if got, want := s.lastINM(), h.Get("If-None-Match"); got != want {
				t.Fatalf("caller call sent If-None-Match %q, want %q (the caller's own or none)", got, want)
			}
			// Nothing stored by the caller's call: the next plain read still
			// revalidates the first entry.
			s.etag.Store(`"v1"`)
			if _, err := a.Projects().Get(context.Background(), 7); err != nil {
				t.Fatal(err)
			}
			if got := s.lastINM(); got != `"v1"` {
				t.Fatalf("plain read after the caller's call sent %q, want \"v1\"", got)
			}
		})
	}
}

func headerName(h http.Header) string {
	for k := range h {
		return k
	}
	return ""
}

// An entry is removed on 401, 403, 404 and 410, on the typed and raw paths.
func TestETagStore_EvictsOnAuthAndGoneStatuses(t *testing.T) {
	for _, code := range []int{401, 403, 404, 410} {
		for _, raw := range []bool{false, true} {
			t.Run(strconv.Itoa(code)+map[bool]string{false: "/typed", true: "/raw"}[raw], func(t *testing.T) {
				s := newStoreServer(t)
				c := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())), WithMaxRetries(1))
				a := c.ForAccount("1")
				get := func() error {
					if raw {
						_, err := a.Get(context.Background(), "/projects/7.json")
						return err
					}
					_, err := a.Projects().Get(context.Background(), 7)
					return err
				}
				if err := get(); err != nil {
					t.Fatal(err)
				}
				s.status.Store(int64(code))
				if err := get(); err == nil {
					t.Fatalf("%d answered as success", code)
				}
				s.status.Store(0)
				if err := get(); err != nil {
					t.Fatal(err)
				}
				if got := s.lastINM(); got != "" {
					t.Fatalf("after a %d the entry was kept: sent If-None-Match %q", code, got)
				}
			})
		}
	}
}

// SPEC §18 rule 7: a merge-safe composite's read sends the SDK's no-cache,
// which is not a caller header: it revalidates through the store and
// refreshes the entry. A caller's own header still steps the store aside.
func TestETagStore_MergeReadRevalidatesThroughTheStore(t *testing.T) {
	s := newStoreServer(t)
	c := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	a := c.ForAccount("1")
	ctx := context.Background()
	if _, err := a.Todos().Get(ctx, 7); err != nil {
		t.Fatal(err)
	}
	s.etag.Store(`"v2"`)
	if _, err := a.Todos().Update(ctx, 7, &UpdateTodoRequest{Content: "new"}); err != nil {
		t.Fatal(err)
	}
	s.mu.Lock()
	readINM, readCC := s.inm[1], s.cc[1]
	s.mu.Unlock()
	if readINM != `"v1"` || readCC != "no-cache" {
		t.Fatalf("merge read sent If-None-Match %q, Cache-Control %q; want \"v1\" and no-cache", readINM, readCC)
	}
	if _, err := a.Todos().Get(ctx, 7); err != nil {
		t.Fatal(err)
	}
	if got := s.lastINM(); got != `"v2"` {
		t.Fatalf("read after the merge sent %q, want the refreshed \"v2\"", got)
	}

	// A caller header on the composite: its read steps the store aside.
	callerCtx := WithRequestOptions(ctx, RequestOptions{Header: http.Header{"Accept-Language": {"fr"}}})
	if _, err := a.Todos().Update(callerCtx, 7, &UpdateTodoRequest{Content: "newer"}); err != nil {
		t.Fatal(err)
	}
	s.mu.Lock()
	callerINM := s.inm[len(s.inm)-1]
	s.mu.Unlock()
	if callerINM != "" {
		t.Fatalf("merge read with a caller header sent the store's validator %q", callerINM)
	}
}

// A 304 from a cross-origin hop answers a request that no longer carries the
// store's validator: it is not answered from the store.
func TestETagStore_CrossOriginNotModifiedIsNotTheStores(t *testing.T) {
	var foreignINM atomic.Value
	foreignINM.Store("unset")
	foreign := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		foreignINM.Store(r.Header.Get("If-None-Match"))
		w.WriteHeader(http.StatusNotModified)
	}))
	defer foreign.Close()
	var redirect atomic.Bool
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if redirect.Load() {
			http.Redirect(w, r, foreign.URL+r.URL.Path, http.StatusTemporaryRedirect)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("ETag", `"v1"`)
		_, _ = io.WriteString(w, `{"id":7,"name":"p"}`)
	}))
	defer api.Close()
	for _, raw := range []bool{false, true} {
		c := NewClient(&Config{BaseURL: api.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
		a := c.ForAccount("1")
		get := func() (*Project, error) {
			if raw {
				resp, err := a.Get(context.Background(), "/projects/7.json")
				if err != nil {
					return nil, err
				}
				var p Project
				return &p, resp.UnmarshalData(&p)
			}
			return a.Projects().Get(context.Background(), 7)
		}
		redirect.Store(false)
		if _, err := get(); err != nil {
			t.Fatal(err)
		}
		redirect.Store(true)
		p, err := get()
		if v := foreignINM.Load(); v != "" {
			t.Fatalf("raw=%v: the foreign hop saw If-None-Match %q", raw, v)
		}
		if err == nil {
			t.Fatalf("raw=%v: a 304 from the foreign hop was answered from the store: %+v", raw, p)
		}
	}
}

// policyCtx is a call context carrying policy p.
func policyCtx(p CachePolicy) context.Context {
	return WithRequestOptions(context.Background(), RequestOptions{CachePolicy: p})
}

func (s *storeServer) gets() int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return len(s.inm)
}

// SPEC §13 "Cache Policy": CacheOnly answers from the store without sending
// anything, on the typed and raw paths.
func TestCachePolicy_CacheOnlyHitSendsNothing(t *testing.T) {
	s := newStoreServer(t)
	c := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	a := c.ForAccount("1")
	if _, err := a.Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	if _, err := a.Get(context.Background(), "/projects/7.json"); err != nil {
		t.Fatal(err)
	}
	before := s.gets()
	p, err := a.Projects().Get(policyCtx(CachePolicyCacheOnly), 7)
	if err != nil || p.Name != "p" {
		t.Fatalf("typed cache-only read: %+v, %v", p, err)
	}
	resp, err := a.Get(policyCtx(CachePolicyCacheOnly), "/projects/7.json")
	if err != nil || !resp.FromCache {
		t.Fatalf("raw cache-only read: %+v, %v", resp, err)
	}
	if n := s.gets() - before; n != 0 {
		t.Fatalf("cache-only reads sent %d requests, want 0", n)
	}
}

// A walk answered from the store resolves its pages as the network walk did:
// the store keeps each page's Link.
func TestCachePolicy_CacheOnlyWalkFollowsStoredLinks(t *testing.T) {
	var hits atomic.Int64
	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		page := r.URL.Query().Get("page")
		etag := `"p` + page + `"`
		if r.Header.Get("If-None-Match") == etag {
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("ETag", etag)
		w.Header().Set("Content-Type", "application/json")
		if page == "" {
			w.Header().Set("Link", "<"+srv.URL+"/1/projects.json?page=2>; rel=\"next\"")
			_, _ = io.WriteString(w, `[{"id":1,"name":"one"}]`)
			return
		}
		_, _ = io.WriteString(w, `[{"id":2,"name":"two"}]`)
	}))
	defer srv.Close()
	c := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	a := c.ForAccount("1")
	if _, err := a.Projects().List(context.Background(), nil); err != nil {
		t.Fatal(err)
	}
	before := hits.Load()
	res, err := a.Projects().List(policyCtx(CachePolicyCacheOnly), nil)
	if err != nil {
		t.Fatal(err)
	}
	if len(res.Projects) != 2 {
		t.Fatalf("cache-only walk returned %d projects, want both pages' 2", len(res.Projects))
	}
	if n := hits.Load() - before; n != 0 {
		t.Fatalf("cache-only walk sent %d requests", n)
	}
}

// CacheOnly with nothing stored, or with the store stepped aside for a caller
// header, is cache_miss and sends nothing.
func TestCachePolicy_CacheOnlyMissSendsNothing(t *testing.T) {
	for name, opts := range map[string]RequestOptions{
		"no entry":      {CachePolicy: CachePolicyCacheOnly},
		"legacy entry":  {CachePolicy: CachePolicyCacheOnly},
		"caller header": {CachePolicy: CachePolicyCacheOnly, Header: http.Header{"Accept-Language": {"fr"}}},
	} {
		t.Run(name, func(t *testing.T) {
			s := newStoreServer(t)
			c := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
			a := c.ForAccount("1")
			if name == "caller header" {
				if _, err := a.Projects().Get(context.Background(), 7); err != nil {
					t.Fatal(err)
				}
			}
			if name == "legacy entry" {
				// An entry Cache.Set wrote: ETag and body, no URL or Link.
				id := c.credentials.identity(http.Header{"Authorization": {"Bearer t"}})
				for _, u := range []string{s.URL + "/1/projects/7", s.URL + "/1/projects/7.json"} {
					if err := c.cache.Set(c.cache.Key(u, "", id), []byte(`{"id":7,"name":"p"}`), `"v1"`); err != nil {
						t.Fatal(err)
					}
				}
			}
			before := s.gets()
			ctx := WithRequestOptions(context.Background(), opts)
			_, err := a.Projects().Get(ctx, 7)
			if e := asError(t, err); e.Code != CodeCacheMiss {
				t.Fatalf("typed: %+v, want cache_miss", e)
			}
			_, err = a.Get(ctx, "/projects/7.json")
			if e := asError(t, err); e.Code != CodeCacheMiss {
				t.Fatalf("raw: %+v, want cache_miss", e)
			}
			if n := s.gets() - before; n != 0 {
				t.Fatalf("a cache-only miss sent %d requests", n)
			}
		})
	}
}

// NetworkOnly goes to the origin with the stored validator, and stores the
// answer.
func TestCachePolicy_NetworkOnlyRevalidatesAndStores(t *testing.T) {
	s := newStoreServer(t)
	c := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	a := c.ForAccount("1")
	if _, err := a.Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	s.etag.Store(`"v2"`)
	if _, err := a.Projects().Get(policyCtx(CachePolicyNetworkOnly), 7); err != nil {
		t.Fatal(err)
	}
	s.mu.Lock()
	inm, cc := s.inm[1], s.cc[1]
	s.mu.Unlock()
	if inm != `"v1"` || cc != "no-cache" {
		t.Fatalf("network-only read sent If-None-Match %q, Cache-Control %q; want \"v1\" and no-cache", inm, cc)
	}
	if _, err := a.Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	if got := s.lastINM(); got != `"v2"` {
		t.Fatalf("read after network-only sent %q, want the stored \"v2\"", got)
	}
}

// Without a store, a GET carries the policy's directive, set before the
// caller's headers; an unknown value is Default; a write carries none.
func TestCachePolicy_HeaderWithoutAStore(t *testing.T) {
	for _, tc := range []struct {
		name   string
		opts   RequestOptions
		method string
		want   string
	}{
		{"default", RequestOptions{}, http.MethodGet, ""},
		{"cache-only", RequestOptions{CachePolicy: CachePolicyCacheOnly}, http.MethodGet, "only-if-cached"},
		{"network-only", RequestOptions{CachePolicy: CachePolicyNetworkOnly}, http.MethodGet, "no-cache"},
		{"unknown", RequestOptions{CachePolicy: CachePolicy(99)}, http.MethodGet, ""},
		{"caller's own wins", RequestOptions{CachePolicy: CachePolicyCacheOnly, Header: http.Header{"Cache-Control": {"max-age=0"}}}, http.MethodGet, "max-age=0"},
		{"write", RequestOptions{CachePolicy: CachePolicyCacheOnly}, http.MethodPost, ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var cc atomic.Value
			cc.Store("unsent")
			srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				cc.Store(r.Header.Get("Cache-Control"))
				w.Header().Set("Content-Type", "application/json")
				if r.Method == http.MethodPost {
					w.WriteHeader(http.StatusCreated)
				}
				_, _ = io.WriteString(w, `{"id":7,"name":"p"}`)
			}))
			defer srv.Close()
			a := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}).ForAccount("1")
			ctx := WithRequestOptions(context.Background(), tc.opts)
			var err error
			if tc.method == http.MethodPost {
				_, err = a.Projects().Create(ctx, &CreateProjectRequest{Name: "p"})
			} else {
				_, err = a.Projects().Get(ctx, 7)
			}
			if err != nil {
				t.Fatal(err)
			}
			if got := cc.Load(); got != tc.want {
				t.Fatalf("Cache-Control %q, want %q", got, tc.want)
			}
		})
	}
}

// Under an app executor the policy reaches Execute in the request options and
// the directive is on the request; a write's options carry Default.
func TestCachePolicy_ReachesTheExecutor(t *testing.T) {
	f := &fakeExecutor{respond: func(_ int, req *ExecutorRequest) (*http.Response, error) {
		status := http.StatusOK
		if req.Method == http.MethodPost {
			status = http.StatusCreated
		}
		return answer(status, `{"id":7,"name":"p"}`), nil
	}}
	_, a := executorAccount(t, f, nil)
	if _, err := a.Projects().Get(policyCtx(CachePolicyCacheOnly), 7); err != nil {
		t.Fatal(err)
	}
	if _, err := a.Projects().Create(policyCtx(CachePolicyCacheOnly), &CreateProjectRequest{Name: "p"}); err != nil {
		t.Fatal(err)
	}
	get, write := f.reqs[0], f.reqs[1]
	if get.RequestOptions.CachePolicy != CachePolicyCacheOnly || get.Header.Get("Cache-Control") != "only-if-cached" {
		t.Fatalf("read: policy %v, Cache-Control %q", get.RequestOptions.CachePolicy, get.Header.Get("Cache-Control"))
	}
	if write.RequestOptions.CachePolicy != CachePolicyDefault || write.Header.Get("Cache-Control") != "" {
		t.Fatalf("write: policy %v, Cache-Control %q", write.RequestOptions.CachePolicy, write.Header.Get("Cache-Control"))
	}
}

// An older SDK sharing the cache directory reads <key>.entry as ETag, newline,
// body. Whatever this one writes must read there as a miss or as the JSON
// body, never as anything else served on a 304.
func TestCachePolicy_EntriesStayReadableByAnOlderSDK(t *testing.T) {
	s := newStoreServer(t)
	dir := t.TempDir()
	a := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(dir))).ForAccount("1")
	if _, err := a.Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	if _, err := a.Get(context.Background(), "/projects/7.json"); err != nil {
		t.Fatal(err)
	}
	files, _ := filepath.Glob(filepath.Join(dir, "responses", "*"))
	if len(files) == 0 {
		t.Fatal("nothing stored")
	}
	for _, name := range files {
		base := filepath.Base(name)
		if len(base) != 64+len(".entry") || filepath.Ext(base) != ".entry" {
			continue // not a name the older SDK reads
		}
		data, err := os.ReadFile(name)
		if err != nil {
			t.Fatal(err)
		}
		_, body, _ := bytes.Cut(data, []byte("\n"))
		if !json.Valid(body) {
			t.Fatalf("%s reads to an older SDK as body %q", base, body)
		}
	}
}

// A 304 brings the stored entry up to date with what a walk reads, so an
// entry stored without it becomes answerable cache-only after a revalidation.
func TestCachePolicy_NotModifiedRefreshesTheEntry(t *testing.T) {
	for _, path := range []string{"typed", "raw"} {
		t.Run(path, func(t *testing.T) {
			s := newStoreServer(t)
			c := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
			a := c.ForAccount("1")
			id := c.credentials.identity(http.Header{"Authorization": {"Bearer t"}})
			u := s.URL + "/1/projects/7"
			if path == "raw" {
				u += ".json"
			}
			if err := c.cache.Set(c.cache.Key(u, "", id), []byte(`{"id":7,"name":"p"}`), `"v1"`); err != nil {
				t.Fatal(err)
			}
			read := func(ctx context.Context) error {
				if path == "raw" {
					_, err := a.Get(ctx, "/projects/7.json")
					return err
				}
				_, err := a.Projects().Get(ctx, 7)
				return err
			}
			if err := read(context.Background()); err != nil {
				t.Fatal(err)
			}
			if s.lastINM() != `"v1"` {
				t.Fatalf("seeded entry not revalidated: %q", s.lastINM())
			}
			before := s.gets()
			if err := read(policyCtx(CachePolicyCacheOnly)); err != nil {
				t.Fatalf("cache-only after a 304: %v", err)
			}
			if n := s.gets() - before; n != 0 {
				t.Fatalf("sent %d", n)
			}
		})
	}
}

// An executor wrapping the default one may hand it a context of its own; the
// call's options still govern it, from the request.
func TestCachePolicy_WrappedDefaultExecutorReadsTheRequestOptions(t *testing.T) {
	s := newStoreServer(t)
	cfg := &Config{BaseURL: s.URL}
	inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	wrapper := ExecutorFunc(func(_ context.Context, req *ExecutorRequest) (*http.Response, error) {
		return inner.Execute(context.Background(), req) //nolint:contextcheck // the wrapper drops the call's context on purpose
	})
	a := NewClient(cfg, nil, WithExecutor(wrapper)).ForAccount("1")
	if _, err := a.Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	before := s.gets()
	if _, err := a.Projects().Get(policyCtx(CachePolicyCacheOnly), 7); err != nil {
		t.Fatal(err)
	}
	if n := s.gets() - before; n != 0 {
		t.Fatalf("cache-only through a wrapper sent %d requests", n)
	}
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Accept-Language": {"fr"}}})
	if _, err := a.Projects().Get(ctx, 7); err != nil {
		t.Fatal(err)
	}
	if got := s.lastINM(); got != "" {
		t.Fatalf("a caller header through a wrapper still sent the stored validator %q", got)
	}
}

// With a store, an undeclared policy is Default and a write is untouched.
func TestCachePolicy_UnknownAndWritesWithAStore(t *testing.T) {
	s := newStoreServer(t)
	a := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir()))).ForAccount("1")
	if _, err := a.Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	if _, err := a.Projects().Get(policyCtx(CachePolicy(99)), 7); err != nil {
		t.Fatal(err)
	}
	s.mu.Lock()
	inm, cc := s.inm[1], s.cc[1]
	s.mu.Unlock()
	if inm != `"v1"` || cc != "" {
		t.Fatalf("undeclared policy sent If-None-Match %q, Cache-Control %q; want the Default revalidation", inm, cc)
	}
	before := s.gets()
	_, err := a.Projects().Update(policyCtx(CachePolicyCacheOnly), 7, &UpdateProjectRequest{Name: "p"})
	if err != nil {
		t.Fatalf("a write under cache-only: %v", err)
	}
	if s.gets() != before {
		t.Fatal("the write was counted as a GET")
	}
}

// A cache-only read sends nothing, so no request hook fires for it, and every
// request start a client sees still has its end.
func TestCachePolicy_CacheOnlyKeepsRequestHooksPaired(t *testing.T) {
	s := newStoreServer(t)
	var starts, ends atomic.Int64
	hooks := &testHooks{
		onRequestStart: func(ctx context.Context, _ RequestInfo) context.Context { starts.Add(1); return ctx },
		onRequestEnd:   func(context.Context, RequestInfo, RequestResult) { ends.Add(1) },
	}
	a := NewClient(&Config{BaseURL: s.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())), WithHooks(hooks)).ForAccount("1")
	if _, err := a.Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	if _, err := a.Get(context.Background(), "/projects/7.json"); err != nil {
		t.Fatal(err)
	}
	warm := starts.Load()
	ctx := policyCtx(CachePolicyCacheOnly)
	_, _ = a.Projects().Get(ctx, 7)       // hit
	_, _ = a.Get(ctx, "/projects/7.json") // hit
	_, _ = a.Projects().Get(ctx, 8)       // miss
	_, _ = a.Get(ctx, "/projects/8.json") // miss
	if starts.Load() != warm || starts.Load() != ends.Load() {
		t.Fatalf("request hooks: %d starts (%d before the cache-only reads), %d ends", starts.Load(), warm, ends.Load())
	}
}
