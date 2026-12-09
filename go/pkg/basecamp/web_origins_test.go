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
