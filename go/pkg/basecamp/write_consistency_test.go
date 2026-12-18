package basecamp

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"regexp"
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
	// The first write's answer arrived last, but its request was sent before
	// the second's token: it supersedes nothing that came after it was sent.
	if got := strings.Join(client.FreshAfter().Tokens(), ","); got != "v1.second,v1.first" {
		t.Fatalf("tokens %q, want both, in arrival order", got)
	}

	// A write sent after both arrived supersedes both.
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
	if got := strings.Join(client2.FreshAfter().Tokens(), ","); got != "v1.third" {
		t.Fatalf("tokens %q, want only the serial write's", got)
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

func TestIdempotencyKey_MintedOnceAcross401Replay(t *testing.T) {
	t.Setenv("BASECAMP_TOKEN", "")
	t.Setenv("BASECAMP_NO_KEYRING", "1")
	var (
		mu   sync.Mutex
		keys []string
		auth []string
	)
	ts := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		w.Header().Set("Content-Type", "application/json")
		if r.URL.Path == "/token" {
			_, _ = io.WriteString(w, `{"access_token":"new","refresh_token":"r2","expires_in":3600}`)
			return
		}
		mu.Lock()
		keys = append(keys, r.Header.Get("Idempotency-Key"))
		auth = append(auth, r.Header.Get("Authorization"))
		mu.Unlock()
		if r.Header.Get("Authorization") != "Bearer new" {
			w.WriteHeader(http.StatusUnauthorized)
			return
		}
		w.WriteHeader(http.StatusCreated)
		_, _ = io.WriteString(w, `{"id": 1, "content": "c"}`)
	}))
	defer ts.Close()
	store := &CredentialStore{useKeyring: false, fallbackDir: t.TempDir()}
	_ = store.Save(NormalizeBaseURL(ts.URL), &Credentials{
		AccessToken: "old", RefreshToken: "r1",
		ExpiresAt: time.Now().Add(time.Hour).Unix(), TokenEndpoint: ts.URL + "/token",
	})
	cfg := &Config{BaseURL: ts.URL}
	am := NewAuthManagerWithStore(cfg, ts.Client(), store)
	exec := NewDefaultExecutor(cfg, am, WithTransport(ts.Client().Transport))
	client := NewClient(cfg, am, WithExecutor(exec))
	if _, err := client.ForAccount("1").Todos().Create(context.Background(), 5, &CreateTodoRequest{Content: "c"}); err != nil {
		t.Fatalf("create: %v (auth %q)", err, auth)
	}
	if len(keys) != 2 {
		t.Fatalf("%d attempts, want the 401 and its replay", len(keys))
	}
	if !regexp.MustCompile(`^"[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"$`).MatchString(keys[0]) {
		t.Fatalf("key %q is not a quoted lowercase v4 UUID", keys[0])
	}
	if keys[0] != keys[1] {
		t.Fatalf("the replay carried a new key: %q then %q", keys[0], keys[1])
	}
}

func TestIdempotencyKey_ConfirmationSharedByAccountClients(t *testing.T) {
	var (
		mu    sync.Mutex
		keys  []string
		calls int
	)
	client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		mu.Lock()
		calls++
		n := calls
		key := r.Header.Get("Idempotency-Key")
		keys = append(keys, key)
		mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		switch n {
		case 1: // account 1's create, confirming the key
			w.Header().Set("Idempotency-Key", key)
		case 2: // account 2's create: retryable now
			w.WriteHeader(http.StatusServiceUnavailable)
			return
		}
		w.WriteHeader(http.StatusCreated)
		_, _ = io.WriteString(w, `{"id": 1, "content": "c"}`)
	})
	if _, err := client.ForAccount("1").Todos().Create(context.Background(), 5, &CreateTodoRequest{Content: "c"}); err != nil {
		t.Fatal(err)
	}
	if _, err := client.ForAccount("2").Todos().Create(context.Background(), 5, &CreateTodoRequest{Content: "c"}); err != nil {
		t.Fatalf("the confirmed create on another account client did not retry its 503: %v", err)
	}
	if len(keys) != 3 || keys[1] != keys[2] || keys[0] == keys[1] {
		t.Fatalf("keys %q: want one per call, the same on the retry", keys)
	}

	// A client of its own has confirmed nothing: its 503 is final.
	calls = 0
	other, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusServiceUnavailable)
	})
	if _, err := other.ForAccount("1").Todos().Create(context.Background(), 5, &CreateTodoRequest{Content: "c"}); err == nil {
		t.Fatal("an unconfirmed create answered 503 succeeded")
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
	if len(sent) != 0 {
		t.Fatalf("%d refused requests were sent", len(sent))
	}
	good := []string{"key-4", `"quoted"`, `"a\\b"`, `"`, strings.Repeat("a", 257), "8c1f2a4e-1b2c-4d5e-8f90-123456789abc"}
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
