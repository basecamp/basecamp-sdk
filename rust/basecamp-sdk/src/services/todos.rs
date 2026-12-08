//! Todos: the generated wire methods plus the merge-safe `update` and read-modify-write
//! `edit` of SPEC §5 "Merge-Safe Write Surface (Todos)".
//!
//! `PUT /todos/{todoId}` is a full replace: BC3 clears every writable field the body omits,
//! except `repetition_schedule_attributes`, which an omitted key keeps.
//! The composites GET the current todo, change what the caller asked for, and PUT the
//! whole representation back through [`TodosService::replace`], so hooks observe `GetTodo`
//! then `ReplaceTodo` under their own identities.
//!
//! Neither composite is atomic. There is no conditional-update signal on the endpoint, so
//! a concurrent write between the GET and the PUT is overwritten — last write wins for the
//! whole representation, with a window of one round-trip. Use `replace` to overwrite
//! deliberately.

pub use crate::generated::services::todos::{
    ListTodosParams, ListTodosetTodosParams, TodosService,
};

use crate::error::Error;
use crate::generated::types::{ReplaceTodoRequestContent, Todo, TodoRepetitionScheduleAttributes};
use crate::services::DateChange;
use crate::types::Date;

// The generator derives `Eq` for enums only. Every member of the two schedule types is
// `Eq` (a frequency, dates and integer lists), so they are too, which keeps
// `UpdateTodoRequest` and `TodoFields` deriving it as they did before the schedule.
impl Eq for TodoRepetitionScheduleAttributes {}
impl Eq for crate::generated::types::TodoRepetitionPattern {}

/// The fields a merge-safe [`TodosService::update`] may set. A `None` member is left
/// untouched on the todo, guaranteed; a `Some` member is written, so `Some(String::new())`
/// and `Some(vec![])` clear. A repeating to-do keeps its schedule unless
/// [`repetition_schedule_attributes`](Self::repetition_schedule_attributes) is set: the
/// schedule is never sent back, and Basecamp keeps one a PUT doesn't mention.
///
/// Dates follow what Basecamp stores (SPEC.md §5): clearing `due_on` clears `starts_on`
/// too, and a `starts_on` on a to-do with no due date becomes its `due_on` as well.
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
/// value is PUT back, so clearing a field means setting it empty — `""`, `vec![]` or
/// `None` — there is no third state.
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

    fn apply(&mut self, request: &UpdateTodoRequest) {
        if let Some(content) = &request.content {
            self.content.clone_from(content);
        }
        if let Some(description) = &request.description {
            self.description.clone_from(description);
        }
        if let Some(assignee_ids) = &request.assignee_ids {
            self.assignee_ids.clone_from(assignee_ids);
        }
        if let Some(completion_subscriber_ids) = &request.completion_subscriber_ids {
            self.completion_subscriber_ids
                .clone_from(completion_subscriber_ids);
        }
        if let Some(due_on) = request.due_on {
            self.due_on = date_of(due_on);
        }
        if let Some(starts_on) = request.starts_on {
            self.starts_on = date_of(starts_on);
        }
        if let Some(notify) = request.notify {
            self.notify = notify;
        }
        if let Some(schedule) = &request.repetition_schedule_attributes {
            self.repetition_schedule_attributes = Some(schedule.clone());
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
    /// included so clears survive; dates only when set, because the server clears an
    /// omitted date; `notify` only when true; the repetition schedule only when set.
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

fn date_of(change: DateChange) -> Option<Date> {
    match change {
        DateChange::Clear => None,
        DateChange::On(date) => Some(date),
    }
}

impl TodosService<'_> {
    /// Sets the given fields on a todo and preserves everything else: GETs the current
    /// todo, overlays the `Some` members of `request`, and PUTs the full representation
    /// back through [`TodosService::replace`].
    ///
    /// A repeating to-do keeps its schedule unless
    /// [`UpdateTodoRequest::repetition_schedule_attributes`] is set; a schedule whose
    /// `frequency` is `""` stops it repeating. Dates follow what Basecamp stores
    /// (SPEC.md §5): clearing `due_on` clears `starts_on` too, and a `starts_on` on a
    /// to-do with no due date becomes its `due_on` as well. Clearing both dates stops a
    /// repeating to-do.
    ///
    /// Not atomic — see the module docs for the GET→PUT race.
    pub async fn update(&self, todo_id: i64, request: &UpdateTodoRequest) -> Result<Todo, Error> {
        let mut fields =
            TodoFields::from_todo(&self.client().revalidating().todos().get(todo_id).await?);
        let current_due_on = fields.due_on;
        fields.apply(request);
        self.replace(todo_id, &fields.settle_dates(current_due_on).into_body())
            .await
    }

    /// Applies a read-modify-write closure to a todo: GETs the current todo, hands the
    /// closure its full writable state, and PUTs the whole thing back through
    /// [`TodosService::replace`]. An error from the closure aborts before anything is
    /// written.
    ///
    /// Dates follow what Basecamp stores (SPEC.md §5): clearing `due_on` clears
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
    /// Not atomic — see the module docs for the GET→PUT race.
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
