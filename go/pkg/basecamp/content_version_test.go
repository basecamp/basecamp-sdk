package basecamp

import (
	"context"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

const contentVersionConflictBody = `{"error":"This changed after you read it, so your changes weren't saved.","content_version":"1069479412"}`

// contentVersionServer answers GETs with get and PUTs with the status and body
// given, recording each request as "METHOD body".
func contentVersionServer(t *testing.T, get []byte, status int, put string) (*AccountClient, *[]string) {
	t.Helper()
	seen := &[]string{}
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		*seen = append(*seen, strings.TrimSpace(r.Method+" "+string(body)))
		w.Header().Set("Content-Type", "application/json")
		w.Header().Set("X-Request-Id", "req-409")
		if r.Method == http.MethodGet {
			_, _ = w.Write(get)
			return
		}
		w.WriteHeader(status)
		_, _ = io.WriteString(w, put)
	}))
	t.Cleanup(server.Close)
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	return NewClient(cfg, &StaticTokenProvider{Token: "test-token"}).ForAccount("99999"), seen
}

func assertContentVersionConflict(t *testing.T, err error) {
	t.Helper()
	conflict, ok := errors.AsType[*ContentVersionConflictError](err)
	if !ok {
		t.Fatalf("expected *ContentVersionConflictError, got %T: %v", err, err)
	}
	if conflict.ContentVersion != "1069479412" {
		t.Errorf("ContentVersion = %q", conflict.ContentVersion)
	}
	base, ok := errors.AsType[*Error](err)
	if !ok {
		t.Fatal("the conflict must unwrap to *Error")
	}
	if base.Code != CodeAPI || base.HTTPStatus != 409 || base.Retryable || base.RequestID != "req-409" {
		t.Errorf("unexpected canonical error: %+v", base)
	}
}

func TestContentVersion_ReadAndSentBack(t *testing.T) {
	message := loadMessagesFixture(t, "get.json")
	account, seen := contentVersionServer(t, message, 200, string(message))
	ctx := context.Background()

	read, err := account.Messages().Get(ctx, 1)
	if err != nil {
		t.Fatal(err)
	}
	if read.ContentVersion != "1069479400" {
		t.Fatalf("ContentVersion = %q", read.ContentVersion)
	}
	if _, err := account.Messages().Update(ctx, 1, &UpdateMessageRequest{Content: "new", ContentVersion: read.ContentVersion}); err != nil {
		t.Fatal(err)
	}
	if _, err := account.Messages().Update(ctx, 1, &UpdateMessageRequest{Content: "new"}); err != nil {
		t.Fatal(err)
	}
	want := []string{"GET", `PUT {"content":"new","content_version":"1069479400"}`, `PUT {"content":"new"}`}
	if strings.Join(*seen, "\n") != strings.Join(want, "\n") {
		t.Errorf("requests = %q, want %q", *seen, want)
	}
}

// Someone saves in the browser after the read an update is based on: every
// write reports it, and none is sent twice.
func TestContentVersion_StaleWriteIsRefusedOnce(t *testing.T) {
	title := "New"
	document := loadDocumentsFixture(t, "get.json")
	for name, tc := range map[string]struct {
		write    func(context.Context, *AccountClient) error
		requests int
	}{
		"message update": {func(ctx context.Context, a *AccountClient) error {
			_, err := a.Messages().Update(ctx, 1, &UpdateMessageRequest{Content: "new", ContentVersion: "1"})
			return err
		}, 1},
		"document update": {func(ctx context.Context, a *AccountClient) error {
			_, err := a.Documents().Update(ctx, 1, &UpdateDocumentRequest{Content: "new", ContentVersion: "1"})
			return err
		}, 1},
		"document replace": {func(ctx context.Context, a *AccountClient) error {
			_, err := a.Documents().Replace(ctx, 1, &ReplaceDocumentRequest{Title: &title, ContentVersion: "1"})
			return err
		}, 1},
		"document edit": {func(ctx context.Context, a *AccountClient) error {
			_, err := a.Documents().Edit(ctx, 1, func(f *DocumentFields) error { f.SetTitle(title); return nil })
			return err
		}, 2},
		"raw put": {func(ctx context.Context, a *AccountClient) error {
			_, err := a.Put(ctx, "/documents/1.json", map[string]string{"content": "new", "content_version": "1"})
			return err
		}, 1},
	} {
		t.Run(name, func(t *testing.T) {
			account, seen := contentVersionServer(t, document, 409, contentVersionConflictBody)
			assertContentVersionConflict(t, tc.write(context.Background(), account))
			if len(*seen) != tc.requests {
				t.Errorf("sent %q, want %d requests", *seen, tc.requests)
			}
		})
	}
}

// A 409 that names no version is some other conflict, such as someone writing
// in the editor right now.
func TestContentVersion_OtherConflictsStayPlain(t *testing.T) {
	for _, body := range []string{`{"error":"Someone is editing"}`, `{"content_version":""}`, `{"content_version":12}`, `[]`, `nope`, ``} {
		account, _ := contentVersionServer(t, nil, 409, body)
		_, err := account.Messages().Update(context.Background(), 1, &UpdateMessageRequest{Content: "new"})
		if _, ok := errors.AsType[*ContentVersionConflictError](err); ok {
			t.Errorf("%s: typed as a content version conflict", body)
		}
		if base, ok := errors.AsType[*Error](err); !ok || base.HTTPStatus != 409 || base.Code != CodeAPI {
			t.Errorf("%s: got %v", body, err)
		}
	}
}

// Without a version in the read, Edit sends none rather than an empty one.
func TestContentVersion_EditOfAReadWithoutOne(t *testing.T) {
	document := patchDocumentFixture(t, loadDocumentsFixture(t, "get.json"), map[string]any{"content_version": nil})
	account, seen := contentVersionServer(t, document, 200, string(document))
	if _, err := account.Documents().Edit(context.Background(), 1, func(f *DocumentFields) error { f.SetTitle("New"); return nil }); err != nil {
		t.Fatal(err)
	}
	if got := (*seen)[1]; got != `PUT {"title":"New"}` {
		t.Errorf("sent %q", got)
	}
}

// Replace refuses a request that names no field, and a version is not one: sent
// as a clear of both, it would empty the document.
func TestContentVersion_ReplaceGivenOnlyAVersionIsRefused(t *testing.T) {
	account, seen := contentVersionServer(t, nil, 200, "{}")
	_, err := account.Documents().Replace(context.Background(), 1, &ReplaceDocumentRequest{ContentVersion: "1"})
	if base, ok := errors.AsType[*Error](err); !ok || base.Code != CodeUsage {
		t.Errorf("expected a usage error, got %v", err)
	}
	if len(*seen) != 0 {
		t.Errorf("sent %q", *seen)
	}
}

func TestContentVersion_Comment(t *testing.T) {
	comment := []byte(`{"id":1,"content":"old","content_version":"1069479400"}`)
	account, seen := contentVersionServer(t, comment, 409, contentVersionConflictBody)
	ctx := context.Background()

	read, err := account.Comments().Get(ctx, 1)
	if err != nil {
		t.Fatal(err)
	}
	if read.ContentVersion != "1069479400" {
		t.Fatalf("ContentVersion = %q", read.ContentVersion)
	}
	_, err = account.Comments().Update(ctx, 1, &UpdateCommentRequest{Content: "new", ContentVersion: read.ContentVersion})
	assertContentVersionConflict(t, err)
	_, _ = account.Comments().Update(ctx, 1, &UpdateCommentRequest{Content: "new"})

	want := []string{"GET", `PUT {"content":"new","content_version":"1069479400"}`, `PUT {"content":"new"}`}
	if strings.Join(*seen, "\n") != strings.Join(want, "\n") {
		t.Errorf("requests = %q, want %q", *seen, want)
	}
}
