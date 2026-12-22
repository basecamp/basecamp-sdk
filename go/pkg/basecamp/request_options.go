package basecamp

import (
	"context"
	"net/http"
	"slices"
	"strings"
)

// RequestOptions are the SDK-understood per-call request options (SPEC §13
// "Per-Call Request Options"). Go carries them on the call's context, which is
// already Go's per-call carrier, so no operation grows a parameter:
//
//	ctx = basecamp.WithRequestOptions(ctx, basecamp.RequestOptions{
//		Header: http.Header{"X-Request-Tag": {"sync-42"}},
//	})
//	projects, err := account.Projects().List(ctx, nil)
//
// Opaque per-call values need nothing from the SDK at all: attach them with
// context.WithValue under a key your package owns, and read them in a custom
// http.RoundTripper (WithTransport) from req.Context(). Every request an
// operation sends — each retry attempt, the replay after a token refresh, and
// each page a list walks — is built from the call's context, so the values and
// these options reach the transport on all of them.
//
// Go has no configure hook: the RoundTripper you pass to WithTransport already
// sees, and may change, every request.
type RequestOptions struct {
	// Header holds extra request headers, sent on every request the call makes
	// to the API origin. A header the SDK owns (Authorization, User-Agent,
	// Accept, Content-Type), a name that is not an HTTP token, or a value
	// containing a control character other than horizontal tab (the bytes
	// net/http refuses to send) fails the call with a usage error before
	// anything is sent, and so do two names that differ only by case. A
	// redirect off the API origin carries none of these headers. Any header
	// here turns the client's ETag cache off for that request (no lookup, no
	// validator, nothing stored): a caller If-None-Match, and its 304, are the
	// caller's.
	Header http.Header
	// CachePolicy is the SDK-owned cache policy for the call's GETs (SPEC §13
	// "Cache Policy and Reactive Reads"); the zero value is Default, and so is
	// any value not declared below. It is not a caller header: the directive
	// it sets is the SDK's, and a Cache-Control in Header still wins.
	CachePolicy CachePolicy
	// Freshness is how the call's GETs use the client's read-your-writes
	// tokens (SPEC §13 "Read-Your-Writes Tokens"); the zero value is
	// FreshnessAutomatic, and so is any value not declared.
	Freshness FreshnessMode
}

// CachePolicy is how a read uses what is stored, one request wide, with the
// meaning of the matching HTTP request directive (RFC 9111 §5.2.1).
type CachePolicy int

const (
	// CachePolicyDefault revalidates: the ETag store sends its validator and
	// answers a 304 from what it holds. No directive is sent.
	CachePolicyDefault CachePolicy = iota
	// CachePolicyCacheOnly answers from the ETag store without sending
	// anything, and is a cache_miss error when it holds nothing (or steps
	// aside for a caller header). Without a store, or under an executor, the
	// request carries Cache-Control: only-if-cached.
	CachePolicyCacheOnly
	// CachePolicyNetworkOnly goes to the origin before using anything
	// stored: Cache-Control: no-cache, with the store's validator, so a 304
	// confirms what is stored; the answer is stored.
	CachePolicyNetworkOnly
)

// cachePolicyOf is the policy req is sent under: the call's on a GET, and
// Default on any other method (SPEC §13: the policy has no effect off a GET).
func cachePolicyOf(req *http.Request) CachePolicy {
	if req.Method != http.MethodGet {
		return CachePolicyDefault
	}
	opts, _ := req.Context().Value(requestOptionsKey{}).(RequestOptions)
	return opts.CachePolicy.normalize()
}

// setCachePolicyHeader sets the directive req's policy means. It runs before
// the caller's headers, so a caller's own Cache-Control wins.
func setCachePolicyHeader(req *http.Request) {
	switch cachePolicyOf(req) {
	case CachePolicyCacheOnly:
		req.Header.Set("Cache-Control", "only-if-cached")
	case CachePolicyNetworkOnly:
		req.Header.Set("Cache-Control", "no-cache")
	case CachePolicyDefault:
	}
}

// normalize is p, or Default for a value not declared above.
func (p CachePolicy) normalize() CachePolicy {
	switch p {
	case CachePolicyDefault, CachePolicyCacheOnly, CachePolicyNetworkOnly:
		return p
	}
	return CachePolicyDefault
}

type requestOptionsKey struct{}

// WithRequestOptions returns a copy of ctx carrying opts for the calls made
// with it. It replaces any options an outer context carried. The header is
// copied, so later changes to opts.Header do not reach calls already made.
func WithRequestOptions(ctx context.Context, opts RequestOptions) context.Context {
	return context.WithValue(ctx, requestOptionsKey{}, RequestOptions{Header: opts.Header.Clone(), CachePolicy: opts.CachePolicy, Freshness: opts.Freshness})
}

// sharesClientCaches reports whether a call made with ctx may share the
// client's caches: the Campfire index recording summaries discover through
// (SPEC Appendix F). It may not under an app executor, which authenticates each
// request itself and may pick the identity from state the SDK never sees (a
// context value, a global, a session); nor under a non-default cache policy or a caller
// Cache-Control, either of which changes what a cache beneath may answer.
// Other headers share the cache. Nor may it unless the SDK built the whole
// transport stack itself: a caller's transport (WithTransport,
// WithTransportWrapper, or an *http.Client's via WithHTTPClient) is Go's configure,
// documented above to read per-call values from req.Context() and change any
// request, its Authorization included.
func (c *Client) sharesClientCaches(ctx context.Context) bool {
	if c.executor != nil || c.httpOpts.Transport != nil || c.transportWrapper != nil || c.httpClientSet {
		return false
	}
	opts, _ := ctx.Value(requestOptionsKey{}).(RequestOptions)
	if opts.CachePolicy.normalize() != CachePolicyDefault {
		return false
	}
	for name := range opts.Header {
		if strings.EqualFold(name, "Cache-Control") {
			return false
		}
	}
	return true
}

// RequestOptionsFromContext returns the options WithRequestOptions attached to
// ctx, for a custom RoundTripper that wants them. The header is a copy.
func RequestOptionsFromContext(ctx context.Context) (RequestOptions, bool) {
	opts, ok := ctx.Value(requestOptionsKey{}).(RequestOptions)
	if !ok {
		return RequestOptions{}, false
	}
	return RequestOptions{Header: opts.Header.Clone(), CachePolicy: opts.CachePolicy, Freshness: opts.Freshness}, true
}

// ownedRequestHeaders are the SPEC §13 required headers. The SDK sets them on
// every request, and a caller header naming one is refused rather than
// silently dropped or silently allowed to win.
var ownedRequestHeaders = map[string]bool{
	"Authorization": true,
	"User-Agent":    true,
	"Accept":        true,
	"Content-Type":  true,
}

// transportRequestHeaders are SPEC §13's transport headers, keyed by canonical
// name: framing and routing are the transport's. One list in every SDK,
// whatever net/http would let through: a caller Host would reroute the request
// and a caller Transfer-Encoding or Content-Length would reframe it.
var transportRequestHeaders = map[string]bool{
	"Host":              true,
	"Content-Length":    true,
	"Transfer-Encoding": true,
	"Connection":        true,
	"Keep-Alive":        true,
	"Upgrade":           true,
	"Expect":            true,
	"Te":                true,
	"Trailer":           true,
}

// callerHeaders returns the caller's validated headers from ctx, keyed by
// canonical name, or nil when there are none. The request paths call it before
// authenticating, so a refused call sends nothing, not even a token refresh.
func callerHeaders(ctx context.Context) (http.Header, error) {
	opts, ok := ctx.Value(requestOptionsKey{}).(RequestOptions)
	if !ok || len(opts.Header) == 0 {
		return nil, nil
	}
	if err := validateRequestHeaders(opts.Header); err != nil {
		return nil, err
	}
	out := make(http.Header, len(opts.Header))
	for name, values := range opts.Header {
		out[http.CanonicalHeaderKey(name)] = values
	}
	return out, nil
}

// setCallerHeaders sets headers from callerHeaders on req. It runs after the
// SDK has set its own headers and before the ETag cache looks at the request,
// so a caller If-None-Match makes the cache step aside.
func setCallerHeaders(req *http.Request, h http.Header) {
	for canonical, values := range h {
		req.Header.Del(canonical)
		for _, v := range values {
			req.Header.Add(canonical, v)
		}
	}
}

// crossOriginHeaders are the only headers a redirect that leaves the API
// origin keeps: the SDK's descriptive ones, which carry no credential.
var crossOriginHeaders = map[string]bool{"User-Agent": true, "Accept": true, "Content-Type": true}

// stripForCrossOrigin removes every header but the SDK's descriptive ones from
// a redirect that leaves the API origin (SPEC §13 "Redirect Handling"): the
// Authorization the SDK set, anything a caller's AuthStrategy set (a Cookie, a
// signed header), and the caller's request-option headers. Keeping a short
// allowlist rather than deleting known names means a strategy header nobody
// listed cannot cross. An allowlisted header the strategy set or changed
// (recorded by authenticate) goes too, and Content-Type goes with the body.
func stripForCrossOrigin(req *http.Request) {
	touched, _ := req.Context().Value(authTouchedKey{}).([]string)
	hasBody := req.Body != nil && req.Body != http.NoBody
	for name := range req.Header {
		canonical := http.CanonicalHeaderKey(name)
		if !crossOriginHeaders[canonical] || slices.Contains(touched, canonical) || canonical == "Content-Type" && !hasBody {
			delete(req.Header, name)
		}
	}
}

// authTouchedKey carries, on a request's context, the cross-origin allowlisted
// headers its auth strategy set or changed.
type authTouchedKey struct{}

// authenticate runs the client's AuthStrategy on req and records which of the
// headers a cross-origin redirect would otherwise keep it set or changed, so
// stripForCrossOrigin drops them: whatever a strategy writes may be a
// credential.
func (c *Client) authenticate(ctx context.Context, req *http.Request) error {
	before := make(map[string][]string, len(crossOriginHeaders))
	for name := range crossOriginHeaders {
		before[name] = slices.Clone(req.Header.Values(name))
	}
	all := req.Header.Clone()
	if err := c.authStrategy.Authenticate(ctx, req); err != nil {
		return err
	}
	c.credentials.record(all, req.Header)
	var touched []string
	for name := range crossOriginHeaders {
		if !slices.Equal(before[name], req.Header.Values(name)) {
			touched = append(touched, name)
		}
	}
	if len(touched) > 0 {
		// Annotate the request's own context, not ctx: the mark must ride
		// whatever the request already carries (its cancellation, the
		// download marker), and CheckRedirect reads it from the request.
		*req = *req.WithContext(context.WithValue(req.Context(), authTouchedKey{}, touched)) //nolint:contextcheck // the request's context is the one to extend

	}
	return nil
}

func validateRequestHeaders(h http.Header) error {
	seen := make(map[string]bool, len(h))
	for name, values := range h {
		canonical := http.CanonicalHeaderKey(name)
		if seen[canonical] {
			return ErrUsage("request options: header " + quoteForError(canonical) + " is given more than once, in names that differ only by case")
		}
		seen[canonical] = true
		if !isHTTPToken(name) {
			return ErrUsage("request options: header name " + quoteForError(name) + " is not a valid HTTP header name")
		}
		if ownedRequestHeaders[http.CanonicalHeaderKey(name)] {
			return ErrUsage("request options: header " + http.CanonicalHeaderKey(name) + " is set by the SDK and cannot be supplied per call")
		}
		if transportRequestHeaders[canonical] {
			return ErrUsage("request options: header " + canonical + " is managed by the HTTP transport (framing or routing) and cannot be set per call")
		}
		for _, v := range values {
			if hasControlByte(v) {
				return ErrUsage("request options: header " + http.CanonicalHeaderKey(name) + " has a value containing a control character")
			}
		}
		// SPEC §13 "Idempotency Keys": a caller's key is sent as given, but
		// one no header can carry would leave the caller believing the create
		// was keyed.
		if canonical == "Idempotency-Key" {
			if len(values) != 1 {
				return ErrUsage("request options: header Idempotency-Key must carry exactly one value")
			}
			for _, v := range values {
				if !validIdempotencyKey(v) {
					return ErrUsage("request options: header Idempotency-Key must be 1 to 257 characters, each from 0x20 to 0x7E")
				}
			}
		}
	}
	return nil
}

// isHTTPToken reports whether s is an RFC 9110 token (the grammar of a header
// field name).
func isHTTPToken(s string) bool {
	if s == "" {
		return false
	}
	for i := 0; i < len(s); i++ {
		c := s[i]
		switch {
		case c >= 'a' && c <= 'z', c >= 'A' && c <= 'Z', c >= '0' && c <= '9':
		case strings.IndexByte("!#$%&'*+-.^_`|~", c) >= 0:
		default:
			return false
		}
	}
	return true
}

// quoteForError renders a refused header name without letting control bytes
// through into an error message.
func quoteForError(s string) string {
	var b strings.Builder
	b.WriteByte('"')
	for _, r := range s {
		if r < 0x20 || r == 0x7f {
			b.WriteString("?")
		} else {
			b.WriteRune(r)
		}
	}
	b.WriteByte('"')
	return b.String()
}

// mergeReadKey marks the read an Edit composite makes; its value is whether the
// caller's own options carried any header.
type mergeReadKey struct{}

// callerSetHeaders reports whether the call on ctx carries any header of the
// caller's, a merge read's included: the Cache-Control it drops counts.
func callerSetHeaders(ctx context.Context) bool {
	if callerHad, ok := ctx.Value(mergeReadKey{}).(bool); ok {
		return callerHad
	}
	opts, _ := ctx.Value(requestOptionsKey{}).(RequestOptions)
	return len(opts.Header) > 0
}

// mergeReadContext is the context for the read an Edit composite makes
// before its write (SPEC §18 rule 7): the caller's options and values, run
// under CachePolicyNetworkOnly with the caller's Cache-Control replaced by
// no-cache, so the
// SDK store and any HTTP cache beneath the SDK (an app executor's included)
// revalidate instead of handing back a stale body the write would put back
// over a concurrent change. Options that fail validation are left as they
// are, so the read still fails with the caller's usage error.
func mergeReadContext(ctx context.Context) context.Context {
	opts, ok := ctx.Value(requestOptionsKey{}).(RequestOptions)
	if ok && len(opts.Header) > 0 && validateRequestHeaders(opts.Header) != nil {
		return ctx
	}
	h := http.Header{}
	for name, values := range opts.Header {
		if !strings.EqualFold(name, "Cache-Control") {
			h[name] = append([]string(nil), values...)
		}
	}
	// The options keep the directive too, for an executor that reads them.
	// It is the SDK's, not the caller's: the ETag store revalidates the read
	// unless the caller set headers of their own.
	h.Set("Cache-Control", "no-cache")
	ctx = context.WithValue(ctx, mergeReadKey{}, len(opts.Header) > 0)
	return context.WithValue(ctx, requestOptionsKey{}, RequestOptions{Header: h, CachePolicy: CachePolicyNetworkOnly, Freshness: opts.Freshness})
}

// hasControlByte reports whether v holds a byte net/http refuses in a header
// value: 0x00-0x1F other than horizontal tab, or DEL.
func hasControlByte(v string) bool {
	for i := 0; i < len(v); i++ {
		if b := v[i]; (b < 0x20 && b != '\t') || b == 0x7f {
			return true
		}
	}
	return false
}
