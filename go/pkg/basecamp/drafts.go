package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// Draft is an unpublished message, document, upload, or client
// approval/correspondence — a flat, purpose-built envelope, not the shared
// recording projection.
type Draft struct {
	ID     int64  `json:"id"`
	AppURL string `json:"app_url"`
	Title  string `json:"title"`
	// Type is the short recordable name: message, document, upload,
	// client_approval, or client_correspondence.
	Type   string      `json:"type"`
	Bucket DraftBucket `json:"bucket"`
	// Parent is the recording the draft is filed under; nil for drafts filed
	// directly under their bucket (the key is always present on the wire).
	Parent  *DraftParent `json:"parent"`
	Excerpt string       `json:"excerpt"`
	// CreatedAt/UpdatedAt are RFC3339 timestamps.
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
	// ScheduledPostingAt is nil unless the draft is scheduled to publish later.
	ScheduledPostingAt *time.Time `json:"scheduled_posting_at"`
}

// DraftBucket is the project a draft lives in.
type DraftBucket struct {
	ID     int64  `json:"id"`
	Name   string `json:"name"`
	AppURL string `json:"app_url"`
}

// DraftParent is the parent recording a draft is filed under.
type DraftParent struct {
	ID     int64  `json:"id"`
	Title  string `json:"title"`
	AppURL string `json:"app_url"`
}

// DraftListResult contains a page (or all pages) of drafts plus metadata.
type DraftListResult struct {
	Drafts []Draft  `json:"drafts"`
	Meta   ListMeta `json:"meta"`
}

// DraftsService lists the current user's unpublished drafts.
type DraftsService struct {
	client *AccountClient
}

// NewDraftsService creates a new DraftsService.
func NewDraftsService(client *AccountClient) *DraftsService {
	return &DraftsService{client: client}
}

// List returns the current user's drafts across active projects, most recently
// updated first (capped at 250 server-side, like /my/assignments). Pass a
// positive page to return only that page; page 0 follows the Link header.
func (s *DraftsService) List(ctx context.Context, page int32) (result *DraftListResult, err error) {
	op := OperationInfo{
		Service: "Drafts", Operation: "List",
		ResourceType: "draft", IsMutation: false,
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
	resp, err := s.listFirst(ctx, page)
	if err != nil {
		return nil, err
	}

	drafts := []Draft{}
	if resp.JSON200 != nil {
		for _, gd := range *resp.JSON200 {
			drafts = append(drafts, draftFromGenerated(gd))
		}
	}
	totalCount := parseTotalCount(resp.HTTPResponse)
	if page > 0 {
		return &DraftListResult{Drafts: drafts, Meta: ListMeta{TotalCount: totalCount, Truncated: hasNextPage(resp.HTTPResponse)}}, nil
	}

	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(drafts), 0)
	if err != nil {
		return nil, err
	}
	for _, raw := range rawMore {
		var gd generated.Draft
		if err := json.Unmarshal(raw, &gd); err != nil {
			return nil, fmt.Errorf("failed to parse draft: %w", err)
		}
		drafts = append(drafts, draftFromGenerated(gd))
	}
	return &DraftListResult{Drafts: drafts, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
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
func (s *DraftsService) ListPage(ctx context.Context, page int32, continuation string) (result *Page[Draft], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Drafts", Operation: "List",
		ResourceType: "draft", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Draft, error) {
		resp, err := s.listFirst(ctx, page)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, draftFromGenerated), nil
	}, decodeList(draftFromGenerated))
}

// listFirst sends the first request List and ListPage share and
// checks its status.
func (s *DraftsService) listFirst(ctx context.Context, page int32) (*generated.ListMyDraftsResponse, error) {
	var params *generated.ListMyDraftsParams
	if page > 0 {
		params = &generated.ListMyDraftsParams{Page: &page}
	}
	resp, err := s.client.parent.gen.ListMyDraftsWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

func draftFromGenerated(gd generated.Draft) Draft {
	d := Draft{
		ID:                 gd.Id,
		AppURL:             gd.AppUrl,
		Title:              gd.Title,
		Type:               gd.Type,
		Bucket:             DraftBucket{ID: gd.Bucket.Id, Name: gd.Bucket.Name, AppURL: gd.Bucket.AppUrl},
		Excerpt:            gd.Excerpt,
		CreatedAt:          gd.CreatedAt,
		UpdatedAt:          gd.UpdatedAt,
		ScheduledPostingAt: gd.ScheduledPostingAt,
	}
	if p := gd.Parent; p != nil {
		d.Parent = &DraftParent{ID: p.Id, Title: p.Title, AppURL: p.AppUrl}
	}
	return d
}
