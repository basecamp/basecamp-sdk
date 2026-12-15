package basecamp

import (
	"context"
	"fmt"
	"net/url"
	"regexp"
	"strings"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// Server-provided links (SPEC §24).
//
// Basecamp hands out URLs for acting on a resource: a recording's bookmark_url,
// a notification's unread_url, a to-do's completion_url. Each kind of link has
// its own type below, and a closed set of ByLink methods that send one
// operation's method and body to it. Models keep their string fields; a typed
// accessor next to each (Recording.BookmarkLink(), Notification.UnreadLink(),
// ...) returns the link value. A link persisted as a string converts back with
// an explicit conversion: basecamp.BookmarkLink(saved).
//
// Every ByLink method validates the link before anything is sent and before
// its operation hooks fire (see validateLink), then sends the operation's
// method to the link verbatim through the generated client's AtURL variant:
// the same authentication, request hooks, retry policy (keyed by the
// operation id), error mapping and response decoding as the id-addressed
// method.
//
// The distinct named types are what keep a link of one kind out of another
// kind's methods: passing a BookmarkLink where an UnreadLink is expected does
// not compile. An untyped string constant still converts implicitly, and any
// string converts explicitly, so the path-suffix check in validateLink is the
// runtime guard behind the types.

// BookmarkLink is a bookmark_url (my/bookmarks/<readable_sgid>): Bookmarks GetByLink, BookmarkReadableByLink, DeleteByLink.
type BookmarkLink string

// String returns the link exactly as received.
func (l BookmarkLink) String() string { return string(l) }

// UnreadLink is a notification's unread_url (my/unreads/<readable_sgid>): MyNotifications MarkReadableUnreadByLink, MarkReadableReadByLink.
type UnreadLink string

// String returns the link exactly as received.
func (l UnreadLink) String() string { return string(l) }

// BubbleUpLink is a bubble_up_url: BubbleUps GetByLink, CreateByLink, DeleteByLink.
type BubbleUpLink string

// String returns the link exactly as received.
func (l BubbleUpLink) String() string { return string(l) }

// StarLink is a project's or folder's star_url: Projects StarByLink, UnstarByLink.
type StarLink string

// String returns the link exactly as received.
func (l StarLink) String() string { return string(l) }

// SubscriptionLink is a subscription_url (or Subscription.URL): Subscriptions GetByLink, SubscribeByLink, UpdateByLink, UnsubscribeByLink.
type SubscriptionLink string

// String returns the link exactly as received.
func (l SubscriptionLink) String() string { return string(l) }

// TodoCompletionLink is a to-do's completion_url: Todos CompleteByLink, UncompleteByLink.
type TodoCompletionLink string

// String returns the link exactly as received.
func (l TodoCompletionLink) String() string { return string(l) }

// SubtaskCompletionLink is a step's completion_url: Subtasks CompleteByLink, UncompleteByLink.
type SubtaskCompletionLink string

// String returns the link exactly as received.
func (l SubtaskCompletionLink) String() string { return string(l) }

// linkTarget validates link for operationID's x-basecamp-link-action and
// returns the URL to send it to.
func (ac *AccountClient) linkTarget(link, operationID string) (string, error) {
	action, ok := generated.GetOperationLinkAction(operationID)
	if !ok {
		return "", ErrUsage(fmt.Sprintf("%s cannot be executed against a link", operationID))
	}
	accepted, err := ac.acceptedOrigins(nil)
	if err != nil {
		return "", err
	}
	return validateLink(link, action.Kind, action.PathSuffix, ac.parent.cfg.BaseURL, ac.accountID, accepted)
}

// validateLink implements SPEC §24 Link Validation. It returns the URL to send
// (the configured base origin followed by link's path as written) or a usage
// error. A refusal names the rule broken, never the link: its userinfo,
// query or fragment may carry a secret (§9).
//
//  1. the string as written holds no control, space, DEL or non-ASCII
//     character, no backslash, and no "%" without two hex digits; it parses
//     as an absolute URL with no userinfo, query or fragment (an empty "@",
//     "?" or "#" included), and any port it writes is plain decimal digits;
//  2. its origin must be baseURL's, or one of accepted: baseURL's origin
//     family and the client's web origins (WithWebOrigins);
//  3. that check only tells a link of this Basecamp from another's: whatever
//     origin the link is on, the request goes to baseURL's;
//  4. no path segment, as written, may be empty, "." or ".." in any case or
//     percent-encoding, or hold a backslash (literal or %5C);
//  5. its first path segment must be accountID;
//  6. the segments after it must end with pathSuffix's: the last matched
//     after removing one ".json", "*" matching one segment that is then
//     neither empty nor ".json". An encoded slash (%2F) may appear only in a
//     "*" that is pathSuffix's last segment, and no part between encoded
//     slashes there may be empty, "." or "..".
func validateLink(link, kind, pathSuffix, baseURL, accountID string, accepted map[string]bool) (string, error) {
	refuse := func(rule string) (string, error) {
		return "", ErrUsage(kind + " link refused: " + rule)
	}

	// Step 1, on the string as written.
	for i := 0; i < len(link); i++ {
		switch b := link[i]; {
		case b <= 0x20 || b >= 0x7f:
			return refuse("it holds a space, control or non-ASCII character")
		case b == '\\':
			return refuse("it holds a backslash")
		case b == '%':
			if i+2 >= len(link) || !isHex(link[i+1]) || !isHex(link[i+2]) {
				return refuse("it holds a % not followed by two hex digits")
			}
		}
	}
	if strings.ContainsAny(link, "?#") {
		return refuse("it carries a query or a fragment")
	}
	u, err := url.Parse(link)
	if err != nil || u.Scheme == "" || u.Host == "" || u.Opaque != "" {
		return refuse("it is not an absolute URL")
	}
	afterScheme, ok := strings.CutPrefix(link[len(u.Scheme):], "://")
	if !ok {
		return refuse("it is not an absolute URL")
	}
	authority, path := afterScheme, ""
	if i := strings.IndexByte(afterScheme, '/'); i >= 0 {
		authority, path = afterScheme[:i], afterScheme[i:]
	}
	if strings.Contains(authority, "@") || u.User != nil {
		return refuse("it carries userinfo")
	}
	if port, written := writtenPort(authority); written && !allDigits(port) {
		return refuse("its port is not plain decimal digits")
	}

	// Steps 2 and 3.
	base, err := url.Parse(baseURL)
	if err != nil || base.Scheme == "" || base.Host == "" {
		return "", ErrUsage("configured base URL does not parse")
	}
	if linkOrigin(u) != linkOrigin(base) {
		scheme, host, port, _, ok := splitAuthority(link)
		if !ok || !accepted[originKey(scheme, host, port)] {
			return refuse("it is not on the configured base URL's origin, one of its origin family, or a listed web origin")
		}
	}

	// Step 4.
	if path == "" {
		return refuse("it has no path")
	}
	segments := strings.Split(path[1:], "/")
	for _, seg := range segments {
		lower := strings.ToLower(seg)
		if isDotOrEmpty(seg) || strings.Contains(lower, "%5c") {
			return refuse("it has an empty, dot or backslash path segment")
		}
	}

	// Step 5.
	if segments[0] != accountID {
		return refuse("it is for another account than this client's")
	}

	// Step 6.
	suffix := strings.Split(pathSuffix, "/")
	rest := segments[1:]
	if len(rest) < len(suffix) {
		return refuse("it is not a " + kind + " link")
	}
	sgidAt := -1
	if suffix[len(suffix)-1] == "*" {
		sgidAt = len(segments) - 1
	}
	for i, seg := range segments {
		if i != sgidAt && strings.Contains(strings.ToLower(seg), "%2f") {
			return refuse("it has an encoded slash outside its sgid segment")
		}
	}
	tail := rest[len(rest)-len(suffix):]
	for i, want := range suffix {
		got := tail[i]
		last := i == len(suffix)-1
		if last {
			got = strings.TrimSuffix(got, ".json")
		}
		if want != "*" {
			if got != want {
				return refuse("it is not a " + kind + " link")
			}
			continue
		}
		if got == "" || got == ".json" {
			return refuse("it is not a " + kind + " link")
		}
		if last {
			for _, part := range encodedSlash.Split(got, -1) {
				if isDotOrEmpty(part) {
					return refuse("its sgid has an empty or dot part between encoded slashes")
				}
			}
		}
	}

	return base.Scheme + "://" + base.Host + path, nil
}

var encodedSlash = regexp.MustCompile(`(?i)%2f`)

// isDotOrEmpty reports a path segment (or sgid part) that is empty, or "."
// or ".." in any case of percent-encoding.
func isDotOrEmpty(s string) bool {
	dots := strings.ReplaceAll(strings.ToLower(s), "%2e", ".")
	return s == "" || dots == "." || dots == ".."
}

// linkOrigin is u's origin as URLs compare them: scheme and host in lower
// case, the scheme's default port made explicit.
func linkOrigin(u *url.URL) string {
	scheme := strings.ToLower(u.Scheme)
	port := u.Port()
	if port == "" {
		switch scheme {
		case "https":
			port = "443"
		case "http":
			port = "80"
		}
	}
	return scheme + "://" + strings.ToLower(u.Hostname()) + ":" + port
}

// writtenPort returns the port text an authority writes after its host, and
// whether it writes one (an empty port after ":" counts as written).
func writtenPort(authority string) (string, bool) {
	hostEnd := 0
	if strings.HasPrefix(authority, "[") {
		hostEnd = strings.IndexByte(authority, ']')
		if hostEnd < 0 {
			return "", false
		}
	}
	i := strings.LastIndexByte(authority, ':')
	if i < hostEnd {
		return "", false
	}
	return authority[i+1:], true
}

func allDigits(s string) bool {
	if s == "" {
		return false
	}
	for i := 0; i < len(s); i++ {
		if s[i] < '0' || s[i] > '9' {
			return false
		}
	}
	return true
}

func isHex(b byte) bool {
	return ('0' <= b && b <= '9') || ('a' <= b && b <= 'f') || ('A' <= b && b <= 'F')
}

// runByLink validates link for operationID, then runs send under the same
// operation hooks the id-addressed method fires. A refused link returns its
// usage error before any hook runs or anything is sent.
func (ac *AccountClient) runByLink(ctx context.Context, op OperationInfo, operationID, link string, send func(ctx context.Context, target string) error) (err error) {
	target, err := ac.linkTarget(link, operationID)
	if err != nil {
		return err
	}
	if gater, ok := ac.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return err
		}
	}
	start := time.Now()
	ctx = ac.parent.hooks.OnOperationStart(ctx, op)
	defer func() { ac.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()
	return send(ctx, target)
}

// GetByLink reports whether the current user has bookmarked the readable a
// bookmark_url addresses (GetBookmark, sent to the link).
func (s *BookmarksService) GetByLink(ctx context.Context, link BookmarkLink) (result bool, err error) {
	op := OperationInfo{Service: "Bookmarks", Operation: "Get", ResourceType: "bookmark", IsMutation: false}
	err = s.client.runByLink(ctx, op, "GetBookmark", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.GetBookmarkAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		if err := checkResponse(resp.HTTPResponse, resp.Body); err != nil {
			return err
		}
		if resp.JSON200 == nil {
			return fmt.Errorf("unexpected empty response")
		}
		result = resp.JSON200.Bookmarked
		return nil
	})
	if err != nil {
		return false, err
	}
	return result, nil
}

// BookmarkReadableByLink bookmarks the readable a bookmark_url addresses
// (BookmarkReadable, sent to the link).
func (s *BookmarksService) BookmarkReadableByLink(ctx context.Context, link BookmarkLink) error {
	op := OperationInfo{Service: "Bookmarks", Operation: "BookmarkReadable", ResourceType: "bookmark", IsMutation: true}
	return s.client.runByLink(ctx, op, "BookmarkReadable", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.BookmarkReadableAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// DeleteByLink removes the bookmark a bookmark_url addresses (DeleteBookmark,
// sent to the link).
func (s *BookmarksService) DeleteByLink(ctx context.Context, link BookmarkLink) error {
	op := OperationInfo{Service: "Bookmarks", Operation: "Delete", ResourceType: "bookmark", IsMutation: true}
	return s.client.runByLink(ctx, op, "DeleteBookmark", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.DeleteBookmarkAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// MarkReadableUnreadByLink marks the readable a notification's unread_url
// addresses unread (MarkReadableUnread, sent to the link).
func (s *MyNotificationsService) MarkReadableUnreadByLink(ctx context.Context, link UnreadLink) error {
	op := OperationInfo{Service: "MyNotifications", Operation: "MarkReadableUnread", ResourceType: "notification", IsMutation: true}
	return s.client.runByLink(ctx, op, "MarkReadableUnread", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.MarkReadableUnreadAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// MarkReadableReadByLink marks the readable a notification's unread_url
// addresses read (MarkReadableRead, sent to the link).
func (s *MyNotificationsService) MarkReadableReadByLink(ctx context.Context, link UnreadLink) error {
	op := OperationInfo{Service: "MyNotifications", Operation: "MarkReadableRead", ResourceType: "notification", IsMutation: true}
	return s.client.runByLink(ctx, op, "MarkReadableRead", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.MarkReadableReadAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// GetByLink reports the bubble-up a recording's bubble_up_url addresses
// (GetBubbleUp, sent to the link). A notification's bubble_up_url names a
// reading, which answers this read 404.
func (s *BubbleUpsService) GetByLink(ctx context.Context, link BubbleUpLink) (result *BubbleUpStatus, err error) {
	op := OperationInfo{Service: "BubbleUps", Operation: "Get", ResourceType: "bubble_up", IsMutation: false}
	err = s.client.runByLink(ctx, op, "GetBubbleUp", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.GetBubbleUpAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		if err := checkResponse(resp.HTTPResponse, resp.Body); err != nil {
			return err
		}
		if resp.JSON200 == nil {
			return fmt.Errorf("unexpected empty response")
		}
		result = bubbleUpStatusFromGenerated(*resp.JSON200)
		return nil
	})
	if err != nil {
		return nil, err
	}
	return result, nil
}

// CreateByLink bubbles up the recording or reading a bubble_up_url addresses
// (CreateBubbleUp, sent to the link). at is as for Create.
func (s *BubbleUpsService) CreateByLink(ctx context.Context, link BubbleUpLink, at *string) error {
	op := OperationInfo{Service: "BubbleUps", Operation: "Create", ResourceType: "bubble_up", IsMutation: true}
	return s.client.runByLink(ctx, op, "CreateBubbleUp", string(link), func(ctx context.Context, target string) error {
		body := generated.CreateBubbleUpJSONRequestBody{At: at}
		resp, err := s.client.parent.gen.CreateBubbleUpAtURLWithResponse(ctx, target, body)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// DeleteByLink pops the bubble-up a bubble_up_url addresses (DeleteBubbleUp,
// sent to the link).
func (s *BubbleUpsService) DeleteByLink(ctx context.Context, link BubbleUpLink) error {
	op := OperationInfo{Service: "BubbleUps", Operation: "Delete", ResourceType: "bubble_up", IsMutation: true}
	return s.client.runByLink(ctx, op, "DeleteBubbleUp", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.DeleteBubbleUpAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// StarByLink stars the project or folder a star_url addresses (StarBucket,
// sent to the link).
func (s *ProjectsService) StarByLink(ctx context.Context, link StarLink) error {
	op := OperationInfo{Service: "Projects", Operation: "Star", ResourceType: "project", IsMutation: true}
	return s.client.runByLink(ctx, op, "StarBucket", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.StarBucketAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// UnstarByLink removes the star a star_url addresses (UnstarBucket, sent to
// the link).
func (s *ProjectsService) UnstarByLink(ctx context.Context, link StarLink) error {
	op := OperationInfo{Service: "Projects", Operation: "Unstar", ResourceType: "project", IsMutation: true}
	return s.client.runByLink(ctx, op, "UnstarBucket", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.UnstarBucketAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// GetByLink returns the subscription a subscription_url addresses
// (GetSubscription, sent to the link).
func (s *SubscriptionsService) GetByLink(ctx context.Context, link SubscriptionLink) (result *Subscription, err error) {
	op := OperationInfo{Service: "Subscriptions", Operation: "Get", ResourceType: "subscription", IsMutation: false}
	return s.sendSubscription(ctx, op, "GetSubscription", link, func(ctx context.Context, target string) (*generated.GetSubscriptionResponse, error) {
		return s.client.parent.gen.GetSubscriptionAtURLWithResponse(ctx, target)
	})
}

// SubscribeByLink subscribes the current user through a subscription_url
// (Subscribe, sent to the link).
func (s *SubscriptionsService) SubscribeByLink(ctx context.Context, link SubscriptionLink) (result *Subscription, err error) {
	op := OperationInfo{Service: "Subscriptions", Operation: "Subscribe", ResourceType: "subscription", IsMutation: true}
	err = s.client.runByLink(ctx, op, "Subscribe", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.SubscribeAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		if err := checkResponse(resp.HTTPResponse, resp.Body); err != nil {
			return err
		}
		if resp.JSON200 == nil {
			return fmt.Errorf("unexpected empty response")
		}
		subscription := subscriptionFromGenerated(*resp.JSON200)
		result = &subscription
		return nil
	})
	if err != nil {
		return nil, err
	}
	return result, nil
}

// UpdateByLink adds or removes subscribers through a subscription_url
// (UpdateSubscription, sent to the link). req is as for Update.
func (s *SubscriptionsService) UpdateByLink(ctx context.Context, link SubscriptionLink, req *UpdateSubscriptionRequest) (result *Subscription, err error) {
	op := OperationInfo{Service: "Subscriptions", Operation: "Update", ResourceType: "subscription", IsMutation: true}
	err = s.client.runByLink(ctx, op, "UpdateSubscription", string(link), func(ctx context.Context, target string) error {
		if req == nil || (len(req.Subscriptions) == 0 && len(req.Unsubscriptions) == 0) {
			return ErrUsage("at least one of subscriptions or unsubscriptions must be specified")
		}
		body := generated.UpdateSubscriptionJSONRequestBody{}
		if len(req.Subscriptions) > 0 {
			body.Subscriptions = &req.Subscriptions
		}
		if len(req.Unsubscriptions) > 0 {
			body.Unsubscriptions = &req.Unsubscriptions
		}
		resp, err := s.client.parent.gen.UpdateSubscriptionAtURLWithResponse(ctx, target, body)
		if err != nil {
			return err
		}
		if err := checkResponse(resp.HTTPResponse, resp.Body); err != nil {
			return err
		}
		if resp.JSON200 == nil {
			return fmt.Errorf("unexpected empty response")
		}
		subscription := subscriptionFromGenerated(*resp.JSON200)
		result = &subscription
		return nil
	})
	if err != nil {
		return nil, err
	}
	return result, nil
}

// UnsubscribeByLink unsubscribes the current user through a subscription_url
// (Unsubscribe, sent to the link).
func (s *SubscriptionsService) UnsubscribeByLink(ctx context.Context, link SubscriptionLink) error {
	op := OperationInfo{Service: "Subscriptions", Operation: "Unsubscribe", ResourceType: "subscription", IsMutation: true}
	return s.client.runByLink(ctx, op, "Unsubscribe", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.UnsubscribeAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// sendSubscription runs a subscription link read and converts its result.
func (s *SubscriptionsService) sendSubscription(ctx context.Context, op OperationInfo, operationID string, link SubscriptionLink, send func(ctx context.Context, target string) (*generated.GetSubscriptionResponse, error)) (result *Subscription, err error) {
	err = s.client.runByLink(ctx, op, operationID, string(link), func(ctx context.Context, target string) error {
		resp, err := send(ctx, target)
		if err != nil {
			return err
		}
		if err := checkResponse(resp.HTTPResponse, resp.Body); err != nil {
			return err
		}
		if resp.JSON200 == nil {
			return fmt.Errorf("unexpected empty response")
		}
		subscription := subscriptionFromGenerated(*resp.JSON200)
		result = &subscription
		return nil
	})
	if err != nil {
		return nil, err
	}
	return result, nil
}

// CompleteByLink completes the to-do a completion_url addresses (CompleteTodo,
// sent to the link).
func (s *TodosService) CompleteByLink(ctx context.Context, link TodoCompletionLink) error {
	op := OperationInfo{Service: "Todos", Operation: "Complete", ResourceType: "todo", IsMutation: true}
	return s.client.runByLink(ctx, op, "CompleteTodo", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.CompleteTodoAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// UncompleteByLink reopens the to-do a completion_url addresses
// (UncompleteTodo, sent to the link).
func (s *TodosService) UncompleteByLink(ctx context.Context, link TodoCompletionLink) error {
	op := OperationInfo{Service: "Todos", Operation: "Uncomplete", ResourceType: "todo", IsMutation: true}
	return s.client.runByLink(ctx, op, "UncompleteTodo", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.UncompleteTodoAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// CompleteByLink completes the step a completion_url addresses
// (CompleteSubtask, sent to the link).
func (s *SubtasksService) CompleteByLink(ctx context.Context, link SubtaskCompletionLink) error {
	op := OperationInfo{Service: "Subtasks", Operation: "Complete", ResourceType: "subtask", IsMutation: true}
	return s.client.runByLink(ctx, op, "CompleteSubtask", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.CompleteSubtaskAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}

// UncompleteByLink reopens the step a completion_url addresses
// (UncompleteSubtask, sent to the link).
func (s *SubtasksService) UncompleteByLink(ctx context.Context, link SubtaskCompletionLink) error {
	op := OperationInfo{Service: "Subtasks", Operation: "Uncomplete", ResourceType: "subtask", IsMutation: true}
	return s.client.runByLink(ctx, op, "UncompleteSubtask", string(link), func(ctx context.Context, target string) error {
		resp, err := s.client.parent.gen.UncompleteSubtaskAtURLWithResponse(ctx, target)
		if err != nil {
			return err
		}
		return checkResponse(resp.HTTPResponse, resp.Body)
	})
}
