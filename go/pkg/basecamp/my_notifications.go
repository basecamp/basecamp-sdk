package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// Notification represents a single notification item.
type Notification struct {
	ID   int64  `json:"id"`
	Type string `json:"type,omitempty"`
	// IconType is the icon a client shows for the item, finer-grained than
	// Type: "todo_added", "todo_scheduled", "kanban" or "subtask" for to-do,
	// card and step events, otherwise the readable's type in snake case.
	// Open-ended.
	IconType           string `json:"icon_type,omitempty"`
	Title              string `json:"title,omitempty"`
	Section            string `json:"section,omitempty"`
	ContentExcerpt     string `json:"content_excerpt,omitempty"`
	BucketName         string `json:"bucket_name,omitempty"`
	ReadableIdentifier string `json:"readable_identifier,omitempty"`
	ReadableSGID       string `json:"readable_sgid,omitempty"`
	Subscribed         bool   `json:"subscribed,omitempty"`
	Named              bool   `json:"named,omitempty"`
	UnreadCount        int32  `json:"unread_count,omitempty"`
	ImageURL           string `json:"image_url,omitempty"`
	// AvatarURL is the one image that stands for a ping (pings only): its
	// custom image when set, the other person's avatar in a one-on-one, or the
	// first four other people tiled into a circle. Empty on BC4.
	AvatarURL string `json:"avatar_url,omitempty"`
	AppURL    string `json:"app_url,omitempty"`
	// ExternalURL is the web address a link announcement points to, usually
	// outside Basecamp. Empty unless the item is a link announcement.
	ExternalURL string `json:"external_url,omitempty"`
	BookmarkURL string `json:"bookmark_url,omitempty"`
	MemoryURL   string `json:"memory_url,omitempty"`
	// BubbleUpURL is the BC5-added URL for the Bubble Up record covering this
	// notification. Eligibility-gated — only present on items the current user
	// can bubble up.
	BubbleUpURL string `json:"bubble_up_url,omitempty"`
	// BubbleUpAt is the BC5-added scheduled resurfacing time when this item is
	// queued as a scheduled Bubble Up. A pointer so an absent scheduled time
	// omits cleanly on the wire instead of marshaling as the zero time
	// (0001-01-01T00:00:00Z); mirrors the *time.Time convention used for
	// Card.CompletedAt / Todo.CompletedAt.
	BubbleUpAt             *time.Time              `json:"bubble_up_at,omitempty"`
	UnreadURL              string                  `json:"unread_url,omitempty"`
	SubscriptionURL        string                  `json:"subscription_url,omitempty"`
	Creator                *Person                 `json:"creator,omitempty"`
	Participants           []Person                `json:"participants,omitzero"`
	PreviewableAttachments []PreviewableAttachment `json:"previewable_attachments,omitzero"`
	CreatedAt              time.Time               `json:"created_at"`
	UpdatedAt              time.Time               `json:"updated_at"`
	// ReadAt and UnreadAt are the read/unread transition times. Both are
	// optional and mutually exclusive in practice: an unread notification has
	// neither or only UnreadAt, a read one carries ReadAt. Pointers so "never
	// read" stays distinguishable from a real timestamp — a value-typed
	// time.Time would report 0001-01-01T00:00:00Z, and `,omitempty` cannot
	// suppress it because encoding/json never treats a struct as empty.
	ReadAt   *time.Time `json:"read_at,omitempty"`
	UnreadAt *time.Time `json:"unread_at,omitempty"`
}

// PreviewableAttachment represents a preview-renderable attachment surfaced on
// a Notification (e.g. images in a ping): an image, or a video or document
// Basecamp can draw a thumbnail for. A notification carries at most the first 10.
type PreviewableAttachment struct {
	ID *int64 `json:"id,omitempty"`
	// AppURL is always empty.
	//
	// Deprecated: Never sent by Basecamp; read the notification's app_url instead
	// (Notification.AppURL).
	AppURL string `json:"app_url,omitempty"`
	// URL is always empty.
	//
	// Deprecated: Never sent by Basecamp; read download_url for the file, or preview_url for an image of it
	// (DownloadURL, PreviewURL).
	URL         string `json:"url,omitempty"`
	ContentType string `json:"content_type,omitempty"`
	Filename    string `json:"filename,omitempty"`
	// Filesize is always zero.
	//
	// Deprecated: Never sent by Basecamp; read byte_size instead (ByteSize).
	Filesize int64 `json:"filesize,omitempty"`
	// Width and Height are the original's size in pixels, zero when Basecamp
	// doesn't know it.
	Width  int32 `json:"width,omitempty"`
	Height int32 `json:"height,omitempty"`
	// Caption is the caption written under the file, nil when it has none.
	Caption *string `json:"caption"`
	// ByteSize is the size of the file in bytes.
	ByteSize int64 `json:"byte_size,omitempty"`
	// DownloadURL is the original file. It requires authentication: use
	// AccountClient.DownloadURL.
	DownloadURL string `json:"download_url,omitempty"`
	// PreviewURL is a full-size preview image of the file.
	PreviewURL string `json:"preview_url,omitempty"`
	// ThumbnailURL is a thumbnail image of the file, sized for a card.
	ThumbnailURL string `json:"thumbnail_url,omitempty"`
	// Previewable is always true here: a notification lists only previewable
	// attachments.
	Previewable bool `json:"previewable,omitempty"`
	// ProcessingPreview is true while Basecamp is still making the preview, so
	// PreviewURL and ThumbnailURL may not show the file yet.
	ProcessingPreview bool `json:"processing_preview,omitempty"`
	// AttachableSGID is the signed global ID for embedding the file in rich text.
	// SGID is the same value.
	AttachableSGID string `json:"attachable_sgid,omitempty"`
	SGID           string `json:"sgid,omitempty"`
	// StatusURL says, just after an upload, whether the preview is still being
	// made. Basecamp answers it with 403 once the file is in use, as one in a
	// notification is.
	StatusURL string `json:"status_url,omitempty"`
	// Key is Basecamp's storage key for the file.
	Key string `json:"key,omitempty"`
}

// NotificationsResult contains the notifications grouped by status.
type NotificationsResult struct {
	Unreads  []Notification `json:"unreads,omitzero"`
	Reads    []Notification `json:"reads,omitzero"`
	Memories []Notification `json:"memories,omitzero"`
	// BubbleUps is the BC5-added list of Bubble Up notifications. BC3 also
	// populates Memories as an alias for BC4-API consumer compat; new
	// integrations should prefer BubbleUps.
	BubbleUps []Notification `json:"bubble_ups,omitzero"`
	// ScheduledBubbleUps is the BC5-added list of scheduled Bubble Up
	// notifications (resurface time in the future). Omitted from the response
	// entirely when the request sets limit_bubble_ups=true.
	ScheduledBubbleUps []Notification `json:"scheduled_bubble_ups,omitzero"`
	// BubbleUpsCount is the total number of current bubble-ups, independent of
	// the limit_bubble_ups cap on the BubbleUps array.
	BubbleUpsCount int32 `json:"bubble_ups_count"`
	// ScheduledBubbleUpsCount is the total number of scheduled bubble-ups,
	// present even when limit_bubble_ups omits the ScheduledBubbleUps array.
	ScheduledBubbleUpsCount int32 `json:"scheduled_bubble_ups_count"`
}

// BubbleUpsResult contains a page-followed list of bubble-up notifications
// with pagination metadata.
type BubbleUpsResult struct {
	// BubbleUps is the combined list of current bubble-ups (first, ordered by
	// most recently bubbled up) followed by scheduled bubble-ups (ordered by
	// scheduled time).
	BubbleUps []Notification `json:"bubble_ups"`
	// Meta contains pagination metadata (total count, truncation).
	Meta ListMeta `json:"meta"`
}

// MyNotificationsService handles notification operations for the current user.
type MyNotificationsService struct {
	client *AccountClient
}

// NewMyNotificationsService creates a new MyNotificationsService.
func NewMyNotificationsService(client *AccountClient) *MyNotificationsService {
	return &MyNotificationsService{client: client}
}

// MyNotificationsGetOption customizes a MyNotifications Get request.
type MyNotificationsGetOption func(*generated.GetMyNotificationsParams)

// WithLimitBubbleUps caps the bubble_ups array at 2 current bubble-ups and
// omits the scheduled_bubble_ups array from the response (the counts are still
// returned). Use the BubbleUps method to page through all bubble-ups.
func WithLimitBubbleUps() MyNotificationsGetOption {
	return func(p *generated.GetMyNotificationsParams) { p.LimitBubbleUps = ptr(true) }
}

// Get returns notifications for the current user.
// page is optional; pass 0 to use the default (page 1).
//
// This preserves the original two-argument signature; adding a variadic
// parameter here would change the method's type and break method values and
// interface satisfaction for existing callers. Use GetWithOptions to tune the
// request with functional options.
func (s *MyNotificationsService) Get(ctx context.Context, page int32) (result *NotificationsResult, err error) {
	return s.get(ctx, page)
}

// GetWithOptions returns notifications for the current user, tuned by optional
// functional options (e.g. WithLimitBubbleUps). page is optional; pass 0 to use
// the default (page 1).
func (s *MyNotificationsService) GetWithOptions(ctx context.Context, page int32, opts ...MyNotificationsGetOption) (result *NotificationsResult, err error) {
	return s.get(ctx, page, opts...)
}

// get is the shared implementation behind Get and GetWithOptions; both report
// the same "Get" operation identity to hooks.
func (s *MyNotificationsService) get(ctx context.Context, page int32, opts ...MyNotificationsGetOption) (result *NotificationsResult, err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "Get",
		ResourceType: "notification", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	params := &generated.GetMyNotificationsParams{}
	if page > 0 {
		params.Page = &page
	}
	for _, opt := range opts {
		opt(params)
	}

	resp, err := s.client.parent.gen.GetMyNotificationsWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	normalized, normalizeErr := normalizeEmbeddedPeopleJSON(resp.Body)
	if normalizeErr != nil {
		normalized = resp.Body // fallback to raw
	}

	var notifications NotificationsResult
	if err = json.Unmarshal(normalized, &notifications); err != nil {
		return nil, fmt.Errorf("failed to parse notifications: %w", err)
	}

	return &notifications, nil
}

// Unread is one thing that is unread for the current user.
type Unread struct {
	// Section is the part of the notifications menu it belongs to, as
	// Notification.Section.
	Section string `json:"section"`
	// Readable is its signed global id, the same value as
	// Notification.ReadableSGID. Pass it to MarkAsRead or MarkReadableRead.
	Readable string `json:"readable"`
	// Identifier names what is unread, the same value as
	// Notification.ReadableIdentifier.
	Identifier string `json:"identifier"`
}

func unreadFromGenerated(gu generated.Unread) Unread {
	return Unread{Section: gu.Section, Readable: gu.Readable, Identifier: gu.Identifier}
}

// Unreads returns what is unread for the current user, one short entry each:
// enough to badge or clear items an app already shows, where Get carries
// everything a notifications menu shows. All of it is answered at once.
func (s *MyNotificationsService) Unreads(ctx context.Context) (result []Unread, err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "Unreads",
		ResourceType: "notification", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetMyUnreadsWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return convertAll(resp.JSON200, unreadFromGenerated), nil
}

// MarkAsRead marks items as read by their readable SGIDs.
func (s *MyNotificationsService) MarkAsRead(ctx context.Context, readables []string) (err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "MarkAsRead",
		ResourceType: "notification", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if len(readables) == 0 {
		err = ErrUsage("at least one readable SGID is required")
		return err
	}

	body := generated.MarkAsReadJSONRequestBody{
		Readables: readables,
	}

	resp, err := s.client.parent.gen.MarkAsReadWithResponse(ctx, s.client.accountID, body)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// NotificationSettings says whether the current user's notifications are on and
// how they are shown. The notifications themselves are Get.
type NotificationSettings struct {
	// State is whether notifications are on, and if not, why.
	State NotificationSettingsState `json:"state"`
	// HideBadgeCounts is whether unread badges leave out the count.
	HideBadgeCounts bool `json:"hide_badge_counts"`
	// SortPingsFirst is whether Pings sort above other notifications.
	SortPingsFirst bool `json:"sort_pings_first"`
	// RefreshIn is the seconds until RefreshAt, rounded up. Set only with it.
	RefreshIn *int32 `json:"refresh_in,omitempty"`
	// RefreshAt is when the current snooze or off-hours period ends, and so when
	// to read the settings again. Nil when neither is running.
	RefreshAt *time.Time `json:"refresh_at,omitempty"`
}

func notificationSettingsFromGenerated(gs generated.NotificationSettings) NotificationSettings {
	return NotificationSettings{
		State:           gs.State,
		HideBadgeCounts: gs.HideBadgeCounts,
		SortPingsFirst:  gs.SortPingsFirst,
		RefreshIn:       gs.RefreshIn,
		RefreshAt:       gs.RefreshAt,
	}
}

// Settings returns the current user's notification settings.
func (s *MyNotificationsService) Settings(ctx context.Context) (result *NotificationSettings, err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "Settings",
		ResourceType: "notification", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetMyNotificationSettingsWithResponse(ctx, s.client.accountID)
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

	settings := notificationSettingsFromGenerated(*resp.JSON200)
	return &settings, nil
}

// UpdateSettings chooses whether Pings come first among the current user's
// notifications, the only setting Basecamp lets a client change here, and
// returns the settings.
func (s *MyNotificationsService) UpdateSettings(ctx context.Context, sortPingsFirst bool) (result *NotificationSettings, err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "UpdateSettings",
		ResourceType: "notification", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.UpdateMyNotificationSettingsWithResponse(ctx, s.client.accountID, generated.UpdateMyNotificationSettingsJSONRequestBody{
		SortPingsFirst: sortPingsFirst,
	})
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

	settings := notificationSettingsFromGenerated(*resp.JSON200)
	return &settings, nil
}

// Enable turns the current user's notifications on, ending a snooze or an
// off they chose with Disable, and returns the settings. It changes nothing
// else, so the answered State is not always on: NotificationSettingsStateOffBySchedule
// outside the person's scheduled hours, NotificationSettingsStateOffDeFacto when
// their email, push and web notifications are each turned off. Repeating it is
// harmless.
func (s *MyNotificationsService) Enable(ctx context.Context) (result *NotificationSettings, err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "Enable",
		ResourceType: "notification", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.EnableMyNotificationsWithResponse(ctx, s.client.accountID)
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

	settings := notificationSettingsFromGenerated(*resp.JSON200)
	return &settings, nil
}

// Disable turns the current user's notifications off until they turn them
// on again with Enable, and returns the settings, whose State is
// NotificationSettingsStateOffByChoice. A snooze in progress ends with it.
// Repeating it is harmless.
func (s *MyNotificationsService) Disable(ctx context.Context) (result *NotificationSettings, err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "Disable",
		ResourceType: "notification", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.DisableMyNotificationsWithResponse(ctx, s.client.accountID)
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

	settings := notificationSettingsFromGenerated(*resp.JSON200)
	return &settings, nil
}

// Snooze turns the current user's notifications off for the given number of
// seconds, replacing an earlier snooze or a choice to turn them off, and returns
// the settings, whose State is NotificationSettingsStateSnoozed and whose
// RefreshAt is when the snooze ends. Zero or a negative number ends a snooze or
// an off by choice instead, as Enable does. Repeating it restarts the snooze, so it ends that
// much later.
func (s *MyNotificationsService) Snooze(ctx context.Context, seconds int32) (result *NotificationSettings, err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "Snooze",
		ResourceType: "notification", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.SnoozeMyNotificationsWithResponse(ctx, s.client.accountID, generated.SnoozeMyNotificationsJSONRequestBody{Duration: seconds})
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

	settings := notificationSettingsFromGenerated(*resp.JSON200)
	return &settings, nil
}

// BubbleUps returns the current user's current and scheduled bubble-ups.
// Current bubble-ups come first (ordered by most recently bubbled up), then
// scheduled bubble-ups (ordered by scheduled time). The list is paginated at
// 50 per page; by default this follows the Link header across all pages.
// Pass a positive page to disable auto-pagination and return only that page.
func (s *MyNotificationsService) BubbleUps(ctx context.Context, page int32) (result *BubbleUpsResult, err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "BubbleUps",
		ResourceType: "bubble_up", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request BubbleUpsPage sends.
	resp, err := s.bubbleUpsFirst(ctx, page)
	if err != nil {
		return nil, err
	}

	items, err := decodeBubbleUpPage(resp.Body)
	if err != nil {
		return nil, err
	}

	totalCount := parseTotalCount(resp.HTTPResponse)

	// A positive page disables auto-pagination (single page only). The caller
	// still needs to know the returned page is a partial view, so report
	// Truncated when the response carries a rel="next" Link (more pages exist)
	// even though we deliberately do not follow it here.
	if page > 0 {
		return &BubbleUpsResult{BubbleUps: items, Meta: ListMeta{TotalCount: totalCount, Truncated: hasNextPage(resp.HTTPResponse)}}, nil
	}

	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(items), 0)
	if err != nil {
		return nil, err
	}
	for _, raw := range rawMore {
		n, decErr := decodeNotificationItem(raw)
		if decErr != nil {
			return nil, decErr
		}
		items = append(items, n)
	}

	return &BubbleUpsResult{BubbleUps: items, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// BubbleUpsPage returns one page of what BubbleUps walks: exactly one request,
// that page's items, and a continuation for the page after it (SPEC §8
// "Single-Page Reads").
//
// An empty continuation reads the first page: BubbleUps's first request, with
// this call's filters, where a positive page starts at that page (0 or negative
// pins none). A non-empty continuation (a previous Page.Next) wins: it is sent
// verbatim with its own query, and this call's filters and page are ignored. No
// item cap (Limit or a per-operation default) applies. A continuation that is
// not an absolute URL on the client's base-URL origin, or whose path is not the
// one this call's arguments build, fails with a usage error before any request.
func (s *MyNotificationsService) BubbleUpsPage(ctx context.Context, page int32, continuation string) (result *Page[Notification], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyNotifications", Operation: "BubbleUps",
		ResourceType: "bubble_up", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Notification, error) {
		resp, err := s.bubbleUpsFirst(ctx, page)
		if err != nil {
			return nil, nil, err
		}
		items, err := decodeBubbleUpPage(resp.Body)
		return resp.HTTPResponse, items, err
	}, decodeBubbleUpPage)
}

// bubbleUpsFirst sends the first request BubbleUps and BubbleUpsPage share and
// checks its status.
func (s *MyNotificationsService) bubbleUpsFirst(ctx context.Context, page int32) (*generated.GetBubbleUpsResponse, error) {
	var params *generated.GetBubbleUpsParams
	if page > 0 {
		params = &generated.GetBubbleUpsParams{Page: &page}
	}

	resp, err := s.client.parent.gen.GetBubbleUpsWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// decodeBubbleUpPage decodes a bubble-ups page (a bare JSON array of
// notifications) into clean Notification values, applying the embedded-people
// id normalization the Notification shape relies on.
func decodeBubbleUpPage(body []byte) ([]Notification, error) {
	normalized, normErr := normalizeEmbeddedPeopleJSON(body)
	if normErr != nil {
		normalized = body // fallback to raw
	}
	var items []Notification
	if err := json.Unmarshal(normalized, &items); err != nil {
		return nil, fmt.Errorf("failed to parse bubble-ups: %w", err)
	}
	return items, nil
}

// decodeNotificationItem decodes a single notification item (a raw JSON object
// from a followed pagination page) into a clean Notification, applying the same
// embedded-people id normalization as the first page.
func decodeNotificationItem(raw json.RawMessage) (Notification, error) {
	normalized, normErr := normalizeEmbeddedPeopleJSON(raw)
	if normErr != nil {
		normalized = raw // fallback to raw
	}
	var n Notification
	if err := json.Unmarshal(normalized, &n); err != nil {
		return Notification{}, fmt.Errorf("failed to parse bubble-up notification: %w", err)
	}
	return n, nil
}

// MarkReadableUnread marks one readable unread for the current user by its readable_sgid,
// the id a notification's unread_url carries. Use MarkReadableUnreadByLink to act
// on an unread_url directly.
func (s *MyNotificationsService) MarkReadableUnread(ctx context.Context, readableSGID string) (err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "MarkReadableUnread",
		ResourceType: "notification", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if readableSGID == "" {
		err = ErrUsage("readable sgid is required")
		return err
	}

	resp, err := s.client.parent.gen.MarkReadableUnreadWithResponse(ctx, s.client.accountID, readableSGID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// MarkReadableRead marks one readable read for the current user by its readable_sgid.
// Use MarkReadableReadByLink to act on an unread_url directly.
func (s *MyNotificationsService) MarkReadableRead(ctx context.Context, readableSGID string) (err error) {
	op := OperationInfo{
		Service: "MyNotifications", Operation: "MarkReadableRead",
		ResourceType: "notification", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if readableSGID == "" {
		err = ErrUsage("readable sgid is required")
		return err
	}

	resp, err := s.client.parent.gen.MarkReadableReadWithResponse(ctx, s.client.accountID, readableSGID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}
