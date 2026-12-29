package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// CloudFile represents a link to a file hosted on an external service
// (Dropbox, Google Drive, Figma, Notion, …) living inside a vault.
type CloudFile struct {
	ID               int64           `json:"id"`
	Status           RecordingStatus `json:"status"`
	VisibleToClients bool            `json:"visible_to_clients"`
	CreatedAt        time.Time       `json:"created_at"`
	UpdatedAt        time.Time       `json:"updated_at"`
	Title            string          `json:"title"`
	InheritsStatus   bool            `json:"inherits_status"`
	Type             string          `json:"type"`
	// URL is the link on the EXTERNAL service — not this record's API URL.
	// BC3's cloud_files jbuilder renders the shared recording partial first and
	// then `json.(recording.recordable, :url, :service)`, which overwrites the
	// recording's url key with the recordable's. AppURL is still this record's
	// Basecamp URL.
	URL             string  `json:"url"`
	AppURL          string  `json:"app_url"`
	BookmarkURL     string  `json:"bookmark_url"`
	SubscriptionURL string  `json:"subscription_url"`
	CommentsCount   int     `json:"comments_count"`
	CommentsURL     string  `json:"comments_url"`
	BoostsCount     int     `json:"boosts_count,omitempty"`
	BoostsURL       string  `json:"boosts_url,omitempty"`
	Position        int     `json:"position,omitempty"`
	Parent          *Parent `json:"parent,omitempty"`
	Bucket          *Bucket `json:"bucket,omitempty"`
	Creator         *Person `json:"creator,omitempty"`
	Description     string  `json:"description"`
	// DescriptionAttachments holds structured metadata for the downloadable
	// files embedded in the rich text Description. @required — the API always
	// sends this array (empty when the description has no inline files). No
	// omitempty, so on marshal a non-nil slice emits its elements ([] when
	// empty) and a nil slice emits null; the key is never dropped. See
	// RichTextAttachment.
	DescriptionAttachments []RichTextAttachment `json:"description_attachments"`
	// Service describes the external service this file lives on, embedded so
	// callers can render its name, supporting text, and example URL without a
	// hard-coded catalogue.
	Service CloudFileService `json:"service"`
	// Color is the color label in Docs & Files: white, red, orange, yellow,
	// green, blue, aqua, purple, gray, pink or brown. Nil and white both mean no
	// label.
	Color *string `json:"color,omitempty"`
}

// CloudFileService is the external service a cloud file points at.
type CloudFileService struct {
	// Name is the display name ("Dropbox", "Google Docs").
	Name string `json:"name"`
	// ExampleURL is a representative URL, suitable as an input placeholder.
	ExampleURL string `json:"example_url"`
	// Code is the short identifier ("dropbox", "google_doc", "figma", "other").
	Code string `json:"code"`
	// ValidPatterns are the regular expressions a cloud file's URL is validated
	// against. A URL matching none of the selected service's patterns is a 422.
	ValidPatterns []string `json:"valid_patterns"`
	// SupportingText is a human-readable hint ("a file or folder on Dropbox").
	// Empty for services that declare none.
	SupportingText string `json:"supporting_text,omitempty"`
}

// CreateCloudFileRequest is the body for creating a cloud file in a vault.
type CreateCloudFileRequest struct {
	// URL is the link on the external service (required). It is validated
	// against the selected service's URL patterns, so it must be a real link
	// for that service.
	URL string `json:"url"`
	// Service is the short service identifier (required) — "dropbox",
	// "google_doc", "figma", … Use "other" for anything matching no recognized
	// service; it accepts any well-formed HTTPS URL.
	Service string `json:"service"`
	// Title is the cloud file's title (optional). Omitting it reads back as
	// "Untitled".
	Title string `json:"title,omitempty"`
	// Description is a rich-text description in HTML (optional).
	Description string `json:"description,omitempty"`
	// Subscriptions controls who gets notified and subscribed.
	// nil: field omitted (server default). &[]int64{}: subscribe nobody.
	Subscriptions *[]int64 `json:"subscriptions,omitempty"`
	// VisibleToClients sets client visibility at create time (optional,
	// tri-state). nil omits the field so the server applies its own default; a
	// non-nil value is sent verbatim. Applies only when creating directly in
	// the tool's vault — an item created inside a folder inherits the folder's
	// visibility. A client caller always creates client-visible records.
	VisibleToClients *bool `json:"visible_to_clients,omitempty"`
}

// UpdateCloudFileRequest is the body for updating a cloud file.
//
// Basecamp keeps every field an update leaves out (bc3#15113), and Update
// sends Title and Description only when they are non-empty, so an empty one is
// left as it is. URL and Service are required, and always sent.
//
// Updating a drafted cloud file also publishes it. A drafted cloud file keeps
// its current subscribers when the request addresses neither Subscriptions
// nor notify.
type UpdateCloudFileRequest struct {
	// URL is the link on the external service (required).
	URL string `json:"url"`
	// Service is the short service identifier (required).
	Service string `json:"service"`
	// Title is the cloud file's title. Left empty, it is not sent, and the
	// current title is kept. To clear it, use ClearTitle.
	Title string `json:"title,omitempty"`
	// Description is the rich-text description in HTML. Left empty, it is not
	// sent, and the current description is kept. To clear it, use
	// ClearDescription.
	Description string `json:"description,omitempty"`
	// ClearTitle clears the title: it goes on the wire as "" (Basecamp then
	// shows "Untitled"). It wins over Title when both are set. A control flag,
	// not a wire field, so it is never marshaled directly.
	ClearTitle bool `json:"-"`
	// ClearDescription clears the description: it goes on the wire as "". It
	// wins over Description when both are set. A control flag, not a wire
	// field, so it is never marshaled directly.
	ClearDescription bool `json:"-"`
	// Subscriptions replaces the subscriber list when addressed; omit both this
	// and notify to leave a draft's subscribers alone.
	Subscriptions *[]int64 `json:"subscriptions,omitempty"`
}

// CloudFileListOptions specifies options for listing cloud files.
type CloudFileListOptions struct {
	// Limit is the maximum number of cloud files to return.
	// If 0 (default), returns all cloud files. Use a positive value to cap results.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// CloudFileListResult contains the results from listing cloud files.
type CloudFileListResult struct {
	// CloudFiles is the list of cloud files returned.
	CloudFiles []CloudFile `json:"cloud_files"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// CloudFilesService handles cloud file operations.
type CloudFilesService struct {
	client *AccountClient
}

// NewCloudFilesService creates a new CloudFilesService.
func NewCloudFilesService(client *AccountClient) *CloudFilesService {
	return &CloudFilesService{client: client}
}

// Get returns a cloud file by ID.
func (s *CloudFilesService) Get(ctx context.Context, cloudFileID int64) (result *CloudFile, err error) {
	op := OperationInfo{
		Service: "CloudFiles", Operation: "Get",
		ResourceType: "cloud_file", IsMutation: false,
		ResourceID: cloudFileID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetCloudFileWithResponse(ctx, s.client.accountID, cloudFileID)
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

	cloudFile := cloudFileFromGenerated(*resp.JSON200)
	return &cloudFile, nil
}

// List returns all cloud files in a vault.
//
// By default, returns all cloud files (no limit). Use Limit to cap results.
//
// Pagination options:
//   - Limit: maximum number of cloud files to return (0 = all)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned CloudFileListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *CloudFilesService) List(ctx context.Context, vaultID int64, opts *CloudFileListOptions) (result *CloudFileListResult, err error) {
	op := OperationInfo{
		Service: "CloudFiles", Operation: "List",
		ResourceType: "cloud_file", IsMutation: false,
		ResourceID: vaultID,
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
	resp, err := s.listFirst(ctx, vaultID, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	cloudFiles := []CloudFile{}
	if resp.JSON200 != nil {
		for _, gc := range *resp.JSON200 {
			cloudFiles = append(cloudFiles, cloudFileFromGenerated(gc))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(cloudFiles), opts.Limit, resp.HTTPResponse)
		return &CloudFileListResult{CloudFiles: cloudFiles[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = all (default for cloud files), >0 = specific limit
	limit := 0 // default to all for cloud files
	if opts != nil && opts.Limit > 0 {
		limit = opts.Limit
	}

	// Check if we already have enough items
	if limit > 0 && len(cloudFiles) >= limit {
		return &CloudFileListResult{CloudFiles: cloudFiles[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(cloudFiles), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(cloudFiles), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gc generated.CloudFile
		if err := json.Unmarshal(raw, &gc); err != nil {
			return nil, fmt.Errorf("failed to parse cloud file: %w", err)
		}
		cloudFiles = append(cloudFiles, cloudFileFromGenerated(gc))
	}

	return &CloudFileListResult{CloudFiles: cloudFiles, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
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
func (s *CloudFilesService) ListPage(ctx context.Context, vaultID int64, opts *CloudFileListOptions, continuation string) (result *Page[CloudFile], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "CloudFiles", Operation: "List",
		ResourceType: "cloud_file", IsMutation: false,
		ResourceID: vaultID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []CloudFile, error) {
		resp, err := s.listFirst(ctx, vaultID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, cloudFileFromGenerated), nil
	}, decodeList(cloudFileFromGenerated))
}

// listFirst sends the first request List and ListPage share and
// checks its status.
func (s *CloudFilesService) listFirst(ctx context.Context, vaultID int64, opts *CloudFileListOptions) (*generated.ListCloudFilesResponse, error) {
	var err error
	// Call generated client for first page (spec-conformant - no manual path construction)
	var params *generated.ListCloudFilesParams
	if opts != nil && opts.Page > 0 {
		var page *int32
		if page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
		params = &generated.ListCloudFilesParams{Page: page}
	}

	resp, err := s.client.parent.gen.ListCloudFilesWithResponse(ctx, s.client.accountID, vaultID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// Create creates a new cloud file in a vault.
//
// The create route is bucket-scoped and nested under the vault:
// POST /{accountId}/buckets/{bucketId}/vaults/{vaultId}/cloud_files.json.
func (s *CloudFilesService) Create(ctx context.Context, bucketID, vaultID int64, req *CreateCloudFileRequest) (result *CloudFile, err error) {
	op := OperationInfo{
		Service: "CloudFiles", Operation: "Create",
		ResourceType: "cloud_file", IsMutation: true,
		ResourceID: vaultID, ProjectID: bucketID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || req.URL == "" {
		err = ErrUsage("cloud file url is required")
		return nil, err
	}
	if req.Service == "" {
		err = ErrUsage("cloud file service is required")
		return nil, err
	}

	body := generated.CreateCloudFileJSONRequestBody{
		Url:              req.URL,
		Service:          req.Service,
		Title:            omitzero(req.Title),
		Description:      omitzero(req.Description),
		Subscriptions:    req.Subscriptions,
		VisibleToClients: req.VisibleToClients,
	}

	resp, err := s.client.parent.gen.CreateCloudFileWithResponse(ctx, s.client.accountID, bucketID, vaultID, body)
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

	cloudFile := cloudFileFromGenerated(*resp.JSON201)
	return &cloudFile, nil
}

// Update updates a cloud file in one PUT: URL and Service always, and Title,
// Description and Subscriptions only when set. Basecamp keeps what the request
// leaves out; see UpdateCloudFileRequest.
func (s *CloudFilesService) Update(ctx context.Context, cloudFileID int64, req *UpdateCloudFileRequest) (result *CloudFile, err error) {
	op := OperationInfo{
		Service: "CloudFiles", Operation: "Update",
		ResourceType: "cloud_file", IsMutation: true,
		ResourceID: cloudFileID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || req.URL == "" {
		err = ErrUsage("cloud file url is required")
		return nil, err
	}
	if req.Service == "" {
		err = ErrUsage("cloud file service is required")
		return nil, err
	}

	body := generated.UpdateCloudFileJSONRequestBody{
		Url:           req.URL,
		Service:       req.Service,
		Title:         clearable(req.Title, req.ClearTitle),
		Description:   clearable(req.Description, req.ClearDescription),
		Subscriptions: req.Subscriptions,
	}

	resp, err := s.client.parent.gen.UpdateCloudFileWithResponse(ctx, s.client.accountID, cloudFileID, body)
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

	cloudFile := cloudFileFromGenerated(*resp.JSON200)
	return &cloudFile, nil
}

// cloudFileFromGenerated converts a generated CloudFile to our clean type.
func cloudFileFromGenerated(gc generated.CloudFile) CloudFile {
	c := CloudFile{
		ID:               gc.Id,
		Status:           gc.Status,
		VisibleToClients: gc.VisibleToClients,
		CreatedAt:        gc.CreatedAt,
		UpdatedAt:        gc.UpdatedAt,
		Title:            gc.Title,
		InheritsStatus:   gc.InheritsStatus,
		Type:             gc.Type,
		URL:              gc.Url,
		AppURL:           gc.AppUrl,
		BookmarkURL:      deref(gc.BookmarkUrl),
		SubscriptionURL:  deref(gc.SubscriptionUrl),
		CommentsCount:    int(deref(gc.CommentsCount)),
		CommentsURL:      deref(gc.CommentsUrl),
		BoostsCount:      int(deref(gc.BoostsCount)),
		BoostsURL:        deref(gc.BoostsUrl),
		Position:         int(deref(gc.Position)),
		Description:      deref(gc.Description),
		Service: CloudFileService{
			Name:           gc.Service.Name,
			ExampleURL:     gc.Service.ExampleUrl,
			Code:           gc.Service.Code,
			ValidPatterns:  gc.Service.ValidPatterns,
			SupportingText: deref(gc.Service.SupportingText),
		},
	}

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

	c.DescriptionAttachments = richTextAttachmentsFromGenerated(gc.DescriptionAttachments)
	c.Color = gc.Color

	return c
}
