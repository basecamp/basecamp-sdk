package basecamp

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"net/url"
	"strings"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/projection"
)

func TestLogURLKeepsRouteLiteralsOnly(t *testing.T) {
	for raw, want := range map[string]string{
		"https://3.basecampapi.com/999/buckets/1/todos/2.json":           "https://3.basecampapi.com/*/buckets/*/todos/*.json",
		"https://3.basecampapi.com/999/my/unreads/BAh7sgid--abc":         "https://3.basecampapi.com/*/my/unreads/*",
		"https://3.basecampapi.com/999/my/bookmarks/BAh7sgid--abc.json":  "https://3.basecampapi.com/*/my/bookmarks/*.json",
		"https://3.basecampapi.com/999/attachments/direct_uploads/BAh7x": "https://3.basecampapi.com/*/attachments/direct_uploads/*",
		"https://3.basecampapi.com/999/projects.json?page=2&cursor=s#f":  "https://3.basecampapi.com/*/projects.json",
		"https://3.basecampapi.com/a%2Fprojects/projects.json":           "https://3.basecampapi.com/*/projects.json",
		"https://user:pass@3.basecampapi.com/999/projects.json":          "https://3.basecampapi.com/*/projects.json",
		"https://3.basecampapi.com":                                      "https://3.basecampapi.com",
		"://bad":                                                         "unparsable",
	} {
		if got := logURL(raw); got != want {
			t.Errorf("logURL(%q) = %q, want %q", raw, got, want)
		}
	}
}

// What the shipped loggers log of an error in place of its text: its type (a
// *url.Error's cause's type, never its Op), the SDK's kind for it, an *Error's
// code and status, and the request's URL as logURL projects it.
func TestShippedLoggersLogAnErrorsTypeKindAndURL(t *testing.T) {
	const requestURL = "https://3.basecampapi.com/999/my/unreads/BAh7SECRET?cursor=SECRET"
	for name, tc := range map[string]struct {
		err  error
		want []string
	}{
		"timeout": {
			err:  &url.Error{Op: "Get", URL: requestURL, Err: context.DeadlineExceeded},
			want: []string{`error_type="url.Error / context.deadlineExceededError"`, "error_kind=timeout"},
		},
		"DNS timeout": {
			err:  &url.Error{Op: "Get", URL: requestURL, Err: &net.OpError{Op: "dial", Net: "tcp", Err: &net.DNSError{Err: "i/o timeout", Name: "3.basecampapi.com", IsTimeout: true}}},
			want: []string{`error_type="url.Error / *net.OpError"`, "error_kind=timeout"},
		},
		"canceled": {
			err:  fmt.Errorf("read: %w", context.Canceled),
			want: []string{"error_type=*fmt.wrapError", "error_kind=canceled"},
		},
		"executor timeout": {
			err:  ErrExecutorTimeout,
			want: []string{"error_type=*errors.errorString", "error_kind=timeout"},
		},
		"http status": {
			err:  fmt.Errorf("read: %w", ErrAPI(503, "Service unavailable")),
			want: []string{"error_type=*fmt.wrapError", `error_kind="http status"`, "error_code=api_error", "status=503"},
		},
		"network error": {
			err:  ErrNetwork(&url.Error{Op: "Get", URL: requestURL, Err: errors.New("connection reset")}),
			want: []string{"error_type=*basecamp.Error", "error_code=network"},
		},
		"a transport's own Op": {
			err:  &url.Error{Op: "Get SECRET", URL: requestURL, Err: errors.New("x")},
			want: []string{`error_type="url.Error / *errors.errorString"`},
		},
		"a code of the caller's": {
			err:  &Error{Code: "SECRET", HTTPStatus: 418},
			want: []string{"error_type=*basecamp.Error", "status=418"},
		},
	} {
		var out bytes.Buffer
		hooks := NewSlogHooks(slog.New(slog.NewTextHandler(&out, nil)), WithLevel(slog.LevelInfo))
		hooks.OnRequestEnd(context.Background(), RequestInfo{Method: "GET", URL: requestURL, Attempt: 1}, RequestResult{Error: tc.err})
		logged := out.String()
		for _, want := range append(tc.want, "url=https://3.basecampapi.com/*/my/unreads/*") {
			if !strings.Contains(logged, want) {
				t.Errorf("%s: the log should carry %s:\n%s", name, want, logged)
			}
		}
		if strings.Contains(logged, "SECRET") {
			t.Errorf("%s: the log carries the secret:\n%s", name, logged)
		}
	}
}

// selfCause is a *url.Error whose cause is itself: its Timeout asks itself
// without end, and so does its Error.
func selfCause() *url.Error {
	u := &url.Error{Op: "Get", URL: "https://3.basecampapi.com/999/my/unreads/x"}
	u.Err = u
	return u
}

// selfLoopError unwraps to itself.
type selfLoopError struct{}

func (selfLoopError) Error() string   { return "self" }
func (e selfLoopError) Unwrap() error { return e }

// panickyError panics in Unwrap.
type panickyError struct{}

func (panickyError) Error() string { return "panicky" }
func (panickyError) Unwrap() error { panic("caller's Unwrap") }

// projection.Describe's walk is bounded: a cyclic error ends it, as errors.Is would
// not; Timeout is asked of leaves alone, so a *url.Error that is its own cause
// ends it too; a panic in a caller's method ends it; and a kind past the bound
// is not found.
func TestErrorKindWalkIsBounded(t *testing.T) {
	for name, err := range map[string]error{
		"self-unwrapping":            selfLoopError{},
		"*url.Error its own cause":   selfCause(),
		"panicking Unwrap":           panickyError{},
		"joined with its own member": errors.Join(selfCause(), selfLoopError{}),
	} {
		done := make(chan struct{})
		go func() {
			defer close(done)
			if kind := projection.Describe(err, 0).Kind; kind != "" {
				t.Errorf("%s: kind = %q, want none", name, kind)
			}
			_ = projection.Type(err)
		}()
		select {
		case <-done:
		case <-time.After(5 * time.Second):
			t.Fatalf("%s: the walk did not return", name)
		}
	}
	deep := fmt.Errorf("wrap: %w", context.Canceled)
	for range projection.WalkLimit - 1 {
		deep = fmt.Errorf("wrap: %w", deep)
	}
	if kind := projection.Describe(deep, 0).Kind; kind != "" {
		t.Errorf("kind past the walk's bound = %q, want none", kind)
	}
}
