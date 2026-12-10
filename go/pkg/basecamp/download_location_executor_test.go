package basecamp

import (
	"context"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
)

func TestResolveDownloadURL_ExecutorWrappersNeverFetchStorage(t *testing.T) {
	var hits atomic.Int32
	storage := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		_, _ = io.WriteString(w, "must not be fetched")
	}))
	defer storage.Close()
	location := storage.URL + "/file?signature=storage-secret"
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, location, http.StatusFound)
	}))
	defer api.Close()
	for name := range downloadWrappers(nil) {
		t.Run(name, func(t *testing.T) {
			hits.Store(0)
			hooks := &requestURLHooks{}
			cfg := &Config{BaseURL: api.URL}
			inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithHooks(hooks))
			wrapper := &passingExecutor{inner: downloadWrappers(inner)[name]}
			c := NewClient(cfg, nil, WithExecutor(wrapper))
			result, err := c.ForAccount("1").ResolveDownloadURL(context.Background(), api.URL+"/1/blobs/k/download/f.mp4?signature=input-secret")
			if err != nil {
				t.Fatal(err)
			}
			if result.URL != location || hits.Load() != 0 {
				t.Fatal("resolver did not stop at the authorized location")
			}
			if len(wrapper.statuses) != 1 || wrapper.statuses[0] != http.StatusFound {
				t.Fatal("wrapper followed the download redirect")
			}
			for _, u := range hooks.urls {
				if strings.Contains(u, "secret") {
					t.Fatal("an executor hook received a signed URL")
				}
			}
		})
	}
}

// WithCache must never turn a direct JSON file into a buffered/cached API
// response. Resolve closes it unread; streaming downloads leave it unread
// for their caller, even after a wrapper reconstructs the executor request.
func TestDownloadURL_ExecutorBypassesFileCaching(t *testing.T) {
	for name := range downloadWrappers(nil) {
		for _, resolve := range []bool{false, true} {
			suffix := "/stream"
			if resolve {
				suffix = "/resolve"
			}
			t.Run(name+suffix, func(t *testing.T) {
				body := &unreadDownloadBody{}
				cfg := &Config{BaseURL: "https://api.example.com"}
				inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir())), WithTransport(roundTripperFunc(func(r *http.Request) (*http.Response, error) {
					return &http.Response{StatusCode: http.StatusOK, Header: http.Header{"Content-Type": {"application/json"}, "Etag": {`"file-version"`}}, Body: body, Request: r}, nil
				})))
				c := NewClient(cfg, nil, WithExecutor(downloadWrappers(inner)[name]))
				if resolve {
					_, err := c.ForAccount("1").ResolveDownloadURL(context.Background(), "https://api.example.com/1/blobs/k/download/file.json")
					var sdkErr *Error
					if !errors.As(err, &sdkErr) || sdkErr.Code != CodeUsage {
						t.Fatal("direct file was not refused as a usage error")
					}
				} else {
					result, err := c.ForAccount("1").DownloadURL(context.Background(), "https://api.example.com/1/blobs/k/download/file.json")
					if err != nil {
						t.Fatal(err)
					}
					_ = result.Body.Close()
				}
				if body.read || !body.closed {
					t.Fatalf("read=%v closed=%v: executor must not buffer/cache a file", body.read, body.closed)
				}
			})
		}
	}
}
