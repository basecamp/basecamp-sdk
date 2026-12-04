package basecamp

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"fmt"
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

// Each entry is one file, responses/v2/<key>.entry, holding the ETag, a
// newline, a JSON line of what a cache-only walk reads (the final URL, Link
// and X-Total-Count), and the body. It is written to a uniquely named temporary file and renamed
// into place, so a reader in any process sees a whole entry or none, and two
// writers racing on one key leave one of their entries intact rather than one
// response's ETag beside another's body. That pairing would be persistent: the
// server keeps answering the newer ETag with 304, and the older body is served
// until the resource changes again. (On Windows os.Rename isn't promised to be
// atomic, and a rename that fails just leaves the previous entry in place.)
//
// Before #1030 the ETags lived together in etags.json and the bodies in
// responses/<key>.body, published separately; after it, until the cache
// policy, each entry was responses/<key>.entry, ETag and body. Those files
// read as misses here, and only Clear removes them: an older SDK sharing the
// directory still uses them, and reads any file it knows the name of as its
// own layout, so the new layout must never be written under an old name.

// GetETag returns the cached ETag for a key, or empty string if not found.
func (c *Cache) GetETag(key string) string {
	c.mu.RLock()
	defer c.mu.RUnlock()

	// Only the first line: the body can be tens of megabytes.
	f, err := os.Open(c.entryFile(key)) // #nosec G703 -- cache dir is caller-configured
	if err != nil {
		return ""
	}
	defer func() { _ = f.Close() }()
	line, err := bufio.NewReader(f).ReadString('\n')
	if err != nil || len(line) < 2 {
		return ""
	}
	return line[:len(line)-1]
}

// GetBody returns the cached response body for a key, or nil if not found.
func (c *Cache) GetBody(key string) []byte {
	_, body := c.entry(key)
	return body
}

// entry returns a key's ETag and body, both from one stored response. Both are
// empty when the key has no entry.
func (c *Cache) entry(key string) (etag string, body []byte) {
	if e := c.stored(key); e != nil {
		return e.etag, e.body
	}
	return "", nil
}

// storedEntry is one stored response: its ETag and body, and what a walk
// answered from the store reads (SPEC §13): Link, X-Total-Count and the
// response's final URL.
type storedEntry struct {
	etag string
	body []byte
	meta entryMeta
}

type entryMeta struct {
	Link       string `json:"link,omitempty"`
	TotalCount string `json:"total_count,omitempty"`
	URL        string `json:"url,omitempty"`
}

// stored returns a key's entry, or nil.
func (c *Cache) stored(key string) *storedEntry {
	c.mu.RLock()
	defer c.mu.RUnlock()

	data, err := os.ReadFile(c.entryFile(key)) // #nosec G703 -- cache dir is caller-configured
	if err != nil {
		return nil
	}
	i := bytes.IndexByte(data, '\n')
	if i < 1 {
		return nil
	}
	meta, body, ok := bytes.Cut(data[i+1:], []byte("\n"))
	e := &storedEntry{etag: string(data[:i]), body: body}
	if !ok || json.Unmarshal(meta, &e.meta) != nil {
		return nil
	}
	return e
}

// Set stores a response body and ETag for a key.
func (c *Cache) Set(key string, body []byte, etag string) error {
	return c.set(key, body, etag, entryMeta{})
}

// set stores a response body and ETag for a key, with what a walk reads.
func (c *Cache) set(key string, body []byte, etag string, meta entryMeta) error {
	if etag == "" || strings.ContainsAny(etag, "\r\n") {
		return fmt.Errorf("basecamp: cache: unusable ETag %q", etag)
	}

	c.mu.Lock()
	defer c.mu.Unlock()

	responsesDir := filepath.Dir(c.entryFile(key))
	if err := os.MkdirAll(responsesDir, 0700); err != nil { // #nosec G703 -- cache dir is caller-configured
		return err
	}

	tmp, err := os.CreateTemp(responsesDir, "entry-*.tmp") // 0600; the key may be too long to prefix it
	if err != nil {
		return err
	}
	m, err := json.Marshal(meta)
	if err == nil {
		_, err = tmp.WriteString(etag + "\n" + string(m) + "\n")
	}
	if err == nil {
		_, err = tmp.Write(body)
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

	if err := os.Remove(c.entryFile(key)); err != nil && !os.IsNotExist(err) {
		return err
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
	return filepath.Join(c.dir, "responses", "v2", key+".entry")
}
