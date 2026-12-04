package basecamp

import (
	"context"
	"fmt"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// LineupMarker represents a marker on the Basecamp Lineup.
type LineupMarker struct {
	ID        int64     `json:"id"`
	Name      string    `json:"name"`
	Date      string    `json:"date"`
	CreatedAt time.Time `json:"created_at"`
	UpdatedAt time.Time `json:"updated_at"`
}

// ListMarkersResult contains the results from listing lineup markers.
type ListMarkersResult struct {
	Markers []LineupMarker `json:"markers"`
}

// CreateMarkerRequest specifies the parameters for creating a lineup marker.
type CreateMarkerRequest struct {
	// Name is the marker name (required).
	Name string `json:"name"`
	// Date is the marker date in YYYY-MM-DD format (required).
	Date string `json:"date"`
}

// UpdateMarkerRequest specifies the parameters for updating a lineup marker.
type UpdateMarkerRequest struct {
	// Name is the marker name (optional).
	Name string `json:"name,omitempty"`
	// Date is the marker date in YYYY-MM-DD format (optional).
	Date string `json:"date,omitempty"`
}

// LineupService handles lineup marker operations.
type LineupService struct {
	client *AccountClient
}

// NewLineupService creates a new LineupService.
func NewLineupService(client *AccountClient) *LineupService {
	return &LineupService{client: client}
}

// CreateMarker creates a new marker on the lineup.
// Returns the created marker.
func (s *LineupService) CreateMarker(ctx context.Context, req *CreateMarkerRequest) (result *LineupMarker, err error) {
	op := OperationInfo{
		Service: "Lineup", Operation: "CreateMarker",
		ResourceType: "lineup_marker", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil || req.Name == "" {
		err = ErrUsage("marker name is required")
		return nil, err
	}
	if req.Date == "" {
		err = ErrUsage("marker date is required")
		return nil, err
	}

	date, err := requestDate("marker date", req.Date)
	if err != nil {
		return nil, err
	}

	body := generated.CreateLineupMarkerJSONRequestBody{
		Name: req.Name,
		Date: date,
	}

	resp, err := s.client.parent.gen.CreateLineupMarkerWithResponse(ctx, s.client.accountID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON201 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	marker := lineupMarkerFromGenerated(*resp.JSON201)
	return &marker, nil
}

// UpdateMarker updates an existing marker.
// markerID is the marker ID. Returns the updated marker.
func (s *LineupService) UpdateMarker(ctx context.Context, markerID int64, req *UpdateMarkerRequest) (result *LineupMarker, err error) {
	op := OperationInfo{
		Service: "Lineup", Operation: "UpdateMarker",
		ResourceType: "lineup_marker", IsMutation: true,
		ResourceID: markerID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req == nil {
		err = ErrUsage("update request is required")
		return nil, err
	}

	body := generated.UpdateLineupMarkerJSONRequestBody{}
	if req.Name != "" {
		body.Name = &req.Name
	}
	if body.Date, err = optionalRequestDate("marker date", req.Date); err != nil {
		return nil, err
	}

	resp, err := s.client.parent.gen.UpdateLineupMarkerWithResponse(ctx, s.client.accountID, markerID, body)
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

	marker := lineupMarkerFromGenerated(*resp.JSON200)
	return &marker, nil
}

// DeleteMarker deletes a marker.
// markerID is the marker ID.
func (s *LineupService) DeleteMarker(ctx context.Context, markerID int64) (err error) {
	op := OperationInfo{
		Service: "Lineup", Operation: "DeleteMarker",
		ResourceType: "lineup_marker", IsMutation: true,
		ResourceID: markerID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.DeleteLineupMarkerWithResponse(ctx, s.client.accountID, markerID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// ListMarkers returns all markers for the account.
func (s *LineupService) ListMarkers(ctx context.Context) (result *ListMarkersResult, err error) {
	op := OperationInfo{
		Service: "Lineup", Operation: "ListMarkers",
		ResourceType: "lineup_marker", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.ListLineupMarkersWithResponse(ctx, s.client.accountID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	markers := []LineupMarker{}
	if resp.JSON200 != nil {
		for _, gm := range *resp.JSON200 {
			markers = append(markers, lineupMarkerFromGenerated(gm))
		}
	}

	return &ListMarkersResult{Markers: markers}, nil
}

// lineupMarkerFromGenerated converts a generated LineupMarker to our clean type.
func lineupMarkerFromGenerated(gm generated.LineupMarker) LineupMarker {
	return LineupMarker{
		ID:        gm.Id,
		Name:      gm.Name,
		Date:      gm.Date.String(),
		CreatedAt: gm.CreatedAt,
		UpdatedAt: gm.UpdatedAt,
	}
}
