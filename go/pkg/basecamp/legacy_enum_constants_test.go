package basecamp

import "testing"

// TestReleasedFilingStatusConstants: the FilingStatus spellings v0.40.0
// shipped stay, as deprecated aliases of the prefixed names. Naming each one
// here is the guard: removing an alias stops this file from building.
func TestReleasedFilingStatusConstants(t *testing.T) {
	for _, c := range []struct {
		legacy, prefixed FilingStatus
		wire             string
	}{
		{FilingCompleted, FilingStatusCompleted, "completed"},
		{FilingFailed, FilingStatusFailed, "failed"},
		{FilingPending, FilingStatusPending, "pending"},
		{FilingProcessing, FilingStatusProcessing, "processing"},
	} {
		if c.legacy != c.prefixed || string(c.legacy) != c.wire {
			t.Errorf("legacy %q, prefixed %q, want both %q", c.legacy, c.prefixed, c.wire)
		}
	}
}
