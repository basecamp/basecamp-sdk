package basecamp

// Tests covering field propagation through the hand-written wrapper layer
// added by the BC5 readiness wrapper sweep (PR 6). Each test populates a
// fully-fleshed generated.X fixture, runs it through xFromGenerated, and
// asserts ONLY the newly-propagated fields are non-zero on the wrapper —
// avoids duplicating the existing *FromGenerated_FullPopulated tests.
//
// Three patterns:
//
//   * `Test<Type>FromGenerated_PropagatesNewFields` — for wrappers that
//     gained struct fields. Asserts each new field is populated.
//   * `TestPerson_NewFields_NestedPropagation` — end-to-end test that the
//     standardize-nested-Person refactor (commit 1) causes commit-3's
//     Person.Tagline (and other previously-dropped Person fields) to flow
//     through every nested context.
//   * `Test<Type>_DirectDecode_PropagatesNewFields` — for wrappers that
//     decode via json.Unmarshal on raw bytes (no FromGenerated function).
//     These take a JSON fixture and assert the new fields decode.

import (
	"encoding/json"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// -----------------------------------------------------------------------------
// Commit 1 — nested Person standardization
// -----------------------------------------------------------------------------

// TestPerson_NewFields_NestedPropagation exercises the change from inline
// 6-field shallow Person copies to personFromGenerated calls inside every
// *FromGenerated function. After standardization, a fully-populated nested
// generated.Person (Bio, Tagline, Location, Title, PersonableType,
// AttachableSGID, Client, Employee, TimeZone, CanPing, CanAccessHillCharts,
// CanAccessTimesheet, CanManageProjects, CanManagePeople, CreatedAt,
// UpdatedAt, Company) must populate the matching wrapper Person fields
// regardless of the parent context.
func TestPerson_NewFields_NestedPropagation(t *testing.T) {
	fullCreator := generated.Person{
		Id:                  42,
		Name:                "Edited Person",
		EmailAddress:        ptr("p@example.com"),
		AvatarUrl:           ptr("https://example.com/avatar.png"),
		Admin:               ptr(true),
		Owner:               ptr(true),
		AttachableSgid:      ptr("sgid://bc3/Person/42"),
		PersonableType:      ptr("User"),
		Title:               ptr("Lead"),
		Bio:                 ptr("Bio text"),
		Tagline:             ptr("Tagline text"),
		Location:            ptr("Chicago"),
		Client:              ptr(false),
		Employee:            ptr(true),
		TimeZone:            ptr("America/Chicago"),
		CanPing:             ptr(true),
		CanAccessHillCharts: ptr(true),
		CanAccessTimesheet:  ptr(true),
		CanManageProjects:   ptr(true),
		CanManagePeople:     ptr(true),
		CreatedAt:           ptr(time.Date(2024, 1, 1, 10, 0, 0, 0, time.UTC)),
		UpdatedAt:           ptr(time.Date(2024, 1, 5, 12, 0, 0, 0, time.UTC)),
		Company:             &generated.PersonCompany{Id: 7, Name: "Acme Inc."},
	}

	// Exercise nested Person propagation through several wrappers that
	// previously inlined a 6-field shallow copy.
	t.Run("recording.Creator", func(t *testing.T) {
		gr := generated.Recording{Id: 1, Status: "active", Creator: fullCreator}
		w := recordingFromGenerated(gr)
		assertCreatorFullyPropagated(t, w.Creator, fullCreator)
	})

	t.Run("comment.Creator", func(t *testing.T) {
		gc := generated.Comment{Id: 1, Status: "active", Creator: fullCreator}
		w := commentFromGenerated(gc)
		assertCreatorFullyPropagated(t, w.Creator, fullCreator)
	})

	t.Run("message.Creator", func(t *testing.T) {
		gm := generated.Message{Id: 1, Status: "active", Creator: fullCreator}
		w := messageFromGenerated(gm)
		assertCreatorFullyPropagated(t, w.Creator, fullCreator)
	})

	t.Run("todo.Creator", func(t *testing.T) {
		gt := generated.Todo{Id: 1, Status: "active", Creator: fullCreator}
		w := todoFromGenerated(gt)
		assertCreatorFullyPropagated(t, w.Creator, fullCreator)
	})

	t.Run("schedule_entry.Creator + Participants", func(t *testing.T) {
		ge := generated.ScheduleEntry{
			Id:           1,
			Status:       "active",
			Creator:      fullCreator,
			Participants: []generated.Person{fullCreator},
		}
		w := scheduleEntryFromGenerated(ge)
		assertCreatorFullyPropagated(t, w.Creator, fullCreator)
		if len(w.Participants) != 1 {
			t.Fatalf("expected 1 participant, got %d", len(w.Participants))
		}
		assertCreatorFullyPropagated(t, &w.Participants[0], fullCreator)
	})

	t.Run("card.Creator + Completer + Assignees", func(t *testing.T) {
		gc := generated.Card{
			Id:        1,
			Status:    "active",
			Creator:   fullCreator,
			Completer: &fullCreator,
			Assignees: []generated.Person{fullCreator},
		}
		w := cardFromGenerated(gc)
		assertCreatorFullyPropagated(t, w.Creator, fullCreator)
		assertCreatorFullyPropagated(t, w.Completer, fullCreator)
		if len(w.Assignees) != 1 {
			t.Fatalf("expected 1 assignee, got %d", len(w.Assignees))
		}
		assertCreatorFullyPropagated(t, &w.Assignees[0], fullCreator)
	})

	t.Run("subscription.Subscribers", func(t *testing.T) {
		gs := generated.Subscription{
			Subscribed:  true,
			Count:       1,
			Url:         "https://example.com/sub",
			Subscribers: []generated.Person{fullCreator},
		}
		w := subscriptionFromGenerated(gs)
		if len(w.Subscribers) != 1 {
			t.Fatalf("expected 1 subscriber, got %d", len(w.Subscribers))
		}
		assertCreatorFullyPropagated(t, &w.Subscribers[0], fullCreator)
	})
}

func assertCreatorFullyPropagated(t *testing.T, p *Person, gp generated.Person) {
	t.Helper()
	if p == nil {
		t.Fatal("expected wrapper Person to be non-nil")
	}
	if p.ID != int64(gp.Id) {
		t.Errorf("ID: got %d, want %d", p.ID, int64(gp.Id))
	}
	if p.Name != gp.Name {
		t.Errorf("Name: got %q, want %q", p.Name, gp.Name)
	}
	if p.EmailAddress != deref(gp.EmailAddress) {
		t.Errorf("EmailAddress: got %q, want %q", p.EmailAddress, deref(gp.EmailAddress))
	}
	if p.AvatarURL != deref(gp.AvatarUrl) {
		t.Errorf("AvatarURL: got %q, want %q", p.AvatarURL, deref(gp.AvatarUrl))
	}
	if p.Admin != deref(gp.Admin) {
		t.Errorf("Admin: got %v, want %v", p.Admin, deref(gp.Admin))
	}
	if p.Owner != deref(gp.Owner) {
		t.Errorf("Owner: got %v, want %v", p.Owner, deref(gp.Owner))
	}
	// Fields that the old shallow copy silently dropped.
	if p.AttachableSGID != deref(gp.AttachableSgid) {
		t.Errorf("AttachableSGID: got %q, want %q", p.AttachableSGID, deref(gp.AttachableSgid))
	}
	if p.PersonableType != deref(gp.PersonableType) {
		t.Errorf("PersonableType: got %q, want %q", p.PersonableType, deref(gp.PersonableType))
	}
	if p.Title != deref(gp.Title) {
		t.Errorf("Title: got %q, want %q", p.Title, deref(gp.Title))
	}
	if p.Bio != deref(gp.Bio) {
		t.Errorf("Bio: got %q, want %q", p.Bio, deref(gp.Bio))
	}
	if p.Tagline != deref(gp.Tagline) {
		t.Errorf("Tagline (BC5): got %q, want %q", p.Tagline, deref(gp.Tagline))
	}
	if p.Location != deref(gp.Location) {
		t.Errorf("Location: got %q, want %q", p.Location, deref(gp.Location))
	}
	if p.Client == nil || *p.Client != deref(gp.Client) {
		t.Errorf("Client: got %v, want %v", p.Client, deref(gp.Client))
	}
	if p.Employee != deref(gp.Employee) {
		t.Errorf("Employee: got %v, want %v", p.Employee, deref(gp.Employee))
	}
	if p.TimeZone != deref(gp.TimeZone) {
		t.Errorf("TimeZone: got %q, want %q", p.TimeZone, deref(gp.TimeZone))
	}
	if p.CanPing != deref(gp.CanPing) {
		t.Errorf("CanPing: got %v, want %v", p.CanPing, deref(gp.CanPing))
	}
	if p.CanAccessHillCharts != deref(gp.CanAccessHillCharts) {
		t.Errorf("CanAccessHillCharts: got %v, want %v", p.CanAccessHillCharts, deref(gp.CanAccessHillCharts))
	}
	if p.CanAccessTimesheet != deref(gp.CanAccessTimesheet) {
		t.Errorf("CanAccessTimesheet: got %v, want %v", p.CanAccessTimesheet, deref(gp.CanAccessTimesheet))
	}
	if p.CanManageProjects != deref(gp.CanManageProjects) {
		t.Errorf("CanManageProjects: got %v, want %v", p.CanManageProjects, deref(gp.CanManageProjects))
	}
	if p.CanManagePeople != deref(gp.CanManagePeople) {
		t.Errorf("CanManagePeople: got %v, want %v", p.CanManagePeople, deref(gp.CanManagePeople))
	}
	// Keyed on the GENERATED pointer, which is the source of truth: guarding on
	// the wrapper and then dereferencing gp.Company would report a spurious
	// failure for a fixture that legitimately has no company.
	switch {
	case gp.Company == nil:
		if p.Company != nil {
			t.Errorf("Company: expected nil for an absent company, got %+v", p.Company)
		}
	case p.Company == nil:
		t.Error("Company: expected non-nil")
	default:
		if p.Company.ID != gp.Company.Id {
			t.Errorf("Company.ID: got %d, want %d", p.Company.ID, gp.Company.Id)
		}
		if p.Company.Name != gp.Company.Name {
			t.Errorf("Company.Name: got %q, want %q", p.Company.Name, gp.Company.Name)
		}
	}
	// Exact timestamp comparison against the same RFC3339 format
	// personFromGenerated applies — a wrong field mapping (e.g. CreatedAt
	// sourced from UpdatedAt) would pass a mere non-empty check.
	// Nil-guarded: these are pointers now, so a fixture that omits either field
	// would panic here instead of reporting a failure.
	assertTimestampPropagated(t, "CreatedAt", gp.CreatedAt, p.CreatedAt)
	assertTimestampPropagated(t, "UpdatedAt", gp.UpdatedAt, p.UpdatedAt)
}

// -----------------------------------------------------------------------------
// Commit 3 — BC5 forward-compat fields (Todo, Todoset)
// -----------------------------------------------------------------------------

func TestTodoFromGenerated_PropagatesNewFields(t *testing.T) {
	gt := generated.Todo{
		Id:               42,
		Status:           "active",
		Title:            "T",
		VisibleToClients: true,
		BoostsCount:      ptr(int32(3)),
		BoostsUrl:        ptr("https://example.com/boosts"),
		CommentsCount:    ptr(int32(5)),
		CommentsUrl:      ptr("https://example.com/comments"),
		CompletionUrl:    ptr("https://example.com/completion"),
		SubscriptionUrl:  ptr("https://example.com/subscription"),
		CompletionSubscribers: []generated.Person{
			{Id: 7, Name: "Subscriber"},
		},
		Steps: []generated.Subtask{
			{Id: 99, Title: "Step 1", Status: "active"},
			{Id: 100, Title: "Step 2", Status: "active"},
		},
	}
	w := todoFromGenerated(gt)

	if !w.VisibleToClients {
		t.Error("VisibleToClients: expected true")
	}
	if w.BoostsCount != 3 {
		t.Errorf("BoostsCount: got %d, want 3", w.BoostsCount)
	}
	if w.BoostsURL != "https://example.com/boosts" {
		t.Errorf("BoostsURL: got %q", w.BoostsURL)
	}
	if w.CommentsCount != 5 {
		t.Errorf("CommentsCount: got %d, want 5", w.CommentsCount)
	}
	if w.CommentsURL != "https://example.com/comments" {
		t.Errorf("CommentsURL: got %q", w.CommentsURL)
	}
	if w.CompletionURL != "https://example.com/completion" {
		t.Errorf("CompletionURL: got %q", w.CompletionURL)
	}
	if w.SubscriptionURL != "https://example.com/subscription" {
		t.Errorf("SubscriptionURL: got %q", w.SubscriptionURL)
	}
	if len(w.CompletionSubscribers) != 1 || w.CompletionSubscribers[0].Name != "Subscriber" {
		t.Errorf("CompletionSubscribers: got %+v", w.CompletionSubscribers)
	}
	if len(w.Steps) != 2 {
		t.Fatalf("Steps (BC5): got %d, want 2", len(w.Steps))
	}
	if w.Steps[0].Title != "Step 1" || w.Steps[1].Title != "Step 2" {
		t.Errorf("Steps (BC5) titles: got %q, %q", w.Steps[0].Title, w.Steps[1].Title)
	}
}

func TestTodosetFromGenerated_PropagatesNewFields(t *testing.T) {
	gts := generated.Todoset{
		Id:                       42,
		Status:                   "active",
		Title:                    "T",
		TodosCount:               ptr(int32(17)),
		CompletedLooseTodosCount: ptr(int32(3)),
		TodosUrl:                 ptr("https://example.com/todos"),
		AppTodosUrl:              ptr("https://example.com/app/todos"),
	}
	w := todosetFromGenerated(gts)
	if w.TodosCount != 17 {
		t.Errorf("TodosCount: got %d, want 17", w.TodosCount)
	}
	if w.CompletedLooseTodosCount != 3 {
		t.Errorf("CompletedLooseTodosCount: got %d, want 3", w.CompletedLooseTodosCount)
	}
	if w.TodosURL != "https://example.com/todos" {
		t.Errorf("TodosURL: got %q", w.TodosURL)
	}
	if w.AppTodosURL != "https://example.com/app/todos" {
		t.Errorf("AppTodosURL: got %q", w.AppTodosURL)
	}
}

// -----------------------------------------------------------------------------
// Commit 2 — cross-cutting Recording-shaped fields
// -----------------------------------------------------------------------------

func TestRecordingFromGenerated_PropagatesNewFields(t *testing.T) {
	gr := generated.Recording{
		Id:              42,
		Status:          "active",
		Title:           "R",
		Content:         ptr("the content"),
		CommentsCount:   ptr(int32(9)),
		CommentsUrl:     ptr("https://example.com/comments"),
		SubscriptionUrl: ptr("https://example.com/sub"),
	}
	w := recordingFromGenerated(gr)
	if w.Content != "the content" {
		t.Errorf("Content: got %q", w.Content)
	}
	if w.CommentsCount != 9 {
		t.Errorf("CommentsCount: got %d", w.CommentsCount)
	}
	if w.CommentsURL != "https://example.com/comments" {
		t.Errorf("CommentsURL: got %q", w.CommentsURL)
	}
	if w.SubscriptionURL != "https://example.com/sub" {
		t.Errorf("SubscriptionURL: got %q", w.SubscriptionURL)
	}
}

func TestCommentFromGenerated_PropagatesNewFields(t *testing.T) {
	gc := generated.Comment{
		Id:               42,
		Status:           "active",
		Title:            "C",
		VisibleToClients: true,
		InheritsStatus:   true,
		BookmarkUrl:      ptr("https://example.com/bm"),
		BoostsCount:      ptr(int32(3)),
		BoostsUrl:        ptr("https://example.com/boosts"),
	}
	w := commentFromGenerated(gc)
	if !w.VisibleToClients {
		t.Error("VisibleToClients")
	}
	if w.Title != "C" {
		t.Errorf("Title: got %q", w.Title)
	}
	if !w.InheritsStatus {
		t.Error("InheritsStatus")
	}
	if w.BookmarkURL != "https://example.com/bm" {
		t.Errorf("BookmarkURL: got %q", w.BookmarkURL)
	}
	if w.BoostsCount != 3 {
		t.Errorf("BoostsCount: got %d", w.BoostsCount)
	}
	if w.BoostsURL != "https://example.com/boosts" {
		t.Errorf("BoostsURL: got %q", w.BoostsURL)
	}
}

func TestMessageFromGenerated_PropagatesNewFields(t *testing.T) {
	gm := generated.Message{
		Id:               42,
		Status:           "active",
		Title:            "M",
		VisibleToClients: true,
		InheritsStatus:   true,
		BookmarkUrl:      ptr("https://example.com/bm"),
		BoostsUrl:        ptr("https://example.com/boosts"),
		CommentsCount:    ptr(int32(7)),
		CommentsUrl:      ptr("https://example.com/comments"),
		SubscriptionUrl:  ptr("https://example.com/sub"),
	}
	w := messageFromGenerated(gm)
	if !w.VisibleToClients || w.Title != "M" || !w.InheritsStatus {
		t.Errorf("base recording-shaped fields not propagated: %+v", w)
	}
	// Exact URL comparisons — a swapped field mapping (e.g. BookmarkURL
	// sourced from BoostsUrl) passes a mere non-empty check.
	if w.BookmarkURL != "https://example.com/bm" {
		t.Errorf("BookmarkURL: got %q, want %q", w.BookmarkURL, "https://example.com/bm")
	}
	if w.BoostsURL != "https://example.com/boosts" {
		t.Errorf("BoostsURL: got %q, want %q", w.BoostsURL, "https://example.com/boosts")
	}
	if w.CommentsURL != "https://example.com/comments" {
		t.Errorf("CommentsURL: got %q, want %q", w.CommentsURL, "https://example.com/comments")
	}
	if w.SubscriptionURL != "https://example.com/sub" {
		t.Errorf("SubscriptionURL: got %q, want %q", w.SubscriptionURL, "https://example.com/sub")
	}
	if w.CommentsCount != 7 {
		t.Errorf("CommentsCount: got %d", w.CommentsCount)
	}
}

func TestMessageBoardFromGenerated_PropagatesNewFields(t *testing.T) {
	gb := generated.MessageBoard{
		Id:               42,
		Status:           "active",
		Title:            "MB",
		VisibleToClients: true,
		InheritsStatus:   true,
		BookmarkUrl:      ptr("https://example.com/bm"),
		AppMessagesUrl:   ptr("https://example.com/app/messages"),
		Position:         ptr(int32(3)),
	}
	w := messageBoardFromGenerated(gb)
	if !w.VisibleToClients || !w.InheritsStatus {
		t.Errorf("flags: %+v", w)
	}
	if w.BookmarkURL != "https://example.com/bm" {
		t.Errorf("BookmarkURL: got %q", w.BookmarkURL)
	}
	if w.AppMessagesURL != "https://example.com/app/messages" {
		t.Errorf("AppMessagesURL: got %q", w.AppMessagesURL)
	}
	if w.Position != 3 {
		t.Errorf("Position: got %d", w.Position)
	}
}

func TestForwardFromGenerated_PropagatesNewFields(t *testing.T) {
	gf := generated.Forward{
		Id:               42,
		Status:           "active",
		Title:            "F",
		Subject:          "subj",
		VisibleToClients: true,
		InheritsStatus:   true,
		BookmarkUrl:      ptr("https://example.com/bm"),
		SubscriptionUrl:  ptr("https://example.com/sub"),
		RepliesCount:     ptr(int32(5)),
		RepliesUrl:       ptr("https://example.com/replies"),
	}
	w := forwardFromGenerated(gf)
	if !w.VisibleToClients || !w.InheritsStatus || w.Title != "F" {
		t.Errorf("recording-shaped flags: %+v", w)
	}
	if w.BookmarkURL == "" || w.SubscriptionURL == "" {
		t.Errorf("URLs not propagated: %+v", w)
	}
	if w.RepliesCount != 5 || w.RepliesURL == "" {
		t.Errorf("Replies: count=%d url=%q", w.RepliesCount, w.RepliesURL)
	}
}

func TestForwardReplyFromGenerated_PropagatesNewFields(t *testing.T) {
	gr := generated.ForwardReply{
		Id:               42,
		Status:           "active",
		Title:            "FR",
		Content:          "x",
		VisibleToClients: true,
		InheritsStatus:   true,
		BookmarkUrl:      ptr("https://example.com/bm"),
		BoostsCount:      ptr(int32(3)),
		BoostsUrl:        ptr("https://example.com/boosts"),
	}
	w := forwardReplyFromGenerated(gr)
	if !w.VisibleToClients || !w.InheritsStatus || w.Title != "FR" {
		t.Errorf("flags: %+v", w)
	}
	if w.BookmarkURL == "" || w.BoostsURL == "" {
		t.Errorf("URLs not propagated: %+v", w)
	}
	if w.BoostsCount != 3 {
		t.Errorf("BoostsCount: %d", w.BoostsCount)
	}
}

func TestCampfireLineFromGenerated_PropagatesNewFields(t *testing.T) {
	gl := generated.CampfireLine{
		Id:          42,
		Status:      "active",
		Title:       "L",
		BookmarkUrl: ptr("https://example.com/bm"),
		BoostsCount: ptr(int32(3)),
		BoostsUrl:   ptr("https://example.com/boosts"),
	}
	w := campfireLineFromGenerated(gl)
	if w.BookmarkURL == "" || w.BoostsURL == "" {
		t.Errorf("URLs: %+v", w)
	}
	if w.BoostsCount != 3 {
		t.Errorf("BoostsCount: %d", w.BoostsCount)
	}
}

func TestScheduleEntryFromGenerated_PropagatesNewFields(t *testing.T) {
	ge := generated.ScheduleEntry{
		Id:          42,
		Status:      "active",
		Summary:     "s",
		BoostsCount: ptr(int32(3)),
		BoostsUrl:   ptr("https://example.com/boosts"),
	}
	w := scheduleEntryFromGenerated(ge)
	if w.BoostsCount != 3 || w.BoostsURL == "" {
		t.Errorf("Boosts: %+v", w)
	}
}

func TestQuestionAnswerFromGenerated_PropagatesNewFields(t *testing.T) {
	ga := generated.QuestionAnswer{
		Id:          42,
		Status:      "active",
		Title:       "A",
		Content:     "x",
		BoostsCount: ptr(int32(3)),
		BoostsUrl:   ptr("https://example.com/boosts"),
	}
	w := questionAnswerFromGenerated(ga)
	if w.BoostsCount != 3 || w.BoostsURL == "" {
		t.Errorf("Boosts: %+v", w)
	}
}

func TestTodolistFromGenerated_PropagatesNewFields(t *testing.T) {
	gtl := generated.Todolist{
		Id:          42,
		Status:      "active",
		Title:       "TL",
		BoostsCount: ptr(int32(3)),
		BoostsUrl:   ptr("https://example.com/boosts"),
	}
	w := todolistFromGenerated(gtl)
	if w.BoostsCount != 3 || w.BoostsURL == "" {
		t.Errorf("Boosts: %+v", w)
	}
}

func TestTimesheetEntryFromGenerated_PropagatesNewFields(t *testing.T) {
	ge := generated.TimesheetEntry{
		Id:               42,
		Date:             ptr(Date{Year: 2024, Month: time.January, Day: 15}),
		Hours:            ptr("1.5"),
		Status:           "active",
		Title:            "TE",
		Type:             "Timesheets::Entry",
		Url:              "https://example.com/u",
		AppUrl:           "https://example.com/au",
		BookmarkUrl:      ptr("https://example.com/bm"),
		VisibleToClients: true,
		InheritsStatus:   true,
	}
	w := timesheetEntryFromGenerated(ge)
	if w.Status != "active" || w.Title != "TE" || w.Type == "" || w.URL == "" || w.AppURL == "" || w.BookmarkURL == "" {
		t.Errorf("Recording-shape fields not propagated: %+v", w)
	}
	if !w.VisibleToClients || !w.InheritsStatus {
		t.Errorf("Flags not propagated: %+v", w)
	}
	if w.Date != "2024-01-15" {
		t.Errorf("Date = %q, want 2024-01-15", w.Date)
	}
}

func TestInboxFromGenerated_PropagatesNewFields(t *testing.T) {
	gi := generated.Inbox{
		Id:               42,
		Status:           "active",
		Title:            "IB",
		Position:         ptr(int32(5)),
		VisibleToClients: true,
		InheritsStatus:   true,
		BookmarkUrl:      ptr("https://example.com/bm"),
		ForwardsCount:    ptr(int32(12)),
		ForwardsUrl:      ptr("https://example.com/forwards"),
	}
	w := inboxFromGenerated(gi)
	if !w.VisibleToClients || !w.InheritsStatus {
		t.Errorf("flags: %+v", w)
	}
	if w.Position != 5 || w.BookmarkURL == "" || w.ForwardsCount != 12 || w.ForwardsURL == "" {
		t.Errorf("new fields: %+v", w)
	}
}

// -----------------------------------------------------------------------------
// Commit 4 — one-off structural fields
// -----------------------------------------------------------------------------

func TestCampfireFromGenerated_PropagatesNewFields(t *testing.T) {
	gc := generated.Campfire{
		Id:              42,
		Status:          "active",
		Title:           "C",
		Topic:           ptr("fellowship of the campfire"),
		Position:        ptr(int32(3)),
		BookmarkUrl:     ptr("https://example.com/bm"),
		SubscriptionUrl: ptr("https://example.com/sub"),
	}
	w := campfireFromGenerated(gc)
	if w.Topic != "fellowship of the campfire" {
		t.Errorf("Topic: got %q", w.Topic)
	}
	if w.Position != 3 {
		t.Errorf("Position: got %d", w.Position)
	}
	if w.BookmarkURL == "" || w.SubscriptionURL == "" {
		t.Errorf("URLs: %+v", w)
	}
}

func TestTemplateFromGenerated_PropagatesNewFields(t *testing.T) {
	gt := generated.Template{
		Id:     42,
		Name:   "T",
		Url:    ptr("https://example.com/u"),
		AppUrl: ptr("https://example.com/au"),
		Dock: []generated.DockItem{
			{Id: 1, Title: "Chat", Name: "campfire", Enabled: true, Url: "u1", AppUrl: "au1", Position: ptr(int32(0))},
			{Id: 2, Title: "Docs", Name: "vault", Enabled: false, Url: "u2", AppUrl: "au2", Position: ptr(int32(1))},
		},
	}
	w := templateFromGenerated(gt)
	if w.URL != "https://example.com/u" || w.AppURL != "https://example.com/au" {
		t.Errorf("URLs: %+v", w)
	}
	if len(w.Dock) != 2 {
		t.Fatalf("Dock len: got %d", len(w.Dock))
	}
	if w.Dock[0].Title != "Chat" || w.Dock[0].Name != "campfire" || !w.Dock[0].Enabled {
		t.Errorf("Dock[0]: %+v", w.Dock[0])
	}
	if w.Dock[1].Title != "Docs" || w.Dock[1].Name != "vault" || w.Dock[1].Enabled {
		t.Errorf("Dock[1]: %+v", w.Dock[1])
	}
}

// -----------------------------------------------------------------------------
// Direct-decode wrappers — JSON fixture tests
// -----------------------------------------------------------------------------

func TestNotification_DirectDecode_PropagatesNewFields(t *testing.T) {
	// BC5 forward-compat fields BubbleUpURL + BubbleUpAt plus the
	// one-off Creator + Participants + PreviewableAttachments fields
	// (added in commit 4).
	raw := []byte(`{
		"id": 1,
		"title": "Bubble",
		"created_at": "2024-01-01T00:00:00Z",
		"updated_at": "2024-01-02T00:00:00Z",
		"bubble_up_url": "https://example.com/bubble",
		"bubble_up_at": "2024-02-01T08:00:00Z",
		"creator": {
			"id": 7,
			"name": "Author",
			"personable_type": "User"
		},
		"participants": [
			{"id": 8, "name": "P1", "personable_type": "User"},
			{"id": 9, "name": "P2", "personable_type": "User"}
		],
		"previewable_attachments": [
			{"id": 100, "download_url": "https://example.com/d", "content_type": "image/png", "filename": "img.png", "byte_size": 1234, "width": 100, "height": 200}
		]
	}`)

	var n Notification
	if err := json.Unmarshal(raw, &n); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if n.BubbleUpURL != "https://example.com/bubble" {
		t.Errorf("BubbleUpURL: got %q", n.BubbleUpURL)
	}
	wantBubbleUpAt := time.Date(2024, 2, 1, 8, 0, 0, 0, time.UTC)
	if n.BubbleUpAt == nil {
		t.Error("BubbleUpAt: expected non-nil")
	} else if !n.BubbleUpAt.Equal(wantBubbleUpAt) {
		t.Errorf("BubbleUpAt: got %v, want %v", *n.BubbleUpAt, wantBubbleUpAt)
	}
	if n.Creator == nil || n.Creator.Name != "Author" {
		t.Errorf("Creator: %+v", n.Creator)
	}
	if len(n.Participants) != 2 {
		t.Errorf("Participants: got %d", len(n.Participants))
	}
	if len(n.PreviewableAttachments) != 1 {
		t.Fatalf("PreviewableAttachments: got %d", len(n.PreviewableAttachments))
	}
	pa := n.PreviewableAttachments[0]
	if pa.ID == nil || *pa.ID != 100 || pa.DownloadURL == "" || pa.ContentType == "" || pa.ByteSize != 1234 {
		t.Errorf("PreviewableAttachment[0]: %+v", pa)
	}
}

func TestNotificationsResult_DirectDecode_PropagatesNewFields(t *testing.T) {
	// BC5 forward-compat fields BubbleUps + ScheduledBubbleUps on the
	// envelope.
	raw := []byte(`{
		"unreads": [],
		"reads": [],
		"memories": [],
		"bubble_ups": [
			{"id": 1, "title": "Today", "created_at": "2024-01-01T00:00:00Z", "updated_at": "2024-01-02T00:00:00Z"}
		],
		"scheduled_bubble_ups": [
			{"id": 2, "title": "Future", "created_at": "2024-01-01T00:00:00Z", "updated_at": "2024-01-02T00:00:00Z", "bubble_up_at": "2024-02-01T08:00:00Z"}
		]
	}`)

	var r NotificationsResult
	if err := json.Unmarshal(raw, &r); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if len(r.BubbleUps) != 1 || r.BubbleUps[0].Title != "Today" {
		t.Errorf("BubbleUps: %+v", r.BubbleUps)
	}
	if len(r.ScheduledBubbleUps) != 1 || r.ScheduledBubbleUps[0].Title != "Future" {
		t.Errorf("ScheduledBubbleUps: %+v", r.ScheduledBubbleUps)
	}
	wantBubbleUpAt := time.Date(2024, 2, 1, 8, 0, 0, 0, time.UTC)
	if got := r.ScheduledBubbleUps[0].BubbleUpAt; got == nil {
		t.Error("ScheduledBubbleUps[0].BubbleUpAt: expected non-nil")
	} else if !got.Equal(wantBubbleUpAt) {
		t.Errorf("ScheduledBubbleUps[0].BubbleUpAt: got %v, want %v", *got, wantBubbleUpAt)
	}
	// BubbleUps entry has no scheduled time → pointer stays nil (omits cleanly).
	if r.BubbleUps[0].BubbleUpAt != nil {
		t.Errorf("BubbleUps[0].BubbleUpAt: expected nil, got %v", *r.BubbleUps[0].BubbleUpAt)
	}
}

func TestMyAssignment_DirectDecode_PropagatesNewFields(t *testing.T) {
	// MyAssignment is direct-decode. Its fields predate this PR but the
	// drift check exercises the contract; this test pins the JSON shape.
	raw := []byte(`{
		"id": 1,
		"type": "Todo",
		"content": "Do thing",
		"completed": false,
		"due_on": "2024-02-15",
		"starts_on": "2024-02-01",
		"comments_count": 3,
		"app_url": "https://example.com/app/1",
		"assignees": [{"id": 7, "name": "A", "avatar_url": "u"}],
		"bucket": {"id": 9, "name": "Project", "app_url": "au"},
		"parent": {"id": 11, "title": "List", "app_url": "au"}
	}`)
	var a MyAssignment
	if err := json.Unmarshal(raw, &a); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if a.ID != 1 || a.Type != "Todo" || a.Content != "Do thing" || a.CommentsCount != 3 || a.AppURL == "" {
		t.Errorf("base fields: %+v", a)
	}
	if a.DueOn != "2024-02-15" || a.StartsOn != "2024-02-01" {
		t.Errorf("dates: %+v", a)
	}
	if len(a.Assignees) != 1 || a.Assignees[0].Name != "A" {
		t.Errorf("Assignees: %+v", a.Assignees)
	}
}

func TestGauge_DirectDecode_PropagatesNewFields(t *testing.T) {
	raw := []byte(`{
		"id": 1,
		"title": "G",
		"creator": {"id": 7, "name": "Author"},
		"bucket": {"id": 9, "name": "Project", "type": "Project"}
	}`)
	var g Gauge
	if err := json.Unmarshal(raw, &g); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if g.Creator == nil || g.Creator.Name != "Author" {
		t.Errorf("Creator: %+v", g.Creator)
	}
	if g.Bucket == nil || g.Bucket.Name != "Project" {
		t.Errorf("Bucket: %+v", g.Bucket)
	}
}

func TestGaugeNeedle_DirectDecode_PropagatesNewFields(t *testing.T) {
	raw := []byte(`{
		"id": 1,
		"title": "GN",
		"creator": {"id": 7, "name": "Author"},
		"bucket": {"id": 9, "name": "Project", "type": "Project"},
		"parent": {"id": 11, "title": "G", "type": "Gauge", "url": "u", "app_url": "au"}
	}`)
	var n GaugeNeedle
	if err := json.Unmarshal(raw, &n); err != nil {
		t.Fatalf("decode: %v", err)
	}
	if n.Creator == nil || n.Creator.Name != "Author" {
		t.Errorf("Creator: %+v", n.Creator)
	}
	if n.Bucket == nil || n.Bucket.Name != "Project" {
		t.Errorf("Bucket: %+v", n.Bucket)
	}
	if n.Parent == nil || n.Parent.Title != "G" {
		t.Errorf("Parent: %+v", n.Parent)
	}
}

// TestGauge_StringCreatorID_NormalizedDecode verifies the gauge service decode
// path (decodeGaugePayload -> normalizeEmbeddedPeopleJSON) coerces a string
// creator id with no personable_type into Gauge.Creator.ID (a plain int64). A
// raw json.Unmarshal would fail here, which is the regression the gauge Creator
// field would otherwise reintroduce.
func TestGauge_StringCreatorID_NormalizedDecode(t *testing.T) {
	raw := []byte(`{
		"id": 1,
		"title": "G",
		"creator": {"id": "1049715914", "name": "Author"},
		"bucket": {"id": 9, "name": "Project", "type": "Project"}
	}`)
	var g Gauge
	if err := decodeGaugePayload(raw, &g); err != nil {
		t.Fatalf("decode (string creator.id without personable_type should not crash): %v", err)
	}
	if g.Creator == nil {
		t.Fatal("expected Creator to be populated")
	}
	if g.Creator.ID != 1049715914 {
		t.Errorf("expected creator.id 1049715914, got %d", g.Creator.ID)
	}
	if g.Creator.Name != "Author" {
		t.Errorf("expected creator name Author, got %q", g.Creator.Name)
	}

	// Sentinel id collapses to 0 with the label preserved.
	rawSentinel := []byte(`{
		"id": 2,
		"title": "G2",
		"creator": {"id": "basecamp", "name": "Basecamp", "personable_type": "LocalPerson"}
	}`)
	var g2 Gauge
	if err := decodeGaugePayload(rawSentinel, &g2); err != nil {
		t.Fatalf("decode (sentinel creator.id should not crash): %v", err)
	}
	if g2.Creator == nil || g2.Creator.ID != 0 || g2.Creator.SystemLabel != "basecamp" {
		t.Errorf("expected sentinel creator normalized to id 0 + system_label basecamp, got %+v", g2.Creator)
	}
}

// TestRequiredBools_FalseMarshalsExplicitly pins the behavioral change from
// dropping omitempty on visible_to_clients / inherits_status: a false value must
// now serialize the key rather than omit it, matching the generated structs
// where these booleans are required. Marshaling each wrapper with the fields
// left false and asserting the keys are present would fail if omitempty crept
// back onto either tag.
func TestRequiredBools_FalseMarshalsExplicitly(t *testing.T) {
	hasKey := func(t *testing.T, v any, keys ...string) {
		t.Helper()
		b, err := json.Marshal(v)
		if err != nil {
			t.Fatalf("marshal %T: %v", v, err)
		}
		var m map[string]json.RawMessage
		if err := json.Unmarshal(b, &m); err != nil {
			t.Fatalf("unmarshal %T back to map: %v", v, err)
		}
		for _, k := range keys {
			raw, ok := m[k]
			if !ok {
				t.Errorf("%T marshaled without key %q (omitempty dropped a false value): %s", v, k, b)
				continue
			}
			if string(raw) != "false" {
				t.Errorf("%T key %q: expected false, got %s", v, k, raw)
			}
		}
	}

	// Each left zero-valued (false) on purpose.
	hasKey(t, Todo{}, "visible_to_clients")
	hasKey(t, Comment{}, "visible_to_clients", "inherits_status")
	hasKey(t, Message{}, "visible_to_clients", "inherits_status")
	hasKey(t, MessageBoard{}, "visible_to_clients", "inherits_status")
	hasKey(t, Inbox{}, "visible_to_clients", "inherits_status")
	hasKey(t, Forward{}, "visible_to_clients", "inherits_status")
	hasKey(t, ForwardReply{}, "visible_to_clients", "inherits_status")
	hasKey(t, TimesheetEntry{}, "visible_to_clients", "inherits_status")
}

// assertTimestampPropagated compares a wrapper timestamp string against the
// generated pointer it came from, treating nil as "must be empty" rather than
// dereferencing it.
func assertTimestampPropagated(t *testing.T, name string, generated *time.Time, got string) {
	t.Helper()
	if generated == nil {
		if got != "" {
			t.Errorf("%s: got %q, want empty for an absent value", name, got)
		}
		return
	}
	if want := generated.Format("2006-01-02T15:04:05Z07:00"); got != want {
		t.Errorf("%s: got %q, want %q", name, got, want)
	}
}
