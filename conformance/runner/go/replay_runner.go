package main

// Wire-replay runner for the Go SDK.
//
// Mode-gate: this entrypoint runs only when WIRE_REPLAY_DIR is set. The
// existing main.go handles mock-mode and remains untouched aside from a
// thin gate at the top of main() that delegates here.
//
// We import go/pkg/generated directly. The unexported mappers
// (projectFromGenerated, etc.) intentionally stay private; this runner
// consumes the same internal generated types oapi-codegen produces. Do
// not "fix" this import — it is a deliberate seam for canary purposes.
// Per the BC5-readiness plan §"Per-language additions" (PR 3): the Go
// runner uses `json.Unmarshal(bodyBytes, &generated.<Type>{})` for the
// typed-decode boundary and walks the same bytes parsed into `any` for
// extras detection.

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"sort"

	generated "github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

const ReplaySchemaVersion = 1

// Decoders map operation_id -> decoder fn. Each decoder unmarshals
// bodyText into the generated response type produced by oapi-codegen
// (the same types the SDK uses internally) and returns the unmarshal
// error, or nil on success. Keep this table in sync with
// LIVE_OPERATIONS in conformance/runner/typescript/live-dispatch.ts.
//
// Parity is enforced twice. At replay time the coverage gate refuses to run
// with a fixture operation that has no decoder — but that only fires during a
// live canary, which skips whenever the canary secrets are unset, so this table
// silently lost twenty operations for the length of #553. STATICALLY,
// scripts/check-replay-decoder-parity compares this map against
// conformance/tests/live-my-surface.json on every `make check` and CI run, so
// the drift now fails in 0.3s instead of never.
var decoders = map[string]func(bodyText string) error{
	"ListProjects": func(bt string) error {
		var v generated.ListProjectsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"ListRecentProjects": func(bt string) error {
		var v generated.ListRecentProjectsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetProject": func(bt string) error {
		var v generated.GetProjectResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetMyAssignments": func(bt string) error {
		var v generated.GetMyAssignmentsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetMyCompletedAssignments": func(bt string) error {
		var v generated.GetMyCompletedAssignmentsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetMyDueAssignments": func(bt string) error {
		var v generated.GetMyDueAssignmentsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetMyNotifications": func(bt string) error {
		var v generated.GetMyNotificationsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetMyProfile": func(bt string) error {
		var v generated.GetMyProfileResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetTodoset": func(bt string) error {
		var v generated.GetTodosetResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"ListTodolists": func(bt string) error {
		var v generated.ListTodolistsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"ListTodos": func(bt string) error {
		var v generated.ListTodosResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetCalendar": func(bt string) error {
		var v generated.GetCalendarResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetProgressReport": func(bt string) error {
		var v generated.GetProgressReportResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetBubbleUps": func(bt string) error {
		var v generated.GetBubbleUpsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"ListRecordings": func(bt string) error {
		var v generated.ListRecordingsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"Search": func(bt string) error {
		var v generated.SearchResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	// The sixteen Everything aggregates.
	"GetEverythingMessages": func(bt string) error {
		var v generated.GetEverythingMessagesResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingComments": func(bt string) error {
		var v generated.GetEverythingCommentsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingCheckins": func(bt string) error {
		var v generated.GetEverythingCheckinsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingFiles": func(bt string) error {
		var v generated.GetEverythingFilesResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingForwards": func(bt string) error {
		var v generated.GetEverythingForwardsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingOpenTodos": func(bt string) error {
		var v generated.GetEverythingOpenTodosResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingCompletedTodos": func(bt string) error {
		var v generated.GetEverythingCompletedTodosResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingOverdueTodos": func(bt string) error {
		var v generated.GetEverythingOverdueTodosResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingUnassignedTodos": func(bt string) error {
		var v generated.GetEverythingUnassignedTodosResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingNoDueDateTodos": func(bt string) error {
		var v generated.GetEverythingNoDueDateTodosResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingOpenCards": func(bt string) error {
		var v generated.GetEverythingOpenCardsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingCompletedCards": func(bt string) error {
		var v generated.GetEverythingCompletedCardsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingOverdueCards": func(bt string) error {
		var v generated.GetEverythingOverdueCardsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingUnassignedCards": func(bt string) error {
		var v generated.GetEverythingUnassignedCardsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingNoDueDateCards": func(bt string) error {
		var v generated.GetEverythingNoDueDateCardsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
	"GetEverythingNotNowCards": func(bt string) error {
		var v generated.GetEverythingNotNowCardsResponseContent
		return json.Unmarshal([]byte(bt), &v)
	},
}

var safeNameRE = regexp.MustCompile(`(?i)[^a-z0-9_-]+`)

func safeName(s string) string {
	return safeNameRE.ReplaceAllString(s, "_")
}

// ReplayPage mirrors the per-page output schema documented in the
// BC5-readiness plan §"Snapshot output". Slices are emitted as `[]` (not
// null) in the JSON output for downstream comparator stability — see
// emptyIfNil before serialization.
type ReplayPage struct {
	Decoded         bool     `json:"decoded"`
	DecodeError     *string  `json:"decode_error"`
	MissingRequired []string `json:"missing_required"`
	ExtrasSeen      []string `json:"extras_seen"`
}

type ReplayResult struct {
	SchemaVersion int          `json:"schema_version"`
	Operation     string       `json:"operation"`
	Pages         []ReplayPage `json:"pages"`
	// Skipped mirrors a skip-marker snapshot (a live test that skipped
	// before wire capture, e.g. an unset env-var-only fixture ID). Omitted
	// on decoded results so existing outputs stay byte-identical.
	Skipped    bool   `json:"skipped,omitempty"`
	SkipReason string `json:"skip_reason,omitempty"`
}

type fixtureTest struct {
	Mode      string `json:"mode"`
	Name      string `json:"name"`
	Operation string `json:"operation"`
}

type wirePage struct {
	Status   int               `json:"status"`
	Headers  map[string]string `json:"headers"`
	Body     any               `json:"body"`
	BodyText *string           `json:"bodyText"`
	URL      string            `json:"url"`
}

// resolveBodyText returns the bytes the decoder should see for a wire-snapshot
// page. Empty-but-present bodyText (HTTP 204 or an actually-empty 200 body)
// must flow through as "" so the decoder errors — not be silently replaced
// with a re-serialized body, which would mask a real decode failure. *string
// distinguishes a missing key (nil) from an empty value (&"").
func resolveBodyText(page wirePage) string {
	switch {
	case page.BodyText != nil:
		return *page.BodyText
	case page.Body != nil:
		if b, err := json.Marshal(page.Body); err == nil {
			return string(b)
		}
	}
	return ""
}

type wireSnapshot struct {
	Operation  string     `json:"operation"`
	Pages      []wirePage `json:"pages"`
	PagesCount int        `json:"pages_count"`
	// Skip marker: the TS live runner writes {skipped: true, skip_reason,
	// pages: [], pages_count: 0} when a test skips before wire capture, so
	// the snapshot-completeness gate can distinguish a deliberate skip from
	// a missing capture.
	Skipped    bool   `json:"skipped"`
	SkipReason string `json:"skip_reason"`
}

type ReplayRunner struct {
	replayDir   string
	backend     string
	fixturePath string
	walker      *SchemaWalker
	fixture     []fixtureTest
}

func NewReplayRunner(replayDir, backend, fixturePath, openapiPath string) (*ReplayRunner, error) {
	walker, err := NewSchemaWalker(openapiPath)
	if err != nil {
		return nil, err
	}
	raw, err := os.ReadFile(fixturePath)
	if err != nil {
		return nil, err
	}
	var all []fixtureTest
	if err := json.Unmarshal(raw, &all); err != nil {
		return nil, err
	}
	live := make([]fixtureTest, 0, len(all))
	for _, t := range all {
		if t.Mode == "live" {
			live = append(live, t)
		}
	}
	return &ReplayRunner{replayDir, backend, fixturePath, walker, live}, nil
}

// coverageGate enforces the three startup checks documented in PR 3
// §"Coverage gate":
//  1. every fixture op has a decoder
//  2. every fixture op has a snapshot file
//  3. every snapshot's operation field is in the fixture
//
// Any failure returns a non-empty list of human-readable messages; the
// caller prints them and exits non-zero.
func (r *ReplayRunner) coverageGate() []string {
	var msgs []string
	fixtureOps := map[string]bool{}
	for _, t := range r.fixture {
		fixtureOps[t.Operation] = true
	}

	// 1. Decoder coverage
	var missing []string
	for op := range fixtureOps {
		if _, ok := decoders[op]; !ok {
			missing = append(missing, op)
		}
	}
	if len(missing) > 0 {
		sort.Strings(missing)
		msgs = append(msgs, fmt.Sprintf(
			"Go replay runner missing decoders for: %v. Add to decoders map in replay_runner.go.",
			missing,
		))
	}

	// 2. Snapshot completeness is not a gate: a missing snapshot fails its
	// own test in Run, and the rest still replay (missingSnapshot).
	wireDir := filepath.Join(r.replayDir, r.backend, "wire")

	// 3. Snapshot recognition
	if entries, err := os.ReadDir(wireDir); err == nil {
		for _, e := range entries {
			if filepath.Ext(e.Name()) != ".json" {
				continue
			}
			data, err := os.ReadFile(filepath.Join(wireDir, e.Name()))
			if err != nil {
				msgs = append(msgs, fmt.Sprintf(
					"Snapshot %s could not be read: %v.",
					e.Name(), err,
				))
				continue
			}
			var snap struct {
				Operation string `json:"operation"`
			}
			if err := json.Unmarshal(data, &snap); err != nil {
				msgs = append(msgs, fmt.Sprintf(
					"Snapshot %s is not valid JSON: %v.",
					e.Name(), err,
				))
				continue
			}
			if snap.Operation == "" {
				msgs = append(msgs, fmt.Sprintf(
					"Snapshot %s is missing the top-level `operation` field. Re-run the TS live canary; pre-PR3 snapshots are no longer supported.",
					e.Name(),
				))
				continue
			}
			if !fixtureOps[snap.Operation] {
				msgs = append(msgs, fmt.Sprintf(
					"Unknown operation %q in snapshot %s; TS dispatch table appears to have drifted from live-my-surface.json.",
					snap.Operation, e.Name(),
				))
			}
		}
	}

	return msgs
}

func (r *ReplayRunner) Run() int {
	if msgs := r.coverageGate(); len(msgs) > 0 {
		for _, m := range msgs {
			fmt.Fprintln(os.Stderr, m)
		}
		return 1
	}

	outDir := filepath.Join(r.replayDir, r.backend, "decode", "go")
	if err := os.MkdirAll(outDir, 0o755); err != nil {
		fmt.Fprintln(os.Stderr, err)
		return 1
	}

	failures := 0
	for _, t := range r.fixture {
		// A capture that never wrote this test's snapshot (a live test that
		// timed out, say) fails this test only. Refusing the whole replay
		// over it would hide every other snapshot's decode result.
		if msg := r.missingSnapshot(t); msg != "" {
			fmt.Fprintln(os.Stderr, msg)
			failures++
			continue
		}
		snap, err := r.readSnapshot(t.Name)
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
			failures++
			continue
		}
		var result ReplayResult
		if snap.Skipped {
			// Nothing to decode; record the skip so downstream consumers
			// see an explicit marker rather than a missing decode result.
			result = ReplayResult{
				SchemaVersion: ReplaySchemaVersion,
				Operation:     snap.Operation,
				Pages:         []ReplayPage{},
				Skipped:       true,
				SkipReason:    snap.SkipReason,
			}
			fmt.Printf("skip %s: %s\n", snap.Operation, snap.SkipReason)
		} else {
			result = r.decodeSnapshot(snap)
		}
		out, err := json.MarshalIndent(result, "", "  ")
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
			failures++
			continue
		}
		outPath := filepath.Join(outDir, safeName(t.Name)+".json")
		if err := os.WriteFile(outPath, out, 0o644); err != nil {
			fmt.Fprintln(os.Stderr, err)
			failures++
			continue
		}
		for _, p := range result.Pages {
			if !p.Decoded || len(p.MissingRequired) > 0 {
				failures++
				break
			}
		}
	}

	if failures > 0 {
		return 1
	}
	return 0
}

// missingSnapshot names a live fixture test whose wire snapshot the TS
// capture never wrote, or returns "" when the file is there. A deliberately
// skipped test still leaves a skip marker, so a missing file always means the
// capture didn't finish that test.
func (r *ReplayRunner) missingSnapshot(t fixtureTest) string {
	f := filepath.Join(r.replayDir, r.backend, "wire", safeName(t.Name)+".json")
	if _, err := os.Stat(f); err == nil {
		return ""
	}
	return fmt.Sprintf(
		"Snapshot missing for operation %s (test %q); expected at %s. Re-run TS live capture or check skip status.",
		t.Operation, t.Name, f,
	)
}

func (r *ReplayRunner) readSnapshot(testName string) (*wireSnapshot, error) {
	path := filepath.Join(r.replayDir, r.backend, "wire", safeName(testName)+".json")
	raw, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	var snap wireSnapshot
	if err := json.Unmarshal(raw, &snap); err != nil {
		return nil, err
	}
	// A skip-marker snapshot legitimately has zero pages — but ONLY zero
	// pages; a skipped marker carrying pages would mean the TS runner's
	// contract drifted.
	if snap.Skipped {
		if len(snap.Pages) != 0 || snap.PagesCount != 0 {
			return nil, fmt.Errorf("snapshot %s is marked skipped but carries %d pages (pages_count %d); a skip marker must be empty", path, len(snap.Pages), snap.PagesCount)
		}
		return &snap, nil
	}
	// A snapshot like `{"operation":"GetProject"}` unmarshals cleanly with
	// Pages == nil; decodeSnapshot would then loop zero times and Run()
	// would record zero failures — a silent green-pass with no decode
	// actually attempted. Require at least one page and a matching count.
	if len(snap.Pages) == 0 {
		return nil, fmt.Errorf("snapshot %s has no pages; expected at least one wire response", path)
	}
	if snap.PagesCount != len(snap.Pages) {
		return nil, fmt.Errorf("snapshot %s pages_count (%d) does not match len(pages) (%d)", path, snap.PagesCount, len(snap.Pages))
	}
	return &snap, nil
}

func (r *ReplayRunner) decodeSnapshot(snap *wireSnapshot) ReplayResult {
	decoder := decoders[snap.Operation]
	schema := r.walker.FindResponseSchema(snap.Operation)

	pages := make([]ReplayPage, 0, len(snap.Pages))
	for _, page := range snap.Pages {
		bodyText := resolveBodyText(page)

		rp := ReplayPage{Decoded: false}
		if err := decoder(bodyText); err == nil {
			rp.Decoded = true
		} else {
			s := err.Error()
			rp.DecodeError = &s
		}

		if schema != nil {
			// Per the TS validator: walk against parsed JSON, not the
			// SDK-decoded structure (decoders may drop unknown fields).
			// A page whose body is not parseable JSON gets empty arrays
			// here — the decode_error above already captures that failure.
			var body any
			if json.Unmarshal([]byte(bodyText), &body) == nil {
				rp.MissingRequired = r.walker.MissingRequired(body, schema)
				rp.ExtrasSeen = r.walker.ExtrasSeen(body, schema)
			}
		}
		// Emit `[]` rather than `null` for stable cross-language
		// comparator output (PR 4 jq diffs would otherwise false-fire).
		if rp.MissingRequired == nil {
			rp.MissingRequired = []string{}
		}
		if rp.ExtrasSeen == nil {
			rp.ExtrasSeen = []string{}
		}
		pages = append(pages, rp)
	}

	return ReplayResult{
		SchemaVersion: ReplaySchemaVersion,
		Operation:     snap.Operation,
		Pages:         pages,
	}
}
