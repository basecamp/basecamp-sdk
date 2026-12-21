package basecamp

import (
	"context"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// SPEC §13 "Read-Your-Writes Tokens" and Appendix A.
const (
	// freshAfterTTL is how long a captured token stays live in the jar.
	freshAfterTTL = 15 * time.Second
	// freshAfterMaxTokens is the jar's capacity, and the most a read carries.
	freshAfterMaxTokens = 4
	// freshAfterMaxTokenLength is the longest token captured or absorbed.
	freshAfterMaxTokenLength = 512
	// freshAfterMaxHeaderBytes is the longest request Fresh-After sent; the
	// oldest tokens are left off until it fits.
	freshAfterMaxHeaderBytes = 2048
)

// FreshnessMode is how a call uses read-your-writes tokens (SPEC §13
// "Read-Your-Writes Tokens"), set per call through RequestOptions.Freshness.
// Any value not declared below is FreshnessAutomatic.
type FreshnessMode int

const (
	// FreshnessAutomatic, the zero value, attaches the client's live tokens
	// to every GET and HEAD; the server's Freshness answer changes nothing
	// about the call.
	FreshnessAutomatic FreshnessMode = iota
	// FreshnessRequire attaches the tokens, and fails a GET or HEAD whose
	// response maps to success unless the server answered Freshness: fresh,
	// with a *NotConfirmedError. The SDK never resends it. A walk fails on
	// the first page that is not fresh, and a cache-only read always fails:
	// a store cannot confirm anything. Ignored on any other method.
	FreshnessRequire
	// FreshnessOmit attaches no tokens; responses are still captured. For a
	// background poller that doesn't need its reads confirmed.
	FreshnessOmit
)

func (m FreshnessMode) normalize() FreshnessMode {
	switch m {
	case FreshnessAutomatic, FreshnessRequire, FreshnessOmit:
		return m
	}
	return FreshnessAutomatic
}

// NotConfirmedError is a FreshnessRequire read the server did not confirm
// fresh (SPEC §13 "Read-Your-Writes Tokens"). It is not one of the
// status-mapped errors and is never retryable: keep the write's pending state,
// and read again with FreshnessRequire while a token is live, or fall back to
// a plain read once none is. Match it with errors.As.
type NotConfirmedError struct {
	// Freshness is what the server said: "stale" or "unknown"
	// (no answer, any other value, or a read answered from a store).
	Freshness string
	// HTTPStatus is the status of the response that was not confirmed.
	HTTPStatus int
}

func (e *NotConfirmedError) Error() string {
	return "basecamp: read not confirmed fresh (freshness " + e.Freshness + ")"
}

// ExitCode is ExitAPI (7), api_error's: a CLI reports a read it could not
// confirm as it reports any other answer it could not use (SPEC §13).
func (e *NotConfirmedError) ExitCode() int { return ExitAPI }

// FreshAfterJar holds the read-your-writes tokens a client's writes earned
// (SPEC §13 "Read-Your-Writes Tokens"): at most four, each live for 15
// seconds after it arrived. The client sends its live tokens on every read
// it makes to the API origin, so a replica that has not applied those writes
// yet waits or hands the read to one that has. A client's account clients
// share its jar. It lives in memory only and is safe for concurrent use.
//
// Client.FreshAfter returns it, for traffic the SDK does not send: an app's
// own networking, a WebView handed a token, a CLI that carries one across
// processes.
type FreshAfterJar struct {
	mu      sync.Mutex
	entries []freshAfterEntry // in the order received
	// now reads the clock; time.Now's reading is monotonic. Tests inject one.
	now func() time.Time
}

type freshAfterEntry struct {
	token      string
	receivedAt time.Time
}

func newFreshAfterJar() *FreshAfterJar {
	return &FreshAfterJar{now: time.Now}
}

func (j *FreshAfterJar) clock() time.Time {
	if j.now != nil {
		return j.now()
	}
	return time.Now()
}

// Tokens returns the live tokens, oldest first.
func (j *FreshAfterJar) Tokens() []string {
	if j == nil {
		return nil
	}
	j.mu.Lock()
	defer j.mu.Unlock()
	j.expireLocked()
	tokens := make([]string, 0, len(j.entries))
	for _, e := range j.entries {
		tokens = append(tokens, e.token)
	}
	return tokens
}

// Absorb adds a token received elsewhere, as if it arrived now. A value outside the token
// grammar (1 to 512 characters of A-Z, a-z, 0-9, '.', '_' and '-') is refused
// with a usage *Error.
func (j *FreshAfterJar) Absorb(token string) error {
	if !validFreshAfterToken(token) {
		return ErrUsage("fresh-after token must be 1 to 512 characters of A-Z, a-z, 0-9, '.', '_' and '-'")
	}
	if j == nil {
		return nil
	}
	j.mu.Lock()
	defer j.mu.Unlock()
	j.addLocked(token)
	return nil
}

// Clear drops every token.
func (j *FreshAfterJar) Clear() {
	if j == nil {
		return
	}
	j.mu.Lock()
	defer j.mu.Unlock()
	j.entries = nil
}

// capture adds token T from a response on the API origin (SPEC §13
// "Capture"). A newer token never replaces an older one: a token names only
// the writes its minting primary had made, so after a failover it need not
// cover a write an older token names.
func (j *FreshAfterJar) capture(token string) {
	if j == nil {
		return
	}
	j.mu.Lock()
	defer j.mu.Unlock()
	j.addLocked(token)
}

// addLocked drops any entry holding token, adds token as the newest, and
// keeps the newest four.
func (j *FreshAfterJar) addLocked(token string) {
	kept := j.entries[:0]
	for _, e := range j.entries {
		if e.token != token {
			kept = append(kept, e)
		}
	}
	kept = append(kept, freshAfterEntry{token: token, receivedAt: j.clock()})
	if over := len(kept) - freshAfterMaxTokens; over > 0 {
		kept = kept[over:]
	}
	j.entries = kept
}

// expireLocked drops every entry 15 seconds or more after it arrived.
func (j *FreshAfterJar) expireLocked() {
	now := j.clock()
	kept := j.entries[:0]
	for _, e := range j.entries {
		if now.Sub(e.receivedAt) < freshAfterTTL {
			kept = append(kept, e)
		}
	}
	j.entries = kept
}

// header is the request Fresh-After for the live tokens, oldest first, the
// oldest left off until it fits FRESH_AFTER_MAX_HEADER_BYTES; empty with no
// live token.
func (j *FreshAfterJar) header() string {
	tokens := j.Tokens()
	for len(tokens) > 0 {
		v := strings.Join(tokens, ", ")
		if len(v) <= freshAfterMaxHeaderBytes {
			return v
		}
		tokens = tokens[1:]
	}
	return ""
}

// validFreshAfterToken reports whether s is one token: 1 to 512 characters
// of [A-Za-z0-9._-].
func validFreshAfterToken(s string) bool {
	if s == "" || len(s) > freshAfterMaxTokenLength {
		return false
	}
	for i := 0; i < len(s); i++ {
		c := s[i]
		switch {
		case c >= 'a' && c <= 'z', c >= 'A' && c <= 'Z', c >= '0' && c <= '9', c == '.', c == '_', c == '-':
		default:
			return false
		}
	}
	return true
}

// FreshAfter returns the client's read-your-writes jar (SPEC §13
// "Read-Your-Writes Tokens"), shared by every AccountClient it hands out.
func (c *Client) FreshAfter() *FreshAfterJar {
	return c.jar
}

// FreshAfter returns the parent client's read-your-writes jar: an account
// client shares it.
func (ac *AccountClient) FreshAfter() *FreshAfterJar {
	return ac.parent.FreshAfter()
}

// freshnessModeOf is the call's freshness mode. Download hop 1 takes no
// request options (SPEC §13), so it runs automatic.
func freshnessModeOf(ctx context.Context) FreshnessMode {
	if isDownloadRequest(ctx) {
		return FreshnessAutomatic
	}
	opts, _ := ctx.Value(requestOptionsKey{}).(RequestOptions)
	return opts.Freshness.normalize()
}

// isReadMethod reports whether method carries tokens: GET and HEAD.
func isReadMethod(method string) bool {
	return method == http.MethodGet || method == http.MethodHead
}

// isCacheOnlyRequest reports whether req is a cache-only read: a GET or HEAD
// under the cache-only policy, or carrying an only-if-cached directive, in its
// own headers or in callerHdr, the caller's headers not yet set on it. Only a
// read can be cache-only (SPEC §13 "Request Executor"): a write carrying a
// caller's only-if-cached still reaches the origin, so its answer is captured
// and tells key support. Attach, capture, support and FreshnessRequire's
// judgment all read this one predicate.
func isCacheOnlyRequest(req *http.Request, callerHdr http.Header) bool {
	return isReadMethod(req.Method) &&
		(cachePolicyOf(req) == CachePolicyCacheOnly || generated.HasOnlyIfCached(req.Header) || generated.HasOnlyIfCached(callerHdr))
}

// attachFreshAfter sets Fresh-After to the client's live tokens on a read to
// the API origin, and Cache-Control: no-cache unless the SDK has already set
// a Cache-Control of its own, so any cache beneath revalidates (SPEC §13
// "Attach"). It runs after the SDK's own headers and before the caller's, so
// a caller's Fresh-After or Cache-Control replaces these. Nothing is set on
// a write, a cache-only read, a call in FreshnessOmit, a request off the API
// origin, or with no live token. callerHdr is the caller's headers, not yet on
// req: an only-if-cached among them makes the read cache-only too (SPEC §13
// "Request Executor"), so a token-bearing read never also asks for the store
// alone. Download hop 1 takes no request options and passes nil.
func (c *Client) attachFreshAfter(req *http.Request, callerHdr http.Header) {
	if c.jar == nil || !isReadMethod(req.Method) || isCacheOnlyRequest(req, callerHdr) ||
		freshnessModeOf(req.Context()) == FreshnessOmit || !isSameOrigin(req.URL.String(), c.cfg.BaseURL) {
		return
	}
	v := c.jar.header()
	if v == "" {
		return
	}
	req.Header.Set("Fresh-After", v)
	if req.Header.Get("Cache-Control") == "" {
		req.Header.Set("Cache-Control", "no-cache")
	}
}

// observeResponse reads what a response tells the client before anything
// decodes or maps it, whatever its method and status (SPEC §13): a
// Fresh-After token and whether the origin honours Idempotency-Key. The idempotency
// probe's answer tells it support alone. A cache-only read observes nothing: its answer came from
// a store. Nor does an answer from off the API origin. A write is never
// cache-only, whatever its Cache-Control says.
func (c *Client) observeResponse(req *http.Request, resp *http.Response) {
	if req == nil || resp == nil || isCacheOnlyRequest(req, nil) {
		return
	}
	answered := req.URL
	if resp.Request != nil && resp.Request.URL != nil {
		answered = resp.Request.URL
	}
	if answered == nil || !isSameOrigin(answered.String(), c.cfg.BaseURL) {
		// Marked so FreshnessRequire's check, which runs where the client
		// is out of reach, counts the answer as unknown.
		answeredBy := resp.Request
		if answeredBy == nil {
			answeredBy = req
		}
		resp.Request = answeredBy.WithContext(context.WithValue(answeredBy.Context(), offOriginAnswerKey{}, true))
		return
	}
	c.idempotency.observe(resp)
	if c.jar == nil || isProbe(req.Context()) {
		return
	}
	if values := resp.Header.Values("Fresh-After"); len(values) == 1 && validFreshAfterToken(values[0]) {
		c.jar.capture(values[0])
	}
}

// freshnessOf is a response's Freshness: "fresh" or "stale", compared
// case-sensitively, or "unknown" for anything else or none.
func freshnessOf(h http.Header) string {
	if values := h.Values("Freshness"); len(values) == 1 {
		switch values[0] {
		case "fresh", "stale":
			return values[0]
		}
	}
	return "unknown"
}

// offOriginAnswerKey marks the request of a response answered off the API
// origin (observeResponse): its Freshness is never judged.
type offOriginAnswerKey struct{}

// requireFresh is FreshnessRequire's check of a read whose response maps to
// success (a 2xx, or a 304 the store resolved), answering req with status and
// headers: nil when the call does not require freshness, when req is not a
// GET or HEAD, or when the server answered Freshness: fresh. A cache-only
// read never passes.
func requireFresh(req *http.Request, status int, h http.Header) error {
	if req == nil || !isReadMethod(req.Method) || freshnessModeOf(req.Context()) != FreshnessRequire {
		return nil
	}
	freshness := freshnessOf(h)
	if offOrigin, _ := req.Context().Value(offOriginAnswerKey{}).(bool); offOrigin || isCacheOnlyRequest(req, nil) {
		// A cache-only answer came from a store, and one from another origin
		// (a read redirected elsewhere) is not the API's to judge (SPEC §13).
		freshness = "unknown"
	}
	if freshness == "fresh" {
		return nil
	}
	return &NotConfirmedError{Freshness: freshness, HTTPStatus: status}
}

// freshDoer captures what each response the generated client's own stack
// receives tells the client (observeResponse), and keeps net/http from
// replaying a keyed write the SDK may not resend (guardTransportReplay).
type freshDoer struct {
	client *Client
	next   generated.HttpRequestDoer
}

func (d freshDoer) Do(req *http.Request) (*http.Response, error) {
	resp, err := d.next.Do(guardTransportReplay(req))
	if err != nil {
		return resp, keyedTransportError(req, err)
	}
	d.client.observeResponse(req, resp)
	return resp, nil
}

// answeringRequest is the request resp answers (the last hop, marked when it
// was off the API origin), or req when resp does not say.
func answeringRequest(req *http.Request, resp *http.Response) *http.Request {
	if resp != nil && resp.Request != nil {
		return resp.Request
	}
	return req
}
