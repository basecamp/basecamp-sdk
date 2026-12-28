//! The SPEC §18 hand-written composites, built over the generated wire operations. Nothing
//! here touches the wire on its own.
//!
//! Each composite module re-exports the generated service it extends, so
//! `services::todos::TodosService` is one type carrying both the wire methods and the
//! composites built over them. [`cards`], [`documents`], [`schedules`], [`todolists`] and
//! [`todos`] carry the update and edit writes; [`uploads`] the download; [`recordings`] the
//! recording-summary projection and its Campfire discovery, and [`comments`] the mention
//! expansion those summaries round-trip with (SPEC §18, Appendix F); [`attachments`]
//! carries the direct upload (SPEC §18 "Attachment Uploads"); [`reports`] the merged upcoming
//! schedule (SPEC §18 "Merged Upcoming Schedule"), a read-only composite.
//!
//! [`campfire_index`] is the exception and is not a composite at all: it is the cache the
//! recording-summary discovery reads through, extends no generated service and re-exports
//! nothing. It lives here because that is the only thing that uses it.

pub use crate::generated::services::*;

pub mod attachments;
pub mod campfire_index;
pub mod cards;
pub mod comments;
pub mod documents;
pub mod filing_wait;
pub mod recordings;
pub mod reports;
pub mod schedules;
pub mod todolists;
pub mod todos;
pub mod uploads;

pub use crate::types::DateChange;
