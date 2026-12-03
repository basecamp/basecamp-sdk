package basecamp

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"reflect"
	"strings"
	"sync"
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
		pageResponse{link: `</12345/projects/archive.json?page=2&x=y>; rel="next"`, body: twoProjects},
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
	if len(got) != 2 || got[1] != "/12345/projects/archive.json?page=2&x=y" {
		t.Fatalf("requests = %v, want the continuation sent verbatim as the second", got)
	}
	if len(second.Items) != 1 || second.Items[0].ID != 3 {
		t.Errorf("second items = %+v", second.Items)
	}
	// A relative next link resolves against the URL this response answered.
	if want := ps.URL + "/12345/projects/projects.json?page=3"; second.Next != want {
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
