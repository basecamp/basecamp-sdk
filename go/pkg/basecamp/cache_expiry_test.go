package basecamp

import (
	"context"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"sync"
	"testing"
	"time"
)

// age makes a cache directory look n days older: every day's directory is
// renamed to n days earlier, and every file in responses/ dated back as far.
func age(t *testing.T, dir string, n int) {
	t.Helper()
	responses := filepath.Join(dir, "responses")
	days, err := os.ReadDir(filepath.Join(responses, "days")) // oldest first, so none is renamed onto another
	if err != nil && !os.IsNotExist(err) {
		t.Fatal(err)
	}
	for _, d := range days {
		day, err := time.Parse(time.DateOnly, d.Name())
		if err != nil {
			t.Fatal(err)
		}
		older := day.AddDate(0, 0, -n).Format(time.DateOnly)
		if err := os.Rename(filepath.Join(responses, "days", d.Name()), filepath.Join(responses, "days", older)); err != nil {
			t.Fatal(err)
		}
	}
	files, err := os.ReadDir(responses)
	if err != nil {
		t.Fatal(err)
	}
	for _, f := range files {
		info, err := f.Info()
		if err != nil {
			t.Fatal(err)
		}
		if then := info.ModTime().AddDate(0, 0, -n); !f.IsDir() {
			if err := os.Chtimes(filepath.Join(responses, f.Name()), then, then); err != nil {
				t.Fatal(err)
			}
		}
	}
}

// storedFiles is every file under dir but the sweep's own, relative to it.
func storedFiles(t *testing.T, dir string) map[string]bool {
	t.Helper()
	files := map[string]bool{}
	err := filepath.WalkDir(dir, func(path string, d os.DirEntry, err error) error {
		if err == nil && !d.IsDir() && d.Name() != "swept" {
			rel, _ := filepath.Rel(dir, path)
			files[filepath.ToSlash(rel)] = true
		}
		return err
	})
	if err != nil {
		t.Fatal(err)
	}
	return files
}

// writeFlat writes a file into responses/ itself, where SDKs from before the
// day directories kept theirs, last written the given number of days ago.
func writeFlat(t *testing.T, dir, name, content string, daysAgo int) {
	t.Helper()
	path := filepath.Join(dir, "responses", name)
	if err := os.MkdirAll(filepath.Dir(path), 0700); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, []byte(content), 0600); err != nil {
		t.Fatal(err)
	}
	then := time.Now().AddDate(0, 0, -daysAgo)
	if err := os.Chtimes(path, then, then); err != nil {
		t.Fatal(err)
	}
}

const flatEntry = "{\"etag\":\"\\\"v\\\"\"}\nbody"

// process stands in for another short process on the directory: a new Cache that
// makes one read, and whatever sweep that read runs.
func process(dir string) {
	c := NewCache(dir)
	c.GetBody("another")
	awaitSweep(c)
}

// awaitSweep returns once no sweep is running, one that outlasted its call
// included.
func awaitSweep(c *Cache) {
	c.sweeping.Lock()
	defer c.sweeping.Unlock()
}

func TestCache_AnEntryGoesOnceUnusedForSevenDays(t *testing.T) {
	dir := t.TempDir()
	if err := NewCache(dir).Set("k", []byte("body"), `"v"`); err != nil {
		t.Fatal(err)
	}

	age(t, dir, 7)
	process(dir)
	if files := storedFiles(t, dir); len(files) != 1 {
		t.Fatalf("files after 7 days = %v, want the entry kept", files)
	}

	age(t, dir, 1)
	process(dir)
	if files := storedFiles(t, dir); len(files) != 0 {
		t.Errorf("files after 8 days = %v, want none", files)
	}
	if _, err := os.Stat(NewCache(dir).dayDir(time.Now(), -8)); !os.IsNotExist(err) {
		t.Errorf("the expired day's directory: %v, want it gone", err)
	}
}

func TestCache_AnEntryInUseStays(t *testing.T) {
	uses := map[string]func(*Cache) bool{
		"GetBody": func(c *Cache) bool { return string(c.GetBody("k")) == "body" },
		"GetETag": func(c *Cache) bool { return c.GetETag("k") == `"v"` },
	}
	for name, used := range uses {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			if err := NewCache(dir).Set("k", []byte("body"), `"v"`); err != nil {
				t.Fatal(err)
			}
			for week := range 4 {
				age(t, dir, 7)
				if !used(NewCache(dir)) {
					t.Fatalf("entry gone in week %d, though used every 7 days", week+1)
				}
				process(dir)
			}
		})
	}
}

func TestETagDoer_AnEntryRevalidatedBy304sStays(t *testing.T) {
	s := newETagServer(t)
	dir := t.TempDir()
	ctx := context.Background()
	list := func() {
		t.Helper()
		cards := etagCardsService(t, s, "token", WithCache(NewCache(dir)))
		if _, err := cards.List(ctx, 7, nil); err != nil {
			t.Fatalf("List: %v", err)
		}
	}

	list()
	s.requests()
	for range 4 {
		age(t, dir, 5)
		list()
		assertStrings(t, "requests", s.requests(), []string{`page1:"page1-v0"`, `page2:"page2-v0"`})
	}

	age(t, dir, 8)
	list()
	assertStrings(t, "requests after 8 idle days", s.requests(), []string{"page1:", "page2:"})
}

func TestETagDoer_AnEntryAnsweringCacheOnlyReadsStays(t *testing.T) {
	s := newETagServer(t)
	dir := t.TempDir()
	list := func(ctx context.Context) error {
		_, err := etagCardsService(t, s, "token", WithCache(NewCache(dir))).List(ctx, 7, nil)
		return err
	}

	if err := list(context.Background()); err != nil {
		t.Fatalf("List: %v", err)
	}
	s.requests()
	for range 4 {
		age(t, dir, 5)
		if err := list(policyCtx(CachePolicyCacheOnly)); err != nil {
			t.Fatalf("cache-only List: %v", err)
		}
	}
	assertStrings(t, "requests", s.requests(), nil)
}

// What earlier SDKs left in responses/ itself goes at the same age, except the
// pre-#1030 layout: its ETags are in one file and its bodies in others.
func TestCache_WhatEarlierSDKsLeftGoesExceptASplitResponse(t *testing.T) {
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, "etags.json"), []byte(`{"split":"\"v\""}`), 0600); err != nil {
		t.Fatal(err)
	}
	long := time.Now().AddDate(-1, 0, 0)
	if err := os.Chtimes(filepath.Join(dir, "etags.json"), long, long); err != nil {
		t.Fatal(err)
	}
	writeFlat(t, dir, "split.body", "body", 365)
	writeFlat(t, dir, "unknown.json", "not ours", 365)
	writeFlat(t, dir, "old.entry2", flatEntry, 8)
	writeFlat(t, dir, "old.entry", "\"v\"\nbody", 8)
	writeFlat(t, dir, "entry-123.tmp", "crashed", 8)
	writeFlat(t, dir, "recent.entry2", flatEntry, 6)
	writeFlat(t, dir, "recent.entry", "\"v\"\nbody", 6)
	writeFlat(t, dir, "entry-456.tmp", "still being written", 0)

	process(dir)

	want := []string{
		"etags.json", "responses/split.body", "responses/unknown.json",
		"responses/recent.entry", "responses/entry-456.tmp",
		"responses/days/" + time.Now().UTC().AddDate(0, 0, -6).Format(time.DateOnly) + "/recent.entry2",
	}
	files := storedFiles(t, dir)
	for _, name := range want {
		if !files[name] {
			t.Errorf("%s is gone, want it kept", name)
		}
		delete(files, name)
	}
	if len(files) != 0 {
		t.Errorf("left %v, want them gone", files)
	}
	if body := NewCache(dir).GetBody("recent"); string(body) != "body" {
		t.Errorf("an earlier SDK's recent entry = %q, want it still read", body)
	}
}

func TestCache_AnEarlierSDKsEntryInUseStays(t *testing.T) {
	dir := t.TempDir()
	writeFlat(t, dir, "k.entry2", flatEntry, 60) // written long ago, and revalidated since for all we know
	for range 2 {
		c := NewCache(dir)
		if body := c.GetBody("k"); string(body) != "body" {
			t.Fatalf("GetBody = %q, want the earlier SDK's entry", body)
		}
		age(t, dir, 7)
	}
}

// An older SDK sharing the directory can store a key this one has stored too. A
// move to the day this one's is in leaves it alone.
func TestCache_AMoveKeepsTheEntryAlreadyThere(t *testing.T) {
	dir := t.TempDir()
	if err := NewCache(dir).Set("k", []byte("newer"), `"v2"`); err != nil {
		t.Fatal(err)
	}
	writeFlat(t, dir, "k.entry2", flatEntry, 0)

	process(dir)

	if etag, body := NewCache(dir).entry("k"); etag != `"v2"` || string(body) != "newer" {
		t.Errorf("entry = (%q, %q), want the one this SDK stored", etag, body)
	}
	if files := storedFiles(t, dir); len(files) != 1 {
		t.Errorf("files = %v, want one entry", files)
	}
}

// Many sweeps too short to finish still get through everything, whatever is
// still in use beside it.
func TestCache_ShortSweepsConverge(t *testing.T) {
	dir := t.TempDir()
	const kept, live, each = 600, 600, 40 // enough to keep to fill a listing's first batches
	for i := range kept {
		writeFlat(t, dir, fmt.Sprintf("kept%d.body", i), "body", 30)
	}
	for i := range live {
		writeFlat(t, dir, fmt.Sprintf("live%d.entry2", i), flatEntry, i%7)
	}
	for i := range each {
		writeFlat(t, dir, fmt.Sprintf("old%d.entry2", i), flatEntry, 30)
		writeFlat(t, dir, fmt.Sprintf("old%d.entry", i), "\"v\"\nbody", 30)
	}
	if err := NewCache(dir).Set("k", []byte("body"), `"v"`); err != nil {
		t.Fatal(err)
	}
	expired := NewCache(dir).dayDir(time.Now(), -10)
	if err := os.MkdirAll(expired, 0700); err != nil {
		t.Fatal(err)
	}
	for i := range each {
		if err := os.WriteFile(filepath.Join(expired, fmt.Sprintf("%d.entry2", i)), []byte(flatEntry), 0600); err != nil {
			t.Fatal(err)
		}
	}

	c := NewCache(dir)
	before := storedFiles(t, dir)
	c.sweep(0)
	taken, after := 0, storedFiles(t, dir)
	for name := range before {
		if !after[name] {
			taken++
		}
	}
	if taken != 1 {
		t.Errorf("a sweep with no time moved or deleted %d files, want one", taken)
	}
	for sweeps := 1; ; sweeps++ {
		if _, err := os.Stat(filepath.Join(c.dayDir(time.Now(), 0), "swept")); err == nil {
			break
		}
		if sweeps > live+4*each {
			t.Fatalf("still sweeping after %d sweeps, with %d files left", sweeps, len(storedFiles(t, dir)))
		}
		c.sweep(0)
	}
	if left := len(storedFiles(t, dir)); left != kept+live+1 {
		t.Errorf("%d files left, want the %d in use or not to be split", left, kept+live+1)
	}
}

// Once a sweep finds nothing to do, later processes that day do not list the
// directory again.
func TestCache_AFinishedSweepIsTheDaysLast(t *testing.T) {
	dir := t.TempDir()
	c := NewCache(dir)
	if err := c.Set("k", []byte("body"), `"v"`); err != nil {
		t.Fatal(err)
	}
	c.sweep(time.Minute)
	writeFlat(t, dir, "old.entry", "\"v\"\nbody", 30)

	process(dir)
	if !storedFiles(t, dir)["responses/old.entry"] {
		t.Error("swept again on the same day")
	}
	age(t, dir, 1)
	process(dir)
	if storedFiles(t, dir)["responses/old.entry"] {
		t.Error("not swept the next day")
	}
}

// One client's calls pay for one sweep between them, finished or not.
func TestCache_SweepsOnceForAllOfAClientsCalls(t *testing.T) {
	dir := t.TempDir()
	c := NewCache(dir)
	writeFlat(t, dir, "old1.entry", "\"v\"\nbody", 30)
	c.GetBody("k")
	c.sweep(0) // waits for one that outlasted the call; has nothing left to do
	_ = os.Remove(filepath.Join(c.dayDir(time.Now(), 0), "swept"))
	writeFlat(t, dir, "old2.entry", "\"v\"\nbody", 30)
	c.GetBody("k")
	if files := storedFiles(t, dir); files["responses/old1.entry"] || !files["responses/old2.entry"] {
		t.Errorf("files = %v, want the first read alone to sweep", files)
	}
}

// One file operation can block for longer than a sweep's budget. The call that
// started the sweep goes on without it.
func TestCache_ACallDoesNotWaitForAStuckSweep(t *testing.T) {
	dir := t.TempDir()
	c := NewCache(dir)
	if err := c.Set("k", []byte("body"), `"v"`); err != nil {
		t.Fatal(err)
	}
	c.sweeping.Lock()
	defer c.sweeping.Unlock()
	// With nothing left to sweep, the one let go here writes nothing into the
	// directory while the test deletes it.
	defer func() { _ = os.RemoveAll(filepath.Join(dir, "responses")) }()
	body := make(chan []byte, 1)
	go func() { body <- c.GetBody("k") }()
	select {
	case got := <-body:
		if string(got) != "body" {
			t.Errorf("GetBody = %q, want the entry", got)
		}
	case <-time.After(10 * time.Second):
		t.Error("GetBody is still waiting for the sweep")
	}
}

func TestCache_ADayNamedByAWrongClockGoes(t *testing.T) {
	dir := t.TempDir()
	c := NewCache(dir)
	if err := c.Set("k", []byte("body"), `"v"`); err != nil {
		t.Fatal(err)
	}
	tomorrow, future := c.dayDir(time.Now(), 1), c.dayDir(time.Now(), 400)
	for _, d := range []string{tomorrow, future} {
		if err := os.MkdirAll(d, 0700); err != nil {
			t.Fatal(err)
		}
	}
	process(dir)
	if _, err := os.Stat(future); !os.IsNotExist(err) {
		t.Errorf("a directory 400 days ahead: %v, want it gone", err)
	}
	if _, err := os.Stat(tomorrow); err != nil {
		t.Errorf("tomorrow's directory: %v, want it kept for a process past midnight", err)
	}
}

func TestCache_RemovalReachesEveryDay(t *testing.T) {
	removals := map[string]func(*Cache) error{
		"Invalidate": func(c *Cache) error { return c.Invalidate("k") },
		"remove":     func(c *Cache) error { c.remove("k"); return nil },
	}
	for name, remove := range removals {
		t.Run(name, func(t *testing.T) {
			dir := t.TempDir()
			writeFlat(t, dir, "k.entry2", flatEntry, 0)
			c := NewCache(dir)
			for range 3 { // a copy a day, as a failed move leaves
				if err := c.Set("k", []byte("body"), `"v"`); err != nil {
					t.Fatal(err)
				}
				age(t, dir, 1)
			}
			if err := remove(c); err != nil {
				t.Fatal(err)
			}
			if files := storedFiles(t, dir); len(files) != 0 {
				t.Errorf("left %v", files)
			}
		})
	}
}

func TestCache_TheNewestOfSeveralDaysIsRead(t *testing.T) {
	dir := t.TempDir()
	c := NewCache(dir)
	for _, v := range []string{"older", "newer"} {
		if err := c.Set("k", []byte(v), `"v"`); err != nil {
			t.Fatal(err)
		}
		age(t, dir, 1)
	}
	if body := c.GetBody("k"); string(body) != "newer" {
		t.Errorf("GetBody = %q, want the newer entry", body)
	}
}

func TestETagDoer_ASweepThatCannotDeleteFailsNoCall(t *testing.T) {
	if runtime.GOOS == "windows" || os.Geteuid() == 0 {
		t.Skip("needs a directory this user can't write")
	}
	s := newETagServer(t)
	dir := t.TempDir()
	list := func() {
		t.Helper()
		cards := etagCardsService(t, s, "token", WithCache(NewCache(dir)))
		again, err := cards.List(context.Background(), 7, nil)
		assertStrings(t, "list", cardTitles(t, again, err), []string{"one v0", "two v0", "three v0"})
	}
	list()
	s.requests()
	lock := func(path string, mode os.FileMode) {
		t.Helper()
		if err := os.Chmod(path, mode); err != nil {
			t.Fatal(err)
		}
	}

	// An expired day that can't be deleted.
	c := NewCache(dir)
	if err := c.Set("k", []byte("body"), `"v"`); err != nil {
		t.Fatal(err)
	}
	stuck := c.dayDir(time.Now(), -30)
	if err := os.Rename(c.dayDir(time.Now(), 0), stuck); err != nil {
		t.Fatal(err)
	}
	lock(stuck, 0500)
	t.Cleanup(func() { _ = os.Chmod(stuck, 0700) }) // #nosec G302 -- a directory
	list()
	assertStrings(t, "requests", s.requests(), []string{"page1:", "page2:"})
	list()
	assertStrings(t, "requests", s.requests(), []string{`page1:"page1-v0"`, `page2:"page2-v0"`})
	if files, err := os.ReadDir(stuck); err != nil || len(files) == 0 {
		t.Fatalf("the locked directory holds %v, %v: nothing failed to be deleted", files, err)
	}
	lock(stuck, 0700)

	// A cache that can only be read: yesterday's entries are used where they are.
	age(t, dir, 1)
	responses := filepath.Join(dir, "responses")
	lock(filepath.Join(responses, "days"), 0500)
	t.Cleanup(func() { _ = os.Chmod(filepath.Join(responses, "days"), 0700) }) // #nosec G302 -- a directory
	list()
	assertStrings(t, "requests", s.requests(), []string{`page1:"page1-v0"`, `page2:"page2-v0"`})
}

// Two Cache values on one directory share no lock, only files, as two
// processes do. An entry in use is found on every read, whole, while both
// move entries to today and sweep.
func TestCache_SharedDirectoryNeverLosesAnEntryInUse(t *testing.T) {
	if runtime.GOOS == "windows" {
		t.Skip("a reader's open handle can make a move fail")
	}
	dir := t.TempDir()
	const keys, rounds = 20, 30
	for i := range keys {
		if i%2 == 0 {
			writeFlat(t, dir, fmt.Sprintf("k%d.entry2", i), flatEntry, 3)
		} else if err := NewCache(dir).Set(fmt.Sprintf("k%d", i), []byte("body"), `"v"`); err != nil {
			t.Fatal(err)
		}
	}

	for round := range rounds {
		age(t, dir, 1)
		for i := range 20 {
			writeFlat(t, dir, fmt.Sprintf("old%d.entry", i), "\"v\"\nbody", 30)
		}
		var wg sync.WaitGroup
		caches := []*Cache{NewCache(dir), NewCache(dir)}
		for _, c := range caches {
			for range 2 {
				wg.Add(1)
				go func() {
					defer wg.Done()
					for i := range keys {
						key := fmt.Sprintf("k%d", i)
						if etag, body := c.entry(key); etag != `"v"` || string(body) != "body" {
							t.Errorf("round %d: %s = (%q, %q), want its entry", round, key, etag, body)
						}
						if i%5 == round%5 {
							if err := c.Set(key, []byte("body"), `"v"`); err != nil {
								t.Errorf("Set: %v", err)
							}
						}
					}
				}()
			}
		}
		wg.Wait()
		for _, c := range caches {
			awaitSweep(c)
		}
	}
}
