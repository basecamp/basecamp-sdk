//! Schedules: the generated wire methods plus the `update_entry` and `edit_entry`
//! composites of SPEC §5 (Schedule Entries).
//!
//! Basecamp keeps every field an entry update leaves out (bc3#15113): an omitted field is
//! unchanged, and `""`, `[]` or `false` clears it. [`SchedulesService::update_entry`]
//! reads the entry only to refuse a recurring one, then sends one PUT of exactly the
//! fields its caller set: nothing from the read is written.
//! [`SchedulesService::replace_entry`] writes the whole writable state: it sends an unset
//! `summary` or `description` as `""` and an unset `all_day` as `false`, and leaves
//! `participant_ids`, `url` and `highlighted` off the wire unless set.
//!
//! [`SchedulesService::edit_entry`] reads the entry, hands its closure the writable
//! state behind setters that record assignment, and PUTs only the fields the closure set,
//! through the same partial write `update_entry` uses; a closure that sets none sends no
//! PUT. The join link is seeded from the response's `join_url`, because the entry's own
//! `url` is its Basecamp API URL.
//!
//! Recurring entries are not served by the composites: BC3 redirects both reads and
//! writes of one to its occurrence, and the SDK follows no redirect of a write (SPEC §13
//! "Redirect Handling"), so `replace_entry` on a recurring entry returns an unexplained
//! 302 as an api error. `update_entry` and `edit_entry` therefore read first, through
//! [`SchedulesService::get_entry`] revalidating, and refuse a read carrying a
//! `recurrence_schedule`, or another entry's id, with a usage error before the closure
//! runs or a PUT is sent; hooks observe `GetScheduleEntry` then `ReplaceScheduleEntry`.
//! Read one occurrence with `get_entry_occurrence`.
//!
//! `update_entry` sends only the fields its caller set and `edit_entry` only those its
//! closure set: a concurrent write to one of those between the GET and the PUT is
//! overwritten, last write wins, with a window of one round-trip, and a concurrent write
//! to any other field survives.

pub use crate::generated::services::schedules::{ListScheduleEntriesParams, SchedulesService};

use serde::Serialize;

use crate::error::Error;
use crate::generated::types::ScheduleEntry;
use crate::types::FlexibleTime;

/// The fields a [`SchedulesService::update_entry`] may set. A `None` member stays off the
/// wire and Basecamp leaves it unchanged; a `Some` member is sent as given, so
/// `Some(String::new())`, `Some(vec![])` and `Some(false)` are clears.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct UpdateScheduleEntryRequest {
    /// Plain-text summary. Cleared, the entry reads back as "Untitled".
    pub summary: Option<String>,
    /// Rich text description (HTML).
    pub description: Option<String>,
    /// Whether the entry spans whole days.
    pub all_day: Option<bool>,
    /// The start, a bare date for an all-day entry or a full timestamp otherwise, sent
    /// verbatim.
    pub starts_at: Option<FlexibleTime>,
    /// The end. See `starts_at` for the date-versus-timestamp rule.
    pub ends_at: Option<FlexibleTime>,
    /// Replaces the participants; `Some(vec![])` clears them.
    pub participant_ids: Option<Vec<i64>>,
    /// The join link; `Some(String::new())` clears it.
    pub url: Option<String>,
    /// Whether the entry is highlighted; `Some(false)` removes the highlight.
    pub highlighted: Option<bool>,
    /// Whether to notify participants. A directive, not entry state: sent only when
    /// `Some(true)`, since Basecamp acts on the key's presence and a sent `false` would
    /// do what `true` does.
    pub notify: Option<bool>,
}

/// A schedule entry's writable state, handed to the [`SchedulesService::edit_entry`]
/// closure and seeded from the read: [`url`](Self::url) from the response's `join_url`,
/// [`participant_ids`](Self::participant_ids) projected from its `participants`, the rest
/// as returned. Only the fields the closure assigns through a setter are sent; Basecamp
/// keeps the rest. Tracking is by setter call, not value comparison: setting the value the
/// read returned is still sent, since the read can lag what Basecamp holds. Clearing a
/// field means setting it empty: `""`, `vec![]` or `false`.
///
/// [`set_notify`](Self::set_notify) is a directive, not a field: it is sent only when
/// `true` and only beside a field, so on its own it sends nothing.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ScheduleEntryFields {
    summary: String,
    description: String,
    all_day: bool,
    starts_at: FlexibleTime,
    ends_at: FlexibleTime,
    participant_ids: Option<Vec<i64>>,
    url: Option<String>,
    highlighted: Option<bool>,
    notify: Option<bool>,
    addressed: Addressed,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
struct Addressed {
    summary: bool,
    description: bool,
    all_day: bool,
    starts_at: bool,
    ends_at: bool,
    participant_ids: bool,
    url: bool,
    highlighted: bool,
}

impl ScheduleEntryFields {
    /// The plain-text summary as read, or as last set.
    pub fn summary(&self) -> &str {
        &self.summary
    }

    /// The rich text description (HTML) as read, or as last set; `""` when it has none.
    pub fn description(&self) -> &str {
        &self.description
    }

    /// Whether the entry spans whole days, as read or as last set.
    pub fn all_day(&self) -> bool {
        self.all_day
    }

    /// The start as read, verbatim (a bare date for an all-day entry, a full timestamp
    /// otherwise), or as last set.
    pub fn starts_at(&self) -> &FlexibleTime {
        &self.starts_at
    }

    /// The end as read, verbatim, or as last set.
    pub fn ends_at(&self) -> &FlexibleTime {
        &self.ends_at
    }

    /// The participants' ids as the read-back projected them, or `None` when the
    /// response carried no `participants`.
    pub fn participant_ids(&self) -> Option<&[i64]> {
        self.participant_ids.as_deref()
    }

    /// The join link as the read-back's `join_url`, or `None` when the entry has none.
    pub fn url(&self) -> Option<&str> {
        self.url.as_deref()
    }

    /// Whether the entry is highlighted, or `None` when the response did not say.
    pub fn highlighted(&self) -> Option<bool> {
        self.highlighted
    }

    /// Whether participants will be notified, once [`set_notify`](Self::set_notify) has
    /// been called.
    pub fn notify(&self) -> Option<bool> {
        self.notify
    }

    /// Sets the plain-text summary. `""` clears it; the entry then reads back as
    /// "Untitled".
    pub fn set_summary(&mut self, summary: impl Into<String>) {
        self.summary = summary.into();
        self.addressed.summary = true;
    }

    /// Sets the rich text description (HTML). `""` clears it.
    pub fn set_description(&mut self, description: impl Into<String>) {
        self.description = description.into();
        self.addressed.description = true;
    }

    /// Sets whether the entry spans whole days.
    pub fn set_all_day(&mut self, all_day: bool) {
        self.all_day = all_day;
        self.addressed.all_day = true;
    }

    /// Sets the start, sent verbatim: a bare date for an all-day entry, a full timestamp
    /// otherwise.
    pub fn set_starts_at(&mut self, starts_at: impl Into<FlexibleTime>) {
        self.starts_at = starts_at.into();
        self.addressed.starts_at = true;
    }

    /// Sets the end, sent verbatim. See [`set_starts_at`](Self::set_starts_at).
    pub fn set_ends_at(&mut self, ends_at: impl Into<FlexibleTime>) {
        self.ends_at = ends_at.into();
        self.addressed.ends_at = true;
    }

    /// Replaces the participants. `vec![]` removes everyone.
    pub fn set_participant_ids(&mut self, participant_ids: Vec<i64>) {
        self.participant_ids = Some(participant_ids);
        self.addressed.participant_ids = true;
    }

    /// Sets the join link. `""` removes it.
    pub fn set_url(&mut self, url: impl Into<String>) {
        self.url = Some(url.into());
        self.addressed.url = true;
    }

    /// Sets the highlight. `false` removes it.
    pub fn set_highlighted(&mut self, highlighted: bool) {
        self.highlighted = Some(highlighted);
        self.addressed.highlighted = true;
    }

    /// Asks the server to notify participants about this write. Sent only when `true`,
    /// and only beside a field the closure set.
    pub fn set_notify(&mut self, notify: bool) {
        self.notify = Some(notify);
    }

    fn from_entry(entry_id: i64, entry: &ScheduleEntry) -> Result<ScheduleEntryFields, Error> {
        refuse_another_entrys_read(entry_id, entry)?;
        Ok(ScheduleEntryFields {
            summary: entry.summary.clone(),
            description: entry.description.clone().unwrap_or_default(),
            all_day: entry.all_day,
            starts_at: entry.starts_at.clone(),
            ends_at: entry.ends_at.clone(),
            participant_ids: entry
                .participants
                .as_ref()
                .map(|people| people.iter().map(|person| person.id).collect()),
            url: entry.join_url.clone(),
            highlighted: entry.highlighted,
            notify: None,
            addressed: Addressed::default(),
        })
    }

    /// Whether the closure set any field. `notify` is not one.
    fn writes(&self) -> bool {
        let addressed = self.addressed;
        addressed.summary
            || addressed.description
            || addressed.all_day
            || addressed.starts_at
            || addressed.ends_at
            || addressed.participant_ids
            || addressed.url
            || addressed.highlighted
    }

    /// The sparse body: each field the closure set, as set, so `""`, `[]` and `false` are
    /// sent; `notify` only when true.
    fn changes(&self) -> ScheduleEntryChanges<'_> {
        let addressed = self.addressed;
        ScheduleEntryChanges {
            summary: addressed.summary.then_some(self.summary.as_str()),
            description: addressed.description.then_some(self.description.as_str()),
            all_day: addressed.all_day.then_some(self.all_day),
            starts_at: addressed.starts_at.then_some(&self.starts_at),
            ends_at: addressed.ends_at.then_some(&self.ends_at),
            participant_ids: addressed
                .participant_ids
                .then(|| self.participant_ids.as_deref().unwrap_or_default()),
            url: addressed
                .url
                .then(|| self.url.as_deref().unwrap_or_default()),
            highlighted: addressed.highlighted.then_some(self.highlighted).flatten(),
            notify: (self.notify == Some(true)).then_some(true),
        }
    }
}

/// Stops `update_entry` and `edit_entry` before a PUT to an entry whose read is not
/// `entry_id`'s own state. A recurring entry's GET, followed to one of its occurrences,
/// carries that occurrence's fields and a `recurrence_schedule`, and its PUT would be
/// redirected, unfollowed; a read answering for another id was not addressed by this
/// call, and `edit_entry` would write back fields never read from this entry.
fn refuse_another_entrys_read(entry_id: i64, entry: &ScheduleEntry) -> Result<(), Error> {
    // Recurrence first: the occurrence renders its own id, so a recurring entry's read
    // fails both checks and is named for what it is.
    if entry.recurrence_schedule.is_some() {
        Err(Error::usage(format!(
            "schedule entry {entry_id} recurs; update_entry and edit_entry serve \
             non-recurring entries only"
        ))
        .with_hint("Read one occurrence with get_entry_occurrence, and change it with replace_entry_occurrence."))
    } else if entry.id != entry_id {
        Err(Error::usage(format!(
            "the read of schedule entry {entry_id} answered for entry {}; update_entry and \
             edit_entry write only to the entry they read",
            entry.id
        ))
        .with_hint("Use replace_entry to write the entry deliberately."))
    } else {
        Ok(())
    }
}

impl UpdateScheduleEntryRequest {
    fn changes(&self) -> ScheduleEntryChanges<'_> {
        ScheduleEntryChanges {
            summary: self.summary.as_deref(),
            description: self.description.as_deref(),
            all_day: self.all_day,
            starts_at: self.starts_at.as_ref(),
            ends_at: self.ends_at.as_ref(),
            participant_ids: self.participant_ids.as_deref(),
            url: self.url.as_deref(),
            highlighted: self.highlighted,
            notify: (self.notify == Some(true)).then_some(true),
        }
    }
}

/// The body of a [`SchedulesService::update_entry`]: `ReplaceScheduleEntry`'s members,
/// none required, each `None` dropped before the wire (SPEC §18 body compaction).
#[derive(Serialize)]
struct ScheduleEntryChanges<'a> {
    summary: Option<&'a str>,
    description: Option<&'a str>,
    all_day: Option<bool>,
    starts_at: Option<&'a FlexibleTime>,
    ends_at: Option<&'a FlexibleTime>,
    participant_ids: Option<&'a [i64]>,
    url: Option<&'a str>,
    highlighted: Option<bool>,
    notify: Option<bool>,
}

impl SchedulesService<'_> {
    /// Sets the given fields on a schedule entry. Reads the entry first, revalidating,
    /// only to refuse a recurring one (or a read that answered for another entry) with a
    /// usage error before any PUT; then sends one PUT of exactly the `Some` members of
    /// `request`, and Basecamp leaves every other field as it is. Nothing from the read is
    /// written. A request that sets nothing is sent as an empty body.
    pub async fn update_entry(
        &self,
        entry_id: i64,
        request: &UpdateScheduleEntryRequest,
    ) -> Result<ScheduleEntry, Error> {
        refuse_another_entrys_read(
            entry_id,
            &self
                .client()
                .revalidating()
                .schedules()
                .get_entry(entry_id)
                .await?,
        )?;
        self.replace_entry_partial(entry_id, &request.changes())
            .await
    }

    /// Applies a closure to a schedule entry: GETs the current entry, refusing a
    /// recurring one (or a read that answered for another entry) with a usage error before
    /// the closure runs, hands the closure its writable state seeded from the read, and
    /// PUTs only the fields the closure set, through the same partial write
    /// [`SchedulesService::update_entry`] uses. A setter call is sent even when it writes
    /// the value the read returned. A closure that sets no field (`set_notify` alone is not
    /// one) sends no PUT, and `edit_entry` returns the entry it read. An error from the
    /// closure aborts before anything is written.
    ///
    /// ```no_run
    /// # async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// account
    ///     .schedules()
    ///     .edit_entry(1069479523, |entry| {
    ///         entry.set_summary(format!("🚨 {}", entry.summary()));
    ///         if entry.url().is_some_and(|url| url.starts_with("https://meet.example.com/")) {
    ///             entry.set_url("");
    ///         }
    ///         Ok(())
    ///     })
    ///     .await?;
    /// # Ok(())
    /// # }
    /// ```
    ///
    /// Not atomic — see the module docs for the race between the GET and the PUT.
    pub async fn edit_entry<F>(&self, entry_id: i64, mutate: F) -> Result<ScheduleEntry, Error>
    where
        F: FnOnce(&mut ScheduleEntryFields) -> Result<(), Error>,
    {
        let current = self
            .client()
            .revalidating()
            .schedules()
            .get_entry(entry_id)
            .await?;
        let mut fields = ScheduleEntryFields::from_entry(entry_id, &current)?;
        mutate(&mut fields)?;
        if fields.writes() {
            self.replace_entry_partial(entry_id, &fields.changes())
                .await
        } else {
            Ok(current)
        }
    }
}
