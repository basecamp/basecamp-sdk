package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"reflect"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// --- Link validation (SPEC §24 "Link Validation") ---

func TestValidateLink(t *testing.T) {
	const api = "https://3.basecampapi.com"
	cases := []struct {
		name, link, kind, suffix, base string
		want                           string // "" means refused with a usage error
	}{
		{"bookmark link", api + "/999/my/bookmarks/BAh7--0a1b.json", "Bookmark", "my/bookmarks/*", api, api + "/999/my/bookmarks/BAh7--0a1b.json"},
		{"relative link", "/999/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"scheme-relative link", "//3.basecampapi.com/999/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"unparseable link", "https://3.basecampapi.com/999/%zz", "Bookmark", "my/bookmarks/*", api, ""},
		{"opaque link", "https:3.basecampapi.com/999/my/bookmarks/x", "Bookmark", "my/bookmarks/*", api, ""},
		{"empty link", "", "Bookmark", "my/bookmarks/*", api, ""},
		{"other origin", "https://evil.example.com/999/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"other port", "https://3.basecampapi.com:8443/999/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"http downgrade", "http://3.basecampapi.com/999/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"host case and default port are the same origin, sent to the base origin", "https://3.BasecampAPI.com:443/999/todos/1/completion.json", "TodoCompletion", "todos/*/completion", api, api + "/999/todos/1/completion.json"},
		{"upper-case scheme and host sent normalised", "HTTPS://3.BASECAMPAPI.COM/999/todos/1/completion.json", "TodoCompletion", "todos/*/completion", api, api + "/999/todos/1/completion.json"},
		{"account mismatch", api + "/1234/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"account as a prefix", api + "/9999/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"no account segment", api + "/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"empty path", api, "Bookmark", "my/bookmarks/*", api, ""},
		{"wrong suffix: bookmark link for unread action", api + "/999/my/bookmarks/BAh7.json", "Unread", "my/unreads/*", api, ""},
		{"wrong suffix: todo completion for subtask action", api + "/999/todos/1/completion.json", "SubtaskCompletion", "subtasks/*/completion", api, ""},
		{"wrong suffix: recording URL for subscription action", api + "/999/buckets/5/recordings/42.json", "Subscription", "subscription", api, ""},
		{"star matches one segment", api + "/999/todos/456/completion.json", "TodoCompletion", "todos/*/completion", api, api + "/999/todos/456/completion.json"},
		{"star does not match two segments", api + "/999/todos/4/5/completion.json", "TodoCompletion", "todos/*/completion", api, ""},
		{"star does not match zero segments", api + "/999/todos/completion.json", "TodoCompletion", "todos/*/completion", api, ""},
		{"star does not match an empty segment", api + "/999/todos//completion.json", "TodoCompletion", "todos/*/completion", api, ""},
		{"trailing star does not match an empty segment", api + "/999/my/bookmarks/", "Bookmark", "my/bookmarks/*", api, ""},
		{"trailing star does not match a bare .json", api + "/999/my/bookmarks/.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"trailing star does not match two segments", api + "/999/my/bookmarks/a/b", "Bookmark", "my/bookmarks/*", api, ""},
		{"sgid with encoded slash and plus kept byte for byte", api + "/999/my/unreads/AB%2Fcd%2Bef--12.json", "Unread", "my/unreads/*", api, api + "/999/my/unreads/AB%2Fcd%2Bef--12.json"},
		{"lowercase encoded slash kept byte for byte", api + "/999/my/bookmarks/AB%2fcd--12", "Bookmark", "my/bookmarks/*", api, api + "/999/my/bookmarks/AB%2fcd--12"},
		{"encoded backslash refused", api + "/999/my/bookmarks/a%5cb.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"uppercase encoded backslash refused", api + "/999/my/bookmarks/AB%5Ccd", "Bookmark", "my/bookmarks/*", api, ""},
		{"sgid encoded slash accepted", api + "/999/my/bookmarks/AB%2Fcd--1.json", "Bookmark", "my/bookmarks/*", api, api + "/999/my/bookmarks/AB%2Fcd--1.json"},
		{"encoded slash in a mid-path star refused", api + "/999/todos/1%2F2/completion.json", "TodoCompletion", "todos/*/completion", api, ""},
		{"encoded slash before the suffix refused", api + "/999/buckets/5%2F6/recordings/42/subscription", "Subscription", "subscription", api, ""},
		{"encoded slash in the account refused", api + "/999%2F1/my/bookmarks/x", "Bookmark", "my/bookmarks/*", api, ""},
		{"encoded slash in a literal suffix segment refused", api + "/999/my/bookmarks%2F/x", "Bookmark", "my/bookmarks/*", api, ""},
		{"lowercase encoded slash in a literal last segment refused", api + "/999/buckets/5/recordings/42/subscription%2f.json", "Subscription", "subscription", api, ""},
		{"app host rewrite keeps an encoded slash", "https://3.basecamp.com/999/my/bookmarks/AB%2Fcd--12", "Bookmark", "my/bookmarks/*", api, api + "/999/my/bookmarks/AB%2Fcd--12"},
		{"literal backslash refused", api + "/999/my/bookmarks/a\\b.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"double slash refused", api + "/999//my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"other percent-encoding kept as written", api + "/999/my/bookmarks/BAh7%3D%3D--0a.json", "Bookmark", "my/bookmarks/*", api, api + "/999/my/bookmarks/BAh7%3D%3D--0a.json"},
		// Step 1: the string as written, before any parser repairs it.
		{"space in the path", api + "/999/my/bookmarks/a b.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"leading space", " " + api + "/999/my/bookmarks/x.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"trailing space", api + "/999/my/bookmarks/x.json ", "Bookmark", "my/bookmarks/*", api, ""},
		{"trailing newline", api + "/999/my/bookmarks/x.json\n", "Bookmark", "my/bookmarks/*", api, ""},
		{"tab in the path", api + "/999/my/book\tmarks/x.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"carriage return", api + "/999/my/bookmarks/x\r.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"NUL", api + "/999/my/bookmarks/x\x00.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"DEL", api + "/999/my/bookmarks/x\x7f.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"non-ASCII", api + "/999/my/bookmarks/caf\u00e9.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"backslash right after the authority", "https://3.basecampapi.com\\999/my/bookmarks/x.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"backslash in the authority", "https://3.basecampapi.com\\@evil.example.com/999/my/bookmarks/x.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"percent without hex digits", api + "/999/my/bookmarks/a%zz.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"percent with one hex digit", api + "/999/my/bookmarks/a%2", "Bookmark", "my/bookmarks/*", api, ""},
		{"trailing percent", api + "/999/my/bookmarks/a%", "Bookmark", "my/bookmarks/*", api, ""},
		{"signed port", "https://3.basecampapi.com:+443/999/my/bookmarks/x.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"empty port", "https://3.basecampapi.com:/999/my/bookmarks/x.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"port zero", "https://3.basecampapi.com:0/999/my/bookmarks/x.json", "Bookmark", "my/bookmarks/*", api, ""},
		// Step 6: %2F only inside a final "*"; no empty or dot part there.
		{"sgid with an empty part between encoded slashes", api + "/999/my/bookmarks/AB%2F%2Fcd.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"sgid ending in an encoded slash", api + "/999/my/bookmarks/AB%2F.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"sgid starting with an encoded slash", api + "/999/my/unreads/%2Fcd", "Unread", "my/unreads/*", api, ""},
		{"sgid with an encoded dot-dot part", api + "/999/my/bookmarks/AB%2F%2e%2E%2Fcd", "Bookmark", "my/bookmarks/*", api, ""},
		{"sgid with a literal dot-dot part", api + "/999/my/unreads/AB%2f..%2fcd.json", "Unread", "my/unreads/*", api, ""},
		{"sgid with a dot part", api + "/999/my/unreads/AB%2F.%2Fcd", "Unread", "my/unreads/*", api, ""},
		{"encoded slash in a subtask id refused", api + "/999/subtasks/1%2f2/completion", "SubtaskCompletion", "subtasks/*/completion", api, ""},
		{"double .json is not an sgid", api + "/999/my/bookmarks/.json.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"one .json removed, the rest kept", api + "/999/my/bookmarks/x.json.json", "Bookmark", "my/bookmarks/*", api, api + "/999/my/bookmarks/x.json.json"},
		{"encoded slash cannot forge a segment", api + "/999/todos%2F1/completion", "TodoCompletion", "todos/*/completion", api, ""},
		{"percent-encoded dot-dot refused", api + "/999/%2E%2E/my/bookmarks/x", "Bookmark", "my/bookmarks/*", api, ""},
		{"last segment without .json", api + "/999/buckets/5/recordings/42/subscription", "Subscription", "subscription", api, api + "/999/buckets/5/recordings/42/subscription"},
		{"last segment with .json", api + "/999/buckets/5/recordings/42/subscription.json", "Subscription", "subscription", api, api + "/999/buckets/5/recordings/42/subscription.json"},
		{".json only on the last segment", api + "/999/todos.json/1/completion", "TodoCompletion", "todos/*/completion", api, ""},
		{"no other extension", api + "/999/buckets/5/recordings/42/subscription.xml", "Subscription", "subscription", api, ""},
		{"trailing slash", api + "/999/buckets/5/recordings/42/subscription/", "Subscription", "subscription", api, ""},
		{"query refused", api + "/999/todos/1/completion.json?b=2", "TodoCompletion", "todos/*/completion", api, ""},
		{"empty query refused", api + "/999/todos/1/completion.json?", "TodoCompletion", "todos/*/completion", api, ""},
		{"fragment refused", api + "/999/todos/1/completion.json#x", "TodoCompletion", "todos/*/completion", api, ""},
		{"empty fragment refused", api + "/999/todos/1/completion.json#", "TodoCompletion", "todos/*/completion", api, ""},
		{"userinfo refused", "https://u:p@3.basecampapi.com/999/todos/1/completion.json", "TodoCompletion", "todos/*/completion", api, ""},
		{"empty userinfo refused", "https://@3.basecampapi.com/999/todos/1/completion.json", "TodoCompletion", "todos/*/completion", api, ""},
		{"dot segment", api + "/999/../1234/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"encoded dot segment", api + "/999/%2e%2e/1234/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"single dot segment", api + "/999/./my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"mixed encoded dot segment", api + "/999/.%2E/1234/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"uppercase encoded dot segment", api + "/999/%2E/my/bookmarks/BAh7.json", "Bookmark", "my/bookmarks/*", api, ""},
		{"dot segment after a valid tail", api + "/999/my/bookmarks/BAh7/..", "Bookmark", "my/bookmarks/*", api, ""},
		{"dots inside a segment are fine", api + "/999/my/bookmarks/a..b.json", "Bookmark", "my/bookmarks/*", api, api + "/999/my/bookmarks/a..b.json"},
		{"account never takes part in the suffix", api + "/999/subscription", "Subscription", "subscription", api, api + "/999/subscription"},
		{"account cannot stand in for a star", api + "/999/completion", "TodoCompletion", "todos/*/completion", api, ""},
		{"suffix starting right after the account", api + "/999/stars.json", "Star", "stars", api, api + "/999/stars.json"},
		{"account cannot stand in for the suffix", api + "/999", "Star", "999", api, ""},
		{"star does not match a bare .json mid-path", api + "/999/todos/.json/completion.json", "TodoCompletion", "todos/*/completion", api, ""},
		{"bare .json last segment matches nothing", api + "/999/buckets/5/recordings/42/.json", "Subscription", "subscription", api, ""},
		// Step 2: the base URL's origin family.
		{"app host rewritten to the API origin", "https://3.basecamp.com/999/buckets/5/recordings/42/subscription", "Subscription", "subscription", api, api + "/999/buckets/5/recordings/42/subscription"},
		{"current app host sent to the API origin", "https://app.basecamp.com/999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", api, api + "/999/my/bookmarks/BAh7"},
		{"app host link with a query refused", "https://3.basecamp.com/999/buckets/5/recordings/42/subscription?x=1", "Subscription", "subscription", api, ""},
		{"app host for another label refused", "https://4.basecamp.com/999/buckets/5/recordings/42/subscription", "Subscription", "subscription", api, ""},
		{"app host lookalike refused", "https://evil.basecamp.com/999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", api, ""},
		{"app host suffix lookalike refused", "https://3.basecamp.com.evil.com/999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", api, ""},
		{"app host over http refused", "http://3.basecamp.com/999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", api, ""},
		{"app host rewrite still checks the account", "https://3.basecamp.com/1234/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", api, ""},
		{"app host rewrite still checks the suffix", "https://3.basecamp.com/999/my/bookmarks/BAh7", "Unread", "my/unreads/*", api, ""},
		{"localhost base: link on its own origin", "http://localhost:3000/999/my/unreads/BAh7.json", "Unread", "my/unreads/*", "http://localhost:3000", "http://localhost:3000/999/my/unreads/BAh7.json"},
		{"every member of the production family", "https://api.basecamp.com/999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", api, api + "/999/my/bookmarks/BAh7"},
		{"the family covers a base on its app host", api + "/999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", "https://app.basecamp.com", "https://app.basecamp.com/999/my/bookmarks/BAh7"},
		{"another port of the app host refused", "https://app.basecamp.com:8443/999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", api, ""},
		{"trailing-dot app host refused", "https://app.basecamp.com./999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", api, ""},
		{"a staging base has no family", "https://app.basecamp.com/999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", "https://staging-3.basecampapi.com", ""},
		{"IPv6 base: link on its own origin", "http://[::1]:3000/999/my/bookmarks/BAh7", "Bookmark", "my/bookmarks/*", "http://[::1]:3000", "http://[::1]:3000/999/my/bookmarks/BAh7"},
		{"localhost base: no app origin", "https://3.basecamp.com/999/my/unreads/BAh7.json", "Unread", "my/unreads/*", "http://localhost:3000", ""},
		{"localhost base: other localhost port", "http://localhost:3001/999/my/unreads/BAh7.json", "Unread", "my/unreads/*", "http://localhost:3000", ""},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			ac := NewClient(&Config{BaseURL: tc.base}, &StaticTokenProvider{Token: "t"}).ForAccount("999")
			accepted, err := ac.acceptedOrigins(nil)
			if err != nil {
				t.Fatal(err)
			}
			got, err := validateLink(tc.link, tc.kind, tc.suffix, tc.base, "999", accepted)
			if tc.want == "" {
				if err == nil {
					t.Fatalf("validateLink(%q) = %q, want a usage error", tc.link, got)
				}
				assertUsageError(t, err)
				return
			}
			if err != nil {
				t.Fatalf("validateLink(%q) refused: %v", tc.link, err)
			}
			if got != tc.want {
				t.Fatalf("validateLink(%q) = %q, want %q", tc.link, got, tc.want)
			}
		})
	}
}

func assertUsageError(t *testing.T, err error) {
	t.Helper()
	var e *Error
	if !errors.As(err, &e) || e.Code != CodeUsage {
		t.Fatalf("want a usage error, got %T %v", err, err)
	}
}

// --- Link siblings (SPEC §24 "Link Siblings") ---

type linkRequest struct {
	method, path, rawQuery, auth string
	body                         map[string]any
}

type linkServer struct {
	mu       sync.Mutex
	requests []linkRequest
	statuses []int // per attempt; the last repeats
	body     string
}

func (ls *linkServer) handler(t *testing.T) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		var body map[string]any
		if raw, _ := io.ReadAll(r.Body); len(raw) > 0 {
			if err := json.Unmarshal(raw, &body); err != nil {
				t.Errorf("request body is not JSON: %q", raw)
			}
		}
		ls.mu.Lock()
		ls.requests = append(ls.requests, linkRequest{r.Method, r.URL.EscapedPath(), r.URL.RawQuery, r.Header.Get("Authorization"), body})
		n := len(ls.requests)
		ls.mu.Unlock()
		status := http.StatusNoContent
		if len(ls.statuses) > 0 {
			status = ls.statuses[min(n, len(ls.statuses))-1]
		}
		if ls.body != "" && status < 300 {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(status)
			_, _ = io.WriteString(w, ls.body)
			return
		}
		w.WriteHeader(status)
	}
}

type opRecordingHooks struct {
	NoopHooks
	mu       sync.Mutex
	gates    []OperationInfo
	starts   []OperationInfo
	ends     []OperationInfo
	requests []RequestInfo
	retries  int
}

func (h *opRecordingHooks) OnOperationGate(ctx context.Context, op OperationInfo) (context.Context, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.gates = append(h.gates, op)
	return ctx, nil
}

func (h *opRecordingHooks) OnOperationStart(ctx context.Context, op OperationInfo) context.Context {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.starts = append(h.starts, op)
	return ctx
}

func (h *opRecordingHooks) OnOperationEnd(_ context.Context, op OperationInfo, _ error, _ time.Duration) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.ends = append(h.ends, op)
}

func (h *opRecordingHooks) OnRequestStart(ctx context.Context, info RequestInfo) context.Context {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.requests = append(h.requests, info)
	return ctx
}

func (h *opRecordingHooks) OnRetry(context.Context, RequestInfo, int, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.retries++
}

func newLinkTestAccount(t *testing.T, ls *linkServer) (*AccountClient, *opRecordingHooks, string) {
	t.Helper()
	server := httptest.NewServer(ls.handler(t))
	t.Cleanup(server.Close)
	hooks := &opRecordingHooks{}
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}, WithHooks(hooks), WithBaseDelay(time.Millisecond), WithMaxJitter(0))
	return client.ForAccount("999"), hooks, server.URL
}

// TestLinkSiblings runs every ByLink method once and checks the wire request
// (method, exact path with any percent-encoding kept as written, body,
// credential) and that the operation hooks fire once, with the id-addressed
// method's OperationInfo.
func TestLinkSiblings(t *testing.T) {
	at := "tomorrow"
	cases := []struct {
		operationID string
		path        string
		method      string
		body        map[string]any
		response    string
		service     string
		operation   string
		call        func(ctx context.Context, ac *AccountClient, link string) error
	}{
		{"GetBookmark", "/999/my/bookmarks/BAh7%3D--0a1b.json", "GET", nil, `{"bookmarked":true}`, "Bookmarks", "Get",
			func(ctx context.Context, ac *AccountClient, link string) error {
				got, err := ac.Bookmarks().GetByLink(ctx, BookmarkLink(link))
				if err == nil && !got {
					return errors.New("bookmarked decoded false")
				}
				return err
			}},
		{"BookmarkReadable", "/999/my/bookmarks/BAh7--0a1b.json", "PUT", nil, "", "Bookmarks", "BookmarkReadable",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.Bookmarks().BookmarkReadableByLink(ctx, BookmarkLink(link))
			}},
		{"DeleteBookmark", "/999/my/bookmarks/BAh7--0a1b", "DELETE", nil, "", "Bookmarks", "Delete",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.Bookmarks().DeleteByLink(ctx, BookmarkLink(link))
			}},
		{"MarkReadableUnread", "/999/my/unreads/BAh7--9f8e.json", "POST", nil, "", "MyNotifications", "MarkReadableUnread",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.MyNotifications().MarkReadableUnreadByLink(ctx, UnreadLink(link))
			}},
		{"MarkReadableRead", "/999/my/unreads/BAh7--9f8e.json", "DELETE", nil, "", "MyNotifications", "MarkReadableRead",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.MyNotifications().MarkReadableReadByLink(ctx, UnreadLink(link))
			}},
		{"GetBubbleUp", "/999/buckets/5/recordings/42/bubble_up.json", "GET", nil, `{"bubbled":true,"bubble_up_at":null}`, "BubbleUps", "Get",
			func(ctx context.Context, ac *AccountClient, link string) error {
				got, err := ac.BubbleUps().GetByLink(ctx, BubbleUpLink(link))
				if err == nil && (got == nil || !got.Bubbled || got.BubbleUpAt != nil) {
					return errors.New("bubble-up status not decoded")
				}
				return err
			}},
		{"CreateBubbleUp", "/999/my/readings/77/bubble_up.json", "POST", map[string]any{"at": "tomorrow"}, "", "BubbleUps", "Create",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.BubbleUps().CreateByLink(ctx, BubbleUpLink(link), &at)
			}},
		{"DeleteBubbleUp", "/999/buckets/5/recordings/42/bubble_up.json", "DELETE", nil, "", "BubbleUps", "Delete",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.BubbleUps().DeleteByLink(ctx, BubbleUpLink(link))
			}},
		{"StarBucket", "/999/buckets/5/stars.json", "POST", nil, "", "Projects", "Star",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.Projects().StarByLink(ctx, StarLink(link))
			}},
		{"UnstarBucket", "/999/buckets/5/stars.json", "DELETE", nil, "", "Projects", "Unstar",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.Projects().UnstarByLink(ctx, StarLink(link))
			}},
		{"GetSubscription", "/999/buckets/5/recordings/42/subscription", "GET", nil, `{"subscribed":true,"count":1,"url":"x","subscribers":[]}`, "Subscriptions", "Get",
			func(ctx context.Context, ac *AccountClient, link string) error {
				got, err := ac.Subscriptions().GetByLink(ctx, SubscriptionLink(link))
				if err == nil && (got == nil || !got.Subscribed || got.Count != 1) {
					return errors.New("subscription not decoded")
				}
				return err
			}},
		{"Subscribe", "/999/buckets/5/recordings/42/subscription.json", "POST", nil, `{"subscribed":true,"count":2,"url":"x","subscribers":[]}`, "Subscriptions", "Subscribe",
			func(ctx context.Context, ac *AccountClient, link string) error {
				got, err := ac.Subscriptions().SubscribeByLink(ctx, SubscriptionLink(link))
				if err == nil && (got == nil || got.Count != 2) {
					return errors.New("subscription not decoded")
				}
				return err
			}},
		{"UpdateSubscription", "/999/buckets/5/recordings/42/subscription.json", "PUT", map[string]any{"subscriptions": []any{float64(7)}}, `{"subscribed":true,"count":3,"url":"x","subscribers":[]}`, "Subscriptions", "Update",
			func(ctx context.Context, ac *AccountClient, link string) error {
				got, err := ac.Subscriptions().UpdateByLink(ctx, SubscriptionLink(link), &UpdateSubscriptionRequest{Subscriptions: []int64{7}})
				if err == nil && (got == nil || got.Count != 3) {
					return errors.New("subscription not decoded")
				}
				return err
			}},
		{"Unsubscribe", "/999/buckets/5/recordings/42/subscription", "DELETE", nil, "", "Subscriptions", "Unsubscribe",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.Subscriptions().UnsubscribeByLink(ctx, SubscriptionLink(link))
			}},
		{"CompleteTodo", "/999/todos/456/completion.json", "POST", nil, "", "Todos", "Complete",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.Todos().CompleteByLink(ctx, TodoCompletionLink(link))
			}},
		{"UncompleteTodo", "/999/todos/456/completion.json", "DELETE", nil, "", "Todos", "Uncomplete",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.Todos().UncompleteByLink(ctx, TodoCompletionLink(link))
			}},
		{"CompleteSubtask", "/999/subtasks/8/completion.json", "POST", nil, "", "Subtasks", "Complete",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.Subtasks().CompleteByLink(ctx, SubtaskCompletionLink(link))
			}},
		{"UncompleteSubtask", "/999/subtasks/8/completion", "DELETE", nil, "", "Subtasks", "Uncomplete",
			func(ctx context.Context, ac *AccountClient, link string) error {
				return ac.Subtasks().UncompleteByLink(ctx, SubtaskCompletionLink(link))
			}},
	}

	covered := map[string]bool{}
	for _, tc := range cases {
		covered[tc.operationID] = true
		t.Run(tc.operationID, func(t *testing.T) {
			status := http.StatusNoContent
			if tc.response != "" {
				status = http.StatusOK
			}
			ls := &linkServer{statuses: []int{status}, body: tc.response}
			ac, hooks, origin := newLinkTestAccount(t, ls)
			if err := tc.call(context.Background(), ac, origin+tc.path); err != nil {
				t.Fatalf("ByLink failed: %v", err)
			}
			if len(ls.requests) != 1 {
				t.Fatalf("requests = %d, want 1", len(ls.requests))
			}
			req := ls.requests[0]
			if req.method != tc.method || req.path != tc.path || req.rawQuery != "" {
				t.Errorf("sent %s %s?%s, want %s %s", req.method, req.path, req.rawQuery, tc.method, tc.path)
			}
			if req.auth != "Bearer test-token" {
				t.Errorf("Authorization = %q, want the configured credential", req.auth)
			}
			if !reflect.DeepEqual(req.body, tc.body) {
				t.Errorf("body = %v, want %v", req.body, tc.body)
			}
			want := OperationInfo{Service: tc.service, Operation: tc.operation}
			for name, calls := range map[string][]OperationInfo{"gate": hooks.gates, "start": hooks.starts, "end": hooks.ends} {
				if len(calls) != 1 || calls[0].Service != want.Service || calls[0].Operation != want.Operation {
					t.Errorf("%s hooks = %+v, want one call for %s.%s", name, calls, want.Service, want.Operation)
				}
			}
			if len(hooks.requests) != 1 {
				t.Errorf("request hooks = %d, want 1", len(hooks.requests))
			}
		})
	}
	for id := range generated.LinkActions() {
		if !covered[id] {
			t.Errorf("link action %s has no case here", id)
		}
	}
}

// TestLinkSiblingOperationInfoMatchesIDMethod holds each sibling's hooks to
// the OperationInfo its id-addressed method reports, so the two cannot drift.
func TestLinkSiblingOperationInfoMatchesIDMethod(t *testing.T) {
	cases := []struct {
		name   string
		byID   func(context.Context, *AccountClient) error
		byLink func(context.Context, *AccountClient, string) error
		path   string
	}{
		{"Bookmarks.Get", func(ctx context.Context, ac *AccountClient) error { _, err := ac.Bookmarks().Get(ctx, 1); return err },
			func(ctx context.Context, ac *AccountClient, l string) error {
				_, err := ac.Bookmarks().GetByLink(ctx, BookmarkLink(l))
				return err
			}, "/999/my/bookmarks/x"},
		{"Bookmarks.BookmarkReadable", func(ctx context.Context, ac *AccountClient) error { return ac.Bookmarks().BookmarkReadable(ctx, "x") },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.Bookmarks().BookmarkReadableByLink(ctx, BookmarkLink(l))
			}, "/999/my/bookmarks/x"},
		{"Bookmarks.Delete", func(ctx context.Context, ac *AccountClient) error { return ac.Bookmarks().Delete(ctx, 1) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.Bookmarks().DeleteByLink(ctx, BookmarkLink(l))
			}, "/999/my/bookmarks/x"},
		{"MyNotifications.MarkReadableUnread", func(ctx context.Context, ac *AccountClient) error {
			return ac.MyNotifications().MarkReadableUnread(ctx, "x")
		},
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.MyNotifications().MarkReadableUnreadByLink(ctx, UnreadLink(l))
			}, "/999/my/unreads/x"},
		{"MyNotifications.MarkReadableRead", func(ctx context.Context, ac *AccountClient) error {
			return ac.MyNotifications().MarkReadableRead(ctx, "x")
		},
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.MyNotifications().MarkReadableReadByLink(ctx, UnreadLink(l))
			}, "/999/my/unreads/x"},
		{"BubbleUps.Get", func(ctx context.Context, ac *AccountClient) error { _, err := ac.BubbleUps().Get(ctx, 1); return err },
			func(ctx context.Context, ac *AccountClient, l string) error {
				_, err := ac.BubbleUps().GetByLink(ctx, BubbleUpLink(l))
				return err
			}, "/999/buckets/1/recordings/2/bubble_up"},
		{"BubbleUps.Create", func(ctx context.Context, ac *AccountClient) error { return ac.BubbleUps().Create(ctx, 1, nil) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.BubbleUps().CreateByLink(ctx, BubbleUpLink(l), nil)
			}, "/999/buckets/1/recordings/2/bubble_up"},
		{"BubbleUps.Delete", func(ctx context.Context, ac *AccountClient) error { return ac.BubbleUps().Delete(ctx, 1) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.BubbleUps().DeleteByLink(ctx, BubbleUpLink(l))
			}, "/999/buckets/1/recordings/2/bubble_up"},
		{"Projects.Star", func(ctx context.Context, ac *AccountClient) error { return ac.Projects().Star(ctx, 1) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.Projects().StarByLink(ctx, StarLink(l))
			}, "/999/buckets/1/stars"},
		{"Projects.Unstar", func(ctx context.Context, ac *AccountClient) error { return ac.Projects().Unstar(ctx, 1) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.Projects().UnstarByLink(ctx, StarLink(l))
			}, "/999/buckets/1/stars"},
		{"Subscriptions.Get", func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Subscriptions().Get(ctx, 1)
			return err
		},
			func(ctx context.Context, ac *AccountClient, l string) error {
				_, err := ac.Subscriptions().GetByLink(ctx, SubscriptionLink(l))
				return err
			}, "/999/buckets/1/recordings/2/subscription"},
		{"Subscriptions.Subscribe", func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Subscriptions().Subscribe(ctx, 1)
			return err
		},
			func(ctx context.Context, ac *AccountClient, l string) error {
				_, err := ac.Subscriptions().SubscribeByLink(ctx, SubscriptionLink(l))
				return err
			}, "/999/buckets/1/recordings/2/subscription"},
		{"Subscriptions.Update", func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Subscriptions().Update(ctx, 1, &UpdateSubscriptionRequest{Subscriptions: []int64{1}})
			return err
		},
			func(ctx context.Context, ac *AccountClient, l string) error {
				_, err := ac.Subscriptions().UpdateByLink(ctx, SubscriptionLink(l), &UpdateSubscriptionRequest{Subscriptions: []int64{1}})
				return err
			}, "/999/buckets/1/recordings/2/subscription"},
		{"Subscriptions.Unsubscribe", func(ctx context.Context, ac *AccountClient) error { return ac.Subscriptions().Unsubscribe(ctx, 1) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.Subscriptions().UnsubscribeByLink(ctx, SubscriptionLink(l))
			}, "/999/buckets/1/recordings/2/subscription"},
		{"Todos.Complete", func(ctx context.Context, ac *AccountClient) error { return ac.Todos().Complete(ctx, 1) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.Todos().CompleteByLink(ctx, TodoCompletionLink(l))
			}, "/999/todos/1/completion"},
		{"Todos.Uncomplete", func(ctx context.Context, ac *AccountClient) error { return ac.Todos().Uncomplete(ctx, 1) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.Todos().UncompleteByLink(ctx, TodoCompletionLink(l))
			}, "/999/todos/1/completion"},
		{"Subtasks.Complete", func(ctx context.Context, ac *AccountClient) error { return ac.Subtasks().Complete(ctx, 1) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.Subtasks().CompleteByLink(ctx, SubtaskCompletionLink(l))
			}, "/999/subtasks/1/completion"},
		{"Subtasks.Uncomplete", func(ctx context.Context, ac *AccountClient) error { return ac.Subtasks().Uncomplete(ctx, 1) },
			func(ctx context.Context, ac *AccountClient, l string) error {
				return ac.Subtasks().UncompleteByLink(ctx, SubtaskCompletionLink(l))
			}, "/999/subtasks/1/completion"},
	}
	if len(cases) != len(generated.LinkActions()) {
		t.Fatalf("%d cases for %d link actions", len(cases), len(generated.LinkActions()))
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			ls := &linkServer{statuses: []int{http.StatusNotFound}}
			ac, hooks, origin := newLinkTestAccount(t, ls)
			_ = tc.byID(context.Background(), ac)
			_ = tc.byLink(context.Background(), ac, origin+tc.path)
			if len(hooks.starts) != 2 {
				t.Fatalf("operation starts = %d, want 2", len(hooks.starts))
			}
			id, link := hooks.starts[0], hooks.starts[1]
			id.ResourceID, id.ProjectID = 0, 0
			if id != link {
				t.Errorf("ByLink reports %+v, id-addressed method %+v", link, id)
			}
		})
	}
}

// TestLinkSiblingRefusedBeforeHooksAndRequests: a refused link sends nothing
// and fires no operation hook, gate included.
func TestLinkSiblingRefusedBeforeHooksAndRequests(t *testing.T) {
	ls := &linkServer{}
	ac, hooks, origin := newLinkTestAccount(t, ls)
	ctx := context.Background()
	attempts := []error{
		ac.Bookmarks().DeleteByLink(ctx, "https://evil.example.com/999/my/bookmarks/x"),
		ac.Bookmarks().DeleteByLink(ctx, BookmarkLink(origin+"/1234/my/bookmarks/x")),
		ac.Bookmarks().DeleteByLink(ctx, "/999/my/bookmarks/x"),
		ac.MyNotifications().MarkReadableReadByLink(ctx, UnreadLink(origin+"/999/my/bookmarks/x")),
		ac.Todos().CompleteByLink(ctx, TodoCompletionLink(origin+"/999/subtasks/1/completion")),
		ac.Subtasks().CompleteByLink(ctx, SubtaskCompletionLink(origin+"/999/todos/1/completion")),
		ac.Projects().StarByLink(ctx, ""),
	}
	for i, err := range attempts {
		if err == nil {
			t.Errorf("attempt %d: want a usage error", i)
			continue
		}
		assertUsageError(t, err)
	}
	if _, err := ac.Subscriptions().UpdateByLink(ctx, SubscriptionLink(strings.Replace(origin, "127.0.0.1", "localhost", 1)+"/999/buckets/1/recordings/2/subscription"), &UpdateSubscriptionRequest{Subscriptions: []int64{1}}); err == nil {
		t.Error("a link on another host spelling of the origin was accepted")
	}
	if len(ls.requests) != 0 {
		t.Errorf("requests = %d, want 0", len(ls.requests))
	}
	if len(hooks.gates)+len(hooks.starts)+len(hooks.ends)+len(hooks.requests) != 0 {
		t.Errorf("hooks fired for refused links: gate %d, start %d, end %d, request %d", len(hooks.gates), len(hooks.starts), len(hooks.ends), len(hooks.requests))
	}
}

// TestLinkSiblingSendsEncodedSlashAsWritten: an sgid's %2F (and %2B) reach
// the server as written — one segment, neither decoded to "/" nor
// re-encoded to %252F — on the first attempt and on a retry.
func TestLinkSiblingSendsEncodedSlashAsWritten(t *testing.T) {
	const path = "/999/my/unreads/BAh7BkkiCGdpZAY6BkVU%2Fx%2Bq--9f8e.json"
	var mu sync.Mutex
	var raw []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		raw = append(raw, r.RequestURI)
		n := len(raw)
		mu.Unlock()
		if n == 1 {
			w.WriteHeader(http.StatusServiceUnavailable)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	}))
	t.Cleanup(server.Close)
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	ac := NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond), WithMaxJitter(0)).ForAccount("999")
	if err := ac.MyNotifications().MarkReadableReadByLink(context.Background(), UnreadLink(server.URL+path)); err != nil {
		t.Fatalf("MarkReadableReadByLink: %v", err)
	}
	if len(raw) != 2 {
		t.Fatalf("requests = %d, want 2 (one retry)", len(raw))
	}
	for i, got := range raw {
		if got != path {
			t.Errorf("attempt %d request-target = %q, want %q", i+1, got, path)
		}
	}
}

// TestLinkSiblingRetriesToTheSameLink: an idempotent operation's retry on 503
// goes to the same link, body included.
func TestLinkSiblingRetriesToTheSameLink(t *testing.T) {
	ls := &linkServer{statuses: []int{http.StatusServiceUnavailable, http.StatusNoContent}}
	ac, hooks, origin := newLinkTestAccount(t, ls)
	at := "now"
	if err := ac.BubbleUps().CreateByLink(context.Background(), BubbleUpLink(origin+"/999/my/readings/77/bubble_up.json"), &at); err != nil {
		t.Fatalf("CreateByLink: %v", err)
	}
	if len(ls.requests) != 2 {
		t.Fatalf("requests = %d, want 2 (one retry)", len(ls.requests))
	}
	for i, r := range ls.requests {
		if r.method != "POST" || r.path != "/999/my/readings/77/bubble_up.json" || r.rawQuery != "" || r.body["at"] != "now" {
			t.Errorf("attempt %d sent %s %s?%s %v", i+1, r.method, r.path, r.rawQuery, r.body)
		}
	}
	// Request hooks see each attempt; the operation hooks see one operation.
	if len(hooks.requests) != 2 || len(hooks.starts) != 1 {
		t.Errorf("request hooks = %d, operation starts = %d; want 2 and 1", len(hooks.requests), len(hooks.starts))
	}

	// The id-addressed method retries the same way, and reports it to the
	// hooks the same way. (The generated retry loop reports each attempt to
	// OnRequestStart and does not call OnRetry on either path.)
	idServer := &linkServer{statuses: []int{http.StatusServiceUnavailable, http.StatusNoContent}}
	idAccount, idHooks, _ := newLinkTestAccount(t, idServer)
	if err := idAccount.BubbleUps().Create(context.Background(), 77, &at); err != nil {
		t.Fatalf("Create: %v", err)
	}
	if len(idServer.requests) != len(ls.requests) || idHooks.retries != hooks.retries || len(idHooks.requests) != len(hooks.requests) {
		t.Errorf("id path: %d requests, %d OnRetry, %d request hooks; link path: %d, %d, %d",
			len(idServer.requests), idHooks.retries, len(idHooks.requests), len(ls.requests), hooks.retries, len(hooks.requests))
	}

	// The retry ceiling is the operation's: CompleteTodo declares 3 attempts.
	ls2 := &linkServer{statuses: []int{http.StatusServiceUnavailable}}
	ac2, _, origin2 := newLinkTestAccount(t, ls2)
	err := ac2.Todos().CompleteByLink(context.Background(), TodoCompletionLink(origin2+"/999/todos/1/completion.json"))
	if err == nil {
		t.Fatal("want an error after exhausting retries")
	}
	if ceiling, _ := generated.GetOperationRetryMax("CompleteTodo"); len(ls2.requests) != ceiling {
		t.Errorf("attempts = %d, want CompleteTodo's ceiling %d", len(ls2.requests), ceiling)
	}
}

// TestLinkSiblingErrorMapping: an error response maps as the operation's does.
func TestLinkSiblingErrorMapping(t *testing.T) {
	for status, code := range map[int]string{http.StatusNotFound: CodeNotFound, http.StatusForbidden: CodeForbidden, http.StatusUnauthorized: CodeAuth} {
		ls := &linkServer{statuses: []int{status}}
		ac, _, origin := newLinkTestAccount(t, ls)
		err := ac.Projects().StarByLink(context.Background(), StarLink(origin+"/999/buckets/5/stars.json"))
		var e *Error
		if !errors.As(err, &e) || e.Code != code {
			t.Errorf("status %d: got %v, want code %s", status, err, code)
		}
	}
}

// TestLinkSiblingAppHostRewrite drives a GetMessage-style subscription_url on
// the app host through a client configured for the production API host: it
// is sent to the API origin, path kept, with the credential.
func TestLinkSiblingAppHostRewrite(t *testing.T) {
	var mu sync.Mutex
	var sent []*http.Request
	transport := roundTripFunc(func(r *http.Request) (*http.Response, error) {
		mu.Lock()
		sent = append(sent, r)
		mu.Unlock()
		return &http.Response{StatusCode: http.StatusNoContent, Body: http.NoBody, Header: http.Header{}, Request: r}, nil
	})
	cfg := DefaultConfig()
	cfg.BaseURL = "https://3.basecampapi.com"
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}, WithTransport(transport))
	ac := client.ForAccount("999")
	msg := Message{SubscriptionURL: "https://app.basecamp.com/999/buckets/5/recordings/42/subscription"}
	if err := ac.Subscriptions().UnsubscribeByLink(context.Background(), msg.SubscriptionLink()); err != nil {
		t.Fatalf("UnsubscribeByLink: %v", err)
	}
	if len(sent) != 1 {
		t.Fatalf("requests = %d, want 1", len(sent))
	}
	if got := sent[0].URL.String(); got != "https://3.basecampapi.com/999/buckets/5/recordings/42/subscription" {
		t.Errorf("sent to %s", got)
	}
	if sent[0].Method != http.MethodDelete || sent[0].Header.Get("Authorization") != "Bearer test-token" {
		t.Errorf("sent %s with Authorization %q", sent[0].Method, sent[0].Header.Get("Authorization"))
	}
	for _, link := range []string{"https://evil.basecamp.com/999/buckets/5/recordings/42/subscription", "http://3.basecamp.com/999/buckets/5/recordings/42/subscription"} {
		if err := ac.Subscriptions().UnsubscribeByLink(context.Background(), SubscriptionLink(link)); err == nil {
			t.Errorf("%s was accepted", link)
		}
	}
	if len(sent) != 1 {
		t.Errorf("refused links sent %d requests", len(sent)-1)
	}
}

type roundTripFunc func(*http.Request) (*http.Response, error)

func (f roundTripFunc) RoundTrip(r *http.Request) (*http.Response, error) { return f(r) }

// TestLinkSiblingMethodsTakeTheirKind holds each ByLink method's link
// parameter to the kind its operation's x-basecamp-link-action names. With
// distinct named types, passing another kind's link does not compile; this
// test is what keeps each method's parameter the right one of them.
func TestLinkSiblingMethodsTakeTheirKind(t *testing.T) {
	ac := NewClient(DefaultConfig(), &StaticTokenProvider{Token: "t"}).ForAccount("999")
	siblings := map[string]any{
		"GetBookmark":        ac.Bookmarks().GetByLink,
		"BookmarkReadable":   ac.Bookmarks().BookmarkReadableByLink,
		"DeleteBookmark":     ac.Bookmarks().DeleteByLink,
		"MarkReadableUnread": ac.MyNotifications().MarkReadableUnreadByLink,
		"MarkReadableRead":   ac.MyNotifications().MarkReadableReadByLink,
		"GetBubbleUp":        ac.BubbleUps().GetByLink,
		"CreateBubbleUp":     ac.BubbleUps().CreateByLink,
		"DeleteBubbleUp":     ac.BubbleUps().DeleteByLink,
		"StarBucket":         ac.Projects().StarByLink,
		"UnstarBucket":       ac.Projects().UnstarByLink,
		"GetSubscription":    ac.Subscriptions().GetByLink,
		"Subscribe":          ac.Subscriptions().SubscribeByLink,
		"UpdateSubscription": ac.Subscriptions().UpdateByLink,
		"Unsubscribe":        ac.Subscriptions().UnsubscribeByLink,
		"CompleteTodo":       ac.Todos().CompleteByLink,
		"UncompleteTodo":     ac.Todos().UncompleteByLink,
		"CompleteSubtask":    ac.Subtasks().CompleteByLink,
		"UncompleteSubtask":  ac.Subtasks().UncompleteByLink,
	}
	actions := generated.LinkActions()
	if len(siblings) != len(actions) {
		t.Errorf("%d siblings for %d link actions", len(siblings), len(actions))
	}
	kinds := map[string]bool{}
	for id, action := range actions {
		kinds[action.Kind] = true
		fn, ok := siblings[id]
		if !ok {
			t.Errorf("no ByLink sibling for %s", id)
			continue
		}
		param := reflect.TypeOf(fn).In(1)
		if param.Name() != action.Kind+"Link" || param.Kind() != reflect.String || param.PkgPath() != reflect.TypeOf(Error{}).PkgPath() {
			t.Errorf("%s sibling takes %v, want basecamp.%sLink", id, param, action.Kind)
		}
	}
	if len(kinds) != 7 {
		t.Errorf("link kinds = %v; a new kind needs a %sLink type here", kinds, "<Kind>")
	}
}

// TestLinkRefusalKeepsSecretsOut: a refused link's userinfo or query never
// reaches the error, its message or anything it wraps (SPEC §24, §9).
func TestLinkRefusalKeepsSecretsOut(t *testing.T) {
	ls := &linkServer{}
	ac, hooks, origin := newLinkTestAccount(t, ls)
	host := strings.TrimPrefix(origin, "http://")
	links := []string{
		"https://user:s3cr3t@" + host + "/999/my/bookmarks/x.json",
		"http://user:s3cr3t@" + host + "/999/my/bookmarks/x.json",
		origin + "/999/my/bookmarks/x.json?token=s3cr3t",
		origin + "/999/my/bookmarks/x.json#s3cr3t",
		"https://evil.example.com/999/my/bookmarks/x.json?token=s3cr3t",
		origin + "/999/my/bookmarks/x y.json?token=s3cr3t",
		origin + "/999/my/unreads/x.json?token=s3cr3t",
	}
	for _, link := range links {
		err := ac.Bookmarks().DeleteByLink(context.Background(), BookmarkLink(link))
		if err == nil {
			t.Errorf("%q was accepted", link)
			continue
		}
		assertUsageError(t, err)
		for e := err; e != nil; e = errors.Unwrap(e) {
			if strings.Contains(e.Error(), "s3cr3t") || strings.Contains(fmt.Sprintf("%+v", e), "s3cr3t") {
				t.Errorf("refusing %q leaked the secret: %v", link, e)
			}
		}
		var be *Error
		if errors.As(err, &be) && strings.Contains(be.Hint, "s3cr3t") {
			t.Errorf("refusing %q leaked the secret in its hint", link)
		}
	}
	if len(ls.requests) != 0 || len(hooks.starts) != 0 {
		t.Errorf("requests = %d, operation starts = %d; want 0 and 0", len(ls.requests), len(hooks.starts))
	}
}
