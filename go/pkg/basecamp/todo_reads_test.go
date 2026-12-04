package basecamp

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"net/url"
	"testing"
)

// testTodoReadsAccount serves handler and returns an account client on it.
func testTodoReadsAccount(t *testing.T, handler http.HandlerFunc) *AccountClient {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	return NewClient(cfg, &StaticTokenProvider{Token: "test-token"}).ForAccount("99999")
}

func serveJSONCapturingQuery(body []byte, status int, got *url.Values) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		*got = r.URL.Query()
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(status)
		_, _ = w.Write(body)
	}
}

func todoIDs(todos []Todo) []int64 {
	ids := make([]int64, 0, len(todos))
	for _, t := range todos {
		ids = append(ids, t.ID)
	}
	return ids
}

func equalIDs(a, b []int64) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}

func TestTodolistsService_GetWithOptionsExpanded(t *testing.T) {
	var q url.Values
	account := testTodoReadsAccount(t, serveJSONCapturingQuery(loadTodolistsFixture(t, "get-expanded.json"), 200, &q))

	list, err := account.Todolists().GetWithOptions(context.Background(), 1069479519, &TodolistGetOptions{Expanded: true})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if q.Get("expanded") != "true" {
		t.Fatalf("expanded query = %q, want true", q.Get("expanded"))
	}
	if list.PlainTextDescription != "Parts and wiring for the locator." {
		t.Errorf("PlainTextDescription = %q", list.PlainTextDescription)
	}
	if got := todoIDs(list.RemainingTodos); !equalIDs(got, []int64{1069479520}) {
		t.Errorf("RemainingTodos = %v", got)
	}
	if got := todoIDs(list.RecentlyCompletedTodos); !equalIDs(got, []int64{1069479525}) {
		t.Errorf("RecentlyCompletedTodos = %v", got)
	}
	if len(list.RecentlyCompletedTodos) == 1 && !list.RecentlyCompletedTodos[0].Completed {
		t.Errorf("recently completed to-do should read completed")
	}
	if len(list.Groups) != 1 {
		t.Fatalf("Groups = %d, want 1", len(list.Groups))
	}
	group := list.Groups[0]
	if group.ID != 1069479600 || group.GroupPositionURL == "" {
		t.Errorf("group = %d %q", group.ID, group.GroupPositionURL)
	}
	if got := todoIDs(group.RemainingTodos); !equalIDs(got, []int64{1069479601}) {
		t.Errorf("group RemainingTodos = %v", got)
	}
	if group.Groups != nil {
		t.Errorf("a group carries no groups, got %v", group.Groups)
	}
}

func TestTodolistsService_GetSendsNoExpandedParam(t *testing.T) {
	for name, get := range map[string]func(*TodolistsService) (*Todolist, error){
		"Get":                   func(s *TodolistsService) (*Todolist, error) { return s.Get(context.Background(), 1069479519) },
		"GetWithOptions nil":    func(s *TodolistsService) (*Todolist, error) { return s.GetWithOptions(context.Background(), 1069479519, nil) },
		"GetWithOptions false":  func(s *TodolistsService) (*Todolist, error) { return s.GetWithOptions(context.Background(), 1069479519, &TodolistGetOptions{}) },
	} {
		t.Run(name, func(t *testing.T) {
			var q url.Values
			account := testTodoReadsAccount(t, serveJSONCapturingQuery(loadTodolistsFixture(t, "get.json"), 200, &q))
			list, err := get(account.Todolists())
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if q.Has("expanded") {
				t.Fatalf("expanded should be absent, got %q", q.Get("expanded"))
			}
			if list.RemainingTodos != nil || list.Groups != nil || list.RecentlyCompletedTodos != nil {
				t.Errorf("an unexpanded read carries no expanded members: %+v", list)
			}
		})
	}
}

// An expanded list with no groups says so with an empty array, which must stay
// distinguishable from an unexpanded read's absent key.
func TestTodolistsService_GetWithOptionsKeepsEmptyGroups(t *testing.T) {
	var q url.Values
	body := patchTodolistFixture(t, loadTodolistsFixture(t, "get-expanded.json"), map[string]any{
		"groups":                   []any{},
		"recently_completed_todos": []any{},
	})
	account := testTodoReadsAccount(t, serveJSONCapturingQuery(body, 200, &q))

	list, err := account.Todolists().GetWithOptions(context.Background(), 1069479519, &TodolistGetOptions{Expanded: true})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if list.Groups == nil || len(list.Groups) != 0 {
		t.Errorf("Groups = %#v, want empty non-nil", list.Groups)
	}
	if list.RecentlyCompletedTodos == nil || len(list.RecentlyCompletedTodos) != 0 {
		t.Errorf("RecentlyCompletedTodos = %#v, want empty non-nil", list.RecentlyCompletedTodos)
	}
}

// The merge-safe Update reads before it writes; that read must stay unexpanded.
func TestTodolistsService_UpdateReadsUnexpanded(t *testing.T) {
	fixture := loadTodolistsFixture(t, "get.json")
	account := testTodoReadsAccount(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodGet && r.URL.Query().Has("expanded") {
			t.Errorf("Update's read sent expanded=%q", r.URL.Query().Get("expanded"))
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(fixture)
	})

	if _, err := account.Todolists().Update(context.Background(), 1069479519, &UpdateTodolistRequest{Name: "Renamed"}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
}

func TestTodolistsService_GetWithOptionsNotFound(t *testing.T) {
	var q url.Values
	account := testTodoReadsAccount(t, serveJSONCapturingQuery([]byte(`{"error":"Not found"}`), 404, &q))

	_, err := account.Todolists().GetWithOptions(context.Background(), 999, &TodolistGetOptions{Expanded: true})
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeNotFound {
		t.Fatalf("expected CodeNotFound, got %T %v", err, err)
	}
}

func TestTodosetsService_GetMapsPreviewsHillChartAndAppTodoslistsURL(t *testing.T) {
	var q url.Values
	account := testTodoReadsAccount(t, serveJSONCapturingQuery(loadTodosetsFixture(t, "get.json"), 200, &q))

	todoset, err := account.Todosets().Get(context.Background(), 1069479338)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(todoset.Todolists) != 2 {
		t.Fatalf("Todolists = %d, want 2", len(todoset.Todolists))
	}
	first, second := todoset.Todolists[0], todoset.Todolists[1]
	if first.ID != 1069479519 || first.Title != "Hardware" || first.CompletedRatio != "0/3" ||
		first.Description != "<div>Parts and wiring for the locator.</div>" || first.URL == "" || first.AppURL == "" {
		t.Errorf("first preview = %+v", first)
	}
	if second.ID != 1069479530 || second.Description != "" {
		t.Errorf("second preview (null description) = %+v", second)
	}
	if todoset.HillChartURL != "https://3.basecampapi.com/195539477/buckets/2085958500/todosets/1069479338/hill.json" {
		t.Errorf("HillChartURL = %q", todoset.HillChartURL)
	}
	if todoset.AppTodoslistsURL != "https://3.basecamp.com/195539477/buckets/2085958500/todosets/1069479338/todolists" {
		t.Errorf("AppTodoslistsURL = %q", todoset.AppTodoslistsURL)
	}
	//nolint:staticcheck // asserting the deprecated alias stays empty
	if todoset.AppTodolistsURL != "" {
		t.Errorf("AppTodolistsURL = %q, want empty: BC3 never sends it", todoset.AppTodolistsURL)
	}
}

func TestTodosService_ListInTodoset(t *testing.T) {
	var gotPath string
	var q url.Values
	body := []byte("[" + string(loadTodosFixture(t, "get.json")) + "]")
	account := testTodoReadsAccount(t, func(w http.ResponseWriter, r *http.Request) {
		gotPath = r.URL.Path
		q = r.URL.Query()
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("X-Total-Count", "1")
		_, _ = w.Write(body)
	})

	result, err := account.Todos().ListInTodoset(context.Background(), 2085958500, 1069479338,
		&TodoListOptions{Status: "archived", Completed: true})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if gotPath != "/99999/buckets/2085958500/todosets/1069479338/todos.json" {
		t.Errorf("path = %q", gotPath)
	}
	if q.Get("status") != "archived" || q.Get("completed") != "true" {
		t.Errorf("query = %v", q)
	}
	if got := todoIDs(result.Todos); !equalIDs(got, []int64{1069479520}) {
		t.Errorf("Todos = %v", got)
	}
	if result.Meta.TotalCount != 1 {
		t.Errorf("TotalCount = %d", result.Meta.TotalCount)
	}
}

func TestTodosService_ListInTodosetRejectsInvalidStatus(t *testing.T) {
	account := testTodoReadsAccount(t, func(w http.ResponseWriter, r *http.Request) {
		t.Fatalf("handler should not be called; got %s %s", r.Method, r.URL.Path)
	})

	_, err := account.Todos().ListInTodoset(context.Background(), 2, 9, &TodoListOptions{Status: "completed"})
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeUsage {
		t.Fatalf("expected CodeUsage, got %T %v", err, err)
	}
}

func TestTodosService_ListInTodosetNotFound(t *testing.T) {
	var q url.Values
	account := testTodoReadsAccount(t, serveJSONCapturingQuery([]byte(`{"error":"Not found"}`), 404, &q))

	_, err := account.Todos().ListInTodoset(context.Background(), 2, 9, nil)
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeNotFound {
		t.Fatalf("expected CodeNotFound, got %T %v", err, err)
	}
}
