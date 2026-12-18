//! Todolists: the generated wire methods plus the `update` and `edit` composites of SPEC
//! §5 (Todolists).
//!
//! Basecamp keeps every field a list update leaves out (bc3#15113): an omitted field is
//! unchanged, and `""` clears it. [`TodolistsService::update`] is one PUT of exactly the
//! fields its caller set, with no read before it. [`TodolistsService::edit`] reads the
//! record, hands its closure the writable state behind setters that record assignment,
//! and PUTs only the fields the closure set, through the same partial write; a closure
//! that sets none sends no PUT. [`TodolistsService::replace`] writes the whole writable
//! state: it sends an unset description as `""`.
//!
//! The route is polymorphic and the composites are variant-agnostic: a group is a
//! `Todolist` whose parent is another list, rendered through the same partial, and
//! nothing here branches on `groups_url` or `group_position_url`.
//!
//! `edit` is not atomic: a concurrent write between its GET and its PUT to a field the
//! closure set is overwritten, last write wins, with a window of one round-trip. A field
//! the closure leaves alone is not sent, so a concurrent write to it survives. `update`
//! has no such window.

pub use crate::generated::services::todolists::{
    GetTodolistOrGroupParams, ListTodolistsParams, TodolistsService,
};

use serde::Serialize;

use crate::error::Error;
use crate::generated::types::Todolist;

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

/// A todolist's writable state, handed to the [`TodolistsService::edit`] closure and
/// seeded from the read. Only the fields the closure assigns through a setter are sent;
/// Basecamp keeps the rest. A setter call counts even when it writes the value the read
/// returned, since the read can lag what Basecamp holds.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TodolistFields {
    name: String,
    description: String,
    /// Write-only: always `None` on entry, because no response says whether a list is
    /// tracked. Set `Some(true)` to plot the list on the project's hill chart or
    /// `Some(false)` to take it off; left `None`, it isn't sent and nothing changes. Set
    /// with no field beside it, it is sent beside the name as read, because Basecamp
    /// answers a body carrying only `track_todolist` with a 400.
    pub track_todolist: Option<bool>,
    assigned: AssignedTodolistFields,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
struct AssignedTodolistFields {
    name: bool,
    description: bool,
}

impl TodolistFields {
    fn from_todolist(todolist: &Todolist) -> TodolistFields {
        TodolistFields {
            name: todolist.name.clone(),
            description: todolist.description.clone(),
            track_todolist: None,
            assigned: AssignedTodolistFields::default(),
        }
    }

    /// The name as read, or as last set.
    pub fn name(&self) -> &str {
        &self.name
    }

    /// The rich text description (HTML) as read, or as last set; `""` when it has none.
    pub fn description(&self) -> &str {
        &self.description
    }

    /// Sets the name. Presence-validated server-side, so an empty one is a 422 rather
    /// than a clear.
    pub fn set_name(&mut self, name: impl Into<String>) {
        self.name = name.into();
        self.assigned.name = true;
    }

    /// Sets the rich text description (HTML). `""` clears it.
    pub fn set_description(&mut self, description: impl Into<String>) {
        self.description = description.into();
        self.assigned.description = true;
    }

    fn assigned_field(&self) -> bool {
        self.assigned.name || self.assigned.description
    }

    /// Whether the closure set anything to write: a field, or `track_todolist`.
    fn writes(&self) -> bool {
        self.assigned_field() || self.track_todolist.is_some()
    }

    /// The sparse body: each field the closure set, as set, so `""` is sent; and
    /// `track_todolist` when set. The one field sent unassigned is the name as read, beside
    /// a `track_todolist` set with no field, which changes nothing stored.
    fn changes(&self) -> TodolistChanges<'_> {
        let name = self.assigned.name || !self.assigned_field();
        TodolistChanges {
            name: name.then_some(self.name.as_str()),
            description: self
                .assigned
                .description
                .then_some(self.description.as_str()),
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
    /// closure its writable state seeded from the read, and PUTs only the fields the
    /// closure set, through the same partial write [`TodolistsService::update`] uses. A
    /// setter call is sent even when it writes the value the read returned. A
    /// [`track_todolist`](TodolistFields::track_todolist) set with no field goes out
    /// beside the name as read. A closure that sets nothing sends no PUT, and `edit`
    /// returns the record it read. An error from the closure aborts before anything is
    /// written.
    ///
    /// ```no_run
    /// # async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// account
    ///     .todolists()
    ///     .edit(2, |list| {
    ///         list.set_description("");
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
        let current = self
            .client()
            .revalidating()
            .todolists()
            .get(id, &GetTodolistOrGroupParams::default())
            .await?;
        let mut fields = TodolistFields::from_todolist(&current);
        mutate(&mut fields)?;
        if fields.writes() {
            self.replace_partial(id, &fields.changes()).await
        } else {
            Ok(current)
        }
    }
}
