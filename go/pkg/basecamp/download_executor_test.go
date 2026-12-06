package basecamp

import (
	"context"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// requestURLHooks records the URL of every request hook it sees.
type requestURLHooks struct {
	NoopHooks
	mu   sync.Mutex
	urls []string
}

func (h *requestURLHooks) OnRequestStart(ctx context.Context, info RequestInfo) context.Context {
	h.mu.Lock()
	h.urls = append(h.urls, info.URL)
	h.mu.Unlock()
	return ctx
}

// downloadWrappers are app executors around the default one that hand the
// request on under a context of their own, which drops the SDK's download
// marker: the request itself must still say it is download hop 1.
func downloadWrappers(inner Executor) map[string]Executor {
	return map[string]Executor{
		"same context": ExecutorFunc(func(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
			return inner.Execute(ctx, req)
		}),
		"fresh context": ExecutorFunc(func(_ context.Context, req *ExecutorRequest) (*http.Response, error) {
			return inner.Execute(context.Background(), req) //nolint:contextcheck // the wrapper drops the call's context on purpose
		}),
		"fresh context, request copied": ExecutorFunc(func(_ context.Context, req *ExecutorRequest) (*http.Response, error) {
			r := *req
			return inner.Execute(context.Background(), &r) //nolint:contextcheck // the wrapper drops the call's context on purpose
		}),
		"fresh context, request copied, operation cleared": ExecutorFunc(func(_ context.Context, req *ExecutorRequest) (*http.Response, error) {
			r := *req
			r.Operation = OperationInfo{}
			return inner.Execute(context.Background(), &r) //nolint:contextcheck // the wrapper drops the call's context on purpose
		}),
		"fresh context, request rebuilt": ExecutorFunc(func(_ context.Context, req *ExecutorRequest) (*http.Response, error) {
			return inner.Execute(context.Background(), &ExecutorRequest{ //nolint:contextcheck // the wrapper drops the call's context on purpose
				Operation: req.Operation, OperationID: req.OperationID, Method: req.Method,
				URL: req.URL, Header: req.Header, Body: req.Body, Idempotent: req.Idempotent,
				RetryPolicy: req.RetryPolicy, RequestOptions: req.RequestOptions,
			})
		}),
	}
}

// uploadDownloadServer serves upload 1069479400's metadata on account 12345
// and answers its download_url with hop1.
func uploadDownloadServer(t *testing.T, hop1 http.HandlerFunc) *httptest.Server {
	t.Helper()
	mux := http.NewServeMux()
	srv := httptest.NewServer(mux)
	t.Cleanup(srv.Close)
	metadata, downloadPath := loadUploadFixture(t, srv.URL)
	mux.HandleFunc("/12345/uploads/1069479400.json", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(metadata)
	})
	mux.HandleFunc(downloadPath, hop1)
	return srv
}

// UploadsService.Download's hop 1, like DownloadURL's, never follows the
// redirect under the default executor, however a wrapper hands it on: the
// SDK's hop 2 fetches the signed URL, and no request hook sees its query
// (SPEC §9, §14).
func TestDefaultExecutor_UploadsDownloadHop1UnderAWrapper(t *testing.T) {
	const secret, hop1Secret = "SIGNEDSECRET", "HOP1SECRET"
	var storageAuth atomic.Value
	storage := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		storageAuth.Store(r.Header.Get("Authorization"))
		_, _ = io.WriteString(w, "file")
	}))
	defer storage.Close()
	api := uploadDownloadServer(t, func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, storage.URL+"/bucket/a.txt?sig="+secret, http.StatusFound)
	})

	for name := range downloadWrappers(nil) {
		t.Run(name, func(t *testing.T) {
			storageAuth.Store("unset")
			hooks := &requestURLHooks{}
			cfg := &Config{BaseURL: api.URL}
			wrapper := &passingExecutor{inner: downloadWrappers(NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithHooks(hooks)))[name]}
			c := NewClient(cfg, nil, WithExecutor(wrapper))
			res, err := c.ForAccount("12345").Uploads().Download(context.Background(), 1069479400)
			if err != nil {
				t.Fatal(err)
			}
			body, _ := io.ReadAll(res.Body)
			_ = res.Body.Close()
			if string(body) != "file" {
				t.Fatalf("body %q", body)
			}
			if got := wrapper.statuses; len(got) != 2 || got[1] != http.StatusFound {
				t.Fatalf("the wrapper saw %v, want [200 302]: hop 1 followed the redirect", got)
			}
			if v := storageAuth.Load(); v != "" {
				t.Fatalf("the signed URL was fetched with Authorization %q", v)
			}
			// DownloadURL's hop 1 carries the caller's query, which hooks see
			// only as origin and path.
			_, downloadPath := loadUploadFixture(t, api.URL)
			res, err = c.ForAccount("12345").DownloadURL(context.Background(), api.URL+downloadPath+"?hop1="+hop1Secret)
			if err != nil {
				t.Fatal(err)
			}
			_ = res.Body.Close()
			if len(hooks.urls) < 3 {
				t.Fatalf("the request hooks saw %v: hop 1 never reached them", hooks.urls)
			}
			for _, u := range hooks.urls {
				if strings.Contains(u, secret) || strings.Contains(u, hop1Secret) {
					t.Fatalf("a request hook saw a signed URL: %s", u)
				}
			}
		})
	}
}

// Hop 1's direct 2xx is the file, streamed for as long as the caller reads
// it: under the default executor the client timeout does not cut it off, for
// DownloadURL or UploadsService.Download, however a wrapper hands it on.
func TestDefaultExecutor_DownloadHop1HasNoClientTimeout(t *testing.T) {
	slow := func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.WriteString(w, "fi")
		w.(http.Flusher).Flush()
		time.Sleep(200 * time.Millisecond)
		_, _ = io.WriteString(w, "le")
	}
	api := uploadDownloadServer(t, slow)

	wrappers := downloadWrappers(nil)
	names := make([]string, 0, len(wrappers)+1)
	names = append(names, "unwrapped")
	for name := range wrappers {
		names = append(names, name)
	}
	for _, name := range names {
		t.Run(name, func(t *testing.T) {
			cfg := &Config{BaseURL: api.URL}
			inner := NewDefaultExecutor(cfg, &StaticTokenProvider{Token: "t"}, WithTimeout(50*time.Millisecond))
			var e Executor = inner
			if name != "unwrapped" {
				e = downloadWrappers(inner)[name]
			}
			c := NewClient(cfg, nil, WithExecutor(e))
			calls := map[string]func() (*DownloadResult, error){
				"Uploads().Download": func() (*DownloadResult, error) {
					return c.ForAccount("12345").Uploads().Download(context.Background(), 1069479400)
				},
			}
			_, downloadPath := loadUploadFixture(t, api.URL)
			calls["DownloadURL"] = func() (*DownloadResult, error) {
				return c.ForAccount("12345").DownloadURL(context.Background(), api.URL+downloadPath)
			}
			for call, do := range calls {
				res, err := do()
				if err != nil {
					t.Fatalf("%s: %v", call, err)
				}
				body, err := io.ReadAll(res.Body)
				_ = res.Body.Close()
				if err != nil || string(body) != "file" {
					t.Fatalf("%s: read %q, %v: the client timeout cut the body off", call, body, err)
				}
			}
		})
	}
}
