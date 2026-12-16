package basecamp

import (
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
)

func TestCache_SetAndGetETag(t *testing.T) {
	c := NewCache(t.TempDir())
	key := c.Key("https://example.com/todos", "123", "token")

	if err := c.Set(key, []byte(`{"ok":true}`), `"abc123"`); err != nil {
		t.Fatalf("Set: %v", err)
	}

	got := c.GetETag(key)
	if got != `"abc123"` {
		t.Errorf("GetETag = %q, want %q", got, `"abc123"`)
	}
}

func TestCache_GetETag_Miss(t *testing.T) {
	c := NewCache(t.TempDir())
	if got := c.GetETag("nonexistent"); got != "" {
		t.Errorf("GetETag miss = %q, want empty", got)
	}
}

func TestCache_GetBody(t *testing.T) {
	c := NewCache(t.TempDir())
	key := "test-key"
	body := []byte(`[{"id":1}]`)

	if err := c.Set(key, body, `"etag"`); err != nil {
		t.Fatalf("Set: %v", err)
	}

	got := c.GetBody(key)
	if string(got) != string(body) {
		t.Errorf("GetBody = %q, want %q", got, body)
	}
}

func TestCache_GetBody_Miss(t *testing.T) {
	c := NewCache(t.TempDir())
	if got := c.GetBody("nonexistent"); got != nil {
		t.Errorf("GetBody miss = %v, want nil", got)
	}
}

func TestCache_Clear(t *testing.T) {
	c := NewCache(t.TempDir())
	key := "clear-key"

	if err := c.Set(key, []byte("data"), `"e"`); err != nil {
		t.Fatalf("Set: %v", err)
	}
	if err := c.Clear(); err != nil {
		t.Fatalf("Clear: %v", err)
	}

	if got := c.GetETag(key); got != "" {
		t.Errorf("GetETag after Clear = %q, want empty", got)
	}
	if got := c.GetBody(key); got != nil {
		t.Errorf("GetBody after Clear = %v, want nil", got)
	}
}

func TestCache_Invalidate(t *testing.T) {
	c := NewCache(t.TempDir())
	k1 := "key-1"
	k2 := "key-2"

	_ = c.Set(k1, []byte("body1"), `"e1"`)
	_ = c.Set(k2, []byte("body2"), `"e2"`)

	if err := c.Invalidate(k1); err != nil {
		t.Fatalf("Invalidate: %v", err)
	}

	if got := c.GetETag(k1); got != "" {
		t.Errorf("GetETag invalidated = %q, want empty", got)
	}
	if got := c.GetBody(k1); got != nil {
		t.Errorf("GetBody invalidated = %v, want nil", got)
	}

	// k2 should still be present
	if got := c.GetETag(k2); got != `"e2"` {
		t.Errorf("GetETag k2 = %q, want %q", got, `"e2"`)
	}
}

func TestCache_NamespaceSeparation(t *testing.T) {
	c := NewCache(t.TempDir())

	k1 := c.Key("https://example.com/todos", "acct1", "tokenA")
	k2 := c.Key("https://example.com/todos", "acct2", "tokenA")
	k3 := c.Key("https://example.com/todos", "acct1", "tokenB")

	if k1 == k2 {
		t.Error("different accounts should produce different keys")
	}
	if k1 == k3 {
		t.Error("different tokens should produce different keys")
	}
}

func TestCache_ConcurrentSetAndGet(t *testing.T) {
	c := NewCache(t.TempDir())
	var wg sync.WaitGroup

	for range 20 {
		wg.Add(2)
		key := "concurrent-key"
		body := []byte("body")
		etag := `"e"`

		go func() {
			defer wg.Done()
			_ = c.Set(key, body, etag)
		}()

		go func() {
			defer wg.Done()
			_ = c.GetETag(key)
			_ = c.GetBody(key)
		}()
	}

	wg.Wait()
}

func TestCache_CorruptedEntry(t *testing.T) {
	dir := t.TempDir()
	c := NewCache(dir)

	// An entry with no header line, or one that isn't the JSON header, is a
	// miss, not a body
	if err := os.MkdirAll(filepath.Join(dir, "responses"), 0700); err != nil {
		t.Fatal(err)
	}
	for _, corrupt := range []string{"NO NEWLINE", "\"etag\"\nbody", "{\"link\":\"<x>\"}\nbody"} {
		if err := os.WriteFile(filepath.Join(dir, "responses", "any-key.entry2"), []byte(corrupt), 0600); err != nil {
			t.Fatalf("writing corrupted file: %v", err)
		}
		if etag, body := c.GetETag("any-key"), c.GetBody("any-key"); etag != "" || body != nil {
			t.Errorf("corrupted entry %q = (%q, %q), want a miss", corrupt, etag, body)
		}
	}
	// An ETag and body without the walk line is a miss too, not a body.
	if err := os.WriteFile(c.entryFile("any-key"), []byte("\"e\"\n{}"), 0600); err != nil {
		t.Fatal(err)
	}
	if body := c.GetBody("any-key"); body != nil {
		t.Errorf("entry without its walk line read as body %q", body)
	}

	// Set should overwrite the corrupted file
	if err := c.Set("any-key", []byte("body"), `"fresh"`); err != nil {
		t.Fatalf("Set after corruption: %v", err)
	}
	if got := c.GetETag("any-key"); got != `"fresh"` {
		t.Errorf("GetETag after fix = %q, want %q", got, `"fresh"`)
	}
}

func TestCache_SetRefusesAnETagThatCantBeStored(t *testing.T) {
	c := NewCache(t.TempDir())
	for _, etag := range []string{"", "\"a\nb\"", "\"a\rb\""} {
		if err := c.Set("k", []byte("body"), etag); err == nil {
			t.Errorf("Set with ETag %q succeeded, want an error", etag)
		}
	}
}

func TestCache_ReadsTheOldLayoutAsAMiss(t *testing.T) {
	dir := t.TempDir()
	if err := os.MkdirAll(filepath.Join(dir, "responses"), 0700); err != nil {
		t.Fatal(err)
	}
	_ = os.WriteFile(filepath.Join(dir, "etags.json"), []byte(`{"k":"\"old\""}`), 0600)
	_ = os.WriteFile(filepath.Join(dir, "responses", "k.body"), []byte("old body"), 0600)

	c := NewCache(dir)
	if etag, body := c.entry("k"); etag != "" || body != nil {
		t.Errorf("old layout = (%q, %q), want a miss", etag, body)
	}
	if err := c.Set("k", []byte("new body"), `"new"`); err != nil {
		t.Fatal(err)
	}
	if err := c.Invalidate("k"); err != nil {
		t.Fatal(err)
	}

	// An older SDK sharing the directory still reads the old layout, so only
	// Clear touches it.
	if body, err := os.ReadFile(filepath.Join(dir, "responses", "k.body")); err != nil || string(body) != "old body" {
		t.Errorf("old layout's body = %q, %v; want it untouched", body, err)
	}
	if index, err := os.ReadFile(filepath.Join(dir, "etags.json")); err != nil || !strings.Contains(string(index), "old") {
		t.Errorf("old layout's etags.json = %q, %v; want it untouched", index, err)
	}

	if err := c.Clear(); err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"etags.json", "responses"} {
		if _, err := os.Stat(filepath.Join(dir, name)); !os.IsNotExist(err) {
			t.Errorf("Clear left %s: %v", name, err)
		}
	}
}

func TestCache_AcceptsKeysTooLongToPrefixATemporaryFile(t *testing.T) {
	c := NewCache(t.TempDir())
	key := strings.Repeat("k", 248) // key+".entry2" fits in 255 bytes; key plus a random temp suffix would not
	if err := c.Set(key, []byte("body"), `"v"`); err != nil {
		t.Fatalf("Set: %v", err)
	}
	if got := c.GetBody(key); string(got) != "body" {
		t.Errorf("GetBody = %q, want %q", got, "body")
	}
}

// Page headers live in a file an SDK from #1030 on never reads, so it can't
// take the header line for its ETag, and that SDK's own entries read as
// misses here, since they carry no page headers for a 304 to restore.
func TestCache_StoresPageHeadersWhereOlderSDKsDontLook(t *testing.T) {
	dir := t.TempDir()
	c := NewCache(dir)
	legacy := filepath.Join(dir, "responses", "k.entry")

	if err := c.put("k", cacheEntry{etag: `"v1"`, body: []byte("[1]"), link: `<https://x/p?page=2>; rel="next"`, totalCount: "9"}); err != nil {
		t.Fatalf("put: %v", err)
	}
	if _, err := os.Stat(legacy); !os.IsNotExist(err) {
		t.Errorf("put wrote the older layout's %s: %v", legacy, err)
	}
	got := c.load("k")
	if got == nil || got.etag != `"v1"` || string(got.body) != "[1]" || got.link != `<https://x/p?page=2>; rel="next"` || got.totalCount != "9" {
		t.Fatalf("load = %+v, want the stored entry", got)
	}
	if etag, body := c.GetETag("k"), c.GetBody("k"); etag != `"v1"` || string(body) != "[1]" {
		t.Errorf("GetETag, GetBody = %q, %q", etag, body)
	}

	// An older SDK's entry for another key is a miss here.
	if err := os.WriteFile(filepath.Join(dir, "responses", "old.entry"), []byte("\"old\"\nold body"), 0600); err != nil {
		t.Fatal(err)
	}
	if got := c.load("old"); got != nil {
		t.Errorf("older SDK's entry = %+v, want a miss", got)
	}

	// Invalidate removes both layouts' entries for the key.
	if err := os.WriteFile(legacy, []byte("\"old\"\nold body"), 0600); err != nil {
		t.Fatal(err)
	}
	if err := c.Invalidate("k"); err != nil {
		t.Fatalf("Invalidate: %v", err)
	}
	for _, name := range []string{legacy, filepath.Join(dir, "responses", "k.entry2")} {
		if _, err := os.Stat(name); !os.IsNotExist(err) {
			t.Errorf("Invalidate left %s: %v", name, err)
		}
	}
}

// A 304's merge is stored back only over the entry it revalidated: a response
// stored meanwhile is newer, and the merge would pair its ETag with our body.
func TestCache_RevalidatedNeverOverwritesANewerEntry(t *testing.T) {
	c := NewCache(t.TempDir())
	old := cacheEntry{etag: `"v1"`, body: []byte("old"), link: "<a>; rel=\"next\""}
	if err := c.put("k", cacheEntry{etag: `"v2"`, body: []byte("new")}); err != nil {
		t.Fatal(err)
	}

	headers := c.revalidated("k", &old, http.Header{"Link": {"<b>; rel=\"next\""}})
	if got := headers.Get("Link"); got != "<b>; rel=\"next\"" {
		t.Errorf("Link = %q, want the 304's own", got)
	}
	if got := c.load("k"); got == nil || got.etag != `"v2"` || string(got.body) != "new" || got.link != "" {
		t.Errorf("entry after a stale revalidation = %+v, want the newer one untouched", got)
	}
}

// A 304 that lands after a 403 removed its entry, and after a newer 200
// stored the page again, refreshes nothing: the removal stands, and the newer
// entry is not the one it validated.
func TestCache_RevalidatedAfterARemovalNeverResurrectsOrOverwrites(t *testing.T) {
	c := NewCache(t.TempDir())
	old := cacheEntry{etag: `"v1"`, body: []byte("old"), link: "<a>; rel=\"next\""}
	if err := c.put("page", old); err != nil {
		t.Fatal(err)
	}
	if err := c.Invalidate("page"); err != nil {
		t.Fatal(err)
	}

	c.revalidated("page", &old, http.Header{"Link": {"<b>; rel=\"next\""}})
	if got := c.load("page"); got != nil {
		t.Errorf("entry after a 304 that followed a removal = %+v, want none", got)
	}

	if err := c.put("page", cacheEntry{etag: `"v2"`, body: []byte("new")}); err != nil {
		t.Fatal(err)
	}
	c.revalidated("page", &old, http.Header{"Link": {"<b>; rel=\"next\""}})
	if got := c.load("page"); got == nil || got.etag != `"v2"` || string(got.body) != "new" || got.link != "" {
		t.Errorf("entry after a 304 that followed a removal and a newer 200 = %+v, want the newer one untouched", got)
	}
}

// A concurrent response stored under the same ETag with different page
// headers is newer than a late 304's merge of the entry it revalidated, so
// the merge does not replace it.
func TestCache_RevalidatedNeverOverwritesANewerEntryWithTheSameETag(t *testing.T) {
	c := NewCache(t.TempDir())
	old := cacheEntry{etag: `"v1"`, body: []byte("[]"), link: "<a>; rel=\"next\"", totalCount: "5"}
	newer := cacheEntry{etag: `"v1"`, body: []byte("[]"), link: "<c>; rel=\"next\"", totalCount: "6"}
	if err := c.put("k", newer); err != nil {
		t.Fatal(err)
	}

	headers := c.revalidated("k", &old, http.Header{"Link": {"<b>; rel=\"next\""}})
	if got := headers.Get("Link"); got != "<b>; rel=\"next\"" {
		t.Errorf("Link = %q, want the 304's own", got)
	}
	if got := c.load("k"); got == nil || got.link != newer.link || got.totalCount != newer.totalCount {
		t.Errorf("entry after a late revalidation = %+v, want the newer one untouched", got)
	}
}

// A bare 304 restores the Link a page read saw on the 200 (the first field),
// not a join of every field, so a page is no more resumable revalidated than
// fresh.
func TestCache_A304RestoresTheLinkFieldThe200WasReadBy(t *testing.T) {
	c := NewCache(t.TempDir())
	fresh := http.Header{}
	fresh.Add("Link", `<https://3.basecampapi.com/1/p.json?page=1>; rel="prev"`)
	fresh.Add("Link", `<https://3.basecampapi.com/1/p.json?page=3>; rel="next"`)
	if err := c.put("k", cachedPageHeaders(cacheEntry{etag: `"v1"`, body: []byte("[]")}, fresh)); err != nil {
		t.Fatalf("put: %v", err)
	}

	restored := c.revalidated("k", c.load("k"), http.Header{"Etag": {`"v1"`}})

	if got, want := restored.Get("Link"), fresh.Get("Link"); got != want {
		t.Errorf("Link after a bare 304 = %q, want the 200's %q", got, want)
	}
}
