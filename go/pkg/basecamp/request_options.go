package basecamp

import (
	"context"
	"net/http"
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
	// containing CR, LF or NUL fails the call with a usage error before
	// anything is sent. A caller If-None-Match turns the client's ETag cache
	// off for that request: the conditional GET, and its 304, are the caller's.
	Header http.Header
}

type requestOptionsKey struct{}

// WithRequestOptions returns a copy of ctx carrying opts for the calls made
// with it. It replaces any options an outer context carried. The header is
// copied, so later changes to opts.Header do not reach calls already made.
func WithRequestOptions(ctx context.Context, opts RequestOptions) context.Context {
	return context.WithValue(ctx, requestOptionsKey{}, RequestOptions{Header: opts.Header.Clone()})
}

// RequestOptionsFromContext returns the options WithRequestOptions attached to
// ctx, for a custom RoundTripper that wants them. The header is a copy.
func RequestOptionsFromContext(ctx context.Context) (RequestOptions, bool) {
	opts, ok := ctx.Value(requestOptionsKey{}).(RequestOptions)
	if !ok {
		return RequestOptions{}, false
	}
	return RequestOptions{Header: opts.Header.Clone()}, true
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

// applyRequestOptions sets the caller's headers from the request's context. It
// runs after the SDK has set its own headers and before the ETag cache looks
// at the request, so a caller If-None-Match makes the cache step aside.
func applyRequestOptions(req *http.Request) error {
	opts, ok := req.Context().Value(requestOptionsKey{}).(RequestOptions)
	if !ok || len(opts.Header) == 0 {
		return nil
	}
	if err := validateRequestHeaders(opts.Header); err != nil {
		return err
	}
	for name, values := range opts.Header {
		canonical := http.CanonicalHeaderKey(name)
		req.Header.Del(canonical)
		for _, v := range values {
			req.Header.Add(canonical, v)
		}
	}
	return nil
}

func validateRequestHeaders(h http.Header) error {
	for name, values := range h {
		if !isHTTPToken(name) {
			return ErrUsage("request options: header name " + quoteForError(name) + " is not a valid HTTP header name")
		}
		if ownedRequestHeaders[http.CanonicalHeaderKey(name)] {
			return ErrUsage("request options: header " + http.CanonicalHeaderKey(name) + " is set by the SDK and cannot be supplied per call")
		}
		for _, v := range values {
			if strings.ContainsAny(v, "\r\n\x00") {
				return ErrUsage("request options: header " + http.CanonicalHeaderKey(name) + " has a value containing CR, LF or NUL")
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
