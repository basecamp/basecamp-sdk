package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"testing"
)

func loadPingsFixture(t *testing.T, name string) []byte {
	t.Helper()
	data, err := os.ReadFile(filepath.Join("..", "..", "..", "spec", "fixtures", "pings", name))
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func testPingsServer(t *testing.T, handler http.HandlerFunc) *PingsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"})
	return client.ForAccount("99999").Pings()
}

func TestPingsService_List(t *testing.T) {
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" || r.URL.Path != "/99999/circles.json" {
			t.Errorf("unexpected request %s %s", r.Method, r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(loadPingsFixture(t, "list.json"))
	})

	pings, err := svc.List(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(pings) != 2 {
		t.Fatalf("expected 2 pings, got %d", len(pings))
	}
	group, direct := pings[0], pings[1]
	if group.ID != 2085958600 || group.Title != "Launch crew" || !group.Named {
		t.Errorf("unexpected group ping: %+v", group)
	}
	if len(group.People) != 2 || group.People[1].Name != "Cheryl Walters" {
		t.Errorf("expected the group's two other people, got %+v", group.People)
	}
	if group.EditTitleURL == "" || group.ImageURL == "" {
		t.Errorf("expected the group's edit_title_url and image_url, got %q and %q", group.EditTitleURL, group.ImageURL)
	}
	if direct.Named || direct.EditTitleURL != "" || direct.ImageURL != "" {
		t.Errorf("a direct ping carries no name, edit_title_url or image_url: %+v", direct)
	}
	if direct.Links.Lines != "https://3.basecampapi.com/195539477/buckets/2085958601/chats/1069479601/lines.json" {
		t.Errorf("unexpected lines link %q", direct.Links.Lines)
	}
}

func TestPingsService_List_NoContent(t *testing.T) {
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusNoContent)
	})

	pings, err := svc.List(context.Background())
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if pings == nil || len(pings) != 0 {
		t.Errorf("expected an empty, non-nil list, got %#v", pings)
	}
}

func TestPingsService_List_PingsDisabled(t *testing.T) {
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		w.Write([]byte(`{"error":"Pings have been disabled"}`))
	})

	pings, err := svc.List(context.Background())
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeForbidden {
		t.Errorf("expected %s, got: %v", CodeForbidden, err)
	}
	if pings != nil {
		t.Errorf("expected no pings with the error, got %#v", pings)
	}
}

func TestPingsService_Get(t *testing.T) {
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" || r.URL.Path != "/99999/circles/2085958600.json" {
			t.Errorf("unexpected request %s %s", r.Method, r.URL.Path)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(loadPingsFixture(t, "get.json"))
	})

	ping, err := svc.Get(context.Background(), 2085958600)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if ping.ID != 2085958600 {
		t.Errorf("expected ID 2085958600, got %d", ping.ID)
	}
	if ping.RoomURL != "https://3.basecampapi.com/195539477/buckets/2085958600/chats/1069479600.json" {
		t.Errorf("unexpected room_url %q", ping.RoomURL)
	}
	if id, ok := ping.CampfireID(); !ok || id != 1069479600 {
		t.Errorf("expected Campfire 1069479600, got %d (%t)", id, ok)
	}
}

func TestPingsService_Get_Errors(t *testing.T) {
	for name, tc := range map[string]struct {
		status int
		body   string
		code   string
	}{
		"not a ping":     {404, `{"error":"Record not found"}`, CodeNotFound},
		"pings disabled": {403, `{"error":"Pings have been disabled"}`, CodeForbidden},
	} {
		t.Run(name, func(t *testing.T) {
			svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(tc.status)
				w.Write([]byte(tc.body))
			})
			_, err := svc.Get(context.Background(), 1)
			apiErr, ok := errors.AsType[*Error](err)
			if !ok || apiErr.Code != tc.code {
				t.Errorf("expected %s, got: %v", tc.code, err)
			}
		})
	}
}

func TestPingsService_Create(t *testing.T) {
	var received map[string]any
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "POST" || r.URL.Path != "/99999/circles.json" {
			t.Errorf("unexpected request %s %s", r.Method, r.URL.Path)
		}
		body, _ := io.ReadAll(r.Body)
		json.Unmarshal(body, &received)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(loadPingsFixture(t, "get.json"))
	})

	ping, err := svc.Create(context.Background(), &CreatePingRequest{UserIDs: []int64{1049715915, 1049715916}, NewGroup: true})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if ping.ID != 2085958600 {
		t.Errorf("expected ID 2085958600, got %d", ping.ID)
	}
	ids, ok := received["user_ids"].([]any)
	if !ok || len(ids) != 2 || ids[0] != float64(1049715915) {
		t.Errorf("expected user_ids in body, got %v", received["user_ids"])
	}
	if received["new_group"] != true {
		t.Errorf("expected new_group true in body, got %v", received["new_group"])
	}
}

func TestPingsService_Create_OmitsNewGroupByDefault(t *testing.T) {
	var received map[string]any
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		json.Unmarshal(body, &received)
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(201)
		w.Write(loadPingsFixture(t, "get.json"))
	})

	if _, err := svc.Create(context.Background(), &CreatePingRequest{UserIDs: []int64{1049715915}}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if _, present := received["new_group"]; present {
		t.Errorf("expected no new_group in body, got %v", received["new_group"])
	}
}

func TestPingsService_Create_Refusals(t *testing.T) {
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusUnprocessableEntity)
	})

	_, err := svc.Create(context.Background(), &CreatePingRequest{UserIDs: []int64{42}})
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.HTTPStatus != http.StatusUnprocessableEntity {
		t.Errorf("expected the bodiless 422 as an API error, got: %v", err)
	}

	for name, req := range map[string]*CreatePingRequest{
		"nil request": nil,
		"no people":   {},
	} {
		blocked := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
			t.Errorf("%s: a request that fails client-side validation must not reach the wire", name)
		})
		_, err := blocked.Create(context.Background(), req)
		apiErr, ok := errors.AsType[*Error](err)
		if !ok || apiErr.Code != CodeUsage {
			t.Errorf("%s: expected usage error, got: %v", name, err)
		}
	}
}

func TestPing_CampfireID(t *testing.T) {
	for name, tc := range map[string]struct {
		roomURL string
		want    int64
		ok      bool
	}{
		"bucket-scoped room": {"https://3.basecampapi.com/195539477/buckets/2085958600/chats/1069479600.json", 1069479600, true},
		"flat room":          {"https://3.basecampapi.com/195539477/chats/1069479600.json", 1069479600, true},
		"not a campfire":     {"https://3.basecampapi.com/195539477/buckets/2085958600/todos/1069479600.json", 0, false},
		"its lines":          {"https://3.basecampapi.com/195539477/buckets/2085958600/chats/1069479600/lines.json", 0, false},
		"empty":              {"", 0, false},
	} {
		t.Run(name, func(t *testing.T) {
			got, ok := (&Ping{RoomURL: tc.roomURL}).CampfireID()
			if got != tc.want || ok != tc.ok {
				t.Errorf("CampfireID(%q) = %d, %t; want %d, %t", tc.roomURL, got, ok, tc.want, tc.ok)
			}
		})
	}
}

func TestPingsService_Autocompletables(t *testing.T) {
	var gotMethod, gotPath string
	var gotQuery map[string][]string
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath, gotQuery = r.Method, r.URL.Path, r.URL.Query()
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write([]byte(`[
  {"type": "person", "value": 1049715914, "name": "Victor Cooper",
   "avatar_url": "https://3.basecamp-static.com/195539477/people/BAh7/avatar", "rank": 1,
   "client": false, "agent": false, "employee": true, "company_id": 1033447817, "company_name": "Honcho Design",
   "mentionable": {"sgid": "BAh7CEkiCGdpZAY6BkVU", "gid": "gid://bc3/Person/1049715914", "name": "Victor Cooper", "type": "person"},
   "out_of_office": {"start_date": "Dec 8", "end_date": "Dec 12", "back_on_date": "Dec 15"}},
  {"type": "group", "value": "1049715914,1049715915", "name": "Design (2)",
   "avatar_url": "https://3.basecamp-static.com/assets/icons/group.svg", "rank": 2},
  {"type": "circle", "value": "circle:2085958600", "name": "Launch crew (3)",
   "avatar_url": "https://3.basecamp-static.com/assets/icons/ping.svg", "rank": 2,
   "description": "Victor Cooper, Cheryl Walters", "url": "/195539477/circles/2085958600"}
]`))
	})

	choices, err := svc.Autocompletables(context.Background(), &PingAutocompletablesOptions{IncludeCircleEntries: true, IncludeUnnamedCircles: true})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if gotMethod != "GET" || gotPath != "/99999/autocompletables/circles/people.json" {
		t.Errorf("unexpected request %s %s", gotMethod, gotPath)
	}
	if _, sent := gotQuery["people_only"]; sent {
		t.Errorf("an unset people_only must be left out of the query; got %v", gotQuery)
	}
	if gotQuery["include_circle_entries"][0] != "true" || gotQuery["include_unnamed_circles"][0] != "true" {
		t.Errorf("expected both include flags sent as true, got %v", gotQuery)
	}
	if len(choices) != 3 {
		t.Fatalf("expected 3 choices, got %d", len(choices))
	}
	person, group, circle := choices[0], choices[1], choices[2]
	var personID int64
	if err := json.Unmarshal(person.Value, &personID); err != nil || personID != 1049715914 {
		t.Errorf("person value = %s, want the integer 1049715914 (%v)", person.Value, err)
	}
	if person.Mentionable == nil || person.Mentionable.Gid != "gid://bc3/Person/1049715914" {
		t.Errorf("unexpected mentionable %+v", person.Mentionable)
	}
	if person.OutOfOffice == nil || person.CompanyName == nil || *person.CompanyName != "Honcho Design" {
		t.Errorf("expected out_of_office and company_name on a person, got %+v", person)
	}
	var groupValue string
	if err := json.Unmarshal(group.Value, &groupValue); err != nil || groupValue != "1049715914,1049715915" {
		t.Errorf("group value = %s, want the string \"1049715914,1049715915\" (%v)", group.Value, err)
	}
	if group.Mentionable != nil || group.Employee != nil {
		t.Errorf("a group carries no person fields: %+v", group)
	}
	if string(circle.Value) != `"circle:2085958600"` || circle.Url == nil || circle.Description == nil {
		t.Errorf("unexpected circle: %+v", circle)
	}
}

func TestPingsService_Autocompletables_SendsNoFlagsByDefault(t *testing.T) {
	var rawQuery string
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		rawQuery = r.URL.RawQuery
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`[]`))
	})

	for _, opts := range []*PingAutocompletablesOptions{nil, {}} {
		choices, err := svc.Autocompletables(context.Background(), opts)
		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if rawQuery != "" {
			t.Errorf("Autocompletables(%+v) sent query %q, want none", opts, rawQuery)
		}
		if choices == nil || len(choices) != 0 {
			t.Errorf("expected an empty, non-nil list, got %#v", choices)
		}
	}
}

func TestPingsService_Autocompletables_SendsPeopleOnlyWhenSet(t *testing.T) {
	var gotQuery url.Values
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotQuery = r.URL.Query()
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`[]`))
	})

	if _, err := svc.Autocompletables(context.Background(), &PingAutocompletablesOptions{PeopleOnly: true}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(gotQuery) != 1 || gotQuery.Get("people_only") != "true" {
		t.Errorf("expected only people_only=true, got %v", gotQuery)
	}
}

func TestPingsService_Autocompletables_PingsDisabled(t *testing.T) {
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusForbidden)
		w.Write([]byte(`{"error":"Pings have been disabled"}`))
	})

	choices, err := svc.Autocompletables(context.Background(), &PingAutocompletablesOptions{PeopleOnly: true})
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeForbidden {
		t.Errorf("expected %s, got: %v", CodeForbidden, err)
	}
	if choices != nil {
		t.Errorf("expected no choices with the error, got %#v", choices)
	}
}

func TestPingsService_MatchingGroups(t *testing.T) {
	fixture := loadPingsFixture(t, "matching_groups.json")
	var gotMethod, gotPath string
	var gotQuery url.Values
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		gotMethod, gotPath, gotQuery = r.Method, r.URL.Path, r.URL.Query()
		w.Header().Set("Content-Type", "application/json")
		w.Write(fixture)
	})

	groups, err := svc.MatchingGroups(context.Background(), []int64{1049715915, 1049715916})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if gotMethod != "GET" || gotPath != "/99999/my/sidebar/circles/group_matches.json" {
		t.Errorf("unexpected request %s %s", gotMethod, gotPath)
	}
	if ids := gotQuery["person_ids[]"]; len(gotQuery) != 1 || len(ids) != 2 || ids[0] != "1049715915" || ids[1] != "1049715916" {
		t.Errorf("expected both ids as person_ids[], got %v", gotQuery)
	}
	if !groups.Forkable || len(groups.Matches) != 2 {
		t.Fatalf("expected forkable and 2 matches, got %+v", groups)
	}
	named, unnamed := groups.Matches[0], groups.Matches[1]
	if named.ID != 2085958600 || !named.Named || named.Title != "Launch crew" || named.ImageURL == "" || len(named.People) != 2 || named.People[0].Name != "Annie Bryan" {
		t.Errorf("unexpected named match: %+v", named)
	}
	if unnamed.Named || unnamed.ImageURL != "" || unnamed.AvatarURL == "" || unnamed.AppURL == "" {
		t.Errorf("unexpected unnamed match: %+v", unnamed)
	}
}

func TestPingsService_MatchingGroups_None(t *testing.T) {
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write([]byte(`{"forkable":false,"matches":[]}`))
	})

	for _, ids := range [][]int64{nil, {}, {1049715915}} {
		groups, err := svc.MatchingGroups(context.Background(), ids)
		if err != nil {
			t.Fatalf("MatchingGroups(%v): unexpected error: %v", ids, err)
		}
		if groups.Forkable || groups.Matches == nil || len(groups.Matches) != 0 {
			t.Errorf("MatchingGroups(%v): expected no matches in an empty, non-nil list, got %+v", ids, groups)
		}
	}
}

func TestPingsService_MatchingGroups_Forbidden(t *testing.T) {
	svc := testPingsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusForbidden)
	})

	_, err := svc.MatchingGroups(context.Background(), []int64{1049715915})
	if apiErr, ok := errors.AsType[*Error](err); !ok || apiErr.Code != CodeForbidden {
		t.Errorf("expected %s, got: %v", CodeForbidden, err)
	}
}
