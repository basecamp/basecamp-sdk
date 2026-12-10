//! Reports: the generated wire methods plus the merged upcoming schedule of SPEC §18
//! "Merged Upcoming Schedule".
//!
//! `GetUpcomingSchedule` and `GetMyUpcomingSchedule` answer the window's non-recurring
//! entries and its recurring occurrences as two arrays, each sorted on its own, so a
//! caller that reads only `schedule_entries` loses every repeating event and one that
//! concatenates the two gets a list out of start order.
//! [`ReportsService::upcoming_merged`] and [`ReportsService::my_upcoming_schedule_merged`]
//! answer them as one list, in the order bc3's web calendar uses.
//!
//! Both are read-only composites over one generated read each: they make no request of
//! their own and mint no operation identity, so hooks see `GetUpcomingSchedule` or
//! `GetMyUpcomingSchedule` (SPEC §18 rule 3). Request options ride on the
//! [`AccountClient`](crate::AccountClient) scope the service came from
//! ([`AccountClient::with_request_options`](crate::AccountClient::with_request_options)),
//! and reach the read as given, cache policy included (rule 7).

pub use crate::generated::services::reports::{
    GetAssignedTodosParams, GetOverdueTodosParams, GetPersonProgressParams,
    GetProgressReportParams, ReportsService,
};

use jiff::tz::Offset;
use serde::{Deserialize, Serialize};

use crate::error::Error;
use crate::generated::types::{UpcomingAssignable, UpcomingScheduleEntry};
use crate::types::{Date, DateTime, FlexibleTime, FlexibleTimeValue};

/// What [`ReportsService::upcoming_merged`] and
/// [`ReportsService::my_upcoming_schedule_merged`] answer: the read's two entry arrays as
/// one list, and its assignables as they arrived.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
#[non_exhaustive]
pub struct MergedUpcomingSchedule {
    /// `schedule_entries` and `recurring_schedule_entry_occurrences` merged, each element
    /// exactly as decoded, in upcoming-first order (see
    /// [`ReportsService::upcoming_merged`]). Nothing is deduplicated: every occurrence of
    /// one repeating entry carries that entry's `id`, so an element is identified by
    /// `id` with `starts_at`, never `id` alone.
    pub schedule_entries: Vec<UpcomingScheduleEntry>,
    /// The read's `assignables`, untouched, in wire order.
    pub assignables: Vec<UpcomingAssignable>,
}

impl ReportsService<'_> {
    /// [`upcoming`](Self::upcoming) with its two entry arrays merged into one list.
    ///
    /// Makes exactly one `GetUpcomingSchedule` read with this window and answers its
    /// `schedule_entries` and `recurring_schedule_entry_occurrences` as one
    /// `schedule_entries` list, ordered by the key bc3's
    /// `Recording::Scheduled#upcoming_first_key` uses when it merges entries with
    /// occurrences:
    ///
    /// 1. an element whose `starts_at`, as a UTC calendar date, is before
    ///    `window_starts_on` sorts after every element that is not;
    /// 2. then by `starts_at` as an instant: a bare date is midnight UTC that day, a
    ///    timestamp the instant its offset names, never compared as text;
    /// 3. then by `id`, ascending;
    /// 4. then by position in the read, `schedule_entries` before the occurrences, each
    ///    in wire order, so the order is total whatever the sort's stability.
    ///
    /// Nothing is deduplicated: the occurrences of one repeating entry share its `id`, so
    /// an element's identity is `id` with `starts_at`. `assignables` are returned as the
    /// read answered them.
    ///
    /// `window_starts_on` must be a `YYYY-MM-DD` calendar date: anything else is refused
    /// with a `usage` error before any request, since the order needs it as a date.
    /// `window_ends_on` is sent as given, for the server to judge. A failed read is this
    /// call's error, unchanged.
    pub async fn upcoming_merged(
        &self,
        window_starts_on: &str,
        window_ends_on: &str,
    ) -> Result<MergedUpcomingSchedule, Error> {
        let starts_on = window_start(window_starts_on)?;
        let read = self.upcoming(window_starts_on, window_ends_on).await?;
        merge(
            starts_on,
            read.schedule_entries,
            read.recurring_schedule_entry_occurrences,
            read.assignables,
        )
    }

    /// [`my_upcoming_schedule`](Self::my_upcoming_schedule) with its two entry arrays
    /// merged into one list: one `GetMyUpcomingSchedule` read, merged and ordered exactly
    /// as [`upcoming_merged`](Self::upcoming_merged) does (bc3's
    /// `Recording::Scheduled#upcoming_first_key`, then position in the read). No
    /// deduplication: an element's identity is `id` with `starts_at`. A
    /// `window_starts_on` that is not `YYYY-MM-DD` is a `usage` error before any request.
    pub async fn my_upcoming_schedule_merged(
        &self,
        window_starts_on: &str,
        window_ends_on: &str,
    ) -> Result<MergedUpcomingSchedule, Error> {
        let starts_on = window_start(window_starts_on)?;
        let read = self
            .my_upcoming_schedule(window_starts_on, window_ends_on)
            .await?;
        merge(
            starts_on,
            read.schedule_entries,
            read.recurring_schedule_entry_occurrences,
            read.assignables,
        )
    }
}

/// The window's first day, read as `FlexibleTime` reads a date: `YYYY-MM-DD`, every field
/// padded, a real calendar day.
fn window_start(window_starts_on: &str) -> Result<Date, Error> {
    FlexibleTime::from(window_starts_on).date().ok_or_else(|| {
        Error::usage(format!(
            "window_starts_on must be a YYYY-MM-DD date, got {window_starts_on:?}"
        ))
        .with_hint("The merge orders by whether an entry started before the window's first day.")
    })
}

/// The full sort key of one element: started before the window, start instant, id, and
/// position in the read.
type Key = (bool, DateTime, i64, usize);

fn merge(
    starts_on: Date,
    entries: Vec<UpcomingScheduleEntry>,
    occurrences: Vec<UpcomingScheduleEntry>,
    assignables: Vec<UpcomingAssignable>,
) -> Result<MergedUpcomingSchedule, Error> {
    let mut keyed = entries
        .into_iter()
        .chain(occurrences)
        .enumerate()
        .map(|(position, entry)| {
            let (day, instant) = start(&entry)?;
            Ok(((day < starts_on, instant, entry.id, position), entry))
        })
        .collect::<Result<Vec<(Key, UpcomingScheduleEntry)>, Error>>()?;
    // The key is total (position breaks every tie), so an unstable sort is exact.
    keyed.sort_unstable_by_key(|(key, _)| *key);
    Ok(MergedUpcomingSchedule {
        schedule_entries: keyed.into_iter().map(|(_, entry)| entry).collect(),
        assignables,
    })
}

/// An element's start as its UTC calendar date and its instant. A bare date is midnight
/// UTC on that day, as bc3's `in_time_zone` reads it on the API host. Decoding already
/// refuses a `starts_at` that is neither form; one that reaches here anyway is a malformed
/// response, never sorted somewhere.
fn start(entry: &UpcomingScheduleEntry) -> Result<(Date, DateTime), Error> {
    match entry.starts_at.value() {
        Some(FlexibleTimeValue::DateTime(instant)) => {
            Ok((Date(Offset::UTC.to_datetime(instant).date()), instant))
        }
        Some(FlexibleTimeValue::Date(day)) => Offset::UTC
            .to_timestamp(day.0.to_datetime(jiff::civil::Time::midnight()))
            .map(|midnight| (day, midnight))
            .map_err(|error| unreadable(entry, &error.to_string())),
        None => Err(unreadable(
            entry,
            "expected a YYYY-MM-DD date or an RFC 3339 timestamp",
        )),
    }
}

fn unreadable(entry: &UpcomingScheduleEntry, why: &str) -> Error {
    Error::malformed_response(format!(
        "upcoming schedule entry {} has starts_at {:?}: {why}",
        entry.id,
        entry.starts_at.as_str()
    ))
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]

    use super::*;
    use crate::error::ErrorCode;
    use serde_json::json;

    fn entry(id: i64, starts_at: &str, comments_count: i32) -> UpcomingScheduleEntry {
        serde_json::from_value(json!({
            "id": id,
            "status": "active",
            "visible_to_clients": false,
            "url": format!("https://3.basecampapi.com/999/buckets/1/schedule_entries/{id}.json"),
            "app_url": format!("https://3.basecamp.com/999/buckets/1/schedule_entries/{id}"),
            "type": "ScheduleEntry",
            "summary": "Entry",
            "all_day": starts_at.len() == 10,
            "recurring": false,
            "starts_at": starts_at,
            "ends_at": starts_at,
            "creator": {
                "id": 1,
                "name": "Victor Cooper",
                "avatar_url": "https://3.basecampapi.com/999/people/1/avatar"
            },
            "participants": [],
            "bucket": { "id": 1, "name": "The Leto Laptop" },
            "comments_count": comments_count
        }))
        .unwrap()
    }

    fn order(merged: &MergedUpcomingSchedule) -> Vec<(i64, i32)> {
        merged
            .schedule_entries
            .iter()
            .map(|e| (e.id, e.comments_count))
            .collect()
    }

    fn june(day: i8) -> Date {
        Date(jiff::civil::date(2026, 6, day))
    }

    #[test]
    fn merges_in_upcoming_first_order() {
        let entries = vec![
            entry(100, "2026-05-30T09:00:00.000Z", 1),
            entry(50, "2026-05-31", 2),
            entry(60, "2026-06-01", 3),
            entry(300, "2026-06-03T10:00:00.000Z", 4),
            entry(200, "2026-06-10", 5),
        ];
        let occurrences = vec![
            entry(700, "2026-05-31T23:00:00.000-02:00", 10),
            entry(500, "2026-06-02T15:00:00.000Z", 6),
            entry(250, "2026-06-03T11:00:00.000+02:00", 7),
            entry(500, "2026-06-09T15:00:00.000Z", 8),
            entry(150, "2026-06-10T00:00:00.000Z", 9),
        ];
        let merged = merge(june(1), entries, occurrences, vec![]).unwrap();
        assert_eq!(
            order(&merged),
            vec![
                (60, 3),
                (700, 10),
                (500, 6),
                (250, 7),
                (300, 4),
                (500, 8),
                (150, 9),
                (200, 5),
                (100, 1),
                (50, 2)
            ]
        );
    }

    #[test]
    fn full_ties_keep_read_position_entries_before_occurrences() {
        let merged = merge(
            june(1),
            vec![entry(1, "2026-06-02", 1), entry(1, "2026-06-02", 2)],
            vec![entry(1, "2026-06-02T00:00:00Z", 3)],
            vec![],
        )
        .unwrap();
        assert_eq!(order(&merged), vec![(1, 1), (1, 2), (1, 3)]);
        // Reversed read: position, not stability, decides.
        let merged = merge(
            june(1),
            vec![entry(1, "2026-06-02T00:00:00Z", 3)],
            vec![entry(1, "2026-06-02", 2), entry(1, "2026-06-02", 1)],
            vec![],
        )
        .unwrap();
        assert_eq!(order(&merged), vec![(1, 3), (1, 2), (1, 1)]);
    }

    #[test]
    fn an_unreadable_start_is_a_malformed_response() {
        let mut bad = entry(9, "2026-06-02", 1);
        bad.starts_at = FlexibleTime::from("June 2");
        let error = merge(june(1), vec![bad], vec![], vec![]).unwrap_err();
        assert_eq!(error.code(), ErrorCode::ApiError);
    }

    #[test]
    fn the_window_start_is_a_padded_calendar_date() {
        assert_eq!(window_start("2026-06-01").unwrap(), june(1));
        for bad in [
            "June 1, 2026",
            "2026-6-1",
            "2026-02-30",
            "20260601",
            "2026-06-01T00:00:00Z",
            "",
        ] {
            assert_eq!(
                window_start(bad).unwrap_err().code(),
                ErrorCode::Usage,
                "{bad:?}"
            );
        }
    }
}
