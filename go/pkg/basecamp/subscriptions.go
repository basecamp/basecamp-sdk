package basecamp

import (
	"context"
	"fmt"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// Subscription represents the subscription state for a recording.
type Subscription struct {
	Subscribed  bool     `json:"subscribed"`
	Count       int      `json:"count"`
	URL         string   `json:"url"`
	Subscribers []Person `json:"subscribers"`
}

// UpdateSubscriptionRequest specifies the parameters for updating subscriptions.
type UpdateSubscriptionRequest struct {
	// Subscriptions is a list of person IDs to subscribe to the recording.
	Subscriptions []int64 `json:"subscriptions,omitempty"`
	// Unsubscriptions is a list of person IDs to unsubscribe from the recording.
	Unsubscriptions []int64 `json:"unsubscriptions,omitempty"`
}

// SubscriptionsService handles subscription operations on recordings.
type SubscriptionsService struct {
	client *AccountClient
}

// NewSubscriptionsService creates a new SubscriptionsService.
func NewSubscriptionsService(client *AccountClient) *SubscriptionsService {
	return &SubscriptionsService{client: client}
}

// SubscriptionGetOptions specifies options for reading a subscription.
type SubscriptionGetOptions struct {
	// Page is which page of Subscribers to read, 50 to a page. Zero reads the
	// first; a page past the last one has none.
	Page int
}

// Get returns the subscription information for a recording. Count is everyone
// who is subscribed; Subscribers holds up to 50 of them, and opts reads the
// rest a page at a time.
func (s *SubscriptionsService) Get(ctx context.Context, recordingID int64, opts ...*SubscriptionGetOptions) (result *Subscription, err error) {
	op := OperationInfo{
		Service: "Subscriptions", Operation: "Get",
		ResourceType: "subscription", IsMutation: false,
		ResourceID: recordingID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if len(opts) > 1 {
		err = ErrUsage("Get accepts at most one SubscriptionGetOptions argument")
		return nil, err
	}
	params := &generated.GetSubscriptionParams{}
	if len(opts) > 0 && opts[0] != nil && opts[0].Page > 0 {
		if params.Page, err = pageParam(ctx, opts[0].Page); err != nil {
			return nil, err
		}
	}

	resp, err := s.client.parent.gen.GetSubscriptionWithResponse(ctx, s.client.accountID, recordingID, params)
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

	subscription := subscriptionFromGenerated(*resp.JSON200)
	return &subscription, nil
}

// Subscribe subscribes the current user to the recording.
// Returns the updated subscription information.
func (s *SubscriptionsService) Subscribe(ctx context.Context, recordingID int64) (result *Subscription, err error) {
	op := OperationInfo{
		Service: "Subscriptions", Operation: "Subscribe",
		ResourceType: "subscription", IsMutation: true,
		ResourceID: recordingID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.SubscribeWithResponse(ctx, s.client.accountID, recordingID)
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

	subscription := subscriptionFromGenerated(*resp.JSON200)
	return &subscription, nil
}

// Unsubscribe unsubscribes the current user from the recording.
// Returns nil on success (204 No Content).
func (s *SubscriptionsService) Unsubscribe(ctx context.Context, recordingID int64) (err error) {
	op := OperationInfo{
		Service: "Subscriptions", Operation: "Unsubscribe",
		ResourceType: "subscription", IsMutation: true,
		ResourceID: recordingID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.UnsubscribeWithResponse(ctx, s.client.accountID, recordingID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Update batch modifies subscriptions by adding or removing specific users.
// Returns the updated subscription information.
func (s *SubscriptionsService) Update(ctx context.Context, recordingID int64, req *UpdateSubscriptionRequest) (result *Subscription, err error) {
	op := OperationInfo{
		Service: "Subscriptions", Operation: "Update",
		ResourceType: "subscription", IsMutation: true,
		ResourceID: recordingID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || (len(req.Subscriptions) == 0 && len(req.Unsubscriptions) == 0) {
		err = ErrUsage("at least one of subscriptions or unsubscriptions must be specified")
		return nil, err
	}

	body := generated.UpdateSubscriptionJSONRequestBody{}
	if len(req.Subscriptions) > 0 {
		body.Subscriptions = &req.Subscriptions
	}
	if len(req.Unsubscriptions) > 0 {
		body.Unsubscriptions = &req.Unsubscriptions
	}

	resp, err := s.client.parent.gen.UpdateSubscriptionWithResponse(ctx, s.client.accountID, recordingID, body)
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

	subscription := subscriptionFromGenerated(*resp.JSON200)
	return &subscription, nil
}

// subscriptionFromGenerated converts a generated Subscription to our clean type.
func subscriptionFromGenerated(gs generated.Subscription) Subscription {
	s := Subscription{
		Subscribed: gs.Subscribed,
		Count:      int(gs.Count),
		URL:        gs.Url,
	}

	s.Subscribers = mapSlice(gs.Subscribers, personFromGenerated)

	return s
}
