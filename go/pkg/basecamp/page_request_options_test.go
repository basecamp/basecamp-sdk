package basecamp

import (
	"context"
	"io"
	"net/http"
	"net/http/httptest"
	"sync"
	"testing"
)

type pageOptsKey struct{}

// SPEC §13 "Per-Call Request Options", §8 "Single-Page Reads": a page
// sibling's call options (headers, values, cache policy) reach its first
// request and a continuation's, and an app executor sees them on
// ExecutorRequest.
func TestPageSibling_CarriesRequestOptionsToTheExecutor(t *testing.T) {
	f := &fakeExecutor{respond: func(n int, req *ExecutorRequest) (*http.Response, error) {
		resp := answer(http.StatusOK, `[{"id":1,"name":"p"}]`)
		if n == 0 {
			resp.Header.Set("Link", "<https://3.basecampapi.com/1/projects.json?page=2>; rel=\"next\"")
		}
		return resp, nil
	}}
	_, a := executorAccount(t, f, nil)
	ctx := context.WithValue(context.Background(), pageOptsKey{}, "steer")
	ctx = WithRequestOptions(ctx, RequestOptions{Header: http.Header{"X-Request-Tag": {"pages"}}, CachePolicy: CachePolicyNetworkOnly})
	first, err := a.Projects().ListPage(ctx, nil, "")
	if err != nil {
		t.Fatal(err)
	}
	if !first.HasNext() {
		t.Fatal("first page has no next")
	}
	if _, err := a.Projects().ListPage(ctx, nil, first.Next); err != nil {
		t.Fatal(err)
	}
	if f.count() != 2 {
		t.Fatalf("%d executes, want 2", f.count())
	}
	for i, r := range f.reqs {
		if r.Header.Get("X-Request-Tag") != "pages" || r.RequestOptions.Header.Get("X-Request-Tag") != "pages" ||
			r.RequestOptions.CachePolicy != CachePolicyNetworkOnly || r.Header.Get("Cache-Control") != "no-cache" ||
			f.ctxs[i].Value(pageOptsKey{}) != "steer" {
			t.Fatalf("page read %d (%s) lost the call's options: header %v, options %+v", i, r.URL, r.Header, r.RequestOptions)
		}
	}
}

// With the SDK store, a cache-only page read, first page and continuation
// alike, is answered from the store without sending.
func TestPageSibling_CacheOnlyAnswersFromTheStore(t *testing.T) {
	var mu sync.Mutex
	sent := 0
	var srv *httptest.Server
	srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		sent++
		mu.Unlock()
		page := r.URL.Query().Get("page")
		w.Header().Set("ETag", `"p`+page+`"`)
		w.Header().Set("Content-Type", "application/json")
		if page == "" {
			w.Header().Set("Link", "<"+srv.URL+"/1/projects.json?page=2>; rel=\"next\"")
		}
		_, _ = io.WriteString(w, `[{"id":1,"name":"p"}]`)
	}))
	defer srv.Close()
	a := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"}, WithCache(NewCache(t.TempDir()))).ForAccount("1")
	first, err := a.Projects().ListPage(context.Background(), nil, "")
	if err != nil {
		t.Fatal(err)
	}
	if _, err := a.Projects().ListPage(context.Background(), nil, first.Next); err != nil {
		t.Fatal(err)
	}
	mu.Lock()
	before := sent
	mu.Unlock()
	ctx := WithRequestOptions(context.Background(), RequestOptions{CachePolicy: CachePolicyCacheOnly})
	cached, err := a.Projects().ListPage(ctx, nil, "")
	if err != nil || len(cached.Items) != 1 || cached.Next != first.Next {
		t.Fatalf("cache-only first page: %+v, %v", cached, err)
	}
	if _, err := a.Projects().ListPage(ctx, nil, cached.Next); err != nil {
		t.Fatalf("cache-only continuation: %v", err)
	}
	mu.Lock()
	defer mu.Unlock()
	if sent != before {
		t.Fatalf("cache-only page reads sent %d requests", sent-before)
	}
}
