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
// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth
// clients are refused (404 or 401). Unstable: may change or disappear without a
// major version.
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
// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth
// clients are refused (404 or 401). Unstable: may change or disappear without a
// major version.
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
// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth
// clients are refused (404 or 401). Unstable: may change or disappear without a
// major version.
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

// TimeZoneSuggestion is a time zone to offer the caller in place of the one
// Basecamp has.
type TimeZoneSuggestion struct {
	// TimeZoneName is the zone to offer, as a preferences update takes it.
	TimeZoneName string `json:"time_zone_name"`
	// TimeZoneLabel is the offered zone, to show.
	TimeZoneLabel string `json:"time_zone_label"`
	// CurrentTimeZoneLabel is the zone Basecamp uses now, to show.
	CurrentTimeZoneLabel string `json:"current_time_zone_label"`
	// PartsOn is the day the two clocks part, on the device's calendar
	// (YYYY-MM-DD), and Difference how many seconds apart they will then be.
	// Both are unset when the clocks differ already.
	PartsOn    string `json:"parts_on,omitempty"`
	Difference int32  `json:"difference,omitempty"`
}

// TimeZoneSuggestion returns the time zone Basecamp would suggest for a device
// in deviceTimeZoneName, an IANA name such as "Asia/Tokyo". It returns nil, and
// no error, when there is none to suggest.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth
// clients are refused (404 or 401). Unstable: may change or disappear without a
// major version.
func (s *InternalService) TimeZoneSuggestion(ctx context.Context, deviceTimeZoneName string) (result *TimeZoneSuggestion, err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "TimeZoneSuggestion",
		ResourceType: "time_zone_suggestion", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	params := &generated.GetTimeZoneSuggestionParams{DeviceTimeZoneName: deviceTimeZoneName}
	resp, err := s.client.parent.gen.GetTimeZoneSuggestionWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if len(resp.Body) == 0 {
		return nil, nil
	}

	var gs generated.TimeZoneSuggestion
	if err = json.Unmarshal(resp.Body, &gs); err != nil {
		return nil, fmt.Errorf("failed to parse time zone suggestion: %w", err)
	}
	return &TimeZoneSuggestion{
		TimeZoneName:         gs.TimeZoneName,
		TimeZoneLabel:        gs.TimeZoneLabel,
		CurrentTimeZoneLabel: gs.CurrentTimeZoneLabel,
		PartsOn:              dateString(gs.PartsOn),
		Difference:           deref(gs.Difference),
	}, nil
}

// Device is a device registered for push notifications on the current user
// in one account.
type Device struct {
	ID int64 `json:"id"`
	// UserID is bc3's id for the user the device belongs to. Not a person id:
	// no other operation takes or answers it.
	UserID int64  `json:"user_id"`
	Name   string `json:"name"`
	// Token is the push token for Platform's service.
	Token string `json:"token"`
	// Platform is which push service Token belongs to; empty on a row
	// registered before bc3 required it.
	Platform DevicePlatform `json:"platform,omitempty"`
	// UUID is the install's stable identifier, the key CreateDevice upserts
	// on; empty on a row registered before bc3 keyed devices on it.
	UUID      string    `json:"uuid,omitempty"`
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
}

func deviceFromGenerated(g generated.Device) Device {
	d := Device{
		ID: g.Id, UserID: g.UserId, Name: g.Name, Token: g.Token,
		UUID: deref(g.Uuid), CreatedAt: g.CreatedAt, UpdatedAt: g.UpdatedAt,
	}
	if g.Platform != nil {
		d.Platform = *g.Platform
	}
	return d
}

// CreateDeviceRequest registers a device. Every member is required.
type CreateDeviceRequest struct {
	// Name is the device's name as the person would recognize it.
	Name string `json:"name"`
	// Token is the push token APNs or FCM issued for this install.
	Token string `json:"token"`
	// Platform is which push service Token belongs to.
	Platform DevicePlatform `json:"platform"`
	// UUID is a stable identifier the app keeps for this install; the key
	// the registration upserts on.
	UUID string `json:"uuid"`
}

// UpdateDeviceRequest changes a registered device. Only the members set are
// sent, and at least one must be: bc3 answers 400 to a body with none.
type UpdateDeviceRequest struct {
	Name     *string         `json:"name,omitempty"`
	Token    *string         `json:"token,omitempty"`
	Platform *DevicePlatform `json:"platform,omitempty"`
	UUID     *string         `json:"uuid,omitempty"`
}

// CreateDevice registers this device for push notifications on the caller in
// this account, or refreshes its registration: an upsert on the caller and
// UUID, so a UUID already registered answers that device with Name, Token and
// Platform updated, and a new one makes a new device.
//
// bc3 answers 401, not 404, to a client it does not trust, and to a Basecamp
// token whose grant has ended. A personal access token passes this gate.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth
// clients are refused (404 or 401). Unstable: may change or disappear without a
// major version.
func (s *InternalService) CreateDevice(ctx context.Context, req *CreateDeviceRequest) (result *Device, err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "CreateDevice",
		ResourceType: "device", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || req.Name == "" || req.Token == "" || req.Platform == "" || req.UUID == "" {
		err = ErrUsage("create device requires a name, token, platform and uuid")
		return nil, err
	}
	body := generated.CreateDeviceJSONRequestBody{
		Name: req.Name, Token: req.Token, Platform: req.Platform, Uuid: req.UUID,
	}
	resp, err := s.client.parent.gen.CreateDeviceWithResponse(ctx, s.client.accountID, body)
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
	device := deviceFromGenerated(*resp.JSON200)
	return &device, nil
}

// GetDevice returns one of the caller's registered devices. A device that is
// not the caller's is a 404.
//
// bc3 answers 401, not 404, to a client it does not trust. A personal access
// token passes this gate.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth
// clients are refused (404 or 401). Unstable: may change or disappear without a
// major version.
func (s *InternalService) GetDevice(ctx context.Context, deviceID int64) (result *Device, err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "GetDevice",
		ResourceType: "device", IsMutation: false,
		ResourceID: deviceID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetDeviceWithResponse(ctx, s.client.accountID, deviceID)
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
	device := deviceFromGenerated(*resp.JSON200)
	return &device, nil
}

// UpdateDevice changes one of the caller's registered devices: only the
// members set change. bc3 answers 204 with no body; read the device back with
// GetDevice.
//
// bc3 answers 401, not 404, to a client it does not trust. A personal access
// token passes this gate.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth
// clients are refused (404 or 401). Unstable: may change or disappear without a
// major version.
func (s *InternalService) UpdateDevice(ctx context.Context, deviceID int64, req *UpdateDeviceRequest) (err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "UpdateDevice",
		ResourceType: "device", IsMutation: true,
		ResourceID: deviceID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || (req.Name == nil && req.Token == nil && req.Platform == nil && req.UUID == nil) {
		err = ErrUsage("update device requires at least one of name, token, platform or uuid")
		return err
	}
	body := generated.UpdateDeviceJSONRequestBody{
		Name: req.Name, Token: req.Token, Platform: req.Platform, Uuid: req.UUID,
	}
	resp, err := s.client.parent.gen.UpdateDeviceWithResponse(ctx, s.client.accountID, deviceID, body)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// DeleteDevice unregisters one of the caller's devices, so it gets no more
// push notifications from this account.
//
// bc3 answers 401, not 404, to a client it does not trust. A personal access
// token passes this gate.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth
// clients are refused (404 or 401). Unstable: may change or disappear without a
// major version.
func (s *InternalService) DeleteDevice(ctx context.Context, deviceID int64) (err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "DeleteDevice",
		ResourceType: "device", IsMutation: true,
		ResourceID: deviceID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.DeleteDeviceWithResponse(ctx, s.client.accountID, deviceID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// CreateReply replies to a recording from its push notification, as Basecamp's
// own apps do when a person answers a notification without opening it. A
// message gets a new comment, a comment gets a new comment on the recording it
// comments on, and a Campfire or Ping line gets a new plain line in the same
// chat. Any other recording gets nothing, with the same answer: bc3 answers 204
// either way and returns nothing it made. Each call makes something new, so it
// is not idempotent.
//
// bc3 answers 404 for a recording in another account, in a project the caller
// cannot see, or deleted; 403 for a line in an archived Ping; and 401, not
// 404, to a client it does not trust. A personal access token passes that gate.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth
// clients are refused (404 or 401). Unstable: may change or disappear without a
// major version.
func (s *InternalService) CreateReply(ctx context.Context, recordingID int64, content string) (err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "CreateReply",
		ResourceType: "reply", IsMutation: true,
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

	if content == "" {
		err = ErrUsage("reply content is required")
		return err
	}
	resp, err := s.client.parent.gen.CreateReplyWithResponse(ctx, s.client.accountID, recordingID, generated.CreateReplyJSONRequestBody{
		Content: content,
	})
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}
