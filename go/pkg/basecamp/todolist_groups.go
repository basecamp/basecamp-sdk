package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"math"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// TodolistGroupListOptions specifies options for listing todolist groups.
type TodolistGroupListOptions struct {
	// Limit is the maximum number of todolist groups to return.
	// If 0, returns all. Use -1 for unlimited (same as 0).
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination.
	Page int
}

// TodolistGroup is a group inside a to-do list. It is an alias, not a
// separate type: BC3 has no group model at all. A group is a Todolist whose
// parent is a Todolist (Todolist#group?), there is no Todolist::Group class,
// and todolists/groups/{index,show}.json.jbuilder render the very same
// todolists/_todolist.json.jbuilder partial — so a group carries description
// and description_attachments like any list and reports Type "Todolist".
//
// The name is kept because TodolistGroupsService reads better with it, and
// because the group-scoped routes are real even though the shape is not. Every
// value here is a Todolist and can be passed anywhere one is expected.
//
// Discriminate structurally, never on Type:
//
//   - GroupsURL non-empty → a to-do list; Parent is a Todoset.
//   - GroupPositionURL non-empty → a group; Parent is a Todolist.
//
// See Todolist for the field documentation.
type TodolistGroup = Todolist

// CreateTodolistGroupRequest specifies the parameters for creating a todolist group.
type CreateTodolistGroupRequest struct {
	// Name is the group name (required).
	Name string `json:"name"`
	// Color is the group's color: white, red, orange, yellow, green, blue, aqua,
	// purple, gray, pink or brown. Empty creates a group without one; anything else
	// is a 422.
	Color string `json:"color,omitempty"`
}

// UpdateTodolistGroupRequest specifies the parameters for
// TodolistGroupsService.Update.
type UpdateTodolistGroupRequest struct {
	// Color is the group's color (required): one of the colors a create takes, or
	// Ptr("") to clear it. BC3 clears the color when a request doesn't carry one, so
	// nil is refused as a usage error; send the group's current color to keep it.
	Color *string `json:"color"`
	// Name renames the group, and erases its description. nil leaves both alone.
	// BC3 refuses a blank one.
	Name *string `json:"name,omitempty"`
}

// ReplaceTodolistGroupRequest specifies the new complete representation of a
// todolist group for TodolistGroupsService.Replace. Omitted fields are
// cleared server-side.
//
// A group is written through the polymorphic todolists endpoint, so BC3
// answers it with TodolistsController#update, which rebuilds the recordable
// from only the permitted params ({name, description}) — a group is just a
// Todolist whose parent is a Todolist, and it carries a description like any
// other. Omitting the description therefore erases it.
//
// Description round-trips: the response is the flat Todolist shape (#544), so
// the TodolistGroup that comes back carries the description that was written.
type ReplaceTodolistGroupRequest struct {
	// Name is the group name (required). It is always sent — the server
	// presence-validates it, so omitting it is a 422, not a preserve.
	Name string `json:"name"`
	// Description is an optional description (can include HTML). Omitting it
	// clears the group's description.
	Description string `json:"description,omitempty"`
}

// TodolistGroupListResult contains the results from listing todolist groups.
type TodolistGroupListResult struct {
	// Groups is the list of todolist groups returned.
	Groups []TodolistGroup `json:"groups"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// TodolistGroupsService handles todolist group operations.
type TodolistGroupsService struct {
	client *AccountClient
}

// NewTodolistGroupsService creates a new TodolistGroupsService.
func NewTodolistGroupsService(client *AccountClient) *TodolistGroupsService {
	return &TodolistGroupsService{client: client}
}

// List returns all groups in a todolist.
//
// Pagination options:
//   - Limit: maximum number of todolist groups to return (0 = all, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned TodolistGroupListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *TodolistGroupsService) List(ctx context.Context, todolistID int64, opts *TodolistGroupListOptions) (result *TodolistGroupListResult, err error) {
	op := OperationInfo{
		Service: "TodolistGroups", Operation: "List",
		ResourceType: "todolist_group", IsMutation: false,
		ResourceID: todolistID,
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
	resp, err := s.listFirst(ctx, todolistID, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	groups := []TodolistGroup{}
	if resp.JSON200 != nil {
		for _, gg := range *resp.JSON200 {
			groups = append(groups, todolistFromGenerated(gg))
		}
	}

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(groups), opts.Limit, resp.HTTPResponse)
		return &TodolistGroupListResult{Groups: groups[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = all (no limit)
	limit := 0
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(groups) >= limit {
		return &TodolistGroupListResult{Groups: groups[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(groups), limit)}}, nil
	}

	// Follow pagination via Link headers
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(groups), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gg generated.Todolist
		if err := json.Unmarshal(raw, &gg); err != nil {
			return nil, fmt.Errorf("failed to parse todolist group: %w", err)
		}
		groups = append(groups, todolistFromGenerated(gg))
	}

	return &TodolistGroupListResult{Groups: groups, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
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
func (s *TodolistGroupsService) ListPage(ctx context.Context, todolistID int64, opts *TodolistGroupListOptions, continuation string) (result *Page[TodolistGroup], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "TodolistGroups", Operation: "List",
		ResourceType: "todolist_group", IsMutation: false,
		ResourceID: todolistID,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []TodolistGroup, error) {
		resp, err := s.listFirst(ctx, todolistID, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, todolistFromGenerated), nil
	}, decodeList(todolistFromGenerated))
}

// listFirst sends the first request List and ListPage share and
// checks its status.
func (s *TodolistGroupsService) listFirst(ctx context.Context, todolistID int64, opts *TodolistGroupListOptions) (*generated.ListTodolistGroupsResponse, error) {
	var err error
	var params *generated.ListTodolistGroupsParams
	if opts != nil && opts.Page > 0 {
		var page *int32
		if page, err = pageParam(ctx, opts.Page); err != nil {
			return nil, err
		}
		params = &generated.ListTodolistGroupsParams{Page: page}
	}

	resp, err := s.client.parent.gen.ListTodolistGroupsWithResponse(ctx, s.client.accountID, todolistID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// Get returns a todolist group by ID.
func (s *TodolistGroupsService) Get(ctx context.Context, groupID int64) (result *TodolistGroup, err error) {
	op := OperationInfo{
		Service: "TodolistGroups", Operation: "Get",
		ResourceType: "todolist_group", IsMutation: false,
		ResourceID: groupID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// Groups are fetched via the todolists endpoint (polymorphic endpoint)
	resp, err := s.client.parent.gen.GetTodolistOrGroupWithResponse(ctx, s.client.accountID, groupID, nil)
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

	// One flat shape (#544): the group and the list are the same
	// generated.Todolist, so the generated parser's decode is the decode.
	group := todolistFromGenerated(*resp.JSON200)
	return &group, nil
}

// Create creates a new group in a todolist.
// Returns the created group.
func (s *TodolistGroupsService) Create(ctx context.Context, todolistID int64, req *CreateTodolistGroupRequest) (result *TodolistGroup, err error) {
	op := OperationInfo{
		Service: "TodolistGroups", Operation: "Create",
		ResourceType: "todolist_group", IsMutation: true,
		ResourceID: todolistID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req.Name == "" {
		err = ErrUsage("group name is required")
		return nil, err
	}

	body := generated.CreateTodolistGroupJSONRequestBody{
		Name:  req.Name,
		Color: omitzero(req.Color),
	}

	resp, err := s.client.parent.gen.CreateTodolistGroupWithResponse(ctx, s.client.accountID, todolistID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON201 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	group := todolistFromGenerated(*resp.JSON201)
	return &group, nil
}

// Update sets a group's color, and its name when the request carries one, on the
// group's own route. It is the only way to change a group's color. projectID and
// todolistID name the project and the to-do list that hold the group.
//
// It is one request, not a read-modify-write. With only a color, the group's name
// and description are left alone. With a name too, BC3 rebuilds the group from the
// name and erases its description, which this route can't carry: to rename a group
// and keep its description, use Todolists().Update with the group's ID, which
// never touches the color.
// Returns the updated group.
func (s *TodolistGroupsService) Update(ctx context.Context, projectID, todolistID, groupID int64, req *UpdateTodolistGroupRequest) (result *TodolistGroup, err error) {
	op := OperationInfo{
		Service: "TodolistGroups", Operation: "Update",
		ResourceType: "todolist_group", IsMutation: true,
		ProjectID: projectID, ResourceID: groupID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil {
		err = ErrUsage("update request is required")
		return nil, err
	}
	if req.Color == nil {
		err = ErrUsageHint("group color is required", "The server clears the color when a request doesn't carry one. Send the current color to keep it, or Ptr(\"\") to clear it.")
		return nil, err
	}

	body := generated.UpdateTodolistGroupJSONRequestBody{
		Color: *req.Color,
		Name:  req.Name,
	}

	resp, err := s.client.parent.gen.UpdateTodolistGroupWithResponse(ctx, s.client.accountID, projectID, todolistID, groupID, body)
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

	group := todolistFromGenerated(*resp.JSON200)
	return &group, nil
}

// Replace sends the request verbatim as the group's new complete
// representation — the server's native PUT semantics. No GET is issued, and
// any field omitted from the request is cleared server-side.
//
// Groups are written through the todolists endpoint (polymorphic endpoint),
// so BC3 answers with TodolistsController#update, which rebuilds the
// recordable from only the permitted params. A missing description therefore
// clears the group's description. Name is required.
//
// This service has no merge-safe write. Todolists().Update and
// Todolists().Edit already address this exact PUT /{accountId}/todolists/{id}
// route through the same projection, and preserve a group's {name, description}
// exactly as they do a list's; a second spelling here would exist in Go alone.
// Update on this service is something else: one request to the group's own
// route, the one that writes its color.
//
// Description is offered on the request because the wire body is shared with
// todolists and accepts it: without it a group replace would be
// unconditionally destructive with no caller recourse. It round-trips — the
// returned TodolistGroup carries the description back, because the response is
// the same flat Todolist shape.
// Returns the updated group.
func (s *TodolistGroupsService) Replace(ctx context.Context, groupID int64, req *ReplaceTodolistGroupRequest) (*TodolistGroup, error) {
	return s.replaceGroup(ctx, groupID, func() (generated.UpdateTodolistOrGroupJSONRequestBody, error) {
		if req == nil {
			return generated.UpdateTodolistOrGroupJSONRequestBody{}, ErrUsage("replace request is required")
		}
		if req.Name == "" {
			return generated.UpdateTodolistOrGroupJSONRequestBody{}, ErrUsage("group name is required")
		}
		body := generated.UpdateTodolistOrGroupJSONRequestBody{Name: req.Name}
		if req.Description != "" {
			body.Description = &req.Description
		}
		return body, nil
	})
}

// replaceGroup is the single transport for the UpdateTodolistOrGroup wire
// operation as TodolistGroupsService issues it. It pins the
// TodolistGroups.Replace hook identity; the envelope, the one generated-client
// call site, and the decode live in replaceTodolistOrGroup, shared with
// TodolistsService. Only the hook identity differs — since #544 both services
// project the same flat shape.
func (s *TodolistGroupsService) replaceGroup(ctx context.Context, groupID int64, buildBody func() (generated.UpdateTodolistOrGroupJSONRequestBody, error)) (*TodolistGroup, error) {
	op := OperationInfo{
		Service: "TodolistGroups", Operation: "Replace",
		ResourceType: "todolist_group", IsMutation: true,
		ResourceID: groupID,
	}

	gg, err := replaceTodolistOrGroup(ctx, s.client, op, groupID, buildBody)
	if err != nil {
		return nil, err
	}

	group := todolistFromGenerated(gg)
	return &group, nil
}

// RepositionTodolistGroupOptions specifies optional parameters for
// TodolistGroupsService.RepositionWithOptions.
type RepositionTodolistGroupOptions struct {
	// ParentID moves the group into another to-do list in the same project. BC3
	// answers 422 when it isn't one. nil leaves the group in its list. An
	// archived list answers success and moves nothing.
	ParentID *int64
}

// Reposition changes the position of a group within its todolist.
// position is 1-based (1 = first position).
func (s *TodolistGroupsService) Reposition(ctx context.Context, groupID int64, position int) error {
	return s.RepositionWithOptions(ctx, groupID, position, nil)
}

// RepositionWithOptions is Reposition with a choice of the to-do list the group
// moves into (ParentID). opts may be nil.
func (s *TodolistGroupsService) RepositionWithOptions(ctx context.Context, groupID int64, position int, opts *RepositionTodolistGroupOptions) (err error) {
	op := OperationInfo{
		Service: "TodolistGroups", Operation: "Reposition",
		ResourceType: "todolist_group", IsMutation: true,
		ResourceID: groupID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if position < 1 {
		err = ErrUsage("position must be at least 1")
		return err
	}
	if position > math.MaxInt32 {
		err = ErrUsage("position is out of range")
		return err
	}

	body := generated.RepositionTodolistGroupJSONRequestBody{
		Position: int32(position), // #nosec G115 -- bounded above by the MaxInt32 guard
	}
	if opts != nil {
		body.ParentId = opts.ParentID
	}

	resp, err := s.client.parent.gen.RepositionTodolistGroupWithResponse(ctx, s.client.accountID, groupID, body)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// UngroupOptions specifies optional parameters for Ungroup.
type UngroupOptions struct {
	// ParentID moves the to-dos into another to-do list, or a group, in the
	// same project instead of the list that holds the group. BC3 answers 404
	// when it names neither. Zero leaves them in the holding list.
	ParentID int64
}

// Ungroup dissolves a todolist group: its to-dos move into the list that
// holds it (or the one opts.ParentID names), and the now-empty group is
// trashed. A group that still has comments is left in place, emptied, rather
// than trashed. It always sends ungroup=true; without it the same route would
// archive the group with its to-dos still in it. opts may be nil.
func (s *TodolistGroupsService) Ungroup(ctx context.Context, todolistID, groupID int64, opts *UngroupOptions) (err error) {
	op := OperationInfo{
		Service: "TodolistGroups", Operation: "Ungroup",
		ResourceType: "todolist_group", IsMutation: true,
		ResourceID: groupID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	var params *generated.UngroupTodolistGroupParams
	if opts != nil && opts.ParentID != 0 {
		params = &generated.UngroupTodolistGroupParams{ParentId: &opts.ParentID}
	}
	resp, err := s.client.parent.gen.UngroupTodolistGroupWithResponse(ctx, s.client.accountID, todolistID, groupID, params)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Trash moves a todolist group to the trash.
// Trashed groups can be recovered from the trash.
func (s *TodolistGroupsService) Trash(ctx context.Context, groupID int64) (err error) {
	op := OperationInfo{
		Service: "TodolistGroups", Operation: "Trash",
		ResourceType: "todolist_group", IsMutation: true,
		ResourceID: groupID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.TrashRecordingWithResponse(ctx, s.client.accountID, groupID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}
