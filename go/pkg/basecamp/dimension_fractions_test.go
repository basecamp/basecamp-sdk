package basecamp

import (
	"context"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

// BC3 serves real fractions for pixel dimensions: an upload's width/height
// come straight from the file analyzer (a PDF page size in points, a scaled
// image), and rich-text and search attachments carry computed sizes. One such
// record used to fail the whole page. Each dimension now rounds to the nearest
// integer, half away from zero, and the rest of the page decodes.
func TestFractionalDimensionsAsServed(t *testing.T) {
	const uploads = `[
	  {"id": 101, "type": "Upload", "title": "deck.pdf", "filename": "deck.pdf",
	   "content_type": "application/pdf", "width": 538.125, "height": 1012.5,
	   "description_attachments": [
	     {"id": 201, "filename": "chart.png", "content_type": "image/png",
	      "width": 628.0261175288799, "height": 3413.333333333333}
	   ]},
	  {"id": 102, "type": "Upload", "title": "photo.jpg", "filename": "photo.jpg",
	   "content_type": "image/jpeg", "width": 1188.99, "height": 2113.76}
	]`
	const upload = `{"id": 103, "type": "Upload", "title": "scan.pdf", "filename": "scan.pdf",
	  "content_type": "application/pdf", "width": 1447.619, "height": 752.0000000000001}`
	const search = `[
	  {"id": 301, "type": "Message", "title": "Launch notes",
	   "content_attachments": [
	     {"id": 401, "filename": "mock.png", "content_type": "image/png",
	      "width": 214.437, "height": 1078.22}
	   ]},
	  {"filename": "hero.jpg", "content_type": "image/jpeg", "byte_size": 1000,
	   "previewable": true, "width": 3413.333333333333, "height": 628.0261175288799}
	]`

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		switch {
		case strings.HasSuffix(r.URL.Path, "/vaults/9/uploads.json"):
			_, _ = w.Write([]byte(uploads))
		case strings.HasSuffix(r.URL.Path, "/uploads/103"), strings.HasSuffix(r.URL.Path, "/uploads/103.json"):
			_, _ = w.Write([]byte(upload))
		case strings.HasSuffix(r.URL.Path, "/search.json"):
			_, _ = w.Write([]byte(search))
		default:
			t.Errorf("unexpected path: %s", r.URL.Path)
			w.WriteHeader(http.StatusNotFound)
		}
	}))
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	account := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}).ForAccount("99999")
	ctx := context.Background()

	listed, err := account.Uploads().List(ctx, 9, nil)
	if err != nil {
		t.Fatalf("list uploads: %v", err)
	}
	if len(listed.Uploads) != 2 {
		t.Fatalf("expected 2 uploads, got %d", len(listed.Uploads))
	}
	pdf, photo := listed.Uploads[0], listed.Uploads[1]
	if pdf.Width != 538 || pdf.Height != 1013 {
		t.Errorf("pdf upload: got %dx%d, want 538x1013", pdf.Width, pdf.Height)
	}
	if photo.Width != 1189 || photo.Height != 2114 {
		t.Errorf("photo upload: got %dx%d, want 1189x2114", photo.Width, photo.Height)
	}
	if len(pdf.DescriptionAttachments) != 1 {
		t.Fatalf("expected 1 description attachment, got %d", len(pdf.DescriptionAttachments))
	}
	if a := pdf.DescriptionAttachments[0]; a.Width == nil || *a.Width != 628 || a.Height == nil || *a.Height != 3413 {
		t.Errorf("description attachment: got width=%v height=%v, want 628x3413", a.Width, a.Height)
	}

	got, err := account.Uploads().Get(ctx, 103)
	if err != nil {
		t.Fatalf("get upload: %v", err)
	}
	if got.Width != 1448 || got.Height != 752 {
		t.Errorf("get upload: got %dx%d, want 1448x752", got.Width, got.Height)
	}

	found, err := account.Search().Search(ctx, "launch", nil)
	if err != nil {
		t.Fatalf("search: %v", err)
	}
	if len(found.Results) != 2 {
		t.Fatalf("expected 2 search results, got %d", len(found.Results))
	}
	if found.Results[0].ContentAttachments == nil || len(*found.Results[0].ContentAttachments) != 1 {
		t.Fatalf("expected 1 content attachment on the message hit, got %v", found.Results[0].ContentAttachments)
	}
	if a := (*found.Results[0].ContentAttachments)[0]; a.Width == nil || *a.Width != 214 || a.Height == nil || *a.Height != 1078 {
		t.Errorf("search content attachment: got width=%v height=%v, want 214x1078", a.Width, a.Height)
	}
	if hit := found.Results[1]; hit.Width == nil || *hit.Width != 3413 || hit.Height == nil || *hit.Height != 628 {
		t.Errorf("search attachment hit: got width=%v height=%v, want 3413x628", hit.Width, hit.Height)
	}
}
