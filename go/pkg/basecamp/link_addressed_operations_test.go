package basecamp

import (
	"context"
	"errors"
	"net/http"
	"testing"
)

// The five operations SPEC §24 added so every link action also has an
// id-addressed method: BookmarkReadable, MarkReadableUnread, MarkReadableRead,
// StarBucket, UnstarBucket.
func TestLinkAddressedIDOperations(t *testing.T) {
	cases := []struct {
		name, method, path string
		call               func(context.Context, *AccountClient) error
	}{
		{"BookmarkReadable", "PUT", "/999/my/bookmarks/BAh7--0a1b.json", func(ctx context.Context, ac *AccountClient) error {
			return ac.Bookmarks().BookmarkReadable(ctx, "BAh7--0a1b")
		}},
		{"MarkReadableUnread", "POST", "/999/my/unreads/BAh7--9f8e.json", func(ctx context.Context, ac *AccountClient) error {
			return ac.MyNotifications().MarkReadableUnread(ctx, "BAh7--9f8e")
		}},
		{"MarkReadableRead", "DELETE", "/999/my/unreads/BAh7--9f8e.json", func(ctx context.Context, ac *AccountClient) error {
			return ac.MyNotifications().MarkReadableRead(ctx, "BAh7--9f8e")
		}},
		{"StarBucket", "POST", "/999/buckets/5/stars.json", func(ctx context.Context, ac *AccountClient) error {
			return ac.Projects().Star(ctx, 5)
		}},
		{"UnstarBucket", "DELETE", "/999/buckets/5/stars.json", func(ctx context.Context, ac *AccountClient) error {
			return ac.Projects().Unstar(ctx, 5)
		}},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			for _, status := range []int{http.StatusNoContent, http.StatusOK} {
				ls := &linkServer{statuses: []int{status}}
				ac, hooks, _ := newLinkTestAccount(t, ls)
				if err := tc.call(context.Background(), ac); err != nil {
					t.Fatalf("status %d: %v", status, err)
				}
				if len(ls.requests) != 1 || ls.requests[0].method != tc.method || ls.requests[0].path != tc.path {
					t.Fatalf("sent %+v, want one %s %s", ls.requests, tc.method, tc.path)
				}
				if len(hooks.starts) != 1 || hooks.starts[0].Operation == "" {
					t.Errorf("operation hooks = %+v", hooks.starts)
				}
			}
		})
		t.Run(tc.name+" error", func(t *testing.T) {
			ls := &linkServer{statuses: []int{http.StatusForbidden}}
			ac, _, _ := newLinkTestAccount(t, ls)
			err := tc.call(context.Background(), ac)
			var e *Error
			if !errors.As(err, &e) || e.Code != CodeForbidden {
				t.Fatalf("got %v, want a forbidden error", err)
			}
		})
	}
}

func TestReadableSGIDRequired(t *testing.T) {
	ls := &linkServer{}
	ac, _, _ := newLinkTestAccount(t, ls)
	ctx := context.Background()
	for _, err := range []error{
		ac.Bookmarks().BookmarkReadable(ctx, ""),
		ac.MyNotifications().MarkReadableUnread(ctx, ""),
		ac.MyNotifications().MarkReadableRead(ctx, ""),
	} {
		assertUsageError(t, err)
	}
	if len(ls.requests) != 0 {
		t.Errorf("requests = %d, want 0", len(ls.requests))
	}
}
