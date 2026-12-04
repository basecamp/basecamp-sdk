package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"strconv"
	"strings"
	"time"
)

// Page is one page of a link-paginated list, as returned by a page sibling
// (ProjectsService.ListPage, TodosService.ListPage, ...). Where the walking
// method (List) follows every Link rel="next" and returns the whole
// collection, a page sibling sends exactly one request and hands back that
// page's items with a continuation for the page after it (SPEC §8
// "Single-Page Reads").
//
// A caller that reads one page at a time (a cache it revalidates, an
// infinite-scroll view, a reader that stops once it has enough) persists Next
// as a plain string and passes it back to the same page sibling later.
type Page[T any] struct {
	// Items holds this page's items, decoded exactly as the walking method
	// decodes them. Never nil: an empty page is an empty slice.
	Items []T `json:"items"`

	// Next is the continuation for the page after this one: the absolute URL
	// of the response's Link rel="next" target, resolved against the URL the
	// response answered. Empty on the last page. It is opaque: pass it back
	// verbatim to the page sibling of the operation that produced it, and
	// nothing else.
	Next string `json:"next,omitempty"`

	// TotalCount is the X-Total-Count header, or nil when the response carried
	// none. Unlike ListMeta.TotalCount, absence is not reported as 0, so "no
	// count" and "an empty collection" stay distinguishable.
	TotalCount *int `json:"total_count,omitempty"`
}

// HasNext reports whether a further page exists (Next is non-empty).
func (p *Page[T]) HasNext() bool {
	return p != nil && p.Next != ""
}

// nextPageURL is the one next-link resolution every Link-following path in this
// package shares: the walks (followPagination and followWrappedPagination,
// which PersonProgress uses, and GetAllWithLimit) and the page siblings. It parses rel="next" from linkHeader, resolves it
// against responseURL (the URL that answered, after any redirect the transport
// followed), and refuses a target off requestURL's origin (the URL the request
// was sent to), so a walk and a page read cannot disagree about what the next
// page is and a redirect cannot move the origin a Link is checked against. The
// walks pass the URL they sent for both. It returns "" when there is no next
// link.
//
// Each walk calls it where it is about to follow a link, not merely where it
// asks whether one exists: a pinned page or an exhausted Limit only reports
// truncation, and must not start failing on a link it never follows.
func nextPageURL(requestURL, responseURL, linkHeader string) (string, error) {
	raw := parseNextLink(linkHeader)
	if raw == "" {
		return "", nil
	}
	next := resolveURL(responseURL, raw)
	if u, err := url.Parse(next); err != nil || !u.IsAbs() {
		return "", fmt.Errorf("failed to resolve Link header URL %q against %q", raw, responseURL)
	}
	if !isSameOrigin(requestURL, next) {
		return "", fmt.Errorf("pagination Link header points to different origin: %s", next)
	}
	return next, nil
}

// responseRequestURL returns the URL a response answered (after any redirect
// the client followed), or "" when the response carries no request.
// nextPageURL fails closed on "" for any Link it would have to resolve, since
// same-origin cannot be checked without it.
func responseRequestURL(resp *http.Response) string {
	if resp == nil || resp.Request == nil || resp.Request.URL == nil {
		return ""
	}
	return resp.Request.URL.String()
}

// originalRequestURL returns the URL the first request of a response's
// redirect chain was sent to: net/http records each hop's predecessor in
// Request.Response, so walking that back reaches the request the caller
// built. "" when the response carries no request.
func originalRequestURL(resp *http.Response) string {
	if resp == nil || resp.Request == nil {
		return ""
	}
	req := resp.Request
	for req.Response != nil && req.Response.Request != nil {
		req = req.Response.Request
	}
	if req.URL == nil {
		return ""
	}
	return req.URL.String()
}

// positivePage is the page parameter a first request sends: the page when it
// is positive, nil (no pin) for 0 and negative values.
func positivePage(page int32) *int32 {
	if page <= 0 {
		return nil
	}
	return &page
}

// pageTotalCount parses X-Total-Count for a Page: a non-negative decimal
// integer, ASCII digits only, optionally surrounded by whitespace. nil when the
// header is absent or is anything else (a sign, "1_000", "abc", a value past
// int). parseTotalCount, which feeds ListMeta, keeps its 0-when-absent
// contract.
func pageTotalCount(h http.Header) *int {
	v := strings.TrimSpace(h.Get("X-Total-Count"))
	if v == "" {
		return nil
	}
	for i := 0; i < len(v); i++ {
		if v[i] < '0' || v[i] > '9' {
			return nil
		}
	}
	n, err := strconv.Atoi(v)
	if err != nil {
		return nil
	}
	return &n
}

// checkContinuation validates a caller-held continuation before any request
// is sent: it must be an absolute URL (scheme and host) on the configured base
// URL's origin. A persisted continuation is input whoever can write the
// caller's storage controls, so this check, not the localhost-tolerant
// credential backstop, is what keeps credentials on the configured origin.
func (c *Client) checkContinuation(continuation string) error {
	u, err := url.Parse(continuation)
	if err != nil || u.Scheme == "" || u.Host == "" {
		return ErrUsage("page continuation must be an absolute URL")
	}
	if !isSameOrigin(continuation, c.cfg.BaseURL) {
		return ErrUsage("page continuation is not on the configured base URL's origin")
	}
	return nil
}

// fetchContinuation validates a continuation and sends the one GET for it,
// through the same request path the walks use for every page after the first
// (doRequestURL: authentication, headers, transport hooks, retry policy and
// error mapping). The response's answeredURL is where the next link resolves;
// the continuation is the origin it is checked against.
//
// first is the page sibling's own first request. It is not sent: it runs
// under probeFirstPath only to learn the path this call's parameters build,
// which the continuation's path must equal (SPEC §8 step 2c).
func (c *Client) fetchContinuation(ctx context.Context, continuation string, first func(context.Context) error) (*Response, error) {
	if err := c.checkContinuation(continuation); err != nil {
		return nil, err
	}
	if err := checkContinuationPath(ctx, continuation, first); err != nil {
		return nil, err
	}
	return c.doRequestURL(ctx, "GET", continuation, nil)
}

// pathProbeKey marks a context whose generated request is built but not sent:
// pathProbeEditor records its path and stops it with errPathProbed.
type pathProbeKey struct{}

// errPathProbed stops a probed request after its editors have seen it and
// before it reaches the transport, so nothing is sent and no request hook
// fires.
var errPathProbed = errors.New("basecamp: first-request path probed, not sent")

// probingPath reports whether ctx is a step 2c probe. A page sibling's first
// request skips validating the query arguments a continuation makes irrelevant
// (a required search query or recording type, a todo status, an out-of-range
// page) under a probe, so a continuation resumes a read without them, as SPEC
// section 8 step 2d ignores them.
func probingPath(ctx context.Context) bool {
	_, ok := ctx.Value(pathProbeKey{}).(*string)
	return ok
}

// pathProbeEditor is the generated client's first request editor (before
// authentication, which may fetch a token). Under a probe context it records
// the request's escaped path and refuses the request; otherwise it does
// nothing.
func pathProbeEditor(ctx context.Context, req *http.Request) error {
	if probe, ok := ctx.Value(pathProbeKey{}).(*string); ok {
		*probe = req.URL.EscapedPath()
		return errPathProbed
	}
	return nil
}

// checkContinuationPath refuses a continuation whose path is not the path of
// the first request first would send (SPEC §8 step 2c), so a continuation
// saved from one project's list, another operation, or another account is not
// read as this call's page. It learns that path by running first under a
// probe context, so the comparison is against the request the page sibling
// itself builds, not a second spelling of the route; the probe stops it
// before it is sent.
func checkContinuationPath(ctx context.Context, continuation string, first func(context.Context) error) error {
	var path string
	err := first(context.WithValue(ctx, pathProbeKey{}, &path))
	if !errors.Is(err, errPathProbed) {
		if err == nil {
			// first sent its request: it did not go through the generated
			// client. A bug in this package, never a caller's.
			return fmt.Errorf("basecamp: page sibling's first request was sent while probing its path")
		}
		return err
	}
	u, err := url.Parse(continuation)
	if err != nil {
		return ErrUsage("page continuation must be an absolute URL")
	}
	if u.EscapedPath() != path {
		return ErrUsage(fmt.Sprintf("page continuation is for another list: its path %s is not this call's %s",
			truncate(u.EscapedPath()), path))
	}
	return nil
}

// newPage assembles a Page from one response: its items, the next link
// resolved against responseURL (the URL that answered) and checked against
// requestURL's origin (the URL the request was sent to), and X-Total-Count.
func newPage[T any](requestURL, responseURL string, header http.Header, items []T) (*Page[T], error) {
	next, err := nextPageURL(requestURL, responseURL, header.Get("Link"))
	if err != nil {
		return nil, err
	}
	if items == nil {
		items = []T{}
	}
	return &Page[T]{Items: items, Next: next, TotalCount: pageTotalCount(header)}, nil
}

// readPage is the body of every bare-array page sibling. With no continuation
// it runs first, the same first request the walking method sends (path
// parameters, filters and a positive page); with one, it validates and GETs
// the continuation verbatim and decodes it as the walk decodes the pages it
// follows. Either way exactly one request is sent.
func readPage[T any](
	ctx context.Context,
	c *Client,
	continuation string,
	first func(context.Context) (*http.Response, []T, error),
	decode func([]byte) ([]T, error),
) (*Page[T], error) {
	if continuation != "" {
		resp, err := c.fetchContinuation(ctx, continuation, func(ctx context.Context) error {
			_, _, err := first(ctx) //nolint:bodyclose // a probe sends nothing
			return err
		})
		if err != nil {
			return nil, err
		}
		items, err := decode(resp.Data)
		if err != nil {
			return nil, err
		}
		return newPage(continuation, resp.answeredURLOr(continuation), resp.Headers, items)
	}
	// first returns the response of a generated *WithResponse call, which has
	// already read and closed the body.
	httpResp, items, err := first(ctx) //nolint:bodyclose // closed by the generated client
	if err != nil {
		return nil, err
	}
	var header http.Header
	if httpResp != nil {
		header = httpResp.Header
	}
	return newPage(originalRequestURL(httpResp), responseRequestURL(httpResp), header, items)
}

// convertAll converts a generated list body (a JSON200 pointer, nil when the
// response had none) with a *FromGenerated function. The result is never nil.
func convertAll[G, T any](in *[]G, conv func(G) T) []T {
	out := []T{}
	if in == nil {
		return out
	}
	for _, g := range *in {
		out = append(out, conv(g))
	}
	return out
}

// decodeList returns a decoder for a bare-array page body: the generated item
// type, converted as the walk converts the items of the pages it follows.
func decodeList[G, T any](conv func(G) T) func([]byte) ([]T, error) {
	return func(data []byte) ([]T, error) {
		var raw []G
		if err := json.Unmarshal(data, &raw); err != nil {
			return nil, fmt.Errorf("failed to parse response: %w", err)
		}
		return convertAll(&raw, conv), nil
	}
}

// beginOperation runs the operation-level hooks a service method wraps itself
// in (gate, start, and the end callback the caller defers), for page siblings,
// which report under their walking method's OperationInfo.
func (c *Client) beginOperation(ctx context.Context, op OperationInfo) (context.Context, func(*error), error) {
	if gater, ok := c.hooks.(GatingHooks); ok {
		var err error
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return ctx, func(*error) {}, err
		}
	}
	start := time.Now()
	ctx = c.hooks.OnOperationStart(ctx, op)
	return ctx, func(errp *error) {
		var e error
		if errp != nil {
			e = *errp
		}
		c.hooks.OnOperationEnd(ctx, op, e, time.Since(start))
	}, nil
}
