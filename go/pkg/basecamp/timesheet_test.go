package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"slices"
	"testing"
)

// timesheetTestEntryID is the member ID used by the Destroy tests. Timesheet
// entries are addressed flat off the account, so the ID lands in the only path
// slot after the account — a bucket-scoped regression would move it.
const timesheetTestEntryID = int64(9007199254741099)

// testTimesheetServer creates an httptest.Server and a TimesheetService wired to it.
func testTimesheetServer(t *testing.T, handler http.HandlerFunc) *TimesheetService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("12345")
	return account.Timesheet()
}

func timesheetFixturesDir() string {
	return filepath.Join("..", "..", "..", "spec", "fixtures", "timesheet")
}

func loadTimesheetFixture(t *testing.T, name string) []byte {
	t.Helper()
	path := filepath.Join(timesheetFixturesDir(), name)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func TestTimesheetEntry_UnmarshalReport(t *testing.T) {
	data := loadTimesheetFixture(t, "report.json")

	var entries []TimesheetEntry
	if err := json.Unmarshal(data, &entries); err != nil {
		t.Fatalf("failed to unmarshal report.json: %v", err)
	}

	if len(entries) != 3 {
		t.Errorf("expected 3 entries, got %d", len(entries))
	}

	// Verify first entry
	e1 := entries[0]
	if e1.ID != 9007199254741001 {
		t.Errorf("expected ID 9007199254741001, got %d", e1.ID)
	}
	if e1.Date != "2024-01-15" {
		t.Errorf("expected date '2024-01-15', got %q", e1.Date)
	}
	if e1.Hours != "2.5" {
		t.Errorf("expected hours '2.5', got %q", e1.Hours)
	}
	if e1.Description != "Worked on project setup and initial planning" {
		t.Errorf("unexpected description: %q", e1.Description)
	}
	if e1.BillableStatus != "billable" {
		t.Errorf("expected billable_status 'billable', got %q", e1.BillableStatus)
	}

	// Verify creator
	if e1.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if e1.Creator.ID != 1049715914 {
		t.Errorf("expected Creator.ID 1049715914, got %d", e1.Creator.ID)
	}
	if e1.Creator.Name != "Victor Cooper" {
		t.Errorf("expected Creator.Name 'Victor Cooper', got %q", e1.Creator.Name)
	}

	// Verify parent (todo)
	if e1.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if e1.Parent.ID != 1069479345 {
		t.Errorf("expected Parent.ID 1069479345, got %d", e1.Parent.ID)
	}
	if e1.Parent.Title != "Design homepage mockups" {
		t.Errorf("expected Parent.Title 'Design homepage mockups', got %q", e1.Parent.Title)
	}
	if e1.Parent.Type != "Todo" {
		t.Errorf("expected Parent.Type 'Todo', got %q", e1.Parent.Type)
	}

	// Verify bucket
	if e1.Bucket == nil {
		t.Fatal("expected Bucket to be non-nil")
	}
	if e1.Bucket.ID != 2085958499 {
		t.Errorf("expected Bucket.ID 2085958499, got %d", e1.Bucket.ID)
	}
	if e1.Bucket.Name != "The Leto Laptop" {
		t.Errorf("expected Bucket.Name 'The Leto Laptop', got %q", e1.Bucket.Name)
	}

	// Verify timestamps are parsed
	if e1.CreatedAt.IsZero() {
		t.Error("expected CreatedAt to be non-zero")
	}
	if e1.UpdatedAt.IsZero() {
		t.Error("expected UpdatedAt to be non-zero")
	}

	// Verify second entry with different creator
	e2 := entries[1]
	if e2.ID != 9007199254741002 {
		t.Errorf("expected ID 9007199254741002, got %d", e2.ID)
	}
	if e2.Hours != "4.0" {
		t.Errorf("expected hours '4.0', got %q", e2.Hours)
	}
	if e2.Creator == nil {
		t.Fatal("expected Creator to be non-nil for second entry")
	}
	if e2.Creator.Name != "Annie Bryan" {
		t.Errorf("expected Creator.Name 'Annie Bryan', got %q", e2.Creator.Name)
	}
	// Verify creator with company
	if e2.Creator.Company == nil {
		t.Fatal("expected Creator.Company to be non-nil for second entry")
	}
	if e2.Creator.Company.Name != "Honcho Design" {
		t.Errorf("expected Creator.Company.Name 'Honcho Design', got %q", e2.Creator.Company.Name)
	}

	// Verify third entry has non_billable status
	e3 := entries[2]
	if e3.BillableStatus != "non_billable" {
		t.Errorf("expected billable_status 'non_billable', got %q", e3.BillableStatus)
	}
	// Third entry is for a different project
	if e3.Bucket == nil {
		t.Fatal("expected Bucket to be non-nil for third entry")
	}
	if e3.Bucket.ID != 2085958500 {
		t.Errorf("expected Bucket.ID 2085958500, got %d", e3.Bucket.ID)
	}
}

func TestTimesheetEntry_UnmarshalProjectReport(t *testing.T) {
	data := loadTimesheetFixture(t, "project_report.json")

	var entries []TimesheetEntry
	if err := json.Unmarshal(data, &entries); err != nil {
		t.Fatalf("failed to unmarshal project_report.json: %v", err)
	}

	if len(entries) != 2 {
		t.Errorf("expected 2 entries, got %d", len(entries))
	}

	// All entries should be for the same project
	for i, e := range entries {
		if e.Bucket == nil {
			t.Fatalf("entry %d: expected Bucket to be non-nil", i)
		}
		if e.Bucket.ID != 2085958499 {
			t.Errorf("entry %d: expected Bucket.ID 2085958499, got %d", i, e.Bucket.ID)
		}
	}
}

func TestTimesheetEntry_UnmarshalRecordingReport(t *testing.T) {
	data := loadTimesheetFixture(t, "recording_report.json")

	var entries []TimesheetEntry
	if err := json.Unmarshal(data, &entries); err != nil {
		t.Fatalf("failed to unmarshal recording_report.json: %v", err)
	}

	if len(entries) != 1 {
		t.Errorf("expected 1 entry, got %d", len(entries))
	}

	// Verify the single entry
	e := entries[0]
	if e.ID != 9007199254741001 {
		t.Errorf("expected ID 9007199254741001, got %d", e.ID)
	}
	if e.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if e.Parent.ID != 1069479345 {
		t.Errorf("expected Parent.ID 1069479345, got %d", e.Parent.ID)
	}
}

func TestTimesheetEntry_UnmarshalGet(t *testing.T) {
	data := loadTimesheetFixture(t, "get.json")

	var entry TimesheetEntry
	if err := json.Unmarshal(data, &entry); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	if entry.ID != 9007199254741099 {
		t.Errorf("expected ID 9007199254741099, got %d", entry.ID)
	}
	if entry.Date != "2024-05-16" {
		t.Errorf("expected date '2024-05-16', got %q", entry.Date)
	}
	if entry.Hours != "1:30" {
		t.Errorf("expected hours '1:30', got %q", entry.Hours)
	}
	if entry.Description != "Client meeting prep" {
		t.Errorf("expected description 'Client meeting prep', got %q", entry.Description)
	}
	if entry.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if entry.Creator.Name != "Victor Cooper" {
		t.Errorf("expected Creator.Name 'Victor Cooper', got %q", entry.Creator.Name)
	}
	if entry.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if entry.Parent.Type != "Todo" {
		t.Errorf("expected Parent.Type 'Todo', got %q", entry.Parent.Type)
	}
	if entry.Bucket == nil {
		t.Fatal("expected Bucket to be non-nil")
	}
	if entry.Bucket.Name != "The Leto Laptop" {
		t.Errorf("expected Bucket.Name 'The Leto Laptop', got %q", entry.Bucket.Name)
	}
	if entry.Person == nil {
		t.Fatal("expected Person to be non-nil")
	}
	if entry.Person.ID != 1049715914 {
		t.Errorf("expected Person.ID 1049715914, got %d", entry.Person.ID)
	}
	if entry.Person.Name != "Victor Cooper" {
		t.Errorf("expected Person.Name 'Victor Cooper', got %q", entry.Person.Name)
	}
}

func TestCreateTimesheetEntryRequest_Marshal(t *testing.T) {
	req := CreateTimesheetEntryRequest{
		Date:        "2024-05-16",
		Hours:       "1:30",
		Description: "Client meeting prep",
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateTimesheetEntryRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["date"] != "2024-05-16" {
		t.Errorf("expected date '2024-05-16', got %v", data["date"])
	}
	if data["hours"] != "1:30" {
		t.Errorf("expected hours '1:30', got %v", data["hours"])
	}
	if data["description"] != "Client meeting prep" {
		t.Errorf("expected description 'Client meeting prep', got %v", data["description"])
	}
}

func TestCreateTimesheetEntryRequest_MarshalMinimal(t *testing.T) {
	req := CreateTimesheetEntryRequest{
		Date:  "2024-05-16",
		Hours: "2.0",
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateTimesheetEntryRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["date"] != "2024-05-16" {
		t.Errorf("expected date '2024-05-16', got %v", data["date"])
	}
	if data["hours"] != "2.0" {
		t.Errorf("expected hours '2.0', got %v", data["hours"])
	}
	if _, ok := data["description"]; ok {
		t.Error("expected description to be omitted")
	}
	if _, ok := data["person_id"]; ok {
		t.Error("expected person_id to be omitted")
	}
}

func TestCreateTimesheetEntryRequest_FromFixture(t *testing.T) {
	data := loadTimesheetFixture(t, "create-request.json")

	var req CreateTimesheetEntryRequest
	if err := json.Unmarshal(data, &req); err != nil {
		t.Fatalf("failed to unmarshal create-request.json: %v", err)
	}

	if req.Date != "2024-05-16" {
		t.Errorf("expected date '2024-05-16', got %q", req.Date)
	}
	if req.Hours != "1:30" {
		t.Errorf("expected hours '1:30', got %q", req.Hours)
	}
	if req.Description != "Client meeting prep" {
		t.Errorf("expected description 'Client meeting prep', got %q", req.Description)
	}
}

func TestTimesheetEntry_UnmarshalCreateResponse(t *testing.T) {
	data := loadTimesheetFixture(t, "create-response.json")

	var entry TimesheetEntry
	if err := json.Unmarshal(data, &entry); err != nil {
		t.Fatalf("failed to unmarshal create-response.json: %v", err)
	}

	if entry.ID != 9007199254741099 {
		t.Errorf("expected ID 9007199254741099, got %d", entry.ID)
	}
	if entry.Date != "2024-05-16" {
		t.Errorf("expected date '2024-05-16', got %q", entry.Date)
	}
	if entry.Hours != "1:30" {
		t.Errorf("expected hours '1:30', got %q", entry.Hours)
	}
	if entry.Description != "Client meeting prep" {
		t.Errorf("expected description 'Client meeting prep', got %q", entry.Description)
	}
	if entry.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if entry.Creator.ID != 1049715914 {
		t.Errorf("expected Creator.ID 1049715914, got %d", entry.Creator.ID)
	}
	if entry.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if entry.Parent.ID != 1069479345 {
		t.Errorf("expected Parent.ID 1069479345, got %d", entry.Parent.ID)
	}
	if entry.Bucket == nil {
		t.Fatal("expected Bucket to be non-nil")
	}
	if entry.Bucket.ID != 2085958499 {
		t.Errorf("expected Bucket.ID 2085958499, got %d", entry.Bucket.ID)
	}
	if entry.CreatedAt.IsZero() {
		t.Error("expected CreatedAt to be non-zero")
	}
	if entry.Person == nil {
		t.Fatal("expected Person to be non-nil")
	}
	if entry.Person.ID != 1049715914 {
		t.Errorf("expected Person.ID 1049715914, got %d", entry.Person.ID)
	}
}

func TestUpdateTimesheetEntryRequest_Marshal(t *testing.T) {
	req := UpdateTimesheetEntryRequest{
		Hours:       "2.5",
		Description: "Updated description",
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal UpdateTimesheetEntryRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["hours"] != "2.5" {
		t.Errorf("expected hours '2.5', got %v", data["hours"])
	}
	if data["description"] != "Updated description" {
		t.Errorf("expected description 'Updated description', got %v", data["description"])
	}
	// date and person_id should be omitted
	if _, ok := data["date"]; ok {
		t.Error("expected date to be omitted")
	}
	if _, ok := data["person_id"]; ok {
		t.Error("expected person_id to be omitted")
	}
}

func TestUpdateTimesheetEntryRequest_FromFixture(t *testing.T) {
	data := loadTimesheetFixture(t, "update-request.json")

	var req UpdateTimesheetEntryRequest
	if err := json.Unmarshal(data, &req); err != nil {
		t.Fatalf("failed to unmarshal update-request.json: %v", err)
	}

	if req.Hours != "2.5" {
		t.Errorf("expected hours '2.5', got %q", req.Hours)
	}
	if req.Description != "Updated description" {
		t.Errorf("expected description 'Updated description', got %q", req.Description)
	}
}

func TestTimesheetEntry_UnmarshalUpdateResponse(t *testing.T) {
	data := loadTimesheetFixture(t, "update-response.json")

	var entry TimesheetEntry
	if err := json.Unmarshal(data, &entry); err != nil {
		t.Fatalf("failed to unmarshal update-response.json: %v", err)
	}

	if entry.ID != 9007199254741099 {
		t.Errorf("expected ID 9007199254741099, got %d", entry.ID)
	}
	if entry.Hours != "2.5" {
		t.Errorf("expected hours '2.5', got %q", entry.Hours)
	}
	if entry.Description != "Updated description" {
		t.Errorf("expected description 'Updated description', got %q", entry.Description)
	}
	if entry.UpdatedAt.IsZero() {
		t.Error("expected UpdatedAt to be non-zero")
	}
	if entry.Person == nil {
		t.Fatal("expected Person to be non-nil")
	}
	if entry.Person.ID != 1049715914 {
		t.Errorf("expected Person.ID 1049715914, got %d", entry.Person.ID)
	}
}

func TestTimesheetReportOptions_BuildTimesheetParams(t *testing.T) {
	service := &TimesheetService{}

	tests := []struct {
		name            string
		opts            *TimesheetReportOptions
		expectNil       bool
		expectedStart   string
		expectedEnd     string
		expectedPeople  []int64
		expectedBuckets []int64
	}{
		{
			name:      "nil options",
			opts:      nil,
			expectNil: true,
		},
		{
			name:      "paging only",
			opts:      &TimesheetReportOptions{Limit: 5, Page: 2},
			expectNil: true,
		},
		{
			name:          "from only",
			opts:          &TimesheetReportOptions{From: "2024-01-01"},
			expectedStart: "2024-01-01",
		},
		{
			name:        "to only",
			opts:        &TimesheetReportOptions{To: "2024-01-31"},
			expectedEnd: "2024-01-31",
		},
		{
			name:           "person_id only",
			opts:           &TimesheetReportOptions{PersonID: 1049715914},
			expectedPeople: []int64{1049715914},
		},
		{
			name:           "PersonID and PersonIDs merge, zeros dropped",
			opts:           &TimesheetReportOptions{PersonID: 1, PersonIDs: []int64{2, 0, 3}},
			expectedPeople: []int64{1, 2, 3},
		},
		{
			name:            "bucket ids",
			opts:            &TimesheetReportOptions{BucketIDs: []int64{10, 11}},
			expectedBuckets: []int64{10, 11},
		},
		{
			name:            "all options",
			opts:            &TimesheetReportOptions{From: "2024-01-01", To: "2024-01-31", PersonID: 1049715914, BucketIDs: []int64{10}},
			expectedStart:   "2024-01-01",
			expectedEnd:     "2024-01-31",
			expectedPeople:  []int64{1049715914},
			expectedBuckets: []int64{10},
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			result := service.buildTimesheetParams(tt.opts)
			if tt.expectNil {
				if result != nil {
					t.Errorf("expected nil, got %+v", result)
				}
				return
			}
			if result == nil {
				t.Fatal("expected non-nil params")
			}
			// Assert PRESENCE, not just the dereferenced value: the table uses
			// zero values to mean "not provided", so a field wrongly SENT as
			// empty would pass a value-only check. An unset field must be nil.
			assertStrParam(t, "StartDate", result.StartDate, tt.expectedStart)
			assertStrParam(t, "EndDate", result.EndDate, tt.expectedEnd)
			assertIDsParam(t, "PeopleIds", result.PeopleIds, tt.expectedPeople)
			assertIDsParam(t, "BucketIds", result.BucketIds, tt.expectedBuckets)
		})
	}
}

func assertIDsParam(t *testing.T, name string, got *[]int64, want []int64) {
	t.Helper()
	switch {
	case len(want) == 0:
		if got != nil {
			t.Errorf("expected %s to be omitted, got %v", name, *got)
		}
	case got == nil:
		t.Errorf("expected %s %v, got omitted", name, want)
	case !slices.Equal(*got, want):
		t.Errorf("expected %s %v, got %v", name, want, *got)
	}
}

// bc3's Reports::TimesheetsController reads start_date/end_date and
// permit(bucket_ids: [], people_ids: []); it never read from, to or person_id.
func TestTimesheetService_Report_SendsTheNamesBC3Reads(t *testing.T) {
	var got url.Values
	var gotPath string
	svc := testTimesheetServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotPath, got = r.URL.Path, r.URL.Query()
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte("[]"))
	})

	_, err := svc.Report(context.Background(), &TimesheetReportOptions{
		From: "2024-01-01", To: "2024-01-31",
		PersonID: 7, PersonIDs: []int64{8},
		BucketIDs: []int64{100, 101},
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if gotPath != "/12345/reports/timesheet.json" {
		t.Errorf("unexpected path %s", gotPath)
	}
	for key, want := range map[string][]string{
		"start_date":   {"2024-01-01"},
		"end_date":     {"2024-01-31"},
		"people_ids[]": {"7", "8"},
		"bucket_ids[]": {"100", "101"},
	} {
		if !slices.Equal(got[key], want) {
			t.Errorf("query %s = %v, want %v (full query %v)", key, got[key], want, got)
		}
	}
	for _, phantom := range []string{"from", "to", "person_id", "people_ids", "bucket_ids", "bucket_id"} {
		if got.Has(phantom) {
			t.Errorf("query carries %s, which bc3 does not read: %v", phantom, got)
		}
	}
}

func TestTimesheetService_Report_NoFiltersSendsNoQuery(t *testing.T) {
	requests := 0
	var rawQuery string
	svc := testTimesheetServer(t, func(w http.ResponseWriter, r *http.Request) {
		requests++
		rawQuery = r.URL.RawQuery
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte("[]"))
	})

	if _, err := svc.Report(context.Background(), nil); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if requests != 1 {
		t.Fatalf("expected one request, got %d", requests)
	}
	if rawQuery != "" {
		t.Errorf("expected no query, got %q", rawQuery)
	}
}

func TestTimesheetService_Report_BadRequest(t *testing.T) {
	// start_date without end_date: params.require raises ParameterMissing, a
	// 400 (an unparseable date is the controller's bodiless head :bad_request).
	// This pins the status mapping and the start-only query, not a body.
	var rawQuery string
	svc := testTimesheetServer(t, func(w http.ResponseWriter, r *http.Request) {
		rawQuery = r.URL.RawQuery
		w.WriteHeader(http.StatusBadRequest)
	})

	_, err := svc.Report(context.Background(), &TimesheetReportOptions{From: "2024-01-01"})
	if rawQuery != "start_date=2024-01-01" {
		t.Errorf("expected only start_date sent, got %q", rawQuery)
	}
	apiErr, ok := errors.AsType[*Error](err)
	if !ok {
		t.Fatalf("expected *Error, got %T: %v", err, err)
	}
	if apiErr.HTTPStatus != http.StatusBadRequest {
		t.Errorf("expected HTTPStatus 400, got %d", apiErr.HTTPStatus)
	}
}

// The project and recording ledgers read no filter param, so a filter given
// to them would be silently dropped. They refuse it before any request.
func TestTimesheetService_LedgersRefuseFilters(t *testing.T) {
	requests := 0
	svc := testTimesheetServer(t, func(w http.ResponseWriter, r *http.Request) {
		requests++
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte("[]"))
	})
	ctx := context.Background()

	filters := []*TimesheetReportOptions{
		{From: "2024-01-01"},
		{To: "2024-01-31"},
		{PersonID: 7},
		{PersonIDs: []int64{7}},
		{BucketIDs: []int64{100}},
	}
	for _, opts := range filters {
		_, perr := svc.ProjectReport(ctx, 100, opts)
		_, rerr := svc.RecordingReport(ctx, 200, opts)
		for _, err := range []error{perr, rerr} {
			apiErr, ok := errors.AsType[*Error](err)
			if !ok || apiErr.Code != CodeUsage {
				t.Errorf("opts %+v: expected a usage error, got %v", *opts, err)
			}
		}
	}
	if requests != 0 {
		t.Errorf("a refused filter must not reach the wire; %d requests made", requests)
	}

	// Paging alone is still fine.
	if _, err := svc.ProjectReport(ctx, 100, &TimesheetReportOptions{Limit: 5}); err != nil {
		t.Errorf("ProjectReport with only Limit: %v", err)
	}
	if _, err := svc.RecordingReport(ctx, 200, nil); err != nil {
		t.Errorf("RecordingReport with nil options: %v", err)
	}
}

func TestTimesheetService_Destroy(t *testing.T) {
	var gotMethod, gotPath string
	svc := testTimesheetServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		w.WriteHeader(http.StatusNoContent)
	})

	if err := svc.Destroy(context.Background(), timesheetTestEntryID); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if gotMethod != http.MethodDelete {
		t.Errorf("expected method %s, got %s", http.MethodDelete, gotMethod)
	}
	// Flat, account-scoped member route — NOT /12345/buckets/<id>/...
	if want := "/12345/timesheet_entries/9007199254741099.json"; gotPath != want {
		t.Errorf("expected path %s, got %s", want, gotPath)
	}
}

func TestTimesheetService_Destroy_Forbidden(t *testing.T) {
	// bc3's Timesheets::EntriesController#destroy answers head :forbidden when
	// Current.person.can_archive_or_trash? is false.
	svc := testTimesheetServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		_, _ = w.Write([]byte(`{"error":"You are not allowed to trash this entry"}`))
	})

	err := svc.Destroy(context.Background(), timesheetTestEntryID)
	if err == nil {
		t.Fatal("expected error for 403")
	}
	apiErr, ok := errors.AsType[*Error](err)
	if !ok {
		t.Fatalf("expected *Error, got %T: %v", err, err)
	}
	// Discriminating: every failure path here yields *Error, so assert the
	// forbidden classification itself, not merely the type.
	if apiErr.Code != CodeForbidden {
		t.Errorf("expected code %q, got %q", CodeForbidden, apiErr.Code)
	}
	if apiErr.HTTPStatus != 403 {
		t.Errorf("expected HTTPStatus 403, got %d", apiErr.HTTPStatus)
	}
	if apiErr.Message != "You are not allowed to trash this entry" {
		t.Errorf("expected the server's message, got %q", apiErr.Message)
	}
	if apiErr.Retryable {
		t.Error("expected a 403 to be non-retryable")
	}
}

// assertStrParam checks an optional string query param: an empty expectation
// means the field must be omitted (nil), not sent as an empty string.
func assertStrParam(t *testing.T, name string, got *string, want string) {
	t.Helper()
	switch {
	case want == "":
		if got != nil {
			t.Errorf("expected %s to be omitted, got %q", name, *got)
		}
	case got == nil:
		t.Errorf("expected %s %q, got omitted", name, want)
	case *got != want:
		t.Errorf("expected %s %q, got %q", name, want, *got)
	}
}
