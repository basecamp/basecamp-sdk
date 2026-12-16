package generated_test

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/cookiejar"
	"net/http/httptest"
	"net/url"
	"slices"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

const (
	testToken     = "sentinel-token"
	testAccountID = "1"
	accountPath   = "/" + testAccountID + "/account.json"
)

// recorder records the Authorization header of every request a test server
// serves, in arrival order.
type recorder struct {
	mu   sync.Mutex
	seen []string
}

func (r *recorder) record(req *http.Request) {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.seen = append(r.seen, req.Header.Get("Authorization"))
}

func (r *recorder) headers() []string {
	r.mu.Lock()
	defer r.mu.Unlock()
	return append([]string(nil), r.seen...)
}

func newServer(t *testing.T, rec *recorder, handler http.HandlerFunc) *httptest.Server {
	t.Helper()
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		rec.record(r)
		handler(w, r)
	}))
	t.Cleanup(server.Close)
	return server
}

func okJSON(w http.ResponseWriter, _ *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	_, _ = w.Write([]byte(`{"ok":true}`))
}

func redirectTo(target string) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == accountPath {
			http.Redirect(w, r, target, http.StatusFound)
			return
		}
		okJSON(w, r)
	}
}

// asLocalhost readdresses an httptest server (bound to 127.0.0.1) as
// "localhost", so a redirect to it crosses the hostname boundary that
// net/http's shouldCopyHeaderOnRedirect compares.
func asLocalhost(t *testing.T, server *httptest.Server) string {
	t.Helper()
	u, err := url.Parse(server.URL)
	if err != nil {
		t.Fatal(err)
	}
	return "http://localhost:" + u.Port()
}

func withAuth() generated.ClientOption {
	return generated.WithAuthTransport(&generated.StaticTokenProvider{Token: testToken}, "auth-transport-test")
}

// newClient builds a client from opts in the given order, so each test states
// where WithAuthTransport sits relative to the options it interacts with.
func newClient(t *testing.T, server string, opts ...generated.ClientOption) *generated.Client {
	t.Helper()
	client, err := generated.NewClient(server, opts...)
	if err != nil {
		t.Fatal(err)
	}
	return client
}

func getAccount(t *testing.T, client *generated.Client) {
	t.Helper()
	resp, err := client.GetAccount(context.Background(), testAccountID)
	if err != nil {
		t.Fatalf("GetAccount: %v", err)
	}
	resp.Body.Close()
}

func assertHeaders(t *testing.T, name string, rec *recorder, want ...string) {
	t.Helper()
	got := rec.headers()
	if !slices.Equal(got, want) {
		t.Errorf("%s saw Authorization %q, want %q", name, got, want)
	}
}

func TestAuthTransport_CrossOriginRedirectDropsAuthorization(t *testing.T) {
	var apiRec, foreignRec recorder
	foreign := newServer(t, &foreignRec, okJSON)
	api := newServer(t, &apiRec, redirectTo(asLocalhost(t, foreign)+"/steal"))

	getAccount(t, newClient(t, api.URL, withAuth()))

	assertHeaders(t, "api", &apiRec, "Bearer "+testToken)
	assertHeaders(t, "foreign host", &foreignRec, "")
}

// Same hostname, different port: net/http copies Authorization across this
// redirect on its own, so only a strict same-origin check keeps it off.
func TestAuthTransport_CrossPortRedirectDropsAuthorization(t *testing.T) {
	var apiRec, foreignRec recorder
	foreign := newServer(t, &foreignRec, okJSON)
	api := newServer(t, &apiRec, redirectTo(foreign.URL+"/steal"))

	getAccount(t, newClient(t, api.URL, withAuth()))

	assertHeaders(t, "api", &apiRec, "Bearer "+testToken)
	assertHeaders(t, "foreign port", &foreignRec, "")
}

func TestAuthTransport_SameOriginRedirectKeepsAuthorization(t *testing.T) {
	var apiRec recorder
	api := newServer(t, &apiRec, redirectTo("/moved"))

	getAccount(t, newClient(t, api.URL, withAuth()))

	assertHeaders(t, "api", &apiRec, "Bearer "+testToken, "Bearer "+testToken)
}

func TestAuthTransport_OriginTracksBaseURLSetAfterAuth(t *testing.T) {
	var apiRec recorder
	api := newServer(t, &apiRec, okJSON)

	getAccount(t, newClient(t, "http://stale.invalid", withAuth(), generated.WithBaseURL(api.URL)))

	assertHeaders(t, "api", &apiRec, "Bearer "+testToken)
}

func directGet(t *testing.T, transport *generated.AuthTransport, target string) {
	t.Helper()
	req, err := http.NewRequestWithContext(context.Background(), http.MethodGet, target, nil)
	if err != nil {
		t.Fatal(err)
	}
	resp, err := (&http.Client{Transport: transport}).Do(req)
	if err != nil {
		t.Fatal(err)
	}
	resp.Body.Close()
}

func TestAuthTransport_NilOriginAttachesNothing(t *testing.T) {
	var apiRec recorder
	api := newServer(t, &apiRec, okJSON)

	directGet(t, &generated.AuthTransport{
		TokenProvider: &generated.StaticTokenProvider{Token: testToken},
	}, api.URL+accountPath)

	assertHeaders(t, "api", &apiRec, "")
}

func TestAuthTransport_StaticOriginBoundsAttachment(t *testing.T) {
	var apiRec, otherRec recorder
	api := newServer(t, &apiRec, okJSON)
	other := newServer(t, &otherRec, okJSON)
	transport := &generated.AuthTransport{
		TokenProvider: &generated.StaticTokenProvider{Token: testToken},
		Origin:        generated.StaticOrigin(api.URL),
	}

	directGet(t, transport, api.URL+accountPath)
	directGet(t, transport, other.URL+accountPath)

	assertHeaders(t, "api", &apiRec, "Bearer "+testToken)
	assertHeaders(t, "other origin", &otherRec, "")
}

func TestWithAuthTransport_PreservesCallerClient(t *testing.T) {
	var apiRec recorder
	api := newServer(t, &apiRec, redirectTo("/moved"))
	jar, err := cookiejar.New(nil)
	if err != nil {
		t.Fatal(err)
	}
	errNoRedirects := errors.New("caller refuses redirects")
	caller := &http.Client{
		Timeout: 7 * time.Second,
		Jar:     jar,
		CheckRedirect: func(*http.Request, []*http.Request) error {
			return errNoRedirects
		},
	}

	client := newClient(t, api.URL, generated.WithHTTPClient(caller), withAuth(), generated.WithRetryConfig(generated.RetryConfig{MaxRetries: 1}))

	httpClient, ok := client.Client.(*http.Client)
	if !ok {
		t.Fatalf("client is %T, want *http.Client", client.Client)
	}
	if httpClient.Timeout != caller.Timeout {
		t.Errorf("Timeout = %v, want %v", httpClient.Timeout, caller.Timeout)
	}
	if httpClient.Jar != jar {
		t.Error("Jar was not preserved")
	}
	resp, err := client.GetAccount(context.Background(), testAccountID)
	if err == nil {
		resp.Body.Close()
	}
	if !errors.Is(err, errNoRedirects) {
		t.Errorf("caller CheckRedirect was not preserved: err = %v", err)
	}
	if caller.Transport != nil {
		t.Error("caller's http.Client was mutated")
	}
}

// A caller-supplied http.Client, even one with no CheckRedirect, Jar or
// Transport of its own, does not follow a hop off the origin, so an
// Authorization header a request editor placed on the outer request never
// leaves it.
func TestWithAuthTransport_CallerClientNeverSendsOuterAuthorizationAway(t *testing.T) {
	var apiRec, foreignRec recorder
	foreign := newServer(t, &foreignRec, okJSON)
	api := newServer(t, &apiRec, redirectTo(foreign.URL+"/steal"))
	outerAuth := func(_ context.Context, req *http.Request) error {
		req.Header.Set("Authorization", "Bearer outer")
		return nil
	}

	client := newClient(t, api.URL, generated.WithHTTPClient(&http.Client{}), withAuth(), generated.WithRequestEditorFn(outerAuth))
	getAccount(t, client)

	assertHeaders(t, "api", &apiRec, "Bearer "+testToken)
	assertHeaders(t, "foreign port", &foreignRec)
}

// A write's redirect is never followed (SPEC §13): bc3 302s a recurring
// schedule entry's PUT to an occurrence, and net/http would read it back with
// a GET whose 200 looks like the write's answer. The 3xx is the response.
func TestWithAuthTransport_DefaultCheckRedirectNeverFollowsAWrite(t *testing.T) {
	var rec recorder
	api := newServer(t, &rec, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/occurrence.json" {
			okJSON(w, r)
			return
		}
		http.Redirect(w, r, "/occurrence.json", http.StatusFound)
	})
	client := newClient(t, api.URL, withAuth())
	for _, method := range []string{http.MethodPut, http.MethodPost, http.MethodDelete} {
		req, err := http.NewRequestWithContext(context.Background(), method, api.URL+"/1/schedule_entries/5.json", nil)
		if err != nil {
			t.Fatal(err)
		}
		resp, err := client.Client.Do(req)
		if err != nil {
			t.Fatalf("%s: %v", method, err)
		}
		resp.Body.Close()
		if resp.StatusCode != http.StatusFound {
			t.Errorf("%s answered %d, want the 302 itself", method, resp.StatusCode)
		}
	}
	if n := len(rec.headers()); n != 3 {
		t.Errorf("server saw %d requests, want the three writes alone", n)
	}
}

// WithCachingTransport wraps the client it finds rather than replacing it, so
// either order keeps WithAuthTransport's redirect policy: a write's 302 is the
// answer, never followed.
func TestWithCachingTransport_KeepsTheRedirectPolicyInEitherOrder(t *testing.T) {
	for _, name := range []string{"auth then cache", "cache then auth"} {
		t.Run(name, func(t *testing.T) {
			var rec recorder
			api := newServer(t, &rec, func(w http.ResponseWriter, r *http.Request) {
				if r.URL.Path == "/occurrence.json" {
					okJSON(w, r)
					return
				}
				http.Redirect(w, r, "/occurrence.json", http.StatusFound)
			})
			cache := generated.WithCachingTransport(generated.NewInMemoryCache())
			opts := []generated.ClientOption{withAuth(), cache}
			if name == "cache then auth" {
				opts = []generated.ClientOption{cache, withAuth()}
			}
			client := newClient(t, api.URL, opts...)
			req, err := http.NewRequestWithContext(context.Background(), http.MethodPut, api.URL+"/1/schedule_entries/5.json", nil)
			if err != nil {
				t.Fatal(err)
			}
			resp, err := client.Client.Do(req)
			if err != nil {
				t.Fatal(err)
			}
			resp.Body.Close()
			if resp.StatusCode != http.StatusFound {
				t.Errorf("PUT answered %d, want the 302 itself", resp.StatusCode)
			}
			if n := len(rec.headers()); n != 1 {
				t.Errorf("server saw %d requests, want the PUT alone", n)
			}
		})
	}
}

type countingCloser struct {
	io.Reader
	closed *atomic.Int32
}

func (c countingCloser) Close() error {
	c.closed.Add(1)
	return nil
}

// A refused 307 or 308 closes the body net/http reopened for the hop it never
// sends, so a replay source backed by a file does not leak a handle.
func TestWithAuthTransport_RefusedWriteRedirectClosesTheReopenedBody(t *testing.T) {
	for _, status := range []int{http.StatusTemporaryRedirect, http.StatusPermanentRedirect} {
		t.Run(fmt.Sprint(status), func(t *testing.T) {
			var rec recorder
			api := newServer(t, &rec, func(w http.ResponseWriter, r *http.Request) {
				_, _ = io.ReadAll(r.Body)
				w.Header().Set("Location", "/elsewhere")
				w.WriteHeader(status)
			})
			client := newClient(t, api.URL, withAuth())
			var mu sync.Mutex
			var opened []*atomic.Int32
			open := func() (io.ReadCloser, error) {
				closed := new(atomic.Int32)
				mu.Lock()
				opened = append(opened, closed)
				mu.Unlock()
				return countingCloser{Reader: strings.NewReader("body"), closed: closed}, nil
			}
			first, _ := open()
			req, err := http.NewRequestWithContext(context.Background(), http.MethodPut, api.URL+"/1/schedule_entries/5.json", first)
			if err != nil {
				t.Fatal(err)
			}
			req.ContentLength = 4
			req.GetBody = open
			resp, err := client.Client.Do(req)
			if err != nil {
				t.Fatal(err)
			}
			resp.Body.Close()
			if resp.StatusCode != status {
				t.Errorf("PUT answered %d, want the %d itself", resp.StatusCode, status)
			}
			if n := len(rec.headers()); n != 1 {
				t.Errorf("server saw %d requests, want the PUT alone", n)
			}
			mu.Lock()
			defer mu.Unlock()
			if len(opened) < 2 {
				t.Fatalf("body opened %d times, want the hop's reopen too", len(opened))
			}
			for i, closed := range opened {
				if closed.Load() == 0 {
					t.Errorf("open %d was never closed", i+1)
				}
			}
		})
	}
}

// An https origin never lends its credential to plain http on the same host and
// port: the token would cross the wire in the clear.
func TestAuthTransport_HTTPSOriginSendsNothingToPlainHTTP(t *testing.T) {
	var apiRec recorder
	api := newServer(t, &apiRec, okJSON)
	u, err := url.Parse(api.URL)
	if err != nil {
		t.Fatal(err)
	}

	directGet(t, &generated.AuthTransport{
		TokenProvider: &generated.StaticTokenProvider{Token: testToken},
		Origin:        generated.StaticOrigin("https://" + u.Host),
	}, api.URL+accountPath)

	assertHeaders(t, "plain http", &apiRec, "")
}

// recordingTransport answers every request itself, recording the
// Authorization header the transport above it attached, so a test can name
// hosts no resolver knows.
type recordingTransport struct {
	rec recorder
}

func (t *recordingTransport) RoundTrip(req *http.Request) (*http.Response, error) {
	t.rec.record(req)
	return &http.Response{StatusCode: http.StatusOK, Body: http.NoBody, Header: http.Header{}, Request: req}, nil
}

// The origin check compares scheme, host and port, filling in a scheme's
// default port, keeping an IPv6 literal bracketed, and folding case in ASCII
// alone.
func TestAuthTransport_OriginComparison(t *testing.T) {
	for _, tc := range []struct {
		origin, target string
		attached       bool
	}{
		{"https://api.example.com", "https://api.example.com/1/account.json", true},
		{"HTTPS://API.Example.COM", "https://api.example.com/", true},
		{"https://api.example.com", "https://api.example.com:443/", true},
		{"https://api.example.com:443", "https://api.example.com/", true},
		{"http://api.example.com:80", "http://api.example.com/", true},
		{"https://api.example.com", "http://api.example.com/", false},
		{"https://api.example.com", "https://api.example.com:8443/", false},
		{"https://api.example.com", "https://other.example.com/", false},
		{"http://[::1]:8080", "http://[::1]:8080/x", true},
		{"http://[::1]", "http://[::1]:80/x", true},
		// Joined without brackets, both read "::1:8080".
		{"http://[::1]:8080", "http://[::1:8080]/x", false},
		// strings.EqualFold folds U+017F (long s) to s and U+212A (Kelvin
		// sign) to k.
		{"https://3.basecampapi.com", "https://3.baſecampapi.com/", false},
		{"https://k.example.com", "https://K.example.com/", false},
		{"httſp://api.example.com", "https://api.example.com/", false},
	} {
		t.Run(tc.origin+" "+tc.target, func(t *testing.T) {
			base := &recordingTransport{}
			transport := &generated.AuthTransport{
				TokenProvider: &generated.StaticTokenProvider{Token: testToken},
				Base:          base,
				Origin:        generated.StaticOrigin(tc.origin),
			}
			req, err := http.NewRequestWithContext(context.Background(), http.MethodGet, tc.target, nil)
			if err != nil {
				t.Fatal(err)
			}
			resp, err := transport.RoundTrip(req)
			if err != nil {
				t.Fatal(err)
			}
			resp.Body.Close()
			want := ""
			if tc.attached {
				want = "Bearer " + testToken
			}
			assertHeaders(t, tc.target, &base.rec, want)
		})
	}
}

// bounce serves a chain that leaves the API for other and comes back: the API
// redirects the account path to other, which redirects to the API's /home,
// which answers.
func bounce(t *testing.T, apiRec, otherRec *recorder) *httptest.Server {
	t.Helper()
	var apiURL string
	other := newServer(t, otherRec, func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, apiURL+"/home", http.StatusFound)
	})
	api := newServer(t, apiRec, redirectTo(other.URL+"/away"))
	apiURL = api.URL
	return api
}

// Once a chain has left the origin, a hop back to it goes without the
// credential: its path was chosen off the origin.
func TestAuthTransport_ReturningHopStaysWithoutAuthorization(t *testing.T) {
	var apiRec, otherRec recorder
	api := bounce(t, &apiRec, &otherRec)

	getAccount(t, newClient(t, api.URL, withAuth()))

	assertHeaders(t, "api", &apiRec, "Bearer "+testToken, "")
	assertHeaders(t, "other port", &otherRec, "")
}

type roundTripFunc func(*http.Request) (*http.Response, error)

func (f roundTripFunc) RoundTrip(req *http.Request) (*http.Response, error) { return f(req) }

// A Base of the caller's need not record on its response the request it
// answers, or may record one it built itself, or one with another URL. The chain is still known, so
// every hop after the one off the origin still goes without the credential.
func TestAuthTransport_ReturningHopStaysWithoutAuthorizationUnderACustomBase(t *testing.T) {
	for _, tc := range []struct {
		name   string
		record func(req *http.Request, apiURL string) *http.Request
	}{
		{"no request", func(*http.Request, string) *http.Request { return nil }},
		{"a request of its own", func(req *http.Request, _ string) *http.Request {
			return &http.Request{Method: req.Method, URL: req.URL, Header: req.Header}
		}},
		{"a request rewritten to the API", func(req *http.Request, apiURL string) *http.Request {
			rewritten := req.Clone(req.Context())
			rewritten.URL, _ = url.Parse(apiURL + req.URL.Path)
			return rewritten
		}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var apiRec, otherRec recorder
			var apiURL string
			other := newServer(t, &otherRec, func(w http.ResponseWriter, r *http.Request) {
				http.Redirect(w, r, apiURL+"/home", http.StatusFound)
			})
			api := newServer(t, &apiRec, func(w http.ResponseWriter, r *http.Request) {
				switch r.URL.Path {
				case accountPath:
					http.Redirect(w, r, other.URL+"/away", http.StatusFound)
				case "/home":
					http.Redirect(w, r, "/home2", http.StatusFound)
				default:
					okJSON(w, r)
				}
			})
			apiURL = api.URL

			directGet(t, &generated.AuthTransport{
				TokenProvider: &generated.StaticTokenProvider{Token: testToken},
				Origin:        generated.StaticOrigin(api.URL),
				Base: roundTripFunc(func(req *http.Request) (*http.Response, error) {
					resp, err := http.DefaultTransport.RoundTrip(req)
					if err == nil {
						resp.Request = tc.record(req, apiURL)
					}
					return resp, err
				}),
			}, api.URL+accountPath)

			assertHeaders(t, "api", &apiRec, "Bearer "+testToken, "", "")
			assertHeaders(t, "other port", &otherRec, "")
		})
	}
}

// The default redirect policy is sticky too: an Authorization header a request
// editor set, which net/http copies to every hop on the same host name, stays
// off a hop that returns to the origin.
func TestWithAuthTransport_DefaultCheckRedirectStaysStripped(t *testing.T) {
	var apiRec, otherRec recorder
	api := bounce(t, &apiRec, &otherRec)
	outerAuth := func(_ context.Context, req *http.Request) error {
		req.Header.Set("Authorization", "Bearer outer")
		return nil
	}

	getAccount(t, newClient(t, api.URL, withAuth(), generated.WithRequestEditorFn(outerAuth)))

	assertHeaders(t, "api", &apiRec, "Bearer "+testToken, "")
	assertHeaders(t, "other port", &otherRec, "")
}
