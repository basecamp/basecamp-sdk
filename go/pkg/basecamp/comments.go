package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// DefaultCommentLimit is the default number of comments to return when no limit is specified.
const DefaultCommentLimit = 100

// Comment represents a Basecamp comment on a recording.
type Comment struct {
	ID               int64           `json:"id"`
	Status           RecordingStatus `json:"status"`
	VisibleToClients bool            `json:"visible_to_clients"`
	CreatedAt        time.Time       `json:"created_at"`
	UpdatedAt        time.Time       `json:"updated_at"`
	Title            string          `json:"title,omitempty"`
	InheritsStatus   bool            `json:"inherits_status"`
	Content          string          `json:"content"`
	// ContentAttachments holds structured metadata for the downloadable files
	// embedded in the rich text Content. @required — the API always sends this
	// array (empty when the content has no inline files). No omitempty, so on
	// marshal a non-nil slice emits its elements ([] when empty) and a nil
	// slice emits null; the key is never
	// dropped. Decode distinguishes a server-sent [] (non-nil) from nil. See
	// RichTextAttachment.
	ContentAttachments []RichTextAttachment `json:"content_attachments"`
	Type               string               `json:"type"`
	URL                string               `json:"url"`
	AppURL             string               `json:"app_url"`
	BookmarkURL        string               `json:"bookmark_url,omitempty"`
	BoostsCount        int                  `json:"boosts_count,omitempty"`
	BoostsURL          string               `json:"boosts_url,omitempty"`
	// ContentVersion identifies the current content: it changes when that is
	// edited, and not for a boost. Send it back in UpdateCommentRequest to have
	// Basecamp refuse the update if someone edited the comment in between.
	// Opaque: compare for equality only.
	ContentVersion string  `json:"content_version,omitempty"`
	Parent         *Parent `json:"parent,omitempty"`
	Bucket         *Bucket `json:"bucket,omitempty"`
	Creator        *Person `json:"creator,omitempty"`
	// Boosts is every boost on the comment, oldest first. Only List sends it:
	// empty there when the comment has none, nil on every other read, which has
	// BoostsCount and BoostsURL alone.
	Boosts []Boost `json:"boosts,omitzero"`
	// OriginalID is the ID of the comment this one replies to; 0 when it is not
	// a reply. It stays after the quoted comment is deleted.
	OriginalID int64 `json:"original_id,omitempty"`
	// Excerpt is the part of the quoted comment the reply picked out, as plain
	// text. Set only when the reply was created with one; show it instead of
	// Original's Content when it is.
	Excerpt string `json:"excerpt,omitempty"`
	// Original is the comment this one replies to. Nil when the comment is not a
	// reply, and once the quoted comment has been trashed or deleted.
	Original *CommentOriginal `json:"original,omitempty"`
}

// CommentOriginal is the comment a reply quotes. It is not a full Comment: it
// has no parent, bucket, updated_at or boosts, and never carries its own
// original. Creator has an ID, Name and AvatarURL only.
type CommentOriginal struct {
	ID        int64           `json:"id"`
	Status    RecordingStatus `json:"status"`
	CreatedAt time.Time       `json:"created_at"`
	URL       string          `json:"url"`
	AppURL    string          `json:"app_url"`
	Creator   *Person         `json:"creator,omitempty"`
	Content   string          `json:"content"`
	// ContentAttachments holds the files embedded in Content, empty when there
	// are none. See Comment.ContentAttachments.
	ContentAttachments []RichTextAttachment `json:"content_attachments"`
	// Title is the quoted comment's title, such as "Re: We won Leto!", and Type is
	// "Comment". Both are empty when not sent.
	Title string        `json:"title,omitempty"`
	Type  RecordingType `json:"type,omitempty"`
}

// CreateCommentRequest specifies the parameters for creating a comment.
type CreateCommentRequest struct {
	// Content is the comment text in HTML (required).
	Content string `json:"content"`
	// OriginalID is the ID of the comment this one replies to; 0 posts a comment
	// that is not a reply. It must be another comment on the same recording that
	// is not trashed or deleted, or the create fails with a not_found error and
	// posts nothing.
	OriginalID int64 `json:"original_id,omitempty"`
	// Excerpt is the part of the original comment being replied to, as plain
	// text, kept with the reply and shown instead of the whole original. Basecamp
	// stores it as sent, without checking that the original contains it. Only
	// used with OriginalID.
	Excerpt string `json:"excerpt,omitempty"`
}

// UpdateCommentRequest specifies the parameters for updating a comment.
type UpdateCommentRequest struct {
	// Content is the comment text in HTML (required).
	Content string `json:"content"`
	// ContentVersion is the ContentVersion of the read this update is based on.
	// If the comment has been edited since, the update fails with a
	// *ContentVersionConflictError and nothing is saved. Send the version you
	// read, never one fetched just to send: a fresh version always matches, and
	// the update then erases the edit it should have stopped at. Empty sends
	// none, and the update goes through unchecked.
	ContentVersion string `json:"content_version,omitempty"`
}

// CommentListOptions specifies options for listing comments.
type CommentListOptions struct {
	// Limit is the maximum number of comments to return.
	// If 0, uses DefaultCommentLimit (100). Use -1 for unlimited.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// CommentListResult contains the results from listing comments.
type CommentListResult struct {
	// Comments is the list of comments returned.
	Comments []Comment `json:"comments"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// CommentsService handles comment operations.
type CommentsService struct {
	client *AccountClient
}

// NewCommentsService creates a new CommentsService.
func NewCommentsService(client *AccountClient) *CommentsService {
	return &CommentsService{client: client}
}

// List returns comments on a recording.
//
// By default, returns up to 100 comments. Use Limit: -1 for unlimited.
//
// Pagination options:
//   - Limit: maximum number of comments to return (0 = 100, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned CommentListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *CommentsService) List(ctx context.Context, recordingID int64, opts *CommentListOptions) (result *CommentListResult, err error) {
	op := OperationInfo{
		Service: "Comments", Operation: "List",
		ResourceType: "comment", IsMutation: false,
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
	comments := []Comment{}
	if resp.JSON200 != nil {
		for _, gc := range *resp.JSON200 {
			comments = append(comments, commentFromGenerated(gc))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(comments), opts.Limit, resp.HTTPResponse)
		return &CommentListResult{Comments: comments[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = default (100), -1 = unlimited, >0 = specific limit
	limit := DefaultCommentLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(comments) >= limit {
		return &CommentListResult{Comments: comments[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(comments), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(comments), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gc generated.Comment
		if err := json.Unmarshal(raw, &gc); err != nil {
			return nil, fmt.Errorf("failed to parse comment: %w", err)
		}
		comments = append(comments, commentFromGenerated(gc))
	}

	return &CommentListResult{Comments: comments, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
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
func (s *CommentsService) ListPage(ctx context.Context, recordingID int64, opts *CommentListOptions, continuation string) (result *Page[Comment], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Comments", Operation: "List",
		ResourceType: "comment", IsMutation: false,
		ResourceID: recordingID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Comment, error) {
		resp, err := s.listFirst(ctx, recordingID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, commentFromGenerated), nil
	}, decodeList(commentFromGenerated))
}

// listFirst sends the first request List and ListPage share and
// checks its status.
func (s *CommentsService) listFirst(ctx context.Context, recordingID int64, opts *CommentListOptions) (*generated.ListCommentsResponse, error) {
	var err error
	var params *generated.ListCommentsParams
	if opts != nil && opts.Page > 0 {
		var page *int32
		if page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
		params = &generated.ListCommentsParams{Page: page}
	}

	// Call generated client for first page (spec-conformant - no manual path construction)
	resp, err := s.client.parent.gen.ListCommentsWithResponse(ctx, s.client.accountID, recordingID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// Get returns a comment by ID.
func (s *CommentsService) Get(ctx context.Context, commentID int64) (result *Comment, err error) {
	op := OperationInfo{
		Service: "Comments", Operation: "Get",
		ResourceType: "comment", IsMutation: false,
		ResourceID: commentID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetCommentWithResponse(ctx, s.client.accountID, commentID)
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

	comment := commentFromGenerated(*resp.JSON200)
	return &comment, nil
}

// Create creates a new comment on a recording.
// Returns the created comment.
func (s *CommentsService) Create(ctx context.Context, recordingID int64, req *CreateCommentRequest) (result *Comment, err error) {
	op := OperationInfo{
		Service: "Comments", Operation: "Create",
		ResourceType: "comment", IsMutation: true,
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

	if req == nil || req.Content == "" {
		err = ErrUsage("comment content is required")
		return nil, err
	}

	body := generated.CreateCommentJSONRequestBody{
		Content:    req.Content,
		OriginalId: omitzero(req.OriginalID),
		Excerpt:    optionalString(req.Excerpt),
	}

	resp, err := s.client.parent.gen.CreateCommentWithResponse(ctx, s.client.accountID, recordingID, body)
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

	comment := commentFromGenerated(*resp.JSON201)
	return &comment, nil
}

// Update updates an existing comment.
//
// Update reads nothing first, so without ContentVersion it overwrites an edit
// someone saved after your read. Set ContentVersion from that read to have the
// update refused instead, with a *ContentVersionConflictError.
//
// Returns the updated comment.
func (s *CommentsService) Update(ctx context.Context, commentID int64, req *UpdateCommentRequest) (result *Comment, err error) {
	op := OperationInfo{
		Service: "Comments", Operation: "Update",
		ResourceType: "comment", IsMutation: true,
		ResourceID: commentID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || req.Content == "" {
		err = ErrUsage("comment content is required")
		return nil, err
	}

	body := generated.UpdateCommentJSONRequestBody{
		Content:        req.Content,
		ContentVersion: optionalString(req.ContentVersion),
	}

	resp, err := s.client.parent.gen.UpdateCommentWithResponse(ctx, s.client.accountID, commentID, body)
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

	comment := commentFromGenerated(*resp.JSON200)
	return &comment, nil
}

// Trash moves a comment to the trash.
// Trashed comments can be recovered from the trash.
func (s *CommentsService) Trash(ctx context.Context, commentID int64) (err error) {
	op := OperationInfo{
		Service: "Comments", Operation: "Trash",
		ResourceType: "comment", IsMutation: true,
		ResourceID: commentID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.TrashRecordingWithResponse(ctx, s.client.accountID, commentID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Note: Permanent deletion of comments is not supported by the Basecamp API.
// Use Trash() to move comments to trash (recoverable via the web UI).

// commentFromGenerated converts a generated Comment to our clean Comment type.
func commentFromGenerated(gc generated.Comment) Comment {
	c := Comment{
		Status:           gc.Status,
		VisibleToClients: gc.VisibleToClients,
		Title:            gc.Title,
		InheritsStatus:   gc.InheritsStatus,
		Content:          gc.Content,
		Type:             gc.Type,
		URL:              gc.Url,
		AppURL:           gc.AppUrl,
		BookmarkURL:      deref(gc.BookmarkUrl),
		BoostsCount:      int(deref(gc.BoostsCount)),
		BoostsURL:        deref(gc.BoostsUrl),
		ContentVersion:   deref(gc.ContentVersion),
		CreatedAt:        gc.CreatedAt,
		UpdatedAt:        gc.UpdatedAt,
	}

	if gc.Id != 0 {
		c.ID = gc.Id
	}

	// Convert nested types
	if gc.Parent.Id != 0 || gc.Parent.Title != "" {
		c.Parent = &Parent{
			ID:     gc.Parent.Id,
			Title:  gc.Parent.Title,
			Type:   gc.Parent.Type,
			URL:    gc.Parent.Url,
			AppURL: gc.Parent.AppUrl,
		}
	}

	if gc.Bucket.Id != 0 || gc.Bucket.Name != "" {
		c.Bucket = bucketFromGenerated(gc.Bucket)
	}

	if gc.Creator.Id != 0 || gc.Creator.Name != "" {
		creator := personFromGenerated(gc.Creator)
		c.Creator = &creator
	}

	c.ContentAttachments = richTextAttachmentsFromGenerated(gc.ContentAttachments)

	c.Boosts = mapSlice(gc.Boosts, boostFromGenerated)
	c.OriginalID = deref(gc.OriginalId)
	c.Excerpt = deref(gc.Excerpt)
	c.Original = commentOriginalFromGenerated(gc.Original)

	return c
}

// commentOriginalFromGenerated converts the comment a reply quotes; nil in, nil
// out.
func commentOriginalFromGenerated(gen *generated.CommentOriginal) *CommentOriginal {
	if gen == nil {
		return nil
	}
	o := &CommentOriginal{
		ID:                 gen.Id,
		Status:             gen.Status,
		CreatedAt:          gen.CreatedAt,
		URL:                gen.Url,
		AppURL:             gen.AppUrl,
		Content:            gen.Content,
		ContentAttachments: richTextAttachmentsFromGenerated(gen.ContentAttachments),
		Title:              deref(gen.Title),
		Type:               deref(gen.Type),
	}
	if gen.Creator.Id != 0 || gen.Creator.Name != "" {
		creator := personFromGenerated(gen.Creator)
		o.Creator = &creator
	}
	return o
}

// ExpandMentions returns content that mentions each of the given people, for
// posting as a comment — or, since the markup is the same, as a rich-text
// Campfire line. Every requested id is read through People().Get for its
// attachable_sgid — one read per distinct id, always: an sgid already in the
// content is unsigned and cannot prove the person is mentioned, so it never
// stands in for the read — and the mentions are placed as WithMentions places
// them, which adds nothing for a person whose exact attachable_sgid the
// content already carries. A person read that fails — an id that is not a
// person in this account, a 403 — fails the expansion; nothing is posted on a
// partial mention list.
//
// The rendered mentions round-trip: MentionedPersonIDs on the returned content
// reports every id passed here, and RecordingsService.Summarize reports them
// on the comment once posted.
func (s *CommentsService) ExpandMentions(ctx context.Context, content string, personIDs []int64) (string, error) {
	if len(personIDs) == 0 {
		return content, nil
	}
	people := make([]Person, 0, len(personIDs))
	seen := map[int64]struct{}{}
	for _, id := range personIDs {
		if id <= 0 {
			return "", ErrUsage(fmt.Sprintf("invalid mention person id %d", id))
		}
		if _, dup := seen[id]; dup {
			continue
		}
		seen[id] = struct{}{}
		person, err := s.client.People().Get(ctx, id)
		if err != nil {
			return "", fmt.Errorf("resolving mention for person %d: %w", id, err)
		}
		people = append(people, *person)
	}
	return WithMentions(content, people)
}

// CreateWithMentions creates a comment on a recording whose content mentions
// the given people: ExpandMentions, then Create. The mention reads happen
// before the write, so a failed lookup posts nothing. For a reply that mentions
// people, call ExpandMentions, then Create with an OriginalID.
func (s *CommentsService) CreateWithMentions(ctx context.Context, recordingID int64, content string, personIDs []int64) (*Comment, error) {
	if content == "" {
		return nil, ErrUsage("comment content is required")
	}
	expanded, err := s.ExpandMentions(ctx, content, personIDs)
	if err != nil {
		return nil, err
	}
	return s.Create(ctx, recordingID, &CreateCommentRequest{Content: expanded})
}
