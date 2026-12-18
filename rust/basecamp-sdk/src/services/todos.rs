//! Todos: the generated wire methods plus the `update` and `edit` composites of SPEC §5
//! (Todos).
//!
//! Basecamp keeps every field a to-do update leaves out (bc3#15113): an omitted field is
//! unchanged, and `""` or `[]` clears it. [`TodosService::update`] is one PUT of exactly
//! the fields its caller set, with no read before it. [`TodosService::edit`] reads the
//! to-do, hands its closure the writable state behind setters that record assignment,
//! and PUTs only the fields the closure set, through the same partial write; a closure
//! that sets none sends no PUT. [`TodosService::replace`] writes the whole writable
//! state: it sends every clearable field its caller leaves unset as cleared.
//!
//! `edit` is not atomic: a concurrent write between its GET and its PUT to a field the
//! closure set is overwritten, last write wins, with a window of one round-trip. A field
//! the closure leaves alone is not sent, so a concurrent write to it survives. `update`
//! has no such window.

pub use crate::generated::services::todos::{
    ListTodosParams, ListTodosetTodosParams, TodosService,
};

use serde::Serialize;

use crate::error::Error;
use crate::generated::types::{Todo, TodoRepetitionScheduleAttributes};
use crate::services::DateChange;
use crate::types::Date;

// The generator derives `Eq` for enums only. Every member of the two schedule types is
// `Eq` (a frequency, dates and integer lists), so they are too, which keeps
// `UpdateTodoRequest` and `TodoFields` deriving it as they did before the schedule.
impl Eq for TodoRepetitionScheduleAttributes {}
impl Eq for crate::generated::types::TodoRepetitionPattern {}

/// The fields a [`TodosService::update`] may set. A `None` member stays off the wire and
/// Basecamp leaves it unchanged; a `Some` member is sent as given, so `Some(String::new())`
/// and `Some(vec![])` clear. `notify` is sent only when `Some(true)`. A repeating to-do
/// keeps its schedule unless
/// [`repetition_schedule_attributes`](Self::repetition_schedule_attributes) is set.
///
/// Basecamp settles the dates itself: a start date on a to-do with no due date becomes
/// its due date too, and clearing the due date clears the start date.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct UpdateTodoRequest {
    /// Text content. The server rejects an empty one.
    pub content: Option<String>,
    /// Rich text description (HTML).
    pub description: Option<String>,
    /// The complete list of assigned person ids.
    pub assignee_ids: Option<Vec<i64>>,
    /// The complete list of person ids notified on completion.
    pub completion_subscriber_ids: Option<Vec<i64>>,
    /// The due date.
    pub due_on: Option<DateChange>,
    /// The start date.
    pub starts_on: Option<DateChange>,
    /// Whether to notify assignees about this write. A send directive, not todo state.
    pub notify: Option<bool>,
    /// How the to-do repeats. Sent only when `Some`, so `None` keeps the current
    /// schedule. A schedule whose `frequency` is `""` (`RecurrenceFrequency::from("")`)
    /// stops the to-do repeating.
    pub repetition_schedule_attributes: Option<TodoRepetitionScheduleAttributes>,
}

/// A todo's writable state, handed to the [`TodosService::edit`] closure and seeded from
/// the read. Only the fields the closure assigns through a setter are sent; Basecamp keeps
/// the rest. A setter call counts even when it writes the value the read returned, since
/// the read can lag what Basecamp holds. Clearing a field means setting it empty: `""`,
/// `vec![]`, or `None` for a date, which is sent as `""`.
///
/// [`notify`](Self::notify) and
/// [`repetition_schedule_attributes`](Self::repetition_schedule_attributes) are public
/// write-only members. A set schedule is sent and makes the edit write; `notify` is a
/// directive, sent only when `true` and only beside a field, so on its own it sends
/// nothing.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TodoFields {
    content: String,
    description: String,
    assignee_ids: Vec<i64>,
    completion_subscriber_ids: Vec<i64>,
    due_on: Option<Date>,
    starts_on: Option<Date>,
    /// Whether to notify assignees about this write. A send directive, never read from
    /// the todo, and sent only when `true` beside a field the closure assigned.
    pub notify: bool,
    /// How the to-do repeats. Write-only, like `notify`: never populated from the todo
    /// (its `repetition_schedule` is the read shape, not this one), `None` by default, and
    /// sent only when set, so leaving it `None` keeps the current schedule. Unlike
    /// `notify`, a set schedule makes the edit write on its own. A schedule whose
    /// `frequency` is `""` (`RecurrenceFrequency::from("")`) stops the to-do repeating.
    pub repetition_schedule_attributes: Option<TodoRepetitionScheduleAttributes>,
    assigned: AssignedTodoFields,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
struct AssignedTodoFields {
    content: bool,
    description: bool,
    assignee_ids: bool,
    completion_subscriber_ids: bool,
    due_on: bool,
    starts_on: bool,
}

impl TodoFields {
    fn from_todo(todo: &Todo) -> TodoFields {
        TodoFields {
            content: todo.content.clone(),
            description: todo.description.clone().unwrap_or_default(),
            assignee_ids: ids_of(todo.assignees.as_deref()),
            completion_subscriber_ids: ids_of(todo.completion_subscribers.as_deref()),
            due_on: todo.due_on,
            // A start date with no due date is a legacy row Basecamp heals on its
            // next save by dropping the start date (bc3 `Todo`), so it reads as no
            // start date.
            starts_on: todo.due_on.and(todo.starts_on),
            notify: false,
            repetition_schedule_attributes: None,
            assigned: AssignedTodoFields::default(),
        }
    }

    /// The text content as read, or as last set.
    pub fn content(&self) -> &str {
        &self.content
    }

    /// The rich text description (HTML) as read, or as last set; `""` when it has none.
    pub fn description(&self) -> &str {
        &self.description
    }

    /// The assigned person ids as read, or as last set.
    pub fn assignee_ids(&self) -> &[i64] {
        &self.assignee_ids
    }

    /// The ids of the people notified on completion, as read or as last set.
    pub fn completion_subscriber_ids(&self) -> &[i64] {
        &self.completion_subscriber_ids
    }

    /// The due date as read, or as last set.
    pub fn due_on(&self) -> Option<Date> {
        self.due_on
    }

    /// The start date as read, or as last set. A legacy to-do with a start date but no
    /// due date reads as `None`.
    pub fn starts_on(&self) -> Option<Date> {
        self.starts_on
    }

    /// Sets the text content. The server rejects an empty one.
    pub fn set_content(&mut self, content: impl Into<String>) {
        self.content = content.into();
        self.assigned.content = true;
    }

    /// Sets the rich text description (HTML). `""` clears it.
    pub fn set_description(&mut self, description: impl Into<String>) {
        self.description = description.into();
        self.assigned.description = true;
    }

    /// Replaces the assigned person ids. `vec![]` clears them.
    pub fn set_assignee_ids(&mut self, assignee_ids: Vec<i64>) {
        self.assignee_ids = assignee_ids;
        self.assigned.assignee_ids = true;
    }

    /// Replaces the ids of the people notified on completion. `vec![]` clears them.
    pub fn set_completion_subscriber_ids(&mut self, completion_subscriber_ids: Vec<i64>) {
        self.completion_subscriber_ids = completion_subscriber_ids;
        self.assigned.completion_subscriber_ids = true;
    }

    /// Sets the due date. `None` clears it, sent as `""`; Basecamp clears the start date
    /// with it.
    pub fn set_due_on(&mut self, due_on: Option<Date>) {
        self.due_on = due_on;
        self.assigned.due_on = true;
    }

    /// Sets the start date. `None` clears it, sent as `""`. On a to-do with no due date,
    /// Basecamp makes a start date its due date too.
    pub fn set_starts_on(&mut self, starts_on: Option<Date>) {
        self.starts_on = starts_on;
        self.assigned.starts_on = true;
    }

    /// Whether the closure set anything that makes the edit write: a state field through
    /// its setter, or a repetition schedule. `notify` is not one.
    fn writes(&self) -> bool {
        let assigned = self.assigned;
        assigned.content
            || assigned.description
            || assigned.assignee_ids
            || assigned.completion_subscriber_ids
            || assigned.due_on
            || assigned.starts_on
            || self.repetition_schedule_attributes.is_some()
    }

    /// The sparse body: each field the closure set, as set, so `""`, `[]` and a date
    /// clear (`""`) are sent; `notify` only when true; the repetition schedule only when
    /// set.
    fn changes(&self) -> TodoChanges<'_> {
        let assigned = self.assigned;
        TodoChanges {
            content: assigned.content.then_some(self.content.as_str()),
            description: assigned.description.then_some(self.description.as_str()),
            assignee_ids: assigned
                .assignee_ids
                .then_some(self.assignee_ids.as_slice()),
            completion_subscriber_ids: assigned
                .completion_subscriber_ids
                .then_some(self.completion_subscriber_ids.as_slice()),
            due_on: assigned.due_on.then_some(date_change(self.due_on)),
            starts_on: assigned.starts_on.then_some(date_change(self.starts_on)),
            notify: self.notify.then_some(true),
            repetition_schedule_attributes: self.repetition_schedule_attributes.as_ref(),
        }
    }
}

fn date_change(date: Option<Date>) -> DateChange {
    date.map_or(DateChange::Clear, DateChange::On)
}

fn ids_of(people: Option<&[crate::generated::types::Person]>) -> Vec<i64> {
    people
        .unwrap_or_default()
        .iter()
        .map(|person| person.id)
        .collect()
}

impl UpdateTodoRequest {
    /// Exactly the members the caller set; `notify` only when true.
    fn changes(&self) -> TodoChanges<'_> {
        TodoChanges {
            content: self.content.as_deref(),
            description: self.description.as_deref(),
            assignee_ids: self.assignee_ids.as_deref(),
            completion_subscriber_ids: self.completion_subscriber_ids.as_deref(),
            due_on: self.due_on,
            starts_on: self.starts_on,
            notify: self.notify.filter(|notify| *notify),
            repetition_schedule_attributes: self.repetition_schedule_attributes.as_ref(),
        }
    }
}

/// The body of a [`TodosService::update`]: `ReplaceTodo`'s members, none required, each
/// `None` dropped before the wire (SPEC §18 body compaction).
#[derive(Serialize)]
struct TodoChanges<'a> {
    content: Option<&'a str>,
    description: Option<&'a str>,
    assignee_ids: Option<&'a [i64]>,
    completion_subscriber_ids: Option<&'a [i64]>,
    due_on: Option<DateChange>,
    starts_on: Option<DateChange>,
    notify: Option<bool>,
    repetition_schedule_attributes: Option<&'a TodoRepetitionScheduleAttributes>,
}

impl TodosService<'_> {
    /// Sets the given fields on a todo in one PUT, with no read before it: exactly the
    /// `Some` members of `request` are sent, and Basecamp leaves every other field as it
    /// is. A request that sets nothing is sent as an empty body.
    ///
    /// A repeating to-do keeps its schedule unless
    /// [`UpdateTodoRequest::repetition_schedule_attributes`] is set; a schedule whose
    /// `frequency` is `""` stops it repeating. Basecamp settles the dates: a start date on
    /// a to-do with no due date becomes its due date too, and clearing the due date clears
    /// the start date. Clearing both dates stops a repeating to-do.
    pub async fn update(&self, todo_id: i64, request: &UpdateTodoRequest) -> Result<Todo, Error> {
        self.replace_partial(todo_id, &request.changes()).await
    }

    /// Applies a closure to a todo: GETs the current todo, hands the closure its writable
    /// state seeded from the read, and PUTs only the fields the closure set, through the
    /// same partial write [`TodosService::update`] uses. A setter call is sent even when it
    /// writes the value the read returned. A closure that sets no field (`notify` alone is
    /// not one) sends no PUT, and `edit` returns the todo it read. An error from the closure
    /// aborts before anything is written.
    ///
    /// Basecamp settles the dates: clearing `due_on` clears `starts_on` too, and a
    /// `starts_on` on a to-do with no due date becomes its `due_on` as well. A repeating
    /// to-do keeps its schedule unless the closure sets
    /// [`TodoFields::repetition_schedule_attributes`]; a schedule whose `frequency` is `""`
    /// stops it repeating.
    ///
    /// ```no_run
    /// # async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// account
    ///     .todos()
    ///     .edit(456, |todo| {
    ///         todo.set_content(format!("🚨 {}", todo.content()));
    ///         todo.set_due_on(None);
    ///         Ok(())
    ///     })
    ///     .await?;
    /// # Ok(())
    /// # }
    /// ```
    ///
    /// Not atomic — see the module docs for the race between the GET and the PUT.
    pub async fn edit<F>(&self, todo_id: i64, mutate: F) -> Result<Todo, Error>
    where
        F: FnOnce(&mut TodoFields) -> Result<(), Error>,
    {
        let current = self.client().revalidating().todos().get(todo_id).await?;
        let mut fields = TodoFields::from_todo(&current);
        mutate(&mut fields)?;
        if fields.writes() {
            self.replace_partial(todo_id, &fields.changes()).await
        } else {
            Ok(current)
        }
    }
}
