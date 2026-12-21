//! Documents: the generated wire methods plus the `update` and `edit` composites of SPEC
//! §5 (Documents).
//!
//! Basecamp keeps every field a document update leaves out (bc3#15113): an omitted field
//! is unchanged, and `""` clears it (a blank title reads back as "Untitled").
//! [`DocumentsService::update`] is one PUT of exactly the fields its caller set, with no
//! read before it. [`DocumentsService::edit`] reads the document, hands its closure the
//! writable state behind setters that record assignment, and PUTs only the fields the
//! closure set, through the same partial write; a closure that sets none sends no PUT.
//! [`DocumentsService::replace`] writes the whole writable state: it sends an unset title
//! or content as `""`.
//!
//! Subscribers are untouched: a body naming neither `subscriptions` nor `notify` keeps a
//! drafted document's subscriber list.
//!
//! `edit`'s PUT carries the `content_version` its GET read, so an edit to the title or
//! content saved between the two is never overwritten: the PUT is refused with a 409
//! ([`Error::conflicting_content_version`]) and nothing is saved, whichever field the
//! closure set. `update` reads nothing, so it is checked only when its caller sends the
//! version of their own read.

pub use crate::generated::services::documents::{DocumentsService, ListDocumentsParams};

use serde::Serialize;

use crate::error::Error;
use crate::generated::types::Document;

/// The fields a [`DocumentsService::update`] may set. A `None` member stays off the wire
/// and Basecamp leaves it unchanged; a `Some` member is sent as given, so
/// `Some(String::new())` clears.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct UpdateDocumentRequest {
    /// Plain-text title. Cleared, the document reads back as "Untitled".
    pub title: Option<String>,
    /// Rich text body (HTML).
    pub content: Option<String>,
    /// The `content_version` of the read this update is based on. When the document has
    /// been edited since, the update fails with [`Error::conflicting_content_version`] set
    /// and nothing is saved. Send the version you read, never one fetched just to send: a
    /// fresh version always matches, and the update then erases the edit it should have
    /// stopped at. `None` updates unchecked.
    pub content_version: Option<String>,
}

/// A document's writable state, handed to the [`DocumentsService::edit`] closure and
/// seeded from the read. Only the fields the closure assigns through a setter are sent;
/// Basecamp keeps the rest. A setter call counts even when it writes the value the read
/// returned, since the read can lag what Basecamp holds.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DocumentFields {
    title: String,
    content: String,
    assigned: AssignedDocumentFields,
}

#[derive(Debug, Clone, Copy, Default, PartialEq, Eq)]
struct AssignedDocumentFields {
    title: bool,
    content: bool,
}

impl DocumentFields {
    fn from_document(document: &Document) -> DocumentFields {
        DocumentFields {
            title: document.title.clone(),
            content: document.content.clone().unwrap_or_default(),
            assigned: AssignedDocumentFields::default(),
        }
    }

    /// The plain-text title as read, or as last set.
    pub fn title(&self) -> &str {
        &self.title
    }

    /// The rich text body (HTML) as read, or as last set; `""` when it has none.
    pub fn content(&self) -> &str {
        &self.content
    }

    /// Sets the plain-text title. `""` clears it; the document then reads back as
    /// "Untitled".
    pub fn set_title(&mut self, title: impl Into<String>) {
        self.title = title.into();
        self.assigned.title = true;
    }

    /// Sets the rich text body (HTML). `""` clears it.
    pub fn set_content(&mut self, content: impl Into<String>) {
        self.content = content.into();
        self.assigned.content = true;
    }

    fn writes(&self) -> bool {
        self.assigned.title || self.assigned.content
    }

    /// The sparse body: each field the closure set, as set, so `""` is sent.
    fn changes<'a>(&'a self, content_version: Option<&'a str>) -> DocumentChanges<'a> {
        DocumentChanges {
            content_version,
            title: self.assigned.title.then_some(self.title.as_str()),
            content: self.assigned.content.then_some(self.content.as_str()),
        }
    }
}

impl UpdateDocumentRequest {
    fn changes(&self) -> DocumentChanges<'_> {
        DocumentChanges {
            title: self.title.as_deref(),
            content: self.content.as_deref(),
            content_version: self.content_version.as_deref(),
        }
    }
}

/// The body of a [`DocumentsService::update`]: `ReplaceDocument`'s members, each `None`
/// dropped before the wire (SPEC §18 body compaction).
#[derive(Serialize)]
struct DocumentChanges<'a> {
    title: Option<&'a str>,
    content: Option<&'a str>,
    content_version: Option<&'a str>,
}

impl DocumentsService<'_> {
    /// Sets the given fields on a document in one PUT, with no read before it: exactly
    /// the `Some` members of `request` are sent, and Basecamp leaves every other field as
    /// it is. A request that sets nothing is sent as an empty body.
    pub async fn update(
        &self,
        document_id: i64,
        request: &UpdateDocumentRequest,
    ) -> Result<Document, Error> {
        self.replace_partial(document_id, &request.changes()).await
    }

    /// Applies a closure to a document: GETs the current document, hands the closure its
    /// writable state seeded from the read, and PUTs only the fields the closure set,
    /// through the same partial write [`DocumentsService::update`] uses. A setter call is
    /// sent even when it writes the value the read returned. A closure that sets nothing
    /// sends no PUT, and `edit` returns the document it read. An error from the closure
    /// aborts before anything is written.
    ///
    /// ```no_run
    /// # async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// account
    ///     .documents()
    ///     .edit(456, |document| {
    ///         document.set_title(format!("🚨 {}", document.title()));
    ///         document.set_content("");
    ///         Ok(())
    ///     })
    ///     .await?;
    /// # Ok(())
    /// # }
    /// ```
    ///
    /// An edit someone saves between the GET and the PUT is never overwritten: the PUT is
    /// refused instead, with [`Error::conflicting_content_version`] set. Call `edit` again
    /// to run the closure on the document as it is now; `edit` never does so by itself.
    pub async fn edit<F>(&self, document_id: i64, mutate: F) -> Result<Document, Error>
    where
        F: FnOnce(&mut DocumentFields) -> Result<(), Error>,
    {
        let current = self
            .client()
            .revalidating()
            .documents()
            .get(document_id)
            .await?;
        let mut fields = DocumentFields::from_document(&current);
        mutate(&mut fields)?;
        if fields.writes() {
            let changes = fields.changes(current.content_version.as_deref());
            self.replace_partial(document_id, &changes).await
        } else {
            Ok(current)
        }
    }
}
