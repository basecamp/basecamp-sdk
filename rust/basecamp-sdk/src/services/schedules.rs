//! Schedules: the generated wire methods plus the `update_entry` and `edit_entry`
//! composites of SPEC §5 (Schedule Entries).
//!
//! Basecamp keeps every field an entry update leaves out (bc3#15113): an omitted field is
//! unchanged, and `""`, `[]` or `false` clears it. [`SchedulesService::update_entry`] is
//! one PUT of exactly the fields its caller set, with no read before it.
//! [`SchedulesService::replace_entry`] writes the whole writable state: it sends an unset
//! `summary` or `description` as `""` and an unset `all_day` as `false`, and leaves
//! `participant_ids`, `url` and `highlighted` off the wire unless set.
//!
//! [`SchedulesService::edit_entry`] reads the entry, hands its closure the writable
//! state, and PUTs it back through `replace_entry`. Its five plain fields — `summary`,
//! `description`, `all_day`, `starts_at`, `ends_at` — are sent whether or not the closure
//! assigned them, since the closure gets them as public fields, which can't record
//! assignment. `participant_ids`, `url`, `highlighted` and `notify` go through setters,
//! and reach the wire only when the closure called the setter: the response spells the
//! join link `join_url`, because the entry's own `url` is its Basecamp API URL.
//!
//! Recurring entries are not served here: BC3 redirects both reads and writes of one to
//! its occurrence, and the SDK follows no redirect of a write (SPEC §13 "Redirect
//! Handling"), so `update_entry` or `replace_entry` on a recurring entry returns the 302
//! as an api error. `edit_entry` refuses a read carrying a `recurrence_schedule`, or
//! another entry's id, with a usage error before the closure runs or a PUT is sent. Read
//! one occurrence with `get_entry_occurrence`.
//!
//! `edit_entry` is not atomic: a concurrent write between its GET and its PUT is
//! overwritten, last write wins, with a window of one round-trip. `update_entry` has no
//! such window.

pub use crate::generated::services::schedules::{ListScheduleEntriesParams, SchedulesService};

use serde::Serialize;

use crate::error::Error;
use crate::generated::types::{ReplaceScheduleEntryRequestContent, ScheduleEntry};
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
    /// Whether to notify participants. A directive, not entry state.
    pub notify: Option<bool>,
}

/// A schedule entry's writable state, handed to the [`SchedulesService::edit_entry`]
/// closure.
///
/// The five plain members are seeded from the read-back and resent whether or not the
/// closure touches them, so clearing one means setting it `""`. The other four are
/// seeded for reading — [`url`](Self::url) from the response's `join_url`,
/// [`participant_ids`](Self::participant_ids) projected from its `participants`,
/// [`highlighted`](Self::highlighted) as returned — but reach the wire only when the
/// matching setter is invoked. Dirty tracking is by setter invocation, not value
/// comparison: assigning the value the read returned is still an address and is sent.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ScheduleEntryFields {
    /// Plain-text summary. Set `""` to clear; the entry then reads back as "Untitled".
    pub summary: String,
    /// Rich text description (HTML). Set `""` to clear.
    pub description: String,
    /// Whether the entry spans whole days.
    pub all_day: bool,
    /// The start, round-tripped verbatim: a bare date for an all-day entry, a full
    /// timestamp otherwise.
    pub starts_at: FlexibleTime,
    /// The end, round-tripped verbatim.
    pub ends_at: FlexibleTime,
    participant_ids: Option<Vec<i64>>,
    url: Option<String>,
    highlighted: Option<bool>,
    notify: Option<bool>,
    addressed: Addressed,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
struct Addressed {
    participant_ids: bool,
    url: bool,
    highlighted: bool,
    notify: bool,
}

impl ScheduleEntryFields {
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

    /// Asks the server to notify participants about this write.
    pub fn set_notify(&mut self, notify: bool) {
        self.notify = Some(notify);
        self.addressed.notify = true;
    }

    /// `summary`, `starts_at` and `ends_at` are required on the response and BC3 never
    /// renders them blank — `Schedule::Entry#summary` falls back to "Untitled" and the
    /// bounds are NOT NULL columns — so a blank one in a 2xx body is malformed rather than
    /// empty: resending it would blank the real value on a call that touched something
    /// else. `all_day` is taken as decoded, `false` included.
    fn from_entry(entry_id: i64, entry: &ScheduleEntry) -> Result<ScheduleEntryFields, Error> {
        refuse_another_entrys_read(entry_id, entry)?;
        require_rendered(&entry.summary, "summary")?;
        require_rendered(entry.starts_at.as_str(), "starts_at")?;
        require_rendered(entry.ends_at.as_str(), "ends_at")?;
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

    /// The five plain fields always, empties included, so a clear is sent as `""`, never
    /// `null` (SPEC §18). A setter-backed field is passed only when its setter was called;
    /// otherwise it is `None` and body compaction leaves no key at all.
    fn into_body(self) -> ReplaceScheduleEntryRequestContent {
        let addressed = self.addressed;
        ReplaceScheduleEntryRequestContent {
            summary: Some(self.summary),
            starts_at: self.starts_at.0,
            ends_at: self.ends_at.0,
            description: Some(self.description),
            participant_ids: addressed
                .participant_ids
                .then(|| self.participant_ids.unwrap_or_default()),
            all_day: Some(self.all_day),
            notify: addressed.notify.then_some(self.notify).flatten(),
            url: addressed.url.then(|| self.url.unwrap_or_default()),
            highlighted: addressed.highlighted.then_some(self.highlighted).flatten(),
        }
    }
}

/// Stops `edit_entry` before it writes back a read that is not `entry_id`'s own
/// state. A recurring entry's GET, followed to one of its occurrences, carries that
/// occurrence's fields and a `recurrence_schedule`; a read answering for another id was
/// not addressed by this call. Either way the PUT would write fields never read from this
/// entry.
fn refuse_another_entrys_read(entry_id: i64, entry: &ScheduleEntry) -> Result<(), Error> {
    // Recurrence first: the occurrence renders its own id, so a recurring entry's read
    // fails both checks and is named for what it is.
    if entry.recurrence_schedule.is_some() {
        Err(Error::usage(format!(
            "schedule entry {entry_id} recurs; edit_entry serves non-recurring entries only"
        ))
        .with_hint("Read one occurrence with get_entry_occurrence."))
    } else if entry.id != entry_id {
        Err(Error::usage(format!(
            "the read of schedule entry {entry_id} answered for entry {}; edit_entry writes \
             back only the entry it read",
            entry.id
        ))
        .with_hint("Use replace_entry to write the entry deliberately."))
    } else {
        Ok(())
    }
}

fn require_rendered(value: &str, key: &str) -> Result<(), Error> {
    if value.trim().is_empty() {
        Err(Error::malformed_response(format!(
            "GetScheduleEntry returned a schedule entry with a blank \"{key}\", which the API \
             never renders"
        ))
        .with_hint(MALFORMED_HINT))
    } else {
        Ok(())
    }
}

const MALFORMED_HINT: &str = "edit_entry resends this record's fields verbatim, so a \
                              malformed response cannot be written back safely. Use \
                              update_entry or replace_entry to write the record \
                              deliberately.";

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
            notify: self.notify,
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
    /// Sets the given fields on a schedule entry in one PUT, with no read before it:
    /// exactly the `Some` members of `request` are sent, and Basecamp leaves every other
    /// field as it is. A request that sets nothing is sent as an empty body.
    ///
    /// A recurring entry's PUT is redirected to its occurrence, and the redirect is not
    /// followed: the call returns an api error with status 302.
    pub async fn update_entry(
        &self,
        entry_id: i64,
        request: &UpdateScheduleEntryRequest,
    ) -> Result<ScheduleEntry, Error> {
        self.replace_entry_partial(entry_id, &request.changes())
            .await
    }

    /// Applies a closure to a schedule entry: GETs the current entry, hands the closure
    /// its writable state, and PUTs it back through [`SchedulesService::replace_entry`]:
    /// the five plain fields whether or not the closure assigned them, the setter-backed
    /// ones only when their setter was called. An error from the closure aborts before
    /// anything is written. To send only some fields, use
    /// [`SchedulesService::update_entry`].
    ///
    /// ```no_run
    /// # async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// account
    ///     .schedules()
    ///     .edit_entry(1069479523, |entry| {
    ///         entry.summary = format!("🚨 {}", entry.summary);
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
        let mut fields = ScheduleEntryFields::from_entry(
            entry_id,
            &self
                .client()
                .revalidating()
                .schedules()
                .get_entry(entry_id)
                .await?,
        )?;
        mutate(&mut fields)?;
        self.replace_entry(entry_id, &fields.into_body()).await
    }
}
