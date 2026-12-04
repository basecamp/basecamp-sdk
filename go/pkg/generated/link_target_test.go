package generated_test

import (
	"context"
	"errors"
	"io"
	"net/http"
	"strings"
	"sync"
	"testing"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

type recordingDoer struct {
	mu   sync.Mutex
	reqs []*http.Request
}

func (d *recordingDoer) Do(r *http.Request) (*http.Response, error) {
	d.mu.Lock()
	defer d.mu.Unlock()
	d.reqs = append(d.reqs, r)
	return &http.Response{StatusCode: http.StatusNoContent, Body: io.NopCloser(strings.NewReader("")), Header: http.Header{}, Request: r}, nil
}

// TestAtURLRefusesAForeignOrigin: an AtURL method sends only to the client's
// own server origin. A foreign target reaches neither the request editors
// (which carry the credential) nor the HTTP doer, and its error names no
// query; the same origin reaches both, with the method and escaped path.
func TestAtURLRefusesAForeignOrigin(t *testing.T) {
	doer := &recordingDoer{}
	client, err := generated.NewClient("https://3.basecampapi.com", generated.WithHTTPClient(doer))
	if err != nil {
		t.Fatal(err)
	}
	edits := 0
	spy := func(_ context.Context, req *http.Request) error {
		if req == nil {
			return errors.New("no request")
		}
		edits++
		req.Header.Set("Authorization", "Bearer secret")
		return nil
	}
	ctx := context.Background()
	at := "now"
	foreign := []func() error{
		func() error {
			return closed(client.BookmarkReadableAtURL(ctx, "https://evil.example.com/999/my/bookmarks/x?token=s3cr3t", spy))
		},
		func() error {
			return closed(client.MarkReadableReadAtURL(ctx, "http://3.basecampapi.com/999/my/unreads/x", spy))
		},
		func() error {
			return closed(client.CreateBubbleUpAtURL(ctx, "https://3.basecampapi.com:8443/999/my/readings/1/bubble_up.json", generated.CreateBubbleUpJSONRequestBody{At: &at}, spy))
		},
		func() error {
			return closed(client.UnsubscribeAtURL(ctx, "https://3.basecampapi.com.evil.example.com/999/buckets/1/recordings/2/subscription", spy))
		},
		func() error {
			return closed(client.CompleteTodoAtURL(ctx, "/999/todos/1/completion.json", spy))
		},
	}
	for i, call := range foreign {
		err := call()
		if err == nil {
			t.Errorf("foreign target %d was sent", i)
			continue
		}
		if strings.Contains(err.Error(), "s3cr3t") {
			t.Errorf("foreign target %d: error carries the query: %v", i, err)
		}
	}
	if edits != 0 || len(doer.reqs) != 0 {
		t.Fatalf("foreign targets reached %d editors and %d requests; want 0 and 0", edits, len(doer.reqs))
	}

	if err := closed(client.MarkReadableReadAtURL(ctx, "https://3.BasecampAPI.com:443/999/my/unreads/AB%2Fcd.json", spy)); err != nil {
		t.Fatalf("same origin: %v", err)
	}
	if edits != 1 || len(doer.reqs) != 1 {
		t.Fatalf("same origin reached %d editors and %d requests; want 1 and 1", edits, len(doer.reqs))
	}
	req := doer.reqs[0]
	if req.Method != http.MethodDelete || req.URL.EscapedPath() != "/999/my/unreads/AB%2Fcd.json" || req.Header.Get("Authorization") != "Bearer secret" {
		t.Errorf("sent %s %s (Authorization %q)", req.Method, req.URL.EscapedPath(), req.Header.Get("Authorization"))
	}
}

func closed(resp *http.Response, err error) error {
	if resp != nil {
		_ = resp.Body.Close()
	}
	return err
}
