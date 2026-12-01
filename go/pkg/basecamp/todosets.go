package basecamp

import (
	"context"
	"fmt"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// Todoset represents a Basecamp todoset (container for todolists in a project).
// Each project has exactly one todoset in its dock.
type Todoset struct {
	ID               int64     `json:"id"`
	Status           string    `json:"status"`
	VisibleToClients bool      `json:"visible_to_clients"`
	CreatedAt        time.Time `json:"created_at"`
	UpdatedAt        time.Time `json:"updated_at"`
	Title            string    `json:"title"`
	InheritsStatus   bool      `json:"inherits_status"`
	Type             string    `json:"type"`
	URL              string    `json:"url"`
	AppURL           string    `json:"app_url"`
	BookmarkURL      string    `json:"bookmark_url"`
	Position         *int      `json:"position,omitempty"`
	Bucket           *Bucket   `json:"bucket,omitempty"`
	Creator          *Person   `json:"creator,omitempty"`
	Name             string    `json:"name"`
	TodolistsCount   int       `json:"todolists_count"`
	TodolistsURL     string    `json:"todolists_url"`
	CompletedRatio   string    `json:"completed_ratio"`
	Completed        bool      `json:"completed"`
	AppTodolistsURL  string    `json:"app_todolists_url"`
	// BC5 additions: total + completed counts and the top-level todos URLs.
	TodosCount               int    `json:"todos_count,omitempty"`
	CompletedLooseTodosCount int    `json:"completed_loose_todos_count,omitempty"`
	TodosURL                 string `json:"todos_url,omitempty"`
	AppTodosURL              string `json:"app_todos_url,omitempty"`
	// CanMove and CanSharePublicly say what the current user can do from the
	// to-do set's menu in Basecamp. Reported only by GetTodoset; nil means
	// "not reported", not "no".
	CanMove          *bool `json:"can_move,omitempty"`
	CanSharePublicly *bool `json:"can_share_publicly,omitempty"`
	// ArchivedTodosCount counts loose to-dos archived in the set, and
	// ArchivedTodolistsCount the to-do lists archived in it.
	ArchivedTodosCount     *int32 `json:"archived_todos_count,omitempty"`
	ArchivedTodolistsCount *int32 `json:"archived_todolists_count,omitempty"`
}

// TodosetsService handles todoset operations.
type TodosetsService struct {
	client *AccountClient
}

// NewTodosetsService creates a new TodosetsService.
func NewTodosetsService(client *AccountClient) *TodosetsService {
	return &TodosetsService{client: client}
}

// Get returns a todoset by ID.
func (s *TodosetsService) Get(ctx context.Context, todosetID int64) (result *Todoset, err error) {
	op := OperationInfo{
		Service: "Todosets", Operation: "Get",
		ResourceType: "todoset", IsMutation: false,
		ResourceID: todosetID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetTodosetWithResponse(ctx, s.client.accountID, todosetID)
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

	todoset := todosetFromGenerated(*resp.JSON200)
	return &todoset, nil
}

// todosetFromGenerated converts a generated Todoset to our clean Todoset type.
func todosetFromGenerated(gts generated.Todoset) Todoset {
	ts := Todoset{
		Status:           gts.Status,
		VisibleToClients: gts.VisibleToClients,
		Title:            gts.Title,
		InheritsStatus:   gts.InheritsStatus,
		Type:             gts.Type,
		URL:              gts.Url,
		AppURL:           gts.AppUrl,
		BookmarkURL:      deref(gts.BookmarkUrl),
		Name:             gts.Name,
		TodolistsCount:   int(deref(gts.TodolistsCount)),
		TodolistsURL:     deref(gts.TodolistsUrl),
		CompletedRatio:   deref(gts.CompletedRatio),
		Completed:        deref(gts.Completed),
		AppTodolistsURL:  deref(gts.AppTodolistsUrl),
		// BC5 forward-compat fields.
		TodosCount:               int(deref(gts.TodosCount)),
		CompletedLooseTodosCount: int(deref(gts.CompletedLooseTodosCount)),
		TodosURL:                 deref(gts.TodosUrl),
		AppTodosURL:              deref(gts.AppTodosUrl),
		CreatedAt:                gts.CreatedAt,
		UpdatedAt:                gts.UpdatedAt,
	}

	if gts.Id != 0 {
		ts.ID = gts.Id
	}

	if gts.Position != nil {
		pos := int(*gts.Position)
		ts.Position = &pos
	}

	// Convert nested types
	if gts.Bucket.Id != 0 || gts.Bucket.Name != "" {
		ts.Bucket = &Bucket{
			ID:   gts.Bucket.Id,
			Name: gts.Bucket.Name,
			Type: gts.Bucket.Type,
		}
	}

	if gts.Creator.Id != 0 || gts.Creator.Name != "" {
		creator := personFromGenerated(gts.Creator)
		ts.Creator = &creator
	}

	ts.CanMove = gts.CanMove
	ts.CanSharePublicly = gts.CanSharePublicly
	ts.ArchivedTodosCount = gts.ArchivedTodosCount
	ts.ArchivedTodolistsCount = gts.ArchivedTodolistsCount

	return ts
}
