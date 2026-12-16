package basecamp

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net"
	"net/http"
	"net/url"
	"strings"
	"sync"
	"testing"
	"time"
)

// The markers a followed hop's URL and body carry: none may reach an error,
// a hook or a log line past the hop's origin.
const (
	hopPathMarker  = "hoppathmarker"
	hopQueryMarker = "hopquerymarker"
	hopBodyMarker  = "hopbodymarker"
)

// hopTarget is where the API's 302 points: a signed-looking path and query on
// origin.
func hopTarget(origin string) string {
	return origin + "/bucket/" + hopPathMarker + "/file.json?X-Signature=" + hopQueryMarker
}

// hopHooks records everything the request-level hooks are handed.
type hopHooks struct {
	NoopHooks
	mu      sync.Mutex
	urls    []string
	errs    []string
	retries []string
}

func (h *hopHooks) OnRequestStart(ctx context.Context, info RequestInfo) context.Context {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.urls = append(h.urls, info.URL)
	return ctx
}

func (h *hopHooks) OnRequestEnd(_ context.Context, info RequestInfo, result RequestResult) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.urls = append(h.urls, info.URL)
	if result.Error != nil {
		h.errs = append(h.errs, renderChain(result.Error))
	}
}

func (h *hopHooks) OnRetry(_ context.Context, info RequestInfo, _ int, err error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.urls = append(h.urls, info.URL)
	if err != nil {
		h.retries = append(h.retries, renderChain(err))
	}
}

func (h *hopHooks) rendered() string {
	h.mu.Lock()
	defer h.mu.Unlock()
	return strings.Join(h.urls, "\n") + "\n" + strings.Join(h.errs, "\n") + "\n" + strings.Join(h.retries, "\n")
}

func (h *hopHooks) sawPrefix(origin string) bool {
	h.mu.Lock()
	defer h.mu.Unlock()
	for _, u := range h.urls {
		if strings.HasPrefix(u, origin) {
			return true
		}
	}
	return false
}

func (h *hopHooks) sawURL(want string) bool {
	h.mu.Lock()
	defer h.mu.Unlock()
	for _, u := range h.urls {
		if u == want {
			return true
		}
	}
	return false
}

// renderChain is every rendering of err a caller could print: its text under
// the common verbs and that of every error its Unwrap tree reaches.
func renderChain(err error) string {
	var b strings.Builder
	var walk func(error)
	walk = func(e error) {
		if e == nil {
			return
		}
		fmt.Fprintf(&b, "%v | %+v | %s\n", e, e, e.Error())
		switch u := e.(type) { //nolint:errorlint // walking the tree node by node
		case interface{ Unwrap() []error }:
			for _, m := range u.Unwrap() {
				walk(m)
			}
		case interface{ Unwrap() error }:
			walk(u.Unwrap())
		}
	}
	walk(err)
	return b.String()
}

func assertNoHopMarkers(t *testing.T, where, text string) {
	t.Helper()
	for _, m := range []string{hopPathMarker, hopQueryMarker, hopBodyMarker} {
		if strings.Contains(text, m) {
			t.Errorf("%s carries %q:\n%s", where, m, text)
		}
	}
}

// deadOrigin is an origin nothing listens on.
func deadOrigin(t *testing.T) string {
	t.Helper()
	ln, err := (&net.ListenConfig{}).Listen(context.Background(), "tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	origin := "http://" + ln.Addr().String()
	_ = ln.Close()
	return origin
}

// hopClients builds, against an API at apiURL, the three stacks a followed
// hop can pass through: the raw path, a typed operation and the default
// executor. Each records its hooks and debug log.
type hopStack struct {
	name  string
	call  func(ctx context.Context) error
	hooks *hopHooks
	log   *bytes.Buffer
}

func hopStacks(t *testing.T, apiURL string) []hopStack {
	t.Helper()
	cfg := DefaultConfig()
	cfg.BaseURL = apiURL
	opts := func(h *hopHooks, log *bytes.Buffer) []ClientOption {
		return []ClientOption{
			WithHooks(h),
			WithLogger(slog.New(slog.NewTextHandler(log, &slog.HandlerOptions{Level: slog.LevelDebug}))),
			WithMaxRetries(2), WithBaseDelay(time.Millisecond), WithMaxJitter(0),
		}
	}
	var stacks []hopStack

	rawHooks, rawLog := &hopHooks{}, &bytes.Buffer{}
	raw := NewClient(cfg, &StaticTokenProvider{Token: "t"}, opts(rawHooks, rawLog)...)
	stacks = append(stacks, hopStack{"raw", func(ctx context.Context) error {
		_, err := raw.Get(ctx, "/12345/projects/1.json")
		return err
	}, rawHooks, rawLog})

	typedHooks, typedLog := &hopHooks{}, &bytes.Buffer{}
	typed := NewClient(cfg, &StaticTokenProvider{Token: "t"}, opts(typedHooks, typedLog)...)
	stacks = append(stacks, hopStack{"typed", func(ctx context.Context) error {
		_, err := typed.ForAccount("12345").Projects().Get(ctx, 1)
		return err
	}, typedHooks, typedLog})

	execHooks, execLog := &hopHooks{}, &bytes.Buffer{}
	ex := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, opts(execHooks, execLog)...)
	viaExec := NewClient(cfg, nil, WithExecutor(ex), WithHooks(execHooks),
		WithLogger(slog.New(slog.NewTextHandler(execLog, &slog.HandlerOptions{Level: slog.LevelDebug}))))
	stacks = append(stacks, hopStack{"executor", func(ctx context.Context) error {
		_, err := viaExec.ForAccount("12345").Projects().Get(ctx, 1)
		return err
	}, execHooks, execLog})
	return stacks
}

// TestFollowedHopDialFailureNamesItsOriginAlone pins that a hop net/http
// follows, whose host refuses the connection, reaches the caller's error, the
// hooks and the log as its origin: no path, no query.
func TestFollowedHopDialFailureNamesItsOriginAlone(t *testing.T) {
	dead := deadOrigin(t)
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Location", hopTarget(dead))
		w.WriteHeader(http.StatusFound)
	})
	for _, s := range hopStacks(t, api.URL) {
		t.Run(s.name, func(t *testing.T) {
			err := s.call(context.Background())
			if err == nil {
				t.Fatal("want a network error from the hop")
			}
			if !s.hooks.sawPrefix(dead) {
				t.Fatalf("hooks never saw a request to %s: the hop was not followed:\n%s", dead, s.hooks.rendered())
			}
			if !s.hooks.sawURL(dead) {
				t.Errorf("hooks never saw the hop as its origin %s:\n%s", dead, s.hooks.rendered())
			}
			assertNoHopMarkers(t, "error", renderChain(err))
			assertNoHopMarkers(t, "hooks", s.hooks.rendered())
			assertNoHopMarkers(t, "log", s.log.String())
			if !strings.Contains(err.Error(), dead) {
				t.Errorf("error %q does not name the hop's origin %s", err, dead)
			}
			if sdkErr, ok := errors.AsType[*Error](err); ok {
				if sdkErr.Code != CodeNetwork {
					t.Errorf("code = %q, want %q", sdkErr.Code, CodeNetwork)
				}
				assertNoHopMarkers(t, "hint", sdkErr.Hint)
			} else if _, ok := errors.AsType[*url.Error](err); !ok {
				t.Errorf("err = %T, want a *url.Error or a network *Error", err)
			}
		})
	}
}

// TestFollowedHopRefusalIsMappedByStatus pins that a hop's 4xx or 5xx is
// mapped by its status alone: the storage host's document is not the API's
// to describe a failure with, and can echo what it refused.
func TestFollowedHopRefusalIsMappedByStatus(t *testing.T) {
	for _, tc := range []struct {
		status int
		code   string
	}{
		{http.StatusUnprocessableEntity, CodeValidation},
		{http.StatusBadRequest, CodeValidation},
		{http.StatusNotFound, CodeNotFound},
		{http.StatusConflict, CodeAPI},
		{http.StatusInsufficientStorage, CodeLimitExceeded},
	} {
		t.Run(fmt.Sprint(tc.status), func(t *testing.T) {
			storage := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(tc.status)
				_, _ = io.WriteString(w, `{"error":"`+hopBodyMarker+` `+r.URL.RawQuery+`","error_description":"`+hopBodyMarker+`","message":"`+hopBodyMarker+`","errors":{"base":["`+hopBodyMarker+`"]}}`)
			})
			api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
				w.Header().Set("Location", hopTarget(storage.URL))
				w.WriteHeader(http.StatusFound)
			})
			for _, s := range hopStacks(t, api.URL) {
				t.Run(s.name, func(t *testing.T) {
					before := storage.count()
					err := s.call(context.Background())
					if storage.count() == before {
						t.Fatal("the hop was not followed")
					}
					sdkErr, ok := errors.AsType[*Error](err)
					if !ok {
						t.Fatalf("err = %T %v, want *Error", err, err)
					}
					if sdkErr.Code != tc.code || sdkErr.HTTPStatus != tc.status {
						t.Errorf("code, status = %q, %d; want %q, %d", sdkErr.Code, sdkErr.HTTPStatus, tc.code, tc.status)
					}
					assertNoHopMarkers(t, "error", renderChain(err))
					assertNoHopMarkers(t, "error hint", sdkErr.Hint)
					if len(sdkErr.FieldErrors) != 0 {
						t.Errorf("field errors = %v, want none from a hop", sdkErr.FieldErrors)
					}
					if !s.hooks.sawURL(storage.URL) {
						t.Errorf("hooks never saw the hop as its origin %s:\n%s", storage.URL, s.hooks.rendered())
					}
					assertNoHopMarkers(t, "hooks", s.hooks.rendered())
					assertNoHopMarkers(t, "log", s.log.String())
				})
			}
		})
	}
}

// TestSameURLRedirectRefusalIsMappedByStatus pins that a redirect back to
// the URL just requested still marks the answer as a hop's: it is mapped by
// its status alone through every stack, a wrapped default executor included,
// though the final URL is the one the SDK sent.
func TestSameURLRedirectRefusalIsMappedByStatus(t *testing.T) {
	var mu sync.Mutex
	seen := map[string]bool{}
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		// The first request for a URL is redirected back to it; the second
		// is refused.
		first := !seen[r.URL.RequestURI()]
		seen[r.URL.RequestURI()] = true
		mu.Unlock()
		if first {
			w.Header().Set("Location", r.URL.RequestURI())
			w.WriteHeader(http.StatusFound)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnprocessableEntity)
		_, _ = io.WriteString(w, `{"error":"`+hopBodyMarker+`","errors":{"base":["`+hopBodyMarker+`"]}}`)
	})
	for _, s := range hopStacks(t, api.URL) {
		t.Run(s.name, func(t *testing.T) {
			mu.Lock()
			clear(seen)
			mu.Unlock()
			err := s.call(context.Background())
			sdkErr, ok := errors.AsType[*Error](err)
			if !ok {
				t.Fatalf("err = %T %v, want *Error", err, err)
			}
			if sdkErr.Code != CodeValidation || sdkErr.HTTPStatus != http.StatusUnprocessableEntity {
				t.Errorf("code, status = %q, %d; want %q, 422", sdkErr.Code, sdkErr.HTTPStatus, CodeValidation)
			}
			assertNoHopMarkers(t, "error", renderChain(err))
			assertNoHopMarkers(t, "error hint", sdkErr.Hint)
			if len(sdkErr.FieldErrors) != 0 {
				t.Errorf("field errors = %v, want none from a hop", sdkErr.FieldErrors)
			}
		})
	}
}

// TestFollowedHopBrokenRefusalBodyIsMappedByStatus pins that a hop's
// refusal whose body fails to read, with a read error quoting the body, is
// still mapped by its status alone: typed operations never read that body.
func TestFollowedHopBrokenRefusalBodyIsMappedByStatus(t *testing.T) {
	storage := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		conn, buf, err := w.(http.Hijacker).Hijack()
		if err != nil {
			t.Errorf("hijack: %v", err)
			return
		}
		defer func() { _ = conn.Close() }()
		// A chunked 422 whose trailer is a malformed header line: the read
		// error net/http reports quotes that line.
		_, _ = buf.WriteString("HTTP/1.1 422 Unprocessable Entity\r\nContent-Type: application/json\r\n" +
			"Transfer-Encoding: chunked\r\n\r\n2\r\n{}\r\n0\r\n" + hopBodyMarker + "\r\n\r\n")
		_ = buf.Flush()
	})
	api := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Location", hopTarget(storage.URL))
		w.WriteHeader(http.StatusFound)
	})
	for _, s := range hopStacks(t, api.URL) {
		t.Run(s.name, func(t *testing.T) {
			err := s.call(context.Background())
			sdkErr, ok := errors.AsType[*Error](err)
			if !ok {
				t.Fatalf("err = %T %v, want *Error", err, err)
			}
			if sdkErr.Code != CodeValidation || sdkErr.HTTPStatus != http.StatusUnprocessableEntity {
				t.Errorf("code, status = %q, %d; want %q, 422", sdkErr.Code, sdkErr.HTTPStatus, CodeValidation)
			}
			assertNoHopMarkers(t, "error", renderChain(err))
			assertNoHopMarkers(t, "hooks", s.hooks.rendered())
			assertNoHopMarkers(t, "log", s.log.String())
		})
	}
}

// TestAPIOriginNetworkFailureNamesOriginAndPath pins the other side: a
// failure on a URL the SDK built for the API still names its origin and path,
// with the transport's own text, and never the query.
func TestAPIOriginNetworkFailureNamesOriginAndPath(t *testing.T) {
	dead := deadOrigin(t)
	cfg := DefaultConfig()
	cfg.BaseURL = dead
	client := NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithMaxRetries(1))

	_, err := client.Get(context.Background(), "/12345/projects.json?status=archived")
	sdkErr, ok := errors.AsType[*Error](err)
	if !ok || sdkErr.Code != CodeNetwork {
		t.Fatalf("err = %#v, want a network *Error", err)
	}
	if want := dead + "/12345/projects.json"; !strings.Contains(sdkErr.Hint, want) {
		t.Errorf("hint %q does not name %s", sdkErr.Hint, want)
	}
	if !strings.Contains(sdkErr.Hint, "connect") {
		t.Errorf("hint %q lost the transport's own text", sdkErr.Hint)
	}
	if strings.Contains(renderChain(err), "status=archived") {
		t.Errorf("error renders the query:\n%s", renderChain(err))
	}

	_, err = client.ForAccount("12345").Projects().List(context.Background(), &ProjectListOptions{Status: "archived"})
	if !strings.Contains(err.Error(), dead+"/12345/projects.json") {
		t.Errorf("typed error %q does not name origin and path", err)
	}
	if strings.Contains(renderChain(err), "status=archived") {
		t.Errorf("typed error renders the query:\n%s", renderChain(err))
	}
}

// timeoutError is a transport failure that reports itself a timeout.
type timeoutError struct{}

func (timeoutError) Error() string   { return "i/o timeout " + hopQueryMarker }
func (timeoutError) Timeout() bool   { return true }
func (timeoutError) Temporary() bool { return true }

// TestErrNetworkProjectsTheURLsItRenders pins the exported constructor: a
// *url.Error in the cause renders as its origin, beneath it only the
// failure's classification, and errors.Is and net.Error still see what it
// was.
func TestErrNetworkProjectsTheURLsItRenders(t *testing.T) {
	signed := hopTarget("https://storage.example")
	for _, tc := range []struct {
		name    string
		cause   error
		timeout bool
		is      error
	}{
		{"plain", &url.Error{Op: "Get", URL: signed, Err: errors.New("refused at " + signed)}, false, nil},
		{"wrapped", fmt.Errorf("fetching %s: %w", signed, &url.Error{Op: "Get", URL: signed, Err: timeoutError{}}), true, nil},
		{"deadline", &url.Error{Op: "Get", URL: signed, Err: fmt.Errorf("%s: %w", signed, context.DeadlineExceeded)}, false, context.DeadlineExceeded},
		{"joined", errors.Join(&url.Error{Op: "Get", URL: signed, Err: context.Canceled}, errors.New(signed)), false, context.Canceled},
	} {
		t.Run(tc.name, func(t *testing.T) {
			e := ErrNetwork(tc.cause)
			assertNoHopMarkers(t, "error", renderChain(e))
			if !strings.Contains(e.Hint, "https://storage.example") {
				t.Errorf("hint %q does not name the origin", e.Hint)
			}
			if _, ok := errors.AsType[*url.Error](e); !ok {
				t.Error("the projection lost the *url.Error")
			}
			if ne, ok := errors.AsType[net.Error](e); tc.timeout && (!ok || !ne.Timeout()) {
				t.Error("the projection lost the timeout flag")
			}
			if tc.is != nil && !errors.Is(e, tc.is) {
				t.Errorf("errors.Is(%v) lost", tc.is)
			}
		})
	}
	if e := ErrNetwork(errors.New("connection refused")); e.Hint != "connection refused" {
		t.Errorf("a cause with no URL changed: hint %q", e.Hint)
	}
}

// TestAuthorizationHopRefusalIsMappedByStatus pins that GetInfo, which
// follows a redirect, maps a hop's refusal by its status alone.
func TestAuthorizationHopRefusalIsMappedByStatus(t *testing.T) {
	storage := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusForbidden)
		_, _ = io.WriteString(w, hopBodyMarker+" "+r.URL.RawQuery)
	})
	endpoint := newCountingServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Location", hopTarget(storage.URL))
		w.WriteHeader(http.StatusFound)
	})
	hooks, log := &hopHooks{}, &bytes.Buffer{}
	client := NewClient(DefaultConfig(), &StaticTokenProvider{Token: "t"}, WithHooks(hooks),
		WithLogger(slog.New(slog.NewTextHandler(log, &slog.HandlerOptions{Level: slog.LevelDebug}))))

	_, err := client.Authorization().GetInfo(context.Background(), &GetInfoOptions{Endpoint: endpoint.URL + "/authorization.json"})
	if storage.count() == 0 {
		t.Fatal("the hop was not followed")
	}
	sdkErr, ok := errors.AsType[*Error](err)
	if !ok || sdkErr.HTTPStatus != http.StatusForbidden {
		t.Fatalf("err = %#v, want the hop's 403", err)
	}
	assertNoHopMarkers(t, "error", renderChain(err))
	assertNoHopMarkers(t, "hooks", hooks.rendered())
	assertNoHopMarkers(t, "log", log.String())
}

// TestExecutorTimeoutKeepsItsSentinelAndProjects pins that an app executor's
// timeout carrying a transport failure is still ErrExecutorTimeout to
// errors.Is once the failure's URL is projected.
func TestExecutorTimeoutKeepsItsSentinelAndProjects(t *testing.T) {
	signed := hopTarget("https://storage.example")
	ex := ExecutorFunc(func(context.Context, *ExecutorRequest) (*http.Response, error) {
		return nil, fmt.Errorf("%w: %w", ErrExecutorTimeout, &url.Error{Op: "Get", URL: signed, Err: timeoutError{}})
	})
	cfg := DefaultConfig()
	cfg.BaseURL = "https://3.basecampapi.com"
	client := NewClient(cfg, nil, WithExecutor(ex))

	_, err := client.Get(context.Background(), "/12345/projects.json")
	sdkErr, ok := errors.AsType[*Error](err)
	if !ok || sdkErr.Code != CodeNetwork {
		t.Fatalf("err = %#v, want a network *Error", err)
	}
	if !errors.Is(err, ErrExecutorTimeout) {
		t.Errorf("errors.Is(err, ErrExecutorTimeout) = false: %v", err)
	}
	assertNoHopMarkers(t, "error", renderChain(err))
}
