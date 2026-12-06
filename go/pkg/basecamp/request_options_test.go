package basecamp

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"
	"time"
)

type cachePolicyKey struct{}

// probeTransport stands in for an app's transport: it records, for every
// request it carries, the opaque context value and the caller header.
type probeTransport struct {
	mu    sync.Mutex
	seen  []string
	inner http.RoundTripper
}

func (p *probeTransport) RoundTrip(req *http.Request) (*http.Response, error) {
	policy, _ := req.Context().Value(cachePolicyKey{}).(string)
	opts, _ := RequestOptionsFromContext(req.Context())
	p.mu.Lock()
	p.seen = append(p.seen, fmt.Sprintf("%s %s policy=%s tag=%s opt=%s", req.Method, req.URL.RequestURI(), policy, req.Header.Get("X-Request-Tag"), opts.Header.Get("X-Request-Tag")))
	p.mu.Unlock()
	return p.inner.RoundTrip(req)
}

func (p *probeTransport) requests() []string {
	p.mu.Lock()
	defer p.mu.Unlock()
	return append([]string(nil), p.seen...)
}

func requestOptionsClient(t *testing.T, handler http.HandlerFunc, extra ...ClientOption) (*AccountClient, *probeTransport) {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)
	probe := &probeTransport{inner: http.DefaultTransport}
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	opts := append([]ClientOption{WithTransport(probe), WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond)}, extra...)
	return NewClient(cfg, &StaticTokenProvider{Token: "token"}, opts...).ForAccount("99999"), probe
}

// countingAuth counts Authenticate calls, which stand for a token refresh that
// may go over the wire.
type countingAuth struct {
	mu sync.Mutex
	n  int
}

func (a *countingAuth) Authenticate(_ context.Context, req *http.Request) error {
	a.mu.Lock()
	a.n++
	a.mu.Unlock()
	req.Header.Set("Authorization", "Bearer token")
	return nil
}

func (a *countingAuth) calls() int {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.n
}

func optionsContext(tag string) context.Context {
	ctx := context.WithValue(context.Background(), cachePolicyKey{}, "cache-then-network")
	return WithRequestOptions(ctx, RequestOptions{Header: http.Header{"X-Request-Tag": {tag}}})
}

func TestRequestOptions_ReachEveryRetryAttempt(t *testing.T) {
	var n int
	account, probe := requestOptionsClient(t, func(w http.ResponseWriter, r *http.Request) {
		n++
		if n == 1 {
			w.WriteHeader(http.StatusServiceUnavailable)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprint(w, `{"id":1,"name":"P"}`)
	})

	if _, err := account.Projects().Get(optionsContext("retry"), 1); err != nil {
		t.Fatalf("Get: %v", err)
	}
	assertStrings(t, "requests", probe.requests(), []string{
		"GET /99999/projects/1.json policy=cache-then-network tag=retry opt=retry",
		"GET /99999/projects/1.json policy=cache-then-network tag=retry opt=retry",
	})
}

func TestRequestOptions_ReachEveryPageOfAWalk(t *testing.T) {
	var serverURL string
	account, probe := requestOptionsClient(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		if !r.URL.Query().Has("page") {
			w.Header().Set("Link", "<"+serverURL+"/99999/projects.json?page=2>; rel=\"next\"")
			fmt.Fprint(w, `[{"id":1,"name":"one"}]`)
			return
		}
		fmt.Fprint(w, `[{"id":2,"name":"two"}]`)
	})
	serverURL = account.parent.cfg.BaseURL

	result, err := account.Projects().List(optionsContext("walk"), nil)
	if err != nil {
		t.Fatalf("List: %v", err)
	}
	if len(result.Projects) != 2 {
		t.Fatalf("got %d projects, want 2", len(result.Projects))
	}
	assertStrings(t, "requests", probe.requests(), []string{
		"GET /99999/projects.json policy=cache-then-network tag=walk opt=walk",
		"GET /99999/projects.json?page=2 policy=cache-then-network tag=walk opt=walk",
	})
}

func TestRequestOptions_OwnedHeadersAndUnsafeValuesAreRefusedBeforeSending(t *testing.T) {
	cases := map[string]http.Header{
		"authorization lower-case":    {"authorization": {"Bearer someone-else"}},
		"user agent":                  {"USER-AGENT": {"x"}},
		"accept":                      {"Accept": {"text/html"}},
		"content type":                {"Content-Type": {"text/plain"}},
		"CRLF in value":               {"X-Request-Tag": {"a\r\nX-Injected: 1"}},
		"NUL in value":                {"X-Request-Tag": {"a\x00b"}},
		"bad name":                    {"X Bad": {"v"}},
		"names differing by case":     {"X-Request-Tag": {"a"}, "x-request-tag": {"b"}},
		"transport Host":              {"Host": {"x"}},
		"transport Content-Length":    {"content-length": {"x"}},
		"transport Transfer-Encoding": {"Transfer-Encoding": {"x"}},
		"transport Connection":        {"connection": {"x"}},
		"transport Keep-Alive":        {"Keep-Alive": {"x"}},
		"transport Upgrade":           {"upgrade": {"x"}},
		"transport Expect":            {"Expect": {"x"}},
		"transport TE":                {"te": {"x"}},
		"transport Trailer":           {"Trailer": {"x"}},
	}
	for name, header := range cases {
		t.Run(name, func(t *testing.T) {
			var hits int
			auth := &countingAuth{}
			account, probe := requestOptionsClient(t, func(w http.ResponseWriter, r *http.Request) {
				hits++
				w.Header().Set("Content-Type", "application/json")
				fmt.Fprint(w, `[]`)
			}, WithAuthStrategy(auth))
			ctx := WithRequestOptions(context.Background(), RequestOptions{Header: header})

			_, err := account.Projects().List(ctx, nil)
			var apiErr *Error
			if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
				t.Fatalf("List error = %v, want a usage error", err)
			}
			if hits != 0 || len(probe.requests()) != 0 {
				t.Fatalf("sent %d requests (%d at the transport), want none", hits, len(probe.requests()))
			}

			// The raw path refuses the same way.
			if _, err := account.parent.Get(ctx, "/99999/projects.json"); !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
				t.Fatalf("Get error = %v, want a usage error", err)
			}
			if hits != 0 {
				t.Fatalf("raw path sent %d requests, want none", hits)
			}
			// Refused before authenticating, which may refresh a token over the wire.
			if auth.calls() != 0 {
				t.Fatalf("authenticated %d times, want none", auth.calls())
			}
		})
	}
}

func TestRequestOptions_MutationCarriesHeaderAndKeepsContentType(t *testing.T) {
	var got http.Header
	account, _ := requestOptionsClient(t, func(w http.ResponseWriter, r *http.Request) {
		got = r.Header.Clone()
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		fmt.Fprint(w, `{"id":4,"name":"New"}`)
	})
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Idempotency-Key": {"key-4"}}})

	if _, err := account.Projects().Create(ctx, &CreateProjectRequest{Name: "New"}); err != nil {
		t.Fatalf("Create: %v", err)
	}
	if got.Get("Idempotency-Key") != "key-4" || got.Get("Content-Type") != "application/json" || got.Get("Authorization") != "Bearer token" {
		t.Fatalf("headers = %v", got)
	}
}

func TestRequestOptions_EmptyAndAbsentChangeNothing(t *testing.T) {
	var got []http.Header
	account, _ := requestOptionsClient(t, func(w http.ResponseWriter, r *http.Request) {
		got = append(got, r.Header.Clone())
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprint(w, `{"id":1,"name":"P"}`)
	})

	if _, err := account.Projects().Get(context.Background(), 1); err != nil {
		t.Fatalf("Get: %v", err)
	}
	if _, err := account.Projects().Get(WithRequestOptions(context.Background(), RequestOptions{}), 1); err != nil {
		t.Fatalf("Get: %v", err)
	}
	if fmt.Sprint(got[0]) != fmt.Sprint(got[1]) {
		t.Fatalf("empty options changed the request:\n%v\n%v", got[0], got[1])
	}
}

func TestRequestOptions_CallerIfNoneMatchTurnsTheCacheAside(t *testing.T) {
	s := newETagServer(t)
	cards := etagCardsService(t, s, "token", WithCache(NewCache(t.TempDir())))

	// Prime the cache.
	if _, err := cards.List(context.Background(), 7, nil); err != nil {
		t.Fatalf("List: %v", err)
	}
	s.requests()

	// The caller's own conditional GET goes out as the caller wrote it, on the
	// page the caller asked for and on the page the walk fetched, and the
	// cache neither replaces it nor answers it.
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"If-None-Match": {`"mine"`}}})
	if _, err := cards.List(ctx, 7, nil); err != nil {
		t.Fatalf("List: %v", err)
	}
	assertStrings(t, "requests", s.requests(), []string{`page1:"mine"`, `page2:"mine"`})
}

func TestRequestOptions_CallerIfModifiedSinceTurnsTheCacheAside(t *testing.T) {
	s := newETagServer(t)
	cards := etagCardsService(t, s, "token", WithCache(NewCache(t.TempDir())))

	if _, err := cards.List(context.Background(), 7, nil); err != nil {
		t.Fatalf("List: %v", err)
	}
	s.requests()

	// A caller's If-Modified-Since is its own conditional GET too: the cache
	// adds no If-None-Match of its own, so a 304 it gets is the caller's.
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"If-Modified-Since": {"Wed, 21 Oct 2015 07:28:00 GMT"}}})
	if _, err := cards.List(ctx, 7, nil); err != nil {
		t.Fatalf("List: %v", err)
	}
	assertStrings(t, "requests", s.requests(), []string{"page1:", "page2:"})
}

func TestRequestOptions_HeaderIsCopied(t *testing.T) {
	h := http.Header{"X-Request-Tag": {"before"}}
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: h})
	h.Set("X-Request-Tag", "after")

	opts, ok := RequestOptionsFromContext(ctx)
	if !ok || opts.Header.Get("X-Request-Tag") != "before" {
		t.Fatalf("options = %v, %v; want the header as attached", opts, ok)
	}
	opts.Header.Set("X-Request-Tag", "mutated")
	again, _ := RequestOptionsFromContext(ctx)
	if again.Header.Get("X-Request-Tag") != "before" {
		t.Fatalf("RequestOptionsFromContext returned a shared header")
	}
	if _, ok := RequestOptionsFromContext(context.Background()); ok {
		t.Fatalf("a bare context reported options")
	}
}

func TestRequestOptions_CallerHeadersStayOnTheAPIOrigin(t *testing.T) {
	var mu sync.Mutex
	var foreign http.Header
	other := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		foreign = r.Header.Clone()
		mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprint(w, `{"id":1,"name":"elsewhere"}`)
	}))
	t.Cleanup(other.Close)

	var sameOriginTag string
	// WithTransport(nil) puts the SDK's own transport back under the probe's:
	// a cross-origin hop on a caller's transport is refused, not stripped
	// (SPEC §13 "Redirect Handling").
	account, _ := requestOptionsClient(t, func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/99999/projects/1.json":
			http.Redirect(w, r, other.URL+"/elsewhere", http.StatusFound)
		case "/99999/projects/2.json":
			http.Redirect(w, r, "/99999/projects/3", http.StatusFound)
		default:
			sameOriginTag = r.Header.Get("X-Request-Tag")
			w.Header().Set("Content-Type", "application/json")
			fmt.Fprint(w, `{"id":3,"name":"here"}`)
		}
	}, WithTransport(nil))

	if _, err := account.Projects().Get(optionsContext("redirect"), 1); err != nil {
		t.Fatalf("Get across origins: %v", err)
	}
	mu.Lock()
	got := foreign
	mu.Unlock()
	if got == nil {
		t.Fatalf("the redirect was not followed")
	}
	if got.Get("X-Request-Tag") != "" || got.Get("Authorization") != "" {
		t.Fatalf("foreign origin received caller or credential headers: %v", got)
	}

	if _, err := account.Projects().Get(optionsContext("same"), 2); err != nil {
		t.Fatalf("Get same origin: %v", err)
	}
	if sameOriginTag != "same" {
		t.Fatalf("same-origin redirect carried X-Request-Tag %q, want %q", sameOriginTag, "same")
	}
}
