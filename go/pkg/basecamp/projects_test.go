package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"mime"
	"mime/multipart"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// fixturesDir returns the path to the fixtures directory.
func fixturesDir() string {
	return filepath.Join("..", "..", "..", "spec", "fixtures", "projects")
}

// loadFixture reads a fixture file and returns its contents.
func loadFixture(t *testing.T, name string) []byte {
	t.Helper()
	path := filepath.Join(fixturesDir(), name)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func TestProject_UnmarshalList(t *testing.T) {
	data := loadFixture(t, "list.json")

	var projects []Project
	if err := json.Unmarshal(data, &projects); err != nil {
		t.Fatalf("failed to unmarshal list.json: %v", err)
	}

	if len(projects) != 2 {
		t.Errorf("expected 2 projects, got %d", len(projects))
	}

	// Verify first project (basic, no client fields)
	p1 := projects[0]
	if p1.ID != 2085958499 {
		t.Errorf("expected ID 2085958499, got %d", p1.ID)
	}
	if p1.Name != "The Leto Laptop" {
		t.Errorf("expected name 'The Leto Laptop', got %q", p1.Name)
	}
	if p1.Status != "active" {
		t.Errorf("expected status 'active', got %q", p1.Status)
	}
	if p1.Purpose != "topic" {
		t.Errorf("expected purpose 'topic', got %q", p1.Purpose)
	}
	if p1.StartDate != "2022-01-01" {
		t.Errorf("expected start_date '2022-01-01', got %q", p1.StartDate)
	}
	if p1.EndDate != "2022-04-01" {
		t.Errorf("expected end_date '2022-04-01', got %q", p1.EndDate)
	}
	if p1.ClientCompany != nil {
		t.Errorf("expected nil ClientCompany for first project")
	}
	if p1.Wallpaper != nil {
		t.Errorf("expected nil Wallpaper when absent, got %+v", p1.Wallpaper)
	}
	if len(p1.Dock) != 8 {
		t.Errorf("expected 8 dock items, got %d", len(p1.Dock))
	}

	// Verify second project (has client_company and clientside)
	p2 := projects[1]
	if p2.ID != 2085958500 {
		t.Errorf("expected ID 2085958500, got %d", p2.ID)
	}
	if p2.ClientCompany == nil {
		t.Fatal("expected ClientCompany for second project")
	}
	if p2.ClientCompany.ID != 1033447818 {
		t.Errorf("expected ClientCompany.ID 1033447818, got %d", p2.ClientCompany.ID)
	}
	if p2.ClientCompany.Name != "Leto Brand" {
		t.Errorf("expected ClientCompany.Name 'Leto Brand', got %q", p2.ClientCompany.Name)
	}
	if p2.Clientside == nil {
		t.Fatal("expected Clientside for second project")
	}
	if p2.Clientside.URL == "" {
		t.Error("expected non-empty Clientside.URL")
	}
}

func TestProject_UnmarshalGet(t *testing.T) {
	data := loadFixture(t, "get.json")

	var project Project
	if err := json.Unmarshal(data, &project); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	if project.ID != 2085958499 {
		t.Errorf("expected ID 2085958499, got %d", project.ID)
	}
	if project.Name != "The Leto Laptop" {
		t.Errorf("expected name 'The Leto Laptop', got %q", project.Name)
	}
	if project.Description != "Laptop product launch." {
		t.Errorf("expected description 'Laptop product launch.', got %q", project.Description)
	}
	if project.StartDate != "2022-01-01" {
		t.Errorf("expected start_date '2022-01-01', got %q", project.StartDate)
	}
	if project.EndDate != "2022-04-01" {
		t.Errorf("expected end_date '2022-04-01', got %q", project.EndDate)
	}
	if project.StarURL != "https://3.basecampapi.com/195539477/buckets/2085958499/stars.json" {
		t.Errorf("unexpected star_url %q", project.StarURL)
	}
	if !project.TimesheetEnabled {
		t.Error("expected timesheet_enabled=true")
	}
	if !project.Bookmarked || !project.Starred {
		t.Errorf("expected bookmarked=true starred=true, got bookmarked=%v starred=%v", project.Bookmarked, project.Starred)
	}
	if project.Wallpaper == nil {
		t.Fatal("expected Wallpaper")
	}
	if project.Wallpaper.Mode != "tile" {
		t.Errorf("expected wallpaper mode 'tile', got %q", project.Wallpaper.Mode)
	}
	if project.CreatedAt.IsZero() {
		t.Error("expected non-zero CreatedAt")
	}
	if project.UpdatedAt.IsZero() {
		t.Error("expected non-zero UpdatedAt")
	}
}

func TestProjectFromGenerated_StarFields(t *testing.T) {
	bookmarked, starred := true, false
	starURL := "https://3.basecampapi.com/195539477/buckets/2085958500/stars.json"
	p := projectFromGenerated(generated.Project{
		Id: 2085958500, Status: "active", Name: "The Leto Laptop",
		StarUrl: &starURL, Bookmarked: &bookmarked, Starred: &starred,
	})

	if p.StarURL != starURL {
		t.Errorf("unexpected StarURL %q", p.StarURL)
	}
	// Bookmarked-but-unstarred is the case that tells the two flags apart.
	if !p.Bookmarked || p.Starred {
		t.Errorf("expected bookmarked=true starred=false, got bookmarked=%v starred=%v", p.Bookmarked, p.Starred)
	}
}

func TestDockItem_Unmarshal(t *testing.T) {
	data := loadFixture(t, "get.json")

	var project Project
	if err := json.Unmarshal(data, &project); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	if len(project.Dock) != 8 {
		t.Fatalf("expected 8 dock items, got %d", len(project.Dock))
	}

	// Check enabled dock item (Message Board)
	mb := project.Dock[0]
	if mb.Name != "message_board" {
		t.Errorf("expected name 'message_board', got %q", mb.Name)
	}
	if mb.Title != "Message Board" {
		t.Errorf("expected title 'Message Board', got %q", mb.Title)
	}
	if !mb.Enabled {
		t.Error("expected Message Board to be enabled")
	}
	if mb.Position == nil || *mb.Position != 1 {
		t.Errorf("expected position 1, got %v", mb.Position)
	}

	// Check disabled dock item (Questionnaire)
	q := project.Dock[5]
	if q.Name != "questionnaire" {
		t.Errorf("expected name 'questionnaire', got %q", q.Name)
	}
	if q.Enabled {
		t.Error("expected Questionnaire to be disabled")
	}
	// Position is null in JSON, should be nil in Go
	if q.Position != nil {
		t.Errorf("expected nil position for disabled item, got %d", *q.Position)
	}
}

func TestCreateProjectRequest_Marshal(t *testing.T) {
	data := loadFixture(t, "create-request.json")

	// Unmarshal fixture to verify it matches our struct
	var req CreateProjectRequest
	if err := json.Unmarshal(data, &req); err != nil {
		t.Fatalf("failed to unmarshal create-request.json: %v", err)
	}

	if req.Name != "Marketing Campaign" {
		t.Errorf("expected name 'Marketing Campaign', got %q", req.Name)
	}
	if req.Description != "For Client: Xyz Corp Conference" {
		t.Errorf("expected description 'For Client: Xyz Corp Conference', got %q", req.Description)
	}

	// Re-marshal and verify round-trip
	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateProjectRequest: %v", err)
	}

	var roundtrip CreateProjectRequest
	if err := json.Unmarshal(out, &roundtrip); err != nil {
		t.Fatalf("failed to unmarshal round-trip: %v", err)
	}

	if roundtrip.Name != req.Name || roundtrip.Description != req.Description {
		t.Error("round-trip mismatch")
	}
}

func TestUpdateProjectRequest_Marshal(t *testing.T) {
	data := loadFixture(t, "update-request.json")

	var req UpdateProjectRequest
	if err := json.Unmarshal(data, &req); err != nil {
		t.Fatalf("failed to unmarshal update-request.json: %v", err)
	}

	if req.Name != "Marketing Campaign" {
		t.Errorf("expected name 'Marketing Campaign', got %q", req.Name)
	}
	if req.Description != "For Client: Xyz Corp Conference" {
		t.Errorf("expected description 'For Client: Xyz Corp Conference', got %q", req.Description)
	}
	if req.Admissions != "team" {
		t.Errorf("expected admissions 'team', got %q", req.Admissions)
	}
	if req.ScheduleAttributes == nil {
		t.Fatal("expected ScheduleAttributes")
	}
	if req.ScheduleAttributes.StartDate != "2022-01-01" {
		t.Errorf("expected start_date '2022-01-01', got %q", req.ScheduleAttributes.StartDate)
	}
	if req.ScheduleAttributes.EndDate != "2022-04-01" {
		t.Errorf("expected end_date '2022-04-01', got %q", req.ScheduleAttributes.EndDate)
	}
}

func TestErrorResponse_Unmarshal(t *testing.T) {
	data := loadFixture(t, "error-limit.json")

	var errResp struct {
		Error string `json:"error"`
	}
	if err := json.Unmarshal(data, &errResp); err != nil {
		t.Fatalf("failed to unmarshal error-limit.json: %v", err)
	}

	expected := "The project limit for this account has been reached."
	if errResp.Error != expected {
		t.Errorf("expected error %q, got %q", expected, errResp.Error)
	}
}

func TestProject_TimestampParsing(t *testing.T) {
	data := loadFixture(t, "get.json")

	var project Project
	if err := json.Unmarshal(data, &project); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	// Verify ISO8601 timestamps parse correctly
	// created_at: "2022-10-28T08:23:58.169Z"
	if project.CreatedAt.Year() != 2022 {
		t.Errorf("expected year 2022, got %d", project.CreatedAt.Year())
	}
	if project.CreatedAt.Month() != 10 {
		t.Errorf("expected month 10, got %d", project.CreatedAt.Month())
	}
	if project.CreatedAt.Day() != 28 {
		t.Errorf("expected day 28, got %d", project.CreatedAt.Day())
	}
}

func testProjectsServer(t *testing.T, handler http.HandlerFunc) *ProjectsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.Projects()
}

// TestProjectsService_ListStatusFilter pins the ListProjects status semantics:
// any explicit Status — active included, an alias of the default the server
// accepts — is forwarded, and an empty Status sends no status param at all.
func TestProjectsService_ListStatusFilter(t *testing.T) {
	fixture := loadFixture(t, "list.json")

	cases := []struct {
		name string
		opts *ProjectListOptions
		want string // expected status query value; "" means the param must be absent
	}{
		{name: "nil options omit the param", opts: nil, want: ""},
		{name: "empty status omits the param", opts: &ProjectListOptions{}, want: ""},
		{name: "active is forwarded", opts: &ProjectListOptions{Status: ProjectStatusActive}, want: "active"},
		{name: "archived is forwarded", opts: &ProjectListOptions{Status: ProjectStatusArchived}, want: "archived"},
		{name: "trashed is forwarded", opts: &ProjectListOptions{Status: ProjectStatusTrashed}, want: "trashed"},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			var query url.Values
			svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
				query = r.URL.Query()
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(200)
				w.Write(fixture)
			})

			if _, err := svc.List(context.Background(), tc.opts); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}

			if tc.want == "" {
				if query.Has("status") {
					t.Errorf("expected status to be absent, got %q", query.Get("status"))
				}
			} else if got := query.Get("status"); got != tc.want {
				t.Errorf("expected status=%q, got %q", tc.want, got)
			}
		})
	}
}

func TestProjectsService_UpdatePartial(t *testing.T) {
	fixture := loadFixture(t, "get.json")
	var receivedBody map[string]any
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	_, err := svc.Update(context.Background(), 12345, &UpdateProjectRequest{
		Name: "My Project",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if receivedBody["name"] != "My Project" {
		t.Errorf("expected name 'My Project', got %v", receivedBody["name"])
	}

	for _, field := range []string{"description", "admissions", "schedule_attributes"} {
		if _, ok := receivedBody[field]; ok {
			t.Errorf("expected %q to be omitted from partial update, but it was present: %v", field, receivedBody[field])
		}
	}
}

func TestProjectsService_UpdateEmptyScheduleAttributes(t *testing.T) {
	fixture := loadFixture(t, "get.json")
	var receivedBody map[string]any
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	// Non-nil but empty ScheduleAttributes must not leak as {}
	_, err := svc.Update(context.Background(), 12345, &UpdateProjectRequest{
		Name:               "My Project",
		ScheduleAttributes: &ScheduleAttributes{},
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if _, ok := receivedBody["schedule_attributes"]; ok {
		t.Errorf("expected schedule_attributes to be omitted for empty struct, but it was present: %v", receivedBody["schedule_attributes"])
	}
}

// TestProjectsService_UpdateRetriesOn503WithFullBody is a PUBLIC-service retry
// proof: the typed ProjectsService.Update passes the generated request struct
// to the generated UpdateProject builder, which json.Marshals it into a
// *bytes.Reader that net/http snapshots into GetBody, so the generated
// client's doWithRetry replays the FULL body on a transient 503. Guards
// against SDK-owned serialized bodies losing retries (the naturally-idempotent
// PUT conformance case).
func TestProjectsService_UpdateRetriesOn503WithFullBody(t *testing.T) {
	var bodies []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		b, _ := io.ReadAll(r.Body)
		bodies = append(bodies, string(b))
		if len(bodies) == 1 {
			w.WriteHeader(http.StatusServiceUnavailable) // retryable
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		_, _ = w.Write([]byte(`{"id":12345,"name":"x"}`))
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token, WithMaxRetries(3), WithBaseDelay(time.Millisecond))
	svc := client.ForAccount("99999").Projects()

	if _, err := svc.Update(context.Background(), 12345, &UpdateProjectRequest{Name: "x"}); err != nil {
		t.Fatalf("Update: %v", err)
	}

	if len(bodies) != 2 {
		t.Fatalf("public UpdateProject made %d requests, want 2 (idempotent PUT must retry on 503)", len(bodies))
	}
	const want = `{"name":"x"}`
	for i, b := range bodies {
		if b != want {
			t.Errorf("request %d body = %q, want the full serialized body %q (the retry must replay it)", i+1, b, want)
		}
	}
}

// TestProjectsService_UpdateBodyBytes pins the exact bytes Update puts on the
// wire. The expectations were captured from the hand-marshaled map
// implementation before Update moved to the generated request type (#653): the
// test is the invariant, the swap is the change. Byte-level equality is
// deliberate — key order, and the presence or absence of every omitted member,
// are the contract being preserved.
func TestProjectsService_UpdateBodyBytes(t *testing.T) {
	for _, tc := range []struct {
		name string
		req  *UpdateProjectRequest
		want string
	}{
		{
			name: "full",
			req: &UpdateProjectRequest{
				Name:        "Marketing Campaign",
				Description: "For Client: Xyz Corp Conference",
				Admissions:  "team",
				ScheduleAttributes: &ScheduleAttributes{
					StartDate: "2022-01-01",
					EndDate:   "2022-04-01",
				},
			},
			want: `{"admissions":"team","description":"For Client: Xyz Corp Conference","name":"Marketing Campaign","schedule_attributes":{"end_date":"2022-04-01","start_date":"2022-01-01"}}`,
		},
		{
			name: "sparse",
			req:  &UpdateProjectRequest{Name: "My Project"},
			want: `{"name":"My Project"}`,
		},
		{
			name: "schedule attrs only",
			req: &UpdateProjectRequest{
				Name:               "My Project",
				ScheduleAttributes: &ScheduleAttributes{StartDate: "2022-01-01"},
			},
			want: `{"name":"My Project","schedule_attributes":{"start_date":"2022-01-01"}}`,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			fixture := loadFixture(t, "get.json")
			var gotBody string
			svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
				b, _ := io.ReadAll(r.Body)
				gotBody = string(b)
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(200)
				w.Write(fixture)
			})

			if _, err := svc.Update(context.Background(), 12345, tc.req); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if gotBody != tc.want {
				t.Errorf("Update body = %s, want %s", gotBody, tc.want)
			}
		})
	}
}

// Trash, Archive and Unarchive are the three project status transitions. All
// three answer 204 with an empty body, so the wrapper's contract is "no error,
// nothing to decode" — plus the hook and gating plumbing every wrapper carries.
func TestProjectsService_StatusTransitions(t *testing.T) {
	for _, tc := range []struct {
		name       string
		call       func(*ProjectsService) error
		wantMethod string
		wantPath   string
	}{
		{
			name:       "Trash",
			call:       func(s *ProjectsService) error { return s.Trash(context.Background(), 42) },
			wantMethod: "DELETE",
			wantPath:   "/99999/projects/42.json",
		},
		{
			name:       "Archive",
			call:       func(s *ProjectsService) error { return s.Archive(context.Background(), 42) },
			wantMethod: "PUT",
			wantPath:   "/99999/projects/42/status/archived.json",
		},
		{
			name:       "Unarchive",
			call:       func(s *ProjectsService) error { return s.Unarchive(context.Background(), 42) },
			wantMethod: "PUT",
			wantPath:   "/99999/projects/42/status/active.json",
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var gotMethod, gotPath string
			svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
				gotMethod, gotPath = r.Method, r.URL.Path
				w.WriteHeader(http.StatusNoContent)
			})

			if err := tc.call(svc); err != nil {
				t.Fatalf("%s returned error: %v", tc.name, err)
			}
			if gotMethod != tc.wantMethod {
				t.Errorf("method = %q, want %q", gotMethod, tc.wantMethod)
			}
			if gotPath != tc.wantPath {
				t.Errorf("path = %q, want %q", gotPath, tc.wantPath)
			}
		})
	}
}

// The recently-visited list is the standard projection plus bookmarked only —
// the wire omits starred here (BC3 #13043).
func TestProject_UnmarshalRecent(t *testing.T) {
	data := loadFixture(t, "recent.json")

	var projects []Project
	if err := json.Unmarshal(data, &projects); err != nil {
		t.Fatalf("failed to unmarshal recent.json: %v", err)
	}

	if len(projects) != 2 {
		t.Fatalf("expected 2 projects, got %d", len(projects))
	}
	if projects[0].ID != 2085958500 || projects[1].ID != 2085958499 {
		t.Errorf("ids = [%d, %d], want most recent visit first [2085958500, 2085958499]",
			projects[0].ID, projects[1].ID)
	}
	if projects[0].Bookmarked || !projects[1].Bookmarked {
		t.Errorf("bookmarked = [%v, %v], want [false, true]",
			projects[0].Bookmarked, projects[1].Bookmarked)
	}
	if projects[0].Starred || projects[1].Starred {
		t.Error("starred should stay false when the wire omits it")
	}
}

func TestProjectsService_ListRecent(t *testing.T) {
	var gotMethod, gotPath string
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(loadFixture(t, "recent.json"))
	})

	projects, err := svc.ListRecent(context.Background())
	if err != nil {
		t.Fatalf("ListRecent returned error: %v", err)
	}
	if gotMethod != "GET" || gotPath != "/99999/my/recent_projects.json" {
		t.Errorf("request = %s %s, want GET /99999/my/recent_projects.json", gotMethod, gotPath)
	}
	if len(projects) != 2 {
		t.Fatalf("expected 2 projects, got %d", len(projects))
	}
	if projects[0].ID != 2085958500 {
		t.Errorf("first project ID = %d, want the most recently visited 2085958500", projects[0].ID)
	}
	if projects[0].Bookmarked || !projects[1].Bookmarked {
		t.Errorf("bookmarked = [%v, %v], want [false, true] carried through the wrapper conversion",
			projects[0].Bookmarked, projects[1].Bookmarked)
	}
	if projects[0].Starred || projects[1].Starred {
		t.Error("starred should stay false when the wire omits it")
	}
}

func TestProjectsService_RecordVisit(t *testing.T) {
	var gotMethod, gotPath string
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		w.WriteHeader(http.StatusNoContent)
	})

	if err := svc.RecordVisit(context.Background(), 42); err != nil {
		t.Fatalf("RecordVisit returned error: %v", err)
	}
	if gotMethod != "POST" || gotPath != "/99999/projects/42/recent_visit.json" {
		t.Errorf("request = %s %s, want POST /99999/projects/42/recent_visit.json", gotMethod, gotPath)
	}
}

func TestProjectsService_Join(t *testing.T) {
	var gotMethod, gotPath string
	var gotBody []byte
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		gotBody, _ = io.ReadAll(r.Body)
		w.WriteHeader(http.StatusCreated)
	})

	if err := svc.Join(context.Background(), 42); err != nil {
		t.Fatalf("Join returned error: %v", err)
	}
	if gotMethod != "POST" || gotPath != "/99999/buckets/42/admissions.json" {
		t.Errorf("request = %s %s, want POST /99999/buckets/42/admissions.json", gotMethod, gotPath)
	}
	if len(gotBody) != 0 {
		t.Errorf("request body = %q, want none", gotBody)
	}
}

// A person who already has access gets a 302 to the project. No write's
// redirect is followed, so Join returns an api_error carrying 302 after one
// request: the person is on the project either way.
func TestProjectsService_JoinAlreadyOnProject(t *testing.T) {
	var paths []string
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		paths = append(paths, r.Method+" "+r.URL.Path)
		if r.URL.Path == "/99999/buckets/42/admissions.json" {
			http.Redirect(w, r, "/99999/projects/42", http.StatusFound)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"id":42,"name":"All hands"}`))
	})

	err := svc.Join(context.Background(), 42)
	var bcErr *Error
	if !errors.As(err, &bcErr) {
		t.Fatalf("error is not *basecamp.Error: %T (%v)", err, err)
	}
	if bcErr.HTTPStatus != http.StatusFound || bcErr.Code != CodeAPI {
		t.Errorf("error = %d %q, want 302 %q", bcErr.HTTPStatus, bcErr.Code, CodeAPI)
	}
	if len(paths) != 1 || paths[0] != "POST /99999/buckets/42/admissions.json" {
		t.Errorf("requests = %v, want the POST alone", paths)
	}
}

// A missing project, or one whose policy doesn't admit the person, is 404.
func TestProjectsService_JoinNotFound(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusNotFound)
		_, _ = w.Write([]byte(`{"error":"Not found"}`))
	})

	err := svc.Join(context.Background(), 999)
	var bcErr *Error
	if !errors.As(err, &bcErr) {
		t.Fatalf("error is not *basecamp.Error: %T (%v)", err, err)
	}
	if bcErr.HTTPStatus != 404 || bcErr.Code != CodeNotFound {
		t.Errorf("error = %d %q, want 404 %q", bcErr.HTTPStatus, bcErr.Code, CodeNotFound)
	}
}

// Join is not idempotent-marked, so a 503 is not retried: a replay after a
// lost 201 would answer the 302.
func TestProjectsService_JoinNotRetried(t *testing.T) {
	calls := 0
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		calls++
		w.WriteHeader(http.StatusServiceUnavailable)
	})

	if err := svc.Join(context.Background(), 42); err == nil {
		t.Fatal("Join should have returned an error on 503")
	}
	if calls != 1 {
		t.Errorf("requests = %d, want 1", calls)
	}
}

// An inaccessible project answers 404; archived/trashed ones still 204.
func TestProjectsService_RecordVisitNotFound(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusNotFound)
		_, _ = w.Write([]byte(`{"error":"Not found"}`))
	})

	err := svc.RecordVisit(context.Background(), 999)
	if err == nil {
		t.Fatal("RecordVisit should have returned an error on 404")
	}

	var bcErr *Error
	if !errors.As(err, &bcErr) {
		t.Fatalf("error is not *basecamp.Error: %T", err)
	}
	if bcErr.HTTPStatus != 404 {
		t.Errorf("http status = %d, want 404", bcErr.HTTPStatus)
	}
}

// The admin pro pack can limit archiving to admins and the project's creator,
// which bc3 answers with `head :forbidden`.
func TestProjectsService_ArchiveForbidden(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		_, _ = w.Write([]byte(`{"error":"Access denied"}`))
	})

	err := svc.Archive(context.Background(), 42)
	if err == nil {
		t.Fatal("Archive should have returned an error on 403")
	}

	var bcErr *Error
	if !errors.As(err, &bcErr) {
		t.Fatalf("error is not *basecamp.Error: %T", err)
	}
	if bcErr.Code != CodeForbidden {
		t.Errorf("code = %q, want %q", bcErr.Code, CodeForbidden)
	}
	if bcErr.HTTPStatus != 403 {
		t.Errorf("http status = %d, want 403", bcErr.HTTPStatus)
	}
}

// The only behavioural evidence for ProjectLimitError. A 507 is an account limit,
// so it maps to limit_exceeded and is NOT retryable — no backoff frees a project
// slot (SPEC.md §6, step 11, which is ordered ahead of the 5xx catch-all).
func TestProjectsService_UnarchiveAtProjectLimit(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusInsufficientStorage)
		_, _ = w.Write([]byte(`{"error":"The project limit for this account has been reached."}`))
	})

	err := svc.Unarchive(context.Background(), 42)
	if err == nil {
		t.Fatal("Unarchive should have returned an error on 507")
	}

	var bcErr *Error
	if !errors.As(err, &bcErr) {
		t.Fatalf("error is not *basecamp.Error: %T", err)
	}
	if bcErr.Code != CodeLimitExceeded {
		t.Errorf("code = %q, want %q", bcErr.Code, CodeLimitExceeded)
	}
	if bcErr.HTTPStatus != 507 {
		t.Errorf("http status = %d, want 507", bcErr.HTTPStatus)
	}
	if bcErr.Retryable {
		t.Error("a project limit must not be retryable")
	}
}

// The low-level grouped client surface (generated.Client.Projects()) is emitted
// from an explicit per-operation switch in go/templates/client.tmpl, NOT from the
// operation list — so adding an operation to the spec does not add it here.
// ArchiveProject and UnarchiveProject shipped without their template cases for
// exactly that reason (caught in review on #679), leaving ProjectsService
// asymmetric with RecordingsService, which has both.
//
// The omission itself is now gated repo-wide by
// scripts/check-grouped-client-coverage, which requires every operation in
// openapi.json to be accounted for in go/grouped-client-inventory.yml as either
// grouped or deliberately not grouped. That is the check that would have caught
// #679, and it covers all 15 grouped services rather than these three methods.
//
// These method-value references are kept anyway, because they prove a different
// thing at no cost: that the method is actually CALLABLE with the shape the
// caller expects. The gate reads the template and the generated file as text; a
// method that generates but does not compile against its own signature is
// something only the compiler can say.
var (
	_ = (*generated.ProjectsService).Archive
	_ = (*generated.ProjectsService).Unarchive
	_ = (*generated.ProjectsService).Trash
)

func TestProjectFromGenerated_TimesheetEnabled(t *testing.T) {
	enabled := true
	p := projectFromGenerated(generated.Project{Id: 1, Status: "active", Name: "Timesheet", TimesheetEnabled: &enabled})
	if !p.TimesheetEnabled {
		t.Error("expected TimesheetEnabled to carry through from the generated project")
	}
}

// checkProjectFields checks the second project of list.json and recent.json
// against the first: a null color, and all_access the other way round.
func checkProjectFields(t *testing.T, projects []Project) {
	t.Helper()
	if len(projects) != 2 {
		t.Fatalf("expected 2 projects, got %d", len(projects))
	}
	colored, uncolored := projects[0], projects[1]
	checkColoredProject(t, colored)
	if uncolored.Color != nil {
		t.Errorf("Color = %q, want nil for a null color", *uncolored.Color)
	}
	if uncolored.AllAccess == nil || !*uncolored.AllAccess {
		t.Errorf("AllAccess = %v, want true", uncolored.AllAccess)
	}
}

func checkColoredProject(t *testing.T, p Project) {
	t.Helper()
	if p.Color == nil || *p.Color != "blue" {
		t.Errorf("Color = %v, want blue", p.Color)
	}
	if p.AllAccess == nil || *p.AllAccess {
		t.Errorf("AllAccess = %v, want false", p.AllAccess)
	}
	if p.People == nil {
		t.Fatal("People is nil")
	}
	if p.People.Team.Count != 3 || len(p.People.Team.Sample) != 3 {
		t.Fatalf("People.Team = %+v, want 3 people", p.People.Team)
	}
	want := ProjectTeamPerson{
		ID:        1049715938,
		Name:      "Annie Bryan",
		AvatarURL: "https://3.basecampapi.com/195539477/people/BAhpBOJkkT4=--732a71fbd28ec10d9bf4466abd3588a8bea40bdb/avatar",
	}
	if p.People.Team.Sample[0] != want {
		t.Errorf("Sample[0] = %+v, want %+v", p.People.Team.Sample[0], want)
	}
}

func TestProjectsService_ColorPeopleAndAllAccess(t *testing.T) {
	list := loadFixture(t, "list.json")
	home := []byte(`{"projects": ` + string(list) + `, "stacks": [], "ordered_root_bucket_ids": [2085958499, 2085958500]}`)
	serve := func(body []byte) *ProjectsService {
		return testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write(body)
		})
	}
	ctx := context.Background()

	t.Run("Home", func(t *testing.T) {
		result, err := serve(home).Home(ctx)
		if err != nil {
			t.Fatal(err)
		}
		checkProjectFields(t, result.Projects)
	})
	t.Run("List", func(t *testing.T) {
		result, err := serve(list).List(ctx, nil)
		if err != nil {
			t.Fatal(err)
		}
		checkProjectFields(t, result.Projects)
	})
	t.Run("Get", func(t *testing.T) {
		project, err := serve(loadFixture(t, "get.json")).Get(ctx, 2085958499)
		if err != nil {
			t.Fatal(err)
		}
		checkColoredProject(t, *project)
	})
	t.Run("absent", func(t *testing.T) {
		p := projectFromGenerated(generated.Project{Id: 1, Name: "BC4"})
		if p.Color != nil || p.People != nil || p.AllAccess != nil {
			t.Errorf("Color=%v People=%v AllAccess=%v, want all nil", p.Color, p.People, p.AllAccess)
		}
	})
}

func TestProjectsService_GetWallpaper(t *testing.T) {
	fixture := loadFixture(t, "get.json")
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(fixture)
	})

	project, err := svc.Get(context.Background(), 2085958499)
	if err != nil {
		t.Fatalf("Get returned error: %v", err)
	}
	want := ProjectWallpaper{
		URL:  "https://3.basecampapi.com/195539477/projects/2085958499/wallpaper?v=1669139787",
		Mode: "tile",
	}
	if project.Wallpaper == nil || *project.Wallpaper != want {
		t.Errorf("Wallpaper = %+v, want %+v", project.Wallpaper, want)
	}
}

func TestProjectsService_UpdateWallpaperMode(t *testing.T) {
	fixture := loadFixture(t, "get.json")
	var receivedBody map[string]any
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(fixture)
	})

	_, err := svc.Update(context.Background(), 12345, &UpdateProjectRequest{
		Name:          "My Project",
		WallpaperMode: "fill",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if receivedBody["wallpaper_mode"] != "fill" {
		t.Errorf("wallpaper_mode = %v, want fill", receivedBody["wallpaper_mode"])
	}
}

func TestProjectsService_UpdateWallpaper(t *testing.T) {
	tests := []struct {
		name      string
		opts      *UpdateProjectWallpaperOptions
		wantQuery string
	}{
		{name: "with mode", opts: &UpdateProjectWallpaperOptions{Mode: "tile"}, wantQuery: "mode=tile"},
		{name: "empty mode", opts: &UpdateProjectWallpaperOptions{}, wantQuery: ""},
		{name: "nil options", opts: nil, wantQuery: ""},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
				if r.Method != "PUT" || r.URL.Path != "/99999/projects/42/wallpaper.json" {
					t.Errorf("request = %s %s, want PUT /99999/projects/42/wallpaper.json", r.Method, r.URL.Path)
				}
				if r.URL.RawQuery != tc.wantQuery {
					t.Errorf("query = %q, want %q", r.URL.RawQuery, tc.wantQuery)
				}
				mediaType, params, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
				if err != nil || mediaType != "multipart/form-data" {
					t.Fatalf("Content-Type = %q, want multipart/form-data", r.Header.Get("Content-Type"))
				}
				part, err := multipart.NewReader(r.Body, params["boundary"]).NextPart()
				if err != nil {
					t.Fatalf("failed to read multipart part: %v", err)
				}
				if part.FormName() != "wallpaper" || part.FileName() != "beach.webp" {
					t.Errorf("part = %q/%q, want wallpaper/beach.webp", part.FormName(), part.FileName())
				}
				if got := part.Header.Get("Content-Type"); got != "image/webp" {
					t.Errorf("part Content-Type = %q, want image/webp", got)
				}
				if body, _ := io.ReadAll(part); string(body) != "fake-webp-data" {
					t.Errorf("part body = %q, want fake-webp-data", body)
				}
				w.WriteHeader(http.StatusNoContent)
			})

			err := svc.UpdateWallpaper(context.Background(), 42, strings.NewReader("fake-webp-data"), "beach.webp", "image/webp", tc.opts)
			if err != nil {
				t.Fatalf("UpdateWallpaper returned error: %v", err)
			}
		})
	}
}

func TestProjectsService_UpdateWallpaperValidationErrors(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Fatal("server should not be called")
	})

	ctx := context.Background()
	if err := svc.UpdateWallpaper(ctx, 42, nil, "a.png", "image/png", nil); err == nil {
		t.Error("expected error for nil wallpaper")
	}
	if err := svc.UpdateWallpaper(ctx, 42, strings.NewReader("data"), "", "image/png", nil); err == nil {
		t.Error("expected error for empty filename")
	}
	if err := svc.UpdateWallpaper(ctx, 42, strings.NewReader("data"), "a.png", "", nil); err == nil {
		t.Error("expected error for empty content type")
	}
}

// bc3 applies the shared model's image validations and refuses non-images with 422.
func TestProjectsService_UpdateWallpaperRefused(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnprocessableEntity)
		_, _ = w.Write([]byte(`{"error":"Wallpaper is not an allowed image type"}`))
	})

	err := svc.UpdateWallpaper(context.Background(), 42, strings.NewReader("not an image"), "a.txt", "text/plain", nil)
	var bcErr *Error
	if !errors.As(err, &bcErr) {
		t.Fatalf("error is not *basecamp.Error: %T (%v)", err, err)
	}
	if bcErr.HTTPStatus != 422 || bcErr.Code != CodeValidation {
		t.Errorf("error = %d/%q, want 422/%q", bcErr.HTTPStatus, bcErr.Code, CodeValidation)
	}
}

func TestProjectsService_RemoveWallpaper(t *testing.T) {
	var gotMethod, gotPath string
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		w.WriteHeader(http.StatusNoContent)
	})

	if err := svc.RemoveWallpaper(context.Background(), 42); err != nil {
		t.Fatalf("RemoveWallpaper returned error: %v", err)
	}
	if gotMethod != "DELETE" || gotPath != "/99999/projects/42/wallpaper.json" {
		t.Errorf("request = %s %s, want DELETE /99999/projects/42/wallpaper.json", gotMethod, gotPath)
	}
}

func TestProjectsService_RemoveWallpaperForbidden(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		_, _ = w.Write([]byte(`{"error":"Access denied"}`))
	})

	err := svc.RemoveWallpaper(context.Background(), 42)
	var bcErr *Error
	if !errors.As(err, &bcErr) {
		t.Fatalf("error is not *basecamp.Error: %T (%v)", err, err)
	}
	if bcErr.HTTPStatus != 403 || bcErr.Code != CodeForbidden {
		t.Errorf("error = %d/%q, want 403/%q", bcErr.HTTPStatus, bcErr.Code, CodeForbidden)
	}
}

func TestProjectsService_UpdateLogoValidationErrors(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Fatal("server should not be called")
	})

	ctx := context.Background()
	if err := svc.UpdateLogo(ctx, 42, nil, "a.png", "image/png"); err == nil {
		t.Error("expected error for nil logo")
	}
	if err := svc.UpdateLogo(ctx, 42, strings.NewReader("data"), "", "image/png"); err == nil {
		t.Error("expected error for empty filename")
	}
	if err := svc.UpdateLogo(ctx, 42, strings.NewReader("data"), "a.png", ""); err == nil {
		t.Error("expected error for empty content type")
	}
}

// bc3 applies the shared model's image validations and refuses non-images with 422.
func TestProjectsService_UpdateLogoRefused(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnprocessableEntity)
		_, _ = w.Write([]byte(`{"error":"Logo is not an allowed image type"}`))
	})

	err := svc.UpdateLogo(context.Background(), 42, strings.NewReader("not an image"), "a.txt", "text/plain")
	var bcErr *Error
	if !errors.As(err, &bcErr) {
		t.Fatalf("error is not *basecamp.Error: %T (%v)", err, err)
	}
	if bcErr.HTTPStatus != 422 || bcErr.Code != CodeValidation {
		t.Errorf("error = %d/%q, want 422/%q", bcErr.HTTPStatus, bcErr.Code, CodeValidation)
	}
}

func TestProjectsService_RemoveLogo(t *testing.T) {
	var gotMethod, gotPath string
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		w.WriteHeader(http.StatusNoContent)
	})

	if err := svc.RemoveLogo(context.Background(), 42); err != nil {
		t.Fatalf("RemoveLogo returned error: %v", err)
	}
	if gotMethod != "DELETE" || gotPath != "/99999/projects/42/logo.json" {
		t.Errorf("request = %s %s, want DELETE /99999/projects/42/logo.json", gotMethod, gotPath)
	}
}

func TestProjectsService_RemoveLogoForbidden(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		_, _ = w.Write([]byte(`{"error":"Access denied"}`))
	})

	err := svc.RemoveLogo(context.Background(), 42)
	var bcErr *Error
	if !errors.As(err, &bcErr) {
		t.Fatalf("error is not *basecamp.Error: %T (%v)", err, err)
	}
	if bcErr.HTTPStatus != 403 || bcErr.Code != CodeForbidden {
		t.Errorf("error = %d/%q, want 403/%q", bcErr.HTTPStatus, bcErr.Code, CodeForbidden)
	}
}

// TestProjectsService_CreateProjectFields verifies every optional create field
// bc3's ProjectOperations#create_project_params permits reaches the wire, and
// that a request leaving them unset sends none of them.
func TestProjectsService_CreateProjectFields(t *testing.T) {
	fixture := loadFixture(t, "get.json")
	var receivedBody map[string]any
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		_, _ = w.Write(fixture)
	})

	on := true
	_, err := svc.Create(context.Background(), &CreateProjectRequest{
		Name:             "Launch",
		Color:            "aqua",
		Purpose:          "team",
		Admissions:       "employee",
		TimesheetEnabled: &on,
		WallpaperMode:    "tile",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	want := map[string]any{
		"name": "Launch", "color": "aqua", "purpose": "team", "admissions": "employee",
		"timesheet_enabled": true, "wallpaper_mode": "tile",
	}
	for key, value := range want {
		if receivedBody[key] != value {
			t.Errorf("%s = %v, want %v", key, receivedBody[key], value)
		}
	}

	_, err = svc.Create(context.Background(), &CreateProjectRequest{Name: "Launch"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	for _, key := range []string{"description", "color", "purpose", "admissions", "timesheet_enabled", "wallpaper_mode"} {
		if _, present := receivedBody[key]; present {
			t.Errorf("expected %q omitted when unset, got %v", key, receivedBody[key])
		}
	}
}

// TestProjectsService_UpdateColorPurposeTimesheet verifies the update fields
// bc3 permits beyond name, description, admissions, schedule and wallpaper
// mode: nil omits color and timesheet_enabled, a pointer to "" clears the
// color, and a pointer to false turns the timesheet off.
func TestProjectsService_UpdateColorPurposeTimesheet(t *testing.T) {
	fixture := loadFixture(t, "get.json")
	var receivedBody map[string]any
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(fixture)
	})

	color, off := "purple", false
	_, err := svc.Update(context.Background(), 12345, &UpdateProjectRequest{
		Name: "My Project", Color: &color, Purpose: "company_hq", TimesheetEnabled: &off,
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if receivedBody["color"] != "purple" {
		t.Errorf("color = %v, want purple", receivedBody["color"])
	}
	if receivedBody["purpose"] != "company_hq" {
		t.Errorf("purpose = %v, want company_hq", receivedBody["purpose"])
	}
	if value, present := receivedBody["timesheet_enabled"]; !present || value != false {
		t.Errorf("timesheet_enabled = %v (present %v), want false sent", value, present)
	}

	cleared := ""
	_, err = svc.Update(context.Background(), 12345, &UpdateProjectRequest{Name: "My Project", Color: &cleared})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if value, present := receivedBody["color"]; !present || value != "" {
		t.Errorf("color = %v (present %v), want \"\" sent to clear it", value, present)
	}

	_, err = svc.Update(context.Background(), 12345, &UpdateProjectRequest{Name: "My Project"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	for _, key := range []string{"color", "purpose", "timesheet_enabled"} {
		if _, present := receivedBody[key]; present {
			t.Errorf("expected %q omitted when unset, got %v", key, receivedBody[key])
		}
	}
}

// projectDirectoryEntryJSON is an uncolored directory entry: color is null.
func projectDirectoryEntryJSON(id int64, name string) string {
	idStr := strconv.FormatInt(id, 10)
	return `{"id":` + idStr + `,"status":"active","name":"` + name + `",` +
		`"app_url":"https://3.basecamp.com/99999/projects/` + idStr + `",` +
		`"bookmark_url":"https://3.basecampapi.com/99999/my/bookmarks/BAh7.json",` +
		`"star_url":"https://3.basecampapi.com/99999/buckets/` + idStr + `/stars.json",` +
		`"bookmarked":false,"color":null,"can_join":true}`
}

// A directory entry's StarLink() is the link StarByLink takes: the star the
// entry names is the request that follows.
func TestProjectsService_Directory_StarLinkDrivesStarByLink(t *testing.T) {
	var starPath string
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodPost {
			starPath = r.URL.Path
			w.WriteHeader(http.StatusNoContent)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`[{"id":2085958499,"status":"active","name":"Launch",` +
			`"app_url":"https://3.basecamp.com/99999/projects/2085958499",` +
			`"bookmark_url":"http://` + r.Host + `/99999/my/bookmarks/BAh7.json",` +
			`"star_url":"http://` + r.Host + `/99999/buckets/2085958499/stars.json",` +
			`"bookmarked":false,"color":null,"can_join":false}]`))
	})

	result, err := svc.Directory(context.Background(), nil)
	if err != nil {
		t.Fatalf("Directory returned error: %v", err)
	}
	if err := svc.StarByLink(context.Background(), result.Projects[0].StarLink()); err != nil {
		t.Fatalf("StarByLink(entry.StarLink()) returned error: %v", err)
	}
	if starPath != "/99999/buckets/2085958499/stars.json" {
		t.Errorf("StarByLink posted to %q, want /99999/buckets/2085958499/stars.json", starPath)
	}
}

func TestProjectsService_Directory(t *testing.T) {
	var requests []*url.URL
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		requests = append(requests, r.URL)
		w.Header().Set("Content-Type", "application/json")
		if r.URL.Query().Get("page") == "" {
			w.Header().Set("X-Total-Count", "3")
			w.Header().Set("Link", `<http://`+r.Host+`/99999/projects/directory.json?name_filter=Launch&page=2>; rel="next"`)
			_, _ = w.Write([]byte(`[` +
				`{"id":2085958499,"status":"active","name":"Launch","app_url":"https://3.basecamp.com/99999/projects/2085958499",` +
				`"bookmark_url":"https://3.basecampapi.com/99999/my/bookmarks/BAh7.json","star_url":"https://3.basecampapi.com/99999/buckets/2085958499/stars.json",` +
				`"bookmarked":true,"color":"#3b8fd8","can_join":false,"description":"Ship it","purpose":"topic","clients_enabled":true,"client_name":"Honcho Design"},` +
				projectDirectoryEntryJSON(2085958500, "Launch party") + `]`))
			return
		}
		_, _ = w.Write([]byte(`[` + projectDirectoryEntryJSON(2085958501, "Launch retro") + `]`))
	})

	result, err := svc.Directory(context.Background(), &ProjectDirectoryOptions{NameFilter: "Launch", ShowArchivedAndTrashed: true})
	if err != nil {
		t.Fatalf("Directory returned error: %v", err)
	}
	if len(requests) != 2 {
		t.Fatalf("expected 2 requests (2 pages), got %d", len(requests))
	}
	first := requests[0]
	if first.Path != "/99999/projects/directory.json" {
		t.Errorf("path = %s, want /99999/projects/directory.json", first.Path)
	}
	if got := first.Query().Get("name_filter"); got != "Launch" {
		t.Errorf("name_filter = %q, want Launch", got)
	}
	if got := first.Query().Get("show_archived_and_trashed"); got != "true" {
		t.Errorf("show_archived_and_trashed = %q, want true", got)
	}
	if len(result.Projects) != 3 || result.Meta.TotalCount != 3 {
		t.Fatalf("expected 3 entries and TotalCount 3, got %d and %d", len(result.Projects), result.Meta.TotalCount)
	}
	launch := result.Projects[0]
	if launch.ID != 2085958499 || launch.Status != "active" || !launch.Bookmarked || launch.CanJoin {
		t.Errorf("unexpected first entry: %+v", launch)
	}
	if launch.Color == nil || *launch.Color != "#3b8fd8" {
		t.Errorf("color = %v, want #3b8fd8", launch.Color)
	}
	if launch.ClientName != "Honcho Design" {
		t.Errorf("client_name = %q, want Honcho Design", launch.ClientName)
	}
	if result.Projects[1].Color != nil {
		t.Errorf("a null color should decode to nil, got %q", *result.Projects[1].Color)
	}
	if !result.Projects[1].CanJoin || result.Projects[1].Description != "" {
		t.Errorf("unexpected second entry: %+v", result.Projects[1])
	}
	if result.Projects[2].ID != 2085958501 {
		t.Errorf("third entry ID = %d, want 2085958501 from page 2", result.Projects[2].ID)
	}
}

// With no options nothing but the page is sent: an empty NameFilter and a
// false ShowArchivedAndTrashed are omitted.
func TestProjectsService_Directory_SinglePageSendsOnlyThePage(t *testing.T) {
	var rawQuery string
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		rawQuery = r.URL.RawQuery
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Link", `<http://`+r.Host+`/99999/projects/directory.json?page=3>; rel="next"`)
		_, _ = w.Write([]byte(`[` + projectDirectoryEntryJSON(2085958500, "Launch party") + `]`))
	})

	result, err := svc.Directory(context.Background(), &ProjectDirectoryOptions{Page: 2})
	if err != nil {
		t.Fatalf("Directory returned error: %v", err)
	}
	if rawQuery != "page=2" {
		t.Errorf("query = %q, want page=2", rawQuery)
	}
	if len(result.Projects) != 1 {
		t.Errorf("expected only the page asked for, got %d entries", len(result.Projects))
	}
}

// View "inactive" reaches the wire beside the other filters, and an empty
// View is not sent (the SinglePage test above pins that).
func TestProjectsService_Directory_SendsInactiveView(t *testing.T) {
	var query url.Values
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		query = r.URL.Query()
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`[` + projectDirectoryEntryJSON(2085958500, "Launch party") + `]`))
	})

	_, err := svc.Directory(context.Background(), &ProjectDirectoryOptions{View: ProjectDirectoryViewInactive, ShowArchivedAndTrashed: true})
	if err != nil {
		t.Fatalf("Directory returned error: %v", err)
	}
	if got := query.Get("view"); got != "inactive" {
		t.Errorf("view = %q, want inactive", got)
	}
	if got := query.Get("show_archived_and_trashed"); got != "true" {
		t.Errorf("show_archived_and_trashed = %q, want true", got)
	}
}

func TestProjectsService_Directory_Error(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		_, _ = w.Write([]byte(`{"error":"Forbidden"}`))
	})

	result, err := svc.Directory(context.Background(), nil)
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeForbidden {
		t.Errorf("expected %s, got: %v", CodeForbidden, err)
	}
	if result != nil {
		t.Errorf("expected no result with the error, got %+v", result)
	}
}

func TestProjectsService_Home(t *testing.T) {
	var gotMethod, gotPath string
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{
  "projects": [
    {"id": 2085958499, "status": "active", "created_at": "2026-01-05T09:00:00.000Z", "updated_at": "2026-12-01T09:00:00.000Z",
     "name": "Launch", "description": "Ship it", "purpose": "topic", "clients_enabled": false, "bookmarked": true,
     "url": "https://3.basecampapi.com/99999/projects/2085958499.json", "app_url": "https://3.basecamp.com/99999/projects/2085958499",
     "dock": []}
  ],
  "stacks": [
    {"id": 2085958700, "name": "Marketing", "type": "Stack", "created_at": "2026-02-01T09:00:00.000Z", "updated_at": "2026-11-01T09:00:00.000Z",
     "bucket_ids": [2085958499], "color": null, "image_url": null, "url": "https://3.basecampapi.com/99999/stacks/2085958700.json",
     "gauges_url": "https://3.basecampapi.com/99999/reports/gauges.json?bucket_ids%5B%5D=2085958499",
     "gauges_app_url": "https://3.basecamp.com/99999/reports/gauges?bucket_ids%5B%5D=2085958499",
     "bookmarked": true},
    {"id": 2085958701, "name": "Archive", "type": "Stack", "created_at": "2026-02-01T09:00:00.000Z", "updated_at": "2026-11-01T09:00:00.000Z",
     "bucket_ids": [], "color": "#e5a03c", "image_url": null, "url": "https://3.basecampapi.com/99999/stacks/2085958701.json",
     "gauges_url": null, "gauges_app_url": null,
     "bookmarked": false}
  ],
  "ordered_root_bucket_ids": [2085958700, 2085958499, 2085958701]
}`))
	})

	home, err := svc.Home(context.Background())
	if err != nil {
		t.Fatalf("Home returned error: %v", err)
	}
	if gotMethod != "GET" || gotPath != "/99999/home.json" {
		t.Errorf("request = %s %s, want GET /99999/home.json", gotMethod, gotPath)
	}
	if len(home.Projects) != 1 || home.Projects[0].ID != 2085958499 || !home.Projects[0].Bookmarked {
		t.Errorf("unexpected projects: %+v", home.Projects)
	}
	if len(home.Stacks) != 2 {
		t.Fatalf("expected 2 stacks, got %d", len(home.Stacks))
	}
	// Both present, one each way: false is sent, not absent.
	if b0, b1 := home.Stacks[0].Bookmarked, home.Stacks[1].Bookmarked; b0 == nil || !*b0 || b1 == nil || *b1 {
		t.Errorf("stacks bookmarked = [%v, %v], want [true, false] carried through folderFromGenerated", b0, b1)
	}
	if home.Stacks[0].Name != "Marketing" || home.Stacks[0].Type != "Stack" {
		t.Errorf("unexpected first stack: %+v", home.Stacks[0])
	}
	// gauges_url is the API's gauges list, gauges_app_url the web page; both
	// null on a folder with nothing gauged.
	if g := home.Stacks[0]; g.GaugesURL == nil || *g.GaugesURL != "https://3.basecampapi.com/99999/reports/gauges.json?bucket_ids%5B%5D=2085958499" ||
		g.GaugesAppURL == nil || *g.GaugesAppURL != "https://3.basecamp.com/99999/reports/gauges?bucket_ids%5B%5D=2085958499" {
		t.Errorf("first stack gauges = %v / %v", g.GaugesURL, g.GaugesAppURL)
	}
	if g := home.Stacks[1]; g.GaugesURL != nil || g.GaugesAppURL != nil {
		t.Errorf("second stack gauges = %v / %v, want nil / nil", g.GaugesURL, g.GaugesAppURL)
	}
	want := []int64{2085958700, 2085958499, 2085958701}
	if len(home.OrderedRootBucketIDs) != len(want) {
		t.Fatalf("ordered_root_bucket_ids = %v, want %v", home.OrderedRootBucketIDs, want)
	}
	for i := range want {
		if home.OrderedRootBucketIDs[i] != want[i] {
			t.Errorf("ordered_root_bucket_ids = %v, want %v", home.OrderedRootBucketIDs, want)
			break
		}
	}
}

func TestProjectsService_Home_EmptyListsAreNonNil(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"projects": [], "stacks": [], "ordered_root_bucket_ids": []}`))
	})

	home, err := svc.Home(context.Background())
	if err != nil {
		t.Fatalf("Home returned error: %v", err)
	}
	if home.Projects == nil || home.Stacks == nil || home.OrderedRootBucketIDs == nil {
		t.Errorf("expected empty, non-nil lists, got %+v", home)
	}
}

func TestProjectsService_Home_Error(t *testing.T) {
	svc := testProjectsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusNotFound)
		_, _ = w.Write([]byte(`{"error":"Not found"}`))
	})

	home, err := svc.Home(context.Background())
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeNotFound {
		t.Errorf("expected %s, got: %v", CodeNotFound, err)
	}
	if home != nil {
		t.Errorf("expected no result with the error, got %+v", home)
	}
}
