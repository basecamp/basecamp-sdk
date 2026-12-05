package basecamp

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"reflect"
	"strings"
	"sync"
	"testing"
	"time"
)

// Link siblings under the request executor (SPEC §24 over SPEC §13): a ByLink
// call reaches the executor through the generated operation's own call, so it
// carries what its id-addressed twin carries, and a refused link reaches it
// never.

type linkCtxKey struct{}

func linkExecutorAccount(t *testing.T, e Executor, hooks Hooks) (*Client, *AccountClient) {
	t.Helper()
	opts := []ClientOption{WithExecutor(e)}
	if hooks != nil {
		opts = append(opts, WithHooks(hooks))
	}
	c := NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, nil, opts...)
	return c, c.ForAccount("999")
}

// TestLinkSiblingCarriesRequestOptionsToExecutor: per-call request options
// and an opaque context value reach the executor on a ByLink call, and the
// ExecutorRequest equals the id-addressed twin's in everything but the URL:
// operation id, idempotency, retry policy, operation info, headers, body.
func TestLinkSiblingCarriesRequestOptionsToExecutor(t *testing.T) {
	const api = "https://3.basecampapi.com"
	subscription := `{"subscribed":true,"count":1,"url":"` + api + `/999/buckets/5/recordings/42/subscription.json","subscribers":[]}`
	at := "tomorrow"
	cases := []struct {
		name     string
		response string
		byLink   func(ctx context.Context, ac *AccountClient) error
		byID     func(ctx context.Context, ac *AccountClient) error
	}{
		{"GetBookmark", `{"bookmarked":true}`,
			func(ctx context.Context, ac *AccountClient) error {
				_, err := ac.Bookmarks().GetByLink(ctx, BookmarkLink(api+"/999/my/bookmarks/BAh7--0a1b.json"))
				return err
			},
			func(ctx context.Context, ac *AccountClient) error {
				_, err := ac.Bookmarks().Get(ctx, 42)
				return err
			}},
		{"CreateBubbleUp", "",
			func(ctx context.Context, ac *AccountClient) error {
				return ac.BubbleUps().CreateByLink(ctx, BubbleUpLink(api+"/999/buckets/5/recordings/42/bubble_up.json"), &at)
			},
			func(ctx context.Context, ac *AccountClient) error {
				return ac.BubbleUps().Create(ctx, 42, &at)
			}},
		{"UpdateSubscription", subscription,
			func(ctx context.Context, ac *AccountClient) error {
				_, err := ac.Subscriptions().UpdateByLink(ctx, SubscriptionLink(api+"/999/buckets/5/recordings/42/subscription.json"), &UpdateSubscriptionRequest{Subscriptions: []int64{7}})
				return err
			},
			func(ctx context.Context, ac *AccountClient) error {
				_, err := ac.Subscriptions().Update(ctx, 42, &UpdateSubscriptionRequest{Subscriptions: []int64{7}})
				return err
			}},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			run := func(call func(context.Context, *AccountClient) error) (*fakeExecutor, context.Context) {
				status := http.StatusNoContent
				if tc.response != "" {
					status = http.StatusOK
				}
				f := &fakeExecutor{respond: always(status, tc.response)} //nolint:bodyclose // the SDK under test closes each answer
				_, ac := linkExecutorAccount(t, f, nil)
				ctx := context.WithValue(context.Background(), linkCtxKey{}, "opaque-42")
				ctx = WithRequestOptions(ctx, RequestOptions{Header: http.Header{
					"X-Request-Tag": {"sync-42"},
					"Cache-Control": {"max-age=60"},
				}})
				if err := call(ctx, ac); err != nil {
					t.Fatalf("call: %v", err)
				}
				if f.count() != 1 {
					t.Fatalf("Execute calls = %d, want 1", f.count())
				}
				return f, f.ctxs[0]
			}
			link, linkCtx := run(tc.byLink)
			id, _ := run(tc.byID)
			lr, ir := link.reqs[0], id.reqs[0]

			if lr.OperationID != tc.name {
				t.Errorf("OperationID = %q, want %q", lr.OperationID, tc.name)
			}
			if got := lr.RequestOptions.Header.Get("X-Request-Tag"); got != "sync-42" {
				t.Errorf("RequestOptions X-Request-Tag = %q", got)
			}
			if got := lr.Header.Get("X-Request-Tag"); got != "sync-42" {
				t.Errorf("header X-Request-Tag = %q", got)
			}
			if got := lr.Header.Get("Cache-Control"); got != "max-age=60" {
				t.Errorf("header Cache-Control = %q", got)
			}
			if lr.Header.Get("Authorization") != "" {
				t.Error("an executor request carries Authorization")
			}
			if v, _ := linkCtx.Value(linkCtxKey{}).(string); v != "opaque-42" {
				t.Errorf("opaque context value = %q, want it carried to Execute", v)
			}

			// Everything but the URL, and the ids an id-addressed call names.
			if lr.Method != ir.Method || lr.OperationID != ir.OperationID || lr.Idempotent != ir.Idempotent {
				t.Errorf("link %s %s idempotent=%v; id %s %s idempotent=%v", lr.Method, lr.OperationID, lr.Idempotent, ir.Method, ir.OperationID, ir.Idempotent)
			}
			if !reflect.DeepEqual(lr.RetryPolicy, ir.RetryPolicy) {
				t.Errorf("RetryPolicy: link %+v, id %+v", lr.RetryPolicy, ir.RetryPolicy)
			}
			if !reflect.DeepEqual(lr.RequestOptions, ir.RequestOptions) {
				t.Errorf("RequestOptions: link %+v, id %+v", lr.RequestOptions, ir.RequestOptions)
			}
			if !reflect.DeepEqual(lr.Header, ir.Header) {
				t.Errorf("Header: link %v, id %v", lr.Header, ir.Header)
			}
			if !reflect.DeepEqual(link.bodies[0], id.bodies[0]) {
				t.Errorf("body: link %q, id %q", link.bodies[0], id.bodies[0])
			}
			lo, idOp := lr.Operation, ir.Operation
			if lo.Service != idOp.Service || lo.Operation != idOp.Operation || lo.ResourceType != idOp.ResourceType || lo.IsMutation != idOp.IsMutation || lo.Service == "" {
				t.Errorf("Operation: link %+v, id %+v", lo, idOp)
			}
			if lo.ProjectID != 0 || lo.ResourceID != 0 {
				t.Errorf("a link names no ids, got %+v", lo)
			}
		})
	}
}

// TestLinkSiblingCacheOnlyReadUnderExecutor: a cache-only ByLink read is the
// executor's to answer, and its miss maps as any operation's does.
func TestLinkSiblingCacheOnlyReadUnderExecutor(t *testing.T) {
	f := &fakeExecutor{respond: func(int, *ExecutorRequest) (*http.Response, error) { return nil, ErrCacheMiss }}
	_, ac := linkExecutorAccount(t, f, nil)
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Cache-Control": {"only-if-cached"}}})
	_, err := ac.Bookmarks().GetByLink(ctx, BookmarkLink("https://3.basecampapi.com/999/my/bookmarks/BAh7--0a1b.json"))
	if e := asError(t, err); e.Code != CodeCacheMiss {
		t.Errorf("code = %s, want %s", e.Code, CodeCacheMiss)
	}
	if f.count() != 1 {
		t.Errorf("Execute calls = %d, want 1 (no resend)", f.count())
	}
}

// TestLinkSiblingRefusedNeverReachesExecutor: a refused link calls the
// executor zero times and fires no hook, whether the service layer's §24
// validation refuses it or, called directly, the generated AtURL method's
// origin check does.
func TestLinkSiblingRefusedNeverReachesExecutor(t *testing.T) {
	f := &fakeExecutor{respond: always(http.StatusNoContent, "")} //nolint:bodyclose // the SDK under test closes each answer
	hooks := &opRecordingHooks{}
	c, ac := linkExecutorAccount(t, f, hooks)
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"X-Request-Tag": {"t"}}})
	const api = "https://3.basecampapi.com"
	refused := []error{
		ac.Bookmarks().DeleteByLink(ctx, "https://evil.example.com/999/my/bookmarks/x"),
		ac.Bookmarks().DeleteByLink(ctx, BookmarkLink(api+"/1234/my/bookmarks/x")),
		ac.Bookmarks().DeleteByLink(ctx, BookmarkLink(api+"/999/my/bookmarks/x?sig=secret")),
		ac.MyNotifications().MarkReadableReadByLink(ctx, UnreadLink(api+"/999/my/bookmarks/x")),
		ac.Todos().CompleteByLink(ctx, TodoCompletionLink(api+"/999/todos/1%2F2/completion.json")),
		ac.Projects().StarByLink(ctx, ""),
	}
	for i, err := range refused {
		if err == nil {
			t.Errorf("link %d accepted", i)
			continue
		}
		assertUsageError(t, err)
	}
	if _, err := c.gen.DeleteBookmarkAtURLWithResponse(ctx, "https://evil.example.com/999/my/bookmarks/x"); err == nil {
		t.Error("generated AtURL accepted a foreign origin")
	}
	if f.count() != 0 {
		t.Errorf("Execute calls = %d, want 0", f.count())
	}
	if n := len(hooks.gates) + len(hooks.starts) + len(hooks.ends) + len(hooks.requests); n != 0 {
		t.Errorf("hooks fired %d times for refused links", n)
	}
}

// encodedSlashLinkCase reads links.json's encoded-slash case, so the link
// tested here is the conformance suite's, not a copy.
func encodedSlashLinkCase(t *testing.T) (link, path string) {
	t.Helper()
	raw, err := os.ReadFile("../../../conformance/tests/links.json")
	if err != nil {
		t.Fatalf("read links.json: %v", err)
	}
	var cases []struct {
		Name       string `json:"name"`
		Link       string `json:"link"`
		Assertions []struct {
			Type     string `json:"type"`
			Expected any    `json:"expected"`
		} `json:"assertions"`
	}
	if err := json.Unmarshal(raw, &cases); err != nil {
		t.Fatalf("parse links.json: %v", err)
	}
	for _, tc := range cases {
		if !strings.Contains(tc.Name, "encoded slash is sent as one segment") {
			continue
		}
		for _, a := range tc.Assertions {
			if p, ok := a.Expected.(string); ok && a.Type == "requestPath" {
				return tc.Link, p
			}
		}
	}
	t.Fatal("links.json has no encoded-slash case with a requestPath")
	return "", ""
}

// TestLinkSiblingEncodedSlashReachesExecutorAsWritten: the link's path, %2F
// and all, is the executor's request URL byte for byte, and the default
// executor sends it to the wire unchanged.
func TestLinkSiblingEncodedSlashReachesExecutorAsWritten(t *testing.T) {
	link, want := encodedSlashLinkCase(t)
	if !strings.Contains(want, "%2F") {
		t.Fatalf("fixture path %q holds no encoded slash", want)
	}

	t.Run("app executor", func(t *testing.T) {
		f := &fakeExecutor{respond: always(http.StatusOK, "")} //nolint:bodyclose // the SDK under test closes each answer
		_, ac := linkExecutorAccount(t, f, nil)
		full := strings.ReplaceAll(link, "{origin}", "https://3.basecampapi.com")
		if err := ac.MyNotifications().MarkReadableReadByLink(context.Background(), UnreadLink(full)); err != nil {
			t.Fatalf("MarkReadableReadByLink: %v", err)
		}
		if f.count() != 1 {
			t.Fatalf("Execute calls = %d, want 1", f.count())
		}
		u := f.reqs[0].URL
		if got := u.EscapedPath(); got != want {
			t.Errorf("executor URL path = %q, want %q", got, want)
		}
		if got := u.String(); got != full {
			t.Errorf("executor URL = %q, want %q", got, full)
		}
	})

	t.Run("default executor", func(t *testing.T) {
		var mu sync.Mutex
		var targets, auths []string
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			mu.Lock()
			targets = append(targets, r.RequestURI)
			auths = append(auths, r.Header.Get("Authorization"))
			mu.Unlock()
			w.WriteHeader(http.StatusOK)
		}))
		t.Cleanup(server.Close)
		cfg := &Config{BaseURL: server.URL}
		def := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "tok"})
		var seen []string
		rec := ExecutorFunc(func(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
			seen = append(seen, req.URL.String())
			return def.Execute(ctx, req)
		})
		ac := NewClient(cfg, nil, WithExecutor(rec)).ForAccount("999")
		full := strings.ReplaceAll(link, "{origin}", server.URL)
		if err := ac.MyNotifications().MarkReadableReadByLink(context.Background(), UnreadLink(full)); err != nil {
			t.Fatalf("MarkReadableReadByLink: %v", err)
		}
		if len(seen) != 1 || seen[0] != full {
			t.Errorf("executor saw %q, want [%q]", seen, full)
		}
		if len(targets) != 1 || targets[0] != want {
			t.Errorf("wire request-target = %q, want [%q]", targets, want)
		}
		if len(auths) != 1 || auths[0] != "Bearer tok" {
			t.Errorf("Authorization = %q, want the default executor's", auths)
		}
	})
}

// TestLinkSiblingCrossOriginRedirectDropsCredentials: on the default stack a
// ByLink request that is redirected off the API origin carries neither the
// credential nor the caller's request-option headers there (SPEC §13
// "Redirect Handling"), as any operation's does.
func TestLinkSiblingCrossOriginRedirectDropsCredentials(t *testing.T) {
	var mu sync.Mutex
	var foreign http.Header
	other := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		foreign = r.Header.Clone()
		mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"bookmarked":true}`))
	}))
	t.Cleanup(other.Close)
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("Authorization") == "" || r.Header.Get("X-Request-Tag") != "t" {
			t.Errorf("first hop lacks the credential or caller header: %v", r.Header)
		}
		http.Redirect(w, r, other.URL+"/elsewhere", http.StatusTemporaryRedirect)
	}))
	t.Cleanup(api.Close)
	cfg := DefaultConfig()
	cfg.BaseURL = api.URL
	ac := NewClient(cfg, &StaticTokenProvider{Token: "tok"}, WithMaxRetries(1)).ForAccount("999")
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"X-Request-Tag": {"t"}}})
	if _, err := ac.Bookmarks().GetByLink(ctx, BookmarkLink(api.URL+"/999/my/bookmarks/BAh7.json")); err != nil {
		t.Fatalf("GetByLink: %v", err)
	}
	if foreign == nil {
		t.Fatal("the redirect was not followed")
	}
	if foreign.Get("Authorization") != "" || foreign.Get("X-Request-Tag") != "" {
		t.Errorf("cross-origin hop carried %v", foreign)
	}
}

// TestLinkSiblingETagCacheIsGETOnly: on the default stack the ETag cache
// revalidates a GET sibling and never touches a mutating one, as for any
// operation.
func TestLinkSiblingETagCacheIsGETOnly(t *testing.T) {
	var mu sync.Mutex
	var conditional []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		conditional = append(conditional, r.Method+" "+r.Header.Get("If-None-Match"))
		mu.Unlock()
		if r.Method != http.MethodGet {
			w.Header().Set("ETag", `"put"`)
			w.WriteHeader(http.StatusNoContent)
			return
		}
		if r.Header.Get("If-None-Match") == `"v1"` {
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("ETag", `"v1"`)
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"bookmarked":true}`))
	}))
	t.Cleanup(server.Close)
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	ac := NewClient(cfg, &StaticTokenProvider{Token: "tok"}, WithCache(NewCache(t.TempDir())), WithBaseDelay(time.Millisecond)).ForAccount("999")
	link := BookmarkLink(server.URL + "/999/my/bookmarks/BAh7.json")
	ctx := context.Background()
	for i := range 2 {
		got, err := ac.Bookmarks().GetByLink(ctx, link)
		if err != nil || !got {
			t.Fatalf("GetByLink %d: %v %v", i, got, err)
		}
	}
	for i := range 2 {
		if err := ac.Bookmarks().BookmarkReadableByLink(ctx, link); err != nil {
			t.Fatalf("BookmarkReadableByLink %d: %v", i, err)
		}
	}
	want := []string{"GET ", `GET "v1"`, "PUT ", "PUT "}
	if !reflect.DeepEqual(conditional, want) {
		t.Errorf("requests = %q, want %q", conditional, want)
	}
}
