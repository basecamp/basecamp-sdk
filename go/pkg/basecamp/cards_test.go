package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// unmarshalCardsWithNumbers is an alias for the shared unmarshalWithNumbers helper.
var unmarshalCardsWithNumbers = unmarshalWithNumbers

func cardsFixturesDir() string {
	return filepath.Join("..", "..", "..", "spec", "fixtures", "cards")
}

func loadCardsFixture(t *testing.T, name string) []byte {
	t.Helper()
	path := filepath.Join(cardsFixturesDir(), name)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func TestCardTable_Unmarshal(t *testing.T) {
	data := loadCardsFixture(t, "card_table.json")

	var cardTable CardTable
	if err := json.Unmarshal(data, &cardTable); err != nil {
		t.Fatalf("failed to unmarshal card_table.json: %v", err)
	}

	if cardTable.ID != 1069479345 {
		t.Errorf("expected ID 1069479345, got %d", cardTable.ID)
	}
	if cardTable.Status != "active" {
		t.Errorf("expected status 'active', got %q", cardTable.Status)
	}
	if cardTable.Title != "Development Board" {
		t.Errorf("expected title 'Development Board', got %q", cardTable.Title)
	}
	if cardTable.Type != "Kanban::Board" {
		t.Errorf("expected type 'Kanban::Board', got %q", cardTable.Type)
	}
	if cardTable.URL != "https://3.basecampapi.com/195539477/buckets/2085958499/card_tables/1069479345.json" {
		t.Errorf("unexpected URL: %q", cardTable.URL)
	}
	if cardTable.AppURL != "https://3.basecamp.com/195539477/buckets/2085958499/card_tables/1069479345" {
		t.Errorf("unexpected AppURL: %q", cardTable.AppURL)
	}

	// Verify bucket
	if cardTable.Bucket == nil {
		t.Fatal("expected Bucket to be non-nil")
	}
	if cardTable.Bucket.ID != 2085958499 {
		t.Errorf("expected Bucket.ID 2085958499, got %d", cardTable.Bucket.ID)
	}
	if cardTable.Bucket.Name != "The Leto Laptop" {
		t.Errorf("expected Bucket.Name 'The Leto Laptop', got %q", cardTable.Bucket.Name)
	}

	// Verify creator
	if cardTable.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if cardTable.Creator.ID != 1049715914 {
		t.Errorf("expected Creator.ID 1049715914, got %d", cardTable.Creator.ID)
	}
	if cardTable.Creator.Name != "Victor Cooper" {
		t.Errorf("expected Creator.Name 'Victor Cooper', got %q", cardTable.Creator.Name)
	}

	// Verify lists (columns)
	if len(cardTable.Lists) != 3 {
		t.Fatalf("expected 3 lists, got %d", len(cardTable.Lists))
	}

	// Verify triage column
	triage := cardTable.Lists[0]
	if triage.ID != 1069479346 {
		t.Errorf("expected triage ID 1069479346, got %d", triage.ID)
	}
	if triage.Title != "Triage" {
		t.Errorf("expected triage title 'Triage', got %q", triage.Title)
	}
	if triage.Type != "Kanban::Triage" {
		t.Errorf("expected triage type 'Kanban::Triage', got %q", triage.Type)
	}
	if triage.CardsCount != 3 {
		t.Errorf("expected triage cards_count 3, got %d", triage.CardsCount)
	}

	// Verify in progress column
	inProgress := cardTable.Lists[1]
	if inProgress.Title != "In Progress" {
		t.Errorf("expected title 'In Progress', got %q", inProgress.Title)
	}
	if inProgress.Type != "Kanban::Column" {
		t.Errorf("expected type 'Kanban::Column', got %q", inProgress.Type)
	}
	if inProgress.Color != "blue" {
		t.Errorf("expected color 'blue', got %q", inProgress.Color)
	}
	if inProgress.Position != 1 {
		t.Errorf("expected position 1, got %d", inProgress.Position)
	}
	if inProgress.OnHold == nil {
		t.Fatal("expected In Progress OnHold to be non-nil")
	}
	if inProgress.OnHold.ID != 1069479350 {
		t.Errorf("expected OnHold.ID 1069479350, got %d", inProgress.OnHold.ID)
	}
	if inProgress.OnHold.CardsCount != 1 {
		t.Errorf("expected OnHold.CardsCount 1, got %d", inProgress.OnHold.CardsCount)
	}

	// Verify done column
	done := cardTable.Lists[2]
	if done.Title != "Done" {
		t.Errorf("expected title 'Done', got %q", done.Title)
	}
	if done.Type != "Kanban::DoneColumn" {
		t.Errorf("expected type 'Kanban::DoneColumn', got %q", done.Type)
	}
	if done.Color != "green" {
		t.Errorf("expected color 'green', got %q", done.Color)
	}
}

func TestCard_UnmarshalList(t *testing.T) {
	data := loadCardsFixture(t, "list.json")

	var cards []Card
	if err := json.Unmarshal(data, &cards); err != nil {
		t.Fatalf("failed to unmarshal list.json: %v", err)
	}

	if len(cards) != 2 {
		t.Errorf("expected 2 cards, got %d", len(cards))
	}

	// Verify first card
	c1 := cards[0]
	if c1.ID != 1069479350 {
		t.Errorf("expected ID 1069479350, got %d", c1.ID)
	}
	if c1.Title != "Implement user authentication" {
		t.Errorf("expected title 'Implement user authentication', got %q", c1.Title)
	}
	if c1.Type != "Kanban::Card" {
		t.Errorf("expected type 'Kanban::Card', got %q", c1.Type)
	}
	if c1.DueOn != "2024-02-01" {
		t.Errorf("expected due_on '2024-02-01', got %q", c1.DueOn)
	}
	if c1.Position != 1 {
		t.Errorf("expected position 1, got %d", c1.Position)
	}
	if c1.Completed {
		t.Error("expected completed to be false")
	}
	if c1.CommentsCount != 2 {
		t.Errorf("expected comments_count 2, got %d", c1.CommentsCount)
	}

	// Verify parent (column)
	if c1.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if c1.Parent.ID != 1069479347 {
		t.Errorf("expected Parent.ID 1069479347, got %d", c1.Parent.ID)
	}
	if c1.Parent.Title != "In Progress" {
		t.Errorf("expected Parent.Title 'In Progress', got %q", c1.Parent.Title)
	}
	if c1.Parent.Type != "Kanban::Column" {
		t.Errorf("expected Parent.Type 'Kanban::Column', got %q", c1.Parent.Type)
	}

	// Verify assignees
	if len(c1.Assignees) != 1 {
		t.Fatalf("expected 1 assignee, got %d", len(c1.Assignees))
	}
	if c1.Assignees[0].Name != "Annie Bryan" {
		t.Errorf("expected assignee name 'Annie Bryan', got %q", c1.Assignees[0].Name)
	}

	// Verify steps
	if len(c1.Steps) != 2 {
		t.Fatalf("expected 2 steps, got %d", len(c1.Steps))
	}
	step1 := c1.Steps[0]
	if step1.Title != "Set up OAuth providers" {
		t.Errorf("expected step title 'Set up OAuth providers', got %q", step1.Title)
	}
	if !step1.Completed {
		t.Error("expected first step to be completed")
	}
	if step1.Completer == nil {
		t.Fatal("expected Completer to be non-nil")
	}
	if step1.Completer.Name != "Annie Bryan" {
		t.Errorf("expected Completer.Name 'Annie Bryan', got %q", step1.Completer.Name)
	}

	step2 := c1.Steps[1]
	if step2.Title != "Implement callback handlers" {
		t.Errorf("expected step title 'Implement callback handlers', got %q", step2.Title)
	}
	if step2.Completed {
		t.Error("expected second step to not be completed")
	}

	// Verify second card
	c2 := cards[1]
	if c2.ID != 1069479351 {
		t.Errorf("expected ID 1069479351, got %d", c2.ID)
	}
	if c2.Title != "Design landing page" {
		t.Errorf("expected title 'Design landing page', got %q", c2.Title)
	}
	if len(c2.Steps) != 0 {
		t.Errorf("expected no steps, got %d", len(c2.Steps))
	}
}

func TestCard_UnmarshalGet(t *testing.T) {
	data := loadCardsFixture(t, "get.json")

	var card Card
	if err := json.Unmarshal(data, &card); err != nil {
		t.Fatalf("failed to unmarshal get.json: %v", err)
	}

	if card.ID != 1069479350 {
		t.Errorf("expected ID 1069479350, got %d", card.ID)
	}
	if card.Title != "Implement user authentication" {
		t.Errorf("expected title 'Implement user authentication', got %q", card.Title)
	}
	if card.Type != "Kanban::Card" {
		t.Errorf("expected type 'Kanban::Card', got %q", card.Type)
	}

	// Verify timestamps
	if card.CreatedAt.IsZero() {
		t.Error("expected CreatedAt to be non-zero")
	}
	if card.UpdatedAt.IsZero() {
		t.Error("expected UpdatedAt to be non-zero")
	}

	// Verify creator with full details
	if card.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if card.Creator.EmailAddress != "victor@honchodesign.com" {
		t.Errorf("expected Creator.EmailAddress 'victor@honchodesign.com', got %q", card.Creator.EmailAddress)
	}
	if card.Creator.Title != "Chief Strategist" {
		t.Errorf("expected Creator.Title 'Chief Strategist', got %q", card.Creator.Title)
	}

	// Verify assignees with details
	if len(card.Assignees) != 1 {
		t.Fatalf("expected 1 assignee, got %d", len(card.Assignees))
	}
	assignee := card.Assignees[0]
	if assignee.EmailAddress != "annie@honchodesign.com" {
		t.Errorf("expected assignee email 'annie@honchodesign.com', got %q", assignee.EmailAddress)
	}

	// Verify steps
	if len(card.Steps) != 2 {
		t.Fatalf("expected 2 steps, got %d", len(card.Steps))
	}
}

func TestCardColumn_Unmarshal(t *testing.T) {
	data := loadCardsFixture(t, "column.json")

	var column CardColumn
	if err := json.Unmarshal(data, &column); err != nil {
		t.Fatalf("failed to unmarshal column.json: %v", err)
	}

	if column.ID != 1069479347 {
		t.Errorf("expected ID 1069479347, got %d", column.ID)
	}
	if column.Title != "In Progress" {
		t.Errorf("expected title 'In Progress', got %q", column.Title)
	}
	if column.Type != "Kanban::Column" {
		t.Errorf("expected type 'Kanban::Column', got %q", column.Type)
	}
	if column.Color != "blue" {
		t.Errorf("expected color 'blue', got %q", column.Color)
	}
	if column.Position != 1 {
		t.Errorf("expected position 1, got %d", column.Position)
	}
	if column.Description != "Cards currently being worked on" {
		t.Errorf("expected description 'Cards currently being worked on', got %q", column.Description)
	}
	if column.CardsCount != 2 {
		t.Errorf("expected cards_count 2, got %d", column.CardsCount)
	}
	if column.CommentCount != 3 {
		t.Errorf("expected comment_count 3, got %d", column.CommentCount)
	}

	// Verify parent (card table)
	if column.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if column.Parent.ID != 1069479345 {
		t.Errorf("expected Parent.ID 1069479345, got %d", column.Parent.ID)
	}
	if column.Parent.Title != "Development Board" {
		t.Errorf("expected Parent.Title 'Development Board', got %q", column.Parent.Title)
	}
	if column.Parent.Type != "Kanban::Board" {
		t.Errorf("expected Parent.Type 'Kanban::Board', got %q", column.Parent.Type)
	}

	// Verify on_hold
	if column.OnHold == nil {
		t.Fatal("expected OnHold to be non-nil")
	}
	if column.OnHold.ID != 9999999 {
		t.Errorf("expected OnHold.ID 9999999, got %d", column.OnHold.ID)
	}
	if column.OnHold.Status != "active" {
		t.Errorf("expected OnHold.Status 'active', got %q", column.OnHold.Status)
	}
	if !column.OnHold.InheritsStatus {
		t.Error("expected OnHold.InheritsStatus to be true")
	}
	if column.OnHold.Title != "On hold" {
		t.Errorf("expected OnHold.Title 'On hold', got %q", column.OnHold.Title)
	}
	if column.OnHold.CardsCount != 0 {
		t.Errorf("expected OnHold.CardsCount 0, got %d", column.OnHold.CardsCount)
	}
	if column.OnHold.CardsURL != "https://3.basecampapi.com/195539477/buckets/2085958499/card_tables/lists/9999999/cards.json" {
		t.Errorf("expected OnHold.CardsURL, got %q", column.OnHold.CardsURL)
	}

	// Verify subscribers
	if len(column.Subscribers) != 1 {
		t.Fatalf("expected 1 subscriber, got %d", len(column.Subscribers))
	}
	if column.Subscribers[0].Name != "Victor Cooper" {
		t.Errorf("expected subscriber name 'Victor Cooper', got %q", column.Subscribers[0].Name)
	}
}

func TestCardColumn_Unmarshal_NoOnHold(t *testing.T) {
	data := []byte(`{
		"id": 100,
		"status": "active",
		"visible_to_clients": false,
		"created_at": "2024-01-15T09:31:00.000-06:00",
		"updated_at": "2024-01-20T14:45:00.000-06:00",
		"title": "Backlog",
		"inherits_status": true,
		"type": "Kanban::Column",
		"url": "https://3.basecampapi.com/1/buckets/2/card_tables/columns/100.json",
		"app_url": "https://3.basecamp.com/1/buckets/2/card_tables/columns/100",
		"bookmark_url": "https://3.basecampapi.com/1/my/bookmarks/100.json",
		"position": 0,
		"color": "white",
		"cards_count": 0,
		"comment_count": 0,
		"cards_url": "https://3.basecampapi.com/1/buckets/2/card_tables/lists/100/cards.json"
	}`)

	var column CardColumn
	if err := json.Unmarshal(data, &column); err != nil {
		t.Fatalf("failed to unmarshal: %v", err)
	}

	if column.OnHold != nil {
		t.Errorf("expected OnHold to be nil, got %+v", column.OnHold)
	}
}

func TestSubtask_UnmarshalCardStepFixture(t *testing.T) {
	data := loadCardsFixture(t, "step.json")

	var step Subtask
	if err := json.Unmarshal(data, &step); err != nil {
		t.Fatalf("failed to unmarshal step.json: %v", err)
	}

	if step.ID != 1069479360 {
		t.Errorf("expected ID 1069479360, got %d", step.ID)
	}
	if step.Title != "Set up OAuth providers" {
		t.Errorf("expected title 'Set up OAuth providers', got %q", step.Title)
	}
	if step.Type != "Kanban::Step" {
		t.Errorf("expected type 'Kanban::Step', got %q", step.Type)
	}
	if step.Position != 1 {
		t.Errorf("expected position 1, got %d", step.Position)
	}
	if step.DueOn != "2024-01-20" {
		t.Errorf("expected due_on '2024-01-20', got %q", step.DueOn)
	}
	if !step.Completed {
		t.Error("expected completed to be true")
	}
	if step.CompletedAt == nil {
		t.Fatal("expected CompletedAt to be non-nil")
	}

	// Verify parent (card)
	if step.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if step.Parent.ID != 1069479350 {
		t.Errorf("expected Parent.ID 1069479350, got %d", step.Parent.ID)
	}
	if step.Parent.Type != "Kanban::Card" {
		t.Errorf("expected Parent.Type 'Kanban::Card', got %q", step.Parent.Type)
	}

	// Verify completer
	if step.Completer == nil {
		t.Fatal("expected Completer to be non-nil")
	}
	if step.Completer.Name != "Annie Bryan" {
		t.Errorf("expected Completer.Name 'Annie Bryan', got %q", step.Completer.Name)
	}

	// Verify assignees
	if len(step.Assignees) != 1 {
		t.Fatalf("expected 1 assignee, got %d", len(step.Assignees))
	}
	if step.Assignees[0].Name != "Annie Bryan" {
		t.Errorf("expected assignee name 'Annie Bryan', got %q", step.Assignees[0].Name)
	}
}

func TestCreateCardRequest_Marshal(t *testing.T) {
	req := CreateCardRequest{
		Title:   "New feature card",
		Content: "<div>Description of the feature</div>",
		DueOn:   "2024-03-01",
		Notify:  true,
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateCardRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["title"] != "New feature card" {
		t.Errorf("unexpected title: %v", data["title"])
	}
	if data["content"] != "<div>Description of the feature</div>" {
		t.Errorf("unexpected content: %v", data["content"])
	}
	if data["due_on"] != "2024-03-01" {
		t.Errorf("unexpected due_on: %v", data["due_on"])
	}
	if data["notify"] != true {
		t.Errorf("unexpected notify: %v", data["notify"])
	}
}

func TestCreateCardRequest_MarshalMinimal(t *testing.T) {
	req := CreateCardRequest{
		Title: "Simple card",
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateCardRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["title"] != "Simple card" {
		t.Errorf("unexpected title: %v", data["title"])
	}
	if _, ok := data["content"]; ok {
		t.Error("expected content to be omitted")
	}
	if _, ok := data["due_on"]; ok {
		t.Error("expected due_on to be omitted")
	}
	if _, ok := data["notify"]; ok {
		t.Error("expected notify to be omitted")
	}
}

func TestUpdateCardRequest_Marshal(t *testing.T) {
	req := UpdateCardRequest{
		Title:       cardStrPtr("Updated title"),
		Content:     cardStrPtr("<div>Updated content</div>"),
		DueOn:       cardStrPtr("2024-04-01"),
		AssigneeIDs: []int64{1049715914, 1049715915},
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal UpdateCardRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["title"] != "Updated title" {
		t.Errorf("unexpected title: %v", data["title"])
	}
	if data["content"] != "<div>Updated content</div>" {
		t.Errorf("unexpected content: %v", data["content"])
	}
	if data["due_on"] != "2024-04-01" {
		t.Errorf("unexpected due_on: %v", data["due_on"])
	}

	assigneeIDs, ok := data["assignee_ids"].([]any)
	if !ok {
		t.Fatalf("expected assignee_ids to be an array, got %T", data["assignee_ids"])
	}
	if len(assigneeIDs) != 2 {
		t.Errorf("expected 2 assignee IDs, got %d", len(assigneeIDs))
	}
}

func TestMoveCardRequest_Marshal(t *testing.T) {
	req := MoveCardRequest{
		ColumnID: 1069479348,
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal MoveCardRequest: %v", err)
	}

	data, err := unmarshalCardsWithNumbers(out)
	if err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	columnID, _ := data["column_id"].(json.Number).Int64()
	if columnID != 1069479348 {
		t.Errorf("unexpected column_id: %v", data["column_id"])
	}
}

func TestCreateColumnRequest_Marshal(t *testing.T) {
	req := CreateColumnRequest{
		Title:       "Review",
		Description: "Cards ready for review",
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateColumnRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["title"] != "Review" {
		t.Errorf("unexpected title: %v", data["title"])
	}
	if data["description"] != "Cards ready for review" {
		t.Errorf("unexpected description: %v", data["description"])
	}
}

func TestSetColumnColorRequest_Marshal(t *testing.T) {
	req := SetColumnColorRequest{
		Color: "purple",
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal SetColumnColorRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["color"] != "purple" {
		t.Errorf("unexpected color: %v", data["color"])
	}
}

func TestMoveColumnRequest_Marshal(t *testing.T) {
	req := MoveColumnRequest{
		SourceID: 1069479347,
		TargetID: 1069479348,
		Position: 1,
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal MoveColumnRequest: %v", err)
	}

	data, err := unmarshalCardsWithNumbers(out)
	if err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	sourceID, _ := data["source_id"].(json.Number).Int64()
	if sourceID != 1069479347 {
		t.Errorf("unexpected source_id: %v", data["source_id"])
	}
	targetID, _ := data["target_id"].(json.Number).Int64()
	if targetID != 1069479348 {
		t.Errorf("unexpected target_id: %v", data["target_id"])
	}
	position, _ := data["position"].(json.Number).Int64()
	if position != 1 {
		t.Errorf("unexpected position: %v", data["position"])
	}
}

func TestCreateStepRequest_Marshal(t *testing.T) {
	req := CreateStepRequest{
		Title:       "Write tests",
		DueOn:       "2024-02-15",
		AssigneeIDs: []int64{1049715914, 1049715915},
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal CreateStepRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["title"] != "Write tests" {
		t.Errorf("unexpected title: %v", data["title"])
	}
	if data["due_on"] != "2024-02-15" {
		t.Errorf("unexpected due_on: %v", data["due_on"])
	}
	assigneeIDs, ok := data["assignee_ids"].([]any)
	if !ok || len(assigneeIDs) != 2 {
		t.Errorf("unexpected assignee_ids: %v", data["assignee_ids"])
	}
}

func TestUpdateStepRequest_Marshal(t *testing.T) {
	req := UpdateStepRequest{
		Title: "Updated step title",
		DueOn: Ptr("2024-02-20"),
	}

	out, err := json.Marshal(req)
	if err != nil {
		t.Fatalf("failed to marshal UpdateStepRequest: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["title"] != "Updated step title" {
		t.Errorf("unexpected title: %v", data["title"])
	}
	if data["due_on"] != "2024-02-20" {
		t.Errorf("unexpected due_on: %v", data["due_on"])
	}
	if _, ok := data["assignee_ids"]; ok {
		t.Error("expected assignee_ids to be omitted")
	}
}

// testCardStepsServer creates an httptest.Server and a CardStepsService wired to it.
func testCardStepsServer(t *testing.T, handler http.HandlerFunc) *CardStepsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.CardSteps()
}

func TestCardStepsService_Get(t *testing.T) {
	fixture := loadCardsFixture(t, "step.json")
	svc := testCardStepsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" {
			t.Errorf("expected GET, got %s", r.Method)
		}
		if r.URL.Path != "/99999/card_tables/steps/1069479360.json" {
			t.Errorf("unexpected path: %s", r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	step, err := svc.Get(context.Background(), 1069479360)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if step.ID != 1069479360 {
		t.Errorf("expected ID 1069479360, got %d", step.ID)
	}
	if step.Title != "Set up OAuth providers" {
		t.Errorf("expected title 'Set up OAuth providers', got %q", step.Title)
	}
	if step.Type != "Kanban::Step" {
		t.Errorf("expected type 'Kanban::Step', got %q", step.Type)
	}
	if !step.Completed {
		t.Error("expected completed to be true")
	}
	if step.Parent == nil || step.Parent.ID != 1069479350 {
		t.Error("expected Parent to be mapped")
	}
	if step.Completer == nil || step.Completer.Name != "Annie Bryan" {
		t.Error("expected Completer to be mapped")
	}
}

func TestCardStepsService_Get_NotFound(t *testing.T) {
	svc := testCardStepsServer(t, func(w http.ResponseWriter, r *http.Request) {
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

// testCardsServer creates an httptest.Server and a CardsService wired to it.
func testCardsServer(t *testing.T, handler http.HandlerFunc) *CardsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.Cards()
}

func TestCardsService_Get_Completion(t *testing.T) {
	svc := testCardsServer(t, serveJSON(withFixtureCompletion(t, loadCardsFixture(t, "get.json"))))
	card, err := svc.Get(context.Background(), 1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	assertFixtureCompletion(t, card.Completion, card.CompletedAt, card.Completer)

	svc = testCardsServer(t, serveJSON(loadCardsFixture(t, "get.json")))
	card, err = svc.Get(context.Background(), 1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	assertNoCompletion(t, card.Completion, card.CompletedAt, card.Completer)
}

// cardStrPtr is the presence-bearing test helper: UpdateCardRequest's scalars
// are pointers so a caller can distinguish "leave alone" from "set empty".
func cardStrPtr(v string) *string { return &v }

func TestCardsService_UpdateVerbatimPartial(t *testing.T) {
	fixture := loadCardsFixture(t, "get.json")
	var receivedBody map[string]any
	svc := testCardsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	_, err := svc.UpdateVerbatim(context.Background(), 12345, &UpdateCardRequest{
		Title: cardStrPtr("new title"),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if receivedBody["title"] != "new title" {
		t.Errorf("expected title 'new title', got %v", receivedBody["title"])
	}

	for _, field := range []string{"content", "due_on", "assignee_ids"} {
		if _, ok := receivedBody[field]; ok {
			t.Errorf("expected %q to be omitted from partial update, but it was present: %v", field, receivedBody[field])
		}
	}
}

func TestCardsService_UpdateVerbatimClearsAssignees(t *testing.T) {
	fixture := loadCardsFixture(t, "get.json")
	var receivedBody map[string]any
	svc := testCardsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	// An empty non-nil slice means "clear all assignees" — this must be sent
	// to the API as assignee_ids:[], not omitted.
	_, err := svc.UpdateVerbatim(context.Background(), 12345, &UpdateCardRequest{
		AssigneeIDs: []int64{},
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	ids, ok := receivedBody["assignee_ids"]
	if !ok {
		t.Fatal("expected assignee_ids to be present in request body, but it was omitted")
	}
	arr, ok := ids.([]any)
	if !ok {
		t.Fatalf("expected assignee_ids to be an array, got %T", ids)
	}
	if len(arr) != 0 {
		t.Errorf("expected empty assignee_ids array, got %v", arr)
	}
}

// Notify is a send directive: Update puts "notify": true on the wire beside
// the assignees it asks BC3 to notify, and leaves the key off entirely when
// the caller did not ask, so an assignment stays silent by default.
func TestCardsService_UpdateSendsNotifyOnlyWhenTrue(t *testing.T) {
	for _, tc := range []struct {
		name   string
		notify bool
	}{
		{"notify true", true},
		{"notify false", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			fixture := loadCardsFixture(t, "get.json")
			var receivedBody map[string]any
			svc := testCardsServer(t, func(w http.ResponseWriter, r *http.Request) {
				receivedBody = decodeRequestBody(t, r)
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(200)
				w.Write(fixture)
			})

			_, err := svc.Update(context.Background(), 12345, &UpdateCardRequest{
				AssigneeIDs: []int64{1049715913},
				Notify:      tc.notify,
			})
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}

			got, present := receivedBody["notify"]
			if tc.notify {
				if got != true {
					t.Errorf("expected notify true on the wire, got %v (present=%v)", got, present)
				}
			} else if present {
				t.Errorf("expected notify to be omitted, got %v", got)
			}
			if got := fmt.Sprint(receivedBody["assignee_ids"]); got != "[1049715913]" {
				t.Errorf("expected assignee_ids [1049715913], got %v", receivedBody["assignee_ids"])
			}
			for _, field := range []string{"title", "content", "due_on"} {
				if _, ok := receivedBody[field]; ok {
					t.Errorf("expected %q to stay off the wire, got %v", field, receivedBody[field])
				}
			}
		})
	}
}

func TestCardsService_CreateSendsAssigneesAndNotify(t *testing.T) {
	fixture := loadCardsFixture(t, "get.json")
	var receivedBody map[string]any
	svc := testCardsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(fixture)
	})

	_, err := svc.Create(context.Background(), 1069479338, &CreateCardRequest{
		Title:       "New card",
		AssigneeIDs: []int64{1049715913, 1049715914},
		Notify:      true,
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if got := fmt.Sprint(receivedBody["assignee_ids"]); got != "[1049715913 1049715914]" {
		t.Errorf("expected assignee_ids [1049715913 1049715914], got %v", receivedBody["assignee_ids"])
	}
	if receivedBody["notify"] != true {
		t.Errorf("expected notify true, got %v", receivedBody["notify"])
	}

	// Without assignees or notify, neither key reaches the wire.
	_, err = svc.Create(context.Background(), 1069479338, &CreateCardRequest{Title: "New card"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	for _, field := range []string{"assignee_ids", "notify"} {
		if _, ok := receivedBody[field]; ok {
			t.Errorf("expected %q to be omitted, got %v", field, receivedBody[field])
		}
	}
}

func TestCardsService_Assign(t *testing.T) {
	svc := testCardsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodPost || r.URL.Path != "/99999/card_tables/cards/42/assignments.json" {
			t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
		}
		var body map[string]any
		if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
			t.Errorf("decode body: %v", err)
		}
		if len(body) != 1 || body["assignee_id"] != "me" {
			t.Errorf("unexpected body: %v", body)
		}
		serveJSON(loadCardsFixture(t, "get.json"))(w, r)
	})

	card, err := svc.Assign(context.Background(), 42, "me")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if card.ID != 1069479350 || len(card.Assignees) == 0 {
		t.Errorf("expected the updated card with its assignees, got %+v", card)
	}
}

func TestCardsService_Assign_NotFound(t *testing.T) {
	svc := testCardsServer(t, func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusNotFound)
	})

	_, err := svc.Assign(context.Background(), 42, "7")
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeNotFound {
		t.Fatalf("expected not found, got %v", err)
	}
}

func TestCardsService_Assign_RequiresAnAssignee(t *testing.T) {
	svc := testCardsServer(t, func(http.ResponseWriter, *http.Request) {
		t.Error("expected no request")
	})

	_, err := svc.Assign(context.Background(), 42, "")
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
		t.Fatalf("expected a usage error, got %v", err)
	}
}

func TestCardStepsService_UpdateClearsAssignees(t *testing.T) {
	fixture := loadCardsFixture(t, "step.json")
	var receivedBody map[string]any
	svc := testCardStepsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	// An empty non-nil slice means "clear all assignees" — this must be sent
	// to the API as assignee_ids:[], not omitted.
	_, err := svc.Update(context.Background(), 12345, &UpdateStepRequest{
		AssigneeIDs: []int64{},
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	ids, ok := receivedBody["assignee_ids"]
	if !ok {
		t.Fatal("expected assignee_ids to be present in request body, but it was omitted")
	}
	arr, ok := ids.([]any)
	if !ok {
		t.Fatalf("expected assignee_ids to be an array, got %T", ids)
	}
	if len(arr) != 0 {
		t.Errorf("expected empty assignee_ids array, got %v", arr)
	}
}

// TestCardStepsService_UpdateClearsDueOn pins the presence-bearing DueOn added
// for basecamp/bc3#12521: a pointer to the empty string is an explicit clear
// and must reach the wire as "". Before the server became presence-aware this
// was inexpressible — an omitted due_on and a clear were the same request
// (basecamp/basecamp-cli#604).
func TestCardStepsService_UpdateClearsDueOn(t *testing.T) {
	fixture := loadCardsFixture(t, "step.json")
	var receivedBody map[string]any
	svc := testCardStepsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	_, err := svc.Update(context.Background(), 12345, &UpdateStepRequest{
		DueOn: Ptr(""),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	v, ok := receivedBody["due_on"]
	if !ok {
		t.Fatalf("due_on must be PRESENT as \"\" to clear; omission leaves it unchanged, got body %+v", receivedBody)
	}
	if v != "" {
		t.Errorf("due_on = %#v, want the empty string", v)
	}
}

func TestCardStepsService_Reposition_RejectsOutOfRange(t *testing.T) {
	svc := testCardStepsServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Error("an invalid position must not reach the wire")
	})

	// Build MaxInt32+1 at runtime: the constant expression math.MaxInt32+1
	// overflows int on 32-bit and would not compile there. Same shape as
	// TestTodolistsService_Reposition_PositionOutOfRange.
	overflowing := math.MaxInt32
	overflowing++
	for _, position := range []int{0, -1, overflowing} {
		err := svc.Reposition(context.Background(), 500, 10, position)
		apiErr, ok := errors.AsType[*Error](err)
		if !ok || apiErr.Code != CodeUsage {
			t.Errorf("position %d: expected usage error, got: %v", position, err)
		}
	}
}

// TestCardStepsService_UpdateLeavesDueOnAloneWhenNil pins the other half of the
// tri-state: nil must omit the key so BC3 leaves the date alone.
func TestCardStepsService_UpdateLeavesDueOnAloneWhenNil(t *testing.T) {
	fixture := loadCardsFixture(t, "step.json")
	var receivedBody map[string]any
	svc := testCardStepsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	_, err := svc.Update(context.Background(), 12345, &UpdateStepRequest{
		AssigneeIDs: []int64{1049715914},
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if v, ok := receivedBody["due_on"]; ok {
		t.Errorf("due_on must be absent when DueOn is nil, got %#v", v)
	}
	// An assignee-only body is a valid partial update since basecamp/bc3#12521;
	// it used to 400 because title was required.
	if _, ok := receivedBody["title"]; ok {
		t.Errorf("title must be absent when unaddressed, got %v", receivedBody["title"])
	}
}

func TestCardStepsService_UpdatePartial(t *testing.T) {
	fixture := loadCardsFixture(t, "step.json")
	var receivedBody map[string]any
	svc := testCardStepsServer(t, func(w http.ResponseWriter, r *http.Request) {
		receivedBody = decodeRequestBody(t, r)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	_, err := svc.Update(context.Background(), 12345, &UpdateStepRequest{
		Title: "new step",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if receivedBody["title"] != "new step" {
		t.Errorf("expected title 'new step', got %v", receivedBody["title"])
	}

	for _, field := range []string{"due_on", "assignee_ids"} {
		if _, ok := receivedBody[field]; ok {
			t.Errorf("expected %q to be omitted from partial update, but it was present: %v", field, receivedBody[field])
		}
	}
}

// testCardColumnsServer creates an httptest.Server and a CardColumnsService wired to it.
func testCardColumnsServer(t *testing.T, handler http.HandlerFunc) *CardColumnsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.CardColumns()
}

// Distinct bucketID/columnID — a future swap of the (bucketID, columnID) argument
// order would build a path with the IDs in the wrong slots and fail the assertion.
const (
	cardColumnsTestBucketID = int64(2085958499)
	cardColumnsTestColumnID = int64(1069479347)
)

func TestCardColumnsService_SetColor(t *testing.T) {
	fixture := loadCardsFixture(t, "column.json")
	wantPath := "/99999/buckets/2085958499/card_tables/columns/1069479347/color.json"

	var receivedBody map[string]any
	svc := testCardColumnsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "PUT" {
			t.Errorf("expected PUT, got %s", r.Method)
		}
		if r.URL.Path != wantPath {
			t.Errorf("path = %q, want %q", r.URL.Path, wantPath)
		}
		receivedBody = decodeRequestBody(t, r)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	column, err := svc.SetColor(context.Background(), cardColumnsTestBucketID, cardColumnsTestColumnID, "blue")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if column == nil || column.ID != cardColumnsTestColumnID {
		t.Fatalf("expected column ID %d, got %+v", cardColumnsTestColumnID, column)
	}
	if got := receivedBody["color"]; got != "blue" {
		t.Errorf("body color = %v, want \"blue\"", got)
	}
}

func TestCardColumnsService_EnableOnHold(t *testing.T) {
	fixture := loadCardsFixture(t, "column.json")
	wantPath := "/99999/buckets/2085958499/card_tables/columns/1069479347/on_hold.json"

	svc := testCardColumnsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "POST" {
			t.Errorf("expected POST, got %s", r.Method)
		}
		if r.URL.Path != wantPath {
			t.Errorf("path = %q, want %q", r.URL.Path, wantPath)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	column, err := svc.EnableOnHold(context.Background(), cardColumnsTestBucketID, cardColumnsTestColumnID)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if column == nil || column.ID != cardColumnsTestColumnID {
		t.Fatalf("expected column ID %d, got %+v", cardColumnsTestColumnID, column)
	}
}

func TestCardColumnsService_DisableOnHold(t *testing.T) {
	fixture := loadCardsFixture(t, "column.json")
	wantPath := "/99999/buckets/2085958499/card_tables/columns/1069479347/on_hold.json"

	svc := testCardColumnsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "DELETE" {
			t.Errorf("expected DELETE, got %s", r.Method)
		}
		if r.URL.Path != wantPath {
			t.Errorf("path = %q, want %q", r.URL.Path, wantPath)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	column, err := svc.DisableOnHold(context.Background(), cardColumnsTestBucketID, cardColumnsTestColumnID)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if column == nil || column.ID != cardColumnsTestColumnID {
		t.Fatalf("expected column ID %d, got %+v", cardColumnsTestColumnID, column)
	}
}

// --- presence-aware Update (#467, basecamp/bc3#12521) ------------------------
//
// BC3 used to build card_update_params as `{ due_on: nil }.merge(card_params)`,
// so a sparse PUT erased the due date and Update had to fetch first and resend
// the existing value. Since basecamp/bc3#12521 the JSON representation is
// presence-aware: an omitted key is left unchanged, an explicit "" clears. The
// preservation GET is gone; Update is a single PUT that sends exactly what the
// caller addressed.

// recordingCardsServer records every request (method + decoded body) so a test
// can assert on the whole exchange, not just the last request.
type recordedRequest struct {
	method string
	body   map[string]any
}

func recordingCardsServer(t *testing.T, recorded *[]recordedRequest, cardJSON []byte) *CardsService {
	t.Helper()
	return testCardsServer(t, func(w http.ResponseWriter, r *http.Request) {
		rec := recordedRequest{method: r.Method}
		if r.Method != http.MethodGet {
			rec.body = decodeRequestBody(t, r)
		}
		*recorded = append(*recorded, rec)

		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(cardJSON)
	})
}

func TestCardsService_UpdateSendsOnlyWhatTheCallerAddressed(t *testing.T) {
	// cards/get.json carries due_on 2024-02-01.
	fixture := loadCardsFixture(t, "get.json")
	var recorded []recordedRequest
	svc := recordingCardsServer(t, &recorded, fixture)

	_, err := svc.Update(context.Background(), 12345, &UpdateCardRequest{
		Title: cardStrPtr("new title"),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	// One PUT, no preservation GET: BC3 leaves an omitted key alone, so there is
	// nothing to read back and resend.
	if len(recorded) != 1 {
		t.Fatalf("expected exactly 1 request (no preservation GET), got %d: %+v", len(recorded), recorded)
	}
	if recorded[0].method != http.MethodPut {
		t.Errorf("expected a PUT, got %s", recorded[0].method)
	}
	if got := recorded[0].body["title"]; got != "new title" {
		t.Errorf("title = %v, want 'new title'", got)
	}
	// due_on must NOT be echoed back. Sending it would reintroduce the
	// read-modify-write race the GET's removal exists to eliminate.
	if v, ok := recorded[0].body["due_on"]; ok {
		t.Errorf("due_on must be absent when unaddressed, got %v", v)
	}
	// The caller said nothing about assignees. Resending them would run BC3's
	// reachable_people filter and could unassign someone who lost board access.
	if v, ok := recorded[0].body["assignee_ids"]; ok {
		t.Errorf("assignee_ids must be absent when unaddressed, got %v", v)
	}
	if v, ok := recorded[0].body["content"]; ok {
		t.Errorf("content must be absent when unaddressed, got %v", v)
	}
}

// TestCardsService_UnaddressedDueOnSurvivesAgainstPresenceAwareBC3 proves the
// omission is SAFE against the live server: a title-only update leaves the
// stored due date untouched without the SDK ever reading it back.
func TestCardsService_UnaddressedDueOnSurvivesAgainstPresenceAwareBC3(t *testing.T) {
	fixture := loadCardsFixture(t, "get.json")
	stored := "2024-02-01"
	svc := presenceAwareCardsServer(t, fixture, &stored)

	_, err := svc.Update(context.Background(), 12345, &UpdateCardRequest{
		Title: cardStrPtr("new title"),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if stored != "2024-02-01" {
		t.Errorf("a title-only update must not disturb the due date; server now holds %q", stored)
	}
}

func TestCardsService_UpdateExplicitClearSendsEmptyDueOn(t *testing.T) {
	fixture := loadCardsFixture(t, "get.json")
	var recorded []recordedRequest
	svc := recordingCardsServer(t, &recorded, fixture)

	// A pointer to the empty string is an explicit clear, and it goes on the
	// wire AS "" — BC3 blank-casts that to nil. Omission would NOT clear:
	// since basecamp/bc3#12521 an absent due_on means "leave it alone".
	_, err := svc.Update(context.Background(), 12345, &UpdateCardRequest{
		DueOn: cardStrPtr(""),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if len(recorded) != 1 {
		t.Fatalf("expected exactly 1 request (no GET needed for an explicit clear), got %d", len(recorded))
	}
	if recorded[0].method != http.MethodPut {
		t.Errorf("expected a PUT, got %s", recorded[0].method)
	}
	v, ok := recorded[0].body["due_on"]
	if !ok {
		t.Fatalf("due_on must be PRESENT as \"\" to clear; omission no-ops against presence-aware BC3, got body %+v", recorded[0].body)
	}
	if v != "" {
		t.Errorf("due_on must be the empty string to clear (never null — SPEC section 18), got %#v", v)
	}
}

// presenceAwareCardsServer models current BC3 (basecamp/bc3#12521) on the JSON
// representation: an omitted due_on is left UNCHANGED, and only an explicit ""
// or null clears it. It answers GETs with the card's live state, so a
// read-modify-write composite sees what it actually stored.
func presenceAwareCardsServer(t *testing.T, cardJSON []byte, dueOn *string) *CardsService {
	t.Helper()
	var card map[string]any
	if err := json.Unmarshal(cardJSON, &card); err != nil {
		t.Fatalf("failed to unmarshal card fixture: %v", err)
	}
	return testCardsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet {
			body := decodeRequestBody(t, r)
			if raw, present := body["due_on"]; present {
				// Explicit null or "" clears; any other value sets.
				if s, isStr := raw.(string); !isStr || s == "" {
					*dueOn = ""
				} else {
					*dueOn = s
				}
			}
			// Omitted => left unchanged. This is the whole point.
		}
		if *dueOn == "" {
			card["due_on"] = nil
		} else {
			card["due_on"] = *dueOn
		}
		out, err := json.Marshal(card)
		if err != nil {
			t.Fatalf("failed to marshal card: %v", err)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(out)
	})
}

// TestCardsService_ExplicitClearActuallyClearsAgainstPresenceAwareBC3 is the
// regression proof for basecamp/bc3#12521. Against a server that treats an
// omitted due_on as "unchanged", the previous omission encoding silently
// no-ops: the PUT succeeds and the date survives. Only "" clears.
func TestCardsService_ExplicitClearActuallyClearsAgainstPresenceAwareBC3(t *testing.T) {
	fixture := loadCardsFixture(t, "get.json")
	stored := "2024-02-01" // what cards/get.json carries
	svc := presenceAwareCardsServer(t, fixture, &stored)

	card, err := svc.Update(context.Background(), 12345, &UpdateCardRequest{
		DueOn: cardStrPtr(""),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if stored != "" {
		t.Errorf("explicit clear did not clear: server still holds due_on %q — the omission encoding no-ops against presence-aware BC3", stored)
	}
	if card.DueOn != "" {
		t.Errorf("expected the returned card to carry no due date, got %q", card.DueOn)
	}
}

func TestCardsService_UpdateExplicitDateSkipsTheFetch(t *testing.T) {
	fixture := loadCardsFixture(t, "get.json")
	var recorded []recordedRequest
	svc := recordingCardsServer(t, &recorded, fixture)

	_, err := svc.Update(context.Background(), 12345, &UpdateCardRequest{
		DueOn: cardStrPtr("2026-09-01"),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if len(recorded) != 1 {
		t.Fatalf("expected exactly 1 request when due_on is explicit, got %d", len(recorded))
	}
	if got := recorded[0].body["due_on"]; got != "2026-09-01" {
		t.Errorf("due_on = %v, want 2026-09-01", got)
	}
}

func TestCardsService_UpdateSendsExplicitEmptyContent(t *testing.T) {
	fixture := loadCardsFixture(t, "get.json")
	var recorded []recordedRequest
	svc := recordingCardsServer(t, &recorded, fixture)

	// Pointer-to-empty is a real value for content: it clears the body. It must
	// survive to the wire rather than being treated as "unset".
	_, err := svc.Update(context.Background(), 12345, &UpdateCardRequest{
		Content: cardStrPtr(""),
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	put := recorded[len(recorded)-1]
	v, ok := put.body["content"]
	if !ok {
		t.Fatal("content must be present when explicitly set to empty")
	}
	if v != "" {
		t.Errorf("content = %v, want the empty string", v)
	}
}

func TestCardsService_UpdateSendsExplicitEmptyAssignees(t *testing.T) {
	fixture := loadCardsFixture(t, "get.json")
	var recorded []recordedRequest
	svc := recordingCardsServer(t, &recorded, fixture)

	_, err := svc.Update(context.Background(), 12345, &UpdateCardRequest{
		AssigneeIDs: []int64{},
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	put := recorded[len(recorded)-1]
	ids, ok := put.body["assignee_ids"]
	if !ok {
		t.Fatal("an empty non-nil AssigneeIDs must be sent as assignee_ids:[] to clear")
	}
	if arr, isArr := ids.([]any); !isArr || len(arr) != 0 {
		t.Errorf("assignee_ids = %v, want []", ids)
	}
}

func TestCardColumnsService_Subscribe(t *testing.T) {
	wantPath := "/99999/card_tables/lists/1069479347/subscription.json"

	var requestedMethod, requestedPath string
	svc := testCardColumnsServer(t, func(w http.ResponseWriter, r *http.Request) {
		requestedMethod = r.Method
		requestedPath = r.URL.Path
		w.WriteHeader(204)
	})

	if err := svc.Subscribe(context.Background(), cardColumnsTestColumnID); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if requestedMethod != "POST" {
		t.Errorf("expected POST, got %s", requestedMethod)
	}
	if requestedPath != wantPath {
		t.Errorf("path = %q, want %q", requestedPath, wantPath)
	}
}

func TestCardColumnsService_Unsubscribe(t *testing.T) {
	wantPath := "/99999/card_tables/lists/1069479347/subscription.json"

	var requestedMethod, requestedPath string
	svc := testCardColumnsServer(t, func(w http.ResponseWriter, r *http.Request) {
		requestedMethod = r.Method
		requestedPath = r.URL.Path
		w.WriteHeader(204)
	})

	if err := svc.Unsubscribe(context.Background(), cardColumnsTestColumnID); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}

	if requestedMethod != "DELETE" {
		t.Errorf("expected DELETE, got %s", requestedMethod)
	}
	if requestedPath != wantPath {
		t.Errorf("path = %q, want %q", requestedPath, wantPath)
	}
}

func TestCardColumnsService_SubscribeError(t *testing.T) {
	svc := testCardColumnsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(404)
		w.Write([]byte(`{"error":"not found"}`))
	})

	err := svc.Subscribe(context.Background(), cardColumnsTestColumnID)
	if err == nil {
		t.Fatal("expected error, got nil")
	}
	apiErr, ok := err.(*Error)
	if !ok || apiErr.Code != CodeNotFound {
		t.Fatalf("expected not-found error, got %v", err)
	}
}

// TestCardColumnsService_MoveTargetsTheCardTable: bc3's column move takes the
// card table itself as target_id (Kanban::Moves::ColumnMove refuses any other
// destination with 422), so an unset TargetID defaults to the card table the
// move is posted to, and position is the 1-based slot among the columns.
func TestCardColumnsService_MoveTargetsTheCardTable(t *testing.T) {
	for _, tc := range []struct {
		name string
		req  *MoveColumnRequest
		want map[string]int64
	}{
		{"target defaults to the card table", &MoveColumnRequest{SourceID: 3, Position: 2}, map[string]int64{"source_id": 3, "target_id": 777, "position": 2}},
		{"explicit target is sent as given", &MoveColumnRequest{SourceID: 3, TargetID: 777, Position: 1}, map[string]int64{"source_id": 3, "target_id": 777, "position": 1}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var got map[string]any
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if r.Method != http.MethodPost || r.URL.Path != "/99999/card_tables/777/moves.json" {
					t.Errorf("unexpected request: %s %s", r.Method, r.URL.Path)
				}
				dec := json.NewDecoder(r.Body)
				dec.UseNumber()
				_ = dec.Decode(&got)
				w.WriteHeader(http.StatusNoContent)
			}))
			t.Cleanup(server.Close)

			cfg := DefaultConfig()
			cfg.BaseURL = server.URL
			client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
			if err := client.ForAccount("99999").CardColumns().Move(context.Background(), 777, tc.req); err != nil {
				t.Fatalf("Move failed: %v", err)
			}
			for key, want := range tc.want {
				n, ok := got[key].(json.Number)
				if !ok {
					t.Fatalf("%s missing from body %v", key, got)
				}
				if v, _ := n.Int64(); v != want {
					t.Errorf("%s = %d, want %d", key, v, want)
				}
			}
		})
	}
}

// A list's comment_count reaches CommentCount through the service, not just a
// direct decode. Basecamp never sends a column comments_count, so reading that
// key always answered zero.
func TestCardColumnsService_Get_CommentCount(t *testing.T) {
	fixture := loadCardsFixture(t, "column.json")
	svc := testCardColumnsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write(fixture)
	})

	column, err := svc.Get(context.Background(), cardColumnsTestColumnID)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if column.CommentCount != 3 {
		t.Errorf("CommentCount = %d, want the wire's comment_count 3", column.CommentCount)
	}
}

// A card carries both spellings, and each reaches its own field.
func TestCard_CommentCounts(t *testing.T) {
	card := cardFromGenerated(generated.Card{CommentCount: ptr(int32(2)), CommentsCount: ptr(int32(2))})
	if card.CommentCount != 2 || card.CommentsCount != 2 {
		t.Errorf("CommentCount, CommentsCount = %d, %d; want 2, 2", card.CommentCount, card.CommentsCount)
	}
}
