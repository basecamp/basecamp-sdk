use std::fmt::Write;

use std::collections::{BTreeMap, BTreeSet};

use crate::emit::{
    HEADER, check_cursor_key, doc_comment, string_literal, wrapped_items, wrapped_page_type,
};
use crate::model::{
    Field, FieldType, Model, Operation, Response, Role, Schema, Shape, link_accessor, link_type,
};
use crate::naming::{field_ident, variant_name};

/// The envelopes that paginated reads gather over, by response type: the member that holds
/// the collection and its element type. Two operations may share an envelope only if they
/// agree on the member.
fn envelopes(model: &Model) -> Result<BTreeMap<String, (String, String)>, String> {
    let mut envelopes: BTreeMap<String, (String, String)> = BTreeMap::new();
    for operation in model.operations() {
        // A cursor operation contributes no envelope, but its key still has to
        // name a real collection member -- nothing else in the pipeline reads
        // it, so this sweep is where a typo is caught before it reaches the
        // shipped route catalogue.
        check_cursor_key(operation, model)?;
        let Some((key, item)) = wrapped_items(operation, model)? else {
            continue;
        };
        let Response::Json(response) = &operation.response else {
            continue;
        };
        match envelopes.get(response) {
            Some((known, _)) if known != key => {
                return Err(format!(
                    "{}: paginates {response} over `{key}`, but another operation paginates it over `{known}`",
                    operation.id
                ));
            }
            _ => {
                envelopes.insert(response.clone(), (key.to_string(), item));
            }
        }
    }
    Ok(envelopes)
}

pub(crate) fn render(model: &Model) -> Result<String, String> {
    let envelopes = envelopes(model)?;
    let mut out = String::from(HEADER);
    out.push_str("//! The request and response shapes the Basecamp API speaks.\n\n");
    // A field of a deprecated type warns at its declaration; the field carries its own
    // `#[deprecated]` for callers, so the module's own reference is the one silenced.
    out.push_str("#![allow(deprecated, clippy::doc_markdown)]\n\n");
    out.push_str("use std::collections::BTreeMap;\n\n");
    out.push_str("use serde::{Deserialize, Serialize};\n\n");
    out.push_str(
        "use crate::types::{AuthRoutableUrl, Date, DateChange, DateTime, FlexibleTime, IdChange, SensitiveString};\n\n",
    );
    let people = people(model);
    let defaults = defaults(model, &people);
    for schema in &model.schemas {
        render_schema(&mut out, schema, &people, &defaults);
        if let Some((key, item)) = envelopes.get(&schema.name) {
            writeln!(
                out,
                "impl crate::pagination::PageItems for {} {{\n    type Item = {item};\n\n    fn into_items(self) -> Vec<{item}> {{\n        self.{}\n    }}\n}}\n",
                schema.name,
                field_ident(key)
            )
            .unwrap();
        }
    }
    for operation in model.operations() {
        render_wrapped_page(&mut out, operation, model, &people)?;
    }
    Ok(out)
}

/// The page sibling's answer for a wrapped read (SPEC §8, Single-Page Reads): the envelope's
/// members as this one response carried them, its collection member a
/// [`PageRead`](crate::pagination::PageRead) of this page's items in place of the list.
fn render_wrapped_page(
    out: &mut String,
    operation: &Operation,
    model: &Model,
    people: &BTreeSet<String>,
) -> Result<(), String> {
    let Some((key, item)) = wrapped_items(operation, model)? else {
        return Ok(());
    };
    let Response::Json(response) = &operation.response else {
        return Ok(());
    };
    let name = wrapped_page_type(operation);
    if model.schemas.iter().any(|schema| schema.name == name) {
        return Err(format!(
            "{}'s page type {name} collides with the schema of the same name",
            operation.id
        ));
    }
    let Some(Shape::Struct(fields)) = model
        .schemas
        .iter()
        .find(|schema| &schema.name == response)
        .map(|schema| &schema.shape)
    else {
        return Err(format!("{}: {response} is not a struct", operation.id));
    };
    writeln!(
        out,
        "/// One page of `{}` (SPEC §8, Single-Page Reads): the members of\n/// `{response}` as this one response carried them, its `{key}` member a\n/// [`PageRead`](crate::pagination::PageRead) of this page's items and the continuation\n/// for the next.",
        operation.id
    )
    .unwrap();
    out.push_str(
        "#[derive(Debug, Clone, PartialEq)]
#[non_exhaustive]
",
    );
    writeln!(out, "pub struct {name} {{").unwrap();
    for field in fields {
        let ident = field_ident(&field.wire_name);
        if field.wire_name == key {
            writeln!(
                out,
                "    /// This page of `{key}`, with the continuation for the next.\n    pub {ident}: crate::pagination::PageRead<{item}>,"
            )
            .unwrap();
            continue;
        }
        match &field.description {
            Some(description) => out.push_str(&doc_comment(Some(description), "    ")),
            None => writeln!(out, "    /// `{}`.", field.wire_name).unwrap(),
        }
        if let Some(note) = &field.deprecated {
            writeln!(out, "    #[deprecated(note = {})]", string_literal(note)).unwrap();
        }
        let (declared, _) = declare(field, people);
        writeln!(out, "    pub {ident}: {declared},").unwrap();
    }
    out.push_str(
        "}

",
    );
    Ok(())
}

/// The shapes Go decodes as a person: a struct whose id is a required `FlexibleInt64`
/// (`generated.Person.Id` is `types.FlexibleInt64`). Keyed on that marker rather than a name,
/// so it reaches exactly what the reference's flexible decoder reaches — a person type whose id
/// is a plain `int64` in Go (`UpcomingSchedulePerson`, `OutOfOfficePerson`, …) is not one.
fn people(model: &Model) -> BTreeSet<String> {
    model
        .schemas
        .iter()
        .filter(|schema| match &schema.shape {
            Shape::Struct(fields) => fields.iter().any(|field| {
                field.required && !field.nullable && field.kind == FieldType::FlexibleInt64
            }),
            _ => false,
        })
        .map(|schema| schema.name.clone())
        .collect()
}

/// The shapes that implement `Default`. A request struct with a required member has none (see
/// `render_constructor`), nullable or not, and neither has any struct holding such a struct in
/// a member that is not an `Option`: a derived `Default` needs one for every member. Found as a fixed point, since
/// a shape can lose it through another that lost it.
fn defaults(model: &Model, people: &BTreeSet<String>) -> BTreeSet<String> {
    let mut defaults: BTreeSet<String> = model
        .schemas
        .iter()
        .filter(|schema| match &schema.shape {
            Shape::Struct(fields) => {
                schema.role == Role::Response || fields.iter().all(|field| !field.required)
            }
            _ => true,
        })
        .map(|schema| schema.name.clone())
        .collect();
    loop {
        let lost: Vec<String> = model
            .schemas
            .iter()
            .filter(|schema| defaults.contains(&schema.name))
            .filter(|schema| match &schema.shape {
                Shape::Struct(fields) => fields.iter().any(|field| {
                    !is_declared_option(field, people) && !has_default(&field.kind, &defaults)
                }),
                Shape::Alias(kind) => !has_default(kind, &defaults),
                Shape::Enum(_) | Shape::Bytes => false,
            })
            .map(|schema| schema.name.clone())
            .collect();
        if lost.is_empty() {
            return defaults;
        }
        for name in lost {
            defaults.remove(&name);
        }
    }
}

/// Whether a member of this type can be defaulted. Collections and every scalar the generated
/// types use default; a named shape does only if it is in `defaults`.
fn has_default(kind: &FieldType, defaults: &BTreeSet<String>) -> bool {
    match kind {
        FieldType::Named(name) => defaults.contains(name),
        _ => true,
    }
}

fn render_schema(
    out: &mut String,
    schema: &Schema,
    people: &BTreeSet<String>,
    defaults: &BTreeSet<String>,
) {
    match &schema.shape {
        Shape::Alias(kind) => {
            doc(out, schema, &format!("`{}`.", schema.name));
            writeln!(
                out,
                "pub type {} = {};\n",
                schema.name,
                rust_type(kind, false)
            )
            .unwrap();
        }
        Shape::Bytes => {
            doc(out, schema, "A raw byte payload, sent as the request body.");
            writeln!(out, "pub type {} = Vec<u8>;\n", schema.name).unwrap();
        }
        Shape::Enum(values) => render_enum(out, schema, values),
        Shape::Struct(fields) => render_struct(out, schema, fields, people, defaults),
    }
}

fn doc(out: &mut String, schema: &Schema, fallback: &str) {
    match &schema.description {
        Some(description) => out.push_str(&doc_comment(Some(description), "")),
        None => writeln!(out, "/// {fallback}").unwrap(),
    }
    if let Some(note) = &schema.deprecated {
        writeln!(out, "#[deprecated(note = {})]", string_literal(note)).unwrap();
    }
}

fn render_struct(
    out: &mut String,
    schema: &Schema,
    fields: &[Field],
    people: &BTreeSet<String>,
    defaults: &BTreeSet<String>,
) {
    doc(
        out,
        schema,
        &format!("The `{}` shape of the Basecamp API.", schema.name),
    );
    if defaults.contains(&schema.name) {
        out.push_str("#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]\n");
    } else {
        out.push_str("#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]\n");
    }
    if schema.role == Role::Response {
        out.push_str("#[non_exhaustive]\n");
    }
    writeln!(out, "pub struct {} {{", schema.name).unwrap();
    for field in fields {
        let ident = field_ident(&field.wire_name);
        match &field.description {
            Some(description) => out.push_str(&doc_comment(Some(description), "    ")),
            None => writeln!(out, "    /// `{}`.", field.wire_name).unwrap(),
        }
        if let Some(note) = &field.deprecated {
            writeln!(out, "    #[deprecated(note = {})]", string_literal(note)).unwrap();
        }
        let mut attributes = Vec::new();
        if ident.trim_start_matches("r#") != field.wire_name {
            attributes.push(format!("rename = {}", string_literal(&field.wire_name)));
        }
        let (declared, serde) = declare(field, people);
        attributes.extend(serde);
        if !attributes.is_empty() {
            writeln!(out, "    #[serde({})]", attributes.join(", ")).unwrap();
        }
        writeln!(out, "    pub {ident}: {declared},").unwrap();
    }
    out.push_str("}\n\n");
    if schema.role == Role::Request && fields.iter().any(|field| field.required) {
        render_constructor(out, schema, fields, people);
    }
    render_link_accessors(out, schema, fields);
}

/// SPEC §24: each server-provided link member gets an accessor next to its untouched string
/// field, answering it as its kind's link value. A member that may be absent or null answers
/// an `Option`; a required, non-null one answers the link itself.
fn render_link_accessors(out: &mut String, schema: &Schema, fields: &[Field]) {
    let links: Vec<(&Field, &String)> = fields
        .iter()
        .filter_map(|field| field.link.as_ref().map(|kind| (field, kind)))
        .collect();
    if links.is_empty() {
        return;
    }
    writeln!(out, "impl {} {{", schema.name).unwrap();
    for (field, kind) in links {
        let ident = field_ident(&field.wire_name);
        let link = format!("crate::links::{}", link_type(kind));
        writeln!(
            out,
            "    /// `{}` as a [`{}`]({link}) (SPEC §24).",
            field.wire_name,
            link_type(kind)
        )
        .unwrap();
        if field.deprecated.is_some() {
            out.push_str("    #[allow(deprecated)]\n");
        }
        if field.required && !field.nullable {
            writeln!(
                out,
                "    pub fn {}(&self) -> {link} {{\n        {link}::new(self.{ident}.clone())\n    }}\n",
                link_accessor(kind)
            )
            .unwrap();
        } else {
            writeln!(
                out,
                "    pub fn {}(&self) -> Option<{link}> {{\n        self.{ident}.as_deref().map({link}::new)\n    }}\n",
                link_accessor(kind)
            )
            .unwrap();
        }
    }
    out.push_str("}\n\n");
}

/// A request struct with a required member gets no `Default`: a defaulted civil date is
/// `1970-01-01`, a defaulted open enum the empty unknown value, and a defaulted required but
/// nullable member an explicit `null`, each sent as if the caller had chosen it. Instead `new`
/// takes every required member, in declaration order, and starts every optional one at `None`.
/// A required nullable member takes its declared `Option<T>`, so `null` is the caller's call.
/// A `String` member takes `impl Into<String>`, so a literal needs no `.into()`; every other
/// member takes its own declared type.
fn render_constructor(
    out: &mut String,
    schema: &Schema,
    fields: &[Field],
    people: &BTreeSet<String>,
) {
    let mut arguments = Vec::new();
    let mut members = Vec::new();
    for field in fields {
        let ident = field_ident(&field.wire_name);
        if field.required {
            let (declared, _) = declare(field, people);
            if declared == "String" {
                arguments.push(format!("{ident}: impl Into<String>"));
                members.push(format!("            {ident}: {ident}.into(),"));
            } else {
                arguments.push(format!("{ident}: {declared}"));
                members.push(format!("            {ident},"));
            }
        } else {
            members.push(format!("            {ident}: None,"));
        }
    }
    writeln!(out, "impl {} {{", schema.name).unwrap();
    // The doc says only what holds for this struct: no `None` sentence where every member is
    // required, no `Into<String>` one where no argument takes it.
    let mut lines =
        vec!["Builds the request from its required members, in declaration order.".to_string()];
    if fields.iter().any(|field| !field.required) {
        lines.push("Every optional member starts as `None`.".into());
    }
    if arguments
        .iter()
        .any(|argument| argument.ends_with(": impl Into<String>"))
    {
        lines.push("A `String` member accepts anything `Into<String>`.".into());
    }
    if fields
        .iter()
        .any(|field| field.required && declare(field, people).0.starts_with("Option<"))
    {
        lines.push(
            "A required member that may be `null` takes an `Option`: `None` sends `null`.".into(),
        );
    }
    for line in &lines {
        writeln!(out, "    /// {line}").unwrap();
    }
    if arguments.len() > 7 {
        out.push_str("    #[allow(clippy::too_many_arguments)]\n");
    }
    writeln!(out, "    pub fn new({}) -> Self {{", arguments.join(", ")).unwrap();
    out.push_str("        Self {\n");
    for member in members {
        writeln!(out, "{member}").unwrap();
    }
    out.push_str("        }\n    }\n}\n\n");
}

/// A field's declared Rust type and its serde attributes. A field is `Option` unless it is
/// required, not nullable and not a `FlexInt` (an absent required `FlexInt` reads as `None`).
/// The struct body and the request constructor both read this, so a constructor argument always
/// has its member's declared type.
fn declare(field: &Field, people: &BTreeSet<String>) -> (String, Vec<String>) {
    let mut attributes = Vec::new();
    let kind = rust_type(&field.kind, field.recursive);
    // A list of people reads a `null` element as the zero person, as Go's decoder does
    // for a `[]Person` element; see `crate::types::person_list`.
    let people_list = matches!(&field.kind, FieldType::List(item)
        if matches!(item.as_ref(), FieldType::Named(name) if people.contains(name)));
    let declared = match (field.required, field.nullable, &field.kind) {
        (true, true, FieldType::List(_)) if people_list => {
            attributes.push(
                "deserialize_with = \"crate::types::person_list::deserialize_optional\"".into(),
            );
            format!("Option<{kind}>")
        }
        (true, false, FieldType::List(_)) if people_list => {
            attributes.push("deserialize_with = \"crate::types::person_list::deserialize\"".into());
            kind
        }
        (false, _, FieldType::List(_)) if people_list => {
            attributes.push("default".into());
            attributes.push(
                "deserialize_with = \"crate::types::person_list::deserialize_optional\"".into(),
            );
            attributes.push("skip_serializing_if = \"Option::is_none\"".into());
            format!("Option<{kind}>")
        }
        // Present-and-nullable: the key must be there, the value may be null. Serde's
        // missing-means-None shortcut is switched off so an absent key still fails.
        (true, true, FieldType::FlexInt) => {
            attributes.push("deserialize_with = \"crate::types::flex_int::deserialize\"".into());
            format!("Option<{kind}>")
        }
        (true, true, _) => {
            attributes.push("deserialize_with = \"serde::Deserialize::deserialize\"".into());
            format!("Option<{kind}>")
        }
        (true, false, FieldType::FlexInt) => {
            attributes.push("default".into());
            attributes.push("deserialize_with = \"crate::types::flex_int::deserialize\"".into());
            format!("Option<{kind}>")
        }
        // An absent id is Go's zero value, `0`, and no error: `FlexibleInt64`'s reader is
        // only called for a key that is there. An explicit `null` still reaches the reader
        // and fails, as `ParseInt("")` fails it in the reference.
        (true, false, FieldType::FlexibleInt64) => {
            attributes.push("default".into());
            attributes
                .push("deserialize_with = \"crate::types::flexible_i64::deserialize\"".into());
            kind
        }
        // A required member is always present (SPEC §10): an absent key is a malformed
        // body, never a zero value read in its place.
        (true, false, _) => kind,
        (false, _, FieldType::FlexInt) => {
            attributes.push("default".into());
            attributes.push("deserialize_with = \"crate::types::flex_int::deserialize\"".into());
            attributes.push("skip_serializing_if = \"Option::is_none\"".into());
            format!("Option<{kind}>")
        }
        (false, _, FieldType::FlexibleInt64) => {
            attributes.push("default".into());
            attributes.push(
                "deserialize_with = \"crate::types::flexible_i64::deserialize_optional\"".into(),
            );
            attributes.push("skip_serializing_if = \"Option::is_none\"".into());
            format!("Option<{kind}>")
        }
        (false, _, _) => {
            attributes.push("default".into());
            attributes.push("skip_serializing_if = \"Option::is_none\"".into());
            format!("Option<{kind}>")
        }
    };
    (declared, attributes)
}

/// Whether a field is declared as an `Option`, so a derived `Default` needs nothing of its type.
/// Not whether a caller may leave it out: a required nullable member is an `Option` too.
fn is_declared_option(field: &Field, people: &BTreeSet<String>) -> bool {
    declare(field, people).0.starts_with("Option<")
}

fn render_enum(out: &mut String, schema: &Schema, values: &[String]) {
    doc(
        out,
        schema,
        &format!("The `{}` values the Basecamp API declares.", schema.name),
    );
    out.push_str("#[derive(Debug, Clone, PartialEq, Eq, Hash)]\n#[non_exhaustive]\n");
    writeln!(out, "pub enum {} {{", schema.name).unwrap();
    for value in values {
        writeln!(out, "    /// `{value}`.\n    {},", variant_name(value)).unwrap();
    }
    out.push_str("    /// A value this SDK does not know, kept as the API sent it so a read-modify-write\n    /// round-trips it.\n    Unknown(String),\n}\n\n");

    writeln!(out, "impl {} {{", schema.name).unwrap();
    out.push_str("    /// The value as the API spells it.\n    pub fn as_str(&self) -> &str {\n        match self {\n");
    for value in values {
        writeln!(
            out,
            "            {}::{} => {},",
            schema.name,
            variant_name(value),
            string_literal(value)
        )
        .unwrap();
    }
    writeln!(out, "            {}::Unknown(value) => value,", schema.name).unwrap();
    out.push_str("        }\n    }\n\n");
    out.push_str("    /// Whether this is a value the SDK knows: false only for `Unknown`. Every declared\n    /// value decodes, and converts, to its own variant, so an `Unknown` holding a declared\n    /// spelling arises only by building one by hand.\n");
    writeln!(
        out,
        "    pub fn is_known(&self) -> bool {{\n        !matches!(self, {}::Unknown(_))\n    }}\n}}\n",
        schema.name
    )
    .unwrap();

    writeln!(out, "impl From<&str> for {} {{", schema.name).unwrap();
    out.push_str("    fn from(value: &str) -> Self {\n        match value {\n");
    for value in values {
        writeln!(
            out,
            "            {} => {}::{},",
            string_literal(value),
            schema.name,
            variant_name(value)
        )
        .unwrap();
    }
    writeln!(
        out,
        "            other => {}::Unknown(other.to_string()),",
        schema.name
    )
    .unwrap();
    out.push_str("        }\n    }\n}\n\n");

    // An owned string becomes an unknown value without a second allocation.
    writeln!(out, "impl From<String> for {} {{", schema.name).unwrap();
    out.push_str("    fn from(value: String) -> Self {\n        match value.as_str() {\n");
    for value in values {
        writeln!(
            out,
            "            {} => {}::{},",
            string_literal(value),
            schema.name,
            variant_name(value)
        )
        .unwrap();
    }
    writeln!(out, "            _ => {}::Unknown(value),", schema.name).unwrap();
    out.push_str("        }\n    }\n}\n\n");

    // No known value is a better default than another, and the first one would be sent as if
    // the caller had chosen it: the default is the empty unknown value, Go's zero value `""`.
    writeln!(
        out,
        "impl Default for {} {{\n    /// The empty, unknown value (`\"\"`), not any value the API declares.\n    fn default() -> Self {{\n        Self::Unknown(String::new())\n    }}\n}}\n",
        schema.name
    )
    .unwrap();
    writeln!(
        out,
        "impl std::fmt::Display for {} {{\n    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {{\n        f.write_str(self.as_str())\n    }}\n}}\n",
        schema.name
    )
    .unwrap();
    writeln!(
        out,
        "impl Serialize for {} {{\n    fn serialize<S: serde::Serializer>(&self, serializer: S) -> Result<S::Ok, S::Error> {{\n        serializer.serialize_str(self.as_str())\n    }}\n}}\n",
        schema.name
    )
    .unwrap();
    writeln!(
        out,
        "impl<'de> Deserialize<'de> for {} {{\n    fn deserialize<D: serde::Deserializer<'de>>(deserializer: D) -> Result<Self, D::Error> {{\n        Ok(Self::from(String::deserialize(deserializer)?))\n    }}\n}}\n",
        schema.name
    )
    .unwrap();
}

pub(crate) fn rust_type(kind: &FieldType, recursive: bool) -> String {
    match kind {
        FieldType::String => "String".into(),
        FieldType::SensitiveString => "SensitiveString".into(),
        FieldType::AuthRoutableUrl => "AuthRoutableUrl".into(),
        FieldType::DateTime => "DateTime".into(),
        FieldType::Date => "Date".into(),
        FieldType::DateChange => "DateChange".into(),
        FieldType::IdChange => "IdChange".into(),
        FieldType::FlexibleTime => "FlexibleTime".into(),
        FieldType::Bool => "bool".into(),
        FieldType::Int32 | FieldType::FlexInt => "i32".into(),
        FieldType::Int64 | FieldType::FlexibleInt64 => "i64".into(),
        FieldType::Float => "f64".into(),
        FieldType::Json => "serde_json::Value".into(),
        FieldType::Named(name) if recursive => format!("::std::boxed::Box<{name}>"),
        FieldType::Named(name) => name.clone(),
        FieldType::List(inner) => format!("Vec<{}>", rust_type(inner, false)),
        FieldType::Map(inner) => format!("BTreeMap<String, {}>", rust_type(inner, false)),
    }
}
