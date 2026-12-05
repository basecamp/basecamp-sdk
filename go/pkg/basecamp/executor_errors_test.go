package basecamp

import (
	"context"
	"errors"
	"net"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"
	"time"
)

// appOfflineError is an app executor's own error type, as its UI matches it.
type appOfflineError struct{ reason string }

func (e *appOfflineError) Error() string { return "app offline: " + e.reason }

func throwing(err error) *fakeExecutor {
	return &fakeExecutor{respond: func(int, *ExecutorRequest) (*http.Response, error) { return nil, err }}
}

// requestEndErrors records what OnRequestEnd and OnOperationEnd see.
type requestEndErrors struct {
	NoopHooks
	mu      sync.Mutex
	request []error
	opEnds  []error
}

func (h *requestEndErrors) OnRequestEnd(_ context.Context, _ RequestInfo, r RequestResult) {
	h.mu.Lock()
	h.request = append(h.request, r.Error)
	h.mu.Unlock()
}

func (h *requestEndErrors) OnOperationEnd(_ context.Context, _ OperationInfo, err error, _ time.Duration) {
	h.mu.Lock()
	h.opEnds = append(h.opEnds, err)
	h.mu.Unlock()
}

// SPEC §13 "The executor's own errors are the app's": an error the executor
// returns reaches the caller, and OnRequestEnd, as the same instance.
func TestExecutor_ForeignErrorPassesThroughUnchanged(t *testing.T) {
	thrown := &appOfflineError{reason: "airplane mode"}
	hooks := &requestEndErrors{}
	f := throwing(thrown)
	c, account := executorAccount(t, f, nil, WithHooks(hooks))

	calls := map[string]func() error{
		"typed GET":     func() error { _, err := account.Projects().List(context.Background(), nil); return err },
		"typed GET one": func() error { _, err := account.Projects().Get(context.Background(), 7); return err },
		"typed POST": func() error {
			_, err := account.Projects().Create(context.Background(), &CreateProjectRequest{Name: "x"})
			return err
		},
		"raw GET": func() error { _, err := c.Get(context.Background(), "/1/projects.json"); return err },
		"raw POST": func() error {
			_, err := c.Post(context.Background(), "/1/projects.json", map[string]string{"name": "x"})
			return err
		},
	}
	for name, call := range calls {
		err := call()
		if err != error(thrown) {
			t.Fatalf("%s: got %T %v, want the executor's own instance", name, err, err)
		}
		var sdkErr *Error
		if errors.As(err, &sdkErr) {
			t.Fatalf("%s: surfaced as a %s *Error", name, sdkErr.Code)
		}
	}
	if f.count() != len(calls) {
		t.Fatalf("%d executes for %d calls", f.count(), len(calls))
	}
	hooks.mu.Lock()
	defer hooks.mu.Unlock()
	if len(hooks.request) != len(calls) {
		t.Fatalf("OnRequestEnd fired %d times, want %d", len(hooks.request), len(calls))
	}
	for i, err := range hooks.request {
		if err != error(thrown) {
			t.Fatalf("OnRequestEnd %d saw %T %v, want the instance the caller got", i, err, err)
		}
	}
	for i, err := range hooks.opEnds {
		if err != error(thrown) {
			t.Fatalf("OnOperationEnd %d saw %T %v, want the instance the caller got", i, err, err)
		}
	}
}

// The defined outcomes keep their mapping beside the pass-through.
func TestExecutor_DefinedOutcomesStillMap(t *testing.T) {
	for _, tc := range []struct {
		err       error
		code      string
		retryable bool
	}{{ErrCacheMiss, CodeCacheMiss, false}, {ErrExecutorTimeout, CodeNetwork, true}} {
		_, account := executorAccount(t, throwing(tc.err), nil)
		_, err := account.Projects().List(context.Background(), nil)
		if e := asError(t, err); e.Code != tc.code || e.Retryable != tc.retryable || !errors.Is(err, tc.err) {
			t.Fatalf("%v: got %+v", tc.err, e)
		}
	}
	// An SDK error the executor returns passes as itself.
	verdict := ErrAPI(502, "upstream")
	_, account := executorAccount(t, throwing(verdict), nil)
	if _, err := account.Projects().List(context.Background(), nil); err != error(verdict) {
		t.Fatalf("SDK error: got %T %v, want the same *Error", err, err)
	}
}

// Download hop 1 keeps the opaque projection (SPEC §9, §14): the executor's
// instance never reaches the caller or OnRequestEnd.
func TestExecutor_DownloadHop1ForeignErrorStaysOpaque(t *testing.T) {
	thrown := &appOfflineError{reason: "https://3.basecampapi.com/1/blobs/x/download/a.txt?sig=SECRET"}
	hooks := &requestEndErrors{}
	_, account := executorAccount(t, throwing(thrown), nil, WithHooks(hooks))
	_, err := account.DownloadURL(context.Background(), "https://3.basecampapi.com/1/blobs/x/download/a.txt")
	e := asError(t, err)
	var leaked *appOfflineError
	if e.Code != CodeNetwork || errors.As(err, &leaked) || e.Message != "Network error" {
		t.Fatalf("hop 1: got %T %+v, want the fixed network error without the executor's instance", err, e)
	}
	hooks.mu.Lock()
	defer hooks.mu.Unlock()
	if len(hooks.request) != 1 || errors.As(hooks.request[0], &leaked) {
		t.Fatalf("OnRequestEnd saw %v, want the projection", hooks.request)
	}
	if he, ok := hooks.request[0].(*Error); !ok || he.Code != CodeNetwork {
		t.Fatalf("OnRequestEnd saw %T %v, want the network projection", hooks.request[0], hooks.request[0])
	}
}

// loggingExecutor wraps another executor, as an app that only logs does.
type loggingExecutor struct{ inner Executor }

func (x loggingExecutor) Execute(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
	return x.inner.Execute(ctx, req)
}

// A wrapped default executor's transport failure is still the SDK's network
// error: the default executor maps it itself, so the pass-through does not
// leak a raw *url.Error.
func TestExecutor_WrappedDefaultExecutorTransportFailureIsNetwork(t *testing.T) {
	srv := httptest.NewServer(http.NotFoundHandler())
	base := srv.URL
	srv.Close() // connection refused from here on
	de := NewDefaultExecutor(&Config{BaseURL: base}, &StaticTokenProvider{Token: "t"},
		WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond), WithMaxRetries(2))
	for name, e := range map[string]Executor{"bare": de, "wrapped": loggingExecutor{de}} {
		c := NewClient(&Config{BaseURL: base}, nil, WithExecutor(e))
		account := c.ForAccount("1")
		_, err := account.Projects().List(context.Background(), nil)
		if got := asError(t, err); got.Code != CodeNetwork || !got.Retryable {
			t.Fatalf("%s GET: got %+v", name, got)
		}
		var opErr *net.OpError
		if !errors.As(err, &opErr) {
			t.Fatalf("%s GET: the transport's error is not the cause: %v", name, err)
		}
		_, err = account.Projects().Create(context.Background(), &CreateProjectRequest{Name: "x"})
		if got := asError(t, err); got.Code != CodeNetwork {
			t.Fatalf("%s POST: got %+v", name, got)
		}
	}
	// Cancellation is still the caller's own, not a network error.
	ctx, cancel := context.WithCancel(context.Background())
	cancel()
	c := NewClient(&Config{BaseURL: base}, nil, WithExecutor(loggingExecutor{de}))
	_, err := c.ForAccount("1").Projects().List(ctx, nil)
	var e *Error
	if !errors.Is(err, context.Canceled) || errors.As(err, &e) {
		t.Fatalf("cancelled: got %T %v, want bare cancellation", err, err)
	}
}

type erroringTokenProvider struct{ err error }

func (p erroringTokenProvider) AccessToken(context.Context) (string, error) { return "", p.err }

// SPEC section 13: what the app's token provider returns inside a wrapped
// default executor reaches the caller as the same error, as from a client with
// no executor; one shaped like an outcome (ErrExecutorTimeout) reads as that
// outcome, since nothing outside the executor says whose code returned it.
func TestExecutor_WrappedDefaultExecutorTokenProviderError(t *testing.T) {
	srv := httptest.NewServer(http.NotFoundHandler())
	defer srv.Close()

	thrown := &appOfflineError{reason: "keychain locked"}
	de := NewDefaultExecutor(&Config{BaseURL: srv.URL}, erroringTokenProvider{thrown})
	wrapped := NewClient(&Config{BaseURL: srv.URL}, nil, WithExecutor(loggingExecutor{de}))
	executorless := NewClient(&Config{BaseURL: srv.URL}, erroringTokenProvider{thrown})
	for name, c := range map[string]*Client{"wrapped": wrapped, "executorless": executorless} {
		_, err := c.ForAccount("1").Projects().Get(context.Background(), 1)
		if err != error(thrown) {
			t.Fatalf("%s: got %T %v, want the token provider's own error", name, err, err)
		}
	}

	timing := NewDefaultExecutor(&Config{BaseURL: srv.URL}, erroringTokenProvider{ErrExecutorTimeout})
	c := NewClient(&Config{BaseURL: srv.URL}, nil, WithExecutor(loggingExecutor{timing}))
	_, err := c.ForAccount("1").Projects().Get(context.Background(), 1)
	if got := asError(t, err); got.Code != CodeNetwork || !got.Retryable {
		t.Fatalf("timeout-shaped: got %+v, want a retryable network error", got)
	}
}

// The hand-written composites hand a foreign executor error on as the same
// instance; the filing waits keep it as their wrapper's Err (their documented
// non-unwrapping contract), and ExpandMentions keeps it reachable through its
// annotation.
func TestExecutor_ForeignErrorThroughComposites(t *testing.T) {
	thrown := &appOfflineError{reason: "composite"}
	_, account := executorAccount(t, throwing(thrown), nil)
	ctx := context.Background()
	title := "t"

	same := map[string]func() error{
		"Todos.Update": func() error { _, err := account.Todos().Update(ctx, 1, &UpdateTodoRequest{Content: "x"}); return err },
		"Todolists.Update": func() error {
			_, err := account.Todolists().Update(ctx, 1, &UpdateTodolistRequest{Name: "x"})
			return err
		},
		"Documents.Update": func() error {
			_, err := account.Documents().Update(ctx, 1, &UpdateDocumentRequest{Title: "x"})
			return err
		},
		"Cards.Update": func() error { _, err := account.Cards().Update(ctx, 1, &UpdateCardRequest{Title: &title}); return err },
		"Schedules.UpdateEntry": func() error {
			_, err := account.Schedules().UpdateEntry(ctx, 1, &UpdateScheduleEntryRequest{Summary: &title})
			return err
		},
		"Recordings.Summarize (chat line, Campfire discovery)": func() error {
			_, err := account.Recordings().Summarize(ctx, RecordingRef{BucketID: 2, RecordingID: 3, RecordingType: "Chat::Lines::Text"})
			return err
		},
		"Recordings.Summarize (comment)": func() error {
			_, err := account.Recordings().Summarize(ctx, RecordingRef{BucketID: 2, RecordingID: 3, RecordingType: "Comment"})
			return err
		},
	}
	for name, call := range same {
		if err := call(); err != error(thrown) {
			t.Errorf("%s: got %T %v, want the executor's own instance", name, err, err)
		}
	}

	_, err := account.Comments().ExpandMentions(ctx, "<p>hi</p>", []int64{5})
	if !errors.Is(err, thrown) {
		t.Errorf("ExpandMentions: got %T %v, want the instance reachable", err, err)
	}
	var sdkErr *Error
	if errors.As(err, &sdkErr) {
		t.Errorf("ExpandMentions: surfaced as a %s *Error", sdkErr.Code)
	}

	_, err = account.Recordings().MoveAndWait(ctx, 1, &MoveRecordingRequest{FilingDestinationID: 2}, nil)
	var started *FilingMayHaveStartedError
	if !errors.As(err, &started) || started.Err != error(thrown) {
		t.Errorf("MoveAndWait: got %T %v, want FilingMayHaveStartedError carrying the instance", err, err)
	}
}
