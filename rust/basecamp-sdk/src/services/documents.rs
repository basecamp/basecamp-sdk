//! Documents: the generated wire methods plus the `update` and `edit` composites of SPEC
//! §5 (Documents).
//!
//! Basecamp keeps every field a document update leaves out (bc3#15113): an omitted field
//! is unchanged, and `""` clears it (a blank title reads back as "Untitled").
//! [`DocumentsService::update`] is one PUT of exactly the fields its caller set, with no
//! read before it. [`DocumentsService::edit`] reads the document, hands its closure the
//! whole writable state, and PUTs all of it back through [`DocumentsService::replace`];
//! its closure gets public fields, which can't record which ones it assigned.
//! [`DocumentsService::replace`] writes the whole writable state: it sends an unset title
//! or content as `""`.
//!
//! Subscribers are untouched: a body naming neither `subscriptions` nor `notify` keeps a
//! drafted document's subscriber list.
//!
//! `edit` is not atomic: a concurrent write between its GET and its PUT is overwritten,
//! last write wins, with a window of one round-trip. `update` has no such window.

pub use crate::generated::services::documents::{DocumentsService, ListDocumentsParams};

use serde::Serialize;

use crate::error::Error;
use crate::generated::types::{Document, ReplaceDocumentRequestContent};

/// The fields a [`DocumentsService::update`] may set. A `None` member stays off the wire
/// and Basecamp leaves it unchanged; a `Some` member is sent as given, so
/// `Some(String::new())` clears.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct UpdateDocumentRequest {
    /// Plain-text title. Cleared, the document reads back as "Untitled".
    pub title: Option<String>,
    /// Rich text body (HTML).
    pub content: Option<String>,
}

/// A document's full writable state, handed to the [`DocumentsService::edit`] closure.
/// The whole value is PUT back, assigned or not, so clearing a field means setting it
/// `""`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DocumentFields {
    /// Plain-text title. Set `""` to clear; the document then reads back as "Untitled".
    pub title: String,
    /// Rich text body (HTML). Set `""` to clear.
    pub content: String,
}

impl DocumentFields {
    /// `title` is required on the response and BC3 can never render it blank
    /// (`Document#title` falls back to "Untitled"), so an absent, null or blank one in a
    /// 2xx body is malformed rather than empty: resending it would blank a real title on
    /// a call that only touched `content`. `content` is optional on the response, so an
    /// absent one is genuinely empty.
    fn from_document(document: &Document) -> Result<DocumentFields, Error> {
        if document.title.trim().is_empty() {
            return Err(Error::malformed_response(
                "GetDocument returned a document with a blank \"title\", which the API never \
                 renders",
            )
            .with_hint(MALFORMED_HINT));
        }
        Ok(DocumentFields {
            title: document.title.clone(),
            content: document.content.clone().unwrap_or_default(),
        })
    }

    /// Both fields always, empties included, so a clear is sent as `""`, never `null`
    /// (SPEC §18).
    fn into_body(self) -> ReplaceDocumentRequestContent {
        ReplaceDocumentRequestContent {
            title: Some(self.title),
            content: Some(self.content),
        }
    }
}

impl UpdateDocumentRequest {
    fn changes(&self) -> DocumentChanges<'_> {
        DocumentChanges {
            title: self.title.as_deref(),
            content: self.content.as_deref(),
        }
    }
}

/// The body of a [`DocumentsService::update`]: `ReplaceDocument`'s members, each `None`
/// dropped before the wire (SPEC §18 body compaction).
#[derive(Serialize)]
struct DocumentChanges<'a> {
    title: Option<&'a str>,
    content: Option<&'a str>,
}

const MALFORMED_HINT: &str = "edit resends this record's fields verbatim, so a malformed \
                              response cannot be written back safely. Use update or replace \
                              to write the record deliberately.";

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
    /// writable state, and PUTs the whole state back through
    /// [`DocumentsService::replace`], whether or not the closure assigned each field. An
    /// error from the closure aborts before anything is written. To send only some
    /// fields, use [`DocumentsService::update`].
    ///
    /// ```no_run
    /// # async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// account
    ///     .documents()
    ///     .edit(456, |document| {
    ///         document.title = format!("🚨 {}", document.title);
    ///         document.content = String::new();
    ///         Ok(())
    ///     })
    ///     .await?;
    /// # Ok(())
    /// # }
    /// ```
    ///
    /// Not atomic — see the module docs for the race between the GET and the PUT.
    pub async fn edit<F>(&self, document_id: i64, mutate: F) -> Result<Document, Error>
    where
        F: FnOnce(&mut DocumentFields) -> Result<(), Error>,
    {
        let mut fields = DocumentFields::from_document(
            &self
                .client()
                .revalidating()
                .documents()
                .get(document_id)
                .await?,
        )?;
        mutate(&mut fields)?;
        self.replace(document_id, &fields.into_body()).await
    }
}
