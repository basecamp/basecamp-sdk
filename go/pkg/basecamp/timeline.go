package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"slices"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
	"github.com/basecamp/basecamp-sdk/go/pkg/types"
)

// DefaultTimelineLimit is the default number of timeline events to return when no limit is specified.
const DefaultTimelineLimit = 100

// TimelineEvent represents an activity event in the timeline.
type TimelineEvent struct {
	ID int64 `json:"id"`
	// CreatedAt is optional — nil means the API did not send it. A value type
	// here would fabricate 0001-01-01T00:00:00Z for an absent timestamp, which
	// no consumer can tell from a real one.
	CreatedAt *time.Time `json:"created_at,omitempty"`
	// Kind is an open, non-exhaustive vocabulary (BC3 adds new kinds over time);
	// treat unrecognized values as valid. Common values include message_created,
	// todo_created, todo_completed, upload_created, schedule_entry_created,
	// chat_transcript_rollup, dock_created, and project_access_changed.
	Kind              string  `json:"kind"`
	ParentRecordingID int64   `json:"parent_recording_id"`
	URL               string  `json:"url"`
	AppURL            string  `json:"app_url"`
	Creator           *Person `json:"creator,omitempty"`
	Action            string  `json:"action"`
	Target            string  `json:"target"`
	Title             string  `json:"title"`
	SummaryExcerpt    string  `json:"summary_excerpt"`
	// AvatarsSample holds avatar URLs of participants, populated for
	// chat_transcript_rollup events and empty otherwise.
	AvatarsSample []string `json:"avatars_sample,omitzero"`
	Bucket        *Bucket  `json:"bucket,omitempty"`
	// Data carries schedule-entry timing, present only for schedule_entry_created
	// and schedule_entry_rescheduled events.
	Data *TimelineEventData `json:"data,omitempty"`
	// Attachments holds files attached to the event's recording. It is
	// heterogeneous: an upload-kind recording contributes its full Upload shape,
	// other recordings contribute rich-text attachment/blob partials. Each
	// element is an optional-field superset; only the fields of the variant it
	// represents are populated.
	Attachments []TimelineAttachment `json:"attachments,omitzero"`
}

// TimelineEventData carries schedule-entry timing for schedule_entry_* events.
// StartsAt and EndsAt are date-or-timestamp (*types.FlexibleTime): a full ISO
// 8601 timestamp for timed entries, or a bare date when AllDay is true. The
// bounds are required-and-nullable — always present, value may be null — so
// nil means the API sent null, and re-marshals as null rather than a
// fabricated instant. Nil-check before calling time methods on them: the
// promoted calls compile unchanged and panic at runtime on a null bound.
type TimelineEventData struct {
	AllDay   bool                `json:"all_day"`
	StartsAt *types.FlexibleTime `json:"starts_at"`
	EndsAt   *types.FlexibleTime `json:"ends_at"`
}

// TimelineAttachment is a single timeline-event attachment: an optional-field
// superset over two wire variants — a full Upload recording (upload-kind
// recordings) and a rich-text attachment/blob partial (all other recordings).
// Only the fields of the variant an instance represents are populated.
type TimelineAttachment struct {
	// Every field is optional and pointer-backed: the superset populates only the
	// fields of the variant an instance represents (Upload-recording vs rich-text
	// blob), so an absent field must stay nil and re-marshal as omitted rather
	// than a fabricated sentinel. Per SPEC.md §10 an empty string is NOT an
	// acceptable stand-in for absence, so the optional strings are *string too.
	ID *int64 `json:"id,omitempty"`

	// Shared by both variants.
	ContentType *string `json:"content_type,omitempty"`
	ByteSize    *int64  `json:"byte_size,omitempty"`
	Filename    *string `json:"filename,omitempty"`
	DownloadURL *string `json:"download_url,omitempty"`
	// Width and Height are null for non-image blobs and may be float-spelled
	// (1024.0) on the wire; narrowed to *int32 here (nil when absent/null).
	Width  *int32 `json:"width,omitempty"`
	Height *int32 `json:"height,omitempty"`

	// Upload-recording variant — the full uploads/_upload projection.
	Type            *string    `json:"type,omitempty"`
	Title           *string    `json:"title,omitempty"`
	Status          *string    `json:"status,omitempty"`
	InheritsStatus  *bool      `json:"inherits_status,omitempty"`
	CreatedAt       *time.Time `json:"created_at,omitempty"`
	UpdatedAt       *time.Time `json:"updated_at,omitempty"`
	RecordingURL    *string    `json:"url,omitempty"`
	AppURL          *string    `json:"app_url,omitempty"`
	BookmarkURL     *string    `json:"bookmark_url,omitempty"`
	SubscriptionURL *string    `json:"subscription_url,omitempty"`
	CommentsCount   *int32     `json:"comments_count,omitempty"`
	CommentsURL     *string    `json:"comments_url,omitempty"`
	BoostsCount     *int32     `json:"boosts_count,omitempty"`
	BoostsURL       *string    `json:"boosts_url,omitempty"`
	Position        *int32     `json:"position,omitempty"`
	Parent          *Parent    `json:"parent,omitempty"`
	Bucket          *Bucket    `json:"bucket,omitempty"`
	Creator         *Person    `json:"creator,omitempty"`
	Description     *string    `json:"description,omitempty"`
	// DescriptionAttachments is pointer-backed so all three wire states round-trip
	// faithfully: nil (key absent), a non-nil empty slice (present "[]"), and a
	// populated list. A plain slice with omitempty would drop a present empty
	// array on re-marshal, losing the documented present-vs-absent distinction.
	DescriptionAttachments *[]RichTextAttachment `json:"description_attachments,omitempty"`
	AppDownloadURL         *string               `json:"app_download_url,omitempty"`
	VisibleToClients       *bool                 `json:"visible_to_clients,omitempty"`

	// Rich-text attachment/blob variant.
	AttachableSGID *string `json:"attachable_sgid,omitempty"`
	SGID           *string `json:"sgid,omitempty"`
	StatusURL      *string `json:"status_url,omitempty"`
	Caption        *string `json:"caption,omitempty"`
	Key            *string `json:"key,omitempty"`
	Previewable    *bool   `json:"previewable,omitempty"`
	PreviewURL     *string `json:"preview_url,omitempty"`
	ThumbnailURL   *string `json:"thumbnail_url,omitempty"`
}

// TimelineListOptions specifies options for listing timeline events.
type TimelineListOptions struct {
	// Limit is the maximum number of events to return.
	// If 0, uses DefaultTimelineLimit (100). Any negative value means unlimited.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// ProgressOptions specifies options for the account-wide activity feed.
type ProgressOptions struct {
	// Limit is the maximum number of events to return.
	// If 0, uses DefaultTimelineLimit (100). Any negative value means unlimited.
	Limit int

	// Page, if positive, fetches only that page of the day or range and
	// disables auto-pagination (SPEC §8).
	Page int

	// Date is the day to read, from midnight to midnight UTC. The zero Date
	// means today. Pagination stays within the day. To read several days, set
	// Since instead; Date can't be combined with Since or Until.
	Date Date

	// Since is the first day of a range to read, and Until the last. Both are
	// included in full, from midnight to midnight UTC, and pagination runs
	// across the whole range, newest events first. The zero Until means today;
	// Until needs Since. Limit still applies, so set it to -1 to read every
	// event of a busy range.
	//
	// Basecamp refuses a range of more than three months. To go further back,
	// read one range at a time.
	//
	// New events go at the top of the feed, so while you page through a range
	// that includes today, an event can move to the next page and show up
	// twice. Skip IDs you've already seen, or end the range yesterday.
	Since Date
	Until Date

	// ProjectIDs limits the feed to these projects. When empty, the feed covers
	// every project the caller can access. Projects the caller can't access are
	// left out, so if they can't access any of these there are no events.
	//
	// Filters saved on the web's activity page have no effect on the API host,
	// and a request there doesn't change them. JSON requests to the web's own
	// host still apply them.
	ProjectIDs []int64

	// PeopleIDs limits the feed to events these people created. When empty, the
	// feed covers everyone. People the caller can't see are left out, so if
	// they can't see any of these there are no events. Filters saved on the web
	// count here as they do for ProjectIDs.
	PeopleIDs []int64

	// Filter is the mode of the web's activity page. It doesn't change which
	// events come back: ProgressFilterStarredProjects doesn't limit the feed to
	// starred projects, so pass their IDs in ProjectIDs instead.
	Filter ProgressFilter
}

// ProgressFilter is a mode of the web's activity page, ProgressOptions.Filter.
type ProgressFilter string

// The modes of the web's activity page. None of them changes which events the
// feed returns; see ProgressOptions.Filter.
const (
	ProgressFilterEverything      ProgressFilter = "everything"
	ProgressFilterPeople          ProgressFilter = "people"
	ProgressFilterProjects        ProgressFilter = "projects"
	ProgressFilterStarredProjects ProgressFilter = "starred_projects"
)

// TimelineListResult contains the results from listing timeline events.
type TimelineListResult struct {
	// Events is the list of timeline events returned.
	Events []TimelineEvent `json:"events"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// PersonProgressResult contains a person's activity timeline with pagination metadata.
type PersonProgressResult struct {
	Person *Person         `json:"person"`
	Events []TimelineEvent `json:"events"`
	Meta   ListMeta        `json:"meta"`
}

// TimelineService handles timeline and progress operations.
type TimelineService struct {
	client *AccountClient
}

// NewTimelineService creates a new TimelineService.
func NewTimelineService(client *AccountClient) *TimelineService {
	return &TimelineService{client: client}
}

// Progress returns the account-wide activity feed: today's events, unless
// opts.Date names another day or opts.Since and opts.Until a range of them. See
// ProgressOptions for the filters.
//
// The returned TimelineListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *TimelineService) Progress(ctx context.Context, opts *ProgressOptions) (result *TimelineListResult, err error) {
	op := OperationInfo{
		Service: "Timeline", Operation: "Progress",
		ResourceType: "timeline_event", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request ProgressPage sends.
	resp, err := s.progressFirst(ctx, opts)
	if err != nil {
		return nil, err
	}

	totalCount := parseTotalCount(resp.HTTPResponse)

	events := []TimelineEvent{}
	if resp.JSON200 != nil {
		for _, ge := range *resp.JSON200 {
			events = append(events, timelineEventFromGenerated(ge))
		}
	}

	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(events), opts.Limit, resp.HTTPResponse)
		return &TimelineListResult{Events: events[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	limit := DefaultTimelineLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	if limit > 0 && len(events) >= limit {
		return &TimelineListResult{Events: events[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(events), limit)}}, nil
	}

	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(events), limit)
	if err != nil {
		return nil, err
	}

	for _, raw := range rawMore {
		var ge generated.TimelineEvent
		if err := json.Unmarshal(raw, &ge); err != nil {
			return nil, fmt.Errorf("failed to parse timeline event: %w", err)
		}
		events = append(events, timelineEventFromGenerated(ge))
	}

	return &TimelineListResult{Events: events, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ProgressPage returns one page of what Progress walks: exactly one request,
// that page's items, and a continuation for the page after it (SPEC §8
// "Single-Page Reads").
//
// An empty continuation reads the first page: Progress's first request, with
// this call's filters, where a positive page starts at that page (0 or negative
// pins none). A non-empty continuation (a previous Page.Next) wins: it is sent
// verbatim with its own query, and this call's filters and page are ignored. No
// item cap (Limit or a per-operation default) applies. A continuation that is
// not an absolute URL on the client's base-URL origin, or whose path is not the
// one this call's arguments build, fails with a usage error before any request.
func (s *TimelineService) ProgressPage(ctx context.Context, opts *ProgressOptions, continuation string) (result *Page[TimelineEvent], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Timeline", Operation: "Progress",
		ResourceType: "timeline_event", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []TimelineEvent, error) {
		resp, err := s.progressFirst(ctx, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, timelineEventFromGenerated), nil
	}, decodeList(timelineEventFromGenerated))
}

// progressFirst sends the first request Progress and ProgressPage share and
// checks its status.
func (s *TimelineService) progressFirst(ctx context.Context, opts *ProgressOptions) (*generated.GetProgressReportResponse, error) {
	// Call generated client for first page (spec-conformant - no manual path construction)
	params, err := progressParams(ctx, opts)
	if err != nil {
		return nil, err
	}

	resp, err := s.client.parent.gen.GetProgressReportWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// progressParams refuses what Basecamp would misread: it reads an impossible
// date as today, an unknown filter as everything, and an ID that can't exist as
// one that matches nothing. It also refuses the ranges Basecamp always answers
// with a 400, but leaves the longest range to Basecamp. ProgressPage's path
// probe skips all of it: a continuation read ignores these options, and the
// probe reads only the path, which they don't change.
func progressParams(ctx context.Context, opts *ProgressOptions) (params *generated.GetProgressReportParams, err error) {
	params = &generated.GetProgressReportParams{}
	if opts == nil || probingPath(ctx) {
		return params, nil
	}
	if opts.Page > 0 {
		if params.Page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
	}
	for _, date := range []Date{opts.Date, opts.Since, opts.Until} {
		if !date.IsValid() {
			return nil, ErrUsage(fmt.Sprintf("progress date %#v is not a calendar date", date))
		}
	}
	if !opts.Date.IsZero() && (!opts.Since.IsZero() || !opts.Until.IsZero()) {
		return nil, ErrUsage("progress takes either Date, or Since and Until, but not both")
	}
	if opts.Since.IsZero() && !opts.Until.IsZero() {
		return nil, ErrUsage("progress Until needs Since")
	}
	if !opts.Until.IsZero() && opts.Since.After(opts.Until) {
		return nil, ErrUsage(fmt.Sprintf("progress Since %s is after Until %s", opts.Since, opts.Until))
	}
	params.Date = omitzero(opts.Date.String())
	params.Since = omitzero(opts.Since.String())
	params.Until = omitzero(opts.Until.String())
	if params.ProjectIds, err = progressIDs("project", opts.ProjectIDs); err != nil {
		return nil, err
	}
	if params.PeopleIds, err = progressIDs("person", opts.PeopleIDs); err != nil {
		return nil, err
	}
	switch opts.Filter {
	case "", ProgressFilterEverything, ProgressFilterPeople, ProgressFilterProjects, ProgressFilterStarredProjects:
	default:
		return nil, ErrUsage(fmt.Sprintf("progress filter %q is not one of everything, people, projects or starred_projects", opts.Filter))
	}
	params.Filter = omitzero(string(opts.Filter))
	return params, nil
}

func progressIDs(kind string, ids []int64) (*[]int64, error) {
	for _, id := range ids {
		if id <= 0 {
			return nil, ErrUsage(fmt.Sprintf("progress %s ID %d is not an ID", kind, id))
		}
	}
	if len(ids) == 0 {
		return nil, nil
	}
	return &ids, nil
}

// ProjectTimeline returns the activity timeline for a specific project.
//
// Pagination options:
//   - Limit: maximum number of events to return (0 = DefaultTimelineLimit, negative = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned TimelineListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *TimelineService) ProjectTimeline(ctx context.Context, projectID int64, opts *TimelineListOptions) (result *TimelineListResult, err error) {
	op := OperationInfo{
		Service: "Timeline", Operation: "ProjectTimeline",
		ResourceType: "timeline_event", IsMutation: false,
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

	// First page: the same request ProjectTimelinePage sends.
	resp, err := s.projectTimelineFirst(ctx, projectID, opts)
	if err != nil {
		return nil, err
	}

	totalCount := parseTotalCount(resp.HTTPResponse)

	events := []TimelineEvent{}
	if resp.JSON200 != nil {
		for _, ge := range *resp.JSON200 {
			events = append(events, timelineEventFromGenerated(ge))
		}
	}

	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(events), opts.Limit, resp.HTTPResponse)
		return &TimelineListResult{Events: events[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	limit := DefaultTimelineLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	if limit > 0 && len(events) >= limit {
		return &TimelineListResult{Events: events[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(events), limit)}}, nil
	}

	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(events), limit)
	if err != nil {
		return nil, err
	}

	for _, raw := range rawMore {
		var ge generated.TimelineEvent
		if err := json.Unmarshal(raw, &ge); err != nil {
			return nil, fmt.Errorf("failed to parse timeline event: %w", err)
		}
		events = append(events, timelineEventFromGenerated(ge))
	}

	return &TimelineListResult{Events: events, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ProjectTimelinePage returns one page of what ProjectTimeline walks: exactly
// one request, that page's items, and a continuation for the page after it
// (SPEC §8 "Single-Page Reads").
//
// An empty continuation reads the first page: ProjectTimeline's first request,
// with this call's filters, where a positive page starts at that page (0 or
// negative pins none). A non-empty continuation (a previous Page.Next) wins: it
// is sent verbatim with its own query, and this call's filters and page are
// ignored. No item cap (Limit or a per-operation default) applies. A
// continuation that is not an absolute URL on the client's base-URL origin, or
// whose path is not the one this call's arguments build, fails with a usage
// error before any request.
func (s *TimelineService) ProjectTimelinePage(ctx context.Context, projectID int64, opts *TimelineListOptions, continuation string) (result *Page[TimelineEvent], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Timeline", Operation: "ProjectTimeline",
		ResourceType: "timeline_event", IsMutation: false,
		ProjectID: projectID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []TimelineEvent, error) {
		resp, err := s.projectTimelineFirst(ctx, projectID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, timelineEventFromGenerated), nil
	}, decodeList(timelineEventFromGenerated))
}

// projectTimelineFirst sends the first request ProjectTimeline and ProjectTimelinePage share and
// checks its status.
func (s *TimelineService) projectTimelineFirst(ctx context.Context, projectID int64, opts *TimelineListOptions) (*generated.GetProjectTimelineResponse, error) {
	var err error
	// Call generated client for first page (spec-conformant - no manual path construction)
	var params *generated.GetProjectTimelineParams
	if opts != nil && opts.Page > 0 {
		var page *int32
		if page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
		params = &generated.GetProjectTimelineParams{Page: page}
	}

	resp, err := s.client.parent.gen.GetProjectTimelineWithResponse(ctx, s.client.accountID, projectID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// PersonProgress returns the activity timeline for a specific person.
//
// Each page of this endpoint returns a wrapped response with {person, events}.
// Later pages are followed by followWrappedPagination, which decodes each
// page's events and otherwise follows exactly as every other walk does.
//
// Pagination options:
//   - Limit: maximum number of events to return (0 = DefaultTimelineLimit, negative = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned PersonProgressResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *TimelineService) PersonProgress(ctx context.Context, personID int64, opts *TimelineListOptions) (result *PersonProgressResult, err error) {
	op := OperationInfo{
		Service: "Timeline", Operation: "PersonProgress",
		ResourceType: "timeline_event", IsMutation: false,
		ResourceID: personID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request PersonProgressPage sends.
	resp, err := s.personProgressFirst(ctx, personID, opts)
	if err != nil {
		return nil, err
	}

	totalCount := parseTotalCount(resp.HTTPResponse)

	// Extract person and events from the first page.
	person, events := personProgressFromGenerated(resp.JSON200)

	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(events), opts.Limit, resp.HTTPResponse)
		return &PersonProgressResult{Person: person, Events: events[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	limit := DefaultTimelineLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	if limit > 0 && len(events) >= limit {
		return &PersonProgressResult{
			Person: person,
			Events: events[:limit],
			Meta:   ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(events), limit)},
		}, nil
	}

	// Every later page is wrapped too: the shared follower decodes each one's
	// events, with the redirect and origin handling every walk gets.
	rawMore, truncated, err := s.client.parent.followWrappedPagination(ctx, resp.HTTPResponse, len(events), limit, personProgressPageEvents)
	if err != nil {
		return nil, err
	}
	for _, raw := range rawMore {
		var ge generated.TimelineEvent
		if err := json.Unmarshal(raw, &ge); err != nil {
			return nil, fmt.Errorf("failed to parse timeline event: %w", err)
		}
		events = append(events, timelineEventFromGenerated(ge))
	}

	return &PersonProgressResult{Person: person, Events: events, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// PersonProgressPageResult is one page of a person's activity timeline, as
// PersonProgressPage returns it: the wrapper PersonProgressResult carries, with
// the paginated events as a Page of this response's events in place of the
// walk's Events and Meta.
type PersonProgressPageResult struct {
	// Person is the wrapper's person, from this response.
	Person *Person `json:"person"`
	// Events is this page's events with the continuation for the next page.
	Events *Page[TimelineEvent] `json:"events"`
}

// PersonProgressPage returns one page of the activity timeline PersonProgress
// walks: exactly one request, that page's person and events, and a
// continuation for the page after it (SPEC §8 "Single-Page Reads").
//
// An empty continuation reads the first page: PersonProgress's first request,
// where a positive opts.Page starts at that page (0 or negative pins none). A
// non-empty continuation (a previous Events.Next) wins: it is sent verbatim
// with its own query, and opts.Page is ignored; its path must be the one
// personID builds, or it fails with a usage error before any request.
// opts.Limit and DefaultTimelineLimit do not apply: a page read takes no item
// cap. A continuation that is not an absolute URL on the client's base-URL
// origin, or whose path is not the one this call's arguments build, fails with
// a usage error before any request.
func (s *TimelineService) PersonProgressPage(ctx context.Context, personID int64, opts *TimelineListOptions, continuation string) (result *PersonProgressPageResult, err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Timeline", Operation: "PersonProgress",
		ResourceType: "timeline_event", IsMutation: false,
		ResourceID: personID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)

	var (
		requestURL  string
		responseURL string
		header      http.Header
		body        *generated.GetPersonProgressResponseContent
	)
	if continuation != "" {
		resp, err := s.client.parent.fetchContinuation(ctx, continuation, func(ctx context.Context) error {
			_, err := s.personProgressFirst(ctx, personID, opts)
			return err
		})
		if err != nil {
			return nil, err
		}
		body = &generated.GetPersonProgressResponseContent{}
		if err := json.Unmarshal(resp.Data, body); err != nil {
			return nil, fmt.Errorf("failed to parse person progress page: %w", err)
		}
		requestURL, responseURL, header = continuation, resp.answeredURLOr(continuation), resp.Headers
	} else {
		resp, err := s.personProgressFirst(ctx, personID, opts)
		if err != nil {
			return nil, err
		}
		body = resp.JSON200
		requestURL, responseURL, header = s.client.parent.cfg.BaseURL, responseRequestURL(resp.HTTPResponse), resp.HTTPResponse.Header
	}

	person, events := personProgressFromGenerated(body)
	page, err := newPage(requestURL, responseURL, header, events)
	if err != nil {
		return nil, err
	}
	return &PersonProgressPageResult{Person: person, Events: page}, nil
}

// personProgressPageEvents decodes one later person-progress page to its raw
// events, for followWrappedPagination. Every event on the page is decoded here,
// before the walk's limit trims them (SPEC §10), so a malformed event past the
// cap still fails the read; the page's person is never read.
func personProgressPageEvents(data []byte) ([]json.RawMessage, error) {
	var wrapper struct {
		Events []json.RawMessage `json:"events"`
	}
	if err := json.Unmarshal(data, &wrapper); err != nil {
		return nil, fmt.Errorf("failed to parse person progress page: %w", err)
	}
	for _, raw := range wrapper.Events {
		var ge generated.TimelineEvent
		if err := json.Unmarshal(raw, &ge); err != nil {
			return nil, fmt.Errorf("failed to parse timeline event: %w", err)
		}
	}
	return wrapper.Events, nil
}

// personProgressFirst sends the first request PersonProgress and
// PersonProgressPage share, checks its status, and requires its body.
func (s *TimelineService) personProgressFirst(ctx context.Context, personID int64, opts *TimelineListOptions) (*generated.GetPersonProgressResponse, error) {
	var params *generated.GetPersonProgressParams
	if opts != nil && opts.Page > 0 {
		page, err := pageParam(ctx, opts.Page)
		if err != nil {
			return nil, err
		}
		params = &generated.GetPersonProgressParams{Page: page}
	}

	resp, err := s.client.parent.gen.GetPersonProgressWithResponse(ctx, s.client.accountID, personID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON200 == nil {
		return nil, fmt.Errorf("unexpected empty response")
	}
	return resp, nil
}

// personProgressFromGenerated converts one person-progress response body to
// its person and events. The generated person stopped being a pointer when the
// wrapper's two members were modeled @required: BC3 writes both
// unconditionally, so there is no absent case to represent. The public results
// keep their *Person to avoid a break for callers.
func personProgressFromGenerated(g *generated.GetPersonProgressResponseContent) (*Person, []TimelineEvent) {
	p := personFromGenerated(g.Person)
	return &p, convertAll(&g.Events, timelineEventFromGenerated)
}

// timelineEventFromGenerated converts a generated TimelineEvent to our clean type.
func timelineEventFromGenerated(ge generated.TimelineEvent) TimelineEvent {
	e := TimelineEvent{
		Kind:           deref(ge.Kind),
		URL:            deref(ge.Url),
		AppURL:         deref(ge.AppUrl),
		Action:         deref(ge.Action),
		Target:         deref(ge.Target),
		Title:          deref(ge.Title),
		SummaryExcerpt: deref(ge.SummaryExcerpt),
	}

	if ge.Id != nil {
		e.ID = *ge.Id
	}
	if ge.ParentRecordingId != nil {
		e.ParentRecordingID = *ge.ParentRecordingId
	}

	e.CreatedAt = ge.CreatedAt

	if ge.Creator != nil {
		creator := personFromGenerated(*ge.Creator)
		e.Creator = &creator
	}

	if ge.Bucket != nil {
		// A timeline event's bucket carries no type: Type stays empty.
		e.Bucket = &Bucket{
			ID:     ge.Bucket.Id,
			Name:   ge.Bucket.Name,
			URL:    deref(ge.Bucket.Url),
			AppURL: deref(ge.Bucket.AppUrl),
		}
	}

	e.AvatarsSample = slices.Clone(ge.AvatarsSample)

	// data is present only on schedule_entry_* events.
	if ge.Data != nil {
		e.Data = &TimelineEventData{
			AllDay:   ge.Data.AllDay,
			StartsAt: ge.Data.StartsAt,
			EndsAt:   ge.Data.EndsAt,
		}
	}

	if ge.Attachments != nil {
		e.Attachments = make([]TimelineAttachment, 0, len(ge.Attachments))
		for _, ga := range ge.Attachments {
			e.Attachments = append(e.Attachments, timelineAttachmentFromGenerated(ga))
		}
	}

	return e
}

// UnmarshalJSON routes decoding through the generated TimelineAttachment so the
// public struct handles the float-encoded integers (1024.0) and null dimensions
// the BC3 API emits for width/height. Mirrors RichTextAttachment.UnmarshalJSON.
// Because TimelineEvent has no custom UnmarshalJSON, its Attachments elements
// invoke this automatically on direct decode.
func (a *TimelineAttachment) UnmarshalJSON(data []byte) error {
	var ga generated.TimelineAttachment
	if err := json.Unmarshal(data, &ga); err != nil {
		return err
	}
	*a = timelineAttachmentFromGenerated(ga)
	return nil
}

// timelineAttachmentFromGenerated converts a generated TimelineAttachment (the
// optional-field superset) to the clean public type. Width and Height are
// optional/nullable *types.FlexInt in the generated type; a nil pointer leaves
// the public *int32 nil, and a present value is narrowed to int32.
func timelineAttachmentFromGenerated(ga generated.TimelineAttachment) TimelineAttachment {
	a := TimelineAttachment{
		ID:               ga.Id,
		ContentType:      ga.ContentType,
		ByteSize:         ga.ByteSize,
		Filename:         ga.Filename,
		DownloadURL:      ga.DownloadUrl,
		Type:             ga.Type,
		Title:            ga.Title,
		Status:           ga.Status,
		InheritsStatus:   ga.InheritsStatus,
		CreatedAt:        ga.CreatedAt,
		UpdatedAt:        ga.UpdatedAt,
		RecordingURL:     ga.Url,
		AppURL:           ga.AppUrl,
		BookmarkURL:      ga.BookmarkUrl,
		SubscriptionURL:  ga.SubscriptionUrl,
		CommentsCount:    ga.CommentsCount,
		CommentsURL:      ga.CommentsUrl,
		BoostsCount:      ga.BoostsCount,
		BoostsURL:        ga.BoostsUrl,
		Position:         ga.Position,
		Description:      ga.Description,
		AppDownloadURL:   ga.AppDownloadUrl,
		VisibleToClients: ga.VisibleToClients,
		AttachableSGID:   ga.AttachableSgid,
		SGID:             ga.Sgid,
		StatusURL:        ga.StatusUrl,
		Caption:          ga.Caption,
		Key:              ga.Key,
		Previewable:      ga.Previewable,
		PreviewURL:       ga.PreviewUrl,
		ThumbnailURL:     ga.ThumbnailUrl,
	}
	if ga.Width != nil {
		w := int32(*ga.Width)
		a.Width = &w
	}
	if ga.Height != nil {
		h := int32(*ga.Height)
		a.Height = &h
	}
	if ga.Parent != nil {
		a.Parent = &Parent{
			ID:     ga.Parent.Id,
			Title:  ga.Parent.Title,
			Type:   ga.Parent.Type,
			URL:    ga.Parent.Url,
			AppURL: ga.Parent.AppUrl,
		}
	}
	if ga.Bucket != nil {
		a.Bucket = &Bucket{
			ID:   ga.Bucket.Id,
			Name: ga.Bucket.Name,
			Type: ga.Bucket.Type,
		}
	}
	if ga.Creator != nil {
		creator := personFromGenerated(*ga.Creator)
		a.Creator = &creator
	}
	a.DescriptionAttachments = richTextAttachmentsPtrFromGenerated(ga.DescriptionAttachments)
	return a
}
