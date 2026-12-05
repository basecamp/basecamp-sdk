package basecamp

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/cookiejar"
	"net/http/httptest"
	"net/url"
	"reflect"
	"strings"
	"sync"
	"testing"
	"time"
)

// The hosts these tests name resolve nowhere (RFC 2606 .invalid): only the
// caller's round-tripper, which rewrites them onto a loopback server, can
// reach them. A request that bypasses the caller's client fails to dial
// instead of quietly reaching the server some other way.
const (
	hcAPIHost     = "api.example.invalid"
	hcStorageHost = "storage.example.invalid"
	hcForeignHost = "foreign.example.invalid"
)

// rewritingRecorder is the caller's transport: it records every request it
// carries, then sends it to the loopback server standing in for its host.
type rewritingRecorder struct {
	mu      sync.Mutex
	seen    []string
	targets map[string]*url.URL
}

func newRewritingRecorder(t *testing.T, servers map[string]*httptest.Server) *rewritingRecorder {
	t.Helper()
	r := &rewritingRecorder{targets: map[string]*url.URL{}}
	for host, srv := range servers {
		u, err := url.Parse(srv.URL)
		if err != nil {
			t.Fatal(err)
		}
		r.targets[host] = u
	}
	return r
}

func (r *rewritingRecorder) RoundTrip(req *http.Request) (*http.Response, error) {
	r.mu.Lock()
	r.seen = append(r.seen, req.Method+" "+req.URL.String())
	r.mu.Unlock()
	target, ok := r.targets[req.URL.Hostname()]
	if !ok {
		return nil, fmt.Errorf("recorder: no server for %s", req.URL.Host)
	}
	out := req.Clone(req.Context())
	out.URL.Scheme = target.Scheme
	out.URL.Host = target.Host
	out.Host = ""
	return http.DefaultTransport.RoundTrip(out)
}

func (r *rewritingRecorder) requests() []string {
	r.mu.Lock()
	defer r.mu.Unlock()
	return append([]string(nil), r.seen...)
}

// countingServer counts what reaches it, so a test can compare it with what
// the caller's transport carried.
type countingServer struct {
	*httptest.Server
	mu       sync.Mutex
	received []string
}

func newCountingServer(t *testing.T, h http.HandlerFunc) *countingServer {
	t.Helper()
	s := &countingServer{}
	s.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		s.mu.Lock()
		s.received = append(s.received, r.Method+" "+r.URL.RequestURI())
		s.mu.Unlock()
		h(w, r)
	}))
	t.Cleanup(s.Close)
	return s
}

func (s *countingServer) count() int {
	s.mu.Lock()
	defer s.mu.Unlock()
	return len(s.received)
}

func hcConfig() *Config {
	cfg := DefaultConfig()
	cfg.BaseURL = "https://" + hcAPIHost
	return cfg
}

// TestWithHTTPClient_CarriesEveryRequest pins #903: every request a client
// built WithHTTPClient makes goes through the caller's client's transport —
// typed operations, a paginated list, single-page reads, a composite, raw
// reads, and both hops of a download.
func TestWithHTTPClient_CarriesEveryRequest(t *testing.T) {
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		switch {
		case r.URL.Path == "/12345/projects.json" && r.URL.Query().Get("page") == "":
			w.Header().Set("Link", "<https://"+hcAPIHost+"/12345/projects.json?page=2>; rel=\"next\"")
			w.Header().Set("Content-Type", "application/json")
			_, _ = io.WriteString(w, `[{"id":1,"name":"One"}]`)
		case r.URL.Path == "/12345/projects.json":
			w.Header().Set("Content-Type", "application/json")
			_, _ = io.WriteString(w, `[{"id":2,"name":"Two"}]`)
		case r.URL.Path == "/12345/todos/7":
			w.Header().Set("Content-Type", "application/json")
			_, _ = io.WriteString(w, `{"id":7,"content":"Ship it","type":"Todo"}`)
		case strings.HasPrefix(r.URL.Path, "/12345/blobs/"):
			w.Header().Set("Location", "https://"+hcStorageHost+"/bucket/signed.png?sig=1")
			w.WriteHeader(http.StatusFound)
		default:
			http.NotFound(w, r)
		}
	})
	storage := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "image/png")
		_, _ = io.WriteString(w, "png-bytes")
	})
	rec := newRewritingRecorder(t, map[string]*httptest.Server{hcAPIHost: api.Server, hcStorageHost: storage.Server})

	client := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"},
		WithHTTPClient(&http.Client{Transport: rec}), WithMaxRetries(1))
	ac := client.ForAccount("12345")
	ctx := context.Background()

	projects, err := ac.Projects().List(ctx, nil)
	if err != nil {
		t.Fatalf("Projects.List: %v", err)
	}
	if len(projects.Projects) != 2 {
		t.Fatalf("Projects.List: %d projects, want 2 across both pages", len(projects.Projects))
	}

	page, err := ac.Projects().ListPage(ctx, nil, "")
	if err != nil {
		t.Fatalf("Projects.ListPage: %v", err)
	}
	if _, err := ac.Projects().ListPage(ctx, nil, page.Next); err != nil {
		t.Fatalf("Projects.ListPage(next): %v", err)
	}

	if _, err := ac.Todos().Update(ctx, 7, &UpdateTodoRequest{Content: "Shipped"}); err != nil {
		t.Fatalf("Todos.Update: %v", err)
	}

	if _, err := ac.GetAll(ctx, "/projects.json"); err != nil {
		t.Fatalf("GetAll: %v", err)
	}

	dl, err := ac.DownloadURL(ctx, "https://storage.3.basecamp.com/12345/blobs/abc/download/photo.png")
	if err != nil {
		t.Fatalf("DownloadURL: %v", err)
	}
	body, _ := io.ReadAll(dl.Body)
	_ = dl.Body.Close()
	if string(body) != "png-bytes" {
		t.Fatalf("DownloadURL body = %q", body)
	}

	got := rec.requests()
	want := []string{
		"GET https://" + hcAPIHost + "/12345/projects.json",
		"GET https://" + hcAPIHost + "/12345/projects.json?page=2",
		"GET https://" + hcAPIHost + "/12345/projects.json",
		"GET https://" + hcAPIHost + "/12345/projects.json?page=2",
		"GET https://" + hcAPIHost + "/12345/todos/7",
		"PUT https://" + hcAPIHost + "/12345/todos/7",
		"GET https://" + hcAPIHost + "/12345/projects.json",
		"GET https://" + hcAPIHost + "/12345/projects.json?page=2",
		"GET https://" + hcAPIHost + "/12345/blobs/abc/download/photo.png",
		"GET https://" + hcStorageHost + "/bucket/signed.png?sig=1",
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("caller's transport carried:\n  %s\nwant:\n  %s", strings.Join(got, "\n  "), strings.Join(want, "\n  "))
	}
	if n := api.count() + storage.count(); n != len(got) {
		t.Fatalf("servers received %d requests, the caller's transport carried %d", n, len(got))
	}
}

// TestWithHTTPClient_TimeoutHonoured pins that the caller's client's Timeout
// bounds an API request, and that WithTimeout, in either order, takes its
// place.
func TestWithHTTPClient_TimeoutHonoured(t *testing.T) {
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		select {
		case <-time.After(300 * time.Millisecond):
		case <-r.Context().Done():
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"id":1,"name":"One"}`)
	})
	newRec := func() *rewritingRecorder {
		return newRewritingRecorder(t, map[string]*httptest.Server{hcAPIHost: api.Server})
	}

	t.Run("caller's Timeout bounds the request", func(t *testing.T) {
		client := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"},
			WithHTTPClient(&http.Client{Transport: newRec(), Timeout: 50 * time.Millisecond}), WithMaxRetries(1))
		start := time.Now()
		_, err := client.ForAccount("12345").Projects().Get(context.Background(), 1)
		if err == nil {
			t.Fatal("request outlived the caller's 50ms Timeout")
		}
		if elapsed := time.Since(start); elapsed > 250*time.Millisecond {
			t.Fatalf("request took %v under a 50ms Timeout", elapsed)
		}
	})

	for name, opts := range map[string][]ClientOption{
		"WithTimeout after":  {WithHTTPClient(&http.Client{Transport: newRec(), Timeout: 50 * time.Millisecond}), WithTimeout(5 * time.Second)},
		"WithTimeout before": {WithTimeout(5 * time.Second), WithHTTPClient(&http.Client{Transport: newRec(), Timeout: 50 * time.Millisecond})},
	} {
		t.Run(name+" takes precedence", func(t *testing.T) {
			client := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"}, append(opts, WithMaxRetries(1))...)
			if _, err := client.ForAccount("12345").Projects().Get(context.Background(), 1); err != nil {
				t.Fatalf("WithTimeout(5s) should win over the client's 50ms: %v", err)
			}
		})
	}

	t.Run("zero Timeout keeps the SDK default", func(t *testing.T) {
		client := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"}, WithHTTPClient(&http.Client{Transport: newRec()}))
		if got := client.httpClient.Timeout; got != DefaultTimeout {
			t.Fatalf("Timeout = %v, want the default %v", got, DefaultTimeout)
		}
	})
}

// TestWithHTTPClient_JarAndTransportPrecedence pins the caller's cookie jar on
// API requests, and that WithTransport takes the place of the client's
// Transport.
func TestWithHTTPClient_JarAndTransportPrecedence(t *testing.T) {
	var sawCookie bool
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		if c, err := r.Cookie("session"); err == nil && c.Value == "abc" {
			sawCookie = true
		}
		http.SetCookie(w, &http.Cookie{Name: "session", Value: "abc", Path: "/"})
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"id":1,"name":"One"}`)
	})

	t.Run("Jar", func(t *testing.T) {
		jar, _ := cookiejar.New(nil)
		rec := newRewritingRecorder(t, map[string]*httptest.Server{hcAPIHost: api.Server})
		ac := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"},
			WithHTTPClient(&http.Client{Transport: rec, Jar: jar}), WithMaxRetries(1)).ForAccount("12345")
		for range 2 {
			if _, err := ac.Projects().Get(context.Background(), 1); err != nil {
				t.Fatal(err)
			}
		}
		if !sawCookie {
			t.Fatal("the second request did not carry the cookie the caller's Jar stored")
		}
	})

	t.Run("WithTransport wins", func(t *testing.T) {
		fromClient := newRewritingRecorder(t, map[string]*httptest.Server{hcAPIHost: api.Server})
		fromOption := newRewritingRecorder(t, map[string]*httptest.Server{hcAPIHost: api.Server})
		ac := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"},
			WithTransport(fromOption), WithHTTPClient(&http.Client{Transport: fromClient}), WithMaxRetries(1)).ForAccount("12345")
		if _, err := ac.Projects().Get(context.Background(), 1); err != nil {
			t.Fatal(err)
		}
		if len(fromClient.requests()) != 0 || len(fromOption.requests()) != 1 {
			t.Fatalf("client transport carried %d, WithTransport carried %d; want 0 and 1",
				len(fromClient.requests()), len(fromOption.requests()))
		}
	})
}

// TestWithHTTPClient_LayersComposeOverCallerTransport pins the layering
// WithTransport has: hooks (the logging layer) outermost, then a
// TransportWrapper, then the caller's transport.
func TestWithHTTPClient_LayersComposeOverCallerTransport(t *testing.T) {
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"id":1,"name":"One"}`)
	})
	rec := newRewritingRecorder(t, map[string]*httptest.Server{hcAPIHost: api.Server})
	w := &countingWrapper{}
	client := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"},
		WithHTTPClient(&http.Client{Transport: rec}), WithTransportWrapper(w), WithMaxRetries(1))
	if _, err := client.ForAccount("12345").Projects().Get(context.Background(), 1); err != nil {
		t.Fatal(err)
	}
	if w.inner != http.RoundTripper(rec) {
		t.Fatalf("the wrapper wrapped %T, want the caller's transport", w.inner)
	}
	if w.n != 1 || len(rec.requests()) != 1 {
		t.Fatalf("wrapper saw %d, caller's transport saw %d; want 1 each", w.n, len(rec.requests()))
	}
	if lt, ok := client.httpClient.Transport.(*loggingTransport); !ok || lt.inner == nil {
		t.Fatalf("outermost transport is %T, want *loggingTransport", client.httpClient.Transport)
	}
}

type countingWrapper struct {
	inner http.RoundTripper
	n     int
}

func (w *countingWrapper) WrapTransport(inner http.RoundTripper) http.RoundTripper {
	w.inner = inner
	return roundTripFunc(func(req *http.Request) (*http.Response, error) {
		w.n++
		return inner.RoundTrip(req)
	})
}

// TestWithHTTPClient_CheckRedirectRunsBeforeSDKPolicy pins that the caller's
// CheckRedirect is consulted on each hop but cannot undo the SDK's policy: a
// hook that puts Authorization back on a cross-origin hop still sends none.
func TestWithHTTPClient_CheckRedirectRunsBeforeSDKPolicy(t *testing.T) {
	var foreignAuth, foreignCookie string
	foreign := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		foreignAuth = r.Header.Get("Authorization")
		foreignCookie = r.Header.Get("Cookie")
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"id":1,"name":"One"}`)
	})
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Location", "https://"+hcForeignHost+"/elsewhere.json")
		w.WriteHeader(http.StatusFound)
	})
	servers := map[string]*httptest.Server{hcAPIHost: api.Server, hcForeignHost: foreign.Server}

	t.Run("hook cannot restore a stripped credential", func(t *testing.T) {
		var calls int
		hook := func(req *http.Request, via []*http.Request) error {
			calls++
			req.Header.Set("Authorization", via[0].Header.Get("Authorization"))
			req.Header.Set("Cookie", "smuggled=1")
			return nil
		}
		client := NewClient(hcConfig(), &StaticTokenProvider{Token: "secret"},
			WithHTTPClient(&http.Client{Transport: newRewritingRecorder(t, servers), CheckRedirect: hook}), WithMaxRetries(1))
		if _, err := client.ForAccount("12345").Projects().Get(context.Background(), 1); err != nil {
			t.Fatal(err)
		}
		if calls != 1 {
			t.Fatalf("caller's CheckRedirect ran %d times, want 1", calls)
		}
		if foreignAuth != "" || foreignCookie != "" {
			t.Fatalf("cross-origin hop carried Authorization %q, Cookie %q", foreignAuth, foreignCookie)
		}
	})

	t.Run("hook can refuse a hop", func(t *testing.T) {
		before := foreign.count()
		refuse := func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }
		client := NewClient(hcConfig(), &StaticTokenProvider{Token: "secret"},
			WithHTTPClient(&http.Client{Transport: newRewritingRecorder(t, servers), CheckRedirect: refuse}), WithMaxRetries(1))
		_, err := client.ForAccount("12345").Projects().Get(context.Background(), 1)
		var apiErr *Error
		if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusFound {
			t.Fatalf("err = %v, want the 302 surfaced", err)
		}
		if foreign.count() != before {
			t.Fatal("the refused hop was followed")
		}
	})
}

// TestWithHTTPClient_JarStaysOnTheOrigin pins that the caller's jar never
// sends a cookie on a cross-origin hop, even to another port of the same host,
// which a jar's domain scoping alone would allow, and still sends it on a
// same-origin hop. It holds whatever the caller's transport puts in a
// response's Request: a rewritten copy (the recorder's loopback request) or
// nil.
func TestWithHTTPClient_JarStaysOnTheOrigin(t *testing.T) {
	for _, mode := range []string{"rewritten", "nil"} {
		t.Run("response Request "+mode, func(t *testing.T) {
			var mu sync.Mutex
			cookieAt := map[string]string{}
			record := func(r *http.Request, where string) {
				mu.Lock()
				defer mu.Unlock()
				cookieAt[where] = r.Header.Get("Cookie")
			}
			otherPort := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
				record(r, "other-port")
				w.Header().Set("Content-Type", "application/json")
				_, _ = io.WriteString(w, `{"id":1,"name":"One"}`)
			})
			api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
				switch r.URL.Path {
				case "/12345/projects/1.json":
					w.Header().Set("Location", "https://"+hcAPIHost+":8443/elsewhere.json")
					w.WriteHeader(http.StatusFound)
				case "/12345/projects/2.json":
					w.Header().Set("Location", "/12345/moved/2.json")
					w.WriteHeader(http.StatusFound)
				case "/12345/moved/2.json":
					record(r, "same-origin hop")
					w.Header().Set("Content-Type", "application/json")
					_, _ = io.WriteString(w, `{"id":2,"name":"Two"}`)
				default:
					http.SetCookie(w, &http.Cookie{Name: "session", Value: "abc", Path: "/"})
					w.Header().Set("Content-Type", "application/json")
					_, _ = io.WriteString(w, `[]`)
				}
			})
			rec := newRewritingRecorder(t, map[string]*httptest.Server{hcAPIHost: api.Server})
			transport := roundTripFunc(func(req *http.Request) (*http.Response, error) {
				var resp *http.Response
				var err error
				if req.URL.Port() == "8443" {
					out := req.Clone(req.Context())
					u, _ := url.Parse(otherPort.URL)
					out.URL.Scheme, out.URL.Host, out.Host = u.Scheme, u.Host, ""
					resp, err = http.DefaultTransport.RoundTrip(out)
				} else {
					resp, err = rec.RoundTrip(req)
				}
				if err == nil && mode == "nil" {
					resp.Request = nil
				}
				return resp, err
			})
			jar, _ := cookiejar.New(nil)
			ac := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"},
				WithHTTPClient(&http.Client{Transport: transport, Jar: jar}), WithMaxRetries(1)).ForAccount("12345")
			ctx := context.Background()
			if _, err := ac.GetAll(ctx, "/projects.json"); err != nil {
				t.Fatal(err)
			}
			if len(jar.Cookies(&url.URL{Scheme: "https", Host: hcAPIHost + ":8443", Path: "/"})) == 0 {
				t.Fatal("setup: the jar holds no cookie a same-host, other-port URL would get")
			}
			if _, err := ac.Get(ctx, "/projects/1.json"); err != nil {
				t.Fatal(err)
			}
			if _, err := ac.Get(ctx, "/projects/2.json"); err != nil {
				t.Fatal(err)
			}
			mu.Lock()
			defer mu.Unlock()
			if got, ok := cookieAt["other-port"]; !ok || got != "" {
				t.Fatalf("cross-origin hop: reached %v, Cookie %q; want reached with no Cookie", ok, got)
			}
			if got := cookieAt["same-origin hop"]; got != "session=abc" {
				t.Fatalf("same-origin hop carried Cookie %q, want the jar's session=abc", got)
			}
		})
	}
}

// TestWithHTTPClient_ExplicitNilTransportWins pins that WithTransport(nil),
// in either order, selects the SDK default over the client's Transport.
func TestWithHTTPClient_ExplicitNilTransportWins(t *testing.T) {
	custom := roundTripFunc(func(*http.Request) (*http.Response, error) { return nil, errors.New("unused") })
	for name, opts := range map[string][]ClientOption{
		"after":  {WithHTTPClient(&http.Client{Transport: custom}), WithTransport(nil)},
		"before": {WithTransport(nil), WithHTTPClient(&http.Client{Transport: custom})},
	} {
		t.Run(name, func(t *testing.T) {
			c := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"}, opts...)
			if _, ok := c.baseTransport.(*http.Transport); !ok {
				t.Fatalf("base transport is %T, want the SDK default *http.Transport", c.baseTransport)
			}
		})
	}
}

// TestWithHTTPClient_LeavesCallerClientUntouched pins that NewClient reads
// the caller's client and never writes to it.
func TestWithHTTPClient_LeavesCallerClientUntouched(t *testing.T) {
	jar, _ := cookiejar.New(nil)
	rt := roundTripFunc(func(*http.Request) (*http.Response, error) { return nil, errors.New("unused") })
	hook := func(*http.Request, []*http.Request) error { return nil }
	caller := &http.Client{Transport: rt, Timeout: time.Minute, Jar: jar, CheckRedirect: hook}
	before := *caller

	_ = NewClient(hcConfig(), &StaticTokenProvider{Token: "t"}, WithHTTPClient(caller), WithTimeout(time.Second))

	if reflect.ValueOf(caller.Transport).Pointer() != reflect.ValueOf(before.Transport).Pointer() ||
		caller.Timeout != before.Timeout || caller.Jar != before.Jar ||
		reflect.ValueOf(caller.CheckRedirect).Pointer() != reflect.ValueOf(before.CheckRedirect).Pointer() {
		t.Fatal("NewClient modified the caller's *http.Client")
	}
}
