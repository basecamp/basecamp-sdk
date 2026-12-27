package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
)

// Fields BC3 serves on chat lines, comments and Docs & Files items, read
// through each service so the wrapper mappings are covered too.

func readsFixture(t *testing.T, name string) []byte {
	t.Helper()
	data, err := os.ReadFile(filepath.Join("..", "..", "..", "spec", "fixtures", name))
	if err != nil {
		t.Fatal(err)
	}
	return data
}

func readsAccount(t *testing.T, body []byte) *AccountClient {
	t.Helper()
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_, _ = w.Write(body)
	}))
	t.Cleanup(server.Close)
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	return NewClient(cfg, &StaticTokenProvider{Token: "test-token"}).ForAccount("99999")
}

// editedFixture applies edit to a fixture's decoded JSON and encodes it again.
func editedFixture[T any](t *testing.T, name string, edit func(T)) []byte {
	t.Helper()
	var v T
	if err := json.Unmarshal(readsFixture(t, name), &v); err != nil {
		t.Fatal(err)
	}
	edit(v)
	out, err := json.Marshal(v)
	if err != nil {
		t.Fatal(err)
	}
	return out
}

func TestComments_ListCarriesBoostsAndReplies(t *testing.T) {
	// title and type are optional, and BC3 sent neither before #15104.
	withoutTitleAndType := editedFixture(t, "comments/replies_list.json", func(v []map[string]any) {
		original := v[1]["original"].(map[string]any)
		delete(original, "title")
		delete(original, "type")
	})
	for _, tc := range []struct {
		name  string
		body  []byte
		title string
		typ   RecordingType
	}{
		{"as served", readsFixture(t, "comments/replies_list.json"), "Re: We won Leto!", "Comment"},
		{"without title and type", withoutTitleAndType, "", ""},
	} {
		t.Run(tc.name, func(t *testing.T) {
			result, err := readsAccount(t, tc.body).Comments().List(context.Background(), 1, nil)
			if err != nil {
				t.Fatal(err)
			}
			if len(result.Comments) != 3 {
				t.Fatalf("got %d comments, want 3", len(result.Comments))
			}
			boosted, reply, orphan := result.Comments[0], result.Comments[1], result.Comments[2]

			if len(boosted.Boosts) != 2 || boosted.Boosts[0].Booster == nil || boosted.Boosts[0].Booster.Name != "Victor Cooper" {
				t.Errorf("Boosts = %+v", boosted.Boosts)
			}
			if boosted.OriginalID != 0 || boosted.Excerpt != "" || boosted.Original != nil {
				t.Errorf("a comment that is not a reply has an original: %+v", boosted)
			}
			if reply.Boosts == nil || len(reply.Boosts) != 0 {
				t.Errorf("Boosts = %#v, want an empty list", reply.Boosts)
			}
			if reply.OriginalID != boosted.ID || reply.Excerpt != "Super excited to get going!" {
				t.Errorf("OriginalID = %d, Excerpt = %q", reply.OriginalID, reply.Excerpt)
			}
			original := reply.Original
			if original == nil {
				t.Fatal("Original is nil")
			}
			if original.ID != boosted.ID || original.Status != "active" || !original.CreatedAt.Equal(boosted.CreatedAt) ||
				original.URL != boosted.URL || original.AppURL != boosted.AppURL || original.Content != boosted.Content {
				t.Errorf("Original = %+v, want the quoted comment's fields", original)
			}
			if original.Creator == nil || original.Creator.Name != boosted.Creator.Name || original.Creator.AvatarURL == "" {
				t.Errorf("Original.Creator = %+v", original.Creator)
			}
			if original.Title != tc.title || original.Type != tc.typ {
				t.Errorf("Original.Title = %q, Type = %q, want %q, %q", original.Title, original.Type, tc.title, tc.typ)
			}
			if len(original.ContentAttachments) != 1 {
				t.Errorf("Original.ContentAttachments = %+v", original.ContentAttachments)
			}
			if orphan.OriginalID != 1069479370 || orphan.Excerpt != "Great job" || orphan.Original != nil {
				t.Errorf("reply to a deleted comment: OriginalID=%d Excerpt=%q Original=%+v", orphan.OriginalID, orphan.Excerpt, orphan.Original)
			}
		})
	}
}

func TestComments_GetWithoutBoostsOrOriginal(t *testing.T) {
	comment, err := readsAccount(t, readsFixture(t, "comments/get.json")).Comments().Get(context.Background(), 1)
	if err != nil {
		t.Fatal(err)
	}
	if comment.Boosts != nil || comment.OriginalID != 0 || comment.Excerpt != "" || comment.Original != nil {
		t.Errorf("got %+v", comment)
	}
	out, err := json.Marshal(comment)
	if err != nil {
		t.Fatal(err)
	}
	var keys map[string]any
	if err := json.Unmarshal(out, &keys); err != nil {
		t.Fatal(err)
	}
	for _, key := range []string{"boosts", "original_id", "excerpt", "original"} {
		if _, ok := keys[key]; ok {
			t.Errorf("a comment sent without %s must not gain it", key)
		}
	}
}

func TestCampfires_LinesCarryUUIDAndFileFields(t *testing.T) {
	result, err := readsAccount(t, readsFixture(t, "campfires/gallery_lines.json")).Campfires().ListLines(context.Background(), 1, nil)
	if err != nil {
		t.Fatal(err)
	}
	if len(result.Lines) != 3 {
		t.Fatalf("got %d lines, want 3", len(result.Lines))
	}
	gallery, text, reply := result.Lines[0], result.Lines[1], result.Lines[2]

	if gallery.UUID == nil || *gallery.UUID != "gallery-4f1c" || text.UUID != nil || reply.UUID == nil || *reply.UUID != "reply-9b2e" {
		t.Errorf("UUIDs: %v %v %v", gallery.UUID, text.UUID, reply.UUID)
	}
	if gallery.Title != "Leto hinges" || len(gallery.Attachments) != 3 {
		t.Fatalf("gallery = %+v", gallery)
	}
	picture, video, table := gallery.Attachments[0], gallery.Attachments[1], gallery.Attachments[2]
	if picture.ByteSize != 204800 || picture.Key != "sample-key-hinge" || picture.Previewable == nil || !*picture.Previewable || picture.ProcessingPreview {
		t.Errorf("picture = %+v", picture)
	}
	if picture.Width == nil || *picture.Width != 1024 || picture.Height == nil || *picture.Height != 768 {
		t.Errorf("picture is %v by %v, want 1024 by 768", picture.Width, picture.Height)
	}
	if picture.PreviewURL != "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/full" ||
		picture.ThumbnailURL != "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/card" {
		t.Errorf("picture previews: %q %q", picture.PreviewURL, picture.ThumbnailURL)
	}
	if !video.ProcessingPreview || video.Previewable == nil || !*video.Previewable || video.Width != nil || video.Height != nil {
		t.Errorf("video = %+v", video)
	}
	if table.Previewable == nil || *table.Previewable || table.Width != nil || table.Key != "sample-key-parts" {
		t.Errorf("table = %+v", table)
	}
	out, err := json.Marshal(table)
	if err != nil {
		t.Fatal(err)
	}
	var keys map[string]any
	if err := json.Unmarshal(out, &keys); err != nil {
		t.Fatal(err)
	}
	if keys["previewable"] != false {
		t.Errorf("a file with no preview must keep previewable false, got %v", keys["previewable"])
	}
	if reply.Original == nil || len(reply.Original.Attachments) != 1 || reply.Original.Attachments[0].Key != "sample-key-hinge" {
		t.Errorf("reply.Original = %+v", reply.Original)
	}
}

func TestCampfires_LineWithoutUUIDOrFileFields(t *testing.T) {
	line, err := readsAccount(t, readsFixture(t, "campfires/upload_line_get.json")).Campfires().GetLine(context.Background(), 1, 2)
	if err != nil {
		t.Fatal(err)
	}
	a := line.Attachments[0]
	if line.UUID != nil || a.Width != nil || a.Height != nil || a.Key != "" || a.Previewable != nil || a.PreviewURL != "" || a.ThumbnailURL != "" || a.ProcessingPreview {
		t.Errorf("got UUID %v, attachment %+v", line.UUID, a)
	}
}

func TestDocsAndFiles_Color(t *testing.T) {
	ctx := context.Background()
	for _, tc := range []struct {
		fixture string
		want    string
		get     func(*AccountClient) (*string, error)
	}{
		{"vaults/get.json", "blue", func(a *AccountClient) (*string, error) {
			v, err := a.Vaults().Get(ctx, 1)
			if err != nil {
				return nil, err
			}
			return v.Color, nil
		}},
		{"documents/get.json", "green", func(a *AccountClient) (*string, error) {
			d, err := a.Documents().Get(ctx, 1)
			if err != nil {
				return nil, err
			}
			return d.Color, nil
		}},
		{"uploads/get.json", "orange", func(a *AccountClient) (*string, error) {
			u, err := a.Uploads().Get(ctx, 1)
			if err != nil {
				return nil, err
			}
			return u.Color, nil
		}},
		{"cloud_files/get.json", "aqua", func(a *AccountClient) (*string, error) {
			c, err := a.CloudFiles().Get(ctx, 1)
			if err != nil {
				return nil, err
			}
			return c.Color, nil
		}},
		{"google_documents/get.json", "purple", func(a *AccountClient) (*string, error) {
			g, err := a.GoogleDocuments().Get(ctx, 1)
			if err != nil {
				return nil, err
			}
			return g.Color, nil
		}},
	} {
		t.Run(tc.fixture, func(t *testing.T) {
			color, err := tc.get(readsAccount(t, readsFixture(t, tc.fixture)))
			if err != nil {
				t.Fatal(err)
			}
			if color == nil || *color != tc.want {
				t.Errorf("Color = %v, want %s", color, tc.want)
			}
			null := editedFixture(t, tc.fixture, func(v map[string]any) { v["color"] = nil })
			absent := editedFixture(t, tc.fixture, func(v map[string]any) { delete(v, "color") })
			for name, body := range map[string][]byte{"null": null, "absent": absent} {
				color, err := tc.get(readsAccount(t, body))
				if err != nil {
					t.Fatalf("%s: %v", name, err)
				}
				if color != nil {
					t.Errorf("%s: Color = %q, want nil", name, *color)
				}
			}
		})
	}
}

func TestEverything_FilesColor(t *testing.T) {
	page, err := readsAccount(t, readsFixture(t, "everything/files.json")).Everything().Files(context.Background(), 1, nil)
	if err != nil {
		t.Fatal(err)
	}
	if len(page.Files) != 3 {
		t.Fatalf("got %d files, want 3", len(page.Files))
	}
	if c := page.Files[0].Color; c == nil || *c != "orange" {
		t.Errorf("upload Color = %v, want orange", c)
	}
	if page.Files[1].Color != nil || page.Files[2].Color != nil {
		t.Errorf("document and attachment Color = %v, %v, want nil", page.Files[1].Color, page.Files[2].Color)
	}
}

func TestEverything_AttachedFileCarriesItsPreviews(t *testing.T) {
	page, err := readsAccount(t, readsFixture(t, "everything/files.json")).Everything().Files(context.Background(), 1, nil)
	if err != nil {
		t.Fatal(err)
	}
	upload, attached := page.Files[0], page.Files[2]
	if upload.Previewable != nil || upload.PreviewURL != nil || upload.ThumbnailURL != nil {
		t.Errorf("upload previews = %v, %v, %v, want nil", upload.Previewable, upload.PreviewURL, upload.ThumbnailURL)
	}
	const previews = "https://3.basecampapi.com/195539477/blobs/sample-key-hinge/previews/"
	if !deref(attached.Previewable) || deref(attached.PreviewURL) != previews+"full" || deref(attached.ThumbnailURL) != previews+"card" {
		t.Errorf("attached file previews = %v, %q, %q", deref(attached.Previewable), deref(attached.PreviewURL), deref(attached.ThumbnailURL))
	}
}

func TestTodo_AttachmentsCarryTheirCaptions(t *testing.T) {
	todo, err := readsAccount(t, readsFixture(t, "todos/get.json")).Todos().Get(context.Background(), 1)
	if err != nil {
		t.Fatal(err)
	}
	files := todo.DescriptionAttachments
	if deref(files[0].Caption) != "The locator board, front side" || files[1].Caption != nil {
		t.Errorf("captions = %q, %v", deref(files[0].Caption), files[1].Caption)
	}
}

func TestCampfireLine_UnmarshalReadsFloatDimensions(t *testing.T) {
	var lines []CampfireLine
	if err := json.Unmarshal(readsFixture(t, "campfires/gallery_lines.json"), &lines); err != nil {
		t.Fatal(err)
	}
	if w := lines[0].Attachments[0].Width; w == nil || *w != 1024 {
		t.Errorf("Width = %v, want 1024", w)
	}
}

func TestComment_UnmarshalReadsReplies(t *testing.T) {
	var comments []Comment
	if err := json.Unmarshal(readsFixture(t, "comments/replies_list.json"), &comments); err != nil {
		t.Fatal(err)
	}
	if len(comments[0].Boosts) != 2 || comments[1].Original == nil || len(comments[1].Original.ContentAttachments) != 1 {
		t.Errorf("got %+v", comments)
	}
}

func TestCampfires_LinesSoundPictureAndLanguage(t *testing.T) {
	page, err := readsAccount(t, readsFixture(t, "campfires/play_and_code_lines.json")).Campfires().ListLines(context.Background(), 1, nil)
	if err != nil {
		t.Fatal(err)
	}
	play, code := page.Lines[0], page.Lines[1]
	if play.SoundURL != "https://3.basecamp.com/sounds/nyan.mp3" || play.ImageURL != "https://3.basecamp.com/images/nyan.gif" {
		t.Errorf("SoundURL, ImageURL = %q, %q", play.SoundURL, play.ImageURL)
	}
	if play.Content != "" || play.Language != "" {
		t.Errorf("a /play line with a picture has no content or language, got %q, %q", play.Content, play.Language)
	}
	if o := play.Original; o == nil || o.Language != "ruby" || o.SoundURL != "" || o.ImageURL != "" {
		t.Errorf("Original = %+v", o)
	}
	if code.Language != "ruby" || code.SoundURL != "" || code.ImageURL != "" {
		t.Errorf("code line = %+v", code)
	}
	if o := code.Original; o == nil || o.SoundURL != "https://3.basecamp.com/sounds/trombone.mp3" || o.ImageURL != "https://3.basecamp.com/images/trombone.gif" {
		t.Errorf("quoted /play line = %+v", o)
	}
}

func TestPeople_PersonalAgentBoss(t *testing.T) {
	agent, err := readsAccount(t, readsFixture(t, "people/get-personal-agent.json")).People().Get(context.Background(), 1)
	if err != nil {
		t.Fatal(err)
	}
	if agent.Boss == nil || *agent.Boss != (PersonBoss{ID: 1049715915, Name: "Victor Cooper"}) {
		t.Errorf("Boss = %+v", agent.Boss)
	}
}

func TestSearch_MessageCategory(t *testing.T) {
	result, err := readsAccount(t, readsFixture(t, "search/results.json")).Search().Search(context.Background(), "leto", nil)
	if err != nil {
		t.Fatal(err)
	}
	if c := result.Results[0].Category; c == nil || c.Name != "Announcement" || c.Icon == nil || *c.Icon != "📢" {
		t.Errorf("Category = %+v", c)
	}
	if result.Results[1].Category != nil {
		t.Errorf("a to-do has no category, got %+v", result.Results[1].Category)
	}
}

func TestCardTables_SignedStreamName(t *testing.T) {
	table, err := readsAccount(t, readsFixture(t, "cards/card_table.json")).CardTables().Get(context.Background(), 1)
	if err != nil {
		t.Fatal(err)
	}
	if table.SignedStreamName != "InNhbXBsZS1jYXJkLXRhYmxlLXN0cmVhbSI=--sample-signature" {
		t.Errorf("SignedStreamName = %q", table.SignedStreamName)
	}
}

func TestRecordings_ListBacklinks(t *testing.T) {
	backlinks, err := readsAccount(t, readsFixture(t, "recordings/backlinks.json")).Recordings().ListBacklinks(context.Background(), 1)
	if err != nil {
		t.Fatal(err)
	}
	todo, line := backlinks[0], backlinks[1]
	if todo.Type != "Todo" || todo.ReferencedAt == nil || todo.ExcerptHighlight == nil || *todo.ExcerptHighlight != "Research findings" || todo.PingTitle != nil {
		t.Errorf("to-do = %+v", todo)
	}
	if line.Excerpt != nil || line.ExcerptHighlight != nil || line.PingTitle == nil || *line.PingTitle != "Annie B." {
		t.Errorf("chat line = %+v", line)
	}
}

func TestMyNotifications_Unreads(t *testing.T) {
	unreads, err := readsAccount(t, readsFixture(t, "my_notifications/unreads.json")).MyNotifications().Unreads(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	if len(unreads) != 2 || unreads[0].Section != "inbox" || unreads[1].Readable == "" || unreads[1].Identifier == "" {
		t.Errorf("unreads = %+v", unreads)
	}
}

func TestBacklinksAndUnreads_Errors(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusNotFound)
	}))
	defer server.Close()
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	account := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}).ForAccount("99999")
	_, backlinksErr := account.Recordings().ListBacklinks(context.Background(), 1)
	_, unreadsErr := account.MyNotifications().Unreads(context.Background())
	for _, err := range []error{backlinksErr, unreadsErr} {
		if apiErr, ok := errors.AsType[*Error](err); !ok || apiErr.Code != CodeNotFound {
			t.Errorf("err = %v, want not found", err)
		}
	}
}
