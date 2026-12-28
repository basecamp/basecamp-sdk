package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

type Embed struct {
	URL         string      `json:"url"`
	Status      EmbedStatus `json:"status"`
	SGID        string      `json:"sgid"`
	Type        string      `json:"type,omitempty"`
	ContentType string      `json:"content_type,omitempty"`
	ImageURL    string      `json:"image_url,omitempty"`
	Content     string      `json:"content,omitempty"`
}

type EmbedsService struct {
	client *AccountClient
}

func NewEmbedsService(client *AccountClient) *EmbedsService {
	return &EmbedsService{client: client}
}

func (s *EmbedsService) Create(ctx context.Context, url string) (result *Embed, err error) {
	op := OperationInfo{
		Service: "Embeds", Operation: "CreateEmbed",
		ResourceType: "embed", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if url == "" {
		err = ErrUsage("embed url is required")
		return nil, err
	}

	resp, err := s.client.parent.gen.CreateEmbedWithResponse(ctx, s.client.accountID, generated.CreateEmbedJSONRequestBody{Url: url})
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return embedFromBody(resp.Body)
}

func (s *EmbedsService) Get(ctx context.Context, sgid string) (result *Embed, err error) {
	op := OperationInfo{
		Service: "Embeds", Operation: "GetEmbed",
		ResourceType: "embed", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if sgid == "" {
		err = ErrUsage("embed sgid is required")
		return nil, err
	}

	resp, err := s.client.parent.gen.GetEmbedWithResponse(ctx, s.client.accountID, sgid)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return embedFromBody(resp.Body)
}

func embedFromBody(body []byte) (*Embed, error) {
	var ge generated.Embed
	if err := json.Unmarshal(body, &ge); err != nil {
		return nil, fmt.Errorf("failed to parse embed: %w", err)
	}
	return &Embed{
		URL:         ge.Url,
		Status:      ge.Status,
		SGID:        ge.Sgid,
		Type:        deref(ge.Type),
		ContentType: deref(ge.ContentType),
		ImageURL:    deref(ge.ImageUrl),
		Content:     deref(ge.Content),
	}, nil
}

// LinkPreview is what a web page says about itself.
type LinkPreview struct {
	Title string `json:"title"`
	// URL is the page's own address for itself, or the one asked for when it
	// gives no valid one.
	URL         string `json:"url"`
	Description string `json:"description"`
	// Image is the address of the page's picture; empty when it names none.
	Image string `json:"image,omitempty"`
}

// CreateLinkPreview returns what the page at url says about itself, to show a
// pasted link as a card. It returns nil, and no error, when the page has no
// preview. Past 50 previews in an hour the answer is a rate-limit error, which
// is not retried.
func (s *EmbedsService) CreateLinkPreview(ctx context.Context, url string) (result *LinkPreview, err error) {
	op := OperationInfo{
		Service: "Embeds", Operation: "CreateLinkPreview",
		ResourceType: "link_preview", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if url == "" {
		err = ErrUsage("link preview url is required")
		return nil, err
	}

	resp, err := s.client.parent.gen.CreateLinkPreviewWithResponse(ctx, s.client.accountID, generated.CreateLinkPreviewJSONRequestBody{Url: url})
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if len(resp.Body) == 0 {
		return nil, nil
	}

	var gp generated.LinkPreview
	if err = json.Unmarshal(resp.Body, &gp); err != nil {
		return nil, fmt.Errorf("failed to parse link preview: %w", err)
	}
	return &LinkPreview{Title: gp.Title, URL: gp.Url, Description: gp.Description, Image: deref(gp.Image)}, nil
}
