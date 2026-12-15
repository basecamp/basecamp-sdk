package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
	"time"
)

// upcomingMergedCaseBody returns the 200 body of the named case in the
// shared conformance fixture, so these tests and the runner read one dataset.
func upcomingMergedCaseBody(t *testing.T, operation string) []byte {
	t.Helper()
	path := filepath.Join("..", "..", "..", "conformance", "tests", "upcoming_schedule_merged.json")
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("read fixture: %v", err)
	}
	var cases []struct {
		Operation     string `json:"operation"`
		MockResponses []struct {
			Status int             `json:"status"`
			Body   json.RawMessage `json:"body"`
		} `json:"mockResponses"`
	}
	if err := json.Unmarshal(data, &cases); err != nil {
		t.Fatalf("decode fixture: %v", err)
	}
	for _, c := range cases {
		if c.Operation == operation && len(c.MockResponses) > 0 && c.MockResponses[0].Status == http.StatusOK {
			return c.MockResponses[0].Body
		}
	}
	t.Fatalf("no %s case answering 200 in the fixture", operation)
	return nil
}

// upcomingMergedNamedCase returns the 200 body and query of the shared
// fixture's case whose name starts with prefix.
func upcomingMergedNamedCase(t *testing.T, prefix string) ([]byte, map[string]string) {
	t.Helper()
	data, err := os.ReadFile(filepath.Join("..", "..", "..", "conformance", "tests", "upcoming_schedule_merged.json"))
	if err != nil {
		t.Fatalf("read fixture: %v", err)
	}
	var cases []struct {
		Name          string            `json:"name"`
		QueryParams   map[string]string `json:"queryParams"`
		MockResponses []struct {
			Body json.RawMessage `json:"body"`
		} `json:"mockResponses"`
	}
	if err := json.Unmarshal(data, &cases); err != nil {
		t.Fatalf("decode fixture: %v", err)
	}
	for _, c := range cases {
		if strings.HasPrefix(c.Name, prefix) && len(c.MockResponses) > 0 {
			return c.MockResponses[0].Body, c.QueryParams
		}
	}
	t.Fatalf("no case named %s… in the fixture", prefix)
	return nil, nil
}

func mergedOrder(result *MergedUpcomingSchedule) string {
	parts := make([]string, len(result.ScheduleEntries))
	for i, e := range result.ScheduleEntries {
		parts[i] = fmt.Sprintf("%d/%d", e.Id, e.CommentsCount)
	}
	return strings.Join(parts, ",")
}

type upcomingRequest struct {
	method, path string
	query        map[string][]string
	header       http.Header
}

func upcomingMergedServer(t *testing.T, status int, body []byte) (*ReportsService, *[]upcomingRequest) {
	t.Helper()
	var requests []upcomingRequest
	svc := testReportsServer(t, func(w http.ResponseWriter, r *http.Request) {
		requests = append(requests, upcomingRequest{r.Method, r.URL.Path, r.URL.Query(), r.Header.Clone()})
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(status)
		w.Write(body)
	})
	return svc, &requests
}

// assertOneWindowRead holds a test to one GET of path over June 2026, the
// window every merged test reads.
func assertOneWindowRead(t *testing.T, requests []upcomingRequest, path string) {
	t.Helper()
	const start, end = "2026-06-01", "2026-06-30"
	if len(requests) != 1 {
		t.Fatalf("expected exactly one request, got %d", len(requests))
	}
	r := requests[0]
	if r.method != "GET" || r.path != path {
		t.Errorf("request = %s %s, want GET %s", r.method, r.path, path)
	}
	if got := r.query["window_starts_on"]; len(got) != 1 || got[0] != start {
		t.Errorf("window_starts_on = %v, want %q", got, start)
	}
	if got := r.query["window_ends_on"]; len(got) != 1 || got[0] != end {
		t.Errorf("window_ends_on = %v, want %q", got, end)
	}
}

func TestUpcomingScheduleMerged_MergesInUpcomingFirstOrder(t *testing.T) {
	svc, requests := upcomingMergedServer(t, 200, upcomingMergedCaseBody(t, "ReportsUpcomingMerged"))

	result, err := svc.UpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	assertOneWindowRead(t, *requests, "/99999/reports/schedules/upcoming.json")

	// 60 is all-day on the window's first day; 700's -02:00 start is 01:00Z on
	// June 1; 250's +02:00 start (09:00Z) precedes 300's 10:00Z though its text
	// sorts after; occurrence 150 ties all-day 200's midnight and wins on id;
	// both occurrences of 500 are kept; 100 and 50 started before the window.
	want := "60/3,700/10,500/6,250/7,300/4,500/8,150/9,200/5,100/1,50/2"
	if got := mergedOrder(result); got != want {
		t.Errorf("order = %s\n want %s", got, want)
	}
	if len(result.Assignables) != 2 || result.Assignables[0].Id != 9002 || result.Assignables[1].Id != 9001 {
		t.Errorf("assignables should be the read's in wire order, got %+v", result.Assignables)
	}
}

func TestMyUpcomingScheduleMerged_MergesTheCallersSchedule(t *testing.T) {
	svc, requests := upcomingMergedServer(t, 200, upcomingMergedCaseBody(t, "ReportsMyUpcomingScheduleMerged"))

	result, err := svc.MyUpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	assertOneWindowRead(t, *requests, "/99999/my/schedules/upcoming.json")
	if got := mergedOrder(result); got != "800/1,800/2" {
		t.Errorf("order = %s, want 800/1,800/2", got)
	}
	if result.Assignables == nil || len(result.Assignables) != 0 {
		t.Errorf("expected a non-nil empty assignables list, got %#v", result.Assignables)
	}
}

// The fixture never ties on the first three keys; position is the fourth, so
// an entry and an occurrence with one id and one instant keep read order
// (entries first) whatever the input order of the two arrays' elements.
func TestUpcomingScheduleMerged_PositionBreaksAFullTie(t *testing.T) {
	entry := func(comments int) string {
		return fmt.Sprintf(`{"id":5,"status":"active","visible_to_clients":false,"url":"u","app_url":"a","type":"ScheduleEntry","summary":"s","all_day":false,"recurring":false,"starts_at":"2026-06-02T10:00:00Z","ends_at":"2026-06-02T11:00:00Z","creator":{"id":1,"name":"n","avatar_url":"x"},"participants":[],"bucket":{"id":1,"name":"b"},"parent":{"id":2,"title":"Schedule"},"comments_count":%d}`, comments)
	}
	body := fmt.Sprintf(`{"schedule_entries":[%s,%s],"recurring_schedule_entry_occurrences":[%s,%s],"assignables":[]}`,
		entry(1), entry(2), entry(3), entry(4))
	svc, _ := upcomingMergedServer(t, 200, []byte(body))

	result, err := svc.UpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if got := mergedOrder(result); got != "5/1,5/2,5/3,5/4" {
		t.Errorf("order = %s, want 5/1,5/2,5/3,5/4", got)
	}
}

func TestUpcomingScheduleMerged_RefusesABadWindowStartBeforeAnyRequest(t *testing.T) {
	for _, start := range []string{"", "June 1, 2026", "2026-02-30", "2026-6-1", "2026-06-01T00:00:00Z"} {
		t.Run(start, func(t *testing.T) {
			svc, requests := upcomingMergedServer(t, 200, upcomingMergedCaseBody(t, "ReportsUpcomingMerged"))
			calls := map[string]func(context.Context, string, string, *UpcomingMergedOptions) (*MergedUpcomingSchedule, error){
				"UpcomingScheduleMerged":   svc.UpcomingScheduleMerged,
				"MyUpcomingScheduleMerged": svc.MyUpcomingScheduleMerged,
			}
			for name, call := range calls {
				_, err := call(context.Background(), start, "2026-06-30", nil)
				var apiErr *Error
				if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
					t.Errorf("%s: expected a usage error, got %v", name, err)
				}
			}
			if len(*requests) != 0 {
				t.Errorf("expected no request, got %d", len(*requests))
			}
		})
	}
}

func TestUpcomingScheduleMerged_ReadErrorPassesThrough(t *testing.T) {
	for name, call := range map[string]func(*ReportsService) (*MergedUpcomingSchedule, error){
		"UpcomingScheduleMerged": func(s *ReportsService) (*MergedUpcomingSchedule, error) {
			return s.UpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
		},
		"MyUpcomingScheduleMerged": func(s *ReportsService) (*MergedUpcomingSchedule, error) {
			return s.MyUpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
		},
	} {
		t.Run(name, func(t *testing.T) {
			svc, requests := upcomingMergedServer(t, 404, []byte(`{"error":"Not found"}`))
			result, err := call(svc)
			var apiErr *Error
			if !errors.As(err, &apiErr) || apiErr.Code != CodeNotFound {
				t.Fatalf("expected the read's not_found, got %v", err)
			}
			if result != nil {
				t.Errorf("expected no result, got %+v", result)
			}
			if len(*requests) != 1 {
				t.Errorf("expected one request, got %d", len(*requests))
			}
		})
	}
}

func TestUpcomingScheduleMerged_CarriesRequestOptionsToTheRead(t *testing.T) {
	svc, requests := upcomingMergedServer(t, 200, upcomingMergedCaseBody(t, "ReportsUpcomingMerged"))
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"X-Trace": {"abc"}}})

	if _, err := svc.UpcomingScheduleMerged(ctx, "2026-06-01", "2026-06-30", nil); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(*requests) != 1 || (*requests)[0].header.Get("X-Trace") != "abc" {
		t.Errorf("expected the caller's X-Trace header on the one read, got %+v", *requests)
	}
}

// A starts_at that is not a date or timestamp fails at decode; null and ""
// decode to a zero time without error, so the composite refuses those itself
// rather than sorting them as the year 1.
func TestUpcomingScheduleMerged_UnreadableStartsAtFails(t *testing.T) {
	for name, startsAt := range map[string]string{"garbage": `"soon"`, "null": `null`, "empty": `""`} {
		t.Run(name, func(t *testing.T) {
			body := `{"schedule_entries":[{"id":5,"status":"active","visible_to_clients":false,"url":"u","app_url":"a","type":"ScheduleEntry","summary":"s","all_day":false,"recurring":false,"starts_at":` + startsAt + `,"ends_at":"2026-06-02T11:00:00Z","creator":{"id":1,"name":"n","avatar_url":"x"},"participants":[],"bucket":{"id":1,"name":"b"},"parent":{"id":2,"title":"Schedule"},"comments_count":0}],"recurring_schedule_entry_occurrences":[],"assignables":[]}`
			svc, _ := upcomingMergedServer(t, 200, []byte(body))
			result, err := svc.UpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
			if err == nil {
				t.Fatalf("expected an error, got %s", mergedOrder(result))
			}
		})
	}
}

// bc3 renders all three arrays every time, so one absent or null is a
// malformed body, refused as api_error rather than merged as empty.
func TestUpcomingScheduleMerged_MissingArrayFails(t *testing.T) {
	members := []string{"schedule_entries", "recurring_schedule_entry_occurrences", "assignables"}
	for _, missing := range members {
		for _, form := range []string{"absent", "null"} {
			t.Run(missing+"/"+form, func(t *testing.T) {
				parts := []string{}
				for _, member := range members {
					if member != missing {
						parts = append(parts, `"`+member+`":[]`)
					} else if form == "null" {
						parts = append(parts, `"`+member+`":null`)
					}
				}
				svc, _ := upcomingMergedServer(t, 200, []byte("{"+strings.Join(parts, ",")+"}"))
				result, err := svc.UpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
				if err == nil {
					t.Fatalf("expected an error, got %s", mergedOrder(result))
				}
				var apiErr *Error
				if !errors.As(err, &apiErr) || apiErr.Code != CodeAPI || apiErr.HTTPStatus != 0 || apiErr.Retryable {
					t.Fatalf("expected a statusless, non-retryable api_error, got %#v", err)
				}
			})
		}
	}
}

// An entry with no id (which a plain int64 decodes to 0) is refused the same
// way as a missing array.
func TestUpcomingScheduleMerged_EntryWithoutIdFails(t *testing.T) {
	entry := func(id string) string {
		return `{"id":` + id + `,"status":"active","visible_to_clients":false,"url":"u","app_url":"a","type":"ScheduleEntry","summary":"s","all_day":false,"recurring":false,"starts_at":"2026-06-02T10:00:00Z","ends_at":"2026-06-02T11:00:00Z","creator":{"id":1,"name":"n","avatar_url":"x"},"participants":[],"bucket":{"id":1,"name":"b"},"parent":{"id":2,"title":"Schedule"},"comments_count":0}`
	}
	cases := map[string]string{
		"absent id": `{"schedule_entries":[` + strings.Replace(entry("1"), `"id":1,`, "", 1) + `],"recurring_schedule_entry_occurrences":[],"assignables":[]}`,
		"null id":   `{"schedule_entries":[],"recurring_schedule_entry_occurrences":[` + entry("null") + `],"assignables":[]}`,
	}
	for name, body := range cases {
		t.Run(name, func(t *testing.T) {
			svc, _ := upcomingMergedServer(t, 200, []byte(body))
			result, err := svc.UpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
			if err == nil {
				t.Fatalf("expected an error, got %s", mergedOrder(result))
			}
			var apiErr *Error
			if !errors.As(err, &apiErr) || apiErr.Code != CodeAPI || apiErr.HTTPStatus != 0 || apiErr.Retryable {
				t.Fatalf("expected a statusless, non-retryable api_error, got %#v", err)
			}
		})
	}
}

// A 200 whose body is not JSON (a proxy's HTML page) fails both composites
// alike, with the error MyUpcomingSchedule and every other raw read gives it.
func TestUpcomingScheduleMerged_NonJSONBodyFailsAlike(t *testing.T) {
	svc := testReportsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "text/html")
		w.WriteHeader(200)
		w.Write([]byte("<html>maintenance</html>"))
	})
	_, accountErr := svc.UpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
	_, myErr := svc.MyUpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", nil)
	if accountErr == nil || myErr == nil || accountErr.Error() != myErr.Error() {
		t.Fatalf("expected the same error from both, got %v and %v", accountErr, myErr)
	}
}

// The conformance case "upcoming-merged-time-zone": under America/Los_Angeles
// 12 and 13 fall on May 31 local and sort last, all-day 10 starts at 07:00Z,
// and all-day 5 ties 4's 07:00Z on June 2, broken by id. With no zone the same
// body keys in UTC.
func TestUpcomingScheduleMerged_OrdersInTheCallersZone(t *testing.T) {
	body, query := upcomingMergedNamedCase(t, "upcoming-merged-time-zone:")
	if query["time_zone"] != "America/Los_Angeles" {
		t.Fatalf("fixture zone = %q", query["time_zone"])
	}
	for _, tc := range []struct {
		name string
		opts *UpcomingMergedOptions
		want string
		sent []string // time_zone as sent; nil when absent
	}{
		{"Los Angeles", &UpcomingMergedOptions{TimeZone: "America/Los_Angeles"}, "10/1,11/2,4/4,5/5,12/3,13/6", []string{"America/Los_Angeles"}},
		{"nil options", nil, "10/1,12/3,13/6,11/2,5/5,4/4", nil},
		{"empty zone", &UpcomingMergedOptions{}, "10/1,12/3,13/6,11/2,5/5,4/4", nil},
		{"explicit UTC", &UpcomingMergedOptions{TimeZone: "UTC"}, "10/1,12/3,13/6,11/2,5/5,4/4", []string{"UTC"}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			svc, requests := upcomingMergedServer(t, 200, body)
			result, err := svc.UpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", tc.opts)
			if err != nil {
				t.Fatalf("unexpected error: %v", err)
			}
			if got := mergedOrder(result); got != tc.want {
				t.Errorf("order = %s\n want %s", got, tc.want)
			}
			// The zone, when given, is sent as time_zone so bc3 bounds the
			// window at its midnights; with none the read carries the window
			// alone.
			assertOneWindowRead(t, *requests, "/99999/reports/schedules/upcoming.json")
			query := (*requests)[0].query
			if got := query["time_zone"]; !slices.Equal(got, tc.sent) {
				t.Errorf("time_zone sent = %v, want %v", got, tc.sent)
			}
			if want := 2 + len(tc.sent); len(query) != want {
				t.Errorf("expected %d query parameters, got %v", want, query)
			}
		})
	}
}

// MyUpcomingScheduleMerged sends the caller's zone on its read the same way.
func TestMyUpcomingScheduleMerged_SendsTheCallersZone(t *testing.T) {
	svc, requests := upcomingMergedServer(t, 200, upcomingMergedCaseBody(t, "ReportsUpcomingMerged"))
	_, err := svc.MyUpcomingScheduleMerged(context.Background(), "2026-06-01", "2026-06-30", &UpcomingMergedOptions{TimeZone: "Europe/Berlin"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	assertOneWindowRead(t, *requests, "/99999/my/schedules/upcoming.json")
	if got := (*requests)[0].query["time_zone"]; !slices.Equal(got, []string{"Europe/Berlin"}) {
		t.Errorf("time_zone sent = %v, want [Europe/Berlin]", got)
	}
}

func TestUpcomingScheduleMerged_RefusesAnUnknownZoneBeforeAnyRequest(t *testing.T) {
	for _, zone := range []string{"Mars/Olympus_Mons", "Local", "../etc/passwd"} {
		t.Run(zone, func(t *testing.T) {
			svc, requests := upcomingMergedServer(t, 200, upcomingMergedCaseBody(t, "ReportsUpcomingMerged"))
			calls := map[string]func(context.Context, string, string, *UpcomingMergedOptions) (*MergedUpcomingSchedule, error){
				"UpcomingScheduleMerged":   svc.UpcomingScheduleMerged,
				"MyUpcomingScheduleMerged": svc.MyUpcomingScheduleMerged,
			}
			for name, call := range calls {
				result, err := call(context.Background(), "2026-06-01", "2026-06-30", &UpcomingMergedOptions{TimeZone: zone})
				var apiErr *Error
				if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
					t.Errorf("%s: expected a usage error, got %v", name, err)
				}
				if result != nil {
					t.Errorf("%s: expected no result, got %+v", name, result)
				}
			}
			if len(*requests) != 0 {
				t.Errorf("expected no request, got %d", len(*requests))
			}
		})
	}
}

// America/Santiago skips 2026-09-06 00:00: clocks go from 24:00 on September 5
// (UTC-4) to 01:00 on September 6 (UTC-3), at 04:00Z. An all-day September 6
// therefore starts at 04:00Z, the end of the skipped hour, not at a local
// midnight that does not exist (time.Date answers 03:00Z, 23:00 the day
// before). 03:30Z is September 5 23:30 local, inside a window opening
// September 5, and sorts before it; 04:30Z sorts after.
func TestUpcomingScheduleMerged_AllDayStartsWhereTheZoneSkipsMidnight(t *testing.T) {
	zone, err := time.LoadLocation("America/Santiago")
	if err != nil {
		t.Fatalf("load zone: %v", err)
	}
	transition := time.Date(2026, 9, 6, 4, 0, 0, 0, time.UTC)
	if before := transition.Add(-time.Second).In(zone); before.Format(time.DateTime) != "2026-09-05 23:59:59" {
		t.Fatalf("tz data disagrees: 03:59:59Z is %s", before)
	}
	if at := transition.In(zone); at.Format(time.DateTime) != "2026-09-06 01:00:00" {
		t.Fatalf("tz data disagrees: 04:00Z is %s", at)
	}

	entry := func(id int, startsAt string) string {
		return fmt.Sprintf(`{"id":%d,"status":"active","visible_to_clients":false,"url":"u","app_url":"a","type":"ScheduleEntry","summary":"s","all_day":false,"recurring":false,"starts_at":%q,"ends_at":%q,"creator":{"id":1,"name":"n","avatar_url":"x"},"participants":[],"bucket":{"id":1,"name":"b"},"parent":{"id":2,"title":"Schedule"},"comments_count":0}`, id, startsAt, startsAt)
	}
	// Ids run against the expected order, so only the instant can produce it.
	body := fmt.Sprintf(`{"schedule_entries":[%s,%s,%s],"recurring_schedule_entry_occurrences":[],"assignables":[]}`,
		entry(1, "2026-09-06T04:30:00Z"), entry(2, "2026-09-06"), entry(3, "2026-09-06T03:30:00Z"))
	svc, _ := upcomingMergedServer(t, 200, []byte(body))

	result, err := svc.UpcomingScheduleMerged(context.Background(), "2026-09-05", "2026-09-30", &UpcomingMergedOptions{TimeZone: "America/Santiago"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if got := mergedOrder(result); got != "3/0,2/0,1/0" {
		t.Errorf("order = %s, want 3/0,2/0,1/0", got)
	}
	if got := firstInstantOfDate(time.Date(2026, 9, 6, 0, 0, 0, 0, time.UTC), zone); !got.Equal(transition) {
		t.Errorf("first instant of 2026-09-06 = %s, want %s", got.UTC(), transition)
	}
}

// Where midnight repeats, the day starts at the earlier of the two (Rails reads
// the ambiguous local time as DST): America/Havana fell back from 01:00 CDT to
// 00:00 CST at 05:00Z on 2025-11-02, so that day's midnight came at 04:00Z and
// again at 05:00Z. An ordinary day starts at its one local midnight.
func TestFirstInstantOfDate_OrdinaryAndRepeatedMidnight(t *testing.T) {
	havana, err := time.LoadLocation("America/Havana")
	if err != nil {
		t.Fatalf("load zone: %v", err)
	}
	fallBack := time.Date(2025, 11, 2, 5, 0, 0, 0, time.UTC)
	if a, b := fallBack.In(havana).Format(time.DateTime), fallBack.Add(-time.Second).In(havana).Format(time.DateTime); a != "2025-11-02 00:00:00" || b != "2025-11-02 00:59:59" {
		t.Fatalf("tz data disagrees: around 05:00Z Havana reads %s then %s", b, a)
	}
	if got, want := firstInstantOfDate(time.Date(2025, 11, 2, 0, 0, 0, 0, time.UTC), havana), time.Date(2025, 11, 2, 4, 0, 0, 0, time.UTC); !got.Equal(want) {
		t.Errorf("Havana 2025-11-02 = %s, want %s", got.UTC(), want)
	}

	la, err := time.LoadLocation("America/Los_Angeles")
	if err != nil {
		t.Fatalf("load zone: %v", err)
	}
	day := time.Date(2026, 6, 1, 0, 0, 0, 0, time.UTC)
	if got, want := firstInstantOfDate(day, la), time.Date(2026, 6, 1, 7, 0, 0, 0, time.UTC); !got.Equal(want) {
		t.Errorf("LA 2026-06-01 = %s, want %s", got.UTC(), want)
	}
	if got := firstInstantOfDate(day, time.UTC); !got.Equal(day) {
		t.Errorf("UTC 2026-06-01 = %s, want %s", got.UTC(), day)
	}
}
