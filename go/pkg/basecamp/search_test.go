package basecamp

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

func searchFixturesDir() string {
	return filepath.Join("..", "..", "..", "spec", "fixtures", "search")
}

func loadSearchFixture(t *testing.T, name string) []byte {
	t.Helper()
	path := filepath.Join(searchFixturesDir(), name)
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func TestSearchResult_UnmarshalResults(t *testing.T) {
	data := loadSearchFixture(t, "results.json")

	var results []SearchResult
	if err := json.Unmarshal(data, &results); err != nil {
		t.Fatalf("failed to unmarshal results.json: %v", err)
	}

	if len(results) != 8 {
		t.Errorf("expected 8 results, got %d", len(results))
	}

	// bubble_up_url rides the polymorphic search projection: Todolists are
	// searchable and api_search_result_template_path falls through to
	// todolists/todolist, which passes bubbleupable: true. Every other result
	// type omits the key.
	for _, r := range results {
		if r.Type == "Todolist" {
			if r.BubbleUpURL == "" {
				t.Errorf("Todolist result %d: expected BubbleUpURL to be set", r.ID)
			}
		} else if r.BubbleUpURL != "" {
			t.Errorf("%s result %d: expected no BubbleUpURL, got %q", r.Type, r.ID, r.BubbleUpURL)
		}
	}

	// Verify first result (Message)
	r1 := results[0]
	if r1.ID != 1069479351 {
		t.Errorf("expected ID 1069479351, got %d", r1.ID)
	}
	if r1.Status != "active" {
		t.Errorf("expected status 'active', got %q", r1.Status)
	}
	if r1.Type != "Message" {
		t.Errorf("expected type 'Message', got %q", r1.Type)
	}
	if r1.Title != "We won Leto!" {
		t.Errorf("expected title 'We won Leto!', got %q", r1.Title)
	}
	if r1.Subject != "We won Leto!" {
		t.Errorf("expected subject 'We won Leto!', got %q", r1.Subject)
	}
	// Content is always present on the wire and always null — the search
	// projection strips the HTML body. A non-nil pointer would mean the
	// projection changed.
	if r1.Content != nil {
		t.Errorf("expected nil Content on a search result, got %q", *r1.Content)
	}
	if r1.Description != nil {
		t.Errorf("expected nil Description on a search result, got %q", *r1.Description)
	}
	if r1.PlainTextContent == "" {
		t.Error("expected PlainTextContent to carry the highlighted excerpt")
	}
	if !strings.Contains(r1.PlainTextContent, `<mark class="circled-text">`) {
		t.Errorf("PlainTextContent is an HTML fragment with highlighted matches, got %q", r1.PlainTextContent)
	}
	if r1.PlainTextDescription != "" {
		t.Errorf("a Message has no description attribute, so PlainTextDescription should be absent, got %q", r1.PlainTextDescription)
	}
	if r1.URL != "https://3.basecampapi.com/195539477/buckets/2085958499/messages/1069479351.json" {
		t.Errorf("unexpected URL: %q", r1.URL)
	}
	if r1.AppURL != "https://3.basecamp.com/195539477/buckets/2085958499/messages/1069479351" {
		t.Errorf("unexpected AppURL: %q", r1.AppURL)
	}

	// Verify parent (message board)
	if r1.Parent == nil {
		t.Fatal("expected Parent to be non-nil")
	}
	if r1.Parent.ID != 1069479338 {
		t.Errorf("expected Parent.ID 1069479338, got %d", r1.Parent.ID)
	}
	if r1.Parent.Title != "Message Board" {
		t.Errorf("expected Parent.Title 'Message Board', got %q", r1.Parent.Title)
	}
	if r1.Parent.Type != "Message::Board" {
		t.Errorf("expected Parent.Type 'Message::Board', got %q", r1.Parent.Type)
	}

	// Verify bucket
	if r1.Bucket == nil {
		t.Fatal("expected Bucket to be non-nil")
	}
	if r1.Bucket.ID != 2085958499 {
		t.Errorf("expected Bucket.ID 2085958499, got %d", r1.Bucket.ID)
	}
	if r1.Bucket.Name != "The Leto Laptop" {
		t.Errorf("expected Bucket.Name 'The Leto Laptop', got %q", r1.Bucket.Name)
	}
	if r1.Bucket.Type != "Project" {
		t.Errorf("expected Bucket.Type 'Project', got %q", r1.Bucket.Type)
	}

	// Verify creator
	if r1.Creator == nil {
		t.Fatal("expected Creator to be non-nil")
	}
	if r1.Creator.ID != 1049715914 {
		t.Errorf("expected Creator.ID 1049715914, got %d", r1.Creator.ID)
	}
	if r1.Creator.Name != "Victor Cooper" {
		t.Errorf("expected Creator.Name 'Victor Cooper', got %q", r1.Creator.Name)
	}

	// Verify second result (Todo)
	r2 := results[1]
	if r2.ID != 1069479400 {
		t.Errorf("expected ID 1069479400, got %d", r2.ID)
	}
	if r2.Type != "Todo" {
		t.Errorf("expected type 'Todo', got %q", r2.Type)
	}
	if r2.Title != "Design specs for Leto display" {
		t.Errorf("expected title 'Design specs for Leto display', got %q", r2.Title)
	}
	if r2.Content != nil {
		t.Errorf("expected nil Content on a search result, got %q", *r2.Content)
	}
	if r2.Description != nil {
		t.Errorf("expected nil Description on a search result, got %q", *r2.Description)
	}
	if !strings.Contains(r2.PlainTextDescription, `<mark class="circled-text">`) {
		t.Errorf("expected a highlighted excerpt in PlainTextDescription, got %q", r2.PlainTextDescription)
	}
	if r2.PlainTextContent != "" {
		t.Errorf("a Todo has no content attribute, so PlainTextContent should be absent, got %q", r2.PlainTextContent)
	}
	if r2.Parent == nil {
		t.Fatal("expected Parent to be non-nil for second result")
	}
	if r2.Parent.Type != "Todolist" {
		t.Errorf("expected Parent.Type 'Todolist', got %q", r2.Parent.Type)
	}
	if r2.Creator == nil {
		t.Fatal("expected Creator to be non-nil for second result")
	}
	if r2.Creator.Name != "Annie Bryan" {
		t.Errorf("expected Creator.Name 'Annie Bryan', got %q", r2.Creator.Name)
	}

	// Verify third result (Comment)
	r3 := results[2]
	if r3.ID != 1069479450 {
		t.Errorf("expected ID 1069479450, got %d", r3.ID)
	}
	if r3.Type != "Comment" {
		t.Errorf("expected type 'Comment', got %q", r3.Type)
	}
	if r3.Content != nil {
		t.Errorf("expected nil Content on a search result, got %q", *r3.Content)
	}
	if !strings.Contains(r3.PlainTextContent, `<mark class="circled-text">`) {
		t.Errorf("expected a highlighted excerpt in PlainTextContent, got %q", r3.PlainTextContent)
	}

	// Verify the four special-branch hits (issue #651).

	// /4 — file-attachment branch: no envelope id/title/type/url/app_url (they
	// stay zero-valued), file keys instead. Width is float-spelled (1920.0) on
	// the wire and must narrow to 1920.
	r5 := results[4]
	if r5.ID != 0 || r5.Title != "" || r5.Type != "" || r5.URL != "" || r5.AppURL != "" {
		t.Errorf("attachment hit: expected zero-valued envelope keys, got id=%d title=%q type=%q url=%q app_url=%q",
			r5.ID, r5.Title, r5.Type, r5.URL, r5.AppURL)
	}
	if r5.Filename != "leto-hero.jpg" || r5.ContentType != "image/jpeg" || r5.ByteSize != 512000 {
		t.Errorf("attachment hit: unexpected file keys: %q %q %d", r5.Filename, r5.ContentType, r5.ByteSize)
	}
	if !r5.Previewable {
		t.Error("attachment hit: expected Previewable true")
	}
	if r5.Width == nil || *r5.Width != 1920 {
		t.Errorf("attachment hit: expected Width 1920 (float-spelled on the wire), got %v", r5.Width)
	}
	if r5.Height == nil || *r5.Height != 1080 {
		t.Errorf("attachment hit: expected Height 1080, got %v", r5.Height)
	}
	if r5.DownloadURL == "" || r5.AppDownloadURL == "" || r5.PreviewURL == "" || r5.ThumbnailURL == "" {
		t.Error("attachment hit: expected all four URLs to be set")
	}
	if r5.Content != nil || r5.Description != nil {
		t.Error("attachment hit: content/description must still be present-and-null")
	}
	if r5.Parent == nil || r5.Parent.Type != "Message" {
		t.Errorf("attachment hit: expected Message parent, got %+v", r5.Parent)
	}

	// /5 — chat upload line: bespoke six-key attachments aggregate that does
	// NOT match RichTextAttachment (no id/sgid/previewable), plus boostable
	// envelope keys.
	r6 := results[5]
	if r6.Type != "Chat::Lines::Upload" {
		t.Errorf("upload-line hit: expected type Chat::Lines::Upload, got %q", r6.Type)
	}
	if r6.BoostsCount != 1 || r6.BoostsURL == "" {
		t.Errorf("upload-line hit: expected boosts envelope keys, got %d %q", r6.BoostsCount, r6.BoostsURL)
	}
	if len(r6.Attachments) != 1 {
		t.Fatalf("upload-line hit: expected 1 attachment, got %d", len(r6.Attachments))
	}
	ua := r6.Attachments[0]
	if ua.Title != "leto-benchmarks.pdf" || ua.URL == "" {
		t.Errorf("upload-line attachment: expected bespoke title/url keys, got %q %q", ua.Title, ua.URL)
	}
	if ua.Filename != "leto-benchmarks.pdf" || ua.ContentType != "application/pdf" || ua.ByteSize != 1048576 || ua.DownloadURL == "" {
		t.Errorf("upload-line attachment: unexpected common keys: %+v", ua)
	}
	if ua.ID != 0 || ua.SGID != "" || ua.Previewable || ua.Width != nil {
		t.Errorf("upload-line attachment: rich-text-variant keys must stay zero-valued, got %+v", ua)
	}

	// /6 — kanban list: list-partial keys over the envelope; color emitted
	// null (collapses to ""), on_hold present.
	r7 := results[6]
	if r7.Type != "Kanban::Column" {
		t.Errorf("kanban hit: expected type Kanban::Column, got %q", r7.Type)
	}
	if r7.SubscriptionURL == "" || r7.Position != 2 {
		t.Errorf("kanban hit: expected envelope subscription_url/position, got %q %d", r7.SubscriptionURL, r7.Position)
	}
	if r7.Color != "" {
		t.Errorf("kanban hit: expected null color to collapse to \"\", got %q", r7.Color)
	}
	if r7.CardsCount != 4 || r7.CommentCount != 1 || r7.CardsURL == "" {
		t.Errorf("kanban hit: unexpected list keys: %d %d %q", r7.CardsCount, r7.CommentCount, r7.CardsURL)
	}
	if len(r7.Subscribers) != 1 || r7.Subscribers[0].Name != "Victor Cooper" {
		t.Errorf("kanban hit: expected 1 subscriber, got %+v", r7.Subscribers)
	}
	if r7.OnHold == nil || r7.OnHold.CardsCount != 0 || r7.OnHold.CardsURL == "" {
		t.Errorf("kanban hit: expected populated on_hold, got %+v", r7.OnHold)
	}

	// /7 — gauge needle: commentable+boostable envelope, needle keys, and the
	// rich-text description companion array surviving the nil-overwrite.
	r8 := results[7]
	if r8.Type != "Gauge::Needle" {
		t.Errorf("needle hit: expected type Gauge::Needle, got %q", r8.Type)
	}
	if r8.CommentsCount != 2 || r8.BoostsCount != 3 || r8.CommentCount != 2 {
		t.Errorf("needle hit: unexpected counts: %d %d %d", r8.CommentsCount, r8.BoostsCount, r8.CommentCount)
	}
	if r8.Color != "green" || r8.Position != 72 {
		t.Errorf("needle hit: expected color green / position 72, got %q %d", r8.Color, r8.Position)
	}
	if r8.Description != nil {
		t.Error("needle hit: description must be nil-overwritten")
	}
	if r8.DescriptionAttachments == nil || len(*r8.DescriptionAttachments) != 1 {
		t.Error("needle hit: expected the description companion array to survive")
	}
	// The generic attachments key repeats the companion array through the
	// same partial, so the rich-text-variant fields are populated.
	if len(r8.Attachments) != 1 || r8.Attachments[0].ID == 0 || r8.Attachments[0].SGID == "" {
		t.Errorf("needle hit: expected rich-text-variant attachments element, got %+v", r8.Attachments)
	}

	// Verify timestamps are parsed. Both are optional (*time.Time), so
	// nil-check before dereferencing.
	if r1.CreatedAt == nil {
		t.Error("expected CreatedAt to be present")
	} else if r1.CreatedAt.IsZero() {
		t.Error("expected CreatedAt to be non-zero")
	}
	if r1.UpdatedAt == nil {
		t.Error("expected UpdatedAt to be present")
	} else if r1.UpdatedAt.IsZero() {
		t.Error("expected UpdatedAt to be non-zero")
	}
}

// TestSearchResult_AttachmentHitRoundTrip pins the branch discriminator
// through a re-marshal: a file-attachment hit is recognizable by the ABSENCE
// of the five envelope keys (id, title, type, url, app_url), so decoding one
// and re-encoding it must not fabricate `"id":0` and empty strings for keys
// the wire never carried. The five are value-typed for compatibility; their
// omitempty tags are what this test guards.
func TestSearchResult_AttachmentHitRoundTrip(t *testing.T) {
	data := loadSearchFixture(t, "results.json")

	var results []SearchResult
	if err := json.Unmarshal(data, &results); err != nil {
		t.Fatalf("failed to unmarshal results.json: %v", err)
	}

	out, err := json.Marshal(results[4]) // the file-attachment hit
	if err != nil {
		t.Fatalf("failed to re-marshal attachment hit: %v", err)
	}
	var obj map[string]any
	if err := json.Unmarshal(out, &obj); err != nil {
		t.Fatalf("failed to parse re-marshaled attachment hit: %v", err)
	}

	for _, key := range []string{"id", "title", "type", "url", "app_url"} {
		if _, ok := obj[key]; ok {
			t.Errorf("re-marshaled attachment hit fabricates %q — absence of this key is the branch discriminator", key)
		}
	}
	// The keys the wire did carry survive the round trip.
	if obj["filename"] != "leto-hero.jpg" {
		t.Errorf("expected filename to round-trip, got %v", obj["filename"])
	}
	// content/description stay present-and-null (required, no omitempty).
	for _, key := range []string{"content", "description"} {
		if v, ok := obj[key]; !ok || v != nil {
			t.Errorf("expected %s to round-trip as present-and-null, got %v (present=%v)", key, v, ok)
		}
	}

	// A generic hit keeps all five on re-marshal — omitempty must not eat
	// real values.
	out0, err := json.Marshal(results[0])
	if err != nil {
		t.Fatalf("failed to re-marshal message hit: %v", err)
	}
	var obj0 map[string]any
	if err := json.Unmarshal(out0, &obj0); err != nil {
		t.Fatalf("failed to parse re-marshaled message hit: %v", err)
	}
	for _, key := range []string{"id", "title", "type", "url", "app_url"} {
		if _, ok := obj0[key]; !ok {
			t.Errorf("re-marshaled message hit lost %q", key)
		}
	}
}

func TestSearchMetadata_Unmarshal(t *testing.T) {
	data := loadSearchFixture(t, "metadata.json")

	var metadata SearchMetadata
	if err := json.Unmarshal(data, &metadata); err != nil {
		t.Fatalf("failed to unmarshal metadata.json: %v", err)
	}

	if len(metadata.RecordingSearchTypes) != 4 {
		t.Fatalf("expected 4 recording search types, got %d", len(metadata.RecordingSearchTypes))
	}
	// The default "everything" option has a null key, preserved as a nil *string
	// (not collapsed to ""), so callers can distinguish it from a real key.
	if got := metadata.RecordingSearchTypes[0]; got.Key != nil || got.Value != "Everything" {
		t.Errorf("expected {Key:nil Value:\"Everything\"}, got %+v", got)
	}
	if got := metadata.RecordingSearchTypes[1]; got.Key == nil || *got.Key != "Kanban::Card" || got.Value != "Card tables" {
		t.Errorf("expected {Key:\"Kanban::Card\" Value:\"Card tables\"}, got %+v", got)
	}

	if len(metadata.FileSearchTypes) != 3 {
		t.Fatalf("expected 3 file search types, got %d", len(metadata.FileSearchTypes))
	}
	if got := metadata.FileSearchTypes[1]; got.Key == nil || *got.Key != "Image" || got.Value != "Images" {
		t.Errorf("expected {Key:\"Image\" Value:\"Images\"}, got %+v", got)
	}

	if metadata.DefaultCreatorLabel != "Anyone" {
		t.Errorf("unexpected default_creator_label: %q", metadata.DefaultCreatorLabel)
	}
	if metadata.DefaultBucketLabel != "All projects" {
		t.Errorf("unexpected default_bucket_label: %q", metadata.DefaultBucketLabel)
	}
	if metadata.DefaultCircleLabel != "All pings" {
		t.Errorf("unexpected default_circle_label: %q", metadata.DefaultCircleLabel)
	}
	if metadata.DefaultFileTypeLabel != "All files" {
		t.Errorf("unexpected default_file_type_label: %q", metadata.DefaultFileTypeLabel)
	}
	if metadata.DefaultTypeLabel != "Everything" {
		t.Errorf("unexpected default_type_label: %q", metadata.DefaultTypeLabel)
	}
}

// TestSearchParams_BracketedArrayWireEncoding drives the generated request
// builder directly (no SearchService) to prove the array filters serialize as
// bracketed repeated keys — bucket_ids[]=1&bucket_ids[]=2 — which is the only
// form Rails' `permit(bucket_ids: [])` accepts. It asserts on the decoded query
// (Go percent-encodes the brackets on the wire; url.Query decodes them back).
func TestSearchParams_BracketedArrayWireEncoding(t *testing.T) {
	params := &generated.SearchParams{
		Q:          "hello",
		BucketIds:  &[]int64{1, 2},
		TypeNames:  &[]string{"Message", "Todo"},
		CreatorIds: &[]int64{7},
	}

	req, err := generated.NewSearchRequest("https://example.test", "195539477", params)
	if err != nil {
		t.Fatalf("NewSearchRequest: %v", err)
	}

	values := req.URL.Query()

	if got := values["bucket_ids[]"]; !reflect.DeepEqual(got, []string{"1", "2"}) {
		t.Errorf("bucket_ids[] = %v, want [1 2]", got)
	}
	if got := values["type_names[]"]; !reflect.DeepEqual(got, []string{"Message", "Todo"}) {
		t.Errorf("type_names[] = %v, want [Message Todo]", got)
	}
	if got := values["creator_ids[]"]; !reflect.DeepEqual(got, []string{"7"}) {
		t.Errorf("creator_ids[] = %v, want [7]", got)
	}
	// Rails drops the bare and double-bracketed forms — assert their absence.
	if _, ok := values["bucket_ids"]; ok {
		t.Errorf("unexpected bare bucket_ids key: %v", values["bucket_ids"])
	}
	if _, ok := values["bucket_ids[][]"]; ok {
		t.Errorf("unexpected double-bracket bucket_ids[][] key")
	}
	if got := values.Get("q"); got != "hello" {
		t.Errorf("q = %q, want hello", got)
	}
}

// TestSearchParams_EmptyArraysOmitted proves the generated request builder
// omits an array filter that is a non-nil pointer to an *empty* slice, rather
// than serializing a bogus bracketed key. A direct generated-client caller can
// set `&generated.SearchParams{BucketIds: &[]int64{}}`; without the len>0 guard
// the builder would emit `bucket_ids[]=`, which Rails' `permit(bucket_ids: [])`
// normalizes into a spurious `[0]` filter. The public SearchService wrapper is
// safe (it sets the pointer only when len>0), but the generated client is the
// lower boundary this test pins.
func TestSearchParams_EmptyArraysOmitted(t *testing.T) {
	params := &generated.SearchParams{
		Q:          "hello",
		TypeNames:  &[]string{},
		BucketIds:  &[]int64{},
		CreatorIds: &[]int64{},
	}

	req, err := generated.NewSearchRequest("https://example.test", "195539477", params)
	if err != nil {
		t.Fatalf("NewSearchRequest: %v", err)
	}
	values := req.URL.Query()

	for _, key := range []string{"type_names[]", "bucket_ids[]", "creator_ids[]"} {
		if _, ok := values[key]; ok {
			t.Errorf("empty array filter %q should be omitted, got %v", key, values[key])
		}
	}
	// The non-array field still serializes.
	if got := values.Get("q"); got != "hello" {
		t.Errorf("q = %q, want hello", got)
	}
}

// TestSearchParams_AllFieldsWireEncoding drives the generated request builder
// with every filter param — arrays, scalars, and the deprecated singulars —
// and asserts each lands on the wire with the right key/value.
func TestSearchParams_AllFieldsWireEncoding(t *testing.T) {
	params := &generated.SearchParams{
		Q:           "hello",
		TypeNames:   &[]string{"Message", "Todo"},
		BucketIds:   &[]int64{1, 2},
		CreatorIds:  &[]int64{7},
		FileType:    ptr("Image"),
		ExcludeChat: ptr(true),
		Since:       ptr("last_30_days"),
		Sort:        ptr("recency"),
		Type:        ptr("Message"),
		BucketId:    ptr(int64(9)),
		CreatorId:   ptr(int64(3)),
	}

	req, err := generated.NewSearchRequest("https://example.test", "195539477", params)
	if err != nil {
		t.Fatalf("NewSearchRequest: %v", err)
	}
	q := req.URL.Query()

	checks := map[string]string{
		"q":            "hello",
		"file_type":    "Image",
		"exclude_chat": "true",
		"since":        "last_30_days",
		"sort":         "recency",
		"type":         "Message",
		"bucket_id":    "9",
		"creator_id":   "3",
	}
	for key, want := range checks {
		if got := q.Get(key); got != want {
			t.Errorf("%s = %q, want %q", key, got, want)
		}
	}
	if got := q["type_names[]"]; !reflect.DeepEqual(got, []string{"Message", "Todo"}) {
		t.Errorf("type_names[] = %v, want [Message Todo]", got)
	}
	if got := q["bucket_ids[]"]; !reflect.DeepEqual(got, []string{"1", "2"}) {
		t.Errorf("bucket_ids[] = %v, want [1 2]", got)
	}
	if got := q["creator_ids[]"]; !reflect.DeepEqual(got, []string{"7"}) {
		t.Errorf("creator_ids[] = %v, want [7]", got)
	}
}

// TestSearchService_Search_AllFilters drives the full public wrapper (not just
// the generated request) with every SearchOptions field and asserts the wire.
func TestSearchService_Search_AllFilters(t *testing.T) {
	fixture := loadSearchFixture(t, "results.json")
	svc := testSearchServer(t, func(w http.ResponseWriter, r *http.Request) {
		q := r.URL.Query()
		checks := map[string]string{
			"q":            "leto",
			"file_type":    "PDF",
			"exclude_chat": "true",
			"since":        "last_7_days",
			"sort":         "recency",
			"type":         "Document",
			"bucket_id":    "42",
			"creator_id":   "5",
		}
		for key, want := range checks {
			if got := q.Get(key); got != want {
				t.Errorf("%s = %q, want %q", key, got, want)
			}
		}
		if got := q["bucket_ids[]"]; !reflect.DeepEqual(got, []string{"1", "2"}) {
			t.Errorf("bucket_ids[] = %v, want [1 2]", got)
		}
		if got := q["type_names[]"]; !reflect.DeepEqual(got, []string{"Message"}) {
			t.Errorf("type_names[] = %v, want [Message]", got)
		}
		if got := q["creator_ids[]"]; !reflect.DeepEqual(got, []string{"7"}) {
			t.Errorf("creator_ids[] = %v, want [7]", got)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	_, err := svc.Search(context.Background(), "leto", &SearchOptions{
		TypeNames:   []string{"Message"},
		BucketIds:   []int64{1, 2},
		CreatorIds:  []int64{7},
		FileType:    "PDF",
		ExcludeChat: true,
		Since:       "last_7_days",
		Sort:        "recency",
		Type:        "Document",
		BucketID:    42,
		CreatorID:   5,
	})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
}

// TestSearchService_Search_OmitsEmptyArrayFilters guards the wrapper against
// leaking empty `bucket_ids[]=` params (which Rails normalizes to a bogus [0]
// filter). Neither a nil-opts search nor a partial-filter search may emit any
// array key that wasn't set.
func TestSearchService_Search_OmitsEmptyArrayFilters(t *testing.T) {
	fixture := loadSearchFixture(t, "results.json")

	// (a) nil opts — no array keys at all.
	svc := testSearchServer(t, func(w http.ResponseWriter, r *http.Request) {
		q := r.URL.Query()
		for _, key := range []string{"type_names[]", "bucket_ids[]", "creator_ids[]"} {
			if q.Has(key) {
				t.Errorf("nil opts: unexpected %s in %q", key, r.URL.RawQuery)
			}
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(fixture)
	})
	if _, err := svc.Search(context.Background(), "leto", nil); err != nil {
		t.Fatalf("nil opts: %v", err)
	}

	// (b) only bucket_ids set — the other two must be absent, no empty entries.
	svc2 := testSearchServer(t, func(w http.ResponseWriter, r *http.Request) {
		q := r.URL.Query()
		if got := q["bucket_ids[]"]; !reflect.DeepEqual(got, []string{"5"}) {
			t.Errorf("bucket_ids[] = %v, want [5]", got)
		}
		if q.Has("type_names[]") || q.Has("creator_ids[]") {
			t.Errorf("unexpected empty array keys in %q", r.URL.RawQuery)
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(fixture)
	})
	if _, err := svc2.Search(context.Background(), "leto", &SearchOptions{BucketIds: []int64{5}}); err != nil {
		t.Fatalf("partial opts: %v", err)
	}
}

func TestSearchOptions_Marshal(t *testing.T) {
	opts := SearchOptions{
		Sort: "recency",
	}

	out, err := json.Marshal(opts)
	if err != nil {
		t.Fatalf("failed to marshal SearchOptions: %v", err)
	}

	var data map[string]any
	if err := json.Unmarshal(out, &data); err != nil {
		t.Fatalf("failed to unmarshal to map: %v", err)
	}

	if data["Sort"] != "recency" {
		t.Errorf("unexpected Sort: %v", data["Sort"])
	}
}

func TestSearchResult_DifferentTypes(t *testing.T) {
	data := loadSearchFixture(t, "results.json")

	var results []SearchResult
	if err := json.Unmarshal(data, &results); err != nil {
		t.Fatalf("failed to unmarshal results.json: %v", err)
	}

	// Collect unique types
	types := make(map[string]bool)
	for _, r := range results {
		types[r.Type] = true
	}

	// Verify we have multiple types
	expectedTypes := []string{"Message", "Todo", "Comment"}
	for _, et := range expectedTypes {
		if !types[et] {
			t.Errorf("expected type %q in results", et)
		}
	}
}

// testSearchServer creates an httptest.Server and a SearchService wired to it.
func testSearchServer(t *testing.T, handler http.HandlerFunc) *SearchService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	token := &StaticTokenProvider{Token: "test-token"}
	client := NewClient(cfg, token)
	account := client.ForAccount("99999")
	return account.Search()
}

func TestSearchService_Search_BestMatchSort(t *testing.T) {
	fixture := loadSearchFixture(t, "results.json")
	svc := testSearchServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" {
			t.Errorf("expected GET, got %s", r.Method)
		}
		if got := r.URL.Query().Get("sort"); got != "best_match" {
			t.Errorf("expected sort=best_match, got %q", got)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	result, err := svc.Search(context.Background(), "leto", &SearchOptions{Sort: "best_match"})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Results) != 8 {
		t.Errorf("expected 8 results, got %d", len(result.Results))
	}

	// End-to-end projection proof: the polymorphic search projection carries a
	// result's rich text companion array through the wire and searchResultFromGenerated.
	// A given result carries only the array matching its type — content_attachments
	// for a Comment/Message, description_attachments for a Todo.
	for _, r := range result.Results {
		// The arrays are optional projection members (*[]RichTextAttachment): the
		// matching type carries a non-nil pointer, the other stays nil (absent).
		switch r.Type {
		case "Comment", "Message":
			if r.ContentAttachments == nil || len(*r.ContentAttachments) == 0 {
				t.Errorf("%s result: expected non-empty ContentAttachments", r.Type)
			}
			if r.DescriptionAttachments != nil {
				t.Errorf("%s result: expected nil DescriptionAttachments, got %v", r.Type, r.DescriptionAttachments)
			}
		case "Todo":
			if r.DescriptionAttachments == nil || len(*r.DescriptionAttachments) == 0 {
				t.Errorf("Todo result: expected non-empty DescriptionAttachments")
			}
			if r.ContentAttachments != nil {
				t.Errorf("Todo result: expected nil ContentAttachments, got %v", r.ContentAttachments)
			}
		}
	}
}

func TestSearchService_Search_NoSort(t *testing.T) {
	fixture := loadSearchFixture(t, "results.json")
	svc := testSearchServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Query().Has("sort") {
			t.Errorf("expected sort to be absent, got %q", r.URL.Query().Get("sort"))
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(200)
		w.Write(fixture)
	})

	_, err := svc.Search(context.Background(), "leto", nil)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
}

func TestSearchService_Search_DoesNotSetContentTypeOnGet(t *testing.T) {
	fixture := loadSearchFixture(t, "results.json")
	svc := testSearchServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet {
			t.Errorf("expected GET, got %s", r.Method)
			http.Error(w, "wrong method", http.StatusBadRequest)
			return
		}
		if got := r.Header.Get("Content-Type"); got != "" {
			t.Errorf("expected no Content-Type for bodyless GET, got %q", got)
		}
		if got := r.Header.Get("Accept"); got != "application/json" {
			t.Errorf("expected Accept application/json, got %q", got)
		}
		if got := r.URL.Query().Get("q"); got != "leto" {
			t.Errorf("expected q=leto, got %q", got)
		}
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write(fixture)
	})

	_, err := svc.Search(context.Background(), "leto", nil)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
}

// A custom range sends since=custom with from and to (BC3 #14236); without
// From/To neither key reaches the wire.
func TestSearchService_Search_CustomDateRange(t *testing.T) {
	fixture := loadSearchFixture(t, "results.json")
	var query url.Values
	svc := testSearchServer(t, func(w http.ResponseWriter, r *http.Request) {
		query = r.URL.Query()
		w.Header().Set("Content-Type", "application/json")
		w.Write(fixture)
	})

	if _, err := svc.Search(context.Background(), "leto", &SearchOptions{Since: "custom", From: "2026-11-01", To: "2026-11-15", Page: 1}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if query.Get("since") != "custom" || query.Get("from") != "2026-11-01" || query.Get("to") != "2026-11-15" {
		t.Errorf("expected since=custom&from=2026-11-01&to=2026-11-15, got %q", query.Encode())
	}

	if _, err := svc.Search(context.Background(), "leto", &SearchOptions{Since: "last_7_days", Page: 1}); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if query.Has("from") || query.Has("to") {
		t.Errorf("expected no from/to without a custom range, got %q", query.Encode())
	}
}

// A kanban-list result carries archived_cards_count (BC3 #14599).
func TestSearchService_Search_KanbanListArchivedCardsCount(t *testing.T) {
	fixture := loadSearchFixture(t, "results.json")
	svc := testSearchServer(t, serveJSON(fixture))
	result, err := svc.Search(context.Background(), "leto", &SearchOptions{Page: 1})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	found := false
	for _, r := range result.Results {
		if r.Type == "Kanban::Column" {
			found = true
			if r.ArchivedCardsCount == nil || *r.ArchivedCardsCount != 2 {
				t.Errorf("expected ArchivedCardsCount 2, got %v", r.ArchivedCardsCount)
			}
		}
	}
	if !found {
		t.Fatalf("fixture has no Kanban::Column result")
	}
}

// A chat-line reply in search carries original with plain_text_content.
func TestSearchService_Search_ChatReplyOriginal(t *testing.T) {
	body := []byte(`[{"id":2,"status":"active","visible_to_clients":false,"created_at":"2026-03-12T16:43:00.000Z","updated_at":"2026-03-12T16:43:00.000Z","title":"Morning!","inherits_status":true,"type":"Chat::Lines::RichText","url":"https://3.basecampapi.com/1/chats/9/lines/2.json","app_url":"https://3.basecamp.com/1/chats/9#__recording_2","content":"<div>Morning!</div>","original_id":1,"original":{"id":1,"status":"active","title":"Hello everyone!","created_at":"2026-03-12T06:49:00.000Z","type":"Chat::Lines::Text","url":"https://3.basecampapi.com/1/chats/9/lines/1.json","app_url":"https://3.basecamp.com/1/chats/9#__recording_1","creator":{"id":7,"name":"Victor Cooper","avatar_url":"https://example.com/a.png"},"content":"Hello everyone!","plain_text_content":"Hello everyone!"}}]`)
	svc := testSearchServer(t, serveJSON(body))
	result, err := svc.Search(context.Background(), "morning", &SearchOptions{Page: 1})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if len(result.Results) != 1 {
		t.Fatalf("expected 1 result, got %d", len(result.Results))
	}
	r := result.Results[0]
	if r.OriginalID != 1 || r.Original == nil || r.Original.PlainTextContent != "Hello everyone!" {
		t.Errorf("expected original with plain_text_content, got %d %+v", r.OriginalID, r.Original)
	}
	if r.Original != nil && (r.Original.Status != RecordingStatusActive || r.Original.Type != RecordingTypeChatLinesText) {
		t.Errorf("expected original active Chat::Lines::Text, got %q %q", r.Original.Status, r.Original.Type)
	}
}

// The generic branch renders each recordable's own partial, so a result also
// carries a schedule entry's bounds, a to-do's or to-do list's completion, a
// folder's counts and its attachments' captions. Each must reach the public
// type, survive a re-marshal, and stay nil on the results that lack it.
func TestSearchResult_RecordableFields(t *testing.T) {
	var results []SearchResult
	if err := json.Unmarshal(loadSearchFixture(t, "recordable_results.json"), &results); err != nil {
		t.Fatalf("failed to unmarshal recordable_results.json: %v", err)
	}
	if len(results) != 6 {
		t.Fatalf("expected 6 results, got %d", len(results))
	}
	allDay, timed, todo, todolist, folder, message := results[0], results[1], results[2], results[3], results[4], results[5]

	if allDay.AllDay == nil || !*allDay.AllDay || allDay.StartsAt == nil || !allDay.StartsAt.DateOnly() || allDay.EndsAt == nil || allDay.EndsAt.Format("2006-01-02") != "2026-12-10" {
		t.Errorf("all-day entry: AllDay=%v StartsAt=%v EndsAt=%v", allDay.AllDay, allDay.StartsAt, allDay.EndsAt)
	}
	if timed.AllDay == nil || *timed.AllDay || timed.StartsAt == nil || timed.StartsAt.DateOnly() || !timed.StartsAt.Equal(time.Date(2026, 12, 9, 15, 0, 0, 0, time.UTC)) {
		t.Errorf("timed entry: AllDay=%v StartsAt=%v", timed.AllDay, timed.StartsAt)
	}
	if todo.Completed == nil || !*todo.Completed || todolist.Completed == nil || *todolist.Completed {
		t.Errorf("Completed: to-do %v, to-do list %v; want true, false", todo.Completed, todolist.Completed)
	}
	if folder.DocumentsCount == nil || *folder.DocumentsCount != 3 || folder.UploadsCount == nil || *folder.UploadsCount != 12 || folder.VaultsCount == nil || *folder.VaultsCount != 0 {
		t.Errorf("folder counts: %v %v %v", folder.DocumentsCount, folder.UploadsCount, folder.VaultsCount)
	}
	if allDay.Summary == nil || *allDay.Summary != "Leto offsite" || todolist.Summary != nil {
		t.Errorf("Summary: entry %v, to-do list %v", allDay.Summary, todolist.Summary)
	}
	if todolist.Name == nil || *todolist.Name != "Leto launch list" || allDay.Name != nil {
		t.Errorf("Name: to-do list %v, entry %v", todolist.Name, allDay.Name)
	}
	if c := message.Attachments[0].Caption; c == nil || *c != "The hinge, exploded" {
		t.Errorf("caption = %v", c)
	}
	if c := message.Attachments[1].Caption; c != nil {
		t.Errorf("a null caption decoded as %q", *c)
	}
	if message.Completed != nil || message.AllDay != nil || message.StartsAt != nil || message.EndsAt != nil || message.DocumentsCount != nil || message.UploadsCount != nil || message.VaultsCount != nil {
		t.Errorf("a message carries none of these fields: %+v", message)
	}

	out, err := json.Marshal(folder)
	if err != nil {
		t.Fatal(err)
	}
	var obj map[string]any
	if err := json.Unmarshal(out, &obj); err != nil {
		t.Fatal(err)
	}
	if obj["vaults_count"] != float64(0) {
		t.Errorf("a folder with no folders in it must keep vaults_count 0, got %v", obj["vaults_count"])
	}
	if _, ok := obj["completed"]; ok {
		t.Error("a folder must not gain a completed key")
	}
}
