package basecamp

import (
	"context"
	"errors"
	"net/http"
	"strings"
	"sync"
	"testing"
)

const webOriginSubscription = "/999/buckets/5/recordings/42/subscription"

// webOriginAccount is an account on baseURL whose every request is recorded.
func webOriginAccount(t *testing.T, baseURL string, opts ...ClientOption) (*AccountClient, func() []*http.Request) {
	t.Helper()
	var mu sync.Mutex
	var sent []*http.Request
	transport := roundTripFunc(func(r *http.Request) (*http.Response, error) {
		mu.Lock()
		defer mu.Unlock()
		sent = append(sent, r)
		return &http.Response{StatusCode: http.StatusNoContent, Body: http.NoBody, Header: http.Header{}, Request: r}, nil
	})
	client := NewClient(&Config{BaseURL: baseURL}, &StaticTokenProvider{Token: "test-token"}, append(opts, WithTransport(transport))...)
	return client.ForAccount("999"), func() []*http.Request {
		mu.Lock()
		defer mu.Unlock()
		return append([]*http.Request(nil), sent...)
	}
}

// A listed origin's link is taken, and its path sent, with the credential, to
// the base URL's origin: the listed origin never hears of it.
func TestWebOrigins_LinkGoesToTheBaseOrigin(t *testing.T) {
	const base = "https://staging-3.example.test"
	for _, origin := range []string{
		"https://app.example.test", "https://APP.example.test/", "https://app.example.test:443", // one origin
		"https://web.example.test:8443", "http://3.basecamp.localhost:3001", "http://dev.example.test:3001",
	} {
		ac, sent := webOriginAccount(t, base, WithWebOrigins(origin), WithDevelopmentHTTPHosts("dev.example.test"))
		link := SubscriptionLink(strings.TrimSuffix(origin, "/") + webOriginSubscription)
		if err := ac.Subscriptions().UnsubscribeByLink(context.Background(), link); err != nil {
			t.Errorf("%s: %v", origin, err)
			continue
		}
		reqs := sent()
		if len(reqs) != 1 || reqs[0].URL.String() != base+webOriginSubscription || reqs[0].Host != "" && reqs[0].Host != "staging-3.example.test" {
			t.Errorf("%s: sent %v, want one request to the base URL's origin", origin, reqs)
			continue
		}
		if got := reqs[0].Header.Get("Authorization"); got != "Bearer test-token" {
			t.Errorf("%s: Authorization = %q", origin, got)
		}
	}
}

// Nothing near a listed origin is taken, and a refusal sends nothing.
func TestWebOrigins_ExactMatch(t *testing.T) {
	ac, sent := webOriginAccount(t, "https://staging-3.example.test", WithWebOrigins("https://app.example.test"))
	for _, origin := range []string{
		"https://x.app.example.test", "https://example.test", "https://app.example.test.evil.test",
		"https://app.example.test:8443", "http://app.example.test", "https://app.example.test.",
		"https://u@app.example.test", "https://app.basecamp.com",
	} {
		err := ac.Subscriptions().UnsubscribeByLink(context.Background(), SubscriptionLink(origin+webOriginSubscription))
		if err == nil {
			t.Errorf("%s was accepted", origin)
			continue
		}
		assertUsageError(t, err)
	}
	// The other rules still hold on a listed origin.
	for _, path := range []string{"/1234/buckets/5/recordings/42/subscription", "/999/my/bookmarks/x", webOriginSubscription + "?x=1", "/999/../1/subscription"} {
		if err := ac.Subscriptions().UnsubscribeByLink(context.Background(), SubscriptionLink("https://app.example.test"+path)); err == nil {
			t.Errorf("%s was accepted", path)
		}
	}
	if n := len(sent()); n != 0 {
		t.Errorf("refused links sent %d requests", n)
	}
	// And with none listed, nothing beyond the base URL's origin is taken.
	bare, _ := webOriginAccount(t, "https://staging-3.example.test")
	if err := bare.Subscriptions().UnsubscribeByLink(context.Background(), SubscriptionLink("https://app.example.test"+webOriginSubscription)); err == nil {
		t.Error("an unlisted origin was accepted")
	}
}

func TestWebOrigins_MalformedEntryRefusedAtConstruction(t *testing.T) {
	for _, origin := range []string{
		"", "app.example.test", "https://", "https://*.example.test", "https://app.example.test/999", "https://app.example.test//",
		"https://app.example.test?x", "https://app.example.test#x", "https://u:p@app.example.test", "https://app.example.test:0",
		"https://app.example.test:", "ftp://app.example.test", " https://app.example.test", "http://app.example.test",
	} {
		var usage *Error
		err, _ := constructionPanic("https://3.basecampapi.com", WithWebOrigins("https://fine.example.test", origin)).(error)
		if !errors.As(err, &usage) || usage.Code != CodeUsage {
			t.Errorf("%q: panicked with %v, want a usage error", origin, err)
		}
	}
	// http is allowed on a development host, whichever option comes first.
	for _, opts := range [][]ClientOption{
		{WithWebOrigins("http://dev.example.test:3001"), WithDevelopmentHTTPHosts("dev.example.test")},
		{WithDevelopmentHTTPHosts("dev.example.test"), WithWebOrigins("http://dev.example.test:3001")},
	} {
		if r := constructionPanic("https://3.basecampapi.com", opts...); r != nil {
			t.Errorf("http origin on a development host panicked: %v", r)
		}
	}
}

func TestCheckWebOrigin(t *testing.T) {
	for _, c := range []struct {
		origin string
		dev    []string
	}{
		{"https://app.example.test", nil}, {"https://APP.example.test/", nil}, {"https://web.example.test:8443", nil},
		{"http://localhost:3000", nil}, {"http://3.basecamp.localhost:3001", nil},
		{"http://dev.example.test:3001", []string{"dev.example.test"}}, {"http://DEV.example.test", []string{"Dev.Example.Test"}},
	} {
		if r := CheckWebOrigin(c.origin, c.dev...); r != nil {
			t.Errorf("CheckWebOrigin(%q, %q) = %v, want nil", c.origin, c.dev, r)
		}
	}
	for _, origin := range []string{
		"", "app.example.test", "https://", "https://*.example.test", "https://app.example.test/999", "https://u:p@app.example.test",
		"https://app.example.test:0", "ftp://app.example.test", " https://app.example.test", "http://app.example.test", "https://äpp.example.test",
	} {
		r := CheckWebOrigin(origin)
		if r == nil || r.Entry != origin || r.Reason == "" {
			t.Errorf("CheckWebOrigin(%q) = %#v, want a refusal echoing the entry with a reason", origin, r)
		}
	}
}

// A development-host entry the host check refuses does not count: the answer
// is the one for the client built from the entries that pass.
func TestCheckWebOrigin_IgnoresRefusedDevelopmentHosts(t *testing.T) {
	if r := CheckWebOrigin("http://dev.example.test:3001", "dev.example.test:3001", "http://dev.example.test", "*.example.test"); r == nil {
		t.Error("an http origin was accepted on refused development-host entries")
	}
	if r := CheckWebOrigin("http://dev.example.test:3001", "dev.example.test:3001", "dev.example.test"); r != nil {
		t.Errorf("the accepted entry beside a refused one did not count: %v", r)
	}
}

// NewClient refuses a web origin exactly when CheckWebOrigin does, given the
// development hosts that CheckDevelopmentHTTPHost accepts, and with the same
// reason in its panic.
func TestCheckWebOrigin_ParityWithNewClient(t *testing.T) {
	origins := []string{
		"https://app.example.test", "https://APP.EXAMPLE.TEST", "https://app.example.test/", "https://app.example.test:8443",
		"", " ", "app.example.test", "https://", "https://*.example.test", "https://app.example.test/999", "https://app.example.test//",
		"https://app.example.test?x", "https://app.example.test#x", "https://u:p@app.example.test", "https://u@app.example.test",
		"https://app.example.test:0", "https://app.example.test:", "ftp://app.example.test", " https://app.example.test",
		"https://äpp.example.test", "https://app.example.test.", "http://app.example.test", "http://dev.example.test:3001",
		"HTTP://Dev.Example.Test", "http://localhost:3000", "http://3.basecamp.localhost", "http://192.168.1.5:3000",
	}
	devLists := [][]string{
		nil,
		{"dev.example.test"},
		{"DEV.example.test", "192.168.1.5"},
		{"dev.example.test:3001", "*.example.test", "app.example.test"}, // the first two are refused, so do not count
	}
	refused, total := 0, 0
	defer func() {
		if refused == 0 || refused == total {
			t.Errorf("the table has %d refused of %d cases; it needs both kinds", refused, total)
		}
	}()
	for _, dev := range devLists {
		var accepted []string
		for _, entry := range dev {
			if CheckDevelopmentHTTPHost(entry) == nil {
				accepted = append(accepted, entry)
			}
		}
		for _, origin := range origins {
			refusal := CheckWebOrigin(origin, dev...)
			total++
			if refusal != nil {
				refused++
			}
			opts := []ClientOption{WithWebOrigins(origin)}
			if len(accepted) > 0 {
				opts = append(opts, WithDevelopmentHTTPHosts(accepted...))
			}
			r := constructionPanic("https://3.basecampapi.com", opts...)
			switch {
			case refusal == nil && r != nil:
				t.Errorf("%q on %q: check accepts, NewClient panicked: %v", origin, dev, r)
			case refusal != nil && r == nil:
				t.Errorf("%q on %q: check refuses (%s), NewClient accepted", origin, dev, refusal.Reason)
			case refusal != nil:
				var e *Error
				err, _ := r.(error)
				if !errors.As(err, &e) || e.Code != CodeUsage || !strings.HasSuffix(err.Error(), "origin refused: "+refusal.Reason) {
					t.Errorf("%q on %q: panic %v, want a usage *Error carrying %q", origin, dev, r, refusal.Reason)
				}
			}
		}
	}
}

func TestWebOrigins_ResolveURL(t *testing.T) {
	client := NewClient(&Config{BaseURL: "https://staging-3.example.test"}, &StaticTokenProvider{Token: "t"},
		WithWebOrigins("https://app.example.test"), WithWebOrigins("https://old.example.test"))
	ac := client.ForAccount("1234567")
	for origin, want := range map[string]ResolveOutcome{
		"https://app.example.test": ResolvedResource, "https://old.example.test": ResolvedResource,
		"https://call.example.test": ResolvedResource, "https://other.example.test": ResolvedForeign,
	} {
		got, err := ac.ResolveURL(origin+"/1234567/buckets/1/todos/2", WithOrigins("https://call.example.test"))
		if err != nil || got.Outcome != want {
			t.Errorf("%s: %v, %v, want %v", origin, got.Outcome, err, want)
		}
	}
}
