package basecamp

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

func TestResolveDownloadURL_NoStorageRequest(t *testing.T) {
	var storageHits atomic.Int32
	storage := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		storageHits.Add(1)
		if r.Header.Get("Authorization") != "" {
			t.Error("storage received a Basecamp credential")
		}
		_, _ = io.WriteString(w, "video bytes")
	}))
	defer storage.Close()
	location := storage.URL + "/file?signature=test-secret"
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/123/blobs/key/download/video.mp4" || r.URL.RawQuery != "attachment=true" {
			t.Errorf("unexpected API path: %s", r.URL.Path)
		}
		if r.Header.Get("Authorization") != "Bearer test-token" {
			t.Error("API request was not authenticated")
		}
		http.Redirect(w, r, location, http.StatusFound)
	}))
	defer api.Close()
	cfg := DefaultConfig()
	cfg.BaseURL = api.URL
	ac := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}).ForAccount("123")
	result, err := ac.ResolveDownloadURL(context.Background(), "https://storage.3.basecamp.com/123/blobs/key/download/video.mp4?attachment=true")
	if err != nil {
		t.Fatal(err)
	}
	if result.URL != location || result.Filename != "video.mp4" {
		t.Fatal("the authorized storage URL and filename did not survive")
	}
	if storageHits.Load() != 0 {
		t.Fatal("resolving downloaded the file")
	}
	// A separate recipient gets a 200 without credentials or redirects.
	httpClient := &http.Client{CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	req, err := http.NewRequestWithContext(context.Background(), http.MethodGet, result.URL, nil)
	if err != nil {
		t.Fatal("recipient URL was invalid")
	}
	resp, err := httpClient.Do(req)
	if err != nil {
		t.Fatal("recipient could not fetch the file")
	}
	defer resp.Body.Close()
	body, err := io.ReadAll(resp.Body)
	if err != nil || resp.StatusCode != http.StatusOK || string(body) != "video bytes" {
		t.Fatal("recipient did not get the original file directly")
	}
}

type unreadDownloadBody struct {
	read, closed bool
}

func (b *unreadDownloadBody) Read([]byte) (int, error) {
	b.read = true
	return 0, errors.New("file must not be read while resolving")
}
func (b *unreadDownloadBody) Close() error { b.closed = true; return nil }

func TestResolveDownloadURL_ResponsePolicy(t *testing.T) {
	for _, tc := range []struct {
		name, base, location string
		status               int
		ok                   bool
	}{
		{"301", "https://api.example.com", "https://storage.example.com/file?secret=keep", 301, true},
		{"302", "https://api.example.com", "https://storage.example.com/file?secret=keep", 302, true},
		{"303", "https://api.example.com", "https://storage.example.com/file?secret=keep", 303, true},
		{"307", "https://api.example.com", "https://storage.example.com/file?secret=keep", 307, true},
		{"308", "https://api.example.com", "https://storage.example.com/file?secret=keep", 308, true},
		{"relative", "https://api.example.com", "/signed/file?secret=keep", 302, true},
		{"missing", "https://api.example.com", "", 302, false},
		{"malformed", "https://api.example.com", "https://storage.example.com/%zz?secret=keep", 302, false},
		{"userinfo", "https://api.example.com", "https://user:keep@storage.example.com/file", 302, false},
		{"non HTTP", "https://api.example.com", "file:///tmp/keep", 302, false},
		{"downgrade", "https://api.example.com", "http://storage.example.com/keep", 302, false},
		{"local downgrade", "https://api.example.com", "http://localhost/keep", 302, false},
		{"local HTTP", "http://localhost", "http://127.0.0.1/signed?secret=keep", 302, true},
		{"remote HTTP", "http://localhost", "http://storage.example.com/keep", 302, false},
		{"direct body", "http://localhost", "", 200, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			body := &unreadDownloadBody{}
			calls := 0
			cfg := DefaultConfig()
			cfg.BaseURL = tc.base
			ac := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}, WithTransport(roundTripperFunc(func(r *http.Request) (*http.Response, error) {
				calls++
				return &http.Response{StatusCode: tc.status, Header: http.Header{"Location": {tc.location}}, Body: body, Request: r}, nil
			}))).ForAccount("123")
			result, err := ac.ResolveDownloadURL(context.Background(), "https://storage.3.basecamp.com/123/blobs/k/download/f.mp4")
			if (err == nil) != tc.ok {
				t.Fatalf("success=%v, want %v", err == nil, tc.ok)
			}
			if err != nil && strings.Contains(fmt.Sprintf("%+v", err), "keep") {
				t.Fatal("storage credential leaked into an error")
			}
			if tc.ok && (result == nil || !strings.Contains(result.URL, "secret=keep")) {
				t.Fatal("storage signature was lost")
			}
			if calls != 1 || body.read || !body.closed {
				t.Fatalf("calls=%d read=%v closed=%v", calls, body.read, body.closed)
			}
		})
	}
}

func TestResolveDownloadURL_ValidationAndGate(t *testing.T) {
	cfg := DefaultConfig()
	cfg.BaseURL = "https://api.example.com"
	calls := 0
	gateErr := errors.New("gate refused")
	hooks := &testGatingHooks{onGate: func(ctx context.Context, op OperationInfo) (context.Context, error) {
		if op.Operation != "ResolveDownloadURL" || op.IsMutation {
			t.Fatal("wrong operation at gate")
		}
		return ctx, gateErr
	}}
	ac := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}, WithHooks(hooks), WithTransport(roundTripperFunc(func(*http.Request) (*http.Response, error) {
		calls++
		return nil, errors.New("must not send")
	}))).ForAccount("123")
	for _, input := range []string{"", "/relative", "://bad", "file:///tmp/f", "https:///missing-host", "http:relative"} {
		_, err := ac.ResolveDownloadURL(context.Background(), input)
		var mapped *Error
		if !errors.As(err, &mapped) || mapped.Code != CodeUsage {
			t.Error("invalid URL was not a usage error")
		}
	}
	_, err := ac.ResolveDownloadURL(context.Background(), "https://api.example.com/file")
	if !errors.Is(err, gateErr) || calls != 0 {
		t.Fatal("gate refusal did not stop the request")
	}
}

func TestResolveDownloadURL_RetriesAndHooks(t *testing.T) {
	for _, status := range []int{401, 403, 404, 429, 500, 502, 503, 504} {
		t.Run(fmt.Sprint(status), func(t *testing.T) {
			cfg := DefaultConfig()
			cfg.BaseURL = "https://api.example.com"
			attempts, starts, ends, retries := 0, 0, 0, 0
			hooks := &testHooks{
				onOperationStart: func(ctx context.Context, op OperationInfo) context.Context { starts++; return ctx },
				onOperationEnd:   func(ctx context.Context, op OperationInfo, err error, d time.Duration) { ends++ },
				onRequestStart: func(ctx context.Context, info RequestInfo) context.Context {
					if strings.Contains(info.URL, "secret") {
						t.Error("hook leaked input query")
					}
					return ctx
				},
				onRetry: func(ctx context.Context, info RequestInfo, n int, err error) {
					retries++
					if strings.Contains(info.URL, "secret") {
						t.Error("retry leaked input query")
					}
				},
			}
			ac := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}, WithMaxRetries(2), WithBaseDelay(time.Nanosecond), WithMaxJitter(0), WithHooks(hooks), WithTransport(roundTripperFunc(func(r *http.Request) (*http.Response, error) {
				attempts++
				if attempts == 1 {
					return &http.Response{StatusCode: status, Header: http.Header{}, Body: io.NopCloser(strings.NewReader(`{"error":"refused"}`)), Request: r}, nil
				}
				return &http.Response{StatusCode: 302, Header: http.Header{"Location": {"https://storage.example.com/file?secret=storage"}}, Body: http.NoBody, Request: r}, nil
			}))).ForAccount("123")
			_, err := ac.ResolveDownloadURL(context.Background(), "https://api.example.com/123/blobs/k/download/f.mp4?secret=input")
			retryable := status == 429 || status == 502 || status == 503 || status == 504
			if retryable {
				if err != nil || attempts != 2 || retries != 1 {
					t.Fatal("retryable status did not resolve on the next attempt")
				}
			} else {
				var mapped *Error
				if !errors.As(err, &mapped) || mapped.HTTPStatus != status || attempts != 1 || retries != 0 {
					t.Fatal("refusal was not preserved")
				}
			}
			if starts != 1 || ends != 1 {
				t.Fatal("operation lifecycle was not balanced")
			}
		})
	}
}

func TestResolveDownloadURL_Executor(t *testing.T) {
	cfg := DefaultConfig()
	cfg.BaseURL = "https://api.example.com"
	calls := 0
	ex := &fakeExecutor{respond: func(_ int, req *ExecutorRequest) (*http.Response, error) {
		calls++
		if !req.downloadHop || len(req.RetryPolicy.RetryOn) == 0 {
			t.Error("executor lost download-hop policy")
		}
		return &http.Response{StatusCode: 302, Header: http.Header{"Location": {"https://storage.example.com/file?signature=secret"}}, Body: http.NoBody}, nil
	}}
	ac := NewClient(cfg, nil, WithExecutor(ex)).ForAccount("123")
	result, err := ac.ResolveDownloadURL(context.Background(), "https://api.example.com/123/blobs/k/download/f.mp4")
	if err != nil || result == nil || calls != 1 {
		t.Fatal("executor did not resolve the storage location")
	}
}

func TestDownloadLocation_RendersRedacted(t *testing.T) {
	location := DownloadLocation{URL: "https://storage.example.com/key?signature=canary", Filename: "video.mp4"}
	renderings := []string{
		fmt.Sprintf("%v %+v %#v %s", location, location, location, location),
		fmt.Sprintf("%v %+v", &location, []DownloadLocation{location}),
	}
	var log bytes.Buffer
	slog.New(slog.NewJSONHandler(&log, nil)).Info("resolved", "location", location, "pointer", &location)
	renderings = append(renderings, log.String())
	for _, out := range renderings {
		if strings.Contains(out, "storage.example.com") || !strings.Contains(out, "[REDACTED]") || !strings.Contains(out, "video.mp4") {
			t.Errorf("rendering is not redacted: %s", out)
		}
	}
	// Handing the address on is the caller's to do: JSON carries it.
	if body, err := json.Marshal(location); err != nil || !strings.Contains(string(body), "signature=canary") {
		t.Errorf("JSON lost the address: %v", err)
	}
}
