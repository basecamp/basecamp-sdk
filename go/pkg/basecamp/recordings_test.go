package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
)

func recordingsFixturesDir() string {
	return filepath.Join("..", "..", "..", "spec", "fixtures", "recordings")
}

func loadRecordingsFixture(t *testing.T, name string) []byte {
	t.Helper()
	path := filepath.Join(recordingsFixturesDir(), name)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func TestRecording_UnmarshalList(t *testing.T) {
	data := loadRecordingsFixture(t, "list.json")

	var recordings []Recording
	if err := json.Unmarshal(data, &recordings); err != nil {
		t.Fatalf("failed to unmarshal list.json: %v", err)
	}

	if len(recordings) != 4 {
		t.Errorf("expected 4 recordings, got %d", len(recordings))
	}

	// bubble_up_url is optional on the generic Recording projection: only the
	// todolist partial passes bubbleupable, so the two Message recordings omit
	// it and the Todolist one carries it.
	for _, r := range recordings {
		if r.Type == "Todolist" {
			if r.BubbleUpURL == "" {
				t.Errorf("Todolist recording %d: expected BubbleUpURL to be set", r.ID)
			}
		} else if r.BubbleUpURL != "" {
			t.Errorf("%s recording %d: expected no BubbleUpURL, got %q", r.Type, r.ID, r.BubbleUpURL)
		}
	}

	// The subtask accounting is optional the same way: only the todo and card
	// partials pass subtaskable, so the Todo recording carries all three and
	// the rest carry none.
	for _, r := range recordings {
		if r.Type == "Todo" {
			if r.SubtasksCount == nil || r.SubtasksCompletedCount == nil || r.SubtasksURL == nil {
				t.Errorf("Todo recording %d: expected the three subtasks fields to be set", r.ID)
			}
		} else if r.SubtasksCount != nil || r.SubtasksCompletedCount != nil || r.SubtasksURL != nil {
			t.Errorf("%s recording %d: expected no subtasks fields", r.Type, r.ID)
		}
	}

	// Verify first recording
	r1 := recordings[0]
	if r1.ID != 1069479351 {
		t.Errorf("expected ID 1069479351, got %d", r1.ID)
	}
	if r1.Status != "active" {
		t.Errorf("expected status 'active', got %q", r1.Status)
	}
	if r1.VisibleToClients {
		t.Error("expected VisibleToClients to be false")
	}
	if r1.Type != "Message" {
		t.Errorf("expected type 'Message', got %q", r1.Type)
	}
	if r1.Title != "We won Leto!" {
		t.Errorf("expected title 'We won Leto!', got %q", r1.Title)
	}
	if !r1.InheritsStatus {
		t.Error("expected InheritsStatus to be true")
	}
	if r1.URL != "https://3.basecampapi.com/195539477/buckets/2085958499/messages/1069479351.json" {
		t.Errorf("unexpected URL: %q", r1.URL)
	}
	if r1.AppURL != "https://3.basecamp.com/195539477/buckets/2085958499/messages/1069479351" {
		t.Errorf("unexpected AppURL: %q", r1.AppURL)
	}

	// Verify parent
	if r1.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if r1.Parent.ID != 1069479338 {
		t.Errorf("expected Parent.ID 1069479338, got %d", r1.Parent.ID)
	}
	if r1.Parent.Title != "Message Board" {
		t.Errorf("expected Parent.Title 'Message Board', got %q", r1.Parent.Title)
	}
	if r1.Parent.Type != "Message::Board" {
		t.Errorf("expected Parent.Type 'Message::Board', got %q", r1.Parent.Type)
	}

	// Verify bucket
	if r1.Bucket == nil {
		t.Fatal("expected Bucket to be non-nil")
	}
	if r1.Bucket.ID != 2085958499 {
		t.Errorf("expected Bucket.ID 2085958499, got %d", r1.Bucket.ID)
	}
	if r1.Bucket.Name != "The Leto Laptop" {
		t.Errorf("expected Bucket.Name 'The Leto Laptop', got %q", r1.Bucket.Name)
	}
	if r1.Bucket.Type != "Project" {
		t.Errorf("expected Bucket.Type 'Project', got %q", r1.Bucket.Type)
	}

	// Verify creator
	if r1.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if r1.Creator.ID != 1049715914 {
		t.Errorf("expected Creator.ID 1049715914, got %d", r1.Creator.ID)
	}
	if r1.Creator.Name != "Victor Cooper" {
		t.Errorf("expected Creator.Name 'Victor Cooper', got %q", r1.Creator.Name)
	}

	// Verify second recording
	r2 := recordings[1]
	if r2.ID != 1069479400 {
		t.Errorf("expected ID 1069479400, got %d", r2.ID)
	}
	if !r2.VisibleToClients {
		t.Error("expected VisibleToClients to be true for second recording")
	}
	if r2.Creator == nil {
		t.Fatal("expected Creator to be non-nil for second recording")
	}
	if r2.Creator.Name != "Annie Bryan" {
		t.Errorf("expected Creator.Name 'Annie Bryan', got %q", r2.Creator.Name)
	}

	// End-to-end projection proof: each Message recording carries its
	// content_attachments companion array through the wire (a non-nil pointer).
	if r1.ContentAttachments == nil || r2.ContentAttachments == nil {
		t.Fatalf("expected both recordings to carry ContentAttachments, got %v and %v",
			r1.ContentAttachments, r2.ContentAttachments)
	}
	if len(*r1.ContentAttachments) == 0 || len(*r2.ContentAttachments) == 0 {
		t.Errorf("expected both recordings' ContentAttachments to be populated, got %d and %d",
			len(*r1.ContentAttachments), len(*r2.ContentAttachments))
	}
}

func TestRecording_UnmarshalGet(t *testing.T) {
	data := loadRecordingsFixture(t, "get.json")

	var recording Recording
	if err := json.Unmarshal(data, &recording); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	if recording.ID != 1069479351 {
		t.Errorf("expected ID 1069479351, got %d", recording.ID)
	}
	if recording.Status != "active" {
		t.Errorf("expected status 'active', got %q", recording.Status)
	}
	if recording.VisibleToClients {
		t.Error("expected VisibleToClients to be false")
	}
	if recording.Type != "Message" {
		t.Errorf("expected type 'Message', got %q", recording.Type)
	}
	if recording.Title != "We won Leto!" {
		t.Errorf("expected title 'We won Leto!', got %q", recording.Title)
	}

	// Verify timestamps are parsed
	if recording.CreatedAt.IsZero() {
		t.Error("expected CreatedAt to be non-zero")
	}
	if recording.UpdatedAt.IsZero() {
		t.Error("expected UpdatedAt to be non-zero")
	}

	// Verify creator with full details
	if recording.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if recording.Creator.ID != 1049715914 {
		t.Errorf("expected Creator.ID 1049715914, got %d", recording.Creator.ID)
	}
	if recording.Creator.EmailAddress != "victor@honchodesign.com" {
		t.Errorf("expected Creator.EmailAddress 'victor@honchodesign.com', got %q", recording.Creator.EmailAddress)
	}
	if recording.Creator.Title != "Chief Strategist" {
		t.Errorf("expected Creator.Title 'Chief Strategist', got %q", recording.Creator.Title)
	}
	if !recording.Creator.Admin {
		t.Error("expected Creator.Admin to be true")
	}
	if !recording.Creator.Owner {
		t.Error("expected Creator.Owner to be true")
	}

	// End-to-end projection proof: the generic recording projection carries the
	// recording's rich text companion array through the wire (a non-nil pointer).
	// This Message carries content_attachments (its content attribute) and no
	// description_attachments (a nil pointer, absent).
	if recording.ContentAttachments == nil {
		t.Fatal("expected non-nil ContentAttachments for the Message recording")
	}
	if len(*recording.ContentAttachments) == 0 {
		t.Fatal("expected non-empty ContentAttachments for the Message recording")
	}
	if recording.DescriptionAttachments != nil {
		t.Errorf("expected nil (absent) DescriptionAttachments, got %v", recording.DescriptionAttachments)
	}
	att := (*recording.ContentAttachments)[0]
	if att.ContentType != "image/png" || att.Width == nil || *att.Width != 1024 {
		t.Errorf("unexpected content attachment (float-spelled width should narrow to 1024): %+v", att)
	}
}

func TestRecording_UnmarshalClientVisibility(t *testing.T) {
	data := loadRecordingsFixture(t, "client_visibility.json")

	var recording Recording
	if err := json.Unmarshal(data, &recording); err != nil {
		t.Fatalf("failed to unmarshal client_visibility.json: %v", err)
	}

	if recording.ID != 1069479351 {
		t.Errorf("expected ID 1069479351, got %d", recording.ID)
	}
	if !recording.VisibleToClients {
		t.Error("expected VisibleToClients to be true after update")
	}
}

func TestSetClientVisibilityRequest_Marshal(t *testing.T) {
	req := SetClientVisibilityRequest{
		VisibleToClients: true,
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal SetClientVisibilityRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	visible, ok := data["visible_to_clients"].(bool)
	if !ok {
		t.Fatal("expected visible_to_clients to be a boolean")
	}
	if !visible {
		t.Error("expected visible_to_clients to be true")
	}

	// Test false case
	reqFalse := SetClientVisibilityRequest{
		VisibleToClients: false,
	}

	outFalse, err := json.Marshal(reqFalse)
	if err != nil {
		t.Fatalf("failed to marshal SetClientVisibilityRequest (false): %v", err)
	}

	var dataFalse map[string]any
	if err := json.Unmarshal(outFalse, &dataFalse); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	visibleFalse, ok := dataFalse["visible_to_clients"].(bool)
	if !ok {
		t.Fatal("expected visible_to_clients to be a boolean")
	}
	if visibleFalse {
		t.Error("expected visible_to_clients to be false")
	}
}

func TestRecordingsServiceSpotlight(t *testing.T) {
	fixture := loadRecordingsFixture(t, "get.json")
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost {
			t.Errorf("expected POST, got %s", r.Method)
		}
		if r.URL.Path != "/99999/recordings/456/spotlight.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		_, _ = w.Write(fixture)
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	recording, err := client.ForAccount("99999").Recordings().Spotlight(context.Background(), 456)
	if err != nil {
		t.Fatalf("Spotlight failed: %v", err)
	}
	if recording.ID != 1069479351 || recording.Type != "Message" {
		t.Fatalf("unexpected recording: %+v", recording)
	}
}

func TestRecordingsServiceSpotlightValidationError(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusUnprocessableEntity)
		_, _ = w.Write([]byte(`{"errors":["Recording cannot be spotlighted"]}`))
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	if _, err := client.ForAccount("99999").Recordings().Spotlight(context.Background(), 456); err == nil {
		t.Fatal("expected spotlight validation error")
	}
}

func TestRecordingsServiceUnspotlight(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodDelete {
			t.Errorf("expected DELETE, got %s", r.Method)
		}
		if r.URL.Path != "/99999/recordings/456/spotlight.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.WriteHeader(http.StatusNoContent)
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	if err := client.ForAccount("99999").Recordings().Unspotlight(context.Background(), 456); err != nil {
		t.Fatalf("Unspotlight failed: %v", err)
	}
}

func TestRecordingsServiceUnspotlightForbidden(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusForbidden)
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	if err := client.ForAccount("99999").Recordings().Unspotlight(context.Background(), 456); err == nil {
		t.Fatal("expected unspotlight permission error")
	}
}

func TestRecordingType_Constants(t *testing.T) {
	// Verify recording type constants are correct
	tests := []struct {
		typ      RecordingType
		expected string
	}{
		{RecordingTypeComment, "Comment"},
		{RecordingTypeDocument, "Document"},
		{RecordingTypeDoor, "Door"},
		{RecordingTypeKanbanCard, "Kanban::Card"},
		{RecordingTypeKanbanStep, "Kanban::Step"},
		{RecordingTypeMessage, "Message"},
		{RecordingTypeQuestionAnswer, "Question::Answer"},
		{RecordingTypeScheduleEntry, "Schedule::Entry"},
		{RecordingTypeTodo, "Todo"},
		{RecordingTypeTodolist, "Todolist"},
		{RecordingTypeUpload, "Upload"},
		{RecordingTypeVault, "Vault"},
	}

	for _, tc := range tests {
		if string(tc.typ) != tc.expected {
			t.Errorf("RecordingType %v: expected %q, got %q", tc.typ, tc.expected, string(tc.typ))
		}
	}
}

// TestRecording_UnmarshalDoor verifies that a type=Door recording (external
// link) decodes with the full door shape — the outside url, the service struct,
// the description, and the position. The fixture is driven through the real
// RecordingsService.List pipeline (generated decode -> recordingFromGenerated)
// so it fails if the generated Door fields or the converter assignments regress,
// not merely if the hand-written Recording type can decode the JSON.
func TestRecording_UnmarshalDoor(t *testing.T) {
	data := `[
		{
			"id": 1069480290,
			"status": "active",
			"visible_to_clients": false,
			"created_at": "2026-07-22T15:51:54.872Z",
			"updated_at": "2026-07-22T15:51:54.886Z",
			"title": "Design system",
			"inherits_status": true,
			"type": "Door",
			"url": "https://www.figma.com/file/abc123/Design-system",
			"app_url": "https://3.basecampapi.com/195539477/buckets/2085958504/dock/doors/1069480290",
			"position": 8,
			"bucket": {"id": 2085958504, "name": "The Leto Laptop", "type": "Project"},
			"creator": {"id": 1049715913, "name": "Victor Cooper"},
			"service": {
				"name": "Figma",
				"example_url": "https://www.figma.com/file/aGVsbG8gZmlnbWEgZmlsZQ",
				"code": "figma",
				"valid_patterns": ["(.*?\\.)?figma\\.com(\\/.*)?"],
				"supporting_text": "a file or project on Figma"
			},
			"description": "<div>Shared Figma workspace</div>"
		}
	]`

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/99999/projects/recordings.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		if got := r.URL.Query().Get("type"); got != "Door" {
			t.Errorf("expected type=Door query, got %q", got)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		_, _ = w.Write([]byte(data))
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	result, err := client.ForAccount("99999").Recordings().List(context.Background(), RecordingTypeDoor, nil)
	if err != nil {
		t.Fatalf("List(Door) failed: %v", err)
	}
	if len(result.Recordings) != 1 {
		t.Fatalf("expected 1 recording, got %d", len(result.Recordings))
	}
	d := result.Recordings[0]
	if d.Type != "Door" {
		t.Errorf("expected type Door, got %q", d.Type)
	}
	if d.URL != "https://www.figma.com/file/abc123/Design-system" {
		t.Errorf("expected external url, got %q", d.URL)
	}
	if d.Position != 8 {
		t.Errorf("expected position 8, got %d", d.Position)
	}
	if d.Description != "<div>Shared Figma workspace</div>" {
		t.Errorf("unexpected description: %q", d.Description)
	}
	if d.Service == nil {
		t.Fatal("expected service struct to be non-nil for a Door")
	}
	if d.Service.Name != "Figma" || d.Service.Code != "figma" {
		t.Errorf("unexpected service name/code: %q/%q", d.Service.Name, d.Service.Code)
	}
	if len(d.Service.ValidPatterns) != 1 || d.Service.ValidPatterns[0] == "" {
		t.Errorf("expected 1 valid_pattern, got %v", d.Service.ValidPatterns)
	}
	if d.Service.SupportingText != "a file or project on Figma" {
		t.Errorf("unexpected supporting_text: %q", d.Service.SupportingText)
	}
}

// TestRecording_ListNonDoorOmitsDoorFields verifies a non-door recording, driven
// through the real RecordingsService.List pipeline (generated decode ->
// recordingFromGenerated), leaves the door-specific fields empty. Routing it
// through List (rather than a direct unmarshal) exercises the same converter
// path production uses, so it would catch a regression that wrongly populated
// the door fields for a non-door type.
func TestRecording_ListNonDoorOmitsDoorFields(t *testing.T) {
	data := `[{"id": 1, "type": "Message", "title": "Hi", "url": "https://x/1.json"}]`
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if got := r.URL.Query().Get("type"); got != "Message" {
			t.Errorf("expected type=Message query, got %q", got)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		_, _ = w.Write([]byte(data))
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	result, err := client.ForAccount("99999").Recordings().List(context.Background(), RecordingTypeMessage, nil)
	if err != nil {
		t.Fatalf("List(Message) failed: %v", err)
	}
	if len(result.Recordings) != 1 {
		t.Fatalf("expected 1 recording, got %d", len(result.Recordings))
	}
	r := result.Recordings[0]
	if r.Service != nil {
		t.Errorf("expected nil service for non-door, got %+v", r.Service)
	}
	if r.Description != "" || r.Position != 0 {
		t.Errorf("expected empty door fields, got description=%q position=%d", r.Description, r.Position)
	}
}

func TestRecordingsListOptions_BuildsQueryParams(t *testing.T) {
	// This is a structural test to ensure the options fields exist
	opts := RecordingsListOptions{
		Bucket:    []int64{1, 2, 3},
		Status:    "archived",
		Sort:      "updated_at",
		Direction: "asc",
	}

	if len(opts.Bucket) != 3 {
		t.Errorf("expected 3 bucket IDs, got %d", len(opts.Bucket))
	}
	if opts.Status != "archived" {
		t.Errorf("expected status 'archived', got %q", opts.Status)
	}
	if opts.Sort != "updated_at" {
		t.Errorf("expected sort 'updated_at', got %q", opts.Sort)
	}
	if opts.Direction != "asc" {
		t.Errorf("expected direction 'asc', got %q", opts.Direction)
	}
}

func testRecordingsServiceClient(t *testing.T, handler http.HandlerFunc) *RecordingsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	return NewClient(cfg, &StaticTokenProvider{Token: "test-token"}).ForAccount("99999").Recordings()
}

func TestRecordingsServiceMoveToVault(t *testing.T) {
	tests := []struct {
		name string
		opts *MoveToVaultOptions
		want string
	}{
		{"without a position", nil, `{"parent_id":789}`},
		{"with a zero position", &MoveToVaultOptions{}, `{"parent_id":789}`},
		{"with a position", &MoveToVaultOptions{Position: 3}, `{"parent_id":789,"position":3}`},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			var body string
			svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, r *http.Request) {
				if r.Method != http.MethodPost {
					t.Errorf("expected POST, got %s", r.Method)
				}
				if r.URL.Path != "/99999/recordings/456/filing.json" {
					t.Errorf("unexpected path: %s", r.URL.Path)
				}
				raw, _ := io.ReadAll(r.Body)
				body = string(raw)
				w.WriteHeader(http.StatusNoContent)
			})

			if err := svc.MoveToVault(context.Background(), 456, 789, tt.opts); err != nil {
				t.Fatalf("MoveToVault failed: %v", err)
			}
			if body != tt.want {
				t.Errorf("body = %s, want %s", body, tt.want)
			}
		})
	}
}

func TestRecordingsServiceMoveToVaultRejectsNegativePosition(t *testing.T) {
	svc := testRecordingsServiceClient(t, func(http.ResponseWriter, *http.Request) {
		t.Error("a negative position must not reach the wire")
	})

	err := svc.MoveToVault(context.Background(), 456, 789, &MoveToVaultOptions{Position: -1})
	if apiErr, ok := errors.AsType[*Error](err); !ok || apiErr.Code != CodeUsage {
		t.Fatalf("expected usage error, got: %v", err)
	}
}

func TestRecordingsServiceMoveToVaultErrors(t *testing.T) {
	tests := []struct {
		name    string
		status  int
		body    string
		code    string
		message string
	}{
		{"vault into its own vault", http.StatusUnprocessableEntity, `{"error":"Parent must not be self or descendant"}`, CodeValidation, "Parent must not be self or descendant"},
		{"inactive destination", http.StatusUnprocessableEntity, "", CodeValidation, ""},
		{"moves restricted", http.StatusForbidden, "", CodeForbidden, ""},
		{"destination in another project", http.StatusNotFound, "", CodeNotFound, ""},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, _ *http.Request) {
				if tt.body != "" {
					w.Header().Set("Content-Type", "application/json")
				}
				w.WriteHeader(tt.status)
				_, _ = w.Write([]byte(tt.body))
			})

			err := svc.MoveToVault(context.Background(), 456, 789, nil)
			apiErr, ok := errors.AsType[*Error](err)
			if !ok {
				t.Fatalf("expected *Error, got: %v", err)
			}
			if apiErr.Code != tt.code || apiErr.HTTPStatus != tt.status {
				t.Errorf("got code %q status %d, want %q %d", apiErr.Code, apiErr.HTTPStatus, tt.code, tt.status)
			}
			if tt.message != "" && apiErr.Message != tt.message {
				t.Errorf("message = %q, want %q", apiErr.Message, tt.message)
			}
		})
	}
}

func TestRecordingsServiceMove(t *testing.T) {
	var body map[string]any
	svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.URL.Path != "/99999/recordings/456/moves.json" {
			t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
		}
		if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
			t.Fatalf("decode body: %v", err)
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Location", "https://3.basecampapi.com/195539477/filings/4.json")
		w.WriteHeader(http.StatusCreated)
		w.Write(loadRecordingsFixture(t, "filing_pending.json"))
	})

	filing, err := svc.Move(context.Background(), 456, &MoveRecordingRequest{FilingDestinationID: 789})
	if err != nil {
		t.Fatalf("Move failed: %v", err)
	}
	if len(body) != 1 || body["filing_destination_id"] != float64(789) {
		t.Errorf("body = %v, want only filing_destination_id 789", body)
	}
	want := Filing{
		ID: 4, Status: FilingStatusPending, Type: FilingMove, SourceRecordingID: 1069479351,
		URL: "https://3.basecampapi.com/195539477/filings/4.json",
	}
	if *filing != want {
		t.Errorf("filing = %+v, want %+v", *filing, want)
	}
}

func TestRecordingsServiceCopy(t *testing.T) {
	var body map[string]any
	svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.URL.Path != "/99999/recordings/456/copies.json" {
			t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
		}
		if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
			t.Fatalf("decode body: %v", err)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusCreated)
		w.Write([]byte(`{"id":5,"status":"pending","type":"Copy","source_recording_id":456,"url":"https://3.basecampapi.com/195539477/filings/5.json"}`))
	})

	filing, err := svc.Copy(context.Background(), 456, &CopyRecordingRequest{DestinationProjectID: 2085958505, IncludeComments: true})
	if err != nil {
		t.Fatalf("Copy failed: %v", err)
	}
	if len(body) != 2 || body["destination_project_id"] != float64(2085958505) || body["include_comments"] != true {
		t.Errorf("body = %v, want destination_project_id and include_comments", body)
	}
	if filing.ID != 5 || filing.Type != FilingCopy || filing.Status != FilingStatusPending || filing.DestinationRecording != nil {
		t.Errorf("unexpected filing: %+v", filing)
	}
}

func TestRecordingsServiceCopyIsNotRetried(t *testing.T) {
	for _, status := range []int{http.StatusInternalServerError, http.StatusServiceUnavailable} {
		t.Run(http.StatusText(status), func(t *testing.T) {
			attempts := 0
			// Counted: the copy alone. A 500 on an origin not known to
			// honour Idempotency-Key also sends one GetMyProfile probe
			// (SPEC §13), which is not a resend.
			svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, r *http.Request) {
				if r.Method == http.MethodPost {
					attempts++
				}
				w.WriteHeader(status)
			})

			_, err := svc.Copy(context.Background(), 456, &CopyRecordingRequest{FilingDestinationID: 789})
			if apiErr, ok := errors.AsType[*Error](err); !ok || apiErr.HTTPStatus != status {
				t.Fatalf("expected a %d error, got: %v", status, err)
			}
			if attempts != 1 {
				t.Errorf("a copy must be sent once, got %d attempts", attempts)
			}
		})
	}
}

func TestRecordingsServiceMoveAndCopyRequireADestination(t *testing.T) {
	svc := testRecordingsServiceClient(t, func(http.ResponseWriter, *http.Request) {
		t.Error("a request without a destination must not reach the wire")
	})

	for name, call := range map[string]func() error{
		"move nil": func() error { _, err := svc.Move(context.Background(), 456, nil); return err },
		"move empty": func() error {
			_, err := svc.Move(context.Background(), 456, &MoveRecordingRequest{ParentID: 9})
			return err
		},
		"copy nil": func() error { _, err := svc.Copy(context.Background(), 456, nil); return err },
		"copy empty": func() error {
			_, err := svc.Copy(context.Background(), 456, &CopyRecordingRequest{IncludeComments: true})
			return err
		},
	} {
		err := call()
		if apiErr, ok := errors.AsType[*Error](err); !ok || apiErr.Code != CodeUsage {
			t.Errorf("%s: expected usage error, got: %v", name, err)
		}
	}
}

func TestRecordingsServiceMoveErrors(t *testing.T) {
	tests := []struct {
		name   string
		status int
		body   string
		code   string
	}{
		{"already being moved", http.StatusUnprocessableEntity, `{"status":422,"error":"Unprocessable Entity"}`, CodeValidation},
		{"only moves with its parent", http.StatusForbidden, "", CodeForbidden},
		{"unreachable destination", http.StatusNotFound, `{"status":404,"error":"Not Found"}`, CodeNotFound},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, _ *http.Request) {
				if tt.body != "" {
					w.Header().Set("Content-Type", "application/json")
				}
				w.WriteHeader(tt.status)
				w.Write([]byte(tt.body))
			})

			_, err := svc.Move(context.Background(), 456, &MoveRecordingRequest{FilingDestinationID: 789})
			apiErr, ok := errors.AsType[*Error](err)
			if !ok || apiErr.Code != tt.code || apiErr.HTTPStatus != tt.status {
				t.Fatalf("expected %s %d, got: %v", tt.code, tt.status, err)
			}
		})
	}
}

func TestRecordingsServiceGetFiling(t *testing.T) {
	svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet || r.URL.Path != "/99999/filings/4.json" {
			t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadRecordingsFixture(t, "filing_completed.json"))
	})

	filing, err := svc.GetFiling(context.Background(), 4)
	if err != nil {
		t.Fatalf("GetFiling failed: %v", err)
	}
	if filing.Status != FilingStatusCompleted || filing.Type != FilingMove {
		t.Errorf("unexpected filing: %+v", filing)
	}
	want := FilingDestinationRecording{
		ID:     1069480270,
		Type:   "Message",
		URL:    "https://3.basecampapi.com/195539477/buckets/2085958505/messages/1069480270.json",
		AppURL: "https://3.basecamp.com/195539477/buckets/2085958505/messages/1069480270",
	}
	if filing.DestinationRecording == nil || *filing.DestinationRecording != want {
		t.Errorf("destination = %+v, want %+v", filing.DestinationRecording, want)
	}
}

func TestRecordingsServiceGetFilingNotFound(t *testing.T) {
	svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusNotFound)
		w.Write([]byte(`{"status":404,"error":"Not Found"}`))
	})

	_, err := svc.GetFiling(context.Background(), 4)
	if apiErr, ok := errors.AsType[*Error](err); !ok || apiErr.Code != CodeNotFound {
		t.Fatalf("expected not_found, got: %v", err)
	}
}

func TestRecordingsServiceGet(t *testing.T) {
	tests := []struct {
		fixture    string
		id         int64
		wantType   RecordingType
		wantParent *Parent
	}{
		{"get.json", 1069479351, "Message", &Parent{
			ID:     1069479338,
			Title:  "Message Board",
			Type:   "Message::Board",
			URL:    "https://3.basecampapi.com/195539477/buckets/2085958499/message_boards/1069479338.json",
			AppURL: "https://3.basecamp.com/195539477/buckets/2085958499/message_boards/1069479338",
		}},
		{"get_tool.json", 1069479338, "Message::Board", nil},
	}
	for _, tt := range tests {
		t.Run(tt.fixture, func(t *testing.T) {
			svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, r *http.Request) {
				if r.Method != http.MethodGet || r.URL.Path != "/99999/recordings/456.json" {
					t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
				}
				w.Header().Set("Content-Type", "application/json")
				w.Write(loadRecordingsFixture(t, tt.fixture))
			})

			recording, err := svc.Get(context.Background(), 456)
			if err != nil {
				t.Fatalf("Get failed: %v", err)
			}
			if recording.ID != tt.id || recording.Type != tt.wantType {
				t.Errorf("got recording %d %q, want %d %q", recording.ID, recording.Type, tt.id, tt.wantType)
			}
			if (recording.Parent == nil) != (tt.wantParent == nil) || (tt.wantParent != nil && *recording.Parent != *tt.wantParent) {
				t.Errorf("parent = %+v, want %+v", recording.Parent, tt.wantParent)
			}
			want := Bucket{ID: 2085958499, Name: "The Leto Laptop", Type: "Project"}
			if recording.Bucket == nil || *recording.Bucket != want {
				t.Errorf("bucket = %+v, want %+v", recording.Bucket, want)
			}
		})
	}
}

func TestRecordingsServiceGetNotFound(t *testing.T) {
	svc := testRecordingsServiceClient(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusNotFound)
	})

	_, err := svc.Get(context.Background(), 456)
	if apiErr, ok := errors.AsType[*Error](err); !ok || apiErr.Code != CodeNotFound {
		t.Fatalf("expected not_found, got: %v", err)
	}
}
