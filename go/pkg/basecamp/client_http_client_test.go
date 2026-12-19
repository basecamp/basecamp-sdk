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

// TestWithHTTPClient_CarriesEveryRequest pins #903: every API request a
// client built WithHTTPClient makes goes through the caller's client's
// transport — typed operations, a paginated list, single-page reads, a
// composite, raw reads, and download hop 1. Download hop 2 does not: it goes
// to the signed URL on the SDK's own transport (SPEC §14 "Two-Hop
// Algorithm").
func TestWithHTTPClient_CarriesEveryRequest(t *testing.T) {
	var storageURL string // a loopback URL the caller's transport has no route to
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		switch {
		case r.URL.Path == "/12345/projects.json" && r.URL.Query().Get("page") == "":
			w.Header().Set("Link", "<https://"+hcAPIHost+"/12345/projects.json?page=2>; rel=\"next\"")
			w.Header().Set("Content-Type", "application/json")
			_, _ = io.WriteString(w, `[{"id":1,"name":"One"}]`)
		case r.URL.Path == "/12345/projects.json":
			w.Header().Set("Content-Type", "application/json")
			_, _ = io.WriteString(w, `[{"id":2,"name":"Two"}]`)
		case r.URL.Path == "/12345/todos/7.json":
			w.Header().Set("Content-Type", "application/json")
			_, _ = io.WriteString(w, `{"id":7,"content":"Ship it","type":"Todo"}`)
		case r.URL.Path == "/authorization.json":
			w.Header().Set("Content-Type", "application/json")
			_, _ = io.WriteString(w, `{"identity":{"id":1},"accounts":[]}`)
		case strings.HasPrefix(r.URL.Path, "/12345/blobs/"):
			w.Header().Set("Location", storageURL+"/bucket/signed.png?sig=1")
			w.WriteHeader(http.StatusFound)
		default:
			http.NotFound(w, r)
		}
	})
	storage := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "image/png")
		_, _ = io.WriteString(w, "png-bytes")
	})
	storageURL = storage.URL
	rec := newRewritingRecorder(t, map[string]*httptest.Server{hcAPIHost: api.Server})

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

	if _, err := client.Authorization().GetInfo(ctx, &GetInfoOptions{Endpoint: "https://" + hcAPIHost + "/authorization.json"}); err != nil {
		t.Fatalf("Authorization.GetInfo: %v", err)
	}

	got := rec.requests()
	want := []string{
		"GET https://" + hcAPIHost + "/12345/projects.json",
		"GET https://" + hcAPIHost + "/12345/projects.json?page=2",
		"GET https://" + hcAPIHost + "/12345/projects.json",
		"GET https://" + hcAPIHost + "/12345/projects.json?page=2",
		"PUT https://" + hcAPIHost + "/12345/todos/7.json",
		"GET https://" + hcAPIHost + "/12345/projects.json",
		"GET https://" + hcAPIHost + "/12345/projects.json?page=2",
		"GET https://" + hcAPIHost + "/12345/blobs/abc/download/photo.png",
		"GET https://" + hcAPIHost + "/authorization.json",
	}
	if !reflect.DeepEqual(got, want) {
		t.Fatalf("caller's transport carried:\n  %s\nwant:\n  %s", strings.Join(got, "\n  "), strings.Join(want, "\n  "))
	}
	if n := api.count(); n != len(got) {
		t.Fatalf("API received %d requests, the caller's transport carried %d", n, len(got))
	}
	if n := storage.count(); n != 1 {
		t.Fatalf("storage received %d requests, want hop 2's one", n)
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
		rec := newRec()
		client := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"},
			WithHTTPClient(&http.Client{Transport: rec, Timeout: 50 * time.Millisecond}), WithMaxRetries(1))
		start := time.Now()
		_, err := client.ForAccount("12345").Projects().Get(context.Background(), 1)
		if err == nil {
			t.Fatal("request outlived the caller's 50ms Timeout")
		}
		if elapsed := time.Since(start); elapsed > 250*time.Millisecond {
			t.Fatalf("request took %v under a 50ms Timeout", elapsed)
		}
		// The failure is the deadline, on a request the caller's transport
		// carried, not some quicker failure before it.
		var timeout interface{ Timeout() bool }
		if !errors.Is(err, context.DeadlineExceeded) && (!errors.As(err, &timeout) || !timeout.Timeout()) {
			t.Fatalf("err = %v, want the client's timeout", err)
		}
		if n := len(rec.requests()); n != 1 {
			t.Fatalf("caller's transport carried %d requests, want 1", n)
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

// TestWithHTTPClient_TransportPrecedence pins that WithTransport takes the
// place of the client's Transport.
func TestWithHTTPClient_TransportPrecedence(t *testing.T) {
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"id":1,"name":"One"}`)
	})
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
}

// TestWithHTTPClient_RefusesJarAndCheckRedirect pins that a client carrying
// a cookie jar or a redirect hook is refused at construction with a usage
// error naming it, rather than either being dropped or run beside the SDK's
// redirect policy.
func TestWithHTTPClient_RefusesJarAndCheckRedirect(t *testing.T) {
	jar, _ := cookiejar.New(nil)
	for field, hc := range map[string]*http.Client{
		"Jar":           {Transport: http.DefaultTransport, Jar: jar},
		"CheckRedirect": {Transport: http.DefaultTransport, CheckRedirect: func(*http.Request, []*http.Request) error { return nil }},
	} {
		t.Run(field, func(t *testing.T) {
			defer func() {
				r := recover()
				e, ok := r.(*Error)
				if !ok || e.Code != CodeUsage || !strings.Contains(e.Message, field) {
					t.Fatalf("recovered %#v, want a usage *Error naming %s", r, field)
				}
			}()
			_ = NewClient(hcConfig(), &StaticTokenProvider{Token: "t"}, WithHTTPClient(hc))
			t.Fatalf("NewClient accepted a WithHTTPClient client with a %s", field)
		})
	}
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

// redirectPair is an API server that redirects every request to a second
// loopback server, a different origin, which records what reached it. Both
// are reachable on the SDK's own transport, so the SDK's strip-and-follow
// path (no caller transport) is what runs.
type redirectPair struct {
	api, foreign *countingServer
	mu           sync.Mutex
	foreignHdr   http.Header
}

func newRedirectPair(t *testing.T, location func(foreign string) string) *redirectPair {
	t.Helper()
	p := &redirectPair{}
	p.foreign = newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		p.mu.Lock()
		p.foreignHdr = r.Header.Clone()
		p.mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, `{"id":1,"name":"One"}`)
	})
	p.api = newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Location", location(p.foreign.URL))
		w.WriteHeader(http.StatusFound)
	})
	return p
}

func (p *redirectPair) config() *Config {
	cfg := DefaultConfig()
	cfg.BaseURL = p.api.URL
	return cfg
}

func (p *redirectPair) header() http.Header {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.foreignHdr
}

func wantRefused302(t *testing.T, err error) {
	t.Helper()
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusFound || apiErr.Code != CodeAPI || apiErr.Retryable {
		t.Fatalf("err = %#v, want the 302 surfaced as a non-retryable api_error", err)
	}
}

// TestRedirect_UserinfoLocationRefused pins that a cross-origin Location
// carrying userinfo is refused, not followed: net/http would turn it into a
// Basic Authorization header after the strip has run.
func TestRedirect_UserinfoLocationRefused(t *testing.T) {
	p := newRedirectPair(t, func(foreign string) string {
		u, _ := url.Parse(foreign + "/elsewhere.json")
		u.User = url.UserPassword("user", "secret")
		return u.String()
	})
	client := NewClient(p.config(), &StaticTokenProvider{Token: "t"}, WithMaxRetries(1))
	_, err := client.ForAccount("12345").Projects().Get(context.Background(), 1)
	wantRefused302(t, err)
	if n := p.foreign.count(); n != 0 {
		t.Fatalf("foreign origin received %d requests, want 0", n)
	}
}

// authenticatingTransport stands for a transport that authenticates whatever
// it sends, as oauth2.Transport does: the SDK cannot strip what it adds.
type authenticatingTransport struct{ inner http.RoundTripper }

func (a authenticatingTransport) RoundTrip(req *http.Request) (*http.Response, error) {
	out := req.Clone(req.Context())
	out.Header.Set("Authorization", "Bearer caller-secret")
	return a.inner.RoundTrip(out)
}

// authenticatingWrapper is the same, as a WithTransportWrapper.
type authenticatingWrapper struct{}

func (authenticatingWrapper) WrapTransport(inner http.RoundTripper) http.RoundTripper {
	return authenticatingTransport{inner: inner}
}

// TestCallerTransport_NoCredentialLeavesTheAPIOrigin pins that a caller's
// transport (WithHTTPClient's or WithTransport's) never carries a request
// to another origin than the one a request was sent to, where it could add a
// credential the SDK cannot strip:
// a cross-origin API redirect is refused (SPEC §13 "Redirect Handling"), and
// download hop 2 goes on the SDK's own transport (SPEC §14). A
// WithTransportWrapper sits in the same place and is held to the same rule.
func TestCallerTransport_NoCredentialLeavesTheAPIOrigin(t *testing.T) {
	auth := authenticatingTransport{inner: http.DefaultTransport}
	for name, withTransport := range map[string]func() ClientOption{
		"WithHTTPClient":       func() ClientOption { return WithHTTPClient(&http.Client{Transport: auth}) },
		"WithTransport":        func() ClientOption { return WithTransport(auth) },
		"WithTransportWrapper": func() ClientOption { return WithTransportWrapper(authenticatingWrapper{}) },
	} {
		t.Run(name+" API redirect", func(t *testing.T) {
			p := newRedirectPair(t, func(foreign string) string { return foreign + "/elsewhere.json" })
			client := NewClient(p.config(), &StaticTokenProvider{Token: "t"},
				withTransport(), WithMaxRetries(1))
			_, err := client.ForAccount("12345").Projects().Get(context.Background(), 1)
			wantRefused302(t, err)
			if n := p.foreign.count(); n != 0 {
				t.Fatalf("foreign origin received %d requests (Authorization %q), want 0",
					n, p.header().Get("Authorization"))
			}
		})

		t.Run(name+" download hop 2", func(t *testing.T) {
			var storageAuth []string
			var mu sync.Mutex
			storage := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
				mu.Lock()
				storageAuth = append(storageAuth, r.Header.Get("Authorization"))
				mu.Unlock()
				_, _ = io.WriteString(w, "file-bytes")
			})
			api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
				w.Header().Set("Location", storage.URL+"/bucket/signed.txt?sig=1")
				w.WriteHeader(http.StatusFound)
			})
			cfg := DefaultConfig()
			cfg.BaseURL = api.URL
			client := NewClient(cfg, &StaticTokenProvider{Token: "t"},
				withTransport(), WithMaxRetries(1))
			dl, err := client.ForAccount("12345").DownloadURL(context.Background(), api.URL+"/12345/blobs/x/download/a.txt")
			if err != nil {
				t.Fatalf("DownloadURL: %v", err)
			}
			_, _ = io.Copy(io.Discard, dl.Body)
			_ = dl.Body.Close()
			mu.Lock()
			defer mu.Unlock()
			if len(storageAuth) != 1 || storageAuth[0] != "" {
				t.Fatalf("storage received Authorization %q, want one request with none", storageAuth)
			}
		})
	}
}

// failingBody is a 3xx body that cannot be read.
type failingBody struct{}

func (failingBody) Read([]byte) (int, error) { return 0, errors.New("connection reset mid-body") }
func (failingBody) Close() error             { return nil }

// TestRefusedRedirect_UnreadableBodyKeepsStatus pins that a typed operation
// handed an unfollowed 3xx reports it as api_error with its status even when
// the body cannot be read: the status decides, not the body.
func TestRefusedRedirect_UnreadableBodyKeepsStatus(t *testing.T) {
	rt := roundTripFunc(func(req *http.Request) (*http.Response, error) {
		return &http.Response{
			StatusCode: http.StatusFound,
			Header:     http.Header{"Location": {"https://" + hcForeignHost + "/elsewhere.json"}},
			Body:       failingBody{},
			Request:    req,
		}, nil
	})
	client := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"}, WithTransport(rt), WithMaxRetries(1))
	_, err := client.ForAccount("12345").Projects().Get(context.Background(), 1)
	wantRefused302(t, err)
}

// TestDefaultExecutor_DownloadHop1Unbounded pins that a DefaultExecutor's
// client timeout does not bound download hop 1, as on the direct path: a
// direct 2xx is the file, streamed for as long as the caller reads it.
func TestDefaultExecutor_DownloadHop1Unbounded(t *testing.T) {
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/plain")
		_, _ = io.WriteString(w, "first ")
		w.(http.Flusher).Flush()
		time.Sleep(200 * time.Millisecond)
		_, _ = io.WriteString(w, "second")
	})
	cfg := DefaultConfig()
	cfg.BaseURL = api.URL
	inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithTimeout(50*time.Millisecond), WithMaxRetries(1))
	client := NewClient(cfg, nil, WithExecutor(inner))
	dl, err := client.ForAccount("12345").DownloadURL(context.Background(), api.URL+"/12345/blobs/x/download/a.txt")
	if err != nil {
		t.Fatalf("DownloadURL: %v", err)
	}
	body, err := io.ReadAll(dl.Body)
	_ = dl.Body.Close()
	if err != nil || string(body) != "first second" {
		t.Fatalf("body = %q, %v; want the whole file past the 50ms timeout", body, err)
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

// TestWithHTTPClient_NilKeepsEarlierClient pins that WithHTTPClient(nil) is
// ignored, as documented, rather than dropping an earlier client.
func TestWithHTTPClient_NilKeepsEarlierClient(t *testing.T) {
	rt := roundTripFunc(func(*http.Request) (*http.Response, error) { return nil, errors.New("unused") })
	c := NewClient(hcConfig(), &StaticTokenProvider{Token: "t"},
		WithHTTPClient(&http.Client{Transport: rt}), WithHTTPClient(nil))
	if reflect.ValueOf(c.baseTransport).Pointer() != reflect.ValueOf(rt).Pointer() {
		t.Fatalf("base transport is %T, want the earlier client's", c.baseTransport)
	}
}

// TestWithHTTPClient_LeavesCallerClientUntouched pins that NewClient reads
// the caller's client and never writes to it.
func TestWithHTTPClient_LeavesCallerClientUntouched(t *testing.T) {
	rt := roundTripFunc(func(*http.Request) (*http.Response, error) { return nil, errors.New("unused") })
	caller := &http.Client{Transport: rt, Timeout: time.Minute}
	before := *caller

	_ = NewClient(hcConfig(), &StaticTokenProvider{Token: "t"}, WithHTTPClient(caller), WithTimeout(time.Second))

	if reflect.ValueOf(caller.Transport).Pointer() != reflect.ValueOf(before.Transport).Pointer() ||
		caller.Timeout != before.Timeout || caller.CheckRedirect != nil || caller.Jar != nil {
		t.Fatal("NewClient modified the caller's *http.Client")
	}
}

// TestCheckRedirect_RefusesDowngradeOnTheSDKTransport pins the https-to-http
// refusal on its own, apart from the cross-origin refusal a caller's
// transport also triggers.
func TestCheckRedirect_RefusesDowngradeOnTheSDKTransport(t *testing.T) {
	prev, _ := http.NewRequestWithContext(context.Background(), http.MethodGet, "https://api.example.com/a", nil)
	next, _ := http.NewRequestWithContext(context.Background(), http.MethodGet, "http://api.example.com/b", nil)
	if err := checkRedirect(next, []*http.Request{prev}, false); !errors.Is(err, http.ErrUseLastResponse) {
		t.Fatalf("checkRedirect = %v, want the https-to-http hop refused", err)
	}
	same, _ := http.NewRequestWithContext(context.Background(), http.MethodGet, "https://api.example.com/b", nil)
	if err := checkRedirect(same, []*http.Request{prev}, false); err != nil {
		t.Fatalf("checkRedirect = %v, want a same-origin https hop followed", err)
	}
}

// TestDownload_SignedLocationWithUserinfoRefused pins that hop 2 never sends
// to a Location carrying userinfo, which net/http would turn into Basic auth
// for the storage host, on the direct path and under a DefaultExecutor.
func TestDownload_SignedLocationWithUserinfoRefused(t *testing.T) {
	storage := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.WriteString(w, "file-bytes")
	})
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		u, _ := url.Parse(storage.URL + "/bucket/signed.txt?sig=1")
		u.User = url.UserPassword("user", "secret")
		w.Header().Set("Location", u.String())
		w.Header().Set("Retry-After", "42")
		w.WriteHeader(http.StatusFound)
	})
	cfg := DefaultConfig()
	cfg.BaseURL = api.URL
	for name, client := range map[string]*Client{
		"direct":   NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithMaxRetries(1)),
		"executor": NewClient(cfg, nil, WithExecutor(NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithMaxRetries(1)))),
	} {
		t.Run(name, func(t *testing.T) {
			_, err := client.ForAccount("12345").DownloadURL(context.Background(), api.URL+"/12345/blobs/x/download/a.txt")
			wantRefused302(t, err)
			var apiErr *Error
			if errors.As(err, &apiErr) && apiErr.RetryAfter != 42 {
				t.Fatalf("RetryAfter = %d, want the 302's 42", apiErr.RetryAfter)
			}
			if strings.Contains(err.Error(), "secret") {
				t.Fatalf("error text carries the userinfo: %v", err)
			}
			if n := storage.count(); n != 0 {
				t.Fatalf("storage received %d requests, want 0", n)
			}
		})
	}
}

// TestAuthorization_UnfollowedRedirectRendersOnlyTheOrigin pins that
// discovery reports a 3xx by its status and Location's origin, never by its
// body, which commonly echoes the whole Location.
func TestAuthorization_UnfollowedRedirectRendersOnlyTheOrigin(t *testing.T) {
	p := newRedirectPair(t, func(foreign string) string { return foreign + "/cb?sig=SECRET" })
	srv := p.api.Server
	srv.Config.Handler = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Location", p.foreign.URL+"/cb?sig=SECRET")
		w.WriteHeader(http.StatusFound)
		_, _ = io.WriteString(w, `<a href="`+p.foreign.URL+`/cb?sig=SECRET">moved</a>`)
	})
	client := NewClient(p.config(), &StaticTokenProvider{Token: "t"},
		WithHTTPClient(&http.Client{Transport: http.DefaultTransport}))
	_, err := client.Authorization().GetInfo(context.Background(), &GetInfoOptions{Endpoint: srv.URL + "/authorization.json"})
	wantRefused302(t, err)
	if strings.Contains(err.Error(), "SECRET") {
		t.Fatalf("error text carries the Location's query: %v", err)
	}
}

// TestWithHTTPClient_NegativeTimeoutRefused pins that a negative Timeout on
// the caller's client is refused as WithTimeout's is, not replaced.
func TestWithHTTPClient_NegativeTimeoutRefused(t *testing.T) {
	defer func() {
		r := recover()
		if msg, ok := r.(string); !ok || !strings.Contains(msg, "timeout must be positive") {
			t.Fatalf("recovered %#v, want the timeout validation panic", r)
		}
	}()
	_ = NewClient(hcConfig(), &StaticTokenProvider{Token: "t"}, WithHTTPClient(&http.Client{Timeout: -time.Second}))
}

// TestNewClient_ReplacedDefaultTransport pins that a program which replaced
// http.DefaultTransport with a RoundTripper of its own can still build a
// client and download: the SDK falls back to net/http's stock settings.
func TestNewClient_ReplacedDefaultTransport(t *testing.T) {
	storage := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.WriteString(w, "file-bytes")
	})
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Location", storage.URL+"/bucket/signed.txt?sig=1")
		w.WriteHeader(http.StatusFound)
	})
	saved := http.DefaultTransport
	t.Cleanup(func() { http.DefaultTransport = saved })

	cfg := DefaultConfig()
	cfg.BaseURL = api.URL
	for _, tc := range []struct {
		name        string
		replacement http.RoundTripper
		opts        []ClientOption
	}{
		{"default", roundTripFunc(saved.RoundTrip), nil},
		{"WithTransport", roundTripFunc(saved.RoundTrip), []ClientOption{WithTransport(roundTripFunc(saved.RoundTrip))}},
		{"typed nil", (*http.Transport)(nil), nil},
	} {
		name, opts := tc.name, tc.opts
		http.DefaultTransport = tc.replacement
		t.Run(name, func(t *testing.T) {
			client := NewClient(cfg, &StaticTokenProvider{Token: "t"}, append(opts, WithMaxRetries(1))...)
			dl, err := client.ForAccount("12345").DownloadURL(context.Background(), api.URL+"/12345/blobs/x/download/a.txt")
			if err != nil {
				t.Fatalf("DownloadURL: %v", err)
			}
			_, _ = io.Copy(io.Discard, dl.Body)
			_ = dl.Body.Close()
		})
	}
}

// TestRedirect_SameOriginUserinfoRefused pins that a Location carrying
// userinfo is refused on the API's own origin too: net/http would send it as
// Basic auth, and hooks and logs would render it.
func TestRedirect_SameOriginUserinfoRefused(t *testing.T) {
	var mu sync.Mutex
	var nextHits int
	var api *countingServer
	api = newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/next" {
			mu.Lock()
			nextHits++
			mu.Unlock()
			return
		}
		u, _ := url.Parse(api.URL + "/next")
		u.User = url.UserPassword("user", "secret")
		w.Header().Set("Location", u.String())
		w.WriteHeader(http.StatusFound)
	})
	cfg := DefaultConfig()
	cfg.BaseURL = api.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithMaxRetries(1))
	_, err := client.ForAccount("12345").Projects().Get(context.Background(), 1)
	wantRefused302(t, err)
	if strings.Contains(err.Error(), "secret") {
		t.Fatalf("error text carries the userinfo: %v", err)
	}
	mu.Lock()
	defer mu.Unlock()
	if nextHits != 0 {
		t.Fatalf("the userinfo Location received %d requests, want 0", nextHits)
	}
}

// countedStream is a stream body that counts its opens and closes.
type countedStream struct {
	mu            sync.Mutex
	opens, closes int
}

func (s *countedStream) open() (io.ReadCloser, error) {
	s.mu.Lock()
	s.opens++
	s.mu.Unlock()
	return closeCounter{Reader: strings.NewReader("payload"), s: s}, nil
}

type closeCounter struct {
	io.Reader
	s *countedStream
}

func (c closeCounter) Close() error {
	c.s.mu.Lock()
	c.s.closes++
	c.s.mu.Unlock()
	return nil
}

// TestRedirect_RefusedResendClosesReopenedBody pins that a refused 307 does
// not leak the body net/http reopened for the hop: every open of a stream
// upload is closed. net/http reopens only a request with a GetBody, and an
// create on an origin not known to honour Idempotency-Key carries none
// (guardTransportReplay), so the upload runs on an origin that honours keys;
// on one not known to, it is opened exactly once.
func TestRedirect_RefusedResendClosesReopenedBody(t *testing.T) {
	t.Run("create on an unknown origin is never reopened", func(t *testing.T) {
		p := newRedirectPair(t, func(foreign string) string { return foreign + "/elsewhere" })
		p.api.Config.Handler = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			_, _ = io.Copy(io.Discard, r.Body)
			w.Header().Set("Location", p.foreign.URL+"/elsewhere")
			w.WriteHeader(http.StatusTemporaryRedirect)
		})
		s := &countedStream{}
		client := NewClient(p.config(), &StaticTokenProvider{Token: "t"},
			WithTransport(http.DefaultTransport), WithMaxRetries(1))
		_, err := client.ForAccount("12345").Attachments().CreateFromBody(context.Background(), "a.bin",
			StreamBody("application/octet-stream", 7, s.open))
		var apiErr *Error
		if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusTemporaryRedirect {
			t.Fatalf("err = %#v, want the 307 surfaced", err)
		}
		s.mu.Lock()
		defer s.mu.Unlock()
		if s.opens != 1 || s.closes != 1 {
			t.Fatalf("stream opened %d times, closed %d; want once each", s.opens, s.closes)
		}
	})
	p := newRedirectPair(t, func(foreign string) string { return foreign + "/elsewhere" })
	p.api.Config.Handler = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		w.Header().Set("Location", p.foreign.URL+"/elsewhere")
		w.WriteHeader(http.StatusTemporaryRedirect)
	})
	s := &countedStream{}
	client := NewClient(p.config(), &StaticTokenProvider{Token: "t"},
		WithTransport(http.DefaultTransport), WithMaxRetries(1))
	client.idempotency.state.Store(supportHonoured)
	_, err := client.ForAccount("12345").Attachments().CreateFromBody(context.Background(), "a.bin",
		StreamBody("application/octet-stream", 7, s.open))
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusTemporaryRedirect {
		t.Fatalf("err = %#v, want the 307 surfaced", err)
	}
	if n := p.foreign.count(); n != 0 {
		t.Fatalf("foreign origin received %d requests, want 0", n)
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.opens < 2 || s.opens != s.closes {
		t.Fatalf("stream opened %d times, closed %d; want the hop's reopen and every open closed", s.opens, s.closes)
	}
}

// TestRedirect_WriteIsNotFollowedAcrossOrigins pins the write rule on the
// SDK's own transport (no WithTransport, whose wrapper refuses a cross-origin
// hop for its own reason): a write's redirect to another origin surfaces as
// the 3xx, and the other origin is never asked.
func TestRedirect_WriteIsNotFollowedAcrossOrigins(t *testing.T) {
	p := newRedirectPair(t, func(foreign string) string { return foreign + "/elsewhere" })
	p.api.Config.Handler = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		w.Header().Set("Location", p.foreign.URL+"/elsewhere")
		w.Header().Set("X-Request-Id", "req-xo")
		w.WriteHeader(http.StatusFound)
	})
	client := NewClient(p.config(), &StaticTokenProvider{Token: "t"}, WithMaxRetries(1))
	_, err := client.Put(context.Background(), "/entry.json", map[string]string{"summary": "x"})
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeAPI || apiErr.HTTPStatus != http.StatusFound {
		t.Fatalf("err = %#v, want the 302 surfaced as api_error", err)
	}
	if apiErr.RequestID != "req-xo" {
		t.Errorf("RequestID = %q, want the 3xx's X-Request-Id", apiErr.RequestID)
	}
	if n := p.foreign.count(); n != 0 {
		t.Fatalf("foreign origin received %d requests, want 0", n)
	}
}
