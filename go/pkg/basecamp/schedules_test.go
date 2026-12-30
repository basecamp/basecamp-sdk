package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"reflect"
	"slices"
	"strconv"
	"strings"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

func schedulesFixturesDir() string {
	return filepath.Join("..", "..", "..", "spec", "fixtures", "schedules")
}

func loadSchedulesFixture(t *testing.T, name string) []byte {
	t.Helper()
	path := filepath.Join(schedulesFixturesDir(), name)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func TestSchedule_UnmarshalGet(t *testing.T) {
	data := loadSchedulesFixture(t, "get.json")

	var schedule Schedule
	if err := json.Unmarshal(data, &schedule); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	if schedule.ID != 1069479342 {
		t.Errorf("expected ID 1069479342, got %d", schedule.ID)
	}
	if schedule.Status != "active" {
		t.Errorf("expected status 'active', got %q", schedule.Status)
	}
	if schedule.Type != "Schedule" {
		t.Errorf("expected type 'Schedule', got %q", schedule.Type)
	}
	if schedule.Title != "Schedule" {
		t.Errorf("expected title 'Schedule', got %q", schedule.Title)
	}
	if schedule.URL != "https://3.basecampapi.com/195539477/buckets/2085958499/schedules/1069479342.json" {
		t.Errorf("unexpected URL: %q", schedule.URL)
	}
	if schedule.AppURL != "https://3.basecamp.com/195539477/buckets/2085958499/schedules/1069479342" {
		t.Errorf("unexpected AppURL: %q", schedule.AppURL)
	}
	if schedule.Position != 2 {
		t.Errorf("expected position 2, got %d", schedule.Position)
	}
	if !schedule.IncludeDueAssignments {
		t.Error("expected IncludeDueAssignments to be true")
	}
	if schedule.EntriesCount != 5 {
		t.Errorf("expected entries_count 5, got %d", schedule.EntriesCount)
	}
	if schedule.EntriesURL != "https://3.basecampapi.com/195539477/buckets/2085958499/schedules/1069479342/entries.json" {
		t.Errorf("unexpected EntriesURL: %q", schedule.EntriesURL)
	}

	// Verify timestamps are parsed
	if schedule.CreatedAt.IsZero() {
		t.Error("expected CreatedAt to be non-zero")
	}
	if schedule.UpdatedAt.IsZero() {
		t.Error("expected UpdatedAt to be non-zero")
	}

	// Verify bucket
	if schedule.Bucket == nil {
		t.Fatal("expected Bucket to be non-nil")
	}
	if schedule.Bucket.ID != 2085958499 {
		t.Errorf("expected Bucket.ID 2085958499, got %d", schedule.Bucket.ID)
	}
	if schedule.Bucket.Name != "The Leto Laptop" {
		t.Errorf("expected Bucket.Name 'The Leto Laptop', got %q", schedule.Bucket.Name)
	}
	if schedule.Bucket.Type != "Project" {
		t.Errorf("expected Bucket.Type 'Project', got %q", schedule.Bucket.Type)
	}

	// Verify creator
	if schedule.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if schedule.Creator.ID != 1049715914 {
		t.Errorf("expected Creator.ID 1049715914, got %d", schedule.Creator.ID)
	}
	if schedule.Creator.Name != "Victor Cooper" {
		t.Errorf("expected Creator.Name 'Victor Cooper', got %q", schedule.Creator.Name)
	}
}

func TestScheduleEntry_UnmarshalList(t *testing.T) {
	data := loadSchedulesFixture(t, "entries_list.json")

	var entries []ScheduleEntry
	if err := json.Unmarshal(data, &entries); err != nil {
		t.Fatalf("failed to unmarshal entries_list.json: %v", err)
	}

	if len(entries) != 2 {
		t.Errorf("expected 2 entries, got %d", len(entries))
	}

	// Verify first entry
	e1 := entries[0]
	if e1.ID != 1069479400 {
		t.Errorf("expected ID 1069479400, got %d", e1.ID)
	}
	if e1.Status != "active" {
		t.Errorf("expected status 'active', got %q", e1.Status)
	}
	if e1.Type != "Schedule::Entry" {
		t.Errorf("expected type 'Schedule::Entry', got %q", e1.Type)
	}
	if e1.Title != "Project Kickoff Meeting" {
		t.Errorf("expected title 'Project Kickoff Meeting', got %q", e1.Title)
	}
	if e1.Summary != "Project Kickoff Meeting" {
		t.Errorf("expected summary 'Project Kickoff Meeting', got %q", e1.Summary)
	}
	if e1.AllDay {
		t.Error("expected AllDay to be false for first entry")
	}
	if e1.Description != "<div>Discuss project goals and timeline.</div>" {
		t.Errorf("unexpected description: %q", e1.Description)
	}
	if e1.CommentsCount != 2 {
		t.Errorf("expected CommentsCount 2, got %d", e1.CommentsCount)
	}

	// Verify timestamps
	if e1.StartsAt.IsZero() {
		t.Error("expected StartsAt to be non-zero")
	}
	if e1.EndsAt.IsZero() {
		t.Error("expected EndsAt to be non-zero")
	}

	// Verify parent (schedule)
	if e1.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if e1.Parent.ID != 1069479342 {
		t.Errorf("expected Parent.ID 1069479342, got %d", e1.Parent.ID)
	}
	if e1.Parent.Title != "Schedule" {
		t.Errorf("expected Parent.Title 'Schedule', got %q", e1.Parent.Title)
	}
	if e1.Parent.Type != "Schedule" {
		t.Errorf("expected Parent.Type 'Schedule', got %q", e1.Parent.Type)
	}

	// Verify bucket
	if e1.Bucket == nil {
		t.Fatal("expected Bucket to be non-nil")
	}
	if e1.Bucket.ID != 2085958499 {
		t.Errorf("expected Bucket.ID 2085958499, got %d", e1.Bucket.ID)
	}

	// Verify creator
	if e1.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if e1.Creator.Name != "Victor Cooper" {
		t.Errorf("expected Creator.Name 'Victor Cooper', got %q", e1.Creator.Name)
	}

	// Verify participants
	if len(e1.Participants) != 2 {
		t.Errorf("expected 2 participants, got %d", len(e1.Participants))
	}
	if e1.Participants[0].Name != "Victor Cooper" {
		t.Errorf("expected first participant 'Victor Cooper', got %q", e1.Participants[0].Name)
	}
	if e1.Participants[1].Name != "Annie Bryan" {
		t.Errorf("expected second participant 'Annie Bryan', got %q", e1.Participants[1].Name)
	}

	// Verify second entry (all-day event with date-only starts_at/ends_at)
	e2 := entries[1]
	if e2.ID != 1069479410 {
		t.Errorf("expected ID 1069479410, got %d", e2.ID)
	}
	if e2.Title != "Design Review" {
		t.Errorf("expected title 'Design Review', got %q", e2.Title)
	}
	if !e2.AllDay {
		t.Error("expected AllDay to be true for second entry")
	}
	if !e2.VisibleToClients {
		t.Error("expected VisibleToClients to be true for second entry")
	}
	if len(e2.Participants) != 0 {
		t.Errorf("expected 0 participants for second entry, got %d", len(e2.Participants))
	}
	if e2.Creator.Name != "Annie Bryan" {
		t.Errorf("expected Creator.Name 'Annie Bryan', got %q", e2.Creator.Name)
	}
	// Verify date-only strings parse correctly (fixture uses "2022-11-15")
	if e2.StartsAt.IsZero() {
		t.Error("expected StartsAt to be non-zero for all-day entry")
	}
	if e2.StartsAt.Year() != 2022 || e2.StartsAt.Month() != 11 || e2.StartsAt.Day() != 15 {
		t.Errorf("expected StartsAt 2022-11-15, got %v", e2.StartsAt)
	}
	if e2.EndsAt.IsZero() {
		t.Error("expected EndsAt to be non-zero for all-day entry")
	}
	if e2.EndsAt.Year() != 2022 || e2.EndsAt.Month() != 11 || e2.EndsAt.Day() != 15 {
		t.Errorf("expected EndsAt 2022-11-15, got %v", e2.EndsAt)
	}
}

func TestScheduleEntry_UnmarshalGet(t *testing.T) {
	data := loadSchedulesFixture(t, "entry_get.json")

	var entry ScheduleEntry
	if err := json.Unmarshal(data, &entry); err != nil {
		t.Fatalf("failed to unmarshal entry_get.json: %v", err)
	}

	if entry.ID != 1069479400 {
		t.Errorf("expected ID 1069479400, got %d", entry.ID)
	}
	if entry.Status != "active" {
		t.Errorf("expected status 'active', got %q", entry.Status)
	}
	if entry.Type != "Schedule::Entry" {
		t.Errorf("expected type 'Schedule::Entry', got %q", entry.Type)
	}
	if entry.Title != "Project Kickoff Meeting" {
		t.Errorf("expected title 'Project Kickoff Meeting', got %q", entry.Title)
	}
	if entry.Summary != "Project Kickoff Meeting" {
		t.Errorf("expected summary 'Project Kickoff Meeting', got %q", entry.Summary)
	}
	if entry.AllDay {
		t.Error("expected AllDay to be false")
	}
	if entry.Description != "<div>Discuss project goals and timeline.</div>" {
		t.Errorf("unexpected description: %q", entry.Description)
	}
	if entry.CommentsCount != 2 {
		t.Errorf("expected CommentsCount 2, got %d", entry.CommentsCount)
	}
	if entry.URL != "https://3.basecampapi.com/195539477/buckets/2085958499/schedule_entries/1069479400.json" {
		t.Errorf("unexpected URL: %q", entry.URL)
	}
	if entry.AppURL != "https://3.basecamp.com/195539477/buckets/2085958499/schedule_entries/1069479400" {
		t.Errorf("unexpected AppURL: %q", entry.AppURL)
	}
	if entry.SubscriptionURL != "https://3.basecampapi.com/195539477/buckets/2085958499/recordings/1069479400/subscription.json" {
		t.Errorf("unexpected SubscriptionURL: %q", entry.SubscriptionURL)
	}
	if entry.CommentsURL != "https://3.basecampapi.com/195539477/buckets/2085958499/recordings/1069479400/comments.json" {
		t.Errorf("unexpected CommentsURL: %q", entry.CommentsURL)
	}

	// Verify timestamps
	if entry.CreatedAt.IsZero() {
		t.Error("expected CreatedAt to be non-zero")
	}
	if entry.UpdatedAt.IsZero() {
		t.Error("expected UpdatedAt to be non-zero")
	}
	if entry.StartsAt.IsZero() {
		t.Error("expected StartsAt to be non-zero")
	}
	if entry.EndsAt.IsZero() {
		t.Error("expected EndsAt to be non-zero")
	}

	// Verify participants
	if len(entry.Participants) != 2 {
		t.Errorf("expected 2 participants, got %d", len(entry.Participants))
	}
}

func TestCreateScheduleEntryRequest_Marshal(t *testing.T) {
	req := CreateScheduleEntryRequest{
		Summary:        "Team Meeting",
		StartsAt:       "2022-11-10T14:00:00.000Z",
		EndsAt:         "2022-11-10T15:00:00.000Z",
		Description:    "<div>Weekly sync</div>",
		ParticipantIDs: []int64{1049715914, 1049715915},
		Notify:         true,
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateScheduleEntryRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["summary"] != "Team Meeting" {
		t.Errorf("unexpected summary: %v", data["summary"])
	}
	if data["starts_at"] != "2022-11-10T14:00:00.000Z" {
		t.Errorf("unexpected starts_at: %v", data["starts_at"])
	}
	if data["ends_at"] != "2022-11-10T15:00:00.000Z" {
		t.Errorf("unexpected ends_at: %v", data["ends_at"])
	}
	if data["description"] != "<div>Weekly sync</div>" {
		t.Errorf("unexpected description: %v", data["description"])
	}
	if data["notify"] != true {
		t.Errorf("unexpected notify: %v", data["notify"])
	}

	// Check participant_ids
	pids, ok := data["participant_ids"].([]any)
	if !ok {
		t.Fatalf("expected participant_ids to be array, got %T", data["participant_ids"])
	}
	if len(pids) != 2 {
		t.Errorf("expected 2 participant_ids, got %d", len(pids))
	}

	// Round-trip test
	var roundtrip CreateScheduleEntryRequest
	if err := json.Unmarshal(out, &roundtrip); err != nil {
		t.Fatalf("failed to unmarshal round-trip: %v", err)
	}

	if roundtrip.Summary != req.Summary {
		t.Errorf("expected summary %q, got %q", req.Summary, roundtrip.Summary)
	}
	if roundtrip.StartsAt != req.StartsAt {
		t.Errorf("expected starts_at %q, got %q", req.StartsAt, roundtrip.StartsAt)
	}
	if roundtrip.EndsAt != req.EndsAt {
		t.Errorf("expected ends_at %q, got %q", req.EndsAt, roundtrip.EndsAt)
	}
}

// TestCreateScheduleEntryRequest_Subscriptions tests that Subscriptions
// field serializes correctly with specific person IDs.
func TestCreateScheduleEntryRequest_Subscriptions(t *testing.T) {
	req := CreateScheduleEntryRequest{
		Summary:       "Quiet Event",
		StartsAt:      "2022-11-10T14:00:00.000Z",
		EndsAt:        "2022-11-10T15:00:00.000Z",
		Subscriptions: &[]int64{111, 222},
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateScheduleEntryRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	subs, ok := data["subscriptions"]
	if !ok {
		t.Fatal("expected subscriptions to be present")
	}
	arr, ok := subs.([]any)
	if !ok {
		t.Fatalf("expected subscriptions to be an array, got %T", subs)
	}
	if len(arr) != 2 {
		t.Fatalf("expected 2 subscriptions, got %d", len(arr))
	}
	if int64(arr[0].(float64)) != 111 || int64(arr[1].(float64)) != 222 {
		t.Errorf("expected subscriptions [111, 222], got %v", arr)
	}
}

func TestCreateScheduleEntryRequest_SubscriptionsEmpty(t *testing.T) {
	req := CreateScheduleEntryRequest{
		Summary:       "Silent Event",
		StartsAt:      "2022-11-10T14:00:00.000Z",
		EndsAt:        "2022-11-10T15:00:00.000Z",
		Subscriptions: &[]int64{},
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal: %v", err)
	}

	subs, ok := data["subscriptions"]
	if !ok {
		t.Fatal("expected subscriptions to be present for empty slice")
	}
	arr, ok := subs.([]any)
	if !ok {
		t.Fatalf("expected subscriptions to be an array, got %T", subs)
	}
	if len(arr) != 0 {
		t.Fatalf("expected empty subscriptions array, got %d items", len(arr))
	}
}

func TestCreateScheduleEntryRequest_SubscriptionsNil(t *testing.T) {
	req := CreateScheduleEntryRequest{
		Summary:  "Default Event",
		StartsAt: "2022-11-10T14:00:00.000Z",
		EndsAt:   "2022-11-10T15:00:00.000Z",
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal: %v", err)
	}

	if _, ok := data["subscriptions"]; ok {
		t.Error("expected subscriptions to be omitted when nil")
	}
}

func TestCreateScheduleEntryRequest_MarshalMinimal(t *testing.T) {
	// Test with only required fields
	req := CreateScheduleEntryRequest{
		Summary:  "Quick Meeting",
		StartsAt: "2022-11-10T14:00:00.000Z",
		EndsAt:   "2022-11-10T15:00:00.000Z",
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateScheduleEntryRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["summary"] != "Quick Meeting" {
		t.Errorf("unexpected summary: %v", data["summary"])
	}
	if data["starts_at"] != "2022-11-10T14:00:00.000Z" {
		t.Errorf("unexpected starts_at: %v", data["starts_at"])
	}
	if data["ends_at"] != "2022-11-10T15:00:00.000Z" {
		t.Errorf("unexpected ends_at: %v", data["ends_at"])
	}
	// Optional fields with omitempty should not be present
	if _, ok := data["description"]; ok {
		t.Error("expected description to be omitted")
	}
	if _, ok := data["participant_ids"]; ok {
		t.Error("expected participant_ids to be omitted")
	}
}

// TestScheduleEntryWriteRequests_WritableSetMatchesTheOperation pins the
// writable set of the schedule-entry write surface — exactly the nine members
// ReplaceScheduleEntryInput declares — across both request shapes, so a caller
// can move between UpdateEntry and ReplaceEntry without
// rewriting the call site.
//
// It also pins that every member is a POINTER. That is not style: three of the
// nine are addressed BY their zero value (participant_ids [] removes everyone,
// url "" drops the join link, highlighted false stops highlighting) and two more
// have zero values that are legitimate writes (description "" clears it, all_day
// false converts an all-day entry into a timed one). A zero-value guard — the
// shape UpdateDocumentRequest and UpdateTodolistRequest use — would make all
// five unreachable, and would silently hand each carve-out clear back to BC3's
// preserve-on-omission.
func TestScheduleEntryWriteRequests_WritableSetMatchesTheOperation(t *testing.T) {
	want := []string{"all_day", "description", "ends_at", "highlighted", "notify", "participant_ids", "starts_at", "summary", "url"}

	for _, tc := range []struct {
		name  string
		value any
	}{
		{"UpdateScheduleEntryRequest", UpdateScheduleEntryRequest{}},
		{"ReplaceScheduleEntryRequest", ReplaceScheduleEntryRequest{}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			typ := reflect.TypeOf(tc.value)
			got := make([]string, 0, typ.NumField())
			for i := 0; i < typ.NumField(); i++ {
				field := typ.Field(i)
				name, _, _ := strings.Cut(field.Tag.Get("json"), ",")
				got = append(got, name)
				if field.Type.Kind() != reflect.Pointer {
					t.Errorf("%s.%s is %s, but every member must be presence-bearing: nil is \"not addressed\" and the zero value is a legal write",
						tc.name, field.Name, field.Type)
				}
			}
			slices.Sort(got)
			if !slices.Equal(got, want) {
				t.Errorf("writable set is %v, want %v", got, want)
			}
		})
	}
}

// TestScheduleEntryFields_HasNoPlainMembers pins the shape: every field is
// behind a setter, so setting — not value — is what puts it on the wire. A
// plain exported member could not express that, because "left alone" and
// "assigned the same value" would be the same struct.
func TestScheduleEntryFields_HasNoPlainMembers(t *testing.T) {
	typ := reflect.TypeOf(ScheduleEntryFields{})
	exported := make([]string, 0, typ.NumField())
	for i := 0; i < typ.NumField(); i++ {
		if typ.Field(i).IsExported() {
			exported = append(exported, typ.Field(i).Name)
		}
	}
	slices.Sort(exported)
	if len(exported) != 0 {
		t.Errorf("exported ScheduleEntryFields members are %v, want none", exported)
	}
}

func TestUpdateScheduleSettingsRequest_Marshal(t *testing.T) {
	// Test with include_due_assignments set to true
	req := UpdateScheduleSettingsRequest{
		IncludeDueAssignments: true,
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal UpdateScheduleSettingsRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["include_due_assignments"] != true {
		t.Errorf("expected include_due_assignments to be true, got %v", data["include_due_assignments"])
	}

	// Round-trip test
	var roundtrip UpdateScheduleSettingsRequest
	if err := json.Unmarshal(out, &roundtrip); err != nil {
		t.Fatalf("failed to unmarshal round-trip: %v", err)
	}

	if roundtrip.IncludeDueAssignments != req.IncludeDueAssignments {
		t.Errorf("expected IncludeDueAssignments %v, got %v", req.IncludeDueAssignments, roundtrip.IncludeDueAssignments)
	}

	// Test with include_due_assignments set to false
	reqFalse := UpdateScheduleSettingsRequest{
		IncludeDueAssignments: false,
	}

	outFalse, err := json.Marshal(reqFalse)
	if err != nil {
		t.Fatalf("failed to marshal UpdateScheduleSettingsRequest with false: %v", err)
	}

	var dataFalse map[string]any
	if err := json.Unmarshal(outFalse, &dataFalse); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	// The field should still be present even when false (no omitempty)
	if dataFalse["include_due_assignments"] != false {
		t.Errorf("expected include_due_assignments to be false, got %v", dataFalse["include_due_assignments"])
	}
}

// testSchedulesServer creates an httptest.Server and a SchedulesService wired to it.
func testSchedulesServer(t *testing.T, handler http.HandlerFunc) *SchedulesService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.Schedules()
}

// The schedule-entry write surface: UpdateEntry (one PUT of the fields set),
// EditEntry (read, callback, PUT of the full state), and ReplaceEntry (every
// field, unset ones as clears).
//
// Basecamp keeps every field a PUT /schedule_entries/{id} body leaves out
// (bc3#15113), and "", [] or false clears one. Nothing but the request body
// tells a keep from a clear — both are 200s — so these tests pin which bytes
// reach the wire.

// The fixture's writable state, which EditEntry carries back out untouched
// unless the callback changes it.
const (
	fixtureEntrySummary     = "Project Kickoff Meeting"
	fixtureEntryStartsAt    = "2022-11-01T10:00:00.000Z"
	fixtureEntryEndsAt      = "2022-11-01T11:00:00.000Z"
	fixtureEntryDescription = "<div>Discuss project goals and timeline.</div>"
	// The entry's own Basecamp API URL — emitted under "url", which is NOT the
	// join link. Echoing it into the request's url member would store the API
	// URL as the join link, so no PUT in this file may ever carry it.
	fixtureEntryAPIURL  = "https://3.basecampapi.com/195539477/buckets/2085958499/schedule_entries/1069479400.json"
	fixtureEntryJoinURL = "https://meet.example.com/team"
)

// patchScheduleEntryFixture returns the fixture JSON with the given fields
// replaced. A nil value deletes the key, which is how the read-side guards get
// an ABSENT field rather than a null one.
func patchScheduleEntryFixture(t *testing.T, base []byte, patch map[string]any) []byte {
	t.Helper()
	var m map[string]any
	if err := json.Unmarshal(base, &m); err != nil {
		t.Fatalf("failed to unmarshal fixture: %v", err)
	}
	for k, v := range patch {
		if v == nil {
			delete(m, k)
			continue
		}
		m[k] = v
	}
	b, err := json.Marshal(m)
	if err != nil {
		t.Fatalf("failed to marshal patched fixture: %v", err)
	}
	return b
}

// scheduleEntryReadBack is the GET body the composites read: the spec fixture
// plus a populated join link and highlight. The fixture predates bc3#12502 and
// carries neither, and both must be present for the carve-out tests to mean
// anything — a composite that echoes the read-back needs something to echo.
func scheduleEntryReadBack(t *testing.T) []byte {
	t.Helper()
	return patchScheduleEntryFixture(t, loadSchedulesFixture(t, "entry_get.json"), map[string]any{
		"join_url":    fixtureEntryJoinURL,
		"highlighted": true,
	})
}

// capturedScheduleRequest records one request seen by testSchedulesCaptureServer.
type capturedScheduleRequest struct {
	method string
	path   string
	body   map[string]any
}

// testSchedulesCaptureServer serves getBody for GETs and putBody for PUTs while
// recording every request's method, path, and (for PUTs) decoded body. The
// hooks, when non-nil, are installed on the client.
func testSchedulesCaptureServer(t *testing.T, getBody, putBody []byte, hooks Hooks) (*SchedulesService, *[]capturedScheduleRequest) {
	t.Helper()
	reqs := &[]capturedScheduleRequest{}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		cr := capturedScheduleRequest{method: r.Method, path: r.URL.Path}
		if r.Method == http.MethodPut {
			cr.body = decodeRequestBody(t, r)
		}
		*reqs = append(*reqs, cr)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		if r.Method == http.MethodGet {
			w.Write(getBody)
		} else {
			w.Write(putBody)
		}
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	var opts []ClientOption
	if hooks != nil {
		opts = append(opts, WithHooks(hooks))
	}
	client := NewClient(cfg, token, opts...)
	return client.ForAccount("99999").Schedules(), reqs
}

// lastPUT returns the body of the final PUT, failing if there was none.
func lastPUT(t *testing.T, reqs *[]capturedScheduleRequest) map[string]any {
	t.Helper()
	for i := len(*reqs) - 1; i >= 0; i-- {
		if (*reqs)[i].method == http.MethodPut {
			return (*reqs)[i].body
		}
	}
	t.Fatalf("expected a PUT, got %+v", *reqs)
	return nil
}

// assertNoPUT is the ordering assertion the read-side guards live or die by: a
// guard that fires after the PUT has already lost the field.
func assertNoPUT(t *testing.T, reqs *[]capturedScheduleRequest) {
	t.Helper()
	for _, r := range *reqs {
		if r.method == http.MethodPut {
			t.Fatalf("expected no PUT before the guard fired, got %+v", r)
		}
	}
}

// idsOf reads a decoded participant_ids array. decodeRequestBody uses
// json.Number, so the elements are not float64.
func idsOf(t *testing.T, value any) []int64 {
	t.Helper()
	arr, ok := value.([]any)
	if !ok {
		t.Fatalf("expected participant_ids to be an array, got %T (%v)", value, value)
	}
	ids := make([]int64, 0, len(arr))
	for _, item := range arr {
		n, ok := item.(json.Number)
		if !ok {
			t.Fatalf("expected a JSON number in participant_ids, got %T (%v)", item, item)
		}
		i, err := n.Int64()
		if err != nil {
			t.Fatalf("participant id %v is not an integer: %v", n, err)
		}
		ids = append(ids, i)
	}
	return ids
}

func strPtr(s string) *string     { return &s }
func boolPtr(b bool) *bool        { return &b }
func idsPtr(ids []int64) *[]int64 { return &ids }

// assertReadThenEntryPUT asserts UpdateEntry's two requests: the GET it reads
// to refuse a recurring entry, then one PUT to the entry whose body is exactly
// want (compared as canonical JSON). Nothing from the read reaches the body.
func assertReadThenEntryPUT(t *testing.T, reqs []capturedScheduleRequest, want string) {
	t.Helper()
	const path = "/99999/schedule_entries/1069479400.json"
	if len(reqs) != 2 {
		t.Fatalf("expected two requests (the GET, then the PUT), got %d: %+v", len(reqs), reqs)
	}
	if reqs[0].method != http.MethodGet || reqs[0].path != path {
		t.Fatalf("expected GET %s first, got %s %s", path, reqs[0].method, reqs[0].path)
	}
	if reqs[1].method != http.MethodPut || reqs[1].path != path {
		t.Fatalf("expected PUT %s second, got %s %s", path, reqs[1].method, reqs[1].path)
	}
	got, _ := json.Marshal(reqs[1].body)
	var wantValue any
	if err := json.Unmarshal([]byte(want), &wantValue); err != nil {
		t.Fatalf("bad want %s: %v", want, err)
	}
	expected, _ := json.Marshal(wantValue)
	if string(got) != string(expected) {
		t.Errorf("expected PUT body %s, got %s", expected, got)
	}
}

// A summary-only update reads the entry, then sends the summary alone. Basecamp
// keeps the times, description, all_day, participants, join link and highlight.
func TestSchedulesService_UpdateEntrySendsOnlyTheSummary(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	entry, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{
		Summary: strPtr("Kickoff, moved"),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if entry.ID != 1069479400 {
		t.Errorf("expected ID 1069479400, got %d", entry.ID)
	}
	assertReadThenEntryPUT(t, *reqs, `{"summary":"Kickoff, moved"}`)
}

func TestSchedulesService_UpdateEntrySendsEveryFieldSet(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	_, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{
		Summary:        strPtr("S"),
		StartsAt:       strPtr("2026-06-01T10:00:00Z"),
		EndsAt:         strPtr("2026-06-01T11:00:00Z"),
		Description:    strPtr("<div>d</div>"),
		AllDay:         boolPtr(true),
		ParticipantIDs: idsPtr([]int64{1, 2}),
		Notify:         boolPtr(true),
		URL:            strPtr("https://call.example"),
		Highlighted:    boolPtr(true),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	assertReadThenEntryPUT(t, *reqs, `{"all_day":true,"description":"<div>d</div>","ends_at":"2026-06-01T11:00:00Z","highlighted":true,"notify":true,"participant_ids":[1,2],"starts_at":"2026-06-01T10:00:00Z","summary":"S","url":"https://call.example"}`)
}

// notify is a send directive: sent only when true.
func TestSchedulesService_UpdateEntryNotifyOnlyWhenTrue(t *testing.T) {
	for _, tc := range []struct {
		notify *bool
		want   string
	}{
		{nil, `{"summary":"S"}`},
		{boolPtr(false), `{"summary":"S"}`},
		{boolPtr(true), `{"notify":true,"summary":"S"}`},
	} {
		get := scheduleEntryReadBack(t)
		svc, reqs := testSchedulesCaptureServer(t, get, get, nil)
		if _, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{
			Summary: strPtr("S"),
			Notify:  tc.notify,
		}); err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		assertReadThenEntryPUT(t, *reqs, tc.want)
	}
}

// starts_at and ends_at can't be cleared, so a set-but-empty one is refused
// before any request.
func TestSchedulesService_UpdateEntryRefusesAnEmptyStartOrEnd(t *testing.T) {
	for _, req := range []*UpdateScheduleEntryRequest{{StartsAt: strPtr("")}, {EndsAt: strPtr("")}} {
		get := scheduleEntryReadBack(t)
		svc, reqs := testSchedulesCaptureServer(t, get, get, nil)
		_, err := svc.UpdateEntry(context.Background(), 1069479400, req)
		if usageErr, ok := errors.AsType[*Error](err); !ok || usageErr.Code != CodeUsage {
			t.Fatalf("expected CodeUsage, got %T %v", err, err)
		}
		if len(*reqs) != 0 {
			t.Fatalf("expected no requests, got %+v", *reqs)
		}
	}
}

// A request that sets nothing is sent as it is: one PUT of an empty body.
func TestSchedulesService_UpdateEntryEmptyRequestSendsAnEmptyBody(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	assertReadThenEntryPUT(t, *reqs, `{}`)
}

// The specific way echoing goes wrong: the response spells the join link
// join_url, and its "url" is the entry's own API URL. A write that seeded the
// request's url member from the response's url would store an API URL as the
// entry's join link.
func TestSchedulesService_UpdateEntryNeverEchoesTheResponseAPIURL(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{
		Summary: strPtr("Kickoff"),
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	for key, value := range lastPUT(t, reqs) {
		if value == fixtureEntryAPIURL {
			t.Errorf("the entry's own API URL reached the wire under %q; join_url is the join link, url is not", key)
		}
	}
}

// An explicitly empty value is a clear, not an absence: [] removes everyone,
// "" drops the join link, false stops highlighting. Every one must reach the
// wire, because Basecamp keeps what the body leaves out — dropping these would
// turn three clears into three no-ops.
func TestSchedulesService_UpdateEntryClearsCarveOuts(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{
		URL:            strPtr(""),
		Highlighted:    boolPtr(false),
		ParticipantIDs: idsPtr([]int64{}),
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	// The three are checked independently, and none of them fatal: they are the
	// same defect three times over, and a run that stopped at the first would
	// hide how wide the hole is.
	assertCarveOutsCleared(t, lastPUT(t, reqs))
	assertReadThenEntryPUT(t, *reqs, `{"highlighted":false,"participant_ids":[],"url":""}`)
}

// assertCarveOutsCleared checks that all three carve-out clears reached the
// wire as present, explicitly-empty values.
func assertCarveOutsCleared(t *testing.T, body map[string]any) {
	t.Helper()
	for _, key := range []string{"url", "highlighted", "participant_ids"} {
		value, ok := body[key]
		if !ok {
			t.Errorf("expected %q present on the wire: an explicit empty value is a clear, not an absence — Basecamp keeps what the body leaves out", key)
			continue
		}
		if value == nil {
			t.Errorf("expected %q to carry an explicit empty value, got JSON null", key)
			continue
		}
		switch key {
		case "url":
			if value != "" {
				t.Errorf("expected url \"\", got %v", value)
			}
		case "highlighted":
			if value != false {
				t.Errorf("expected highlighted false, got %v", value)
			}
		case "participant_ids":
			if got := idsOf(t, value); len(got) != 0 {
				t.Errorf("expected an empty participant_ids array, got %v", got)
			}
		}
	}
}

// The fields are independent: this caller said nothing about participants, so
// participant_ids stays off the wire while url and highlighted go on it.
func TestSchedulesService_UpdateEntryAddressesCarveOutsIndependently(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{
		URL:         strPtr("https://meet.example.com/new-room"),
		Highlighted: boolPtr(true),
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	body := lastPUT(t, reqs)
	if body["url"] != "https://meet.example.com/new-room" {
		t.Errorf("expected the caller's join link under url, got %v", body["url"])
	}
	if body["highlighted"] != true {
		t.Errorf("expected highlighted true, got %v", body["highlighted"])
	}
	if value, ok := body["participant_ids"]; ok {
		t.Errorf("expected participant_ids absent, got %v", value)
	}
	if len(body) != 2 {
		t.Errorf("expected only url and highlighted on the wire, got %v", body)
	}
}

// The clear DocumentsService.Update cannot express: a set pointer to "" reaches
// the wire as a present, empty description. JSON null is out (SPEC §18), and
// omission keeps the description.
func TestSchedulesService_UpdateEntryClearsDescription(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{
		Description: strPtr(""),
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	body := lastPUT(t, reqs)
	description, ok := body["description"]
	if !ok {
		t.Fatal("expected description present in the PUT body, but it was omitted")
	}
	if description == nil {
		t.Fatal("expected description \"\", got JSON null")
	}
	if description != "" {
		t.Errorf("expected description \"\", got %v", description)
	}
	if len(body) != 1 {
		t.Errorf("expected only description on the wire, got %v", body)
	}
}

// all_day false through Update is a real write — it converts an all-day
// entry into a timed one — so the pointer must carry it rather than collapsing
// it into "unset".
func TestSchedulesService_UpdateEntrySendsExplicitAllDayFalse(t *testing.T) {
	get := patchScheduleEntryFixture(t, scheduleEntryReadBack(t), map[string]any{"all_day": true})
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{
		AllDay: boolPtr(false),
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	body := lastPUT(t, reqs)
	value, ok := body["all_day"]
	if !ok {
		t.Fatal("expected all_day present when explicitly set to false")
	}
	if value != false {
		t.Errorf("expected all_day false, got %v", value)
	}
}

func TestSchedulesService_UpdateEntryNilRequestIsUsageError(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	_, err := svc.UpdateEntry(context.Background(), 1069479400, nil)
	if err == nil {
		t.Fatal("expected usage error for a nil update request")
	}
	var usageErr *Error
	if !errors.As(err, &usageErr) || usageErr.Code != CodeUsage {
		t.Fatalf("expected CodeUsage, got %T %v", err, err)
	}
	// Refused before any request is made.
	if len(*reqs) != 0 {
		t.Fatalf("expected no requests, got %+v", *reqs)
	}
}

func TestSchedulesService_UpdateEntryHooksObserveGetEntryAndReplaceEntry(t *testing.T) {
	get := scheduleEntryReadBack(t)
	recorder := &recordingHooks{}
	svc, _ := testSchedulesCaptureServer(t, get, get, recorder)

	if _, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{
		Summary: strPtr("x"),
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	// UpdateEntry reads, then PUTs, and hooks see both under their own identities.
	ops := make([]string, 0, len(recorder.opStartCalls))
	for _, op := range recorder.opStartCalls {
		ops = append(ops, op.Service+"."+op.Operation)
	}
	if len(ops) != 2 || ops[0] != "Schedules.GetEntry" || ops[1] != "Schedules.ReplaceEntry" {
		t.Errorf("expected operations [Schedules.GetEntry Schedules.ReplaceEntry], got %v", ops)
	}
	if len(recorder.opEndCalls) != 2 {
		t.Errorf("expected 2 OnOperationEnd calls, got %d", len(recorder.opEndCalls))
	}
}

func TestSchedulesService_EditEntrySeedsFullStateFromTheRead(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	entry, err := svc.EditEntry(context.Background(), 1069479400, func(f *ScheduleEntryFields) error {
		if f.Summary() != fixtureEntrySummary {
			t.Errorf("expected Summary from the GET, got %q", f.Summary())
		}
		if f.StartsAt() != fixtureEntryStartsAt {
			t.Errorf("expected StartsAt from the GET, got %q", f.StartsAt())
		}
		if f.Description() != fixtureEntryDescription {
			t.Errorf("expected Description from the GET, got %q", f.Description())
		}
		// The carve-out getters expose the read-back so a caller can inspect
		// before deciding. Reading is not writing.
		if f.URL() != fixtureEntryJoinURL {
			t.Errorf("expected URL() to report the read-back join link, got %q", f.URL())
		}
		if !f.Highlighted() {
			t.Error("expected Highlighted() to report the read-back highlight")
		}
		if got := f.ParticipantIDs(); !slices.Equal(got, []int64{1049715914, 1049715915}) {
			t.Errorf("expected ParticipantIDs() to report the read-back participants, got %v", got)
		}
		f.SetSummary("🚨 " + f.Summary())
		return nil
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if entry.ID != 1069479400 {
		t.Errorf("expected ID 1069479400, got %d", entry.ID)
	}

	body := lastPUT(t, reqs)
	if body["summary"] != "🚨 "+fixtureEntrySummary {
		t.Errorf("expected the prefixed summary, got %v", body["summary"])
	}
	if len(body) != 1 {
		t.Errorf("expected the summary alone on the wire, got %v", body)
	}
}

// The untouched half of the dirty-set contract. The callback read all three
// carve-outs and assigned none, so none may appear in the PUT: the edit view
// cannot simply serialize whatever it was seeded with.
func TestSchedulesService_EditEntryUntouchedCarveOutsStayOffTheWire(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.EditEntry(context.Background(), 1069479400, func(f *ScheduleEntryFields) error {
		_, _, _ = f.URL(), f.Highlighted(), f.ParticipantIDs()
		f.SetSummary("Team Sync")
		return nil
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	body := lastPUT(t, reqs)
	if body["summary"] != "Team Sync" {
		t.Errorf("expected the assigned summary, got %v", body["summary"])
	}
	for _, key := range []string{"participant_ids", "url", "highlighted"} {
		if value, ok := body[key]; ok {
			t.Errorf("expected %q absent after a block that never assigned it, got %v", key, value)
		}
	}
}

// The touched half, and the reason the contract is setter-invocation dirty
// tracking rather than a snapshot diff. The block assigns exactly the join link
// and highlight the GET returned, so a value-comparison implementation would
// conclude nothing changed and omit both — handing the write back to BC3's
// preserve-on-omission. Intent is not recoverable from the value:
// SetURL(f.URL()) is a write.
func TestSchedulesService_EditEntryTouchedCarveOutsAreSentEvenWhenUnchanged(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.EditEntry(context.Background(), 1069479400, func(f *ScheduleEntryFields) error {
		f.SetURL(f.URL())
		f.SetHighlighted(f.Highlighted())
		f.SetParticipantIDs(f.ParticipantIDs())
		return nil
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	// Checked independently and non-fatally: a value-comparison implementation
	// drops all three, and the proof of that is seeing all three.
	body := lastPUT(t, reqs)
	for _, key := range []string{"url", "highlighted", "participant_ids"} {
		if _, ok := body[key]; !ok {
			t.Errorf("expected %q on the wire: assigning the value the read returned is still a write, and value comparison is explicitly rejected", key)
		}
	}
	if url, ok := body["url"]; ok && url != fixtureEntryJoinURL {
		t.Errorf("expected url %q, got %v", fixtureEntryJoinURL, url)
	}
	if highlighted, ok := body["highlighted"]; ok && highlighted != true {
		t.Errorf("expected highlighted true, got %v", highlighted)
	}
	if ids, ok := body["participant_ids"]; ok {
		if got := idsOf(t, ids); !slices.Equal(got, []int64{1049715914, 1049715915}) {
			t.Errorf("expected the assigned participant ids, got %v", got)
		}
	}
}

// SetParticipantIDs(nil) is the same address as SetParticipantIDs([]int64{}):
// remove everyone. It must serialize as [], never as JSON null — null is not
// the documented clear, and a nil slice is what Go marshals to null.
func TestSchedulesService_EditEntryNilParticipantIDsSerializeAsEmptyArray(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.EditEntry(context.Background(), 1069479400, func(f *ScheduleEntryFields) error {
		f.SetParticipantIDs(nil)
		return nil
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	ids, ok := lastPUT(t, reqs)["participant_ids"]
	if !ok {
		t.Fatal("expected participant_ids present")
	}
	if ids == nil {
		t.Fatal("expected participant_ids [], got JSON null")
	}
	if got := idsOf(t, ids); len(got) != 0 {
		t.Errorf("expected [], got %v", got)
	}
}

// The getter hands back a copy, so mutating it is not a write and does not
// corrupt the seeded state either.
func TestSchedulesService_EditEntryParticipantIDsGetterIsACopy(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.EditEntry(context.Background(), 1069479400, func(f *ScheduleEntryFields) error {
		got := f.ParticipantIDs()
		got[0] = 42
		if again := f.ParticipantIDs(); again[0] == 42 {
			t.Error("mutating the returned slice changed the seeded state")
		}
		f.SetSummary(f.Summary())
		return nil
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if value, ok := lastPUT(t, reqs)["participant_ids"]; ok {
		t.Errorf("expected participant_ids absent after a getter-only block, got %v", value)
	}
}

func TestSchedulesService_EditEntryCallbackErrorAbortsWithoutPUT(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	wantErr := errors.New("nope")
	_, err := svc.EditEntry(context.Background(), 1069479400, func(f *ScheduleEntryFields) error {
		f.SetSummary("should never be written")
		f.SetURL("")
		return wantErr
	})
	if !errors.Is(err, wantErr) {
		t.Fatalf("expected the callback error, got %v", err)
	}
	assertNoPUT(t, reqs)
}

func TestSchedulesService_EditEntryNilCallbackIsUsageError(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	_, err := svc.EditEntry(context.Background(), 1069479400, nil)
	if err == nil {
		t.Fatal("expected usage error for a nil edit callback")
	}
	var usageErr *Error
	if !errors.As(err, &usageErr) || usageErr.Code != CodeUsage {
		t.Fatalf("expected CodeUsage, got %T %v", err, err)
	}
	if len(*reqs) != 0 {
		t.Fatalf("expected no requests, got %+v", *reqs)
	}
}

func TestSchedulesService_EditEntryHooksObserveGetEntryAndReplaceEntry(t *testing.T) {
	get := scheduleEntryReadBack(t)
	recorder := &recordingHooks{}
	svc, _ := testSchedulesCaptureServer(t, get, get, recorder)

	if _, err := svc.EditEntry(context.Background(), 1069479400, func(f *ScheduleEntryFields) error {
		f.SetSummary("Offsite")
		return nil
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	ops := make([]string, 0, len(recorder.opStartCalls))
	for _, op := range recorder.opStartCalls {
		ops = append(ops, op.Service+"."+op.Operation)
	}
	if len(ops) != 2 || ops[0] != "Schedules.GetEntry" || ops[1] != "Schedules.ReplaceEntry" {
		t.Errorf("expected operations [Schedules.GetEntry Schedules.ReplaceEntry], got %v", ops)
	}
}

// bc3 renders starts_at_date_or_time, which is starts_at.to_date unless the
// entry is timed, so an all-day entry reads back as a BARE DATE. The composites
// carry that string through untouched.
//
// The trap this pins: ScheduleEntry.StartsAt is types.FlexibleTime, whose
// UnmarshalJSON accepts the bare date by treating it as midnight UTC. Until
// #633 its MarshalJSON then rendered time.Time's RFC3339 form, so
// round-tripping the DECODED value rewrote "2026-06-01" into
// "2026-06-01T00:00:00Z", which BC3 re-parses in the account's own zone — west
// of UTC that lands on the previous day and moves the entry. FlexibleTime now
// re-emits the form it parsed; ScheduleEntryFields still carries strings,
// sourced from the raw response bytes (see scheduleEntryFieldsFrom), so the
// getter reads the bare date and setting it back sends it verbatim.
func TestSchedulesService_EditEntryRoundTripsAnAllDayBareDate(t *testing.T) {
	get := patchScheduleEntryFixture(t, scheduleEntryReadBack(t), map[string]any{
		"all_day":   true,
		"starts_at": "2026-06-01",
		"ends_at":   "2026-06-03",
	})
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.EditEntry(context.Background(), 1069479400, func(f *ScheduleEntryFields) error {
		if f.StartsAt() != "2026-06-01" {
			t.Errorf("expected the bare date verbatim, got %q", f.StartsAt())
		}
		f.SetStartsAt(f.StartsAt())
		f.SetEndsAt(f.EndsAt())
		f.SetAllDay(f.AllDay())
		return nil
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	body := lastPUT(t, reqs)
	if body["starts_at"] != "2026-06-01" {
		t.Errorf("expected starts_at \"2026-06-01\" verbatim, got %v", body["starts_at"])
	}
	if body["ends_at"] != "2026-06-03" {
		t.Errorf("expected ends_at \"2026-06-03\" verbatim, got %v", body["ends_at"])
	}
	if body["all_day"] != true {
		t.Errorf("expected all_day true, got %v", body["all_day"])
	}
}

// The other half of that finding, stated directly at the model layer: an
// entry decoded from the wire re-marshals its all-day bound as the bare date
// bc3 sent, not as the midnight-UTC instant it decoded to. Before #633 this
// produced "2026-06-01T00:00:00Z".
func TestScheduleEntry_MarshalPreservesABareDateBound(t *testing.T) {
	var entry ScheduleEntry
	if err := json.Unmarshal([]byte(`{"starts_at":"2026-06-01","ends_at":"2026-06-03","all_day":true}`), &entry); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	out, err := json.Marshal(entry)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	var body map[string]any
	if err := json.Unmarshal(out, &body); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if body["starts_at"] != "2026-06-01" {
		t.Errorf("expected starts_at %q verbatim, got %v", "2026-06-01", body["starts_at"])
	}
	if body["ends_at"] != "2026-06-03" {
		t.Errorf("expected ends_at %q verbatim, got %v", "2026-06-03", body["ends_at"])
	}
	if !entry.StartsAt.DateOnly() || !entry.EndsAt.DateOnly() {
		t.Error("expected both bounds to report DateOnly()")
	}
}

func TestSchedulesService_ReplaceEntryIsExactlyOneRequest(t *testing.T) {
	get := scheduleEntryReadBack(t)
	recorder := &recordingHooks{}
	svc, reqs := testSchedulesCaptureServer(t, get, get, recorder)

	entry, err := svc.ReplaceEntry(context.Background(), 1069479400, &ReplaceScheduleEntryRequest{
		Summary:  strPtr("Team Meeting"),
		StartsAt: strPtr("2026-06-05T06:00:00Z"),
		EndsAt:   strPtr("2026-06-05T08:30:00Z"),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if entry.ID != 1069479400 {
		t.Errorf("expected ID 1069479400, got %d", entry.ID)
	}

	// No GET: replace is a single PUT.
	if len(*reqs) != 1 || (*reqs)[0].method != http.MethodPut {
		t.Fatalf("expected exactly one PUT, got %+v", *reqs)
	}
	body := (*reqs)[0].body
	if body["summary"] != "Team Meeting" {
		t.Errorf("expected the summary sent verbatim, got %v", body["summary"])
	}
	// Unaddressed carve-outs must not appear at all. A compactor that emitted
	// null, or a default that emitted [] or false, would clear the value BC3 is
	// holding for us.
	for _, key := range []string{"participant_ids", "url", "highlighted", "notify"} {
		if value, ok := body[key]; ok {
			t.Errorf("expected %q omitted from a sparse replace, got %v", key, value)
		}
	}
	// The unset replaced fields go as their clears (SPEC §18, Explicit Clears).
	if got, ok := body["description"]; !ok || got != "" {
		t.Errorf("expected description sent as \"\", got %v (sent %v)", got, ok)
	}
	if got, ok := body["all_day"]; !ok || got != false {
		t.Errorf("expected all_day sent as false, got %v (sent %v)", got, ok)
	}
	if len(body) != 5 {
		t.Errorf("expected exactly {summary, starts_at, ends_at, description, all_day}, got %v", body)
	}

	if len(recorder.opStartCalls) != 1 ||
		recorder.opStartCalls[0].Service != "Schedules" || recorder.opStartCalls[0].Operation != "ReplaceEntry" {
		t.Errorf("expected a single Schedules.ReplaceEntry operation, got %+v", recorder.opStartCalls)
	}
}

func TestSchedulesService_ReplaceEntrySendsExplicitEmptyCarveOuts(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	if _, err := svc.ReplaceEntry(context.Background(), 1069479400, &ReplaceScheduleEntryRequest{
		Summary:        strPtr("Team Meeting"),
		StartsAt:       strPtr("2026-06-05T06:00:00Z"),
		EndsAt:         strPtr("2026-06-05T08:30:00Z"),
		ParticipantIDs: idsPtr([]int64{}),
		URL:            strPtr(""),
		Highlighted:    boolPtr(false),
	}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	body := (*reqs)[0].body
	if url, ok := body["url"]; !ok || url != "" {
		t.Errorf("expected url \"\" present, got %v (present=%v)", url, ok)
	}
	if highlighted, ok := body["highlighted"]; !ok || highlighted != false {
		t.Errorf("expected highlighted false present, got %v (present=%v)", highlighted, ok)
	}
	ids, ok := body["participant_ids"]
	if !ok {
		t.Fatal("expected participant_ids [] present")
	}
	if got := idsOf(t, ids); len(got) != 0 {
		t.Errorf("expected [], got %v", got)
	}
}

// starts_at and ends_at are @required and are NOT on BC3's preserve list, and
// both columns are NOT NULL — so a body omitting either cannot succeed. Refuse
// it locally rather than spend a round-trip discovering that.
func TestSchedulesService_ReplaceEntryRequiresTheTimes(t *testing.T) {
	get := scheduleEntryReadBack(t)
	for _, tc := range []struct {
		name string
		req  *ReplaceScheduleEntryRequest
	}{
		{"no starts_at", &ReplaceScheduleEntryRequest{EndsAt: strPtr("2026-06-05T08:30:00Z")}},
		{"no ends_at", &ReplaceScheduleEntryRequest{StartsAt: strPtr("2026-06-05T06:00:00Z")}},
		{"neither", &ReplaceScheduleEntryRequest{Summary: strPtr("Team Meeting")}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			recorder := &recordingHooks{}
			svc, reqs := testSchedulesCaptureServer(t, get, get, recorder)

			_, err := svc.ReplaceEntry(context.Background(), 1069479400, tc.req)
			if err == nil {
				t.Fatal("expected a usage error, but the call succeeded")
			}
			var usageErr *Error
			if !errors.As(err, &usageErr) || usageErr.Code != CodeUsage {
				t.Fatalf("expected CodeUsage, got %T %v", err, err)
			}
			if len(*reqs) != 0 {
				t.Fatalf("expected no requests, got %+v", *reqs)
			}
			// The body is built inside the hook envelope, so the refusal is
			// observable.
			if len(recorder.opStartCalls) != 1 || len(recorder.opEndCalls) != 1 {
				t.Errorf("expected the usage error to be observable to hooks, got %d starts / %d ends",
					len(recorder.opStartCalls), len(recorder.opEndCalls))
			}
		})
	}
}

func TestSchedulesService_ReplaceEntryNilRequestIsUsageError(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	_, err := svc.ReplaceEntry(context.Background(), 1069479400, nil)
	if err == nil {
		t.Fatal("expected usage error for a nil replace request")
	}
	var usageErr *Error
	if !errors.As(err, &usageErr) || usageErr.Code != CodeUsage {
		t.Fatalf("expected CodeUsage, got %T %v", err, err)
	}
	if len(*reqs) != 0 {
		t.Fatalf("expected no requests, got %+v", *reqs)
	}
}

// editEntrySummary is an EditEntry callback that sets the summary alone, for
// the tests of EditEntry's read.
func editEntrySummary(f *ScheduleEntryFields) error {
	f.SetSummary("New summary")
	return nil
}

// A read missing a field, or carrying null or "" for it, is no reason to
// write that field: EditEntry sends only what the callback set, so the real
// value is never overwritten.
func TestSchedulesService_EditEntryLeavesAMalformedReadsFieldsAlone(t *testing.T) {
	base := scheduleEntryReadBack(t)
	rawNull := json.RawMessage("null")
	for _, tc := range []struct {
		name  string
		patch map[string]any
	}{
		{"summary absent", map[string]any{"summary": nil}},
		{"summary empty", map[string]any{"summary": ""}},
		{"all_day absent", map[string]any{"all_day": nil}},
		{"all_day null", map[string]any{"all_day": rawNull}},
		{"starts_at absent", map[string]any{"starts_at": nil}},
		{"ends_at null", map[string]any{"ends_at": rawNull}},
		{"starts_at empty", map[string]any{"starts_at": ""}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			get := patchScheduleEntryFixture(t, base, tc.patch)
			svc, reqs := testSchedulesCaptureServer(t, get, base, nil)

			if _, err := svc.EditEntry(context.Background(), 1069479400, editEntrySummary); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			body := lastPUT(t, reqs)
			if len(body) != 1 || body["summary"] != "New summary" {
				t.Errorf("expected the summary alone on the wire, got %v", body)
			}
		})
	}
}

// A callback that sets nothing sends no PUT, and SetNotify alone is not a
// field: EditEntry returns the entry it read.
func TestSchedulesService_EditEntryNoopSendsNothing(t *testing.T) {
	get := scheduleEntryReadBack(t)
	svc, reqs := testSchedulesCaptureServer(t, get, get, nil)

	entry, err := svc.EditEntry(context.Background(), 1069479400, func(f *ScheduleEntryFields) error {
		f.SetNotify(true)
		return nil
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	assertNoPUT(t, reqs)
	if entry == nil || entry.ID != 1069479400 {
		t.Errorf("expected the entry read, got %+v", entry)
	}
}

// The wrong-TYPED shapes, which encoding/json DOES catch — but reports as a raw
// decoder error, not the shape SPEC §6 defines for a malformed 2xx body. A
// caller switching on *Error would miss it entirely and it carries no hint.
// EditEntry normalizes it the way the Swift one normalizes DecodingError, so a
// malformed response looks the same in every SDK.
//
// The table spans several decoder error types on purpose, because
// getEntryWithBody classifies by ORIGIN rather than by an allowlist: created_at
// is time.Time, whose UnmarshalJSON returns *time.ParseError rather than an
// encoding/json sentinel, and an attachment dimension past int32 is rejected by
// types.FlexInt with a plain fmt.Errorf that is no named type at all.
func TestSchedulesService_EditEntryWrapsADecodeFailureAsStatuslessAPIError(t *testing.T) {
	base := scheduleEntryReadBack(t)
	for _, tc := range []struct {
		name  string
		patch map[string]any
	}{
		{"description is an object", map[string]any{"description": map[string]any{"a": 1}}},
		{"summary is a number", map[string]any{"summary": 42}},
		{"all_day is a string", map[string]any{"all_day": "yes"}},
		{"starts_at is unparseable", map[string]any{"starts_at": "the ides of March"}},
		{"created_at is not a timestamp", map[string]any{"created_at": "not-a-timestamp"}},
		{"attachment height overflows int32", map[string]any{
			"description_attachments": []any{map[string]any{"height": 1e20}},
		}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			get := patchScheduleEntryFixture(t, base, tc.patch)
			svc, reqs := testSchedulesCaptureServer(t, get, base, nil)

			_, err := svc.EditEntry(context.Background(), 1069479400, editEntrySummary)
			if err == nil {
				t.Fatal("expected the call to fail, but it succeeded")
			}
			var apiErr *Error
			if !errors.As(err, &apiErr) {
				t.Fatalf("expected *Error, got %T: %v", err, err)
			}
			if apiErr.Code != CodeAPI {
				t.Errorf("expected code %q, got %q", CodeAPI, apiErr.Code)
			}
			if apiErr.HTTPStatus != 0 {
				t.Errorf("expected a statusless error, got HTTP %d", apiErr.HTTPStatus)
			}
			if apiErr.Retryable {
				t.Error("re-requesting cannot repair a malformed body")
			}
			if apiErr.Hint == "" {
				t.Error("expected a hint naming the deliberate-overwrite escape hatch")
			}
			assertNoPUT(t, reqs)
		})
	}
}

// The decoder's own error stays REACHABLE, not just quoted (#750) — the same
// assertion documents_test.go makes for the document read, at the second site
// that renders this shape. One helper per record means one Cause per record to
// forget.
func TestSchedulesService_EditEntryKeepsTheDecoderErrorReachable(t *testing.T) {
	base := scheduleEntryReadBack(t)
	get := patchScheduleEntryFixture(t, base, map[string]any{"summary": 42})
	svc, _ := testSchedulesCaptureServer(t, get, base, nil)

	_, err := svc.EditEntry(context.Background(), 1069479400, editEntrySummary)
	if err == nil {
		t.Fatal("expected the call to fail, but it succeeded")
	}

	var typeErr *json.UnmarshalTypeError
	if !errors.As(err, &typeErr) {
		t.Fatalf("expected the decoder's error to be reachable through Unwrap, got %v", err)
	}
	if typeErr.Field != "summary" {
		t.Errorf("expected the decoder to name the offending field, got %q", typeErr.Field)
	}
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeAPI {
		t.Fatalf("expected a statusless api_error over the decoder error, got %T: %v", err, err)
	}
}

// #773 at the second of the two sites. getEntryWithBody reads through
// ParseGetScheduleEntryResponse, whose first statement is io.ReadAll, so a body
// that never finished arriving reaches scheduleEntryDecodeError by the same path
// a JSON fault does. Same four cases as
// TestDocumentsService_GetSeparatesTransportFailuresFromDecodeFailures, whose
// comment carries the argument: 3 and 4 fail in opposite directions and rule out
// inferring the origin from the error's type in either direction.
func TestSchedulesService_GetEntrySeparatesTransportFailuresFromDecodeFailures(t *testing.T) {
	// 1. Truncated mid-body: a transient failure, not a malformed record.
	t.Run("a body that stops mid-read stays the transport's error", func(t *testing.T) {
		ac, puts := brokenBodyClient(t, truncatedResponse)

		_, err := ac.Schedules().EditEntry(context.Background(), 1069479400, editEntrySummary)
		assertUnclassifiedReadFailure(t, err, puts)
		if !errors.Is(err, io.ErrUnexpectedEOF) {
			t.Fatalf("expected the read failure to reach the caller as itself, got %T: %v", err, err)
		}
	})

	// 2. Arrived whole, not JSON: still the statusless api_error.
	t.Run("a malformed body is the statusless api_error", func(t *testing.T) {
		base := scheduleEntryReadBack(t)
		svc, reqs := testSchedulesCaptureServer(t, []byte(`{"id":1069479400,`), base, nil)

		_, err := svc.EditEntry(context.Background(), 1069479400, editEntrySummary)
		if err == nil {
			t.Fatal("expected the call to fail, but it succeeded")
		}
		assertStatuslessScheduleEntryAPIError(t, err)
		if _, ok := errors.AsType[*json.SyntaxError](err); !ok {
			t.Errorf("expected the JSON error to be reachable through Cause, got %v", err)
		}
		if errors.Is(err, io.ErrUnexpectedEOF) {
			t.Error("a body that arrived whole must not be reported as a truncated read")
		}
		assertNoPUT(t, reqs)
	})

	// 3. Neither. This is the case the originally-proposed allow-list fix broke.
	t.Run("a decoder error that is neither is still the statusless api_error", func(t *testing.T) {
		base := scheduleEntryReadBack(t)
		get := patchScheduleEntryFixture(t, base, map[string]any{"created_at": "not-a-date"})
		svc, reqs := testSchedulesCaptureServer(t, get, base, nil)

		_, err := svc.EditEntry(context.Background(), 1069479400, editEntrySummary)
		if err == nil {
			t.Fatal("expected the call to fail, but it succeeded")
		}
		// The premise, pinned alongside the conclusion: created_at has to still
		// be a time.Time for this case to be testing what it says it is.
		if _, ok := errors.AsType[*time.ParseError](err); !ok {
			t.Fatalf("expected a *time.ParseError from created_at, got %T: %v", err, err)
		}
		assertStatuslessScheduleEntryAPIError(t, err)
		assertNoPUT(t, reqs)
	})

	// 4. A read failure with no type to match on — corrupt chunk framing. The
	// mirror of case 3, and the case a deny-list of transport types drops.
	// Raised by Copilot on PR #779.
	t.Run("a read failure with no matchable type stays the transport's error", func(t *testing.T) {
		ac, puts := brokenBodyClient(t, chunkedGarbageResponse)

		_, err := ac.Schedules().EditEntry(context.Background(), 1069479400, editEntrySummary)
		assertUnclassifiedReadFailure(t, err, puts)
		assertOutsideEveryTransportDenyList(t, err)
	})
}

// assertStatuslessScheduleEntryAPIError pins the SPEC §6 shape for the entry
// read, the way assertStatuslessDocumentAPIError does for the document read.
func assertStatuslessScheduleEntryAPIError(t *testing.T, err error) {
	t.Helper()
	apiErr, ok := errors.AsType[*Error](err)
	if !ok {
		t.Fatalf("expected *Error, got %T: %v", err, err)
	}
	if apiErr.Code != CodeAPI {
		t.Errorf("expected code %q, got %q", CodeAPI, apiErr.Code)
	}
	if apiErr.HTTPStatus != 0 {
		t.Errorf("expected a statusless error, got HTTP %d", apiErr.HTTPStatus)
	}
	if apiErr.Retryable {
		t.Error("re-requesting cannot repair a malformed body")
	}
	if apiErr.Hint == "" {
		t.Error("expected a hint naming the deliberate-overwrite escape hatch")
	}
}

// A transport or HTTP error must pass through untouched — the wrapper is for
// decode failures only, and swallowing everything would hide a 404 behind a
// "does not decode" message.
func TestSchedulesService_EditEntryPassesNonDecodeErrorsThrough(t *testing.T) {
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusNotFound)
		fmt.Fprint(w, `{"error":"Not Found"}`)
	}))
	t.Cleanup(srv.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = srv.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})

	_, err := client.ForAccount("999").Schedules().EditEntry(context.Background(), 1069479400, editEntrySummary)
	if err == nil {
		t.Fatal("expected the call to fail, but it succeeded")
	}
	var apiErr *Error
	if !errors.As(err, &apiErr) {
		t.Fatalf("expected *Error, got %T: %v", err, err)
	}
	if apiErr.HTTPStatus != http.StatusNotFound {
		t.Errorf("expected the 404 to survive, got HTTP %d (%s)", apiErr.HTTPStatus, apiErr.Message)
	}
}

func TestSchedulesService_CreateEntryPartial(t *testing.T) {
	fixture := loadSchedulesFixture(t, "entry_get.json")
	var receivedBody map[string]any
	svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(fixture)
	})

	_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:  "Meeting",
		StartsAt: "2024-01-15T09:00:00Z",
		EndsAt:   "2024-01-15T10:00:00Z",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	// Notify should NOT be present when false (not explicitly requested)
	if _, ok := receivedBody["notify"]; ok {
		t.Errorf("expected notify to be omitted when not set, but it was present: %v", receivedBody["notify"])
	}
}

// TestSchedulesService_CreateEntryVisibleToClients verifies the tri-state
// visible_to_clients flag reaches the wire correctly on create: nil omits the
// key, true is sent verbatim, and an explicit false is sent (not dropped).
func TestSchedulesService_CreateEntryVisibleToClients(t *testing.T) {
	fixture := loadSchedulesFixture(t, "entry_get.json")
	tru, fls := true, false
	cases := []struct {
		name    string
		value   *bool
		present bool
		want    bool
	}{
		{"nil omits the field", nil, false, false},
		{"true is sent", &tru, true, true},
		{"explicit false is sent, not dropped", &fls, true, false},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			var receivedBody map[string]any
			svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
				receivedBody = decodeRequestBody(t, r)
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(201)
				w.Write(fixture)
			})

			_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
				Summary:          "Meeting",
				StartsAt:         "2024-01-15T09:00:00Z",
				EndsAt:           "2024-01-15T10:00:00Z",
				VisibleToClients: tc.value,
			})
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}

			val, ok := receivedBody["visible_to_clients"]
			if ok != tc.present {
				t.Fatalf("visible_to_clients present=%v, want %v (body=%v)", ok, tc.present, receivedBody)
			}
			if tc.present && val != tc.want {
				t.Errorf("visible_to_clients=%v, want %v", val, tc.want)
			}
		})
	}
}

// The three members #641 added to CreateScheduleEntry must reach the wire from
// the PUBLIC request type, not merely from the generated one. The spec, the
// generated client and five other SDKs all carried them while
// CreateScheduleEntryRequest did not, so a Go caller could not use the
// functionality this closes — and no marshal test of the public struct would
// have noticed, because the gap was in the struct-to-generated-body threading.
// This asserts the observed request body.
func TestSchedulesService_CreateEntryJoinLinkHighlightAndStatus(t *testing.T) {
	fixture := loadSchedulesFixture(t, "entry_get.json")
	joinURL, drafted, highlighted := "https://zoom.us/j/999", "drafted", true

	var receivedBody map[string]any
	svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(fixture)
	})

	_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:     "Kickoff call",
		StartsAt:    "2024-01-15T09:00:00Z",
		EndsAt:      "2024-01-15T10:00:00Z",
		URL:         &joinURL,
		Highlighted: &highlighted,
		Status:      &drafted,
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	// The write spelling is `url`. BC3 strong-params drop `join_url` on write,
	// so sending it under the read spelling would be a silent no-op: a 201 with
	// no join link.
	if got := receivedBody["url"]; got != joinURL {
		t.Errorf("expected url=%q on the wire, got %v (body=%v)", joinURL, got, receivedBody)
	}
	if _, ok := receivedBody["join_url"]; ok {
		t.Error("join_url must not appear on the write path — BC3 discards it")
	}
	if got := receivedBody["highlighted"]; got != true {
		t.Errorf("expected highlighted=true, got %v", got)
	}
	if got := receivedBody["status"]; got != "drafted" {
		t.Errorf("expected status=drafted, got %v", got)
	}
}

// Unset means absent, not a zero value on the wire. `highlighted` matters most:
// schedule_entries.highlighted is NOT NULL, so an explicit null would make BC3
// raise rather than apply its false default.
func TestSchedulesService_CreateEntryOmitsUnsetJoinLinkHighlightAndStatus(t *testing.T) {
	fixture := loadSchedulesFixture(t, "entry_get.json")

	var receivedBody map[string]any
	svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(fixture)
	})

	_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:  "Kickoff call",
		StartsAt: "2024-01-15T09:00:00Z",
		EndsAt:   "2024-01-15T10:00:00Z",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	for _, key := range []string{"url", "highlighted", "status"} {
		if _, ok := receivedBody[key]; ok {
			t.Errorf("expected %q to be omitted when unset, got %v", key, receivedBody[key])
		}
	}
}

// An all-day entry has bare dates for bounds, and until #634 CreateEntry could
// not send one: it parsed StartsAt/EndsAt with time.RFC3339 and handed the
// result to a generated body typed time.Time, so "2026-06-01" was rejected
// outright and would have been re-rendered as a midnight timestamp even if it
// had parsed. ReplaceEntry passed the same value through untouched, so a caller
// could REPLACE an entry into an all-day state they could never CREATE.
//
// BC3 draws no such distinction. base_schedule_entry_params in
// Schedules::Entries::BaseController is the one permit list behind both
// new_schedule_entry_params and update_schedule_entry_params, and Schedule::Entry
// parses neither bound specially.
//
// This asserts the bytes: the bare date reaches the wire verbatim on create, and
// create and replace put the identical value there.
func TestSchedulesService_CreateEntryAllDayBareDate(t *testing.T) {
	fixture := loadSchedulesFixture(t, "entry_get.json")
	allDay := true

	var createdBody map[string]any
	createSvc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		createdBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(fixture)
	})

	_, err := createSvc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:  "Offsite",
		StartsAt: "2026-06-01",
		EndsAt:   "2026-06-02",
		AllDay:   &allDay,
	})
	if err != nil {
		t.Fatalf("create with bare dates failed: %v", err)
	}

	if got := createdBody["starts_at"]; got != "2026-06-01" {
		t.Errorf("create sent starts_at=%v, want the bare date %q", got, "2026-06-01")
	}
	if got := createdBody["ends_at"]; got != "2026-06-02" {
		t.Errorf("create sent ends_at=%v, want the bare date %q", got, "2026-06-02")
	}

	var replacedBody map[string]any
	replaceSvc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		replacedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	startsAt, endsAt := "2026-06-01", "2026-06-02"
	_, err = replaceSvc.ReplaceEntry(context.Background(), 12345, &ReplaceScheduleEntryRequest{
		StartsAt: &startsAt,
		EndsAt:   &endsAt,
		AllDay:   &allDay,
	})
	if err != nil {
		t.Fatalf("replace with bare dates failed: %v", err)
	}

	for _, key := range []string{"starts_at", "ends_at"} {
		if createdBody[key] != replacedBody[key] {
			t.Errorf("create sent %s=%v but replace sent %v; the two operations must express the same all-day state",
				key, createdBody[key], replacedBody[key])
		}
	}
}

// testSchedulesCreateServer answers a create with the given fixture and
// records the body and number of requests it saw.
func testSchedulesCreateServer(t *testing.T, fixture []byte) (*SchedulesService, *map[string]any, *int) {
	t.Helper()
	var body map[string]any
	var requests int
	svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		requests++
		body = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(fixture)
	})
	return svc, &body, &requests
}

func TestSchedulesService_CreateEntrySendsTheRecurrence(t *testing.T) {
	svc, body, _ := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_occurrence_get.json"))

	entry, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:  "Monthly review",
		StartsAt: "2026-01-06T15:00:00Z",
		EndsAt:   "2026-01-06T16:00:00Z",
		RecurrenceSchedule: &ScheduleEntryRecurrence{
			Frequency:     RecurrenceFrequencyCustomMonth,
			WeekInstance:  ptr(-1),
			MonthInterval: ptr(3),
		},
		RecursUntil: "2026-12-31",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	want := map[string]any{
		"frequency":      "custom_month",
		"week_instance":  json.Number("-1"),
		"month_interval": json.Number("3"),
	}
	if got := (*body)["recurrence_schedule"]; !reflect.DeepEqual(got, want) {
		t.Errorf("recurrence_schedule = %#v, want %#v", got, want)
	}
	if got := (*body)["recurs_until"]; got != "2026-12-31" {
		t.Errorf("recurs_until = %#v, want \"2026-12-31\"", got)
	}
	if entry.RecurrenceSchedule == nil || entry.RecurrenceSchedule.Frequency != RecurrenceFrequencyEveryWeek {
		t.Errorf("RecurrenceSchedule = %+v, want the fixture's every_week schedule", entry.RecurrenceSchedule)
	}
}

func TestSchedulesService_CreateEntrySendsEveryDayDays(t *testing.T) {
	svc, body, _ := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_occurrence_get.json"))

	_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:            "Standup",
		StartsAt:           "2026-01-05T09:00:00Z",
		EndsAt:             "2026-01-05T09:15:00Z",
		RecurrenceSchedule: &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryDay, Days: []int{1, 3, 5}},
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	want := map[string]any{"frequency": "every_day", "days": []any{json.Number("1"), json.Number("3"), json.Number("5")}}
	if got := (*body)["recurrence_schedule"]; !reflect.DeepEqual(got, want) {
		t.Errorf("recurrence_schedule = %#v, want %#v", got, want)
	}
	if _, ok := (*body)["recurs_until"]; ok {
		t.Errorf("recurs_until was sent without being set: %v", *body)
	}
}

func TestSchedulesService_CreateEntryDoesNotSendDaysBasecampSets(t *testing.T) {
	cases := []*ScheduleEntryRecurrence{
		{Frequency: RecurrenceFrequencyEveryWeekday, Days: []int{1, 2, 3, 4, 5}},
		{Frequency: RecurrenceFrequencyEveryWeek, Days: []int{2}},
		{Frequency: RecurrenceFrequencyEveryOtherWeek, Days: []int{2}},
		{Frequency: RecurrenceFrequencyEveryMonth, Days: []int{2}},
		{Frequency: RecurrenceFrequencyEveryDayOfMonth, Days: []int{5}},
		{Frequency: RecurrenceFrequencyEveryYear, Days: []int{40}},
		{Frequency: RecurrenceFrequencyCustomWeek, Days: []int{2}, WeekInterval: ptr(3)},
		{Frequency: RecurrenceFrequencyCustomMonth, Days: []int{2}, WeekInstance: ptr(-1), MonthInterval: ptr(2)},
	}
	for _, recurrence := range cases {
		t.Run(string(recurrence.Frequency), func(t *testing.T) {
			svc, body, _ := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_occurrence_get.json"))

			_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
				Summary:            "Standup",
				StartsAt:           "2026-01-06T09:00:00Z",
				EndsAt:             "2026-01-06T09:15:00Z",
				RecurrenceSchedule: recurrence,
			})
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}

			sent, ok := (*body)["recurrence_schedule"].(map[string]any)
			if !ok {
				t.Fatalf("recurrence_schedule = %#v, want an object", (*body)["recurrence_schedule"])
			}
			if sent["frequency"] != string(recurrence.Frequency) {
				t.Errorf("frequency = %v, want %s", sent["frequency"], recurrence.Frequency)
			}
			if days, ok := sent["days"]; ok {
				t.Errorf("days = %v was sent for %s", days, recurrence.Frequency)
			}
		})
	}
}

// SPEC section 10 keeps a nullable array a pointer, so a read recurrence's
// explicit [] stays apart from null and from an absent key.
func TestRecurrenceScheduleFromGeneratedKeepsAnEmptyDaySelection(t *testing.T) {
	for _, tc := range []struct {
		json     string
		wantNil  bool
		wantDays int
	}{
		{`{"frequency":"every_day","days":[],"hour":9,"minute":0,"start_date":"2026-01-05"}`, false, 0},
		{`{"frequency":"every_day","days":null,"hour":9,"minute":0,"start_date":"2026-01-05"}`, true, 0},
		{`{"frequency":"every_day","hour":9,"minute":0,"start_date":"2026-01-05"}`, true, 0},
		{`{"frequency":"every_day","days":[1,3],"hour":9,"minute":0,"start_date":"2026-01-05"}`, false, 2},
	} {
		var gr generated.RecurrenceSchedule
		if err := json.Unmarshal([]byte(tc.json), &gr); err != nil {
			t.Fatalf("%s: %v", tc.json, err)
		}
		days := recurrenceScheduleFromGenerated(gr).Days
		if (days == nil) != tc.wantNil || len(days) != tc.wantDays {
			t.Errorf("%s: Days = %#v, want nil=%v len=%d", tc.json, days, tc.wantNil, tc.wantDays)
		}
	}
}

// SPEC section 10: frequency is an open enum, so one this SDK does not know
// yet is sent as written, with the fields given beside it.
func TestSchedulesService_CreateEntrySendsAnUnknownFrequencyAsWritten(t *testing.T) {
	svc, body, _ := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_occurrence_get.json"))

	_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:  "Fortnightly",
		StartsAt: "2026-01-05T09:00:00Z",
		EndsAt:   "2026-01-05T10:00:00Z",
		RecurrenceSchedule: &ScheduleEntryRecurrence{
			Frequency:    "every_fortnight",
			Days:         []int{1, 4},
			WeekInterval: ptr(2),
		},
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	want := map[string]any{
		"frequency":     "every_fortnight",
		"days":          []any{json.Number("1"), json.Number("4")},
		"week_interval": json.Number("2"),
	}
	if got := (*body)["recurrence_schedule"]; !reflect.DeepEqual(got, want) {
		t.Errorf("recurrence_schedule = %#v, want %#v", got, want)
	}
}

// An explicit empty selection is not an omitted one: for a frequency this SDK
// does not know, days: [] goes out as written and nil days stay off the wire.
func TestSchedulesService_CreateEntryKeepsAnUnknownFrequencysEmptyDays(t *testing.T) {
	for _, tc := range []struct {
		name     string
		days     []int
		wantDays any
		wantSent bool
	}{
		{"empty", []int{}, []any{}, true},
		{"nil", nil, nil, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			svc, body, _ := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_occurrence_get.json"))

			_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
				Summary:            "Fortnightly",
				StartsAt:           "2026-01-05T09:00:00Z",
				EndsAt:             "2026-01-05T10:00:00Z",
				RecurrenceSchedule: &ScheduleEntryRecurrence{Frequency: "every_fortnight", Days: tc.days},
			})
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}

			recurrence, _ := (*body)["recurrence_schedule"].(map[string]any)
			got, sent := recurrence["days"]
			if sent != tc.wantSent || (sent && !reflect.DeepEqual(got, tc.wantDays)) {
				t.Errorf("days = %#v (sent %v), want %#v (sent %v)", got, sent, tc.wantDays, tc.wantSent)
			}
		})
	}
}

// A day past int32 for an unknown frequency fails as a usage error before
// anything is sent. Materialized through an int64 variable so the file still
// compiles on a 32-bit target, where the case is skipped (as in
// TestCheckinsService_QuestionScheduleRejectsOutOfRangeInts).
func TestSchedulesService_CreateEntryRejectsAnUnknownFrequencyDayBeyondInt32(t *testing.T) {
	if strconv.IntSize == 32 {
		t.Skip("out-of-int32-range ints are not representable on a 32-bit platform")
	}
	big64 := int64(math.MaxInt32) + 1
	svc, _, requests := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_get.json"))

	_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:            "Fortnightly",
		StartsAt:           "2026-01-05T09:00:00Z",
		EndsAt:             "2026-01-05T10:00:00Z",
		RecurrenceSchedule: &ScheduleEntryRecurrence{Frequency: "every_fortnight", Days: []int{int(big64)}},
	})

	var sdkErr *Error
	if !errors.As(err, &sdkErr) || sdkErr.Code != CodeUsage || !strings.Contains(sdkErr.Message, "does not fit in 32 bits") {
		t.Fatalf("err = %v, want a usage error saying the day does not fit in 32 bits", err)
	}
	if *requests != 0 {
		t.Errorf("sent %d requests, want none", *requests)
	}
}

func TestSchedulesService_CreateEntryOmitsAnUnsetRecurrence(t *testing.T) {
	svc, body, _ := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_get.json"))

	entry, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:  "Meeting",
		StartsAt: "2026-01-05T09:00:00Z",
		EndsAt:   "2026-01-05T10:00:00Z",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	for _, key := range []string{"recurrence_schedule", "recurs_until"} {
		if _, ok := (*body)[key]; ok {
			t.Errorf("%s was sent without being set: %v", key, *body)
		}
	}
	if entry.RecurrenceSchedule != nil {
		t.Errorf("RecurrenceSchedule = %+v, want nil for a non-recurring entry", entry.RecurrenceSchedule)
	}
}

func TestSchedulesService_CreateEntryRejectsAnInvalidRecurrence(t *testing.T) {
	cases := []struct {
		name        string
		recurrence  *ScheduleEntryRecurrence
		recursUntil string
		wantMessage string
	}{
		{"empty frequency", &ScheduleEntryRecurrence{}, "", "frequency is required"},
		{"every_day with an explicit empty selection", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryDay, Days: []int{}}, "", "takes at least one day of the week"},
		{"every_day day above 6", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryDay, Days: []int{1, 7}}, "", "day 7 is out of range 0-6"},
		{"every_day negative day", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryDay, Days: []int{-1}}, "", "day -1 is out of range 0-6"},
		{"more than seven days", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryDay, Days: []int{0, 1, 2, 3, 4, 5, 6, 0}}, "", "at most 7 days"},
		{"custom_month day 32", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomMonth, Days: []int{32}, MonthInterval: ptr(2)}, "", "day 32 is out of range 1-31"},
		{"custom_month day 0", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomMonth, Days: []int{0}, MonthInterval: ptr(2)}, "", "day 0 is out of range 1-31"},
		{"custom_month without days or week_instance", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomMonth, MonthInterval: ptr(2)}, "", "takes exactly one day of the month, got 0"},
		{"custom_month with two days", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomMonth, Days: []int{1, 15}, MonthInterval: ptr(2)}, "", "takes exactly one day of the month, got 2"},
		{"week_instance 0", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryMonth, WeekInstance: ptr(0)}, "", "week_instance 0 is not valid"},
		{"week_instance 5", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomMonth, WeekInstance: ptr(5), MonthInterval: ptr(2)}, "", "week_instance 5 is not valid"},
		{"week_instance -2", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryMonth, WeekInstance: ptr(-2)}, "", "week_instance -2 is not valid"},
		{"week_instance on a weekly frequency", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryWeek, WeekInstance: ptr(1)}, "", "week_instance does not apply to every_week"},
		{"custom_week without week_interval", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomWeek}, "", "week_interval is required for custom_week"},
		{"week_interval 1", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomWeek, WeekInterval: ptr(1)}, "", "week_interval 1 is out of range 2-12"},
		{"week_interval 13", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomWeek, WeekInterval: ptr(13)}, "", "week_interval 13 is out of range 2-12"},
		{"week_interval on another frequency", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryWeek, WeekInterval: ptr(2)}, "", "week_interval does not apply to every_week"},
		{"custom_month without month_interval", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomMonth, WeekInstance: ptr(1)}, "", "month_interval is required for custom_month"},
		{"month_interval 1", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomMonth, WeekInstance: ptr(1), MonthInterval: ptr(1)}, "", "month_interval 1 is out of range 2-12"},
		{"month_interval 13", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomMonth, WeekInstance: ptr(1), MonthInterval: ptr(13)}, "", "month_interval 13 is out of range 2-12"},
		{"month_interval on another frequency", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryMonth, MonthInterval: ptr(2)}, "", "month_interval does not apply to every_month"},
		{"recurs_until not a date", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryWeek}, "next year", "recurs_until \"next year\" is not a YYYY-MM-DD date"},
		{"recurs_until a timestamp", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryWeek}, "2026-12-31T00:00:00Z", "is not a YYYY-MM-DD date"},
		{"recurs_until an impossible date", &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryWeek}, "2026-02-30", "is not a YYYY-MM-DD date"},
		{"recurs_until without a recurrence", nil, "2026-12-31", "recurs_until requires a recurrence_schedule"},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			svc, _, requests := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_get.json"))

			_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
				Summary:            "Meeting",
				StartsAt:           "2026-01-05T09:00:00Z",
				EndsAt:             "2026-01-05T10:00:00Z",
				RecurrenceSchedule: tc.recurrence,
				RecursUntil:        tc.recursUntil,
			})

			var sdkErr *Error
			if !errors.As(err, &sdkErr) || sdkErr.Code != CodeUsage {
				t.Fatalf("err = %v, want a usage error", err)
			}
			if !strings.Contains(sdkErr.Message, tc.wantMessage) {
				t.Errorf("message = %q, want it to contain %q", sdkErr.Message, tc.wantMessage)
			}
			if *requests != 0 {
				t.Errorf("sent %d requests, want none for an invalid recurrence", *requests)
			}
		})
	}
}

func TestSchedulesService_CreateEntryAcceptsEveryValidFrequency(t *testing.T) {
	cases := []*ScheduleEntryRecurrence{
		{Frequency: RecurrenceFrequencyEveryDay},
		{Frequency: RecurrenceFrequencyEveryDay, Days: []int{0, 6}},
		{Frequency: RecurrenceFrequencyEveryWeekday},
		{Frequency: RecurrenceFrequencyEveryWeek},
		{Frequency: RecurrenceFrequencyEveryOtherWeek},
		{Frequency: RecurrenceFrequencyEveryMonth},
		{Frequency: RecurrenceFrequencyEveryMonth, WeekInstance: ptr(4)},
		{Frequency: RecurrenceFrequencyEveryDayOfMonth},
		{Frequency: RecurrenceFrequencyEveryYear},
		{Frequency: RecurrenceFrequencyCustomWeek, WeekInterval: ptr(2)},
		{Frequency: RecurrenceFrequencyCustomWeek, WeekInterval: ptr(12)},
		{Frequency: RecurrenceFrequencyCustomMonth, Days: []int{31}, MonthInterval: ptr(12)},
		{Frequency: RecurrenceFrequencyCustomMonth, WeekInstance: ptr(-1), MonthInterval: ptr(2)},
	}
	for _, recurrence := range cases {
		t.Run(string(recurrence.Frequency), func(t *testing.T) {
			svc, body, requests := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_occurrence_get.json"))

			_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
				Summary:            "Meeting",
				StartsAt:           "2026-01-05T09:00:00Z",
				EndsAt:             "2026-01-05T10:00:00Z",
				RecurrenceSchedule: recurrence,
				RecursUntil:        "2026-12-31",
			})
			if err != nil {
				t.Fatalf("unexpected error for %+v: %v", recurrence, err)
			}
			if *requests != 1 {
				t.Errorf("sent %d requests, want 1", *requests)
			}
			sent, ok := (*body)["recurrence_schedule"].(map[string]any)
			if !ok {
				t.Fatalf("recurrence_schedule = %#v, want an object", (*body)["recurrence_schedule"])
			}
			if sent["frequency"] != string(recurrence.Frequency) {
				t.Errorf("frequency = %v, want %s", sent["frequency"], recurrence.Frequency)
			}
		})
	}
}

func TestSchedulesService_GetEntryOccurrenceDecodesTheRecurrence(t *testing.T) {
	svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadSchedulesFixture(t, "entry_occurrence_get.json"))
	})

	entry, err := svc.GetEntryOccurrence(context.Background(), 1069479401, "2022-11-08")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	want := &RecurrenceSchedule{
		Frequency: RecurrenceFrequencyEveryWeek,
		Days:      []int{2},
		Hour:      10,
		Minute:    0,
		StartDate: "2022-11-01",
		Duration:  ptr(3600),
	}
	if !reflect.DeepEqual(entry.RecurrenceSchedule, want) {
		t.Errorf("RecurrenceSchedule = %+v, want %+v", entry.RecurrenceSchedule, want)
	}
}

func TestSchedulesService_GetEntryOccurrenceDecodesEveryRecurrenceKey(t *testing.T) {
	body := patchScheduleEntryFixture(t, loadSchedulesFixture(t, "entry_occurrence_get.json"), map[string]any{
		"recurrence_schedule": map[string]any{
			"frequency":      "custom_month",
			"days":           []int{3},
			"hour":           0,
			"minute":         0,
			"week_instance":  -1,
			"week_interval":  nil,
			"month_interval": 3,
			"start_date":     "2026-01-28",
			"end_date":       "2026-12-31",
			"duration":       86400,
		},
	})
	svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write(body)
	})

	entry, err := svc.GetEntryOccurrence(context.Background(), 1069479401, "2026-01-28")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	want := &RecurrenceSchedule{
		Frequency:     RecurrenceFrequencyCustomMonth,
		Days:          []int{3},
		Hour:          0,
		Minute:        0,
		WeekInstance:  ptr(-1),
		MonthInterval: ptr(3),
		StartDate:     "2026-01-28",
		EndDate:       "2026-12-31",
		Duration:      ptr(86400),
	}
	if !reflect.DeepEqual(entry.RecurrenceSchedule, want) {
		t.Errorf("RecurrenceSchedule = %+v, want %+v", entry.RecurrenceSchedule, want)
	}
}

func TestSchedulesService_GetEntryOccurrenceDecodesNullDays(t *testing.T) {
	body := patchScheduleEntryFixture(t, loadSchedulesFixture(t, "entry_occurrence_get.json"), map[string]any{
		"recurrence_schedule": map[string]any{
			"frequency": "every_weekday", "days": nil, "hour": 9, "minute": 30,
			"week_instance": nil, "week_interval": nil, "month_interval": nil,
			"start_date": "2026-01-05", "end_date": nil, "duration": nil,
		},
	})
	svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write(body)
	})

	entry, err := svc.GetEntryOccurrence(context.Background(), 1069479401, "2026-01-05")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	want := &RecurrenceSchedule{Frequency: RecurrenceFrequencyEveryWeekday, Hour: 9, Minute: 30, StartDate: "2026-01-05"}
	if !reflect.DeepEqual(entry.RecurrenceSchedule, want) {
		t.Errorf("RecurrenceSchedule = %+v, want %+v", entry.RecurrenceSchedule, want)
	}
}

func TestSchedulesService_GetEntryOccurrenceKeepsAnUnknownFrequency(t *testing.T) {
	body := patchScheduleEntryFixture(t, loadSchedulesFixture(t, "entry_occurrence_get.json"), map[string]any{
		"recurrence_schedule": map[string]any{
			"frequency": "every_fortnight", "days": nil, "hour": 9, "minute": 30,
			"week_instance": nil, "week_interval": nil, "month_interval": nil,
			"start_date": "2026-01-05", "end_date": nil, "duration": nil,
		},
	})
	svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write(body)
	})

	entry, err := svc.GetEntryOccurrence(context.Background(), 1069479401, "2026-01-05")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	got := entry.RecurrenceSchedule.Frequency
	if got != "every_fortnight" || got.Valid() {
		t.Errorf("Frequency = %q (valid %v), want the raw unknown value", got, got.Valid())
	}
}

// An indefinite recurrence has no end date, and serializing it writes none:
// "" is neither a date nor null.
func TestRecurrenceSchedule_AnIndefiniteRecurrenceMarshalsWithoutAnEndDate(t *testing.T) {
	indefinite, err := json.Marshal(RecurrenceSchedule{Frequency: "every_day", StartDate: "2026-01-05"})
	if err != nil {
		t.Fatal(err)
	}
	if strings.Contains(string(indefinite), "end_date") {
		t.Fatalf("indefinite recurrence wrote an end date: %s", indefinite)
	}
	ending, err := json.Marshal(RecurrenceSchedule{Frequency: "every_day", StartDate: "2026-01-05", EndDate: "2026-12-31"})
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(string(ending), `"end_date":"2026-12-31"`) {
		t.Fatalf("end date lost: %s", ending)
	}
}

// TestSchedulesService_CreateEntrySendsTheTimeZone checks time_zone_name goes
// on the wire as given, and stays off it when unset.
func TestSchedulesService_CreateEntrySendsTheTimeZone(t *testing.T) {
	svc, body, _ := testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_occurrence_get.json"))

	_, err := svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:            "Standup",
		StartsAt:           "2026-03-02T15:00:00Z",
		EndsAt:             "2026-03-02T15:15:00Z",
		RecurrenceSchedule: &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryWeek},
		TimeZoneName:       "America/Chicago",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if got := (*body)["time_zone_name"]; got != "America/Chicago" {
		t.Errorf("time_zone_name = %#v, want \"America/Chicago\"", got)
	}

	svc, body, _ = testSchedulesCreateServer(t, loadSchedulesFixture(t, "entry_occurrence_get.json"))
	_, err = svc.CreateEntry(context.Background(), 12345, &CreateScheduleEntryRequest{
		Summary:  "Standup",
		StartsAt: "2026-03-02T15:00:00Z",
		EndsAt:   "2026-03-02T15:15:00Z",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if _, ok := (*body)["time_zone_name"]; ok {
		t.Errorf("time_zone_name was sent without being set: %v", *body)
	}
}

// recurringEntryRead is what bc3 answers a recurring entry's GET with: the
// SDK follows the same-origin redirect to an occurrence, which renders its own
// id beside the entry's recurrence.
func recurringEntryRead(t *testing.T) []byte {
	t.Helper()
	return patchScheduleEntryFixture(t, scheduleEntryReadBack(t), map[string]any{
		"id": 1069479499,
		"recurrence_schedule": map[string]any{
			"frequency": "every_week", "days": []int{2}, "hour": 10, "minute": 0,
			"start_date": "2022-11-01", "end_date": nil, "duration": 3600,
		},
	})
}

// A recurring entry's PUT is 302-redirected to an occurrence, a redirect no
// write follows, and its GET reads an occurrence. UpdateEntry and EditEntry
// both refuse it as a usage error after the read, before the callback runs or
// a PUT is sent, and name GetEntryOccurrence.
func TestSchedulesService_WritesRefuseARecurringRead(t *testing.T) {
	t.Run("update", func(t *testing.T) {
		recurring := recurringEntryRead(t)
		svc, reqs := testSchedulesCaptureServer(t, recurring, recurring, nil)
		_, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{Summary: strPtr("x")})
		assertUsageNoPUT(t, err, reqs)
		assertRecurringRefusal(t, err)
	})
	t.Run("edit", func(t *testing.T) {
		recurring := recurringEntryRead(t)
		svc, reqs := testSchedulesCaptureServer(t, recurring, recurring, nil)
		ran := false
		_, err := svc.EditEntry(context.Background(), 1069479400, func(*ScheduleEntryFields) error {
			ran = true
			return nil
		})
		assertUsageNoPUT(t, err, reqs)
		assertRecurringRefusal(t, err)
		if ran {
			t.Error("the edit callback ran on a recurring entry's read")
		}
	})
}

// Named as recurring, though its id differs too: ReplaceEntry would get the 302.
func assertRecurringRefusal(t *testing.T, err error) {
	t.Helper()
	sdkErr, ok := errors.AsType[*Error](err)
	if !ok {
		t.Fatalf("expected *Error, got %T: %v", err, err)
	}
	if !strings.Contains(sdkErr.Message, "recurs;") {
		t.Errorf("message = %q, want it to say the entry recurs", sdkErr.Message)
	}
	if !strings.Contains(sdkErr.Hint, "GetEntryOccurrence") {
		t.Errorf("hint = %q, want it to point at GetEntryOccurrence", sdkErr.Hint)
	}
}

// A read that answers for another entry is not the entry addressed either.
func TestSchedulesService_WritesRefuseAnotherEntrysRead(t *testing.T) {
	other := patchScheduleEntryFixture(t, scheduleEntryReadBack(t), map[string]any{"id": 1069479999})
	t.Run("update", func(t *testing.T) {
		svc, reqs := testSchedulesCaptureServer(t, other, other, nil)
		_, err := svc.UpdateEntry(context.Background(), 1069479400, &UpdateScheduleEntryRequest{Summary: strPtr("x")})
		assertUsageNoPUT(t, err, reqs)
		if sdkErr, ok := errors.AsType[*Error](err); ok && !strings.Contains(sdkErr.Hint, "ReplaceEntry") {
			t.Errorf("hint = %q, want it to point at ReplaceEntry", sdkErr.Hint)
		}
	})
	t.Run("edit", func(t *testing.T) {
		svc, reqs := testSchedulesCaptureServer(t, other, other, nil)
		_, err := svc.EditEntry(context.Background(), 1069479400, func(*ScheduleEntryFields) error { return nil })
		assertUsageNoPUT(t, err, reqs)
	})
}

// ReplaceEntry reads nothing, so it cannot see that an entry recurs. bc3
// answers a recurring entry's PUT with a 302 to an occurrence. A write's
// redirect is never followed (SPEC §13): the 302 is the caller's api_error,
// and the occurrence is never written.
func TestSchedulesService_ReplaceEntryOnARecurringEntryIsThe302(t *testing.T) {
	var methods []string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		methods = append(methods, r.Method+" "+r.URL.Path)
		if r.URL.Path == "/999/schedule_entries/1069479400.json" {
			w.Header().Set("Location", "/999/schedule_entries/1069479400/occurrences/20260605.json")
			w.WriteHeader(http.StatusFound)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(scheduleEntryReadBack(t))
	}))
	t.Cleanup(srv.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = srv.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})

	_, err := client.ForAccount("999").Schedules().ReplaceEntry(context.Background(), 1069479400,
		&ReplaceScheduleEntryRequest{StartsAt: strPtr("2026-06-01"), EndsAt: strPtr("2026-06-02")})
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeAPI {
		t.Fatalf("expected an api_error, got %T: %v", err, err)
	}
	if apiErr.HTTPStatus != http.StatusFound {
		t.Errorf("expected HTTP 302, got %d", apiErr.HTTPStatus)
	}
	if len(methods) != 1 || methods[0] != "PUT /999/schedule_entries/1069479400.json" {
		t.Errorf("expected the one PUT and no follow, got %v", methods)
	}
}

func assertUsageNoPUT(t *testing.T, err error, reqs *[]capturedScheduleRequest) {
	t.Helper()
	var sdkErr *Error
	if !errors.As(err, &sdkErr) || sdkErr.Code != CodeUsage {
		t.Fatalf("err = %v, want a usage error", err)
	}
	assertNoPUT(t, reqs)
	if len(*reqs) != 1 {
		t.Fatalf("requests = %+v, want the GET alone", *reqs)
	}
}

// Basecamp clears what a changed occurrence's request leaves out, so an unset
// field stays off the wire rather than being sent as a clear.
func TestSchedulesService_ReplaceEntryOccurrenceSendsTheChange(t *testing.T) {
	recurrence := &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyEveryOtherWeek}
	tests := map[string]struct {
		req  *ReplaceScheduleEntryOccurrenceRequest
		want map[string]any
	}{
		"this occurrence alone": {
			&ReplaceScheduleEntryOccurrenceRequest{StartsAt: "2022-11-09T10:00:00Z", EndsAt: "2022-11-09T11:00:00Z"},
			map[string]any{"starts_at": "2022-11-09T10:00:00Z", "ends_at": "2022-11-09T11:00:00Z"},
		},
		"this one and every later one": {
			&ReplaceScheduleEntryOccurrenceRequest{
				StartsAt: "2022-11-08", EndsAt: "2022-11-08", Summary: "Sync", Description: "<div>Agenda</div>",
				ParticipantIDs: []int64{1049715913}, AllDay: true, URL: "https://meet.example.com/x", Highlighted: true,
				ApplyEditsToFuture: true, RecurrenceSchedule: recurrence, RecursUntil: "2022-12-31",
			},
			map[string]any{
				"starts_at": "2022-11-08", "ends_at": "2022-11-08", "summary": "Sync", "description": "<div>Agenda</div>",
				"participant_ids": []any{float64(1049715913)}, "all_day": true, "url": "https://meet.example.com/x", "highlighted": true,
				"apply_edits_to_future": true, "recurrence_schedule": map[string]any{"frequency": "every_other_week"}, "recurs_until": "2022-12-31",
			},
		},
	}
	for name, tt := range tests {
		t.Run(name, func(t *testing.T) {
			var sent map[string]any
			svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
				if r.Method != http.MethodPut || !strings.HasPrefix(r.URL.Path, "/99999/schedule_entries/1069479401/occurrences/2022-11-08") {
					t.Errorf("sent %s %s", r.Method, r.URL.Path)
				}
				if err := json.NewDecoder(r.Body).Decode(&sent); err != nil {
					t.Error(err)
				}
				w.Header().Set("Content-Type", "application/json")
				w.Write(loadSchedulesFixture(t, "entry_get.json"))
			})

			entry, err := svc.ReplaceEntryOccurrence(context.Background(), 1069479401, "2022-11-08", tt.req)
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if entry.ID == 0 {
				t.Error("the changed entry was not decoded")
			}
			if !reflect.DeepEqual(sent, tt.want) {
				t.Errorf("sent %v, want %v", sent, tt.want)
			}
		})
	}
}

// A saved change has already split the series, so sending it again would fail
// or split it once more: one attempt, whatever the answer.
func TestSchedulesService_ReplaceEntryOccurrenceIsSentOnce(t *testing.T) {
	for _, status := range []int{http.StatusFound, http.StatusNotFound, http.StatusTooManyRequests, http.StatusServiceUnavailable} {
		requests := 0
		svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) {
			requests++
			w.Header().Set("Location", "/99999/schedule_entries/1069479401")
			w.WriteHeader(status)
		})
		_, err := svc.ReplaceEntryOccurrence(context.Background(), 1069479401, "2022-11-08",
			&ReplaceScheduleEntryOccurrenceRequest{StartsAt: "2022-11-08T10:00:00Z", EndsAt: "2022-11-08T11:00:00Z"})
		if err == nil {
			t.Errorf("%d: want an error", status)
		}
		if requests != 1 {
			t.Errorf("%d: sent %d requests, want 1", status, requests)
		}
	}
}

func TestSchedulesService_ReplaceEntryOccurrenceRefusesAnIncompleteRequest(t *testing.T) {
	svc := testSchedulesServer(t, func(w http.ResponseWriter, r *http.Request) { t.Error("a request was sent") })
	bounds := ReplaceScheduleEntryOccurrenceRequest{StartsAt: "2022-11-08T10:00:00Z", EndsAt: "2022-11-08T11:00:00Z"}
	invalid := bounds
	invalid.ApplyEditsToFuture = true
	invalid.RecurrenceSchedule = &ScheduleEntryRecurrence{Frequency: RecurrenceFrequencyCustomWeek}
	for name, call := range map[string]struct {
		date string
		req  *ReplaceScheduleEntryOccurrenceRequest
	}{
		"no date":           {"", &bounds},
		"no request":        {"2022-11-08", nil},
		"no end":            {"2022-11-08", &ReplaceScheduleEntryOccurrenceRequest{StartsAt: bounds.StartsAt}},
		"invalid recurring": {"2022-11-08", &invalid},
	} {
		_, err := svc.ReplaceEntryOccurrence(context.Background(), 1, call.date, call.req)
		var sdkErr *Error
		if !errors.As(err, &sdkErr) || sdkErr.Code != CodeUsage {
			t.Errorf("%s: err = %v, want a usage error", name, err)
		}
	}
}
