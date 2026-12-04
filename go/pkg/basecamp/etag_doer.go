package basecamp

import (
	"bytes"
	"io"
	"net/http"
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
// the 304's own: bc3 sets Link and X-Total-Count on every response to a paged
// collection, 304s included, and the raw path already reads them from the 304.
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
	case evictingStatus(resp.StatusCode):
		d.client.cache.remove(key)
		return resp, nil

	case resp.StatusCode == http.StatusNotModified && cached != nil && validatorReached(resp):
		d.client.logger.Debug("cache hit", "status", http.StatusNotModified)
		_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, MaxErrorBodyBytes))
		_ = resp.Body.Close()
		return notModifiedAsCached(resp, cached), nil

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
		_ = d.client.cache.Set(key, body, resp.Header.Get("ETag")) // Ignore cache write errors
		d.client.logger.Debug("cache stored", "etag", resp.Header.Get("ETag"))
		resp.Body = io.NopCloser(bytes.NewReader(body))
		return resp, nil

	default:
		return resp, nil
	}
}

// conditionalGET applies the ETag store to an outgoing request (SPEC §13
// "Cache Policy"). It returns the store key, empty when the store steps
// aside, and the body a 304 stands for, nil unless If-None-Match was sent.
//
//   - Only GETs, and only with a cache configured.
//   - Not a call carrying any caller header, conditional headers included:
//     either can change what the response is for. A merge-safe composite's
//     no-cache read is the SDK's, and revalidates here (SPEC §18 rule 7).
//   - The key is the URL and every credential the request carries:
//     Authorization, Cookie, and any header the auth strategy has set. A
//     request carrying none gives the store nothing to tell callers apart by,
//     and is not stored.
//   - If-None-Match only when the entry's body is there too, read under the
//     same lock as its ETag, so a 304 always has the body its ETag named.
func (c *Client) conditionalGET(req *http.Request) (key string, cached []byte) {
	if c.cache == nil || req.Method != http.MethodGet || callerSetHeaders(req.Context()) ||
		req.Header.Get("If-None-Match") != "" || req.Header.Get("If-Modified-Since") != "" {
		return "", nil
	}
	identity := c.credentials.identity(req.Header)
	if identity == "" {
		return "", nil
	}

	key = c.cache.Key(req.URL.String(), "", identity) // the URL already includes the account
	if etag, body := c.cache.entry(key); etag != "" && body != nil {
		req.Header.Set("If-None-Match", etag)
		c.logger.Debug("cache conditional request", "etag", etag)
		return key, body
	}
	return key, nil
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

// notModifiedAsCached turns a 304 into the 200 it stands for. Generated parsing
// decodes a body only when the Content-Type says JSON, and a 304 carries none.
func notModifiedAsCached(resp *http.Response, body []byte) *http.Response {
	out := *resp
	out.StatusCode = http.StatusOK
	out.Status = "200 OK"
	out.Header = resp.Header.Clone()
	out.Header.Set("Content-Type", "application/json; charset=utf-8")
	out.Header.Set("Content-Length", strconv.Itoa(len(body)))
	out.ContentLength = int64(len(body))
	out.Body = io.NopCloser(bytes.NewReader(body))
	return &out
}

func isJSONResponse(resp *http.Response) bool {
	return strings.Contains(resp.Header.Get("Content-Type"), "json")
}
