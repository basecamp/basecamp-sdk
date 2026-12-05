package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// ForwardListOptions specifies options for listing forwards.
type ForwardListOptions struct {
	// Limit is the maximum number of forwards to return.
	// If 0 (default), returns all forwards. Use a positive value to cap results.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int

	// Sort field: "created_at" or "updated_at".
	Sort string

	// Direction: "asc" or "desc".
	Direction string
}

// ForwardReplyListOptions specifies options for listing forward replies.
type ForwardReplyListOptions struct {
	// Limit is the maximum number of replies to return.
	// If 0 (default), returns all replies. Use a positive value to cap results.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// ForwardListResult contains the results from listing forwards.
type ForwardListResult struct {
	// Forwards is the list of forwards returned.
	Forwards []Forward `json:"forwards"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// ForwardReplyListResult contains the results from listing forward replies.
type ForwardReplyListResult struct {
	// Replies is the list of forward replies returned.
	Replies []ForwardReply `json:"replies"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// Inbox represents a Basecamp email inbox (forwards tool).
type Inbox struct {
	ID               int64           `json:"id"`
	Status           RecordingStatus `json:"status"`
	VisibleToClients bool            `json:"visible_to_clients"`
	CreatedAt        time.Time       `json:"created_at"`
	UpdatedAt        time.Time       `json:"updated_at"`
	Title            string          `json:"title"`
	InheritsStatus   bool            `json:"inherits_status"`
	Position         int             `json:"position,omitempty"`
	Type             string          `json:"type"`
	URL              string          `json:"url"`
	AppURL           string          `json:"app_url"`
	BookmarkURL      string          `json:"bookmark_url,omitempty"`
	ForwardsCount    int             `json:"forwards_count,omitempty"`
	ForwardsURL      string          `json:"forwards_url,omitempty"`
	Bucket           *Bucket         `json:"bucket,omitempty"`
	Creator          *Person         `json:"creator,omitempty"`
}

// Forward represents a forwarded email in Basecamp.
type Forward struct {
	ID               int64           `json:"id"`
	Status           RecordingStatus `json:"status"`
	VisibleToClients bool            `json:"visible_to_clients"`
	CreatedAt        time.Time       `json:"created_at"`
	UpdatedAt        time.Time       `json:"updated_at"`
	Title            string          `json:"title,omitempty"`
	InheritsStatus   bool            `json:"inherits_status"`
	Subject          string          `json:"subject"`
	Content          string          `json:"content"`
	// ContentAttachments holds structured metadata for the downloadable files
	// embedded in the rich text Content. @required — the API always sends this
	// array (empty when the content has no inline files). No omitempty, so on
	// marshal a non-nil slice emits its elements ([] when empty) and a nil
	// slice emits null; the key is never
	// dropped. Decode distinguishes a server-sent [] (non-nil) from nil. See
	// RichTextAttachment.
	ContentAttachments []RichTextAttachment `json:"content_attachments"`
	From               string               `json:"from"`
	Type               string               `json:"type"`
	URL                string               `json:"url"`
	AppURL             string               `json:"app_url"`
	BookmarkURL        string               `json:"bookmark_url,omitempty"`
	SubscriptionURL    string               `json:"subscription_url,omitempty"`
	RepliesCount       int                  `json:"replies_count,omitempty"`
	RepliesURL         string               `json:"replies_url,omitempty"`
	Parent             *Parent              `json:"parent,omitempty"`
	Bucket             *Bucket              `json:"bucket,omitempty"`
	Creator            *Person              `json:"creator,omitempty"`
}

// ForwardReply represents a reply to a forwarded email.
type ForwardReply struct {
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
	Parent             *Parent              `json:"parent,omitempty"`
	Bucket             *Bucket              `json:"bucket,omitempty"`
	Creator            *Person              `json:"creator,omitempty"`
}

// ForwardsService handles email forward operations.
type ForwardsService struct {
	client *AccountClient
}

// NewForwardsService creates a new ForwardsService.
func NewForwardsService(client *AccountClient) *ForwardsService {
	return &ForwardsService{client: client}
}

// GetInbox returns an inbox by ID.
func (s *ForwardsService) GetInbox(ctx context.Context, inboxID int64) (result *Inbox, err error) {
	op := OperationInfo{
		Service: "Forwards", Operation: "GetInbox",
		ResourceType: "inbox", IsMutation: false,
		ResourceID: inboxID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetInboxWithResponse(ctx, s.client.accountID, inboxID)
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

	inbox := inboxFromGenerated(*resp.JSON200)
	return &inbox, nil
}

// List returns all forwards in an inbox.
//
// By default, returns all forwards (no limit). Use Limit to cap results.
//
// Pagination options:
//   - Limit: maximum number of forwards to return (0 = all)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned ForwardListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *ForwardsService) List(ctx context.Context, inboxID int64, opts *ForwardListOptions) (result *ForwardListResult, err error) {
	op := OperationInfo{
		Service: "Forwards", Operation: "List",
		ResourceType: "forward", IsMutation: false,
		ResourceID: inboxID,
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
	resp, err := s.listFirst(ctx, inboxID, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	forwards := []Forward{}
	if resp.JSON200 != nil {
		for _, gf := range *resp.JSON200 {
			forwards = append(forwards, forwardFromGenerated(gf))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(forwards), opts.Limit, resp.HTTPResponse)
		return &ForwardListResult{Forwards: forwards[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = all (default for forwards), >0 = specific limit
	limit := 0 // default to all for forwards
	if opts != nil && opts.Limit > 0 {
		limit = opts.Limit
	}

	// Check if we already have enough items
	if limit > 0 && len(forwards) >= limit {
		return &ForwardListResult{Forwards: forwards[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(forwards), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(forwards), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gf generated.Forward
		if err := json.Unmarshal(raw, &gf); err != nil {
			return nil, fmt.Errorf("failed to parse forward: %w", err)
		}
		forwards = append(forwards, forwardFromGenerated(gf))
	}

	return &ForwardListResult{Forwards: forwards, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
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
func (s *ForwardsService) ListPage(ctx context.Context, inboxID int64, opts *ForwardListOptions, continuation string) (result *Page[Forward], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Forwards", Operation: "List",
		ResourceType: "forward", IsMutation: false,
		ResourceID: inboxID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Forward, error) {
		resp, err := s.listFirst(ctx, inboxID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, forwardFromGenerated), nil
	}, decodeList(forwardFromGenerated))
}

// listFirst sends the first request List and ListPage share and
// checks its status.
func (s *ForwardsService) listFirst(ctx context.Context, inboxID int64, opts *ForwardListOptions) (*generated.ListForwardsResponse, error) {
	var err error
	// Call generated client for first page (spec-conformant - no manual path construction)
	var params *generated.ListForwardsParams
	if opts != nil && (opts.Sort != "" || opts.Direction != "" || opts.Page > 0) {
		params = &generated.ListForwardsParams{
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
	resp, err := s.client.parent.gen.ListForwardsWithResponse(ctx, s.client.accountID, inboxID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// Get returns a forward by ID.
func (s *ForwardsService) Get(ctx context.Context, forwardID int64) (result *Forward, err error) {
	op := OperationInfo{
		Service: "Forwards", Operation: "Get",
		ResourceType: "forward", IsMutation: false,
		ResourceID: forwardID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetForwardWithResponse(ctx, s.client.accountID, forwardID)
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

	forward := forwardFromGenerated(*resp.JSON200)
	return &forward, nil
}

// ListReplies returns all replies to a forward.
//
// By default, returns all replies (no limit). Use Limit to cap results.
//
// Pagination options:
//   - Limit: maximum number of replies to return (0 = all)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned ForwardReplyListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *ForwardsService) ListReplies(ctx context.Context, forwardID int64, opts *ForwardReplyListOptions) (result *ForwardReplyListResult, err error) {
	op := OperationInfo{
		Service: "Forwards", Operation: "ListReplies",
		ResourceType: "forward_reply", IsMutation: false,
		ResourceID: forwardID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request ListRepliesPage sends.
	resp, err := s.listRepliesFirst(ctx, forwardID, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	replies := []ForwardReply{}
	if resp.JSON200 != nil {
		for _, gr := range *resp.JSON200 {
			replies = append(replies, forwardReplyFromGenerated(gr))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(replies), opts.Limit, resp.HTTPResponse)
		return &ForwardReplyListResult{Replies: replies[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = all (default for replies), >0 = specific limit
	limit := 0 // default to all for replies
	if opts != nil && opts.Limit > 0 {
		limit = opts.Limit
	}

	// Check if we already have enough items
	if limit > 0 && len(replies) >= limit {
		return &ForwardReplyListResult{Replies: replies[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(replies), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(replies), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gr generated.ForwardReply
		if err := json.Unmarshal(raw, &gr); err != nil {
			return nil, fmt.Errorf("failed to parse forward reply: %w", err)
		}
		replies = append(replies, forwardReplyFromGenerated(gr))
	}

	return &ForwardReplyListResult{Replies: replies, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ListRepliesPage returns one page of what ListReplies walks: exactly one
// request, that page's items, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: ListReplies's first request, with
// this call's filters, where a positive page starts at that page (0 or negative
// pins none). A non-empty continuation (a previous Page.Next) wins: it is sent
// verbatim with its own query, and this call's filters and page are ignored. No
// item cap (Limit or a per-operation default) applies. A continuation that is
// not an absolute URL on the client's base-URL origin, or whose path is not the
// one this call's arguments build, fails with a usage error before any request.
func (s *ForwardsService) ListRepliesPage(ctx context.Context, forwardID int64, opts *ForwardReplyListOptions, continuation string) (result *Page[ForwardReply], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Forwards", Operation: "ListReplies",
		ResourceType: "forward_reply", IsMutation: false,
		ResourceID: forwardID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []ForwardReply, error) {
		resp, err := s.listRepliesFirst(ctx, forwardID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, forwardReplyFromGenerated), nil
	}, decodeList(forwardReplyFromGenerated))
}

// listRepliesFirst sends the first request ListReplies and ListRepliesPage share and
// checks its status.
func (s *ForwardsService) listRepliesFirst(ctx context.Context, forwardID int64, opts *ForwardReplyListOptions) (*generated.ListForwardRepliesResponse, error) {
	var err error
	// Call generated client for first page (spec-conformant - no manual path construction)
	var params *generated.ListForwardRepliesParams
	if opts != nil && opts.Page > 0 {
		var page *int32
		if page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
		params = &generated.ListForwardRepliesParams{Page: page}
	}

	resp, err := s.client.parent.gen.ListForwardRepliesWithResponse(ctx, s.client.accountID, forwardID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// GetReply returns a forward reply by ID.
func (s *ForwardsService) GetReply(ctx context.Context, forwardID, replyID int64) (result *ForwardReply, err error) {
	op := OperationInfo{
		Service: "Forwards", Operation: "GetReply",
		ResourceType: "forward_reply", IsMutation: false,
		ResourceID: replyID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetForwardReplyWithResponse(ctx, s.client.accountID, forwardID, replyID)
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

	reply := forwardReplyFromGenerated(*resp.JSON200)
	return &reply, nil
}

// inboxFromGenerated converts a generated Inbox to our clean type.
func inboxFromGenerated(gi generated.Inbox) Inbox {
	i := Inbox{
		Status:           gi.Status,
		VisibleToClients: gi.VisibleToClients,
		CreatedAt:        gi.CreatedAt,
		UpdatedAt:        gi.UpdatedAt,
		Title:            gi.Title,
		InheritsStatus:   gi.InheritsStatus,
		Position:         int(deref(gi.Position)),
		Type:             gi.Type,
		URL:              gi.Url,
		AppURL:           gi.AppUrl,
		BookmarkURL:      deref(gi.BookmarkUrl),
		ForwardsCount:    int(deref(gi.ForwardsCount)),
		ForwardsURL:      deref(gi.ForwardsUrl),
	}

	if gi.Id != 0 {
		i.ID = gi.Id
	}

	if gi.Bucket.Id != 0 || gi.Bucket.Name != "" {
		i.Bucket = &Bucket{
			ID:   gi.Bucket.Id,
			Name: gi.Bucket.Name,
			Type: gi.Bucket.Type,
		}
	}

	if gi.Creator.Id != 0 || gi.Creator.Name != "" {
		creator := personFromGenerated(gi.Creator)
		i.Creator = &creator
	}

	return i
}

// forwardFromGenerated converts a generated Forward to our clean type.
func forwardFromGenerated(gf generated.Forward) Forward {
	f := Forward{
		Status:           gf.Status,
		VisibleToClients: gf.VisibleToClients,
		CreatedAt:        gf.CreatedAt,
		UpdatedAt:        gf.UpdatedAt,
		Title:            gf.Title,
		InheritsStatus:   gf.InheritsStatus,
		Subject:          gf.Subject,
		Content:          deref(gf.Content),
		From:             deref(gf.From),
		Type:             gf.Type,
		URL:              gf.Url,
		AppURL:           gf.AppUrl,
		BookmarkURL:      deref(gf.BookmarkUrl),
		SubscriptionURL:  deref(gf.SubscriptionUrl),
		RepliesCount:     int(deref(gf.RepliesCount)),
		RepliesURL:       deref(gf.RepliesUrl),
	}

	if gf.Id != 0 {
		f.ID = gf.Id
	}

	if gf.Parent.Id != 0 || gf.Parent.Title != "" {
		f.Parent = &Parent{
			ID:     gf.Parent.Id,
			Title:  gf.Parent.Title,
			Type:   gf.Parent.Type,
			URL:    gf.Parent.Url,
			AppURL: gf.Parent.AppUrl,
		}
	}

	if gf.Bucket.Id != 0 || gf.Bucket.Name != "" {
		f.Bucket = &Bucket{
			ID:   gf.Bucket.Id,
			Name: gf.Bucket.Name,
			Type: gf.Bucket.Type,
		}
	}

	if gf.Creator.Id != 0 || gf.Creator.Name != "" {
		creator := personFromGenerated(gf.Creator)
		f.Creator = &creator
	}

	f.ContentAttachments = richTextAttachmentsFromGenerated(gf.ContentAttachments)

	return f
}

// forwardReplyFromGenerated converts a generated ForwardReply to our clean type.
func forwardReplyFromGenerated(gr generated.ForwardReply) ForwardReply {
	r := ForwardReply{
		Status:           gr.Status,
		VisibleToClients: gr.VisibleToClients,
		CreatedAt:        gr.CreatedAt,
		UpdatedAt:        gr.UpdatedAt,
		Title:            gr.Title,
		InheritsStatus:   gr.InheritsStatus,
		Content:          gr.Content,
		Type:             gr.Type,
		URL:              gr.Url,
		AppURL:           gr.AppUrl,
		BookmarkURL:      deref(gr.BookmarkUrl),
		BoostsCount:      int(deref(gr.BoostsCount)),
		BoostsURL:        deref(gr.BoostsUrl),
	}

	if gr.Id != 0 {
		r.ID = gr.Id
	}

	if gr.Parent.Id != 0 || gr.Parent.Title != "" {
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

	r.ContentAttachments = richTextAttachmentsFromGenerated(gr.ContentAttachments)

	return r
}
