package basecamp

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"reflect"
	"strings"
	"testing"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
	"github.com/basecamp/basecamp-sdk/go/pkg/types"
)

// This file pins the exact bytes the six former body-map sites put on the
// wire (#653). Every expectation was captured from the hand-marshaled map
// implementations before the sites moved to the generated request types: the
// tests are the invariant, the swap is the change. Byte-level equality is
// deliberate — key order, explicit-empty values ("" clears, [] lists), and
// the presence or absence of every omitted member are the contract being
// preserved. Shapes cover every branch of the old map-building code.

// captureBodies wires a handler that records the raw body of every non-GET
// request and answers GETs with getBody and writes with putBody.
func captureBodies(t *testing.T, bodies *[]string, getBody, putBody string) http.HandlerFunc {
	t.Helper()
	return func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		if r.Method == http.MethodGet {
			w.WriteHeader(200)
			_, _ = w.Write([]byte(getBody))
			return
		}
		b, _ := io.ReadAll(r.Body)
		*bodies = append(*bodies, string(b))
		w.WriteHeader(200)
		_, _ = w.Write([]byte(putBody))
	}
}

func TestTodosReplaceBodyBytes(t *testing.T) {
	for _, tc := range []struct {
		name string
		call func(svc *TodosService) error
		want string
	}{
		{
			// Replace: every optional branch of the sharp builder set.
			name: "replace full",
			call: func(svc *TodosService) error {
				_, err := svc.Replace(context.Background(), 42, &ReplaceTodoRequest{
					Content:                 "Ship it",
					Description:             "Do the thing",
					AssigneeIDs:             []int64{1, 2},
					CompletionSubscriberIDs: []int64{3},
					Notify:                  true,
					DueOn:                   "2025-04-01",
					StartsOn:                "2025-03-01",
				})
				return err
			},
			want: `{"assignee_ids":[1,2],"completion_subscriber_ids":[3],"content":"Ship it","description":"Do the thing","due_on":"2025-04-01","notify":true,"starts_on":"2025-03-01"}`,
		},
		{
			// Replace: every optional branch unset. Each clearable field goes on
			// the wire as its clear (SPEC §18, Explicit Clears); notify and the
			// repetition schedule stay off it.
			name: "replace minimal",
			call: func(svc *TodosService) error {
				_, err := svc.Replace(context.Background(), 42, &ReplaceTodoRequest{Content: "Ship it"})
				return err
			},
			want: `{"assignee_ids":[],"completion_subscriber_ids":[],"content":"Ship it","description":"","due_on":"","starts_on":""}`,
		},
		{
			// Replace naming only a start date: the unset due date is sent as
			// the start date, which BC3 stores for the omission (Todo#starts_on=
			// fills a blank due date); an explicit "" would clear both.
			name: "replace start date only",
			call: func(svc *TodosService) error {
				_, err := svc.Replace(context.Background(), 42, &ReplaceTodoRequest{Content: "Ship it", StartsOn: "2025-03-01"})
				return err
			},
			want: `{"assignee_ids":[],"completion_subscriber_ids":[],"content":"Ship it","description":"","due_on":"2025-03-01","starts_on":"2025-03-01"}`,
		},
		{
			// Replace naming only a due date: the start date is cleared.
			name: "replace due date only",
			call: func(svc *TodosService) error {
				_, err := svc.Replace(context.Background(), 42, &ReplaceTodoRequest{Content: "Ship it", DueOn: "2025-04-01"})
				return err
			},
			want: `{"assignee_ids":[],"completion_subscriber_ids":[],"content":"Ship it","description":"","due_on":"2025-04-01","starts_on":""}`,
		},
		{
			// The re-marshal behind the date clears keeps an id beyond 2^53
			// exact: it is never decoded into a float.
			name: "replace keeps large ids exact",
			call: func(svc *TodosService) error {
				_, err := svc.Replace(context.Background(), 42, &ReplaceTodoRequest{Content: "Ship it", AssigneeIDs: []int64{9007199254740993}})
				return err
			},
			want: `{"assignee_ids":[9007199254740993],"completion_subscriber_ids":[],"content":"Ship it","description":"","due_on":"","starts_on":""}`,
		},
		{
			// Edit clearing everything: description and both dates go as "" and
			// both ID lists as explicit [] (clears survive the PUT); false notify
			// stays off the wire.
			name: "edit clear all",
			call: func(svc *TodosService) error {
				_, err := svc.Edit(context.Background(), 42, func(f *TodoFields) error {
					f.SetContent("Keep")
					f.SetDescription("")
					f.SetAssigneeIDs(nil)
					f.SetCompletionSubscriberIDs(nil)
					f.SetDueOn("")
					f.SetStartsOn("")
					f.Notify = false
					return nil
				})
				return err
			},
			want: `{"assignee_ids":[],"completion_subscriber_ids":[],"content":"Keep","description":"","due_on":"","starts_on":""}`,
		},
		{
			// Edit setting the date/notify branches of partialBody.
			name: "edit set dates and notify",
			call: func(svc *TodosService) error {
				_, err := svc.Edit(context.Background(), 42, func(f *TodoFields) error {
					f.SetContent("C")
					f.SetDescription("d")
					f.SetAssigneeIDs([]int64{1})
					f.SetDueOn("2025-04-01")
					f.SetStartsOn("2025-03-01")
					f.Notify = true
					return nil
				})
				return err
			},
			want: `{"assignee_ids":[1],"content":"C","description":"d","due_on":"2025-04-01","notify":true,"starts_on":"2025-03-01"}`,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var bodies []string
			svc := testTodosServer(t, captureBodies(t, &bodies,
				`{"id":42,"content":"Old","description":"old desc"}`,
				`{"id":42,"content":"x"}`))
			if err := tc.call(svc); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if len(bodies) != 1 {
				t.Fatalf("expected 1 write, got %d", len(bodies))
			}
			if bodies[0] != tc.want {
				t.Errorf("body = %s, want %s", bodies[0], tc.want)
			}
		})
	}
}

func TestDocumentsReplaceBodyBytes(t *testing.T) {
	for _, tc := range []struct {
		name string
		call func(svc *DocumentsService) error
		want string
	}{
		{
			name: "replace title only",
			call: func(svc *DocumentsService) error {
				title := "T2"
				_, err := svc.Replace(context.Background(), 7, &ReplaceDocumentRequest{Title: &title})
				return err
			},
			want: `{"content":"","title":"T2"}`,
		},
		{
			name: "replace content only",
			call: func(svc *DocumentsService) error {
				content := "New words"
				_, err := svc.Replace(context.Background(), 7, &ReplaceDocumentRequest{Content: &content})
				return err
			},
			want: `{"content":"New words","title":""}`,
		},
		{
			// Edit clearing content: only the field set goes out, and ""
			// is the clear.
			name: "edit clear content",
			call: func(svc *DocumentsService) error {
				_, err := svc.Edit(context.Background(), 7, func(f *DocumentFields) error {
					f.SetContent("")
					return nil
				})
				return err
			},
			want: `{"content":""}`,
		},
		{
			// Update: one PUT of the set field alone, no read.
			name: "update title only",
			call: func(svc *DocumentsService) error {
				_, err := svc.Update(context.Background(), 7, &UpdateDocumentRequest{Title: "New"})
				return err
			},
			want: `{"title":"New"}`,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var bodies []string
			svc := testDocumentsServer(t, captureBodies(t, &bodies,
				`{"id":7,"title":"Doc","content":"old"}`,
				`{"id":7,"title":"t","content":"c"}`))
			if err := tc.call(svc); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if len(bodies) != 1 {
				t.Fatalf("expected 1 write, got %d", len(bodies))
			}
			if bodies[0] != tc.want {
				t.Errorf("body = %s, want %s", bodies[0], tc.want)
			}
		})
	}
}

func TestSchedulesReplaceEntryBodyBytes(t *testing.T) {
	strp := func(s string) *string { return &s }
	boolp := func(b bool) *bool { return &b }

	for _, tc := range []struct {
		name string
		call func(svc *SchedulesService) error
		want string
	}{
		{
			name: "replace minimal",
			call: func(svc *SchedulesService) error {
				_, err := svc.ReplaceEntry(context.Background(), 9, &ReplaceScheduleEntryRequest{
					StartsAt: strp("2026-06-01"),
					EndsAt:   strp("2026-06-02"),
				})
				return err
			},
			// The replaced fields go as their clears; the carve-outs and notify
			// stay off the wire.
			want: `{"all_day":false,"description":"","ends_at":"2026-06-02","starts_at":"2026-06-01","summary":""}`,
		},
		{
			// Every optional branch of the sharp builder set, including a
			// false highlighted (an explicit write, not an omission).
			name: "replace full",
			call: func(svc *SchedulesService) error {
				ids := []int64{1, 2}
				_, err := svc.ReplaceEntry(context.Background(), 9, &ReplaceScheduleEntryRequest{
					Summary:        strp("S"),
					StartsAt:       strp("2026-06-01"),
					EndsAt:         strp("2026-06-02"),
					Description:    strp("d"),
					AllDay:         boolp(true),
					ParticipantIDs: &ids,
					Notify:         boolp(true),
					URL:            strp("https://call.example"),
					Highlighted:    boolp(false),
				})
				return err
			},
			want: `{"all_day":true,"description":"d","ends_at":"2026-06-02","highlighted":false,"notify":true,"participant_ids":[1,2],"starts_at":"2026-06-01","summary":"S","url":"https://call.example"}`,
		},
		{
			// A pointer to a nil slice is the explicit "remove everyone", and
			// it must reach the wire as [] rather than null.
			name: "replace explicit empty participants",
			call: func(svc *SchedulesService) error {
				var ids []int64
				_, err := svc.ReplaceEntry(context.Background(), 9, &ReplaceScheduleEntryRequest{
					StartsAt:       strp("2026-06-01"),
					EndsAt:         strp("2026-06-02"),
					ParticipantIDs: &ids,
				})
				return err
			},
			want: `{"all_day":false,"description":"","ends_at":"2026-06-02","participant_ids":[],"starts_at":"2026-06-01","summary":""}`,
		},
		{
			// EditEntry sends exactly the fields the callback set, clears
			// included — here a "" description, an [] participants clear and
			// a "" url clear.
			name: "edit touched carve-outs",
			call: func(svc *SchedulesService) error {
				_, err := svc.EditEntry(context.Background(), 9, func(f *ScheduleEntryFields) error {
					f.SetDescription("")
					f.SetParticipantIDs(nil)
					f.SetURL("")
					return nil
				})
				return err
			},
			want: `{"description":"","participant_ids":[],"url":""}`,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var bodies []string
			svc := testSchedulesServer(t, captureBodies(t, &bodies,
				`{"id":9,"summary":"S","starts_at":"2026-06-01T09:00:00Z","ends_at":"2026-06-01T10:00:00Z","description":"ignored","all_day":false}`,
				`{"id":9,"summary":"S"}`))
			if err := tc.call(svc); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if len(bodies) != 1 {
				t.Fatalf("expected 1 write, got %d", len(bodies))
			}
			if bodies[0] != tc.want {
				t.Errorf("body = %s, want %s", bodies[0], tc.want)
			}
		})
	}
}

func TestTodolistsReplaceBodyBytes(t *testing.T) {
	for _, tc := range []struct {
		name string
		call func(t *testing.T, bodies *[]string) error
		want string
	}{
		{
			name: "replace name only",
			call: func(t *testing.T, bodies *[]string) error {
				svc := testTodolistsServer(t, captureBodies(t, bodies,
					`{"id":3,"name":"List","description":"old"}`,
					`{"id":3,"name":"L"}`))
				_, err := svc.Replace(context.Background(), 3, &ReplaceTodolistRequest{Name: "L"})
				return err
			},
			want: `{"description":"","name":"L"}`,
		},
		{
			name: "replace with description",
			call: func(t *testing.T, bodies *[]string) error {
				svc := testTodolistsServer(t, captureBodies(t, bodies,
					`{"id":3,"name":"List","description":"old"}`,
					`{"id":3,"name":"L"}`))
				_, err := svc.Replace(context.Background(), 3, &ReplaceTodolistRequest{Name: "L", Description: "d"})
				return err
			},
			want: `{"description":"d","name":"L"}`,
		},
		{
			// Edit clearing the description: the "" clear reaches the wire
			// present-and-empty, alone.
			name: "edit clear description",
			call: func(t *testing.T, bodies *[]string) error {
				svc := testTodolistsServer(t, captureBodies(t, bodies,
					`{"id":3,"name":"List","description":"old"}`,
					`{"id":3,"name":"List"}`))
				_, err := svc.Edit(context.Background(), 3, func(f *TodolistFields) error {
					f.SetDescription("")
					return nil
				})
				return err
			},
			want: `{"description":""}`,
		},
		{
			name: "group replace with description",
			call: func(t *testing.T, bodies *[]string) error {
				svc := testTodolistGroupsServer(t, captureBodies(t, bodies,
					`{"id":4,"name":"Group","description":"old"}`,
					`{"id":4,"name":"G"}`))
				_, err := svc.Replace(context.Background(), 4, &ReplaceTodolistGroupRequest{Name: "G", Description: "gd"})
				return err
			},
			want: `{"description":"gd","name":"G"}`,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var bodies []string
			if err := tc.call(t, &bodies); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if len(bodies) != 1 {
				t.Fatalf("expected 1 write, got %d", len(bodies))
			}
			if bodies[0] != tc.want {
				t.Errorf("body = %s, want %s", bodies[0], tc.want)
			}
		})
	}
}

func TestPeopleUpdateMyProfileBodyBytes(t *testing.T) {
	strp := func(s string) *string { return &s }

	for _, tc := range []struct {
		name string
		req  *UpdateMyProfileRequest
		want string
	}{
		{
			// Every branch set, including an explicit "" clear for bio: a
			// non-nil pointer to the empty string must reach the wire.
			name: "full with explicit empty bio",
			req: &UpdateMyProfileRequest{
				Name:         strp("N"),
				EmailAddress: strp("e@x.co"),
				Title:        strp("Dev"),
				Bio:          strp(""),
				Location:     strp("Chi"),
				TimeZoneName: strp("America/Chicago"),
				FirstWeekDay: func() *FirstWeekDay { d := FirstWeekDayMonday; return &d }(),
				TimeFormat:   strp("12h"),
			},
			want: `{"bio":"","email_address":"e@x.co","first_week_day":"Monday","location":"Chi","name":"N","time_format":"12h","time_zone_name":"America/Chicago","title":"Dev"}`,
		},
		{
			name: "sparse",
			req:  &UpdateMyProfileRequest{Name: strp("N")},
			want: `{"name":"N"}`,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var bodies []string
			svc := testPeopleServer(t, captureBodies(t, &bodies, `{}`, `{}`))
			if err := svc.UpdateMyProfile(context.Background(), tc.req); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if len(bodies) != 1 {
				t.Fatalf("expected 1 write, got %d", len(bodies))
			}
			if bodies[0] != tc.want {
				t.Errorf("body = %s, want %s", bodies[0], tc.want)
			}
		})
	}
}

func TestUpdateAnswerBodyBytes(t *testing.T) {
	var bodies []string
	svc := testCheckinsServer(t, captureBodies(t, &bodies, `{}`, `{}`))
	err := svc.UpdateAnswer(context.Background(), 5, &UpdateAnswerRequest{
		Content: "Done",
		GroupOn: "2025-03-01",
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(bodies) != 1 {
		t.Fatalf("expected 1 write, got %d", len(bodies))
	}
	const want = `{"content":"Done","group_on":"2025-03-01"}`
	if bodies[0] != want {
		t.Errorf("body = %s, want %s", bodies[0], want)
	}
}

// TestMessagesUpdateBodyBytes pins the wire bytes of MessagesService.Update's
// hand-marshaled body across the category branches: an integer sets it, an
// explicit clear sends category_id as "" (never null — SPEC §18, BC3 blank-cast
// per basecamp/bc3#12521), an unaddressed category stays off the wire, and
// ClearCategory wins over CategoryID when both are set.
func TestMessagesUpdateBodyBytes(t *testing.T) {
	for _, tc := range []struct {
		name string
		req  *UpdateMessageRequest
		want string
	}{
		{
			name: "set category by id",
			req:  &UpdateMessageRequest{CategoryID: 1069479341},
			want: `{"category_id":1069479341}`,
		},
		{
			// The clear the generated *int64 category_id cannot express: "" on
			// the wire, not null, not omission.
			name: "clear category sends empty string",
			req:  &UpdateMessageRequest{ClearCategory: true},
			want: `{"category_id":""}`,
		},
		{
			// Neither field addressed: category_id stays off the wire so the
			// existing category is left unchanged.
			name: "leave category unaddressed",
			req:  &UpdateMessageRequest{Subject: "Just the subject"},
			want: `{"subject":"Just the subject"}`,
		},
		{
			// No conflict precedent in the generated surface (CardsService uses a
			// single pointer), so the documented rule is ClearCategory wins.
			name: "clear wins over set",
			req:  &UpdateMessageRequest{CategoryID: 42, ClearCategory: true},
			want: `{"category_id":""}`,
		},
		{
			name: "set alongside other fields",
			req:  &UpdateMessageRequest{Subject: "S", Content: "Body", Status: "active", CategoryID: 7},
			want: `{"category_id":7,"content":"Body","status":"active","subject":"S"}`,
		},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var bodies []string
			svc := testMessagesServer(t, captureBodies(t, &bodies,
				`{"id":123}`, `{"id":123}`))
			if _, err := svc.Update(context.Background(), 123, tc.req); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if len(bodies) != 1 {
				t.Fatalf("expected 1 write, got %d", len(bodies))
			}
			if bodies[0] != tc.want {
				t.Errorf("body = %s, want %s", bodies[0], tc.want)
			}
		})
	}
}

// TestDatePointerCannotSpellEmptyDueOnClear proves the inexpressibility that
// keeps CardsService.UpdateVerbatim and CardStepsService.Update on hand-
// marshaled maps (SPEC §18 rule 1 carve-out): their explicit due-date clear
// is spelled `"due_on": ""` — the one clear encoding all six SDKs can produce
// identically, since body compaction (SPEC §18) strips JSON nulls in five of
// them, and BC3 blank-casts "" to nil (basecamp/bc3#12521). A `*types.Date`
// member has exactly three spellings — absent (nil pointer), null (zero
// Date), and a real date — so `""` is unreachable through the generated
// request type, and switching the wire to null would both violate the body-
// compaction rule and change the pinned cross-SDK contract.
func TestDatePointerCannotSpellEmptyDueOnClear(t *testing.T) {
	type body struct {
		DueOn *types.Date `json:"due_on,omitempty"`
	}

	if b, _ := json.Marshal(body{}); string(b) != `{}` {
		t.Errorf("nil pointer: got %s, want {}", b)
	}
	if b, _ := json.Marshal(body{DueOn: &types.Date{}}); string(b) != `{"due_on":null}` {
		t.Errorf("zero Date: got %s, want {\"due_on\":null}", b)
	}
	d, err := types.ParseDate("2025-04-01")
	if err != nil {
		t.Fatal(err)
	}
	if b, _ := json.Marshal(body{DueOn: &d}); string(b) != `{"due_on":"2025-04-01"}` {
		t.Errorf("parsed Date: got %s, want {\"due_on\":\"2025-04-01\"}", b)
	}
	// The three cases above are exhaustive over *types.Date's states; none of
	// them is `{"due_on":""}`, which is the encoding the card sites must send.
}

// updateFieldValue is a value for one field of an Update request type, set so
// the field reaches the wire.
func updateFieldValue(t *testing.T, f reflect.StructField) reflect.Value {
	t.Helper()
	interval := 2
	switch f.Type {
	case reflect.TypeFor[string]():
		if strings.HasSuffix(f.Name, "On") {
			return reflect.ValueOf("2024-03-01")
		}
		return reflect.ValueOf("x")
	case reflect.TypeFor[bool]():
		return reflect.ValueOf(true)
	case reflect.TypeFor[[]int64]():
		return reflect.ValueOf([]int64{1})
	case reflect.TypeFor[*string]():
		return reflect.ValueOf(new("x"))
	case reflect.TypeFor[*bool]():
		return reflect.ValueOf(new(true))
	case reflect.TypeFor[*[]int64]():
		return reflect.ValueOf(&[]int64{1})
	case reflect.TypeFor[*TodoRepetitionScheduleAttributes]():
		return reflect.ValueOf(&TodoRepetitionScheduleAttributes{
			Schedule: TodoRepetitionPattern{Frequency: RecurrenceFrequencyCustomWeek, WeekInterval: &interval},
		})
	}
	t.Fatalf("%s: no test value for %v; add one", f.Name, f.Type)
	return reflect.Value{}
}

// TestUpdateSendsExactlyTheFieldSet walks every field of each Update request
// type by reflection, sets that one field, and asserts the write is one PUT
// whose body holds exactly that field's key. UpdateEntry reads first, only to
// refuse a recurring entry, so its PUT follows one GET. A field Update forgot to send,
// a key it misspelled, or a read-back or clear it added would each fail here,
// including for a field added to a request type later. A Clear<Field> flag
// (json:"-") must send exactly <Field>'s key, as "".
func TestUpdateSendsExactlyTheFieldSet(t *testing.T) {
	for _, tc := range []struct {
		name     string
		reqType  reflect.Type
		response string
		path     string
		reads    bool
		call     func(a *AccountClient, req any) error
	}{
		{"todo", reflect.TypeFor[UpdateTodoRequest](), "todo", "/1/todos/9.json", false,
			func(a *AccountClient, req any) error {
				_, err := a.Todos().Update(context.Background(), 9, req.(*UpdateTodoRequest))
				return err
			}},
		{"todolist", reflect.TypeFor[UpdateTodolistRequest](), "todolist", "/1/todolists/9.json", false,
			func(a *AccountClient, req any) error {
				_, err := a.Todolists().Update(context.Background(), 9, req.(*UpdateTodolistRequest))
				return err
			}},
		{"document", reflect.TypeFor[UpdateDocumentRequest](), "document", "/1/documents/9.json", false,
			func(a *AccountClient, req any) error {
				_, err := a.Documents().Update(context.Background(), 9, req.(*UpdateDocumentRequest))
				return err
			}},
		{"schedule entry", reflect.TypeFor[UpdateScheduleEntryRequest](), "entry", "/1/schedule_entries/9.json", true,
			func(a *AccountClient, req any) error {
				_, err := a.Schedules().UpdateEntry(context.Background(), 9, req.(*UpdateScheduleEntryRequest))
				return err
			}},
	} {
		responses := map[string][]byte{
			"todo":     loadTodosFixture(t, "get.json"),
			"todolist": loadTodolistsFixture(t, "get.json"),
			"document": []byte(`{"id":9,"title":"t","content":"c"}`),
			"entry":    patchScheduleEntryFixture(t, scheduleEntryReadBack(t), map[string]any{"id": 9}),
		}
		for i := range tc.reqType.NumField() {
			field := tc.reqType.Field(i)
			key, _, _ := strings.Cut(field.Tag.Get("json"), ",")
			wantValue := ""
			if key == "-" {
				cleared, ok := tc.reqType.FieldByName(strings.TrimPrefix(field.Name, "Clear"))
				if !ok || !strings.HasPrefix(field.Name, "Clear") || field.Type.Kind() != reflect.Bool {
					t.Fatalf("%s.%s: a field off the wire must be a Clear<Field> bool flag", tc.reqType.Name(), field.Name)
				}
				key, _, _ = strings.Cut(cleared.Tag.Get("json"), ",")
				wantValue = `""`
			}
			t.Run(tc.name+"/"+field.Name, func(t *testing.T) {
				var seen []string
				var body map[string]json.RawMessage
				srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
					seen = append(seen, r.Method+" "+r.URL.Path)
					if r.Method == http.MethodPut {
						raw, _ := io.ReadAll(r.Body)
						_ = json.Unmarshal(raw, &body)
					}
					w.Header().Set("Content-Type", "application/json")
					_, _ = w.Write(responses[tc.response])
				}))
				defer srv.Close()
				cfg := DefaultConfig()
				cfg.BaseURL = srv.URL
				account := NewClient(cfg, &StaticTokenProvider{Token: "t"}).ForAccount("1")

				req := reflect.New(tc.reqType)
				req.Elem().Field(i).Set(updateFieldValue(t, field))
				if err := tc.call(account, req.Interface()); err != nil {
					t.Fatalf("unexpected error: %v", err)
				}
				want := []string{"PUT " + tc.path}
				if tc.reads {
					want = []string{"GET " + tc.path, "PUT " + tc.path}
				}
				if !reflect.DeepEqual(seen, want) {
					t.Fatalf("requests = %v, want %v", seen, want)
				}
				if _, ok := body[key]; !ok || len(body) != 1 {
					t.Errorf("body keys = %v, want exactly %q", keysOf(body), key)
				}
				if wantValue != "" && string(body[key]) != wantValue {
					t.Errorf("%s = %s, want %s", key, body[key], wantValue)
				}
			})
		}
	}
}

func keysOf(m map[string]json.RawMessage) []string {
	keys := make([]string, 0, len(m))
	for k := range m {
		keys = append(keys, k)
	}
	return keys
}

// TestPartialBodyKeysAreGeneratedRequestKeys holds the bodies the Go Update
// methods send for to-dos, lists and entries, built from the generated
// *PartialRequestContent types (SPEC §18 rule 1), to the generated request
// schema: with every field set at once, each key on the wire must be a json
// tag of the full generated request the operation sends, so a partial type
// that drifts from it, or a date clear spliced in by hand, fails here rather
// than on the server.
func TestPartialBodyKeysAreGeneratedRequestKeys(t *testing.T) {
	for _, tc := range []struct {
		name      string
		reqType   reflect.Type
		generated reflect.Type
		response  func(*testing.T) []byte
		call      func(a *AccountClient, req any) error
	}{
		{"todo", reflect.TypeFor[UpdateTodoRequest](), reflect.TypeFor[generated.ReplaceTodoRequestContent](),
			func(t *testing.T) []byte { return loadTodosFixture(t, "get.json") },
			func(a *AccountClient, req any) error {
				_, err := a.Todos().Update(context.Background(), 9, req.(*UpdateTodoRequest))
				return err
			}},
		{"todolist", reflect.TypeFor[UpdateTodolistRequest](), reflect.TypeFor[generated.UpdateTodolistOrGroupRequestContent](),
			func(t *testing.T) []byte { return loadTodolistsFixture(t, "get.json") },
			func(a *AccountClient, req any) error {
				_, err := a.Todolists().Update(context.Background(), 9, req.(*UpdateTodolistRequest))
				return err
			}},
		{"schedule entry", reflect.TypeFor[UpdateScheduleEntryRequest](), reflect.TypeFor[generated.ReplaceScheduleEntryRequestContent](),
			func(t *testing.T) []byte {
				return patchScheduleEntryFixture(t, scheduleEntryReadBack(t), map[string]any{"id": 9})
			},
			func(a *AccountClient, req any) error {
				_, err := a.Schedules().UpdateEntry(context.Background(), 9, req.(*UpdateScheduleEntryRequest))
				return err
			}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			tags := map[string]bool{}
			for i := range tc.generated.NumField() {
				name, _, _ := strings.Cut(tc.generated.Field(i).Tag.Get("json"), ",")
				tags[name] = true
			}
			response := tc.response(t)
			var body map[string]json.RawMessage
			srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if r.Method == http.MethodPut {
					raw, _ := io.ReadAll(r.Body)
					_ = json.Unmarshal(raw, &body)
				}
				w.Header().Set("Content-Type", "application/json")
				_, _ = w.Write(response)
			}))
			defer srv.Close()
			cfg := DefaultConfig()
			cfg.BaseURL = srv.URL
			account := NewClient(cfg, &StaticTokenProvider{Token: "t"}).ForAccount("1")

			req := reflect.New(tc.reqType)
			for i := range tc.reqType.NumField() {
				req.Elem().Field(i).Set(updateFieldValue(t, tc.reqType.Field(i)))
			}
			if err := tc.call(account, req.Interface()); err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			// A Clear<Field> flag (json:"-") sends its field's key, so the body
			// carries one key per wire field.
			wireFields := 0
			for i := range tc.reqType.NumField() {
				if tc.reqType.Field(i).Tag.Get("json") != "-" {
					wireFields++
				}
			}
			if len(body) != wireFields {
				t.Fatalf("body keys = %v, want one per wire field of %v", keysOf(body), tc.reqType)
			}
			for key := range body {
				if !tags[key] {
					t.Errorf("%q is not a json tag of generated.%s", key, tc.generated.Name())
				}
			}
		})
	}
}
