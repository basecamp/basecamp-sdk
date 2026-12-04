package basecamp

import (
	"context"
	"encoding/json"
	"fmt"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// NavigationPings is what Basecamp's navigation shows for Pings: every unread
// Ping and, up to the limit asked for, the most recently active ones.
type NavigationPings = generated.GetNavigationPingsResponseContent

// NavigationPingUnread is an unread Ping as the navigation renders it: the
// Ping plus its unread count, the times it was read and went unread, and an
// excerpt of its latest line.
type NavigationPingUnread = generated.NavigationPingUnread

// NavigationPingRecent is a recently active Ping as the navigation renders it.
type NavigationPingRecent = generated.NavigationPingRecent

// NavigationPingsOptions narrows InternalService.NavigationPings.
type NavigationPingsOptions struct {
	// Limit is how many recent Pings to return, 1 to 100. Zero leaves it to
	// BC3, which uses 10.
	Limit int32
}

// InternalService handles operations only first-party clients (Basecamp's own
// apps and CLI) may call.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); personal
// access tokens and other OAuth clients are refused (404). Unstable: may
// change or disappear without a major version.
type InternalService struct {
	client *AccountClient
}

// NewInternalService creates a new InternalService.
func NewInternalService(client *AccountClient) *InternalService {
	return &InternalService{client: client}
}

// NavigationPings returns the caller's unread Pings and their most recently
// active ones, as the navigation menu shows them. A caller who cannot ping
// gets 403.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); personal
// access tokens and other OAuth clients are refused (404). Unstable: may
// change or disappear without a major version.
func (s *InternalService) NavigationPings(ctx context.Context, opts *NavigationPingsOptions) (result *NavigationPings, err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "NavigationPings",
		ResourceType: "ping", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	var params *generated.GetNavigationPingsParams
	if opts != nil && opts.Limit != 0 {
		if opts.Limit < 1 || opts.Limit > 100 {
			err = ErrUsage("limit must be between 1 and 100")
			return nil, err
		}
		limit := opts.Limit
		params = &generated.GetNavigationPingsParams{Limit: &limit}
	}
	resp, err := s.client.parent.gen.GetNavigationPingsWithResponse(ctx, s.client.accountID, params)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON200 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}
	return resp.JSON200, nil
}

// NavigationAssignments returns the caller's assignments as the navigation
// menu shows them: the prioritized ones in Up Next order, then up to ten
// others, due recently or soon and then undated.
//
// Internal: first-party clients only (Basecamp's own apps and CLI); personal
// access tokens and other OAuth clients are refused (404). Unstable: may
// change or disappear without a major version.
func (s *InternalService) NavigationAssignments(ctx context.Context) (result *MyAssignmentsResult, err error) {
	op := OperationInfo{
		Service: "Internal", Operation: "NavigationAssignments",
		ResourceType: "my_assignment", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetNavigationAssignmentsWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	var assignments MyAssignmentsResult
	if err = json.Unmarshal(resp.Body, &assignments); err != nil {
		return nil, fmt.Errorf("failed to parse navigation assignments: %w", err)
	}
	return &assignments, nil
}
