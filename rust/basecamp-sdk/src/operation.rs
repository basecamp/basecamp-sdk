//! A request the client has not sent yet.

use std::fmt::Display;
use std::sync::Arc;

use bytes::{Bytes, BytesMut};
use serde::Serialize;
use url::Url;

use crate::error::Error;
use crate::executor::RequestBody;
use crate::hooks::OperationInfo;
use crate::http::Method;
use crate::request_options::{Carried, RequestOptions};
use crate::route::Route;

/// A request the client has not sent yet. Generated service methods build one from a
/// [`Route`]; reach for it directly only to add a query parameter they do not expose.
#[derive(Debug, Clone)]
pub struct Operation {
    pub(crate) route: &'static Route,
    pub(crate) info: OperationInfo,
    pub(crate) method: Method,
    pub(crate) path: String,
    /// An absolute URL to send to instead of the path: a follow-on page.
    pub(crate) url: Option<Url>,
    pub(crate) query: Vec<(String, String)>,
    pub(crate) body: Option<RequestBody>,
    /// The call's request options (SPEC §13), carried to every request it makes; `None`
    /// is the empty default.
    pub(crate) options: Carried,
    /// Whether a success may carry no body, which any other JSON answer must have.
    pub(crate) may_be_empty: bool,
}

impl Operation {
    /// What the hooks are told about a route, before any path parameter is known.
    pub(crate) fn info_for(route: &'static Route) -> OperationInfo {
        OperationInfo {
            service: route.service,
            operation: route.id,
            resource_type: route.resource_type,
            is_mutation: route.method != Method::GET,
            project_id: None,
            resource_id: None,
        }
    }

    pub(crate) fn for_route(route: &'static Route, params: &[&dyn Display]) -> Operation {
        // A route whose URI fixes a query literal (Smithy `@http(uri: "...?ungroup=true")`,
        // which OpenAPI carries in the path key) sends it as query pairs: `url_for` sets the
        // path through `Url::set_path`, which would percent-encode the `?` into the path.
        let filled = route.fill(params);
        let (path, query) = match filled.split_once('?') {
            Some((path, literal)) => (
                path.to_string(),
                url::form_urlencoded::parse(literal.as_bytes())
                    .into_owned()
                    .collect(),
            ),
            None => (filled, Vec::new()),
        };
        let (project_id, resource_id) = ids_of(route, params);
        Operation {
            route,
            info: OperationInfo {
                project_id,
                resource_id,
                ..Operation::info_for(route)
            },
            method: route.method.clone(),
            path,
            url: None,
            query,
            body: None,
            options: Carried::default(),
            may_be_empty: false,
        }
    }

    pub(crate) fn at(
        route: &'static Route,
        info: OperationInfo,
        url: Url,
        options: Option<Arc<RequestOptions>>,
    ) -> Operation {
        Operation {
            route,
            info,
            method: Method::GET,
            path: url.path().to_string(),
            url: Some(url),
            query: Vec::new(),
            body: None,
            options: Carried(options),
            may_be_empty: false,
        }
    }

    /// The request options this operation carries (SPEC §13), when it carries any.
    pub fn request_options(&self) -> Option<&RequestOptions> {
        self.options.0.as_deref()
    }

    /// The route this sends.
    pub fn route(&self) -> &'static Route {
        self.route
    }

    /// The `operationId`.
    pub fn id(&self) -> &'static str {
        self.route.id
    }

    /// What the hooks are told about this operation.
    pub fn info(&self) -> &OperationInfo {
        &self.info
    }

    /// The HTTP method.
    pub fn method(&self) -> &Method {
        &self.method
    }

    /// The path, parameters filled in, without the account prefix.
    pub fn path(&self) -> &str {
        &self.path
    }

    /// Adds a query parameter.
    pub fn query(&mut self, name: &str, value: impl Display) -> &mut Operation {
        self.query.push((name.to_string(), value.to_string()));
        self
    }

    /// Adds a query parameter when there is a value for it.
    pub fn query_optional<T: Display>(&mut self, name: &str, value: Option<&T>) -> &mut Operation {
        if let Some(value) = value {
            self.query(name, value);
        }
        self
    }

    /// Adds a repeated query parameter, one pair per element.
    pub fn query_list<T: Display>(&mut self, name: &str, values: &[T]) -> &mut Operation {
        for value in values {
            self.query(name, value);
        }
        self
    }

    /// Adds a repeated query parameter when there is a list for it.
    pub fn query_list_optional<T: Display>(
        &mut self,
        name: &str,
        values: Option<&[T]>,
    ) -> &mut Operation {
        if let Some(values) = values {
            self.query_list(name, values);
        }
        self
    }

    /// A JSON body. Members that are `null` are dropped before the wire (SPEC §18 body
    /// compaction); an empty string is sent as written.
    pub fn json<T: Serialize + ?Sized>(&mut self, body: &T) -> Result<&mut Operation, Error> {
        self.json_with_clears(body, &[], &[])
    }

    /// A JSON body for an operation that declares `explicitClears` (SPEC §18 "Explicit
    /// Clears"): after compaction, each listed member the caller left unset is sent as its
    /// clear, or, where `defaults` maps it to a member the caller did set, as that
    /// member's value. A body the caller set no member of, or only a `content_version`
    /// (a precondition, not something to write), is sent as it is. A member the
    /// caller set, empty or not, is never touched, and no fill is ever `null`.
    pub(crate) fn json_with_clears<T: Serialize + ?Sized>(
        &mut self,
        body: &T,
        clears: &[(&str, Clear)],
        defaults: &[(&str, &str)],
    ) -> Result<&mut Operation, Error> {
        let value = serde_json::to_value(body).map_err(|error| {
            Error::usage(format!("request body could not be serialized: {error}"))
        })?;
        let compacted = fill_clears(compact(value), clears, defaults);
        let bytes = serde_json::to_vec(&compacted).map_err(|error| {
            Error::usage(format!("request body could not be serialized: {error}"))
        })?;
        self.bytes("application/json", Bytes::from(bytes));
        Ok(self)
    }

    /// A body the caller encoded, with its content type.
    pub fn bytes(&mut self, content_type: &str, bytes: Bytes) -> &mut Operation {
        self.body = Some(RequestBody::bytes(content_type, bytes));
        self
    }

    /// A body the caller built: a file or a stream sent as it is read, with progress
    /// (SPEC §13 "Bodies"). Its content type is the body's own.
    pub fn request_body(&mut self, body: RequestBody) -> &mut Operation {
        self.body = Some(body);
        self
    }

    /// The body, as it will go out, if one has been set.
    pub fn body(&self) -> Option<&RequestBody> {
        self.body.as_ref()
    }

    /// One file under a multipart form field. The field, filename and content type are
    /// part headers, so a line break in any of them is dropped rather than written, and a
    /// quote or backslash in a quoted parameter is percent-encoded rather than escaped.
    pub fn multipart(
        &mut self,
        field: &str,
        filename: &str,
        content_type: &str,
        bytes: &[u8],
    ) -> &mut Operation {
        let boundary = format!("basecamp-sdk-{:032x}", rand::random::<u128>());
        let mut body = BytesMut::new();
        body.extend_from_slice(format!("--{boundary}\r\n").as_bytes());
        body.extend_from_slice(
            format!(
                "Content-Disposition: form-data; name=\"{}\"; filename=\"{}\"\r\n",
                escape_quotes(field),
                escape_quotes(filename)
            )
            .as_bytes(),
        );
        body.extend_from_slice(
            format!(
                "Content-Type: {}\r\n\r\n",
                without_line_breaks(content_type)
            )
            .as_bytes(),
        );
        body.extend_from_slice(bytes);
        body.extend_from_slice(format!("\r\n--{boundary}--\r\n").as_bytes());
        self.body = Some(RequestBody::bytes(
            format!("multipart/form-data; boundary={boundary}"),
            body.freeze(),
        ));
        self
    }

    /// The body as it will go out, if one has been set.
    pub fn body_bytes(&self) -> Option<&Bytes> {
        self.body.as_ref().and_then(RequestBody::as_bytes)
    }

    /// Drops a `page` query parameter that is not positive: SPEC §8 pins on a positive `page`
    /// only, so zero or a negative one means "no pin" and is not sent. The walk and its page
    /// sibling both send their first request through this, so they agree on it.
    pub(crate) fn drop_unpinned_page(&mut self) {
        self.query.retain(|(name, value)| {
            name != "page" || value.parse::<i64>().is_ok_and(|page| page > 0)
        });
    }

    /// Whether the query selects exactly one page: SPEC §8's positive `page`, whose
    /// answer is never followed. A `page` the route's own URI fixes is not one: the caller
    /// asked for the walk, and that is only where it starts. Those pairs come first.
    pub(crate) fn pins_a_page(&self) -> bool {
        let fixed = self.route.path.split_once('?').map_or(0, |(_, literal)| {
            url::form_urlencoded::parse(literal.as_bytes()).count()
        });
        self.query
            .iter()
            .skip(fixed)
            .any(|(name, value)| name == "page" && value.parse::<i64>().is_ok_and(|page| page > 0))
    }
}

fn escape_quotes(value: &str) -> String {
    without_line_breaks(&value.replace('\\', "%5C").replace('"', "%22"))
}

fn without_line_breaks(value: &str) -> String {
    value.replace(['\r', '\n'], "")
}

/// How an explicit clear is spelled on the wire, from the member's schema type (SPEC §18
/// "Explicit Clears"). Never `null`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Clear {
    /// A `string` member: `""`.
    EmptyString,
    /// An `array` member: `[]`.
    EmptyArray,
    /// A `boolean` member: `false`.
    False,
}

impl Clear {
    fn value(self) -> serde_json::Value {
        match self {
            Clear::EmptyString => serde_json::Value::String(String::new()),
            Clear::EmptyArray => serde_json::Value::Array(Vec::new()),
            Clear::False => serde_json::Value::Bool(false),
        }
    }
}

/// Sends each member of `clears` the compacted body lacks as its clear, or as the
/// caller's value of its `defaults` source. Every fill is decided against the members
/// the caller set, before any is added, so a default never copies another fill. A body
/// with no member at all, or one that is not an object, is left as it is.
fn fill_clears(
    value: serde_json::Value,
    clears: &[(&str, Clear)],
    defaults: &[(&str, &str)],
) -> serde_json::Value {
    match value {
        serde_json::Value::Object(mut members)
            if members.keys().any(|name| name != "content_version") =>
        {
            let fills: Vec<(String, serde_json::Value)> = clears
                .iter()
                .filter(|(field, _)| !members.contains_key(*field))
                .map(|(field, clear)| {
                    let default = defaults
                        .iter()
                        .find(|(target, _)| target == field)
                        .and_then(|(_, source)| members.get(*source))
                        .cloned();
                    (
                        (*field).to_string(),
                        default.unwrap_or_else(|| clear.value()),
                    )
                })
                .collect();
            members.extend(fills);
            serde_json::Value::Object(members)
        }
        other => other,
    }
}

/// Drops every `null` member of every object, recursively. Arrays keep their nulls: a
/// position in a list is not a field a server merges over.
pub(crate) fn compact(value: serde_json::Value) -> serde_json::Value {
    match value {
        serde_json::Value::Object(members) => serde_json::Value::Object(
            members
                .into_iter()
                .filter(|(_, member)| !member.is_null())
                .map(|(name, member)| (name, compact(member)))
                .collect(),
        ),
        serde_json::Value::Array(items) => {
            serde_json::Value::Array(items.into_iter().map(compact).collect())
        }
        other => other,
    }
}

/// The project the path is scoped to and the record it names: the `bucketId` or
/// `projectId` parameter, and the last numeric parameter when it is not that one. A path
/// naming only the project names no record, as the other SDKs' hook metadata has it.
fn ids_of(route: &Route, params: &[&dyn Display]) -> (Option<i64>, Option<i64>) {
    let mut project_id = None;
    let mut resource_id = None;
    for (param, value) in route.params.iter().zip(params) {
        let Ok(id) = value.to_string().parse::<i64>() else {
            continue;
        };
        if param.name == "bucketId" || param.name == "projectId" {
            project_id = Some(id);
        }
        resource_id = Some(id);
    }
    if route.params.len() == 1 && project_id.is_some() {
        resource_id = None;
    }
    (project_id, resource_id)
}

#[cfg(test)]
mod tests {
    use serde_json::json;

    use super::*;

    #[test]
    fn ids_name_the_project_and_the_record_the_path_names() {
        use crate::generated::routes;
        assert_eq!(ids_of(&routes::GET_PROJECT, &[&12]), (Some(12), None));
        assert_eq!(
            ids_of(&routes::LIST_PROJECT_PEOPLE, &[&12]),
            (Some(12), None)
        );
        assert_eq!(ids_of(&routes::GET_TODO, &[&34]), (None, Some(34)));
        assert_eq!(
            ids_of(&routes::CREATE_CLOUD_FILE, &[&12, &56]),
            (Some(12), Some(56))
        );
    }

    #[test]
    fn multipart_part_headers_cannot_be_broken_by_their_values() {
        let mut operation =
            Operation::for_route(&crate::generated::routes::UPDATE_ACCOUNT_LOGO, &[]);
        operation.multipart(
            "logo",
            "a\r\nb\"c\\d.png",
            "image/png\r\n\r\nprefix",
            b"pixels",
        );
        let body = String::from_utf8(operation.body_bytes().unwrap().to_vec()).unwrap();
        assert!(body.contains("filename=\"ab%22c%5Cd.png\""), "{body}");
        assert!(
            body.contains("Content-Type: image/pngprefix\r\n\r\npixels"),
            "{body}"
        );
    }

    #[test]
    fn a_query_literal_in_the_route_becomes_query_pairs_not_path() {
        let operation = Operation::for_route(
            &crate::generated::routes::UNGROUP_TODOLIST_GROUP,
            &[&100, &200],
        );
        assert_eq!(operation.path(), "/todolists/100/groups/200.json");
        assert_eq!(
            operation.query,
            vec![("ungroup".to_string(), "true".to_string())]
        );

        let plain = Operation::for_route(&crate::generated::routes::GET_PROJECT, &[&12]);
        assert!(!plain.path().contains('?'), "{}", plain.path());
        assert!(plain.query.is_empty());
    }

    const TODO_CLEARS: &[(&str, Clear)] = &[
        ("description", Clear::EmptyString),
        ("assignee_ids", Clear::EmptyArray),
        ("due_on", Clear::EmptyString),
        ("starts_on", Clear::EmptyString),
        ("all_day", Clear::False),
    ];
    const TODO_DEFAULTS: &[(&str, &str)] = &[("due_on", "starts_on")];

    #[test]
    fn an_unset_clearable_member_is_sent_as_its_clear() {
        let filled = fill_clears(
            compact(json!({"content": "x", "notify": null, "description": null})),
            TODO_CLEARS,
            TODO_DEFAULTS,
        );
        assert_eq!(
            filled,
            json!({"content": "x", "description": "", "assignee_ids": [], "due_on": "",
                   "starts_on": "", "all_day": false})
        );
    }

    #[test]
    fn a_set_member_wins_over_its_clear_and_its_default() {
        let set = json!({"description": "<p>kept</p>", "assignee_ids": [7], "due_on": "2024-03-01",
                         "starts_on": "2024-02-01", "all_day": true});
        assert_eq!(fill_clears(set.clone(), TODO_CLEARS, TODO_DEFAULTS), set);
        let empty = json!({"description": "", "assignee_ids": [], "all_day": false});
        let filled = fill_clears(empty, TODO_CLEARS, TODO_DEFAULTS);
        assert_eq!(filled["description"], json!(""));
        assert_eq!(filled["assignee_ids"], json!([]));
    }

    #[test]
    fn an_unset_member_with_a_set_default_source_is_sent_as_the_source() {
        let filled = fill_clears(
            json!({"content": "x", "starts_on": "2024-02-01"}),
            TODO_CLEARS,
            TODO_DEFAULTS,
        );
        assert_eq!(filled["due_on"], json!("2024-02-01"));
        assert_eq!(filled["starts_on"], json!("2024-02-01"));
        // The default reads only what the caller set, never another member's fill.
        let reversed: &[(&str, Clear)] = &[
            ("starts_on", Clear::EmptyString),
            ("due_on", Clear::EmptyString),
        ];
        let filled = fill_clears(json!({"content": "x"}), reversed, TODO_DEFAULTS);
        assert_eq!(
            filled,
            json!({"content": "x", "starts_on": "", "due_on": ""})
        );
    }

    #[test]
    fn a_body_with_no_member_set_is_sent_as_it_is() {
        assert_eq!(
            fill_clears(json!({}), TODO_CLEARS, TODO_DEFAULTS),
            json!({})
        );
        let compacted = compact(json!({"title": null, "content": null}));
        assert_eq!(
            fill_clears(compacted, TODO_CLEARS, TODO_DEFAULTS),
            json!({})
        );
    }

    #[test]
    fn a_content_version_alone_fills_nothing() {
        let body = json!({"content_version": "1"});
        assert_eq!(fill_clears(body.clone(), TODO_CLEARS, TODO_DEFAULTS), body);
    }

    #[test]
    fn json_with_clears_puts_the_filled_body_on_the_wire() {
        let mut operation = Operation::for_route(&crate::generated::routes::REPLACE_TODO, &[&456]);
        operation
            .json_with_clears(
                &json!({"content": "x", "starts_on": "2024-02-01", "notify": null}),
                TODO_CLEARS,
                TODO_DEFAULTS,
            )
            .unwrap();
        let sent: serde_json::Value =
            serde_json::from_slice(operation.body_bytes().unwrap()).unwrap();
        assert_eq!(
            sent,
            json!({"content": "x", "starts_on": "2024-02-01", "due_on": "2024-02-01",
                   "description": "", "assignee_ids": [], "all_day": false})
        );
    }

    #[test]
    fn compaction_strips_nulls_but_not_empty_strings() {
        let compacted =
            compact(json!({"a": null, "b": "", "c": {"d": null, "e": 1}, "f": [null, 1]}));
        assert_eq!(compacted, json!({"b": "", "c": {"e": 1}, "f": [null, 1]}));
    }
}
