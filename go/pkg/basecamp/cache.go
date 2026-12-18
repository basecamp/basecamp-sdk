package basecamp

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
)

// Cache provides ETag-based HTTP caching.
type Cache struct {
	dir string
	mu  sync.RWMutex
}

// NewCache creates a new cache with the given directory.
func NewCache(dir string) *Cache {
	return &Cache{dir: dir}
}

// Key generates a cache key for a URL, account, and token.
// The key includes a token hash to ensure different auth contexts don't share cache.
func (c *Cache) Key(url, accountID, token string) string {
	tokenHash := ""
	if token != "" {
		h := sha256.Sum256([]byte(token))
		tokenHash = hex.EncodeToString(h[:8]) // First 16 chars
	}

	input := url + ":" + accountID + ":" + tokenHash
	h := sha256.Sum256([]byte(input))
	return hex.EncodeToString(h[:])
}

// Each entry is one file, responses/<key>.entry2: one line of JSON holding the
// ETag and the page headers a 304 may omit (Link, X-Total-Count), a newline,
// and the body. It is written to a uniquely named temporary file and renamed
// into place, so a reader in any process sees a whole entry or none, and two
// writers racing on one key leave one of their entries intact rather than one
// response's ETag beside another's body, or its Link beside another's body.
// That pairing would be persistent: the server keeps answering the newer ETag
// with 304, and the older body is served until the resource changes again. (On
// Windows os.Rename isn't promised to be atomic, and a rename that fails just
// leaves the previous entry in place.)
//
// Older layouts read as misses here. Before #1030 the ETags lived together in
// etags.json and the bodies in responses/<key>.body, published separately;
// only Clear removes those, since an older SDK sharing the directory still
// uses them and deleting one half would leave it an ETag without its body.
// From #1030 until page headers were stored, an entry was responses/<key>.entry,
// the ETag line then the body, with no headers: read here, a 304 that omits
// Link would turn the page it stands for into a last page. The new name keeps
// an older SDK from reading the JSON line as its ETag; Invalidate removes a
// .entry too, which is safe because it is one whole file.

// cacheEntry is one stored response: its ETag, its body, the page headers
// a 304 need not repeat, and the response's final URL, which a cache-only
// read answers at (SPEC §13 "Cache Policy"): a walk resolves the next Link
// against it.
type cacheEntry struct {
	etag       string
	body       []byte
	link       string
	totalCount string
	url        string
}

// entryHeader is the first line of an entry file.
type entryHeader struct {
	ETag       string `json:"etag"`
	Link       string `json:"link,omitempty"`
	TotalCount string `json:"total_count,omitempty"`
	URL        string `json:"url,omitempty"`
}

func parseEntryHeader(line []byte) (entryHeader, bool) {
	var h entryHeader
	if json.Unmarshal(line, &h) != nil || h.ETag == "" {
		return entryHeader{}, false
	}
	return h, true
}

// GetETag returns the cached ETag for a key, or empty string if not found.
func (c *Cache) GetETag(key string) string {
	c.mu.RLock()
	defer c.mu.RUnlock()
	return c.storedETag(key)
}

// storedETag reads only an entry's first line, since the body can be tens of
// megabytes. The caller holds the lock.
func (c *Cache) storedETag(key string) string {
	return c.storedHeader(key).ETag
}

// storedHeader reads an entry's first line (its ETag and page headers), or the
// zero header when the key has none. The caller holds the lock.
func (c *Cache) storedHeader(key string) entryHeader {
	f, err := os.Open(c.entryFile(key)) // #nosec G703 -- cache dir is caller-configured
	if err != nil {
		return entryHeader{}
	}
	defer func() { _ = f.Close() }()
	line, err := bufio.NewReader(f).ReadBytes('\n')
	if err != nil {
		return entryHeader{}
	}
	h, _ := parseEntryHeader(line[:len(line)-1])
	return h
}

// GetBody returns the cached response body for a key, or nil if not found.
func (c *Cache) GetBody(key string) []byte {
	_, body := c.entry(key)
	return body
}

// entry returns a key's ETag and body, both from one stored response. Both are
// empty when the key has no entry.
func (c *Cache) entry(key string) (etag string, body []byte) {
	if e := c.load(key); e != nil {
		return e.etag, e.body
	}
	return "", nil
}

// load returns a key's whole entry, read as one snapshot, or nil.
func (c *Cache) load(key string) *cacheEntry {
	c.mu.RLock()
	defer c.mu.RUnlock()

	data, err := os.ReadFile(c.entryFile(key)) // #nosec G703 -- cache dir is caller-configured
	if err != nil {
		return nil
	}
	i := bytes.IndexByte(data, '\n')
	if i < 0 {
		return nil
	}
	h, ok := parseEntryHeader(data[:i])
	if !ok {
		return nil
	}
	return &cacheEntry{etag: h.ETag, body: data[i+1:], link: h.Link, totalCount: h.TotalCount, url: h.URL}
}

// Set stores a response body and ETag for a key, with no page headers.
func (c *Cache) Set(key string, body []byte, etag string) error {
	return c.put(key, cacheEntry{etag: etag, body: body})
}

// put stores a whole entry for a key, replacing any earlier one.
func (c *Cache) put(key string, e cacheEntry) error {
	if e.etag == "" || strings.ContainsAny(e.etag, "\r\n") {
		return fmt.Errorf("basecamp: cache: unusable ETag %q", e.etag)
	}

	c.mu.Lock()
	defer c.mu.Unlock()
	return c.write(key, e)
}

// write publishes an entry; the caller holds the write lock.
func (c *Cache) write(key string, e cacheEntry) error {
	header, err := json.Marshal(entryHeader{ETag: e.etag, Link: e.link, TotalCount: e.totalCount, URL: e.url})
	if err != nil {
		return err
	}

	responsesDir := filepath.Join(c.dir, "responses")
	if err := os.MkdirAll(responsesDir, 0700); err != nil { // #nosec G703 -- cache dir is caller-configured
		return err
	}

	tmp, err := os.CreateTemp(responsesDir, "entry-*.tmp") // 0600; the key may be too long to prefix it
	if err != nil {
		return err
	}
	_, err = tmp.Write(append(header, '\n'))
	if err == nil {
		_, err = tmp.Write(e.body)
	}
	if closeErr := tmp.Close(); err == nil {
		err = closeErr
	}
	if err == nil {
		err = os.Rename(tmp.Name(), c.entryFile(key)) // #nosec G703 -- cache dir is caller-configured
	}
	if err != nil {
		_ = os.Remove(tmp.Name()) // #nosec G703 -- cache dir is caller-configured
		return err
	}

	return nil
}

// cachedPageHeaders captures the headers a page read needs that a 304 may
// omit. Of several Link fields it keeps the first, the one page reads and walks
// read (Header.Get), so a revalidated page reads the next link its 200 did.
func cachedPageHeaders(e cacheEntry, h http.Header) cacheEntry {
	e.link = h.Get("Link")
	e.totalCount = h.Get("X-Total-Count")
	return e
}

// storedResponse is the entry for a response the store keeps: its ETag,
// body, page headers and final URL.
func storedResponse(resp *http.Response, body []byte) cacheEntry {
	e := cachedPageHeaders(cacheEntry{etag: resp.Header.Get("ETag"), body: body}, resp.Header)
	e.url = responseRequestURL(resp)
	return e
}

// revalidated returns the headers of the 200 a 304 stands for. A 304 need not
// repeat Link or X-Total-Count: one it carries wins, one it lacks is restored
// from the entry it revalidated. When the 304 changed the entry's ETag or page
// headers, the merge is stored back, so a later 304 restores the latest values
// rather than the first 200's.
func (c *Cache) revalidated(key string, cached *cacheEntry, notModified http.Header) http.Header {
	return c.revalidatedAt(key, cached, notModified, "")
}

// revalidatedAt is revalidated for a 304 answered at finalURL, which is
// stored back too ("" keeps the entry's), so a cache-only read answers at
// the URL the walk last reached.
func (c *Cache) revalidatedAt(key string, cached *cacheEntry, notModified http.Header, finalURL string) http.Header {
	headers := revalidatedHeaders(cached, notModified)

	merged := cachedPageHeaders(*cached, headers)
	if finalURL != "" {
		merged.url = finalURL
	}
	if etag := notModified.Get("ETag"); etag != "" && !strings.ContainsAny(etag, "\r\n") {
		merged.etag = etag
	}
	if merged.etag != cached.etag || merged.link != cached.link || merged.totalCount != cached.totalCount || merged.url != cached.url {
		c.mu.Lock()
		defer c.mu.Unlock()
		// Only over the entry this 304 revalidated: another response stored
		// meanwhile is newer than this merge, and its body or page headers are
		// not ours. Its ETag alone can't tell: a concurrent 200 or 304 can
		// change Link or X-Total-Count under the same ETag. The body is not
		// compared, since an ETag stands for one body. (Within one process;
		// another process sharing the directory can still publish between
		// this read and the rename.)
		if c.storedHeader(key) == (entryHeader{ETag: cached.etag, Link: cached.link, TotalCount: cached.totalCount, URL: cached.url}) {
			_ = c.write(key, merged) // Ignore cache write errors
		}
	}
	return headers
}

// revalidatedHeaders is a 304's headers with the cached Link and
// X-Total-Count restored where it omits them, storing nothing.
func revalidatedHeaders(cached *cacheEntry, notModified http.Header) http.Header {
	headers := notModified.Clone()
	if headers == nil {
		headers = http.Header{}
	}
	if len(headers.Values("Link")) == 0 && cached.link != "" {
		headers.Set("Link", cached.link)
	}
	if len(headers.Values("X-Total-Count")) == 0 && cached.totalCount != "" {
		headers.Set("X-Total-Count", cached.totalCount)
	}
	return headers
}

// Clear removes all cached data.
func (c *Cache) Clear() error {
	c.mu.Lock()
	defer c.mu.Unlock()

	if err := os.RemoveAll(filepath.Join(c.dir, "responses")); err != nil {
		return err
	}
	_ = os.Remove(filepath.Join(c.dir, "etags.json")) // the old layout's index

	return nil
}

// Invalidate removes cached data for a specific key.
func (c *Cache) Invalidate(key string) error {
	c.mu.Lock()
	defer c.mu.Unlock()

	for _, name := range []string{c.entryFile(key), c.legacyEntryFile(key)} {
		if err := os.Remove(name); err != nil && !os.IsNotExist(err) { // #nosec G703 -- cache dir is caller-configured
			return err
		}
	}
	return nil
}

// remove deletes a key's entry, if it has one.
func (c *Cache) remove(key string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	_ = os.Remove(c.entryFile(key)) // #nosec G703 -- cache dir is caller-configured
}

func (c *Cache) entryFile(key string) string {
	return filepath.Join(c.dir, "responses", key+".entry2")
}

// legacyEntryFile is the entry an SDK from #1030 until page headers were
// stored writes; this one never reads it.
func (c *Cache) legacyEntryFile(key string) string {
	return filepath.Join(c.dir, "responses", key+".entry")
}
