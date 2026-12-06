package basecamp

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

// malformedLocationSecret rides in a Location net/http cannot parse: the bad
// escape fails url.Parse, the query stands in for a signature.
const malformedLocationSecret = "SIGNEDSECRET"

const malformedLocation = "https://storage.example.com/signed/%zz?sig=" + malformedLocationSecret

// errorTexts is every rendering of err a caller, a hook or a log could see:
// its text, its verbose form, and each error in its cause chain with an
// *Error's hint.
func errorTexts(err error) []string {
	var out []string
	var walk func(error)
	walk = func(e error) {
		for e != nil {
			out = append(out, e.Error(), fmt.Sprintf("%+v", e), fmt.Sprintf("%#v", e))
			var sdk *Error
			if errors.As(e, &sdk) {
				out = append(out, sdk.Hint, sdk.Message)
			}
			if multi, ok := e.(interface{ Unwrap() []error }); ok {
				for _, inner := range multi.Unwrap() {
					walk(inner)
				}
				return
			}
			e = errors.Unwrap(e)
		}
	}
	walk(err)
	return out
}

func requireRedirectAPIError(t *testing.T, err error, status int) {
	t.Helper()
	var e *Error
	if !errors.As(err, &e) || e.Code != CodeAPI || e.HTTPStatus != status || e.Retryable {
		t.Fatalf("want a non-retryable api_error %d, got %T %v", status, err, err)
	}
	for _, text := range errorTexts(err) {
		if strings.Contains(text, malformedLocationSecret) || strings.Contains(text, "/signed/") {
			t.Fatalf("the error renders the Location: %q", text)
		}
	}
}

// A 3xx whose Location net/http cannot parse fails inside http.Client.Do,
// before any CheckRedirect runs, with a *url.Error quoting the whole Location
// and the response discarded. The SDK answers it at the wire instead: the
// status survives as the 3xx api_error (SPEC §13 "Redirect Handling"), sent
// once, and nothing of the Location reaches the caller (SPEC §9).
func TestRedirect_MalformedLocationIsTheRedirectsAPIError(t *testing.T) {
	var hits atomic.Int64
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hits.Add(1)
		w.Header().Set("Location", malformedLocation)
		w.WriteHeader(http.StatusFound)
		// A redirect page commonly echoes its Location.
		_, _ = w.Write([]byte(malformedLocation))
	}))
	defer srv.Close()

	direct := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"},
		WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond))
	wrapped := NewClient(&Config{BaseURL: srv.URL}, nil, WithExecutor(&passingExecutor{
		inner: NewDefaultExecutor(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"},
			WithBaseDelay(time.Millisecond), WithMaxJitter(time.Millisecond)),
	}))

	cases := map[string]func() error{
		"typed GET": func() error {
			_, err := direct.ForAccount("1").Projects().Get(context.Background(), 1)
			return err
		},
		"raw GET": func() error {
			_, err := direct.Get(context.Background(), "/1/projects/1.json")
			return err
		},
		"authorization discovery": func() error {
			_, err := direct.Authorization().GetInfo(context.Background(), &GetInfoOptions{Endpoint: srv.URL + "/authorization.json"})
			return err
		},
		"typed GET under the default executor": func() error {
			_, err := wrapped.ForAccount("1").Projects().Get(context.Background(), 1)
			return err
		},
		"download hop 1": func() error {
			_, err := direct.ForAccount("1").DownloadURL(context.Background(), srv.URL+"/1/blobs/x/download/a.txt")
			return err
		},
		"download hop 1 under the default executor": func() error {
			_, err := wrapped.ForAccount("1").DownloadURL(context.Background(), srv.URL+"/1/blobs/x/download/a.txt")
			return err
		},
	}
	for name, call := range cases {
		t.Run(name, func(t *testing.T) {
			hits.Store(0)
			requireRedirectAPIError(t, call(), http.StatusFound)
			if n := hits.Load(); n != 1 {
				t.Fatalf("%d requests, want 1", n)
			}
		})
	}
}

// Hop 2 refuses a redirect from the storage host (SPEC §14 "Hop-2 Redirect
// Policy"); one whose Location net/http cannot parse is refused the same way,
// as the 3xx api_error saying it is not followed, not a status-less failure.
func TestDownload_SecondLegMalformedLocationIsRefused(t *testing.T) {
	var storageHits atomic.Int64
	storage := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		storageHits.Add(1)
		w.Header().Set("Location", malformedLocation)
		w.WriteHeader(http.StatusTemporaryRedirect)
	}))
	defer storage.Close()
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, storage.URL+"/bucket/a.txt?sig=x", http.StatusFound)
	}))
	defer api.Close()

	client := NewClient(&Config{BaseURL: api.URL}, &StaticTokenProvider{Token: "t"})
	_, err := client.ForAccount("1").DownloadURL(context.Background(), api.URL+"/1/blobs/x/download/a.txt")
	requireRedirectAPIError(t, err, http.StatusTemporaryRedirect)
	if !strings.Contains(err.Error(), "not followed") {
		t.Fatalf("error %q does not say the redirect is not followed", err)
	}
	if n := storageHits.Load(); n != 1 {
		t.Fatalf("%d storage requests, want 1", n)
	}
}

// The token refresh (SPEC §16 "Token-Endpoint Transport Policy"): the typed
// 302 "not followed", not a network error quoting the Location.
func TestAuthManager_Refresh_MalformedLocationIsRefusedByStatus(t *testing.T) {
	t.Setenv("BASECAMP_TOKEN", "")
	t.Setenv("BASECAMP_NO_KEYRING", "1")
	var hits atomic.Int64
	ts := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		hits.Add(1)
		w.Header().Set("Location", malformedLocation)
		w.WriteHeader(http.StatusFound)
	}))
	defer ts.Close()
	store := &CredentialStore{useKeyring: false, fallbackDir: t.TempDir()}
	origin := NormalizeBaseURL(ts.URL)
	_ = store.Save(origin, &Credentials{AccessToken: "old", RefreshToken: "refresh", ExpiresAt: 1, TokenEndpoint: ts.URL + "/token"})
	err := NewAuthManagerWithStore(&Config{BaseURL: ts.URL}, ts.Client(), store).Refresh(context.Background())
	requireRedirectAPIError(t, err, http.StatusFound)
	if !strings.Contains(err.Error(), "not followed") || hits.Load() != 1 {
		t.Fatalf("error %q after %d requests, want one refused redirect", err, hits.Load())
	}
}

// The status reaches the caller without waiting on the body: a malformed
// redirect whose body stalls is answered at once.
func TestRedirect_MalformedLocationDoesNotWaitOnTheBody(t *testing.T) {
	release := make(chan struct{})
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Location", malformedLocation)
		w.WriteHeader(http.StatusFound)
		_, _ = w.Write([]byte("partial"))
		w.(http.Flusher).Flush()
		select {
		case <-release:
		case <-r.Context().Done():
		}
	}))
	// Deferred calls run last-in first-out: release the handler before
	// srv.Close waits on it, so a failure here ends the test at the watchdog.
	defer srv.Close()
	defer close(release)
	client := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"})
	done := make(chan error, 1)
	go func() {
		_, err := client.ForAccount("1").Projects().Get(context.Background(), 1)
		done <- err
	}()
	select {
	case err := <-done:
		requireRedirectAPIError(t, err, http.StatusFound)
	case <-time.After(5 * time.Second):
		t.Fatal("the call waited on the redirect's stalled body")
	}
}

// An app executor's response never crossed the SDK's transport: a hop-1 302
// it returns with an unparsable Location is still the 302 api_error, and
// nothing is dialled.
func TestDownload_ExecutorMalformedLocationIsTheRedirectsAPIError(t *testing.T) {
	e := &fakeExecutor{respond: always(http.StatusFound, "", "Location", malformedLocation)} //nolint:bodyclose // the SDK closes the executor's response
	_, ac := executorAccount(t, e, nil)
	_, err := ac.DownloadURL(context.Background(), "https://3.basecampapi.com/1/blobs/x/download/a.txt")
	requireRedirectAPIError(t, err, http.StatusFound)
	if e.count() != 1 {
		t.Fatalf("%d executes, want 1", e.count())
	}
}

// The executor's 302 is refused before its body is read: one whose body
// stalls is answered at once, not after the drain.
func TestDownload_ExecutorMalformedLocationDoesNotWaitOnTheBody(t *testing.T) {
	stalled, writer := io.Pipe()
	defer writer.Close()
	e := &fakeExecutor{respond: func(int, *ExecutorRequest) (*http.Response, error) {
		h := http.Header{}
		h.Set("Location", malformedLocation)
		return &http.Response{StatusCode: http.StatusFound, Header: h, Body: stalled}, nil
	}}
	_, ac := executorAccount(t, e, nil)
	done := make(chan error, 1)
	go func() {
		_, err := ac.DownloadURL(context.Background(), "https://3.basecampapi.com/1/blobs/x/download/a.txt")
		done <- err
	}()
	select {
	case err := <-done:
		requireRedirectAPIError(t, err, http.StatusFound)
	case <-time.After(5 * time.Second):
		t.Fatal("the download waited on the executor's stalled redirect body")
	}
}
