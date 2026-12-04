package basecamp

import (
	"bytes"
	"io"
	"net/http"
	"strconv"
	"strings"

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
	key, cached := d.client.conditionalGET(req)
	if key == "" {
		return d.next.Do(req)
	}

	resp, err := d.next.Do(req)
	if err != nil {
		return resp, err
	}

	switch {
	case resp.StatusCode == http.StatusNotModified && cached != nil:
		d.client.logger.Debug("cache hit", "status", http.StatusNotModified)
		_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, MaxErrorBodyBytes))
		_ = resp.Body.Close()
		return notModifiedAsCached(resp, d.client.cache.revalidated(key, cached, resp.Header), cached.body), nil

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
		_ = d.client.cache.put(key, cachedPageHeaders(cacheEntry{etag: resp.Header.Get("ETag"), body: body}, resp.Header)) // Ignore cache write errors
		d.client.logger.Debug("cache stored", "etag", resp.Header.Get("ETag"))
		resp.Body = io.NopCloser(bytes.NewReader(body))
		return resp, nil

	default:
		return resp, nil
	}
}

// conditionalGET applies the ETag cache to an outgoing request. It returns the
// cache key, empty when the request isn't cached, and the entry a 304 stands
// for, nil unless If-None-Match was sent.
//
//   - Only GETs, and only with a cache configured.
//   - Only requests with an Authorization header. The key is scoped to that
//     credential; an AuthStrategy that authenticates some other way (a cookie,
//     an API-key header, mTLS) gives the cache nothing to tell callers apart
//     by, and two of them sharing a cache would read each other's bodies.
//   - Not a request that already carries If-None-Match: its caller owns the 304.
//   - If-None-Match only from a whole entry, read as one snapshot, so a 304
//     always has the body and page headers its ETag named.
func (c *Client) conditionalGET(req *http.Request) (key string, cached *cacheEntry) {
	auth := req.Header.Get("Authorization")
	if c.cache == nil || req.Method != http.MethodGet || auth == "" || req.Header.Get("If-None-Match") != "" {
		return "", nil
	}

	key = c.cache.Key(req.URL.String(), "", auth) // the URL already includes the account
	if e := c.cache.load(key); e != nil {
		req.Header.Set("If-None-Match", e.etag)
		c.logger.Debug("cache conditional request", "etag", e.etag)
		return key, e
	}
	return key, nil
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
