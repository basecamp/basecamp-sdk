package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// NavigationPings is what Basecamp's navigation shows for Pings: every unread
// Ping and, up to the limit asked for, the most recently active ones.
type NavigationPings struct {
	// Unreads are every unread Ping.
	Unreads []NavigationPingUnread `json:"unreads"`
	// Recents are the most recently active Pings, up to the limit; nil when
	// the response has none.
	Recents []NavigationPingRecent `json:"recents,omitempty"`
}

// NavigationPingUnread is an unread Ping as the navigation renders it: the
// Ping (see Ping) plus its unread count, the times it was read and went
// unread, and an excerpt of its latest line.
type NavigationPingUnread struct {
	ID           int64     `json:"id"`
	CreatedAt    time.Time `json:"created_at"`
	UpdatedAt    time.Time `json:"updated_at"`
	Title        string    `json:"title"`
	Named        bool      `json:"named"`
	ImageURL     string    `json:"image_url,omitempty"`
	AvatarURL    string    `json:"avatar_url"`
	URL          string    `json:"url"`
	AppURL       string    `json:"app_url"`
	BookmarkURL  string    `json:"bookmark_url"`
	RoomURL      string    `json:"room_url"`
	EditTitleURL string    `json:"edit_title_url,omitempty"`
	Links        PingLinks `json:"links"`
	People       []Person  `json:"people"`
	// UnreadCount is the number of unread lines in the Ping.
	UnreadCount int32      `json:"unread_count,omitempty"`
	UnreadAt    *time.Time `json:"unread_at,omitempty"`
	ReadAt      *time.Time `json:"read_at,omitempty"`
	// UnreadURL marks the Ping read (or unread) for the caller.
	UnreadURL string `json:"unread_url,omitempty"`
	// TextExcerpt is a plain-text excerpt of the latest line.
	TextExcerpt       string  `json:"text_excerpt,omitempty"`
	TextExcerptAuthor *Person `json:"text_excerpt_author,omitempty"`
}

// NavigationPingRecent is a recently active Ping as the navigation renders it:
// the Ping (see Ping), its unread URL and an excerpt of its latest line.
type NavigationPingRecent struct {
	ID           int64     `json:"id"`
	CreatedAt    time.Time `json:"created_at"`
	UpdatedAt    time.Time `json:"updated_at"`
	Title        string    `json:"title"`
	Named        bool      `json:"named"`
	ImageURL     string    `json:"image_url,omitempty"`
	AvatarURL    string    `json:"avatar_url"`
	URL          string    `json:"url"`
	AppURL       string    `json:"app_url"`
	BookmarkURL  string    `json:"bookmark_url"`
	RoomURL      string    `json:"room_url"`
	EditTitleURL string    `json:"edit_title_url,omitempty"`
	Links        PingLinks `json:"links"`
	People       []Person  `json:"people"`
	// UnreadURL marks the Ping's transcript read (or unread) for the caller.
	UnreadURL string `json:"unread_url,omitempty"`
	// TextExcerpt is a plain-text excerpt of the latest line.
	TextExcerpt       string  `json:"text_excerpt,omitempty"`
	TextExcerptAuthor *Person `json:"text_excerpt_author,omitempty"`
}

func navigationPingUnreadFromGenerated(g generated.NavigationPingUnread) NavigationPingUnread {
	return NavigationPingUnread{
		ID: g.Id, CreatedAt: g.CreatedAt, UpdatedAt: g.UpdatedAt, Title: g.Title, Named: g.Named,
		ImageURL: deref(g.ImageUrl), AvatarURL: g.AvatarUrl, URL: g.Url, AppURL: g.AppUrl,
		BookmarkURL: g.BookmarkUrl, RoomURL: g.RoomUrl, EditTitleURL: deref(g.EditTitleUrl),
		Links:       PingLinks{Lines: g.Links.Lines, Files: g.Links.Files},
		People:      convertAll(&g.People, personFromGenerated),
		UnreadCount: deref(g.UnreadCount), UnreadAt: g.UnreadAt, ReadAt: g.ReadAt,
		UnreadURL: deref(g.UnreadUrl), TextExcerpt: deref(g.TextExcerpt),
		TextExcerptAuthor: optionalPerson(g.TextExcerptAuthor),
	}
}

func navigationPingRecentFromGenerated(g generated.NavigationPingRecent) NavigationPingRecent {
	return NavigationPingRecent{
		ID: g.Id, CreatedAt: g.CreatedAt, UpdatedAt: g.UpdatedAt, Title: g.Title, Named: g.Named,
		ImageURL: deref(g.ImageUrl), AvatarURL: g.AvatarUrl, URL: g.Url, AppURL: g.AppUrl,
		BookmarkURL: g.BookmarkUrl, RoomURL: g.RoomUrl, EditTitleURL: deref(g.EditTitleUrl),
		Links:     PingLinks{Lines: g.Links.Lines, Files: g.Links.Files},
		People:    convertAll(&g.People, personFromGenerated),
		UnreadURL: deref(g.UnreadUrl), TextExcerpt: deref(g.TextExcerpt),
		TextExcerptAuthor: optionalPerson(g.TextExcerptAuthor),
	}
}

// optionalPerson converts an optional generated person, nil staying nil.
func optionalPerson(g *generated.Person) *Person {
	if g == nil {
		return nil
	}
	p := personFromGenerated(*g)
	return &p
}

// NavigationPingsOptions narrows InternalService.NavigationPings.
type NavigationPingsOptions struct {
	// Limit is how many recent Pings to return, 1 to 100. Zero leaves it to
	// BC3, which uses 10.
	Limit int32
}

// InternalService handles operations only first-party clients (Basecamp's own
// apps and CLI) may call.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); personal
// access tokens and other OAuth clients are refused (404). Unstable: may
// change or disappear without a major version.
type InternalService struct {
	client *AccountClient
}

// NewInternalService creates a new InternalService.
func NewInternalService(client *AccountClient) *InternalService {
	return &InternalService{client: client}
}

// NavigationPings returns the caller's unread Pings and their most recently
// active ones, as the navigation menu shows them. A caller who cannot ping
// gets 403.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); personal
// access tokens and other OAuth clients are refused (404). Unstable: may
// change or disappear without a major version.
func (s *InternalService) NavigationPings(ctx context.Context, opts *NavigationPingsOptions) (result *NavigationPings, err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "NavigationPings",
		ResourceType: "ping", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	var params *generated.GetNavigationPingsParams
	if opts != nil && opts.Limit != 0 {
		if opts.Limit < 1 || opts.Limit > 100 {
			err = ErrUsage("limit must be between 1 and 100")
			return nil, err
		}
		limit := opts.Limit
		params = &generated.GetNavigationPingsParams{Limit: &limit}
	}
	resp, err := s.client.parent.gen.GetNavigationPingsWithResponse(ctx, s.client.accountID, params)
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
	result = &NavigationPings{Unreads: convertAll(&resp.JSON200.Unreads, navigationPingUnreadFromGenerated)}
	if resp.JSON200.Recents != nil {
		result.Recents = convertAll(&resp.JSON200.Recents, navigationPingRecentFromGenerated)
	}
	return result, nil
}

// NavigationAssignments returns the caller's assignments as the navigation
// menu shows them: the prioritized ones in Up Next order, then up to ten
// others, due recently or soon and then undated.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); personal
// access tokens and other OAuth clients are refused (404). Unstable: may
// change or disappear without a major version.
func (s *InternalService) NavigationAssignments(ctx context.Context) (result *MyAssignmentsResult, err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "NavigationAssignments",
		ResourceType: "my_assignment", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetNavigationAssignmentsWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	var assignments MyAssignmentsResult
	if err = json.Unmarshal(resp.Body, &assignments); err != nil {
		return nil, fmt.Errorf("failed to parse navigation assignments: %w", err)
	}
	return &assignments, nil
}
