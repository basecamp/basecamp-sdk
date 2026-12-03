package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"strconv"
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
// package shares: the walks (followPagination, GetAllWithLimit, PersonProgress)
// and the page siblings. It parses rel="next" from linkHeader, resolves it
// against requestURL (the URL the response answered), and refuses a target off
// requestURL's origin, so a walk and a page read cannot disagree about what the
// next page is. It returns "" when there is no next link.
//
// Each walk calls it where it is about to follow a link, not merely where it
// asks whether one exists: a pinned page or an exhausted Limit only reports
// truncation, and must not start failing on a link it never follows.
func nextPageURL(requestURL, linkHeader string) (string, error) {
	raw := parseNextLink(linkHeader)
	if raw == "" {
		return "", nil
	}
	next := resolveURL(requestURL, raw)
	if u, err := url.Parse(next); err != nil || !u.IsAbs() {
		return "", fmt.Errorf("failed to resolve Link header URL %q against %q", raw, requestURL)
	}
	if !isSameOrigin(requestURL, next) {
		return "", fmt.Errorf("pagination Link header points to different origin: %s", next)
	}
	return next, nil
}

// responseRequestURL returns the URL a response answered, or "" when the
// response carries no request. nextPageURL fails closed on "" for any Link it
// would have to resolve, since same-origin cannot be checked without it.
func responseRequestURL(resp *http.Response) string {
	if resp == nil || resp.Request == nil || resp.Request.URL == nil {
		return ""
	}
	return resp.Request.URL.String()
}

// pageTotalCount parses X-Total-Count for a Page: nil when the header is
// absent or not a non-negative integer. parseTotalCount, which feeds ListMeta,
// keeps its 0-when-absent contract.
func pageTotalCount(h http.Header) *int {
	v := h.Get("X-Total-Count")
	if v == "" {
		return nil
	}
	n, err := strconv.Atoi(v)
	if err != nil || n < 0 {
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
// error mapping). It returns the response with the continuation the request
// was sent to, which the next link resolves against.
func (c *Client) fetchContinuation(ctx context.Context, continuation string) (*Response, error) {
	if err := c.checkContinuation(continuation); err != nil {
		return nil, err
	}
	return c.doRequestURL(ctx, "GET", continuation, nil)
}

// newPage assembles a Page from one response: its items, the validated next
// link resolved against requestURL, and X-Total-Count.
func newPage[T any](requestURL string, header http.Header, items []T) (*Page[T], error) {
	next, err := nextPageURL(requestURL, header.Get("Link"))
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
		resp, err := c.fetchContinuation(ctx, continuation)
		if err != nil {
			return nil, err
		}
		items, err := decode(resp.Data)
		if err != nil {
			return nil, err
		}
		return newPage(continuation, resp.Headers, items)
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
	return newPage(responseRequestURL(httpResp), header, items)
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
