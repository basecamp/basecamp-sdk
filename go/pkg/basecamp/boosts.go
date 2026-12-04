package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// DefaultBoostLimit is the default number of boosts to return when no limit is specified.
// Matches the API's maxPageSize of 50 (from x-basecamp-pagination in the spec).
const DefaultBoostLimit = 50

// Boost represents a Basecamp boost (emoji reaction) on a recording.
type Boost struct {
	ID        int64     `json:"id"`
	Content   string    `json:"content"`
	CreatedAt time.Time `json:"created_at"`
	Booster   *Person   `json:"booster,omitempty"`
	// Recording is the boosted recording on the feeds that embed it (my/boosts).
	// It reuses the shared Parent projection, whose optional Bucket carries the
	// project context for that feed. Absent on the per-recording boosts list.
	Recording *Parent `json:"recording,omitempty"`
}

// BoostListOptions specifies options for listing boosts.
type BoostListOptions struct {
	// Limit is the maximum number of boosts to return.
	// If 0, uses DefaultBoostLimit (50). Use -1 for unlimited.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// BoostListResult contains the results from listing boosts.
type BoostListResult struct {
	// Boosts is the list of boosts returned.
	Boosts []Boost `json:"boosts"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// BoostsService handles boost operations.
type BoostsService struct {
	client *AccountClient
}

// NewBoostsService creates a new BoostsService.
func NewBoostsService(client *AccountClient) *BoostsService {
	return &BoostsService{client: client}
}

// ListRecording returns boosts on a recording.
//
// By default, returns up to 50 boosts. Use Limit: -1 for unlimited.
//
// Pagination options:
//   - Limit: maximum number of boosts to return (0 = 50, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned BoostListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *BoostsService) ListRecording(ctx context.Context, recordingID int64, opts *BoostListOptions) (result *BoostListResult, err error) {
	op := OperationInfo{
		Service: "Boosts", Operation: "ListRecording",
		ResourceType: "boost", IsMutation: false,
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

	// First page: the same request ListRecordingPage sends.
	resp, err := s.listRecordingFirst(ctx, recordingID, opts)
	if err != nil {
		return nil, err
	}

	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	boosts := []Boost{}
	if resp.JSON200 != nil {
		for _, gb := range *resp.JSON200 {
			boosts = append(boosts, boostFromGenerated(gb))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(boosts), opts.Limit, resp.HTTPResponse)
		return &BoostListResult{Boosts: boosts[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = default (50), -1 = unlimited, >0 = specific limit
	limit := DefaultBoostLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(boosts) >= limit {
		return &BoostListResult{Boosts: boosts[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(boosts), limit)}}, nil
	}

	// Follow pagination via Link headers
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(boosts), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gb generated.Boost
		if err := json.Unmarshal(raw, &gb); err != nil {
			return nil, fmt.Errorf("failed to parse boost: %w", err)
		}
		boosts = append(boosts, boostFromGenerated(gb))
	}

	return &BoostListResult{Boosts: boosts, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ListRecordingPage returns one page of what ListRecording walks: exactly one
// request, that page's items, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: ListRecording's first request,
// with this call's filters, where a positive page starts at that page (0 or
// negative pins none). A non-empty continuation (a previous Page.Next) wins: it
// is sent verbatim with its own query, and this call's filters and page are
// ignored. No item cap (Limit or a per-operation default) applies. A
// continuation that is not an absolute URL on the client's base-URL origin, or
// whose path is not the one this call's arguments build, fails with a usage
// error before any request.
func (s *BoostsService) ListRecordingPage(ctx context.Context, recordingID int64, opts *BoostListOptions, continuation string) (result *Page[Boost], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Boosts", Operation: "ListRecording",
		ResourceType: "boost", IsMutation: false,
		ResourceID: recordingID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Boost, error) {
		resp, err := s.listRecordingFirst(ctx, recordingID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, boostFromGenerated), nil
	}, decodeList(boostFromGenerated))
}

// listRecordingFirst sends the first request ListRecording and ListRecordingPage share and
// checks its status.
func (s *BoostsService) listRecordingFirst(ctx context.Context, recordingID int64, opts *BoostListOptions) (*generated.ListRecordingBoostsResponse, error) {
	var err error
	var params *generated.ListRecordingBoostsParams
	if opts != nil && opts.Page > 0 {
		var page *int32
		if page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
		params = &generated.ListRecordingBoostsParams{Page: page}
	}

	resp, err := s.client.parent.gen.ListRecordingBoostsWithResponse(ctx, s.client.accountID, recordingID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// ListEvent returns boosts on a specific event within a recording.
//
// By default, returns up to 50 boosts. Use Limit: -1 for unlimited.
//
// Pagination options:
//   - Limit: maximum number of boosts to return (0 = 50, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned BoostListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *BoostsService) ListEvent(ctx context.Context, recordingID, eventID int64, opts *BoostListOptions) (result *BoostListResult, err error) {
	op := OperationInfo{
		Service: "Boosts", Operation: "ListEvent",
		ResourceType: "boost", IsMutation: false,
		ResourceID: eventID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request ListEventPage sends.
	resp, err := s.listEventFirst(ctx, recordingID, eventID, opts)
	if err != nil {
		return nil, err
	}

	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	boosts := []Boost{}
	if resp.JSON200 != nil {
		for _, gb := range *resp.JSON200 {
			boosts = append(boosts, boostFromGenerated(gb))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(boosts), opts.Limit, resp.HTTPResponse)
		return &BoostListResult{Boosts: boosts[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = default (50), -1 = unlimited, >0 = specific limit
	limit := DefaultBoostLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(boosts) >= limit {
		return &BoostListResult{Boosts: boosts[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(boosts), limit)}}, nil
	}

	// Follow pagination via Link headers
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(boosts), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gb generated.Boost
		if err := json.Unmarshal(raw, &gb); err != nil {
			return nil, fmt.Errorf("failed to parse boost: %w", err)
		}
		boosts = append(boosts, boostFromGenerated(gb))
	}

	return &BoostListResult{Boosts: boosts, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ListEventPage returns one page of what ListEvent walks: exactly one request,
// that page's items, and a continuation for the page after it (SPEC §8
// "Single-Page Reads").
//
// An empty continuation reads the first page: ListEvent's first request, with
// this call's filters, where a positive page starts at that page (0 or negative
// pins none). A non-empty continuation (a previous Page.Next) wins: it is sent
// verbatim with its own query, and this call's filters and page are ignored. No
// item cap (Limit or a per-operation default) applies. A continuation that is
// not an absolute URL on the client's base-URL origin, or whose path is not the
// one this call's arguments build, fails with a usage error before any request.
func (s *BoostsService) ListEventPage(ctx context.Context, recordingID, eventID int64, opts *BoostListOptions, continuation string) (result *Page[Boost], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Boosts", Operation: "ListEvent",
		ResourceType: "boost", IsMutation: false,
		ResourceID: eventID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Boost, error) {
		resp, err := s.listEventFirst(ctx, recordingID, eventID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, boostFromGenerated), nil
	}, decodeList(boostFromGenerated))
}

// listEventFirst sends the first request ListEvent and ListEventPage share and
// checks its status.
func (s *BoostsService) listEventFirst(ctx context.Context, recordingID int64, eventID int64, opts *BoostListOptions) (*generated.ListEventBoostsResponse, error) {
	var err error
	var params *generated.ListEventBoostsParams
	if opts != nil && opts.Page > 0 {
		var page *int32
		if page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
		params = &generated.ListEventBoostsParams{Page: page}
	}

	resp, err := s.client.parent.gen.ListEventBoostsWithResponse(ctx, s.client.accountID, recordingID, eventID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// Get returns a boost by ID.
func (s *BoostsService) Get(ctx context.Context, boostID int64) (result *Boost, err error) {
	op := OperationInfo{
		Service: "Boosts", Operation: "Get",
		ResourceType: "boost", IsMutation: false,
		ResourceID: boostID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetBoostWithResponse(ctx, s.client.accountID, boostID)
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

	boost := boostFromGenerated(*resp.JSON200)
	return &boost, nil
}

// CreateRecording creates a boost on a recording.
// content is the emoji content for the boost.
// Returns the created boost.
func (s *BoostsService) CreateRecording(ctx context.Context, recordingID int64, content string) (result *Boost, err error) {
	op := OperationInfo{
		Service: "Boosts", Operation: "CreateRecording",
		ResourceType: "boost", IsMutation: true,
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

	if content == "" {
		err = ErrUsage("boost content is required")
		return nil, err
	}

	body := generated.CreateRecordingBoostJSONRequestBody{
		Content: content,
	}

	resp, err := s.client.parent.gen.CreateRecordingBoostWithResponse(ctx, s.client.accountID, recordingID, body)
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

	boost := boostFromGenerated(*resp.JSON201)
	return &boost, nil
}

// CreateEvent creates a boost on a specific event within a recording.
// content is the emoji content for the boost.
// Returns the created boost.
func (s *BoostsService) CreateEvent(ctx context.Context, recordingID, eventID int64, content string) (result *Boost, err error) {
	op := OperationInfo{
		Service: "Boosts", Operation: "CreateEvent",
		ResourceType: "boost", IsMutation: true,
		ResourceID: eventID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if content == "" {
		err = ErrUsage("boost content is required")
		return nil, err
	}

	body := generated.CreateEventBoostJSONRequestBody{
		Content: content,
	}

	resp, err := s.client.parent.gen.CreateEventBoostWithResponse(ctx, s.client.accountID, recordingID, eventID, body)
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

	boost := boostFromGenerated(*resp.JSON201)
	return &boost, nil
}

// Update replaces the content of a boost and returns the updated boost.
// Only the boost's creator may update it: anyone else, admins included, gets a
// forbidden error, as does the creator when comments are closed on the boosted
// recording. content is the new body of the boost; the server rejects a blank
// one with a validation error.
func (s *BoostsService) Update(ctx context.Context, boostID int64, content string) (result *Boost, err error) {
	op := OperationInfo{
		Service: "Boosts", Operation: "Update",
		ResourceType: "boost", IsMutation: true,
		ResourceID: boostID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if content == "" {
		err = ErrUsage("boost content is required")
		return nil, err
	}

	body := generated.UpdateBoostJSONRequestBody{
		Content: content,
	}

	resp, err := s.client.parent.gen.UpdateBoostWithResponse(ctx, s.client.accountID, boostID, body)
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

	boost := boostFromGenerated(*resp.JSON200)
	return &boost, nil
}

// Delete deletes a boost.
func (s *BoostsService) Delete(ctx context.Context, boostID int64) (err error) {
	op := OperationInfo{
		Service: "Boosts", Operation: "Delete",
		ResourceType: "boost", IsMutation: true,
		ResourceID: boostID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.DeleteBoostWithResponse(ctx, s.client.accountID, boostID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// boostFromGenerated converts a generated Boost to our clean Boost type.
func boostFromGenerated(gb generated.Boost) Boost {
	b := Boost{
		Content:   deref(gb.Content),
		CreatedAt: gb.CreatedAt,
	}

	b.ID = gb.Id

	if gb.Booster != nil {
		booster := personFromGenerated(*gb.Booster)
		b.Booster = &booster
	}

	if gb.Recording != nil {
		rec := Parent{
			ID:     gb.Recording.Id,
			Title:  gb.Recording.Title,
			Type:   gb.Recording.Type,
			URL:    gb.Recording.Url,
			AppURL: gb.Recording.AppUrl,
		}
		if gb.Recording.Bucket != nil {
			rec.Bucket = &Bucket{ID: gb.Recording.Bucket.Id, Name: gb.Recording.Bucket.Name, Type: gb.Recording.Bucket.Type}
		}
		b.Recording = &rec
	}

	return b
}
