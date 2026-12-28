package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"slices"
	"testing"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

const slashedEmbedSGID = "BAh7BkkiC19yYWlscwY6BkVUewdJIglkYXRhBjsAVEkiI2dpZDovL2JjMy9FbWJlZC85OTg/ZXhwaXJlc19pbgY7AFRJIghwdXIGOwBUSSIPYXR0YWNoYWJsZQY7AFQ=--5d2b6e1c9a0f4e8b7c3d2a1f0e9d8c7b6a5f4e3d"

func loadEmbedsFixture(t *testing.T, name string) []byte {
	t.Helper()
	data, err := os.ReadFile(filepath.Join("..", "..", "..", "spec", "fixtures", "embeds", name))
	if err != nil {
		t.Fatalf("failed to read fixture %s: %v", name, err)
	}
	return data
}

func testEmbedsServer(t *testing.T, handler http.HandlerFunc, opts ...ClientOption) *EmbedsService {
	t.Helper()
	server := httptest.NewServer(handler)
	t.Cleanup(server.Close)

	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}, opts...)
	return client.ForAccount("99999").Embeds()
}

func TestEmbedsService_Create(t *testing.T) {
	var received map[string]any
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "POST" || r.URL.Path != "/99999/embeds.json" {
			t.Errorf("unexpected request %s %s", r.Method, r.URL.Path)
		}
		body, _ := io.ReadAll(r.Body)
		json.Unmarshal(body, &received)
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadEmbedsFixture(t, "pending.json"))
	})

	embed, err := svc.Create(context.Background(), "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if received["url"] != "https://www.youtube.com/watch?v=dQw4w9WgXcQ" || len(received) != 1 {
		t.Errorf("expected only the url in the body, got %v", received)
	}
	want := Embed{URL: "https://www.youtube.com/watch?v=dQw4w9WgXcQ", Status: "pending", SGID: slashedEmbedSGID}
	if *embed != want {
		t.Errorf("expected %+v, got %+v", want, *embed)
	}
}

func TestEmbedsService_Create_ReturnsAnExistingActiveEmbed(t *testing.T) {
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadEmbedsFixture(t, "active.json"))
	})

	embed, err := svc.Create(context.Background(), "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if embed.Status != "active" || embed.SGID != slashedEmbedSGID || embed.ContentType != "embed/youtube-video" || embed.Type != "video" {
		t.Errorf("unexpected embed %+v", *embed)
	}
	if embed.ImageURL != "" {
		t.Errorf("expected a null image_url to read as empty, got %q", embed.ImageURL)
	}
	if embed.Content != `<iframe src="https://www.youtube.com/embed/dQw4w9WgXcQ"></iframe>` {
		t.Errorf("unexpected content %q", embed.Content)
	}
}

func TestEmbedsService_Create_EmptyURL(t *testing.T) {
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Errorf("expected no request, got %s %s", r.Method, r.URL.Path)
	})

	_, err := svc.Create(context.Background(), "")
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeUsage {
		t.Errorf("expected usage error, got: %v", err)
	}
}

func TestEmbedsService_Create_Errors(t *testing.T) {
	for name, tc := range map[string]struct {
		status  int
		body    string
		code    string
		message string
	}{
		"not embeddable": {422, `{"error":"Basecamp can't embed this URL. Link to it instead."}`, CodeValidation, "Basecamp can't embed this URL. Link to it instead."},
		"too many":       {429, `{"error":"Too many new embeds. Try again later."}`, CodeRateLimit, "Too many new embeds. Try again later."},
		"read-only":      {403, `{"error":"insufficient_scope"}`, CodeForbidden, "insufficient_scope"},
	} {
		t.Run(name, func(t *testing.T) {
			svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
				w.Header().Set("Content-Type", "application/json")
				w.WriteHeader(tc.status)
				w.Write([]byte(tc.body))
			}, WithMaxRetries(1))

			embed, err := svc.Create(context.Background(), "https://example.com/page")
			if embed != nil {
				t.Errorf("expected no embed, got %+v", embed)
			}
			apiErr, ok := errors.AsType[*Error](err)
			if !ok {
				t.Fatalf("expected *Error, got %T: %v", err, err)
			}
			if apiErr.Code != tc.code || apiErr.HTTPStatus != tc.status || apiErr.Message != tc.message {
				t.Errorf("expected %s %d %q, got %s %d %q", tc.code, tc.status, tc.message, apiErr.Code, apiErr.HTTPStatus, apiErr.Message)
			}
		})
	}
}

func TestEmbedsService_Create_RetriesAsIdempotent(t *testing.T) {
	attempts := 0
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		attempts++
		if attempts == 1 {
			w.WriteHeader(http.StatusServiceUnavailable)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadEmbedsFixture(t, "pending.json"))
	}, WithBaseDelay(1))

	embed, err := svc.Create(context.Background(), "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if attempts != 2 || embed.SGID != slashedEmbedSGID {
		t.Errorf("expected the retry to return the embed, got %d attempts and %+v", attempts, embed)
	}
}

func TestEmbedsService_Get_EscapesTheSGID(t *testing.T) {
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.Method != "GET" || r.URL.EscapedPath() != "/99999/embeds/BAh7BkkiC19yYWlscwY6BkVUewdJIglkYXRhBjsAVEkiI2dpZDovL2JjMy9FbWJlZC85OTg%2FZXhwaXJlc19pbgY7AFRJIghwdXIGOwBUSSIPYXR0YWNoYWJsZQY7AFQ=--5d2b6e1c9a0f4e8b7c3d2a1f0e9d8c7b6a5f4e3d.json" {
			t.Errorf("unexpected request %s %s", r.Method, r.URL.EscapedPath())
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadEmbedsFixture(t, "active.json"))
	})

	embed, err := svc.Get(context.Background(), slashedEmbedSGID)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if embed.Status != "active" {
		t.Errorf("expected an active embed, got %+v", *embed)
	}
}

func TestEmbedsService_Get_SlashOnlySGIDStaysOneSegment(t *testing.T) {
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.EscapedPath() != "/99999/embeds/a%2Fb+c=.json" {
			t.Errorf("unexpected path %s", r.URL.EscapedPath())
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadEmbedsFixture(t, "pending.json"))
	})

	if _, err := svc.Get(context.Background(), "a/b+c="); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
}

func TestEmbedsService_Get_EmptySGID(t *testing.T) {
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		t.Errorf("expected no request, got %s %s", r.Method, r.URL.Path)
	})

	_, err := svc.Get(context.Background(), "")
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeUsage {
		t.Errorf("expected usage error, got: %v", err)
	}
}

func TestEmbedsService_Get_NotFound(t *testing.T) {
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusNotFound)
	})

	_, err := svc.Get(context.Background(), "missing")
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.Code != CodeNotFound || apiErr.HTTPStatus != 404 {
		t.Errorf("expected not_found, got: %v", err)
	}
}

func TestEmbedsService_Create_429IsAVerdictNotRetried(t *testing.T) {
	attempts := 0
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		attempts++
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusTooManyRequests)
		w.Write([]byte(`{"error":"Too many new embeds. Try again later."}`))
	}, WithBaseDelay(1))

	_, err := svc.Create(context.Background(), "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
	apiErr, ok := errors.AsType[*Error](err)
	if !ok || apiErr.HTTPStatus != 429 || apiErr.Code != CodeRateLimit {
		t.Fatalf("expected a 429 rate_limit error, got: %v", err)
	}
	if attempts != 1 {
		t.Errorf("expected the 429 on the first attempt with no retry, got %d attempts", attempts)
	}

	retryOn, ok := generated.GetOperationRetryOn("CreateEmbed")
	if !ok || slices.Contains(retryOn, http.StatusTooManyRequests) || !slices.Contains(retryOn, http.StatusServiceUnavailable) {
		t.Errorf("expected CreateEmbed to retry on 503 and not 429, got %v (ok=%v)", retryOn, ok)
	}
}

func TestEmbedsService_HooksSeeTheOperationIDs(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadEmbedsFixture(t, "pending.json"))
	}))
	t.Cleanup(server.Close)

	var seen []string
	hooks := &testHooks{
		onOperationStart: func(ctx context.Context, op OperationInfo) context.Context {
			seen = append(seen, op.Service+"."+op.Operation)
			return ctx
		},
	}
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	embeds := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}, WithHooks(hooks)).ForAccount("99999").Embeds()

	if _, err := embeds.Create(context.Background(), "https://www.youtube.com/watch?v=dQw4w9WgXcQ"); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if _, err := embeds.Get(context.Background(), "BAh7--abc"); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if !slices.Equal(seen, []string{"Embeds.CreateEmbed", "Embeds.GetEmbed"}) {
		t.Errorf("expected the hooks to see the operation ids, got %v", seen)
	}
}

func TestEmbedsService_MatchAPIDecodesAnEncodedSGID(t *testing.T) {
	m := DefaultRouter().MatchAPI("https://3.basecampapi.com/99999/embeds/a%2Fb+c%3D.json")
	if m == nil || m.Operation != "GetEmbed" {
		t.Fatalf("expected GetEmbed, got %+v", m)
	}
	if m.Params["sgid"] != "a/b+c=" || m.ResourceID() != "a/b+c=" {
		t.Fatalf("expected the decoded sgid, got param %q and resource id %q", m.Params["sgid"], m.ResourceID())
	}

	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		if r.URL.EscapedPath() != "/99999/embeds/a%2Fb+c=.json" {
			t.Errorf("expected the sgid sent once escaped, got %s", r.URL.EscapedPath())
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadEmbedsFixture(t, "pending.json"))
	})
	if _, err := svc.Get(context.Background(), m.Params["sgid"]); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
}

func TestEmbedsService_CreateLinkPreview(t *testing.T) {
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		if r.Method != "POST" || r.URL.Path != "/99999/unfurl_link.json" || string(body) != `{"url":"https://basecamp.com"}` {
			t.Errorf("unexpected request %s %s %s", r.Method, r.URL.Path, body)
		}
		w.Header().Set("Content-Type", "application/json")
		w.Write(loadEmbedsFixture(t, "link_preview.json"))
	})

	preview, err := svc.CreateLinkPreview(context.Background(), "https://basecamp.com")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if preview == nil || preview.URL != "https://basecamp.com/" || preview.Title == "" || preview.Description == "" || preview.Image != "" {
		t.Errorf("unexpected preview: %+v", preview)
	}
}

func TestEmbedsService_CreateLinkPreview_NilForAPageWithout(t *testing.T) {
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) { w.WriteHeader(http.StatusNoContent) })

	if preview, err := svc.CreateLinkPreview(context.Background(), "https://example.com"); preview != nil || err != nil {
		t.Errorf("got %+v, %v; want nil, nil", preview, err)
	}
}

func TestEmbedsService_CreateLinkPreview_429SurfacesOnTheFirstAttempt(t *testing.T) {
	attempts := 0
	svc := testEmbedsServer(t, func(w http.ResponseWriter, r *http.Request) {
		attempts++
		w.WriteHeader(http.StatusTooManyRequests)
	})

	_, err := svc.CreateLinkPreview(context.Background(), "https://basecamp.com")
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeRateLimit || attempts != 1 {
		t.Errorf("got %v after %d attempts; want a rate limit after 1", err, attempts)
	}
}
