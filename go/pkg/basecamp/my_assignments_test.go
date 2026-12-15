package basecamp

import (
	"context"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"reflect"
	"testing"
)

func testMyAssignmentsServer(t *testing.T, handler http.HandlerFunc) *MyAssignmentsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.MyAssignments()
}

func TestMyAssignmentsService_Get(t *testing.T) {
	svc := testMyAssignmentsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" {
			t.Errorf("expected GET, got %s", r.Method)
		}
		if r.URL.Path != "/99999/my/assignments.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		// assignees carry the full three-key person_minimal projection — bc3
		// renders id, name and avatar_url unconditionally (#659).
		w.Write([]byte(`{"priorities":[{"id":1,"content":"Priority task","assignees":[{"id":1049715914,"name":"Victor Cooper","avatar_url":"https://example.com/avatar"}]}],"non_priorities":[{"id":2,"content":"Regular task"}]}`))
	})

	result, err := svc.Get(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Priorities) != 1 {
		t.Fatalf("expected 1 priority, got %d", len(result.Priorities))
	}
	if len(result.NonPriorities) != 1 {
		t.Fatalf("expected 1 non-priority, got %d", len(result.NonPriorities))
	}
	if result.Priorities[0].Content != "Priority task" {
		t.Errorf("expected 'Priority task', got %q", result.Priorities[0].Content)
	}
	if len(result.Priorities[0].Assignees) != 1 {
		t.Fatalf("expected 1 assignee, got %d", len(result.Priorities[0].Assignees))
	}
	assignee := result.Priorities[0].Assignees[0]
	if assignee.ID != 1049715914 {
		t.Errorf("expected assignee id 1049715914, got %d", assignee.ID)
	}
	if assignee.Name != "Victor Cooper" {
		t.Errorf("expected assignee name to flow through, got %q", assignee.Name)
	}
	if assignee.AvatarURL != "https://example.com/avatar" {
		t.Errorf("expected assignee avatar_url to flow through, got %q", assignee.AvatarURL)
	}
}

func TestMyAssignmentsService_Due_WithScope(t *testing.T) {
	svc := testMyAssignmentsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Query().Get("scope") != "overdue" {
			t.Errorf("expected scope=overdue, got %q", r.URL.Query().Get("scope"))
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write([]byte(`[{"id":1,"content":"Overdue task","due_on":"2024-01-01"}]`))
	})

	result, err := svc.Due(context.Background(), "overdue")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result) != 1 {
		t.Errorf("expected 1 assignment, got %d", len(result))
	}
}

func TestMyAssignmentsService_Due_NoScope(t *testing.T) {
	svc := testMyAssignmentsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Query().Has("scope") {
			t.Errorf("expected scope param to be absent, got %q", r.URL.RawQuery)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write([]byte(`[]`))
	})

	result, err := svc.Due(context.Background(), "")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result) != 0 {
		t.Errorf("expected 0 assignments, got %d", len(result))
	}
}

// opaqueCursor is a page cursor with the escaped characters a decode and a
// rebuild would change.
const opaqueCursor = "eyJwYWdlIjoyfQ%2B%2F%3D%3D"

// myTasksServer answers path's first request with the first body and a next
// link carrying opaqueCursor, and that link with the second body. It records
// every request's URI.
func myTasksServer(t *testing.T, path string, first, second []byte) (*MyAssignmentsService, *[]string) {
	t.Helper()
	uris := &[]string{}
	svc := testMyAssignmentsServer(t, func(w http.ResponseWriter, r *http.Request) {
		*uris = append(*uris, r.RequestURI)
		w.Header().Set("Content-Type", "application/json")
		switch {
		case r.URL.Path != path:
			w.WriteHeader(http.StatusNotFound)
		case r.URL.RawQuery == "page="+opaqueCursor:
			_, _ = w.Write(second)
		default:
			w.Header().Set("Link", fmt.Sprintf("<%s?page=%s>; rel=\"next\"", path, opaqueCursor))
			_, _ = w.Write(first)
		}
	})
	return svc, uris
}

func myAssignmentsFixture(t *testing.T, name string) []byte {
	t.Helper()
	data, err := os.ReadFile("../../../spec/fixtures/my_assignments/" + name)
	if err != nil {
		t.Fatal(err)
	}
	return data
}

// The walk returns the entries as they came: a project that ends one page and
// starts the next is two entries with one ID.
func TestMyAssignmentsService_ByProjectKeepsARepeatedProject(t *testing.T) {
	first, second := myAssignmentsFixture(t, "by_project.json"), myAssignmentsFixture(t, "by_project_next_page.json")
	for path, read := range map[string]struct {
		walk func(*MyAssignmentsService, *MyAssignmentListOptions) (*MyAssignmentProjectsResult, error)
		page func(*MyAssignmentsService, string) (*Page[MyAssignmentProject], error)
	}{
		"/99999/my/assignments/buckets.json": {
			func(s *MyAssignmentsService, o *MyAssignmentListOptions) (*MyAssignmentProjectsResult, error) {
				return s.AssignmentsByProject(context.Background(), o)
			},
			func(s *MyAssignmentsService, c string) (*Page[MyAssignmentProject], error) {
				return s.AssignmentsByProjectPage(context.Background(), nil, c)
			},
		},
		"/99999/my/assignings/buckets.json": {
			func(s *MyAssignmentsService, o *MyAssignmentListOptions) (*MyAssignmentProjectsResult, error) {
				return s.AssigningsByProject(context.Background(), o)
			},
			func(s *MyAssignmentsService, c string) (*Page[MyAssignmentProject], error) {
				return s.AssigningsByProjectPage(context.Background(), nil, c)
			},
		},
	} {
		t.Run(path, func(t *testing.T) {
			svc, uris := myTasksServer(t, path, first, second)
			result, err := read.walk(svc, nil)
			if err != nil {
				t.Fatal(err)
			}
			if want := []string{path, path + "?page=" + opaqueCursor}; !reflect.DeepEqual(*uris, want) {
				t.Errorf("requests = %v, want %v", *uris, want)
			}
			var ids []int64
			for _, project := range result.Projects {
				ids = append(ids, project.ID)
			}
			if want := []int64{2085958504, 2085958503, 2085958503}; !reflect.DeepEqual(ids, want) {
				t.Errorf("project ids = %v, want %v", ids, want)
			}
			if result.Meta.Truncated || result.Meta.TotalCount != 0 {
				t.Errorf("meta = %+v, want no truncation and no total count", result.Meta)
			}
			honcho := result.Projects[0]
			if !honcho.Starred || honcho.Name != "Honcho HQ" || honcho.AppURL == "" || result.Projects[1].Starred {
				t.Errorf("unexpected projects: %+v", result.Projects)
			}
			list := honcho.Lists[0]
			if list.ID != 1069479800 || list.Type != RecordingTypeTodolist || list.Title != "Marketing Campaign: TV Ad" || list.AppURL == "" {
				t.Errorf("unexpected list: %+v", list)
			}
			if a := list.Assignments[0]; a.DueOn != "2026-06-18" || len(a.Assignees) != 2 || a.Parent.ID != list.ID {
				t.Errorf("unexpected assignment: %+v", a)
			}
			if got := result.Projects[2].Lists[0].Assignments[0].Content; got != "Lisa Larue" {
				t.Errorf("last assignment = %q", got)
			}

			capped, err := read.walk(svc, &MyAssignmentListOptions{Limit: 2})
			if err != nil || len(capped.Projects) != 2 || !capped.Meta.Truncated {
				t.Errorf("limit 2: %+v, %v", capped, err)
			}

			page, err := read.page(svc, "")
			if err != nil || len(page.Items) != 2 || page.Next == "" {
				t.Fatalf("first page: %+v, %v", page, err)
			}
			page, err = read.page(svc, page.Next)
			if err != nil || len(page.Items) != 1 || page.Next != "" || page.Items[0].ID != 2085958503 {
				t.Errorf("second page: %+v, %v", page, err)
			}
		})
	}
}

func TestMyAssignmentsService_OverdueAssignings(t *testing.T) {
	path := "/99999/my/assignings/overdue.json"
	svc, uris := myTasksServer(t, path, myAssignmentsFixture(t, "overdue_assignings.json"), []byte(`[{"id":2}]`))
	result, err := svc.OverdueAssignings(context.Background(), nil)
	if err != nil {
		t.Fatal(err)
	}
	if want := []string{path, path + "?page=" + opaqueCursor}; !reflect.DeepEqual(*uris, want) {
		t.Errorf("requests = %v, want %v", *uris, want)
	}
	if len(result.Assignments) != 2 || result.Assignments[0].DueOn != "2026-05-25" || len(result.Assignments[0].Assignees) != 2 {
		t.Errorf("unexpected assignments: %+v", result.Assignments)
	}
}

// numberedPagesServer answers a geared list: one completed assignment a page,
// three pages, with the total count on each.
func numberedPagesServer(t *testing.T, path string) (*MyAssignmentsService, *[]string) {
	t.Helper()
	queries := &[]string{}
	return testMyAssignmentsServer(t, func(w http.ResponseWriter, r *http.Request) {
		*queries = append(*queries, r.URL.RawQuery)
		w.Header().Set("Content-Type", "application/json")
		if r.URL.Path != path {
			w.WriteHeader(http.StatusNotFound)
			return
		}
		page := r.URL.Query().Get("page")
		if page == "" {
			page = "1"
		}
		w.Header().Set("X-Total-Count", "3")
		if next, ok := map[string]int{"1": 2, "2": 3}[page]; ok {
			w.Header().Set("Link", fmt.Sprintf("<%s?page=%d>; rel=\"next\"", path, next))
		}
		_, _ = fmt.Fprintf(w, `[{"id":%s,"completed":true}]`, page)
	}), queries
}

func TestMyAssignmentsService_CompletedAssignings(t *testing.T) {
	svc, queries := numberedPagesServer(t, "/99999/my/assignings/completed.json")
	ctx := context.Background()
	result, err := svc.CompletedAssignings(ctx, nil)
	if err != nil || len(result.Assignments) != 3 || result.Meta.TotalCount != 3 || result.Meta.Truncated {
		t.Errorf("walk: %+v, %v", result, err)
	}
	pinned, err := svc.CompletedAssignings(ctx, &MyCompletedAssigningsOptions{Page: 2})
	if err != nil || len(pinned.Assignments) != 1 || pinned.Assignments[0].ID != 2 || !pinned.Meta.Truncated {
		t.Errorf("page 2: %+v, %v", pinned, err)
	}
	page, err := svc.CompletedAssigningsPage(ctx, &MyCompletedAssigningsOptions{Page: 3}, "")
	if err != nil || page.Next != "" || page.Items[0].ID != 3 || page.TotalCount == nil || *page.TotalCount != 3 {
		t.Errorf("page read 3: %+v, %v", page, err)
	}
	if want := []string{"", "page=2", "page=3", "page=2", "page=3"}; !reflect.DeepEqual(*queries, want) {
		t.Errorf("queries = %q, want %q", *queries, want)
	}
}

// Completed sends no page, which Basecamp answers with everything;
// CompletedAssignments sends page=1, which is what makes it page.
func TestMyAssignmentsService_CompletedAssignmentsAsksForPageOne(t *testing.T) {
	svc, queries := numberedPagesServer(t, "/99999/my/assignments/completed.json")
	ctx := context.Background()
	if _, err := svc.Completed(ctx); err != nil {
		t.Fatal(err)
	}
	result, err := svc.CompletedAssignments(ctx, nil)
	if err != nil || len(result.Assignments) != 3 || !result.Assignments[0].Completed || result.Meta.TotalCount != 3 {
		t.Errorf("walk: %+v, %v", result, err)
	}
	page, err := svc.CompletedAssignmentsPage(ctx, nil, "")
	if err != nil || len(page.Items) != 1 || page.Next == "" {
		t.Fatalf("first page: %+v, %v", page, err)
	}
	if page, err = svc.CompletedAssignmentsPage(ctx, nil, page.Next); err != nil || page.Items[0].ID != 2 {
		t.Errorf("second page: %+v, %v", page, err)
	}
	if want := []string{"", "page=1", "page=2", "page=3", "page=1", "page=2"}; !reflect.DeepEqual(*queries, want) {
		t.Errorf("queries = %q, want %q", *queries, want)
	}
}

// The by-project and assigned-to-others routes answer 404 where Basecamp
// doesn't serve them yet.
func TestMyAssignmentsService_ListsMapNotFound(t *testing.T) {
	svc := testMyAssignmentsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusNotFound)
	})
	ctx := context.Background()
	for name, read := range map[string]func() error{
		"AssignmentsByProject": func() error { _, err := svc.AssignmentsByProject(ctx, nil); return err },
		"AssigningsByProject":  func() error { _, err := svc.AssigningsByProject(ctx, nil); return err },
		"OverdueAssignings":    func() error { _, err := svc.OverdueAssignings(ctx, nil); return err },
		"CompletedAssignings":  func() error { _, err := svc.CompletedAssignings(ctx, nil); return err },
		"CompletedAssignments": func() error { _, err := svc.CompletedAssignments(ctx, nil); return err },
	} {
		if err := read(); err == nil || AsError(err).Code != CodeNotFound {
			t.Errorf("%s: err = %v, want %s", name, err, CodeNotFound)
		}
	}
}

// Cards and steps come through as bc3's shared assignable view sends them: the
// card table lists keep their types, an on hold section keeps its own ID with
// its column's URL, a step rides in its card's or to-do's children, and a card
// listed only for its step can have no assignees.
func TestMyAssignmentsService_ByProjectCardsAndSteps(t *testing.T) {
	serve := func(path, fixture string) *MyAssignmentsService {
		body := myAssignmentsFixture(t, fixture)
		return testMyAssignmentsServer(t, func(w http.ResponseWriter, r *http.Request) {
			if r.URL.Path != path {
				w.WriteHeader(http.StatusNotFound)
				return
			}
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write(body)
		})
	}

	mine, err := serve("/99999/my/assignments/buckets.json", "by_project_cards.json").
		AssignmentsByProject(context.Background(), nil)
	if err != nil {
		t.Fatal(err)
	}
	lists := mine.Projects[0].Lists
	types := make([]RecordingType, 0, len(lists))
	for _, list := range lists {
		types = append(types, list.Type)
	}
	if want := []RecordingType{RecordingTypeKanbanTriage, RecordingTypeKanbanColumn, RecordingTypeKanbanOnHold, RecordingTypeTodoset, RecordingTypeTodolist}; !reflect.DeepEqual(types, want) {
		t.Errorf("list types = %v, want %v", types, want)
	}
	column, onHold := lists[1], lists[2]
	if onHold.ID == column.ID || onHold.AppURL != column.AppURL || onHold.Assignments[0].Parent.ID != onHold.ID {
		t.Errorf("on hold section = %+v, column = %+v", onHold, column)
	}
	card := column.Assignments[0]
	if card.Type != "card" || len(card.Children) != 1 {
		t.Fatalf("card = %+v", card)
	}
	if step := card.Children[0]; step.Type != "step" || step.Parent.ID != card.ID || step.DueOn != "2026-12-16" ||
		step.AppURL != card.AppURL+"#__recording_1069480922" || len(step.Assignees) != 1 {
		t.Errorf("card step = %+v", step)
	}
	if todo := lists[4].Assignments[0]; len(todo.Children) != 1 || todo.Children[0].Type != "step" || todo.Children[0].Parent.ID != todo.ID ||
		todo.Assignees[0].ID == todo.Children[0].Assignees[0].ID {
		t.Errorf("to-do listed for its step = %+v", todo)
	}

	assigned, err := serve("/99999/my/assignings/buckets.json", "assignings_by_project_cards.json").
		AssigningsByProject(context.Background(), nil)
	if err != nil {
		t.Fatal(err)
	}
	if list := assigned.Projects[0].Lists[0]; list.Type != RecordingTypeKanbanNotNowColumn {
		t.Errorf("first assigned list type = %q", list.Type)
	}
	if card := assigned.Projects[0].Lists[1].Assignments[0]; len(card.Assignees) != 0 || len(card.Children) != 1 || card.Children[0].Type != "step" {
		t.Errorf("card listed for its step = %+v", card)
	}

	overdue, err := serve("/99999/my/assignings/overdue.json", "overdue_assignings_steps.json").
		OverdueAssignings(context.Background(), nil)
	if err != nil {
		t.Fatal(err)
	}
	if step := overdue.Assignments[0]; step.Type != "step" || step.Parent.ID != 1069480921 || len(step.Children) != 0 || step.DueOn != "2026-12-01" {
		t.Errorf("overdue step = %+v", step)
	}
	if card := overdue.Assignments[1]; card.Type != "card" {
		t.Errorf("overdue card = %+v", card)
	}
}
