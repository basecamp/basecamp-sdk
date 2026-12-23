package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func testMyNotificationsServer(t *testing.T, handler http.HandlerFunc) *MyNotificationsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.MyNotifications()
}

func TestMyNotificationsService_Get(t *testing.T) {
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" {
			t.Errorf("expected GET, got %s", r.Method)
		}
		if r.URL.Path != "/99999/my/readings.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write([]byte(`{"unreads":[{"id":1,"title":"New comment","created_at":"2026-07-21T00:00:00Z","updated_at":"2026-07-21T00:00:00Z"}],"reads":[],"memories":[],"bubble_ups_count":0,"scheduled_bubble_ups_count":0}`))
	})

	result, err := svc.Get(context.Background(), 0)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Unreads) != 1 {
		t.Errorf("expected 1 unread, got %d", len(result.Unreads))
	}
	if result.Unreads[0].Title != "New comment" {
		t.Errorf("expected 'New comment', got %q", result.Unreads[0].Title)
	}
}

func TestMyNotificationsService_Get_WithPage(t *testing.T) {
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Query().Get("page") != "2" {
			t.Errorf("expected page=2, got %q", r.URL.Query().Get("page"))
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write([]byte(`{"unreads":[],"reads":[],"memories":[],"bubble_ups_count":0,"scheduled_bubble_ups_count":0}`))
	})

	_, err := svc.Get(context.Background(), 2)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
}

// TestMyNotificationsService_Get_LimitBubbleUps verifies that
// WithLimitBubbleUps sends limit_bubble_ups=true and that a response which omits
// the scheduled_bubble_ups key (per the documented cap) still decodes, with the
// counts preserved.
func TestMyNotificationsService_Get_LimitBubbleUps(t *testing.T) {
	var capturedQuery string
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		capturedQuery = r.URL.RawQuery
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		// scheduled_bubble_ups key intentionally omitted; counts still present.
		w.Write([]byte(`{
			"unreads": [], "reads": [], "memories": [],
			"bubble_ups": [{"id": 10, "title": "Bubbled", "created_at": "2026-07-21T00:00:00Z", "updated_at": "2026-07-21T00:00:00Z"}, {"id": 11, "title": "Bubbled 2", "created_at": "2026-07-21T00:00:00Z", "updated_at": "2026-07-21T00:00:00Z"}],
			"bubble_ups_count": 5,
			"scheduled_bubble_ups_count": 3
		}`))
	})

	result, err := svc.GetWithOptions(context.Background(), 0, WithLimitBubbleUps())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if capturedQuery != "limit_bubble_ups=true" {
		t.Errorf("expected query limit_bubble_ups=true, got %q", capturedQuery)
	}
	if len(result.BubbleUps) != 2 {
		t.Errorf("expected 2 bubble_ups, got %d", len(result.BubbleUps))
	}
	if result.ScheduledBubbleUps != nil {
		t.Errorf("expected scheduled_bubble_ups omitted (nil), got %v", result.ScheduledBubbleUps)
	}
	if result.BubbleUpsCount != 5 {
		t.Errorf("expected bubble_ups_count 5, got %d", result.BubbleUpsCount)
	}
	if result.ScheduledBubbleUpsCount != 3 {
		t.Errorf("expected scheduled_bubble_ups_count 3, got %d", result.ScheduledBubbleUpsCount)
	}
}

// TestMyNotificationsService_BubbleUps_MultiPage exercises the dedicated
// bubble-ups endpoint across multiple pages, verifying Link-header following and
// generated pagination metadata (X-Total-Count), not just a single-page decode.
// Current bubble-ups appear first, scheduled bubble-ups follow.
func TestMyNotificationsService_BubbleUps_MultiPage(t *testing.T) {
	var serverURL string
	var page1Hits, page2Hits int
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/99999/my/readings/bubble_ups.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("X-Total-Count", "3")
		if r.URL.Query().Get("page") == "2" {
			page2Hits++
			w.WriteHeader(200)
			// scheduled bubble-up, ordered after the current ones
			w.Write([]byte(`[{"id":30,"title":"Scheduled","bubble_up_at":"2026-08-01T00:00:00Z","created_at":"2026-07-21T00:00:00Z","updated_at":"2026-07-21T00:00:00Z"}]`))
			return
		}
		page1Hits++
		// page 1: two current bubble-ups, with a Link header to page 2
		w.Header().Set("Link", fmt.Sprintf(`<%s/99999/my/readings/bubble_ups.json?page=2>; rel="next"`, serverURL))
		w.WriteHeader(200)
		w.Write([]byte(`[{"id":10,"title":"Current A","created_at":"2026-07-21T00:00:00Z","updated_at":"2026-07-21T00:00:00Z"},{"id":11,"title":"Current B","created_at":"2026-07-21T00:00:00Z","updated_at":"2026-07-21T00:00:00Z"}]`))
	}))
	t.Cleanup(server.Close)
	serverURL = server.URL

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	svc := client.ForAccount("99999").MyNotifications()

	result, err := svc.BubbleUps(context.Background(), 0)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if page1Hits != 1 || page2Hits != 1 {
		t.Fatalf("expected one hit per page, got page1=%d page2=%d", page1Hits, page2Hits)
	}
	if len(result.BubbleUps) != 3 {
		t.Fatalf("expected 3 bubble_ups across pages, got %d", len(result.BubbleUps))
	}
	// Ordering: current bubble-ups first, then scheduled.
	if result.BubbleUps[0].ID != 10 || result.BubbleUps[1].ID != 11 || result.BubbleUps[2].ID != 30 {
		t.Errorf("unexpected ordering: %d, %d, %d", result.BubbleUps[0].ID, result.BubbleUps[1].ID, result.BubbleUps[2].ID)
	}
	if result.BubbleUps[2].BubbleUpAt == nil {
		t.Errorf("expected scheduled item to carry bubble_up_at")
	}
	if result.Meta.TotalCount != 3 {
		t.Errorf("expected TotalCount 3, got %d", result.Meta.TotalCount)
	}
}

// TestMyNotificationsService_BubbleUps_SinglePage verifies that a positive page
// disables auto-pagination and returns only that page (no Link-following).
func TestMyNotificationsService_BubbleUps_SinglePage(t *testing.T) {
	var hits int
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		hits++
		if r.URL.Query().Get("page") != "2" {
			t.Errorf("expected page=2, got %q", r.URL.Query().Get("page"))
		}
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("X-Total-Count", "3")
		// A Link header is present but must NOT be followed for an explicit page.
		w.Header().Set("Link", `</99999/my/readings/bubble_ups.json?page=3>; rel="next"`)
		w.WriteHeader(200)
		w.Write([]byte(`[{"id":30,"title":"Scheduled","created_at":"2026-07-21T00:00:00Z","updated_at":"2026-07-21T00:00:00Z"}]`))
	})

	result, err := svc.BubbleUps(context.Background(), 2)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if hits != 1 {
		t.Errorf("expected exactly 1 request for explicit page, got %d", hits)
	}
	if len(result.BubbleUps) != 1 {
		t.Errorf("expected 1 bubble_up for single page, got %d", len(result.BubbleUps))
	}
	// A next-page Link is present but not followed in explicit-page mode, so the
	// result must advertise itself as a partial view.
	if !result.Meta.Truncated {
		t.Error("expected Meta.Truncated=true when a next-page Link is present in single-page mode")
	}
}

func TestMyNotificationsService_Get_SentinelCreatorID(t *testing.T) {
	// The BC3 API returns system-generated notifications with creator.id: "basecamp"
	// and personable_type: "LocalPerson". The normalize pass walks Person-shaped objects
	// (anything carrying personable_type) and coerces the non-numeric id to 0 while
	// preserving the original label as system_label. The wrapper then decodes the
	// resulting numeric payload into Notification.Creator without error.
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write([]byte(`{
			"unreads": [{
				"id": 42,
				"title": "System notification",
				"created_at": "2024-01-01T00:00:00Z",
				"updated_at": "2024-01-01T00:00:00Z",
				"creator": {
					"id": "basecamp",
					"name": "Basecamp",
					"personable_type": "LocalPerson"
				}
			}],
			"reads": [],
			"memories": [],
			"bubble_ups_count": 0,
			"scheduled_bubble_ups_count": 0
		}`))
	})

	result, err := svc.Get(context.Background(), 0)
	if err != nil {
		t.Fatalf("unexpected error (sentinel creator.id should not crash): %v", err)
	}
	if len(result.Unreads) != 1 {
		t.Errorf("expected 1 unread, got %d", len(result.Unreads))
	}
	if result.Unreads[0].Title != "System notification" {
		t.Errorf("expected 'System notification', got %q", result.Unreads[0].Title)
	}
	// Creator now flows through the wrapper. Verify the sentinel was normalized:
	// id collapsed to 0, original label preserved as system_label.
	if result.Unreads[0].Creator == nil {
		t.Fatal("expected Creator to be populated after wrapper exposes the field")
	}
	if result.Unreads[0].Creator.ID != 0 {
		t.Errorf("expected sentinel creator.id to normalize to 0, got %d", result.Unreads[0].Creator.ID)
	}
	if result.Unreads[0].Creator.SystemLabel != "basecamp" {
		t.Errorf("expected system_label %q, got %q", "basecamp", result.Unreads[0].Creator.SystemLabel)
	}
	if result.Unreads[0].Creator.PersonableType != "LocalPerson" {
		t.Errorf("expected personable_type 'LocalPerson', got %q", result.Unreads[0].Creator.PersonableType)
	}
}

func TestMyNotificationsService_Get_StringCreatorIDWithoutPersonableType(t *testing.T) {
	// BC3 sometimes serializes a real person's notification creator/participants
	// id as a JSON string ("1049715914") on an object that has no
	// personable_type. Notification.Creator/Participants decode into Person.ID
	// (a plain int64), which cannot unmarshal a JSON string, so the whole Get
	// would fail. normalizeEmbeddedPeopleJSON coerces these ids by their
	// creator/participants position even without personable_type.
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write([]byte(`{
			"unreads": [{
				"id": 7,
				"title": "Comment",
				"created_at": "2024-01-01T00:00:00Z",
				"updated_at": "2024-01-01T00:00:00Z",
				"creator": {
					"id": "1049715914",
					"name": "Jane"
				},
				"participants": [
					{"id": "2000000001", "name": "P1"},
					{"id": "basecamp", "name": "System"}
				]
			}],
			"reads": [],
			"memories": [],
			"bubble_ups_count": 0,
			"scheduled_bubble_ups_count": 0
		}`))
	})

	result, err := svc.Get(context.Background(), 0)
	if err != nil {
		t.Fatalf("unexpected error (string creator.id without personable_type should not crash): %v", err)
	}
	if len(result.Unreads) != 1 {
		t.Fatalf("expected 1 unread, got %d", len(result.Unreads))
	}
	n := result.Unreads[0]
	if n.Creator == nil {
		t.Fatal("expected Creator to be populated")
	}
	if n.Creator.ID != 1049715914 {
		t.Errorf("expected creator.id 1049715914, got %d", n.Creator.ID)
	}
	if n.Creator.Name != "Jane" {
		t.Errorf("expected creator name Jane, got %q", n.Creator.Name)
	}
	if len(n.Participants) != 2 {
		t.Fatalf("expected 2 participants, got %d", len(n.Participants))
	}
	if n.Participants[0].ID != 2000000001 {
		t.Errorf("expected participant[0].id 2000000001, got %d", n.Participants[0].ID)
	}
	// The sentinel participant collapses to 0 with the label preserved.
	if n.Participants[1].ID != 0 {
		t.Errorf("expected sentinel participant[1].id to normalize to 0, got %d", n.Participants[1].ID)
	}
	if n.Participants[1].SystemLabel != "basecamp" {
		t.Errorf("expected participant[1].system_label %q, got %q", "basecamp", n.Participants[1].SystemLabel)
	}
}

func TestMyNotificationsService_MarkAsRead(t *testing.T) {
	var receivedBody map[string]any
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "PUT" {
			t.Errorf("expected PUT, got %s", r.Method)
		}
		receivedBody = decodeRequestBody(t, r)
		w.WriteHeader(200)
	})

	err := svc.MarkAsRead(context.Background(), []string{"sgid://bc3/Recording/123", "sgid://bc3/Recording/456"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	readables, ok := receivedBody["readables"].([]any)
	if !ok {
		t.Fatalf("expected readables array, got %T", receivedBody["readables"])
	}
	if len(readables) != 2 {
		t.Errorf("expected 2 readables, got %d", len(readables))
	}
	if fmt.Sprint(readables[0]) != "sgid://bc3/Recording/123" {
		t.Errorf("expected first readable 'sgid://bc3/Recording/123', got %v", readables[0])
	}
}

func TestMyNotificationsService_MarkAsRead_Empty(t *testing.T) {
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Fatal("server should not be called")
	})

	err := svc.MarkAsRead(context.Background(), []string{})
	if err == nil {
		t.Error("expected error for empty readables")
	}
}

// TestMyNotificationsService_Get_ReadingAndPingFields reads the shared
// spec/fixtures/my_notifications/get.json and checks the two fields bc3 serves
// that the SDK used to drop: icon_type on every reading, and avatar_url on a
// ping.
func TestMyNotificationsService_Get_ReadingAndPingFields(t *testing.T) {
	fixture, err := os.ReadFile(filepath.Join("..", "..", "..", "spec", "fixtures", "my_notifications", "get.json"))
	if err != nil {
		t.Fatalf("read fixture: %v", err)
	}
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	result, err := svc.Get(context.Background(), 0)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Unreads) != 4 {
		t.Fatalf("expected 4 unreads, got %d", len(result.Unreads))
	}
	message, event, direct, group := result.Unreads[0], result.Unreads[1], result.Unreads[2], result.Unreads[3]

	if message.IconType != "message" || message.AvatarURL != "" {
		t.Errorf("message: IconType=%q AvatarURL=%q, want \"message\" and none", message.IconType, message.AvatarURL)
	}
	if event.Type != "Event" || event.IconType != "todo_scheduled" {
		t.Errorf("to-do event: Type=%q IconType=%q, want Event and todo_scheduled", event.Type, event.IconType)
	}
	if direct.IconType != "chat" || direct.Named || direct.ImageURL != "" {
		t.Errorf("direct ping: IconType=%q Named=%v ImageURL=%q", direct.IconType, direct.Named, direct.ImageURL)
	}
	if len(direct.Participants) != 1 || direct.AvatarURL == "" || direct.AvatarURL != direct.Participants[0].AvatarURL {
		t.Errorf("direct ping: AvatarURL=%q, want the other person's avatar", direct.AvatarURL)
	}
	if !group.Named || group.ImageURL == "" || group.AvatarURL != group.ImageURL || len(group.Participants) != 2 {
		t.Errorf("group ping: Named=%v ImageURL=%q AvatarURL=%q participants=%d", group.Named, group.ImageURL, group.AvatarURL, len(group.Participants))
	}
	if got := result.BubbleUps[0].IconType; got != "message" {
		t.Errorf("bubble-up IconType = %q, want message", got)
	}
}

// TestMyNotificationsService_ExternalURL checks that a link announcement keeps
// its external_url on both operations that return notifications, and that an
// item without one, or with a null one, reads as empty and encodes without it.
func TestMyNotificationsService_ExternalURL(t *testing.T) {
	fixture, err := os.ReadFile(filepath.Join("..", "..", "..", "spec", "fixtures", "my_notifications", "get.json"))
	if err != nil {
		t.Fatalf("read fixture: %v", err)
	}
	var lists struct {
		BubbleUps json.RawMessage `json:"bubble_ups"`
	}
	if err := json.Unmarshal(fixture, &lists); err != nil {
		t.Fatalf("parse fixture: %v", err)
	}
	null := `[{"id":5,"created_at":"2026-07-21T00:00:00Z","updated_at":"2026-07-21T00:00:00Z","type":"Bulletin","external_url":null}]`

	check := func(t *testing.T, items []Notification) {
		t.Helper()
		if len(items) != 2 {
			t.Fatalf("expected 2 bubble-ups, got %d", len(items))
		}
		message, link := items[0], items[1]
		if link.Type != "Bulletin" || link.ExternalURL != "https://37signals.com/" {
			t.Errorf("link announcement: Type=%q ExternalURL=%q", link.Type, link.ExternalURL)
		}
		if message.ExternalURL != "" {
			t.Errorf("message: ExternalURL=%q, want none", message.ExternalURL)
		}
		encoded, err := json.Marshal(message)
		if err != nil {
			t.Fatalf("marshal: %v", err)
		}
		if strings.Contains(string(encoded), "external_url") {
			t.Errorf("message encodes an external_url it never had: %s", encoded)
		}
	}
	serve := func(body []byte) *MyNotificationsService {
		return testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			w.Write(body)
		})
	}

	t.Run("Get", func(t *testing.T) {
		result, err := serve(fixture).Get(context.Background(), 0)
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		check(t, result.BubbleUps)
	})
	t.Run("BubbleUps", func(t *testing.T) {
		result, err := serve(lists.BubbleUps).BubbleUps(context.Background(), 0)
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		check(t, result.BubbleUps)
	})
	t.Run("null", func(t *testing.T) {
		result, err := serve([]byte(null)).BubbleUps(context.Background(), 0)
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if got := result.BubbleUps[0].ExternalURL; got != "" {
			t.Errorf("ExternalURL = %q, want none", got)
		}
	})
}

// TestMyNotificationsService_Get_PreviewableAttachments checks every field bc3
// sends on a previewable attachment, over the same shared fixture.
func TestMyNotificationsService_Get_PreviewableAttachments(t *testing.T) {
	fixture := notificationSettingsFixture(t, "get.json")
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(fixture)
	})

	result, err := svc.Get(context.Background(), 0)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	attachments := result.Unreads[0].PreviewableAttachments
	if len(attachments) != 2 {
		t.Fatalf("expected 2 attachments, got %d", len(attachments))
	}
	logo, video := attachments[0], attachments[1]

	if logo.ID == nil || *logo.ID != 1046628513 {
		t.Errorf("ID = %v", logo.ID)
	}
	const sgid = "BAh7BkkiC19yYWlscwY6BkVU--f4fec6f98ff48e45ceb144416a3a68234452a864"
	const key = "c0ffeec0ffeec0ffeec0ffeec0ffeec0ffeec0ff"
	if logo.Caption == nil || *logo.Caption != "The new logo" {
		t.Errorf("Caption = %v", logo.Caption)
	}
	logo.ID, logo.Caption = nil, nil
	want := PreviewableAttachment{
		ContentType:    "image/png",
		Filename:       "company-logo.png",
		Width:          164,
		Height:         39,
		ByteSize:       1281,
		DownloadURL:    "https://3.basecampapi.com/195539477/blobs/" + key + "/download/company-logo.png",
		PreviewURL:     "https://preview.3.basecamp.com/195539477/blobs/" + key + "/previews/full",
		ThumbnailURL:   "https://preview.3.basecamp.com/195539477/blobs/" + key + "/previews/card",
		Previewable:    true,
		AttachableSGID: sgid,
		SGID:           sgid,
		StatusURL:      "https://upload.3.basecamp.com/195539477/attachments/" + sgid + ".json",
		Key:            key,
	}
	if logo != want {
		t.Errorf("logo = %+v\nwant   %+v", logo, want)
	}
	if video.Caption != nil || !video.ProcessingPreview {
		t.Errorf("video: Caption=%v ProcessingPreview=%v, want nil and true", video.Caption, video.ProcessingPreview)
	}
}

func notificationSettingsFixture(t *testing.T, name string) []byte {
	t.Helper()
	data, err := os.ReadFile(filepath.Join("..", "..", "..", "spec", "fixtures", "my_notifications", name))
	if err != nil {
		t.Fatalf("read fixture: %v", err)
	}
	return data
}

func TestMyNotificationsService_Settings(t *testing.T) {
	fixture := notificationSettingsFixture(t, "settings.json")
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet || r.URL.Path != "/99999/my/notifications.json" {
			t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
		}
		serveJSON(fixture)(w, r)
	})

	settings, err := svc.Settings(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if settings.State != NotificationSettingsStateOn || settings.HideBadgeCounts || !settings.SortPingsFirst {
		t.Errorf("unexpected settings: %+v", settings)
	}
	if settings.RefreshIn != nil || settings.RefreshAt != nil {
		t.Errorf("expected no refresh without a snooze, got %+v", settings)
	}
}

func TestMyNotificationsService_Settings_Snoozed(t *testing.T) {
	svc := testMyNotificationsServer(t, serveJSON(notificationSettingsFixture(t, "settings_snoozed.json")))

	settings, err := svc.Settings(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if settings.State != NotificationSettingsStateSnoozed || !settings.HideBadgeCounts || settings.SortPingsFirst {
		t.Errorf("unexpected settings: %+v", settings)
	}
	if settings.RefreshIn == nil || *settings.RefreshIn != 5400 {
		t.Errorf("expected refresh_in 5400, got %v", settings.RefreshIn)
	}
	if want := time.Date(2026, 12, 1, 15, 30, 0, 0, time.UTC); settings.RefreshAt == nil || !settings.RefreshAt.Equal(want) {
		t.Errorf("expected refresh_at %v, got %v", want, settings.RefreshAt)
	}
}

func TestMyNotificationsService_Settings_Unauthorized(t *testing.T) {
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusUnauthorized)
	})

	_, err := svc.Settings(context.Background())
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeAuth {
		t.Fatalf("expected an auth error, got %v", err)
	}
}

func TestMyNotificationsService_UpdateSettings_BadRequest(t *testing.T) {
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		_, _ = w.Write([]byte(`{"status":400,"error":"Bad Request"}`))
	})

	_, err := svc.UpdateSettings(context.Background(), true)
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusBadRequest {
		t.Fatalf("expected a 400 error, got %v", err)
	}
}

func TestMyNotificationsService_UpdateSettings_SendsFalse(t *testing.T) {
	fixture := notificationSettingsFixture(t, "settings_snoozed.json")
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPut || r.URL.Path != "/99999/my/notifications.json" {
			t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
		}
		var body map[string]any
		if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
			t.Errorf("decode body: %v", err)
		}
		if sort, ok := body["sort_pings_first"]; len(body) != 1 || !ok || sort != false {
			t.Errorf("unexpected body: %v", body)
		}
		serveJSON(fixture)(w, r)
	})

	settings, err := svc.UpdateSettings(context.Background(), false)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if settings.SortPingsFirst {
		t.Error("expected sort_pings_first false")
	}
}

func TestMyNotificationsService_Enable(t *testing.T) {
	fixture := notificationSettingsFixture(t, "settings.json")
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.URL.Path != "/99999/my/notifications.json" {
			t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
		}
		serveJSON(fixture)(w, r)
	})

	settings, err := svc.Enable(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if settings.State != NotificationSettingsStateOn || !settings.SortPingsFirst {
		t.Errorf("unexpected settings: %+v", settings)
	}
}

func TestMyNotificationsService_Disable(t *testing.T) {
	fixture := notificationSettingsFixture(t, "settings_off.json")
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodDelete || r.URL.Path != "/99999/my/notifications.json" {
			t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
		}
		serveJSON(fixture)(w, r)
	})

	settings, err := svc.Disable(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if settings.State != NotificationSettingsStateOffByChoice || settings.RefreshIn != nil {
		t.Errorf("unexpected settings: %+v", settings)
	}
}

func TestMyNotificationsService_Enable_Forbidden(t *testing.T) {
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusForbidden)
	})

	_, err := svc.Enable(context.Background())
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusForbidden {
		t.Fatalf("expected a 403 error, got %v", err)
	}
}

func TestMyNotificationsService_Disable_Forbidden(t *testing.T) {
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusForbidden)
	})

	_, err := svc.Disable(context.Background())
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusForbidden {
		t.Fatalf("expected a 403 error, got %v", err)
	}
}

func TestMyNotificationsService_Snooze(t *testing.T) {
	fixture := notificationSettingsFixture(t, "settings_snoozed.json")
	for _, seconds := range []int32{5400, 0} {
		svc := testMyNotificationsServer(t, func(w http.ResponseWriter, r *http.Request) {
			if r.Method != http.MethodPut || r.URL.Path != "/99999/my/notifications/snooze.json" || r.URL.RawQuery != "" {
				t.Errorf("unexpected request: %s %s", r.Method, r.URL)
			}
			var body map[string]any
			if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
				t.Errorf("decode body: %v", err)
			}
			// 0 turns notifications on, so it has to be sent.
			if len(body) != 1 || body["duration"] != float64(seconds) {
				t.Errorf("unexpected body: %v", body)
			}
			serveJSON(fixture)(w, r)
		})

		settings, err := svc.Snooze(context.Background(), seconds)
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if settings.State != NotificationSettingsStateSnoozed || settings.RefreshIn == nil || *settings.RefreshIn != 5400 {
			t.Errorf("unexpected settings: %+v", settings)
		}
	}
}

func TestMyNotificationsService_Snooze_Forbidden(t *testing.T) {
	svc := testMyNotificationsServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusForbidden)
	})

	_, err := svc.Snooze(context.Background(), 3600)
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusForbidden {
		t.Fatalf("expected a 403 error, got %v", err)
	}
}
