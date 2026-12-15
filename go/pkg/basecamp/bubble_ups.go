package basecamp

import (
	"context"
	"fmt"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// BubbleUpsService handles bubbling a recording up (and back down) in the
// current user's readings — the BC5 successor to "save". Create and Delete
// answer 204 No Content; Get reports the current state.
type BubbleUpsService struct {
	client *AccountClient
}

// NewBubbleUpsService creates a new BubbleUpsService.
func NewBubbleUpsService(client *AccountClient) *BubbleUpsService {
	return &BubbleUpsService{client: client}
}

// Create bubbles up the recording for the current user, resurfacing it in the
// user's readings. at controls timing: "now" bubbles up immediately, and a
// scheduling keyword ("today", "tomorrow", "weekend", "next_week") or an ISO8601
// date schedules it to resurface later. bc3 currently requires a value — a nil
// at omits the field and errors server-side (Date.iso8601(nil)) — so pass a
// pointer to "now" for the immediate case. Idempotent: bubbling up an
// already-bubbled recording is set-membership and still succeeds (204).
func (s *BubbleUpsService) Create(ctx context.Context, recordingID int64, at *string) (err error) {
	op := OperationInfo{
		Service: "BubbleUps", Operation: "Create",
		ResourceType: "bubble_up", IsMutation: true,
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

	body := generated.CreateBubbleUpJSONRequestBody{At: at}
	resp, err := s.client.parent.gen.CreateBubbleUpWithResponse(ctx, s.client.accountID, recordingID, body)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Delete pops the current user's bubble-up from the recording. Idempotent:
// popping an absent bubble-up also succeeds (204 either way).
func (s *BubbleUpsService) Delete(ctx context.Context, recordingID int64) (err error) {
	op := OperationInfo{
		Service: "BubbleUps", Operation: "Delete",
		ResourceType: "bubble_up", IsMutation: true,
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

	resp, err := s.client.parent.gen.DeleteBubbleUpWithResponse(ctx, s.client.accountID, recordingID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// BubbleUpStatus is the current user's bubble-up of one recording.
type BubbleUpStatus struct {
	// Bubbled is true while the recording is bubbled up for the current user.
	Bubbled bool `json:"bubbled"`
	// BubbleUpAt is when a scheduled bubble-up resurfaces the recording; nil
	// when none is scheduled, including while it is bubbled up now.
	BubbleUpAt *time.Time `json:"bubble_up_at"`
}

func bubbleUpStatusFromGenerated(g generated.BubbleUpStatus) *BubbleUpStatus {
	return &BubbleUpStatus{Bubbled: g.Bubbled, BubbleUpAt: g.BubbleUpAt}
}

// Get reports whether the recording is bubbled up for the current user, and
// when a scheduled bubble-up will resurface it. A recording the current user
// can't see answers 404.
func (s *BubbleUpsService) Get(ctx context.Context, recordingID int64) (result *BubbleUpStatus, err error) {
	op := OperationInfo{
		Service: "BubbleUps", Operation: "Get",
		ResourceType: "bubble_up", IsMutation: false,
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

	resp, err := s.client.parent.gen.GetBubbleUpWithResponse(ctx, s.client.accountID, recordingID)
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
	return bubbleUpStatusFromGenerated(*resp.JSON200), nil
}
