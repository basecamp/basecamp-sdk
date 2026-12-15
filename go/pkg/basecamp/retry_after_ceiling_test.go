package basecamp

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"
)

// SPEC §6 "Retry-After Honouring": a Retry-After past RetryAfterCeiling is not
// waited out and the request is not resent. The answer comes back at once as
// the error its status maps to, carrying the server's value.
//
// Every probe here cancels the call from OnRetry, so a loop that would still
// wait the value out returns context.Canceled at once instead of sleeping it:
// the tests fail fast against such a loop rather than hang.

// ceilingHooks counts the requests sent and the retries announced, and
// cancels the call at the first retry.
type ceilingHooks struct {
	NoopHooks
	cancel   context.CancelFunc
	requests atomic.Int32
	retries  atomic.Int32
}

func (h *ceilingHooks) OnRequestStart(ctx context.Context, _ RequestInfo) context.Context {
	h.requests.Add(1)
	return ctx
}

func (h *ceilingHooks) OnRetry(context.Context, RequestInfo, int, error) {
	h.retries.Add(1)
	h.cancel()
}

// ceilingProbe runs call under a cancellable context with ceilingHooks
// installed by newClient, and fails the test if it has not returned within
// 5s.
func ceilingProbe(t *testing.T, call func(ctx context.Context, hooks *ceilingHooks) error) (*ceilingHooks, error) {
	t.Helper()
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	hooks := &ceilingHooks{cancel: cancel}

	done := make(chan error, 1)
	go func() { done <- call(ctx, hooks) }()
	select {
	case err := <-done:
		return hooks, err
	case <-time.After(5 * time.Second):
		t.Fatal("call had not returned 5s after a Retry-After past the ceiling")
		return nil, nil
	}
}

func ceilingGet(t *testing.T, handler http.HandlerFunc) (*ceilingHooks, []time.Duration, error) {
	t.Helper()
	server := httptest.NewServer(handler)
	defer server.Close()
	delays := &delayRecorder{}
	hooks, err := ceilingProbe(t, func(ctx context.Context, hooks *ceilingHooks) error {
		client := NewClient(&Config{BaseURL: server.URL, CacheEnabled: false}, &StaticTokenProvider{Token: "test-token"})
		client.httpOpts.MaxRetries = 3
		client.httpOpts.BaseDelay = time.Millisecond
		client.httpOpts.MaxJitter = time.Millisecond
		client.logger = slog.New(delays)
		client.hooks = hooks
		_, err := client.Get(ctx, "/test.json")
		return err
	})
	return hooks, delays.snapshot(), err
}

func assertNotWaitedOut(t *testing.T, hooks *ceilingHooks, err error, code string, retryAfter int) {
	t.Helper()
	if got := hooks.requests.Load(); got != 1 {
		t.Errorf("sent %d requests, want 1: a Retry-After past the ceiling is not resent", got)
	}
	if got := hooks.retries.Load(); got != 0 {
		t.Errorf("OnRetry fired %d times, want 0: no retry happens", got)
	}
	var apiErr *Error
	if !errors.As(err, &apiErr) {
		t.Fatalf("returned %v, want the *Error the status maps to", err)
	}
	if apiErr.Code != code {
		t.Errorf("Error.Code = %q, want %q", apiErr.Code, code)
	}
	if apiErr.RetryAfter != retryAfter {
		t.Errorf("Error.RetryAfter = %d, want the server's %d", apiErr.RetryAfter, retryAfter)
	}
}

func TestRetryAfterCeiling_Is60Seconds(t *testing.T) {
	if RetryAfterCeiling != 60*time.Second {
		t.Fatalf("RetryAfterCeiling = %v, want 60s", RetryAfterCeiling)
	}
}

func TestRetryAfterCeiling_GET429PastCeilingReturnsRateLimit(t *testing.T) {
	start := time.Now()
	hooks, _, err := ceilingGet(t, rateLimited("86400"))
	assertNotWaitedOut(t, hooks, err, CodeRateLimit, 86400)
	if elapsed := time.Since(start); elapsed > 5*time.Second {
		t.Errorf("took %v, want an immediate return", elapsed)
	}
}

func TestRetryAfterCeiling_GET503PastCeilingReturnsAPIError(t *testing.T) {
	hooks, _, err := ceilingGet(t, serviceUnavailable("86400"))
	assertNotWaitedOut(t, hooks, err, CodeAPI, 86400)
}

func TestRetryAfterCeiling_SaturatedDeltaIsNotWaited(t *testing.T) {
	for _, header := range []string{"99999999999", "1234567890123456789012345"} {
		t.Run(header, func(t *testing.T) {
			hooks, _, err := ceilingGet(t, rateLimited(header))
			assertNotWaitedOut(t, hooks, err, CodeRateLimit, maxRetryAfterSeconds)
		})
	}
}

func TestRetryAfterCeiling_FarFutureHTTPDateIsNotWaited(t *testing.T) {
	hooks, _, err := ceilingGet(t, rateLimited("Fri, 31 Dec 9999 23:59:59 GMT"))
	assertNotWaitedOut(t, hooks, err, CodeRateLimit, maxRetryAfterSeconds)
}

// 60 is the last value waited: the loop computes the 60s wait and announces
// the retry (the probe cancels there). 61 is the first not waited.
func TestRetryAfterCeiling_Boundary(t *testing.T) {
	t.Run("60 is waited", func(t *testing.T) {
		hooks, delays, err := ceilingGet(t, rateLimited("60"))
		if !errors.Is(err, context.Canceled) {
			t.Fatalf("returned %v, want context.Canceled from the wait", err)
		}
		if len(delays) != 1 || delays[0] != 60*time.Second {
			t.Errorf("loop computed %v, want exactly [60s]", delays)
		}
		if got := hooks.retries.Load(); got != 1 {
			t.Errorf("OnRetry fired %d times, want 1", got)
		}
	})
	t.Run("61 is not", func(t *testing.T) {
		hooks, delays, err := ceilingGet(t, rateLimited("61"))
		assertNotWaitedOut(t, hooks, err, CodeRateLimit, 61)
		if len(delays) != 0 {
			t.Errorf("loop computed %v, want no wait", delays)
		}
	})
}

func TestRetryAfterCeiling_DownloadHop1PastCeilingReturnsRateLimit(t *testing.T) {
	var hits atomic.Int32
	apiServer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		hits.Add(1)
		w.Header().Set("Retry-After", "86400")
		w.WriteHeader(http.StatusTooManyRequests)
	}))
	defer apiServer.Close()

	hooks, err := ceilingProbe(t, func(ctx context.Context, hooks *ceilingHooks) error {
		cfg := DefaultConfig()
		cfg.BaseURL = apiServer.URL
		client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"},
			WithMaxRetries(3),
			WithBaseDelay(time.Millisecond),
			WithMaxJitter(time.Millisecond),
			WithTransport(http.DefaultTransport),
			WithHooks(hooks),
		)
		result, err := client.ForAccount("12345").DownloadURL(ctx,
			"https://storage.3.basecamp.com/999/blobs/abc/download/doc.pdf")
		if result != nil {
			_ = result.Body.Close()
		}
		return err
	})
	if got := hits.Load(); got != 1 {
		t.Errorf("hop 1 sent %d times, want 1", got)
	}
	if got := hooks.retries.Load(); got != 0 {
		t.Errorf("OnRetry fired %d times, want 0", got)
	}
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeRateLimit || apiErr.RetryAfter != 86400 {
		t.Fatalf("returned %v, want a rate_limit *Error with RetryAfter 86400", err)
	}
}

// executorCeilingGet runs a typed GET through a client wrapping the default
// executor, which owns the retries there.
func executorCeilingGet(t *testing.T, retryAfter string) (*ceilingHooks, int32, error) {
	t.Helper()
	var hits atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		hits.Add(1)
		w.Header().Set("Retry-After", retryAfter)
		w.WriteHeader(http.StatusTooManyRequests)
	}))
	defer srv.Close()
	hooks, err := ceilingProbe(t, func(ctx context.Context, hooks *ceilingHooks) error {
		cfg := &Config{BaseURL: srv.URL}
		inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"},
			WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond), WithHooks(hooks))
		_, err := NewClient(cfg, nil, WithExecutor(inner)).ForAccount("1").Projects().Get(ctx, 7)
		return err
	})
	return hooks, hits.Load(), err
}

func TestRetryAfterCeiling_DefaultExecutorPastCeilingReturnsTheResponse(t *testing.T) {
	hooks, hits, err := executorCeilingGet(t, "86400")
	if hits != 1 {
		t.Errorf("sent %d requests, want 1", hits)
	}
	if got := hooks.retries.Load(); got != 0 {
		t.Errorf("OnRetry fired %d times, want 0", got)
	}
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeRateLimit || apiErr.RetryAfter != 86400 {
		t.Fatalf("returned %v, want a rate_limit *Error with RetryAfter 86400", err)
	}
}

func TestRetryAfterCeiling_DefaultExecutorWaitsAtTheCeiling(t *testing.T) {
	hooks, hits, err := executorCeilingGet(t, "60")
	if !errors.Is(err, context.Canceled) {
		t.Fatalf("returned %v, want context.Canceled from the wait", err)
	}
	if hits != 1 || hooks.retries.Load() != 1 {
		t.Errorf("sent %d requests and announced %d retries, want 1 and 1", hits, hooks.retries.Load())
	}
}

func TestRetryAfterCeiling_RateLimiterCooldownIsCapped(t *testing.T) {
	now := time.Now()
	rl := newRateLimiter(&RateLimitConfig{
		RequestsPerSecond: 100,
		BurstSize:         10,
		RespectRetryAfter: true,
		Now:               func() time.Time { return now },
	})

	rl.SetRetryAfterDuration(time.Duration(maxRetryAfterSeconds) * time.Second)
	if got := rl.RetryAfterRemaining(); got != RetryAfterCeiling {
		t.Errorf("RetryAfterRemaining = %v, want the %v ceiling", got, RetryAfterCeiling)
	}

	now = now.Add(RetryAfterCeiling + time.Second)
	if !rl.Allow() {
		t.Error("Allow should succeed once the capped cooldown has passed")
	}
}
