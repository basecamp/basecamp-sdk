package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// DefaultEventLimit is the default number of events to return when no limit is specified.
const DefaultEventLimit = 100

// EventListOptions specifies options for listing events.
type EventListOptions struct {
	// Limit is the maximum number of events to return.
	// If 0, uses DefaultEventLimit (100). Use -1 for unlimited.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// EventListResult contains the results from listing events.
type EventListResult struct {
	// Events is the list of events returned.
	Events []Event `json:"events"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// Event represents a recording change event in Basecamp.
// An event is created any time a recording changes.
type Event struct {
	ID          int64         `json:"id"`
	RecordingID int64         `json:"recording_id"`
	Action      string        `json:"action"`
	BoostsCount int           `json:"boosts_count,omitempty"`
	BoostsURL   string        `json:"boosts_url,omitempty"`
	Details     *EventDetails `json:"details,omitempty"`
	CreatedAt   time.Time     `json:"created_at"`
	Creator     *Person       `json:"creator,omitempty"`
	// PerformedBy is the agent that carried out the action when it was
	// performed on the creator's behalf (PersonableType "Agent", or
	// "Tombstone" once the agent is deleted). Nil for actions performed
	// directly; presence is the durable signal that an agent acted.
	PerformedBy *Person `json:"performed_by,omitempty"`
}

// EventDetails contains action-specific information for an event.
type EventDetails struct {
	// AddedPersonIDs is populated for assignment_changed actions.
	AddedPersonIDs []int64 `json:"added_person_ids,omitzero"`
	// RemovedPersonIDs is populated for assignment_changed actions.
	RemovedPersonIDs []int64 `json:"removed_person_ids,omitzero"`
	// NotifiedRecipientIDs is populated for completion events.
	NotifiedRecipientIDs []int64 `json:"notified_recipient_ids,omitzero"`
}

// EventsService handles event operations.
type EventsService struct {
	client *AccountClient
}

// NewEventsService creates a new EventsService.
func NewEventsService(client *AccountClient) *EventsService {
	return &EventsService{client: client}
}

// List returns all events for a recording.
//
// By default, returns up to 100 events. Use Limit: -1 for unlimited.
//
// Pagination options:
//   - Limit: maximum number of events to return (0 = 100, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned EventListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *EventsService) List(ctx context.Context, recordingID int64, opts *EventListOptions) (result *EventListResult, err error) {
	op := OperationInfo{
		Service: "Events", Operation: "List",
		ResourceType: "event", IsMutation: false,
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

	// First page: the same request ListPage sends.
	resp, err := s.listFirst(ctx, recordingID, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	events := []Event{}
	if resp.JSON200 != nil {
		for _, ge := range *resp.JSON200 {
			events = append(events, eventFromGenerated(ge))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(events), opts.Limit, resp.HTTPResponse)
		return &EventListResult{Events: events[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = default (100), -1 = unlimited, >0 = specific limit
	limit := DefaultEventLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(events) >= limit {
		return &EventListResult{Events: events[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(events), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(events), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var ge generated.Event
		if err := json.Unmarshal(raw, &ge); err != nil {
			return nil, fmt.Errorf("failed to parse event: %w", err)
		}
		events = append(events, eventFromGenerated(ge))
	}

	return &EventListResult{Events: events, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ListPage returns one page of what List walks: exactly one request, that
// page's items, and a continuation for the page after it (SPEC §8 "Single-Page
// Reads").
//
// An empty continuation reads the first page: List's first request, with this
// call's filters, where a positive page starts at that page (0 or negative pins
// none). A non-empty continuation (a previous Page.Next) wins: it is sent
// verbatim with its own query, and this call's filters and page are ignored. No
// item cap (Limit or a per-operation default) applies. A continuation that is
// not an absolute URL on the client's base-URL origin, or whose path is not the
// one this call's arguments build, fails with a usage error before any request.
func (s *EventsService) ListPage(ctx context.Context, recordingID int64, opts *EventListOptions, continuation string) (result *Page[Event], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Events", Operation: "List",
		ResourceType: "event", IsMutation: false,
		ResourceID: recordingID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Event, error) {
		resp, err := s.listFirst(ctx, recordingID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, eventFromGenerated), nil
	}, decodeList(eventFromGenerated))
}

// listFirst sends the first request List and ListPage share and
// checks its status.
func (s *EventsService) listFirst(ctx context.Context, recordingID int64, opts *EventListOptions) (*generated.ListEventsResponse, error) {
	var err error
	// Call generated client for first page (spec-conformant - no manual path construction)
	var params *generated.ListEventsParams
	if opts != nil && opts.Page > 0 {
		var page *int32
		if page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
		params = &generated.ListEventsParams{Page: page}
	}

	resp, err := s.client.parent.gen.ListEventsWithResponse(ctx, s.client.accountID, recordingID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// eventFromGenerated converts a generated Event to our clean type.
func eventFromGenerated(ge generated.Event) Event {
	e := Event{
		RecordingID: ge.RecordingId,
		Action:      ge.Action,
		BoostsCount: int(deref(ge.BoostsCount)),
		BoostsURL:   deref(ge.BoostsUrl),
		CreatedAt:   ge.CreatedAt,
	}

	if ge.Id != 0 {
		e.ID = ge.Id
	}

	// Convert details
	// Presence is the pointer. The canonical fixture emits "details": {} for
	// events with no membership changes, and requiring a non-nil member mapped
	// that present-empty object to nil.
	if ge.Details != nil {
		e.Details = &EventDetails{
			AddedPersonIDs:       ge.Details.AddedPersonIds,
			RemovedPersonIDs:     ge.Details.RemovedPersonIds,
			NotifiedRecipientIDs: ge.Details.NotifiedRecipientIds,
		}
	}

	if ge.Creator.Id != 0 || ge.Creator.Name != "" {
		creator := personFromGenerated(ge.Creator)
		e.Creator = &creator
	}

	if ge.PerformedBy != nil {
		performer := personFromGenerated(*ge.PerformedBy)
		e.PerformedBy = &performer
	}

	return e
}
