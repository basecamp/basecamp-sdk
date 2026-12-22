package basecamp

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"
)

// SPEC §13 "Read-Your-Writes Tokens" and "Idempotency Keys": what the
// conformance fixtures cannot reach (a clock, overlapping calls, a 401 replay,
// several account clients, a walk).

const rywProjectBody = `{"id": 7, "status": "active", "created_at": "2025-01-01T00:00:00Z", ` +
	`"updated_at": "2025-01-01T00:00:00Z", "name": "P"}`

func rywClient(t *testing.T, h http.HandlerFunc) (*Client, *httptest.Server) {
	t.Helper()
	srv := httptest.NewServer(h)
	t.Cleanup(srv.Close)
	return NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"},
		WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond)), srv
}

func isUsage(err error) bool {
	var e *Error
	return errors.As(err, &e) && e.Code == CodeUsage
}

func TestFreshAfterJar_ExpiresFifteenSecondsAfterArrival(t *testing.T) {
	now := time.Unix(1_000_000, 0)
	jar := newFreshAfterJar()
	jar.now = func() time.Time { return now }
	if err := jar.Absorb("v1.a"); err != nil {
		t.Fatal(err)
	}
	now = now.Add(10 * time.Second)
	if err := jar.Absorb("v1.b"); err != nil {
		t.Fatal(err)
	}
	now = now.Add(4*time.Second + 999*time.Millisecond)
	if got := jar.Tokens(); strings.Join(got, ",") != "v1.a,v1.b" {
		t.Fatalf("at 14.999 s: %q, want both", got)
	}
	now = now.Add(time.Millisecond)
	if got := jar.Tokens(); strings.Join(got, ",") != "v1.b" {
		t.Fatalf("at 15 s: %q, want only the newer", got)
	}
	if got := jar.header(); got != "v1.b" {
		t.Fatalf("header %q, want v1.b", got)
	}
	now = now.Add(10 * time.Second)
	if got := jar.Tokens(); len(got) != 0 {
		t.Fatalf("at 25 s: %q, want none", got)
	}
}

func TestFreshAfterJar_KeepsTheNewestFour(t *testing.T) {
	jar := newFreshAfterJar()
	for i := 1; i <= 5; i++ {
		if err := jar.Absorb(fmt.Sprintf("v1.t%d", i)); err != nil {
			t.Fatal(err)
		}
	}
	if got := strings.Join(jar.Tokens(), ","); got != "v1.t2,v1.t3,v1.t4,v1.t5" {
		t.Fatalf("tokens %q, want the newest four oldest first", got)
	}
}

func TestFreshAfterJar_HeaderDropsTheOldestPast2048Bytes(t *testing.T) {
	tokens := make([]string, 0, 4)
	for _, c := range "abcd" {
		tokens = append(tokens, strings.Repeat(string(c), freshAfterMaxTokenLength))
	}
	var sent []string
	client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
		sent = r.Header.Values("Fresh-After")
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, rywProjectBody)
	})
	for _, tok := range tokens {
		if err := client.FreshAfter().Absorb(tok); err != nil {
			t.Fatal(err)
		}
	}
	// Four 512-byte tokens joined are 2,054 bytes: the oldest is left off.
	if _, err := client.ForAccount("1").Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	want := strings.Join(tokens[1:], ", ")
	if len(sent) != 1 || sent[0] != want {
		t.Fatalf("Fresh-After %d values, want the newest three joined (%d bytes)", len(sent), len(want))
	}
	if len(client.FreshAfter().Tokens()) != 4 {
		t.Fatalf("the jar dropped a token the header left off")
	}
}

func TestFreshAfterJar_AbsorbTokensClear(t *testing.T) {
	client := NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, &StaticTokenProvider{Token: "t"})
	jar := client.FreshAfter()
	if jar == nil || client.ForAccount("1").FreshAfter() != jar || client.ForAccount("2").FreshAfter() != jar {
		t.Fatal("account clients do not share the client's jar")
	}
	for _, bad := range []string{"", "has space", "comma,separated", "quoted\"", strings.Repeat("a", 513), "v1.é"} {
		if err := jar.Absorb(bad); !isUsage(err) {
			t.Errorf("Absorb(%q) = %v, want a usage error", bad, err)
		}
	}
	if len(jar.Tokens()) != 0 {
		t.Fatalf("a refused token was kept: %q", jar.Tokens())
	}
	for _, good := range []string{"v1.a", "v1.b", "v1.a", strings.Repeat("Z", 512)} {
		if err := jar.Absorb(good); err != nil {
			t.Fatalf("Absorb(%q) = %v", good[:min(len(good), 8)], err)
		}
	}
	if got := jar.Tokens(); len(got) != 3 || got[0] != "v1.b" || got[1] != "v1.a" {
		t.Fatalf("tokens %q: an absorbed duplicate replaces its older copy", got)
	}
	jar.Clear()
	if got := jar.Tokens(); len(got) != 0 {
		t.Fatalf("after Clear: %q", got)
	}
}

func TestFreshAfter_OverlappingWritesAnsweredInReverseKeepBoth(t *testing.T) {
	release := make(chan struct{})
	firstArrived := make(chan struct{})
	client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		w.Header().Set("Content-Type", "application/json")
		switch r.URL.Path {
		case "/1/projects/1.json":
			close(firstArrived)
			<-release
			w.Header().Set("Fresh-After", "v1.first")
		case "/1/projects/2.json":
			w.Header().Set("Fresh-After", "v1.second")
		}
		_, _ = io.WriteString(w, rywProjectBody)
	})
	projects := client.ForAccount("1").Projects()
	errs := make(chan error, 1)
	go func() {
		_, err := projects.Update(context.Background(), 1, &UpdateProjectRequest{Name: "P"})
		errs <- err
	}()
	<-firstArrived
	if _, err := projects.Update(context.Background(), 2, &UpdateProjectRequest{Name: "P"}); err != nil {
		t.Fatal(err)
	}
	close(release)
	if err := <-errs; err != nil {
		t.Fatal(err)
	}
	// The first write's answer arrived last; a newer token replaces nothing.
	if got := strings.Join(client.FreshAfter().Tokens(), ","); got != "v1.second,v1.first" {
		t.Fatalf("tokens %q, want both, in arrival order", got)
	}

	// A write sent after both arrived replaces neither: a token names only the
	// writes its minting primary had made, so it need not cover theirs.
	client2, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Fresh-After", "v1.third")
		_, _ = io.WriteString(w, rywProjectBody)
	})
	_ = client2.FreshAfter().Absorb("v1.first")
	_ = client2.FreshAfter().Absorb("v1.second")
	if _, err := client2.ForAccount("1").Projects().Update(context.Background(), 3, &UpdateProjectRequest{Name: "P"}); err != nil {
		t.Fatal(err)
	}
	if got := strings.Join(client2.FreshAfter().Tokens(), ","); got != "v1.first,v1.second,v1.third" {
		t.Fatalf("tokens %q, want all three, oldest first", got)
	}
}

func TestFreshAfter_CacheOnlyReadIsNeverCaptured(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Header.Get("If-None-Match") != "" {
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("ETag", `"p7"`)
		w.Header().Set("Fresh-After", "v1.stored")
		w.Header().Set("Freshness", "fresh")
		_, _ = io.WriteString(w, rywProjectBody)
	}))
	defer srv.Close()
	client := NewClient(&Config{BaseURL: srv.URL, CacheEnabled: true, CacheDir: t.TempDir()}, &StaticTokenProvider{Token: "t"})
	projects := client.ForAccount("1").Projects()
	if _, err := projects.Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	if got := client.FreshAfter().Tokens(); len(got) != 1 {
		t.Fatalf("the networked read's token was not captured: %q", got)
	}
	client.FreshAfter().Clear()
	ctx := WithRequestOptions(context.Background(), RequestOptions{CachePolicy: CachePolicyCacheOnly})
	if _, err := projects.Get(ctx, 7); err != nil {
		t.Fatalf("cache-only read: %v", err)
	}
	if got := client.FreshAfter().Tokens(); len(got) != 0 {
		t.Fatalf("a cache-only read's stored Fresh-After was captured: %q", got)
	}
}

func TestIdempotencyKey_CallerKeySentAsGivenUnlessNoHeaderCanCarryIt(t *testing.T) {
	var sent []string
	client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
		sent = append(sent, r.Header.Get("Idempotency-Key"))
		w.Header().Set("Content-Type", "application/json")
		_, _ = io.WriteString(w, rywProjectBody)
	})
	withKey := func(v string) context.Context {
		return WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"idempotency-key": {v}}})
	}
	for _, bad := range []string{"", strings.Repeat("a", 258), "tab\there", "nul\x00", "del\x7f", "caf\u00e9"} {
		if _, err := client.ForAccount("1").Projects().Get(withKey(bad), 7); !isUsage(err) {
			t.Errorf("key %q: %v, want usage", bad, err)
		}
	}
	// A key header with no value or several would pass the caller off as
	// keyed (no key minted) while the request carries no single key.
	for _, values := range [][]string{nil, {}, {"key-a", "key-b"}} {
		ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Idempotency-Key": values}})
		if _, err := client.ForAccount("1").Projects().Get(ctx, 7); !isUsage(err) {
			t.Errorf("key values %q: %v, want usage", values, err)
		}
	}
	if len(sent) != 0 {
		t.Fatalf("%d refused requests were sent", len(sent))
	}
	good := []string{"key-4", `"quoted"`, `"a\\b"`, `"`, strings.Repeat("a", 257), "00000000-0000-4000-8000-000000000002"}
	for _, v := range good {
		if _, err := client.ForAccount("1").Projects().Get(withKey(v), 7); err != nil {
			t.Fatalf("key %q: %v", v, err)
		}
	}
	if strings.Join(sent, "|") != strings.Join(good, "|") {
		t.Fatalf("keys sent %q, want each exactly as given", sent)
	}
}

func TestFreshnessRequire_WalkFailsOnTheFirstNonFreshPage(t *testing.T) {
	for _, staleAt := range []int{1, 2} {
		t.Run(fmt.Sprintf("page %d", staleAt), func(t *testing.T) {
			var srvURL string
			pages := 0
			client, srv := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
				pages++
				page := 1
				_, _ = fmt.Sscan(r.URL.Query().Get("page"), &page)
				if page < 3 {
					w.Header().Set("Link", fmt.Sprintf(`<%s/1/projects.json?page=%d>; rel="next"`, srvURL, page+1))
				}
				if page == staleAt {
					w.Header().Set("Freshness", "stale")
				} else {
					w.Header().Set("Freshness", "fresh")
				}
				w.Header().Set("Content-Type", "application/json")
				_, _ = fmt.Fprintf(w, "[%s]", strings.Replace(rywProjectBody, `"id": 7`, fmt.Sprintf(`"id": %d`, page), 1))
			})
			srvURL = srv.URL
			ctx := WithRequestOptions(context.Background(), RequestOptions{Freshness: FreshnessRequire})
			_, err := client.ForAccount("1").Projects().List(ctx, nil)
			var nc *NotConfirmedError
			if !errors.As(err, &nc) {
				t.Fatalf("err %v, want *NotConfirmedError", err)
			}
			if nc.Freshness != "stale" || nc.HTTPStatus != http.StatusOK {
				t.Fatalf("NotConfirmedError{%q, %d}, want stale 200", nc.Freshness, nc.HTTPStatus)
			}
			if pages != staleAt {
				t.Fatalf("%d pages fetched, want the walk to stop at page %d", pages, staleAt)
			}
		})
	}
}

// A require read redirected off the API origin is judged unknown whatever
// the other origin says, and nothing it sends is captured (SPEC §13).
func TestFreshnessRequire_OffOriginAnswerIsUnknown(t *testing.T) {
	foreign := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Freshness", "fresh")
		w.Header().Set("Fresh-After", "v1.foreign")
		_, _ = io.WriteString(w, rywProjectBody)
	}))
	defer foreign.Close()
	client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, foreign.URL+"/elsewhere.json", http.StatusFound)
	})
	ctx := WithRequestOptions(context.Background(), RequestOptions{Freshness: FreshnessRequire})
	for name, call := range map[string]func() error{
		"generated": func() error { _, err := client.ForAccount("1").Projects().Get(ctx, 7); return err },
		"raw":       func() error { _, err := client.Get(ctx, "/1/projects/7.json"); return err },
	} {
		err := call()
		var nc *NotConfirmedError
		if !errors.As(err, &nc) || nc.Freshness != "unknown" || nc.HTTPStatus != http.StatusOK {
			t.Errorf("%s: err %v, want NotConfirmedError{unknown, 200}", name, err)
		}
	}
	if got := client.FreshAfter().Tokens(); len(got) != 0 {
		t.Fatalf("an off-origin token was captured: %q", got)
	}
	// Without require the same read succeeds: only the judgement changed.
	if _, err := client.ForAccount("1").Projects().Get(context.Background(), 7); err != nil {
		t.Fatalf("automatic read: %v", err)
	}
}

// SPEC §13 "Attach": a read whose caller headers carry only-if-cached is a
// cache-only read, so neither Fresh-After nor the SDK's no-cache goes on it,
// on the client's own stack or handed to an app executor, typed or raw.
func TestFreshAfter_CallerOnlyIfCachedReadCarriesNoTokens(t *testing.T) {
	bg := context.Background()
	onlyIfCached := WithRequestOptions(bg,
		RequestOptions{Header: http.Header{"cache-control": {"max-age=0, Only-If-Cached"}}})
	check := func(t *testing.T, label string, h http.Header) {
		t.Helper()
		if v := h.Values("Fresh-After"); len(v) != 0 {
			t.Errorf("%s: Fresh-After %q on a cache-only read", label, v)
		}
		if got := h.Values("Cache-Control"); len(got) != 1 || got[0] != "max-age=0, Only-If-Cached" {
			t.Errorf("%s: Cache-Control %q, want the caller's alone", label, got)
		}
	}

	t.Run("client stack", func(t *testing.T) {
		var reads []http.Header
		client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
			_, _ = io.Copy(io.Discard, r.Body)
			w.Header().Set("Content-Type", "application/json")
			if r.Method == http.MethodGet {
				reads = append(reads, r.Header.Clone())
			} else {
				w.Header().Set("Fresh-After", "v1.write")
			}
			_, _ = io.WriteString(w, rywProjectBody)
		})
		projects := client.ForAccount("1").Projects()
		if _, err := projects.Update(bg, 7, &UpdateProjectRequest{Name: "P"}); err != nil {
			t.Fatal(err)
		}
		if got := client.FreshAfter().Tokens(); len(got) != 1 {
			t.Fatalf("the write's token was not captured: %q", got)
		}
		if _, err := projects.Get(onlyIfCached, 7); err != nil {
			t.Fatal(err)
		}
		if _, err := client.Get(onlyIfCached, "/1/projects/7.json"); err != nil {
			t.Fatal(err)
		}
		// The control: without the directive the live token goes out.
		if _, err := projects.Get(bg, 7); err != nil {
			t.Fatal(err)
		}
		if len(reads) != 3 {
			t.Fatalf("%d reads reached the server, want 3", len(reads))
		}
		check(t, "typed", reads[0])
		check(t, "raw", reads[1])
		if reads[2].Get("Fresh-After") != "v1.write" {
			t.Fatalf("control read carried Fresh-After %q", reads[2].Get("Fresh-After"))
		}
	})

	t.Run("executor", func(t *testing.T) {
		f := &fakeExecutor{respond: func(_ int, req *ExecutorRequest) (*http.Response, error) {
			if req.Method == http.MethodGet {
				return answer(200, rywProjectBody, "Content-Type", "application/json"), nil
			}
			return answer(200, rywProjectBody, "Content-Type", "application/json", "Fresh-After", "v1.write"), nil
		}}
		client, account := executorAccount(t, f, nil)
		if _, err := account.Projects().Update(bg, 7, &UpdateProjectRequest{Name: "P"}); err != nil {
			t.Fatal(err)
		}
		if got := client.FreshAfter().Tokens(); len(got) != 1 {
			t.Fatalf("the write's token was not captured: %q", got)
		}
		if _, err := account.Projects().Get(onlyIfCached, 7); err != nil {
			t.Fatal(err)
		}
		if _, err := client.Get(onlyIfCached, "/1/projects/7.json"); err != nil {
			t.Fatal(err)
		}
		if _, err := account.Projects().Get(bg, 7); err != nil {
			t.Fatal(err)
		}
		f.mu.Lock()
		reqs := append([]*ExecutorRequest(nil), f.reqs...)
		f.mu.Unlock()
		if len(reqs) != 4 {
			t.Fatalf("%d executes, want 4", len(reqs))
		}
		check(t, "typed", reqs[1].Header)
		check(t, "raw", reqs[2].Header)
		if reqs[3].Header.Get("Fresh-After") != "v1.write" {
			t.Fatalf("control read carried Fresh-After %q", reqs[3].Header.Get("Fresh-After"))
		}
	})
}

// SPEC §13 "Request Executor": only a GET or HEAD can be cache-only. A write
// carrying a caller's only-if-cached still reached the origin, so its
// Fresh-After is captured and its answer tells key support, on the client's
// own stack (typed and raw) and on an app executor. The caller's header still
// goes out as given.
func TestFreshAfter_WriteCarryingOnlyIfCachedStillCaptures(t *testing.T) {
	onlyIfCached := WithRequestOptions(context.Background(),
		RequestOptions{Header: http.Header{"Cache-Control": {"only-if-cached"}}})
	answerWrite := func(r *http.Request) (int, string, []string) {
		token := "v1." + strings.ToLower(r.Method)
		if strings.HasSuffix(r.URL.Path, "/todos.json") {
			kv := []string{"Fresh-After", token}
			if r.Header.Get("X-Test-Advertise") != "" {
				kv = append(kv, "Idempotency-Key-Honored", "?1")
			}
			return http.StatusCreated, idemTodoBody, kv
		}
		return http.StatusOK, rywProjectBody, []string{"Fresh-After", token}
	}
	run := func(t *testing.T, client *Client, wire func() []http.Header) {
		t.Helper()
		account := client.ForAccount("1")
		if _, err := account.Projects().Update(onlyIfCached, 7, &UpdateProjectRequest{Name: "P"}); err != nil {
			t.Fatal(err)
		}
		if got := client.FreshAfter().Tokens(); len(got) != 1 || got[0] != "v1.put" {
			t.Fatalf("a PUT carrying only-if-cached: jar %q, want its token", got)
		}
		client.idempotency.state.Store(supportHonoured)
		if _, err := account.Todos().Create(onlyIfCached, 5, &CreateTodoRequest{Content: "c"}); err != nil {
			t.Fatal(err)
		}
		if got := client.FreshAfter().Tokens(); len(got) != 2 || got[1] != "v1.post" {
			t.Fatalf("a POST carrying only-if-cached: jar %q, want its token", got)
		}
		if client.idempotency.honoured() {
			t.Fatal("a POST's 2xx without Idempotency-Key-Honored left support honoured")
		}
		client.idempotency.state.Store(supportUnknown)
		advertise := WithRequestOptions(onlyIfCached, RequestOptions{Header: http.Header{
			"Cache-Control": {"only-if-cached"}, "X-Test-Advertise": {"1"},
		}})
		if _, err := account.Todos().Create(advertise, 5, &CreateTodoRequest{Content: "c"}); err != nil {
			t.Fatal(err)
		}
		if !client.idempotency.honoured() {
			t.Fatal("a POST's Idempotency-Key-Honored: ?1 did not make support honoured")
		}
		for i, h := range wire() {
			if got := h.Values("Cache-Control"); len(got) != 1 || got[0] != "only-if-cached" {
				t.Errorf("write %d went out with Cache-Control %q, want the caller's as given", i, got)
			}
		}
	}

	t.Run("client stack", func(t *testing.T) {
		var mu sync.Mutex
		var seen []http.Header
		client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
			_, _ = io.Copy(io.Discard, r.Body)
			mu.Lock()
			seen = append(seen, r.Header.Clone())
			mu.Unlock()
			code, body, kv := answerWrite(r)
			status(w, code, body, kv...)
		})
		run(t, client, func() []http.Header { mu.Lock(); defer mu.Unlock(); return seen })

		client.FreshAfter().Clear()
		if _, err := client.Put(onlyIfCached, "/1/projects/7.json", map[string]string{"name": "P"}); err != nil {
			t.Fatal(err)
		}
		if got := client.FreshAfter().Tokens(); len(got) != 1 || got[0] != "v1.put" {
			t.Fatalf("a raw PUT carrying only-if-cached: jar %q, want its token", got)
		}
	})

	t.Run("executor", func(t *testing.T) {
		client, seen := executorClient(func(_ int, req *ExecutorRequest) (*http.Response, error) {
			r := &http.Request{Method: req.Method, URL: req.URL, Header: req.Header}
			code, body, kv := answerWrite(r)
			return executorResponse(code, body, kv...), nil
		})
		run(t, client, func() []http.Header {
			hs := make([]http.Header, 0, len(*seen))
			for _, er := range *seen {
				hs = append(hs, er.Header)
			}
			return hs
		})
	})
}
