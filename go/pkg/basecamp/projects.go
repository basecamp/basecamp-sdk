package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// Project represents a Basecamp project.
type Project struct {
	ID             int64          `json:"id"`
	Status         ProjectStatus  `json:"status"`
	CreatedAt      time.Time      `json:"created_at"`
	UpdatedAt      time.Time      `json:"updated_at"`
	Name           string         `json:"name"`
	Description    string         `json:"description"`
	Purpose        ProjectPurpose `json:"purpose"`
	StartDate      string         `json:"start_date,omitempty"`
	EndDate        string         `json:"end_date,omitempty"`
	ClientsEnabled bool           `json:"clients_enabled"`
	// TimesheetEnabled is true when the project's timesheet is turned on.
	// Timesheet().ProjectReport answers 404 until it is.
	TimesheetEnabled bool           `json:"timesheet_enabled"`
	BookmarkURL      string         `json:"bookmark_url"`
	StarURL          string         `json:"star_url"`
	URL              string         `json:"url"`
	AppURL           string         `json:"app_url"`
	Dock             []DockItem     `json:"dock,omitzero"`
	Bookmarked       bool           `json:"bookmarked"`
	Starred          bool           `json:"starred"`
	ClientCompany    *ClientCompany `json:"client_company,omitempty"`
	// Wallpaper is present only in single-project responses with an attached wallpaper.
	Wallpaper *ProjectWallpaper `json:"wallpaper,omitempty"`
	// Logo is present only in single-project responses with an attached logo.
	Logo       *ProjectLogo `json:"logo,omitempty"`
	Clientside *Clientside  `json:"clientside,omitempty"`
	// Color is the caller's own color for the project on their home screen, nil
	// when they haven't picked one. It is not the color CreateProjectRequest and
	// UpdateProjectRequest set, which is the project's and isn't returned.
	Color *string `json:"color"`
	// People is who is on the project, for drawing a row of avatars. Always
	// set on a project read from Basecamp.
	People *ProjectPeople `json:"people,omitempty"`
	// AllAccess is true when the project's access policy lets the caller join
	// without an invitation, whether or not they have. Nil on BC4.
	AllAccess *bool `json:"all_access,omitempty"`
}

// ProjectPeople is the people on a project, by group. Only the team is sent:
// the project's clients are not in it.
type ProjectPeople struct {
	Team ProjectTeam `json:"team"`
}

// ProjectTeam is how many people are on a project's team, and the first few.
type ProjectTeam struct {
	// Count is everyone on the team, however many Sample holds.
	Count int `json:"count"`
	// Sample is the first people on the team, up to 20.
	// People().ListProjectPeople pages through everyone with access to the
	// project, its clients included.
	Sample []ProjectTeamPerson `json:"sample"`
}

// ProjectTeamPerson is a person as a project's team sample renders them.
type ProjectTeamPerson struct {
	ID        int64  `json:"id"`
	Name      string `json:"name"`
	AvatarURL string `json:"avatar_url"`
}

// ProjectWallpaper is a project's wallpaper image and how it is laid out.
type ProjectWallpaper struct {
	// URL is an authenticated API-host URL that redirects to storage, not a public image link.
	// Use AccountClient.DownloadURL to fetch the image; do not use URL directly in an image element.
	URL string `json:"url"`
	// Mode is "fill" or "tile".
	Mode string `json:"mode"`
}

// ProjectLogo is a project's logo image.
type ProjectLogo struct {
	// URL requires authentication. Use AccountClient.DownloadURL, not an image element.
	URL string `json:"url"`
}

// DockItem represents a tool in a project's dock.
type DockItem struct {
	ID       int64  `json:"id"`
	Title    string `json:"title"`
	Name     string `json:"name"`
	Enabled  bool   `json:"enabled"`
	Position *int   `json:"position"`
	URL      string `json:"url"`
	AppURL   string `json:"app_url"`
}

// ClientCompany represents a client company associated with a project.
type ClientCompany struct {
	ID   int64  `json:"id"`
	Name string `json:"name"`
}

// Clientside represents the client-facing portion of a project.
type Clientside struct {
	URL    string `json:"url"`
	AppURL string `json:"app_url"`
}

// ProjectListOptions specifies options for listing projects.
type ProjectListOptions struct {
	// Status filters by project status (active, archived, trashed).
	// If empty, defaults to active projects.
	Status ProjectStatus

	// Limit is the maximum number of projects to return.
	// If 0 (default), returns all projects.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// ProjectListResult contains the results from listing projects.
type ProjectListResult struct {
	// Projects is the list of projects returned.
	Projects []Project `json:"projects"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// CreateProjectRequest specifies the parameters for creating a project.
type CreateProjectRequest struct {
	// Name is the project name (required).
	Name string `json:"name"`
	// Description is an optional project description.
	Description string `json:"description,omitempty"`
	// Color is the project's color on calendars: white, red, orange, yellow,
	// green, blue, aqua, purple, gray, pink or brown. Empty lets Basecamp
	// derive one from the name. Basecamp answers any other value with a
	// server error, not a validation error.
	Color string `json:"color,omitempty"`
	// Purpose is what kind of project it is: "topic" (a regular project, the
	// default when empty), "team", or "company_hq" (the account's Company HQ;
	// an account has at most one, and a second answers 422).
	Purpose ProjectPurpose `json:"purpose,omitempty"`
	// Admissions specifies access policy (invite, employee, team).
	Admissions AdmissionsPolicy `json:"admissions,omitempty"`
	// TimesheetEnabled turns on the project's timesheet. nil omits it.
	// Basecamp ignores it when the caller can't use timesheets.
	TimesheetEnabled *bool `json:"timesheet_enabled,omitempty"`
	// WallpaperMode lays out a wallpaper uploaded later ("fill" or "tile").
	WallpaperMode string `json:"wallpaper_mode,omitempty"`
}

// UpdateProjectRequest specifies the parameters for updating a project.
type UpdateProjectRequest struct {
	// Name is the project name (required for update).
	Name string `json:"name"`
	// Description is an optional project description.
	Description string `json:"description,omitempty"`
	// Admissions specifies access policy (invite, employee, team).
	Admissions AdmissionsPolicy `json:"admissions,omitempty"`
	// ScheduleAttributes sets project start and end dates.
	ScheduleAttributes *ScheduleAttributes `json:"schedule_attributes,omitempty"`
	// WallpaperMode lays out the attached wallpaper ("fill" or "tile").
	// UpdateWallpaper uploads one.
	WallpaperMode string `json:"wallpaper_mode,omitempty"`
	// Color sets the project's color on calendars (see CreateProjectRequest).
	// nil leaves it unchanged; a pointer to "" clears it, and Basecamp
	// derives one from the name again. The color key in a project read's JSON
	// is something else, the caller's own color for the project on their
	// home screen, and Project doesn't expose it.
	Color *string `json:"color,omitempty"`
	// Purpose changes what kind of project it is ("topic", "team" or
	// "company_hq"). Changing a topic to anything else deletes the project's
	// start and end dates. Empty leaves it unchanged.
	Purpose ProjectPurpose `json:"purpose,omitempty"`
	// TimesheetEnabled turns the project's timesheet on or off. nil leaves it
	// unchanged. Basecamp ignores it when the caller can't use timesheets.
	TimesheetEnabled *bool `json:"timesheet_enabled,omitempty"`
}

// UpdateProjectWallpaperOptions specifies optional parameters for UpdateWallpaper.
type UpdateProjectWallpaperOptions struct {
	// Mode lays out the wallpaper ("fill" or "tile"). Empty keeps the
	// project's current mode.
	Mode string
}

// ScheduleAttributes specifies project schedule dates.
type ScheduleAttributes struct {
	// StartDate is the project start date (ISO 8601 format, e.g., "2022-01-01").
	StartDate string `json:"start_date"`
	// EndDate is the project end date (ISO 8601 format).
	EndDate string `json:"end_date"`
}

// ProjectsService handles project operations.
type ProjectsService struct {
	client *AccountClient
}

// NewProjectsService creates a new ProjectsService.
func NewProjectsService(client *AccountClient) *ProjectsService {
	return &ProjectsService{client: client}
}

// List returns all projects visible to the current user.
// By default, returns active projects sorted by most recently created first.
//
// Pagination options:
//   - Limit: maximum number of projects to return (0 = all)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned ProjectListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *ProjectsService) List(ctx context.Context, opts *ProjectListOptions) (result *ProjectListResult, err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "List",
		ResourceType: "project", IsMutation: false,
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
	resp, err := s.listFirst(ctx, opts)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(resp.HTTPResponse)

	// Parse first page
	projects := convertAll(resp.JSON200, projectFromGenerated)

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(projects), opts.Limit, resp.HTTPResponse)
		return &ProjectListResult{Projects: projects[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = all (default for projects)
	limit := 0
	if opts != nil {
		limit = opts.Limit
	}

	// Check if we already have enough items
	if limit > 0 && len(projects) >= limit {
		return &ProjectListResult{Projects: projects[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(projects), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(projects), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gp generated.Project
		if err := json.Unmarshal(raw, &gp); err != nil {
			return nil, fmt.Errorf("failed to parse project: %w", err)
		}
		projects = append(projects, projectFromGenerated(gp))
	}

	return &ProjectListResult{Projects: projects, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// ListPage returns one page of the projects List walks: exactly one request,
// that page's items, and a continuation for the page after it (SPEC §8
// "Single-Page Reads").
//
// An empty continuation reads the first page: List's first request, where
// opts.Status filters and a positive opts.Page starts at that page (0 or
// negative pins none). A non-empty continuation (a previous Page.Next) wins: it
// is sent verbatim with its own query, and opts.Status and opts.Page are
// ignored. opts.Limit does not apply: a page read takes no item cap. A
// continuation that is not an absolute URL on the client's base-URL origin, or
// whose path is not the one this call's arguments build, fails with a usage
// error before any request.
func (s *ProjectsService) ListPage(ctx context.Context, opts *ProjectListOptions, continuation string) (result *Page[Project], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Projects", Operation: "List",
		ResourceType: "project", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Project, error) {
		resp, err := s.listFirst(ctx, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, projectFromGenerated), nil
	}, decodeList(projectFromGenerated))
}

// listFirst sends the first request List and ListPage share and checks its
// status.
func (s *ProjectsService) listFirst(ctx context.Context, opts *ProjectListOptions) (*generated.ListProjectsResponse, error) {
	params := &generated.ListProjectsParams{}
	if opts != nil {
		if opts.Status != "" {
			params.Status = ptr(string(opts.Status))
		}
		if opts.Page > 0 {
			page, err := pageParam(ctx, opts.Page)
			if err != nil {
				return nil, err
			}
			params.Page = page
		}
	}
	resp, err := s.client.parent.gen.ListProjectsWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

// ListRecent returns the projects the current user has most recently visited,
// most recent visit first. The API reads the per-user visit log — capped at
// the 50 most recent visits, keeping only active projects the user can still
// access — so the response is a single page and no pagination is performed.
func (s *ProjectsService) ListRecent(ctx context.Context) (result []Project, err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "ListRecent",
		ResourceType: "project", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.ListRecentProjectsWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	projects := []Project{}
	if resp.JSON200 != nil {
		for _, gp := range *resp.JSON200 {
			projects = append(projects, projectFromGenerated(gp))
		}
	}
	return projects, nil
}

// ProjectDirectoryEntry is a project as the projects directory lists it: its
// status, colour, bookmark and star links, and whether the caller can join.
// Color is nil when unset.
type ProjectDirectoryEntry struct {
	ID     int64         `json:"id"`
	Status ProjectStatus `json:"status"`
	Name   string        `json:"name"`
	// Description is empty when the project has none.
	Description    string         `json:"description,omitempty"`
	Purpose        ProjectPurpose `json:"purpose,omitempty"`
	ClientsEnabled bool           `json:"clients_enabled"`
	AppURL         string         `json:"app_url"`
	BookmarkURL    string         `json:"bookmark_url"`
	StarURL        string         `json:"star_url"`
	// ClientName is the client company's name; empty unless the project is a
	// client project that has one.
	ClientName string `json:"client_name,omitempty"`
	// Bookmarked is true when the caller has starred the project, which pins
	// it to their home screen.
	Bookmarked bool `json:"bookmarked"`
	// Color is the caller's colour for the project, nil when unset.
	Color *string `json:"color"`
	// CanJoin is true when the caller is not on the project and could join it.
	CanJoin bool `json:"can_join"`
}

// ProjectDirectoryViewInactive is the ProjectDirectoryOptions.View that lists
// only archived and trashed projects.
const ProjectDirectoryViewInactive = "inactive"

// ProjectDirectoryOptions narrows ProjectsService.Directory.
type ProjectDirectoryOptions struct {
	// NameFilter keeps only projects whose name contains this fragment. When
	// empty BC3 falls back to the filter last used in the caller's browser
	// session, which an API token has none of.
	NameFilter string
	// ShowArchivedAndTrashed includes archived and trashed projects. Ignored
	// when View is ProjectDirectoryViewInactive.
	ShowArchivedAndTrashed bool
	// View picks the listing: empty for the default, or
	// ProjectDirectoryViewInactive for archived and trashed projects only (the
	// apps' Archived & Trashed tab). It wins over ShowArchivedAndTrashed.
	View string
	// Limit is the maximum number of entries to return; 0 returns all.
	Limit int
	// Page, if positive, fetches only that page and disables auto-pagination
	// (SPEC §8).
	Page int
}

// ProjectDirectoryResult is one ProjectsService.Directory listing.
type ProjectDirectoryResult struct {
	Projects []ProjectDirectoryEntry `json:"projects"`
	Meta     ListMeta                `json:"meta"`
}

// Directory lists every project in the account the caller can see, joinable
// ones included, 100 a page, following Link pagination unless opts.Page is
// set.
func (s *ProjectsService) Directory(ctx context.Context, opts *ProjectDirectoryOptions) (result *ProjectDirectoryResult, err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Directory",
		ResourceType: "project", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// First page: the same request DirectoryPage sends.
	resp, err := s.directoryFirst(ctx, opts)
	if err != nil {
		return nil, err
	}

	totalCount := parseTotalCount(resp.HTTPResponse)
	entries := convertAll(resp.JSON200, projectDirectoryEntryFromGenerated)

	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(entries), opts.Limit, resp.HTTPResponse)
		return &ProjectDirectoryResult{Projects: entries[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	limit := 0
	if opts != nil {
		limit = opts.Limit
	}
	if limit > 0 && len(entries) >= limit {
		return &ProjectDirectoryResult{Projects: entries[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(resp.HTTPResponse, len(entries), limit)}}, nil
	}

	rawMore, truncated, err := s.client.parent.followPagination(ctx, resp.HTTPResponse, len(entries), limit)
	if err != nil {
		return nil, err
	}
	for _, raw := range rawMore {
		var ge generated.ProjectDirectoryEntry
		if err := json.Unmarshal(raw, &ge); err != nil {
			return nil, fmt.Errorf("failed to parse project directory entry: %w", err)
		}
		entries = append(entries, projectDirectoryEntryFromGenerated(ge))
	}
	return &ProjectDirectoryResult{Projects: entries, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// DirectoryPage returns one page of the listing Directory walks: exactly one
// request, that page's entries, and a continuation for the page after it
// (SPEC §8 "Single-Page Reads").
//
// An empty continuation reads the first page: Directory's first request, where
// opts.NameFilter, opts.ShowArchivedAndTrashed and opts.View filter and a
// positive opts.Page starts at that page. A non-empty continuation (a previous
// Page.Next) wins: it is sent verbatim with its own query, and opts is
// ignored. opts.Limit does not apply: a page read takes no item cap. A
// continuation that is not an absolute URL on the client's base-URL origin, or
// whose path is not the one this call builds, fails with a usage error before
// any request.
func (s *ProjectsService) DirectoryPage(ctx context.Context, opts *ProjectDirectoryOptions, continuation string) (result *Page[ProjectDirectoryEntry], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Projects", Operation: "Directory",
		ResourceType: "project", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []ProjectDirectoryEntry, error) {
		resp, err := s.directoryFirst(ctx, opts)
		if err != nil {
			return nil, nil, err
		}
		return resp.HTTPResponse, convertAll(resp.JSON200, projectDirectoryEntryFromGenerated), nil
	}, decodeList(projectDirectoryEntryFromGenerated))
}

// directoryFirst sends the first request Directory and DirectoryPage share and
// checks its status.
func (s *ProjectsService) directoryFirst(ctx context.Context, opts *ProjectDirectoryOptions) (*generated.ListProjectsDirectoryResponse, error) {
	params := &generated.ListProjectsDirectoryParams{}
	if opts != nil {
		if opts.NameFilter != "" {
			params.NameFilter = ptr(opts.NameFilter)
		}
		if opts.ShowArchivedAndTrashed {
			params.ShowArchivedAndTrashed = ptr(true)
		}
		if opts.View != "" {
			params.View = ptr(opts.View)
		}
		if opts.Page > 0 {
			page, err := pageParam(ctx, opts.Page)
			if err != nil {
				return nil, err
			}
			params.Page = page
		}
	}
	resp, err := s.client.parent.gen.ListProjectsDirectoryWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	return resp, nil
}

func projectDirectoryEntryFromGenerated(ge generated.ProjectDirectoryEntry) ProjectDirectoryEntry {
	return ProjectDirectoryEntry{
		ID:             ge.Id,
		Status:         ge.Status,
		Name:           ge.Name,
		Description:    deref(ge.Description),
		Purpose:        deref(ge.Purpose),
		ClientsEnabled: deref(ge.ClientsEnabled),
		AppURL:         ge.AppUrl,
		BookmarkURL:    ge.BookmarkUrl,
		StarURL:        ge.StarUrl,
		ClientName:     deref(ge.ClientName),
		Bookmarked:     ge.Bookmarked,
		Color:          ge.Color,
		CanJoin:        ge.CanJoin,
	}
}

// Home is the caller's home screen: its projects, the caller's folders, and
// the order their top-level items are shown in.
type Home struct {
	// Projects are the pinned projects, then recently visited ones.
	Projects []Project `json:"projects"`
	// Stacks are the caller's folders; Bookmarked is set on each, true for
	// the pinned ones.
	Stacks []Folder `json:"stacks"`
	// OrderedRootBucketIDs are the bucket ids of the top-level items, projects
	// and folders, in display order.
	OrderedRootBucketIDs []int64 `json:"ordered_root_bucket_ids"`
}

// Home returns the caller's home screen: pinned projects then recently
// visited ones, the caller's folders, and the order of the top-level items.
func (s *ProjectsService) Home(ctx context.Context) (result *Home, err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Home",
		ResourceType: "project", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetHomeWithResponse(ctx, s.client.accountID)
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

	home := &Home{
		Projects:             []Project{},
		Stacks:               []Folder{},
		OrderedRootBucketIDs: resp.JSON200.OrderedRootBucketIds,
	}
	for _, gp := range resp.JSON200.Projects {
		home.Projects = append(home.Projects, projectFromGenerated(gp))
	}
	for _, gf := range resp.JSON200.Stacks {
		home.Stacks = append(home.Stacks, folderFromGenerated(gf))
	}
	if home.OrderedRootBucketIDs == nil {
		home.OrderedRootBucketIDs = []int64{}
	}
	return home, nil
}

// RecordVisit records that the current user visited the project, moving it to
// the front of ListRecent. Idempotent: re-recording a visit refreshes the same
// entry. Visits to archived or trashed projects are accepted but not recorded,
// and an inaccessible project answers 404.
func (s *ProjectsService) RecordVisit(ctx context.Context, id int64) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "RecordVisit",
		ResourceType: "project", IsMutation: true,
		ProjectID: id,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.RecordProjectVisitWithResponse(ctx, s.client.accountID, id)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Join joins the current person to an all-access project, as opening it in
// the web app and joining does. The project's admissions policy decides who
// may join; a project that doesn't exist or whose policy doesn't admit the
// current person answers 404. When the person already has access, Basecamp
// answers 302 to the project and changes nothing. A write's redirect is never
// followed, so Join returns an *Error carrying HTTPStatus 302 then; read it as
// already joined. Not retried: a replay after a lost 201 is that 302.
// Directory lists the projects the current person can join.
func (s *ProjectsService) Join(ctx context.Context, id int64) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Join",
		ResourceType: "project", IsMutation: true,
		ProjectID: id,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.JoinProjectWithResponse(ctx, s.client.accountID, id)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Get returns a project by ID.
func (s *ProjectsService) Get(ctx context.Context, id int64) (result *Project, err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Get",
		ResourceType: "project", IsMutation: false,
		ProjectID: id,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetProjectWithResponse(ctx, s.client.accountID, id)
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

	project := projectFromGenerated(*resp.JSON200)
	return &project, nil
}

// Create creates a new project.
// Returns the created project.
func (s *ProjectsService) Create(ctx context.Context, req *CreateProjectRequest) (result *Project, err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Create",
		ResourceType: "project", IsMutation: true,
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
		err = ErrUsage("project name is required")
		return nil, err
	}

	body := generated.CreateProjectJSONRequestBody{
		Name:             req.Name,
		Description:      omitzero(req.Description),
		Color:            omitzero(req.Color),
		Purpose:          omitzero(req.Purpose),
		Admissions:       omitzero(req.Admissions),
		TimesheetEnabled: req.TimesheetEnabled,
		WallpaperMode:    omitzero(req.WallpaperMode),
	}

	resp, err := s.client.parent.gen.CreateProjectWithResponse(ctx, s.client.accountID, body)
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

	project := projectFromGenerated(*resp.JSON201)
	return &project, nil
}

// Update updates an existing project.
// Returns the updated project.
func (s *ProjectsService) Update(ctx context.Context, id int64, req *UpdateProjectRequest) (result *Project, err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Update",
		ResourceType: "project", IsMutation: true,
		ProjectID: id,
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
		err = ErrUsage("project name is required")
		return nil, err
	}

	body := generated.UpdateProjectJSONRequestBody{
		Name: req.Name,
	}
	if req.Description != "" {
		body.Description = &req.Description
	}
	if req.Admissions != "" {
		body.Admissions = &req.Admissions
	}
	if req.WallpaperMode != "" {
		body.WallpaperMode = &req.WallpaperMode
	}
	body.Color = req.Color
	if req.Purpose != "" {
		body.Purpose = &req.Purpose
	}
	body.TimesheetEnabled = req.TimesheetEnabled
	if req.ScheduleAttributes != nil {
		sa := generated.ScheduleAttributes{}
		if sa.StartDate, err = optionalRequestDate("schedule start_date", req.ScheduleAttributes.StartDate); err != nil {
			return nil, err
		}
		if sa.EndDate, err = optionalRequestDate("schedule end_date", req.ScheduleAttributes.EndDate); err != nil {
			return nil, err
		}
		if sa.StartDate != nil || sa.EndDate != nil {
			body.ScheduleAttributes = &sa
		}
	}

	resp, err := s.client.parent.gen.UpdateProjectWithResponse(ctx, s.client.accountID, id, body)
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

	project := projectFromGenerated(*resp.JSON200)
	return &project, nil
}

// Trash moves a project to the trash.
// Trashed projects are deleted after 30 days.
//
// On a plan without archiving and trashing, it deletes the project permanently
// instead: it can't be restored from the trash. Check
// AccountLimits.CanArchiveAndTrashProjects first.
func (s *ProjectsService) Trash(ctx context.Context, id int64) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Trash",
		ResourceType: "project", IsMutation: true,
		ProjectID: id,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.TrashProjectWithResponse(ctx, s.client.accountID, id)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Archive removes a project from the active project list.
// Accounts on the admin pro pack may restrict archiving to admins and the
// project's creator, which answers 403. So does a plan without archiving: see
// AccountLimits.CanArchiveAndTrashProjects.
func (s *ProjectsService) Archive(ctx context.Context, id int64) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Archive",
		ResourceType: "project", IsMutation: true,
		ProjectID: id,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.ArchiveProjectWithResponse(ctx, s.client.accountID, id)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Unarchive restores a project to active status from trash as well as from the
// archive, making it the inverse of both Archive and Trash. Restoring counts
// against the account's project limit, so it answers 507 when that limit is
// already reached.
func (s *ProjectsService) Unarchive(ctx context.Context, id int64) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Unarchive",
		ResourceType: "project", IsMutation: true,
		ProjectID: id,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.UnarchiveProjectWithResponse(ctx, s.client.accountID, id)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// UpdateWallpaper uploads or replaces the project's wallpaper.
// wallpaper is the image data, filename is the file name (e.g., "wallpaper.png"),
// and contentType is the MIME type (e.g., "image/png").
// Uses the project's existing image validations, including GIF, HEIC and HEIF. Maximum 10 MB.
// People and personal assistants follow project-edit permissions; shared agents are refused.
func (s *ProjectsService) UpdateWallpaper(ctx context.Context, projectID int64, wallpaper io.Reader, filename, contentType string, opts *UpdateProjectWallpaperOptions) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "UpdateWallpaper",
		ResourceType: "project_wallpaper", IsMutation: true,
		ProjectID: projectID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if wallpaper == nil {
		err = ErrUsage("wallpaper reader is required")
		return err
	}
	if filename == "" {
		err = ErrUsage("filename is required")
		return err
	}
	if contentType == "" {
		err = ErrUsage("content type is required")
		return err
	}

	body, multipartContentType, err := multipartFileBody("wallpaper", wallpaper, filename, contentType)
	if err != nil {
		return err
	}

	params := &generated.UpdateProjectWallpaperParams{}
	if opts != nil && opts.Mode != "" {
		params.Mode = &opts.Mode
	}

	resp, err := s.client.parent.gen.UpdateProjectWallpaperWithBodyWithResponse(
		ctx,
		s.client.accountID,
		projectID,
		params,
		multipartContentType,
		body,
	)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// RemoveWallpaper removes the project's wallpaper.
// People and personal assistants follow project-edit permissions; shared agents are refused.
func (s *ProjectsService) RemoveWallpaper(ctx context.Context, projectID int64) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "RemoveWallpaper",
		ResourceType: "project_wallpaper", IsMutation: true,
		ProjectID: projectID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.RemoveProjectWallpaperWithResponse(ctx, s.client.accountID, projectID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// UpdateLogo uploads or replaces the project's logo.
// logo is the image data, filename is the file name (e.g., "logo.png"),
// and contentType is the MIME type (e.g., "image/png").
// Uses the project's existing image validations, including GIF, HEIC and HEIF. Maximum 5 MiB.
// People and agents who can edit the project may use this operation; others get 403, and projects outside the caller's visibility get 404.
func (s *ProjectsService) UpdateLogo(ctx context.Context, projectID int64, logo io.Reader, filename, contentType string) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "UpdateLogo",
		ResourceType: "project_logo", IsMutation: true,
		ProjectID: projectID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if logo == nil {
		err = ErrUsage("logo reader is required")
		return err
	}
	if filename == "" {
		err = ErrUsage("filename is required")
		return err
	}
	if contentType == "" {
		err = ErrUsage("content type is required")
		return err
	}

	body, multipartContentType, err := multipartFileBody("logo", logo, filename, contentType)
	if err != nil {
		return err
	}

	resp, err := s.client.parent.gen.UpdateProjectLogoWithBodyWithResponse(
		ctx,
		s.client.accountID,
		projectID,
		multipartContentType,
		body,
	)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// RemoveLogo removes the project's logo.
// People and agents who can edit the project may use this operation; others get 403, and projects outside the caller's visibility get 404.
func (s *ProjectsService) RemoveLogo(ctx context.Context, projectID int64) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "RemoveLogo",
		ResourceType: "project_logo", IsMutation: true,
		ProjectID: projectID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.RemoveProjectLogoWithResponse(ctx, s.client.accountID, projectID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// projectFromGenerated converts a generated Project to our clean Project type.
func projectFromGenerated(gp generated.Project) Project {
	p := Project{
		Status:           gp.Status,
		Name:             gp.Name,
		Description:      deref(gp.Description),
		Purpose:          deref(gp.Purpose),
		StartDate:        dateString(gp.StartDate),
		EndDate:          dateString(gp.EndDate),
		ClientsEnabled:   deref(gp.ClientsEnabled),
		TimesheetEnabled: deref(gp.TimesheetEnabled),
		BookmarkURL:      deref(gp.BookmarkUrl),
		StarURL:          deref(gp.StarUrl),
		URL:              gp.Url,
		AppURL:           gp.AppUrl,
		Bookmarked:       deref(gp.Bookmarked),
		Starred:          deref(gp.Starred),
		CreatedAt:        gp.CreatedAt,
		UpdatedAt:        gp.UpdatedAt,
	}

	if gp.Id != 0 {
		p.ID = gp.Id
	}

	// Convert dock items
	p.Dock = mapSlice(gp.Dock, dockItemFromGenerated)

	// Convert client company
	if gp.ClientCompany != nil {
		p.ClientCompany = &ClientCompany{
			ID:   gp.ClientCompany.Id,
			Name: gp.ClientCompany.Name,
		}
	}

	if gp.Wallpaper != nil {
		p.Wallpaper = &ProjectWallpaper{
			URL:  gp.Wallpaper.Url,
			Mode: gp.Wallpaper.Mode,
		}
	}
	if gp.Logo != nil {
		p.Logo = &ProjectLogo{URL: gp.Logo.Url}
	}

	// Convert clientside
	if gp.Clientside != nil {
		p.Clientside = &Clientside{
			URL:    deref(gp.Clientside.Url),
			AppURL: deref(gp.Clientside.AppUrl),
		}
	}

	p.Color = gp.Color
	p.AllAccess = gp.AllAccess
	p.People = &ProjectPeople{Team: ProjectTeam{
		Count:  int(gp.People.Team.Count),
		Sample: mapSlice(gp.People.Team.Sample, projectTeamPersonFromGenerated),
	}}

	return p
}

func projectTeamPersonFromGenerated(gp generated.ProjectTeamPerson) ProjectTeamPerson {
	return ProjectTeamPerson{ID: gp.Id, Name: gp.Name, AvatarURL: gp.AvatarUrl}
}

// dockItemFromGenerated converts a generated DockItem to our clean DockItem type.
// Shared by Project and Template wrappers.
func dockItemFromGenerated(gd generated.DockItem) DockItem {
	di := DockItem{
		Title:   gd.Title,
		Name:    gd.Name,
		Enabled: gd.Enabled,
		URL:     gd.Url,
		AppURL:  gd.AppUrl,
	}
	if gd.Id != 0 {
		di.ID = gd.Id
	}
	di.Position = intPtrFrom(gd.Position)
	return di
}

// Star stars a bucket (a project or a folder) on the current user's home
// page. Answers 403 when the account cannot pin projects. Use StarByLink to act
// on a star_url directly.
func (s *ProjectsService) Star(ctx context.Context, bucketID int64) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Star",
		ResourceType: "project", IsMutation: true,
		ResourceID: bucketID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.StarBucketWithResponse(ctx, s.client.accountID, bucketID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Unstar removes the current user's star from a bucket (a project or a folder).
// Use UnstarByLink to act on a star_url directly.
func (s *ProjectsService) Unstar(ctx context.Context, bucketID int64) (err error) {
	op := OperationInfo{
		Service: "Projects", Operation: "Unstar",
		ResourceType: "project", IsMutation: true,
		ResourceID: bucketID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.UnstarBucketWithResponse(ctx, s.client.accountID, bucketID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}
