package basecamp_test

import (
	"bytes"
	"context"
	"log/slog"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/projectiontest"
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

// The shipped loggers (SlogHooks, and WithLogger's retry debug line) log no
// error's text and no URL's path values or query: for each case, every hook
// that logs an error and the retry debug line carry no part of the secret, and
// logging returns.
func TestShippedLoggersLogNoErrorTextOrURLValues(t *testing.T) {
	for name, caseErr := range projectiontest.Cases() {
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

			info := basecamp.RequestInfo{Method: "GET", URL: projectiontest.ProbeURL, Attempt: 1}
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
				projectiontest.FinishesWithin(t, hook, func() { log(hooks) })
				check(hook, out.String())
			}

			// Through a real client, a GET whose transport fails with the case's
			// error, and one whose token provider does: the hooks' lines and the
			// retry debug line.
			for _, via := range []string{"transport", "token provider"} {
				var out logBuffer
				logger := slog.New(slog.NewTextHandler(&out, &slog.HandlerOptions{Level: slog.LevelDebug}))
				cfg := basecamp.DefaultConfig()
				cfg.BaseURL = projectiontest.Origin
				opts := []basecamp.ClientOption{
					basecamp.WithHooks(basecamp.NewSlogHooks(logger)), basecamp.WithLogger(logger),
					basecamp.WithMaxRetries(2), basecamp.WithBaseDelay(time.Millisecond), basecamp.WithMaxJitter(time.Millisecond),
				}
				var client *basecamp.Client
				if via == "transport" {
					client = basecamp.NewClient(cfg, &basecamp.StaticTokenProvider{Token: "t"}, append(opts, basecamp.WithTransport(projectiontest.CaseTransport{Err: caseErr}))...)
				} else {
					client = basecamp.NewClient(cfg, projectiontest.FailingTokenProvider{Err: basecamp.ErrNetwork(caseErr)}, opts...)
				}
				projectiontest.FinishesWithin(t, "client via "+via, func() {
					if _, err := client.ForAccount("999").Get(context.Background(), projectiontest.ProbePath+projectiontest.ProbeQuery); err == nil {
						t.Errorf("client via %s: the GET should fail", via)
					}
				})
				lines := []string{"basecamp request retry", "retrying request"}
				if via == "transport" {
					lines = append(lines, "basecamp request failed")
				}
				check("client via "+via, out.String(), lines...)
				if !strings.Contains(out.String(), "url="+projectiontest.Origin+"/*/my/unreads/*") {
					t.Errorf("client via %s: the log should name the route:\n%s", via, out.String())
				}
			}
		})
	}
}
