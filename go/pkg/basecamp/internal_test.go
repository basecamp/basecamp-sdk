package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"strconv"
	"strings"
	"testing"
)

func testInternalServer(t *testing.T, handler http.HandlerFunc) *InternalService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	return client.ForAccount("99999").Internal()
}

const navigationPingsBody = `{
  "unreads": [
    {
      "id": 2085958600,
      "created_at": "2026-11-30T09:00:00.000Z",
      "updated_at": "2026-12-01T14:05:00.000Z",
      "title": "Launch crew",
      "named": true,
      "avatar_url": "https://3.basecamp-static.com/assets/icons/ping.svg",
      "url": "https://3.basecampapi.com/195539477/circles/2085958600",
      "app_url": "https://3.basecamp.com/195539477/circles/2085958600",
      "bookmark_url": "https://3.basecampapi.com/195539477/my/bookmarks/BAh7.json",
      "room_url": "https://3.basecampapi.com/195539477/buckets/2085958600/chats/1069479600.json",
      "links": {
        "lines": "https://3.basecampapi.com/195539477/buckets/2085958600/chats/1069479600/lines.json",
        "files": "https://3.basecampapi.com/195539477/buckets/2085958600/chats/1069479600/uploads.json"
      },
      "people": [{"id": 1049715914, "name": "Victor Cooper"}],
      "unread_count": 3,
      "unread_at": "2026-12-01T14:05:00.000Z",
      "read_at": "2026-12-01T10:00:00.000Z",
      "unread_url": "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--a1b2.json",
      "text_excerpt": "Ship it Friday?",
      "text_excerpt_author": {"id": 1049715914, "name": "Victor Cooper"}
    }
  ],
  "recents": [
    {
      "id": 2085958601,
      "created_at": "2026-11-20T09:00:00.000Z",
      "updated_at": "2026-11-29T16:30:00.000Z",
      "title": "Cheryl Walters",
      "named": false,
      "avatar_url": "https://3.basecamp-static.com/195539477/people/BAh7/avatar",
      "url": "https://3.basecampapi.com/195539477/circles/2085958601",
      "app_url": "https://3.basecamp.com/195539477/circles/2085958601",
      "bookmark_url": "https://3.basecampapi.com/195539477/my/bookmarks/BAh8.json",
      "room_url": "https://3.basecampapi.com/195539477/buckets/2085958601/chats/1069479601.json",
      "links": {
        "lines": "https://3.basecampapi.com/195539477/buckets/2085958601/chats/1069479601/lines.json",
        "files": "https://3.basecampapi.com/195539477/buckets/2085958601/chats/1069479601/uploads.json"
      },
      "people": [{"id": 1049715915, "name": "Cheryl Walters"}],
      "text_excerpt": "Thanks!",
      "text_excerpt_author": {"id": 1049715915, "name": "Cheryl Walters"},
      "unread_url": "https://3.basecampapi.com/195539477/my/unreads/BAh7BkkiCGdpZAY6BkVU--c3d4.json"
    }
  ]
}`

func TestInternalService_NavigationPings(t *testing.T) {
	var gotMethod, gotPath, gotLimit string
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath, gotLimit = r.Method, r.URL.Path, r.URL.Query().Get("limit")
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(navigationPingsBody))
	})

	result, err := svc.NavigationPings(context.Background(), &NavigationPingsOptions{Limit: 5})
	if err != nil {
		t.Fatalf("NavigationPings returned error: %v", err)
	}
	if gotMethod != "GET" || gotPath != "/99999/my/navigation/pings.json" {
		t.Errorf("request = %s %s, want GET /99999/my/navigation/pings.json", gotMethod, gotPath)
	}
	if gotLimit != "5" {
		t.Errorf("limit = %q, want 5", gotLimit)
	}
	if len(result.Unreads) != 1 || len(result.Recents) != 1 {
		t.Fatalf("expected 1 unread and 1 recent, got %d and %d", len(result.Unreads), len(result.Recents))
	}
	unread := result.Unreads[0]
	if unread.ID != 2085958600 || unread.Title != "Launch crew" || !unread.Named {
		t.Errorf("unexpected unread ping: %+v", unread)
	}
	if unread.UnreadCount != 3 {
		t.Errorf("unread_count = %v, want 3", unread.UnreadCount)
	}
	if unread.UnreadAt == nil || unread.ReadAt == nil {
		t.Error("expected unread_at and read_at on an unread ping")
	}
	if unread.TextExcerpt != "Ship it Friday?" {
		t.Errorf("text_excerpt = %v, want %q", unread.TextExcerpt, "Ship it Friday?")
	}
	if unread.TextExcerptAuthor == nil || unread.TextExcerptAuthor.Name != "Victor Cooper" {
		t.Errorf("text_excerpt_author = %+v, want Victor Cooper", unread.TextExcerptAuthor)
	}
	if !strings.HasSuffix(unread.Links.Lines, "/chats/1069479600/lines.json") {
		t.Errorf("unexpected lines link %q", unread.Links.Lines)
	}
	recent := result.Recents[0]
	if recent.ID != 2085958601 || recent.Named {
		t.Errorf("unexpected recent ping: %+v", recent)
	}
	if !strings.HasSuffix(string(recent.UnreadLink()), "/my/unreads/BAh7BkkiCGdpZAY6BkVU--c3d4.json") {
		t.Errorf("unexpected recent unread_url %q", recent.UnreadURL)
	}
}

// A system actor's string id ("basecamp") decodes as it does on Ping.People,
// through the generated Person: ID 0, and the response still decodes.
func TestInternalService_NavigationPings_SentinelPersonDecodes(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(strings.Replace(navigationPingsBody,
			`"text_excerpt_author": {"id": 1049715914, "name": "Victor Cooper"}`,
			`"text_excerpt_author": {"id": "basecamp", "name": "Basecamp", "personable_type": "LocalPerson"}`, 1)))
	})

	result, err := svc.NavigationPings(context.Background(), nil)
	if err != nil {
		t.Fatalf("NavigationPings returned error: %v", err)
	}
	author := result.Unreads[0].TextExcerptAuthor
	if author == nil || author.ID != 0 || author.Name != "Basecamp" {
		t.Errorf("text_excerpt_author = %+v, want ID 0 named Basecamp", author)
	}
	if got := result.Unreads[0].BookmarkLink(); !strings.HasSuffix(string(got), "/my/bookmarks/BAh7.json") {
		t.Errorf("BookmarkLink() = %q", got)
	}
}

// Zero leaves the limit to BC3, so nothing is sent; recents may be absent.
func TestInternalService_NavigationPings_OmitsZeroLimit(t *testing.T) {
	var rawQuery string
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		rawQuery = r.URL.RawQuery
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{"unreads": []}`))
	})

	for _, opts := range []*NavigationPingsOptions{nil, {}} {
		result, err := svc.NavigationPings(context.Background(), opts)
		if err != nil {
			t.Fatalf("NavigationPings(%+v) returned error: %v", opts, err)
		}
		if rawQuery != "" {
			t.Errorf("NavigationPings(%+v) sent query %q, want none", opts, rawQuery)
		}
		if len(result.Unreads) != 0 || result.Recents != nil {
			t.Errorf("expected no unreads and absent recents, got %+v", result)
		}
	}
}

func TestInternalService_NavigationPings_RejectsLimitOutOfRange(t *testing.T) {
	for _, limit := range []int32{-1, 101} {
		called := false
		svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
			called = true
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"unreads": []}`))
		})

		_, err := svc.NavigationPings(context.Background(), &NavigationPingsOptions{Limit: limit})
		apiErr, ok := errors.AsType[*Error](err)
		if !ok || apiErr.Code != CodeUsage {
			t.Errorf("limit %d: expected %s, got: %v", limit, CodeUsage, err)
		}
		if called {
			t.Errorf("limit %d reached the server; the local guard should have stopped it", limit)
		}
	}
}

// The range's own ends are in range: an off-by-one in the guard fails here.
func TestInternalService_NavigationPings_SendsBoundaryLimits(t *testing.T) {
	for _, limit := range []int32{1, 100} {
		var gotLimit string
		svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
			gotLimit = r.URL.Query().Get("limit")
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"unreads": []}`))
		})

		if _, err := svc.NavigationPings(context.Background(), &NavigationPingsOptions{Limit: limit}); err != nil {
			t.Fatalf("limit %d: unexpected error: %v", limit, err)
		}
		if want := strconv.Itoa(int(limit)); gotLimit != want {
			t.Errorf("limit %d: sent limit=%q, want %q", limit, gotLimit, want)
		}
	}
}

func TestInternalService_NavigationPings_Forbidden(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		_, _ = w.Write([]byte(`{"error":"Pings have been disabled"}`))
	})

	result, err := svc.NavigationPings(context.Background(), nil)
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeForbidden {
		t.Errorf("expected %s, got: %v", CodeForbidden, err)
	}
	if result != nil {
		t.Errorf("expected no result with the error, got %+v", result)
	}
}

func TestInternalService_NavigationAssignments(t *testing.T) {
	var gotMethod, gotPath string
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(`{
  "priorities": [
    {"id": 9007199254741001, "type": "Todo", "content": "Draft the launch post", "due_on": "2026-12-05",
     "bucket": {"id": 2085958499, "name": "Launch"}, "priority_recording_id": 9007199254741101}
  ],
  "non_priorities": [
    {"id": 9007199254741002, "type": "Kanban::Card", "content": "Review pricing page", "due_on": "2026-12-08",
     "bucket": {"id": 2085958499, "name": "Launch"}}
  ]
}`))
	})

	result, err := svc.NavigationAssignments(context.Background())
	if err != nil {
		t.Fatalf("NavigationAssignments returned error: %v", err)
	}
	if gotMethod != "GET" || gotPath != "/99999/my/navigation/assignment.json" {
		t.Errorf("request = %s %s, want GET /99999/my/navigation/assignment.json", gotMethod, gotPath)
	}
	if len(result.Priorities) != 1 || len(result.NonPriorities) != 1 {
		t.Fatalf("expected 1 priority and 1 non-priority, got %d and %d", len(result.Priorities), len(result.NonPriorities))
	}
	if p := result.Priorities[0]; p.ID != 9007199254741001 || p.PriorityRecordingID == nil || *p.PriorityRecordingID != 9007199254741101 {
		t.Errorf("unexpected priority: %+v", p)
	}
	if np := result.NonPriorities[0]; np.Type != "Kanban::Card" || np.Bucket.Name != "Launch" {
		t.Errorf("unexpected non-priority: %+v", np)
	}
}

// Internal operations refuse personal access tokens and third-party OAuth
// clients with 404.
func TestInternalService_NavigationAssignments_RefusedClient(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusNotFound)
		_, _ = w.Write([]byte(`{"error":"Not found"}`))
	})

	result, err := svc.NavigationAssignments(context.Background())
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeNotFound {
		t.Errorf("expected %s, got: %v", CodeNotFound, err)
	}
	if result != nil {
		t.Errorf("expected no result with the error, got %+v", result)
	}
}

const deviceBody = `{
  "id": 1069479901,
  "user_id": 1049715920,
  "name": "Annie's iPhone",
  "platform": "ios",
  "token": "apns-device-token",
  "uuid": "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
  "created_at": "2026-11-30T09:00:00.000Z",
  "updated_at": "2026-12-01T14:05:00.000Z"
}`

func TestInternalService_CreateDevice(t *testing.T) {
	var gotMethod, gotPath string
	var sent map[string]any
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		if err := json.NewDecoder(r.Body).Decode(&sent); err != nil {
			t.Fatalf("decode body: %v", err)
		}
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(deviceBody))
	})

	device, err := svc.CreateDevice(context.Background(), &CreateDeviceRequest{
		Name: "Annie's iPhone", Token: "apns-device-token",
		Platform: DevicePlatformIos, UUID: "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77",
	})
	if err != nil {
		t.Fatalf("CreateDevice: %v", err)
	}
	if gotMethod != http.MethodPost || gotPath != "/99999/internal/devices.json" {
		t.Errorf("sent %s %s", gotMethod, gotPath)
	}
	want := map[string]any{"name": "Annie's iPhone", "token": "apns-device-token", "platform": "ios", "uuid": "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77"}
	if len(sent) != len(want) {
		t.Errorf("body = %v, want the flat %v", sent, want)
	}
	for k, v := range want {
		if sent[k] != v {
			t.Errorf("body[%q] = %v, want %v", k, sent[k], v)
		}
	}
	if device.ID != 1069479901 || device.UserID != 1049715920 || device.Platform != DevicePlatformIos || device.UUID != "7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77" {
		t.Errorf("device = %+v", device)
	}
}

func TestInternalService_CreateDeviceRequiresEveryMember(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Errorf("sent a request: %s %s", r.Method, r.URL.Path)
	})
	_, err := svc.CreateDevice(context.Background(), &CreateDeviceRequest{Name: "Annie's iPhone", Token: "t", Platform: DevicePlatformIos})
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
		t.Fatalf("err = %v, want a usage error", err)
	}
}

func TestInternalService_CreateDeviceUnauthorizedForAnUntrustedClient(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusUnauthorized)
	})
	_, err := svc.CreateDevice(context.Background(), &CreateDeviceRequest{
		Name: "Annie's iPhone", Token: "t", Platform: DevicePlatformIos, UUID: "u",
	})
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeAuth {
		t.Fatalf("err = %v, want an auth error", err)
	}
}

func TestInternalService_GetDeviceReadsALegacyRow(t *testing.T) {
	var gotPath string
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotPath = r.URL.Path
		body := strings.NewReplacer(`"ios"`, "null", `"7F2A3C1E-5B44-4D0B-9E61-2C8A1F0D3B77"`, "null").Replace(deviceBody)
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write([]byte(body))
	})

	device, err := svc.GetDevice(context.Background(), 1069479901)
	if err != nil {
		t.Fatalf("GetDevice: %v", err)
	}
	if gotPath != "/99999/internal/devices/1069479901.json" {
		t.Errorf("path = %s", gotPath)
	}
	if device.Name != "Annie's iPhone" || device.Platform != "" || device.UUID != "" {
		t.Errorf("device = %+v", device)
	}
}

func TestInternalService_UpdateDeviceSendsOnlyTheMembersGiven(t *testing.T) {
	var gotMethod, gotPath string
	var sent map[string]any
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		_ = json.NewDecoder(r.Body).Decode(&sent)
		w.WriteHeader(http.StatusNoContent)
	})

	token := "fresh-token"
	if err := svc.UpdateDevice(context.Background(), 1069479901, &UpdateDeviceRequest{Token: &token}); err != nil {
		t.Fatalf("UpdateDevice: %v", err)
	}
	if gotMethod != http.MethodPut || gotPath != "/99999/internal/devices/1069479901.json" {
		t.Errorf("sent %s %s", gotMethod, gotPath)
	}
	if len(sent) != 1 || sent["token"] != "fresh-token" {
		t.Errorf("body = %v", sent)
	}
}

func TestInternalService_UpdateDeviceRequiresAMember(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Errorf("sent a request: %s %s", r.Method, r.URL.Path)
	})
	err := svc.UpdateDevice(context.Background(), 1069479901, &UpdateDeviceRequest{})
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
		t.Fatalf("err = %v, want a usage error", err)
	}
}

func TestInternalService_DeleteDevice(t *testing.T) {
	var gotMethod, gotPath string
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		w.WriteHeader(http.StatusNoContent)
	})

	if err := svc.DeleteDevice(context.Background(), 1069479901); err != nil {
		t.Fatalf("DeleteDevice: %v", err)
	}
	if gotMethod != http.MethodDelete || gotPath != "/99999/internal/devices/1069479901.json" {
		t.Errorf("sent %s %s", gotMethod, gotPath)
	}
}

func TestInternalService_DeleteDeviceNotFound(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusNotFound)
		_, _ = w.Write([]byte(`{"error":"Not found"}`))
	})
	err := svc.DeleteDevice(context.Background(), 1069479901)
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeNotFound {
		t.Fatalf("err = %v, want not found", err)
	}
}

func TestInternalService_CreateReply(t *testing.T) {
	var gotMethod, gotPath string
	var sent map[string]any
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath = r.Method, r.URL.Path
		_ = json.NewDecoder(r.Body).Decode(&sent)
		w.WriteHeader(http.StatusNoContent)
	})

	if err := svc.CreateReply(context.Background(), 1069479400, "On my way"); err != nil {
		t.Fatalf("CreateReply: %v", err)
	}
	if gotMethod != http.MethodPost || gotPath != "/99999/internal/replies/1069479400.json" {
		t.Errorf("sent %s %s", gotMethod, gotPath)
	}
	if len(sent) != 1 || sent["content"] != "On my way" {
		t.Errorf("body = %v", sent)
	}
}

func TestInternalService_CreateReplyRequiresContent(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Errorf("sent a request: %s %s", r.Method, r.URL.Path)
	})
	err := svc.CreateReply(context.Background(), 1069479400, "")
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
		t.Fatalf("err = %v, want a usage error", err)
	}
}

func TestInternalService_CreateReplyForbiddenInAnArchivedPing(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusForbidden)
	})
	err := svc.CreateReply(context.Background(), 1069479400, "Still here?")
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusForbidden {
		t.Fatalf("err = %v, want a 403", err)
	}
}

func TestInternalService_TimeZoneSuggestion(t *testing.T) {
	svc := testInternalServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/99999/my/time_zone_suggestion.json" {
			t.Errorf("unexpected path %s", r.URL.Path)
		}
		if r.URL.Query().Get("device_time_zone_name") != "Europe/London" {
			w.WriteHeader(http.StatusNoContent)
			return
		}
		data, err := os.ReadFile("../../../spec/fixtures/my/time_zone_suggestion.json")
		if err != nil {
			t.Error(err)
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(data)
	})

	suggestion, err := svc.TimeZoneSuggestion(context.Background(), "Europe/London")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if suggestion == nil || suggestion.TimeZoneName != "London" || suggestion.PartsOn != "2027-03-28" || suggestion.Difference != 3600 {
		t.Errorf("unexpected suggestion: %+v", suggestion)
	}

	if none, err := svc.TimeZoneSuggestion(context.Background(), "Etc/UTC"); none != nil || err != nil {
		t.Errorf("got %+v, %v; want nil, nil", none, err)
	}
}
