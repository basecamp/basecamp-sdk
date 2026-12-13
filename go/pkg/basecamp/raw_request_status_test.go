package basecamp

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"
)

// The raw request path (Client and AccountClient Get, Post, Put, Delete,
// GetAll) and the Link walk behind it answer a Basecamp 404 or 401 as an
// *Error carrying that HTTP status and Basecamp's X-Request-Id, as
// checkResponse does for the generated operations. The status is what tells
// Basecamp's answer from a not-found or auth refusal the SDK reached without
// asking, which ErrNotFound and ErrAuth return statusless.

const rawStatusRequestID = "req-raw-status"

func requireBasecampAnswer(t *testing.T, err error, status int, code string) {
	t.Helper()
	if err == nil {
		t.Fatalf("expected an error for HTTP %d, got nil", status)
	}
	var apiErr *Error
	if !errors.As(err, &apiErr) {
		t.Fatalf("error is not *basecamp.Error: %T %v", err, err)
	}
	if apiErr.Code != code {
		t.Errorf("Code = %q, want %q", apiErr.Code, code)
	}
	if apiErr.HTTPStatus != status {
		t.Errorf("HTTPStatus = %d, want %d", apiErr.HTTPStatus, status)
	}
	if apiErr.RequestID != rawStatusRequestID {
		t.Errorf("RequestID = %q, want %q", apiErr.RequestID, rawStatusRequestID)
	}
}

func rawStatusCode(status int) string {
	if status == http.StatusUnauthorized {
		return CodeAuth
	}
	return CodeNotFound
}

func TestRawRequest_KeepsBasecampStatusAndRequestID(t *testing.T) {
	for _, status := range []int{http.StatusNotFound, http.StatusUnauthorized} {
		for _, method := range []string{http.MethodGet, http.MethodPost, http.MethodPut, http.MethodDelete} {
			t.Run(http.StatusText(status)+" "+method, func(t *testing.T) {
				srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
					w.Header().Set("X-Request-Id", rawStatusRequestID)
					w.WriteHeader(status)
				}))
				t.Cleanup(srv.Close)

				client := NewClient(&Config{BaseURL: srv.URL, CacheEnabled: false}, &StaticTokenProvider{Token: "test-token"})
				account := client.ForAccount("99999")
				ctx := context.Background()

				var accountErr, clientErr error
				switch method {
				case http.MethodGet:
					_, accountErr = account.Get(ctx, "/projects/1.json")
					_, clientErr = client.Get(ctx, "/99999/projects/1.json")
				case http.MethodPost:
					_, accountErr = account.Post(ctx, "/projects.json", map[string]any{"name": "x"})
					_, clientErr = client.Post(ctx, "/99999/projects.json", map[string]any{"name": "x"})
				case http.MethodPut:
					_, accountErr = account.Put(ctx, "/projects/1.json", map[string]any{"name": "x"})
					_, clientErr = client.Put(ctx, "/99999/projects/1.json", map[string]any{"name": "x"})
				case http.MethodDelete:
					_, accountErr = account.Delete(ctx, "/projects/1.json")
					_, clientErr = client.Delete(ctx, "/99999/projects/1.json")
				}
				requireBasecampAnswer(t, accountErr, status, rawStatusCode(status))
				requireBasecampAnswer(t, clientErr, status, rawStatusCode(status))
			})
		}
	}
}

// A later page the walk follows by Link answers through the same arms, so a
// 404 or 401 there keeps its status too: on the raw GetAll, and on a
// generated list operation's FollowPagination walk.
func TestRawRequest_LinkFollowedPageKeepsBasecampStatus(t *testing.T) {
	for _, status := range []int{http.StatusNotFound, http.StatusUnauthorized} {
		t.Run(http.StatusText(status), func(t *testing.T) {
			var srv *httptest.Server
			srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				if r.URL.Query().Get("page") == "2" {
					w.Header().Set("X-Request-Id", rawStatusRequestID)
					w.WriteHeader(status)
					return
				}
				w.Header().Set("Content-Type", "application/json")
				w.Header().Set("Link", "<"+srv.URL+r.URL.Path+"?page=2>; rel=\"next\"")
				_, _ = w.Write([]byte(`[{"id": 1, "name": "One"}]`))
			}))
			t.Cleanup(srv.Close)

			client := NewClient(&Config{BaseURL: srv.URL, CacheEnabled: false}, &StaticTokenProvider{Token: "test-token"})
			account := client.ForAccount("99999")

			_, err := account.GetAll(context.Background(), "/projects.json")
			requireBasecampAnswer(t, err, status, rawStatusCode(status))

			_, err = client.GetAllWithLimit(context.Background(), "/99999/projects.json", 0)
			requireBasecampAnswer(t, err, status, rawStatusCode(status))

			_, err = account.Projects().List(context.Background(), nil)
			requireBasecampAnswer(t, err, status, rawStatusCode(status))
		})
	}
}

// refreshingServer answers the token endpoint with a new access token and
// every other request with a 401 carrying Basecamp's request id, unless it
// carries the new token. refreshes counts the token endpoint's answers, so a
// test can tell the refresh marker's arm from the plain 401 arm.
func refreshingServer(t *testing.T) (*Client, *atomic.Int64) {
	t.Helper()
	t.Setenv("BASECAMP_TOKEN", "")
	t.Setenv("BASECAMP_NO_KEYRING", "1")
	var refreshes atomic.Int64
	ts := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/token" {
			refreshes.Add(1)
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"access_token": "new", "refresh_token": "r2", "expires_in": 3600}`))
			return
		}
		if r.Header.Get("Authorization") == "Bearer new" {
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"id": 1}`))
			return
		}
		w.Header().Set("X-Request-Id", rawStatusRequestID)
		w.WriteHeader(http.StatusUnauthorized)
	}))
	t.Cleanup(ts.Close)

	store := &CredentialStore{useKeyring: false, fallbackDir: t.TempDir()}
	if err := store.Save(NormalizeBaseURL(ts.URL), &Credentials{AccessToken: "old", RefreshToken: "r1", ExpiresAt: time.Now().Add(time.Hour).Unix(), TokenEndpoint: ts.URL + "/token"}); err != nil {
		t.Fatalf("save credentials: %v", err)
	}
	am := NewAuthManagerWithStore(&Config{BaseURL: ts.URL}, ts.Client(), store)
	return NewClient(&Config{BaseURL: ts.URL, CacheEnabled: false}, am, WithHTTPClient(ts.Client()), WithBaseDelay(time.Millisecond)), &refreshes
}

// The refresh marker a 401 returns once the token is refreshed is Basecamp's
// 401, and carries it: to OnRetry before the replay, and to the caller of a
// GET allowed one attempt.
func TestRawRequest_RefreshMarkerKeepsBasecampStatus(t *testing.T) {
	t.Run("seen by OnRetry before the replay", func(t *testing.T) {
		client, refreshes := refreshingServer(t)
		hooks := &retryAfterHooks{}
		client.hooks = hooks
		client.httpOpts.MaxRetries = 2

		resp, err := client.ForAccount("99999").Get(context.Background(), "/projects/1.json")
		if err != nil {
			t.Fatalf("the replay with the refreshed token should succeed: %v", err)
		}
		if resp.StatusCode != http.StatusOK {
			t.Fatalf("replay status = %d, want 200", resp.StatusCode)
		}
		if n := refreshes.Load(); n != 1 {
			t.Fatalf("token endpoint answered %d times, want 1", n)
		}
		if len(hooks.errs) != 1 {
			t.Fatalf("OnRetry called %d times, want 1", len(hooks.errs))
		}
		requireBasecampAnswer(t, hooks.errs[0], http.StatusUnauthorized, CodeAuth)
	})

	// Go refreshes on a first-attempt 401 even with no attempt left to replay
	// on (unchanged here), so the marker is what such a caller gets.
	t.Run("returned to a GET allowed one attempt", func(t *testing.T) {
		client, refreshes := refreshingServer(t)
		client.httpOpts.MaxRetries = 1

		_, err := client.ForAccount("99999").Get(context.Background(), "/projects/1.json")
		if n := refreshes.Load(); n != 1 {
			t.Fatalf("token endpoint answered %d times, want 1: the marker's arm was not reached", n)
		}
		requireBasecampAnswer(t, err, http.StatusUnauthorized, CodeAuth)
		var apiErr *Error
		if errors.As(err, &apiErr) && apiErr.Message != "Token refreshed" {
			t.Errorf("Message = %q, want the refresh marker", apiErr.Message)
		}
	})
}

// The SDK's own not-found and auth refusals, reached without a response,
// stay statusless: that is what the status on Basecamp's answer is told from.
func TestSDKLocalNotFoundAndAuthAreStatusless(t *testing.T) {
	if s := ErrNotFound("Project", "1").HTTPStatus; s != 0 {
		t.Errorf("ErrNotFound HTTPStatus = %d, want 0", s)
	}
	if s := ErrNotFoundHint("Project", "1", "check the id").HTTPStatus; s != 0 {
		t.Errorf("ErrNotFoundHint HTTPStatus = %d, want 0", s)
	}
	if s := ErrAuth("Not authenticated").HTTPStatus; s != 0 {
		t.Errorf("ErrAuth HTTPStatus = %d, want 0", s)
	}
}
