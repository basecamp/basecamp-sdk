package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// TimesheetEntry represents a single time entry in a Basecamp timesheet report.
type TimesheetEntry struct {
	ID               int64           `json:"id"`
	Status           RecordingStatus `json:"status,omitempty"`
	VisibleToClients bool            `json:"visible_to_clients"`
	Title            string          `json:"title,omitempty"`
	InheritsStatus   bool            `json:"inherits_status"`
	Type             string          `json:"type,omitempty"`
	URL              string          `json:"url,omitempty"`
	AppURL           string          `json:"app_url,omitempty"`
	BookmarkURL      string          `json:"bookmark_url,omitempty"`
	Date             string          `json:"date"`
	Hours            string          `json:"hours"`
	Description      string          `json:"description,omitempty"`
	Creator          *Person         `json:"creator,omitempty"`
	Person           *Person         `json:"person,omitempty"`
	Parent           *Parent         `json:"parent,omitempty"`
	Bucket           *Bucket         `json:"bucket,omitempty"`
	BillableStatus   string          `json:"billable_status,omitempty"`
	CreatedAt        time.Time       `json:"created_at"`
	UpdatedAt        time.Time       `json:"updated_at"`
}

// CreateTimesheetEntryRequest specifies the parameters for creating a timesheet entry.
type CreateTimesheetEntryRequest struct {
	Date        string `json:"date"`
	Hours       string `json:"hours"`
	Description string `json:"description,omitempty"`
	PersonID    int64  `json:"person_id,omitempty"`
}

// UpdateTimesheetEntryRequest specifies the parameters for updating a timesheet entry.
type UpdateTimesheetEntryRequest struct {
	Date        string `json:"date,omitempty"`
	Hours       string `json:"hours,omitempty"`
	Description string `json:"description,omitempty"`
	PersonID    int64  `json:"person_id,omitempty"`
}

// TimesheetListResult contains the results from a timesheet report.
type TimesheetListResult struct {
	// Entries is the list of timesheet entries returned.
	Entries []TimesheetEntry `json:"entries"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// TimesheetReportOptions specifies options for timesheet reports.
//
// From, To, PersonID, PersonIDs and BucketIDs filter the account-wide Report
// only. A project's or recording's own timesheet (ProjectReport,
// RecordingReport) is its whole ledger: Basecamp reads no filter there, so
// those methods refuse them with a usage error rather than answer unfiltered.
type TimesheetReportOptions struct {
	// From is the report's first day ("2024-01-01"), sent as start_date.
	// Basecamp needs To with it and answers 400 without it. With neither, the
	// report covers the last month.
	From string
	// To is the report's last day ("2024-01-31"), sent as end_date. Basecamp
	// reads it only with From and ignores it alone.
	To string
	// PersonID filters entries to one person, sent as people_ids[] together
	// with PersonIDs.
	PersonID int64
	// PersonIDs filters entries to these people (people_ids[]). Basecamp keeps
	// only team members (not clients) the caller can see, and if none remain it
	// doesn't filter by person, so the report can be wider than asked.
	PersonIDs []int64
	// BucketIDs filters entries to these projects (bucket_ids[]). Basecamp keeps
	// only projects the caller can see, and if none remain it doesn't filter by
	// project.
	BucketIDs []int64

	// Limit is the maximum number of entries to return.
	// If 0 (default), returns all entries.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination.
	Page int
}

// TimesheetService handles timesheet report operations.
type TimesheetService struct {
	client *AccountClient
}

// NewTimesheetService creates a new TimesheetService.
func NewTimesheetService(client *AccountClient) *TimesheetService {
	return &TimesheetService{client: client}
}

// buildTimesheetParams builds query parameters for the generated client.
// Returns nil if no filters are specified to avoid serializing zero values.
func (s *TimesheetService) buildTimesheetParams(opts *TimesheetReportOptions) *generated.GetTimesheetReportParams {
	if opts == nil {
		return nil
	}

	people := opts.peopleIDs()

	// Only create params if there are actual filter values
	if opts.From == "" && opts.To == "" && len(people) == 0 && len(opts.BucketIDs) == 0 {
		return nil
	}

	params := &generated.GetTimesheetReportParams{
		StartDate: omitzero(opts.From),
		EndDate:   omitzero(opts.To),
	}
	if len(people) > 0 {
		params.PeopleIds = &people
	}
	if len(opts.BucketIDs) > 0 {
		buckets := append([]int64(nil), opts.BucketIDs...)
		params.BucketIds = &buckets
	}
	return params
}

// peopleIDs is PersonID followed by PersonIDs, zeros dropped, in a new slice.
func (o *TimesheetReportOptions) peopleIDs() []int64 {
	var ids []int64
	if o.PersonID != 0 {
		ids = append(ids, o.PersonID)
	}
	for _, id := range o.PersonIDs {
		if id != 0 {
			ids = append(ids, id)
		}
	}
	return ids
}

// ledgerFilterError refuses report filters on a ledger read (ProjectReport,
// RecordingReport), whose bc3 action reads none of them: sent, they would
// answer with every entry instead of the ones asked for.
func (o *TimesheetReportOptions) ledgerFilterError(method string) error {
	if o == nil || (o.From == "" && o.To == "" && o.PersonID == 0 && len(o.PersonIDs) == 0 && len(o.BucketIDs) == 0) {
		return nil
	}
	return ErrUsage(method + " takes no date, person or project filter: Basecamp returns the whole timesheet there; filter with Report")
}

// Report returns the account-wide timesheet report.
// This includes time entries across all projects in the account.
func (s *TimesheetService) Report(ctx context.Context, opts *TimesheetReportOptions) (result []TimesheetEntry, err error) {
	op := OperationInfo{
		Service: "Timesheet", Operation: "Report",
		ResourceType: "timesheet_entry", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	params := s.buildTimesheetParams(opts)

	resp, err := s.client.parent.gen.GetTimesheetReportWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON200 == nil {
		return nil, nil
	}

	entries := make([]TimesheetEntry, 0, len(*resp.JSON200))
	for _, ge := range *resp.JSON200 {
		entries = append(entries, timesheetEntryFromGenerated(ge))
	}

	return entries, nil
}

// ProjectReport returns the timesheet report for a specific project.
// projectID is the project (bucket) ID.
//
// Pagination options:
//   - Limit: maximum number of entries to return (0 = all)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned TimesheetListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *TimesheetService) ProjectReport(ctx context.Context, projectID int64, opts *TimesheetReportOptions) (result *TimesheetListResult, err error) {
	op := OperationInfo{
		Service: "Timesheet", Operation: "ProjectReport",
		ResourceType: "timesheet_entry", IsMutation: false,
		ProjectID: projectID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request ProjectReportPage sends.
	resp, err := s.projectReportFirst(ctx, projectID, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	entries := []TimesheetEntry{}
	if resp.JSON200 != nil {
		for _, ge := range *resp.JSON200 {
			entries = append(entries, timesheetEntryFromGenerated(ge))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(entries), opts.Limit, resp.HTTPResponse)
		return &TimesheetListResult{Entries: entries[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = all (default for timesheet entries)
	limit := 0
	if opts != nil {
		limit = opts.Limit
	}

	// Check if we already have enough items
	if limit > 0 && len(entries) >= limit {
		return &TimesheetListResult{Entries: entries[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(entries), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(entries), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var ge generated.TimesheetEntry
		if err := json.Unmarshal(raw, &ge); err != nil {
			return nil, fmt.Errorf("failed to parse timesheet entry: %w", err)
		}
		entries = append(entries, timesheetEntryFromGenerated(ge))
	}

	return &TimesheetListResult{Entries: entries, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ProjectReportPage returns one page of what ProjectReport walks: exactly one
// request, that page's items, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: ProjectReport's first request,
// which refuses a date, person or project filter with a usage error, as
// ProjectReport does, and where a positive page starts at that page (0 or
// negative pins none). A non-empty continuation (a previous Page.Next) wins: it
// is sent verbatim with its own query, and this call's filters and page are
// ignored. No item cap (Limit or a per-operation default) applies. A
// continuation that is not an absolute URL on the client's base-URL origin, or
// whose path is not the one this call's arguments build, fails with a usage
// error before any request.
func (s *TimesheetService) ProjectReportPage(ctx context.Context, projectID int64, opts *TimesheetReportOptions, continuation string) (result *Page[TimesheetEntry], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Timesheet", Operation: "ProjectReport",
		ResourceType: "timesheet_entry", IsMutation: false,
		ProjectID: projectID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []TimesheetEntry, error) {
		resp, err := s.projectReportFirst(ctx, projectID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, timesheetEntryFromGenerated), nil
	}, decodeList(timesheetEntryFromGenerated))
}

// projectReportFirst sends the first request ProjectReport and ProjectReportPage share and
// checks its status.
func (s *TimesheetService) projectReportFirst(ctx context.Context, projectID int64, opts *TimesheetReportOptions) (*generated.GetProjectTimesheetResponse, error) {
	var err error
	// A continuation resumes the read without the call's options (SPEC section 8
	// step 2d), so a probe for one doesn't refuse them.
	if !probingPath(ctx) {
		if err = opts.ledgerFilterError("Timesheet().ProjectReport"); err != nil {
			return nil, err
		}
	}
	var params *generated.GetProjectTimesheetParams
	if opts != nil {
		params = &generated.GetProjectTimesheetParams{}
		if opts.Page > 0 {
			var page *int32
			if page, err = pageParam(ctx, opts.Page); err != nil {
				return nil, err
			}
			params.Page = page
		}
	}

	resp, err := s.client.parent.gen.GetProjectTimesheetWithResponse(ctx, s.client.accountID, projectID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// RecordingReport returns the timesheet report for a specific recording.
// recordingID is the recording ID (e.g., a todo).
//
// Pagination options:
//   - Limit: maximum number of entries to return (0 = all)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned TimesheetListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *TimesheetService) RecordingReport(ctx context.Context, recordingID int64, opts *TimesheetReportOptions) (result *TimesheetListResult, err error) {
	op := OperationInfo{
		Service: "Timesheet", Operation: "RecordingReport",
		ResourceType: "timesheet_entry", IsMutation: false,
		ResourceID: recordingID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request RecordingReportPage sends.
	resp, err := s.recordingReportFirst(ctx, recordingID, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	entries := []TimesheetEntry{}
	if resp.JSON200 != nil {
		for _, ge := range *resp.JSON200 {
			entries = append(entries, timesheetEntryFromGenerated(ge))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(entries), opts.Limit, resp.HTTPResponse)
		return &TimesheetListResult{Entries: entries[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = all (default for timesheet entries)
	limit := 0
	if opts != nil {
		limit = opts.Limit
	}

	// Check if we already have enough items
	if limit > 0 && len(entries) >= limit {
		return &TimesheetListResult{Entries: entries[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(entries), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(entries), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var ge generated.TimesheetEntry
		if err := json.Unmarshal(raw, &ge); err != nil {
			return nil, fmt.Errorf("failed to parse timesheet entry: %w", err)
		}
		entries = append(entries, timesheetEntryFromGenerated(ge))
	}

	return &TimesheetListResult{Entries: entries, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// RecordingReportPage returns one page of what RecordingReport walks: exactly
// one request, that page's items, and a continuation for the page after it
// (SPEC §8 "Single-Page Reads").
//
// An empty continuation reads the first page: RecordingReport's first request,
// which refuses a date, person or project filter with a usage error, as
// RecordingReport does, and where a positive page starts at that page (0 or
// negative pins none). A non-empty continuation (a previous Page.Next) wins: it
// is sent verbatim with its own query, and this call's filters and page are
// ignored. No item cap (Limit or a per-operation default) applies. A
// continuation that is not an absolute URL on the client's base-URL origin, or
// whose path is not the one this call's arguments build, fails with a usage
// error before any request.
func (s *TimesheetService) RecordingReportPage(ctx context.Context, recordingID int64, opts *TimesheetReportOptions, continuation string) (result *Page[TimesheetEntry], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Timesheet", Operation: "RecordingReport",
		ResourceType: "timesheet_entry", IsMutation: false,
		ResourceID: recordingID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []TimesheetEntry, error) {
		resp, err := s.recordingReportFirst(ctx, recordingID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, timesheetEntryFromGenerated), nil
	}, decodeList(timesheetEntryFromGenerated))
}

// recordingReportFirst sends the first request RecordingReport and RecordingReportPage share and
// checks its status.
func (s *TimesheetService) recordingReportFirst(ctx context.Context, recordingID int64, opts *TimesheetReportOptions) (*generated.GetRecordingTimesheetResponse, error) {
	var err error
	// A continuation resumes the read without the call's options (SPEC section 8
	// step 2d), so a probe for one doesn't refuse them.
	if !probingPath(ctx) {
		if err = opts.ledgerFilterError("Timesheet().RecordingReport"); err != nil {
			return nil, err
		}
	}
	var params *generated.GetRecordingTimesheetParams
	if opts != nil {
		params = &generated.GetRecordingTimesheetParams{}
		if opts.Page > 0 {
			var page *int32
			if page, err = pageParam(ctx, opts.Page); err != nil {
				return nil, err
			}
			params.Page = page
		}
	}

	resp, err := s.client.parent.gen.GetRecordingTimesheetWithResponse(ctx, s.client.accountID, recordingID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// Get returns a single timesheet entry.
func (s *TimesheetService) Get(ctx context.Context, entryID int64) (result *TimesheetEntry, err error) {
	op := OperationInfo{
		Service: "Timesheet", Operation: "Get",
		ResourceType: "timesheet_entry", IsMutation: false,
		ResourceID: entryID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetTimesheetEntryWithResponse(ctx, s.client.accountID, entryID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON200 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	entry := timesheetEntryFromGenerated(*resp.JSON200)
	return &entry, nil
}

// Create creates a timesheet entry on a recording.
func (s *TimesheetService) Create(ctx context.Context, recordingID int64, req *CreateTimesheetEntryRequest) (result *TimesheetEntry, err error) {
	op := OperationInfo{
		Service: "Timesheet", Operation: "Create",
		ResourceType: "timesheet_entry", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req.Date == "" {
		err = ErrUsage("timesheet entry date is required")
		return nil, err
	}
	if req.Hours == "" {
		err = ErrUsage("timesheet entry hours is required")
		return nil, err
	}

	date, err := requestDate("timesheet entry date", req.Date)
	if err != nil {
		return nil, err
	}

	body := generated.CreateTimesheetEntryJSONRequestBody{
		Date:        date,
		Hours:       req.Hours,
		Description: omitzero(req.Description),
	}
	if req.PersonID != 0 {
		body.PersonId = &req.PersonID
	}

	resp, err := s.client.parent.gen.CreateTimesheetEntryWithResponse(ctx, s.client.accountID, recordingID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON201 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	entry := timesheetEntryFromGenerated(*resp.JSON201)
	return &entry, nil
}

// Update updates an existing timesheet entry.
func (s *TimesheetService) Update(ctx context.Context, entryID int64, req *UpdateTimesheetEntryRequest) (result *TimesheetEntry, err error) {
	op := OperationInfo{
		Service: "Timesheet", Operation: "Update",
		ResourceType: "timesheet_entry", IsMutation: true,
		ResourceID: entryID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	body := generated.UpdateTimesheetEntryJSONRequestBody{}
	if body.Date, err = optionalRequestDate("timesheet entry date", req.Date); err != nil {
		return nil, err
	}
	if req.Hours != "" {
		body.Hours = &req.Hours
	}
	if req.Description != "" {
		body.Description = &req.Description
	}
	if req.PersonID != 0 {
		body.PersonId = &req.PersonID
	}

	resp, err := s.client.parent.gen.UpdateTimesheetEntryWithResponse(ctx, s.client.accountID, entryID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON200 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	entry := timesheetEntryFromGenerated(*resp.JSON200)
	return &entry, nil
}

// Destroy permanently deletes a timesheet entry. It cannot be undone: the entry
// never appears in the trash and cannot be restored. It is the only way to
// remove a timesheet entry — bc3 refuses Recordings().Trash and
// Recordings().Archive with 403 for every timesheet entry. The API answers 403
// when the caller may not remove the entry.
func (s *TimesheetService) Destroy(ctx context.Context, entryID int64) (err error) {
	op := OperationInfo{
		Service: "Timesheet", Operation: "Destroy",
		ResourceType: "timesheet_entry", IsMutation: true,
		ResourceID: entryID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.DestroyTimesheetEntryWithResponse(ctx, s.client.accountID, entryID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// timesheetEntryFromGenerated converts a generated TimesheetEntry to our clean type.
func timesheetEntryFromGenerated(ge generated.TimesheetEntry) TimesheetEntry {
	e := TimesheetEntry{
		Status:           ge.Status,
		VisibleToClients: ge.VisibleToClients,
		Title:            ge.Title,
		InheritsStatus:   ge.InheritsStatus,
		Type:             ge.Type,
		URL:              ge.Url,
		AppURL:           ge.AppUrl,
		BookmarkURL:      deref(ge.BookmarkUrl),
		Date:             dateString(ge.Date),
		Hours:            deref(ge.Hours),
		Description:      deref(ge.Description),
		CreatedAt:        ge.CreatedAt,
		UpdatedAt:        ge.UpdatedAt,
	}

	if ge.Id != 0 {
		e.ID = ge.Id
	}

	if ge.Creator.Id != 0 || ge.Creator.Name != "" {
		creator := personFromGenerated(ge.Creator)
		e.Creator = &creator
	}

	if ge.Person != nil {
		person := personFromGenerated(*ge.Person)
		e.Person = &person
	}

	if ge.Parent.Id != 0 || ge.Parent.Title != "" {
		e.Parent = &Parent{
			ID:     ge.Parent.Id,
			Title:  ge.Parent.Title,
			Type:   ge.Parent.Type,
			URL:    ge.Parent.Url,
			AppURL: ge.Parent.AppUrl,
		}
	}

	if ge.Bucket.Id != 0 || ge.Bucket.Name != "" {
		e.Bucket = &Bucket{
			ID:   ge.Bucket.Id,
			Name: ge.Bucket.Name,
			Type: ge.Bucket.Type,
		}
	}

	return e
}
