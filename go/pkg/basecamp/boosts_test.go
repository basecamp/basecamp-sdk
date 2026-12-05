package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
)

func boostsFixturesDir() string {
	return filepath.Join("..", "..", "..", "spec", "fixtures", "boosts")
}

func loadBoostsFixture(t *testing.T, name string) []byte {
	t.Helper()
	path := filepath.Join(boostsFixturesDir(), name)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func TestBoost_UnmarshalList(t *testing.T) {
	data := loadBoostsFixture(t, "list.json")

	var boosts []Boost
	if err := json.Unmarshal(data, &boosts); err != nil {
		t.Fatalf("failed to unmarshal list.json: %v", err)
	}

	if len(boosts) != 2 {
		t.Errorf("expected 2 boosts, got %d", len(boosts))
	}

	// Verify first boost
	b1 := boosts[0]
	if b1.ID != 1069479500 {
		t.Errorf("expected ID 1069479500, got %d", b1.ID)
	}
	if b1.Content != "🎉" {
		t.Errorf("expected content '🎉', got %q", b1.Content)
	}
	if b1.CreatedAt.IsZero() {
		t.Error("expected CreatedAt to be non-zero")
	}

	// Verify booster
	if b1.Booster == nil {
		t.Fatal("expected Booster to be non-nil")
	}
	if b1.Booster.ID != 1049715914 {
		t.Errorf("expected Booster.ID 1049715914, got %d", b1.Booster.ID)
	}
	if b1.Booster.Name != "Victor Cooper" {
		t.Errorf("expected Booster.Name 'Victor Cooper', got %q", b1.Booster.Name)
	}

	// Verify recording
	if b1.Recording == nil {
		t.Fatal("expected Recording to be non-nil")
	}
	if b1.Recording.ID != 1069479345 {
		t.Errorf("expected Recording.ID 1069479345, got %d", b1.Recording.ID)
	}
	if b1.Recording.Title != "Hello everyone!" {
		t.Errorf("expected Recording.Title 'Hello everyone!', got %q", b1.Recording.Title)
	}
	if b1.Recording.Type != "Chat::Lines::Text" {
		t.Errorf("expected Recording.Type 'Chat::Lines::Text', got %q", b1.Recording.Type)
	}

	// Verify second boost
	b2 := boosts[1]
	if b2.ID != 1069479501 {
		t.Errorf("expected ID 1069479501, got %d", b2.ID)
	}
	if b2.Content != "👍" {
		t.Errorf("expected content '👍', got %q", b2.Content)
	}
	if b2.Booster == nil {
		t.Fatal("expected Booster to be non-nil for second boost")
	}
	if b2.Booster.Name != "Annie Bryan" {
		t.Errorf("expected Booster.Name 'Annie Bryan', got %q", b2.Booster.Name)
	}
}

func TestBoost_UnmarshalGet(t *testing.T) {
	data := loadBoostsFixture(t, "get.json")

	var boost Boost
	if err := json.Unmarshal(data, &boost); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	if boost.ID != 1069479500 {
		t.Errorf("expected ID 1069479500, got %d", boost.ID)
	}
	if boost.Content != "🎉" {
		t.Errorf("expected content '🎉', got %q", boost.Content)
	}

	// Verify timestamps are parsed
	if boost.CreatedAt.IsZero() {
		t.Error("expected CreatedAt to be non-zero")
	}

	// Verify booster with full details
	if boost.Booster == nil {
		t.Fatal("expected Booster to be non-nil")
	}
	if boost.Booster.ID != 1049715914 {
		t.Errorf("expected Booster.ID 1049715914, got %d", boost.Booster.ID)
	}
	if boost.Booster.Name != "Victor Cooper" {
		t.Errorf("expected Booster.Name 'Victor Cooper', got %q", boost.Booster.Name)
	}
	if boost.Booster.EmailAddress != "victor@honchodesign.com" {
		t.Errorf("expected Booster.EmailAddress 'victor@honchodesign.com', got %q", boost.Booster.EmailAddress)
	}

	// Verify recording
	if boost.Recording == nil {
		t.Fatal("expected Recording to be non-nil")
	}
	if boost.Recording.ID != 1069479345 {
		t.Errorf("expected Recording.ID 1069479345, got %d", boost.Recording.ID)
	}
	if boost.Recording.Title != "Hello everyone!" {
		t.Errorf("expected Recording.Title 'Hello everyone!', got %q", boost.Recording.Title)
	}
	if boost.Recording.Type != "Chat::Lines::Text" {
		t.Errorf("expected Recording.Type 'Chat::Lines::Text', got %q", boost.Recording.Type)
	}
	if boost.Recording.URL != "https://3.basecampapi.com/195539477/buckets/2085958499/chats/1069479345/lines/1069479350.json" {
		t.Errorf("unexpected Recording.URL: %q", boost.Recording.URL)
	}
	if boost.Recording.AppURL != "https://3.basecamp.com/195539477/buckets/2085958499/chats/1069479345/lines/1069479350" {
		t.Errorf("unexpected Recording.AppURL: %q", boost.Recording.AppURL)
	}
}

// newTestBoostsService creates a BoostsService with minimal wiring for
// testing validation logic that runs before the generated client call.
func newTestBoostsService() *BoostsService {
	c := &Client{hooks: NoopHooks{}}
	ac := &AccountClient{parent: c, accountID: "99999"}
	return NewBoostsService(ac)
}

func TestCreateRecordingBoost_EmptyContent(t *testing.T) {
	svc := newTestBoostsService()
	_, err := svc.CreateRecording(context.Background(), 2, "")
	if err == nil {
		t.Fatal("expected error for empty content")
	}
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeUsage {
		t.Errorf("expected usage error, got: %v", err)
	}
}

func TestCreateEventBoost_EmptyContent(t *testing.T) {
	svc := newTestBoostsService()
	_, err := svc.CreateEvent(context.Background(), 2, 3, "")
	if err == nil {
		t.Fatal("expected error for empty content")
	}
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeUsage {
		t.Errorf("expected usage error, got: %v", err)
	}
}

// --- httptest-based service contract tests ---

// testBoostsServer creates an httptest.Server and a BoostsService wired to it.
// The handler receives all requests; caller is responsible for routing.
func testBoostsServer(t *testing.T, handler http.HandlerFunc) *BoostsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.Boosts()
}

func TestBoostsService_ListRecording(t *testing.T) {
	fixture := loadBoostsFixture(t, "list.json")
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" {
			t.Errorf("expected GET, got %s", r.Method)
		}
		if r.URL.Path != "/99999/recordings/200/boosts.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.Header().Set("X-Total-Count", "42")
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	result, err := svc.ListRecording(context.Background(), 200, nil)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Boosts) != 2 {
		t.Errorf("expected 2 boosts, got %d", len(result.Boosts))
	}
	if result.Meta.TotalCount != 42 {
		t.Errorf("expected TotalCount 42, got %d", result.Meta.TotalCount)
	}
	if result.Boosts[0].ID != 1069479500 {
		t.Errorf("expected first boost ID 1069479500, got %d", result.Boosts[0].ID)
	}
	if result.Boosts[0].Booster == nil || result.Boosts[0].Booster.Name != "Victor Cooper" {
		t.Error("expected first boost Booster to be mapped")
	}
	if result.Boosts[0].Recording == nil || result.Boosts[0].Recording.Title != "Hello everyone!" {
		t.Error("expected first boost Recording to be mapped")
	}
}

func TestBoostsService_ListRecording_Empty(t *testing.T) {
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write([]byte("[]"))
	})

	result, err := svc.ListRecording(context.Background(), 200, nil)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Boosts) != 0 {
		t.Errorf("expected 0 boosts, got %d", len(result.Boosts))
	}
	if result.Meta.TotalCount != 0 {
		t.Errorf("expected TotalCount 0, got %d", result.Meta.TotalCount)
	}
}

func TestBoostsService_ListRecording_Pagination(t *testing.T) {
	fixture := loadBoostsFixture(t, "list.json")
	page2Fixture := `[{"id":1069479502,"content":"❤️","created_at":"2022-11-22T09:00:00.000Z","booster":{"id":1,"name":"Page Two"},"recording":{"id":100,"title":"Rec"}}]`

	var requestCount int
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		requestCount++
		w.Header().Set("Content-Type", "application/json")
		if requestCount == 1 {
			// First page — include Link header pointing to page 2
			w.Header().Set("X-Total-Count", "3")
			w.Header().Set("Link", fmt.Sprintf(`<%s/99999/recordings/200/boosts.json?page=2>; rel="next"`, "http://"+r.Host))
			w.WriteHeader(200)
			w.Write(fixture)
		} else {
			// Second page — no Link header (last page)
			w.WriteHeader(200)
			w.Write([]byte(page2Fixture))
		}
	})

	result, err := svc.ListRecording(context.Background(), 200, &BoostListOptions{Limit: -1})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Boosts) != 3 {
		t.Errorf("expected 3 boosts across pages, got %d", len(result.Boosts))
	}
	if result.Meta.TotalCount != 3 {
		t.Errorf("expected TotalCount 3, got %d", result.Meta.TotalCount)
	}
	if requestCount != 2 {
		t.Errorf("expected 2 HTTP requests (2 pages), got %d", requestCount)
	}
	// Verify last boost from page 2
	if len(result.Boosts) >= 3 && result.Boosts[2].ID != 1069479502 {
		t.Errorf("expected third boost ID 1069479502, got %d", result.Boosts[2].ID)
	}
}

func TestBoostsService_ListRecording_SinglePage(t *testing.T) {
	fixture := loadBoostsFixture(t, "list.json")
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("X-Total-Count", "100")
		w.Header().Set("Content-Type", "application/json")
		// Include a Link header that should NOT be followed in single-page mode
		w.Header().Set("Link", fmt.Sprintf(`<%s/99999/recordings/200/boosts.json?page=2>; rel="next"`, "http://"+r.Host))
		w.WriteHeader(200)
		w.Write(fixture)
	})

	result, err := svc.ListRecording(context.Background(), 200, &BoostListOptions{Page: 1})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	// Should return only the first page despite Link header
	if len(result.Boosts) != 2 {
		t.Errorf("expected 2 boosts (first page only), got %d", len(result.Boosts))
	}
}

func TestBoostsService_Get(t *testing.T) {
	fixture := loadBoostsFixture(t, "get.json")
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" {
			t.Errorf("expected GET, got %s", r.Method)
		}
		if r.URL.Path != "/99999/boosts/500.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	boost, err := svc.Get(context.Background(), 500)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if boost.ID != 1069479500 {
		t.Errorf("expected ID 1069479500, got %d", boost.ID)
	}
	if boost.Content != "🎉" {
		t.Errorf("expected content '🎉', got %q", boost.Content)
	}
	if boost.Booster == nil || boost.Booster.Name != "Victor Cooper" {
		t.Error("expected Booster to be mapped")
	}
	if boost.Recording == nil || boost.Recording.Title != "Hello everyone!" {
		t.Error("expected Recording to be mapped")
	}
}

func TestBoostsService_Get_NotFound(t *testing.T) {
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(404)
	})

	_, err := svc.Get(context.Background(), 999)
	if err == nil {
		t.Fatal("expected error for 404")
	}
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeNotFound {
		t.Errorf("expected not_found error, got: %v", err)
	}
}

func TestBoostsService_CreateRecording(t *testing.T) {
	var receivedBody map[string]string
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "POST" {
			t.Errorf("expected POST, got %s", r.Method)
		}
		if r.URL.Path != "/99999/recordings/200/boosts.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		body, _ := io.ReadAll(r.Body)
		json.Unmarshal(body, &receivedBody)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(loadBoostsFixture(t, "get.json"))
	})

	boost, err := svc.CreateRecording(context.Background(), 200, "🎉")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if boost.ID != 1069479500 {
		t.Errorf("expected ID 1069479500, got %d", boost.ID)
	}
	if receivedBody["content"] != "🎉" {
		t.Errorf("expected request body content '🎉', got %q", receivedBody["content"])
	}
}

func TestBoostsService_ListEvent(t *testing.T) {
	fixture := loadBoostsFixture(t, "list.json")
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" {
			t.Errorf("expected GET, got %s", r.Method)
		}
		if r.URL.Path != "/99999/recordings/200/events/300/boosts.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.Header().Set("X-Total-Count", "7")
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	result, err := svc.ListEvent(context.Background(), 200, 300, nil)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Boosts) != 2 {
		t.Errorf("expected 2 boosts, got %d", len(result.Boosts))
	}
	if result.Meta.TotalCount != 7 {
		t.Errorf("expected TotalCount 7, got %d", result.Meta.TotalCount)
	}
}

func TestBoostsService_ListEvent_Pagination(t *testing.T) {
	fixture := loadBoostsFixture(t, "list.json")
	page2Fixture := `[{"id":1069479502,"content":"❤️","created_at":"2022-11-22T09:00:00.000Z","booster":{"id":1,"name":"Page Two"},"recording":{"id":100,"title":"Rec"}}]`

	var requestCount int
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		requestCount++
		w.Header().Set("Content-Type", "application/json")
		if requestCount == 1 {
			w.Header().Set("X-Total-Count", "3")
			w.Header().Set("Link", fmt.Sprintf(`<%s/99999/recordings/200/events/300/boosts.json?page=2>; rel="next"`, "http://"+r.Host))
			w.WriteHeader(200)
			w.Write(fixture)
		} else {
			w.WriteHeader(200)
			w.Write([]byte(page2Fixture))
		}
	})

	result, err := svc.ListEvent(context.Background(), 200, 300, &BoostListOptions{Limit: -1})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Boosts) != 3 {
		t.Errorf("expected 3 boosts across pages, got %d", len(result.Boosts))
	}
	if result.Meta.TotalCount != 3 {
		t.Errorf("expected TotalCount 3, got %d", result.Meta.TotalCount)
	}
	if requestCount != 2 {
		t.Errorf("expected 2 HTTP requests (2 pages), got %d", requestCount)
	}
	if len(result.Boosts) >= 3 && result.Boosts[2].ID != 1069479502 {
		t.Errorf("expected third boost ID 1069479502, got %d", result.Boosts[2].ID)
	}
}

func TestBoostsService_ListEvent_SinglePage(t *testing.T) {
	fixture := loadBoostsFixture(t, "list.json")
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("X-Total-Count", "100")
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("Link", fmt.Sprintf(`<%s/99999/recordings/200/events/300/boosts.json?page=2>; rel="next"`, "http://"+r.Host))
		w.WriteHeader(200)
		w.Write(fixture)
	})

	result, err := svc.ListEvent(context.Background(), 200, 300, &BoostListOptions{Page: 1})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Boosts) != 2 {
		t.Errorf("expected 2 boosts (first page only), got %d", len(result.Boosts))
	}
}

func TestBoostsService_CreateEvent(t *testing.T) {
	var receivedBody map[string]string
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "POST" {
			t.Errorf("expected POST, got %s", r.Method)
		}
		if r.URL.Path != "/99999/recordings/200/events/300/boosts.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		body, _ := io.ReadAll(r.Body)
		json.Unmarshal(body, &receivedBody)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(loadBoostsFixture(t, "get.json"))
	})

	boost, err := svc.CreateEvent(context.Background(), 200, 300, "👍")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if boost.ID != 1069479500 {
		t.Errorf("expected ID 1069479500, got %d", boost.ID)
	}
	if receivedBody["content"] != "👍" {
		t.Errorf("expected request body content '👍', got %q", receivedBody["content"])
	}
}

func TestUpdateBoost_EmptyContent(t *testing.T) {
	svc := newTestBoostsService()
	_, err := svc.Update(context.Background(), 2, "")
	if err == nil {
		t.Fatal("expected error for empty content")
	}
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeUsage {
		t.Errorf("expected usage error, got: %v", err)
	}
}

func TestBoostsService_Update(t *testing.T) {
	var receivedBody map[string]string
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "PUT" {
			t.Errorf("expected PUT, got %s", r.Method)
		}
		if r.URL.Path != "/99999/boosts/500.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		body, _ := io.ReadAll(r.Body)
		json.Unmarshal(body, &receivedBody)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(loadBoostsFixture(t, "get.json"))
	})

	boost, err := svc.Update(context.Background(), 500, "Done!")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if boost.ID != 1069479500 {
		t.Errorf("expected ID 1069479500, got %d", boost.ID)
	}
	if receivedBody["content"] != "Done!" {
		t.Errorf("expected request body content 'Done!', got %q", receivedBody["content"])
	}
	if len(receivedBody) != 1 {
		t.Errorf("expected only content in the request body, got %v", receivedBody)
	}
}

func TestBoostsService_Update_Errors(t *testing.T) {
	tests := []struct {
		name   string
		status int
		code   string
	}{
		{"forbidden", 403, CodeForbidden},
		{"not found", 404, CodeNotFound},
		{"unprocessable", 422, CodeValidation},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
				w.WriteHeader(tt.status)
			})

			boost, err := svc.Update(context.Background(), 500, "Done!")
			if err == nil {
				t.Fatalf("expected error for %d", tt.status)
			}
			if boost != nil {
				t.Errorf("expected nil boost, got %+v", boost)
			}
			apiErr, ok := errors.AsType[*Error](err)
			if !ok || apiErr.Code != tt.code {
				t.Errorf("expected %s error, got: %v", tt.code, err)
			}
		})
	}
}

func TestBoostsService_Delete(t *testing.T) {
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "DELETE" {
			t.Errorf("expected DELETE, got %s", r.Method)
		}
		if r.URL.Path != "/99999/boosts/500.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.WriteHeader(204)
	})

	err := svc.Delete(context.Background(), 500)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
}

func TestBoostsService_Delete_NotFound(t *testing.T) {
	svc := testBoostsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(404)
	})

	err := svc.Delete(context.Background(), 999)
	if err == nil {
		t.Fatal("expected error for 404")
	}
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeNotFound {
		t.Errorf("expected not_found error, got: %v", err)
	}
}
