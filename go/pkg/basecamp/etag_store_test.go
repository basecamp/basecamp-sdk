package basecamp

import (
	"context"
	"io"
	"net/http"
	"net/http/httptest"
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
