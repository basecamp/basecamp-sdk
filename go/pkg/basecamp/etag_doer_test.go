package basecamp

import (
	"context"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// etagServer serves pages of cards (two unless pages says otherwise) with fixed
// ETags and answers 304 to a matching If-None-Match. By default the 304 keeps
// Link and X-Total-Count; bare304 drops both, which HTTP allows (a 304 need not
// repeat them), and link304 gives the 304 a Link of its own.
type etagServer struct {
	t   *testing.T
	url string

	mu          sync.Mutex
	ifNoneMatch []string // per request, in order: "page<N>:<If-None-Match>"
	version     int
	pages       int
	bare304     bool
	link304     string
}

func (s *etagServer) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	page := r.URL.Query().Get("page")
	if page == "" {
		page = "1"
	}

	s.mu.Lock()
	s.ifNoneMatch = append(s.ifNoneMatch, "page"+page+":"+r.Header.Get("If-None-Match"))
	version, pages, bare304, link304 := s.version, s.pages, s.bare304, s.link304
	s.mu.Unlock()
	if pages == 0 {
		pages = 2
	}
	n, _ := strconv.Atoi(page)

	etag := fmt.Sprintf(`"page%s-v%d"`, page, version)
	w.Header().Set("ETag", etag)
	w.Header().Set("X-Total-Count", strconv.Itoa(pages+1))
	if n < pages {
		w.Header().Set("Link", fmt.Sprintf(`<%s%s?page=%d>; rel="next"`, s.url, r.URL.Path, n+1))
	}

	if r.Header.Get("If-None-Match") == etag {
		if bare304 {
			w.Header().Del("Link")
			w.Header().Del("X-Total-Count")
		}
		if link304 != "" {
			w.Header().Set("Link", link304)
		}
		w.WriteHeader(http.StatusNotModified)
		return
	}

	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	switch page {
	case "1":
		fmt.Fprintf(w, `[{"id":1,"title":"one v%d"},{"id":2,"title":"two v%d"}]`, version, version)
	default:
		fmt.Fprintf(w, `[{"id":%d,"title":"%s v%d"}]`, n+1, []string{"three", "four", "five"}[n-2], version)
	}
}

// set changes the server's behavior under its lock.
func (s *etagServer) set(f func(*etagServer)) {
	s.mu.Lock()
	defer s.mu.Unlock()
	f(s)
}

func (s *etagServer) requests() []string {
	s.mu.Lock()
	defer s.mu.Unlock()
	out := append([]string(nil), s.ifNoneMatch...)
	s.ifNoneMatch = nil
	return out
}

func (s *etagServer) change() {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.version++
}

func newETagServer(t *testing.T) *etagServer {
	t.Helper()
	s := &etagServer{t: t}
	server := httptest.NewServer(s)
	t.Cleanup(server.Close)
	s.url = server.URL
	return s
}

func etagCardsService(t *testing.T, s *etagServer, token string, opts ...ClientOption) *CardsService {
	t.Helper()
	cfg := DefaultConfig()
	cfg.BaseURL = s.url
	return NewClient(cfg, &StaticTokenProvider{Token: token}, opts...).ForAccount("99999").Cards()
}

func cardTitles(t *testing.T, result *CardListResult, err error) []string {
	t.Helper()
	if err != nil {
		t.Fatalf("List: %v", err)
	}
	titles := make([]string, len(result.Cards))
	for i, c := range result.Cards {
		titles[i] = c.Title
	}
	return titles
}

func assertStrings(t *testing.T, label string, got, want []string) {
	t.Helper()
	if fmt.Sprint(got) != fmt.Sprint(want) {
		t.Errorf("%s:\n got %q\nwant %q", label, got, want)
	}
}

func TestETagDoer_ListRevalidatesThePageItFetchedFirst(t *testing.T) {
	s := newETagServer(t)
	cards := etagCardsService(t, s, "token", WithCache(NewCache(t.TempDir())))
	ctx := context.Background()

	first, err := cards.List(ctx, 7, nil)
	assertStrings(t, "first list", cardTitles(t, first, err), []string{"one v0", "two v0", "three v0"})
	assertStrings(t, "first requests", s.requests(), []string{"page1:", "page2:"})

	// Both pages are unchanged, so both come back 304 and from the cache. Page 1
	// keeps its Link off the 304, so pagination still reaches page 2.
	again, err := cards.List(ctx, 7, nil)
	assertStrings(t, "revalidated list", cardTitles(t, again, err), []string{"one v0", "two v0", "three v0"})
	assertStrings(t, "revalidating requests", s.requests(), []string{`page1:"page1-v0"`, `page2:"page2-v0"`})
	if again.Meta.TotalCount != 3 {
		t.Errorf("TotalCount from a 304 = %d, want 3", again.Meta.TotalCount)
	}

	// A change answers 200 again, and that response replaces the cached one.
	s.change()
	changed, err := cards.List(ctx, 7, nil)
	assertStrings(t, "changed list", cardTitles(t, changed, err), []string{"one v1", "two v1", "three v1"})
	assertStrings(t, "requests after a change", s.requests(), []string{`page1:"page1-v0"`, `page2:"page2-v0"`})

	_, err = cards.List(ctx, 7, nil)
	if err != nil {
		t.Fatalf("List: %v", err)
	}
	assertStrings(t, "requests after re-caching", s.requests(), []string{`page1:"page1-v1"`, `page2:"page2-v1"`})
}

func TestETagDoer_SinglePageFetchRevalidates(t *testing.T) {
	s := newETagServer(t)
	cards := etagCardsService(t, s, "token", WithCache(NewCache(t.TempDir())))
	ctx := context.Background()

	_, err := cards.List(ctx, 7, &CardListOptions{Page: 1})
	if err != nil {
		t.Fatalf("List: %v", err)
	}
	again, err := cards.List(ctx, 7, &CardListOptions{Page: 1})
	assertStrings(t, "revalidated page", cardTitles(t, again, err), []string{"one v0", "two v0"})
	assertStrings(t, "requests", s.requests(), []string{"page1:", `page1:"page1-v0"`})
	if !again.Meta.Truncated {
		t.Error("Truncated from a 304 with a next Link = false, want true")
	}
}

// A 304 need not repeat Link or X-Total-Count. One that omits them must still
// read as the page it stands for: the cached page's continuation and total, so
// an unchanged first page is not taken for the last one.
func TestETagDoer_ABare304KeepsTheWalkGoing(t *testing.T) {
	s := newETagServer(t)
	s.set(func(s *etagServer) { s.pages, s.bare304 = 3, true })
	cards := etagCardsService(t, s, "token", WithCache(NewCache(t.TempDir())))
	ctx := context.Background()

	first, err := cards.List(ctx, 7, nil)
	want := []string{"one v0", "two v0", "three v0", "four v0"}
	assertStrings(t, "first list", cardTitles(t, first, err), want)
	s.requests()

	// Page 1 is revalidated by the generated client (etagDoer), pages 2 and 3
	// by the walk (singleRequest); page 2's restored Link is what reaches 3.
	again, err := cards.List(ctx, 7, nil)
	assertStrings(t, "revalidated list", cardTitles(t, again, err), want)
	assertStrings(t, "revalidating requests", s.requests(),
		[]string{`page1:"page1-v0"`, `page2:"page2-v0"`, `page3:"page3-v0"`})
	if again.Meta.TotalCount != 4 {
		t.Errorf("TotalCount from a bare 304 = %d, want 4", again.Meta.TotalCount)
	}
}

func TestETagDoer_ABare304KeepsAPageReadsNextAndTotalCount(t *testing.T) {
	s := newETagServer(t)
	s.set(func(s *etagServer) { s.pages, s.bare304 = 3, true })
	cards := etagCardsService(t, s, "token", WithCache(NewCache(t.TempDir())))
	ctx := context.Background()

	first, err := cards.ListPage(ctx, 7, nil, "")
	if err != nil {
		t.Fatalf("ListPage: %v", err)
	}
	page2 := first.Next
	page3 := strings.Replace(page2, "page=2", "page=3", 1)
	if !strings.HasSuffix(page2, "?page=2") {
		t.Fatalf("first page's Next = %q, want a page=2 continuation", page2)
	}

	// The first page goes through the generated client, a continuation through
	// the raw path; each is read twice, the second time answered by a bare 304.
	for _, step := range []struct {
		label, continuation, next string
	}{
		{"first page again", "", page2},
		{"page 2", page2, page3},
		{"page 2 again", page2, page3},
	} {
		page, err := cards.ListPage(ctx, 7, nil, step.continuation)
		if err != nil {
			t.Fatalf("%s: ListPage: %v", step.label, err)
		}
		if page.Next != step.next {
			t.Errorf("%s: Next = %q, want %q", step.label, page.Next, step.next)
		}
		if page.TotalCount == nil || *page.TotalCount != 4 {
			t.Errorf("%s: TotalCount = %v, want 4", step.label, page.TotalCount)
		}
	}
	assertStrings(t, "requests", s.requests(),
		[]string{"page1:", `page1:"page1-v0"`, "page2:", `page2:"page2-v0"`})
}

// A 304 that sends its own Link is believed over the cached one, and the cache
// keeps it, so a later 304 that sends none restores the newer continuation.
func TestETagDoer_A304sOwnLinkWinsAndIsKept(t *testing.T) {
	for _, tc := range []struct {
		name    string
		page2   bool // read page 2 by continuation (the raw path), not page 1
		nextNum int
	}{
		{"generated client", false, 2},
		{"raw path", true, 3},
	} {
		t.Run(tc.name, func(t *testing.T) {
			s := newETagServer(t)
			s.set(func(s *etagServer) { s.pages = 3 })
			cards := etagCardsService(t, s, "token", WithCache(NewCache(t.TempDir())))
			ctx := context.Background()

			first, err := cards.ListPage(ctx, 7, nil, "")
			if err != nil {
				t.Fatalf("ListPage: %v", err)
			}
			continuation := ""
			if tc.page2 {
				continuation = first.Next
			}
			read := func(label string) *Page[Card] {
				t.Helper()
				page, err := cards.ListPage(ctx, 7, nil, continuation)
				if err != nil {
					t.Fatalf("%s: ListPage: %v", label, err)
				}
				return page
			}
			if tc.page2 {
				read("200")
			}
			moved := strings.Replace(first.Next, "page=2", fmt.Sprintf("page=%d&since=later", tc.nextNum), 1)

			s.set(func(s *etagServer) { s.bare304, s.link304 = true, "<"+moved+">; rel=\"next\"" })
			if got := read("304 with a Link").Next; got != moved {
				t.Errorf("Next from a 304 with its own Link = %q, want %q", got, moved)
			}
			s.set(func(s *etagServer) { s.link304 = "" })
			page := read("bare 304")
			if page.Next != moved {
				t.Errorf("Next from a bare 304 after it = %q, want the newer %q", page.Next, moved)
			}
			if page.TotalCount == nil || *page.TotalCount != 4 {
				t.Errorf("TotalCount = %v, want 4", page.TotalCount)
			}
		})
	}
}

func TestETagDoer_WithoutACacheRequestsAreUnconditional(t *testing.T) {
	s := newETagServer(t)
	cards := etagCardsService(t, s, "token")
	ctx := context.Background()

	for range 2 {
		if _, err := cards.List(ctx, 7, nil); err != nil {
			t.Fatalf("List: %v", err)
		}
	}
	assertStrings(t, "requests", s.requests(), []string{"page1:", "page2:", "page1:", "page2:"})
}

func TestETagDoer_CredentialsDoNotShareEntries(t *testing.T) {
	s := newETagServer(t)
	cache := NewCache(t.TempDir())
	ctx := context.Background()

	if _, err := etagCardsService(t, s, "token-a", WithCache(cache)).List(ctx, 7, nil); err != nil {
		t.Fatalf("List: %v", err)
	}
	s.requests()

	if _, err := etagCardsService(t, s, "token-b", WithCache(cache)).List(ctx, 7, nil); err != nil {
		t.Fatalf("List: %v", err)
	}
	assertStrings(t, "another credential's requests", s.requests(), []string{"page1:", "page2:"})
}

func TestETagDoer_ARemovedEntryIsNotRevalidated(t *testing.T) {
	s := newETagServer(t)
	dir := t.TempDir()
	cards := etagCardsService(t, s, "token", WithCache(NewCache(dir)))
	ctx := context.Background()

	if _, err := cards.List(ctx, 7, &CardListOptions{Page: 1}); err != nil {
		t.Fatalf("List: %v", err)
	}
	s.requests()
	if err := os.RemoveAll(filepath.Join(dir, "responses")); err != nil {
		t.Fatal(err)
	}

	again, err := cards.List(ctx, 7, &CardListOptions{Page: 1})
	assertStrings(t, "list", cardTitles(t, again, err), []string{"one v0", "two v0"})
	assertStrings(t, "requests", s.requests(), []string{"page1:"})
}

func TestETagDoer_SingleResourceGetRevalidates(t *testing.T) {
	var mu sync.Mutex
	var seen []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		seen = append(seen, r.Header.Get("If-None-Match"))
		mu.Unlock()
		w.Header().Set("ETag", `"card-v0"`)
		if r.Header.Get("If-None-Match") == `"card-v0"` {
			w.WriteHeader(http.StatusNotModified)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprint(w, `{"id":42,"title":"cached card"}`)
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	cards := NewClient(cfg, &StaticTokenProvider{Token: "token"}, WithCache(NewCache(t.TempDir()))).ForAccount("99999").Cards()

	for range 2 {
		card, err := cards.Get(context.Background(), 42)
		if err != nil {
			t.Fatalf("Get: %v", err)
		}
		if card.Title != "cached card" {
			t.Errorf("Title = %q, want %q", card.Title, "cached card")
		}
	}
	assertStrings(t, "requests", seen, []string{"", `"card-v0"`})
}

// sessionCookieAuth authenticates without an Authorization header, as a cookie or
// API-key strategy would.
type sessionCookieAuth struct{ session string }

func (a sessionCookieAuth) Authenticate(_ context.Context, req *http.Request) error {
	req.AddCookie(&http.Cookie{Name: "session", Value: a.session})
	return nil
}

// A strategy without an Authorization header is keyed by the credential it
// does set (SPEC §13: every credential the request carries): session b never
// revalidates against, or is served, session a's pages; a's own come back.
func TestETagDoer_StrategiesWithoutAnAuthorizationHeaderAreKeyedByTheirCredential(t *testing.T) {
	s := newETagServer(t)
	cache := NewCache(t.TempDir())
	ctx := context.Background()

	for _, session := range []string{"a", "b", "a"} {
		cards := etagCardsService(t, s, "unused", WithCache(cache), WithAuthStrategy(sessionCookieAuth{session}))
		if _, err := cards.List(ctx, 7, nil); err != nil {
			t.Fatalf("List: %v", err)
		}
	}
	assertStrings(t, "requests", s.requests(), []string{"page1:", "page2:", "page1:", "page2:", `page1:"page1-v0"`, `page2:"page2-v0"`})
}

// A typed operation reads no more than MaxResponseBodyBytes (SPEC §9 "Response
// Body Size Cap"): the doer hands an oversize body on uncached, and the
// generated parser refuses it rather than read it into memory.
func TestETagDoer_ABodyOverTheCapIsRefusedAndNotCached(t *testing.T) {
	title := strings.Repeat("x", int(MaxResponseBodyBytes))
	var mu sync.Mutex
	var seen []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		seen = append(seen, r.Header.Get("If-None-Match"))
		mu.Unlock()
		w.Header().Set("ETag", `"huge"`)
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprintf(w, `{"id":42,"title":%q}`, title)
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	cards := NewClient(cfg, &StaticTokenProvider{Token: "token"}, WithCache(NewCache(t.TempDir()))).ForAccount("99999").Cards()

	for range 2 {
		card, err := cards.Get(context.Background(), 42)
		if err == nil || !strings.Contains(err.Error(), "exceeds") {
			t.Fatalf("Get = %v, %v; want the body cap's refusal", card, err)
		}
	}
	assertStrings(t, "requests", seen, []string{"", ""})
}

// Two Cache values on one directory stand in for two processes sharing a cache
// (or two clients built with CacheEnabled): they share no lock, only files.
func TestCache_EntryNeverPairsOneResponsesETagWithAnothersBody(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("os.Rename isn't atomic on Windows, and a reader's open handle can make it fail")
	}

	dir := t.TempDir()
	const key = "k"
	if err := NewCache(dir).Set(key, []byte("body-0"), "0"); err != nil {
		t.Fatal(err)
	}

	var wg sync.WaitGroup
	var writes [2]atomic.Int64
	stop := make(chan struct{})
	for w := range writes {
		writer := NewCache(dir)
		wg.Add(1)
		go func() {
			defer wg.Done()
			for i := 0; ; i++ {
				select {
				case <-stop:
					return
				default:
				}
				v := fmt.Sprintf("%d-%d", w, i)
				if err := writer.Set(key, []byte("body-"+v), v); err != nil {
					t.Errorf("Set: %v", err)
					return
				}
				writes[w].Add(1)
			}
		}()
	}

	// Read only once both writers are publishing, and keep reading past 2000
	// reads until each has published twice more, so at least one of its Sets
	// began and ended while the reads ran. A fixed number of reads promises no
	// overlap: on a runner slowed by the race detector, one writer published
	// nothing during all 2000 of them.
	deadline := time.Now().Add(10 * time.Second)
	for (writes[0].Load() == 0 || writes[1].Load() == 0) && time.Now().Before(deadline) {
		runtime.Gosched()
	}

	reader := NewCache(dir)
	before := [2]int64{writes[0].Load(), writes[1].Load()}
	var during [2]int64
	reads, torn := 0, 0
	for reads < 2000 || (during[0] < 2 || during[1] < 2) && time.Now().Before(deadline) {
		etag, body := reader.entry(key)
		if string(body) != "body-"+etag {
			torn++
		}
		reads++
		during = [2]int64{writes[0].Load() - before[0], writes[1].Load() - before[1]}
	}
	close(stop)
	wg.Wait()

	if during[0] < 2 || during[1] < 2 {
		t.Fatalf("writes during %d reads = %v, want each writer to publish twice", reads, during)
	}
	if torn > 0 {
		t.Errorf("%d of %d reads paired an ETag with another response's body", torn, reads)
	}
	if etag, body := reader.entry(key); string(body) != "body-"+etag {
		t.Errorf("the writers left %q beside %q", etag, body)
	}
}
