package basecamp

// Merged upcoming schedule (SPEC.md §18 "Merged Upcoming Schedule").
//
// GetUpcomingSchedule and GetMyUpcomingSchedule answer schedule entries and
// recurring occurrences in two arrays, each sorted on its own, so a caller
// that reads only ScheduleEntries loses every repeating event and one that
// concatenates the two gets a list out of start order. The composites below
// merge the two the way bc3's web calendar does.
//
// This is hand-written composition over the Go service wrappers, which are
// themselves the generated operations (AGENTS.md; SPEC.md §18). It makes no
// wire request of its own and mints no operation identity: hooks see the one
// read under its own name (§18 rule 3), and the caller's request options and
// cache policy ride on ctx to that read unchanged (§18 rule 7).

import (
	"cmp"
	"context"
	"fmt"
	"slices"
	"time"
)

// MergedUpcomingSchedule is what UpcomingScheduleMerged and
// MyUpcomingScheduleMerged return: the read's schedule entries and recurring
// occurrences as one list in bc3's upcoming-first order, and the read's
// assignables in wire order.
//
// Nothing is deduplicated. Every occurrence of a repeating entry carries that
// entry's ID, so an element's identity in ScheduleEntries is ID with StartsAt,
// never ID alone.
type MergedUpcomingSchedule struct {
	// ScheduleEntries is schedule_entries and
	// recurring_schedule_entry_occurrences merged, each element exactly as
	// decoded. Never nil.
	ScheduleEntries []UpcomingScheduleEntry `json:"schedule_entries"`
	// Assignables is the read's own assignables, untouched, in wire order.
	// Never nil.
	Assignables []UpcomingAssignable `json:"assignables"`
}

// UpcomingScheduleMerged reads the upcoming schedule for the window with
// UpcomingSchedule (GetUpcomingSchedule, one request) and merges its
// schedule_entries with its recurring_schedule_entry_occurrences into one
// list, as bc3's web calendar answers them.
//
// The merged list is ordered by bc3's Recording::Scheduled#upcoming_first_key
// (app/models/recording/scheduled.rb): elements whose StartsAt falls on a UTC
// calendar date before startDate go after all others; then StartsAt as an
// instant (a bare all-day date is midnight UTC that day, a timestamp the
// instant it names, never compared as text); then ID ascending; then position
// in the read, schedule entries before occurrences, each in wire order. The
// key applies at every length, so the order is total and stable across SDKs.
// Assignables are returned as the read answered them.
//
// Occurrences of one repeating entry share its ID: identify a merged element
// by ID with StartsAt. Nothing is deduplicated.
//
// startDate must be a YYYY-MM-DD calendar date; anything else is refused with
// a usage error before any request. endDate is passed to UpcomingSchedule,
// whose own guard refuses an empty or malformed one as usage too. An error
// from the read is returned unchanged. An entry whose starts_at decoded to no
// value (null or "") fails the call rather than sorting somewhere.
func (s *ReportsService) UpcomingScheduleMerged(ctx context.Context, startDate, endDate string) (*MergedUpcomingSchedule, error) {
	windowStart, err := parseMergedWindowStart(startDate)
	if err != nil {
		return nil, err
	}
	resp, err := s.UpcomingSchedule(ctx, startDate, endDate)
	if err != nil {
		return nil, err
	}
	if resp == nil {
		// The generated read decodes only a JSON body; a 200 with anything
		// else (a proxy's HTML page) comes back as no result and no error
		// here, where MyUpcomingSchedule and the other raw reads answer
		// "unexpected empty response". Answer the same, so both composites
		// fail alike; typing that error is a sweep of every Go read.
		return nil, fmt.Errorf("unexpected empty response")
	}
	return mergeUpcomingSchedule(windowStart, resp.ScheduleEntries, resp.RecurringScheduleEntryOccurrences, resp.Assignables)
}

// MyUpcomingScheduleMerged is UpcomingScheduleMerged over MyUpcomingSchedule
// (GetMyUpcomingSchedule, one request): the caller's own schedule entries and
// recurring occurrences merged into one list in bc3's upcoming-first order
// (Recording::Scheduled#upcoming_first_key: started before the window last,
// then start instant, then ID, then read position), and the caller's
// assignables in wire order.
//
// Occurrences of one repeating entry share its ID: identify a merged element
// by ID with StartsAt. Nothing is deduplicated. startDate must be a
// YYYY-MM-DD calendar date, refused as usage before any request otherwise;
// an error from the read is returned unchanged.
func (s *ReportsService) MyUpcomingScheduleMerged(ctx context.Context, startDate, endDate string) (*MergedUpcomingSchedule, error) {
	windowStart, err := parseMergedWindowStart(startDate)
	if err != nil {
		return nil, err
	}
	resp, err := s.MyUpcomingSchedule(ctx, startDate, endDate)
	if err != nil {
		return nil, err
	}
	if resp == nil {
		// The generated read decodes only a JSON body; a 200 with anything
		// else (a proxy's HTML page) comes back as no result and no error
		// here, where MyUpcomingSchedule and the other raw reads answer
		// "unexpected empty response". Answer the same, so both composites
		// fail alike; typing that error is a sweep of every Go read.
		return nil, fmt.Errorf("unexpected empty response")
	}
	return mergeUpcomingSchedule(windowStart, resp.ScheduleEntries, resp.RecurringScheduleEntryOccurrences, resp.Assignables)
}

// parseMergedWindowStart reads the window's first day strictly as a
// YYYY-MM-DD calendar date, as midnight UTC. time.Parse refuses "" and
// impossible dates such as 2026-02-30, unlike types.ParseDate, which accepts "".
func parseMergedWindowStart(startDate string) (time.Time, error) {
	t, err := time.Parse(time.DateOnly, startDate)
	if err != nil {
		return time.Time{}, ErrUsage("window_starts_on must be a YYYY-MM-DD date")
	}
	return t, nil
}

// upcomingMergeItem is one element of the merge with its position in the read.
type upcomingMergeItem struct {
	entry    UpcomingScheduleEntry
	position int
	before   bool
}

// mergeUpcomingSchedule merges entries then occurrences under bc3's
// upcoming_first_key with an explicit position tiebreak, so the order never
// depends on the sort's stability.
func mergeUpcomingSchedule(windowStart time.Time, entries, occurrences []UpcomingScheduleEntry, assignables []UpcomingAssignable) (*MergedUpcomingSchedule, error) {
	// bc3 renders all three arrays every time; JSON [] decodes to a non-nil
	// empty slice, so a nil one was absent or null: a malformed body, not an
	// empty schedule (SPEC §6).
	for _, member := range []struct {
		name    string
		missing bool
	}{
		{"schedule_entries", entries == nil},
		{"recurring_schedule_entry_occurrences", occurrences == nil},
		{"assignables", assignables == nil},
	} {
		if member.missing {
			return nil, upcomingMalformed("has no " + member.name + " array")
		}
	}
	items := make([]upcomingMergeItem, 0, len(entries)+len(occurrences))
	for _, list := range [][]UpcomingScheduleEntry{entries, occurrences} {
		for _, entry := range list {
			// Id is a plain int64, so an absent or null id decodes to 0. bc3
			// ids are positive; refuse 0 rather than invent an identity and
			// sort by it.
			if entry.Id <= 0 {
				return nil, upcomingMalformed("has an entry without a positive id")
			}
			// FlexibleTime decodes JSON null and "" to a zero time without error,
			// so the decoder has not refused them; refuse them here rather than
			// sort them as the year 1.
			if entry.StartsAt.IsZero() && !entry.StartsAt.DateOnly() {
				return nil, upcomingMalformed(fmt.Sprintf("entry %d has a starts_at that is neither a date nor a timestamp", entry.Id))
			}
			items = append(items, upcomingMergeItem{
				entry:    entry,
				position: len(items),
				// The UTC calendar date is before the window's first day exactly
				// when the instant is before that day's midnight UTC.
				before: entry.StartsAt.UTC().Before(windowStart),
			})
		}
	}

	slices.SortFunc(items, func(a, b upcomingMergeItem) int {
		if a.before != b.before {
			if a.before {
				return 1
			}
			return -1
		}
		if c := a.entry.StartsAt.Compare(b.entry.StartsAt.Time); c != 0 {
			return c
		}
		if c := cmp.Compare(a.entry.Id, b.entry.Id); c != 0 {
			return c
		}
		return cmp.Compare(a.position, b.position)
	})

	merged := make([]UpcomingScheduleEntry, len(items))
	for i, item := range items {
		merged[i] = item.entry
	}
	kept := make([]UpcomingAssignable, len(assignables))
	copy(kept, assignables)
	return &MergedUpcomingSchedule{ScheduleEntries: merged, Assignables: kept}, nil
}

// upcomingMalformed is the statusless api_error for a 2xx upcoming schedule
// the merge cannot read whole. Statusless by SPEC §6: the transport succeeded,
// so no HTTP status describes it, and re-requesting cannot repair the body.
func upcomingMalformed(what string) error {
	return &Error{
		Code:      CodeAPI,
		Message:   truncate("the upcoming schedule " + what),
		Retryable: false,
	}
}
