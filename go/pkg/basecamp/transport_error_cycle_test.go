package basecamp

import (
	"context"
	"errors"
	"fmt"
	"net"
	"net/http"
	"net/url"
	"os"
	"os/exec"
	"runtime/debug"
	"strings"
	"testing"
	"time"
)

// selfUnwrappingError unwraps to itself.
type selfUnwrappingError struct{}

func (e *selfUnwrappingError) Error() string { return "self-unwrapping transport failure" }
func (e *selfUnwrappingError) Unwrap() error { return e }

// selfJoiningError unwraps to itself twice, so that every level of a walk
// branches in two.
type selfJoiningError struct{}

func (e *selfJoiningError) Error() string   { return "self-joining transport failure" }
func (e *selfJoiningError) Unwrap() []error { return []error{e, e} }

// selfExposingError exposes, through As alone, a fresh *url.Error at url
// whose cause is the error itself, so no error in the chain is seen twice.
type selfExposingError struct{ url string }

func (e *selfExposingError) Error() string { return "self-exposing transport failure" }

func (e *selfExposingError) As(target any) bool {
	p, ok := target.(**url.Error)
	if ok {
		*p = &url.Error{Op: "Get", URL: e.url, Err: e}
	}
	return ok
}

// opaqueWrapperError wraps cause and renders none of it.
type opaqueWrapperError struct{ cause error }

func (e *opaqueWrapperError) Error() string { return "wrapped" }
func (e *opaqueWrapperError) Unwrap() error { return e.cause }

// selfReferentialURLError is a *url.Error whose Err is itself.
func selfReferentialURLError(rawURL string) *url.Error {
	e := &url.Error{Op: "Get", URL: rawURL}
	e.Err = e
	return e
}

// cycleShapes are the transport errors that lead back to themselves, built
// for a request to reqURL.
var cycleShapes = map[string]func(reqURL string) error{
	"self-unwrap":        func(string) error { return &selfUnwrappingError{} },
	"self-join":          func(string) error { return &selfJoiningError{} },
	"url-error-self-api": func(reqURL string) error { return selfReferentialURLError(reqURL) },
	"url-error-self-storage": func(string) error {
		return selfReferentialURLError("https://storage.example/blob?sig=" + hopQueryMarker)
	},
	"as-exposing": func(reqURL string) error { return &selfExposingError{url: reqURL} },
}

// cycleChildDone is the line the child prints once every call returned the
// error it should, so that a child that ran no test is not taken for a pass.
const cycleChildDone = "transport error cycle: every call returned a network error"

// TestTransportErrorCycleThroughClient makes calls through clients whose
// transport fails with an error that leads back to itself, by every path a
// transport error takes: the raw path, a typed operation and the default
// executor. The projection's walk, and errors.Is and errors.As beneath it,
// used to follow such an error forever: a stack overflow, a fatal error no
// recover catches, or a hang. Each shape runs in a child test binary with a
// small stack limit and a deadline.
func TestTransportErrorCycleThroughClient(t *testing.T) {
	if shape := os.Getenv("BASECAMP_TRANSPORT_ERROR_CYCLE_CHILD"); shape != "" {
		transportErrorCycleChild(t, shape)
		return
	}
	for shape := range cycleShapes {
		t.Run(shape, func(t *testing.T) {
			t.Parallel()
			ctx, cancel := context.WithTimeout(t.Context(), 60*time.Second)
			defer cancel()
			cmd := exec.CommandContext(ctx, os.Args[0], "-test.run=^TestTransportErrorCycleThroughClient$", "-test.v") //nolint:gosec // re-running this test binary
			cmd.Env = append(os.Environ(), "BASECAMP_TRANSPORT_ERROR_CYCLE_CHILD="+shape)
			out, err := cmd.CombinedOutput()
			if ctx.Err() != nil {
				t.Fatalf("the calls did not return within the deadline\n%s", firstLines(out))
			}
			if err != nil {
				t.Fatalf("child failed: %v\n%s", err, firstLines(out))
			}
			if !strings.Contains(string(out), cycleChildDone) {
				t.Fatalf("child did not make the calls\n%s", firstLines(out))
			}
		})
	}
}

func transportErrorCycleChild(t *testing.T, shape string) {
	debug.SetMaxStack(64 << 20)
	build, ok := cycleShapes[shape]
	if !ok {
		t.Fatalf("unknown shape %q", shape)
	}
	failing := roundTripFunc(func(req *http.Request) (*http.Response, error) {
		return nil, build(req.URL.String())
	})
	cfg := DefaultConfig()
	cfg.BaseURL = "http://127.0.0.1:1"
	opts := []ClientOption{WithTransport(failing), WithMaxRetries(2), WithBaseDelay(time.Millisecond), WithMaxJitter(0)}

	raw := NewClient(cfg, &StaticTokenProvider{Token: "t"}, opts...)
	typed := NewClient(cfg, &StaticTokenProvider{Token: "t"}, opts...)
	viaExec := NewClient(cfg, nil, WithExecutor(NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, opts...)))
	for name, call := range map[string]func(context.Context) error{
		"raw": func(ctx context.Context) error {
			_, err := raw.Get(ctx, "/12345/projects/1.json")
			return err
		},
		"typed": func(ctx context.Context) error {
			_, err := typed.ForAccount("12345").Projects().Get(ctx, 1)
			return err
		},
		"executor": func(ctx context.Context) error {
			_, err := viaExec.ForAccount("12345").Projects().Get(ctx, 1)
			return err
		},
	} {
		err := call(context.Background())
		if name == "typed" {
			// A typed operation returns the transport's failure as the
			// generated client got it, projected (projectingDoer).
			if _, ok := err.(*url.Error); !ok { //nolint:errorlint // the shape is the point
				t.Fatalf("%s: expected the projected *url.Error, got %T: %v", name, err, err)
			}
		} else if sdkErr, ok := errors.AsType[*Error](err); !ok || sdkErr.Code != CodeNetwork {
			t.Fatalf("%s: expected a network *Error, got %T: %v", name, err, err)
		}
		// What comes back is a tree that ends: every rendering, and errors.Is
		// on it, return.
		rendered := renderChain(err)
		assertNoHopMarkers(t, name, rendered)
		if errors.Is(err, context.Canceled) {
			t.Errorf("%s: a transport failure reads as a cancellation", name)
		}
	}
	t.Log(cycleChildDone)
}

// firstLines is the head of a child's output: a stack overflow prints every
// frame.
func firstLines(out []byte) string {
	lines := strings.Split(string(out), "\n")
	if len(lines) > 40 {
		lines = lines[:40]
	}
	return strings.Join(lines, "\n")
}

// TestRedactTransportErrorPastItsBudget checks that the walk's bound drops
// what lies beyond it rather than keeping it: a signed URL nested deeper than
// the walk reaches renders nowhere, a chain within the budget is projected as
// before, and a cycle ends in the bare stand-in.
func TestRedactTransportErrorPastItsBudget(t *testing.T) {
	signedURL := "https://storage.example/blob?sig=" + hopQueryMarker
	signed := &url.Error{Op: "Get", URL: signedURL, Err: errors.New("request " + signedURL + " failed")}
	var deep error = signed
	for range transportErrorWalkBudget * 2 {
		deep = &opaqueWrapperError{cause: deep}
	}
	got := redactTransportError(deep, "")
	if got == deep { //nolint:errorlint // identity is the point
		t.Fatal("an error beyond the walk's reach came back as it was")
	}
	assertNoHopMarkers(t, "past the budget", renderChain(got))

	var shallow error = signed
	for range transportErrorWalkBudget / 2 {
		shallow = &opaqueWrapperError{cause: shallow}
	}
	if got := redactTransportError(shallow, ""); got.Error() != `Get "https://storage.example": transport failure` {
		t.Errorf("a chain within the budget should be projected as before, got %q", got.Error())
	}

	const api = "https://api.example"
	for name, cycle := range map[string]error{
		"self-unwrap":  &url.Error{Op: "Get", URL: api + "/x", Err: &selfUnwrappingError{}},
		"url-self":     selfReferentialURLError(api + "/x"),
		"as-exposing":  &url.Error{Op: "Get", URL: api + "/x", Err: &selfExposingError{url: api + "/x"}},
		"storage-self": selfReferentialURLError(signedURL),
	} {
		got := redactTransportError(cycle, api)
		if !strings.HasSuffix(got.Error(), ": transport failure") {
			t.Errorf("%s: a cycle should end in the bare stand-in, got %q", name, got.Error())
		}
		assertNoHopMarkers(t, name, renderChain(got))
	}
}

// TestRedactTransportErrorWideJoinPastItsBudget checks that a multi-error
// wider than the walk's budget comes back no wider than the budget: the
// members it can't reach share one stand-in rather than each getting one.
func TestRedactTransportErrorWideJoinPastItsBudget(t *testing.T) {
	members := make([]error, 10_000)
	members[0] = &url.Error{Op: "Get", URL: "https://storage.example/blob?sig=" + hopQueryMarker, Err: context.Canceled}
	for i := 1; i < len(members); i++ {
		members[i] = &url.Error{Op: "Get", URL: "https://storage.example/blob", Err: errors.New("refused")}
	}
	got := redactTransportError(errors.Join(members...), "")
	joined, ok := got.(interface{ Unwrap() []error }) //nolint:errorlint // the shape is the point
	if !ok {
		t.Fatalf("got %T, want a multi-error", got)
	}
	if n := len(joined.Unwrap()); n > transportErrorWalkBudget+1 {
		t.Errorf("got %d members, want at most %d", n, transportErrorWalkBudget+1)
	}
	assertNoHopMarkers(t, "wide join", got.Error())
	if !errors.Is(got, context.Canceled) {
		t.Errorf("a member reached within the budget should keep its sentinel, got %v", got)
	}
}

// TestRedactTransportErrorKeepsCallerTreesWithinItsBudget checks that the
// bound touches only what a cycle reaches: a caller's own wide join or deep
// wrap chain, with nothing to project, comes back as it was, and one carrying
// a timeout and a deadline still classifies as one.
func TestRedactTransportErrorKeepsCallerTreesWithinItsBudget(t *testing.T) {
	plain := make([]error, 40)
	for i := range plain {
		plain[i] = errors.New("step failed")
	}
	wide := errors.Join(plain...)
	if got := redactTransportError(wide, ""); got != wide { //nolint:errorlint // identity is the point
		t.Errorf("a join with nothing to project came back changed: %q", got.Error())
	}

	var deep error = &url.Error{Op: "Get", URL: "https://api.example/x", Err: context.Canceled}
	for range 40 {
		deep = &opaqueWrapperError{cause: deep}
	}
	if got := redactTransportError(deep, "https://api.example"); got != deep { //nolint:errorlint // identity is the point
		t.Errorf("a wrap chain with nothing to project came back changed: %q", got.Error())
	}

	var timedOut error = &url.Error{Op: "Get", URL: "https://storage.example/blob", Err: fmt.Errorf("dial: %w", errors.Join(timeoutError{}, context.DeadlineExceeded))}
	for range 40 {
		timedOut = &opaqueWrapperError{cause: timedOut}
	}
	got := ErrNetwork(timedOut)
	if !errors.Is(got, context.DeadlineExceeded) {
		t.Errorf("the deadline was lost: %v", got)
	}
	if ne, ok := errors.AsType[net.Error](got); !ok || !ne.Timeout() {
		t.Errorf("the timeout flag was lost: %v", got)
	}
}

// unwrappingExposingError renders a signed URL, exposes it as a *url.Error
// through As, and also unwraps: to one plain error, or to several.
type unwrappingExposingError struct {
	url  string
	many bool
}

func (e *unwrappingExposingError) Error() string { return "failed at " + e.url }

func (e *unwrappingExposingError) As(target any) bool {
	p, ok := target.(**url.Error)
	if ok {
		*p = &url.Error{Op: "Get", URL: e.url, Err: errors.New("refused")}
	}
	return ok
}

func (e *unwrappingExposingError) Unwrap() error {
	if e.many {
		return nil
	}
	return errors.New("refused")
}

// unwrappingExposingJoinError is unwrappingExposingError unwrapping to several.
type unwrappingExposingJoinError struct{ unwrappingExposingError }

func (e *unwrappingExposingJoinError) Unwrap() []error {
	return []error{errors.New("refused"), errors.New("again")}
}

// TestRedactTransportErrorReadsAsBeforeUnwrap pins that an error exposing a
// *url.Error through As is projected to it even when it also unwraps, beneath
// an API-origin *url.Error too: its own rendering, which names the signed
// URL, is dropped.
func TestRedactTransportErrorReadsAsBeforeUnwrap(t *testing.T) {
	const api = "https://api.example"
	signedURL := "https://storage.example/blob?sig=" + hopQueryMarker
	for name, exposing := range map[string]error{
		"unwrap":       &unwrappingExposingError{url: signedURL},
		"unwrap-multi": &unwrappingExposingJoinError{unwrappingExposingError{url: signedURL, many: true}},
	} {
		for where, err := range map[string]error{
			"bare":         exposing,
			"under-api":    &url.Error{Op: "Get", URL: api + "/x", Err: exposing},
			"wrapped-text": fmt.Errorf("transport: %w", exposing),
		} {
			got := redactTransportError(err, api)
			assertNoHopMarkers(t, name+"/"+where, renderChain(got))
			if !strings.Contains(got.Error(), "https://storage.example") {
				t.Errorf("%s/%s: %q does not name the exposed origin", name, where, got.Error())
			}
		}
	}
}
