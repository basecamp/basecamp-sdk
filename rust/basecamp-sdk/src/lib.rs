#![doc = include_str!("../README.md")]
#![cfg_attr(docsrs, feature(doc_cfg))]
#![cfg_attr(test, allow(clippy::unwrap_used, clippy::expect_used))]
//!
//! # Request construction policy
//!
//! Request bodies, query-parameter structs and [`Config`] are plain `pub` structs with no
//! `#[non_exhaustive]`, so they are built literally from any crate. A request body with a
//! required member has no `Default`, since a defaulted member would be sent as if chosen (a
//! date as `1970-01-01`); its `new` takes the required members in declaration order, a
//! `String` one as anything `Into<String>`, and starts every optional member at `None`.
//! Optional members are then set by struct update:
//!
//! ```
//! use basecamp_sdk::Date;
//! use basecamp_sdk::models::CreateTimesheetEntryRequestContent;
//!
//! let entry = CreateTimesheetEntryRequestContent {
//!     description: Some("Planning".into()),
//!     ..CreateTimesheetEntryRequestContent::new(Date::parse("2024-02-29")?, "1.5")
//! };
//! # Ok::<(), basecamp_sdk::Error>(())
//! ```
//!
//! The same request has no `Default` to fall back on:
//!
//! ```compile_fail,E0599
//! use basecamp_sdk::Date;
//! use basecamp_sdk::models::CreateTimesheetEntryRequestContent;
//!
//! let entry = CreateTimesheetEntryRequestContent {
//!     description: Some("Planning".into()),
//!     ..CreateTimesheetEntryRequestContent::default()
//! };
//! # Ok::<(), basecamp_sdk::Error>(())
//! ```
//!
//! A request body whose members are all optional, and every query-parameter struct, keeps
//! `Default`. An open enumeration's `Default` is its empty unknown value (`Unknown("")`),
//! never a value the API declares. A field the model adds to a request is a source break,
//! accepted as a `0.MINOR` release under the pre-1.0 policy. Response models and open enumerations (`ErrorCode`,
//! the model's own string enums) are `#[non_exhaustive]`: a field or variant the API grows
//! is not a break. A shape that requests and responses share (`QuestionSchedule`) is a
//! request shape, and stays literal-constructible. Types with private fields ([`Error`],
//! [`Client`]) need neither.
//!
//! # Re-exported dependencies
//!
//! [`jiff`] types are the model's date and time representation ([`DateTime`] is a
//! [`jiff::Timestamp`], [`Date`] wraps a [`jiff::civil::Date`]) and [`reqwest`]'s builder is
//! the shipped transport's seam, so both crates are re-exported here at the version this
//! crate was built against: use `basecamp_sdk::jiff` and `basecamp_sdk::reqwest` rather than
//! guessing the matching version. A minor bump of `reqwest`, or a major one of `jiff`, is a
//! `0.MINOR` release of this crate.
//!
//! # Public traits
//!
//! [`HttpClient`], [`AuthStrategy`], [`TokenProvider`] and [`Hooks`] are `Send + Sync` and
//! object-safe; the SDK holds each as an `Arc<dyn Trait>`. A method added to one of them
//! gets a default body, so implementing them stays source-compatible across `0.x.PATCH`
//! releases.

pub mod auth;
mod checksum;
pub mod client;
pub mod config;
pub mod consistency;
mod deadline;
pub mod download;
pub mod error;
pub mod executor;
#[cfg(feature = "executor-conformance")]
#[cfg_attr(docsrs, doc(cfg(feature = "executor-conformance")))]
pub mod executor_conformance;
#[doc(hidden)]
pub mod generated;
pub mod hooks;
pub mod http;
pub mod links;
pub mod mentions;
#[cfg(feature = "oauth")]
#[cfg_attr(docsrs, doc(cfg(feature = "oauth")))]
pub mod oauth;
pub mod operation;
pub mod pagination;
pub mod request_options;
pub mod resolve;
// Emitted by scripts/generate-resource-routes and held to it by resource-routes-check, so
// rustfmt must not rewrite it.
#[rustfmt::skip]
mod resource_routes_gen;
pub mod retry;
pub mod route;
pub mod security;
pub mod services;
pub mod types;
pub mod url;
pub mod version;
pub mod webhooks;

pub use auth::{AuthStrategy, BearerAuth, StaticTokenProvider, TokenProvider};
pub use client::{AccountClient, Client, ClientBuilder, Response};
pub use config::Config;
pub use consistency::{FreshAfterJar, Freshness, FreshnessMode};
pub use download::DownloadResult;
pub use error::{Error, ErrorCode};
pub use executor::{
    DefaultExecutor, ExecutorError, ExecutorRequest, ExecutorResponse, RequestBody, RequestExecutor,
};
pub use generated::OPERATION_COUNT;
pub use hooks::Hooks;
pub use http::HttpClient;
pub use mentions::{mention_markup, mentioned_person_ids, person_id_from_sgid, with_mentions};
#[cfg(feature = "oauth")]
#[cfg_attr(docsrs, doc(cfg(feature = "oauth")))]
pub use oauth::{
    DeviceAuthorization, DeviceFlowError, DeviceFlowReason, DiscoveryOutcome, ExchangeRequest,
    FallbackReason, OAuthClient, Pkce, ProtectedResourceMetadata, RefreshRequest,
    RefreshingTokenProvider, SelectionError, SelectionFailure, ServerMetadata, Token,
};
pub use operation::Operation;
pub use pagination::{ListMeta, ListResult, Page, PageItems, PageRead};
pub use request_options::RequestOptions;
pub use resolve::web_origin_refusal;
pub use resolve::{ResolvedUrl, ResourceKind, ResourceParam, ResourceParamValue, ResourceRef};
pub use security::{ConfigRefusal, development_http_host_refusal};
pub use types::{
    AuthRoutableUrl, Date, DateChange, DateTime, FlexibleTime, FlexibleTimeValue, IdChange,
    SensitiveString,
};
pub use version::{API_VERSION, VERSION};

pub use jiff;
#[cfg(feature = "reqwest")]
#[cfg_attr(docsrs, doc(cfg(feature = "reqwest")))]
pub use reqwest;

/// The request and response types the Basecamp API speaks, generated from the model.
pub mod models {
    pub use crate::generated::types::*;
}

/// Every modelled route as public data, generated from the model.
pub mod routes {
    pub use crate::generated::routes::*;
    pub use crate::route::{
        Backoff, BodyKind, OperationMetadata, Pagination, ParamKind, Representation, RetryConfig,
        Route, RouteParam, WriteSemantics,
    };
}

/// Per-operation behaviour from `behavior-model.json`, generated from the model.
pub mod metadata {
    pub use crate::generated::metadata::*;
}
