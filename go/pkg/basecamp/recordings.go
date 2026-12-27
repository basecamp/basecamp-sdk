package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"slices"
	"strings"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// Recording represents a generic Basecamp recording.
// Recordings are the base type for most content in Basecamp including
// messages, todos, comments, documents, and more.
type Recording struct {
	ID               int64           `json:"id"`
	Status           RecordingStatus `json:"status"`
	VisibleToClients bool            `json:"visible_to_clients"`
	CreatedAt        time.Time       `json:"created_at"`
	UpdatedAt        time.Time       `json:"updated_at"`
	Title            string          `json:"title"`
	InheritsStatus   bool            `json:"inherits_status"`
	Type             RecordingType   `json:"type"`
	URL              string          `json:"url"`
	AppURL           string          `json:"app_url"`
	BookmarkURL      string          `json:"bookmark_url"`
	// BubbleUpURL is the URL of the Bubble Up record for this recording. Optional
	// on this polymorphic projection: recordings/_recording.json.jbuilder emits
	// the key only when the caller passes bubbleupable, and todolists/_todolist
	// is the only partial that does — so a Todolist-shaped instance carries it
	// and the other recording types do not.
	BubbleUpURL string `json:"bubble_up_url,omitempty"`
	Content     string `json:"content,omitempty"`
	// ContentAttachments and DescriptionAttachments are the rich text companion
	// arrays carried through the generic recording projection. A given recording
	// is one type, so it carries only the array matching its rich text attribute
	// (ContentAttachments for a Comment/Message, DescriptionAttachments for a
	// Todo/Card); a webhook-sourced recording carries neither. These are
	// optional and non-nullable, and their absent-vs-present-empty distinction
	// is meaningful (a matching type with no inline files serves an empty [],
	// while a non-matching/webhook recording omits the key). Modeled as a
	// pointer to a slice with omitempty so all three wire states round-trip
	// faithfully: nil pointer (absent) is omitted, a non-nil pointer to an
	// empty slice re-encodes as [], and a populated one as the list — matching
	// the nullable/optional modeling in every other SDK. See RichTextAttachment.
	ContentAttachments     *[]RichTextAttachment `json:"content_attachments,omitempty"`
	DescriptionAttachments *[]RichTextAttachment `json:"description_attachments,omitempty"`
	CommentsCount          int                   `json:"comments_count,omitempty"`
	CommentsURL            string                `json:"comments_url,omitempty"`
	SubscriptionURL        string                `json:"subscription_url,omitempty"`
	// BoostsCount/BoostsURL, Subject, GroupOn, From, and RepliesCount/RepliesURL
	// are type-specific fields carried by the account-wide aggregate feeds
	// (/messages.json, /comments.json, /checkins.json, /forwards.json), whose
	// type-specific partials render them on top of the base recording projection.
	// They are populated only on the matching recording type (boosts_* on
	// boostable recordings, subject on Message, group_on on Question::Answer,
	// from/replies_* on Inbox::Forward), so they are pointer-backed: nil (absent)
	// omits, and an explicit value — including an empty string or a zero count —
	// round-trips, per SPEC.md §10.
	BoostsCount *int    `json:"boosts_count,omitempty"`
	BoostsURL   *string `json:"boosts_url,omitempty"`
	// SubtasksCount/SubtasksCompletedCount/SubtasksURL are carried only by
	// subtaskable recordings (to-dos and cards), so they are pointer-backed
	// like BoostsCount: nil (absent) omits, an explicit zero round-trips.
	SubtasksCount          *int               `json:"subtasks_count,omitempty"`
	SubtasksCompletedCount *int               `json:"subtasks_completed_count,omitempty"`
	SubtasksURL            *string            `json:"subtasks_url,omitempty"`
	Subject                *string            `json:"subject,omitempty"`
	Category               *RecordingCategory `json:"category,omitempty"`
	// ContentVersion is present on a message or document only: see
	// Message.ContentVersion and Document.ContentVersion.
	ContentVersion *string `json:"content_version,omitempty"`
	GroupOn        *string `json:"group_on,omitempty"`
	From           *string `json:"from,omitempty"`
	RepliesCount   *int    `json:"replies_count,omitempty"`
	RepliesURL     *string `json:"replies_url,omitempty"`
	// Position, Description, and Service are door-specific (external-link)
	// fields, populated only on Door recordings returned by the type=Door
	// recordings query (the only endpoint that returns the full door shape).
	// See spec/api-gaps/external-links-doors.md.
	Position    int32        `json:"position,omitempty"`
	Description string       `json:"description,omitempty"`
	Service     *DoorService `json:"service,omitempty"`
	Parent      *Parent      `json:"parent,omitempty"`
	Bucket      *Bucket      `json:"bucket,omitempty"`
	Creator     *Person      `json:"creator,omitempty"`
	// ReferencedAt, Excerpt, ExcerptHighlight and PingTitle are set only by
	// ListBacklinks. ReferencedAt is when this recording was last saved with the
	// link in it.
	ReferencedAt *time.Time `json:"referenced_at,omitempty"`
	// Excerpt is plain text around the link, up to ten words on each side, with
	// "…" where it was cut. Nil when the link's text isn't in the recording's.
	Excerpt *string `json:"excerpt,omitempty"`
	// ExcerptHighlight is the link's text, to highlight in Excerpt. Match it
	// without regard to case. Nil when Excerpt is.
	ExcerptHighlight *string `json:"excerpt_highlight,omitempty"`
	// PingTitle is the Ping's name, when this recording is in a Ping.
	PingTitle *string `json:"ping_title,omitempty"`
}

// RecordingCategory is a message category (type): id, display name, and icon.
// Present on categorized Message recordings (e.g. the /messages.json feed).
type RecordingCategory struct {
	ID   int64  `json:"id"`
	Name string `json:"name"`
	// Icon is optional (a category may omit it); pointer-backed so an absent icon
	// (nil) is distinct from an explicit empty string, per SPEC.md §10.
	Icon *string `json:"icon,omitempty"`
}

// DoorService describes the recognized external service backing an external
// link (Door recording): its display name, a canonical example URL, a short
// code (or "other" for a generic link), the URL patterns Basecamp recognizes,
// and human supporting text.
type DoorService struct {
	Name           string   `json:"name,omitempty"`
	ExampleURL     string   `json:"example_url,omitempty"`
	Code           string   `json:"code,omitempty"`
	ValidPatterns  []string `json:"valid_patterns,omitzero"`
	SupportingText string   `json:"supporting_text,omitempty"`
}

// DefaultRecordingLimit is the default number of recordings to return when no limit is specified.
const DefaultRecordingLimit = 100

// RecordingsListOptions specifies options for listing recordings.
type RecordingsListOptions struct {
	// Bucket filters by project IDs (comma-separated or slice).
	// Defaults to all active projects visible to the user.
	Bucket []int64

	// Status filters by recording status: "active", "archived", or "trashed".
	// Defaults to "active".
	Status string

	// Sort specifies the sort field: "created_at" or "updated_at".
	// Defaults to "created_at".
	Sort string

	// Direction specifies the sort direction: "desc" or "asc".
	// Defaults to "desc".
	Direction string

	// Limit is the maximum number of recordings to return.
	// If 0, uses DefaultRecordingLimit (100). Use -1 for unlimited.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// RecordingListResult contains the results from listing recordings.
type RecordingListResult struct {
	// Recordings is the list of recordings returned.
	Recordings []Recording `json:"recordings"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// SetClientVisibilityRequest specifies the parameters for setting client visibility.
type SetClientVisibilityRequest struct {
	VisibleToClients bool `json:"visible_to_clients"`
}

// RecordingsService handles recording operations.
// Recordings are the base type for most content in Basecamp.
type RecordingsService struct {
	client *AccountClient
}

// NewRecordingsService creates a new RecordingsService.
func NewRecordingsService(client *AccountClient) *RecordingsService {
	return &RecordingsService{client: client}
}

// List returns all recordings of a given type across projects.
// recordingType is required and specifies what type of recordings to list.
// Use the RecordingType constants (e.g., RecordingTypeTodo, RecordingTypeMessage).
//
// By default, returns up to 100 recordings. Use Limit: -1 for unlimited.
//
// Pagination options:
//   - Limit: maximum number of recordings to return (0 = 100, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned RecordingListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *RecordingsService) List(ctx context.Context, recordingType RecordingType, opts *RecordingsListOptions) (result *RecordingListResult, err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "List",
		ResourceType: "recording", IsMutation: false,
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
	resp, err := s.listFirst(ctx, recordingType, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	recordings := []Recording{}
	if resp.JSON200 != nil {
		for _, gr := range *resp.JSON200 {
			recordings = append(recordings, recordingFromGenerated(gr))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(recordings), opts.Limit, resp.HTTPResponse)
		return &RecordingListResult{Recordings: recordings[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = default (100), -1 = unlimited, >0 = specific limit
	limit := DefaultRecordingLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(recordings) >= limit {
		return &RecordingListResult{Recordings: recordings[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(recordings), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(recordings), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gr generated.Recording
		if err := json.Unmarshal(raw, &gr); err != nil {
			return nil, fmt.Errorf("failed to parse recording: %w", err)
		}
		recordings = append(recordings, recordingFromGenerated(gr))
	}

	return &RecordingListResult{Recordings: recordings, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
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
// recordingType is needed only for the first page: with a continuation, "" is
// fine, since the continuation carries the query; with none, "" is a usage error.
func (s *RecordingsService) ListPage(ctx context.Context, recordingType RecordingType, opts *RecordingsListOptions, continuation string) (result *Page[Recording], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Recordings", Operation: "List",
		ResourceType: "recording", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Recording, error) {
		resp, err := s.listFirst(ctx, recordingType, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, recordingFromGenerated), nil
	}, decodeList(recordingFromGenerated))
}

// listFirst sends the first request List and ListPage share and
// checks its status.
func (s *RecordingsService) listFirst(ctx context.Context, recordingType RecordingType, opts *RecordingsListOptions) (*generated.ListRecordingsResponse, error) {
	var err error
	if recordingType == "" && !probingPath(ctx) {
		err = ErrUsage("recording type is required")
		return nil, err
	}

	// Build params for generated client
	typeStr := string(recordingType)
	params := &generated.ListRecordingsParams{
		Type: typeStr,
	}
	if opts != nil {
		if opts.Page > 0 {
			var page *int32
			if page, err = pageParam(ctx, opts.Page); err != nil {
				return nil, err
			}
			params.Page = page
		}
		if len(opts.Bucket) > 0 {
			bucketStrs := make([]string, len(opts.Bucket))
			for i, b := range opts.Bucket {
				bucketStrs[i] = fmt.Sprintf("%d", b)
			}
			params.Bucket = ptr(strings.Join(bucketStrs, ","))
		}
		if opts.Status != "" {
			params.Status = &opts.Status
		}
		if opts.Sort != "" {
			params.Sort = &opts.Sort
		}
		if opts.Direction != "" {
			params.Direction = &opts.Direction
		}
	}

	// Call generated client for first page (spec-conformant - no manual path construction)
	resp, err := s.client.parent.gen.ListRecordingsWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// Get returns any recording by ID, without knowing its type. Type names the
// kind of recording, Parent the recording it sits in, and Bucket its project.
// A dock tool, such as a message board or card table, has no Parent. A
// trashed recording is still returned, with Status "trashed". A recording that
// does not exist or is deleted, or whose project the caller can neither see nor
// join, is not found, as is a plumbing recording with no URL of its own. A
// recording in a project the caller is not on but could ask to join is
// forbidden.
func (s *RecordingsService) Get(ctx context.Context, recordingID int64) (result *Recording, err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "Get",
		ResourceType: "recording", IsMutation: false,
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

	resp, err := s.client.parent.gen.GetRecordingWithResponse(ctx, s.client.accountID, recordingID)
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

	recording := recordingFromGenerated(*resp.JSON200)
	return &recording, nil
}

// Spotlight puts a recording's card on its project or template home page.
// Spotlighting an already-spotlighted recording is idempotent and returns the recording.
func (s *RecordingsService) Spotlight(ctx context.Context, recordingID int64) (result *Recording, err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "Spotlight",
		ResourceType: "recording", IsMutation: true,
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

	resp, err := s.client.parent.gen.SpotlightRecordingWithResponse(ctx, s.client.accountID, recordingID)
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

	recording := recordingFromGenerated(*resp.JSON201)
	return &recording, nil
}

// Unspotlight removes a recording's card from its project or template home page.
// Removing an absent spotlight is idempotent.
func (s *RecordingsService) Unspotlight(ctx context.Context, recordingID int64) (err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "Unspotlight",
		ResourceType: "recording", IsMutation: true,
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

	resp, err := s.client.parent.gen.UnspotlightRecordingWithResponse(ctx, s.client.accountID, recordingID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Trash moves a recording to the trash.
// Trashed recordings can be recovered from the trash.
func (s *RecordingsService) Trash(ctx context.Context, recordingID int64) (err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "Trash",
		ResourceType: "recording", IsMutation: true,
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

	resp, err := s.client.parent.gen.TrashRecordingWithResponse(ctx, s.client.accountID, recordingID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Archive archives a recording.
// Archived recordings are hidden but not deleted.
func (s *RecordingsService) Archive(ctx context.Context, recordingID int64) (err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "Archive",
		ResourceType: "recording", IsMutation: true,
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

	resp, err := s.client.parent.gen.ArchiveRecordingWithResponse(ctx, s.client.accountID, recordingID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Unarchive restores an archived recording to active status.
func (s *RecordingsService) Unarchive(ctx context.Context, recordingID int64) (err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "Unarchive",
		ResourceType: "recording", IsMutation: true,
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

	resp, err := s.client.parent.gen.UnarchiveRecordingWithResponse(ctx, s.client.accountID, recordingID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// MoveToVaultOptions specifies optional parameters for MoveToVault.
type MoveToVaultOptions struct {
	// Position is the 1-indexed position within the destination vault. When
	// zero, the server places the recording first; past the end places it last.
	Position int32
}

// MoveToVault moves a document, upload or vault into the vault vaultID in the same
// project, or changes its position when vaultID is the vault it is already in.
// The recording keeps its id, comments and history; a vault takes its contents
// along. A destination in another project is a not-found error.
func (s *RecordingsService) MoveToVault(ctx context.Context, recordingID, vaultID int64, opts *MoveToVaultOptions) (err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "MoveToVault",
		ResourceType: "recording", IsMutation: true,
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

	body := generated.MoveRecordingToVaultJSONRequestBody{
		ParentId: vaultID,
	}
	if opts != nil {
		if opts.Position < 0 {
			err = ErrUsage("position must not be negative (0 means first)")
			return err
		}
		if opts.Position > 0 {
			body.Position = &opts.Position
		}
	}

	resp, err := s.client.parent.gen.MoveRecordingToVaultWithResponse(ctx, s.client.accountID, recordingID, body)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// FilingType says whether a filing is a move or a copy.
type FilingType string

// Filing types.
const (
	FilingMove FilingType = "Move"
	FilingCopy FilingType = "Copy"
)

// Filing is a move or copy of a recording into another project. It runs in the
// background: poll GetFiling until Status leaves FilingStatusPending and FilingStatusProcessing.
type Filing struct {
	ID                int64        `json:"id"`
	Status            FilingStatus `json:"status"`
	Type              FilingType   `json:"type"`
	SourceRecordingID int64        `json:"source_recording_id"`
	URL               string       `json:"url"`
	// DestinationRecording is the recording the move or copy made, set only once
	// Status is FilingStatusCompleted. For a move, its ID is the recording's new id.
	DestinationRecording *FilingDestinationRecording `json:"destination_recording,omitempty"`
}

// FilingDestinationRecording identifies the recording a completed filing made.
type FilingDestinationRecording struct {
	ID int64 `json:"id"`
	// Type is the recordable type, such as "Kanban::Card", "Todo" or "Message".
	Type   RecordingType `json:"type"`
	URL    string        `json:"url"`
	AppURL string        `json:"app_url"`
}

// MoveRecordingRequest names where to move a recording. Set FilingDestinationID,
// or DestinationProjectID for a dock tool.
type MoveRecordingRequest struct {
	// FilingDestinationID is the container to move into, of the kind the
	// recording sits in now: a card table for a card or a card table column you
	// added (not Triage, Not now, Done or On hold), a message board for a
	// message, a vault for a document, upload, cloud file, Google document or
	// folder, a schedule for a schedule entry, a questionnaire for a check-in
	// question, an inbox for an email forward, a to-do set for a to-do list, and
	// a to-do list, in this project or another, for a to-do or to-do list group.
	// For a dock tool, it may be the destination project's dock.
	// FilingContainerFor names the kind for a recording type.
	FilingDestinationID int64 `json:"filing_destination_id,omitempty"`
	// DestinationProjectID is the project to move a dock tool to.
	DestinationProjectID int64 `json:"destination_project_id,omitempty"`
	// ParentID is a folder inside the destination vault to put the recording in.
	ParentID int64 `json:"parent_id,omitempty"`
}

// CopyRecordingRequest names where to copy a recording. Set FilingDestinationID,
// or DestinationProjectID for a dock tool.
type CopyRecordingRequest struct {
	// FilingDestinationID is the container to copy into, chosen as for
	// MoveRecordingRequest.FilingDestinationID.
	FilingDestinationID int64 `json:"filing_destination_id,omitempty"`
	// DestinationProjectID is the project to copy a dock tool to.
	DestinationProjectID int64 `json:"destination_project_id,omitempty"`
	// ParentID is a folder inside the destination vault to put the copy in.
	ParentID int64 `json:"parent_id,omitempty"`
	// IncludeComments copies the recording's comments too.
	IncludeComments bool `json:"include_comments,omitempty"`
}

// Move starts moving a recording into another project and returns the filing
// that tracks it. Poll GetFiling until the filing leaves FilingStatusPending and
// FilingStatusProcessing. Once it completes, the recording lives in the destination
// project under DestinationRecording.ID, and recordingID no longer reaches it.
// A card moved into a card table lands in Triage, or in Done if it is completed.
// A move always gives a new id, even within the project; to move a to-do into
// another list in its own project and keep its id, use Todos().Reposition.
//
// Only the recordings MoveRecordingRequest.FilingDestinationID lists, and dock
// tools, move on their own. Anything else, such as a comment, an attachment, a
// card step or a check-in answer, moves only with its parent, and moving it
// alone is forbidden.
//
// Repeating a move starts nothing: while the first is pending it is a
// validation error, and once it is done, not found.
func (s *RecordingsService) Move(ctx context.Context, recordingID int64, req *MoveRecordingRequest) (result *Filing, err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "Move",
		ResourceType: "recording", IsMutation: true,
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

	if req == nil || (req.FilingDestinationID == 0 && req.DestinationProjectID == 0) {
		err = ErrUsage("a filing destination or destination project is required")
		return nil, err
	}

	body := generated.MoveRecordingJSONRequestBody{
		FilingDestinationId:  omitzero(req.FilingDestinationID),
		DestinationProjectId: omitzero(req.DestinationProjectID),
		ParentId:             omitzero(req.ParentID),
	}
	resp, err := s.client.parent.gen.MoveRecordingWithResponse(ctx, s.client.accountID, recordingID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON201 == nil {
		return nil, fmt.Errorf("unexpected empty response")
	}

	filing := filingFromGenerated(*resp.JSON201)
	return &filing, nil
}

// Copy starts copying a recording into another project and returns the filing
// that tracks it; the original stays where it is. Poll GetFiling until the
// filing leaves FilingStatusPending and FilingStatusProcessing; DestinationRecording.ID is
// then the copy. A copied card lands in Triage, or in Done if it is completed.
// The recordings that move on their own copy on their own too, except the
// Email Forwards tool, which can't be copied.
//
// Each call makes another copy, so the SDK never retries it.
func (s *RecordingsService) Copy(ctx context.Context, recordingID int64, req *CopyRecordingRequest) (result *Filing, err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "Copy",
		ResourceType: "recording", IsMutation: true,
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

	if req == nil || (req.FilingDestinationID == 0 && req.DestinationProjectID == 0) {
		err = ErrUsage("a filing destination or destination project is required")
		return nil, err
	}

	body := generated.CopyRecordingJSONRequestBody{
		FilingDestinationId:  omitzero(req.FilingDestinationID),
		DestinationProjectId: omitzero(req.DestinationProjectID),
		ParentId:             omitzero(req.ParentID),
		IncludeComments:      omitzero(req.IncludeComments),
	}
	resp, err := s.client.parent.gen.CopyRecordingWithResponse(ctx, s.client.accountID, recordingID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON201 == nil {
		return nil, fmt.Errorf("unexpected empty response")
	}

	filing := filingFromGenerated(*resp.JSON201)
	return &filing, nil
}

// GetFiling returns the current state of a move or copy. A filing someone else
// started is not found, as is a completed one whose recording has since been
// permanently deleted.
func (s *RecordingsService) GetFiling(ctx context.Context, filingID int64) (result *Filing, err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "GetFiling",
		ResourceType: "filing", IsMutation: false,
		ResourceID: filingID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetFilingWithResponse(ctx, s.client.accountID, filingID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON200 == nil {
		return nil, fmt.Errorf("unexpected empty response")
	}

	filing := filingFromGenerated(*resp.JSON200)
	return &filing, nil
}

// SetClientVisibility sets whether a recording is visible to clients.
// visible specifies whether the recording should be visible to clients.
// Returns the updated recording.
// Note: Not all recordings support client visibility. Some inherit visibility from their parent.
func (s *RecordingsService) SetClientVisibility(ctx context.Context, recordingID int64, visible bool) (result *Recording, err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "SetClientVisibility",
		ResourceType: "recording", IsMutation: true,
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

	body := generated.SetClientVisibilityJSONRequestBody{
		VisibleToClients: visible,
	}

	resp, err := s.client.parent.gen.SetClientVisibilityWithResponse(ctx, s.client.accountID, recordingID, body)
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

	recording := recordingFromGenerated(*resp.JSON200)
	return &recording, nil
}

// ListBacklinks returns the recordings that link to a recording, newest first,
// up to 20. Each carries ReferencedAt, Excerpt and ExcerptHighlight about the
// link, and PingTitle when it is in a Ping. Only recordings the current user can
// see are listed.
func (s *RecordingsService) ListBacklinks(ctx context.Context, recordingID int64) (result []Recording, err error) {
	op := OperationInfo{
		Service: "Recordings", Operation: "ListBacklinks",
		ResourceType: "recording", IsMutation: false,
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

	resp, err := s.client.parent.gen.ListBacklinksWithResponse(ctx, s.client.accountID, recordingID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return convertAll(resp.JSON200, recordingFromGenerated), nil
}

// recordingFromGenerated converts a generated Recording to our clean type.
func recordingFromGenerated(gr generated.Recording) Recording {
	r := Recording{
		Status:           gr.Status,
		VisibleToClients: gr.VisibleToClients,
		CreatedAt:        gr.CreatedAt,
		UpdatedAt:        gr.UpdatedAt,
		Title:            gr.Title,
		InheritsStatus:   gr.InheritsStatus,
		Type:             gr.Type,
		URL:              gr.Url,
		AppURL:           gr.AppUrl,
		BookmarkURL:      deref(gr.BookmarkUrl),
		BubbleUpURL:      deref(gr.BubbleUpUrl),
		Content:          deref(gr.Content),
		CommentsCount:    int(deref(gr.CommentsCount)),
		CommentsURL:      deref(gr.CommentsUrl),
		SubscriptionURL:  deref(gr.SubscriptionUrl),
		BoostsURL:        gr.BoostsUrl,
		SubtasksURL:      gr.SubtasksUrl,
		Subject:          gr.Subject,
		ContentVersion:   gr.ContentVersion,
		From:             gr.From,
		RepliesURL:       gr.RepliesUrl,
	}
	if gr.BoostsCount != nil {
		v := int(*gr.BoostsCount)
		r.BoostsCount = &v
	}
	if gr.SubtasksCount != nil {
		v := int(*gr.SubtasksCount)
		r.SubtasksCount = &v
	}
	if gr.SubtasksCompletedCount != nil {
		v := int(*gr.SubtasksCompletedCount)
		r.SubtasksCompletedCount = &v
	}
	if gr.RepliesCount != nil {
		v := int(*gr.RepliesCount)
		r.RepliesCount = &v
	}
	if gr.GroupOn != nil {
		s := gr.GroupOn.String()
		r.GroupOn = &s
	}

	if gr.Id != 0 {
		r.ID = gr.Id
	}

	if gr.Parent != nil {
		r.Parent = &Parent{
			ID:     gr.Parent.Id,
			Title:  gr.Parent.Title,
			Type:   gr.Parent.Type,
			URL:    gr.Parent.Url,
			AppURL: gr.Parent.AppUrl,
		}
	}

	if gr.Bucket.Id != 0 || gr.Bucket.Name != "" {
		r.Bucket = &Bucket{
			ID:   gr.Bucket.Id,
			Name: gr.Bucket.Name,
			Type: gr.Bucket.Type,
		}
	}

	if gr.Creator.Id != 0 || gr.Creator.Name != "" {
		creator := personFromGenerated(gr.Creator)
		r.Creator = &creator
	}

	r.Category = recordingCategoryFromGenerated(gr.Category)

	r.ReferencedAt = gr.ReferencedAt
	r.Excerpt = gr.Excerpt
	r.ExcerptHighlight = gr.ExcerptHighlight
	r.PingTitle = gr.PingTitle

	r.ContentAttachments = richTextAttachmentsPtrFromGenerated(gr.ContentAttachments)
	r.DescriptionAttachments = richTextAttachmentsPtrFromGenerated(gr.DescriptionAttachments)

	// Door-specific fields (populated only for type=Door recordings).
	r.Position = deref(gr.Position)
	r.Description = deref(gr.Description)
	if gr.Service != nil {
		r.Service = &DoorService{
			Name:           deref(gr.Service.Name),
			ExampleURL:     deref(gr.Service.ExampleUrl),
			Code:           deref(gr.Service.Code),
			ValidPatterns:  slices.Clone(gr.Service.ValidPatterns),
			SupportingText: deref(gr.Service.SupportingText),
		}
	}

	return r
}

func filingFromGenerated(gf generated.Filing) Filing {
	filing := Filing{
		ID:                gf.Id,
		Status:            gf.Status,
		Type:              FilingType(gf.Type),
		SourceRecordingID: gf.SourceRecordingId,
		URL:               gf.Url,
	}
	if gf.DestinationRecording != nil {
		filing.DestinationRecording = &FilingDestinationRecording{
			ID:     gf.DestinationRecording.Id,
			Type:   gf.DestinationRecording.Type,
			URL:    gf.DestinationRecording.Url,
			AppURL: gf.DestinationRecording.AppUrl,
		}
	}
	return filing
}

// recordingCategoryFromGenerated converts a message's category; nil in, nil out.
func recordingCategoryFromGenerated(gc *generated.RecordingCategory) *RecordingCategory {
	if gc == nil {
		return nil
	}
	return &RecordingCategory{ID: gc.Id, Name: gc.Name, Icon: gc.Icon}
}
