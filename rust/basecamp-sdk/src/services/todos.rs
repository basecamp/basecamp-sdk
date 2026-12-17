//! Todos: the generated wire methods plus the `update` and `edit` composites of SPEC §5
//! (Todos).
//!
//! Basecamp keeps every field a to-do update leaves out (bc3#15113): an omitted field is
//! unchanged, and `""` or `[]` clears it. [`TodosService::update`] is one PUT of exactly
//! the fields its caller set, with no read before it. [`TodosService::edit`] reads the
//! to-do, hands its closure the whole writable state, and PUTs all of it back through
//! [`TodosService::replace`]; its closure gets public fields, which can't record which
//! ones it assigned. [`TodosService::replace`] writes the whole writable state: it sends
//! every clearable field its caller leaves unset as cleared.
//!
//! `edit` is not atomic: a concurrent write between its GET and its PUT is overwritten,
//! last write wins, with a window of one round-trip. `update` has no such window.

pub use crate::generated::services::todos::{
    ListTodosParams, ListTodosetTodosParams, TodosService,
};

use serde::Serialize;

use crate::error::Error;
use crate::generated::types::{ReplaceTodoRequestContent, Todo, TodoRepetitionScheduleAttributes};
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

/// A todo's full writable state, handed to the [`TodosService::edit`] closure. The whole
/// value is PUT back, assigned or not, so clearing a field means setting it empty — `""`,
/// `vec![]` or `None` — there is no third state.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TodoFields {
    /// Text content. The server rejects an empty one.
    pub content: String,
    /// Rich text description (HTML). Set `""` to clear.
    pub description: String,
    /// The complete list of assigned person ids. Set `vec![]` to clear.
    pub assignee_ids: Vec<i64>,
    /// The complete list of person ids notified on completion. Set `vec![]` to clear.
    pub completion_subscriber_ids: Vec<i64>,
    /// The due date. Set `None` to clear.
    pub due_on: Option<Date>,
    /// The start date. Set `None` to clear.
    pub starts_on: Option<Date>,
    /// Whether to notify assignees about this write. A send directive, never read from
    /// the todo and sent only when `true`.
    pub notify: bool,
    /// How the to-do repeats. Write-only, like `notify`: never populated from the todo
    /// (its `repetition_schedule` is the read shape, not this one), `None` by default, and
    /// sent only when set, so leaving it `None` keeps the current schedule. A schedule
    /// whose `frequency` is `""` (`RecurrenceFrequency::from("")`) stops the to-do
    /// repeating.
    pub repetition_schedule_attributes: Option<TodoRepetitionScheduleAttributes>,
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
            // start date: a write that leaves it untouched sends neither date.
            starts_on: todo.due_on.and(todo.starts_on),
            notify: false,
            repetition_schedule_attributes: None,
        }
    }

    /// Makes the dates the PUT sends the dates Basecamp will store. A to-do with a start
    /// date always has a due date: Basecamp's `Todo#starts_on=` fills a blank due date
    /// with the start date, and a blank due date clears the start date. So a start date
    /// left without a due date means one of two things. When the to-do had a due date,
    /// the write cleared it, and the start date goes with it. When it had none, the write
    /// set a start date, and the due date becomes that day too.
    fn settle_dates(mut self, current_due_on: Option<Date>) -> TodoFields {
        if self.due_on.is_none() && self.starts_on.is_some() {
            if current_due_on.is_some() {
                self.starts_on = None;
            } else {
                self.due_on = self.starts_on;
            }
        }
        self
    }

    /// The full-state body: content, description and both id lists always, empties
    /// included so clears survive; dates only when set, and `replace` sends an unset one
    /// as `""`; `notify` only when true; the repetition schedule only when set.
    fn into_body(self) -> ReplaceTodoRequestContent {
        ReplaceTodoRequestContent {
            content: self.content,
            description: Some(self.description),
            assignee_ids: Some(self.assignee_ids),
            completion_subscriber_ids: Some(self.completion_subscriber_ids),
            notify: self.notify.then_some(true),
            due_on: self.due_on,
            starts_on: self.starts_on,
            repetition_schedule_attributes: self.repetition_schedule_attributes,
        }
    }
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

    /// Applies a closure to a todo: GETs the current todo, hands the closure its full
    /// writable state, and PUTs the whole state back through [`TodosService::replace`],
    /// whether or not the closure assigned each field. An error from the closure aborts
    /// before anything is written. To send only some fields, use [`TodosService::update`].
    ///
    /// The dates it sends are the ones Basecamp will store: clearing `due_on` clears
    /// `starts_on` too, and a `starts_on` on a to-do with no due date becomes its `due_on`
    /// as well. A repeating to-do keeps its schedule unless the closure sets
    /// [`TodoFields::repetition_schedule_attributes`]; a schedule whose `frequency` is `""`
    /// stops it repeating.
    ///
    /// ```no_run
    /// # async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// account
    ///     .todos()
    ///     .edit(456, |todo| {
    ///         todo.content = format!("🚨 {}", todo.content);
    ///         todo.due_on = None;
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
        let mut fields =
            TodoFields::from_todo(&self.client().revalidating().todos().get(todo_id).await?);
        let current_due_on = fields.due_on;
        mutate(&mut fields)?;
        self.replace(todo_id, &fields.settle_dates(current_due_on).into_body())
            .await
    }
}
