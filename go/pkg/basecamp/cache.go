package basecamp

import (
	"bufio"
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"net/http"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"sync"
	"sync/atomic"
	"time"
)

const (
	// cacheDays is how many days an entry is kept after the day it was last
	// used.
	cacheDays = 7

	// sweepBudget is how long a sweep works, and sweepEvery how often one Cache
	// runs one. The call that runs it waits at most twice the budget.
	sweepBudget = 100 * time.Millisecond
	sweepEvery  = time.Hour
)

// Cache provides ETag-based HTTP caching.
type Cache struct {
	dir       string
	mu        sync.RWMutex
	nextSweep atomic.Int64 // Unix nanoseconds
	sweeping  sync.Mutex   // held by a sweep, and by Clear to keep one out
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

// Each entry is one file, responses/days/<day>/<key>.entry2: one line of JSON
// holding the ETag and the page headers a 304 may omit (Link, X-Total-Count), a
// newline, and the body. It is written to a uniquely named temporary file and
// renamed into place, so a reader in any process sees a whole entry or none,
// and two writers racing on one key leave one of their entries intact rather
// than one response's ETag beside another's body, or its Link beside another's
// body. That pairing would be persistent: the server keeps answering the newer
// ETag with 304, and the older body is served until the resource changes again.
// (On Windows os.Rename isn't promised to be atomic, and a rename that fails
// just leaves the previous entry in place.)
//
// <day> is the UTC day the entry was last used: a read moves it into today's
// directory. So a day's directory more than cacheDays old holds only entries
// unused since, and sweep deletes it without looking at a live one.
//
// Older layouts kept every entry in responses/ itself. An .entry2 there is
// this same file from before the day directories, still read. The rest read as
// misses. Before #1030 the ETags lived together in etags.json and the bodies
// in responses/<key>.body, published separately; only Clear removes those,
// since an older SDK sharing the directory still uses them and deleting one
// half would leave it an ETag without its body. From #1030 until page headers
// were stored, an entry was responses/<key>.entry, the ETag line then the
// body, with no headers: read here, a 304 that omits Link would turn the page
// it stands for into a last page. The new name keeps an older SDK from reading
// the JSON line as its ETag; Invalidate and sweep remove a .entry too, which
// is safe because it is one whole file.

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
	f := c.open(key)
	if f == nil {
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

// load returns a key's whole entry, read as one snapshot, or nil. Every request
// the client caches starts here, so this also runs a sweep when one is due:
// after the read, which has by then moved its entry out of the sweep's way.
func (c *Cache) load(key string) *cacheEntry {
	e := c.read(key)
	c.sweepIfDue()
	return e
}

func (c *Cache) read(key string) *cacheEntry {
	c.mu.RLock()
	defer c.mu.RUnlock()

	f := c.open(key)
	if f == nil {
		return nil
	}
	defer func() { _ = f.Close() }()
	var buf bytes.Buffer
	if info, err := f.Stat(); err == nil {
		buf.Grow(int(info.Size()) + bytes.MinRead) // the whole file, and room to find its end
	}
	if _, err := buf.ReadFrom(f); err != nil {
		return nil
	}
	data := buf.Bytes()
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

	name := c.entryFile(key)
	if err := os.MkdirAll(filepath.Dir(name), 0700); err != nil { // #nosec G703 -- cache dir is caller-configured
		return err
	}

	tmp, err := os.CreateTemp(filepath.Dir(name), "entry-*.tmp") // 0600; the key may be too long to prefix it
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
		err = os.Rename(tmp.Name(), name) // #nosec G703 -- cache dir is caller-configured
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
	c.sweeping.Lock()
	defer c.sweeping.Unlock()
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

	return c.removeFiles(append(c.entryFiles(key), c.legacyEntryFile(key)))
}

// remove deletes a key's entry, if it has one.
func (c *Cache) remove(key string) {
	c.mu.Lock()
	defer c.mu.Unlock()
	_ = c.removeFiles(c.entryFiles(key))
}

// removeFiles deletes the files, given newest first, in the opposite order:
// entries only ever move to a newer directory, so one that another process is
// moving meanwhile is still caught.
func (c *Cache) removeFiles(files []string) error {
	var failed error
	for _, name := range slices.Backward(files) {
		if err := os.Remove(name); !gone(err) && failed == nil { // #nosec G703 -- cache dir is caller-configured
			failed = err
		}
	}
	return failed
}

// open opens a key's newest entry, or returns nil. One last used on an earlier
// day is moved into today's directory first; if it can't be moved, it is read
// where it is. The caller holds the lock.
func (c *Cache) open(key string) *os.File {
	files := c.entryFiles(key)
	today := files[0]
	// Newest first, then back again: entries only ever move to a newer
	// directory, so one moved meanwhile, past where this had looked, is met on
	// the way back.
	for i := range 2 * len(files) {
		name := files[min(i, 2*len(files)-1-i)]
		if name != today {
			if _, err := os.Lstat(name); err != nil { // #nosec G703 -- cache dir is caller-configured
				continue
			}
			if moveInto(filepath.Dir(today), name) == nil {
				name = today
			}
		}
		if f, err := os.Open(name); err == nil { // #nosec G703 -- cache dir is caller-configured
			return f
		}
	}
	return nil
}

// entryFile is where a key's entry is written: today's directory.
func (c *Cache) entryFile(key string) string {
	return c.entryFiles(key)[0]
}

// entryFiles is everywhere a key's entry may be, newest first: the directory
// of each day still kept, then responses/, where SDKs without them wrote it.
func (c *Cache) entryFiles(key string) []string {
	files := make([]string, 0, cacheDays+3) // Invalidate appends one more
	now := time.Now()
	for age := range cacheDays + 1 {
		files = append(files, filepath.Join(c.dayDir(now, -age), key+".entry2"))
	}
	return append(files, filepath.Join(c.dir, "responses", key+".entry2"))
}

// dayDir is the directory for the UTC day that many days after t's.
func (c *Cache) dayDir(t time.Time, days int) string {
	return filepath.Join(c.dir, "responses", "days", t.UTC().AddDate(0, 0, days).Format(time.DateOnly))
}

// legacyEntryFile is the entry an SDK from #1030 until page headers were
// stored writes; this one never reads it.
func (c *Cache) legacyEntryFile(key string) string {
	return filepath.Join(c.dir, "responses", key+".entry")
}

// sweepIfDue runs a sweep, unless this Cache ran one within sweepEvery. The
// call goes on without a sweep that far outlasts its budget: a busy disk can
// hold one deletion for seconds, and a sweep looks past any number of files to
// keep for one to delete.
func (c *Cache) sweepIfDue() {
	now, due := time.Now(), c.nextSweep.Load()
	if now.UnixNano() < due || !c.nextSweep.CompareAndSwap(due, now.Add(sweepEvery).UnixNano()) {
		return
	}
	done := make(chan struct{})
	go func() {
		defer close(done)
		c.sweep(sweepBudget)
	}()
	select {
	case <-done:
	case <-time.After(2 * sweepBudget):
	}
}

// sweep deletes what has gone unused, for about the budget, and leaves the rest
// to later sweeps, which any process sharing the directory may run. One that
// finds nothing to do leaves a file saying so in today's directory, and there
// are no more until tomorrow. Errors are dropped, and what can't be deleted is
// tried again on another day. A sweep takes no part in mu, so that no call waits
// for it: it is as safe beside this process's reads and writes as beside
// another's.
func (c *Cache) sweep(budget time.Duration) {
	c.sweeping.Lock()
	defer c.sweeping.Unlock()

	now := time.Now()
	deadline := now.Add(budget)
	responses, today := filepath.Join(c.dir, "responses"), c.dayDir(now, 0)
	swept := filepath.Join(today, "swept")
	if _, err := os.Stat(swept); err == nil { // #nosec G703 -- cache dir is caller-configured
		return
	}
	if _, err := os.Stat(responses); err != nil { // #nosec G703 -- cache dir is caller-configured
		return // nothing cached yet
	}
	if err := os.MkdirAll(today, 0700); err != nil { // #nosec G703 -- cache dir is caller-configured
		return // a cache this process can only read
	}

	// A day ahead is kept, for a process already past midnight. Any later one
	// was named by a clock that has since been set right.
	oldest, newest := c.dayDir(now, -cacheDays), c.dayDir(now, 1)
	expired := func(t time.Time) bool {
		dir := c.dayDir(t, 0)
		return dir < oldest || dir > newest
	}

	// It stops at the deadline, but not before one file is gone: every sweep
	// starts from the same files, so one that stopped among those to keep would
	// leave the rest to a next one that stops there too.
	progress := false
	over := func() bool { return progress && time.Now().After(deadline) }
	take := func(err error) { progress = progress || gone(err) }

	days, _ := os.ReadDir(filepath.Dir(today)) // #nosec G703 -- cache dir is caller-configured
	for _, day := range days {
		if t, err := time.Parse(time.DateOnly, day.Name()); err == nil && expired(t) && !over() {
			dir := c.dayDir(t, 0)
			sweepDir(dir, over, func(e fs.DirEntry) {
				take(os.Remove(filepath.Join(dir, e.Name()))) // #nosec G703 -- cache dir is caller-configured
			})
			_ = os.Remove(dir) // fails while anything is left in it
		}
	}

	// In responses/ itself an entry's age is its file's. One still young enough
	// to keep moves to its day's directory, so that no sweep meets it again;
	// a .entry stays, since only an older SDK sharing the directory reads it.
	sweepDir(responses, over, func(e fs.DirEntry) {
		ext := filepath.Ext(e.Name())
		if e.IsDir() || ext != ".entry2" && ext != ".entry" && (ext != ".tmp" || !strings.HasPrefix(e.Name(), "entry-")) {
			return
		}
		name := filepath.Join(responses, e.Name())
		info, err := e.Info()
		switch {
		case err != nil:
			take(err)
		case expired(info.ModTime()):
			take(os.Remove(name)) // #nosec G703 -- cache dir is caller-configured
		case ext == ".entry2":
			take(moveInto(c.dayDir(info.ModTime(), 0), name))
		}
	})

	// A sweep that did something isn't the day's last, even if it reached the
	// end: removing files from a directory while listing it can make the listing
	// skip others.
	if !progress {
		_ = os.WriteFile(swept, nil, 0600) // #nosec G703 -- cache dir is caller-configured
	}
}

// sweepDir passes a directory's files to sweep, one at a time, until the sweep
// is over.
func sweepDir(dir string, over func() bool, sweep func(fs.DirEntry)) {
	f, err := os.Open(dir) // #nosec G703 -- cache dir is caller-configured
	if err != nil {
		return
	}
	defer func() { _ = f.Close() }()
	for err == nil {
		var batch []fs.DirEntry
		batch, err = f.ReadDir(256)
		for _, e := range batch {
			if over() {
				return
			}
			sweep(e)
		}
	}
}

// moveInto moves a file into a directory, under the same name, or deletes it if
// the directory has one: that is the one reads already find first. (Another
// process can still store one between this look and the rename. It is then lost
// to the older entry, which is whole, and the next revalidation replaces it.)
func moveInto(dir, name string) error {
	if err := os.MkdirAll(dir, 0700); err != nil { // #nosec G703 -- cache dir is caller-configured
		return err
	}
	to := filepath.Join(dir, filepath.Base(name))
	if _, err := os.Lstat(to); err == nil { // #nosec G703 -- cache dir is caller-configured
		return os.Remove(name) // #nosec G703 -- cache dir is caller-configured
	}
	return os.Rename(name, to) // #nosec G703 -- cache dir is caller-configured
}

// gone reports whether the file an operation was to delete or move is no
// longer there, whoever took it.
func gone(err error) bool {
	return err == nil || errors.Is(err, fs.ErrNotExist)
}
