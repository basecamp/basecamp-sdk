package basecamp

import (
	"bytes"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

// personProgressBody is one wrapped person-progress page holding one event.
func personProgressBody(id int) string {
	return fmt.Sprintf(`{"person":{"id":1,"name":"Jane"},"events":[{"id":%d,"title":"Event %d"}]}`, id, id)
}

// personProgressServer serves /12345/reports/users/progress/7.json and any
// redirect in redirects, answering every other path with one wrapped page
// whose Link link(r) gives.
func personProgressServer(t *testing.T, link func(r *http.Request) string, redirects map[string]func() string) *pageServer {
	t.Helper()
	ps := &pageServer{}
	ps.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		ps.mu.Lock()
		n := len(ps.requests)
		ps.requests = append(ps.requests, r.URL.RequestURI())
		ps.mu.Unlock()
		if target, ok := redirects[r.URL.Path]; ok {
			http.Redirect(w, r, target(), http.StatusTemporaryRedirect)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		if l := link(r); l != "" {
			w.Header().Set("Link", l)
		}
		_, _ = w.Write([]byte(personProgressBody(n + 1)))
	}))
	t.Cleanup(ps.Close)
	return ps
}

func walkPersonProgress(t *testing.T, srv *httptest.Server) (*PersonProgressResult, error) {
	t.Helper()
	return walkClient(srv).ForAccount("12345").Timeline().PersonProgress(t.Context(), 7, &TimelineListOptions{Limit: -1})
}

// PersonProgress walks wrapped pages through the same follower as every other
// walk, so a next link resolves against the URL that answered, after a
// redirect, on the first page and on a later one.
func TestPersonProgress_ResolvesNextAgainstTheRedirectedURL(t *testing.T) {
	var ps *pageServer
	ps = personProgressServer(t, func(r *http.Request) string {
		switch {
		case r.URL.Path == "/12345/reports/users/progress/moved/7.json" && r.URL.Query().Get("page") == "":
			return `<7.json?page=2>; rel="next"`
		case r.URL.Query().Get("page") == "2":
			return `</12345/reports/users/progress/old/7.json?page=3>; rel="next"`
		}
		return ""
	}, map[string]func() string{
		"/12345/reports/users/progress/7.json":     func() string { return ps.URL + "/12345/reports/users/progress/moved/7.json" },
		"/12345/reports/users/progress/old/7.json": func() string { return ps.URL + "/12345/reports/users/progress/moved/7.json?page=3" },
	})

	result, err := walkPersonProgress(t, ps.Server)
	if err != nil {
		t.Fatalf("walk: %v (requests %v)", err, ps.seen())
	}
	want := []string{
		"/12345/reports/users/progress/7.json",
		"/12345/reports/users/progress/moved/7.json",
		"/12345/reports/users/progress/moved/7.json?page=2",
		"/12345/reports/users/progress/old/7.json?page=3",
		"/12345/reports/users/progress/moved/7.json?page=3",
	}
	if got := ps.seen(); strings.Join(got, " ") != strings.Join(want, " ") {
		t.Errorf("requests = %v, want %v", got, want)
	}
	if len(result.Events) != 3 {
		t.Errorf("events = %d, want 3", len(result.Events))
	}
}

// A redirect to another origin whose Link stays on that origin is refused, on
// the first page and on a later one: the Link is checked against the URL the
// walk requested, not the one that answered.
func TestPersonProgress_ChecksNextAgainstTheRequestOrigin(t *testing.T) {
	other := personProgressServer(t, func(r *http.Request) string {
		if r.URL.Query().Get("page") == "2" {
			return `</12345/reports/users/progress/7.json?page=3>; rel="next"`
		}
		return `</12345/reports/users/progress/7.json?page=2>; rel="next"`
	}, nil)

	t.Run("first page", func(t *testing.T) {
		ps := personProgressServer(t, func(*http.Request) string { return "" }, map[string]func() string{
			"/12345/reports/users/progress/7.json": func() string { return other.URL + "/12345/reports/users/progress/7.json" },
		})
		if _, err := walkPersonProgress(t, ps.Server); err == nil || !strings.Contains(err.Error(), "different origin") {
			t.Errorf("err = %v, want the cross-origin Link error", err)
		}
	})

	t.Run("later page", func(t *testing.T) {
		ps := personProgressServer(t, func(r *http.Request) string {
			if r.URL.Query().Get("page") == "" && r.URL.Path == "/12345/reports/users/progress/7.json" {
				return `</12345/reports/users/progress/hop/7.json?page=2>; rel="next"`
			}
			return ""
		}, map[string]func() string{
			"/12345/reports/users/progress/hop/7.json": func() string { return other.URL + "/12345/reports/users/progress/7.json?page=2" },
		})
		if _, err := walkPersonProgress(t, ps.Server); err == nil || !strings.Contains(err.Error(), "different origin") {
			t.Errorf("err = %v, want the cross-origin Link error (requests %v)", err, ps.seen())
		}
	})

	for _, uri := range other.seen() {
		if strings.Contains(uri, "page=3") {
			t.Errorf("the other origin's Link was followed: %v", other.seen())
		}
	}
}

// A followed person-progress page decodes every event on it before the limit
// trims them (SPEC §10), so a malformed event past the cap still fails the walk.
func TestPersonProgress_DecodesEveryEventOnAFollowedPageBeforeTheCap(t *testing.T) {
	ps := &pageServer{}
	ps.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		ps.mu.Lock()
		ps.requests = append(ps.requests, r.URL.RequestURI())
		ps.mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		if r.URL.Query().Get("page") == "" {
			w.Header().Set("Link", `</12345/reports/users/progress/7.json?page=2>; rel="next"`)
			_, _ = w.Write([]byte(personProgressBody(1)))
			return
		}
		_, _ = w.Write([]byte(`{"person":{"id":1,"name":"Jane"},"events":[{"id":2,"title":"Event 2"},{"id":"three"}]}`))
	}))
	t.Cleanup(ps.Close)

	_, err := walkClient(ps.Server).ForAccount("12345").Timeline().PersonProgress(t.Context(), 7, &TimelineListOptions{Limit: 2})
	if err == nil {
		t.Errorf("a malformed event past the cap: want a decode error, got none (requests %v)", ps.seen())
	}
}

// requestlessTransport answers with a response that records no request, as a
// transport may: a walk cannot check a next link's origin without one.
type requestlessTransport struct{ link string }

func (rt requestlessTransport) RoundTrip(*http.Request) (*http.Response, error) {
	h := http.Header{"Content-Type": {"application/json"}}
	if rt.link != "" {
		h.Set("Link", rt.link)
	}
	return &http.Response{StatusCode: 200, Header: h, Body: io.NopCloser(bytes.NewReader([]byte(personProgressBody(1))))}, nil
}

// Without the request a response answered, a next link fails the walk rather
// than ending it as though the first page were the last; with no next link
// there is nothing to check and the walk returns the page.
func TestPersonProgress_RequestlessResponse(t *testing.T) {
	read := func(link string) (*PersonProgressResult, error) {
		client := NewClient(&Config{BaseURL: "https://example.com", CacheEnabled: false}, &mockTokenProvider{},
			WithTransport(requestlessTransport{link: link}), WithMaxRetries(1))
		return client.ForAccount("12345").Timeline().PersonProgress(t.Context(), 7, &TimelineListOptions{Limit: -1})
	}
	if _, err := read(`<https://example.com/12345/reports/users/progress/7.json?page=2>; rel="next"`); err == nil {
		t.Error("a next link on a response with no request: want an error, got none")
	}
	result, err := read("")
	if err != nil || len(result.Events) != 1 {
		t.Errorf("last page with no request: result %+v, err %v", result, err)
	}
}
