// Package main provides a conformance test runner for the Go SDK.
//
// This runner reads JSON test definitions from conformance/tests/ and
// executes them against the SDK using a mock HTTP server.
//
// Unlike earlier iterations, this runner uses the real basecamp.Client
// (not the generated client) so that error mapping, retry, pagination,
// and HTTPS enforcement are exercised through the actual SDK code paths.
package main

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
)

// TestCase represents a single conformance test.
type TestCase struct {
	// Mode is "mock" (default) or "live". Live tests are owned by the TS
	// runner; non-TS runners filter them out at load time so unresolved
	// fixture placeholders and unknown operations don't false-pass as
	// mock conformance.
	//
	// A POINTER so an absent key stays distinguishable from `"mode": ""`. A
	// plain string collapses both to "", which would run an unrecognized mode
	// the other five runners refuse — see isMockMode in case_census.go.
	Mode            *string                `json:"mode"`
	Name            string                 `json:"name"`
	Description     string                 `json:"description"`
	Operation       string                 `json:"operation"`
	Method          string                 `json:"method"`
	Path            string                 `json:"path"`
	PathParams      map[string]interface{} `json:"pathParams"`
	QueryParams     map[string]interface{} `json:"queryParams"`
	RequestBody     map[string]interface{} `json:"requestBody"`
	MockResponses   []MockResponse         `json:"mockResponses"`
	Assertions      []Assertion            `json:"assertions"`
	Tags            []string               `json:"tags"`
	ConfigOverrides *ConfigOverrides       `json:"configOverrides"`
	RequestOptions  *RequestOptionsCase    `json:"requestOptions"`
	// Continuation is passed verbatim to the first call of a page sibling
	// (SPEC §8 "Single-Page Reads"); absent means the first page.
	Continuation *string `json:"continuation"`
	// FollowNext is how many more times a page sibling is called after the
	// first, each with the previous page's continuation, stopping early on
	// the last page. Assertions read the last page.
	FollowNext int `json:"followNext"`
	// Link is the server-provided link a ByLink case executes (SPEC §24). A
	// "{origin}", wherever it appears, is replaced by the mock server's origin.
	Link string `json:"link"`
	// PriorCalls are made first, in order, on the same client (SPEC §19):
	// what one call leaves on the client for the next (the read-your-writes
	// jar, whether the API origin honours Idempotency-Key).
	PriorCalls []PriorCall `json:"priorCalls"`
}

// PriorCall is one of a case's priorCalls: dispatched as the case's own
// operation is, its result unasserted, and a failure a fixture error.
type PriorCall struct {
	Operation      string                 `json:"operation"`
	Method         string                 `json:"method"`
	Path           string                 `json:"path"`
	PathParams     map[string]interface{} `json:"pathParams"`
	QueryParams    map[string]interface{} `json:"queryParams"`
	RequestBody    map[string]interface{} `json:"requestBody"`
	RequestOptions *RequestOptionsCase    `json:"requestOptions"`
}

// asCase is the prior call as a case executeOperation dispatches, on the
// case's client configuration.
func (p PriorCall) asCase(tc TestCase) TestCase {
	return TestCase{
		Name:            tc.Name,
		Operation:       p.Operation,
		Method:          p.Method,
		Path:            p.Path,
		PathParams:      p.PathParams,
		QueryParams:     p.QueryParams,
		RequestBody:     p.RequestBody,
		RequestOptions:  p.RequestOptions,
		ConfigOverrides: tc.ConfigOverrides,
		Tags:            tc.Tags,
	}
}

// RequestOptionsCase is a fixture's per-call request options (SPEC §13
// "Per-Call Request Options"). Headers ride basecamp.WithRequestOptions; Probe
// rides the call's context under a key this runner owns, and probeTransport —
// standing in for an app's RoundTripper — reflects it into X-Conformance-Probe
// so the mock server can see that it reached the transport.
type RequestOptionsCase struct {
	Headers map[string]string `json:"headers"`
	Probe   string            `json:"probe"`
	// Freshness is the call's freshness mode (SPEC §13 "Read-Your-Writes
	// Tokens"): "automatic", "require" or "omit".
	Freshness string `json:"freshness"`
}

// freshnessModes maps a fixture's freshness to the SDK's own option.
var freshnessModes = map[string]basecamp.FreshnessMode{
	"automatic": basecamp.FreshnessAutomatic,
	"require":   basecamp.FreshnessRequire,
	"omit":      basecamp.FreshnessOmit,
}

type conformanceProbeKey struct{}

type probeTransport struct{ inner http.RoundTripper }

func (p probeTransport) RoundTrip(req *http.Request) (*http.Response, error) {
	if v, ok := req.Context().Value(conformanceProbeKey{}).(string); ok {
		req = req.Clone(req.Context())
		req.Header.Set("X-Conformance-Probe", v)
	}
	return p.inner.RoundTrip(req)
}

// requestOptionsContext attaches a case's request options to ctx.
func requestOptionsContext(ctx context.Context, ro *RequestOptionsCase) context.Context {
	if ro == nil {
		return ctx
	}
	if ro.Probe != "" {
		ctx = context.WithValue(ctx, conformanceProbeKey{}, ro.Probe)
	}
	var opts basecamp.RequestOptions
	set := false
	if len(ro.Headers) > 0 {
		h := http.Header{}
		for k, v := range ro.Headers {
			h[k] = []string{v} // as written: the SDK, not the runner, canonicalizes
		}
		opts.Header = h
		set = true
	}
	if ro.Freshness != "" {
		mode, ok := freshnessModes[ro.Freshness]
		if !ok {
			// The schema's enum refuses it first; a mode the runner can't map
			// must not run as automatic.
			panic("conformance runner: unknown requestOptions.freshness " + ro.Freshness)
		}
		opts.Freshness = mode
		set = true
	}
	if set {
		ctx = basecamp.WithRequestOptions(ctx, opts)
	}
	return ctx
}

// ConfigOverrides allows per-test client configuration (e.g., non-localhost baseUrl).
type ConfigOverrides struct {
	BaseURL  string `json:"baseUrl"`
	MaxPages int    `json:"maxPages"`
	MaxItems int    `json:"maxItems"`
	// Page pins the list operation to a single page (SPEC §8). A POINTER
	// because 0 is a value a case names (a walk given page 0 must leave it off
	// its first request), and an int would make it indistinguishable from
	// absent, so the case would never reach the SDK.
	Page *int `json:"page"`
	// MaxRetries overrides the client-wide retry cap as a TOTAL attempt count
	// (SPEC §2). A POINTER because 0 is the value this override exists for —
	// "no retries, exactly one attempt" — and an int would make it
	// indistinguishable from absent, silently restoring the runner default.
	MaxRetries *int `json:"maxRetries"`
	// DevelopmentHTTPHosts are passed through WithDevelopmentHTTPHosts. Such
	// a case's base URL can name a host that does not resolve, so its
	// requests are dialed to the mock server whatever their host
	// (routeAllToMock).
	DevelopmentHTTPHosts []string `json:"developmentHttpHosts"`
	// WebOrigins are passed through WithWebOrigins, {{foreignOrigin}} resolved.
	WebOrigins []string `json:"webOrigins"`
	// CacheEnabled turns on the SDK's ETag store (SPEC §17), in a directory
	// of the case's own that the runner removes afterwards.
	CacheEnabled bool `json:"cacheEnabled"`
}

// routeAllToMock is a transport that dials every request, whatever its host,
// to the mock server's listener: a development-host case names a LAN host
// (e.g. 3.basecamp.10.0.1.1.nip.io) the runner cannot reach. Used only for
// cases that set developmentHttpHosts.
func routeAllToMock(server *httptest.Server) *http.Transport {
	addr := server.Listener.Addr().String()
	return &http.Transport{
		DialContext: func(ctx context.Context, network, _ string) (net.Conn, error) {
			var d net.Dialer
			return d.DialContext(ctx, network, addr)
		},
	}
}

// MockResponse defines a single mock HTTP response.
type MockResponse struct {
	Status       int               `json:"status"`
	NetworkError bool              `json:"networkError"`
	Headers      map[string]string `json:"headers"`
	Body         interface{}       `json:"body"`
	Delay        int               `json:"delay"`
}

// Assertion defines what to verify after the test.
type Assertion struct {
	Type     string      `json:"type"`
	Expected interface{} `json:"expected"`
	Min      float64     `json:"min"`
	Max      float64     `json:"max"`
	Path     string      `json:"path"`
	// Index selects which captured request to inspect for header assertions.
	// Defaults to 0 (first request); negative values index from the end.
	Index *int `json:"index,omitempty"`
	// Encoding is requestBodyRaw's encoding of Expected: "utf8" (default) or
	// "base64".
	Encoding string `json:"encoding,omitempty"`
	// OtherIndex is requestHeaderSame's second request, indexed as Index is.
	OtherIndex *int `json:"otherIndex,omitempty"`
}

// resolveIndex normalizes a request index against n captured requests.
// Negative indexes count from the end (-1 = last). Returns (0, false) when
// the index is out of range.
func resolveIndex(index, n int) (int, bool) {
	if n == 0 {
		return 0, false
	}
	if index < 0 {
		index += n
	}
	if index < 0 || index >= n {
		return 0, false
	}
	return index, true
}

// requestHeadersAt returns the headers captured for the given request index.
func requestHeadersAt(requestHeaders []http.Header, index int) (http.Header, bool) {
	i, ok := resolveIndex(index, len(requestHeaders))
	if !ok {
		return nil, false
	}
	return requestHeaders[i], true
}

// checkQueryParam validates one requestQueryParam assertion against a
// request's decoded query, returning "" when it holds. A string expected
// compares the parameter's first value, an array compares every value in
// order, and a parameter the request did not carry fails — values.Get would
// answer "" for it, which an expected "" would wrongly accept.
func checkQueryParam(values url.Values, name string, expected interface{}) string {
	actual, present := values[name]
	if !present || len(actual) == 0 {
		return fmt.Sprintf("Expected query parameter %q, but the request did not carry it", name)
	}
	if arr, ok := expected.([]interface{}); ok {
		want := make([]string, len(arr))
		for i, item := range arr {
			want[i] = expectedString(item)
		}
		if !slices.Equal(actual, want) {
			return fmt.Sprintf("Expected query parameter %q = %q, got %q", name, want, actual)
		}
		return ""
	}
	want := expectedString(expected)
	if actual[0] != want {
		return fmt.Sprintf("Expected query parameter %q = %q, got %q", name, want, actual[0])
	}
	return ""
}

// assertionIndex returns the Index value, defaulting to 0 if unset.
func assertionIndex(a Assertion) int {
	if a.Index == nil {
		return 0
	}
	return *a.Index
}

// TestResult captures the outcome of a test case.
type TestResult struct {
	Name    string
	Passed  bool
	Message string
}

func main() {
	// Wire-replay mode gate: when WIRE_REPLAY_DIR is set, dispatch to
	// the replay runner (replay_runner.go) and exit. The replay runner
	// consumes wire snapshots written by the canonical TS live runner;
	// see conformance/runner/typescript/live-runner.test.ts. Mock mode
	// (the rest of this function) runs only when the gate is unset.
	if dir := os.Getenv("WIRE_REPLAY_DIR"); dir != "" {
		backend := os.Getenv("BASECAMP_BACKEND")
		if backend == "" {
			fmt.Fprintln(os.Stderr, "BASECAMP_BACKEND is required when WIRE_REPLAY_DIR is set")
			os.Exit(1)
		}
		// Match the existing relative-path convention in this file: the
		// runner is invoked with cwd = conformance/runner/go.
		fixturePath := filepath.Join("..", "..", "tests", "live-my-surface.json")
		openapiPath := filepath.Join("..", "..", "..", "openapi.json")
		runner, err := NewReplayRunner(dir, backend, fixturePath, openapiPath)
		if err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		os.Exit(runner.Run())
	}

	testsDir := filepath.Join("..", "..", "tests")

	// Case census (#602) — see case_census.go. Taken up front, by its own walk,
	// so a fixture tree this runner's glob cannot see is reported before the run
	// rather than inferred from a short count afterwards.
	expectedCases, err := countNonLiveCases(testsDir)
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error taking fixture census: %v\n", err)
		os.Exit(1)
	}

	files, err := filepath.Glob(filepath.Join(testsDir, "*.json"))
	if err != nil {
		fmt.Fprintf(os.Stderr, "Error finding test files: %v\n", err)
		os.Exit(1)
	}

	// No early exit on an empty glob. The census walks recursively and this
	// glob does not, so "the census found fixtures but this runner globbed
	// none" is exactly the nested-fixture under-count the census exists to
	// reject — and returning success here would step over the comparison that
	// rejects it. Falling through runs zero cases and lets the count check
	// fail, which is the correct answer.
	if len(files) == 0 {
		fmt.Println("No test files found in", testsDir)
	}

	var results []TestResult
	passed, failed, skipped := 0, 0, 0
	// Exclusions recorded as they happen, from the same branch that increments
	// `skipped` — so the manifest cannot claim a different set than the run.
	var excluded []ManifestExclusion

	for _, file := range files {
		tests, err := loadTests(file)
		if err != nil {
			fmt.Fprintf(os.Stderr, "Error loading %s: %v\n", file, err)
			continue
		}

		fmt.Printf("\n=== %s ===\n", filepath.Base(file))

		for _, tc := range tests {
			if reason, ok := goSDKSkips[tc.Name]; ok {
				skipped++
				excluded = append(excluded, ManifestExclusion{File: filepath.Base(file), Name: tc.Name, Reason: reason})
				fmt.Printf("  SKIP: %s (%s)\n", tc.Name, reason)
				continue
			}

			result := runTest(tc)
			results = append(results, result)

			if result.Passed {
				passed++
				fmt.Printf("  PASS: %s\n", tc.Name)
			} else {
				failed++
				sanitized := strings.ReplaceAll(strings.ReplaceAll(result.Message, "\n", " "), "\r", "")
				fmt.Printf("  FAIL: %s\n        %s\n", tc.Name, sanitized)
			}
		}
	}

	fmt.Printf("\n=== Summary ===\n")
	fmt.Printf("Passed: %d, Failed: %d, Skipped: %d, Total: %d (fixtures declare %d non-live case(s))\n",
		passed, failed, skipped, passed+failed+skipped, expectedCases)

	countFailure := caseCountFailure(passed+failed+skipped, expectedCases)
	if countFailure != "" {
		fmt.Fprintf(os.Stderr, "\nFAIL: %s\n", countFailure)
	}

	// Written even when the run failed. A failing runner still has a truthful
	// exclusion set, and the collecting gate's absence rule reads a missing
	// manifest as "this runner did not report" — which would turn one failing
	// runner into a second, unrelated failure that obscures the first.
	manifestFailure := writeManifest(filepath.Join("..", "..", ".."), Manifest{
		Runner:   "go",
		Total:    expectedCases,
		Executed: passed + failed,
		Excluded: excluded,
	})
	if manifestFailure != nil {
		fmt.Fprintf(os.Stderr, "\nFAIL: could not write execution manifest: %v\n", manifestFailure)
	}

	if failed > 0 || countFailure != "" || manifestFailure != nil {
		os.Exit(1)
	}
}

// Tests where the Go SDK's behavior intentionally differs.
var goSDKSkips = map[string]string{
	"Mixed-case host and explicit default port stay on the mocked origin": "Go runner dials configOverrides.baseUrl directly (its httptest mock has its own origin); origin-interception normalization applies to the respx/WebMock/MSW/MockEngine runners",
	"Bracketed IPv6 loopback origin stays on the mocked origin":           "Go runner dials configOverrides.baseUrl directly (its httptest mock has its own origin); origin-interception normalization applies to the respx/WebMock/MSW/MockEngine runners",
}

func loadTests(filename string) ([]TestCase, error) {
	f, err := os.Open(filename)
	if err != nil {
		return nil, err
	}
	defer f.Close()

	var tests []TestCase
	dec := json.NewDecoder(f)
	dec.UseNumber() // Preserve large integer precision in Expected values
	if err := dec.Decode(&tests); err != nil {
		return nil, err
	}

	// Live tests are TS-only — filter them out so this runner doesn't
	// attempt mock dispatch on entries with unresolved ${PROJECT_ID}
	// fixtures or operations that only the live runner knows about.
	mockTests := tests[:0]
	for _, tc := range tests {
		if isMockMode(tc.Mode) {
			mockTests = append(mockTests, tc)
		}
	}
	return mockTests, nil
}

// Default account ID for conformance tests
const testAccountID = "999"

// The date window every GetUpcomingSchedule case is dispatched with. Fixed in
// the runner rather than read from the case: the cases predate the
// requestQueryParam assertion, which could now pin it.
const (
	upcomingWindowStart = "2026-06-01"
	upcomingWindowEnd   = "2026-06-30"
)

// The query every Search case is dispatched with, fixed for the same reason as
// the window above. It is required (an empty q is a client-side usage error),
// and the mock returns its queued body regardless of what is asked for.
const searchQuery = "Leto"

// operationResult holds the outcome of an SDK operation call.
type operationResult struct {
	err    error
	meta   map[string]interface{} // SDK-parsed metadata (e.g., "totalCount")
	result interface{}            // Deserialized SDK response for responseBody assertions
}

func runTest(tc TestCase) TestResult {
	// Defense-in-depth backstop for the operationally-harmful mockResponses
	// shapes: neither status nor networkError set (would be served as an HTTP
	// response), or both active. The AUTHORITATIVE oneOf enforcement — including
	// rejecting {status, networkError:false} and networkError values other than
	// true — is `make conformance-fixtures-check` (check-jsonschema against
	// conformance/schema.json), which runs before the runners. This truthiness
	// check can't distinguish an absent networkError from a present false one,
	// so it deliberately covers only the harmful cases, not the full schema.
	for i, mr := range tc.MockResponses {
		hasStatus := mr.Status != 0
		if hasStatus == mr.NetworkError {
			return TestResult{
				Name:    tc.Name,
				Passed:  false,
				Message: fmt.Sprintf("mockResponses[%d] must set exactly one of status or networkError (got status=%d, networkError=%t)", i, mr.Status, mr.NetworkError),
			}
		}
		// Header tokens are checked here, before dispatch: a resolver error raised
		// while serving would reach the SDK as a transport error, and an errorRaised
		// case would count it as the error it expects.
		for name, value := range mr.Headers {
			if _, err := resolveHeaderValue(value, time.Now(), "http://127.0.0.1:1"); err != nil {
				return TestResult{Name: tc.Name, Passed: false, Message: fmt.Sprintf("fixture error: mockResponses[%d].headers.%s: %v", i, name, err)}
			}
		}
	}

	// Track request count and timing with mutex protection
	var mu sync.Mutex
	var requestCount int
	var requestTimes []time.Time
	var requestPaths []string
	var requestQueries []url.Values
	var requestMethods []string
	var requestBodies []map[string]interface{}
	var requestRawBodies [][]byte
	var requestHeaders []http.Header
	// foreignCount counts the requests the second origin received, and
	// foreignOrigin is that origin, which {{foreignOrigin}} resolves to.
	var foreignCount int
	var foreignOrigin string

	// Detect if test uses Link next headers (SDK will auto-paginate)
	autoPaginates := false
	for _, mr := range tc.MockResponses {
		if link, ok := mr.Headers["Link"]; ok && strings.Contains(link, `rel="next"`) {
			autoPaginates = true
			break
		}
	}

	// Create mock server that serves responses in sequence
	responseIndex := 0
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		// Capture the request body (decoded as JSON when possible) so
		// requestBody / requestBodyAbsent assertions can inspect it, and its
		// raw bytes for requestBodyRaw.
		var body map[string]interface{}
		rawBody := []byte{}
		if r.Body != nil {
			raw, err := io.ReadAll(r.Body)
			if err != nil {
				// A body that couldn't be read must not pass as an empty one.
				http.Error(w, "conformance runner: reading the request body: "+err.Error(), http.StatusInternalServerError)
				return
			}
			if len(raw) > 0 {
				rawBody = raw
				dec := json.NewDecoder(bytes.NewReader(raw))
				dec.UseNumber()
				_ = dec.Decode(&body)
			}
		}

		mu.Lock()
		requestCount++
		requestTimes = append(requestTimes, time.Now())
		// As sent: an encoded slash in a link's sgid must arrive as %2F, so
		// compare the escaped path, not the decoded one.
		requestPaths = append(requestPaths, r.URL.EscapedPath())
		requestQueries = append(requestQueries, r.URL.Query())
		requestMethods = append(requestMethods, r.Method)
		requestBodies = append(requestBodies, body)
		requestRawBodies = append(requestRawBodies, rawBody)
		requestHeaders = append(requestHeaders, r.Header.Clone())
		idx := responseIndex
		responseIndex++
		mu.Unlock()

		if idx >= len(tc.MockResponses) {
			w.Header().Set("Content-Type", "application/json")
			if autoPaginates {
				// Beyond defined responses for paginated ops: empty 200 terminates pagination
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`[]`))
			} else {
				// Non-paginated overflow: 500 so retry exhaustion surfaces the error
				w.WriteHeader(http.StatusInternalServerError)
				w.Write([]byte(`{"error": "No more mock responses"}`))
			}
			return
		}

		resp := tc.MockResponses[idx]

		// Apply delay if specified
		if resp.Delay > 0 {
			time.Sleep(time.Duration(resp.Delay) * time.Millisecond)
		}

		// Genuine transport failure: hijack the connection and close it without
		// writing any response, forcing a real socket reset the SDK observes as
		// a network error. The request counter is already incremented above.
		if resp.NetworkError {
			if hj, ok := w.(http.Hijacker); ok {
				if conn, _, err := hj.Hijack(); err == nil {
					_ = conn.Close()
					return
				}
			}
			// Fallback: no hijack support — drop the connection via a panic the
			// httptest server converts into a reset (should not happen on the
			// default server, which supports hijacking).
			panic(http.ErrAbortHandler)
		}

		// Set Content-Type before any other headers (oapi-codegen
		// WithResponse parsing requires it for JSON body detection).
		w.Header().Set("Content-Type", "application/json")

		// Set response headers (may override Content-Type). Resolved at serve
		// time: a `{{httpdate+Ns}}` value is relative to NOW, not to when the
		// fixture was loaded.
		for k, v := range resp.Headers {
			resolved, err := resolveHeaderValue(v, time.Now(), foreignOrigin)
			if err != nil {
				fmt.Fprintf(os.Stderr, "fixture error: %v\n", err)
				os.Exit(1)
			}
			w.Header().Set(k, resolved)
		}

		w.WriteHeader(resp.Status)

		if resp.Body != nil {
			// If body is an object with a single array property (e.g.,
			// {"projects": [...]}), unwrap to just the array. The Go SDK's
			// generated client expects raw arrays for list endpoints.
			//
			// Success bodies only: an error body with one array-valued key is
			// the unwrapped field map ({"payload_url": ["is invalid"]}), and
			// unwrapping it would rewrite the fixture on the wire.
			bodyToWrite := resp.Body
			if obj, ok := bodyToWrite.(map[string]interface{}); ok && len(obj) == 1 && resp.Status < 400 {
				for _, v := range obj {
					if _, isArr := v.([]interface{}); isArr {
						bodyToWrite = v
					}
				}
			}
			bodyBytes, _ := json.Marshal(bodyToWrite)
			w.Write(bodyBytes)
		}
	})
	server := httptest.NewServer(handler)
	defer server.Close()
	// The second origin answers from the same queue, in the same order, and
	// only adds that it was reached: foreignRequestCount reads foreignCount.
	foreign := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		foreignCount++
		mu.Unlock()
		handler.ServeHTTP(w, r)
	}))
	defer foreign.Close()
	foreignOrigin = foreign.URL

	// Determine base URL: use configOverrides if present, else mock server
	baseURL := server.URL
	if tc.ConfigOverrides != nil && tc.ConfigOverrides.BaseURL != "" {
		baseURL = tc.ConfigOverrides.BaseURL
	}

	// Create SDK client using real basecamp.Client.
	// The SDK validates HTTPS at construction time for non-localhost URLs.
	// Catch panics from HTTPS enforcement to convert to *basecamp.Error.
	// Only intercept known validation panics; re-panic on unexpected ones.
	var opResult operationResult
	// ownStart is the index of the case's own first request: prior calls'
	// requests come first. priorFailure is a prior call that failed.
	ownStart := 0
	var priorFailure string
	func() {
		defer func() {
			if r := recover(); r != nil {
				msg := fmt.Sprintf("%v", r)
				var usage *basecamp.Error
				if err, ok := r.(error); ok && errors.As(err, &usage) && usage.Code == basecamp.CodeUsage {
					// e.g. a malformed WithDevelopmentHTTPHosts entry
					opResult.err = usage
				} else if strings.HasPrefix(msg, "basecamp: base URL must use HTTPS") ||
					strings.HasPrefix(msg, "basecamp: timeout must be positive") ||
					strings.HasPrefix(msg, "basecamp: max retries must not be negative") ||
					strings.HasPrefix(msg, "basecamp: max pages must be positive") {
					opResult.err = basecamp.ErrUsage(msg)
				} else {
					panic(r)
				}
			}
		}()

		cfg := &basecamp.Config{BaseURL: baseURL}
		if tc.ConfigOverrides != nil && tc.ConfigOverrides.CacheEnabled {
			dir, err := os.MkdirTemp("", "conformance-go-cache-")
			if err != nil {
				priorFailure = "fixture error: creating the ETag store's directory: " + err.Error()
				return
			}
			defer func() { _ = os.RemoveAll(dir) }()
			cfg.CacheEnabled = true
			cfg.CacheDir = dir
		}
		tp := &basecamp.StaticTokenProvider{Token: "conformance-test-token"}
		maxRetries := 3
		if tc.ConfigOverrides != nil && tc.ConfigOverrides.MaxRetries != nil {
			maxRetries = *tc.ConfigOverrides.MaxRetries
		}
		opts := []basecamp.ClientOption{
			basecamp.WithMaxRetries(maxRetries),
			basecamp.WithTimeout(10 * time.Second),
		}
		if tc.ConfigOverrides != nil && tc.ConfigOverrides.MaxPages > 0 {
			opts = append(opts, basecamp.WithMaxPages(tc.ConfigOverrides.MaxPages))
		}
		if tc.ConfigOverrides != nil && len(tc.ConfigOverrides.WebOrigins) > 0 {
			origins := make([]string, len(tc.ConfigOverrides.WebOrigins))
			for i, origin := range tc.ConfigOverrides.WebOrigins {
				origins[i] = strings.ReplaceAll(origin, foreignOriginToken, foreignOrigin)
			}
			opts = append(opts, basecamp.WithWebOrigins(origins...))
		}
		var inner http.RoundTripper = http.DefaultTransport
		if tc.ConfigOverrides != nil && len(tc.ConfigOverrides.DevelopmentHTTPHosts) > 0 {
			opts = append(opts, basecamp.WithDevelopmentHTTPHosts(tc.ConfigOverrides.DevelopmentHTTPHosts...))
			inner = routeAllToMock(server)
			opts = append(opts, basecamp.WithTransport(inner))
		}
		if tc.RequestOptions != nil {
			opts = append(opts, basecamp.WithTransport(probeTransport{inner: inner}))
		}
		client := basecamp.NewClient(cfg, tp, opts...)
		account := client.ForAccount(testAccountID)

		tc.Link = strings.ReplaceAll(tc.Link, "{origin}", server.URL)
		tc.Link = strings.ReplaceAll(tc.Link, foreignOriginToken, foreignOrigin)
		for i, prior := range tc.PriorCalls {
			pc := prior.asCase(tc)
			if r := executeOperation(requestOptionsContext(context.Background(), prior.RequestOptions), account, pc, server.URL); r.err != nil {
				priorFailure = fmt.Sprintf("fixture error: priorCalls[%d] (%s) failed: %v", i, prior.Operation, r.err)
				return
			}
		}
		mu.Lock()
		ownStart = requestCount
		mu.Unlock()
		opResult = executeOperation(requestOptionsContext(context.Background(), tc.RequestOptions), account, tc, server.URL)
	}()
	if priorFailure != "" {
		return *fail(tc, priorFailure)
	}

	// Implicit method invariant: the mock server answers any verb, so a
	// wrong-verb request (e.g. a PUT regressing to POST) would consume a
	// queued response silently. When the fixture declares a method and
	// carries no explicit requestMethod assertions, the first request must
	// use the fixture method.
	hasMethodAssertion := false
	for _, a := range tc.Assertions {
		if a.Type == "requestMethod" {
			hasMethodAssertion = true
		}
	}
	// The case's own first request: prior calls' requests come before it.
	if tc.Method != "" && !hasMethodAssertion && len(requestMethods) > ownStart &&
		!strings.EqualFold(requestMethods[ownStart], tc.Method) {
		return *fail(tc, fmt.Sprintf("Expected first request method %q, got %q", strings.ToUpper(tc.Method), requestMethods[ownStart]))
	}

	// Run assertions
	for _, assertion := range tc.Assertions {
		if result := checkAssertion(tc, assertion, opResult, requestCount, requestTimes, requestPaths, requestQueries, requestMethods, requestBodies, requestRawBodies, requestHeaders, foreignCount); result != nil {
			return *result
		}
	}

	return TestResult{
		Name:    tc.Name,
		Passed:  true,
		Message: "All assertions passed",
	}
}

// summarizeTemplateLibraryTodolists exposes representative decoded fields as portable scalars.
func summarizeTemplateLibraryTodolists(library *basecamp.TemplateLibraryTodolists) map[string]interface{} {
	result := map[string]interface{}{
		"bucket_id":  library.Bucket.ID,
		"todoset_id": library.Todoset.ID,
	}
	if len(library.Todolists) > 0 {
		result["first_todolist_id"] = library.Todolists[0].ID
	}
	return result
}

// summarizeEventFeedPage flattens a poll page into top-level scalars. Null and
// absence are reported as boolean predicates (first_performed_by_null,
// first_has_details) because a responseBody path is a top-level key only.
func summarizeEventFeedPage(page *basecamp.EventFeedPage) map[string]interface{} {
	result := map[string]interface{}{
		"event_count": len(page.Events),
		"position":    page.Position,
		"has_next":    page.Next != "",
	}
	if len(page.Events) == 0 {
		return result
	}
	first := page.Events[0]
	result["first_event_id"] = first.ID
	result["first_event_type"] = first.EventType
	result["first_recording_id"] = first.RecordingID
	result["first_performed_by_null"] = first.PerformedByID == nil
	result["first_has_details"] = first.Details != nil
	for _, event := range page.Events {
		if event.Details == nil {
			continue
		}
		// Details are verbatim JSON; decode the members this fixture pins.
		var details struct {
			BoostID          *int64  `json:"boost_id"`
			BoostedEventID   *int64  `json:"boosted_event_id"`
			BoostedEventType *string `json:"boosted_event_type"`
			ColumnID         *int64  `json:"column_id"`
			PreviousColumnID *int64  `json:"previous_column_id"`
		}
		if err := json.Unmarshal(event.Details, &details); err != nil {
			continue
		}
		var keys map[string]json.RawMessage
		_ = json.Unmarshal(event.Details, &keys)
		_, hasBoostedID := keys["boosted_event_id"]
		_, hasBoostedType := keys["boosted_event_type"]
		if details.BoostID != nil {
			if hasBoostedID && hasBoostedType && details.BoostedEventID == nil && details.BoostedEventType == nil {
				// A boost on the recording itself: both boosted_* members are
				// explicit nulls on the wire, and the verbatim bytes keep them.
				result["recording_boost_id"] = *details.BoostID
				result["recording_boost_nulls"] = true
			} else {
				result["boost_id"] = *details.BoostID
				if event.PerformedByID != nil {
					result["boost_performed_by_id"] = *event.PerformedByID
				}
				if details.BoostedEventID != nil {
					result["boosted_event_id"] = *details.BoostedEventID
				}
				if details.BoostedEventType != nil {
					result["boosted_event_type"] = *details.BoostedEventType
				}
			}
		}
		if details.ColumnID != nil {
			result["moved_column_id"] = *details.ColumnID
		}
		if details.PreviousColumnID != nil {
			result["moved_previous_column_id"] = *details.PreviousColumnID
		}
	}
	return result
}

// summarizeInboxPage flattens an inbox page into top-level scalars.
func summarizeInboxPage(page *basecamp.InboxPage) map[string]interface{} {
	result := map[string]interface{}{
		"item_count": len(page.Items),
		"position":   page.Position,
		"has_next":   page.Next != "",
	}
	if len(page.Items) == 0 {
		return result
	}
	first := page.Items[0]
	last := page.Items[len(page.Items)-1]
	result["first_addressing_id"] = first.AddressingID
	result["first_reason"] = first.Reason
	result["first_event_id"] = first.Event.ID
	result["first_event_type"] = first.Event.EventType
	result["last_addressing_id"] = last.AddressingID
	result["last_reason"] = last.Reason
	return result
}

// summarizeTemplateLibraryCardTables exposes the card table library as portable
func summarizeTemplateLibraryCardTables(library *basecamp.TemplateLibraryCardTables) map[string]interface{} {
	result := map[string]interface{}{
		"bucket_id":           library.Bucket.ID,
		"has_kanban_boardset": library.KanbanBoardset != nil,
		"card_tables_count":   len(library.CardTables),
	}
	if library.KanbanBoardset != nil {
		result["kanban_boardset_id"] = library.KanbanBoardset.ID
	}
	if len(library.CardTables) > 0 {
		result["first_card_table_id"] = library.CardTables[0].ID
	}
	return result
}

func summarizeCardTable(cardTable *basecamp.CardTable) map[string]interface{} {
	result := map[string]interface{}{
		"id":          cardTable.ID,
		"title":       cardTable.Title,
		"lists_count": len(cardTable.Lists),
	}
	if cardTable.Parent != nil {
		result["parent_id"] = cardTable.Parent.ID
	}
	if cardTable.Position != nil {
		result["position"] = *cardTable.Position
	}
	return result
}

func summarizeProjectConstruction(construction *basecamp.ProjectConstruction) map[string]interface{} {
	return map[string]interface{}{"id": construction.ID, "status": construction.Status}
}

func summarizeTemplateLibraryCopy(copy *basecamp.TemplateLibraryCopy) map[string]interface{} {
	result := map[string]interface{}{"id": copy.ID, "status": copy.Status}
	if copy.DestinationTodolist != nil {
		result["destination_todolist_id"] = copy.DestinationTodolist.ID
	}
	if copy.DestinationCardTable != nil {
		result["destination_card_table_id"] = copy.DestinationCardTable.ID
	}
	return result
}

// summarizeTemplatification exposes a templatification as portable
// scalars. It carries no destination parent, unlike a copy: the destination is
// always the library.
func summarizeTemplatification(templatification *basecamp.Templatification) map[string]interface{} {
	result := map[string]interface{}{"id": templatification.ID, "status": templatification.Status}
	if templatification.DestinationTodolist != nil {
		result["destination_todolist_id"] = templatification.DestinationTodolist.ID
	}
	if templatification.DestinationCardTable != nil {
		result["destination_card_table_id"] = templatification.DestinationCardTable.ID
	}
	return result
}

func summarizeTodolist(todolist *basecamp.Todolist) map[string]interface{} {
	return map[string]interface{}{"id": todolist.ID, "title": todolist.Title}
}

// summarizePings flattens a Ping list into top-level scalars, for the reason
// summarizeProjects gives. The ids and the first room_url show the array was
// decoded in the order served, not merely received.
func summarizePings(pings []basecamp.Ping) map[string]interface{} {
	summary := map[string]interface{}{
		"ping_count":          len(pings),
		"first_ping_id":       int64(0),
		"last_ping_id":        int64(0),
		"first_ping_room_url": "",
	}
	if len(pings) > 0 {
		summary["first_ping_id"] = pings[0].ID
		summary["last_ping_id"] = pings[len(pings)-1].ID
		summary["first_ping_room_url"] = pings[0].RoomURL
	}
	return summary
}

// summarizeProjects flattens an accumulated project list into top-level
// scalars.
//
// Flat and scalar because that is the only path form every runner can resolve:
// Go and TypeScript read a responseBody path as a top-level key with no dot
// splitting, and the Swift and Kotlin navigators descend through objects only,
// so neither a dotted path nor an array index is portable.
//
// It exists so a fixture can prove the items of a followed page were
// ACCUMULATED, not merely fetched. requestCount only sees that the second
// request happened, and meta.totalCount is the X-Total-Count header rather than
// the item count, so an SDK that fetched page 2 and discarded its body
// satisfies both.
func summarizeProjects(projects []basecamp.Project) map[string]interface{} {
	summary := map[string]interface{}{
		"project_count":    len(projects),
		"first_project_id": int64(0),
		"last_project_id":  int64(0),
	}
	if len(projects) > 0 {
		summary["first_project_id"] = projects[0].ID
		summary["last_project_id"] = projects[len(projects)-1].ID
	}
	return summary
}

// summarizeSearch flattens a search result list into top-level scalars, one
// group per branch of BC3's polymorphic search projection.
//
// Flat and scalar for the reason summarizeProjects gives. Boolean for a second
// reason: the response is an ARRAY and no assertion type expresses absence
// inside one — there is headerAbsent and requestBodyAbsent, but no
// responseBodyAbsent — and the file-attachment branch is recognized precisely
// BY the absence of the five envelope keys. Encoding that as a boolean is the
// established idiom (last_has_upload, uploads_write.json).
//
// Each hit is selected by predicate rather than by index, so a fixture can
// present one branch alone and still assert the others report honestly.
//
// The has_* values are non-zero tests here rather than non-null ones: the
// public wrapper types ID/Title/Type/URL/AppURL as values with omitempty, so an
// absent key arrives as the zero value. That collapse is exactly the hazard
// MIGRATING.md warns about — a file-attachment hit renders as a blank row — and
// the assertions pin it either way, since the wire genuinely omits the keys.
func summarizeSearch(results []basecamp.SearchResult) map[string]interface{} {
	find := func(pred func(basecamp.SearchResult) bool) *basecamp.SearchResult {
		for i := range results {
			if pred(results[i]) {
				return &results[i]
			}
		}
		return nil
	}
	intOrZero := func(p *int32) int {
		if p == nil {
			return 0
		}
		return int(*p)
	}

	bubbleUps := 0
	for _, r := range results {
		if r.BubbleUpURL != "" {
			bubbleUps++
		}
	}

	summary := map[string]interface{}{
		"result_count":        len(results),
		"bubble_up_url_count": bubbleUps,
	}

	// The generic recording envelope — the control group. Any hit carrying a
	// type went through recordings/_recording.json.jbuilder.
	summary["generic_type"] = ""
	for _, k := range []string{"id", "title", "type", "url", "app_url"} {
		summary["generic_has_"+k] = false
		summary["attachment_has_"+k] = false
	}
	if g := find(func(r basecamp.SearchResult) bool { return r.Type != "" }); g != nil {
		summary["generic_type"] = g.Type
		summary["generic_has_id"] = g.ID != 0
		summary["generic_has_title"] = g.Title != ""
		summary["generic_has_type"] = true
		summary["generic_has_url"] = g.URL != ""
		summary["generic_has_app_url"] = g.AppURL != ""
	}

	// The file-attachment branch: searches/_attachment.json.jbuilder writes its
	// own projection, so the absence of a type IS the discriminator.
	summary["attachment_has_content"] = false
	summary["attachment_has_description"] = false
	summary["attachment_filename"] = ""
	summary["attachment_content_type"] = ""
	summary["attachment_byte_size"] = int64(0)
	summary["attachment_previewable"] = false
	summary["attachment_width"] = 0
	summary["attachment_height"] = 0
	if a := find(func(r basecamp.SearchResult) bool { return r.Type == "" }); a != nil {
		summary["attachment_has_id"] = a.ID != 0
		summary["attachment_has_title"] = a.Title != ""
		summary["attachment_has_type"] = false
		summary["attachment_has_url"] = a.URL != ""
		summary["attachment_has_app_url"] = a.AppURL != ""
		summary["attachment_has_content"] = a.Content != nil
		summary["attachment_has_description"] = a.Description != nil
		summary["attachment_filename"] = a.Filename
		summary["attachment_content_type"] = a.ContentType
		summary["attachment_byte_size"] = a.ByteSize
		summary["attachment_previewable"] = a.Previewable
		summary["attachment_width"] = intOrZero(a.Width)
		summary["attachment_height"] = intOrZero(a.Height)
	}

	// The chat upload line: a bespoke six-key attachments aggregate carrying
	// title/url and NONE of the rich-text id/sgid/preview keys.
	summary["upload_line_type"] = ""
	summary["upload_boosts_count"] = 0
	summary["upload_attachment_filename"] = ""
	summary["upload_attachment_has_title"] = false
	summary["upload_attachment_has_id"] = false
	summary["upload_attachment_has_sgid"] = false
	if u := find(func(r basecamp.SearchResult) bool { return r.Type == "Chat::Lines::Upload" }); u != nil {
		summary["upload_line_type"] = u.Type
		summary["upload_boosts_count"] = u.BoostsCount
		if len(u.Attachments) > 0 {
			att := u.Attachments[0]
			summary["upload_attachment_filename"] = att.Filename
			summary["upload_attachment_has_title"] = att.Title != ""
			summary["upload_attachment_has_id"] = att.ID != 0
			summary["upload_attachment_has_sgid"] = att.SGID != ""
		}
	}

	// The gauge needle: the same attachments key carrying the OTHER variant —
	// the rich-text one, with id and sgid populated.
	summary["needle_type"] = ""
	summary["needle_color"] = ""
	summary["needle_position"] = 0
	summary["needle_comments_count"] = 0
	summary["needle_comment_count"] = 0
	summary["needle_boosts_count"] = 0
	summary["needle_attachment_has_id"] = false
	summary["needle_attachment_has_sgid"] = false
	summary["needle_attachment_width"] = 0
	if n := find(func(r basecamp.SearchResult) bool { return r.Type == "Gauge::Needle" }); n != nil {
		summary["needle_type"] = n.Type
		summary["needle_color"] = n.Color
		summary["needle_position"] = n.Position
		summary["needle_comments_count"] = n.CommentsCount
		summary["needle_comment_count"] = n.CommentCount
		summary["needle_boosts_count"] = n.BoostsCount
		if len(n.Attachments) > 0 {
			att := n.Attachments[0]
			summary["needle_attachment_has_id"] = att.ID != 0
			summary["needle_attachment_has_sgid"] = att.SGID != ""
			summary["needle_attachment_width"] = intOrZero(att.Width)
		}
	}

	// The kanban list: list-partial keys over the envelope, on_hold nested, and
	// a color emitted unconditionally with a null value.
	summary["kanban_type"] = ""
	summary["kanban_position"] = 0
	summary["kanban_cards_count"] = 0
	summary["kanban_comment_count"] = 0
	summary["kanban_subscriber_count"] = 0
	summary["kanban_has_color"] = false
	summary["kanban_has_on_hold"] = false
	summary["kanban_on_hold_cards_count"] = 0
	if k := find(func(r basecamp.SearchResult) bool { return r.Type == "Kanban::Column" }); k != nil {
		summary["kanban_type"] = k.Type
		summary["kanban_position"] = k.Position
		summary["kanban_cards_count"] = k.CardsCount
		summary["kanban_comment_count"] = k.CommentCount
		summary["kanban_subscriber_count"] = len(k.Subscribers)
		summary["kanban_has_color"] = k.Color != ""
		summary["kanban_has_on_hold"] = k.OnHold != nil
		if k.OnHold != nil {
			summary["kanban_on_hold_cards_count"] = k.OnHold.CardsCount
		}
	}

	return summary
}

// followPages drives a page sibling the way the page-read cases ask (SPEC §8
// "Single-Page Reads"): one call with the case's continuation, then up to
// FollowNext more, each passed the previous page's continuation through its
// string form, stopping early on the last page. read returns that page's
// continuation ("" on the last page).
func followPages(tc TestCase, origin string, read func(continuation string) (string, error)) error {
	continuation := ""
	if tc.Continuation != nil {
		continuation = withOrigin(*tc.Continuation, origin)
	}
	next, err := read(continuation)
	if err != nil {
		return err
	}
	for i := 0; i < tc.FollowNext && next != ""; i++ {
		if next, err = read(next); err != nil {
			return err
		}
	}
	return nil
}

// firstPageOverride is the configOverrides.page a page-read case pins its
// first call to, or 0 for none. It is passed on every call: the first sends
// it, and a call with a continuation ignores it by contract (SPEC §8 "A
// continuation wins").
func firstPageOverride(tc TestCase) int {
	if tc.ConfigOverrides == nil || tc.ConfigOverrides.Page == nil || *tc.ConfigOverrides.Page <= 0 {
		return 0
	}
	return *tc.ConfigOverrides.Page
}

// walkPage is the configOverrides.page a walk is given, whatever its sign,
// and whether the case names one at all. A page of 0 or less pins nothing,
// and it is the SDK, not the runner, that must leave it off the walk's first
// request (SPEC §8); dropping it here would make those cases pass without
// reaching the SDK.
func walkPage(tc TestCase) (page int, given bool) {
	if tc.ConfigOverrides == nil || tc.ConfigOverrides.Page == nil {
		return 0, false
	}
	return *tc.ConfigOverrides.Page, true
}

// withOrigin writes the mock server's origin in for a leading "{origin}" in a
// case's literal continuation, the inverse of what pageMeta does to next.
func withOrigin(continuation, origin string) string {
	if rest, ok := strings.CutPrefix(continuation, "{origin}"); ok {
		return origin + rest
	}
	return continuation
}

// pageMeta exposes a page's portable metadata for responseMeta assertions:
// itemCount, hasNext, next (with the mock server's origin written as
// "{origin}") and totalCount. Absent next and totalCount are a bare nil, never
// a typed nil pointer inside the interface, so an "expected": null compares.
func pageMeta[T any](page *basecamp.Page[T], origin string) map[string]interface{} {
	var next interface{}
	if page.Next != "" {
		n := page.Next
		if strings.HasPrefix(n, origin) {
			n = "{origin}" + strings.TrimPrefix(n, origin)
		}
		next = n
	}
	var totalCount interface{}
	if page.TotalCount != nil {
		totalCount = *page.TotalCount
	}
	return map[string]interface{}{
		"itemCount":  len(page.Items),
		"hasNext":    page.HasNext(),
		"next":       next,
		"totalCount": totalCount,
	}
}

// executeOperation dispatches to the appropriate SDK service method.
// Returns the operation result with error and optional metadata.
func executeOperation(ctx context.Context, account *basecamp.AccountClient, tc TestCase, origin string) operationResult {
	switch tc.Operation {
	case "ListProjectsPage":
		var listOpts *basecamp.ProjectListOptions
		if pin := firstPageOverride(tc); pin > 0 {
			listOpts = &basecamp.ProjectListOptions{Page: pin}
		}
		var last *basecamp.Page[basecamp.Project]
		err := followPages(tc, origin, func(continuation string) (string, error) {
			page, err := account.Projects().ListPage(ctx, listOpts, continuation)
			if err != nil {
				return "", err
			}
			last = page
			return page.Next, nil
		})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{meta: pageMeta(last, origin)}

	// q comes from the case's queryParams when it names one, else "": a page
	// read given a continuation needs no q, since the continuation carries it,
	// and one with neither is the usage error the SDK raises before any request.
	case "SearchPage":
		query := ""
		if q, ok := tc.QueryParams["q"]; ok {
			query = fmt.Sprint(q)
		}
		var searchOpts *basecamp.SearchOptions
		if pin := firstPageOverride(tc); pin > 0 {
			searchOpts = &basecamp.SearchOptions{Page: pin}
		}
		var last *basecamp.Page[basecamp.SearchResult]
		first := true
		err := followPages(tc, origin, func(continuation string) (string, error) {
			// Only the first call takes q: a followed continuation carries it.
			q := ""
			if first {
				q = query
			}
			first = false
			page, err := account.Search().SearchPage(ctx, q, searchOpts, continuation)
			if err != nil {
				return "", err
			}
			last = page
			return page.Next, nil
		})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{meta: pageMeta(last, origin)}

	case "GetPersonProgressPage":
		personID := getInt64Param(tc.PathParams, "personId")
		var progressOpts *basecamp.TimelineListOptions
		if pin := firstPageOverride(tc); pin > 0 {
			progressOpts = &basecamp.TimelineListOptions{Page: pin}
		}
		var last *basecamp.PersonProgressPageResult
		err := followPages(tc, origin, func(continuation string) (string, error) {
			result, err := account.Timeline().PersonProgressPage(ctx, personID, progressOpts, continuation)
			if err != nil {
				return "", err
			}
			last = result
			return result.Events.Next, nil
		})
		if err != nil {
			return operationResult{err: err}
		}
		meta := pageMeta(last.Events, origin)
		var personIDMeta interface{}
		if last.Person != nil {
			personIDMeta = last.Person.ID
		}
		meta["personId"] = personIDMeta
		return operationResult{meta: meta}

	case "ListProjects":
		var opts *basecamp.ProjectListOptions
		// A page of 0 or less is forwarded too: the SDK, not the runner, must
		// leave it off the walk's first request (SPEC §8).
		if page, given := walkPage(tc); given || (tc.ConfigOverrides != nil && tc.ConfigOverrides.MaxItems > 0) {
			opts = &basecamp.ProjectListOptions{
				Limit: tc.ConfigOverrides.MaxItems,
				Page:  page,
			}
		}
		result, err := account.Projects().List(ctx, opts)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
			result: summarizeProjects(result.Projects),
		}

	case "Search":
		result, err := account.Search().Search(ctx, searchQuery, nil)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeSearch(result.Results)}

	case "GetProject":
		projectID := getInt64Param(tc.PathParams, "projectId")
		project, err := account.Projects().Get(ctx, projectID)
		return operationResult{err: err, result: project}

	case "ListRecentProjects":
		projects, err := account.Projects().ListRecent(ctx)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeProjects(projects)}

	case "JoinProject":
		projectID := getInt64Param(tc.PathParams, "projectId")
		err := account.Projects().Join(ctx, projectID)
		return operationResult{err: err}

	case "RecordProjectVisit":
		projectID := getInt64Param(tc.PathParams, "projectId")
		err := account.Projects().RecordVisit(ctx, projectID)
		return operationResult{err: err}

	case "ListPings":
		pings, err := account.Pings().List(ctx)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizePings(pings)}

	case "CreatePing":
		userIDs, _ := getInt64SliceParam(tc.RequestBody, "user_ids")
		ping, err := account.Pings().Create(ctx, &basecamp.CreatePingRequest{
			UserIDs:  userIDs,
			NewGroup: getBoolParam(tc.RequestBody, "new_group"),
		})
		return operationResult{err: err, result: ping}

	case "CreateEmbed":
		embed, err := account.Embeds().Create(ctx, getStringParam(tc.RequestBody, "url"))
		return operationResult{err: err, result: embed}

	case "ListHillChartVersions":
		result, err := account.HillCharts().ListVersions(ctx, getInt64Param(tc.PathParams, "todosetId"), nil)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	case "CreateHillChartVersion":
		// A key the fixture omits stays unset and never reaches the wire, so an
		// empty fixture body posts {}.
		req := &basecamp.CreateHillChartVersionRequest{
			Description: getStringParam(tc.RequestBody, "description"),
		}
		if raw, ok := tc.RequestBody["dots"].([]interface{}); ok {
			req.Dots = make([]basecamp.HillChartDotPosition, 0, len(raw))
			for _, d := range raw {
				dot, _ := d.(map[string]interface{})
				req.Dots = append(req.Dots, basecamp.HillChartDotPosition{
					ID:       getInt64Param(dot, "id"),
					Position: int(getInt64Param(dot, "position")),
				})
			}
		}
		if raw, ok := tc.RequestBody["subscriptions"]; ok {
			ids := toInt64Slice(raw)
			req.Subscriptions = &ids
		}
		version, err := account.HillCharts().CreateVersion(ctx, getInt64Param(tc.PathParams, "todosetId"), req)
		return operationResult{err: err, result: version}

	case "GetHillChartVersion":
		version, err := account.HillCharts().GetVersion(ctx, getInt64Param(tc.PathParams, "todosetId"), getInt64Param(tc.PathParams, "versionId"))
		return operationResult{err: err, result: version}

	case "ListDoors":
		result, err := account.Doors().List(ctx, getInt64Param(tc.PathParams, "bucketId"))
		return operationResult{err: err, result: result}

	case "GetDoor":
		door, err := account.Doors().Get(ctx, getInt64Param(tc.PathParams, "doorId"))
		return operationResult{err: err, result: door}

	case "CreateDoor":
		// A key the fixture omits stays unset and never reaches the wire.
		fields, _ := tc.RequestBody["door"].(map[string]interface{})
		door, err := account.Doors().Create(ctx, getInt64Param(tc.PathParams, "bucketId"), &basecamp.CreateDoorRequest{
			Service:          getStringParam(fields, "service"),
			URL:              getStringParam(fields, "url"),
			Title:            getStringParam(fields, "title"),
			Description:      getStringParam(fields, "description"),
			VisibleToClients: getOptBoolParam(tc.RequestBody, "visible_to_clients"),
		})
		return operationResult{err: err, result: door}

	case "UpdateDoor":
		req := &basecamp.UpdateDoorRequest{
			VisibleToClients: getOptBoolParam(tc.RequestBody, "visible_to_clients"),
		}
		if fields, ok := tc.RequestBody["door"].(map[string]interface{}); ok {
			req.Service = getStringParam(fields, "service")
			req.URL = getStringParam(fields, "url")
			req.Title = getStringParam(fields, "title")
			if _, present := fields["description"]; present {
				description := getStringParam(fields, "description")
				req.Description = &description
			}
		}
		door, err := account.Doors().Update(ctx, getInt64Param(tc.PathParams, "doorId"), req)
		return operationResult{err: err, result: door}

	case "DeleteDoor":
		err := account.Doors().Delete(ctx, getInt64Param(tc.PathParams, "doorId"))
		return operationResult{err: err}

	case "GetRecording":
		recording, err := account.Recordings().Get(ctx, getInt64Param(tc.PathParams, "recordingId"))
		return operationResult{err: err, result: recording}

	case "GetEmbed":
		embed, err := account.Embeds().Get(ctx, getStringParam(tc.PathParams, "sgid"))
		return operationResult{err: err, result: embed}

	case "GetTemplateLibraryTodolists":
		library, err := account.Templates().GetLibraryTodolists(ctx)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeTemplateLibraryTodolists(library)}

	case "GetTemplateLibraryCardTables":
		library, err := account.Templates().GetLibraryCardTables(ctx)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeTemplateLibraryCardTables(library)}

	case "CreateTemplateLibraryCardTable":
		cardTable, err := account.Templates().CreateLibraryCardTable(ctx, getStringParam(tc.RequestBody, "name"))
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeCardTable(cardTable)}

	case "CreateTemplateLibraryTodolist":
		todolist, err := account.Templates().CreateLibraryTodolist(ctx, &basecamp.CreateTemplateLibraryTodolistRequest{
			Name:        getStringParam(tc.RequestBody, "name"),
			Description: getStringParam(tc.RequestBody, "description"),
		})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeTodolist(todolist)}

	case "CreateTemplatification":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		templatification, err := account.Templates().CreateTemplatification(ctx, bucketID, recordingID,
			&basecamp.CreateTemplatificationRequest{
				TemplateName:      getStringParam(tc.RequestBody, "template_name"),
				CopyComments:      getOptBoolParam(tc.RequestBody, "copy_comments"),
				CopyAssignments:   getOptBoolParam(tc.RequestBody, "copy_assignments"),
				MoveCardsToTriage: getOptBoolParam(tc.RequestBody, "move_cards_to_triage"),
			})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeTemplatification(templatification)}

	case "GetTemplatification":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		templatificationID := getInt64Param(tc.PathParams, "templatificationId")
		templatification, err := account.Templates().GetTemplatification(ctx, bucketID, recordingID, templatificationID)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeTemplatification(templatification)}

	case "CreateTemplateLibraryCopy":
		templateRecordingID, parseErr := getExactInt64Param(tc.RequestBody, "template_recording_id")
		if parseErr != nil {
			return operationResult{err: basecamp.ErrUsage(parseErr.Error())}
		}
		copyRequest := basecamp.CreateTemplateLibraryCopyRequest{
			TemplateRecordingID:   templateRecordingID,
			AddingPeopleConfirmed: getBoolParam(tc.RequestBody, "adding_people_confirmed"),
		}
		if _, ok := tc.RequestBody["destination_parent_id"]; ok {
			destinationParentID, parseErr := getExactInt64Param(tc.RequestBody, "destination_parent_id")
			if parseErr != nil {
				return operationResult{err: basecamp.ErrUsage(parseErr.Error())}
			}
			copyRequest.DestinationParentID = destinationParentID
		}
		if _, ok := tc.RequestBody["destination_project_id"]; ok {
			destinationProjectID, parseErr := getExactInt64Param(tc.RequestBody, "destination_project_id")
			if parseErr != nil {
				return operationResult{err: basecamp.ErrUsage(parseErr.Error())}
			}
			copyRequest.DestinationProjectID = destinationProjectID
		}
		libraryCopy, err := account.Templates().CreateLibraryCopy(ctx, &copyRequest)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeTemplateLibraryCopy(libraryCopy)}

	case "CreateProjectFromTemplate":
		templateID, parseErr := getExactInt64Param(tc.PathParams, "templateId")
		if parseErr != nil {
			return operationResult{err: basecamp.ErrUsage(parseErr.Error())}
		}
		construction, err := account.Templates().CreateProject(ctx, templateID,
			getStringParam(tc.RequestBody, "name"),
			getStringParam(tc.RequestBody, "description"),
			&basecamp.CreateProjectOptions{StartDate: getStringParam(tc.RequestBody, "start_date")})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeProjectConstruction(construction)}

	case "GetTemplateLibraryCopy":
		copyID, parseErr := getExactInt64Param(tc.PathParams, "copyId")
		if parseErr != nil {
			return operationResult{err: basecamp.ErrUsage(parseErr.Error())}
		}
		libraryCopy, err := account.Templates().GetLibraryCopy(ctx, copyID)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeTemplateLibraryCopy(libraryCopy)}

	case "PollEvents":
		page, err := account.EventFeed().PollEvents(ctx, &basecamp.PollEventsOptions{Since: basecamp.SinceNow})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeEventFeedPage(page)}

	case "PollInbox":
		page, err := account.EventFeed().PollInbox(ctx, &basecamp.PollInboxOptions{Since: basecamp.SinceNow})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summarizeInboxPage(page)}

	case "CreateStreamTicket":
		ticket, err := account.EventFeed().CreateStreamTicket(ctx)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: map[string]interface{}{
			"ticket":     ticket.Ticket,
			"expires_in": ticket.ExpiresIn,
			"url":        ticket.URL,
		}}

	case "CreateProject":
		name := getStringParam(tc.RequestBody, "name")
		if name == "" {
			name = "Conformance Test"
		}
		_, err := account.Projects().Create(ctx, &basecamp.CreateProjectRequest{Name: name})
		return operationResult{err: err}

	case "UpdateProject":
		projectID := getInt64Param(tc.PathParams, "projectId")
		name := getStringParam(tc.RequestBody, "name")
		if name == "" {
			name = "Conformance Test"
		}
		_, err := account.Projects().Update(ctx, projectID, &basecamp.UpdateProjectRequest{Name: name})
		return operationResult{err: err}

	case "TrashProject":
		projectID := getInt64Param(tc.PathParams, "projectId")
		err := account.Projects().Trash(ctx, projectID)
		return operationResult{err: err}

	case "ListTodos":
		todolistID := getInt64Param(tc.PathParams, "todolistId")
		var todoOpts *basecamp.TodoListOptions
		if tc.ConfigOverrides != nil && tc.ConfigOverrides.MaxItems > 0 {
			todoOpts = &basecamp.TodoListOptions{Limit: tc.ConfigOverrides.MaxItems}
		}
		result, err := account.Todos().List(ctx, todolistID, todoOpts)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	case "GetTodo":
		todoID := getInt64Param(tc.PathParams, "todoId")
		_, err := account.Todos().Get(ctx, todoID)
		return operationResult{err: err}

	case "CreateTodo":
		todolistID := getInt64Param(tc.PathParams, "todolistId")
		content := getStringParam(tc.RequestBody, "content")
		if content == "" {
			content = "Conformance Test"
		}
		_, err := account.Todos().Create(ctx, todolistID, &basecamp.CreateTodoRequest{Content: content})
		return operationResult{err: err}

	case "ListTodosetTodos":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		todosetID := getInt64Param(tc.PathParams, "todosetId")
		_, err := account.Todos().ListInTodoset(ctx, bucketID, todosetID, nil)
		return operationResult{err: err}

	case "CreateTodosetTodo":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		todosetID := getInt64Param(tc.PathParams, "todosetId")
		content := getStringParam(tc.RequestBody, "content")
		if content == "" {
			content = "Conformance Test"
		}
		_, err := account.Todos().CreateInTodoset(ctx, bucketID, todosetID, &basecamp.CreateTodoRequest{Content: content})
		return operationResult{err: err}

	case "CompleteTodo":
		todoID := getInt64Param(tc.PathParams, "todoId")
		err := account.Todos().Complete(ctx, todoID)
		return operationResult{err: err}

	case "Subscribe":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		_, err := account.Subscriptions().Subscribe(ctx, recordingID)
		return operationResult{err: err}

	case "ListMyBookmarks":
		_, err := account.Bookmarks().List(ctx, 0)
		return operationResult{err: err}

	case "ListMyAssignmentsByProject":
		_, err := account.MyAssignments().AssignmentsByProject(ctx, nil)
		return operationResult{err: err}

	case "ListMyAssigningsByProject":
		_, err := account.MyAssignments().AssigningsByProject(ctx, nil)
		return operationResult{err: err}

	case "ListMyOverdueAssignings":
		_, err := account.MyAssignments().OverdueAssignings(ctx, nil)
		return operationResult{err: err}

	case "ListMyCompletedAssignings":
		_, err := account.MyAssignments().CompletedAssignings(ctx, nil)
		return operationResult{err: err}

	case "ListMyCompletedAssignments":
		_, err := account.MyAssignments().CompletedAssignments(ctx, nil)
		return operationResult{err: err}

	// By-project lists page by an opaque cursor, so there is no first page to pin.
	case "ListMyAssignmentsByProjectPage":
		var last *basecamp.Page[basecamp.MyAssignmentProject]
		err := followPages(tc, origin, func(continuation string) (string, error) {
			page, err := account.MyAssignments().AssignmentsByProjectPage(ctx, nil, continuation)
			if err != nil {
				return "", err
			}
			last = page
			return page.Next, nil
		})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{meta: pageMeta(last, origin)}

	case "ListMyDrafts":
		_, err := account.Drafts().List(ctx, 0)
		return operationResult{err: err}

	case "GetMyNote":
		_, err := account.MyNotes().Get(ctx)
		return operationResult{err: err}

	case "PrioritizeAssignment":
		id := getInt64Param(tc.RequestBody, "id")
		err := account.MyAssignments().Prioritize(ctx, id)
		return operationResult{err: err}

	case "DeprioritizeAssignment":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		err := account.MyAssignments().Deprioritize(ctx, recordingID)
		return operationResult{err: err}

	case "ReorderUpNext":
		sourceID := getInt64Param(tc.RequestBody, "source_id")
		position := getInt64Param(tc.RequestBody, "position")
		err := account.MyAssignments().Reorder(ctx, sourceID, int32(position))
		return operationResult{err: err}

	case "GetCalendar":
		calendarID := getInt64Param(tc.PathParams, "calendarId")
		_, err := account.Calendars().Get(ctx, calendarID)
		return operationResult{err: err}

	case "UpdateBoost":
		boostID := getInt64Param(tc.PathParams, "boostId")
		_, err := account.Boosts().Update(ctx, boostID, getStringParam(tc.RequestBody, "content"))
		return operationResult{err: err}

	case "UpdateCalendar":
		calendarID := getInt64Param(tc.PathParams, "calendarId")
		color := ""
		if cal, ok := tc.RequestBody["calendar"].(map[string]interface{}); ok {
			if c, ok := cal["color"].(string); ok {
				color = c
			}
		}
		_, err := account.Calendars().Update(ctx, calendarID, color)
		return operationResult{err: err}

	case "UpdateMyNote":
		content := ""
		if note, ok := tc.RequestBody["note"].(map[string]interface{}); ok {
			if c, ok := note["content"].(string); ok {
				content = c
			}
		}
		_, err := account.MyNotes().Update(ctx, content)
		return operationResult{err: err}

	case "UpdateProjectClientAccess":
		projectID := getInt64Param(tc.PathParams, "projectId")
		req := &basecamp.UpdateProjectClientAccessRequest{}
		if grant, ok := getInt64SliceParam(tc.RequestBody, "grant"); ok {
			req.Grant = grant
		}
		if revoke, ok := getInt64SliceParam(tc.RequestBody, "revoke"); ok {
			req.Revoke = revoke
		}
		if rows, ok := tc.RequestBody["create"].([]interface{}); ok {
			for _, raw := range rows {
				row, _ := raw.(map[string]interface{})
				req.Create = append(req.Create, basecamp.CreateClientRequest{
					EmailAddress: getStringParam(row, "email_address"),
					Name:         getStringParam(row, "name"),
					Title:        getStringParam(row, "title"),
					CompanyName:  getStringParam(row, "company_name"),
				})
			}
		}
		result, err := account.People().UpdateProjectClientAccess(ctx, projectID, req)
		return operationResult{err: err, result: result}

	case "EnableProjectClients":
		result, err := account.People().EnableProjectClients(ctx, getInt64Param(tc.PathParams, "projectId"))
		return operationResult{err: err, result: result}

	case "DisableProjectClients":
		result, err := account.People().DisableProjectClients(ctx, getInt64Param(tc.PathParams, "projectId"))
		return operationResult{err: err, result: result}

	case "GetBookmark":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		_, err := account.Bookmarks().Get(ctx, recordingID)
		return operationResult{err: err}

	case "CreateBookmark":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		_, err := account.Bookmarks().Create(ctx, recordingID)
		return operationResult{err: err}

	case "DeleteBookmark":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		err := account.Bookmarks().Delete(ctx, recordingID)
		return operationResult{err: err}

	case "GetBubbleUp":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		_, err := account.BubbleUps().Get(ctx, recordingID)
		return operationResult{err: err}

	case "CreateBubbleUp":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		var at *string
		if v, ok := tc.RequestBody["at"].(string); ok {
			at = &v
		}
		err := account.BubbleUps().Create(ctx, recordingID, at)
		return operationResult{err: err}

	case "DeleteBubbleUp":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		err := account.BubbleUps().Delete(ctx, recordingID)
		return operationResult{err: err}

	case "SpotlightRecording":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		_, err := account.Recordings().Spotlight(ctx, recordingID)
		return operationResult{err: err}

	case "UnspotlightRecording":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		err := account.Recordings().Unspotlight(ctx, recordingID)
		return operationResult{err: err}

	case "ListFolders":
		_, err := account.Folders().List(ctx)
		return operationResult{err: err}

	case "GetFolder":
		folderID := getInt64Param(tc.PathParams, "folderId")
		_, err := account.Folders().Get(ctx, folderID)
		return operationResult{err: err}

	case "CreateFolder":
		req := basecamp.CreateFolderRequest{Name: getStringParam(tc.RequestBody, "name")}
		if ids, ok := tc.RequestBody["project_ids"].([]any); ok {
			req.ProjectIDs = make([]int64, 0, len(ids))
			for _, id := range ids {
				if n, ok := id.(float64); ok {
					req.ProjectIDs = append(req.ProjectIDs, int64(n))
				}
			}
		}
		_, err := account.Folders().Create(ctx, req)
		return operationResult{err: err}

	case "UpdateFolder":
		folderID := getInt64Param(tc.PathParams, "folderId")
		_, err := account.Folders().Update(ctx, folderID, getStringParam(tc.RequestBody, "name"))
		return operationResult{err: err}

	case "DeleteFolder":
		folderID := getInt64Param(tc.PathParams, "folderId")
		err := account.Folders().Delete(ctx, folderID)
		return operationResult{err: err}

	case "UpdateTodo":
		todoID := getInt64Param(tc.PathParams, "todoId")
		req := &basecamp.UpdateTodoRequest{
			Content:     getStringParam(tc.RequestBody, "content"),
			Description: getStringParam(tc.RequestBody, "description"),
			DueOn:       getStringParam(tc.RequestBody, "due_on"),
			StartsOn:    getStringParam(tc.RequestBody, "starts_on"),
			Notify:      getBoolParam(tc.RequestBody, "notify"),
			// Go's request carries plain strings, so a fixture's explicit ""
			// is the Clear flag.
			ClearDescription: explicitEmpty(tc.RequestBody, "description"),
			ClearDueOn:       explicitEmpty(tc.RequestBody, "due_on"),
			ClearStartsOn:    explicitEmpty(tc.RequestBody, "starts_on"),
		}
		if ids, ok := getInt64SliceParam(tc.RequestBody, "assignee_ids"); ok {
			req.AssigneeIDs = ids
		}
		if ids, ok := getInt64SliceParam(tc.RequestBody, "completion_subscriber_ids"); ok {
			req.CompletionSubscriberIDs = ids
		}
		repetition, err := todoRepetitionParam(tc.RequestBody)
		if err != nil {
			return operationResult{err: err}
		}
		req.RepetitionScheduleAttributes = repetition
		_, err = account.Todos().Update(ctx, todoID, req)
		return operationResult{err: err}

	// Threads the three #641 members through the PUBLIC create request, which is
	// where they were missing: the spec, the generated client and five other
	// SDKs all carried them while basecamp.CreateScheduleEntryRequest did not,
	// and every gate looked at the generated layer.
	case "CreateScheduleEntry":
		scheduleID := getInt64Param(tc.PathParams, "scheduleId")
		w := scheduleEntryWriteFrom(tc.RequestBody)
		req := &basecamp.CreateScheduleEntryRequest{
			Summary:     deref(w.summary),
			StartsAt:    deref(w.startsAt),
			EndsAt:      deref(w.endsAt),
			Description: deref(w.description),
			AllDay:      w.allDay,
			URL:         w.url,
			Highlighted: w.highlighted,
			Status:      w.status,
		}
		if w.participantIDs != nil {
			req.ParticipantIDs = *w.participantIDs
		}
		if w.notify != nil {
			req.Notify = *w.notify
		}
		_, err := account.Schedules().CreateEntry(ctx, scheduleID, req)
		return operationResult{err: err}

	case "ReplaceScheduleEntry":
		// The raw wire method: one verbatim PUT, no read-before-write.
		// Presence-bearing, so only the keys the fixture carries reach the wire
		// — an absent url stays absent (BC3 preserves the join link) and an
		// explicit "" is sent (BC3 clears it).
		entryID := getInt64Param(tc.PathParams, "entryId")
		w := scheduleEntryWriteFrom(tc.RequestBody)
		_, err := account.Schedules().ReplaceEntry(ctx, entryID, &basecamp.ReplaceScheduleEntryRequest{
			Summary:        w.summary,
			StartsAt:       w.startsAt,
			EndsAt:         w.endsAt,
			Description:    w.description,
			AllDay:         w.allDay,
			ParticipantIDs: w.participantIDs,
			Notify:         w.notify,
			URL:            w.url,
			Highlighted:    w.highlighted,
		})
		return operationResult{err: err}

	case "UpdateScheduleEntry":
		// Synthetic scenario key (not a wire operation): drives the SDK's
		// UpdateEntry: a GET that refuses a recurring entry, then one PUT of
		// exactly the fields this fixture named.
		entryID := getInt64Param(tc.PathParams, "entryId")
		w := scheduleEntryWriteFrom(tc.RequestBody)
		_, err := account.Schedules().UpdateEntry(ctx, entryID, &basecamp.UpdateScheduleEntryRequest{
			Summary:        w.summary,
			StartsAt:       w.startsAt,
			EndsAt:         w.endsAt,
			Description:    w.description,
			AllDay:         w.allDay,
			ParticipantIDs: w.participantIDs,
			Notify:         w.notify,
			URL:            w.url,
			Highlighted:    w.highlighted,
		})
		return operationResult{err: err}

	case "EditScheduleEntry":
		// Synthetic scenario key (not a wire operation): drives the SDK's edit
		// closure, setting each fixture requestBody key through the same-named
		// setter (data-driven mutation). Absence stays absence, so an untouched
		// field never reaches the wire. Setting — not value — is what marks a
		// field for the wire: setting exactly what the GET returned still sends it.
		entryID := getInt64Param(tc.PathParams, "entryId")
		w := scheduleEntryWriteFrom(tc.RequestBody)
		_, err := account.Schedules().EditEntry(ctx, entryID, func(f *basecamp.ScheduleEntryFields) error {
			if w.summary != nil {
				f.SetSummary(*w.summary)
			}
			if w.startsAt != nil {
				f.SetStartsAt(*w.startsAt)
			}
			if w.endsAt != nil {
				f.SetEndsAt(*w.endsAt)
			}
			if w.description != nil {
				f.SetDescription(*w.description)
			}
			if w.allDay != nil {
				f.SetAllDay(*w.allDay)
			}
			if w.participantIDs != nil {
				f.SetParticipantIDs(*w.participantIDs)
			}
			if w.url != nil {
				f.SetURL(*w.url)
			}
			if w.highlighted != nil {
				f.SetHighlighted(*w.highlighted)
			}
			if w.notify != nil {
				f.SetNotify(*w.notify)
			}
			return nil
		})
		return operationResult{err: err}

	case "CreateCard":
		req := &basecamp.CreateCardRequest{
			Title:   getStringParam(tc.RequestBody, "title"),
			Content: getStringParam(tc.RequestBody, "content"),
			DueOn:   getStringParam(tc.RequestBody, "due_on"),
			Notify:  getBoolParam(tc.RequestBody, "notify"),
		}
		if ids, ok := getInt64SliceParam(tc.RequestBody, "assignee_ids"); ok {
			req.AssigneeIDs = ids
		}
		_, err := account.Cards().Create(ctx, getInt64Param(tc.PathParams, "columnId"), req)
		return operationResult{err: err}

	case "UpdateCard":
		// One PUT of exactly the fields set.
		_, err := account.Cards().Update(ctx, getInt64Param(tc.PathParams, "cardId"), cardUpdateRequest(tc.RequestBody))
		return operationResult{err: err}

	case "UpdateCardVerbatim":
		// Raw single PUT, no read-before-write.
		_, err := account.Cards().UpdateVerbatim(ctx, getInt64Param(tc.PathParams, "cardId"), cardUpdateRequest(tc.RequestBody))
		return operationResult{err: err}

	case "EditTodo":
		// Synthetic scenario key (not a wire operation): drives the SDK's
		// edit closure, setting each fixture requestBody key through the
		// corresponding TodoFields setter (data-driven mutation).
		todoID := getInt64Param(tc.PathParams, "todoId")
		repetition, err := todoRepetitionParam(tc.RequestBody)
		if err != nil {
			return operationResult{err: err}
		}
		todo, err := account.Todos().Edit(ctx, todoID, func(f *basecamp.TodoFields) error {
			if _, ok := tc.RequestBody["content"]; ok {
				f.SetContent(getStringParam(tc.RequestBody, "content"))
			}
			if _, ok := tc.RequestBody["description"]; ok {
				f.SetDescription(getStringParam(tc.RequestBody, "description"))
			}
			if ids, ok := getInt64SliceParam(tc.RequestBody, "assignee_ids"); ok {
				f.SetAssigneeIDs(ids)
			}
			if ids, ok := getInt64SliceParam(tc.RequestBody, "completion_subscriber_ids"); ok {
				f.SetCompletionSubscriberIDs(ids)
			}
			if _, ok := tc.RequestBody["due_on"]; ok {
				f.SetDueOn(getStringParam(tc.RequestBody, "due_on"))
			}
			if _, ok := tc.RequestBody["starts_on"]; ok {
				f.SetStartsOn(getStringParam(tc.RequestBody, "starts_on"))
			}
			if _, ok := tc.RequestBody["notify"]; ok {
				f.Notify = getBoolParam(tc.RequestBody, "notify")
			}
			if repetition != nil {
				f.RepetitionScheduleAttributes = repetition
			}
			return nil
		})
		return operationResult{err: err, result: todo}

	case "EditTodoInPlace":
		// Appends each fixture id to the seeded assignee list. Go has no
		// in-place append (a getter hands back a copy, and append can't grow
		// the caller's slice), so this is the nearest equivalent: the list as
		// read plus the ids, through the setter.
		ids, _ := getInt64SliceParam(tc.RequestBody, "assignee_ids")
		_, err := account.Todos().Edit(ctx, getInt64Param(tc.PathParams, "todoId"), func(f *basecamp.TodoFields) error {
			f.SetAssigneeIDs(append(f.AssigneeIDs(), ids...))
			return nil
		})
		return operationResult{err: err}

	case "ReplaceTodo":
		todoID := getInt64Param(tc.PathParams, "todoId")
		req := &basecamp.ReplaceTodoRequest{
			Content:     getStringParam(tc.RequestBody, "content"),
			Description: getStringParam(tc.RequestBody, "description"),
			DueOn:       getStringParam(tc.RequestBody, "due_on"),
			StartsOn:    getStringParam(tc.RequestBody, "starts_on"),
			Notify:      getBoolParam(tc.RequestBody, "notify"),
		}
		if ids, ok := getInt64SliceParam(tc.RequestBody, "assignee_ids"); ok {
			req.AssigneeIDs = ids
		}
		if ids, ok := getInt64SliceParam(tc.RequestBody, "completion_subscriber_ids"); ok {
			req.CompletionSubscriberIDs = ids
		}
		repetition, err := todoRepetitionParam(tc.RequestBody)
		if err != nil {
			return operationResult{err: err}
		}
		req.RepetitionScheduleAttributes = repetition
		_, err = account.Todos().Replace(ctx, todoID, req)
		return operationResult{err: err}

	case "UpdateTodolist":
		// Synthetic scenario key (not a wire operation): drives the SDK's
		// Update, one PUT of exactly the fields this fixture set.
		// Variant-agnostic — a todolist group decodes into the same shape, so
		// the group fixture runs through this very case with no branching.
		todolistID := getInt64Param(tc.PathParams, "id")
		req := &basecamp.UpdateTodolistRequest{
			Name:             getStringParam(tc.RequestBody, "name"),
			Description:      getStringParam(tc.RequestBody, "description"),
			TrackTodolist:    getOptBoolParam(tc.RequestBody, "track_todolist"),
			ClearDescription: explicitEmpty(tc.RequestBody, "description"),
		}
		_, err := account.Todolists().Update(ctx, todolistID, req)
		return operationResult{err: err}

	case "EditTodolist":
		// Synthetic scenario key (not a wire operation): drives the SDK's
		// edit closure, setting each fixture requestBody key through the
		// corresponding TodolistFields setter (data-driven mutation). Absence
		// stays absence, so an untouched field stays off the wire.
		todolistID := getInt64Param(tc.PathParams, "id")
		_, err := account.Todolists().Edit(ctx, todolistID, func(f *basecamp.TodolistFields) error {
			if _, ok := tc.RequestBody["name"]; ok {
				f.SetName(getStringParam(tc.RequestBody, "name"))
			}
			if _, ok := tc.RequestBody["description"]; ok {
				f.SetDescription(getStringParam(tc.RequestBody, "description"))
			}
			if _, ok := tc.RequestBody["track_todolist"]; ok {
				f.TrackTodolist = getOptBoolParam(tc.RequestBody, "track_todolist")
			}
			return nil
		})
		return operationResult{err: err}

	case "GetTodolistOrGroup":
		// The polymorphic read. Since #544 there is one flat shape, so a to-do
		// list and a group both land here and both decode into the same SDK
		// type — this case serves both fixture bodies with no branching, which
		// is itself part of what the fixture pins.
		todolistID := getInt64Param(tc.PathParams, "id")
		todolist, err := account.Todolists().Get(ctx, todolistID)
		return operationResult{err: err, result: todolist}

	case "ListTodolistGroups":
		todolistID := getInt64Param(tc.PathParams, "todolistId")
		var groupOpts *basecamp.TodolistGroupListOptions
		if page, given := walkPage(tc); given || (tc.ConfigOverrides != nil && tc.ConfigOverrides.MaxItems > 0) {
			groupOpts = &basecamp.TodolistGroupListOptions{
				Limit: tc.ConfigOverrides.MaxItems,
				Page:  page,
			}
		}
		result, err := account.TodolistGroups().List(ctx, todolistID, groupOpts)
		if err != nil {
			return operationResult{err: err}
		}
		if len(result.Groups) == 0 {
			// Not a pass. responseBody assertions read the first decoded
			// element, so an empty list would silently satisfy every one of
			// them by never being compared — exactly the decode failure this
			// fixture exists to catch.
			return operationResult{err: fmt.Errorf("ListTodolistGroups decoded 0 groups; responseBody assertions read the first element, so there is nothing to assert against")}
		}
		// Dispatch convention declared by the fixture's description: the FIRST
		// decoded element is the result the responseBody assertions read.
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
			result: result.Groups[0],
		}

	case "ReplaceTodolist":
		todolistID := getInt64Param(tc.PathParams, "id")
		req := &basecamp.ReplaceTodolistRequest{
			Name:          getStringParam(tc.RequestBody, "name"),
			Description:   getStringParam(tc.RequestBody, "description"),
			TrackTodolist: getOptBoolParam(tc.RequestBody, "track_todolist"),
		}
		_, err := account.Todolists().Replace(ctx, todolistID, req)
		return operationResult{err: err}

	case "UpdateDocument":
		// Synthetic scenario key (not a wire operation): drives the SDK's
		// Update, one PUT of exactly the fields this fixture set.
		documentID := getInt64Param(tc.PathParams, "documentId")
		req := &basecamp.UpdateDocumentRequest{
			Title:        getStringParam(tc.RequestBody, "title"),
			Content:      getStringParam(tc.RequestBody, "content"),
			ClearTitle:   explicitEmpty(tc.RequestBody, "title"),
			ClearContent: explicitEmpty(tc.RequestBody, "content"),

			ContentVersion: getStringParam(tc.RequestBody, "content_version"),
		}
		_, err := account.Documents().Update(ctx, documentID, req)
		return operationResult{err: err}

	case "UpdateMessage":
		req := &basecamp.UpdateMessageRequest{
			Subject:        getStringParam(tc.RequestBody, "subject"),
			Content:        getStringParam(tc.RequestBody, "content"),
			CategoryID:     getInt64Param(tc.RequestBody, "category_id"),
			ClearCategory:  explicitEmpty(tc.RequestBody, "category_id"),
			ContentVersion: getStringParam(tc.RequestBody, "content_version"),
		}
		_, err := account.Messages().Update(ctx, getInt64Param(tc.PathParams, "messageId"), req)
		return operationResult{err: err}

	case "EditDocument":
		// Synthetic scenario key (not a wire operation): drives the SDK's
		// edit closure, setting each fixture requestBody key through the
		// corresponding DocumentFields setter (data-driven mutation). Absence
		// stays absence, so an untouched field stays off the wire.
		documentID := getInt64Param(tc.PathParams, "documentId")
		_, err := account.Documents().Edit(ctx, documentID, func(f *basecamp.DocumentFields) error {
			if _, ok := tc.RequestBody["title"]; ok {
				f.SetTitle(getStringParam(tc.RequestBody, "title"))
			}
			if _, ok := tc.RequestBody["content"]; ok {
				f.SetContent(getStringParam(tc.RequestBody, "content"))
			}
			return nil
		})
		return operationResult{err: err}

	case "UpdateCloudFile":
		// One PUT: an unset title or description stays off the wire. Go's
		// request carries plain strings, so a fixture's explicit "" is the
		// Clear flag.
		req := &basecamp.UpdateCloudFileRequest{
			URL:              getStringParam(tc.RequestBody, "url"),
			Service:          getStringParam(tc.RequestBody, "service"),
			Title:            getStringParam(tc.RequestBody, "title"),
			Description:      getStringParam(tc.RequestBody, "description"),
			ClearTitle:       explicitEmpty(tc.RequestBody, "title"),
			ClearDescription: explicitEmpty(tc.RequestBody, "description"),
		}
		_, err := account.CloudFiles().Update(ctx, getInt64Param(tc.PathParams, "cloudFileId"), req)
		return operationResult{err: err}

	case "UpdateGoogleDocument":
		req := &basecamp.UpdateGoogleDocumentRequest{
			URL:              getStringParam(tc.RequestBody, "url"),
			DocumentType:     basecamp.GoogleDocumentType(getStringParam(tc.RequestBody, "document_type")),
			Title:            getStringParam(tc.RequestBody, "title"),
			Description:      getStringParam(tc.RequestBody, "description"),
			ClearTitle:       explicitEmpty(tc.RequestBody, "title"),
			ClearDescription: explicitEmpty(tc.RequestBody, "description"),
		}
		_, err := account.GoogleDocuments().Update(ctx, getInt64Param(tc.PathParams, "googleDocumentId"), req)
		return operationResult{err: err}

	case "ReplaceDocument":
		// Presence-bearing: only keys the fixture carries become pointers, so
		// an absent field stays absent on the wire and an explicit "" is sent.
		documentID := getInt64Param(tc.PathParams, "documentId")
		req := &basecamp.ReplaceDocumentRequest{}
		if _, ok := tc.RequestBody["title"]; ok {
			title := getStringParam(tc.RequestBody, "title")
			req.Title = &title
		}
		if _, ok := tc.RequestBody["content"]; ok {
			content := getStringParam(tc.RequestBody, "content")
			req.Content = &content
		}
		req.ContentVersion = getStringParam(tc.RequestBody, "content_version")
		_, err := account.Documents().Replace(ctx, documentID, req)
		return operationResult{err: err}

	case "GetTimesheetEntry":
		entryID := getInt64Param(tc.PathParams, "entryId")
		_, err := account.Timesheet().Get(ctx, entryID)
		return operationResult{err: err}

	case "DestroyTimesheetEntry":
		entryID := getInt64Param(tc.PathParams, "entryId")
		err := account.Timesheet().Destroy(ctx, entryID)
		return operationResult{err: err}

	case "UpdateTimesheetEntry":
		entryID := getInt64Param(tc.PathParams, "entryId")
		req := &basecamp.UpdateTimesheetEntryRequest{}
		if date := getStringParam(tc.RequestBody, "date"); date != "" {
			req.Date = date
		}
		if hours := getStringParam(tc.RequestBody, "hours"); hours != "" {
			req.Hours = hours
		}
		if desc := getStringParam(tc.RequestBody, "description"); desc != "" {
			req.Description = desc
		}
		_, err := account.Timesheet().Update(ctx, entryID, req)
		return operationResult{err: err}

	case "GetProjectTimeline":
		projectID := getInt64Param(tc.PathParams, "projectId")
		var timelineOpts *basecamp.TimelineListOptions
		if tc.ConfigOverrides != nil && tc.ConfigOverrides.MaxItems > 0 {
			timelineOpts = &basecamp.TimelineListOptions{Limit: tc.ConfigOverrides.MaxItems}
		}
		result, err := account.Timeline().ProjectTimeline(ctx, projectID, timelineOpts)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	case "GetProgressReport":
		progressOpts := &basecamp.ProgressOptions{}
		if tc.ConfigOverrides != nil && tc.ConfigOverrides.MaxItems > 0 {
			progressOpts.Limit = tc.ConfigOverrides.MaxItems
		}
		for name, day := range map[string]*basecamp.Date{
			"date": &progressOpts.Date, "since": &progressOpts.Since, "until": &progressOpts.Until,
		} {
			parsed, err := basecamp.ParseDate(getStringParam(tc.QueryParams, name))
			if err != nil {
				return operationResult{err: err}
			}
			*day = parsed
		}
		result, err := account.Timeline().Progress(ctx, progressOpts)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	case "GetPersonProgress":
		personID := getInt64Param(tc.PathParams, "personId")
		var timelineOpts *basecamp.TimelineListOptions
		if tc.ConfigOverrides != nil && tc.ConfigOverrides.MaxItems > 0 {
			timelineOpts = &basecamp.TimelineListOptions{Limit: tc.ConfigOverrides.MaxItems}
		}
		result, err := account.Timeline().PersonProgress(ctx, personID, timelineOpts)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	// The window is fixed here rather than read from the case, which predates
	// the requestQueryParam assertion. Both bounds are required, so the call
	// cannot be made without them.
	//
	// The result is a flat summary of the DECODED envelope. Go resolves a
	// responseBody path as a top-level key only, so a nested assertion would not
	// be portable; and every value below is read back through the generated
	// reduced types, so a decode that dropped a member fails the case.
	case "GetUpcomingSchedule":
		result, err := account.Reports().UpcomingSchedule(ctx, upcomingWindowStart, upcomingWindowEnd)
		if err != nil {
			return operationResult{err: err}
		}
		if result == nil {
			return operationResult{err: fmt.Errorf("UpcomingSchedule returned no result")}
		}
		summary := map[string]interface{}{
			"schedule_entries_count":      len(result.ScheduleEntries),
			"recurring_occurrences_count": len(result.RecurringScheduleEntryOccurrences),
			"assignables_count":           len(result.Assignables),
		}
		if len(result.ScheduleEntries) > 0 {
			entry := result.ScheduleEntries[0]
			summary["entry_summary"] = entry.Summary
			summary["entry_recurring"] = entry.Recurring
			summary["entry_bucket_name"] = entry.Bucket.Name
			summary["entry_starts_at_form"] = flexibleTimeForm(entry.StartsAt)
		}
		if len(result.RecurringScheduleEntryOccurrences) > 0 {
			occurrence := result.RecurringScheduleEntryOccurrences[0]
			summary["occurrence_recurring"] = occurrence.Recurring
			summary["occurrence_all_day"] = occurrence.AllDay
			summary["occurrence_starts_at"] = occurrence.StartsAt.Format("2006-01-02")
			summary["occurrence_starts_at_form"] = flexibleTimeForm(occurrence.StartsAt)
		}
		if len(result.Assignables) > 0 {
			assignable := result.Assignables[0]
			summary["assignable_content"] = assignable.Content
			summary["assignable_type"] = assignable.Type
			summary["assignable_parent_title"] = assignable.Parent.Title
			summary["assignable_completion_url"] = assignable.CompletionUrl
		}
		return operationResult{result: summary}

	case "GetProjectTimesheet":
		projectID := getInt64Param(tc.PathParams, "projectId")
		_, err := account.Timesheet().ProjectReport(ctx, projectID, nil)
		return operationResult{err: err}

	case "ListWebhooks":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		_, err := account.Webhooks().List(ctx, bucketID, nil)
		return operationResult{err: err}

	case "CreateWebhook":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		payloadURL := getStringParam(tc.RequestBody, "payload_url")
		types := getStringSliceParam(tc.RequestBody, "types")
		_, err := account.Webhooks().Create(ctx, bucketID, &basecamp.CreateWebhookRequest{
			PayloadURL: payloadURL,
			Types:      types,
		})
		return operationResult{err: err}

	case "GetTool":
		toolID := getInt64Param(tc.PathParams, "toolId")
		_, err := account.Tools().Get(ctx, toolID)
		return operationResult{err: err}

	case "CreateTool":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		toolType := getStringParam(tc.RequestBody, "tool_type")
		title := getStringParam(tc.RequestBody, "title")
		var opts *basecamp.CreateToolOptions
		if title != "" {
			opts = &basecamp.CreateToolOptions{Title: title}
		}
		_, err := account.Tools().Create(ctx, bucketID, toolType, opts)
		return operationResult{err: err}

	case "EnableTool":
		toolID := getInt64Param(tc.PathParams, "toolId")
		err := account.Tools().Enable(ctx, toolID)
		return operationResult{err: err}

	case "DownloadURL":
		// Construct an absolute URL the SDK will accept. The SDK rewrites the
		// scheme+host to the configured BaseURL, so the synthetic host here
		// is never actually hit — only tc.Path matters for mock-server routing.
		rawURL := "https://storage.3.basecamp.com" + tc.Path
		result, err := account.DownloadURL(ctx, rawURL)
		if err != nil {
			return operationResult{err: err}
		}
		defer result.Body.Close()
		if _, copyErr := io.Copy(io.Discard, result.Body); copyErr != nil {
			return operationResult{err: copyErr}
		}
		return operationResult{err: nil}

	case "CreateUpload":
		vaultID := getInt64Param(tc.PathParams, "vaultId")
		req := &basecamp.CreateUploadRequest{
			AttachableSGID: getStringParam(tc.RequestBody, "attachable_sgid"),
			Description:    getStringParam(tc.RequestBody, "description"),
			BaseName:       getStringParam(tc.RequestBody, "base_name"),
		}
		if raw, ok := tc.RequestBody["subscriptions"]; ok {
			ids := toInt64Slice(raw)
			req.Subscriptions = &ids
		}
		if visible, ok := tc.RequestBody["visible_to_clients"].(bool); ok {
			req.VisibleToClients = &visible
		}
		upload, err := account.Uploads().Create(ctx, vaultID, req)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: upload}

	case "CreateUploadVersion":
		// Presence-bearing, like ReplaceScheduleEntry: a key the fixture omits
		// stays nil and never reaches the wire, so an unaddressed description
		// carries forward while Ptr("") is sent and clears.
		uploadID := getInt64Param(tc.PathParams, "uploadId")
		req := &basecamp.CreateUploadVersionRequest{
			AttachableSGID: getStringParam(tc.RequestBody, "attachable_sgid"),
			Description:    optionalStringFrom(tc.RequestBody, "description"),
			Notify:         optionalStringFrom(tc.RequestBody, "notify"),
		}
		if _, ok := tc.RequestBody["base_name"]; ok {
			req.BaseName = getStringParam(tc.RequestBody, "base_name")
		}
		if raw, ok := tc.RequestBody["subscriptions"]; ok {
			ids := toInt64Slice(raw)
			req.Subscriptions = &ids
		}
		_, err := account.Uploads().CreateVersion(ctx, uploadID, req)
		return operationResult{err: err}

	case "UpdateUpload":
		uploadID := getInt64Param(tc.PathParams, "uploadId")
		req := &basecamp.UpdateUploadRequest{
			Description: optionalStringFrom(tc.RequestBody, "description"),
		}
		if _, ok := tc.RequestBody["base_name"]; ok {
			req.BaseName = getStringParam(tc.RequestBody, "base_name")
		}
		_, err := account.Uploads().Update(ctx, uploadID, req)
		return operationResult{err: err}

	case "ListUploadVersions":
		// The endpoint returns an ARRAY and a responseBody path resolves as a
		// top-level key only, so flatten to scalars the way GetUpcomingSchedule
		// does. Built from the DECODED models, which is where the retype that
		// closes #649 is actually enforced.
		uploadID := getInt64Param(tc.PathParams, "uploadId")
		result, err := account.Uploads().ListVersions(ctx, uploadID, nil)
		if err != nil {
			return operationResult{err: err}
		}
		if result == nil {
			return operationResult{err: fmt.Errorf("ListVersions returned no result")}
		}
		currentCount := 0
		for _, v := range result.Versions {
			if v.Upload != nil && v.Upload.Current {
				currentCount++
			}
		}
		summary := map[string]interface{}{
			"versions_count": len(result.Versions),
			"current_count":  currentCount,
		}
		if len(result.Versions) > 0 {
			first := result.Versions[0]
			summary["first_action"] = first.Action
			if first.Upload != nil {
				summary["first_filename"] = first.Upload.Filename
				summary["first_content_type"] = first.Upload.ContentType
				summary["first_byte_size"] = first.Upload.ByteSize
				summary["first_current"] = first.Upload.Current
			}
			last := result.Versions[len(result.Versions)-1]
			summary["last_action"] = last.Action
			// A version whose recordable no longer resolves omits the upload
			// object entirely — the optionality UploadVersion.Upload declares.
			summary["last_has_upload"] = last.Upload != nil
		}
		return operationResult{err: nil, result: summary}

	case "UploadsDownload":
		uploadID := getInt64Param(tc.PathParams, "uploadId")
		result, err := account.Uploads().Download(ctx, uploadID)
		if err != nil {
			return operationResult{err: err}
		}
		defer result.Body.Close()
		if _, copyErr := io.Copy(io.Discard, result.Body); copyErr != nil {
			return operationResult{err: copyErr}
		}
		return operationResult{err: nil}

	case "AttachmentsUpload":
		data := getStringParam(tc.RequestBody, "data")
		uploaded, err := account.Attachments().Upload(ctx, basecamp.BytesBody("", []byte(data)), &basecamp.UploadOptions{
			Filename:    getStringParam(tc.RequestBody, "filename"),
			ContentType: getStringParam(tc.RequestBody, "contentType"),
		})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: uploaded}

	case "UploadDirectUpload":
		err := account.Attachments().UploadDirectUpload(ctx,
			getStringParam(tc.PathParams, "attachableSgid"),
			getStringParam(tc.RequestBody, "contentType"),
			[]byte(getStringParam(tc.RequestBody, "data")))
		return operationResult{err: err}

	case "CreateDirectUpload":
		blob, _ := tc.RequestBody["blob"].(map[string]interface{})
		created, err := account.Attachments().CreateDirectUpload(ctx, &basecamp.DirectUploadBlob{
			Filename:    getStringParam(blob, "filename"),
			ByteSize:    getInt64Param(blob, "byte_size"),
			ContentType: getStringParam(blob, "content_type"),
		})
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: created}

	case "RecordingsSummarize":
		ref := basecamp.RecordingRef{
			BucketID:      getInt64Param(tc.PathParams, "bucketId"),
			RecordingID:   getInt64Param(tc.PathParams, "recordingId"),
			EventType:     getStringParam(tc.PathParams, "eventType"),
			RecordingType: getStringParam(tc.PathParams, "recordingType"),
		}
		summary, err := account.Recordings().Summarize(ctx, ref)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: summary}

	case "RecordingsMoveAndWait":
		filing, err := account.Recordings().MoveAndWait(ctx, getInt64Param(tc.PathParams, "recordingId"), &basecamp.MoveRecordingRequest{
			FilingDestinationID: getInt64Param(tc.RequestBody, "filing_destination_id"),
		}, nil)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: filing}

	case "RecordingsCopyAndWait":
		filing, err := account.Recordings().CopyAndWait(ctx, getInt64Param(tc.PathParams, "recordingId"), &basecamp.CopyRecordingRequest{
			FilingDestinationID: getInt64Param(tc.RequestBody, "filing_destination_id"),
		}, nil)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: filing}

	case "CommentsCreateWithMentions":
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		content, _ := tc.RequestBody["content"].(string)
		var mentions []int64
		if raw, ok := tc.RequestBody["mentions"].([]interface{}); ok {
			for _, v := range raw {
				switch n := v.(type) {
				case json.Number:
					id, _ := n.Int64()
					mentions = append(mentions, id)
				case float64:
					mentions = append(mentions, int64(n))
				}
			}
		}
		comment, err := account.Comments().CreateWithMentions(ctx, recordingID, content, mentions)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: comment}

	case "GetEverythingMessages":
		_, err := account.Everything().Messages(ctx, 0)
		return operationResult{err: err}

	case "GetEverythingComments":
		_, err := account.Everything().Comments(ctx, 0)
		return operationResult{err: err}

	case "GetEverythingCheckins":
		_, err := account.Everything().Checkins(ctx, 0)
		return operationResult{err: err}

	case "GetEverythingForwards":
		_, err := account.Everything().Forwards(ctx, 0)
		return operationResult{err: err}

	case "GetEverythingFiles":
		_, err := account.Everything().Files(ctx, 0, nil)
		return operationResult{err: err}

	case "GetEverythingOverdueTodos":
		_, err := account.Everything().OverdueTodos(ctx, nil)
		return operationResult{err: err}

	case "GetEverythingOverdueCards":
		_, err := account.Everything().OverdueCards(ctx, nil)
		return operationResult{err: err}

	case "GetEverythingOpenTodos":
		_, err := account.Everything().OpenTodos(ctx, 0, nil)
		return operationResult{err: err}

	case "GetEverythingCompletedTodos":
		_, err := account.Everything().CompletedTodos(ctx, 0, nil)
		return operationResult{err: err}

	case "GetEverythingUnassignedTodos":
		_, err := account.Everything().UnassignedTodos(ctx, 0, nil)
		return operationResult{err: err}

	case "GetEverythingNoDueDateTodos":
		_, err := account.Everything().NoDueDateTodos(ctx, 0, nil)
		return operationResult{err: err}

	case "GetEverythingOpenCards":
		_, err := account.Everything().OpenCards(ctx, 0, nil)
		return operationResult{err: err}

	case "GetEverythingCompletedCards":
		_, err := account.Everything().CompletedCards(ctx, 0, nil)
		return operationResult{err: err}

	case "GetEverythingUnassignedCards":
		_, err := account.Everything().UnassignedCards(ctx, 0, nil)
		return operationResult{err: err}

	case "GetEverythingNoDueDateCards":
		_, err := account.Everything().NoDueDateCards(ctx, 0, nil)
		return operationResult{err: err}

	case "GetEverythingNotNowCards":
		_, err := account.Everything().NotNowCards(ctx, 0, nil)
		return operationResult{err: err}

	case "ListForwards":
		inboxID := getInt64Param(tc.PathParams, "inboxId")
		result, err := account.Forwards().List(ctx, inboxID, nil)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	// #588: nine flat spellings bc3 only draws bucket-scoped. Each of these
	// pins the bucketId segment on the wire — the thing that was missing when
	// they 404'd.
	case "ListChatbots":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		campfireID := getInt64Param(tc.PathParams, "campfireId")
		result, err := account.Campfires().ListChatbots(ctx, bucketID, campfireID, nil)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	case "GetChatbot":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		campfireID := getInt64Param(tc.PathParams, "campfireId")
		chatbotID := getInt64Param(tc.PathParams, "chatbotId")
		_, err := account.Campfires().GetChatbot(ctx, bucketID, campfireID, chatbotID)
		return operationResult{err: err}

	case "CreateChatbot":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		campfireID := getInt64Param(tc.PathParams, "campfireId")
		req := &basecamp.CreateChatbotRequest{
			ServiceName: getStringParam(tc.RequestBody, "service_name"),
			CommandURL:  getStringParam(tc.RequestBody, "command_url"),
		}
		_, err := account.Campfires().CreateChatbot(ctx, bucketID, campfireID, req)
		return operationResult{err: err}

	case "UpdateChatbot":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		campfireID := getInt64Param(tc.PathParams, "campfireId")
		chatbotID := getInt64Param(tc.PathParams, "chatbotId")
		req := &basecamp.UpdateChatbotRequest{
			ServiceName: getStringParam(tc.RequestBody, "service_name"),
			CommandURL:  getStringParam(tc.RequestBody, "command_url"),
		}
		_, err := account.Campfires().UpdateChatbot(ctx, bucketID, campfireID, chatbotID, req)
		return operationResult{err: err}

	case "DeleteChatbot":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		campfireID := getInt64Param(tc.PathParams, "campfireId")
		chatbotID := getInt64Param(tc.PathParams, "chatbotId")
		err := account.Campfires().DeleteChatbot(ctx, bucketID, campfireID, chatbotID)
		return operationResult{err: err}

	case "ListClientApprovals":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		result, err := account.ClientApprovals().List(ctx, bucketID, nil)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	case "ListClientCorrespondences":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		result, err := account.ClientCorrespondences().List(ctx, bucketID, nil)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	case "ListClientReplies":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		result, err := account.ClientReplies().List(ctx, bucketID, recordingID, nil)
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{
			meta: map[string]interface{}{
				"totalCount": result.Meta.TotalCount,
				"truncated":  result.Meta.Truncated,
			},
		}

	case "GetClientReply":
		bucketID := getInt64Param(tc.PathParams, "bucketId")
		recordingID := getInt64Param(tc.PathParams, "recordingId")
		replyID := getInt64Param(tc.PathParams, "replyId")
		_, err := account.ClientReplies().Get(ctx, bucketID, recordingID, replyID)
		return operationResult{err: err}

	case "RepositionTodolistGroup":
		groupID := getInt64Param(tc.PathParams, "groupId")
		position := getInt64Param(tc.RequestBody, "position")
		var err error
		if _, ok := tc.RequestBody["parent_id"]; ok {
			err = account.TodolistGroups().RepositionWithOptions(ctx, groupID, int(position), &basecamp.RepositionTodolistGroupOptions{
				ParentID: getOptParam(tc.RequestBody, "parent_id", getInt64Param),
			})
		} else {
			err = account.TodolistGroups().Reposition(ctx, groupID, int(position))
		}
		return operationResult{err: err}

	case "CreateTodolistGroup":
		_, err := account.TodolistGroups().Create(ctx, getInt64Param(tc.PathParams, "todolistId"), &basecamp.CreateTodolistGroupRequest{
			Name:  getStringParam(tc.RequestBody, "name"),
			Color: getStringParam(tc.RequestBody, "color"),
		})
		return operationResult{err: err}

	case "UpdateTodolistGroup":
		_, err := account.TodolistGroups().Update(
			ctx,
			getInt64Param(tc.PathParams, "bucketId"),
			getInt64Param(tc.PathParams, "todolistId"),
			getInt64Param(tc.PathParams, "groupId"),
			&basecamp.UpdateTodolistGroupRequest{
				Color: basecamp.Ptr(getStringParam(tc.RequestBody, "color")),
				Name:  getOptParam(tc.RequestBody, "name", getStringParam),
			},
		)
		return operationResult{err: err}

	case "CreateTodolist":
		_, err := account.Todolists().Create(ctx, getInt64Param(tc.PathParams, "todosetId"), &basecamp.CreateTodolistRequest{
			Name:          getStringParam(tc.RequestBody, "name"),
			Description:   getStringParam(tc.RequestBody, "description"),
			TrackTodolist: getOptBoolParam(tc.RequestBody, "track_todolist"),
		})
		return operationResult{err: err}

	case "RepositionTodolist":
		todolistID := getInt64Param(tc.PathParams, "todolistId")
		position := int(getInt64Param(tc.RequestBody, "position"))
		var err error
		if len(tc.RequestBody) > 1 {
			err = account.Todolists().RepositionWithOptions(ctx, todolistID, position, &basecamp.RepositionTodolistOptions{
				ShowCompleted: getOptBoolParam(tc.RequestBody, "show_completed"),
				ParentID:      getOptParam(tc.RequestBody, "parent_id", getInt64Param),
			})
		} else {
			err = account.Todolists().Reposition(ctx, todolistID, position)
		}
		return operationResult{err: err}

	case "UncompleteTodo":
		err := account.Todos().Uncomplete(ctx, getInt64Param(tc.PathParams, "todoId"))
		return operationResult{err: err}

	case "RepositionTodo":
		var parentID *int64
		if _, ok := tc.RequestBody["parent_id"]; ok {
			parentID = basecamp.Ptr(getInt64Param(tc.RequestBody, "parent_id"))
		}
		err := account.Todos().Reposition(ctx, getInt64Param(tc.PathParams, "todoId"), int(getInt64Param(tc.RequestBody, "position")), parentID)
		return operationResult{err: err}

	case "TrashRecording":
		err := account.Recordings().Trash(ctx, getInt64Param(tc.PathParams, "recordingId"))
		return operationResult{err: err}

	case "ArchiveRecording":
		err := account.Recordings().Archive(ctx, getInt64Param(tc.PathParams, "recordingId"))
		return operationResult{err: err}

	case "MarkAsRead":
		err := account.MyNotifications().MarkAsRead(ctx, getStringSliceParam(tc.RequestBody, "readables"))
		return operationResult{err: err}

	case "UngroupTodolistGroup":
		todolistID := getInt64Param(tc.PathParams, "todolistId")
		groupID := getInt64Param(tc.PathParams, "groupId")
		var opts *basecamp.UngroupOptions
		if _, ok := tc.QueryParams["parent_id"]; ok {
			opts = &basecamp.UngroupOptions{ParentID: getInt64Param(tc.QueryParams, "parent_id")}
		}
		err := account.TodolistGroups().Ungroup(ctx, todolistID, groupID, opts)
		return operationResult{err: err}

	case "AssignCard":
		_, err := account.Cards().Assign(ctx, getInt64Param(tc.PathParams, "cardId"), getStringParam(tc.RequestBody, "assignee_id"))
		return operationResult{err: err}

	case "GetMyNotificationSettings":
		_, err := account.MyNotifications().Settings(ctx)
		return operationResult{err: err}

	case "UpdateMyNotificationSettings":
		_, err := account.MyNotifications().UpdateSettings(ctx, getBoolParam(tc.RequestBody, "sort_pings_first"))
		return operationResult{err: err}

	case "EnableMyNotifications":
		_, err := account.MyNotifications().Enable(ctx)
		return operationResult{err: err}

	case "DisableMyNotifications":
		_, err := account.MyNotifications().Disable(ctx)
		return operationResult{err: err}

	case "SnoozeMyNotifications":
		_, err := account.MyNotifications().Snooze(ctx, int32(getInt64Param(tc.RequestBody, "duration")))
		return operationResult{err: err}

	case "GetNavigationPings":
		_, err := account.Internal().NavigationPings(ctx, nil)
		return operationResult{err: err}

	case "GetNavigationAssignments":
		_, err := account.Internal().NavigationAssignments(ctx)
		return operationResult{err: err}

	case "CreateDevice":
		_, err := account.Internal().CreateDevice(ctx, &basecamp.CreateDeviceRequest{
			Name:     getStringParam(tc.RequestBody, "name"),
			Token:    getStringParam(tc.RequestBody, "token"),
			Platform: basecamp.DevicePlatform(getStringParam(tc.RequestBody, "platform")),
			UUID:     getStringParam(tc.RequestBody, "uuid"),
		})
		return operationResult{err: err}

	case "GetDevice":
		_, err := account.Internal().GetDevice(ctx, getInt64Param(tc.PathParams, "deviceId"))
		return operationResult{err: err}

	case "UpdateDevice":
		token := getStringParam(tc.RequestBody, "token")
		err := account.Internal().UpdateDevice(ctx, getInt64Param(tc.PathParams, "deviceId"), &basecamp.UpdateDeviceRequest{Token: &token})
		return operationResult{err: err}

	case "DeleteDevice":
		err := account.Internal().DeleteDevice(ctx, getInt64Param(tc.PathParams, "deviceId"))
		return operationResult{err: err}

	case "CreateReply":
		err := account.Internal().CreateReply(ctx, getInt64Param(tc.PathParams, "recordingId"), getStringParam(tc.RequestBody, "content"))
		return operationResult{err: err}

	case "ListProjectsDirectory":
		_, err := account.Projects().Directory(ctx, nil)
		return operationResult{err: err}

	case "GetHome":
		_, err := account.Projects().Home(ctx)
		return operationResult{err: err}

	case "GetMatchingPingGroups":
		groups, err := account.Pings().MatchingGroups(ctx, []int64{1049715915, 1049715916})
		return operationResult{err: err, result: groups}

	case "ListProjectAutocompletables":
		projectID := getInt64Param(tc.PathParams, "projectId")
		_, err := account.People().ProjectAutocompletables(ctx, projectID, &basecamp.ProjectAutocompletablesOptions{
			PeopleScope: "team_users", IncludeGroups: true, ExcludeAgents: true, Mentionable: true,
		})
		return operationResult{err: err}

	case "ListPingAutocompletables":
		_, err := account.Pings().Autocompletables(ctx, nil)
		return operationResult{err: err}

	// The merged-schedule composites (SPEC §18 "Merged Upcoming Schedule").
	// Unlike GetUpcomingSchedule these read the window from the case's
	// queryParams, since the bad-window case needs to send a malformed start.
	// The result is a flat summary read back through the SDK's own model:
	// order is each merged entry as <id>/<comments_count>.
	case "ReportsUpcomingMerged", "ReportsMyUpcomingScheduleMerged":
		start := getStringParam(tc.QueryParams, "window_starts_on")
		end := getStringParam(tc.QueryParams, "window_ends_on")
		// time_zone is the composite's argument, which the composite itself
		// sends on its read: absent, "" is UTC and nothing is sent.
		opts := &basecamp.UpcomingMergedOptions{TimeZone: getStringParam(tc.QueryParams, "time_zone")}
		var merged *basecamp.MergedUpcomingSchedule
		var err error
		if tc.Operation == "ReportsUpcomingMerged" {
			merged, err = account.Reports().UpcomingScheduleMerged(ctx, start, end, opts)
		} else {
			merged, err = account.Reports().MyUpcomingScheduleMerged(ctx, start, end, opts)
		}
		if err != nil {
			return operationResult{err: err}
		}
		order := make([]string, len(merged.ScheduleEntries))
		for i, entry := range merged.ScheduleEntries {
			order[i] = fmt.Sprintf("%d/%d", entry.Id, entry.CommentsCount)
		}
		assignableIDs := make([]string, len(merged.Assignables))
		for i, assignable := range merged.Assignables {
			assignableIDs[i] = strconv.FormatInt(assignable.Id, 10)
		}
		return operationResult{result: map[string]interface{}{
			"schedule_entries_count": len(merged.ScheduleEntries),
			"order":                  strings.Join(order, ","),
			"assignables_count":      len(merged.Assignables),
			"assignable_ids":         strings.Join(assignableIDs, ","),
		}}

	// Same fixed window as GetUpcomingSchedule, for the same reason.
	case "GetMyUpcomingSchedule":
		_, err := account.Reports().MyUpcomingSchedule(ctx, upcomingWindowStart, upcomingWindowEnd)
		return operationResult{err: err}

	// Link siblings (SPEC §24): each case's link becomes the typed link value
	// its operation's kind takes.
	case "GetBookmarkByLink":
		bookmarked, err := account.Bookmarks().GetByLink(ctx, basecamp.BookmarkLink(tc.Link))
		if err != nil {
			return operationResult{err: err}
		}
		return operationResult{result: map[string]any{"bookmarked": bookmarked}}

	case "BookmarkReadableByLink":
		return operationResult{err: account.Bookmarks().BookmarkReadableByLink(ctx, basecamp.BookmarkLink(tc.Link))}

	case "DeleteBookmarkByLink":
		return operationResult{err: account.Bookmarks().DeleteByLink(ctx, basecamp.BookmarkLink(tc.Link))}

	case "CreateBubbleUpByLink":
		var at *string
		if v, ok := tc.RequestBody["at"].(string); ok {
			at = &v
		}
		return operationResult{err: account.BubbleUps().CreateByLink(ctx, basecamp.BubbleUpLink(tc.Link), at)}

	case "MarkReadableReadByLink":
		return operationResult{err: account.MyNotifications().MarkReadableReadByLink(ctx, basecamp.UnreadLink(tc.Link))}

	case "UnsubscribeByLink":
		return operationResult{err: account.Subscriptions().UnsubscribeByLink(ctx, basecamp.SubscriptionLink(tc.Link))}

	case "CompleteTodoByLink":
		return operationResult{err: account.Todos().CompleteByLink(ctx, basecamp.TodoCompletionLink(tc.Link))}

	default:
		return operationResult{
			err: fmt.Errorf("unknown operation: %s", tc.Operation),
		}
	}
}

// checkAssertion verifies a single assertion. Returns nil if it passes,
// or a *TestResult with the failure message.
func checkAssertion(
	tc TestCase,
	assertion Assertion,
	opResult operationResult,
	requestCount int,
	requestTimes []time.Time,
	requestPaths []string,
	requestQueries []url.Values,
	requestMethods []string,
	requestBodies []map[string]interface{},
	requestRawBodies [][]byte,
	requestHeaders []http.Header,
	foreignCount int,
) *TestResult {
	sdkErr := opResult.err

	switch assertion.Type {
	case "requestBodyRaw":
		if msg := requestBodyRawFailure(assertion, requestRawBodies); msg != "" {
			return fail(tc, msg)
		}

	case "requestHeaderValue":
		if msg := requestHeaderValueFailure(assertion, requestHeaders); msg != "" {
			return fail(tc, msg)
		}

	case "requestHeaderSame":
		if msg := requestHeaderSameFailure(assertion, requestHeaders); msg != "" {
			return fail(tc, msg)
		}

	case "requestCount":
		// The Go SDK auto-paginates list operations, so a fixture that counts
		// first-page requests only is inapplicable — but ONLY its count is.
		// The rest of the case still runs. See requestCountApplies (#573).
		if !requestCountApplies(tc.Tags) {
			return nil
		}
		if msg := checkRequestCount(requestCount, expectedInt(assertion.Expected)); msg != "" {
			return fail(tc, msg)
		}

	case "delayBetweenRequests":
		if msg := checkDelayGaps(requestTimes, time.Duration(assertion.Min)*time.Millisecond, assertion.Index); msg != "" {
			return fail(tc, msg)
		}

	case "noError":
		if sdkErr != nil {
			return fail(tc, fmt.Sprintf("Expected no error, got: %v", sdkErr))
		}

	// The inverse of noError, and deliberately code-agnostic. See
	// errorRaisedFailure (error_raised.go) for the contract and for why the
	// branch lives there rather than inline: no committed fixture can reach
	// its failing side, so it is unit-tested instead.
	case "errorRaised":
		if msg := errorRaisedFailure(sdkErr != nil); msg != "" {
			return fail(tc, msg)
		}

	case "errorType":
		if sdkErr == nil {
			return fail(tc, fmt.Sprintf("Expected error type %v, but got no error", assertion.Expected))
		}
		expected := expectedString(assertion.Expected)
		// Classify the error. A mapped *basecamp.Error carries a canonical
		// .Code; on the network path the generated client returns the raw
		// transport error (e.g. *url.Error) rather than a *basecamp.Error, so
		// recognize that as "network". Anything else is unknown — fail rather
		// than silently accept, so this assertion actually pins the class.
		var actualType string
		var sdkError *basecamp.Error
		if kind, ok := semanticErrorType(sdkErr); ok {
			// A composite's own sentinel (SPEC §18, Appendix F): an identity a
			// consumer matches with errors.Is, never an HTTP status.
			actualType = kind
		} else if errors.As(sdkErr, &sdkError) {
			actualType = sdkError.Code
		} else if isNetworkError(sdkErr) {
			actualType = basecamp.CodeNetwork
		} else {
			return fail(tc, fmt.Sprintf("Expected error type %q, but got unrecognized error: %v", expected, sdkErr))
		}
		if actualType != expected {
			return fail(tc, fmt.Sprintf("Expected error type %q, got %q (%v)", expected, actualType, sdkErr))
		}

	case "statusCode":
		expected := expectedInt(assertion.Expected)
		if sdkErr != nil {
			var sdkError *basecamp.Error
			if errors.As(sdkErr, &sdkError) {
				if sdkError.HTTPStatus != expected {
					return fail(tc, fmt.Sprintf("Expected status code %d, got %d", expected, sdkError.HTTPStatus))
				}
			} else {
				return fail(tc, fmt.Sprintf("Expected status code %d, but error is not *basecamp.Error: %v", expected, sdkErr))
			}
		} else if expected >= 400 {
			return fail(tc, fmt.Sprintf("Expected error with status %d, but operation succeeded", expected))
		}

	case "responseStatus":
		expected := expectedInt(assertion.Expected)
		if sdkErr != nil {
			var sdkError *basecamp.Error
			if errors.As(sdkErr, &sdkError) {
				if sdkError.HTTPStatus != expected {
					return fail(tc, fmt.Sprintf("Expected response status %d, got %d", expected, sdkError.HTTPStatus))
				}
			} else {
				return fail(tc, fmt.Sprintf("Expected response status %d, but error is not *basecamp.Error: %v", expected, sdkErr))
			}
		} else if expected >= 400 {
			return fail(tc, fmt.Sprintf("Expected error with status %d, but operation succeeded", expected))
		}

	case "responseBody":
		fieldPath := assertion.Path
		if opResult.result == nil {
			return fail(tc, fmt.Sprintf("Expected responseBody.%s, but no result returned", fieldPath))
		}
		// Marshal the result to JSON, then decode with UseNumber to preserve integer precision.
		data, err := json.Marshal(opResult.result)
		if err != nil {
			return fail(tc, fmt.Sprintf("Failed to marshal result for responseBody assertion: %v", err))
		}
		var resultMap map[string]interface{}
		dec := json.NewDecoder(bytes.NewReader(data))
		dec.UseNumber()
		if err := dec.Decode(&resultMap); err != nil {
			return fail(tc, fmt.Sprintf("Failed to unmarshal result for responseBody assertion: %v", err))
		}
		actual, ok := digPath(resultMap, fieldPath)
		if !ok {
			return fail(tc, fmt.Sprintf("Expected responseBody.%s, but field not present", fieldPath))
		}
		// Compare: both expected and actual are json.Number (preserving precision).
		if result := compareValues(tc, fmt.Sprintf("responseBody.%s", fieldPath), assertion.Expected, actual); result != nil {
			return result
		}

	case "requestPath":
		expected := expectedString(assertion.Expected)
		idx := assertionIndex(assertion)
		i, ok := resolveIndex(idx, len(requestPaths))
		if !ok {
			return fail(tc, fmt.Sprintf("Expected request path %q on request index %d, but only %d requests were recorded", expected, idx, len(requestPaths)))
		}
		if requestPaths[i] != expected {
			return fail(tc, fmt.Sprintf("Expected request path %q on request index %d, got %q", expected, idx, requestPaths[i]))
		}

	case "requestQueryAbsent":
		if msg := checkRequestQueryAbsent(requestQueries, assertion.Path, assertionIndex(assertion)); msg != "" {
			return fail(tc, msg)
		}

	case "foreignRequestCount":
		if msg := checkForeignRequestCount(foreignCount, assertion.Expected, assertion.Max); msg != "" {
			return fail(tc, msg)
		}

	case "requestQueryParam":
		idx := assertionIndex(assertion)
		i, ok := resolveIndex(idx, len(requestQueries))
		if !ok {
			return fail(tc, fmt.Sprintf("Expected query parameter %q on request index %d, but only %d requests were recorded", assertion.Path, idx, len(requestQueries)))
		}
		if msg := checkQueryParam(requestQueries[i], assertion.Path, assertion.Expected); msg != "" {
			return fail(tc, fmt.Sprintf("%s on request index %d", msg, idx))
		}

	case "requestMethod":
		expected := expectedString(assertion.Expected)
		idx := assertionIndex(assertion)
		i, ok := resolveIndex(idx, len(requestMethods))
		if !ok {
			return fail(tc, fmt.Sprintf("Expected request method %q on request index %d, but only %d requests were recorded", expected, idx, len(requestMethods)))
		}
		if requestMethods[i] != expected {
			return fail(tc, fmt.Sprintf("Expected request method %q on request index %d, got %q", expected, idx, requestMethods[i]))
		}

	case "requestBody":
		// Path names one key; empty, Expected is the WHOLE body, compared
		// exactly, so a key the SDK added fails rather than slipping past.
		fieldPath := assertion.Path
		idx := assertionIndex(assertion)
		what := "request body"
		if fieldPath != "" {
			what = fmt.Sprintf("request body field %q", fieldPath)
		}
		i, ok := resolveIndex(idx, len(requestBodies))
		if !ok {
			return fail(tc, fmt.Sprintf("Expected %s on request index %d, but only %d requests were recorded", what, idx, len(requestBodies)))
		}
		if requestBodies[i] == nil {
			return fail(tc, fmt.Sprintf("Expected %s on request index %d, but request had no JSON body", what, idx))
		}
		if fieldPath == "" {
			if !jsonEqual(assertion.Expected, requestBodies[i]) {
				return fail(tc, fmt.Sprintf("Expected request body on request index %d to equal %s exactly, got %s", idx, jsonString(assertion.Expected), jsonString(requestBodies[i])))
			}
			break
		}
		actual, present := digPath(requestBodies[i], fieldPath)
		if !present {
			return fail(tc, fmt.Sprintf("Expected request body field %q on request index %d, but it was absent", fieldPath, idx))
		}
		if !jsonEqual(assertion.Expected, actual) {
			return fail(tc, fmt.Sprintf("Expected request body %s = %s on request index %d, got %s", fieldPath, jsonString(assertion.Expected), idx, jsonString(actual)))
		}

	case "requestBodyAbsent":
		fieldPath := assertion.Path
		idx := assertionIndex(assertion)
		i, ok := resolveIndex(idx, len(requestBodies))
		if !ok {
			return fail(tc, fmt.Sprintf("Expected request body field %q absent on request index %d, but only %d requests were recorded", fieldPath, idx, len(requestBodies)))
		}
		if requestBodies[i] != nil {
			if actual, present := digPath(requestBodies[i], fieldPath); present {
				return fail(tc, fmt.Sprintf("Expected request body field %q absent on request index %d, got %s", fieldPath, idx, jsonString(actual)))
			}
		}

	case "errorCode":
		expected := expectedString(assertion.Expected)
		if sdkErr == nil {
			return fail(tc, fmt.Sprintf("Expected error code %q, but got no error", expected))
		}
		// A composite verdict (SPEC §18, Appendix F) is a sentinel error with
		// no code slot, so it is not a *basecamp.Error and the branch below
		// cannot see it. The canonical code it is CLASSIFIED under comes from
		// the SDK itself — not from a table in this runner — so a fixture
		// pinning the code is pinning what a consumer of the SDK would read,
		// which is the whole point of pinning it. Unlike errorType, this asks
		// for the coarse §6 answer: a fixture can still not satisfy it with a
		// semantic identity, because RecordingSummaryCode only ever returns
		// members of that closed taxonomy.
		if code, ok := basecamp.RecordingSummaryCode(sdkErr); ok {
			if code != expected {
				return fail(tc, fmt.Sprintf("Expected error code %q, got %q (%v)", expected, code, sdkErr))
			}
			break
		}
		// A FreshnessRequire read not confirmed fresh is its own type, not a
		// status-mapped *basecamp.Error (SPEC §13 "Read-Your-Writes Tokens").
		var notConfirmed *basecamp.NotConfirmedError
		if errors.As(sdkErr, &notConfirmed) {
			if expected != "not_confirmed" {
				return fail(tc, fmt.Sprintf("Expected error code %q, got %q (%v)", expected, "not_confirmed", sdkErr))
			}
			break
		}
		var sdkError *basecamp.Error
		if !errors.As(sdkErr, &sdkError) {
			return fail(tc, fmt.Sprintf("Expected error code %q, but error is not a *basecamp.Error: %v", expected, sdkErr))
		}
		if sdkError.Code != expected {
			return fail(tc, fmt.Sprintf("Expected error code %q, got %q", expected, sdkError.Code))
		}

	case "errorMessage":
		expected := expectedString(assertion.Expected)
		if sdkErr == nil {
			return fail(tc, fmt.Sprintf("Expected error message containing %q, but got no error", expected))
		}
		if !strings.Contains(sdkErr.Error(), expected) {
			return fail(tc, fmt.Sprintf("Expected error message containing %q, got %q", expected, sdkErr.Error()))
		}

	case "errorField":
		fieldPath := assertion.Path
		if sdkErr == nil {
			return fail(tc, fmt.Sprintf("Expected error field %s, but got no error", fieldPath))
		}
		var sdkError *basecamp.Error
		if !errors.As(sdkErr, &sdkError) {
			return fail(tc, fmt.Sprintf("Expected error field %s, but error is not a *basecamp.Error: %v", fieldPath, sdkErr))
		}
		var actual interface{}
		if fieldPath == "confirmationPeople.0.id" {
			var confirmationError *basecamp.PeopleConfirmationRequiredError
			if !errors.As(sdkErr, &confirmationError) || len(confirmationError.People) == 0 {
				return fail(tc, "Expected error.confirmationPeople.0.id, but confirmation people were absent")
			}
			actual = confirmationError.People[0].ID
		} else if fieldPath == "contentVersion" {
			var conflict *basecamp.ContentVersionConflictError
			if !errors.As(sdkErr, &conflict) {
				return fail(tc, fmt.Sprintf("Expected error.contentVersion, but the error is not a content version conflict: %v", sdkErr))
			}
			actual = conflict.ContentVersion
		} else {
			switch fieldPath {
			case "httpStatus":
				actual = sdkError.HTTPStatus
			case "retryable":
				actual = sdkError.Retryable
			case "code":
				actual = sdkError.Code
			case "message":
				actual = sdkError.Message
			case "hint":
				actual = sdkError.Hint
			case "requestId":
				actual = sdkError.RequestID
			case "retryAfter":
				actual = sdkError.RetryAfter
			case "idempotencyKey":
				actual = sdkError.IdempotencyKey
			default:
				return fail(tc, fmt.Sprintf("Unknown error field: %s", fieldPath))
			}
		}
		if result := compareValues(tc, fmt.Sprintf("error.%s", fieldPath), assertion.Expected, actual); result != nil {
			return result
		}

	case "headerInjected":
		headerName := assertion.Path
		expected := expectedString(assertion.Expected)
		idx := assertionIndex(assertion)
		headers, ok := requestHeadersAt(requestHeaders, idx)
		if !ok {
			return fail(tc, fmt.Sprintf("Expected header %s=%q on request index %d, but only %d requests were recorded", headerName, expected, idx, len(requestHeaders)))
		}
		actual := headers.Get(headerName)
		if actual != expected {
			return fail(tc, fmt.Sprintf("Expected header %s=%q on request index %d, got %q", headerName, expected, idx, actual))
		}

	case "headerPresent":
		headerName := assertion.Path
		idx := assertionIndex(assertion)
		headers, ok := requestHeadersAt(requestHeaders, idx)
		if !ok {
			return fail(tc, fmt.Sprintf("Expected header %s on request index %d, but only %d requests were recorded", headerName, idx, len(requestHeaders)))
		}
		if headers.Get(headerName) == "" {
			return fail(tc, fmt.Sprintf("Expected header %s on request index %d, but it was empty or missing", headerName, idx))
		}

	case "headerAbsent":
		headerName := assertion.Path
		idx := assertionIndex(assertion)
		headers, ok := requestHeadersAt(requestHeaders, idx)
		if !ok {
			return fail(tc, fmt.Sprintf("Expected header %s absent on request index %d, but only %d requests were recorded", headerName, idx, len(requestHeaders)))
		}
		// Use Values (not Get): Get returns "" for both "not present" and
		// "present with empty value"; for an absence assertion, a present-
		// but-empty header must fail.
		if values := headers.Values(headerName); len(values) > 0 {
			return fail(tc, fmt.Sprintf("Expected header %s absent on request index %d, got %q", headerName, idx, values))
		}

	case "headerValue":
		// Verify mock response config contains the expected header.
		// Note: this checks the test fixture, not SDK-observed output.
		// Use responseMeta for SDK-parsed values.
		headerName := assertion.Path
		expected := expectedString(assertion.Expected)
		if len(tc.MockResponses) == 0 {
			return fail(tc, fmt.Sprintf("Expected response header %s=%q, but no mock responses defined", headerName, expected))
		}
		actual := tc.MockResponses[0].Headers[headerName]
		if actual != expected {
			return fail(tc, fmt.Sprintf("Expected response header %s=%q, got %q", headerName, expected, actual))
		}

	case "responseMeta":
		// Verify SDK-parsed metadata (e.g., totalCount from X-Total-Count header).
		fieldPath := assertion.Path
		if opResult.meta == nil {
			return fail(tc, fmt.Sprintf("Expected response meta %s, but no metadata returned", fieldPath))
		}
		actual, ok := opResult.meta[fieldPath]
		if !ok {
			return fail(tc, fmt.Sprintf("Expected response meta %s, but field not present in metadata", fieldPath))
		}
		if result := compareValues(tc, fmt.Sprintf("meta.%s", fieldPath), assertion.Expected, actual); result != nil {
			return result
		}

	case "requestScheme":
		expected := expectedString(assertion.Expected)
		if expected == "https" && sdkErr == nil {
			return fail(tc, "Expected HTTPS enforcement error, but request succeeded over HTTP")
		}

	case "urlOrigin":
		if msg := checkURLOrigin(tc.Tags, expectedString(assertion.Expected), requestCount, sdkErr != nil); msg != "" {
			return fail(tc, msg)
		}

	default:
		return fail(tc, fmt.Sprintf("Unknown assertion type: %s", assertion.Type))
	}

	return nil
}

// compareValues compares an expected JSON value against an actual Go value.
// Handles json.Number (from UseNumber), float64, bool, and string.
// semanticErrorType names the RecordingsSummarize sentinels and the filing
// outcomes of RecordingsMoveAndWait and RecordingsCopyAndWait for the errorType
// assertion, so a fixture can pin that "unresolved" is neither an API read
// failure nor incomplete discovery — an identity the message text cannot
// carry. The names are the fixture's vocabulary; a port maps its own error
// kinds onto them.
func semanticErrorType(err error) (string, bool) {
	switch {
	case errors.Is(err, basecamp.ErrRecordingUnresolved):
		return "recording_unresolved", true
	case errors.Is(err, basecamp.ErrCampfireDiscoveryIncomplete):
		return "campfire_discovery_incomplete", true
	case errors.Is(err, basecamp.ErrNoRecordingType):
		return "no_recording_type", true
	case errors.Is(err, basecamp.ErrUnknownRecordingType):
		return "unknown_recording_type", true
	case errors.Is(err, basecamp.ErrBucketMismatch):
		return "bucket_mismatch", true
	}
	switch err.(type) {
	case *basecamp.FilingRefusedError:
		return "filing_refused", true
	case *basecamp.FilingMayHaveStartedError:
		return "filing_may_have_started", true
	case *basecamp.FilingFailedError:
		return "filing_failed", true
	case *basecamp.FilingUnsettledError:
		return "filing_unsettled", true
	}
	return "", false
}

func compareValues(tc TestCase, label string, expected, actual interface{}) *TestResult {
	switch exp := expected.(type) {
	case nil:
		// "expected": null asserts absence: the SDK value must be a bare nil.
		if actual != nil {
			return fail(tc, fmt.Sprintf("Expected %s = null, got %v", label, actual))
		}
	case json.Number:
		// Compare as int64 first (preserves large integer precision), then float64.
		if expInt, err := exp.Int64(); err == nil {
			switch act := actual.(type) {
			case json.Number:
				if actInt, err := act.Int64(); err == nil {
					if actInt != expInt {
						return fail(tc, fmt.Sprintf("Expected %s = %d, got %d", label, expInt, actInt))
					}
					return nil
				}
			case int:
				if int64(act) != expInt {
					return fail(tc, fmt.Sprintf("Expected %s = %d, got %d", label, expInt, act))
				}
				return nil
			case int64:
				if act != expInt {
					return fail(tc, fmt.Sprintf("Expected %s = %d, got %d", label, expInt, act))
				}
				return nil
			}
		}
		if expFloat, err := exp.Float64(); err == nil {
			switch act := actual.(type) {
			case json.Number:
				if actFloat, err := act.Float64(); err == nil {
					if actFloat != expFloat {
						return fail(tc, fmt.Sprintf("Expected %s = %v, got %v", label, expFloat, actFloat))
					}
					return nil
				}
			case float64:
				if act != expFloat {
					return fail(tc, fmt.Sprintf("Expected %s = %v, got %v", label, expFloat, act))
				}
				return nil
			}
		}
		if fmt.Sprintf("%v", actual) != exp.String() {
			return fail(tc, fmt.Sprintf("Expected %s = %s, got %v", label, exp.String(), actual))
		}
	case float64:
		expInt := int(exp)
		switch act := actual.(type) {
		case int:
			if act != expInt {
				return fail(tc, fmt.Sprintf("Expected %s = %d, got %d", label, expInt, act))
			}
		default:
			if fmt.Sprintf("%v", actual) != fmt.Sprintf("%v", expInt) {
				return fail(tc, fmt.Sprintf("Expected %s = %v, got %v", label, expInt, actual))
			}
		}
	case bool:
		if actual != exp {
			return fail(tc, fmt.Sprintf("Expected %s = %v, got %v", label, exp, actual))
		}
	case string:
		// Two RFC 3339 timestamps compare as instants, so a fixture can pin
		// a time without making any one language's rendering the contract:
		// "2024-01-20T15:30:00.000-06:00" and "2024-01-20T21:30:00Z" agree.
		if expT, err := time.Parse(time.RFC3339Nano, exp); err == nil {
			if actS, ok := actual.(string); ok {
				if actT, err := time.Parse(time.RFC3339Nano, actS); err == nil {
					if !actT.Equal(expT) {
						return fail(tc, fmt.Sprintf("Expected %s = %s (as an instant), got %s", label, exp, actS))
					}
					return nil
				}
			}
		}
		if fmt.Sprintf("%v", actual) != exp {
			return fail(tc, fmt.Sprintf("Expected %s = %q, got %q", label, exp, actual))
		}
	case []interface{}:
		// An array expectation compares element by element; a length mismatch
		// fails rather than passing vacuously.
		act, ok := actual.([]interface{})
		if !ok {
			return fail(tc, fmt.Sprintf("Expected %s to be an array of %d, got %v", label, len(exp), actual))
		}
		if len(act) != len(exp) {
			return fail(tc, fmt.Sprintf("Expected %s to have %d elements, got %d (%v)", label, len(exp), len(act), act))
		}
		for i := range exp {
			if result := compareValues(tc, fmt.Sprintf("%s[%d]", label, i), exp[i], act[i]); result != nil {
				return result
			}
		}
	default:
		return fail(tc, fmt.Sprintf("Unsupported expected value for %s: %T", label, expected))
	}
	return nil
}

func fail(tc TestCase, msg string) *TestResult {
	return &TestResult{Name: tc.Name, Passed: false, Message: msg}
}

// expectedInt extracts an int from an expected value (json.Number or float64).
func expectedInt(v interface{}) int {
	switch n := v.(type) {
	case json.Number:
		i, _ := n.Int64()
		return int(i)
	case float64:
		return int(n)
	}
	return 0
}

// expectedString extracts a string from an expected value.
func expectedString(v interface{}) string {
	switch s := v.(type) {
	case string:
		return s
	case json.Number:
		return s.String()
	}
	return fmt.Sprintf("%v", v)
}

// isNetworkError reports whether err is a genuine transport-level failure
// (connection reset / DNS / timeout). The generated Go client surfaces such
// failures as the raw error from http.Client.Do — a *url.Error, or something
// satisfying net.Error — rather than mapping them to a *basecamp.Error.
func isNetworkError(err error) bool {
	var urlErr *url.Error
	if errors.As(err, &urlErr) {
		return true
	}
	var netErr net.Error
	return errors.As(err, &netErr)
}

// digPath walks a dot-notation path through nested maps, reporting presence.
// digPath resolves a dotted path through nested objects and, by numeric
// segment, arrays — "creator.id", "assignees.0.id" — the way the Ruby and
// Python runners' dig_path do, so a fixture can pin a nested identity rather
// than only a top-level scalar. A bare key still reads top-level.
func digPath(obj map[string]interface{}, path string) (interface{}, bool) {
	var current interface{} = obj
	for _, key := range strings.Split(path, ".") {
		switch node := current.(type) {
		case map[string]interface{}:
			next, ok := node[key]
			if !ok {
				return nil, false
			}
			current = next
		case []interface{}:
			idx, err := strconv.Atoi(key)
			if err != nil || idx < 0 || idx >= len(node) {
				return nil, false
			}
			current = node[idx]
		default:
			return nil, false
		}
	}
	return current, true
}

// todoRepetitionParam decodes the fixture's repetition_schedule_attributes
// into the SDK's typed value through its wire tags. Absent stays nil, so the
// member is never sent unless the fixture names it.
func todoRepetitionParam(body map[string]interface{}) (*basecamp.TodoRepetitionScheduleAttributes, error) {
	raw, ok := body["repetition_schedule_attributes"]
	if !ok {
		return nil, nil
	}
	// The typed value can't tell a blank frequency from a missing one, so the
	// fixture must spell it: a stop is an explicit "".
	attrsMap, _ := raw.(map[string]interface{})
	schedule, _ := attrsMap["schedule"].(map[string]interface{})
	if _, isString := schedule["frequency"].(string); !isString {
		return nil, fmt.Errorf("repetition_schedule_attributes: schedule.frequency must be a string")
	}
	b, err := json.Marshal(raw)
	if err != nil {
		return nil, fmt.Errorf("repetition_schedule_attributes: %w", err)
	}
	var attrs basecamp.TodoRepetitionScheduleAttributes
	if err := json.Unmarshal(b, &attrs); err != nil {
		return nil, fmt.Errorf("repetition_schedule_attributes: %w", err)
	}
	return &attrs, nil
}

// jsonEqual compares two values by canonical JSON encoding, which handles
// arrays, objects, json.Number vs float64, and strings uniformly.
func jsonEqual(a, b interface{}) bool {
	return jsonString(a) == jsonString(b)
}

func jsonString(v interface{}) string {
	b, err := json.Marshal(v)
	if err != nil {
		return fmt.Sprintf("%v", v)
	}
	return string(b)
}

// getExactInt64Param extracts a required integer without rounding JSON numbers.
func getExactInt64Param(params map[string]interface{}, key string) (int64, error) {
	val, ok := params[key]
	if !ok {
		return 0, fmt.Errorf("%s is required", key)
	}
	switch n := val.(type) {
	case json.Number:
		i, err := n.Int64()
		if err != nil {
			return 0, fmt.Errorf("%s must be an integer", key)
		}
		return i, nil
	case float64:
		if math.IsNaN(n) || math.IsInf(n, 0) || math.Trunc(n) != n || n < -float64(uint64(1)<<63) || n >= float64(uint64(1)<<63) {
			return 0, fmt.Errorf("%s must be an integer", key)
		}
		return int64(n), nil
	default:
		return 0, fmt.Errorf("%s must be an integer", key)
	}
}

// getInt64Param extracts an int64 parameter from a map (JSON numbers are json.Number or float64)
// flexibleTimeForm names which form a schedule entry bound was read in, the
// summary key every runner reports for it.
func flexibleTimeForm(ft interface{ DateOnly() bool }) string {
	if ft.DateOnly() {
		return "date"
	}
	return "date-time"
}

// getOptParam reads a member the SDK takes as a pointer: nil when the fixture
// leaves it out, and whatever get reads, zero included, when it doesn't.
func getOptParam[T any](params map[string]interface{}, key string, get func(map[string]interface{}, string) T) *T {
	if _, ok := params[key]; !ok {
		return nil
	}
	return basecamp.Ptr(get(params, key))
}

func getInt64Param(params map[string]interface{}, key string) int64 {
	if val, ok := params[key]; ok {
		switch n := val.(type) {
		case json.Number:
			i, _ := n.Int64()
			return i
		case float64:
			return int64(n)
		}
	}
	return 0
}

// getStringParam extracts a string parameter from a map
// explicitEmpty reports whether the fixture carries key as an explicit "".
func explicitEmpty(params map[string]interface{}, key string) bool {
	v, ok := params[key].(string)
	return ok && v == ""
}

func getStringParam(params map[string]interface{}, key string) string {
	if val, ok := params[key]; ok {
		if s, ok := val.(string); ok {
			return s
		}
	}
	return ""
}

// getBoolParam extracts a bool parameter from a map.
func getBoolParam(params map[string]interface{}, key string) bool {
	if val, ok := params[key]; ok {
		if b, ok := val.(bool); ok {
			return b
		}
	}
	return false
}

// getOptBoolParam keeps "absent" distinct from "present and false", which is the
// distinction a plain bool cannot carry.
func getOptBoolParam(params map[string]interface{}, key string) *bool {
	if _, ok := params[key]; !ok {
		return nil
	}
	b := getBoolParam(params, key)
	return &b
}

// getInt64SliceParam extracts an []int64 parameter, reporting whether the key
// was present: a present-but-empty array returns (non-nil empty slice, true)
// so explicit-empty (a clear) is distinguishable from absent (untouched).
// cardUpdateRequest builds an UpdateCardRequest from a fixture body using
// PRESENCE, not non-emptiness. UpdateCardRequest's scalars are pointers exactly
// so "explicitly set to empty" differs from "not set"; testing v != "" would
// collapse the two and let an explicit-clear fixture pass as an omission.
func cardUpdateRequest(body map[string]interface{}) *basecamp.UpdateCardRequest {
	req := &basecamp.UpdateCardRequest{}
	if v, ok := body["title"]; ok {
		s, _ := v.(string)
		req.Title = &s
	}
	if v, ok := body["content"]; ok {
		s, _ := v.(string)
		req.Content = &s
	}
	if v, ok := body["due_on"]; ok {
		s, _ := v.(string)
		req.DueOn = &s
	}
	if ids, ok := getInt64SliceParam(body, "assignee_ids"); ok {
		req.AssigneeIDs = ids
	}
	req.Notify = getBoolParam(body, "notify")
	return req
}

// scheduleEntryWrite is the schedule-entry write vocabulary lifted out of a
// fixture body, one presence-bearing member per writable field:
// {summary, starts_at, ends_at, description, all_day, participant_ids, notify,
// url, highlighted}. Both request shapes and the edit closure share it, so all
// three scenario keys read the fixture the same way.
type scheduleEntryWrite struct {
	summary        *string
	startsAt       *string
	endsAt         *string
	description    *string
	url            *string
	status         *string
	allDay         *bool
	notify         *bool
	highlighted    *bool
	participantIDs *[]int64
}

// scheduleEntryWriteFrom reads the fixture by PRESENCE, not non-emptiness.
// Every member of ReplaceScheduleEntryRequest and UpdateScheduleEntryRequest is
// a pointer exactly so "explicitly set to empty" differs from "not set", and
// three of them are ADDRESSED by their zero value: participant_ids [] removes
// everyone, url "" drops the join link, highlighted false stops highlighting.
// Testing v != "" would collapse the two and let an explicit-clear fixture pass
// as an omission — which is the whole distinction BC3's preserve-on-omission
// carve-out makes.
// optionalStringFrom returns a pointer only when the fixture carries the key,
// so an unaddressed member stays nil and off the wire while an explicit "" is
// sent verbatim. The whole point of the *string members it feeds.
func optionalStringFrom(body map[string]interface{}, key string) *string {
	if _, ok := body[key]; !ok {
		return nil
	}
	s := getStringParam(body, key)
	return &s
}

func toInt64Slice(raw interface{}) []int64 {
	items, ok := raw.([]interface{})
	if !ok {
		return []int64{}
	}
	out := make([]int64, 0, len(items))
	for _, item := range items {
		// Fixtures decode with UseNumber, so ids arrive as json.Number; a
		// float64-only switch dropped every one of them and sent [].
		switch n := item.(type) {
		case json.Number:
			if i, err := n.Int64(); err == nil {
				out = append(out, i)
			}
		case float64:
			out = append(out, int64(n))
		}
	}
	return out
}

func scheduleEntryWriteFrom(body map[string]interface{}) scheduleEntryWrite {
	str := func(key string) *string {
		if _, ok := body[key]; !ok {
			return nil
		}
		s := getStringParam(body, key)
		return &s
	}
	flag := func(key string) *bool {
		if _, ok := body[key]; !ok {
			return nil
		}
		b := getBoolParam(body, key)
		return &b
	}

	w := scheduleEntryWrite{
		summary:     str("summary"),
		startsAt:    str("starts_at"),
		endsAt:      str("ends_at"),
		description: str("description"),
		url:         str("url"),
		status:      str("status"),
		allDay:      flag("all_day"),
		notify:      flag("notify"),
		highlighted: flag("highlighted"),
	}
	if ids, ok := getInt64SliceParam(body, "participant_ids"); ok {
		w.participantIDs = &ids
	}
	return w
}

func getInt64SliceParam(params map[string]interface{}, key string) ([]int64, bool) {
	val, ok := params[key]
	if !ok {
		return nil, false
	}
	arr, ok := val.([]interface{})
	if !ok {
		return nil, false
	}
	result := make([]int64, 0, len(arr))
	for _, item := range arr {
		switch n := item.(type) {
		case json.Number:
			i, _ := n.Int64()
			result = append(result, i)
		case float64:
			result = append(result, int64(n))
		}
	}
	return result, true
}

// getStringSliceParam extracts a []string parameter from a map (JSON arrays of strings)
func getStringSliceParam(params map[string]interface{}, key string) []string {
	if val, ok := params[key]; ok {
		if arr, ok := val.([]interface{}); ok {
			result := make([]string, 0, len(arr))
			for _, item := range arr {
				if s, ok := item.(string); ok {
					result = append(result, s)
				}
			}
			return result
		}
	}
	return nil
}

// deref returns the pointed-to value, or the zero value for nil. The create
// request takes plain strings where replace takes pointers, so the shared
// presence-bearing extraction has to be flattened for it.
func deref[T any](p *T) T {
	if p == nil {
		var zero T
		return zero
	}
	return *p
}
