package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// MyAssignment represents a single assignment item.
type MyAssignment struct {
	ID                  int64                  `json:"id"`
	Type                string                 `json:"type,omitempty"`
	Content             string                 `json:"content,omitempty"`
	Completed           bool                   `json:"completed,omitempty"`
	HasDescription      bool                   `json:"has_description,omitempty"`
	DueOn               string                 `json:"due_on,omitempty"`
	StartsOn            string                 `json:"starts_on,omitempty"`
	CommentsCount       int32                  `json:"comments_count,omitempty"`
	AppURL              string                 `json:"app_url,omitempty"`
	Assignees           []MyAssignmentAssignee `json:"assignees,omitzero"`
	Bucket              MyAssignmentBucket     `json:"bucket,omitempty"`
	Parent              MyAssignmentParent     `json:"parent,omitempty"`
	Children            []MyAssignment         `json:"children,omitzero"`
	PriorityRecordingID *int64                 `json:"priority_recording_id,omitempty"`
}

// MyAssignmentAssignee represents an assignee on an assignment.
type MyAssignmentAssignee struct {
	ID        int64  `json:"id"`
	Name      string `json:"name,omitempty"`
	AvatarURL string `json:"avatar_url,omitempty"`
}

// MyAssignmentBucket represents the project bucket for an assignment.
type MyAssignmentBucket struct {
	ID     int64  `json:"id"`
	Name   string `json:"name,omitempty"`
	AppURL string `json:"app_url,omitempty"`
}

// MyAssignmentParent represents the parent of an assignment.
type MyAssignmentParent struct {
	ID     int64  `json:"id"`
	Title  string `json:"title,omitempty"`
	AppURL string `json:"app_url,omitempty"`
}

// MyAssignmentsResult contains priorities and non-priority assignments.
type MyAssignmentsResult struct {
	Priorities    []MyAssignment `json:"priorities,omitzero"`
	NonPriorities []MyAssignment `json:"non_priorities,omitzero"`
}

// MyAssignmentProject is one project's slice of a by-project list
// (AssignmentsByProject, AssigningsByProject). The same project can come again
// at the start of the next page with the rest of its lists: merge by ID.
type MyAssignmentProject struct {
	ID     int64  `json:"id"`
	Name   string `json:"name"`
	AppURL string `json:"app_url"`
	// Starred reports whether the current user starred the project. It is
	// always false for an agent.
	Starred bool                      `json:"starred"`
	Lists   []MyAssignmentProjectList `json:"lists"`
}

// MyAssignmentProjectList is one list's slice of a project's assignments. The
// same list can come again at the start of the next page with the rest of its
// assignments: merge by ID, not by Title.
type MyAssignmentProjectList struct {
	ID int64 `json:"id"`
	// Type is what ID is: a to-do list or group (Todolist), the to-do set for
	// to-dos outside any list (Todoset), a card table column (Kanban::Triage,
	// Kanban::NotNowColumn, Kanban::Column, Kanban::DoneColumn) or a column's on
	// hold section (Kanban::OnHold).
	Type RecordingType `json:"type"`
	// Title is the heading My Tasks shows: "List", "List: Group" or
	// "Card table: Column".
	Title       string         `json:"title"`
	AppURL      string         `json:"app_url"`
	Assignments []MyAssignment `json:"assignments"`
}

// MyAssignmentListOptions specifies options for the paginated assignment lists
// that take no page number.
type MyAssignmentListOptions struct {
	// Limit is the maximum number of entries to return: projects from the
	// by-project lists, assignments from the others. If 0 (default), returns
	// every entry.
	Limit int
}

// MyCompletedAssigningsOptions specifies options for CompletedAssignings.
type MyCompletedAssigningsOptions struct {
	// Limit is the maximum number of assignments to return.
	// If 0 (default), returns every assignment.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page. Use 0 to paginate through all results up to
	// Limit.
	Page int32
}

// MyAssignmentProjectsResult contains the results from AssignmentsByProject
// and AssigningsByProject.
type MyAssignmentProjectsResult struct {
	// Projects is every page's entries in the order they came. A project can
	// repeat: merge by ID.
	Projects []MyAssignmentProject `json:"projects"`
	// Meta contains pagination metadata. Basecamp sends no total count for
	// these lists, so TotalCount is 0.
	Meta ListMeta `json:"meta"`
}

// MyAssignmentListResult contains the results from OverdueAssignings,
// CompletedAssignings and CompletedAssignments.
type MyAssignmentListResult struct {
	Assignments []MyAssignment `json:"assignments"`
	// Meta contains pagination metadata. TotalCount is 0 from
	// OverdueAssignings, for which Basecamp sends no total count.
	Meta ListMeta `json:"meta"`
}

// MyAssignmentsService handles assignment operations for the current user.
type MyAssignmentsService struct {
	client *AccountClient
}

// NewMyAssignmentsService creates a new MyAssignmentsService.
func NewMyAssignmentsService(client *AccountClient) *MyAssignmentsService {
	return &MyAssignmentsService{client: client}
}

// Get returns active assignments (priorities and non-priorities) for the current user.
func (s *MyAssignmentsService) Get(ctx context.Context) (result *MyAssignmentsResult, err error) {
	op := OperationInfo{
		Service: "MyAssignments", Operation: "Get",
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

	resp, err := s.client.parent.gen.GetMyAssignmentsWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	var assignments MyAssignmentsResult
	if err = json.Unmarshal(resp.Body, &assignments); err != nil {
		return nil, fmt.Errorf("failed to parse assignments: %w", err)
	}

	return &assignments, nil
}

// Completed returns every completed assignment for the current user in one
// request. CompletedAssignments reads the same list a page at a time.
func (s *MyAssignmentsService) Completed(ctx context.Context) (result []MyAssignment, err error) {
	op := OperationInfo{
		Service: "MyAssignments", Operation: "Completed",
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

	resp, err := s.client.parent.gen.GetMyCompletedAssignmentsWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	var assignments []MyAssignment
	if err = json.Unmarshal(resp.Body, &assignments); err != nil {
		return nil, fmt.Errorf("failed to parse completed assignments: %w", err)
	}

	return assignments, nil
}

// AssignmentsByProject returns the current user's active assignments that
// aren't in Up Next, grouped by project, then by list, as the My Tasks page
// shows them.
//
// A project can repeat: Basecamp cuts pages by assignments, so a page can end
// inside a project, or inside one of its lists, and the next page starts with
// the same IDs. The entries come back as Basecamp sent them: merge projects by
// ID, then each project's lists by ID.
//
// Auto-paginates via Link headers. Their page is an opaque cursor, not a
// number, so there is no page to ask for: read one page at a time with
// AssignmentsByProjectPage. opts.Limit caps the project entries (0 = all).
func (s *MyAssignmentsService) AssignmentsByProject(ctx context.Context, opts *MyAssignmentListOptions) (result *MyAssignmentProjectsResult, err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "AssignmentsByProject",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)

	// First page: the same request AssignmentsByProjectPage sends.
	//nolint:bodyclose // the *First method returns a generated *WithResponse result's response, whose body its parser has already read and closed.
	httpResp, first, err := s.assignmentsByProjectFirst(ctx)
	if err != nil {
		return nil, err
	}
	items, meta, err := walkMyAssignments(ctx, s.client.parent, httpResp, first, opts.limit(), false)
	if err != nil {
		return nil, err
	}
	return &MyAssignmentProjectsResult{Projects: items, Meta: meta}, nil
}

// AssignmentsByProjectPage returns one page of what AssignmentsByProject walks: exactly one
// request, that page's entries, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: AssignmentsByProject's first request.
// opts is unused: it is taken only so a caller switches from AssignmentsByProject
// by adding Page, and its Limit does not apply.
// A non-empty continuation (a previous Page.Next) wins: it is sent verbatim
// with its own query. A continuation that is not an absolute URL on the
// client's base-URL origin, or whose path is not the one this call builds,
// fails with a usage error before any request.
func (s *MyAssignmentsService) AssignmentsByProjectPage(ctx context.Context, opts *MyAssignmentListOptions, continuation string) (result *Page[MyAssignmentProject], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "AssignmentsByProject",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []MyAssignmentProject, error) {
		return s.assignmentsByProjectFirst(ctx)
	}, decodeMyAssignmentList[MyAssignmentProject])
}

// assignmentsByProjectFirst sends the first request AssignmentsByProject and
// AssignmentsByProjectPage share, checks its status and decodes its body.
func (s *MyAssignmentsService) assignmentsByProjectFirst(ctx context.Context) (*http.Response, []MyAssignmentProject, error) {
	resp, err := s.client.parent.gen.ListMyAssignmentsByProjectWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, nil, err
	}
	items, err := decodeMyAssignmentList[MyAssignmentProject](resp.Body)
	return resp.HTTPResponse, items, err
}

// AssigningsByProject returns the active assignments the current user gave to
// other people, grouped by project, then by list.
//
// A project can repeat, as in AssignmentsByProject: merge projects by ID, then
// each project's lists by ID.
//
// Auto-paginates via Link headers. Their page is an opaque cursor, not a
// number, so there is no page to ask for: read one page at a time with
// AssigningsByProjectPage. opts.Limit caps the project entries (0 = all).
func (s *MyAssignmentsService) AssigningsByProject(ctx context.Context, opts *MyAssignmentListOptions) (result *MyAssignmentProjectsResult, err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "AssigningsByProject",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)

	// First page: the same request AssigningsByProjectPage sends.
	//nolint:bodyclose // the *First method returns a generated *WithResponse result's response, whose body its parser has already read and closed.
	httpResp, first, err := s.assigningsByProjectFirst(ctx)
	if err != nil {
		return nil, err
	}
	items, meta, err := walkMyAssignments(ctx, s.client.parent, httpResp, first, opts.limit(), false)
	if err != nil {
		return nil, err
	}
	return &MyAssignmentProjectsResult{Projects: items, Meta: meta}, nil
}

// AssigningsByProjectPage returns one page of what AssigningsByProject walks: exactly one
// request, that page's entries, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: AssigningsByProject's first request.
// opts is unused: it is taken only so a caller switches from AssigningsByProject
// by adding Page, and its Limit does not apply.
// A non-empty continuation (a previous Page.Next) wins: it is sent verbatim
// with its own query. A continuation that is not an absolute URL on the
// client's base-URL origin, or whose path is not the one this call builds,
// fails with a usage error before any request.
func (s *MyAssignmentsService) AssigningsByProjectPage(ctx context.Context, opts *MyAssignmentListOptions, continuation string) (result *Page[MyAssignmentProject], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "AssigningsByProject",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []MyAssignmentProject, error) {
		return s.assigningsByProjectFirst(ctx)
	}, decodeMyAssignmentList[MyAssignmentProject])
}

// assigningsByProjectFirst sends the first request AssigningsByProject and
// AssigningsByProjectPage share, checks its status and decodes its body.
func (s *MyAssignmentsService) assigningsByProjectFirst(ctx context.Context) (*http.Response, []MyAssignmentProject, error) {
	resp, err := s.client.parent.gen.ListMyAssigningsByProjectWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, nil, err
	}
	items, err := decodeMyAssignmentList[MyAssignmentProject](resp.Body)
	return resp.HTTPResponse, items, err
}

// OverdueAssignings returns the overdue assignments the current user gave to
// other people.
//
// When assignments are completed or rescheduled between two page requests, the
// next page can list one again: tell them apart by ID.
//
// Auto-paginates via Link headers. Their page is an opaque cursor, not a
// number, so there is no page to ask for: read one page at a time with
// OverdueAssigningsPage. opts.Limit caps the assignments (0 = all).
func (s *MyAssignmentsService) OverdueAssignings(ctx context.Context, opts *MyAssignmentListOptions) (result *MyAssignmentListResult, err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "OverdueAssignings",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)

	// First page: the same request OverdueAssigningsPage sends.
	//nolint:bodyclose // the *First method returns a generated *WithResponse result's response, whose body its parser has already read and closed.
	httpResp, first, err := s.overdueAssigningsFirst(ctx)
	if err != nil {
		return nil, err
	}
	items, meta, err := walkMyAssignments(ctx, s.client.parent, httpResp, first, opts.limit(), false)
	if err != nil {
		return nil, err
	}
	return &MyAssignmentListResult{Assignments: items, Meta: meta}, nil
}

// OverdueAssigningsPage returns one page of what OverdueAssignings walks: exactly one
// request, that page's entries, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: OverdueAssignings's first request.
// opts is unused: it is taken only so a caller switches from OverdueAssignings
// by adding Page, and its Limit does not apply.
// A non-empty continuation (a previous Page.Next) wins: it is sent verbatim
// with its own query. A continuation that is not an absolute URL on the
// client's base-URL origin, or whose path is not the one this call builds,
// fails with a usage error before any request.
func (s *MyAssignmentsService) OverdueAssigningsPage(ctx context.Context, opts *MyAssignmentListOptions, continuation string) (result *Page[MyAssignment], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "OverdueAssignings",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []MyAssignment, error) {
		return s.overdueAssigningsFirst(ctx)
	}, decodeMyAssignmentList[MyAssignment])
}

// overdueAssigningsFirst sends the first request OverdueAssignings and
// OverdueAssigningsPage share, checks its status and decodes its body.
func (s *MyAssignmentsService) overdueAssigningsFirst(ctx context.Context) (*http.Response, []MyAssignment, error) {
	resp, err := s.client.parent.gen.ListMyOverdueAssigningsWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, nil, err
	}
	items, err := decodeMyAssignmentList[MyAssignment](resp.Body)
	return resp.HTTPResponse, items, err
}

// CompletedAssignings returns the completed assignments the current user gave
// to other people, most recently completed first.
//
// Auto-paginates via Link headers. opts.Page, if positive, reads only that
// page; opts.Limit caps the assignments (0 = all).
func (s *MyAssignmentsService) CompletedAssignings(ctx context.Context, opts *MyCompletedAssigningsOptions) (result *MyAssignmentListResult, err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "CompletedAssignings",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)

	// First page: the same request CompletedAssigningsPage sends.
	//nolint:bodyclose // the *First method returns a generated *WithResponse result's response, whose body its parser has already read and closed.
	httpResp, first, err := s.completedAssigningsFirst(ctx, opts.page())
	if err != nil {
		return nil, err
	}
	items, meta, err := walkMyAssignments(ctx, s.client.parent, httpResp, first, opts.limit(), opts.page() > 0)
	if err != nil {
		return nil, err
	}
	return &MyAssignmentListResult{Assignments: items, Meta: meta}, nil
}

// CompletedAssigningsPage returns one page of what CompletedAssignings walks: exactly one
// request, that page's entries, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: CompletedAssignings's first request.
// A positive opts.Page picks another first page; opts.Limit does not apply.
// A non-empty continuation (a previous Page.Next) wins: it is sent verbatim
// with its own query. A continuation that is not an absolute URL on the
// client's base-URL origin, or whose path is not the one this call builds,
// fails with a usage error before any request.
func (s *MyAssignmentsService) CompletedAssigningsPage(ctx context.Context, opts *MyCompletedAssigningsOptions, continuation string) (result *Page[MyAssignment], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "CompletedAssignings",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []MyAssignment, error) {
		return s.completedAssigningsFirst(ctx, opts.page())
	}, decodeMyAssignmentList[MyAssignment])
}

// completedAssigningsFirst sends the first request CompletedAssignings and
// CompletedAssigningsPage share, checks its status and decodes its body.
func (s *MyAssignmentsService) completedAssigningsFirst(ctx context.Context, page int32) (*http.Response, []MyAssignment, error) {
	var params *generated.ListMyCompletedAssigningsParams
	if page > 0 {
		params = &generated.ListMyCompletedAssigningsParams{Page: &page}
	}
	resp, err := s.client.parent.gen.ListMyCompletedAssigningsWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, nil, err
	}
	items, err := decodeMyAssignmentList[MyAssignment](resp.Body)
	return resp.HTTPResponse, items, err
}

// CompletedAssignments returns the current user's completed assignments, most
// recently completed first, a page at a time. Completed reads the same list in
// one request.
//
// Auto-paginates via Link headers. opts.Limit caps the assignments (0 = all).
// Read one page at a time with CompletedAssignmentsPage.
func (s *MyAssignmentsService) CompletedAssignments(ctx context.Context, opts *MyAssignmentListOptions) (result *MyAssignmentListResult, err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "CompletedAssignments",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)

	// First page: the same request CompletedAssignmentsPage sends.
	//nolint:bodyclose // the *First method returns a generated *WithResponse result's response, whose body its parser has already read and closed.
	httpResp, first, err := s.completedAssignmentsFirst(ctx)
	if err != nil {
		return nil, err
	}
	items, meta, err := walkMyAssignments(ctx, s.client.parent, httpResp, first, opts.limit(), false)
	if err != nil {
		return nil, err
	}
	return &MyAssignmentListResult{Assignments: items, Meta: meta}, nil
}

// CompletedAssignmentsPage returns one page of what CompletedAssignments walks: exactly one
// request, that page's entries, and a continuation for the page after it (SPEC
// §8 "Single-Page Reads").
//
// An empty continuation reads the first page: CompletedAssignments's first request.
// opts is unused: it is taken only so a caller switches from CompletedAssignments
// by adding Page, and its Limit does not apply.
// A non-empty continuation (a previous Page.Next) wins: it is sent verbatim
// with its own query. A continuation that is not an absolute URL on the
// client's base-URL origin, or whose path is not the one this call builds,
// fails with a usage error before any request.
func (s *MyAssignmentsService) CompletedAssignmentsPage(ctx context.Context, opts *MyAssignmentListOptions, continuation string) (result *Page[MyAssignment], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "MyAssignments", Operation: "CompletedAssignments",
		ResourceType: "my_assignment", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []MyAssignment, error) {
		return s.completedAssignmentsFirst(ctx)
	}, decodeMyAssignmentList[MyAssignment])
}

// completedAssignmentsFirst sends the first request CompletedAssignments and
// CompletedAssignmentsPage share, checks its status and decodes its body.
func (s *MyAssignmentsService) completedAssignmentsFirst(ctx context.Context) (*http.Response, []MyAssignment, error) {
	resp, err := s.client.parent.gen.ListMyCompletedAssignmentsWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, nil, err
	}
	items, err := decodeMyAssignmentList[MyAssignment](resp.Body)
	return resp.HTTPResponse, items, err
}

func (o *MyAssignmentListOptions) limit() int {
	if o == nil {
		return 0
	}
	return o.Limit
}

func (o *MyCompletedAssigningsOptions) limit() int {
	if o == nil {
		return 0
	}
	return o.Limit
}

func (o *MyCompletedAssigningsOptions) page() int32 {
	if o == nil {
		return 0
	}
	return o.Page
}

// walkMyAssignments returns a list's entries after its first response: the
// first page alone for a pinned page, else every page the Link headers name, up
// to limit (0 = all).
func walkMyAssignments[T any](ctx context.Context, c *Client, httpResp *http.Response, first []T, limit int, pinned bool) ([]T, ListMeta, error) {
	meta := ListMeta{TotalCount: parseTotalCount(httpResp)}
	if pinned {
		keep, truncated := pageCap(len(first), limit, httpResp)
		meta.Truncated = truncated
		return first[:keep], meta, nil
	}
	if limit > 0 && len(first) >= limit {
		meta.Truncated = isFirstPageTruncated(httpResp, len(first), limit)
		return first[:limit], meta, nil
	}

	rawMore, truncated, err := c.followPagination(ctx, httpResp, len(first), limit)
	if err != nil {
		return nil, meta, err
	}
	meta.Truncated = truncated
	items := first
	for _, raw := range rawMore {
		var item T
		if err := json.Unmarshal(raw, &item); err != nil {
			return nil, meta, fmt.Errorf("failed to parse assignments: %w", err)
		}
		items = append(items, item)
	}
	return items, meta, nil
}

// decodeMyAssignmentList decodes one page's bare array. The result is never nil.
func decodeMyAssignmentList[T any](data []byte) ([]T, error) {
	items := []T{}
	if err := json.Unmarshal(data, &items); err != nil {
		return nil, fmt.Errorf("failed to parse assignments: %w", err)
	}
	if items == nil {
		items = []T{}
	}
	return items, nil
}

// Due returns due assignments for the current user, optionally filtered by scope.
// Valid scope values: overdue, due_today, due_tomorrow, due_later_this_week, due_next_week, due_later.
func (s *MyAssignmentsService) Due(ctx context.Context, scope string) (result []MyAssignment, err error) {
	op := OperationInfo{
		Service: "MyAssignments", Operation: "Due",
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

	var params *generated.GetMyDueAssignmentsParams
	if scope != "" {
		params = &generated.GetMyDueAssignmentsParams{
			Scope: &scope,
		}
	}

	resp, err := s.client.parent.gen.GetMyDueAssignmentsWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	var assignments []MyAssignment
	if err = json.Unmarshal(resp.Body, &assignments); err != nil {
		return nil, fmt.Errorf("failed to parse due assignments: %w", err)
	}

	return assignments, nil
}

// Prioritize adds a recording to Up Next — the current user's ordered list of
// prioritized assignments. Identify the item by the recording id that carries
// the priority; for a card table step surfaced under its parent card, that is
// the entry's PriorityRecordingID. Idempotent: re-prioritizing an
// already-prioritized recording is a no-op.
func (s *MyAssignmentsService) Prioritize(ctx context.Context, recordingID int64) (err error) {
	op := OperationInfo{
		Service: "MyAssignments", Operation: "Prioritize",
		ResourceType: "assignment_priority", IsMutation: true,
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

	body := generated.PrioritizeAssignmentJSONRequestBody{Id: recordingID}
	resp, err := s.client.parent.gen.PrioritizeAssignmentWithResponse(ctx, s.client.accountID, body)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Deprioritize removes a recording from Up Next. Exact-target: only the
// priority carried by the identified recording is cleared, and deleting an
// absent priority is a no-op 204 — safe to retry. Address a surfaced card
// table step by its PriorityRecordingID, not its parent card's id.
func (s *MyAssignmentsService) Deprioritize(ctx context.Context, recordingID int64) (err error) {
	op := OperationInfo{
		Service: "MyAssignments", Operation: "Deprioritize",
		ResourceType: "assignment_priority", IsMutation: true,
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

	resp, err := s.client.parent.gen.DeprioritizeAssignmentWithResponse(ctx, s.client.accountID, recordingID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Reorder moves an already-prioritized recording to a new 1-based position in
// Up Next. NOT retry-safe: a positional move's meaning shifts as the list
// changes, so the SDK never retries it.
func (s *MyAssignmentsService) Reorder(ctx context.Context, recordingID int64, position int32) (err error) {
	op := OperationInfo{
		Service: "MyAssignments", Operation: "Reorder",
		ResourceType: "assignment_priority", IsMutation: true,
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

	if position < 1 {
		err = ErrUsage("position must be a 1-based index")
		return err
	}

	body := generated.ReorderUpNextJSONRequestBody{SourceId: recordingID, Position: position}
	resp, err := s.client.parent.gen.ReorderUpNextWithResponse(ctx, s.client.accountID, body)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}
