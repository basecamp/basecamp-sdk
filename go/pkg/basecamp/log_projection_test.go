package basecamp_test

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"log/slog"
	"net/http"
	"net/url"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
)

// logBuffer is a bytes.Buffer several loggers can share.
type logBuffer struct {
	mu  sync.Mutex
	buf bytes.Buffer
}

func (b *logBuffer) Write(p []byte) (int, error) {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.buf.Write(p)
}

func (b *logBuffer) String() string {
	b.mu.Lock()
	defer b.mu.Unlock()
	return b.buf.String()
}

// asOnlyError exposes a *url.Error through As alone, and names its URL.
type asOnlyError struct{ target *url.Error }

func (e *asOnlyError) Error() string { return "request to " + e.target.URL + " failed" }

func (e *asOnlyError) As(target any) bool {
	if p, ok := target.(**url.Error); ok {
		*p = e.target
		return true
	}
	return false
}

// selfUnwrapError unwraps to itself: errors.Is and errors.As never return on it.
type selfUnwrapError struct{ text string }

func (e *selfUnwrapError) Error() string { return e.text }

func (e *selfUnwrapError) Unwrap() error { return e }

// caseTransport fails every request with err, sending nothing.
type caseTransport struct{ err error }

func (t caseTransport) RoundTrip(*http.Request) (*http.Response, error) { return nil, t.err }

// failingTokenProvider fails every token read with err, as an AuthManager
// whose refresh POST failed does (ErrNetwork over the transport's error).
type failingTokenProvider struct{ err error }

func (p failingTokenProvider) AccessToken(context.Context) (string, error) { return "", p.err }

// finishesWithin runs f and fails the test if it has not returned within a
// few seconds: logging an error of any shape ends.
func finishesWithin(t *testing.T, what string, f func()) {
	t.Helper()
	done := make(chan struct{})
	go func() {
		defer close(done)
		f()
	}()
	select {
	case <-done:
	case <-time.After(5 * time.Second):
		t.Fatalf("%s did not return", what)
	}
}

const logOrigin = "https://3.basecampapi.com"

// The request every case is about: a signed global id in the path and a
// value in the query, both secret.
const (
	secretPath  = "/my/unreads/BAh7SECRET-sgid--abc"
	secretQuery = "?cursor=SECRET_Q&page=2"
	secretURL   = logOrigin + "/999" + secretPath + secretQuery
)

// logProjectionCases are errors of every shape the shipped loggers must log
// without their text. Each one's text carries "SECRET"; none may reach a line.
func logProjectionCases() map[string]error {
	urlErr := func(rawURL string) *url.Error {
		return &url.Error{Op: "Get", URL: rawURL, Err: errors.New("connection reset")}
	}
	nested := func() error {
		err := errors.New("connection reset")
		for i := range 30 {
			err = &url.Error{Op: "Get", URL: fmt.Sprintf("%s/999/my/unreads/BAh7SECRET_%d", logOrigin, i), Err: err}
		}
		return err
	}
	selfReferential := func() error {
		target := &url.Error{Op: "Get", URL: secretURL}
		loop := &asOnlyError{target: target}
		target.Err = loop
		return loop
	}
	return map[string]error{
		"*url.Error":                  urlErr(secretURL),
		"nested *url.Errors":          nested(),
		"joined":                      errors.Join(urlErr(secretURL), urlErr(logOrigin+"/999/my/bookmarks/BAh7SECRET-other")),
		"joined by %w twice":          fmt.Errorf("read: %w; %w", urlErr(secretURL), urlErr(logOrigin+"/999/my/bookmarks/BAh7SECRET-other")),
		"As-only *url.Error":          &asOnlyError{target: urlErr(secretURL)},
		"As-only, joined":             errors.Join(errors.New("first"), &asOnlyError{target: urlErr(secretURL)}),
		"self-referential through As": selfReferential(),
		"self-referential Unwrap":     &selfUnwrapError{text: "read BAh7SECRET-sgid failed"},
		"double-quoted query":         urlErr(logOrigin + `/999/my/readings.json?cursor="SECRET_Q"`),
		"apostrophe query":            urlErr(logOrigin + `/999/my/readings.json?cursor='SECRET_Q'`),
		"value in another spelling":   errors.New("cursor SECRET%20token rejected"),
		"value named outside a URL":   errors.New("token SECRET-mail expired"),
		"sgid in a direct upload":     urlErr(logOrigin + "/999/attachments/direct_uploads/BAh7SECRET-upload"),
		"network error":               basecamp.ErrNetwork(urlErr(secretURL)),
	}
}

// The shipped loggers (SlogHooks, and WithLogger's retry debug line) log no
// error's text and no URL's path values or query: for each case, every hook
// that logs an error and the retry debug line carry no part of the secret, and
// logging returns.
func TestShippedLoggersLogNoErrorTextOrURLValues(t *testing.T) {
	for name, caseErr := range logProjectionCases() {
		t.Run(name, func(t *testing.T) {
			if !strings.Contains(caseErr.Error(), "SECRET") {
				t.Fatalf("probe: the error should carry the secret: %v", caseErr)
			}
			check := func(where, logged string, lines ...string) {
				t.Helper()
				if logged == "" {
					t.Errorf("%s: nothing was logged", where)
				}
				for _, line := range lines {
					if !strings.Contains(logged, line) {
						t.Errorf("%s: no %q line was logged:\n%s", where, line, logged)
					}
				}
				if strings.Contains(logged, "SECRET") {
					t.Errorf("%s: the log carries the secret:\n%s", where, logged)
				}
			}

			info := basecamp.RequestInfo{Method: "GET", URL: secretURL, Attempt: 1}
			for hook, log := range map[string]func(*basecamp.SlogHooks){
				"request start": func(h *basecamp.SlogHooks) { h.OnRequestStart(context.Background(), info) },
				"request end": func(h *basecamp.SlogHooks) {
					h.OnRequestEnd(context.Background(), info, basecamp.RequestResult{Error: caseErr})
				},
				"retry": func(h *basecamp.SlogHooks) { h.OnRetry(context.Background(), info, 2, caseErr) },
				"operation end": func(h *basecamp.SlogHooks) {
					h.OnOperationEnd(context.Background(), basecamp.OperationInfo{Service: "Authorization", Operation: "GetInfo"}, caseErr, time.Millisecond)
				},
			} {
				var out logBuffer
				hooks := basecamp.NewSlogHooks(slog.New(slog.NewTextHandler(&out, nil)), basecamp.WithLevel(slog.LevelInfo))
				finishesWithin(t, hook, func() { log(hooks) })
				check(hook, out.String())
			}

			// Through a real client, a GET whose transport fails with the case's
			// error, and one whose token provider does: the hooks' lines and the
			// retry debug line.
			for _, via := range []string{"transport", "token provider"} {
				var out logBuffer
				logger := slog.New(slog.NewTextHandler(&out, &slog.HandlerOptions{Level: slog.LevelDebug}))
				cfg := basecamp.DefaultConfig()
				cfg.BaseURL = logOrigin
				opts := []basecamp.ClientOption{
					basecamp.WithHooks(basecamp.NewSlogHooks(logger)), basecamp.WithLogger(logger),
					basecamp.WithMaxRetries(2), basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond),
				}
				var client *basecamp.Client
				if via == "transport" {
					client = basecamp.NewClient(cfg, &basecamp.StaticTokenProvider{Token: "t"}, append(opts, basecamp.WithTransport(caseTransport{err: caseErr}))...)
				} else {
					client = basecamp.NewClient(cfg, failingTokenProvider{err: basecamp.ErrNetwork(caseErr)}, opts...)
				}
				finishesWithin(t, "client via "+via, func() {
					if _, err := client.ForAccount("999").Get(context.Background(), secretPath+secretQuery); err == nil {
						t.Errorf("client via %s: the GET should fail", via)
					}
				})
				lines := []string{"basecamp request retry", "retrying request"}
				if via == "transport" {
					lines = append(lines, "basecamp request failed")
				}
				check("client via "+via, out.String(), lines...)
				if !strings.Contains(out.String(), "url="+logOrigin+"/*/my/unreads/*") {
					t.Errorf("client via %s: the log should name the route:\n%s", via, out.String())
				}
			}
		})
	}
}
