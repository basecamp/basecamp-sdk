package basecamp

import (
	"bytes"
	"io"
	"net/http"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"sync"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// etagDoer makes the generated client's GETs conditional on the client's ETag
// cache, as singleRequest does for the raw Get/GetAll path and for the pages
// followPagination fetches.
//
// Every typed operation sends its first request through the generated client,
// so before this a list call revalidated pages 2 and on but always fetched page
// 1 in full, and a single-resource Get never revalidated at all. The server can
// only answer an unchanged page cheaply when the client asks.
//
// A 304 becomes the cached 200, so generated response parsing and the service
// layer see the same thing they would have without the cache. Its headers are
// the 304's own, except that a 304 need not repeat Link or X-Total-Count, so one
// it omits is restored from the cached response (Cache.revalidated, which the
// raw path shares). Without that, an unchanged page answered by a bare 304
// would read as the last page, with no total.
type etagDoer struct {
	client *Client
	next   generated.HttpRequestDoer
}

func (d *etagDoer) Do(req *http.Request) (*http.Response, error) {
	key, entry := d.client.conditionalGET(req)
	if d.client.cache != nil && cachePolicyOf(req) == CachePolicyCacheOnly {
		// Answered from the store without sending anything (SPEC §13).
		if entry.answerable() {
			d.client.logger.Debug("cache-only hit")
			return entry.response(req), nil
		}
		return cacheMissResponse(req), nil
	}
	if key == "" {
		return d.next.Do(req)
	}

	resp, err := d.next.Do(req)
	if err != nil {
		return resp, err
	}

	switch {
	case evictingStatus(resp.StatusCode):
		d.client.cache.remove(key)
		return resp, nil

	case resp.StatusCode == http.StatusNotModified && entry != nil && validatorReached(resp):
		d.client.logger.Debug("cache hit", "status", http.StatusNotModified)
		_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, MaxErrorBodyBytes))
		_ = resp.Body.Close()
		if freshnessOf(resp.Header) == "stale" {
			// Answered from the entry it validated, nothing stored back
			// (SPEC §17 step 2): the copy confirmed is not fresh.
			return markRevalidated(notModifiedAsCached(resp, revalidatedHeaders(entry, resp.Header), entry.body)), nil
		}
		return markRevalidated(notModifiedAsCached(resp, d.client.cache.revalidatedAt(key, entry, resp.Header, responseRequestURL(resp)), entry.body)), nil

	case resp.StatusCode == http.StatusOK && freshnessOf(resp.Header) == "stale":
		// A stale answer is returned, never stored, and the entry held stays
		// (SPEC §17 step 3).
		return resp, nil

	case resp.StatusCode == http.StatusOK && resp.Header.Get("ETag") != "" && isJSONResponse(resp):
		// Read no more than the cache keeps. A larger body is handed on as the
		// prefix read so far followed by the rest of the stream, uncached, so
		// it isn't buffered twice.
		body, err := io.ReadAll(io.LimitReader(resp.Body, MaxResponseBodyBytes+1))
		if err != nil {
			_ = resp.Body.Close()
			return nil, err
		}
		if int64(len(body)) > MaxResponseBodyBytes {
			resp.Body = struct {
				io.Reader
				io.Closer
			}{io.MultiReader(bytes.NewReader(body), resp.Body), resp.Body}
			return resp, nil
		}
		_ = resp.Body.Close()
		_ = d.client.cache.put(key, storedResponse(resp, body)) // Ignore cache write errors
		d.client.logger.Debug("cache stored", "etag", resp.Header.Get("ETag"))
		resp.Body = io.NopCloser(bytes.NewReader(body))
		return resp, nil

	default:
		return resp, nil
	}
}

// conditionalGET applies the ETag store to an outgoing request (SPEC §13
// "Cache Policy"). It returns the store key, empty when the store steps
// aside, and the stored entry, nil when there is none. The entry's validator
// goes out as If-None-Match unless the policy is cache-only, which sends
// nothing.
//
//   - Only GETs, and only with a cache configured.
//   - Not a call carrying any caller header, conditional headers included:
//     either can change what the response is for. The directive a cache
//     policy sets is the SDK's, not the caller's, and so is the no-cache
//     read an Edit makes (SPEC §18 rule 7): both revalidate here.
//   - The key is the URL and every credential the request carries:
//     Authorization, Cookie, and any header the auth strategy has set. A
//     request carrying none gives the store nothing to tell callers apart by,
//     and is not stored.
//   - If-None-Match only from a whole entry, read as one snapshot, so a 304
//     always has the body and page headers its ETag named.
func (c *Client) conditionalGET(req *http.Request) (key string, entry *cacheEntry) {
	if c.cache == nil || req.Method != http.MethodGet || callerSetHeaders(req.Context()) ||
		req.Header.Get("If-None-Match") != "" || req.Header.Get("If-Modified-Since") != "" {
		return "", nil
	}
	identity := c.credentials.identity(req.Header)
	if identity == "" {
		return "", nil
	}

	key = c.cache.Key(req.URL.String(), "", identity) // the URL already includes the account
	entry = c.cache.load(key)
	if entry == nil {
		return key, nil
	}
	if cachePolicyOf(req) != CachePolicyCacheOnly {
		req.Header.Set("If-None-Match", entry.etag)
		c.logger.Debug("cache conditional request", "etag", entry.etag)
	}
	return key, entry
}

// answerable reports whether a cache-only read can be answered from e. An
// entry written before the store kept its URL and Link can't say whether
// the page had a next one, so it is a miss rather than a walk cut short.
func (e *cacheEntry) answerable() bool {
	return e != nil && e.url != ""
}

// response is the entry as the 200 it stored, answering req, at its final
// URL, with the Link and X-Total-Count the walk reads.
func (e *cacheEntry) response(req *http.Request) *http.Response {
	h := e.header()
	answered := req
	if u, err := url.Parse(e.url); err == nil && e.url != "" {
		answered = req.Clone(req.Context())
		answered.URL = u
	}
	return &http.Response{
		Status: "200 OK", StatusCode: http.StatusOK, Proto: "HTTP/1.1", ProtoMajor: 1, ProtoMinor: 1,
		Header: h, Body: io.NopCloser(bytes.NewReader(e.body)), ContentLength: int64(len(e.body)), Request: answered,
	}
}

// header is the stored 200's headers: what the walk reads, and the body's.
func (e *cacheEntry) header() http.Header {
	h := http.Header{}
	h.Set("Content-Type", "application/json; charset=utf-8")
	h.Set("Content-Length", strconv.Itoa(len(e.body)))
	if e.link != "" {
		h.Set("Link", e.link)
	}
	if e.totalCount != "" {
		h.Set("X-Total-Count", e.totalCount)
	}
	return h
}

// cacheMissResponse is the 504 RFC 9111 gives only-if-cached when nothing is
// stored: a cache-only read the store cannot answer. Nothing was sent, so the
// request is marked only-if-cached here, whatever Cache-Control it had, and
// every mapping reads the 504 as cache_miss.
func cacheMissResponse(req *http.Request) *http.Response {
	req.Header.Set("Cache-Control", "only-if-cached")
	return &http.Response{
		Status: "504 Gateway Timeout", StatusCode: http.StatusGatewayTimeout, Proto: "HTTP/1.1", ProtoMajor: 1, ProtoMinor: 1,
		Header: http.Header{}, Body: http.NoBody, Request: req,
	}
}

// evictingStatus reports whether status removes a stored entry: the
// credential no longer reads it, or the resource is gone (SPEC §13).
func evictingStatus(status int) bool {
	switch status {
	case http.StatusUnauthorized, http.StatusForbidden, http.StatusNotFound, http.StatusGone:
		return true
	}
	return false
}

// validatorReached reports whether the request a 304 answers still carried
// the store's If-None-Match. A cross-origin hop strips it, and a 304 there is
// not the store's to answer.
func validatorReached(resp *http.Response) bool {
	return resp.Request == nil || resp.Request.Header.Get("If-None-Match") != ""
}

// credentialNames is the set of headers the auth strategy has set on any
// request, beside Authorization and Cookie.
type credentialNames struct {
	mu    sync.Mutex
	names map[string]bool
}

// record adds every header that differs between before and after.
func (n *credentialNames) record(before, after http.Header) {
	n.mu.Lock()
	defer n.mu.Unlock()
	for name, values := range after {
		if !slices.Equal(before[name], values) {
			if n.names == nil {
				n.names = map[string]bool{}
			}
			n.names[http.CanonicalHeaderKey(name)] = true
		}
	}
}

// identity is every credential h carries, name and value, in a fixed order;
// empty when it carries none.
func (n *credentialNames) identity(h http.Header) string {
	names := []string{"Authorization", "Cookie"}
	n.mu.Lock()
	for name := range n.names {
		if name != "Authorization" && name != "Cookie" {
			names = append(names, name)
		}
	}
	n.mu.Unlock()
	slices.Sort(names)
	var b strings.Builder
	for _, name := range names {
		if values := h.Values(name); len(values) > 0 {
			b.WriteString(name + ":" + strings.Join(values, "\x00") + "\n")
		}
	}
	return b.String()
}

// notModifiedAsCached turns a 304 into the 200 it stands for, with the headers
// Cache.revalidated merged. Generated parsing decodes a body only when the
// Content-Type says JSON, and a 304 carries none.
func notModifiedAsCached(resp *http.Response, headers http.Header, body []byte) *http.Response {
	out := *resp
	out.StatusCode = http.StatusOK
	out.Status = "200 OK"
	out.Header = headers
	out.Header.Set("Content-Type", "application/json; charset=utf-8")
	out.Header.Set("Content-Length", strconv.Itoa(len(body)))
	out.ContentLength = int64(len(body))
	out.Body = io.NopCloser(bytes.NewReader(body))
	return &out
}

func isJSONResponse(resp *http.Response) bool {
	return strings.Contains(resp.Header.Get("Content-Type"), "json")
}

// settledRedirectDoer hands the generated client a 3xx with its body already
// read and closed. Every 3xx a typed operation gets is an unfollowed redirect,
// which maps to api_error on its status alone (SPEC §13 "Redirect Handling");
// the generated parsers read the body before that mapping, so a body that
// fails to read would otherwise surface as a read error, with the status lost.
type settledRedirectDoer struct {
	next generated.HttpRequestDoer
}

func (d settledRedirectDoer) Do(req *http.Request) (*http.Response, error) {
	resp, err := d.next.Do(req)
	if err == nil && resp != nil && resp.StatusCode >= 300 && resp.StatusCode < 400 && resp.Body != nil {
		_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, MaxErrorBodyBytes))
		_ = resp.Body.Close()
		resp.Body = http.NoBody
	}
	return resp, err
}
