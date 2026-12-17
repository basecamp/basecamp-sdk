package basecamp

// Typed values (SPEC.md §10 "Open Enums" and "Date/Time Fields"): the open
// enum aliases in enums.go, the instants and calendar dates the generated
// models decode, and the string conversions the wrappers and request
// builders make between the two.

import (
	"context"
	"encoding/json"
	"errors"
	"go/ast"
	"go/parser"
	"go/token"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
	"github.com/basecamp/basecamp-sdk/go/pkg/types"
)

// openEnumSchemas reads every x-basecamp-open-enum component schema from
// openapi.json: name -> values. openapi.json writes each as
// anyOf [{type, enum: known}, {type}] so generators outside this repo admit a
// new value; the known values are the first branch's.
func openEnumSchemas(t *testing.T) map[string][]string {
	t.Helper()
	raw, err := os.ReadFile(filepath.Join("..", "..", "..", "openapi.json"))
	if err != nil {
		t.Fatalf("read openapi.json: %v", err)
	}
	var doc struct {
		Components struct {
			Schemas map[string]struct {
				AnyOf []struct {
					Type string   `json:"type"`
					Enum []string `json:"enum"`
				} `json:"anyOf"`
				OpenEnum bool `json:"x-basecamp-open-enum"`
			} `json:"schemas"`
		} `json:"components"`
	}
	if err := json.Unmarshal(raw, &doc); err != nil {
		t.Fatalf("parse openapi.json: %v", err)
	}
	out := map[string][]string{}
	for name, s := range doc.Components.Schemas {
		if s.OpenEnum {
			if len(s.AnyOf) != 2 || s.AnyOf[1].Type != "string" || len(s.AnyOf[1].Enum) != 0 {
				t.Fatalf("%s: open enum is not anyOf [known values, any string]", name)
			}
			out[name] = s.AnyOf[0].Enum
		}
	}
	if len(out) == 0 {
		t.Fatal("openapi.json declares no x-basecamp-open-enum schema; the reader is broken")
	}
	return out
}

// parseConsts returns, for a Go file, typed const specs: name -> (type, value
// expression). A string literal value is unquoted; a selector such as
// generated.X is returned as "generated.X".
func parseConsts(t *testing.T, path string) (consts map[string][2]string, aliases map[string]string) {
	t.Helper()
	f, err := parser.ParseFile(token.NewFileSet(), path, nil, 0)
	if err != nil {
		t.Fatalf("parse %s: %v", path, err)
	}
	consts = map[string][2]string{}
	aliases = map[string]string{}
	for _, decl := range f.Decls {
		gd, ok := decl.(*ast.GenDecl)
		if !ok {
			continue
		}
		for _, spec := range gd.Specs {
			switch s := spec.(type) {
			case *ast.TypeSpec:
				if sel, ok := s.Type.(*ast.SelectorExpr); ok && s.Assign.IsValid() {
					aliases[s.Name.Name] = sel.X.(*ast.Ident).Name + "." + sel.Sel.Name
				}
			case *ast.ValueSpec:
				typ, ok := s.Type.(*ast.Ident)
				if !ok || len(s.Values) != len(s.Names) {
					continue
				}
				for i, n := range s.Names {
					var val string
					switch v := s.Values[i].(type) {
					case *ast.BasicLit:
						val, _ = strconv.Unquote(v.Value)
					case *ast.SelectorExpr:
						val = v.X.(*ast.Ident).Name + "." + v.Sel.Name
					}
					consts[n.Name] = [2]string{typ.Name, val}
				}
			}
		}
	}
	return consts, aliases
}

// TestOpenEnums_MatchSpec holds enums.go and the generated constants to the
// spec: every open enum has an alias here, every spec value has exactly one
// generated constant, and every generated constant is re-exported here under
// a name of its own. Constant identifiers are distinct by construction (a
// duplicate would not compile); this proves each one names the right value.
func TestOpenEnums_MatchSpec(t *testing.T) {
	spec := openEnumSchemas(t)
	genConsts, _ := parseConsts(t, filepath.Join("..", "generated", "client.gen.go"))
	bcConsts, aliases := parseConsts(t, "enums.go")

	names := make([]string, 0, len(spec))
	for n := range spec {
		names = append(names, n)
	}
	sort.Strings(names)
	for _, enum := range names {
		values := spec[enum]
		t.Run(enum, func(t *testing.T) {
			if aliases[enum] != "generated."+enum {
				t.Fatalf("enums.go: want type %s = generated.%s, got %q", enum, enum, aliases[enum])
			}
			// generated: value -> constant name
			genByValue := map[string]string{}
			for name, c := range genConsts {
				if c[0] != enum {
					continue
				}
				if prev, dup := genByValue[c[1]]; dup {
					t.Errorf("generated: %s and %s both spell %q", prev, name, c[1])
				}
				genByValue[c[1]] = name
			}
			if len(genByValue) != len(values) {
				t.Errorf("generated has %d %s constants, spec lists %d values", len(genByValue), enum, len(values))
			}
			// basecamp: generated constant -> re-export
			reexported := map[string]string{}
			for name, c := range bcConsts {
				if c[0] != enum {
					continue
				}
				if !strings.HasPrefix(c[1], "generated.") {
					t.Errorf("enums.go: %s must be defined as a generated constant, got %q", name, c[1])
					continue
				}
				if prev, dup := reexported[c[1]]; dup {
					t.Errorf("enums.go: %s and %s both re-export %s", prev, name, c[1])
				}
				reexported[c[1]] = name
			}
			for _, v := range values {
				g, ok := genByValue[v]
				if !ok {
					t.Errorf("spec value %q has no generated %s constant", v, enum)
					continue
				}
				if _, ok := reexported["generated."+g]; !ok {
					t.Errorf("generated.%s (%q) is not re-exported in enums.go", g, v)
				}
			}
			if len(reexported) != len(values) {
				t.Errorf("enums.go re-exports %d %s constants, spec lists %d values", len(reexported), enum, len(values))
			}
		})
	}
}

// validOf answers Valid() for a raw value of the named open enum, through
// the alias type, the way a caller would reach it.
func validOf(enum, v string) (bool, bool) {
	switch enum {
	case "AdmissionsPolicy":
		return AdmissionsPolicy(v).Valid(), true
	case "DevicePlatform":
		return DevicePlatform(v).Valid(), true
	case "EmbedStatus":
		return EmbedStatus(v).Valid(), true
	case "FilingStatus":
		return FilingStatus(v).Valid(), true
	case "FirstWeekDay":
		return FirstWeekDay(v).Valid(), true
	case "GoogleDocumentType":
		return GoogleDocumentType(v).Valid(), true
	case "NotificationSettingsState":
		return NotificationSettingsState(v).Valid(), true
	case "ProjectConstructionStatus":
		return ProjectConstructionStatus(v).Valid(), true
	case "ProjectPurpose":
		return ProjectPurpose(v).Valid(), true
	case "ProjectStatus":
		return ProjectStatus(v).Valid(), true
	case "RecordingStatus":
		return RecordingStatus(v).Valid(), true
	case "RecordingType":
		return RecordingType(v).Valid(), true
	case "RecurrenceFrequency":
		return RecurrenceFrequency(v).Valid(), true
	case "TemplateAnchorKind":
		return TemplateAnchorKind(v).Valid(), true
	}
	return false, false
}

// TestOpenEnums_EveryValueIsKnown: every spec value of every open enum is a
// known case at runtime (Valid() is a switch over the generated constants),
// and a value outside the list is not.
func TestOpenEnums_EveryValueIsKnown(t *testing.T) {
	for enum, values := range openEnumSchemas(t) {
		for _, v := range values {
			valid, ok := validOf(enum, v)
			if !ok {
				t.Fatalf("validOf has no case for %s; add one", enum)
			}
			if !valid {
				t.Errorf("%s(%q).Valid() = false, want true", enum, v)
			}
		}
		if valid, _ := validOf(enum, "zz_not_a_value"); valid {
			t.Errorf("%s: an unlisted value reports Valid()", enum)
		}
	}
}

// TestRecordingType_EveryValueRoundTrips decodes each of the RecordingType
// values (65 at the time of writing) through the generated Recording, the
// wrapper conversion and the wrapper's JSON, and requires the identical
// string back.
func TestRecordingType_EveryValueRoundTrips(t *testing.T) {
	values := openEnumSchemas(t)["RecordingType"]
	if len(values) < 60 {
		t.Fatalf("RecordingType lists %d values; expected the full set", len(values))
	}
	for _, v := range values {
		body := `{"id":1,"status":"active","type":` + strconv.Quote(v) + `,"title":"t","url":"u","app_url":"a","created_at":"2022-10-28T08:23:58.169Z","updated_at":"2022-10-28T08:23:58Z","parent":{"id":2,"title":"p","type":` + strconv.Quote(v) + `,"url":"u","app_url":"a"}}`
		var g generated.Recording
		if err := json.Unmarshal([]byte(body), &g); err != nil {
			t.Fatalf("%s: decode: %v", v, err)
		}
		r := recordingFromGenerated(g)
		if string(r.Type) != v || !r.Type.Valid() {
			t.Errorf("%s: wrapper Type = %q (valid %v)", v, r.Type, r.Type.Valid())
		}
		if r.Parent == nil || string(r.Parent.Type) != v {
			t.Errorf("%s: wrapper Parent.Type = %+v", v, r.Parent)
		}
		out, err := json.Marshal(r)
		if err != nil {
			t.Fatal(err)
		}
		var back map[string]any
		if err := json.Unmarshal(out, &back); err != nil {
			t.Fatal(err)
		}
		if back["type"] != v {
			t.Errorf("%s: re-encoded type = %v", v, back["type"])
		}
	}
}

const typedProjectJSON = `{
	"id": 2085958499,
	"status": %STATUS%,
	"created_at": %CREATED%,
	"updated_at": "2022-11-22T17:56:27Z",
	"name": "The Leto Laptop",
	"description": "",
	"purpose": %PURPOSE%,
	%DATES%
	"clients_enabled": false,
	"timesheet_enabled": true,
	"bookmark_url": "b",
	"url": "u",
	"app_url": "a",
	"bookmarked": false
}`

func projectJSON(status, purpose, created, dates string) []byte {
	return []byte(strings.NewReplacer(
		"%STATUS%", strconv.Quote(status),
		"%PURPOSE%", strconv.Quote(purpose),
		"%CREATED%", strconv.Quote(created),
		"%DATES%", dates,
	).Replace(typedProjectJSON))
}

func decodeProject(t *testing.T, body []byte) (generated.Project, Project) {
	t.Helper()
	var g generated.Project
	if err := json.Unmarshal(body, &g); err != nil {
		t.Fatalf("decode generated.Project: %v", err)
	}
	return g, projectFromGenerated(g)
}

func TestOpenEnum_UnknownValueDecodesAndReencodes(t *testing.T) {
	g, p := decodeProject(t, projectJSON("incinerated", "skunkworks", "2022-10-28T08:23:58.169Z", `"start_date": "2024-02-29", "end_date": "2024-12-31",`))
	if p.Status != "incinerated" || p.Status.Valid() {
		t.Errorf("Status = %q (valid %v), want the raw unknown value", p.Status, p.Status.Valid())
	}
	if p.Purpose != "skunkworks" || p.Purpose.Valid() {
		t.Errorf("Purpose = %q (valid %v), want the raw unknown value", p.Purpose, p.Purpose.Valid())
	}
	for _, v := range []any{g, p} {
		out, err := json.Marshal(v)
		if err != nil {
			t.Fatal(err)
		}
		var back map[string]any
		if err := json.Unmarshal(out, &back); err != nil {
			t.Fatal(err)
		}
		if back["status"] != "incinerated" || back["purpose"] != "skunkworks" {
			t.Errorf("%T re-encoded status=%v purpose=%v", v, back["status"], back["purpose"])
		}
	}
}

func TestOpenEnum_KnownValueDecodesAsKnownCase(t *testing.T) {
	_, p := decodeProject(t, projectJSON("archived", "company_hq", "2022-10-28T08:23:58.169Z", ""))
	if p.Status != ProjectStatusArchived || !p.Status.Valid() {
		t.Errorf("Status = %q, want ProjectStatusArchived", p.Status)
	}
	if p.Purpose != ProjectPurposeCompanyHq {
		t.Errorf("Purpose = %q, want ProjectPurposeCompanyHq", p.Purpose)
	}
	// The ListProjects filter constants are the same values under the alias.
	opts := ProjectListOptions{Status: ProjectStatusTrashed}
	if opts.Status != generated.ProjectStatusTrashed {
		t.Errorf("ProjectStatusTrashed = %q", opts.Status)
	}
	// Names whose spelling an identifier transform could mangle.
	for got, want := range map[string]string{
		string(RecordingTypeKanbanCard):             "Kanban::Card",
		string(RecordingTypeChatLinesText):          "Chat::Lines::Text",
		string(RecordingTypeClientApprovalResponse): "Client::Approval::Response",
		string(EmbedStatusNotFound):                 "not_found",
		string(GoogleDocumentTypeDoc):               "doc",
		string(FirstWeekDaySunday):                  "Sunday",
		string(FilingStatusPending):                 "pending",
	} {
		if got != want {
			t.Errorf("constant spells %q, want %q", got, want)
		}
	}
}

func TestInstants_DecodeEverySpelling(t *testing.T) {
	ist := time.FixedZone("", 5*3600+30*60)
	pst := time.FixedZone("", -8*3600)
	cases := []struct {
		in   string
		want time.Time
	}{
		{"2022-10-28T08:23:58.169Z", time.Date(2022, 10, 28, 8, 23, 58, 169e6, time.UTC)},
		{"2022-10-28T08:23:58Z", time.Date(2022, 10, 28, 8, 23, 58, 0, time.UTC)},
		{"2022-10-28T08:23:58.169+05:30", time.Date(2022, 10, 28, 8, 23, 58, 169e6, ist)},
		{"2022-10-28T08:23:58+05:30", time.Date(2022, 10, 28, 8, 23, 58, 0, ist)},
		{"2022-10-28T08:23:58.123456-08:00", time.Date(2022, 10, 28, 8, 23, 58, 123456e3, pst)},
	}
	for _, tt := range cases {
		g, p := decodeProject(t, projectJSON("active", "topic", tt.in, ""))
		if !g.CreatedAt.Equal(tt.want) || !p.CreatedAt.Equal(tt.want) {
			t.Errorf("%s: decoded %v / %v, want instant %v", tt.in, g.CreatedAt, p.CreatedAt, tt.want)
		}
		// The offset the server sent is kept, not normalized away.
		_, wantOff := tt.want.Zone()
		if _, off := p.CreatedAt.Zone(); off != wantOff {
			t.Errorf("%s: offset %d, want %d", tt.in, off, wantOff)
		}
	}
}

func TestDates_DecodeAsDateAndReencodeIdentically(t *testing.T) {
	g, p := decodeProject(t, projectJSON("active", "topic", "2022-10-28T08:23:58Z", `"start_date": "2024-02-29", "end_date": "0999-01-01",`))
	if g.StartDate == nil || *g.StartDate != (types.Date{Year: 2024, Month: time.February, Day: 29}) {
		t.Fatalf("generated StartDate = %#v, want the calendar date 2024-02-29", g.StartDate)
	}
	if p.StartDate != "2024-02-29" || p.EndDate != "0999-01-01" {
		t.Errorf("wrapper dates = %q, %q", p.StartDate, p.EndDate)
	}
	for _, v := range []any{g, p} {
		out, err := json.Marshal(v)
		if err != nil {
			t.Fatal(err)
		}
		if !strings.Contains(string(out), `"start_date":"2024-02-29"`) || !strings.Contains(string(out), `"end_date":"0999-01-01"`) {
			t.Errorf("%T re-encoded dates changed: %s", v, out)
		}
	}
}

// An absent or null date stays absent on the wrapper: the zero types.Date
// must render as "", never "0001-01-01", so the wrapper's JSON is unchanged.
func TestDates_AbsentStaysAbsent(t *testing.T) {
	for name, dates := range map[string]string{
		"absent": "",
		"null":   `"start_date": null, "end_date": null,`,
	} {
		_, p := decodeProject(t, projectJSON("active", "topic", "2022-10-28T08:23:58Z", dates))
		if p.StartDate != "" || p.EndDate != "" {
			t.Errorf("%s: wrapper dates = %q, %q, want empty", name, p.StartDate, p.EndDate)
		}
		out, err := json.Marshal(p)
		if err != nil {
			t.Fatal(err)
		}
		if strings.Contains(string(out), "start_date") || strings.Contains(string(out), "end_date") {
			t.Errorf("%s: wrapper JSON carries a date: %s", name, out)
		}
	}
}

// capturingAccount returns an AccountClient whose server records each request
// body and answers with resp.
func capturingAccount(t *testing.T, status int, resp string) (*AccountClient, *[]string) {
	t.Helper()
	var bodies []string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		b, _ := io.ReadAll(r.Body)
		bodies = append(bodies, string(b))
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(status)
		_, _ = w.Write([]byte(resp))
	}))
	t.Cleanup(server.Close)
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	return NewClient(cfg, &StaticTokenProvider{Token: "test-token"}).ForAccount("99999"), &bodies
}

func TestRequestDates_SentVerbatimOrRefused(t *testing.T) {
	ctx := context.Background()

	t.Run("timesheet create sends the date it was given", func(t *testing.T) {
		ac, bodies := capturingAccount(t, 201, `{"id":1,"date":"2024-02-29"}`)
		e, err := ac.Timesheet().Create(ctx, 7, &CreateTimesheetEntryRequest{Date: "2024-02-29", Hours: "1"})
		if err != nil {
			t.Fatal(err)
		}
		if len(*bodies) != 1 || !strings.Contains((*bodies)[0], `"date":"2024-02-29"`) {
			t.Errorf("body = %v", *bodies)
		}
		if e.Date != "2024-02-29" {
			t.Errorf("entry date = %q", e.Date)
		}
	})

	t.Run("timesheet update omits an empty date", func(t *testing.T) {
		ac, bodies := capturingAccount(t, 200, `{"id":1}`)
		if _, err := ac.Timesheet().Update(ctx, 7, &UpdateTimesheetEntryRequest{Hours: "2"}); err != nil {
			t.Fatal(err)
		}
		if len(*bodies) != 1 || strings.Contains((*bodies)[0], "date") {
			t.Errorf("body = %v", *bodies)
		}
	})

	good := []struct {
		name string
		code int // 0 means 200
		resp string
		call func(ac *AccountClient) error
		want []string
	}{
		{"lineup create", 201, `{"id":1,"date":"2024-02-29"}`, func(ac *AccountClient) error {
			_, err := ac.Lineup().CreateMarker(ctx, &CreateMarkerRequest{Name: "n", Date: "2024-02-29"})
			return err
		}, []string{`"date":"2024-02-29"`}},
		{"lineup update", 0, `{"id":1,"date":"2024-03-01"}`, func(ac *AccountClient) error {
			_, err := ac.Lineup().UpdateMarker(ctx, 1, &UpdateMarkerRequest{Date: "2024-03-01"})
			return err
		}, []string{`"date":"2024-03-01"`}},
		{"timesheet update", 0, `{"id":1}`, func(ac *AccountClient) error {
			_, err := ac.Timesheet().Update(ctx, 7, &UpdateTimesheetEntryRequest{Date: "0999-12-31"})
			return err
		}, []string{`"date":"0999-12-31"`}},
		{"out of office", 0, `{}`, func(ac *AccountClient) error {
			_, err := ac.People().EnableOutOfOffice(ctx, 1, &EnableOutOfOfficeRequest{StartDate: "2024-01-02", EndDate: "2024-01-09"})
			return err
		}, []string{`"start_date":"2024-01-02"`, `"end_date":"2024-01-09"`}},
		{"project schedule", 0, `{"id":1,"status":"active"}`, func(ac *AccountClient) error {
			_, err := ac.Projects().Update(ctx, 1, &UpdateProjectRequest{Name: "n", ScheduleAttributes: &ScheduleAttributes{StartDate: "2024-02-01", EndDate: "2024-02-29"}})
			return err
		}, []string{`"start_date":"2024-02-01"`, `"end_date":"2024-02-29"`}},
		{"question schedule", 201, `{"id":1}`, func(ac *AccountClient) error {
			_, err := ac.Checkins().CreateQuestion(ctx, 1, &CreateQuestionRequest{Title: "q", Schedule: &QuestionScheduleInput{Frequency: "every_day", StartDate: "2024-01-01"}})
			return err
		}, []string{`"start_date":"2024-01-01"`}},
		{"template construction", 201, `{"id":1,"status":"pending"}`, func(ac *AccountClient) error {
			_, err := ac.Templates().CreateProject(ctx, 1, "n", "", &CreateProjectOptions{StartDate: "2026-09-01"})
			return err
		}, []string{`"start_date":"2026-09-01"`}},
	}
	for _, tt := range good {
		t.Run(tt.name+" sends the date it was given", func(t *testing.T) {
			code := tt.code
			if code == 0 {
				code = 200
			}
			ac, bodies := capturingAccount(t, code, tt.resp)
			if err := tt.call(ac); err != nil {
				t.Fatalf("call failed: %v", err)
			}
			if len(*bodies) != 1 {
				t.Fatalf("want one request, got %v", *bodies)
			}
			for _, w := range tt.want {
				if !strings.Contains((*bodies)[0], w) {
					t.Errorf("body %s lacks %s", (*bodies)[0], w)
				}
			}
		})
	}

	bad := []struct {
		name string
		call func(ac *AccountClient) error
	}{
		{"timesheet create", func(ac *AccountClient) error {
			_, err := ac.Timesheet().Create(ctx, 7, &CreateTimesheetEntryRequest{Date: "02/29/2024", Hours: "1"})
			return err
		}},
		{"timesheet update", func(ac *AccountClient) error {
			_, err := ac.Timesheet().Update(ctx, 7, &UpdateTimesheetEntryRequest{Date: "2024-2-29"})
			return err
		}},
		{"lineup create", func(ac *AccountClient) error {
			_, err := ac.Lineup().CreateMarker(ctx, &CreateMarkerRequest{Name: "n", Date: "tomorrow"})
			return err
		}},
		{"lineup update", func(ac *AccountClient) error {
			_, err := ac.Lineup().UpdateMarker(ctx, 1, &UpdateMarkerRequest{Date: "2024-13-01"})
			return err
		}},
		{"out of office", func(ac *AccountClient) error {
			_, err := ac.People().EnableOutOfOffice(ctx, 1, &EnableOutOfOfficeRequest{StartDate: "2024-01-01", EndDate: "2024-01-01T00:00:00Z"})
			return err
		}},
		{"project schedule", func(ac *AccountClient) error {
			_, err := ac.Projects().Update(ctx, 1, &UpdateProjectRequest{Name: "n", ScheduleAttributes: &ScheduleAttributes{StartDate: "2024-02-30"}})
			return err
		}},
		{"question schedule", func(ac *AccountClient) error {
			_, err := ac.Checkins().CreateQuestion(ctx, 1, &CreateQuestionRequest{Title: "q", Schedule: &QuestionScheduleInput{Frequency: "every_day", StartDate: "2024/01/01"}})
			return err
		}},
		{"template construction", func(ac *AccountClient) error {
			_, err := ac.Templates().CreateProject(ctx, 1, "n", "", &CreateProjectOptions{StartDate: "soon"})
			return err
		}},
	}
	for _, tt := range bad {
		t.Run(tt.name+" refuses a malformed date before sending", func(t *testing.T) {
			ac, bodies := capturingAccount(t, 200, `{}`)
			err := tt.call(ac)
			var e *Error
			if !errors.As(err, &e) || e.Code != CodeUsage {
				t.Fatalf("err = %v, want a usage error", err)
			}
			if len(*bodies) != 0 {
				t.Errorf("a request was sent: %v", *bodies)
			}
		})
	}
}

func TestRequestEnums_SendTheRawString(t *testing.T) {
	ac, bodies := capturingAccount(t, 201, `{"id":1,"status":"active","purpose":"topic"}`)
	_, err := ac.Projects().Create(context.Background(), &CreateProjectRequest{
		Name:       "n",
		Purpose:    ProjectPurposeTeam,
		Admissions: AdmissionsPolicy("a_policy_this_sdk_predates"),
	})
	if err != nil {
		t.Fatal(err)
	}
	if len(*bodies) != 1 || !strings.Contains((*bodies)[0], `"purpose":"team"`) || !strings.Contains((*bodies)[0], `"admissions":"a_policy_this_sdk_predates"`) {
		t.Errorf("body = %v", *bodies)
	}
}
