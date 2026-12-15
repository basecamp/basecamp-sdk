package basecamp

import (
	"context"
	"crypto/tls"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
)

// devHostRoutes sends each dialed host (port ignored) to a test server's
// listener, so names like a.test reach httptest servers without DNS. A host
// it does not know fails the dial.
func devHostRoutes(routes map[string]*httptest.Server) *http.Transport {
	return &http.Transport{
		DialContext: func(ctx context.Context, network, addr string) (net.Conn, error) {
			host, _, err := net.SplitHostPort(addr)
			if err != nil {
				return nil, err
			}
			srv, ok := routes[strings.ToLower(host)]
			if !ok {
				return nil, fmt.Errorf("no route for %s", addr)
			}
			var d net.Dialer
			return d.DialContext(ctx, network, srv.Listener.Addr().String())
		},
		TLSClientConfig: &tls.Config{InsecureSkipVerify: true}, // #nosec G402 -- test servers
	}
}

// recordingServer answers 200 [] (or with handle) and records every request's
// Authorization header.
type recordingServer struct {
	*httptest.Server
	mu    sync.Mutex
	auths []string
}

func newRecordingServer(t *testing.T, tlsServer bool, handle http.HandlerFunc) *recordingServer {
	t.Helper()
	rs := &recordingServer{}
	h := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		rs.mu.Lock()
		rs.auths = append(rs.auths, r.Header.Get("Authorization"))
		rs.mu.Unlock()
		if handle != nil {
			handle(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprint(w, "[]")
	})
	if tlsServer {
		rs.Server = httptest.NewTLSServer(h)
	} else {
		rs.Server = httptest.NewServer(h)
	}
	t.Cleanup(rs.Close)
	return rs
}

func (rs *recordingServer) requests() []string {
	rs.mu.Lock()
	defer rs.mu.Unlock()
	return append([]string(nil), rs.auths...)
}

// constructionPanic runs NewClient and returns what it panicked with, or nil.
func constructionPanic(baseURL string, opts ...ClientOption) (recovered any) {
	defer func() { recovered = recover() }()
	NewClient(&Config{BaseURL: baseURL}, &StaticTokenProvider{Token: "t"}, opts...)
	return nil
}

func TestDevelopmentHTTPHosts_ListedHTTPBaseSendsRequests(t *testing.T) {
	a := newRecordingServer(t, false, nil)
	client := NewClient(&Config{BaseURL: "http://3.basecamp.10.0.1.1.nip.io:3001"}, &StaticTokenProvider{Token: "secret"},
		WithDevelopmentHTTPHosts("3.basecamp.10.0.1.1.nip.io"),
		WithTransport(devHostRoutes(map[string]*httptest.Server{"3.basecamp.10.0.1.1.nip.io": a.Server})),
		WithMaxRetries(1))
	if _, err := client.Get(context.Background(), "/projects.json"); err != nil {
		t.Fatalf("Get: %v", err)
	}
	// An absolute URL on the base origin is accepted too.
	if _, err := client.Get(context.Background(), "http://3.basecamp.10.0.1.1.nip.io:3001/projects.json"); err != nil {
		t.Fatalf("Get same-origin absolute: %v", err)
	}
	if got := a.requests(); len(got) != 2 || got[0] != "Bearer secret" || got[1] != "Bearer secret" {
		t.Fatalf("requests = %q, want two carrying the bearer", got)
	}
}

// A typed operation goes through the generated client, which refuses a
// plain-http base URL as this one does, so it must be told the same hosts.
func TestDevelopmentHTTPHosts_ListedHTTPBaseSendsTypedOperations(t *testing.T) {
	a := newRecordingServer(t, false, func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprint(w, `{"id":42,"title":"t"}`)
	})
	client := NewClient(&Config{BaseURL: "http://3.basecamp.10.0.1.1.nip.io:3001"}, &StaticTokenProvider{Token: "secret"},
		WithDevelopmentHTTPHosts("3.basecamp.10.0.1.1.nip.io"),
		WithTransport(devHostRoutes(map[string]*httptest.Server{"3.basecamp.10.0.1.1.nip.io": a.Server})),
		WithMaxRetries(1))
	if _, err := client.ForAccount("99999").Cards().Get(context.Background(), 42); err != nil {
		t.Fatalf("Cards().Get: %v", err)
	}
	if got := a.requests(); len(got) != 1 || got[0] != "Bearer secret" {
		t.Fatalf("requests = %q, want one carrying the bearer", got)
	}
}

func TestDevelopmentHTTPHosts_BaseURLMatching(t *testing.T) {
	accepted := []struct{ base, listed string }{
		{"http://dev.test", "dev.test"},
		{"http://dev.test:3001", "dev.test"},       // any port
		{"http://DEV.Test:3001/", "dev.TEST"},      // case-insensitive both sides
		{"http://192.168.1.5:3000", "192.168.1.5"}, // IPv4 literal
		{"http://[fe80::1]:3000", "fe80::1"},       // IPv6 literal
		{"https://dev.test", "dev.test"},           // https is unaffected
		{"http://localhost:3000", "dev.test"},      // localhost unchanged
	}
	for _, c := range accepted {
		if r := constructionPanic(c.base, WithDevelopmentHTTPHosts(c.listed)); r != nil {
			t.Errorf("base %q listing %q panicked: %v", c.base, c.listed, r)
		}
	}
	refused := []struct{ base, listed string }{
		{"http://other.test", "dev.test"},          // listing A does not admit B
		{"http://x.dev.test", "dev.test"},          // no subdomain match
		{"http://dev.test.evil", "dev.test"},       // no prefix match
		{"http://dev.test@evil.test/", "dev.test"}, // userinfo is not the host
		{"http://dev.test", ""},                    // no option: unchanged
	}
	for _, c := range refused {
		var opts []ClientOption
		if c.listed != "" {
			opts = append(opts, WithDevelopmentHTTPHosts(c.listed))
		}
		r := constructionPanic(c.base, opts...)
		msg, _ := r.(string)
		if !strings.HasPrefix(msg, "basecamp: base URL must use HTTPS") {
			t.Errorf("base %q listing %q: panic %v, want the HTTPS refusal", c.base, c.listed, r)
		}
	}
}

func TestDevelopmentHTTPHosts_MalformedEntriesRefused(t *testing.T) {
	for _, entry := range []string{"", "http://dev.test", "dev.test:3001", "dev.test/path", "*", "*.dev.test", "user@dev.test"} {
		r := constructionPanic("http://dev.test", WithDevelopmentHTTPHosts("ok.test", entry))
		var e *Error
		if err, ok := r.(error); !ok || !errors.As(err, &e) || e.Code != CodeUsage {
			t.Errorf("entry %q: panic %v, want a usage *Error", entry, r)
		}
	}
}

func TestCheckDevelopmentHTTPHost(t *testing.T) {
	for _, entry := range []string{"dev.test", "3.Basecamp.10.0.1.1.nip.io", "192.168.1.5", "fe80::1", "dev_box.test", "localhost"} {
		if r := CheckDevelopmentHTTPHost(entry); r != nil {
			t.Errorf("CheckDevelopmentHTTPHost(%q) = %v, want nil", entry, r)
		}
	}
	for _, entry := range []string{"", "http://dev.test", "dev.test:3001", "dev.test/path", "user@dev.test", "*", "*.dev.test", ".dev.test", "dev.test.", "a..test", "[fe80::1]", "dev test", "dév.test"} {
		r := CheckDevelopmentHTTPHost(entry)
		if r == nil || r.Entry != entry || r.Reason == "" {
			t.Errorf("CheckDevelopmentHTTPHost(%q) = %#v, want a refusal echoing the entry with a reason", entry, r)
			continue
		}
		if want := fmt.Sprintf("%q: %s", entry, r.Reason); r.Error() != want {
			t.Errorf("Error() = %q, want %q", r.Error(), want)
		}
		if *r != (ConfigRefusal{Entry: entry, Reason: r.Reason}) {
			t.Errorf("refusal %v is not equal to its own fields", r)
		}
	}
}

// developmentHostCandidates is the parity table: every refusal branch of the
// development-host rule and accepted entries beside them.
var developmentHostCandidates = []string{
	"dev.test", "DEV.Test", "3.basecamp.10.0.1.1.nip.io", "192.168.1.5", "fe80::1", "FE80::1", "dev_box.test", "localhost", "a-b.test",
	"", " ", "dev.test ", "http://dev.test", "dev.test:3001", "dev.test/path", "user@dev.test", "*", "*.dev.test",
	".dev.test", "dev.test.", "a..test", "[fe80::1]", "dev test", "dév.test", "dev.test?x", "dev.test#x", "192.168.1.5:3000",
}

// NewClient's panic text is unchanged by building it from the refusal.
func TestDevelopmentHTTPHosts_PanicText(t *testing.T) {
	for entry, want := range map[string]string{
		"":              "basecamp: WithDevelopmentHTTPHosts: development HTTP host entry is empty",
		"dev.test:3001": `basecamp: WithDevelopmentHTTPHosts: development HTTP host "dev.test:3001" must be a bare host: no scheme, port, path, userinfo or wildcard`,
		"a..test":       `basecamp: WithDevelopmentHTTPHosts: development HTTP host "a..test" has an empty label`,
	} {
		err, _ := constructionPanic("https://3.basecampapi.com", WithDevelopmentHTTPHosts(entry)).(error)
		if err == nil || err.Error() != want {
			t.Errorf("%q: panic %v, want %q", entry, err, want)
		}
	}
}

// NewClient refuses an entry exactly when CheckDevelopmentHTTPHost does, with
// the same reason in its panic.
func TestCheckDevelopmentHTTPHost_ParityWithNewClient(t *testing.T) {
	refused := 0
	defer func() {
		if refused == 0 || refused == len(developmentHostCandidates) {
			t.Errorf("the table has %d refused of %d entries; it needs both kinds", refused, len(developmentHostCandidates))
		}
	}()
	for _, entry := range developmentHostCandidates {
		refusal := CheckDevelopmentHTTPHost(entry)
		if refusal != nil {
			refused++
		}
		r := constructionPanic("https://3.basecampapi.com", WithDevelopmentHTTPHosts("ok.test", entry))
		switch {
		case refusal == nil && r != nil:
			t.Errorf("%q: check accepts, NewClient panicked: %v", entry, r)
		case refusal != nil && r == nil:
			t.Errorf("%q: check refuses (%s), NewClient accepted", entry, refusal.Reason)
		case refusal != nil:
			var e *Error
			err, _ := r.(error)
			if !errors.As(err, &e) || e.Code != CodeUsage || !strings.Contains(err.Error(), refusal.Reason) {
				t.Errorf("%q: panic %v, want a usage *Error carrying %q", entry, r, refusal.Reason)
			}
		}
	}
}

func TestDevelopmentHTTPHosts_RepeatedOptionsAccumulate(t *testing.T) {
	c := NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, &StaticTokenProvider{Token: "t"},
		WithDevelopmentHTTPHosts("B.test"), WithDevelopmentHTTPHosts("a.test", "b.test"))
	if got := strings.Join(c.DevelopmentHTTPHosts(), ","); got != "a.test,b.test" {
		t.Errorf("DevelopmentHTTPHosts() = %q", got)
	}
	if got := NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, &StaticTokenProvider{Token: "t"}).DevelopmentHTTPHosts(); got != nil {
		t.Errorf("default DevelopmentHTTPHosts() = %q, want nil", got)
	}
}

// A listed host is exempt from HTTPS only: an absolute URL or a Link to
// ANOTHER listed host is refused, and that host never sees the bearer.
func TestDevelopmentHTTPHosts_CrossOriginToAnotherListedHostRefused(t *testing.T) {
	b := newRecordingServer(t, false, nil)
	a := newRecordingServer(t, false, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Link", "<http://storage.dev.test/projects.json?page=2>; rel=\"next\"")
		fmt.Fprint(w, `[{"id":1}]`)
	})
	client := NewClient(&Config{BaseURL: "http://dev.test"}, &StaticTokenProvider{Token: "secret"},
		WithDevelopmentHTTPHosts("dev.test", "storage.dev.test"),
		WithTransport(devHostRoutes(map[string]*httptest.Server{"dev.test": a.Server, "storage.dev.test": b.Server})),
		WithMaxRetries(1))

	if _, err := client.Get(context.Background(), "http://storage.dev.test/projects.json"); err == nil {
		t.Error("absolute URL to another listed host was accepted")
	}
	// buildURL refuses it itself, not only the credential backstop behind it.
	if _, err := client.buildURL("http://storage.dev.test/projects.json"); err == nil {
		t.Error("buildURL accepted an absolute URL to another listed host")
	}
	if _, err := client.GetAll(context.Background(), "/projects.json"); err == nil || !strings.Contains(err.Error(), "different origin") {
		t.Errorf("GetAll following a Link to another listed host: err = %v, want a different-origin refusal", err)
	}
	if got := b.requests(); len(got) != 0 {
		t.Fatalf("the other listed host received %d requests (%q), want none", len(got), got)
	}
	if got := len(a.requests()); got != 1 {
		t.Errorf("base host received %d requests, want 1", got)
	}
}

// An https base keeps refusing a downgrade to a listed http host, by Link and
// by redirect.
func TestDevelopmentHTTPHosts_HTTPSBaseDowngradeRefused(t *testing.T) {
	plain := newRecordingServer(t, false, nil)
	secure := newRecordingServer(t, true, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/redirect" {
			http.Redirect(w, r, "http://dev.test/landing", http.StatusFound)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Link", "<http://dev.test/projects.json?page=2>; rel=\"next\"")
		fmt.Fprint(w, `[{"id":1}]`)
	})
	// dev.test:443 is the TLS server, dev.test:80 the plain one.
	tr := &http.Transport{
		DialContext: func(ctx context.Context, network, addr string) (net.Conn, error) {
			srv := plain.Server
			if _, port, _ := net.SplitHostPort(addr); port == "443" {
				srv = secure.Server
			}
			var d net.Dialer
			return d.DialContext(ctx, network, srv.Listener.Addr().String())
		},
		TLSClientConfig: &tls.Config{InsecureSkipVerify: true}, // #nosec G402 -- test servers
	}
	client := NewClient(&Config{BaseURL: "https://dev.test"}, &StaticTokenProvider{Token: "secret"},
		WithDevelopmentHTTPHosts("dev.test"), WithTransport(tr), WithMaxRetries(1))

	if _, err := client.GetAll(context.Background(), "/projects.json"); err == nil {
		t.Error("Link from an https base down to a listed http host was followed")
	}
	if _, err := client.Get(context.Background(), "/redirect"); err == nil {
		t.Error("redirect from an https base down to a listed http host was followed")
	}
	if _, err := client.Get(context.Background(), "http://dev.test/projects.json"); err == nil {
		t.Error("absolute http URL on an https base was accepted for a listed host")
	}
	if got := plain.requests(); len(got) != 0 {
		t.Fatalf("the http listener received %d requests, want none", len(got))
	}
}

// Download hop 2 to a listed http storage host works and stays credential-free.
func TestDevelopmentHTTPHosts_DownloadHop2ToListedHost(t *testing.T) {
	storage := newRecordingServer(t, false, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/plain")
		fmt.Fprint(w, "file-bytes")
	})
	api := newRecordingServer(t, false, func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, "http://storage.3.basecamp.10.0.1.1.nip.io:3001/blob?sig=x", http.StatusFound)
	})
	routes := map[string]*httptest.Server{
		"3.basecamp.10.0.1.1.nip.io":         api.Server,
		"storage.3.basecamp.10.0.1.1.nip.io": storage.Server,
	}
	client := NewClient(&Config{BaseURL: "http://3.basecamp.10.0.1.1.nip.io:3001"}, &StaticTokenProvider{Token: "secret"},
		WithDevelopmentHTTPHosts("3.basecamp.10.0.1.1.nip.io", "storage.3.basecamp.10.0.1.1.nip.io"),
		WithTransport(devHostRoutes(routes)), WithMaxRetries(1))
	client.signedTransport = devHostRoutes(routes) // hop 2's own transport, routed for the test

	result, err := client.ForAccount("999").DownloadURL(context.Background(), "http://3.basecamp.10.0.1.1.nip.io:3001/999/blobs/abc/download/f.txt")
	if err != nil {
		t.Fatalf("DownloadURL: %v", err)
	}
	defer result.Body.Close()
	body, _ := io.ReadAll(result.Body)
	if string(body) != "file-bytes" {
		t.Errorf("body = %q", body)
	}
	if got := api.requests(); len(got) != 1 || got[0] != "Bearer secret" {
		t.Errorf("hop 1 Authorization = %q, want the bearer once", got)
	}
	if got := storage.requests(); len(got) != 1 || got[0] != "" {
		t.Errorf("hop 2 Authorization = %q, want one request with none", got)
	}
}

func TestPermitsCleartext(t *testing.T) {
	c := NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, &StaticTokenProvider{Token: "t"}, WithDevelopmentHTTPHosts("dev.test"))
	for raw, want := range map[string]bool{
		"http://dev.test:3001/x":    true,
		"http://DEV.TEST/x":         true,
		"http://localhost/x":        true,
		"http://x.dev.test/x":       false,
		"http://dev.test@evil.test": false,
		"ws://dev.test/cable":       false,
		"ftp://dev.test/x":          false,
		"http://other.test/x":       false,
	} {
		if got := permitsCleartext(raw, c.devHosts); got != want {
			t.Errorf("permitsCleartext(%q) = %v, want %v", raw, got, want)
		}
	}
}

// checkRedirect refuses an https -> http hop to a listed host on its own, with
// the cross-origin refusal a caller transport adds turned off, so the
// downgrade guard is what the test above relies on and not that refusal.
func TestDevelopmentHTTPHosts_CheckRedirectRefusesDowngradeToListedHost(t *testing.T) {
	from, _ := http.NewRequestWithContext(context.Background(), "GET", "https://dev.test/redirect", nil)
	to, _ := http.NewRequestWithContext(context.Background(), "GET", "http://dev.test/landing", nil)
	if err := checkRedirect(to, []*http.Request{from}, false); !errors.Is(err, http.ErrUseLastResponse) {
		t.Errorf("checkRedirect(https -> http on a listed host) = %v, want ErrUseLastResponse", err)
	}
}
