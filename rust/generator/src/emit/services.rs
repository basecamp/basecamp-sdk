use std::fmt::Write;

use crate::emit::types::rust_type;
use crate::emit::{HEADER, doc_comment, string_literal, wrapped_items, wrapped_page_type};
use crate::model::{
    Body, ClearKind, FieldType, INTERNAL_NOTICE, INTERNAL_SERVICE, Model, Operation, ParamKind,
    Response, Service, Shape, link_sibling_name, link_type, page_sibling_name,
};
use crate::naming::{constant_name, field_ident};

pub(crate) fn render_mod(model: &Model) -> String {
    let mut out = String::from(HEADER);
    out.push_str("//! One module per service, each a handle on an [`AccountClient`](crate::client::AccountClient).\n\n");
    for service in &model.services {
        writeln!(out, "pub mod {};", service.module).unwrap();
    }
    out
}

pub(crate) fn render_service(service: &Service, model: &Model) -> Result<String, String> {
    let name = &service.struct_name;
    let mut out = String::from(HEADER);
    writeln!(out, "//! {} operations.\n", service.name).unwrap();
    out.push_str(
        "#![allow(clippy::too_many_arguments, clippy::wildcard_imports, clippy::doc_markdown)]\n\n",
    );
    if service
        .operations
        .iter()
        .any(|operation| matches!(operation.body, Body::Octet | Body::Multipart { .. }))
    {
        out.push_str("use bytes::Bytes;\n\n");
    }
    let streams = service
        .operations
        .iter()
        .any(|operation| matches!(operation.body, Body::Octet));
    out.push_str("use crate::client::AccountClient;\n");
    out.push_str("use crate::error::Error;\n");
    if streams {
        out.push_str("use crate::executor::RequestBody;\n");
    }
    out.push_str("use crate::generated::routes;\n");
    if service.operations.iter().any(fills_clears) {
        out.push_str("use crate::operation::Clear;\n");
    }
    if service.operations.iter().any(uses_types) {
        out.push_str("#[allow(unused_imports)]\nuse crate::generated::types::*;\n");
    }
    let mut bare_page_reads = false;
    for operation in &service.operations {
        bare_page_reads |=
            operation.pagination.link().is_some() && wrapped_items(operation, model)?.is_none();
    }
    if bare_page_reads {
        out.push_str("use crate::pagination::{Page, PageRead};\n");
    } else if service
        .operations
        .iter()
        .any(|operation| operation.pagination.link().is_some())
    {
        out.push_str("use crate::pagination::Page;\n");
    }
    let mut links: Vec<String> = service
        .operations
        .iter()
        .filter_map(|operation| operation.link_action.as_ref())
        .map(|action| link_type(&action.kind))
        .collect();
    links.sort();
    links.dedup();
    match links.as_slice() {
        [] => {}
        [only] => writeln!(out, "use crate::links::{only};").unwrap(),
        many => writeln!(out, "use crate::links::{{{}}};", many.join(", ")).unwrap(),
    }
    out.push('\n');

    for operation in &service.operations {
        render_params(&mut out, operation);
    }
    writeln!(
        out,
        "/// `{}` operations, sent through one [`AccountClient`].",
        service.name
    )
    .unwrap();
    if service.name == INTERNAL_SERVICE {
        writeln!(out, "///\n/// {INTERNAL_NOTICE}").unwrap();
    }
    out.push_str("#[derive(Debug, Clone, Copy)]\n");
    writeln!(out, "pub struct {name}<'a> {{").unwrap();
    out.push_str("    client: &'a AccountClient,\n}\n\n");
    writeln!(out, "impl<'a> {name}<'a> {{").unwrap();
    out.push_str(
        "    pub(crate) fn new(client: &'a AccountClient) -> Self {\n        Self { client }\n    }\n\n",
    );
    out.push_str("    /// The client this service sends through.\n");
    out.push_str("    pub fn client(&self) -> &'a AccountClient {\n        self.client\n    }\n\n");
    for operation in &service.operations {
        render_method(&mut out, operation, model, false)?;
        // A raw-body upload also takes a body the caller builds — a file or a stream,
        // sent as it is read, with progress (SPEC §13 "Bodies").
        if matches!(operation.body, Body::Octet) {
            render_method(&mut out, operation, model, true)?;
        }
        if operation.pagination.link().is_some() {
            render_page_sibling(&mut out, operation, model)?;
        }
        if operation.link_action.is_some() {
            render_link_sibling(&mut out, operation);
        }
        if fills_clears(operation) {
            render_partial_sibling(&mut out, operation);
        }
    }
    out.push_str("}\n");
    Ok(out)
}

/// The operation declares `explicitClears` (SPEC §18 "Explicit Clears").
fn fills_clears(operation: &Operation) -> bool {
    operation
        .write
        .as_ref()
        .is_some_and(|write| !write.explicit_clears.is_empty())
}

/// The statement that sets a JSON body. An operation with `explicitClears` sends each
/// listed member the caller left unset as its clear (or as the caller's value of its
/// `explicitClearDefaults` source), unless the caller set no member at all. Its partial
/// sibling (`partial`) sends the body as it is.
fn json_body(operation: &Operation, partial: bool) -> String {
    let Some(write) = operation
        .write
        .as_ref()
        .filter(|_| !partial && fills_clears(operation))
    else {
        return "        operation.json(body)?;\n".to_string();
    };
    let mut out =
        String::from("        operation.json_with_clears(\n            body,\n            &[\n");
    for (field, kind) in &write.explicit_clears {
        let clear = match kind {
            ClearKind::EmptyString => "Clear::EmptyString",
            ClearKind::EmptyArray => "Clear::EmptyArray",
            ClearKind::False => "Clear::False",
        };
        writeln!(out, "                ({}, {clear}),", string_literal(field)).unwrap();
    }
    out.push_str("            ],\n            &[");
    if !write.explicit_clear_defaults.is_empty() {
        out.push('\n');
        for (field, source) in &write.explicit_clear_defaults {
            writeln!(
                out,
                "                ({}, {}),",
                string_literal(field),
                string_literal(source)
            )
            .unwrap();
        }
        out.push_str("            ");
    }
    out.push_str("],\n        )?;\n");
    out
}

/// The crate-private partial sibling of an operation that declares `explicitClears`
/// (SPEC §18 "Explicit Clears"): the same request under the same route, so the same hook
/// identity and operation name, but its body is any serializable value and is sent as it
/// is: no clear filled, no default copied, no member required. The hand-written update
/// and edit composites send through it exactly the fields their caller set, which the
/// public request type can't spell when it requires a member the caller left alone.
fn render_partial_sibling(out: &mut String, operation: &Operation) {
    let method = operation.method_name.trim_start_matches("r#");
    let mut arguments = arguments(operation, false, false);
    if let Some(body) = arguments.last_mut() {
        *body = "body: &B".to_string();
    }
    writeln!(
        out,
        "    /// [`Self::{method}`] without its explicit clears: sends exactly the members `body`\n    /// sets, under `{}`'s hooks, retry policy and error mapping. Crate-private: the\n    /// hand-written composites send through it only what their caller set (SPEC §18).",
        operation.id
    )
    .unwrap();
    // A replace whose composite does not exist yet leaves this unused.
    out.push_str("    #[allow(dead_code)]\n");
    if let Some(note) = &operation.deprecated {
        writeln!(out, "    #[deprecated(note = {})]", string_literal(note)).unwrap();
    }
    if operation
        .query_params
        .iter()
        .any(|param| param.deprecated.is_some())
    {
        out.push_str("    #[allow(deprecated)]\n");
    }
    writeln!(
        out,
        "    pub(crate) async fn {method}_partial<B: serde::Serialize + ?Sized>({}) -> Result<{}, Error> {{",
        arguments.join(", "),
        return_type(operation)
    )
    .unwrap();
    render_operation(out, operation, false, false, true);
    writeln!(
        out,
        "        self.client.{}(operation).await",
        send_method(operation)
    )
    .unwrap();
    out.push_str("    }\n\n");
}

fn render_params(out: &mut String, operation: &Operation) {
    let optional: Vec<_> = operation
        .query_params
        .iter()
        .filter(|param| !param.required)
        .collect();
    if optional.is_empty() {
        return;
    }
    writeln!(out, "/// Optional query parameters for `{}`.", operation.id).unwrap();
    out.push_str("#[derive(Debug, Clone, Default, PartialEq)]\n");
    writeln!(out, "pub struct {}Params {{", operation.id).unwrap();
    for param in optional {
        match &param.description {
            Some(description) => out.push_str(&doc_comment(Some(description), "    ")),
            None => writeln!(out, "    /// `{}`.", param.wire_name).unwrap(),
        }
        if let Some(note) = &param.deprecated {
            writeln!(out, "    #[deprecated(note = {})]", string_literal(note)).unwrap();
        }
        writeln!(
            out,
            "    pub {}: Option<{}>,",
            field_ident(&param.wire_name),
            owned_type(param.kind)
        )
        .unwrap();
    }
    out.push_str("}\n\n");
}

#[allow(clippy::too_many_lines)]
fn render_method(
    out: &mut String,
    operation: &Operation,
    model: &Model,
    streaming: bool,
) -> Result<(), String> {
    let arguments = arguments(operation, false, streaming);

    out.push_str(&doc_comment(operation.description.as_deref(), "    "));
    if operation.description.is_some() {
        out.push_str("    ///\n");
    }
    if operation.internal {
        writeln!(out, "    /// {INTERNAL_NOTICE}\n    ///").unwrap();
    }
    if streaming {
        writeln!(
            out,
            "    /// [`Self::{}`] with a [`RequestBody`]: a file or a stream, read as it is sent and\n    /// reopened for each attempt, reporting progress; its content type is the body's own.\n    ///",
            operation.method_name
        )
        .unwrap();
    }
    if let Some((key, _)) = wrapped_items(operation, model)? {
        writeln!(
            out,
            "    /// Each page is the envelope; its `{key}` member is the collection, which [`AccountClient::collect_all`] and [`AccountClient::items`] gather across pages. The other members are on every page: read them off the first.\n    ///",
        )
        .unwrap();
    }
    let eligible = operation.idempotent
        || matches!(
            operation.http_method.as_str(),
            "GET" | "HEAD" | "PUT" | "DELETE"
        );
    if eligible {
        writeln!(
            out,
            "    /// `{} {}` — idempotent; retries up to {} attempt(s) on {}.",
            operation.http_method,
            operation.path,
            operation.retry.max,
            operation
                .retry
                .retry_on
                .iter()
                .map(ToString::to_string)
                .collect::<Vec<_>>()
                .join(", ")
        )
        .unwrap();
    } else {
        writeln!(
            out,
            "    /// `{} {}` — not idempotent, sent exactly once.",
            operation.http_method, operation.path
        )
        .unwrap();
    }
    if let Some(note) = &operation.deprecated {
        writeln!(out, "    #[deprecated(note = {})]", string_literal(note)).unwrap();
    }
    if operation
        .query_params
        .iter()
        .any(|param| param.deprecated.is_some())
    {
        out.push_str("    #[allow(deprecated)]\n");
    }
    writeln!(
        out,
        "    pub async fn {}{}({}) -> Result<{}, Error> {{",
        operation.method_name,
        if streaming { "_with_body" } else { "" },
        arguments.join(", "),
        return_type(operation)
    )
    .unwrap();

    render_operation(out, operation, false, streaming, false);
    writeln!(
        out,
        "        self.client.{}(operation).await",
        send_method(operation)
    )
    .unwrap();
    out.push_str("    }\n\n");
    Ok(())
}

/// The walking method's parameters. Its page sibling takes the same ones, plus the
/// continuation, so the two cannot drift apart, except that a walk-required query
/// parameter is an `Option` there: a continuation carries the query (SPEC §8, steps 1
/// and 2d).
fn arguments(operation: &Operation, page_sibling: bool, streaming: bool) -> Vec<String> {
    let mut arguments = vec!["&self".to_string()];
    for param in &operation.path_params {
        arguments.push(format!(
            "{}: {}",
            field_ident(&param.wire_name),
            borrowed_type(param.kind)
        ));
    }
    for param in operation.query_params.iter().filter(|param| param.required) {
        let kind = borrowed_type(param.kind);
        arguments.push(format!(
            "{}: {}",
            field_ident(&param.wire_name),
            if page_sibling {
                format!("Option<{kind}>")
            } else {
                kind.to_string()
            }
        ));
    }
    let has_params = operation.query_params.iter().any(|param| !param.required);
    if has_params {
        arguments.push(format!("params: &{}Params", operation.id));
    }
    match &operation.body {
        Body::None => {}
        Body::Json(body) => arguments.push(format!("body: &{body}")),
        Body::Octet if streaming => arguments.push("body: RequestBody".to_string()),
        Body::Octet => {
            arguments.push("content_type: &str".to_string());
            arguments.push("body: Bytes".to_string());
        }
        Body::Multipart { .. } => {
            arguments.push("filename: &str".to_string());
            arguments.push("content_type: &str".to_string());
            arguments.push("body: Bytes".to_string());
        }
    }
    arguments
}

/// The request the method sends, built into `operation`: the walking method and its page
/// sibling share this, so the sibling's first page is the walk's first request.
fn render_operation(
    out: &mut String,
    operation: &Operation,
    page_sibling: bool,
    streaming: bool,
    partial: bool,
) {
    let path_arguments: Vec<String> = operation
        .path_params
        .iter()
        .map(|param| format!("&{}", field_ident(&param.wire_name)))
        .collect();
    let binding = if operation.query_params.is_empty() && matches!(operation.body, Body::None) {
        "let"
    } else {
        "let mut"
    };
    writeln!(
        out,
        "        {binding} operation = self.client.operation(&routes::{}, &[{}]);",
        constant_name(&operation.id),
        path_arguments.join(", ")
    )
    .unwrap();
    for param in &operation.query_params {
        let ident = field_ident(&param.wire_name);
        let wire = string_literal(&param.wire_name);
        match (param.required, param.kind) {
            (true, kind) if page_sibling => {
                let send = if matches!(kind, ParamKind::StringList | ParamKind::Int64List) {
                    "query_list"
                } else {
                    "query"
                };
                writeln!(
                    out,
                    "        if let Some({ident}) = {ident} {{\n            operation.{send}({wire}, {ident});\n        }}"
                )
                .unwrap();
            }
            (true, ParamKind::StringList | ParamKind::Int64List) => {
                writeln!(out, "        operation.query_list({wire}, {ident});").unwrap();
            }
            (true, _) => writeln!(out, "        operation.query({wire}, {ident});").unwrap(),
            (false, ParamKind::StringList | ParamKind::Int64List) => writeln!(
                out,
                "        operation.query_list_optional({wire}, params.{ident}.as_deref());"
            )
            .unwrap(),
            (false, _) => writeln!(
                out,
                "        operation.query_optional({wire}, params.{ident}.as_ref());"
            )
            .unwrap(),
        }
    }
    match &operation.body {
        Body::None => {}
        Body::Json(_) => out.push_str(&json_body(operation, partial)),
        Body::Octet if streaming => out.push_str("        operation.request_body(body);\n"),
        Body::Octet => out.push_str("        operation.bytes(content_type, body);\n"),
        Body::Multipart { field } => writeln!(
            out,
            "        operation.multipart({}, filename, content_type, &body);",
            string_literal(field)
        )
        .unwrap(),
    }
}

/// SPEC §8's single-page sibling of a Link-paginated read: one request, the first page or
/// the one a continuation names, never followed.
fn render_page_sibling(
    out: &mut String,
    operation: &Operation,
    model: &Model,
) -> Result<(), String> {
    let Response::Json(response) = &operation.response else {
        return Ok(());
    };
    let wrapped = wrapped_items(operation, model)?;
    let returns = match &wrapped {
        Some(_) => wrapped_page_type(operation),
        None => format!("PageRead<{}>", bare_item(operation, model, response)?),
    };
    let mut arguments = arguments(operation, true, false);
    arguments.push("continuation: Option<&str>".to_string());
    let required: Vec<&str> = operation
        .query_params
        .iter()
        .filter(|param| param.required)
        .map(|param| param.wire_name.as_str())
        .collect();
    let walk = operation.method_name.trim_start_matches("r#");
    writeln!(
        out,
        "    /// One page of [`Self::{walk}`] (SPEC §8, Single-Page Reads).\n    ///\n    /// Exactly one request, never followed. With no `continuation`, or an empty one, it\n    /// reads the first page from these parameters, as [`Self::{walk}`] would. A non-empty\n    /// `continuation` wins: pass a page's\n    /// [`PageRead::next`](crate::pagination::PageRead::next) to read the one after it. It is\n    /// sent verbatim with its own query, and this call's filters and `page` are ignored. A\n    /// continuation that is not an absolute URL on the client's `base_url` origin, or whose\n    /// path is not the one these path parameters build, is refused with a `usage` error\n    /// before anything is sent.",
    )
    .unwrap();
    if !required.is_empty() {
        let names: Vec<String> = required
            .iter()
            .map(|wire| format!("`{}`", field_ident(wire)))
            .collect();
        writeln!(
            out,
            "    ///\n    /// {} may be `None` when a `continuation` is given: it carries the query. `None`\n    /// with no continuation is a `usage` error before anything is sent.",
            names.join(", ")
        )
        .unwrap();
    }
    if operation.deprecated.is_some() {
        writeln!(
            out,
            "    #[deprecated(note = {})]",
            string_literal(operation.deprecated.as_deref().unwrap_or_default())
        )
        .unwrap();
    }
    if operation
        .query_params
        .iter()
        .any(|param| param.deprecated.is_some())
    {
        out.push_str("    #[allow(deprecated)]\n");
    }
    writeln!(
        out,
        "    pub async fn {}({}) -> Result<{returns}, Error> {{",
        page_sibling_name(&operation.method_name),
        arguments.join(", "),
    )
    .unwrap();
    // A walk-required query parameter left out needs a continuation to carry the
    // query: without one, a usage error before anything is sent.
    for wire in &required {
        let ident = field_ident(wire);
        writeln!(
            out,
            "        if {ident}.is_none() && continuation.is_none_or(str::is_empty) {{\n            return Err(Error::usage({}));\n        }}",
            string_literal(&format!("{wire} is required unless a continuation is given"))
        )
        .unwrap();
    }
    render_operation(out, operation, true, false, false);
    match wrapped {
        None => writeln!(
            out,
            "        self.client\n            .read_page::<{response}>(operation, continuation)\n            .await"
        )
        .unwrap(),
        Some((key, _)) => {
            writeln!(
                out,
                "        let (value, cursor) = self\n            .client\n            .read_page_value::<{response}>(operation, continuation)\n            .await?;"
            )
            .unwrap();
            let Some(Shape::Struct(fields)) = model
                .schemas
                .iter()
                .find(|schema| &schema.name == response)
                .map(|schema| &schema.shape)
            else {
                return Err(format!("{}: {response} is not a struct", operation.id));
            };
            writeln!(out, "        Ok({} {{", wrapped_page_type(operation)).unwrap();
            for field in fields {
                let ident = field_ident(&field.wire_name);
                if field.wire_name == key {
                    writeln!(out, "            {ident}: cursor.with_items(value.{ident}),").unwrap();
                } else {
                    writeln!(out, "            {ident}: value.{ident},").unwrap();
                }
            }
            out.push_str("        })\n");
        }
    }
    out.push_str("    }\n\n");
    Ok(())
}

/// The element type of a bare-array Link-paginated response.
fn bare_item(operation: &Operation, model: &Model, response: &str) -> Result<String, String> {
    match model
        .schemas
        .iter()
        .find(|schema| schema.name == response)
        .map(|schema| &schema.shape)
    {
        Some(Shape::Alias(FieldType::List(item))) => Ok(rust_type(item, false)),
        _ => Err(format!(
            "{} is Link-paginated, but {response} is neither an array nor keyed by x-basecamp-pagination.key",
            operation.id
        )),
    }
}

/// SPEC §24's link sibling: the operation sent to a server-provided link. The link replaces
/// every path parameter, the account id included; the body is the id method's; the request
/// goes through the same send as the id method, under the same route, so hooks, retry and
/// decoding cannot differ.
fn render_link_sibling(out: &mut String, operation: &Operation) {
    let Some(action) = &operation.link_action else {
        return;
    };
    let link = link_type(&action.kind);
    let mut arguments = vec!["&self".to_string(), format!("link: &{link}")];
    match &operation.body {
        Body::None => {}
        Body::Json(body) => arguments.push(format!("body: &{body}")),
        Body::Octet => {
            arguments.push("content_type: &str".to_string());
            arguments.push("body: Bytes".to_string());
        }
        Body::Multipart { .. } => {
            arguments.push("filename: &str".to_string());
            arguments.push("content_type: &str".to_string());
            arguments.push("body: Bytes".to_string());
        }
    }
    let method = operation.method_name.trim_start_matches("r#");
    writeln!(
        out,
        "    /// [`Self::{method}`] sent to a server-provided [`{link}`] (SPEC §24): `{}` to the link\n    /// verbatim, nothing added, under `{}`'s hooks, retry policy and error mapping. A\n    /// link that is not absolute, carries userinfo, a query or a fragment, is not on the\n    /// client's API origin (or the app origin it rewrites), has an empty or dot path segment,\n    /// an encoded backslash, or an encoded slash outside the segment `*` matches, is not in the\n    /// client's account, or does not end in `{}` is refused with a `usage` error before anything\n    /// is sent.",
        operation.http_method, operation.id, action.path_suffix
    )
    .unwrap();
    if let Some(note) = &operation.deprecated {
        writeln!(out, "    #[deprecated(note = {})]", string_literal(note)).unwrap();
    }
    writeln!(
        out,
        "    pub async fn {}({}) -> Result<{}, Error> {{",
        link_sibling_name(&operation.method_name),
        arguments.join(", "),
        return_type(operation)
    )
    .unwrap();
    let binding = if matches!(operation.body, Body::None) {
        "let"
    } else {
        "let mut"
    };
    writeln!(
        out,
        "        {binding} operation = self\n            .client\n            .link_operation(&routes::{}, link)?;",
        constant_name(&operation.id)
    )
    .unwrap();
    match &operation.body {
        Body::None => {}
        Body::Json(_) => out.push_str(&json_body(operation, false)),
        Body::Octet => out.push_str("        operation.bytes(content_type, body);\n"),
        Body::Multipart { field } => writeln!(
            out,
            "        operation.multipart({}, filename, content_type, &body);",
            string_literal(field)
        )
        .unwrap(),
    }
    writeln!(
        out,
        "        self.client.{}(operation).await",
        send_method(operation)
    )
    .unwrap();
    out.push_str("    }\n\n");
}

fn uses_types(operation: &Operation) -> bool {
    matches!(operation.body, Body::Json(_)) || matches!(operation.response, Response::Json(_))
}

fn return_type(operation: &Operation) -> String {
    match (&operation.response, operation.pagination.link().is_some()) {
        (Response::Empty, _) => "()".into(),
        (Response::Json(name), true) => format!("Page<{name}>"),
        (Response::Json(name), false) if operation.may_be_empty => format!("Option<{name}>"),
        (Response::Json(name), false) => name.clone(),
    }
}

fn send_method(operation: &Operation) -> &'static str {
    match (&operation.response, operation.pagination.link().is_some()) {
        (Response::Empty, _) => "send_unit",
        (Response::Json(_), true) => "send_page",
        (Response::Json(_), false) if operation.may_be_empty => "send_if_any",
        (Response::Json(_), false) => "send",
    }
}

fn owned_type(kind: ParamKind) -> &'static str {
    match kind {
        ParamKind::String => "String",
        ParamKind::Bool => "bool",
        ParamKind::Int32 => "i32",
        ParamKind::Int64 => "i64",
        ParamKind::StringList => "Vec<String>",
        ParamKind::Int64List => "Vec<i64>",
    }
}

fn borrowed_type(kind: ParamKind) -> &'static str {
    match kind {
        ParamKind::String => "&str",
        ParamKind::Bool => "bool",
        ParamKind::Int32 => "i32",
        ParamKind::Int64 => "i64",
        ParamKind::StringList => "&[String]",
        ParamKind::Int64List => "&[i64]",
    }
}
