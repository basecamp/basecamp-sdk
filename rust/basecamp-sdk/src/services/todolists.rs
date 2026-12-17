//! Todolists: the generated wire methods plus the `update` and `edit` composites of SPEC
//! §5 (Todolists).
//!
//! Basecamp keeps every field a list update leaves out (bc3#15113): an omitted field is
//! unchanged, and `""` clears it. [`TodolistsService::update`] is one PUT of exactly the
//! fields its caller set, with no read before it. [`TodolistsService::edit`] reads the
//! record, hands its closure the whole writable state, and PUTs all of it back through
//! [`TodolistsService::replace`]; its closure gets public fields, which can't record which
//! ones it assigned. [`TodolistsService::replace`] writes the whole writable state: it
//! sends an unset description as `""`.
//!
//! The route is polymorphic and the composites are variant-agnostic: a group is a
//! `Todolist` whose parent is another list, rendered through the same partial, and
//! nothing here branches on `groups_url` or `group_position_url`.
//!
//! `edit` is not atomic: a concurrent write between its GET and its PUT is overwritten,
//! last write wins, with a window of one round-trip. `update` has no such window.

pub use crate::generated::services::todolists::{
    GetTodolistOrGroupParams, ListTodolistsParams, TodolistsService,
};

use serde::Serialize;

use crate::error::Error;
use crate::generated::types::{Todolist, UpdateTodolistOrGroupRequestContent};

/// The fields a [`TodolistsService::update`] may set. A `None` member stays off the wire
/// and Basecamp leaves it unchanged; a `Some` member is sent as given, so
/// `Some(String::new())` clears the description.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct UpdateTodolistRequest {
    /// The name. Presence-validated server-side, so an empty one is a 422.
    pub name: Option<String>,
    /// Rich text description (HTML).
    pub description: Option<String>,
    /// `true` plots the list on the project's hill chart, `false` takes it off. Basecamp
    /// needs one of the list's own fields beside it: a request that sets only this is a
    /// 400, so set `name` or `description` with it.
    pub track_todolist: Option<bool>,
}

/// A todolist's full writable state, handed to the [`TodolistsService::edit`] closure.
/// The whole value is PUT back, assigned or not, so clearing the description means
/// setting it `""`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TodolistFields {
    /// The name. Presence-validated server-side, so an empty one is a 422 rather than a
    /// clear.
    pub name: String,
    /// Rich text description (HTML). Set `""` to clear.
    pub description: String,
    /// Write-only: always `None` on entry, because no response says whether a list is
    /// tracked. Set `Some(true)` to plot the list on the project's hill chart or
    /// `Some(false)` to take it off; left `None`, it isn't sent and nothing changes.
    pub track_todolist: Option<bool>,
}

impl TodolistFields {
    /// `name` is presence-validated server-side, so a 2xx body without one is malformed
    /// rather than empty: resending it would blank a real name on a call that only
    /// touched the description.
    fn from_todolist(todolist: &Todolist) -> Result<TodolistFields, Error> {
        if todolist.name.trim().is_empty() {
            return Err(Error::malformed_response(
                "GetTodolistOrGroup returned a todolist with a blank \"name\", which the API \
                 never renders",
            )
            .with_hint(MALFORMED_HINT));
        }
        Ok(TodolistFields {
            name: todolist.name.clone(),
            description: todolist.description.clone(),
            track_todolist: None,
        })
    }

    /// Name and description always, the description included when empty, so a clear is
    /// sent as `""`, never `null` (SPEC §18). `track_todolist` only when the caller set
    /// it.
    fn into_body(self) -> UpdateTodolistOrGroupRequestContent {
        UpdateTodolistOrGroupRequestContent {
            name: self.name,
            description: Some(self.description),
            track_todolist: self.track_todolist,
        }
    }
}

impl UpdateTodolistRequest {
    fn changes(&self) -> TodolistChanges<'_> {
        TodolistChanges {
            name: self.name.as_deref(),
            description: self.description.as_deref(),
            track_todolist: self.track_todolist,
        }
    }
}

/// The body of a [`TodolistsService::update`]: `UpdateTodolistOrGroup`'s members, none
/// required, each `None` dropped before the wire (SPEC §18 body compaction).
#[derive(Serialize)]
struct TodolistChanges<'a> {
    name: Option<&'a str>,
    description: Option<&'a str>,
    track_todolist: Option<bool>,
}

const MALFORMED_HINT: &str = "edit resends this record's fields verbatim, so a malformed \
                              response cannot be written back safely. Use update or replace \
                              to write the record deliberately.";

impl TodolistsService<'_> {
    /// Sets the given fields on a todolist or group in one PUT, with no read before it:
    /// exactly the `Some` members of `request` are sent, and Basecamp leaves every other
    /// field as it is. A request that sets nothing is sent as an empty body. One that sets
    /// only `track_todolist` is a 400: Basecamp needs a field of the list's own beside it.
    pub async fn update(
        &self,
        id: i64,
        request: &UpdateTodolistRequest,
    ) -> Result<Todolist, Error> {
        self.replace_partial(id, &request.changes()).await
    }

    /// Applies a closure to a todolist or group: GETs the current record, hands the
    /// closure its writable state, and PUTs the whole state back through
    /// [`TodolistsService::replace`], whether or not the closure assigned each field. An
    /// error from the closure aborts before anything is written. To send only some
    /// fields, use [`TodolistsService::update`].
    ///
    /// ```no_run
    /// # async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// account
    ///     .todolists()
    ///     .edit(2, |list| {
    ///         list.description = String::new();
    ///         Ok(())
    ///     })
    ///     .await?;
    /// # Ok(())
    /// # }
    /// ```
    ///
    /// Not atomic — see the module docs for the race between the GET and the PUT.
    pub async fn edit<F>(&self, id: i64, mutate: F) -> Result<Todolist, Error>
    where
        F: FnOnce(&mut TodolistFields) -> Result<(), Error>,
    {
        let mut fields = TodolistFields::from_todolist(
            &self
                .client()
                .revalidating()
                .todolists()
                .get(id, &GetTodolistOrGroupParams::default())
                .await?,
        )?;
        mutate(&mut fields)?;
        self.replace(id, &fields.into_body()).await
    }
}
