package basecamp

import (
	"context"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
)

// BC3 #14599 tells API clients which menu actions the current user can use,
// and how much is archived in a recording. These tests read each resource's
// shared fixture through the service, so the generated-to-domain conversion is
// what is checked, not only the JSON tags.

func testAccountForMenu(t *testing.T, body []byte) *AccountClient {
	t.Helper()
	server := httptest.NewServer(serveJSON(body))
	t.Cleanup(server.Close)
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	return client.ForAccount("99999")
}

func wantBool(t *testing.T, name string, got *bool, want bool) {
	t.Helper()
	if got == nil {
		t.Errorf("%s: expected %v, got nil", name, want)
	} else if *got != want {
		t.Errorf("%s: expected %v, got %v", name, want, *got)
	}
}

func wantCount(t *testing.T, name string, got *int32, want int32) {
	t.Helper()
	if got == nil {
		t.Errorf("%s: expected %d, got nil", name, want)
	} else if *got != want {
		t.Errorf("%s: expected %d, got %d", name, want, *got)
	}
}

func TestMenuPermissions_Todo(t *testing.T) {
	todo, err := testAccountForMenu(t, loadTodosFixture(t, "get.json")).Todos().Get(context.Background(), 1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	wantBool(t, "CanMove", todo.CanMove, true)
	wantBool(t, "CanArchiveOrTrash", todo.CanArchiveOrTrash, true)
	wantBool(t, "CanSharePublicly", todo.CanSharePublicly, true)
}

func TestMenuPermissions_Todolist(t *testing.T) {
	tl, err := testAccountForMenu(t, loadTodolistsFixture(t, "get.json")).Todolists().Get(context.Background(), 1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	wantBool(t, "CanMove", tl.CanMove, true)
	wantBool(t, "CanArchiveOrTrash", tl.CanArchiveOrTrash, true)
	wantBool(t, "CanSharePublicly", tl.CanSharePublicly, true)
	wantCount(t, "ArchivedTodosCount", tl.ArchivedTodosCount, 2)
	wantCount(t, "ArchivedGroupsCount", tl.ArchivedGroupsCount, 0)
}

// A group carries the three permissions and neither archive count.
func TestMenuPermissions_TodolistGroup(t *testing.T) {
	body, err := os.ReadFile(filepath.Join("..", "..", "..", "spec", "fixtures", "todolist_groups", "get.json"))
	if err != nil {
		t.Fatalf("failed to read fixture: %v", err)
	}
	g, err := testAccountForMenu(t, body).Todolists().Get(context.Background(), 1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	wantBool(t, "CanMove", g.CanMove, true)
	wantBool(t, "CanSharePublicly", g.CanSharePublicly, false)
	if g.ArchivedTodosCount != nil || g.ArchivedGroupsCount != nil {
		t.Errorf("a group has no archive counts, got %v %v", g.ArchivedTodosCount, g.ArchivedGroupsCount)
	}
}

func TestMenuPermissions_Todoset(t *testing.T) {
	ts, err := testAccountForMenu(t, loadTodosetsFixture(t, "get.json")).Todosets().Get(context.Background(), 1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	wantBool(t, "CanMove", ts.CanMove, true)
	wantBool(t, "CanSharePublicly", ts.CanSharePublicly, true)
	wantCount(t, "ArchivedTodosCount", ts.ArchivedTodosCount, 1)
	wantCount(t, "ArchivedTodolistsCount", ts.ArchivedTodolistsCount, 3)
}

func TestMenuPermissions_CardTable(t *testing.T) {
	ct, err := testAccountForMenu(t, loadCardsFixture(t, "card_table.json")).CardTables().Get(context.Background(), 1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	wantBool(t, "CanMove", ct.CanMove, true)
	wantBool(t, "CanSharePublicly", ct.CanSharePublicly, true)
	wantCount(t, "ArchivedColumnsCount", ct.ArchivedColumnsCount, 1)
	for _, l := range ct.Lists {
		wantCount(t, l.Title+" ArchivedCardsCount", l.ArchivedCardsCount, 0)
		if l.Type == "Kanban::Column" {
			wantBool(t, l.Title+" CanMove", l.CanMove, true)
			wantBool(t, l.Title+" CanArchiveOrTrash", l.CanArchiveOrTrash, true)
		} else if l.CanMove != nil || l.CanArchiveOrTrash != nil {
			t.Errorf("%s (%s) should carry no permissions", l.Title, l.Type)
		}
	}
}

func TestMenuPermissions_CardColumn(t *testing.T) {
	col, err := testAccountForMenu(t, loadCardsFixture(t, "column.json")).CardColumns().Get(context.Background(), 1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	wantCount(t, "ArchivedCardsCount", col.ArchivedCardsCount, 4)
	wantBool(t, "CanMove", col.CanMove, true)
	wantBool(t, "CanArchiveOrTrash", col.CanArchiveOrTrash, true)
}

// Absent keys stay nil: a read that does not report permissions is not "no".
func TestMenuPermissions_AbsentIsNil(t *testing.T) {
	body := []byte(`{"id":1,"status":"active","visible_to_clients":false,"created_at":"2026-01-01T00:00:00Z","updated_at":"2026-01-01T00:00:00Z","title":"t","inherits_status":true,"type":"Todo","url":"u","app_url":"a","content":"t","parent":{"id":2,"title":"p","type":"Todolist","url":"u","app_url":"a"},"bucket":{"id":3,"name":"b","type":"Project"},"creator":{"id":4,"name":"c"}}`)
	todo, err := testAccountForMenu(t, body).Todos().Get(context.Background(), 1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if todo.CanMove != nil || todo.CanArchiveOrTrash != nil || todo.CanSharePublicly != nil {
		t.Errorf("expected nil permissions when absent, got %v %v %v", todo.CanMove, todo.CanArchiveOrTrash, todo.CanSharePublicly)
	}
}
