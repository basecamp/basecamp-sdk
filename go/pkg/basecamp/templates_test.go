package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// templatesFixturesDir returns the path to the templates fixtures directory.
func templatesFixturesDir() string {
	return filepath.Join("..", "..", "..", "spec", "fixtures", "templates")
}

// loadTemplatesFixture reads a fixture file and returns its contents.
func loadTemplatesFixture(t *testing.T, name string) []byte {
	t.Helper()
	path := filepath.Join(templatesFixturesDir(), name)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func TestTemplate_UnmarshalList(t *testing.T) {
	data := loadTemplatesFixture(t, "list.json")

	var templates []Template
	if err := json.Unmarshal(data, &templates); err != nil {
		t.Fatalf("failed to unmarshal list.json: %v", err)
	}

	if len(templates) != 2 {
		t.Errorf("expected 2 templates, got %d", len(templates))
	}

	// Verify first template
	t1 := templates[0]
	if t1.ID != 2085958501 {
		t.Errorf("expected ID 2085958501, got %d", t1.ID)
	}
	if t1.Name != "Project Template" {
		t.Errorf("expected name 'Project Template', got %q", t1.Name)
	}
	if t1.Status != "active" {
		t.Errorf("expected status 'active', got %q", t1.Status)
	}
	if t1.Description != "Standard project template for new initiatives." {
		t.Errorf("expected description 'Standard project template for new initiatives.', got %q", t1.Description)
	}

	// Verify second template
	t2 := templates[1]
	if t2.ID != 2085958502 {
		t.Errorf("expected ID 2085958502, got %d", t2.ID)
	}
	if t2.Name != "Client Onboarding" {
		t.Errorf("expected name 'Client Onboarding', got %q", t2.Name)
	}
}

func TestTemplate_UnmarshalGet(t *testing.T) {
	data := loadTemplatesFixture(t, "get.json")

	var template Template
	if err := json.Unmarshal(data, &template); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	if template.ID != 2085958501 {
		t.Errorf("expected ID 2085958501, got %d", template.ID)
	}
	if template.Name != "Project Template" {
		t.Errorf("expected name 'Project Template', got %q", template.Name)
	}
	if template.Description != "Standard project template for new initiatives." {
		t.Errorf("expected description 'Standard project template for new initiatives.', got %q", template.Description)
	}
	if template.AnchorKind != TemplateAnchorKindDeadline {
		t.Errorf("expected anchor kind 'deadline', got %q", template.AnchorKind)
	}
	if template.CreatedAt.IsZero() {
		t.Error("expected non-zero CreatedAt")
	}
	if template.UpdatedAt.IsZero() {
		t.Error("expected non-zero UpdatedAt")
	}
}

func TestCreateTemplateRequest_Marshal(t *testing.T) {
	data := loadTemplatesFixture(t, "create-request.json")

	var req CreateTemplateRequest
	if err := json.Unmarshal(data, &req); err != nil {
		t.Fatalf("failed to unmarshal create-request.json: %v", err)
	}

	if req.Name != "New Template" {
		t.Errorf("expected name 'New Template', got %q", req.Name)
	}
	if req.Description != "A new project template." {
		t.Errorf("expected description 'A new project template.', got %q", req.Description)
	}

	// Re-marshal and verify round-trip
	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateTemplateRequest: %v", err)
	}

	var roundtrip CreateTemplateRequest
	if err := json.Unmarshal(out, &roundtrip); err != nil {
		t.Fatalf("failed to unmarshal round-trip: %v", err)
	}

	if roundtrip.Name != req.Name || roundtrip.Description != req.Description {
		t.Error("round-trip mismatch")
	}
}

func TestUpdateTemplateRequest_Marshal(t *testing.T) {
	data := loadTemplatesFixture(t, "update-request.json")

	var req UpdateTemplateRequest
	if err := json.Unmarshal(data, &req); err != nil {
		t.Fatalf("failed to unmarshal update-request.json: %v", err)
	}

	if req.Name != "Updated Template" {
		t.Errorf("expected name 'Updated Template', got %q", req.Name)
	}
	if req.Description != "Updated template description." {
		t.Errorf("expected description 'Updated template description.', got %q", req.Description)
	}
}

func TestProjectConstruction_Unmarshal(t *testing.T) {
	data := loadTemplatesFixture(t, "project_construction.json")

	var construction ProjectConstruction
	if err := json.Unmarshal(data, &construction); err != nil {
		t.Fatalf("failed to unmarshal project_construction.json: %v", err)
	}

	if construction.ID != 1234567890 {
		t.Errorf("expected ID 1234567890, got %d", construction.ID)
	}
	if construction.Status != "pending" {
		t.Errorf("expected status 'pending', got %q", construction.Status)
	}
	if construction.URL == "" {
		t.Error("expected non-empty URL")
	}
	if construction.Project != nil {
		t.Error("expected nil Project for pending construction")
	}
}

func TestProjectConstruction_UnmarshalCompleted(t *testing.T) {
	data := loadTemplatesFixture(t, "project_construction_completed.json")

	var construction ProjectConstruction
	if err := json.Unmarshal(data, &construction); err != nil {
		t.Fatalf("failed to unmarshal project_construction_completed.json: %v", err)
	}

	if construction.ID != 1234567890 {
		t.Errorf("expected ID 1234567890, got %d", construction.ID)
	}
	if construction.Status != "completed" {
		t.Errorf("expected status 'completed', got %q", construction.Status)
	}
	if construction.Project == nil {
		t.Fatal("expected non-nil Project for completed construction")
	}
	if construction.Project.ID != 2085958503 {
		t.Errorf("expected Project.ID 2085958503, got %d", construction.Project.ID)
	}
	if construction.Project.Name != "New Project from Template" {
		t.Errorf("expected Project.Name 'New Project from Template', got %q", construction.Project.Name)
	}
}

// testTemplatesServer wires a TemplatesService to an httptest server.
func testTemplatesServer(t *testing.T, handler http.HandlerFunc) *TemplatesService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.Templates()
}

// TestTemplatesService_CreateProjectEnvelope verifies the request body nests the
// project parameters under a "project" envelope, as the project_constructions
// endpoint requires. A flat {"name","description"} body is rejected with 400.
func TestTemplatesService_CreateProjectEnvelope(t *testing.T) {
	fixture := loadTemplatesFixture(t, "project_construction.json")

	var receivedBody map[string]any
	var receivedMethod, receivedPath string
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedMethod = r.Method
		receivedPath = r.URL.Path
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		w.Write(fixture)
	})

	_, err := svc.CreateProject(context.Background(), 987, "New Project from Template", "Kick-off details")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if receivedMethod != http.MethodPost {
		t.Errorf("expected POST, got %s", receivedMethod)
	}
	if want := "/99999/templates/987/project_constructions.json"; receivedPath != want {
		t.Errorf("expected path %q, got %q", want, receivedPath)
	}

	project, ok := receivedBody["project"].(map[string]any)
	if !ok {
		t.Fatalf("expected params nested under \"project\" envelope, got body: %v", receivedBody)
	}
	if _, flat := receivedBody["name"]; flat {
		t.Error("expected no top-level \"name\"; params must be nested under \"project\"")
	}
	if project["name"] != "New Project from Template" {
		t.Errorf("expected project.name 'New Project from Template', got %v", project["name"])
	}
	if project["description"] != "Kick-off details" {
		t.Errorf("expected project.description 'Kick-off details', got %v", project["description"])
	}
}

// TestTemplatesService_CreateProjectStartDate verifies the optional start date
// rides under the "project" envelope as start_date, and stays off the wire when
// no options are given, so the server anchors to the week of construction.
func TestTemplatesService_CreateProjectStartDate(t *testing.T) {
	fixture := loadTemplatesFixture(t, "project_construction.json")

	var receivedBody map[string]any
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		w.Write(fixture)
	})

	_, err := svc.CreateProject(context.Background(), 2085958507, "Marketing Campaign", "For Client: Xyz Corp Conference",
		&CreateProjectOptions{StartDate: "2026-09-01"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	project, ok := receivedBody["project"].(map[string]any)
	if !ok {
		t.Fatalf("expected params nested under \"project\" envelope, got body: %v", receivedBody)
	}
	if project["start_date"] != "2026-09-01" {
		t.Errorf("expected project.start_date '2026-09-01', got %v", project["start_date"])
	}
	if _, flat := receivedBody["start_date"]; flat {
		t.Error("expected no top-level \"start_date\"; params must be nested under \"project\"")
	}

	_, err = svc.CreateProject(context.Background(), 2085958507, "Marketing Campaign", "")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	project = receivedBody["project"].(map[string]any)
	if _, present := project["start_date"]; present {
		t.Errorf("expected start_date omitted when no options are given, got %v", project["start_date"])
	}
	if _, present := project["description"]; present {
		t.Errorf("expected description omitted when blank, got %v", project["description"])
	}
}

// TestTemplatesService_CreateProjectEndDate verifies the end date rides
// under the "project" envelope as end_date and leaves start_date off the
// wire: a deadline template needs the first and refuses the second.
func TestTemplatesService_CreateProjectEndDate(t *testing.T) {
	fixture := loadTemplatesFixture(t, "project_construction.json")

	var receivedBody map[string]any
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		w.Write(fixture)
	})

	_, err := svc.CreateProject(context.Background(), 2085958507, "Marketing Campaign", "",
		&CreateProjectOptions{EndDate: "2026-11-20"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	project, ok := receivedBody["project"].(map[string]any)
	if !ok {
		t.Fatalf("expected params nested under \"project\" envelope, got body: %v", receivedBody)
	}
	if project["end_date"] != "2026-11-20" {
		t.Errorf("expected project.end_date '2026-11-20', got %v", project["end_date"])
	}
	if _, present := project["start_date"]; present {
		t.Errorf("expected start_date omitted when only the end date is given, got %v", project["start_date"])
	}

	_, err = svc.CreateProject(context.Background(), 2085958507, "Marketing Campaign", "",
		&CreateProjectOptions{StartDate: "2026-09-01"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	project = receivedBody["project"].(map[string]any)
	if _, present := project["end_date"]; present {
		t.Errorf("expected end_date omitted when only the start date is given, got %v", project["end_date"])
	}

	_, err = svc.CreateProject(context.Background(), 2085958507, "Marketing Campaign", "",
		&CreateProjectOptions{EndDate: "20 November"})
	if err == nil {
		t.Fatal("expected a usage error for an end date that isn't a calendar date")
	}
}

// TestTemplatesService_AnchorKind verifies a template's anchor kind reads back
// from the API, and reaches the wire on create and update only when set.
func TestTemplatesService_AnchorKind(t *testing.T) {
	fixture := loadTemplatesFixture(t, "get.json")

	var receivedBody map[string]any
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet {
			receivedBody = decodeRequestBody(t, r)
		}

		w.Header().Set("Content-Type", "application/json")
		if r.Method == http.MethodPost {
			w.WriteHeader(http.StatusCreated)
		}
		w.Write(fixture)
	})

	template, err := svc.Get(context.Background(), 2085958501)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if template.AnchorKind != TemplateAnchorKindDeadline {
		t.Errorf("expected anchor kind 'deadline', got %q", template.AnchorKind)
	}

	_, err = svc.Create(context.Background(), &CreateTemplateRequest{Name: "Launch", AnchorKind: TemplateAnchorKindDeadline})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if receivedBody["anchor_kind"] != "deadline" {
		t.Errorf("expected anchor_kind 'deadline' on create, got %v", receivedBody["anchor_kind"])
	}

	_, err = svc.Create(context.Background(), &CreateTemplateRequest{Name: "Launch"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if _, present := receivedBody["anchor_kind"]; present {
		t.Errorf("expected anchor_kind omitted on create when unset, got %v", receivedBody["anchor_kind"])
	}

	_, err = svc.Update(context.Background(), 2085958501, &UpdateTemplateRequest{Name: "Launch", AnchorKind: TemplateAnchorKindStart})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if receivedBody["anchor_kind"] != "start" {
		t.Errorf("expected anchor_kind 'start' on update, got %v", receivedBody["anchor_kind"])
	}

	_, err = svc.Update(context.Background(), 2085958501, &UpdateTemplateRequest{Name: "Launch"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if _, present := receivedBody["anchor_kind"]; present {
		t.Errorf("expected anchor_kind omitted on update when unset, got %v", receivedBody["anchor_kind"])
	}
}

func TestTemplatesService_CreateProjectMultipleOptions(t *testing.T) {
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Errorf("expected no request, got %s %s", r.Method, r.URL.Path)
	})

	_, err := svc.CreateProject(context.Background(), 2085958507, "Marketing Campaign", "",
		&CreateProjectOptions{StartDate: "2026-09-01"},
		&CreateProjectOptions{StartDate: "2026-09-08"})
	if err == nil {
		t.Fatal("expected error for multiple options")
	}
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeUsage {
		t.Errorf("expected usage error, got: %v", err)
	}
}

func TestTemplatesService_GetLibraryTodolists(t *testing.T) {
	var receivedMethod, receivedPath string
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedMethod = r.Method
		receivedPath = r.URL.Path
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{
			"bucket":{"id":1,"name":"To-do List Templates","type":"TemplateLibrary"},
			"todoset":{"id":2,"title":"To-do List Templates","type":"Todoset","url":"https://example.test/todoset.json","app_url":"https://example.test/todoset"},
			"todolists":[{"id":3,"status":"active","visible_to_clients":false,"created_at":"2026-08-27T12:00:00Z","updated_at":"2026-08-27T12:00:00Z","title":"Project kickoff","inherits_status":true,"type":"Todolist","url":"https://example.test/list.json","app_url":"https://example.test/list","bubble_up_url":"https://example.test/bubble.json","parent":{"id":2,"title":"To-do List Templates","type":"Todoset","url":"https://example.test/todoset.json","app_url":"https://example.test/todoset"},"bucket":{"id":1,"name":"To-do List Templates","type":"TemplateLibrary"},"creator":{"id":4,"name":"Victor"},"description":"","description_attachments":[],"name":"Project kickoff","color":null,"comments_app_url":"https://example.test/comments"}]
		}`))
	})

	library, err := svc.GetLibraryTodolists(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if receivedMethod != http.MethodGet || receivedPath != "/99999/template_library/todolists.json" {
		t.Fatalf("request = %s %s", receivedMethod, receivedPath)
	}
	if library.Bucket.Type != "TemplateLibrary" || library.Todoset.ID != 2 {
		t.Fatalf("unexpected library parents: %+v", library)
	}
	if len(library.Todolists) != 1 || library.Todolists[0].Name != "Project kickoff" {
		t.Fatalf("unexpected library todolists: %+v", library.Todolists)
	}
}

func TestTemplatesService_GetLibraryTodolistsForbidden(t *testing.T) {
	svc := testTemplatesServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		w.Write([]byte(`{"error":"Forbidden"}`))
	})

	_, err := svc.GetLibraryTodolists(context.Background())
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeForbidden || apiErr.HTTPStatus != http.StatusForbidden {
		t.Fatalf("unexpected forbidden error: %v", err)
	}
}

func TestTemplatesService_GetLibraryCardTables(t *testing.T) {
	var receivedMethod, receivedPath string
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedMethod = r.Method
		receivedPath = r.URL.Path
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{
			"bucket":{"id":1,"name":"To-do List Templates","type":"TemplateLibrary"},
			"kanban_boardset":{"id":2,"title":"Card Table Templates","type":"Kanban::Boardset","url":"https://example.test/boardsets/2.json","app_url":"https://example.test/boardsets/2"},
			"card_tables":[{"id":3,"status":"active","visible_to_clients":false,"created_at":"2026-09-09T01:52:46Z","updated_at":"2026-09-09T01:52:46Z","title":"Client onboarding","inherits_status":true,"type":"Kanban::Board","url":"https://example.test/card_tables/3.json","app_url":"https://example.test/card_tables/3","parent":{"id":2,"title":"Card Table Templates","type":"Kanban::Boardset","url":"https://example.test/boardsets/2.json","app_url":"https://example.test/boardsets/2"},"bucket":{"id":1,"name":"To-do List Templates","type":"TemplateLibrary"},"creator":{"id":4,"name":"Victor"}}]
		}`))
	})

	library, err := svc.GetLibraryCardTables(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if receivedMethod != http.MethodGet || receivedPath != "/99999/template_library/card_tables.json" {
		t.Fatalf("request = %s %s", receivedMethod, receivedPath)
	}
	if library.KanbanBoardset == nil || library.KanbanBoardset.ID != 2 {
		t.Fatalf("unexpected boardset: %+v", library.KanbanBoardset)
	}
	if len(library.CardTables) != 1 || library.CardTables[0].Title != "Client onboarding" {
		t.Fatalf("unexpected card tables: %+v", library.CardTables)
	}
}

func TestTemplatesService_GetLibraryCardTablesWithoutBoardset(t *testing.T) {
	svc := testTemplatesServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{
			"bucket":{"id":1,"name":"To-do List Templates","type":"TemplateLibrary"},
			"kanban_boardset":null,
			"card_tables":[]
		}`))
	})

	library, err := svc.GetLibraryCardTables(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if library.KanbanBoardset != nil {
		t.Fatalf("expected nil boardset, got %+v", library.KanbanBoardset)
	}
	if len(library.CardTables) != 0 {
		t.Fatalf("expected no card tables, got %+v", library.CardTables)
	}
}

func TestTemplatesService_GetLibraryCardTablesForbidden(t *testing.T) {
	svc := testTemplatesServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		w.Write([]byte(`{"error":"Forbidden"}`))
	})

	_, err := svc.GetLibraryCardTables(context.Background())
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeForbidden || apiErr.HTTPStatus != http.StatusForbidden {
		t.Fatalf("unexpected forbidden error: %v", err)
	}
}

func TestTemplatesService_CreateLibraryCardTable(t *testing.T) {
	var receivedMethod, receivedPath string
	var receivedBody map[string]any
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedMethod = r.Method
		receivedPath = r.URL.Path
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		w.Write([]byte(`{"id":3,"status":"active","visible_to_clients":false,"created_at":"2026-09-09T01:52:46Z","updated_at":"2026-09-09T01:52:46Z","title":"Client onboarding","inherits_status":true,"type":"Kanban::Board","url":"https://example.test/card_tables/3.json","app_url":"https://example.test/card_tables/3","public_link_url":"https://example.test/publication","parent":{"id":2,"title":"Card Table Templates","type":"Kanban::Boardset","url":"https://example.test/boardsets/2.json","app_url":"https://example.test/boardsets/2"},"bucket":{"id":1,"name":"To-do List Templates","type":"TemplateLibrary"},"creator":{"id":4,"name":"Victor"},"subscribers":[],"lists":[{"id":10,"status":"active","visible_to_clients":false,"created_at":"2026-09-09T01:52:46Z","updated_at":"2026-09-09T01:52:46Z","title":"Triage","inherits_status":true,"type":"Kanban::Triage","url":"https://example.test/columns/10.json","app_url":"https://example.test/columns/10","bucket":{"id":1,"name":"To-do List Templates","type":"TemplateLibrary"},"creator":{"id":4,"name":"Victor"}}],"wormholes":[]}`))
	})

	cardTable, err := svc.CreateLibraryCardTable(context.Background(), "Client onboarding")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if receivedMethod != http.MethodPost || receivedPath != "/99999/template_library/card_tables.json" {
		t.Fatalf("request = %s %s", receivedMethod, receivedPath)
	}
	if receivedBody["name"] != "Client onboarding" {
		t.Fatalf("unexpected request body: %+v", receivedBody)
	}
	if cardTable.Title != "Client onboarding" {
		t.Fatalf("unexpected title: %q", cardTable.Title)
	}
	if cardTable.Parent == nil || cardTable.Parent.ID != 2 {
		t.Fatalf("unexpected parent: %+v", cardTable.Parent)
	}
	if cardTable.Position != nil {
		t.Fatalf("expected no position on a template, got %v", *cardTable.Position)
	}
	if cardTable.PublicLinkURL != "https://example.test/publication" {
		t.Fatalf("unexpected public link url: %q", cardTable.PublicLinkURL)
	}
	if len(cardTable.Lists) != 1 || cardTable.Lists[0].Title != "Triage" {
		t.Fatalf("unexpected lists: %+v", cardTable.Lists)
	}
}

func TestTemplatesService_CreateLibraryCardTableRequiresName(t *testing.T) {
	svc := testTemplatesServer(t, func(w http.ResponseWriter, _ *http.Request) {
		t.Fatal("expected no request for an empty name")
	})

	_, err := svc.CreateLibraryCardTable(context.Background(), "")
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeUsage {
		t.Errorf("expected usage error, got: %v", err)
	}
}

func TestTemplatesService_CreateLibraryCopy(t *testing.T) {
	var receivedBody map[string]any
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		w.Write([]byte(`{"id":5,"status":"pending","source_recording_id":3,"destination_parent_id":9,"url":"https://example.test/copies/5.json"}`))
	})

	templateCopy, err := svc.CreateLibraryCopy(context.Background(), &CreateTemplateLibraryCopyRequest{
		TemplateRecordingID:   3,
		DestinationParentID:   9,
		AddingPeopleConfirmed: true,
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if receivedBody["template_recording_id"] != json.Number("3") || receivedBody["destination_parent_id"] != json.Number("9") {
		t.Fatalf("unexpected request body: %v", receivedBody)
	}
	if receivedBody["adding_people_confirmed"] != true {
		t.Fatalf("confirmation missing from request body: %v", receivedBody)
	}
	if templateCopy.ID != 5 || templateCopy.Status != "pending" || templateCopy.DestinationTodolist != nil {
		t.Fatalf("unexpected copy: %+v", templateCopy)
	}
}

func TestTemplatesService_CreateLibraryCopyRequiresRequest(t *testing.T) {
	svc := testTemplatesServer(t, func(http.ResponseWriter, *http.Request) {
		t.Fatal("nil request must fail before sending an HTTP request")
	})

	_, err := svc.CreateLibraryCopy(context.Background(), nil)
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
		t.Fatalf("expected usage error, got %v", err)
	}
}

func TestTemplatesService_CreateLibraryCopyRequiresPeopleConfirmation(t *testing.T) {
	svc := testTemplatesServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnprocessableEntity)
		w.Write([]byte(`{"error":"Adding people requires confirmation","people":[{"id":4,"name":"Victor","avatar_url":"https://example.test/avatar.png"}]}`))
	})

	_, err := svc.CreateLibraryCopy(context.Background(), &CreateTemplateLibraryCopyRequest{
		TemplateRecordingID: 3,
		DestinationParentID: 9,
	})
	if err == nil {
		t.Fatal("expected people confirmation validation error")
	}
	var apiErr *Error
	if !errors.As(err, &apiErr) {
		t.Fatalf("expected *Error, got %T: %v", err, err)
	}
	if apiErr.Code != CodeValidation || apiErr.HTTPStatus != http.StatusUnprocessableEntity {
		t.Fatalf("unexpected validation error: %+v", apiErr)
	}
	if apiErr.Message != "Adding people requires confirmation" {
		t.Fatalf("unexpected error message: %q", apiErr.Message)
	}
	var confirmationErr *PeopleConfirmationRequiredError
	if !errors.As(err, &confirmationErr) || len(confirmationErr.People) != 1 {
		t.Fatalf("expected confirmation people, got %v", err)
	}
	if confirmationErr.People[0].ID != 4 || confirmationErr.People[0].Name != "Victor" {
		t.Fatalf("unexpected confirmation person: %+v", confirmationErr.People[0])
	}
}

func TestTemplatesService_GetCompletedLibraryCopy(t *testing.T) {
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/99999/template_library/copies/5.json" {
			t.Fatalf("unexpected path: %s", r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{
			"id":5,"status":"completed","source_recording_id":3,"destination_parent_id":9,"url":"https://example.test/copies/5.json",
			"destination_todolist":{"id":10,"status":"active","visible_to_clients":false,"created_at":"2026-08-27T12:00:00Z","updated_at":"2026-08-27T12:00:00Z","title":"Project kickoff","inherits_status":true,"type":"Todolist","url":"https://example.test/list.json","app_url":"https://example.test/list","bubble_up_url":"https://example.test/bubble.json","parent":{"id":9,"title":"To-dos","type":"Todoset","url":"https://example.test/todoset.json","app_url":"https://example.test/todoset"},"bucket":{"id":8,"name":"Project","type":"Project"},"creator":{"id":4,"name":"Victor"},"description":"","description_attachments":[],"name":"Project kickoff","color":null,"comments_app_url":"https://example.test/comments"}
		}`))
	})

	templateCopy, err := svc.GetLibraryCopy(context.Background(), 5)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if templateCopy.Status != "completed" || templateCopy.DestinationTodolist == nil || templateCopy.DestinationTodolist.ID != 10 {
		t.Fatalf("unexpected completed copy: %+v", templateCopy)
	}
}

func TestTemplatesService_GetLibraryCopyNotFound(t *testing.T) {
	svc := testTemplatesServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusNotFound)
		w.Write([]byte(`{"error":"Not found"}`))
	})

	_, err := svc.GetLibraryCopy(context.Background(), 404)
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeNotFound || apiErr.HTTPStatus != http.StatusNotFound {
		t.Fatalf("unexpected not-found error: %v", err)
	}
}

func TestTemplate_TimestampParsing(t *testing.T) {
	data := loadTemplatesFixture(t, "get.json")

	var template Template
	if err := json.Unmarshal(data, &template); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	// Verify ISO8601 timestamps parse correctly
	// created_at: "2022-10-28T08:23:58.169Z"
	if template.CreatedAt.Year() != 2022 {
		t.Errorf("expected year 2022, got %d", template.CreatedAt.Year())
	}
	if template.CreatedAt.Month() != 10 {
		t.Errorf("expected month 10, got %d", template.CreatedAt.Month())
	}
	if template.CreatedAt.Day() != 28 {
		t.Errorf("expected day 28, got %d", template.CreatedAt.Day())
	}
}

// TemplatesController#status_for_index reads status as active, archived or
// trashed, and active when it is absent. It reaches the wire only when set,
// beside page.
func TestTemplatesService_List_Status(t *testing.T) {
	cases := map[string]struct {
		opts       *TemplateListOptions
		wantStatus string
		wantPage   string
	}{
		"active":         {opts: &TemplateListOptions{Status: "active"}, wantStatus: "active"},
		"archived":       {opts: &TemplateListOptions{Status: "archived"}, wantStatus: "archived"},
		"trashed, paged": {opts: &TemplateListOptions{Status: "trashed", Page: 2}, wantStatus: "trashed", wantPage: "2"},
		"unset":          {opts: &TemplateListOptions{}},
		"nil options":    {opts: nil},
	}
	for name, tc := range cases {
		t.Run(name, func(t *testing.T) {
			var query map[string][]string
			svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
				query = r.URL.Query()
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`[]`))
			})
			if _, err := svc.List(context.Background(), tc.opts); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			_, sent := query["status"]
			if tc.wantStatus == "" && sent {
				t.Errorf("expected no status param, got %q", query["status"])
			}
			if tc.wantStatus != "" && strings.Join(query["status"], "|") != tc.wantStatus {
				t.Errorf("expected status=%q, got %q", tc.wantStatus, query["status"])
			}
			if got := strings.Join(query["page"], "|"); got != tc.wantPage {
				t.Errorf("expected page=%q, got %q", tc.wantPage, got)
			}
		})
	}
}

// TestTemplatesService_CreateProjectAdmissionsTimesheet verifies admissions and
// timesheet_enabled ride under the "project" envelope beside start_date, as
// bc3's ProjectOperations#project_from_template_params permits, and stay off
// the wire when unset.
func TestTemplatesService_CreateProjectAdmissionsTimesheet(t *testing.T) {
	fixture := loadTemplatesFixture(t, "project_construction.json")

	var receivedBody map[string]any
	svc := testTemplatesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		w.Write(fixture)
	})

	on := true
	_, err := svc.CreateProject(context.Background(), 2085958507, "Marketing Campaign", "",
		&CreateProjectOptions{Admissions: "team", TimesheetEnabled: &on})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	project, ok := receivedBody["project"].(map[string]any)
	if !ok {
		t.Fatalf("expected params nested under \"project\" envelope, got body: %v", receivedBody)
	}
	if project["admissions"] != "team" {
		t.Errorf("project.admissions = %v, want team", project["admissions"])
	}
	if project["timesheet_enabled"] != true {
		t.Errorf("project.timesheet_enabled = %v, want true", project["timesheet_enabled"])
	}
	for _, key := range []string{"admissions", "timesheet_enabled"} {
		if _, flat := receivedBody[key]; flat {
			t.Errorf("expected no top-level %q; params must be nested under \"project\"", key)
		}
	}

	_, err = svc.CreateProject(context.Background(), 2085958507, "Marketing Campaign", "", &CreateProjectOptions{})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	project = receivedBody["project"].(map[string]any)
	for _, key := range []string{"admissions", "timesheet_enabled"} {
		if _, present := project[key]; present {
			t.Errorf("expected %q omitted when unset, got %v", key, project[key])
		}
	}
}
