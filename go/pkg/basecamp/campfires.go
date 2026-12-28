package basecamp

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// DefaultCampfireLineLimit is the default number of campfire lines to return when no limit is specified.
const DefaultCampfireLineLimit = 100

// DefaultCampfireUploadLimit is the default number of campfire uploads to return when no limit is specified.
const DefaultCampfireUploadLimit = 100

// CampfireListOptions specifies options for listing campfires.
type CampfireListOptions struct {
	// Limit is the maximum number of campfires to return.
	// If 0, returns all. Use -1 for unlimited (same as 0).
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination.
	Page int
}

// CampfireLineListOptions specifies options for listing campfire lines.
type CampfireLineListOptions struct {
	// Sort field: "created_at" or "updated_at".
	Sort string

	// Direction: "asc" (oldest first, default) or "desc" (newest first).
	Direction string

	// Limit is the maximum number of lines to return.
	// If 0, uses DefaultCampfireLineLimit (100). Use -1 for unlimited.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination.
	Page int
}

// CampfireUploadListOptions specifies options for listing campfire uploads.
type CampfireUploadListOptions struct {
	// Sort field: "created_at" or "updated_at".
	Sort string

	// Direction: "asc" (oldest first, default) or "desc" (newest first).
	Direction string

	// Limit is the maximum number of uploads to return.
	// If 0, uses DefaultCampfireUploadLimit (100). Use -1 for unlimited.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination.
	Page int
}

// Campfire represents a Basecamp Campfire (real-time chat room).
type Campfire struct {
	ID               int64           `json:"id"`
	Status           RecordingStatus `json:"status"`
	VisibleToClients bool            `json:"visible_to_clients"`
	CreatedAt        time.Time       `json:"created_at"`
	UpdatedAt        time.Time       `json:"updated_at"`
	Title            string          `json:"title"`
	Topic            string          `json:"topic,omitempty"`
	Position         int             `json:"position,omitempty"`
	InheritsStatus   bool            `json:"inherits_status"`
	Type             string          `json:"type"`
	URL              string          `json:"url"`
	AppURL           string          `json:"app_url"`
	BookmarkURL      string          `json:"bookmark_url,omitempty"`
	SubscriptionURL  string          `json:"subscription_url,omitempty"`
	LinesURL         string          `json:"lines_url"`
	FilesURL         string          `json:"files_url,omitempty"`
	Bucket           *Bucket         `json:"bucket,omitempty"`
	Creator          *Person         `json:"creator,omitempty"`
	BoostsCount      int             `json:"boosts_count,omitempty"`
}

// CampfireLine represents a message in a Campfire chat.
type CampfireLine struct {
	ID               int64                    `json:"id"`
	Status           RecordingStatus          `json:"status"`
	VisibleToClients bool                     `json:"visible_to_clients"`
	CreatedAt        time.Time                `json:"created_at"`
	UpdatedAt        time.Time                `json:"updated_at"`
	Title            string                   `json:"title"`
	InheritsStatus   bool                     `json:"inherits_status"`
	Type             string                   `json:"type"`
	URL              string                   `json:"url"`
	AppURL           string                   `json:"app_url"`
	BookmarkURL      string                   `json:"bookmark_url,omitempty"`
	BoostsCount      int                      `json:"boosts_count,omitempty"`
	BoostsURL        string                   `json:"boosts_url,omitempty"`
	Content          string                   `json:"content,omitempty"`
	Attachments      []CampfireLineAttachment `json:"attachments,omitzero"`
	Parent           *Parent                  `json:"parent,omitempty"`
	Bucket           *Bucket                  `json:"bucket,omitempty"`
	Creator          *Person                  `json:"creator,omitempty"`
	// OriginalID is the ID of the line this one replies to; 0 when it is not
	// a reply. It stays after the quoted line is deleted.
	OriginalID int64 `json:"original_id,omitempty"`
	// Original is the line this one replies to. Nil when the line is not a
	// reply, and once the quoted line has been deleted.
	Original *CampfireLineOriginal `json:"original,omitempty"`
	// UUID is the string the line's sender gave when creating it, so a client can
	// match a line it sent to its own pending copy. Nil when there was none.
	UUID *string `json:"uuid,omitempty"`
	// Language is a code line's language, such as "ruby". Empty on every other
	// line.
	Language string `json:"language,omitempty"`
	// SoundURL is the sound a /play line plays. Empty on every other line.
	SoundURL string `json:"sound_url,omitempty"`
	// ImageURL is the picture of a /play line whose sound has one, sent in place
	// of Content. Empty on every other line.
	ImageURL string `json:"image_url,omitempty"`
}

// CampfireLineOriginal is the line a reply quotes. It is not a full
// CampfireLine: it has no parent, bucket or updated_at, and never carries its
// own original.
type CampfireLineOriginal struct {
	ID        int64           `json:"id"`
	Status    RecordingStatus `json:"status"`
	Title     string          `json:"title"`
	CreatedAt time.Time       `json:"created_at"`
	Type      RecordingType   `json:"type"`
	URL       string          `json:"url"`
	AppURL    string          `json:"app_url"`
	Creator   *Person         `json:"creator,omitempty"`
	// Excerpt is the part of the quoted line the reply picked out, as plain
	// text. Set only when the reply was created with one; show it instead of
	// Content when it is.
	Excerpt     string                   `json:"excerpt,omitempty"`
	Content     string                   `json:"content,omitempty"`
	Attachments []CampfireLineAttachment `json:"attachments,omitzero"`
	// PlainTextContent is set only in search results: the quoted line as
	// plain text, up to 300 characters.
	PlainTextContent string `json:"plain_text_content,omitempty"`
	// Language, SoundURL and ImageURL are as on CampfireLine.
	Language string `json:"language,omitempty"`
	SoundURL string `json:"sound_url,omitempty"`
	ImageURL string `json:"image_url,omitempty"`
}

// CampfireLineAttachment represents a file attached to an upload line. A gallery
// is one upload line with a file for each picture.
type CampfireLineAttachment struct {
	Title       string `json:"title,omitempty"`
	URL         string `json:"url,omitempty"`
	Filename    string `json:"filename,omitempty"`
	ContentType string `json:"content_type,omitempty"`
	ByteSize    int64  `json:"byte_size,omitempty"`
	DownloadURL string `json:"download_url,omitempty"`
	// Width and Height give the ratio to draw the preview at when the file is
	// Previewable; the preview itself can be smaller. Nil until the preview is
	// made, and for a file without dimensions.
	Width  *int32 `json:"width,omitempty"`
	Height *int32 `json:"height,omitempty"`
	// Key is the file's storage key.
	Key string `json:"key,omitempty"`
	// Previewable is whether URL, PreviewURL and ThumbnailURL show a preview. Nil
	// when not sent.
	Previewable  *bool  `json:"previewable,omitempty"`
	PreviewURL   string `json:"preview_url,omitempty"`
	ThumbnailURL string `json:"thumbnail_url,omitempty"`
	// ProcessingPreview is true while the preview is still being made. Processing
	// can fail or take long, so don't wait for it indefinitely.
	ProcessingPreview bool `json:"processing_preview,omitempty"`
}

// UnmarshalJSON decodes through the generated type, whose dimensions read the
// float-spelled ones BC3 can send (1024.0). Mirrors Upload.UnmarshalJSON.
func (a *CampfireLineAttachment) UnmarshalJSON(data []byte) error {
	var ga generated.CampfireLineAttachment
	if err := json.Unmarshal(data, &ga); err != nil {
		return err
	}
	*a = campfireLineAttachmentFromGenerated(ga)
	return nil
}

// Line content type constants for campfire messages.
const (
	// LineContentTypePlain sends the line as plain text (the default when omitted).
	LineContentTypePlain = "text/plain"
	// LineContentTypeHTML sends the line as rich HTML content.
	LineContentTypeHTML = "text/html"
)

// Values of CreateLineOptions.Type, for a line that isn't text.
const (
	// LineTypeUpload is a line made of files already uploaded.
	LineTypeUpload = "upload"
	// LineTypeIntegrationCommand is a chatbot's command.
	LineTypeIntegrationCommand = "integration_command"
)

// CreateCampfireLineRequest specifies the parameters for creating a campfire line.
type CreateCampfireLineRequest struct {
	// Content is the message body (required).
	Content string `json:"content"`
	// ContentType is "text/plain" or "text/html". If empty, the API defaults to plain text.
	ContentType string `json:"content_type,omitempty"`
	// OriginalID is the ID of the line this one replies to.
	OriginalID int64 `json:"original_id,omitempty"`
	// Excerpt is the part of the original line being replied to.
	Excerpt string `json:"excerpt,omitempty"`
	// UUID makes the create safe to repeat; see CreateLineOptions.UUID.
	UUID string `json:"uuid,omitempty"`
}

// CreateLineOptions specifies optional parameters for creating a campfire line.
type CreateLineOptions struct {
	// ContentType is "text/plain" or "text/html". If empty, the API defaults to plain text.
	ContentType string
	// OriginalID makes the line a reply to that line, which must be in the
	// same Campfire (or Ping) and not trashed or deleted, or the create fails
	// with a validation error.
	OriginalID int64
	// Excerpt is the part of the original line being replied to, kept with
	// the reply. Only used with OriginalID.
	Excerpt string
	// UUID is a unique string, up to 255 characters, that makes the create
	// safe to repeat: sending the same UUID and ContentType again returns the
	// line the first attempt created instead of creating another. Lines are
	// matched per person within a Campfire for one day. If an earlier attempt
	// is still being processed, the repeat can fail with a validation error;
	// send it again.
	UUID string
	// Type is empty for a line of text. LineTypeUpload makes one line of the
	// files in SGIDs, labelled Name; content is then ignored and may be empty.
	// LineTypeIntegrationCommand sends Command to the chatbot ServiceName.
	Type string
	// Name is the label of a line of files, such as "2 images". Required with
	// LineTypeUpload, and only used with it.
	Name string
	// SGIDs are the AttachableSGID of each file to put on the line. Only used
	// with LineTypeUpload. A file that can't be used is left off; when none can,
	// the create fails with a validation error.
	SGIDs []string
	// ServiceName is the chatbot's name. Required with
	// LineTypeIntegrationCommand, and only used with it; content is then the
	// message as typed, such as "!deploy beta".
	ServiceName string
	// Command is the words after the chatbot's name, such as "beta" in
	// "!deploy beta". Only used with LineTypeIntegrationCommand.
	Command string
}

// CreateUploadOptions specifies optional parameters for uploading a file to a
// campfire.
type CreateUploadOptions struct {
	// UUID is a unique string, up to 255 characters, as on CreateLineOptions:
	// the line carries it back, and repeating the upload with it within a day
	// returns the line the first attempt created.
	UUID string
}

// Chatbot represents a Basecamp chatbot integration.
type Chatbot struct {
	ID          int64     `json:"id"`
	CreatedAt   time.Time `json:"created_at"`
	UpdatedAt   time.Time `json:"updated_at"`
	ServiceName string    `json:"service_name"`
	CommandURL  string    `json:"command_url,omitempty"`
	URL         string    `json:"url"`
	AppURL      string    `json:"app_url"`
	LinesURL    string    `json:"lines_url"`
}

// CreateChatbotRequest specifies the parameters for creating a chatbot.
type CreateChatbotRequest struct {
	// ServiceName is the chatbot name used to invoke queries and commands (required).
	// No spaces, emoji or non-word characters are allowed.
	ServiceName string `json:"service_name"`
	// CommandURL is the HTTPS URL that Basecamp should call when the bot is addressed (optional).
	CommandURL string `json:"command_url,omitempty"`
}

// UpdateChatbotRequest specifies the parameters for updating a chatbot.
type UpdateChatbotRequest struct {
	// ServiceName is the chatbot name used to invoke queries and commands (required).
	// No spaces, emoji or non-word characters are allowed.
	ServiceName string `json:"service_name"`
	// CommandURL is the HTTPS URL that Basecamp should call when the bot is addressed (optional).
	CommandURL string `json:"command_url,omitempty"`
}

// CampfireListResult contains the results from listing campfires.
type CampfireListResult struct {
	// Campfires is the list of campfires returned.
	Campfires []Campfire `json:"campfires"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// CampfireLineListResult contains the results from listing campfire lines.
type CampfireLineListResult struct {
	// Lines is the list of campfire lines returned.
	Lines []CampfireLine `json:"lines"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// CampfiresService handles campfire operations.
type CampfiresService struct {
	client *AccountClient
}

// NewCampfiresService creates a new CampfiresService.
func NewCampfiresService(client *AccountClient) *CampfiresService {
	return &CampfiresService{client: client}
}

// List returns all campfires across the account.
//
// Pagination options:
//   - Limit: maximum number of campfires to return (0 = all, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned CampfireListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *CampfiresService) List(ctx context.Context, opts *CampfireListOptions) (result *CampfireListResult, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "List",
		ResourceType: "campfire", IsMutation: false,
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
	resp, err := s.listFirst(ctx, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	campfires := []Campfire{}
	if resp.JSON200 != nil {
		for _, gc := range *resp.JSON200 {
			campfires = append(campfires, campfireFromGenerated(gc))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(campfires), opts.Limit, resp.HTTPResponse)
		return &CampfireListResult{Campfires: campfires[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = all (no limit)
	limit := 0
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(campfires) >= limit {
		return &CampfireListResult{Campfires: campfires[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(campfires), limit)}}, nil
	}

	// Follow pagination via Link headers
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(campfires), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gc generated.Campfire
		if err := json.Unmarshal(raw, &gc); err != nil {
			return nil, fmt.Errorf("failed to parse campfire: %w", err)
		}
		campfires = append(campfires, campfireFromGenerated(gc))
	}

	return &CampfireListResult{Campfires: campfires, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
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
func (s *CampfiresService) ListPage(ctx context.Context, opts *CampfireListOptions, continuation string) (result *Page[Campfire], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Campfires", Operation: "List",
		ResourceType: "campfire", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Campfire, error) {
		resp, err := s.listFirst(ctx, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, campfireFromGenerated), nil
	}, decodeList(campfireFromGenerated))
}

// listFirst sends the first request List and ListPage share and
// checks its status.
func (s *CampfiresService) listFirst(ctx context.Context, opts *CampfireListOptions) (*generated.ListCampfiresResponse, error) {
	var err error
	var params *generated.ListCampfiresParams
	if opts != nil && opts.Page > 0 {
		var page *int32
		if page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
		params = &generated.ListCampfiresParams{Page: page}
	}

	resp, err := s.client.parent.gen.ListCampfiresWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// Get returns a campfire by ID.
func (s *CampfiresService) Get(ctx context.Context, campfireID int64) (result *Campfire, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "Get",
		ResourceType: "campfire", IsMutation: false,
		ResourceID: campfireID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetCampfireWithResponse(ctx, s.client.accountID, campfireID)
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

	campfire := campfireFromGenerated(*resp.JSON200)
	return &campfire, nil
}

// ListLines returns all lines (messages) in a campfire.
//
// By default, returns up to 100 lines. Use Limit: -1 for unlimited.
//
// Pagination options:
//   - Limit: maximum number of lines to return (0 = 100, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned CampfireLineListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *CampfiresService) ListLines(ctx context.Context, campfireID int64, opts *CampfireLineListOptions) (result *CampfireLineListResult, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "ListLines",
		ResourceType: "campfire_line", IsMutation: false,
		ResourceID: campfireID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request ListLinesPage sends.
	resp, err := s.listLinesFirst(ctx, campfireID, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	lines := []CampfireLine{}
	if resp.JSON200 != nil {
		for _, gl := range *resp.JSON200 {
			lines = append(lines, campfireLineFromGenerated(gl))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(lines), opts.Limit, resp.HTTPResponse)
		return &CampfireLineListResult{Lines: lines[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = default (100), -1 = unlimited, >0 = specific limit
	limit := DefaultCampfireLineLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(lines) >= limit {
		return &CampfireLineListResult{Lines: lines[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(lines), limit)}}, nil
	}

	// Follow pagination via Link headers
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(lines), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gl generated.CampfireLine
		if err := json.Unmarshal(raw, &gl); err != nil {
			return nil, fmt.Errorf("failed to parse campfire line: %w", err)
		}
		lines = append(lines, campfireLineFromGenerated(gl))
	}

	return &CampfireLineListResult{Lines: lines, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ListLinesPage returns one page of what ListLines walks: exactly one request,
// that page's items, and a continuation for the page after it (SPEC §8
// "Single-Page Reads").
//
// An empty continuation reads the first page: ListLines's first request, with
// this call's filters, where a positive page starts at that page (0 or negative
// pins none). A non-empty continuation (a previous Page.Next) wins: it is sent
// verbatim with its own query, and this call's filters and page are ignored. No
// item cap (Limit or a per-operation default) applies. A continuation that is
// not an absolute URL on the client's base-URL origin, or whose path is not the
// one this call's arguments build, fails with a usage error before any request.
func (s *CampfiresService) ListLinesPage(ctx context.Context, campfireID int64, opts *CampfireLineListOptions, continuation string) (result *Page[CampfireLine], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Campfires", Operation: "ListLines",
		ResourceType: "campfire_line", IsMutation: false,
		ResourceID: campfireID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []CampfireLine, error) {
		resp, err := s.listLinesFirst(ctx, campfireID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, campfireLineFromGenerated), nil
	}, decodeList(campfireLineFromGenerated))
}

// listLinesFirst sends the first request ListLines and ListLinesPage share and
// checks its status.
func (s *CampfiresService) listLinesFirst(ctx context.Context, campfireID int64, opts *CampfireLineListOptions) (*generated.ListCampfireLinesResponse, error) {
	var err error
	var params *generated.ListCampfireLinesParams
	if opts != nil && (opts.Sort != "" || opts.Direction != "" || opts.Page > 0) {
		params = &generated.ListCampfireLinesParams{
			Sort:      omitzero(opts.Sort),
			Direction: omitzero(opts.Direction),
		}
		if opts.Page > 0 {
			var page *int32
			if page, err = pageParam(ctx, opts.Page); err != nil {
				return nil, err
			}
			params.Page = page
		}
	}

	resp, err := s.client.parent.gen.ListCampfireLinesWithResponse(ctx, s.client.accountID, campfireID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// GetLine returns a single line (message) from a campfire.
func (s *CampfiresService) GetLine(ctx context.Context, campfireID, lineID int64) (result *CampfireLine, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "GetLine",
		ResourceType: "campfire_line", IsMutation: false,
		ResourceID: lineID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetCampfireLineWithResponse(ctx, s.client.accountID, campfireID, lineID)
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

	line := campfireLineFromGenerated(*resp.JSON200)
	return &line, nil
}

// CreateLine creates a new line (message) in a campfire.
// opts is optional; pass a CreateLineOptions to set content_type (text/html or text/plain),
// or to post files already uploaded or a chatbot's command.
//
// Returns the created line, or nil with a nil error when Basecamp took the
// message for a chatbot (a command, or any text in a Ping with one): the line
// arrives in the chat soon after.
func (s *CampfiresService) CreateLine(ctx context.Context, campfireID int64, content string, opts ...*CreateLineOptions) (result *CampfireLine, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "CreateLine",
		ResourceType: "campfire_line", IsMutation: true,
		ResourceID: campfireID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if len(opts) > 1 {
		err = ErrUsage("CreateLine accepts at most one CreateLineOptions argument")
		return nil, err
	}

	if content == "" && (len(opts) == 0 || opts[0] == nil || opts[0].Type != LineTypeUpload) {
		err = ErrUsage("campfire line content is required")
		return nil, err
	}

	body := generated.CreateCampfireLineJSONRequestBody{
		Content: omitzero(content),
	}
	if len(opts) > 0 && opts[0] != nil && opts[0].ContentType != "" {
		switch opts[0].ContentType {
		case LineContentTypePlain, LineContentTypeHTML:
			body.ContentType = &opts[0].ContentType
		default:
			err = ErrUsage("content_type must be \"text/plain\" or \"text/html\"")
			return nil, err
		}
	}
	if len(opts) > 0 && opts[0] != nil {
		body.OriginalId = omitzero(opts[0].OriginalID)
		body.Excerpt = omitzero(opts[0].Excerpt)
		body.Uuid = omitzero(opts[0].UUID)
		body.Type = omitzero(opts[0].Type)
		body.Name = omitzero(opts[0].Name)
		if len(opts[0].SGIDs) > 0 {
			body.Sgid = &opts[0].SGIDs
		}
		body.ServiceName = omitzero(opts[0].ServiceName)
		body.Command = omitzero(opts[0].Command)
	}

	resp, err := s.client.parent.gen.CreateCampfireLineWithResponse(ctx, s.client.accountID, campfireID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if len(resp.Body) == 0 {
		return nil, nil
	}
	if resp.JSON201 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	line := campfireLineFromGenerated(*resp.JSON201)
	return &line, nil
}

// UpdateLine updates the content of an existing line (message) in a campfire.
// The content is always treated as rich text (HTML) — the server coerces every
// edited line to rich text — and only the line's creator may edit it.
// Returns the updated line, which Basecamp answers with (200 OK).
func (s *CampfiresService) UpdateLine(ctx context.Context, campfireID, lineID int64, content string) (result *CampfireLine, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "UpdateLine",
		ResourceType: "campfire_line", IsMutation: true,
		ResourceID: lineID,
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
		err = ErrUsage("campfire line content is required")
		return nil, err
	}

	body := generated.UpdateCampfireLineJSONRequestBody{
		Content: content,
	}

	resp, err := s.client.parent.gen.UpdateCampfireLineWithResponse(ctx, s.client.accountID, campfireID, lineID, body)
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

	line := campfireLineFromGenerated(*resp.JSON200)
	return &line, nil
}

// DeleteLine deletes a line (message) from a campfire.
func (s *CampfiresService) DeleteLine(ctx context.Context, campfireID, lineID int64) (err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "DeleteLine",
		ResourceType: "campfire_line", IsMutation: true,
		ResourceID: lineID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.DeleteCampfireLineWithResponse(ctx, s.client.accountID, campfireID, lineID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// ListUploads returns all uploaded files in a campfire.
//
// By default, returns up to 100 uploads. Use Limit: -1 for unlimited.
//
// Pagination options:
//   - Limit: maximum number of uploads to return (0 = 100, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned CampfireLineListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *CampfiresService) ListUploads(ctx context.Context, campfireID int64, opts *CampfireUploadListOptions) (result *CampfireLineListResult, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "ListUploads",
		ResourceType: "campfire_line", IsMutation: false,
		ResourceID: campfireID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request ListUploadsPage sends.
	resp, err := s.listUploadsFirst(ctx, campfireID, opts)
	if err != nil {
		return nil, err
	}

	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	lines := []CampfireLine{}
	if resp.JSON200 != nil {
		for _, gl := range *resp.JSON200 {
			lines = append(lines, campfireLineFromGenerated(gl))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(lines), opts.Limit, resp.HTTPResponse)
		return &CampfireLineListResult{Lines: lines[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = default (100), -1 = unlimited, >0 = specific limit
	limit := DefaultCampfireUploadLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(lines) >= limit {
		return &CampfireLineListResult{Lines: lines[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(lines), limit)}}, nil
	}

	// Follow pagination via Link headers
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(lines), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gl generated.CampfireLine
		if err := json.Unmarshal(raw, &gl); err != nil {
			return nil, fmt.Errorf("failed to parse campfire upload: %w", err)
		}
		lines = append(lines, campfireLineFromGenerated(gl))
	}

	return &CampfireLineListResult{Lines: lines, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ListUploadsPage returns one page of what ListUploads walks: exactly one
// request, that page's items, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: ListUploads's first request, with
// this call's filters, where a positive page starts at that page (0 or negative
// pins none). A non-empty continuation (a previous Page.Next) wins: it is sent
// verbatim with its own query, and this call's filters and page are ignored. No
// item cap (Limit or a per-operation default) applies. A continuation that is
// not an absolute URL on the client's base-URL origin, or whose path is not the
// one this call's arguments build, fails with a usage error before any request.
func (s *CampfiresService) ListUploadsPage(ctx context.Context, campfireID int64, opts *CampfireUploadListOptions, continuation string) (result *Page[CampfireLine], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Campfires", Operation: "ListUploads",
		ResourceType: "campfire_line", IsMutation: false,
		ResourceID: campfireID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []CampfireLine, error) {
		resp, err := s.listUploadsFirst(ctx, campfireID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, campfireLineFromGenerated), nil
	}, decodeList(campfireLineFromGenerated))
}

// listUploadsFirst sends the first request ListUploads and ListUploadsPage share and
// checks its status.
func (s *CampfiresService) listUploadsFirst(ctx context.Context, campfireID int64, opts *CampfireUploadListOptions) (*generated.ListCampfireUploadsResponse, error) {
	var err error
	var uploadParams *generated.ListCampfireUploadsParams
	if opts != nil && (opts.Sort != "" || opts.Direction != "" || opts.Page > 0) {
		uploadParams = &generated.ListCampfireUploadsParams{
			Sort:      omitzero(opts.Sort),
			Direction: omitzero(opts.Direction),
		}
		if opts.Page > 0 {
			var page *int32
			if page, err = pageParam(ctx, opts.Page); err != nil {
				return nil, err
			}
			uploadParams.Page = page
		}
	}

	resp, err := s.client.parent.gen.ListCampfireUploadsWithResponse(ctx, s.client.accountID, campfireID, uploadParams)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// CreateUpload uploads a file to a campfire.
// filename is the name of the file, contentType is the MIME type (e.g., "image/png"),
// and data is the raw file content. opts is optional; pass a CreateUploadOptions to set the
// line's UUID. Returns the created upload line.
func (s *CampfiresService) CreateUpload(ctx context.Context, campfireID int64, filename, contentType string, data io.Reader, opts ...*CreateUploadOptions) (result *CampfireLine, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "CreateUpload",
		ResourceType: "campfire_line", IsMutation: true,
		ResourceID: campfireID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if len(opts) > 1 {
		err = ErrUsage("CreateUpload accepts at most one CreateUploadOptions argument")
		return nil, err
	}
	if filename == "" {
		err = ErrUsage("filename is required")
		return nil, err
	}
	if contentType == "" {
		err = ErrUsage("content type is required")
		return nil, err
	}

	if data == nil {
		err = ErrUsage("file data is required")
		return nil, err
	}

	body, err := io.ReadAll(data)
	if err != nil {
		err = fmt.Errorf("failed to read file data: %w", err)
		return nil, err
	}

	if len(body) == 0 {
		err = ErrUsage("file data is required")
		return nil, err
	}

	params := campfireUploadParams(filename, opts)

	resp, err := s.client.parent.gen.CreateCampfireUploadWithBodyWithResponse(ctx, s.client.accountID, campfireID, params, contentType, bytes.NewReader(body))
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

	line := campfireLineFromGenerated(*resp.JSON201)
	return &line, nil
}

// CreateUploadFromBody uploads a file to a campfire from a RequestBody — bytes,
// a file or a stream factory — without reading it into memory. The body's
// ContentType is the upload's MIME type; its OnProgress, when set, reports the
// upload's progress (SPEC §13 "Bodies"). Returns the created upload line.
func (s *CampfiresService) CreateUploadFromBody(ctx context.Context, campfireID int64, filename string, body *RequestBody, opts ...*CreateUploadOptions) (result *CampfireLine, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "CreateUpload",
		ResourceType: "campfire_line", IsMutation: true,
		ResourceID: campfireID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if len(opts) > 1 {
		err = ErrUsage("CreateUpload accepts at most one CreateUploadOptions argument")
		return nil, err
	}
	if filename == "" {
		err = ErrUsage("filename is required")
		return nil, err
	}
	if err = body.validate(); err != nil {
		return nil, err
	}
	if body.ContentType == "" {
		err = ErrUsage("content type is required")
		return nil, err
	}

	params := campfireUploadParams(filename, opts)

	reader := newRequestBodyReader(body)
	defer func() { _ = reader.Close() }()
	resp, err := s.client.parent.gen.CreateCampfireUploadWithBodyWithResponse(ctx, s.client.accountID, campfireID, params, body.ContentType, reader)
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

	line := campfireLineFromGenerated(*resp.JSON201)
	return &line, nil
}

func campfireUploadParams(filename string, opts []*CreateUploadOptions) *generated.CreateCampfireUploadParams {
	params := &generated.CreateCampfireUploadParams{Name: filename}
	if len(opts) > 0 && opts[0] != nil {
		params.Uuid = omitzero(opts[0].UUID)
	}
	return params
}

// ChatbotListOptions specifies options for listing chatbots.
type ChatbotListOptions struct {
	// Limit is the maximum number of chatbots to return.
	// If 0 (default), returns all chatbots.
	Limit int

	// Page: the page number is ignored -- this endpoint is not paginated
	// server-side -- but any positive value still disables auto-pagination,
	// returning the single response as-is without applying Limit.
	Page int
}

// ChatbotListResult contains the results from listing chatbots.
type ChatbotListResult struct {
	// Chatbots is the list of chatbots returned.
	Chatbots []Chatbot `json:"chatbots"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// ListChatbots returns all chatbots for a campfire in the given project.
// Note: the endpoint is project-scoped — bucketID is the project that owns the campfire.
//
// Pagination options:
//   - Limit: maximum number of chatbots to return (0 = all)
//   - Page: the page number is ignored (this endpoint is not paginated
//     server-side), but any positive value still disables auto-pagination,
//     returning the single response as-is without applying Limit
//
// The returned ChatbotListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *CampfiresService) ListChatbots(ctx context.Context, bucketID, campfireID int64, opts *ChatbotListOptions) (result *ChatbotListResult, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "ListChatbots",
		ResourceType: "chatbot", IsMutation: false,
		ResourceID: campfireID,
		ProjectID:  bucketID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request ListChatbotsPage sends.
	resp, err := s.listChatbotsFirst(ctx, bucketID, campfireID)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	chatbots := []Chatbot{}
	if resp.JSON200 != nil {
		for _, gc := range *resp.JSON200 {
			chatbots = append(chatbots, chatbotFromGenerated(gc))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(chatbots), opts.Limit, resp.HTTPResponse)
		return &ChatbotListResult{Chatbots: chatbots[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = all (default for chatbots)
	limit := 0
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(chatbots) >= limit {
		return &ChatbotListResult{Chatbots: chatbots[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(chatbots), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(chatbots), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gc generated.Chatbot
		if err := json.Unmarshal(raw, &gc); err != nil {
			return nil, fmt.Errorf("failed to parse chatbot: %w", err)
		}
		chatbots = append(chatbots, chatbotFromGenerated(gc))
	}

	return &ChatbotListResult{Chatbots: chatbots, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ListChatbotsPage returns one page of what ListChatbots walks: exactly one
// request, that page's items, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: ListChatbots's first request.
// opts is unused: it is taken only so a caller switches from ListChatbots by
// adding Page, and none of its fields (Limit, Page) applies. A non-empty
// continuation (a previous Page.Next) wins: it is sent verbatim with its own
// query. No item cap (Limit or a per-operation default) applies. A continuation
// that is not an absolute URL on the client's base-URL origin, or whose path is
// not the one this call's arguments build, fails with a usage error before any
// request.
func (s *CampfiresService) ListChatbotsPage(ctx context.Context, bucketID, campfireID int64, opts *ChatbotListOptions, continuation string) (result *Page[Chatbot], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Campfires", Operation: "ListChatbots",
		ResourceType: "chatbot", IsMutation: false,
		ResourceID: campfireID,
		ProjectID:  bucketID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Chatbot, error) {
		resp, err := s.listChatbotsFirst(ctx, bucketID, campfireID)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, chatbotFromGenerated), nil
	}, decodeList(chatbotFromGenerated))
}

// listChatbotsFirst sends the first request ListChatbots and ListChatbotsPage share and
// checks its status.
func (s *CampfiresService) listChatbotsFirst(ctx context.Context, bucketID int64, campfireID int64) (*generated.ListChatbotsResponse, error) {
	// Call generated client for first page (spec-conformant - no manual path construction)
	resp, err := s.client.parent.gen.ListChatbotsWithResponse(ctx, s.client.accountID, bucketID, campfireID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// GetChatbot returns a chatbot by ID.
func (s *CampfiresService) GetChatbot(ctx context.Context, bucketID, campfireID, chatbotID int64) (result *Chatbot, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "GetChatbot",
		ResourceType: "chatbot", IsMutation: false,
		ResourceID: chatbotID,
		ProjectID:  bucketID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetChatbotWithResponse(ctx, s.client.accountID, bucketID, campfireID, chatbotID)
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

	chatbot := chatbotFromGenerated(*resp.JSON200)
	return &chatbot, nil
}

// CreateChatbot creates a new chatbot for a campfire in the given project.
// Note: only administrators can manage chatbots. bucketID is the project that
// owns the campfire.
// Returns the created chatbot with its lines_url for posting.
func (s *CampfiresService) CreateChatbot(ctx context.Context, bucketID, campfireID int64, req *CreateChatbotRequest) (result *Chatbot, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "CreateChatbot",
		ResourceType: "chatbot", IsMutation: true,
		ResourceID: campfireID,
		ProjectID:  bucketID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || req.ServiceName == "" {
		err = ErrUsage("chatbot service_name is required")
		return nil, err
	}

	body := generated.CreateChatbotJSONRequestBody{
		ServiceName: req.ServiceName,
	}
	if req.CommandURL != "" {
		body.CommandUrl = &req.CommandURL
	}

	resp, err := s.client.parent.gen.CreateChatbotWithResponse(ctx, s.client.accountID, bucketID, campfireID, body)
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

	chatbot := chatbotFromGenerated(*resp.JSON201)
	return &chatbot, nil
}

// UpdateChatbot updates an existing chatbot.
// Note: bucketID is the project that owns the campfire.
// Returns the updated chatbot.
func (s *CampfiresService) UpdateChatbot(ctx context.Context, bucketID, campfireID, chatbotID int64, req *UpdateChatbotRequest) (result *Chatbot, err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "UpdateChatbot",
		ResourceType: "chatbot", IsMutation: true,
		ResourceID: chatbotID,
		ProjectID:  bucketID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || req.ServiceName == "" {
		err = ErrUsage("chatbot service_name is required")
		return nil, err
	}

	body := generated.UpdateChatbotJSONRequestBody{
		ServiceName: req.ServiceName,
	}
	if req.CommandURL != "" {
		body.CommandUrl = &req.CommandURL
	}

	resp, err := s.client.parent.gen.UpdateChatbotWithResponse(ctx, s.client.accountID, bucketID, campfireID, chatbotID, body)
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

	chatbot := chatbotFromGenerated(*resp.JSON200)
	return &chatbot, nil
}

// DeleteChatbot deletes a chatbot.
// Note: bucketID is the project that owns the campfire.
func (s *CampfiresService) DeleteChatbot(ctx context.Context, bucketID, campfireID, chatbotID int64) (err error) {
	op := OperationInfo{
		Service: "Campfires", Operation: "DeleteChatbot",
		ResourceType: "chatbot", IsMutation: true,
		ResourceID: chatbotID,
		ProjectID:  bucketID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.DeleteChatbotWithResponse(ctx, s.client.accountID, bucketID, campfireID, chatbotID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// campfireFromGenerated converts a generated Campfire to our clean Campfire type.
func campfireFromGenerated(gc generated.Campfire) Campfire {
	c := Campfire{
		Status:           gc.Status,
		VisibleToClients: gc.VisibleToClients,
		Title:            gc.Title,
		Topic:            deref(gc.Topic),
		Position:         int(deref(gc.Position)),
		InheritsStatus:   gc.InheritsStatus,
		Type:             gc.Type,
		URL:              gc.Url,
		AppURL:           gc.AppUrl,
		BookmarkURL:      deref(gc.BookmarkUrl),
		SubscriptionURL:  deref(gc.SubscriptionUrl),
		LinesURL:         deref(gc.LinesUrl),
		FilesURL:         deref(gc.FilesUrl),
		CreatedAt:        gc.CreatedAt,
		UpdatedAt:        gc.UpdatedAt,
	}

	c.ID = gc.Id

	if gc.Bucket.Id != 0 || gc.Bucket.Name != "" {
		c.Bucket = bucketFromGenerated(gc.Bucket)
	}

	if gc.Creator.Id != 0 || gc.Creator.Name != "" {
		creator := personFromGenerated(gc.Creator)
		c.Creator = &creator
	}

	return c
}

// campfireLineFromGenerated converts a generated CampfireLine to our clean CampfireLine type.
func campfireLineFromGenerated(gl generated.CampfireLine) CampfireLine {
	l := CampfireLine{
		Status:           gl.Status,
		VisibleToClients: gl.VisibleToClients,
		Title:            gl.Title,
		InheritsStatus:   gl.InheritsStatus,
		Type:             gl.Type,
		URL:              gl.Url,
		AppURL:           gl.AppUrl,
		BookmarkURL:      deref(gl.BookmarkUrl),
		BoostsCount:      int(deref(gl.BoostsCount)),
		BoostsURL:        deref(gl.BoostsUrl),
		Content:          deref(gl.Content),
		CreatedAt:        gl.CreatedAt,
		UpdatedAt:        gl.UpdatedAt,
	}

	l.ID = gl.Id

	l.Attachments = mapSlice(gl.Attachments, campfireLineAttachmentFromGenerated)

	if gl.Parent.Id != 0 || gl.Parent.Title != "" {
		l.Parent = &Parent{
			ID:     gl.Parent.Id,
			Title:  gl.Parent.Title,
			Type:   gl.Parent.Type,
			URL:    gl.Parent.Url,
			AppURL: gl.Parent.AppUrl,
		}
	}

	if gl.Bucket.Id != 0 || gl.Bucket.Name != "" {
		l.Bucket = bucketFromGenerated(gl.Bucket)
	}

	if gl.Creator.Id != 0 || gl.Creator.Name != "" {
		creator := personFromGenerated(gl.Creator)
		l.Creator = &creator
	}

	l.OriginalID = deref(gl.OriginalId)
	l.Original = campfireLineOriginalFromGenerated(gl.Original)
	l.UUID = gl.Uuid
	l.Language = deref(gl.Language)
	l.SoundURL = deref(gl.SoundUrl)
	l.ImageURL = deref(gl.ImageUrl)

	return l
}

// campfireLineOriginalFromGenerated converts the line a reply quotes; nil in,
// nil out.
func campfireLineOriginalFromGenerated(gen *generated.CampfireLineOriginal) *CampfireLineOriginal {
	if gen == nil {
		return nil
	}
	o := &CampfireLineOriginal{
		ID:               gen.Id,
		Status:           gen.Status,
		Title:            gen.Title,
		CreatedAt:        gen.CreatedAt,
		Type:             gen.Type,
		URL:              gen.Url,
		AppURL:           gen.AppUrl,
		Excerpt:          deref(gen.Excerpt),
		Content:          deref(gen.Content),
		PlainTextContent: deref(gen.PlainTextContent),
		Language:         deref(gen.Language),
		SoundURL:         deref(gen.SoundUrl),
		ImageURL:         deref(gen.ImageUrl),
		Attachments:      mapSlice(gen.Attachments, campfireLineAttachmentFromGenerated),
	}
	if gen.Creator.Id != 0 || gen.Creator.Name != "" {
		creator := personFromGenerated(gen.Creator)
		o.Creator = &creator
	}
	return o
}

func campfireLineAttachmentFromGenerated(ga generated.CampfireLineAttachment) CampfireLineAttachment {
	a := CampfireLineAttachment{
		Title:             deref(ga.Title),
		URL:               deref(ga.Url),
		Filename:          deref(ga.Filename),
		ContentType:       deref(ga.ContentType),
		ByteSize:          deref(ga.ByteSize),
		DownloadURL:       deref(ga.DownloadUrl),
		Key:               deref(ga.Key),
		Previewable:       ga.Previewable,
		PreviewURL:        deref(ga.PreviewUrl),
		ThumbnailURL:      deref(ga.ThumbnailUrl),
		ProcessingPreview: deref(ga.ProcessingPreview),
	}
	if ga.Width != nil {
		w := int32(*ga.Width)
		a.Width = &w
	}
	if ga.Height != nil {
		h := int32(*ga.Height)
		a.Height = &h
	}
	return a
}

// chatbotFromGenerated converts a generated Chatbot to our clean Chatbot type.
func chatbotFromGenerated(gc generated.Chatbot) Chatbot {
	c := Chatbot{
		ServiceName: gc.ServiceName,
		CommandURL:  deref(gc.CommandUrl),
		URL:         deref(gc.Url),
		AppURL:      deref(gc.AppUrl),
		LinesURL:    deref(gc.LinesUrl),
		CreatedAt:   gc.CreatedAt,
		UpdatedAt:   gc.UpdatedAt,
	}

	c.ID = gc.Id

	return c
}
