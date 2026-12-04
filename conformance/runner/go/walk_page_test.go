package main

import (
	"encoding/json"
	"testing"
)

// configOverrides.page reaches a walk whatever its value: page 0 and negative
// pages are cases (SPEC §8), and the SDK, not the runner, must leave them off
// the first request. An int field read 0 as absent, so the page-0 case never
// reached the SDK.
func TestWalkPage_ForwardsEveryNamedPage(t *testing.T) {
	for _, tt := range []struct {
		fixture   string
		wantPage  int
		wantGiven bool
	}{
		{`{}`, 0, false},
		{`{"configOverrides": {}}`, 0, false},
		{`{"configOverrides": {"maxItems": 2}}`, 0, false},
		{`{"configOverrides": {"page": 0}}`, 0, true},
		{`{"configOverrides": {"page": -1}}`, -1, true},
		{`{"configOverrides": {"page": 3}}`, 3, true},
	} {
		var tc TestCase
		if err := json.Unmarshal([]byte(tt.fixture), &tc); err != nil {
			t.Fatalf("%s: %v", tt.fixture, err)
		}
		page, given := walkPage(tc)
		if page != tt.wantPage || given != tt.wantGiven {
			t.Errorf("walkPage(%s) = (%d, %v), want (%d, %v)", tt.fixture, page, given, tt.wantPage, tt.wantGiven)
		}
	}
}
