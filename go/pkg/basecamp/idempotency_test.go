package basecamp

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"regexp"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// SPEC §13 "Idempotency Keys": what conformance/tests/idempotency_key.json
// cannot reach (a clock, a 401 replay, account clients, another origin, an
// app executor, the probe's own headers).

const idemTodoBody = `{"id": 1, "content": "c"}`

var v7Key = regexp.MustCompile(`^"[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}"$`)

// recorded is one request a test server saw.
type recorded struct {
	method, path string
	header       http.Header
}

// idemServer answers with respond, numbered from 1, recording every request.
type idemServer struct {
	mu   sync.Mutex
	reqs []recorded
}

func (s *idemServer) handler(respond func(n int, w http.ResponseWriter, r *http.Request)) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		s.mu.Lock()
		s.reqs = append(s.reqs, recorded{r.Method, r.URL.Path, r.Header.Clone()})
		n := len(s.reqs)
		s.mu.Unlock()
		respond(n, w, r)
	}
}

func (s *idemServer) requests() []recorded {
	s.mu.Lock()
	defer s.mu.Unlock()
	return append([]recorded(nil), s.reqs...)
}

// dropConnection loses the response: the request was read, nothing answers.
func dropConnection(w http.ResponseWriter) {
	conn, _, err := w.(http.Hijacker).Hijack()
	if err == nil {
		_ = conn.Close()
	}
}

func status(w http.ResponseWriter, code int, body string, kv ...string) {
	for i := 0; i+1 < len(kv); i += 2 {
		w.Header().Set(kv[i], kv[i+1])
	}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	_, _ = io.WriteString(w, body)
}

func createTodo(c *Client, account string) (*Todo, error) {
	return c.ForAccount(account).Todos().Create(context.Background(), 5, &CreateTodoRequest{Content: "c"})
}

func createTodoCtx(ctx context.Context, c *Client) (*Todo, error) {
	return c.ForAccount("1").Todos().Create(ctx, 5, &CreateTodoRequest{Content: "c"})
}

func sdkErrorOf(t *testing.T, err error) *Error {
	t.Helper()
	var e *Error
	if !errors.As(err, &e) {
		t.Fatalf("err = %#v, want a *basecamp.Error", err)
	}
	return e
}

func TestIdempotencyKey_UUIDv7Layout(t *testing.T) {
	now := time.UnixMilli(0x0190f3c27b1e)
	if got := mintIdempotencyKey(now, bytes.NewReader(bytes.Repeat([]byte{0xff}, 10))); got != `"0190f3c2-7b1e-7fff-bfff-ffffffffffff"` {
		t.Fatalf("all-ones random: %s", got)
	}
	if got := mintIdempotencyKey(now, bytes.NewReader(make([]byte, 10))); got != `"0190f3c2-7b1e-7000-8000-000000000000"` {
		t.Fatalf("all-zeros random: %s", got)
	}
	// The 48-bit timestamp is the injected clock's Unix milliseconds,
	// big-endian, whatever the random bytes.
	for _, ms := range []int64{0, 1, 1734567890123, 1<<48 - 1} {
		key := mintIdempotencyKey(time.UnixMilli(ms), bytes.NewReader(bytes.Repeat([]byte{0xa5}, 10)))
		if !v7Key.MatchString(key) {
			t.Fatalf("%d: %s is not a quoted lowercase UUIDv7", ms, key)
		}
		if want := fmt.Sprintf("%012x", ms); strings.ReplaceAll(key[1:14], "-", "") != want {
			t.Fatalf("%d: %s, want timestamp %s", ms, key, want)
		}
	}
}

func TestIdempotencyKey_MintedAtTheFirstSendFromTheClock(t *testing.T) {
	srv := &idemServer{}
	client, _ := rywClient(t, srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
		status(w, http.StatusCreated, idemTodoBody)
	}))
	before := time.Now().UnixMilli()
	if _, err := createTodo(client, "1"); err != nil {
		t.Fatal(err)
	}
	after := time.Now().UnixMilli()
	key := srv.requests()[0].header.Get("Idempotency-Key")
	if !v7Key.MatchString(key) {
		t.Fatalf("key %q is not a quoted lowercase UUIDv7", key)
	}
	var ms int64
	_, _ = fmt.Sscanf(strings.ReplaceAll(key[1:14], "-", ""), "%x", &ms)
	if ms < before || ms > after {
		t.Fatalf("key minted at %d, outside the call's [%d, %d]", ms, before, after)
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
		_, _ = io.WriteString(w, idemTodoBody)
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
	if _, err := createTodo(client, "1"); err != nil {
		t.Fatalf("create: %v (auth %q)", err, auth)
	}
	if len(keys) != 2 {
		t.Fatalf("%d attempts, want the 401 and its replay", len(keys))
	}
	if !v7Key.MatchString(keys[0]) {
		t.Fatalf("key %q is not a quoted lowercase UUIDv7", keys[0])
	}
	if keys[0] != keys[1] {
		t.Fatalf("the replay carried a new key: %q then %q", keys[0], keys[1])
	}
}

func TestIdempotencyKey_OneKeyAcrossRetries(t *testing.T) {
	srv := &idemServer{}
	client, _ := rywClient(t, srv.handler(func(n int, w http.ResponseWriter, _ *http.Request) {
		switch n {
		case 1: // a read that advertises
			status(w, http.StatusOK, rywProjectBody, "Idempotency-Key-Honored", "?1")
		case 2:
			status(w, http.StatusServiceUnavailable, `{}`, "Idempotency-Key-Honored", "?1")
		case 3:
			dropConnection(w)
		default:
			status(w, http.StatusCreated, idemTodoBody, "Idempotency-Key-Honored", "?1")
		}
	}))
	if _, err := client.ForAccount("1").Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	if _, err := createTodo(client, "1"); err != nil {
		t.Fatalf("create on an honoured origin: %v", err)
	}
	reqs := srv.requests()
	if len(reqs) != 4 {
		t.Fatalf("%d requests, want the read and three attempts", len(reqs))
	}
	if k := reqs[1].header.Get("Idempotency-Key"); !v7Key.MatchString(k) || reqs[2].header.Get("Idempotency-Key") != k || reqs[3].header.Get("Idempotency-Key") != k {
		t.Fatalf("keys %q %q %q, want one key on every attempt", k, reqs[2].header.Get("Idempotency-Key"), reqs[3].header.Get("Idempotency-Key"))
	}
}

func TestIdempotencySupport_SetAndClearedOnlyByTheAPIOrigin(t *testing.T) {
	var (
		mu     sync.Mutex
		answer func(w http.ResponseWriter)
	)
	var foreignHits int
	foreign := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		mu.Lock()
		foreignHits++
		mu.Unlock()
		status(w, http.StatusOK, rywProjectBody, "Idempotency-Key-Honored", "?1")
	}))
	t.Cleanup(foreign.Close)
	client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.Copy(io.Discard, r.Body)
		mu.Lock()
		a := answer
		mu.Unlock()
		a(w)
	})
	set := func(a func(w http.ResponseWriter)) { mu.Lock(); answer = a; mu.Unlock() }
	get := func() { _, _ = client.ForAccount("1").Projects().Get(context.Background(), 7) }
	state := func() int32 { return client.idempotency.state.Load() }

	// A read redirected to another origin, which advertises: not the API
	// origin's word.
	set(func(w http.ResponseWriter) {
		w.Header().Set("Location", foreign.URL+"/1/projects/7.json")
		w.WriteHeader(http.StatusFound)
	})
	get()
	mu.Lock()
	hits := foreignHits
	mu.Unlock()
	if hits != 1 {
		t.Fatalf("the read reached the other origin %d times, want 1", hits)
	}
	if state() != supportUnknown {
		t.Fatalf("another origin's advertisement changed support to %d", state())
	}
	// An error without the header says nothing.
	set(func(w http.ResponseWriter) { status(w, http.StatusInternalServerError, `{}`) })
	get()
	if state() != supportUnknown {
		t.Fatalf("a 500 without the header changed support to %d", state())
	}
	// The header at any status sets it.
	set(func(w http.ResponseWriter) { status(w, http.StatusNotFound, `{}`, "Idempotency-Key-Honored", "?1") })
	get()
	if state() != supportHonoured {
		t.Fatalf("a 404 advertising left support %d", state())
	}
	// An error without it leaves it set; a 2xx without it withdraws it.
	set(func(w http.ResponseWriter) { status(w, http.StatusServiceUnavailable, `{}`) })
	get()
	if state() != supportHonoured {
		t.Fatalf("a 503 without the header withdrew support (%d)", state())
	}
	set(func(w http.ResponseWriter) { status(w, http.StatusOK, rywProjectBody) })
	get()
	if state() != supportNotHonoured {
		t.Fatalf("a 2xx without the header left support %d", state())
	}
	// Only ?1 is true.
	set(func(w http.ResponseWriter) { status(w, http.StatusOK, rywProjectBody, "Idempotency-Key-Honored", "?0") })
	get()
	if state() != supportNotHonoured {
		t.Fatalf("?0 set support to %d", state())
	}
}

func TestIdempotencySupport_SharedByAccountClients(t *testing.T) {
	srv := &idemServer{}
	client, _ := rywClient(t, srv.handler(func(n int, w http.ResponseWriter, _ *http.Request) {
		switch n {
		case 1: // account 1's read advertises
			status(w, http.StatusOK, rywProjectBody, "Idempotency-Key-Honored", "?1")
		case 2: // account 2's create: retryable now
			status(w, http.StatusServiceUnavailable, `{}`, "Idempotency-Key-Honored", "?1")
		default:
			status(w, http.StatusCreated, idemTodoBody, "Idempotency-Key-Honored", "?1")
		}
	}))
	if _, err := client.ForAccount("1").Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	if _, err := createTodo(client, "2"); err != nil {
		t.Fatalf("a create on another account client did not retry its 503: %v", err)
	}
	if n := len(srv.requests()); n != 3 {
		t.Fatalf("%d requests, want the read, the 503 and its retry", n)
	}

	// A client of its own knows nothing: its 503 is final, with no probe.
	other := &idemServer{}
	fresh, _ := rywClient(t, other.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
		status(w, http.StatusServiceUnavailable, `{}`)
	}))
	if _, err := createTodo(fresh, "1"); err == nil {
		t.Fatal("a create answered 503 on an unknown origin succeeded")
	}
	if n := len(other.requests()); n != 1 {
		t.Fatalf("%d requests, want the create alone", n)
	}
}

func TestIdempotencyProbe_CarriesNothingOfTheCall(t *testing.T) {
	srv := &idemServer{}
	client, _ := rywClient(t, srv.handler(func(n int, w http.ResponseWriter, _ *http.Request) {
		switch n {
		case 1:
			dropConnection(w)
		default: // the probe: a token the jar must not capture
			status(w, http.StatusOK, `{"id": 1, "name": "P"}`, "Fresh-After", "v1.probe")
		}
	}))
	if err := client.FreshAfter().Absorb("v1.live"); err != nil {
		t.Fatal(err)
	}
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"X-Trace": {"t1"}}})
	_, err := createTodoCtx(ctx, client)
	if e := sdkErrorOf(t, err); e.Code != CodeNetwork {
		t.Fatalf("err = %v, want the create's network error", err)
	}
	reqs := srv.requests()
	if len(reqs) != 2 {
		t.Fatalf("%d requests, want the create and one probe", len(reqs))
	}
	probe := reqs[1]
	if probe.method != http.MethodGet || probe.path != "/1/my/profile.json" {
		t.Fatalf("probe %s %s, want GET /1/my/profile.json", probe.method, probe.path)
	}
	for _, h := range []string{"Fresh-After", "Idempotency-Key", "X-Trace"} {
		if v := probe.header.Get(h); v != "" {
			t.Errorf("probe carried %s: %q", h, v)
		}
	}
	if probe.header.Get("Authorization") != "Bearer t" {
		t.Errorf("probe went around the client's stack: Authorization %q", probe.header.Get("Authorization"))
	}
	if tokens := client.FreshAfter().Tokens(); strings.Join(tokens, ",") != "v1.live" {
		t.Errorf("jar holds %q after the probe, want only v1.live", tokens)
	}
}

func TestIdempotencyProbe_NeverAfterAStatus(t *testing.T) {
	for _, tc := range []struct {
		status int
		probes bool
	}{
		{http.StatusInternalServerError, false},
		{http.StatusBadGateway, false},
		{http.StatusGatewayTimeout, false},
		{http.StatusTooManyRequests, false},
		{http.StatusServiceUnavailable, false},
		{http.StatusUnprocessableEntity, false},
		{http.StatusConflict, false},
	} {
		t.Run(fmt.Sprint(tc.status), func(t *testing.T) {
			srv := &idemServer{}
			client, _ := rywClient(t, srv.handler(func(n int, w http.ResponseWriter, _ *http.Request) {
				if n == 1 {
					status(w, tc.status, `{}`)
					return
				}
				// A probe answered 503 is still one request.
				status(w, http.StatusServiceUnavailable, `{}`)
			}))
			_, err := createTodo(client, "1")
			if e := sdkErrorOf(t, err); e.HTTPStatus != tc.status {
				t.Fatalf("err %v, want the create's own %d", err, tc.status)
			}
			want := 1
			if tc.probes {
				want = 2
			}
			if n := len(srv.requests()); n != want {
				t.Fatalf("%d requests, want %d", n, want)
			}
		})
	}
}

func TestIdempotencyProbe_NotWhenNoResendIsPossible(t *testing.T) {
	for _, attempts := range []int{0, 1} {
		t.Run(fmt.Sprint(attempts), func(t *testing.T) {
			srv := &idemServer{}
			hs := httptest.NewServer(srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
				dropConnection(w)
			}))
			t.Cleanup(hs.Close)
			client := NewClient(&Config{BaseURL: hs.URL}, &StaticTokenProvider{Token: "t"},
				WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond), WithMaxRetries(attempts))
			_, err := createTodo(client, "1")
			if e := sdkErrorOf(t, err); e.Code != CodeNetwork {
				t.Fatalf("err %v, want the create's own network error", err)
			}
			if n := len(srv.requests()); n != 1 {
				t.Fatalf("%d requests, want 1: a client making one attempt can't resend, so it doesn't probe", n)
			}
		})
	}
}

func TestIdempotencyProbe_NotForAConnectionThatNeverOpened(t *testing.T) {
	dial := &net.OpError{Op: "dial", Net: "tcp", Err: errors.New("connection refused")}
	if ambiguousFailure(fmt.Errorf("post: %w", dial)) {
		t.Fatal("a dial failure counted as ambiguous: the request was never sent")
	}
	if ambiguousFailure(context.Canceled) {
		t.Fatal("the caller's cancellation counted as ambiguous")
	}
	if !ambiguousFailure(io.ErrUnexpectedEOF) {
		t.Fatal("a lost response did not count as ambiguous")
	}
}

func TestIdempotencyProbe_OncePerCallAndNeverWhileKnown(t *testing.T) {
	srv := &idemServer{}
	client, _ := rywClient(t, srv.handler(func(n int, w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodGet {
			status(w, http.StatusOK, `{"id": 1}`) // a 2xx without the header: not honoured
			return
		}
		dropConnection(w)
	}))
	_, _ = createTodo(client, "1")
	_, _ = createTodo(client, "1")
	var gets int
	for _, r := range srv.requests() {
		if r.method == http.MethodGet {
			gets++
		}
	}
	if gets != 1 {
		t.Fatalf("%d probes, want one: the second create's origin was known", gets)
	}
}

// executorClient is a client whose app executor answers with respond,
// recording every request it is handed.
func executorClient(respond func(n int, req *ExecutorRequest) (*http.Response, error)) (*Client, *[]*ExecutorRequest) {
	var (
		mu   sync.Mutex
		seen []*ExecutorRequest
	)
	exec := ExecutorFunc(func(_ context.Context, req *ExecutorRequest) (*http.Response, error) {
		mu.Lock()
		seen = append(seen, req)
		n := len(seen)
		mu.Unlock()
		return respond(n, req)
	})
	return NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, nil, WithExecutor(exec)), &seen
}

func executorResponse(code int, body string, kv ...string) *http.Response {
	h := http.Header{"Content-Type": {"application/json"}}
	for i := 0; i+1 < len(kv); i += 2 {
		h.Set(kv[i], kv[i+1])
	}
	return &http.Response{StatusCode: code, Header: h, Body: io.NopCloser(strings.NewReader(body))}
}

func TestIdempotencyExecutor_NoProbeAndIdempotentReflectsSupport(t *testing.T) {
	client, seen := executorClient(func(n int, _ *ExecutorRequest) (*http.Response, error) {
		if n == 1 {
			return executorResponse(http.StatusInternalServerError, `{}`), nil
		}
		return executorResponse(http.StatusOK, rywProjectBody, "Idempotency-Key-Honored", "?1"), nil
	})
	if _, err := createTodo(client, "1"); err == nil {
		t.Fatal("a 500 succeeded")
	}
	if len(*seen) != 1 {
		t.Fatalf("%d executes, want the create alone: no probe under an app executor", len(*seen))
	}
	if (*seen)[0].Idempotent {
		t.Fatal("a create on an unknown origin was handed over idempotent")
	}
	if _, err := client.ForAccount("1").Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	_, _ = createTodo(client, "1")
	create := (*seen)[2]
	if !create.Idempotent || create.RetryPolicy.MaxAttempts < 2 || !v7Key.MatchString(create.Header.Get("Idempotency-Key")) {
		t.Fatalf("a keyed create on an honoured origin: idempotent %v, policy %+v, key %q", create.Idempotent, create.RetryPolicy, create.Header.Get("Idempotency-Key"))
	}
}

func TestIdempotencyResend_OnceAndOnlyForAMintedKey(t *testing.T) {
	refuse := `{"error": "Idempotency refusal", "code": "idempotency_unsupported"}`
	t.Run("minted, refused again", func(t *testing.T) {
		srv := &idemServer{}
		client, _ := rywClient(t, srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
			status(w, http.StatusBadRequest, refuse, "Idempotency-Key-Honored", "?1")
		}))
		_, err := createTodo(client, "1")
		reqs := srv.requests()
		if len(reqs) != 2 || reqs[0].header.Get("Idempotency-Key") == "" || reqs[1].header.Get("Idempotency-Key") != "" {
			t.Fatalf("%d requests, keys %v; want one keyed and one resend without", len(reqs), reqs)
		}
		if e := sdkErrorOf(t, err); e.Code != CodeValidation || e.IdempotencyKey != "" {
			t.Fatalf("err %#v, want the resend's own 400, which sent no key", e)
		}
	})
	t.Run("caller's key", func(t *testing.T) {
		srv := &idemServer{}
		client, _ := rywClient(t, srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
			status(w, http.StatusBadRequest, refuse, "Idempotency-Key-Honored", "?1")
		}))
		ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Idempotency-Key": {`"mine"`}}})
		_, err := createTodoCtx(ctx, client)
		if n := len(srv.requests()); n != 1 {
			t.Fatalf("%d requests, want the caller's keyed create alone", n)
		}
		if e := sdkErrorOf(t, err); e.Code != CodeValidation || e.IdempotencyKey != `"mine"` {
			t.Fatalf("err %#v, want a 400 carrying the caller's key", e)
		}
	})
	t.Run("another 400", func(t *testing.T) {
		srv := &idemServer{}
		client, _ := rywClient(t, srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
			status(w, http.StatusBadRequest, `{"error": "bad", "code": "something_else"}`, "Idempotency-Key-Honored", "?1")
		}))
		_, _ = createTodo(client, "1")
		if n := len(srv.requests()); n != 1 {
			t.Fatalf("%d requests, want one", n)
		}
	})
	t.Run("under an app executor", func(t *testing.T) {
		client, seen := executorClient(func(n int, _ *ExecutorRequest) (*http.Response, error) {
			if n == 1 {
				return executorResponse(http.StatusBadRequest, refuse, "Idempotency-Key-Honored", "?1"), nil
			}
			return executorResponse(http.StatusCreated, idemTodoBody), nil
		})
		if _, err := createTodo(client, "1"); err != nil {
			t.Fatal(err)
		}
		if len(*seen) != 2 || (*seen)[1].Header.Get("Idempotency-Key") != "" || (*seen)[1].Idempotent {
			t.Fatalf("%d executes; want the keyless resend handed over, not idempotent", len(*seen))
		}
	})
}

func TestIdempotencyKey_OnTheErrorsOfAKeyedPOSTOnly(t *testing.T) {
	t.Run("a lost response", func(t *testing.T) {
		srv := &idemServer{}
		client, _ := rywClient(t, srv.handler(func(n int, w http.ResponseWriter, _ *http.Request) {
			if n == 1 {
				dropConnection(w)
				return
			}
			status(w, http.StatusOK, `{"id": 1}`)
		}))
		_, err := createTodo(client, "1")
		e := sdkErrorOf(t, err)
		if e.Code != CodeNetwork || e.Retryable || e.IdempotencyKey != srv.requests()[0].header.Get("Idempotency-Key") || e.IdempotencyKey == "" {
			t.Fatalf("err %#v, want network carrying the key sent", e)
		}
		if errors.Unwrap(e) == nil {
			t.Fatal("the transport's error is not kept as the cause")
		}
	})
	t.Run("retries exhausted", func(t *testing.T) {
		srv := &idemServer{}
		client, _ := rywClient(t, srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
			status(w, http.StatusServiceUnavailable, `{}`, "Idempotency-Key-Honored", "?1")
		}))
		client.idempotency.state.Store(supportHonoured)
		_, err := createTodo(client, "1")
		reqs := srv.requests()
		if e := sdkErrorOf(t, err); e.Code != CodeAPI || e.HTTPStatus != 503 || e.IdempotencyKey != reqs[len(reqs)-1].header.Get("Idempotency-Key") || len(reqs) < 2 {
			t.Fatalf("err %#v after %d attempts, want the last 503 carrying the key", e, len(reqs))
		}
	})
	t.Run("not a PUT's or a GET's", func(t *testing.T) {
		client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
			_, _ = io.Copy(io.Discard, r.Body)
			status(w, http.StatusInternalServerError, `{}`)
		})
		client.idempotency.state.Store(supportNotHonoured)
		ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Idempotency-Key": {`"k"`}}})
		_, err := client.ForAccount("1").Projects().Update(ctx, 7, &UpdateProjectRequest{Name: "P"})
		if e := sdkErrorOf(t, err); e.IdempotencyKey != "" {
			t.Fatalf("a PUT's error carried %q", e.IdempotencyKey)
		}
		_, err = client.ForAccount("1").Projects().Get(ctx, 7)
		if e := sdkErrorOf(t, err); e.IdempotencyKey != "" {
			t.Fatalf("a GET's error carried %q", e.IdempotencyKey)
		}
	})
}

func TestIdempotencyKey_OutcomeUnknownError(t *testing.T) {
	for _, tc := range []struct {
		status int
		code   string
	}{
		{http.StatusConflict, "idempotency_outcome_unknown"},
		{http.StatusConflict, "idempotency_unreplayable"},
		{http.StatusGone, "idempotency_key_expired"},
	} {
		t.Run(tc.code, func(t *testing.T) {
			srv := &idemServer{}
			client, _ := rywClient(t, srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
				status(w, tc.status, `{"error": "Idempotency refusal", "code": "`+tc.code+`"}`, "Idempotency-Key-Honored", "?1", "X-Request-Id", "rq-1")
			}))
			_, err := createTodo(client, "1")
			e := sdkErrorOf(t, err)
			sent := srv.requests()[0].header.Get("Idempotency-Key")
			if e.Code != CodeOutcomeUnknown || e.HTTPStatus != tc.status || e.Retryable || e.ExitCode() != 7 ||
				e.IdempotencyKey != sent || e.RequestID != "rq-1" {
				t.Fatalf("err %#v, want outcome_unknown, %d, not retryable, exit 7, key %s", e, tc.status, sent)
			}
			if n := len(srv.requests()); n != 1 {
				t.Fatalf("%d requests, want one: never retried", n)
			}
		})
	}
	t.Run("the same codes on a request that sent no key", func(t *testing.T) {
		client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
			status(w, http.StatusConflict, `{"error": "x", "code": "idempotency_outcome_unknown"}`)
		})
		_, err := client.ForAccount("1").Projects().Update(context.Background(), 7, &UpdateProjectRequest{Name: "P"})
		if e := sdkErrorOf(t, err); e.Code != CodeAPI {
			t.Fatalf("a PUT's 409 mapped to %q, want api_error", e.Code)
		}
	})
}

// A 304 the ETag cache answers as a 200 is read as the 304 it was: its own
// Idempotency-Key-Honored counts, a missing one withdraws nothing (it is no
// 2xx), and the stored response's header never speaks for the origin
// (revalidatedHeaders keeps only the 304's headers and the page headers).
func TestIdempotencySupport_ARevalidatedCopyIsTheThreeOhFour(t *testing.T) {
	var (
		mu        sync.Mutex
		advertise bool
		revalids  int
	)
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		defer mu.Unlock()
		if r.Header.Get("If-None-Match") != "" {
			revalids++
			if advertise {
				w.Header().Set("Idempotency-Key-Honored", "?1")
			}
			w.WriteHeader(http.StatusNotModified)
			return
		}
		status(w, http.StatusOK, rywProjectBody, "ETag", `"e1"`, "Idempotency-Key-Honored", "?1")
	}))
	t.Cleanup(ts.Close)
	client := NewClient(&Config{BaseURL: ts.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	get := func(adv bool) {
		t.Helper()
		mu.Lock()
		advertise = adv
		mu.Unlock()
		if _, err := client.ForAccount("1").Projects().Get(context.Background(), 7); err != nil {
			t.Fatal(err)
		}
	}
	get(false) // stored, with the advertisement
	before := revalids

	client.idempotency.state.Store(supportNotHonoured)
	get(false)
	if s := client.idempotency.state.Load(); s != supportNotHonoured {
		t.Fatalf("a 304 without the header left support %d: the stored copy spoke for the origin", s)
	}
	client.idempotency.state.Store(supportHonoured)
	get(false)
	if s := client.idempotency.state.Load(); s != supportHonoured {
		t.Fatalf("a 304 without the header withdrew support (%d): it is no 2xx", s)
	}
	client.idempotency.state.Store(supportNotHonoured)
	get(true)
	if s := client.idempotency.state.Load(); s != supportHonoured {
		t.Fatalf("a 304 advertising left support %d", s)
	}
	if n := revalids - before; n != 3 {
		t.Fatalf("%d revalidations, want 3: the test proves nothing otherwise", n)
	}
}

func TestIdempotencyProbe_AfterTheClientsOwnTimeout(t *testing.T) {
	srv := &idemServer{}
	release := make(chan struct{})
	ts := httptest.NewServer(srv.handler(func(n int, w http.ResponseWriter, _ *http.Request) {
		if n == 1 {
			<-release // the create's answer never comes in time
			return
		}
		status(w, http.StatusOK, `{"id": 1}`)
	}))
	// Cleanups run last-first: release the held handler, then close.
	t.Cleanup(ts.Close)
	t.Cleanup(func() { close(release) })
	client := NewClient(&Config{BaseURL: ts.URL}, &StaticTokenProvider{Token: "t"}, WithTimeout(200*time.Millisecond))
	_, err := createTodo(client, "1")
	e := sdkErrorOf(t, err)
	reqs := srv.requests()
	if e.Code != CodeNetwork || e.IdempotencyKey == "" || e.IdempotencyKey != reqs[0].header.Get("Idempotency-Key") {
		t.Fatalf("err %#v, want network carrying the key sent", e)
	}
	if len(reqs) != 2 || reqs[1].path != "/1/my/profile.json" {
		t.Fatalf("%d requests, want the timed-out create and one probe", len(reqs))
	}
}

// The default executor resends a keyed create handed over idempotent on a 409
// whose body says idempotency_in_progress, and on no other 409.
func TestIdempotencyDefaultExecutor_RetriesOnlyTheInProgress409(t *testing.T) {
	for _, tc := range []struct {
		name, body string
		keyed      bool
		want       int
	}{
		{"in progress", `{"error": "x", "code": "idempotency_in_progress"}`, true, 2},
		{"plain 409", `{"error": "Conflict"}`, true, 1},
		{"another code", `{"error": "x", "code": "idempotency_outcome_unknown"}`, true, 1},
		{"in progress, no key", `{"error": "x", "code": "idempotency_in_progress"}`, false, 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			srv := &idemServer{}
			ts := httptest.NewServer(srv.handler(func(n int, w http.ResponseWriter, _ *http.Request) {
				if n == 1 {
					status(w, http.StatusConflict, tc.body)
					return
				}
				status(w, http.StatusCreated, idemTodoBody)
			}))
			t.Cleanup(ts.Close)
			exec := NewDefaultExecutor(&Config{BaseURL: ts.URL}, &StaticTokenProvider{Token: "t"})
			u, _ := url.Parse(ts.URL + "/1/todolists/5/todos.json")
			h := http.Header{"Content-Type": {"application/json"}}
			if tc.keyed {
				h.Set("Idempotency-Key", `"k"`)
			}
			resp, err := exec.Execute(context.Background(), &ExecutorRequest{
				Method: http.MethodPost, URL: u, Header: h, Idempotent: true,
				Body:        BytesBody("application/json", []byte(`{"content": "c"}`)),
				RetryPolicy: RetryPolicy{MaxAttempts: 3, RetryOn: []int{429, 503}, BaseDelay: time.Millisecond, Backoff: "exponential"},
			})
			if err != nil {
				t.Fatal(err)
			}
			_ = resp.Body.Close()
			if n := len(srv.requests()); n != tc.want {
				t.Fatalf("%d sends, want %d", n, tc.want)
			}
			if tc.want == 1 && resp.StatusCode != http.StatusConflict {
				t.Fatalf("status %d, want the 409 returned", resp.StatusCode)
			}
		})
	}
}

// A bodiless keyed create (PinMessage) on a reused keep-alive connection that
// drops after the request is written: net/http would resend it on its own,
// since a nil body and an Idempotency-Key make a POST replayable to it, and
// the origin doesn't honour keys. It must go once.
func TestIdempotencyBodilessCreateIsNotReplayedByTheTransport(t *testing.T) {
	var mu sync.Mutex
	var posts, conns int
	var sentKey string
	srv := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodGet {
			status(w, http.StatusOK, `{"id": 7, "name": "p"}`) // a 2xx without the header: not honoured
			return
		}
		mu.Lock()
		posts++
		sentKey = r.Header.Get("Idempotency-Key")
		mu.Unlock()
		dropConnection(w)
	}))
	srv.Config.ConnState = func(_ net.Conn, s http.ConnState) {
		if s == http.StateNew {
			mu.Lock()
			conns++
			mu.Unlock()
		}
	}
	srv.Start()
	t.Cleanup(srv.Close)
	client := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"},
		WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	account := client.ForAccount("1")
	if _, err := account.Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	err := account.Messages().Pin(context.Background(), 9)
	if e := sdkErrorOf(t, err); e.Code != CodeNetwork || e.IdempotencyKey == "" {
		t.Fatalf("err %v, want the pin's network error carrying its key", err)
	}
	mu.Lock()
	defer mu.Unlock()
	if posts != 1 {
		t.Fatalf("the pin was sent %d times, want once: net/http replayed it", posts)
	}
	if conns != 1 {
		t.Fatalf("%d connections, want 1: the pin must ride the GET's kept-alive connection for the test to mean anything", conns)
	}
	if sentKey == "" || sentKey != errorKeyOf(err) {
		t.Fatalf("the wire carried key %q, want the error's %q", sentKey, errorKeyOf(err))
	}
}

func errorKeyOf(err error) string {
	var e *Error
	if errors.As(err, &e) {
		return e.IdempotencyKey
	}
	return ""
}

// --- Round-3 review fixes ---

// A bodiless keyed create's refusal and status error carry its key though
// net/http hands back, as resp.Request, the clone that carries it under the
// lowercase name (guardTransportReplay).
func TestIdempotencyBodilessCreateErrorsCarryTheKeySent(t *testing.T) {
	for _, tc := range []struct {
		name   string
		status int
		body   string
		code   string
	}{
		{"outcome unknown", http.StatusConflict, `{"error": "x", "code": "idempotency_outcome_unknown"}`, CodeOutcomeUnknown},
		{"a plain 422", http.StatusUnprocessableEntity, `{"error": "nope"}`, CodeValidation},
	} {
		t.Run(tc.name, func(t *testing.T) {
			srv := &idemServer{}
			client, _ := rywClient(t, srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
				status(w, tc.status, tc.body)
			}))
			err := client.ForAccount("1").Messages().Pin(context.Background(), 9)
			e := sdkErrorOf(t, err)
			reqs := srv.requests()
			if len(reqs) != 1 {
				t.Fatalf("%d requests, want 1", len(reqs))
			}
			sent := reqs[0].header.Get("Idempotency-Key")
			if e.Code != tc.code || sent == "" || e.IdempotencyKey != sent {
				t.Fatalf("err %#v, want %s carrying the key sent, %q", e, tc.code, sent)
			}
		})
	}
}

// An app executor sending through ExecutorRequest.NewHTTPRequest gets the
// replay guard on a bodiless request too: one not Idempotent carries its key
// under the lowercase name net/http does not count, the same value; an
// Idempotent one keeps the canonical name.
func TestNewHTTPRequest_GuardsABodilessKeyedPost(t *testing.T) {
	u, _ := url.Parse("https://3.basecampapi.com/1/recordings/9/pin.json")
	for _, idempotent := range []bool{false, true} {
		req := &ExecutorRequest{Method: http.MethodPost, URL: u, Header: http.Header{"Idempotency-Key": {`"k"`}}, Idempotent: idempotent}
		hr, err := req.NewHTTPRequest(context.Background())
		if err != nil {
			t.Fatal(err)
		}
		_, canonical := hr.Header["Idempotency-Key"]
		lower := hr.Header["idempotency-key"] //nolint:staticcheck // SA1008: the non-canonical name is the point
		if canonical != idempotent || (!idempotent && (len(lower) != 1 || lower[0] != `"k"`)) {
			t.Fatalf("idempotent %v: header %v", idempotent, hr.Header)
		}
		if req.Header.Get("Idempotency-Key") != `"k"` {
			t.Fatalf("idempotent %v: the ExecutorRequest's own header changed: %v", idempotent, req.Header)
		}
	}
}

// A client on an app executor wrapping the DefaultExecutor sends a bodiless
// keyed create once on a reused connection that drops, as the default stack
// does (TestIdempotencyBodilessCreateIsNotReplayedByTheTransport), and its
// error carries the key the wire carried.
func TestIdempotencyBodilessCreateUnderTheDefaultExecutorIsNotReplayed(t *testing.T) {
	var mu sync.Mutex
	var posts, conns int
	var sentKey string
	srv := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodGet {
			status(w, http.StatusOK, `{"id": 7, "name": "p"}`) // a 2xx without the header: not honoured
			return
		}
		mu.Lock()
		posts++
		sentKey = r.Header.Get("Idempotency-Key")
		mu.Unlock()
		dropConnection(w)
	}))
	srv.Config.ConnState = func(_ net.Conn, s http.ConnState) {
		if s == http.StateNew {
			mu.Lock()
			conns++
			mu.Unlock()
		}
	}
	srv.Start()
	t.Cleanup(srv.Close)
	exec := NewDefaultExecutor(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"},
		WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	client := NewClient(&Config{BaseURL: srv.URL}, nil, WithExecutor(exec))
	account := client.ForAccount("1")
	if _, err := account.Projects().Get(context.Background(), 7); err != nil {
		t.Fatal(err)
	}
	err := account.Messages().Pin(context.Background(), 9)
	if e := sdkErrorOf(t, err); e.Code != CodeNetwork || e.Retryable || e.IdempotencyKey == "" {
		t.Fatalf("err %#v, want the pin's non-retryable network error carrying its key", err)
	}
	mu.Lock()
	defer mu.Unlock()
	if posts != 1 {
		t.Fatalf("the pin was sent %d times, want once: net/http replayed it", posts)
	}
	if conns != 1 {
		t.Fatalf("%d connections, want 1: the pin must ride the GET's kept-alive connection for the test to mean anything", conns)
	}
	if sentKey == "" || sentKey != errorKeyOf(err) {
		t.Fatalf("the wire carried key %q, want the error's %q", sentKey, errorKeyOf(err))
	}
}

// A create with no attempt left sends no probe after losing its response:
// whatever the probe learned, nothing could be resent.
func TestIdempotencyProbe_NotWhenTheCallHasNoAttemptLeft(t *testing.T) {
	srv := &idemServer{}
	client, _ := rywClient(t, srv.handler(func(n int, w http.ResponseWriter, _ *http.Request) {
		if n == 1 {
			dropConnection(w)
			return
		}
		status(w, http.StatusOK, `{"id": 1}`, "Idempotency-Key-Honored", "?1")
	}))
	_, err := createTodoCtx(generated.WithSingleAttempt(context.Background()), client)
	if e := sdkErrorOf(t, err); e.Code != CodeNetwork {
		t.Fatalf("err %v, want the create's own network error", err)
	}
	if n := len(srv.requests()); n != 1 {
		t.Fatalf("%d requests, want the create alone: it had no attempt left to resend", n)
	}
	// The same create with attempts left probes, learns, and resends.
	srv2 := &idemServer{}
	client2, _ := rywClient(t, srv2.handler(func(n int, w http.ResponseWriter, r *http.Request) {
		switch {
		case n == 1:
			dropConnection(w)
		case r.Method == http.MethodGet:
			status(w, http.StatusOK, `{"id": 1}`, "Idempotency-Key-Honored", "?1")
		default:
			status(w, http.StatusCreated, idemTodoBody, "Idempotency-Key-Honored", "?1")
		}
	}))
	if _, err := createTodoCtx(context.Background(), client2); err != nil {
		t.Fatal(err)
	}
	if n := len(srv2.requests()); n != 3 {
		t.Fatalf("%d requests, want the create, the probe and the resend", n)
	}
}

// A wrapped DefaultExecutor's 200 made of a 304 withdraws no key support:
// the revalidated mark survives the client replacing the response's request.
func TestIdempotencyExecutor_RevalidatedAnswerKeepsSupport(t *testing.T) {
	var gets int
	var mu sync.Mutex
	ts := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		gets++
		n := gets
		mu.Unlock()
		if n == 1 {
			// Advertises, so the origin is honoured.
			status(w, http.StatusOK, `{"id": 7, "name": "p"}`, "ETag", `"p1"`, "Idempotency-Key-Honored", "?1")
			return
		}
		if r.Header.Get("If-None-Match") != `"p1"` {
			t.Errorf("read %d carried If-None-Match %q, want the stored ETag", n, r.Header.Get("If-None-Match"))
		}
		w.Header().Set("ETag", `"p1"`)
		w.WriteHeader(http.StatusNotModified)
	}))
	t.Cleanup(ts.Close)
	exec := NewDefaultExecutor(&Config{BaseURL: ts.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())))
	client := NewClient(&Config{BaseURL: ts.URL}, nil, WithExecutor(exec))
	account := client.ForAccount("1")
	for i := 0; i < 2; i++ {
		if _, err := account.Projects().Get(context.Background(), 7); err != nil {
			t.Fatal(err)
		}
	}
	if gets != 2 {
		t.Fatalf("%d reads reached the origin, want 2", gets)
	}
	if !client.idempotency.honoured() {
		t.Fatal("a revalidated 200 withdrew key support")
	}
}

// An executor's timeout on a keyed create, or an answer with neither a
// response nor an error, is the create's lost response: a network error
// carrying the key, not retryable. A read's timeout stays retryable.
func TestIdempotencyExecutor_LostResponseOnAKeyedCreateIsNotRetryable(t *testing.T) {
	for name, outcome := range map[string]error{"timeout": ErrExecutorTimeout, "nothing": nil} {
		t.Run(name, func(t *testing.T) {
			var key string
			exec := ExecutorFunc(func(_ context.Context, req *ExecutorRequest) (*http.Response, error) {
				key = req.Header.Get("Idempotency-Key")
				return nil, outcome
			})
			client := NewClient(&Config{BaseURL: "https://3.basecampapi.com"}, nil, WithExecutor(exec))
			_, err := createTodo(client, "1")
			e := sdkErrorOf(t, err)
			if e.Code != CodeNetwork || e.Retryable || key == "" || e.IdempotencyKey != key {
				t.Fatalf("got %#v, want a non-retryable network error carrying the key %q", e, key)
			}
			_, err = client.ForAccount("1").Projects().Get(context.Background(), 7)
			if e := sdkErrorOf(t, err); !e.Retryable || e.IdempotencyKey != "" {
				t.Fatalf("a read's lost response: %#v, want retryable and keyless", e)
			}
		})
	}
}

// NotConfirmedError exits 7, api_error's, as the SDK's other errors expose
// their exit code (SPEC §13).
func TestNotConfirmedError_ExitCode(t *testing.T) {
	var err error = &NotConfirmedError{Freshness: "stale", HTTPStatus: 200}
	var coded interface{ ExitCode() int }
	if !errors.As(err, &coded) || coded.ExitCode() != ExitAPI || ExitAPI != 7 {
		t.Fatalf("NotConfirmedError exit code: %v", coded)
	}
}

// An app executor that wraps DefaultExecutor and delegates under a context of
// its own still gets a keyed create's lost response as the create's: carrying
// the key the request sent and not retryable, both from Execute itself (what
// the wrapper reads to decide a resend) and from the call. A PUT and an
// idempotent POST carrying a caller's key stay keyless and retryable.
func TestIdempotencyDefaultExecutor_LostResponseUnderTheWrappersOwnContext(t *testing.T) {
	srv := &idemServer{}
	ts := httptest.NewServer(srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
		dropConnection(w)
	}))
	t.Cleanup(ts.Close)
	exec := NewDefaultExecutor(&Config{BaseURL: ts.URL}, &StaticTokenProvider{Token: "t"},
		WithMaxRetries(1), WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	var executed error
	wrapper := ExecutorFunc(func(_ context.Context, req *ExecutorRequest) (*http.Response, error) {
		resp, err := exec.Execute(context.Background(), req) //nolint:contextcheck // a context of the wrapper's own is the case under test
		executed = err
		return resp, err
	})
	client := NewClient(&Config{BaseURL: ts.URL}, nil, WithExecutor(wrapper))
	account := client.ForAccount("1")

	_, err := account.Todos().Create(context.Background(), 5, &CreateTodoRequest{Content: "c"})
	sent := srv.requests()[0].header.Get("Idempotency-Key")
	for label, got := range map[string]error{"Execute": executed, "the call": err} {
		if e := sdkErrorOf(t, got); e.Code != CodeNetwork || e.Retryable || sent == "" || e.IdempotencyKey != sent {
			t.Fatalf("%s: %#v, want a non-retryable network error carrying the key sent %q", label, e, sent)
		}
	}

	callerKey := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Idempotency-Key": {`"k"`}}})
	_, err = account.Projects().Update(callerKey, 7, &UpdateProjectRequest{Name: "P"})
	if e := sdkErrorOf(t, err); e.Code != CodeNetwork || !e.Retryable || e.IdempotencyKey != "" {
		t.Fatalf("a PUT's lost response: %#v, want retryable and keyless", e)
	}
	_, err = account.Embeds().Create(callerKey, "https://example.com")
	if e := sdkErrorOf(t, err); e.Code != CodeNetwork || !e.Retryable || e.IdempotencyKey != "" {
		t.Fatalf("an idempotent POST's lost response: %#v, want retryable and keyless", e)
	}
}

// truncated answers with a 201 whose body stops short of its Content-Length:
// the body fails partway, after the headers arrived.
func truncated(w http.ResponseWriter) {
	w.Header().Set("Content-Type", "application/json")
	w.Header().Set("Content-Length", "100")
	w.WriteHeader(http.StatusCreated)
	_, _ = io.WriteString(w, `{"id": 1, `)
}

// partwayBody is an executor's response body that fails partway.
type partwayBody struct{ read bool }

func (b *partwayBody) Read(p []byte) (int, error) {
	if !b.read {
		b.read = true
		return copy(p, `{"id": 1, `), nil
	}
	return 0, io.ErrUnexpectedEOF
}

func (b *partwayBody) Close() error { return nil }

// SPEC §13 "Support, per origin": a response whose body fails is an answer
// lost, so a keyed create's 201 whose body fails to read carries the key its
// request sent, as the network error a lost response is, the original kept as
// its cause; one whose body fails to decode keeps the decoder's own error,
// type and all, which has no member for a key. Only a request that carried the key yields it: the keyless resend's
// own 201, a PUT and an idempotent POST carrying a caller's key, stay keyless.
func TestIdempotencyKey_OnAKeyedCreatesBodyFailure(t *testing.T) {
	const malformed = `{"id": "not a number"}`
	checkKeyed := func(t *testing.T, err error, code, sent string) {
		t.Helper()
		e := sdkErrorOf(t, err)
		if e.Code != code || e.Retryable || sent == "" || e.IdempotencyKey != sent {
			t.Fatalf("err %#v, want a non-retryable %s carrying the key sent %q", e, code, sent)
		}
		if errors.Unwrap(e) == nil {
			t.Fatal("the body's own failure is not kept as the cause")
		}
	}

	checkDecoder := func(t *testing.T, err error) {
		t.Helper()
		if _, ok := err.(*json.UnmarshalTypeError); !ok { //nolint:errorlint // the point is its own type, not one it wraps
			t.Fatalf("err %#v, want the decoder's own error, unwrapped", err)
		}
	}

	t.Run("client stack: read", func(t *testing.T) {
		srv := &idemServer{}
		client, _ := rywClient(t, srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) { truncated(w) }))
		_, err := createTodo(client, "1")
		checkKeyed(t, err, CodeNetwork, srv.requests()[0].header.Get("Idempotency-Key"))
	})
	t.Run("client stack: decode", func(t *testing.T) {
		srv := &idemServer{}
		client, _ := rywClient(t, srv.handler(func(_ int, w http.ResponseWriter, _ *http.Request) {
			status(w, http.StatusCreated, malformed)
		}))
		_, err := createTodo(client, "1")
		checkDecoder(t, err)
	})
	t.Run("executor: read", func(t *testing.T) {
		client, seen := executorClient(func(_ int, _ *ExecutorRequest) (*http.Response, error) {
			resp := executorResponse(http.StatusCreated, "")
			resp.Body = &partwayBody{}
			return resp, nil
		})
		_, err := createTodo(client, "1")
		checkKeyed(t, err, CodeNetwork, (*seen)[0].Header.Get("Idempotency-Key"))
	})
	t.Run("executor: decode", func(t *testing.T) {
		client, seen := executorClient(func(_ int, _ *ExecutorRequest) (*http.Response, error) {
			return executorResponse(http.StatusCreated, malformed), nil
		})
		_, err := createTodo(client, "1")
		checkDecoder(t, err)
		if len(*seen) != 1 {
			t.Fatalf("%d executes, want the create sent once", len(*seen))
		}
	})

	t.Run("the caller's deadline while reading", func(t *testing.T) {
		ctx, cancel := context.WithTimeout(context.Background(), 200*time.Millisecond)
		defer cancel()
		client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
			_, _ = io.Copy(io.Discard, r.Body)
			w.Header().Set("Content-Type", "application/json")
			w.Header().Set("Content-Length", "100")
			w.WriteHeader(http.StatusCreated)
			_, _ = io.WriteString(w, `{"id": 1, `)
			w.(http.Flusher).Flush()
			<-r.Context().Done()
		})
		_, err := createTodoCtx(ctx, client)
		if !errors.Is(err, context.DeadlineExceeded) || errorKeyOf(err) != "" {
			t.Fatalf("err %#v, want the caller's deadline as it is", err)
		}
	})

	refuse := `{"error": "Idempotency refusal", "code": "idempotency_unsupported"}`
	t.Run("the keyless resend's own 201", func(t *testing.T) {
		for name, answer := range map[string]func(http.ResponseWriter){
			"read":   truncated,
			"decode": func(w http.ResponseWriter) { status(w, http.StatusCreated, malformed) },
		} {
			srv := &idemServer{}
			client, _ := rywClient(t, srv.handler(func(n int, w http.ResponseWriter, _ *http.Request) {
				if n == 1 {
					status(w, http.StatusBadRequest, refuse)
					return
				}
				answer(w)
			}))
			_, err := createTodo(client, "1")
			if reqs := srv.requests(); len(reqs) != 2 || reqs[1].header.Get("Idempotency-Key") != "" {
				t.Fatalf("%s: %d requests, want the keyed create and its keyless resend", name, len(reqs))
			}
			if err == nil || errorKeyOf(err) != "" {
				t.Fatalf("%s: err %#v, want the resend's failure, which sent no key", name, err)
			}
		}
	})
	t.Run("a PUT's and an idempotent POST's", func(t *testing.T) {
		client, _ := rywClient(t, func(w http.ResponseWriter, r *http.Request) {
			_, _ = io.Copy(io.Discard, r.Body)
			status(w, http.StatusOK, `{"id": "not a number", "name": 7`)
		})
		callerKey := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"Idempotency-Key": {`"k"`}}})
		_, err := client.ForAccount("1").Projects().Update(callerKey, 7, &UpdateProjectRequest{Name: "P"})
		if err == nil || errorKeyOf(err) != "" {
			t.Fatalf("a PUT's malformed answer: %#v, want an error carrying no key", err)
		}
		_, err = client.ForAccount("1").Embeds().Create(callerKey, "https://example.com")
		if err == nil || errorKeyOf(err) != "" {
			t.Fatalf("an idempotent POST's malformed answer: %#v, want an error carrying no key", err)
		}
	})
}

// An upload handed to an app executor keeps a way to reopen its RequestBody,
// so a 400 refusing the key it minted is resent once without it: the resend
// hands over the caller's RequestBody itself, unopened and never buffered,
// and the executor reads it through the body's own open. A body that can't
// be reopened (a bare stream through the raw generated method) is sent once,
// and its 400 is the call's answer.
func TestIdempotencyResend_AnUploadUnderAnAppExecutor(t *testing.T) {
	refuse := `{"error": "Idempotency refusal", "code": "idempotency_unsupported"}`
	t.Run("a RequestBody", func(t *testing.T) {
		var opens int
		body := StreamBody("image/png", 3, func() (io.ReadCloser, error) {
			opens++
			return io.NopCloser(strings.NewReader("png")), nil
		})
		var sent []string
		client, seen := executorClient(func(n int, req *ExecutorRequest) (*http.Response, error) {
			rc, err := req.Body.Reader()
			if err != nil {
				return nil, err
			}
			b, _ := io.ReadAll(rc)
			_ = rc.Close()
			sent = append(sent, string(b))
			if n == 1 {
				return executorResponse(http.StatusBadRequest, refuse, "Idempotency-Key-Honored", "?1"), nil
			}
			return executorResponse(http.StatusCreated, `{"attachable_sgid": "sgid"}`), nil
		})
		got, err := client.ForAccount("1").Attachments().CreateFromBody(context.Background(), "a.png", body)
		if err != nil {
			t.Fatalf("the upload failed: %v", err)
		}
		if got.AttachableSGID != "sgid" {
			t.Fatalf("sgid %q", got.AttachableSGID)
		}
		reqs := *seen
		if len(reqs) != 2 || reqs[0].Header.Get("Idempotency-Key") == "" || reqs[1].Header.Get("Idempotency-Key") != "" {
			t.Fatalf("%d executes; want the keyed upload and its keyless resend", len(reqs))
		}
		for i, er := range reqs {
			if er.Body != body {
				t.Fatalf("execute %d was handed %#v, want the caller's RequestBody itself", i+1, er.Body)
			}
		}
		if opens != 2 || len(sent) != 2 || sent[0] != "png" || sent[1] != "png" {
			t.Fatalf("opened %d times, sent %q; want each send read through the body's own open", opens, sent)
		}
	})
	t.Run("a stream that can't be reopened", func(t *testing.T) {
		client, seen := executorClient(func(_ int, _ *ExecutorRequest) (*http.Response, error) {
			return executorResponse(http.StatusBadRequest, refuse, "Idempotency-Key-Honored", "?1"), nil
		})
		client.initGeneratedClient()
		stream := struct{ io.Reader }{strings.NewReader("png")}
		resp, err := client.gen.CreateAttachmentWithBodyWithResponse(context.Background(), "1",
			&generated.CreateAttachmentParams{Name: "a.png"}, "image/png", stream)
		if err != nil {
			t.Fatal(err)
		}
		if resp.StatusCode() != http.StatusBadRequest || len(*seen) != 1 {
			t.Fatalf("status %d after %d executes; want the 400, sent once", resp.StatusCode(), len(*seen))
		}
	})
}
