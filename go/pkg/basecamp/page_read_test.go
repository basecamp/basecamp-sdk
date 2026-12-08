package basecamp

import (
	"context"
	"errors"
	"math"
	"net/http"
	"net/http/httptest"
	"net/url"
	"reflect"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
)

// pageServer serves one canned response per request, in order, and records
// every request URI, so a test can count requests and see where each went.
type pageServer struct {
	*httptest.Server
	mu        sync.Mutex
	requests  []string
	responses []pageResponse
}

type pageResponse struct {
	link  string
	total string
	body  string
}

func newPageServer(t *testing.T, responses ...pageResponse) *pageServer {
	t.Helper()
	ps := &pageServer{responses: responses}
	ps.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		ps.mu.Lock()
		i := len(ps.requests)
		ps.requests = append(ps.requests, r.URL.RequestURI())
		ps.mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		if i >= len(ps.responses) {
			w.WriteHeader(http.StatusInternalServerError)
			_, _ = w.Write([]byte(`{"error":"no more responses"}`))
			return
		}
		resp := ps.responses[i]
		if resp.link != "" {
			w.Header().Set("Link", strings.ReplaceAll(resp.link, "{origin}", ps.URL))
		}
		if resp.total != "" {
			w.Header().Set("X-Total-Count", resp.total)
		}
		_, _ = w.Write([]byte(resp.body))
	}))
	t.Cleanup(ps.Close)
	return ps
}

func (ps *pageServer) seen() []string {
	ps.mu.Lock()
	defer ps.mu.Unlock()
	return append([]string(nil), ps.requests...)
}

func (ps *pageServer) account() *AccountClient {
	cfg := &Config{BaseURL: ps.URL, CacheEnabled: false}
	return NewClient(cfg, &mockTokenProvider{}, WithMaxRetries(1)).ForAccount("12345")
}

const twoProjects = `[{"id":1,"name":"One","status":"active"},{"id":2,"name":"Two","status":"active"}]`
const oneProject = `[{"id":3,"name":"Three","status":"active"}]`

func requireUsage(t *testing.T, err error) {
	t.Helper()
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
		t.Fatalf("expected a usage error, got %v", err)
	}
}

func TestProjectsListPage_FirstPage(t *testing.T) {
	ps := newPageServer(t, pageResponse{
		link:  `</12345/projects.json?page=2>; rel="next"`,
		total: "75",
		body:  twoProjects,
	})

	// Limit is ignored by a page read: both items come back.
	page, err := ps.account().Projects().ListPage(t.Context(), &ProjectListOptions{Status: ProjectStatusArchived, Limit: 1}, "")
	if err != nil {
		t.Fatalf("ListPage: %v", err)
	}
	if got := ps.seen(); len(got) != 1 || got[0] != "/12345/projects.json?status=archived" {
		t.Fatalf("requests = %v, want exactly the first page with its filter", got)
	}
	if len(page.Items) != 2 || page.Items[0].ID != 1 || page.Items[1].Name != "Two" {
		t.Errorf("items = %+v", page.Items)
	}
	if want := ps.URL + "/12345/projects.json?page=2"; page.Next != want {
		t.Errorf("Next = %q, want %q", page.Next, want)
	}
	if !page.HasNext() {
		t.Error("HasNext = false, want true")
	}
	if page.TotalCount == nil || *page.TotalCount != 75 {
		t.Errorf("TotalCount = %v, want 75", page.TotalCount)
	}
}

func TestProjectsListPage_PageOptionStartsThere(t *testing.T) {
	ps := newPageServer(t, pageResponse{body: oneProject})
	if _, err := ps.account().Projects().ListPage(t.Context(), &ProjectListOptions{Page: 3}, ""); err != nil {
		t.Fatalf("ListPage: %v", err)
	}
	if got := ps.seen(); len(got) != 1 || got[0] != "/12345/projects.json?page=3" {
		t.Fatalf("requests = %v, want one request for page 3", got)
	}
}

func TestProjectsListPage_LastPage(t *testing.T) {
	ps := newPageServer(t, pageResponse{body: oneProject})
	page, err := ps.account().Projects().ListPage(t.Context(), nil, "")
	if err != nil {
		t.Fatalf("ListPage: %v", err)
	}
	if page.Next != "" || page.HasNext() {
		t.Errorf("Next = %q, HasNext = %v; want none", page.Next, page.HasNext())
	}
	if page.TotalCount != nil {
		t.Errorf("TotalCount = %d, want nil when X-Total-Count is absent", *page.TotalCount)
	}
}

func TestProjectsListPage_EmptyPageHasNonNilItems(t *testing.T) {
	ps := newPageServer(t, pageResponse{body: `[]`, total: "0"})
	page, err := ps.account().Projects().ListPage(t.Context(), nil, "")
	if err != nil {
		t.Fatalf("ListPage: %v", err)
	}
	if page.Items == nil || len(page.Items) != 0 {
		t.Errorf("Items = %#v, want an empty non-nil slice", page.Items)
	}
	if page.TotalCount == nil || *page.TotalCount != 0 {
		t.Errorf("TotalCount = %v, want 0 (present), not nil", page.TotalCount)
	}
}

func TestProjectsListPage_FollowsContinuationVerbatim(t *testing.T) {
	ps := newPageServer(t,
		pageResponse{link: `</12345/projects.json?page=2&x=y>; rel="next"`, body: twoProjects},
		pageResponse{link: `<projects.json?page=3>; rel="next"`, total: "3", body: oneProject},
	)
	projects := ps.account().Projects()

	first, err := projects.ListPage(t.Context(), nil, "")
	if err != nil {
		t.Fatalf("first page: %v", err)
	}
	// The continuation is a plain string the caller can persist and pass back;
	// opts are ignored once one is given.
	persisted := first.Next
	second, err := projects.ListPage(t.Context(), &ProjectListOptions{Status: ProjectStatusTrashed, Page: 9}, persisted)
	if err != nil {
		t.Fatalf("second page: %v", err)
	}
	got := ps.seen()
	if len(got) != 2 || got[1] != "/12345/projects.json?page=2&x=y" {
		t.Fatalf("requests = %v, want the continuation sent verbatim as the second", got)
	}
	if len(second.Items) != 1 || second.Items[0].ID != 3 {
		t.Errorf("second items = %+v", second.Items)
	}
	// A relative next link resolves against the URL this response answered.
	if want := ps.URL + "/12345/projects.json?page=3"; second.Next != want {
		t.Errorf("second Next = %q, want %q", second.Next, want)
	}
	if second.TotalCount == nil || *second.TotalCount != 3 {
		t.Errorf("second TotalCount = %v, want 3", second.TotalCount)
	}
}

func TestProjectsListPage_RefusesCrossOriginLink(t *testing.T) {
	ps := newPageServer(t, pageResponse{
		link: `<https://evil.example.com/12345/projects.json?page=2>; rel="next"`,
		body: twoProjects,
	})
	page, err := ps.account().Projects().ListPage(t.Context(), nil, "")
	if err == nil {
		t.Fatalf("expected an error for a cross-origin next link, got page %+v", page)
	}
	if !strings.Contains(err.Error(), "different origin") {
		t.Errorf("error = %v, want the walk's cross-origin Link error", err)
	}
	if got := ps.seen(); len(got) != 1 {
		t.Errorf("requests = %v, want 1", got)
	}
}

// The cross-origin continuation is another localhost server: the credential
// backstop tolerates any localhost origin, so this is the case only the
// continuation check itself refuses.
func TestProjectsListPage_RefusesCrossOriginContinuation(t *testing.T) {
	ps := newPageServer(t, pageResponse{body: oneProject})
	other := newPageServer(t, pageResponse{body: oneProject})

	for _, continuation := range []string{
		other.URL + "/12345/projects.json?page=2",
		"http://localhost:1/12345/projects.json?page=2",
		"https://evil.example.com/12345/projects.json?page=2",
		strings.Replace(ps.URL, "http://", "https://", 1) + "/12345/projects.json?page=2",
	} {
		_, err := ps.account().Projects().ListPage(t.Context(), nil, continuation)
		requireUsage(t, err)
	}
	if got := len(ps.seen()) + len(other.seen()); got != 0 {
		t.Errorf("%d requests sent, want 0", got)
	}
}

func TestProjectsListPage_RefusesRelativeContinuation(t *testing.T) {
	ps := newPageServer(t, pageResponse{body: oneProject})
	for _, continuation := range []string{"/12345/projects.json?page=2", "projects.json", "//host/x", "::"} {
		_, err := ps.account().Projects().ListPage(t.Context(), nil, continuation)
		requireUsage(t, err)
	}
	if got := ps.seen(); len(got) != 0 {
		t.Errorf("requests = %v, want none", got)
	}
}

const progressPage1 = `{"person":{"id":45678,"name":"Test"},"events":[{"id":1,"kind":"todo_created"},{"id":2,"kind":"todo_completed"}]}`
const progressPage2 = `{"person":{"id":45678,"name":"Test"},"events":[{"id":3,"kind":"todo_created"}]}`

func TestTimelinePersonProgressPage(t *testing.T) {
	ps := newPageServer(t,
		pageResponse{link: `</12345/reports/users/progress/45678.json?page=2>; rel="next"`, total: "3", body: progressPage1},
		pageResponse{body: progressPage2},
	)
	timeline := ps.account().Timeline()

	// Limit is ignored by a page read.
	first, err := timeline.PersonProgressPage(t.Context(), 45678, &TimelineListOptions{Limit: 1}, "")
	if err != nil {
		t.Fatalf("first page: %v", err)
	}
	if first.Person == nil || first.Person.ID != 45678 {
		t.Errorf("Person = %+v", first.Person)
	}
	if len(first.Events.Items) != 2 || first.Events.Items[1].ID != 2 {
		t.Errorf("events = %+v", first.Events.Items)
	}
	if want := ps.URL + "/12345/reports/users/progress/45678.json?page=2"; first.Events.Next != want {
		t.Errorf("Next = %q, want %q", first.Events.Next, want)
	}
	if first.Events.TotalCount == nil || *first.Events.TotalCount != 3 {
		t.Errorf("TotalCount = %v, want 3", first.Events.TotalCount)
	}
	if got := ps.seen(); len(got) != 1 || got[0] != "/12345/reports/users/progress/45678.json" {
		t.Fatalf("requests after first page = %v", got)
	}

	last, err := timeline.PersonProgressPage(t.Context(), 45678, nil, first.Events.Next)
	if err != nil {
		t.Fatalf("second page: %v", err)
	}
	if got := ps.seen(); len(got) != 2 || got[1] != "/12345/reports/users/progress/45678.json?page=2" {
		t.Fatalf("requests = %v, want the continuation as the second", got)
	}
	if last.Person == nil || last.Person.ID != 45678 || len(last.Events.Items) != 1 || last.Events.Items[0].ID != 3 {
		t.Errorf("last page = %+v / %+v", last.Person, last.Events.Items)
	}
	if last.Events.HasNext() || last.Events.TotalCount != nil {
		t.Errorf("last page Next = %q, TotalCount = %v; want none", last.Events.Next, last.Events.TotalCount)
	}
}

func TestTimelinePersonProgressPage_RefusesCrossOrigin(t *testing.T) {
	ps := newPageServer(t, pageResponse{
		link: `<https://evil.example.com/12345/reports/users/progress/45678.json?page=2>; rel="next"`,
		body: progressPage1,
	})
	timeline := ps.account().Timeline()
	if _, err := timeline.PersonProgressPage(t.Context(), 45678, nil, ""); err == nil || !strings.Contains(err.Error(), "different origin") {
		t.Fatalf("cross-origin Link: err = %v, want the walk's cross-origin Link error", err)
	}
	other := newPageServer(t)
	for _, continuation := range []string{other.URL + "/12345/reports/users/progress/45678.json?page=2", "/12345/reports/users/progress/45678.json?page=2"} {
		_, err := timeline.PersonProgressPage(t.Context(), 45678, nil, continuation)
		requireUsage(t, err)
	}
	if got := len(ps.seen()) + len(other.seen()); got != 1 {
		t.Errorf("%d requests, want only the first page's", got)
	}
}

// TestPageSiblingsShareTheWalksFirstRequest runs every page sibling beside its
// walking method against a one-page server and requires the same first
// request and the same OperationInfo: the sibling is the walk's first request
// and reports as the walk.
func TestPageSiblingsShareTheWalksFirstRequest(t *testing.T) {
	type call = func(ctx context.Context, ac *AccountClient) error
	cases := append([]pageParityCase{
		{"Projects.List", `[]`,
			func(ctx context.Context, ac *AccountClient) error {
				_, err := ac.Projects().List(ctx, &ProjectListOptions{Status: ProjectStatusArchived, Page: 2})
				return err
			},
			func(ctx context.Context, ac *AccountClient) error {
				_, err := ac.Projects().ListPage(ctx, &ProjectListOptions{Status: ProjectStatusArchived, Page: 2}, "")
				return err
			}},
		{"Timeline.PersonProgress", progressPage2,
			func(ctx context.Context, ac *AccountClient) error {
				_, err := ac.Timeline().PersonProgress(ctx, 45678, &TimelineListOptions{Page: 2})
				return err
			},
			func(ctx context.Context, ac *AccountClient) error {
				_, err := ac.Timeline().PersonProgressPage(ctx, 45678, &TimelineListOptions{Page: 2}, "")
				return err
			}},
	}, pageSiblingParityCases...)

	run := func(t *testing.T, body string, fn call) ([]string, []OperationInfo) {
		t.Helper()
		ps := newPageServer(t, pageResponse{body: body})
		var ops []OperationInfo
		hooks := &testHooks{onOperationStart: func(ctx context.Context, op OperationInfo) context.Context {
			ops = append(ops, op)
			return ctx
		}}
		cfg := &Config{BaseURL: ps.URL, CacheEnabled: false}
		ac := NewClient(cfg, &mockTokenProvider{}, WithMaxRetries(1), WithHooks(hooks)).ForAccount("12345")
		if err := fn(t.Context(), ac); err != nil {
			t.Fatalf("call: %v", err)
		}
		return ps.seen(), ops
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			walkReqs, walkOps := run(t, tc.body, tc.walk)
			pageReqs, pageOps := run(t, tc.body, tc.page)
			if len(pageReqs) != 1 {
				t.Fatalf("page sibling sent %d requests (%v), want 1", len(pageReqs), pageReqs)
			}
			if len(walkReqs) != 1 || walkReqs[0] != pageReqs[0] {
				t.Errorf("first request: walk %v, page sibling %v", walkReqs, pageReqs)
			}
			if !reflect.DeepEqual(walkOps, pageOps) || len(pageOps) != 1 {
				t.Errorf("OperationInfo: walk %+v, page sibling %+v", walkOps, pageOps)
			}
		})
	}
}

func TestPageTotalCount(t *testing.T) {
	for _, tc := range []struct {
		name   string
		header []string // nil: absent
		want   *int
	}{
		{"absent", nil, nil},
		{"zero", []string{"0"}, ptr(0)},
		{"present", []string{"75"}, ptr(75)},
		{"surrounding whitespace", []string{" 12\t"}, ptr(12)},
		{"empty", []string{""}, nil},
		{"negative", []string{"-1"}, nil},
		{"negative zero", []string{"-0"}, nil},
		{"plus sign", []string{"+3"}, nil},
		{"underscore", []string{"1_000"}, nil},
		{"non-numeric", []string{"abc"}, nil},
		{"fraction", []string{"1.5"}, nil},
		{"inner space", []string{"1 2"}, nil},
		{"overflow", []string{"99999999999999999999999"}, nil},
	} {
		t.Run(tc.name, func(t *testing.T) {
			h := http.Header{}
			if tc.header != nil {
				h["X-Total-Count"] = tc.header
			}
			got := pageTotalCount(h)
			switch {
			case tc.want == nil && got != nil:
				t.Fatalf("pageTotalCount = %d, want nil", *got)
			case tc.want != nil && (got == nil || *got != *tc.want):
				t.Fatalf("pageTotalCount = %v, want %d", got, *tc.want)
			}
		})
	}
}

// A page read sends page only when it is positive, exactly as the walk does:
// 0 and negative pin nothing. Covers an opts.Page sibling and an Everything
// sibling, whose first requests are built differently.
func TestPageSiblingsSendOnlyAPositivePage(t *testing.T) {
	for _, p := range []int{0, -1} {
		ps := newPageServer(t, pageResponse{body: oneProject}, pageResponse{body: "[]"})
		ac := ps.account()
		if _, err := ac.Projects().ListPage(t.Context(), &ProjectListOptions{Page: p}, ""); err != nil {
			t.Fatalf("Projects.ListPage(page %d): %v", p, err)
		}
		// With a filter, so the params struct is built and page reaches it.
		if _, err := ac.Everything().OpenTodosPage(t.Context(), int32(p), &EverythingTaskFilters{Due: "overdue"}, ""); err != nil {
			t.Fatalf("Everything.OpenTodosPage(page %d): %v", p, err)
		}
		seen := ps.seen()
		if len(seen) != 2 || !strings.Contains(seen[1], "due=overdue") {
			t.Fatalf("page %d: requests = %v, want the two first requests", p, seen)
		}
		for _, uri := range seen {
			if strings.Contains(uri, "page=") {
				t.Errorf("page %d: request %q pins a page", p, uri)
			}
		}
	}
}

// redirectServer answers every path in redirects with a 307 to its target
// (relative to the server, or absolute) and every other path with a page body
// and the given Link, recording the request URIs it saw.
func redirectServer(t *testing.T, link func(r *http.Request) string, redirects map[string]func() string) *pageServer {
	t.Helper()
	ps := &pageServer{}
	ps.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		ps.mu.Lock()
		ps.requests = append(ps.requests, r.URL.RequestURI())
		ps.mu.Unlock()
		if target, ok := redirects[r.URL.Path]; ok {
			http.Redirect(w, r, target(), http.StatusTemporaryRedirect)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		if l := link(r); l != "" {
			w.Header().Set("Link", l)
		}
		_, _ = w.Write([]byte(oneProject))
	}))
	t.Cleanup(ps.Close)
	return ps
}

// SPEC §8 step 5: the next link resolves against the URL that answered, after
// the redirect the transport followed, for the first page and a continuation.
func TestProjectsListPage_ResolvesNextAgainstTheRedirectedURL(t *testing.T) {
	var ps *pageServer
	ps = redirectServer(t,
		func(*http.Request) string { return `<projects.json?page=9>; rel="next"` },
		map[string]func() string{
			"/12345/projects.json": func() string { return ps.URL + "/12345/moved/projects.json" },
		})
	projects := ps.account().Projects()

	first, err := projects.ListPage(t.Context(), nil, "")
	if err != nil {
		t.Fatalf("first page: %v", err)
	}
	if want := ps.URL + "/12345/moved/projects.json?page=9"; first.Next != want {
		t.Errorf("first Next = %q, want %q", first.Next, want)
	}

	cont, err := projects.ListPage(t.Context(), nil, ps.URL+"/12345/projects.json?page=2")
	if err != nil {
		t.Fatalf("continuation: %v", err)
	}
	if want := ps.URL + "/12345/moved/projects.json?page=9"; cont.Next != want {
		t.Errorf("continuation Next = %q, want %q (resolved against the redirect target, not the continuation)", cont.Next, want)
	}
}

// SPEC §8 step 5: the next link's origin is checked against the URL the
// request was sent to. A redirect to another origin whose Link stays on that
// other origin is refused, for the first page and a continuation; checking
// against the post-redirect URL would wave it through.
func TestProjectsListPage_ChecksNextAgainstTheRequestOrigin(t *testing.T) {
	other := redirectServer(t,
		func(*http.Request) string { return `</12345/projects.json?page=2>; rel="next"` }, nil)
	ps := redirectServer(t,
		func(*http.Request) string { return "" },
		map[string]func() string{
			"/12345/projects.json": func() string { return other.URL + "/12345/projects.json" },
		})
	projects := ps.account().Projects()

	for _, continuation := range []string{"", ps.URL + "/12345/projects.json?page=2"} {
		_, err := projects.ListPage(t.Context(), nil, continuation)
		if err == nil || !strings.Contains(err.Error(), "different origin") {
			t.Errorf("continuation %q: err = %v, want the cross-origin Link error", continuation, err)
		}
	}
	if got := len(other.seen()); got != 2 {
		t.Errorf("redirect target saw %d requests, want 2 (one per read; the Link is never followed)", got)
	}
}

func TestTimelinePersonProgressPage_ChecksNextAgainstTheRequestOrigin(t *testing.T) {
	other := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Link", `<?page=2>; rel="next"`)
		_, _ = w.Write([]byte(progressPage1))
	}))
	t.Cleanup(other.Close)
	ps := redirectServer(t, func(*http.Request) string { return "" }, map[string]func() string{
		"/12345/reports/users/progress/45678.json": func() string { return other.URL + "/12345/reports/users/progress/45678.json" },
	})
	timeline := ps.account().Timeline()
	for _, continuation := range []string{"", ps.URL + "/12345/reports/users/progress/45678.json?page=2"} {
		_, err := timeline.PersonProgressPage(t.Context(), 45678, nil, continuation)
		if err == nil || !strings.Contains(err.Error(), "different origin") {
			t.Errorf("continuation %q: err = %v, want the cross-origin Link error", continuation, err)
		}
	}
}

// walkClient is a client whose walks (GetAll and the generated Projects().List
// with FollowPagination) talk to srv.
func walkClient(srv *httptest.Server) *Client {
	return NewClient(&Config{BaseURL: srv.URL, CacheEnabled: false}, &mockTokenProvider{}, WithMaxRetries(1))
}

// walkBothWays runs a full walk of /12345/projects.json through each walking
// path: GetAll's doRequestURL loop, and the generated first request followed
// by followPagination.
func walkBothWays(t *testing.T, client *Client, check func(t *testing.T, items int, err error)) {
	t.Helper()
	t.Run("GetAll", func(t *testing.T) {
		items, err := client.GetAll(t.Context(), "/12345/projects.json")
		check(t, len(items), err)
	})
	t.Run("FollowPagination", func(t *testing.T) {
		result, err := client.ForAccount("12345").Projects().List(t.Context(), nil)
		n := 0
		if result != nil {
			n = len(result.Projects)
		}
		check(t, n, err)
	})
}

// The walks resolve each next link against the URL that answered, after the
// redirect the transport followed: on the first page and on a later one. Every
// redirect here is same-origin, so each link is followed. The walk follows
// links onto paths its call never built (moved/, old/), which a page read's
// continuation check (SPEC §8 step 2c) would refuse: walks never run it.
func TestWalks_ResolveNextAgainstTheRedirectedURL(t *testing.T) {
	ps := &pageServer{}
	ps.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		ps.mu.Lock()
		ps.requests = append(ps.requests, r.URL.RequestURI())
		ps.mu.Unlock()
		page := r.URL.Query().Get("page")
		link := ""
		switch {
		case r.URL.Path == "/12345/projects.json" && page == "":
			http.Redirect(w, r, "/12345/moved/projects.json", http.StatusTemporaryRedirect)
			return
		case r.URL.Path == "/12345/old/projects.json" && page == "3":
			http.Redirect(w, r, "/12345/moved/projects.json?page=3", http.StatusTemporaryRedirect)
			return
		case r.URL.Path != "/12345/moved/projects.json":
			http.NotFound(w, r)
			return
		case page == "":
			link = `<projects.json?page=2>; rel="next"`
		case page == "2":
			link = `</12345/old/projects.json?page=3>; rel="next"`
		case page == "3":
			link = `<projects.json?page=4>; rel="next"`
		}
		w.Header().Set("Content-Type", "application/json")
		if link != "" {
			w.Header().Set("Link", link)
		}
		_, _ = w.Write([]byte(oneProject))
	}))
	t.Cleanup(ps.Close)

	walkBothWays(t, walkClient(ps.Server), func(t *testing.T, items int, err error) {
		if err != nil {
			t.Fatalf("walk: %v (requests %v)", err, ps.seen())
		}
		if items != 4 {
			t.Errorf("items = %d, want 4 (requests %v)", items, ps.seen())
		}
	})
}

// The walks check each next link's origin against the URL requested. A
// redirect to another origin whose Link stays on that other origin is refused,
// on the first page and on a later one: checking against the post-redirect URL
// would follow it there.
func TestWalks_CheckNextAgainstTheRequestOrigin(t *testing.T) {
	other := redirectServer(t, func(r *http.Request) string {
		if r.URL.Query().Get("page") == "2" {
			return `</12345/projects.json?page=3>; rel="next"`
		}
		return `</12345/projects.json?page=2>; rel="next"`
	}, nil)

	t.Run("first page", func(t *testing.T) {
		ps := redirectServer(t, func(*http.Request) string { return "" }, map[string]func() string{
			"/12345/projects.json": func() string { return other.URL + "/12345/projects.json" },
		})
		walkBothWays(t, walkClient(ps.Server), func(t *testing.T, _ int, err error) {
			if err == nil || !strings.Contains(err.Error(), "different origin") {
				t.Errorf("err = %v, want the cross-origin Link error", err)
			}
		})
	})

	t.Run("later page", func(t *testing.T) {
		ps := redirectServer(t, func(r *http.Request) string {
			if r.URL.Query().Get("page") == "" {
				return `</12345/hop/projects.json?page=2>; rel="next"`
			}
			return ""
		}, map[string]func() string{
			"/12345/hop/projects.json": func() string { return other.URL + "/12345/projects.json?page=2" },
		})
		walkBothWays(t, walkClient(ps.Server), func(t *testing.T, _ int, err error) {
			if err == nil || !strings.Contains(err.Error(), "different origin") {
				t.Errorf("err = %v, want the cross-origin Link error (requests %v)", err, ps.seen())
			}
		})
	})

	for _, uri := range other.seen() {
		if strings.Contains(uri, "page=3") {
			t.Errorf("the other origin's Link was followed: %v", other.seen())
		}
	}
}

// countingTokenProvider counts the tokens it hands out, so a test can tell
// that a refused continuation never reached authentication.
type countingTokenProvider struct{ calls atomic.Int32 }

func (p *countingTokenProvider) AccessToken(context.Context) (string, error) {
	p.calls.Add(1)
	return "token", nil
}

func (p *countingTokenProvider) Refresh(context.Context) error { return nil }

// SPEC §8 step 2c, for every page sibling: a continuation on the configured
// origin whose path is not the one this call's arguments build is refused with
// a usage error before any request, authentication or request hook; one on
// that path is sent, once. The second half is also what proves each sibling's
// first request goes through the generated client, where the path probe stops
// it: a sibling that sent its first request itself would send two.
func TestPageSiblingsScopeAContinuationToTheirPath(t *testing.T) {
	cases := append([]pageParityCase{
		{"Projects.List", `[]`, nil, func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Projects().ListPage(ctx, nil, continuationFrom(ctx))
			return err
		}},
		{"Timeline.PersonProgress", progressPage2, nil, func(ctx context.Context, ac *AccountClient) error {
			_, err := ac.Timeline().PersonProgressPage(ctx, 45678, nil, continuationFrom(ctx))
			return err
		}},
	}, pageSiblingParityCases...)

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			// The path this sibling's arguments build: its first request's.
			ps := newPageServer(t, pageResponse{body: tc.body})
			if err := tc.page(t.Context(), ps.account()); err != nil {
				t.Fatalf("first page: %v", err)
			}
			first, err := url.Parse(ps.seen()[0])
			if err != nil {
				t.Fatal(err)
			}

			call := func(continuation string) (*pageServer, *countingTokenProvider, int, error) {
				ps := newPageServer(t, pageResponse{body: tc.body})
				tokens := &countingTokenProvider{}
				var requestHooks int
				hooks := &testHooks{onRequestStart: func(ctx context.Context, _ RequestInfo) context.Context {
					requestHooks++
					return ctx
				}}
				cfg := &Config{BaseURL: ps.URL, CacheEnabled: false}
				ac := NewClient(cfg, tokens, WithMaxRetries(1), WithHooks(hooks)).ForAccount("12345")
				ctx := context.WithValue(t.Context(), continuationKey{}, strings.ReplaceAll(continuation, "{origin}", ps.URL))
				return ps, tokens, requestHooks, tc.page(ctx, ac)
			}

			for _, foreign := range []string{
				"{origin}/12345/projects/archive.json?page=2",                           // another operation
				"{origin}/99999" + strings.TrimPrefix(first.Path, "/12345") + "?page=2", // another account
				"{origin}" + first.Path + "/x?page=2",                                   // another path
			} {
				ps, tokens, hooks, err := call(foreign)
				requireUsage(t, err)
				if got := ps.seen(); len(got) != 0 {
					t.Errorf("%s: sent %v, want no request", foreign, got)
				}
				if n := tokens.calls.Load(); n != 0 || hooks != 0 {
					t.Errorf("%s: %d token reads, %d request hooks; want none", foreign, n, hooks)
				}
			}

			ps, _, _, err = call("{origin}" + first.Path + "?page=2")
			if err != nil {
				t.Fatalf("continuation on the call's own path: %v", err)
			}
			if got := ps.seen(); len(got) != 1 || got[0] != first.Path+"?page=2" {
				t.Errorf("requests = %v, want the continuation alone", got)
			}
		})
	}
}

// The brief's case: a continuation saved from one todolist's todos, passed
// with another todolist's id, is refused rather than silently reading the
// first list's page.
func TestTodosListPage_RefusesAnotherListsContinuation(t *testing.T) {
	ps := newPageServer(t,
		pageResponse{link: `</12345/todolists/1/todos.json?page=2>; rel="next"`, body: `[]`},
		pageResponse{body: `[]`})
	todos := ps.account().Todos()
	first, err := todos.ListPage(t.Context(), 1, nil, "")
	if err != nil {
		t.Fatalf("first page: %v", err)
	}
	_, err = todos.ListPage(t.Context(), 2, nil, first.Next)
	requireUsage(t, err)
	if got := ps.seen(); len(got) != 1 {
		t.Errorf("requests = %v, want only the first page", got)
	}
	if _, err := todos.ListPage(t.Context(), 1, nil, first.Next); err != nil {
		t.Fatalf("same list: %v", err)
	}
	if got := ps.seen(); len(got) != 2 || got[1] != "/12345/todolists/1/todos.json?page=2" {
		t.Errorf("requests = %v, want the continuation second", got)
	}
}

// Arguments a continuation makes irrelevant are not validated with one: a
// continuation carries its walk's query, and step 2c needs only the path
// (SPEC section 8). A page read that resumes a search, a recordings list or a
// todo list needs no query, type or status, an out-of-range page is never
// sent, and a timesheet ledger's continuation isn't refused for a filter it
// would ignore.
func TestPageSiblings_IgnoreQueryArgumentsWithAContinuation(t *testing.T) {
	// Built at run time: the constant math.MaxInt32+1 does not fit a 32-bit int
	// and would not compile there.
	outOfRangePage := int64(math.MaxInt32) + 1
	ps := newPageServer(t, pageResponse{body: "[]"}, pageResponse{body: "[]"}, pageResponse{body: "[]"}, pageResponse{body: "[]"}, pageResponse{body: "[]"}, pageResponse{body: "[]"})
	account := ps.account()
	reads := []struct {
		name string
		read func() error
		want string
	}{
		{"search with no query", func() error {
			_, err := account.Search().SearchPage(t.Context(), "", nil, ps.URL+"/12345/search.json?q=x&page=2")
			return err
		}, "/12345/search.json?q=x&page=2"},
		{"recordings with no type", func() error {
			_, err := account.Recordings().ListPage(t.Context(), "", nil, ps.URL+"/12345/projects/recordings.json?type=Todo&page=2")
			return err
		}, "/12345/projects/recordings.json?type=Todo&page=2"},
		{"todos with a bad status", func() error {
			_, err := account.Todos().ListPage(t.Context(), 1, &TodoListOptions{Status: "bogus"}, ps.URL+"/12345/todolists/1/todos.json?page=2")
			return err
		}, "/12345/todolists/1/todos.json?page=2"},
		{"project timesheet with a filter", func() error {
			_, err := account.Timesheet().ProjectReportPage(t.Context(), 1, &TimesheetReportOptions{From: "2024-01-01"}, ps.URL+"/12345/projects/1/timesheet.json?page=2")
			return err
		}, "/12345/projects/1/timesheet.json?page=2"},
		{"recording timesheet with a filter", func() error {
			_, err := account.Timesheet().RecordingReportPage(t.Context(), 1, &TimesheetReportOptions{PersonID: 7}, ps.URL+"/12345/recordings/1/timesheet.json?page=2")
			return err
		}, "/12345/recordings/1/timesheet.json?page=2"},
		{"projects with an out-of-range page", func() error {
			_, err := account.Projects().ListPage(t.Context(), &ProjectListOptions{Page: int(outOfRangePage)}, ps.URL+"/12345/projects.json?page=2")
			return err
		}, "/12345/projects.json?page=2"},
	}
	if strconv.IntSize == 32 {
		// No int is out of int32's range there; the last row has nothing to test.
		reads = reads[:len(reads)-1]
	}
	for i, r := range reads {
		if err := r.read(); err != nil {
			t.Fatalf("%s: %v", r.name, err)
		}
		if got := ps.seen(); len(got) != i+1 || got[i] != r.want {
			t.Fatalf("%s: requests = %v, want %s last", r.name, got, r.want)
		}
	}
}
