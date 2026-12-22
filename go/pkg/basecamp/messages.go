package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// DefaultMessageLimit is the default number of messages to return when no limit is specified.
const DefaultMessageLimit = 100

// Message represents a Basecamp message on a message board.
type Message struct {
	ID               int64           `json:"id"`
	Status           RecordingStatus `json:"status"`
	VisibleToClients bool            `json:"visible_to_clients"`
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
	CreatedAt          time.Time            `json:"created_at"`
	UpdatedAt          time.Time            `json:"updated_at"`
	Title              string               `json:"title,omitempty"`
	InheritsStatus     bool                 `json:"inherits_status"`
	Type               string               `json:"type"`
	URL                string               `json:"url"`
	AppURL             string               `json:"app_url"`
	BookmarkURL        string               `json:"bookmark_url,omitempty"`
	BoostsCount        int                  `json:"boosts_count,omitempty"`
	BoostsURL          string               `json:"boosts_url,omitempty"`
	CommentsCount      int                  `json:"comments_count,omitempty"`
	CommentsURL        string               `json:"comments_url,omitempty"`
	SubscriptionURL    string               `json:"subscription_url,omitempty"`
	Parent             *Parent              `json:"parent,omitempty"`
	Bucket             *Bucket              `json:"bucket,omitempty"`
	Creator            *Person              `json:"creator,omitempty"`
	// Category is the message's type, when it has one. BC3 embeds only its id,
	// name and icon, so CreatedAt and UpdatedAt are always zero here; read the
	// full type through MessageTypesService.Get.
	Category *MessageType `json:"category,omitempty"`
	// ContentVersion identifies the current subject and content: it changes when
	// either is edited, and not for a comment, boost, pin, or a change of
	// subscribers, status or category. Set it on an update made from this read, and
	// Basecamp refuses the update if someone edited the message in between.
	// Opaque: compare for equality only. Empty when the server sent none.
	ContentVersion string `json:"content_version,omitempty"`
}

// CreateMessageRequest specifies the parameters for creating a message.
type CreateMessageRequest struct {
	// Subject is the message title (required).
	Subject string `json:"subject"`
	// Content is the message body in HTML (optional).
	Content string `json:"content,omitempty"`
	// Status is either "drafted" or "active" (optional, defaults to active).
	Status string `json:"status,omitempty"`
	// CategoryID is the message type ID (optional).
	CategoryID int64 `json:"category_id,omitempty"`
	// Subscriptions controls who gets notified and subscribed.
	// nil: field omitted (server default). &[]int64{}: subscribe nobody. &[]int64{1,2}: those people.
	Subscriptions *[]int64 `json:"subscriptions,omitempty"`
	// VisibleToClients sets client visibility at create time (optional, tri-state).
	// nil omits the field so the server applies its own default visibility rule; a
	// non-nil value is sent verbatim, and an explicit false reaches the wire (the
	// pointer distinguishes unset from false).
	VisibleToClients *bool `json:"visible_to_clients,omitempty"`
}

// UpdateMessageRequest specifies the parameters for updating a message.
//
// Category handling is presence-bearing across two additive fields. CategoryID
// sets the message type; leaving it zero omits category_id, so the existing
// category is left unchanged. ClearCategory removes the category outright and
// wins over CategoryID when both are set. See MessagesService.Update for the
// wire encoding.
type UpdateMessageRequest struct {
	// Subject is the message title (optional).
	Subject string `json:"subject,omitempty"`
	// Content is the message body in HTML (optional).
	Content string `json:"content,omitempty"`
	// Status is either "drafted" or "active" (optional).
	Status string `json:"status,omitempty"`
	// CategoryID is the message type ID. Zero leaves the category unchanged; a
	// positive value sets it. To remove the category, use ClearCategory.
	CategoryID int64 `json:"category_id,omitempty"`
	// ClearCategory removes the message's category. When true it emits
	// category_id as the empty string on the wire (never null — SPEC §18),
	// which BC3 blank-casts to nil to clear (basecamp/bc3#12521). It takes
	// precedence over CategoryID when both are set. It is a control flag, not a
	// wire field, so it is never marshaled directly.
	ClearCategory bool `json:"-"`
	// ContentVersion is the ContentVersion of the read this update is based on.
	// When the message has been edited since, the update fails with a
	// *ContentVersionConflictError and nothing is saved. Send the version you
	// read, never one fetched just to send: a fresh version always matches, and
	// the update then erases the edit it should have stopped at. Empty leaves it
	// off the wire, and the update goes through unchecked.
	ContentVersion string `json:"content_version,omitempty"`
}

// MessageListOptions specifies options for listing messages.
type MessageListOptions struct {
	// Sort specifies the sort field: "created_at" or "updated_at".
	Sort string

	// Direction specifies the sort direction: "desc" or "asc".
	Direction string

	// Limit is the maximum number of messages to return.
	// If 0, uses DefaultMessageLimit (100). Use -1 for unlimited.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// MessageListResult contains the results from listing messages.
type MessageListResult struct {
	// Messages is the list of messages returned.
	Messages []Message `json:"messages"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// MessagesService handles message operations.
type MessagesService struct {
	client *AccountClient
}

// NewMessagesService creates a new MessagesService.
func NewMessagesService(client *AccountClient) *MessagesService {
	return &MessagesService{client: client}
}

// List returns messages on a message board.
//
// By default, returns up to 100 messages. Use Limit: -1 for unlimited.
//
// Pagination options:
//   - Limit: maximum number of messages to return (0 = 100, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned MessageListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *MessagesService) List(ctx context.Context, boardID int64, opts *MessageListOptions) (result *MessageListResult, err error) {
	op := OperationInfo{
		Service: "Messages", Operation: "List",
		ResourceType: "message", IsMutation: false,
		ResourceID: boardID,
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
	resp, err := s.listFirst(ctx, boardID, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	messages := []Message{}
	if resp.JSON200 != nil {
		for _, gm := range *resp.JSON200 {
			messages = append(messages, messageFromGenerated(gm))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(messages), opts.Limit, resp.HTTPResponse)
		return &MessageListResult{Messages: messages[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = default (100), -1 = unlimited, >0 = specific limit
	limit := DefaultMessageLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(messages) >= limit {
		return &MessageListResult{Messages: messages[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(messages), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(messages), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gm generated.Message
		if err := json.Unmarshal(raw, &gm); err != nil {
			return nil, fmt.Errorf("failed to parse message: %w", err)
		}
		messages = append(messages, messageFromGenerated(gm))
	}

	return &MessageListResult{Messages: messages, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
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
func (s *MessagesService) ListPage(ctx context.Context, boardID int64, opts *MessageListOptions, continuation string) (result *Page[Message], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Messages", Operation: "List",
		ResourceType: "message", IsMutation: false,
		ResourceID: boardID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Message, error) {
		resp, err := s.listFirst(ctx, boardID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, messageFromGenerated), nil
	}, decodeList(messageFromGenerated))
}

// listFirst sends the first request List and ListPage share and
// checks its status.
func (s *MessagesService) listFirst(ctx context.Context, boardID int64, opts *MessageListOptions) (*generated.ListMessagesResponse, error) {
	var err error
	// Build params for generated client
	params := &generated.ListMessagesParams{}
	if opts != nil {
		if opts.Sort != "" {
			params.Sort = &opts.Sort
		}
		if opts.Direction != "" {
			params.Direction = &opts.Direction
		}
		if opts.Page > 0 {
			var page *int32
			if page, err = pageParam(ctx, opts.Page); err != nil {
				return nil, err
			}
			params.Page = page
		}
	}

	// Call generated client for first page (spec-conformant - no manual path construction)
	resp, err := s.client.parent.gen.ListMessagesWithResponse(ctx, s.client.accountID, boardID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// Get returns a message by ID.
func (s *MessagesService) Get(ctx context.Context, messageID int64) (result *Message, err error) {
	op := OperationInfo{
		Service: "Messages", Operation: "Get",
		ResourceType: "message", IsMutation: false,
		ResourceID: messageID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetMessageWithResponse(ctx, s.client.accountID, messageID)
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

	message := messageFromGenerated(*resp.JSON200)
	return &message, nil
}

// Create creates a new message on a message board.
// Returns the created message.
func (s *MessagesService) Create(ctx context.Context, boardID int64, req *CreateMessageRequest) (result *Message, err error) {
	op := OperationInfo{
		Service: "Messages", Operation: "Create",
		ResourceType: "message", IsMutation: true,
		ResourceID: boardID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || req.Subject == "" {
		err = ErrUsage("message subject is required")
		return nil, err
	}

	body := generated.CreateMessageJSONRequestBody{
		Subject:          req.Subject,
		Content:          omitzero(req.Content),
		Status:           omitzero(req.Status),
		Subscriptions:    req.Subscriptions,
		VisibleToClients: req.VisibleToClients,
	}
	if req.CategoryID != 0 {
		body.CategoryId = &req.CategoryID
	}

	resp, err := s.client.parent.gen.CreateMessageWithResponse(ctx, s.client.accountID, boardID, body)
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

	message := messageFromGenerated(*resp.JSON201)
	return &message, nil
}

// Update updates an existing message.
// Returns the updated message.
//
// To clear a message's category, set ClearCategory on the request; it goes on
// the wire as category_id: "" (never null — SPEC §18), which BC3 blank-casts to
// nil to clear (basecamp/bc3#12521), mirroring how CardsService.Update clears a
// due date. Setting CategoryID to a positive value sets the category; leaving
// both unset omits category_id and leaves the existing category unchanged.
// ClearCategory wins when both are set.
//
// Update reads nothing first, so without ContentVersion it overwrites an edit
// someone saved after your read. Set ContentVersion from that read to have the
// update refused instead, with a *ContentVersionConflictError.
func (s *MessagesService) Update(ctx context.Context, messageID int64, req *UpdateMessageRequest) (result *Message, err error) {
	op := OperationInfo{
		Service: "Messages", Operation: "Update",
		ResourceType: "message", IsMutation: true,
		ResourceID: messageID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil {
		err = ErrUsage("update request is required")
		return nil, err
	}

	// Hand-marshaled map, not generated.UpdateMessageJSONRequestBody (SPEC §18
	// rule 1 carve-out, mirroring CardsService.UpdateVerbatim): the explicit
	// category clear is spelled "category_id": "", and the generated *int64
	// member cannot produce it — its spellings are absent (nil) and an integer.
	// A literal null would violate the §18 body-compaction rule; "" is the
	// sanctioned clear spelling (the convention the six SDKs' due_on clears
	// follow). The spec marks category_id x-basecamp-clearable; Rust's generated
	// request spells the clear itself, while the other generated SDKs still type
	// it as an integer. BC3 reads "" as blank and removes the category
	// (basecamp/bc3#12521, messages_controller.rb find_category).
	body := map[string]any{}
	if req.Subject != "" {
		body["subject"] = req.Subject
	}
	if req.Content != "" {
		body["content"] = req.Content
	}
	if req.Status != "" {
		body["status"] = req.Status
	}
	switch {
	case req.ClearCategory:
		body["category_id"] = ""
	case req.CategoryID != 0:
		body["category_id"] = req.CategoryID
	}
	if req.ContentVersion != "" {
		body["content_version"] = req.ContentVersion
	}

	bodyReader, err := marshalBody(body)
	if err != nil {
		return nil, err
	}
	resp, err := s.client.parent.gen.UpdateMessageWithBodyWithResponse(ctx, s.client.accountID, messageID, "application/json", bodyReader)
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

	message := messageFromGenerated(*resp.JSON200)
	return &message, nil
}

// Pin pins a message to the top of the message board.
func (s *MessagesService) Pin(ctx context.Context, messageID int64) (err error) {
	op := OperationInfo{
		Service: "Messages", Operation: "Pin",
		ResourceType: "message", IsMutation: true,
		ResourceID: messageID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.PinMessageWithResponse(ctx, s.client.accountID, messageID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Unpin unpins a message from the top of the message board.
func (s *MessagesService) Unpin(ctx context.Context, messageID int64) (err error) {
	op := OperationInfo{
		Service: "Messages", Operation: "Unpin",
		ResourceType: "message", IsMutation: true,
		ResourceID: messageID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.UnpinMessageWithResponse(ctx, s.client.accountID, messageID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Trash moves a message to the trash.
// Trashed messages can be recovered from the trash.
func (s *MessagesService) Trash(ctx context.Context, messageID int64) (err error) {
	op := OperationInfo{
		Service: "Messages", Operation: "Trash",
		ResourceType: "message", IsMutation: true,
		ResourceID: messageID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.TrashRecordingWithResponse(ctx, s.client.accountID, messageID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Archive moves a message to the archive.
// Archived messages can be unarchived.
func (s *MessagesService) Archive(ctx context.Context, messageID int64) (err error) {
	op := OperationInfo{
		Service: "Messages", Operation: "Archive",
		ResourceType: "message", IsMutation: true,
		ResourceID: messageID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.ArchiveRecordingWithResponse(ctx, s.client.accountID, messageID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Unarchive restores an archived message to active status.
func (s *MessagesService) Unarchive(ctx context.Context, messageID int64) (err error) {
	op := OperationInfo{
		Service: "Messages", Operation: "Unarchive",
		ResourceType: "message", IsMutation: true,
		ResourceID: messageID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.UnarchiveRecordingWithResponse(ctx, s.client.accountID, messageID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// messageFromGenerated converts a generated Message to our clean Message type.
func messageFromGenerated(gm generated.Message) Message {
	m := Message{
		Status:           gm.Status,
		VisibleToClients: gm.VisibleToClients,
		Subject:          gm.Subject,
		Content:          gm.Content,
		Title:            gm.Title,
		InheritsStatus:   gm.InheritsStatus,
		Type:             gm.Type,
		URL:              gm.Url,
		AppURL:           gm.AppUrl,
		BookmarkURL:      deref(gm.BookmarkUrl),
		BoostsCount:      int(deref(gm.BoostsCount)),
		BoostsURL:        deref(gm.BoostsUrl),
		CommentsCount:    int(deref(gm.CommentsCount)),
		CommentsURL:      deref(gm.CommentsUrl),
		SubscriptionURL:  deref(gm.SubscriptionUrl),
		CreatedAt:        gm.CreatedAt,
		UpdatedAt:        gm.UpdatedAt,
		ContentVersion:   deref(gm.ContentVersion),
	}

	if gm.Id != 0 {
		m.ID = gm.Id
	}

	// Convert nested types
	if gm.Parent.Id != 0 || gm.Parent.Title != "" {
		m.Parent = &Parent{
			ID:     gm.Parent.Id,
			Title:  gm.Parent.Title,
			Type:   gm.Parent.Type,
			URL:    gm.Parent.Url,
			AppURL: gm.Parent.AppUrl,
		}
	}

	if gm.Bucket.Id != 0 || gm.Bucket.Name != "" {
		m.Bucket = &Bucket{
			ID:   gm.Bucket.Id,
			Name: gm.Bucket.Name,
			Type: gm.Bucket.Type,
		}
	}

	if gm.Creator.Id != 0 || gm.Creator.Name != "" {
		creator := personFromGenerated(gm.Creator)
		m.Creator = &creator
	}

	if gm.Category != nil {
		m.Category = &MessageType{
			ID:   gm.Category.Id,
			Name: gm.Category.Name,
			Icon: deref(gm.Category.Icon),
		}
	}

	m.ContentAttachments = richTextAttachmentsFromGenerated(gm.ContentAttachments)

	return m
}
