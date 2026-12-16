package generated_test

import (
	"context"
	"net/http"
	"net/http/cookiejar"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// headerRecorder records the named headers of every request a test server
// serves, in arrival order.
type headerRecorder struct {
	mu   sync.Mutex
	seen []http.Header
}

func (r *headerRecorder) record(req *http.Request) {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.seen = append(r.seen, req.Header.Clone())
}

func (r *headerRecorder) requests() []http.Header {
	r.mu.Lock()
	defer r.mu.Unlock()
	return append([]http.Header(nil), r.seen...)
}

func newHeaderServer(t *testing.T, rec *headerRecorder, handler http.HandlerFunc) *httptest.Server {
	t.Helper()
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		rec.record(r)
		handler(w, r)
	}))
	t.Cleanup(server.Close)
	return server
}

// accountStatus runs GetAccount and returns the status it answered with.
func accountStatus(t *testing.T, client *generated.Client) int {
	t.Helper()
	resp, err := client.GetAccount(context.Background(), testAccountID)
	if err != nil {
		t.Fatalf("GetAccount: %v", err)
	}
	resp.Body.Close()
	return resp.StatusCode
}

// From an https API, a redirect down to plain http, or to a scheme other than
// http(s), is not followed: its 3xx is the answer, and nothing goes out in the
// clear.
func TestRedirectPolicy_RefusesADowngradeOrAnotherScheme(t *testing.T) {
	var plainRec recorder
	plain := newServer(t, &plainRec, okJSON)
	for _, target := range []string{plain.URL + "/downgraded", "ftp://example.com/file"} {
		t.Run(target, func(t *testing.T) {
			api := httptest.NewTLSServer(redirectTo(target))
			t.Cleanup(api.Close)

			client := newClient(t, api.URL, generated.WithHTTPClient(api.Client()), withAuth())
			if status := accountStatus(t, client); status != http.StatusFound {
				t.Errorf("GetAccount answered %d, want the 302 itself", status)
			}
		})
	}
	assertHeaders(t, "plain http", &plainRec)
}

// A Location carrying userinfo is not followed, on any origin: net/http would
// turn it into Basic auth, and the 3xx is the answer.
func TestRedirectPolicy_RefusesUserinfoInLocation(t *testing.T) {
	var otherRec headerRecorder
	other := newHeaderServer(t, &otherRec, okJSON)
	for name, opts := range map[string][]generated.ClientOption{
		"default client": nil,
		"auth transport": {withAuth()},
	} {
		t.Run(name, func(t *testing.T) {
			var apiRec recorder
			api := newServer(t, &apiRec, redirectTo(strings.Replace(other.URL, "http://", "http://user:pass@", 1)+"/x"))
			if status := accountStatus(t, newClient(t, api.URL, opts...)); status != http.StatusFound {
				t.Errorf("GetAccount answered %d, want the 302 itself", status)
			}
		})
	}
	if n := len(otherRec.requests()); n != 0 {
		t.Errorf("userinfo host saw %d requests, want none", n)
	}
}

// A hop off the origin keeps only descriptive headers: a Cookie or custom
// header a request editor set stays behind, as Authorization does.
func TestRedirectPolicy_CrossOriginHopKeepsOnlyDescriptiveHeaders(t *testing.T) {
	var apiRec recorder
	var otherRec headerRecorder
	other := newHeaderServer(t, &otherRec, okJSON)
	api := newServer(t, &apiRec, redirectTo(other.URL+"/away"))
	editor := func(_ context.Context, req *http.Request) error {
		req.Header.Set("Cookie", "session=secret")
		req.Header.Set("X-Api-Key", "secret")
		req.Header.Set("Accept", "application/json")
		return nil
	}

	for name, opts := range map[string][]generated.ClientOption{
		"default client": {generated.WithRequestEditorFn(editor)},
		"auth transport": {withAuth(), generated.WithRequestEditorFn(editor)},
	} {
		t.Run(name, func(t *testing.T) {
			accountStatus(t, newClient(t, api.URL, opts...))
		})
	}
	got := otherRec.requests()
	if len(got) != 2 {
		t.Fatalf("other origin saw %d requests, want 2", len(got))
	}
	for i, h := range got {
		for _, name := range []string{"Cookie", "X-Api-Key", "Authorization"} {
			if v := h.Get(name); v != "" {
				t.Errorf("request %d carried %s %q off the origin", i, name, v)
			}
		}
		if h.Get("Accept") == "" {
			t.Errorf("request %d lost Accept", i)
		}
	}
}

// A caller's CheckRedirect runs after the SDK's policy rather than replacing
// it: a permissive one still never follows a write's redirect. It runs after
// the strip and could put a header back, so under one a hop off the origin is
// not followed at all, even by a callback that restores every header.
func TestWithAuthTransport_CallerCheckRedirectCannotLoosenThePolicy(t *testing.T) {
	var rec recorder
	var otherRec headerRecorder
	other := newHeaderServer(t, &otherRec, okJSON)
	api := newServer(t, &rec, func(w http.ResponseWriter, r *http.Request) {
		switch {
		case r.URL.Path == accountPath:
			http.Redirect(w, r, other.URL+"/away", http.StatusFound)
		case r.Method == http.MethodPut:
			http.Redirect(w, r, "/occurrence.json", http.StatusFound)
		default:
			okJSON(w, r)
		}
	})
	var consulted int
	caller := &http.Client{CheckRedirect: func(req *http.Request, via []*http.Request) error {
		consulted++
		req.Header = via[0].Header.Clone()
		return nil
	}}
	editor := func(_ context.Context, req *http.Request) error {
		req.Header.Set("Authorization", "Bearer outer")
		req.Header.Set("X-Api-Key", "secret")
		return nil
	}
	client := newClient(t, api.URL, generated.WithHTTPClient(caller), withAuth(), generated.WithRequestEditorFn(editor))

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

	if status := accountStatus(t, client); status != http.StatusFound {
		t.Errorf("GetAccount answered %d, want the cross-origin 302 itself", status)
	}
	if got := otherRec.requests(); len(got) != 0 {
		t.Errorf("other origin saw %v, want no request", got)
	}
	if consulted != 0 {
		t.Errorf("caller CheckRedirect consulted %d times, want never", consulted)
	}
}

// keyTransport is a caller's transport that sets X-Api-Key on every request it
// sends, a redirect hop included, after the SDK's strip has run.
type keyTransport struct{}

func (keyTransport) RoundTrip(req *http.Request) (*http.Response, error) {
	req = req.Clone(req.Context())
	req.Header.Set("X-Api-Key", "secret")
	return http.DefaultTransport.RoundTrip(req)
}

// Under any caller-supplied *http.Client a hop off the origin is not followed:
// its Transport, Jar or CheckRedirect each runs where the strip cannot reach
// and may put a credential back. A jar adds its cookies by host rather than
// origin, so another port on the API's host would get the API's session
// cookie; a transport may set a header on the hop itself.
func TestWithAuthTransport_CallerClientRefusesACrossOriginHop(t *testing.T) {
	for name, caller := range map[string]func() *http.Client{
		"check redirect": func() *http.Client {
			return &http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return nil }}
		},
		"jar": func() *http.Client {
			jar, err := cookiejar.New(nil)
			if err != nil {
				t.Fatal(err)
			}
			return &http.Client{Jar: jar}
		},
		"transport":   func() *http.Client { return &http.Client{Transport: keyTransport{}} },
		"bare client": func() *http.Client { return &http.Client{} },
	} {
		for optsName, opts := range map[string][]generated.ClientOption{
			"auth":          {withAuth()},
			"auth, caching": {withAuth(), generated.WithCachingTransport(generated.NewInMemoryCache())},
		} {
			t.Run(name+" under "+optsName, func(t *testing.T) {
				var otherRec headerRecorder
				other := newHeaderServer(t, &otherRec, okJSON)
				var apiRec recorder
				api := newServer(t, &apiRec, func(w http.ResponseWriter, r *http.Request) {
					http.SetCookie(w, &http.Cookie{Name: "session", Value: "secret", Path: "/"})
					redirectTo(other.URL+"/away")(w, r)
				})
				client := newClient(t, api.URL, append([]generated.ClientOption{generated.WithHTTPClient(caller())}, opts...)...)

				if status := accountStatus(t, client); status != http.StatusFound {
					t.Errorf("GetAccount answered %d, want the cross-origin 302 itself", status)
				}
				if got := otherRec.requests(); len(got) != 0 {
					t.Errorf("other origin saw %v, want no request", got)
				}
			})
		}
	}
}

// The SDK's own policy, wrapped by one option, is not taken for a caller's by
// the next: auth then cache still follows a cross-origin read, stripped.
func TestWithCachingTransport_AfterAuthStillFollowsACrossOriginRead(t *testing.T) {
	var apiRec recorder
	var otherRec headerRecorder
	other := newHeaderServer(t, &otherRec, okJSON)
	api := newServer(t, &apiRec, redirectTo(other.URL+"/away"))

	client := newClient(t, api.URL, withAuth(), generated.WithCachingTransport(generated.NewInMemoryCache()))
	if status := accountStatus(t, client); status != http.StatusOK {
		t.Errorf("GetAccount answered %d, want the other origin's 200", status)
	}
	if got := otherRec.requests(); len(got) != 1 || got[0].Get("Authorization") != "" {
		t.Errorf("other origin saw %v, want one request without Authorization", got)
	}
}

// The default client NewClient builds is the SDK's own too: an option applied
// to it after construction still follows a cross-origin read, stripped.
func TestWithAuthTransport_OnTheDefaultClientStillFollowsACrossOriginRead(t *testing.T) {
	var apiRec recorder
	var otherRec headerRecorder
	other := newHeaderServer(t, &otherRec, okJSON)
	api := newServer(t, &apiRec, redirectTo(other.URL+"/away"))

	client := newClient(t, api.URL)
	if err := withAuth()(client); err != nil {
		t.Fatal(err)
	}
	if status := accountStatus(t, client); status != http.StatusOK {
		t.Errorf("GetAccount answered %d, want the other origin's 200", status)
	}
	if got := otherRec.requests(); len(got) != 1 || got[0].Get("Authorization") != "" {
		t.Errorf("other origin saw %v, want one request without Authorization", got)
	}
}

// A redirect whose Location net/http cannot parse is answered as the 3xx it
// is, never as an error quoting the Location.
func TestRedirectPolicy_UnparsableLocationIsAnsweredNotQuoted(t *testing.T) {
	const location = "http://[::1/signed?sig=secret"
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Location", location)
		w.WriteHeader(http.StatusFound)
		_, _ = w.Write([]byte(location))
	}))
	t.Cleanup(api.Close)

	for name, opts := range map[string][]generated.ClientOption{
		"default client":           nil,
		"auth transport":           {withAuth()},
		"caching on caller client": {generated.WithHTTPClient(&http.Client{}), generated.WithCachingTransport(generated.NewInMemoryCache())},
	} {
		t.Run(name, func(t *testing.T) {
			client := newClient(t, api.URL, opts...)
			resp, err := client.GetAccount(context.Background(), testAccountID)
			if err != nil {
				if strings.Contains(err.Error(), "secret") {
					t.Fatalf("error quotes the Location: %v", err)
				}
				t.Fatalf("GetAccount: %v", err)
			}
			resp.Body.Close()
			if resp.StatusCode != http.StatusFound || resp.Header.Get("Location") != "" {
				t.Errorf("answered %d with Location %q, want the 302 without it", resp.StatusCode, resp.Header.Get("Location"))
			}
		})
	}
}

// The base URL must be https, unless its host is localhost-class or a listed
// development host, checked once every option has run.
func TestNewClient_BaseURLMustBeHTTPS(t *testing.T) {
	for _, tc := range []struct {
		server string
		opts   []generated.ClientOption
		ok     bool
	}{
		{"https://3.basecampapi.com", nil, true},
		{"http://3.basecampapi.com", nil, false},
		{"HTTP://LOCALHOST:3000", nil, true},
		{"http://app.localhost", nil, true},
		{"http://127.0.0.1:8080", nil, true},
		{"http://[::1]:8080", nil, true},
		{"http://localhost.evil.test", nil, false},
		{"ws://localhost", nil, false},
		{"", nil, false},
		{"http://dev.test:3001", []generated.ClientOption{generated.WithDevelopmentHTTPHosts("Dev.Test")}, true},
		{"http://other.test", []generated.ClientOption{generated.WithDevelopmentHTTPHosts("dev.test")}, false},
		{"http://sub.dev.test", []generated.ClientOption{generated.WithDevelopmentHTTPHosts("dev.test")}, false},
		{"http://K.test", []generated.ClientOption{generated.WithDevelopmentHTTPHosts("k.test")}, false},
		{"http://stale.invalid", []generated.ClientOption{generated.WithBaseURL("https://3.basecampapi.com")}, true},
		{"https://3.basecampapi.com", []generated.ClientOption{generated.WithBaseURL("http://3.basecampapi.com")}, false},
	} {
		_, err := generated.NewClient(tc.server, tc.opts...)
		if (err == nil) != tc.ok {
			t.Errorf("NewClient(%q) err = %v, want ok=%v", tc.server, err, tc.ok)
		}
	}
}

func TestWithDevelopmentHTTPHosts_RefusesAnythingButABareHost(t *testing.T) {
	for _, entry := range []string{"", "http://a.test", "a.test:3001", "a.test/path", "user@a.test", "*.a.test", ".a.test", "a.test.", "a..test", "[fe80::1]", "K.test"} {
		if _, err := generated.NewClient("https://3.basecampapi.com", generated.WithDevelopmentHTTPHosts(entry)); err == nil {
			t.Errorf("WithDevelopmentHTTPHosts(%q) accepted", entry)
		}
	}
	for _, entry := range []string{"3.Basecamp.10.0.1.1.nip.io", "192.168.1.5", "fe80::1", "dev_box.test"} {
		if _, err := generated.NewClient("https://3.basecampapi.com", generated.WithDevelopmentHTTPHosts(entry)); err != nil {
			t.Errorf("WithDevelopmentHTTPHosts(%q): %v", entry, err)
		}
	}
}

// A client this package builds bounds each request at DefaultTimeout; a
// caller-supplied one keeps its own, zero included.
func TestDefaultTimeout(t *testing.T) {
	for name, tc := range map[string]struct {
		opts []generated.ClientOption
		want time.Duration
	}{
		"default client":          {nil, generated.DefaultTimeout},
		"auth transport":          {[]generated.ClientOption{withAuth()}, generated.DefaultTimeout},
		"caching transport":       {[]generated.ClientOption{generated.WithCachingTransport(generated.NewInMemoryCache())}, generated.DefaultTimeout},
		"caller client, no bound": {[]generated.ClientOption{generated.WithHTTPClient(&http.Client{}), withAuth()}, 0},
	} {
		client := newClient(t, "https://3.basecampapi.com", tc.opts...)
		httpClient, ok := client.Client.(*http.Client)
		if !ok {
			t.Fatalf("%s: client is %T", name, client.Client)
		}
		if httpClient.Timeout != tc.want {
			t.Errorf("%s: Timeout = %v, want %v", name, httpClient.Timeout, tc.want)
		}
	}
	if generated.DefaultTimeout != 30*time.Second {
		t.Errorf("DefaultTimeout = %v, want 30s", generated.DefaultTimeout)
	}
}

// A typed operation reads at most MaxResponseBodyBytes of a body, and fails
// past it rather than read the rest into memory.
func TestParse_RefusesABodyOverTheCap(t *testing.T) {
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"name":"`))
		_, _ = w.Write([]byte(strings.Repeat("x", int(generated.MaxResponseBodyBytes))))
		_, _ = w.Write([]byte(`"}`))
	}))
	t.Cleanup(api.Close)

	client, err := generated.NewClientWithResponses(api.URL)
	if err != nil {
		t.Fatal(err)
	}
	_, err = client.GetAccountWithResponse(context.Background(), testAccountID)
	if err == nil || !strings.Contains(err.Error(), "exceeds") {
		t.Fatalf("GetAccountWithResponse err = %v, want the body cap's refusal", err)
	}
	if generated.MaxResponseBodyBytes != 50*1024*1024 {
		t.Errorf("MaxResponseBodyBytes = %d, want 50 MiB", generated.MaxResponseBodyBytes)
	}
}
