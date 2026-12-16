use std::collections::{BTreeMap, BTreeSet, VecDeque};

use serde_json::Value;

use crate::naming::{Naming, module_name, struct_name};

pub(crate) struct Model {
    pub(crate) api_version: String,
    pub(crate) schemas: Vec<Schema>,
    pub(crate) services: Vec<Service>,
    /// SPEC §24's link kinds, by name: the `LinkKind` values the members
    /// (`x-basecamp-link`) and operations (`x-basecamp-link-action`) carry, each with the
    /// one path suffix its operations declare.
    pub(crate) link_kinds: BTreeMap<String, String>,
}

impl Model {
    /// Every operation, in `operationId` order.
    pub(crate) fn operations(&self) -> impl Iterator<Item = &Operation> {
        self.services.iter().flat_map(|service| &service.operations)
    }
}

pub(crate) struct Schema {
    pub(crate) name: String,
    pub(crate) description: Option<String>,
    /// The `x-deprecated-reason`, or a fixed note, when the whole shape is deprecated.
    pub(crate) deprecated: Option<String>,
    pub(crate) role: Role,
    pub(crate) shape: Shape,
}

/// Whether a shape is something a caller builds (a request body, or anything reachable from
/// one) or something the API answers with. Response shapes are `#[non_exhaustive]` so a
/// field the API grows is not a breaking change; request shapes stay literal-constructible.
#[derive(Clone, Copy, PartialEq, Eq)]
pub(crate) enum Role {
    Request,
    Response,
}

pub(crate) enum Shape {
    Struct(Vec<Field>),
    Alias(FieldType),
    Enum(Vec<String>),
    /// A raw byte payload (`contentEncoding: binary`), sent as an octet-stream body.
    Bytes,
}

pub(crate) struct Field {
    pub(crate) wire_name: String,
    pub(crate) description: Option<String>,
    pub(crate) kind: FieldType,
    pub(crate) required: bool,
    /// The wire may carry an explicit `null`: a `["T", "null"]` union, an `anyOf` with a
    /// null member, or `nullable: true`.
    pub(crate) nullable: bool,
    pub(crate) recursive: bool,
    pub(crate) deprecated: Option<String>,
    /// SPEC §24: the `x-basecamp-link` kind of a string member that is a server-provided link.
    pub(crate) link: Option<String>,
}

#[derive(Clone, PartialEq, Eq)]
pub(crate) enum FieldType {
    String,
    SensitiveString,
    AuthRoutableUrl,
    DateTime,
    Date,
    /// An optional `x-basecamp-clearable` date: unchanged, set, or cleared with `""`.
    DateChange,
    FlexibleTime,
    Bool,
    Int32,
    Int64,
    /// A nullable int32 the API may spell as a float (`1024.0`).
    FlexInt,
    /// An int64 the API may spell as a string.
    FlexibleInt64,
    Float,
    Json,
    Named(String),
    List(Box<FieldType>),
    Map(Box<FieldType>),
}

pub(crate) struct Service {
    /// `PascalCase`, as every Basecamp SDK names it: `CardTables`.
    pub(crate) name: String,
    /// The Rust module: `card_tables`.
    pub(crate) module: String,
    /// The Rust struct: `CardTablesService`.
    pub(crate) struct_name: String,
    pub(crate) operations: Vec<Operation>,
}

pub(crate) struct Operation {
    pub(crate) id: String,
    pub(crate) service: String,
    pub(crate) method_name: String,
    pub(crate) description: Option<String>,
    pub(crate) http_method: String,
    /// The path as the API serves it, without the `/{accountId}` prefix.
    pub(crate) path: String,
    pub(crate) resource_type: String,
    pub(crate) path_params: Vec<PathParam>,
    pub(crate) query_params: Vec<QueryParam>,
    pub(crate) body: Body,
    pub(crate) response: Response,
    /// `behavior-model.json`'s `idempotent: true`: the naturally idempotent mutations, the
    /// flag that opens SPEC §7's Gate 2 for a POST.
    pub(crate) idempotent: bool,
    pub(crate) readonly: bool,
    pub(crate) pagination: PaginationMode,
    pub(crate) retry: Retry,
    pub(crate) write: Option<WriteSemantics>,
    pub(crate) deprecated: Option<String>,
    /// Marked `x-basecamp-visibility: internal` (SPEC.md §5, "Internal Operations").
    pub(crate) internal: bool,
    /// SPEC §24: the `x-basecamp-link-action` that lets this operation run against a link.
    pub(crate) link_action: Option<LinkAction>,
}

/// The one service internal operations generate into, and the only thing in it.
pub(crate) const INTERNAL_SERVICE: &str = "Internal";

/// Said on every internal method and on the Internal service itself.
pub(crate) const INTERNAL_NOTICE: &str = "Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or disappear without a major version.";

/// Fail closed on visibility. An operation marked `x-basecamp-visibility: internal` must land
/// in the Internal service and nothing else may, so a marked operation can never surface on a
/// public service and an unmarked one never hides among the internal ones. Any value but
/// `"internal"` is refused rather than read as public: a typo must not publish an operation.
pub(crate) fn visibility(id: &str, operation: &Value, service: &str) -> Result<bool, String> {
    let internal = match operation.get("x-basecamp-visibility") {
        None => false,
        Some(Value::String(value)) if value == "internal" => true,
        Some(other) => {
            return Err(format!(
                "{id}: x-basecamp-visibility must be \"internal\" or absent, got {other}"
            ));
        }
    };
    if internal && service != INTERNAL_SERVICE {
        return Err(format!(
            "{id} is marked x-basecamp-visibility: internal but would generate into the public \
             {service} service; internal operations belong to the {INTERNAL_SERVICE} service \
             (tag them {INTERNAL_SERVICE})"
        ));
    }
    if !internal && service == INTERNAL_SERVICE {
        return Err(format!(
            "{id} would generate into the {INTERNAL_SERVICE} service but is not marked \
             x-basecamp-visibility: internal"
        ));
    }
    Ok(internal)
}

/// An operation's `x-basecamp-link-action`: the kind of link it can be sent to, and the path
/// suffix such a link must end with.
pub(crate) struct LinkAction {
    pub(crate) kind: String,
    pub(crate) path_suffix: String,
}

/// The method name of a link-action operation's link sibling (SPEC §24).
pub(crate) fn link_sibling_name(method_name: &str) -> String {
    format!("{}_by_link", method_name.trim_start_matches("r#"))
}

/// The type of a link kind's value: `Bookmark` → `BookmarkLink`.
pub(crate) fn link_type(kind: &str) -> String {
    format!("{kind}Link")
}

/// The model accessor that answers a member as its kind's link value: `BubbleUp` →
/// `bubble_up_link`. Named by kind, not member, so `Subscription.url` reads as
/// `subscription_link()` like every `subscription_url` does.
pub(crate) fn link_accessor(kind: &str) -> String {
    format!("{}_link", module_name(kind))
}

pub(crate) struct PathParam {
    pub(crate) wire_name: String,
    pub(crate) kind: ParamKind,
}

pub(crate) struct QueryParam {
    pub(crate) wire_name: String,
    pub(crate) kind: ParamKind,
    pub(crate) required: bool,
    pub(crate) description: Option<String>,
    pub(crate) deprecated: Option<String>,
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub(crate) enum ParamKind {
    String,
    Bool,
    Int32,
    Int64,
    StringList,
    Int64List,
}

pub(crate) enum Body {
    None,
    Json(String),
    Octet,
    Multipart { field: String },
}

pub(crate) enum Response {
    Empty,
    Json(String),
}

pub(crate) struct Pagination {
    pub(crate) key: Option<String>,
    pub(crate) total_count_header: Option<String>,
}

/// How an operation pages, kept as three states rather than `Option<Pagination>`
/// so that "pages by cursor" cannot be confused with "does not page".
///
/// Only `Link` is auto-paginated: the generated method follows
/// `Link: rel="next"` and flattens the walk. `Cursor` is declared for the route
/// catalogue and the behavior model and generates no walk at all -- each call
/// answers one page carrying its own position, and flattening would swallow
/// every one of them. Collapsing `Cursor` into `None` would make the shipped
/// catalogue say a cursor operation answers once, which is the opposite of true.
pub(crate) enum PaginationMode {
    None,
    Link(Pagination),
    Cursor { key: Option<String> },
}

impl PaginationMode {
    /// The link-walk parameters, and only those: every auto-pagination decision
    /// in the emitters asks this rather than "is anything declared".
    pub(crate) fn link(&self) -> Option<&Pagination> {
        match self {
            Self::Link(pagination) => Some(pagination),
            _ => None,
        }
    }
}

/// SPEC §8's single-page reads: every Link-paginated operation gets a sibling named after
/// its walking method with `_page` appended. A sibling that would take a name another method
/// of the same service already has is refused, never emitted beside it.
fn check_page_siblings(service: &str, operations: &[Operation]) -> Result<(), String> {
    for operation in operations
        .iter()
        .filter(|operation| operation.pagination.link().is_some())
    {
        let sibling = page_sibling_name(&operation.method_name);
        if let Some(other) = operations.iter().find(|other| other.method_name == sibling) {
            return Err(format!(
                "{}'s page sibling {service}::{sibling} collides with {}; add an [operation_methods] override to names.toml",
                operation.id, other.id
            ));
        }
    }
    Ok(())
}

/// The method name of a Link-paginated operation's single-page sibling (SPEC §8).
pub(crate) fn page_sibling_name(method_name: &str) -> String {
    format!("{}_page", method_name.trim_start_matches("r#"))
}

#[allow(clippy::struct_field_names)] // `retry_on` is the model's own key
pub(crate) struct Retry {
    pub(crate) max: u32,
    pub(crate) base_delay_ms: u64,
    pub(crate) backoff: String,
    pub(crate) retry_on: Vec<u16>,
}

pub(crate) struct WriteSemantics {
    pub(crate) clears_omitted: bool,
    pub(crate) preserved_on_omission: Vec<String>,
    /// `explicitClears`: the members the method sends cleared when the caller leaves
    /// them unset, each with the clear its schema type spells, in declaration order.
    pub(crate) explicit_clears: Vec<(String, ClearKind)>,
    /// `explicitClearDefaults`: an unset member sent as the caller's value of another
    /// member, when that one is set, instead of its clear.
    pub(crate) explicit_clear_defaults: Vec<(String, String)>,
}

/// How an explicit clear is spelled, from the member's schema type.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(crate) enum ClearKind {
    /// `string` → `""`.
    EmptyString,
    /// `array` → `[]`.
    EmptyArray,
    /// `boolean` → `false`.
    False,
}

impl Model {
    pub(crate) fn build(
        openapi: &Value,
        behavior: &Value,
        naming: &Naming,
        emittable_verbs: &[String],
    ) -> Result<Model, String> {
        let api_version = openapi["info"]["version"]
            .as_str()
            .ok_or("openapi.json has no info.version")?
            .to_string();
        let components = openapi["components"]["schemas"]
            .as_object()
            .ok_or("openapi.json has no components.schemas")?;
        check_deprecated_aliases(components, naming)?;
        let request_shapes = request_shapes(openapi, components)?;
        let schemas = build_schemas(components, &request_shapes, naming)?;
        let services = build_services(openapi, behavior, naming, emittable_verbs)?;
        let link_kinds = link_kinds(&schemas, &services)?;
        Ok(Model {
            api_version,
            schemas,
            services,
            link_kinds,
        })
    }
}

/// The keys a deprecated alias component may carry: a rename kept for compatibility
/// (`CardStep` -> `Subtask`) is nothing but a deprecated `$ref`.
const DEPRECATED_ALIAS_KEYS: &[&str] =
    &["$ref", "deprecated", "description", "x-deprecated-reason"];

/// The names `generated/types.rs` imports. A schema named like one of them would be a
/// second definition of that name, which rustc rejects.
const TYPES_PRELUDE: &[&str] = &[
    "BTreeMap",
    "Serialize",
    "Deserialize",
    "AuthRoutableUrl",
    "Date",
    "DateTime",
    "FlexibleTime",
    "SensitiveString",
];

fn is_deprecated_alias(schema: &Value) -> bool {
    schema.as_object().is_some_and(|object| {
        object.get("deprecated").and_then(Value::as_bool) == Some(true)
            && object.get("$ref").is_some_and(Value::is_string)
            && object
                .keys()
                .all(|key| DEPRECATED_ALIAS_KEYS.contains(&key.as_str()))
    })
}

fn is_object_model(schema: &Value) -> bool {
    schema["type"].as_str() == Some("object")
        && schema["properties"]
            .as_object()
            .is_some_and(|properties| !properties.is_empty())
}

/// Refuses a deprecated alias the other SDK generators cannot place, so the spec fails
/// here too rather than shipping an alias only Rust has: a missing target (which would
/// otherwise render as a `pub type` naming a type that does not exist), an alias of an
/// alias (rejected, not resolved), a target that is not an object model, and a name that
/// collides with another type in `generated/types.rs`.
fn check_deprecated_aliases(
    components: &serde_json::Map<String, Value>,
    naming: &Naming,
) -> Result<(), String> {
    for (name, schema) in components {
        if !is_deprecated_alias(schema) {
            continue;
        }
        let target = reference_name(schema["$ref"].as_str().unwrap_or_default());
        let rust_name = naming.type_for(name);
        let problem = match components.get(&target) {
            None => Some("target schema does not exist".to_string()),
            Some(target_schema) if is_deprecated_alias(target_schema) => Some(format!(
                "target is itself a deprecated alias; point {name} at the model directly"
            )),
            Some(target_schema) if !is_object_model(target_schema) => {
                Some("target is not an object model".to_string())
            }
            Some(_)
                if TYPES_PRELUDE.contains(&rust_name.as_str())
                    || components
                        .keys()
                        .any(|other| other != name && naming.type_for(other) == rust_name) =>
            {
                Some(format!("{rust_name} collides with an existing type"))
            }
            Some(_) => None,
        };
        if let Some(problem) = problem {
            return Err(format!("deprecated alias {name} -> {target}: {problem}"));
        }
    }
    Ok(())
}

/// Every schema a request body references, directly or through another schema.
fn request_shapes(
    openapi: &Value,
    components: &serde_json::Map<String, Value>,
) -> Result<BTreeSet<String>, String> {
    let mut queue = VecDeque::new();
    for (path, item) in openapi["paths"]
        .as_object()
        .ok_or("openapi.json has no paths")?
    {
        for (_, operation) in item.as_object().ok_or(format!(
            "openapi.json path {path} is not a path item object"
        ))? {
            if let Some(content) = operation["requestBody"]["content"].as_object() {
                for media in content.values() {
                    if let Some(reference) = media["schema"]["$ref"].as_str() {
                        queue.push_back(reference_name(reference));
                    }
                }
            }
        }
    }
    let mut seen = BTreeSet::new();
    while let Some(name) = queue.pop_front() {
        if !seen.insert(name.clone()) {
            continue;
        }
        let schema = components
            .get(&name)
            .ok_or(format!("request body references unknown schema {name}"))?;
        collect_references(schema, &mut queue);
    }
    Ok(seen)
}

fn collect_references(value: &Value, queue: &mut VecDeque<String>) {
    match value {
        Value::Object(object) => {
            for (key, member) in object {
                if key == "$ref" {
                    if let Some(reference) = member.as_str() {
                        queue.push_back(reference_name(reference));
                    }
                } else {
                    collect_references(member, queue);
                }
            }
        }
        Value::Array(items) => {
            for item in items {
                collect_references(item, queue);
            }
        }
        _ => {}
    }
}

fn build_schemas(
    components: &serde_json::Map<String, Value>,
    request_shapes: &BTreeSet<String>,
    naming: &Naming,
) -> Result<Vec<Schema>, String> {
    let mut schemas = Vec::new();
    for (schema_name, schema) in components {
        let name = naming.type_for(schema_name);
        let role = if request_shapes.contains(schema_name) {
            Role::Request
        } else {
            Role::Response
        };
        let shape = if let Some(properties) = schema.get("properties") {
            let required: BTreeSet<&str> = schema["required"]
                .as_array()
                .map(|list| list.iter().filter_map(Value::as_str).collect())
                .unwrap_or_default();
            let properties = properties
                .as_object()
                .ok_or(format!("{name}.properties is not an object"))?;
            let mut fields = Vec::new();
            for (wire_name, property) in properties {
                let mut kind = field_type(wire_name, property, naming)?;
                // A request's date-or-instant bound is the string the caller wrote (SPEC §10,
                // Date/Time Fields); only a response holds it as a `FlexibleTime`.
                if role == Role::Request && kind == FieldType::FlexibleTime {
                    kind = FieldType::String;
                }
                let is_required = required.contains(wire_name.as_str());
                if property.get("x-basecamp-clearable").is_some() {
                    kind = clearable(&name, wire_name, &kind, is_required)?;
                }
                let link = link_of(&name, wire_name, property, &kind)?;
                if let Some(link) = &link
                    && let Some(other) = fields
                        .iter()
                        .find(|field: &&Field| field.link.as_ref() == Some(link))
                {
                    return Err(format!(
                        "{name}: {} and {wire_name} are both {link} links, and one {}() accessor cannot answer both",
                        other.wire_name,
                        link_accessor(link)
                    ));
                }
                fields.push(Field {
                    link,
                    wire_name: wire_name.clone(),
                    description: description_of(property),
                    recursive: kind.mentions(&name),
                    nullable: is_nullable(property),
                    deprecated: deprecation_of(property),
                    kind,
                    required: is_required,
                });
            }
            Shape::Struct(fields)
        } else if let Some(values) = schema["enum"].as_array() {
            // Every enum is open (SPEC §10, Open Enums: the mapper stamps
            // `x-basecamp-open-enum` on all of them and none can be closed), so there is one
            // Rust shape, with `Unknown(String)`, and the marker selects nothing.
            let values: Vec<String> = values
                .iter()
                .map(|value| {
                    value
                        .as_str()
                        .map(str::to_string)
                        .ok_or(format!("{name}: enum values must be strings"))
                })
                .collect::<Result<_, _>>()?;
            check_variants(&name, &values)?;
            Shape::Enum(values)
        } else if schema["contentEncoding"].as_str() == Some("binary") {
            Shape::Bytes
        } else {
            Shape::Alias(field_type(schema_name, schema, naming)?)
        };
        schemas.push(Schema {
            name,
            description: description_of(schema),
            deprecated: deprecation_of(schema),
            role,
            shape,
        });
    }
    Ok(schemas)
}

/// Refuses an enum whose values do not each become a distinct Rust variant: two values that
/// case-fold to one name (`Kanban::Card` and `kanban_card`), a value that becomes the
/// `Unknown` catch-all, or one with no identifier characters at all. Each would otherwise
/// fail to compile far from its cause, or, for `Unknown`, shadow the open case.
fn check_variants(name: &str, values: &[String]) -> Result<(), String> {
    let mut seen: BTreeMap<String, &str> = BTreeMap::new();
    for value in values {
        let variant = crate::naming::variant_name(value);
        if variant.is_empty() || !variant.chars().all(|c| c.is_ascii_alphanumeric()) {
            return Err(format!(
                "{name}: enum value {value:?} has no Rust variant name"
            ));
        }
        if variant == "Unknown" || variant == "Self" {
            return Err(format!(
                "{name}: enum value {value:?} becomes {variant}, which is the open enum's catch-all or a keyword"
            ));
        }
        if let Some(other) = seen.insert(variant.clone(), value) {
            return Err(format!(
                "{name}: enum values {other:?} and {value:?} both become {variant}"
            ));
        }
    }
    Ok(())
}

/// The type of an `x-basecamp-clearable` member: one that can say leave, set or clear.
/// Only an optional date has one (`DateChange`); any other kind would fall through to a
/// type that cannot spell the clear, so it is refused.
fn clearable(
    schema: &str,
    wire_name: &str,
    kind: &FieldType,
    required: bool,
) -> Result<FieldType, String> {
    match kind {
        FieldType::Date if !required => Ok(FieldType::DateChange),
        FieldType::Date => Err(format!(
            "{schema}.{wire_name}: x-basecamp-clearable on a required member, which can never be left alone"
        )),
        _ => Err(format!(
            "{schema}.{wire_name}: x-basecamp-clearable has a Rust type only for a date"
        )),
    }
}

fn is_nullable(property: &Value) -> bool {
    property["nullable"].as_bool() == Some(true)
        || property["type"]
            .as_array()
            .is_some_and(|types| types.iter().any(|t| t.as_str() == Some("null")))
        || property["anyOf"]
            .as_array()
            .is_some_and(|members| members.iter().any(|m| m["type"].as_str() == Some("null")))
}

fn deprecation_of(value: &Value) -> Option<String> {
    if value["deprecated"].as_bool() == Some(true) {
        Some(
            value["x-deprecated-reason"]
                .as_str()
                .unwrap_or("deprecated")
                .to_string(),
        )
    } else {
        None
    }
}

/// The non-null member of an `OpenAPI` 3.1 `["T", "null"]` union, or the scalar `type`. A
/// union of two non-null types has no Rust shape and is refused rather than guessed at.
fn scalar_type<'a>(name: &str, property: &'a Value) -> Result<Option<&'a str>, String> {
    match &property["type"] {
        Value::String(t) => Ok(Some(t.as_str())),
        Value::Array(types) => {
            let members: Vec<&str> = types
                .iter()
                .filter_map(Value::as_str)
                .filter(|t| *t != "null")
                .collect();
            match members.as_slice() {
                [] => Ok(None),
                [only] => Ok(Some(only)),
                many => Err(format!(
                    "{name}: a union of {} has no Rust type",
                    many.join(" and ")
                )),
            }
        }
        _ => Ok(None),
    }
}

fn field_type(name: &str, property: &Value, naming: &Naming) -> Result<FieldType, String> {
    if let Some(reference) = property.get("$ref").and_then(Value::as_str) {
        return Ok(FieldType::Named(
            naming.type_for(&reference_name(reference)),
        ));
    }
    // `anyOf: [$ref, {type: null}]` — a present-but-nullable reference.
    if let Some(members) = property["anyOf"].as_array() {
        let others: Vec<&Value> = members
            .iter()
            .filter(|member| member["type"].as_str() != Some("null"))
            .collect();
        return match others.as_slice() {
            [only] => field_type(name, only, naming),
            _ => Err(format!(
                "{name}: anyOf with more than one non-null member is unsupported"
            )),
        };
    }
    for composition in ["oneOf", "allOf"] {
        if property.get(composition).is_some() {
            return Err(format!("{name}: {composition} has no Rust shape"));
        }
    }
    let go_type = property["x-go-type"].as_str();
    let format = property["format"].as_str();
    match scalar_type(name, property)? {
        Some("string") => Ok(string_type(property, format)),
        Some("boolean") => Ok(FieldType::Bool),
        Some("integer") => Ok(match (go_type, format) {
            (Some("types.FlexInt"), _) => FieldType::FlexInt,
            (Some("types.FlexibleInt64"), _) => FieldType::FlexibleInt64,
            (_, Some("int32")) => FieldType::Int32,
            _ => FieldType::Int64,
        }),
        Some("number") => Ok(FieldType::Float),
        Some("array") => {
            if is_nullable(&property["items"]) {
                return Err(format!("{name}: nullable array items have no Rust shape"));
            }
            Ok(FieldType::List(Box::new(field_type(
                name,
                &property["items"],
                naming,
            )?)))
        }
        Some("object") => {
            if let Some(values) = property.get("additionalProperties") {
                Ok(FieldType::Map(Box::new(field_type(name, values, naming)?)))
            } else {
                Ok(FieldType::Json)
            }
        }
        None if property.get("items").is_some() => Err(format!("{name}: array without a type")),
        None => Ok(FieldType::Json),
        Some(other) => Err(format!("{name}: unsupported schema type {other:?}")),
    }
}

fn string_type(property: &Value, format: Option<&str>) -> FieldType {
    if property.get("x-basecamp-auth-routable-url").is_some() {
        FieldType::AuthRoutableUrl
    } else if property["x-basecamp-sensitive"]["redact"].as_bool() == Some(true)
        || property["x-basecamp-sensitive"]["bearer"].as_bool() == Some(true)
    {
        // A bearer member (SPEC.md §9 "Bearer Members Render Redacted") is
        // redacted whether or not it also says redact.
        FieldType::SensitiveString
    } else {
        // The OpenAPI format says which strings are dates, and nothing else does (SPEC
        // §10, Date/Time Fields): never `x-go-type`, which is Go's spelling of the same
        // fact, and never a field-name suffix.
        match format {
            Some("date-time") => FieldType::DateTime,
            Some("date") => FieldType::Date,
            _ if property["x-basecamp-date-or-date-time"].as_bool() == Some(true) => {
                FieldType::FlexibleTime
            }
            _ => FieldType::String,
        }
    }
}

/// The non-operation members of a Path Item Object — a closed, spec-defined set.
/// Specification extensions are `x-` prefixed. EVERY other field is an operation.
///
/// Enumerating the operation verbs instead is the defect this replaces
/// (basecamp-sdk#925): Smithy's `@http` trait takes the method as a free-form
/// string it "will use literally and will perform no validation on", so a model
/// author writing `method: "HEAD"` produced a valid model, a valid
/// `openapi.json`, and no method on any client — the verb was not in the list,
/// so the operation was stepped over in silence.
const NON_OPERATION_FIELDS: [&str; 4] = ["summary", "description", "servers", "parameters"];

/// Every operation in one path item, as (verb, operation) pairs.
///
/// A Path Item Object is read by EXCLUSION (see `NON_OPERATION_FIELDS`), so a
/// verb this generator has never heard of is still found. `emittable_verbs`
/// bounds what it can RENDER and is checked after discovery: an operation on any
/// other verb is refused BY NAME rather than dropped, which is the failure
/// basecamp-sdk#925 closed.
fn operations_of<'a>(
    path: &str,
    item: &'a Value,
    emittable_verbs: &[String],
) -> Result<Vec<(&'a String, &'a Value)>, String> {
    // Named as a PATH ITEM, not merely "not an object": the message is what a
    // reader acts on, and the other five walkers say which kind of object was
    // expected. A refusal test that could only assert a non-zero exit would not
    // have seen the difference, which is why that test asserts the wording.
    let item = item.as_object().ok_or(format!(
        "openapi.json path {path} is not a path item object"
    ))?;
    let mut found = Vec::new();
    for (http_method, operation) in item {
        if NON_OPERATION_FIELDS.contains(&http_method.as_str()) || http_method.starts_with("x-") {
            continue;
        }
        // A `$ref` path item points at operations this walk cannot see without
        // resolving the reference. Skipping it is the same silent under-count
        // the exclusion walk exists to prevent, so refuse.
        if http_method == "$ref" {
            return Err(format!(
                "openapi.json path {path} is a $ref; resolving a path-item reference is not \
                 implemented, and skipping it would hide every operation behind it from the SDK"
            ));
        }
        // OpenAPI 3.2's `additionalOperations` is a MAP of method to Operation,
        // not an operation. Read as one it carries no operationId, so refuse by
        // name until the walk learns the map shape.
        if http_method == "additionalOperations" {
            return Err(format!(
                "openapi.json path {path} declares `additionalOperations`, which OpenAPI 3.2 \
                 defines as a map of method to Operation. This walk reads a path-item field as a \
                 single operation, so it would drop every operation inside it. Teach the walk the \
                 map shape, or take the field out of the spec"
            ));
        }
        if !emittable_verbs.iter().any(|verb| verb == http_method) {
            let id = operation["operationId"]
                .as_str()
                .unwrap_or("(no operationId)");
            return Err(format!(
                "openapi.json declares {} {path} ({id}), and this generator emits only {}. \
                 Generating the rest of the SDK without it would drop the operation from every \
                 client in silence, which is the failure basecamp-sdk#925 closed. Give the runtime \
                 a {http_method} helper and add \"{http_method}\" to spec/generated-verbs.json \
                 (read that file first — the other SDKs need the same helper), or take the \
                 operation out of the Smithy model",
                http_method.to_uppercase(),
                emittable_verbs
                    .iter()
                    .map(|verb| verb.to_uppercase())
                    .collect::<Vec<_>>()
                    .join("/"),
            ));
        }
        // An operation has to be IDENTIFIABLE. OpenAPI lets operationId be
        // omitted, and every walker here used to step over one that was — a
        // silent drop of a real operation, which is basecamp-sdk#925 wearing a
        // different field.
        if operation["operationId"].as_str().is_none_or(str::is_empty) {
            return Err(format!(
                "openapi.json declares {} {path} with no operationId. Everything downstream is \
                 keyed by it, and skipping the operation would drop it from the SDK in silence",
                http_method.to_uppercase()
            ));
        }
        found.push((http_method, operation));
    }
    Ok(found)
}

fn build_services(
    openapi: &Value,
    behavior: &Value,
    naming: &Naming,
    emittable_verbs: &[String],
) -> Result<Vec<Service>, String> {
    let paths = openapi["paths"]
        .as_object()
        .ok_or("openapi.json has no paths")?;
    let empty = serde_json::Map::new();
    let components = openapi["components"]["schemas"]
        .as_object()
        .unwrap_or(&empty);
    let behaviors = behavior["operations"]
        .as_object()
        .ok_or("behavior-model.json has no operations")?;
    let mut services: BTreeMap<String, Vec<Operation>> = BTreeMap::new();

    for (path, item) in paths {
        for (http_method, operation) in operations_of(path, item, emittable_verbs)? {
            let id = operation["operationId"]
                .as_str()
                .ok_or(format!("{http_method} {path} has no operationId"))?;
            let service = naming.service_for(id, operation["tags"][0].as_str())?;
            let internal = visibility(id, operation, &service)?;
            let semantics = behaviors
                .get(id)
                .ok_or(format!("{id} is missing from behavior-model.json"))?;
            let sdk_path = path
                .strip_prefix("/{accountId}")
                .ok_or(format!("{path} is not account-scoped"))?
                .to_string();
            let path_params = path_params(operation, &sdk_path)?;
            let operation = Operation {
                id: id.to_string(),
                service: service.clone(),
                method_name: naming.method_for(id)?,
                description: description_of(operation),
                http_method: http_method.to_uppercase(),
                path: sdk_path,
                resource_type: naming.resource_type_for(id),
                path_params,
                query_params: query_params(operation)?,
                body: body_of(operation, naming)?,
                response: response_of(operation, naming)?,
                idempotent: semantics["idempotent"].as_bool() == Some(true),
                readonly: semantics["readonly"].as_bool() == Some(true),
                pagination: pagination(operation, semantics)?,
                retry: retry(id, semantics)?,
                write: write_semantics(id, operation, components)?,
                deprecated: deprecation_of(operation),
                internal,
                link_action: link_action_of(id, operation)?,
            };
            check_link_action(&operation)?;
            services.entry(service).or_default().push(operation);
        }
    }

    let mut result = Vec::new();
    for (name, mut operations) in services {
        operations.sort_by(|a, b| a.method_name.cmp(&b.method_name).then(a.id.cmp(&b.id)));
        for pair in operations.windows(2) {
            if pair[0].method_name == pair[1].method_name {
                return Err(format!(
                    "{} and {} both become {}::{}; add an [operation_methods] override to names.toml",
                    pair[0].id, pair[1].id, name, pair[0].method_name
                ));
            }
        }
        check_page_siblings(&name, &operations)?;
        check_link_siblings(&name, &operations)?;
        result.push(Service {
            module: module_name(&name),
            struct_name: struct_name(&name),
            name,
            operations,
        });
    }
    Ok(result)
}

/// The path parameters in the order the template names them — the order of the generated
/// method's arguments — each bound to exactly one placeholder.
fn path_params(operation: &Value, path: &str) -> Result<Vec<PathParam>, String> {
    let id = operation["operationId"].as_str().unwrap_or("operation");
    let mut params = Vec::new();
    for parameter in parameters_in(operation, "path") {
        let wire_name = parameter["name"]
            .as_str()
            .ok_or("path parameter without a name")?
            .to_string();
        if wire_name == "accountId" {
            continue;
        }
        let position = path
            .find(&format!("{{{wire_name}}}"))
            .ok_or(format!("{id}: path parameter {wire_name} is not in {path}"))?;
        params.push((
            position,
            PathParam {
                wire_name,
                kind: param_kind(parameter)?,
            },
        ));
    }
    params.sort_by_key(|(position, _)| *position);
    let placeholders = path.matches('{').count();
    if placeholders != params.len() {
        return Err(format!(
            "{id}: {path} names {placeholders} placeholder(s) but {} path parameter(s) are declared",
            params.len()
        ));
    }
    Ok(params.into_iter().map(|(_, param)| param).collect())
}

fn query_params(operation: &Value) -> Result<Vec<QueryParam>, String> {
    let mut params = Vec::new();
    for parameter in parameters_in(operation, "query") {
        let deprecated = if parameter["deprecated"].as_bool() == Some(true)
            || parameter["schema"]["deprecated"].as_bool() == Some(true)
        {
            Some(
                parameter["x-deprecated-reason"]
                    .as_str()
                    .or(parameter["schema"]["x-deprecated-reason"].as_str())
                    .unwrap_or("deprecated")
                    .to_string(),
            )
        } else {
            None
        };
        params.push(QueryParam {
            wire_name: parameter["name"]
                .as_str()
                .ok_or("query parameter without a name")?
                .to_string(),
            kind: param_kind(parameter)?,
            required: parameter["required"].as_bool().unwrap_or(false),
            description: description_of(parameter),
            deprecated,
        });
    }
    Ok(params)
}

fn parameters_in<'a>(operation: &'a Value, location: &'a str) -> impl Iterator<Item = &'a Value> {
    operation["parameters"]
        .as_array()
        .into_iter()
        .flatten()
        .filter(move |parameter| parameter["in"].as_str() == Some(location))
}

fn param_kind(parameter: &Value) -> Result<ParamKind, String> {
    let schema = &parameter["schema"];
    match (schema["type"].as_str(), schema["format"].as_str()) {
        (Some("string"), _) => Ok(ParamKind::String),
        (Some("boolean"), _) => Ok(ParamKind::Bool),
        (Some("integer"), Some("int32")) => Ok(ParamKind::Int32),
        (Some("integer"), _) => Ok(ParamKind::Int64),
        (Some("array"), _) => match schema["items"]["type"].as_str() {
            Some("integer") => Ok(ParamKind::Int64List),
            Some("string") => Ok(ParamKind::StringList),
            other => Err(format!(
                "parameter {}: unsupported array item type {other:?}",
                parameter["name"]
            )),
        },
        other => Err(format!(
            "parameter {}: unsupported type {other:?}",
            parameter["name"]
        )),
    }
}

fn body_of(operation: &Value, naming: &Naming) -> Result<Body, String> {
    let Some(content) = operation["requestBody"]["content"].as_object() else {
        return Ok(Body::None);
    };
    if let Some(json) = content.get("application/json") {
        let reference = json["schema"]["$ref"].as_str().ok_or(format!(
            "{}: JSON body without a $ref",
            operation["operationId"]
        ))?;
        Ok(Body::Json(naming.type_for(&reference_name(reference))))
    } else if content.contains_key("application/octet-stream") {
        Ok(Body::Octet)
    } else if content.contains_key("multipart/form-data") {
        let field = operation["x-basecamp-multipart"]["field"]
            .as_str()
            .ok_or(format!(
                "{}: multipart body without x-basecamp-multipart.field",
                operation["operationId"]
            ))?;
        Ok(Body::Multipart {
            field: field.to_string(),
        })
    } else {
        Err(format!(
            "{}: unsupported request content {:?}",
            operation["operationId"],
            content.keys().collect::<Vec<_>>()
        ))
    }
}

fn response_of(operation: &Value, naming: &Naming) -> Result<Response, String> {
    let responses = operation["responses"]
        .as_object()
        .ok_or("operation has no responses")?;
    let successes: Vec<&Value> = responses
        .iter()
        .filter(|(status, _)| status.starts_with('2'))
        .map(|(_, response)| response)
        .collect();
    let Some(first_success) = successes.first() else {
        return Err(format!("{} has no 2xx response", operation["operationId"]));
    };
    if successes
        .iter()
        .any(|response| response["content"] != first_success["content"])
    {
        return Err(format!(
            "{}: its 2xx responses disagree on the body",
            operation["operationId"].as_str().unwrap_or("operation")
        ));
    }
    for (status, response) in responses {
        if status.starts_with('2') {
            return match response["content"].as_object() {
                None => Ok(Response::Empty),
                Some(content) => match content.get("application/json") {
                    Some(json) => {
                        let reference = json["schema"]["$ref"].as_str().ok_or(format!(
                            "{}: JSON response without a $ref",
                            operation["operationId"]
                        ))?;
                        Ok(Response::Json(naming.type_for(&reference_name(reference))))
                    }
                    None => Err(format!(
                        "{}: unsupported response representation {:?}",
                        operation["operationId"],
                        content.keys().collect::<Vec<_>>()
                    )),
                },
            };
        }
    }
    Err(format!("{} has no 2xx response", operation["operationId"]))
}

fn pagination(operation: &Value, semantics: &Value) -> Result<PaginationMode, String> {
    let extension = &operation["x-basecamp-pagination"];
    if extension.is_null() {
        return Ok(PaginationMode::None);
    }
    // Style first, so an unsupported one is named as what it is. Checking the
    // behavior model first would answer "missing from behavior-model.json" for
    // a style that was never going to be accepted either way.
    let style = extension["style"].as_str();
    if !matches!(style, Some("link" | "cursor")) {
        return Err(format!("unsupported pagination style {style:?}"));
    }
    if semantics["pagination"].is_null() {
        return Err(format!(
            "{} paginates in openapi.json but not in behavior-model.json",
            operation["operationId"]
        ));
    }
    // Auto-pagination is the "link" style alone. The generated method follows
    // Link: rel="next" and flattens the whole walk into one array, which is right
    // when the only thing a page carries is more items.
    //
    // The "cursor" style (the event feed's PollEvents/PollInbox) is declared so
    // the catalogue and behavior model describe the operation honestly, and
    // deliberately generates no auto-pagination: each call returns ONE page
    // carrying its own opaque `position`, which is the durable checkpoint a
    // consumer persists after accepting that page. Flattening the walk would
    // swallow every intermediate position and leave a crashed consumer with
    // nothing to resume from.
    let key = extension["key"].as_str().map(str::to_string);
    if style == Some("cursor") {
        return Ok(PaginationMode::Cursor { key });
    }
    Ok(PaginationMode::Link(Pagination {
        key,
        total_count_header: extension["totalCountHeader"].as_str().map(str::to_string),
    }))
}

fn retry(id: &str, semantics: &Value) -> Result<Retry, String> {
    let retry = &semantics["retry"];
    if retry.is_null() {
        return Err(format!("{id} has no retry block in behavior-model.json"));
    }
    let max = retry["max"]
        .as_u64()
        .and_then(|max| u32::try_from(max).ok())
        .ok_or(format!("{id}: retry.max is not a number"))?;
    let base_delay_ms = retry["base_delay_ms"]
        .as_u64()
        .ok_or(format!("{id}: retry.base_delay_ms is not a number"))?;
    let backoff = retry["backoff"]
        .as_str()
        .ok_or(format!("{id}: retry.backoff is not a string"))?
        .to_string();
    let retry_on = retry["retry_on"]
        .as_array()
        .ok_or(format!("{id}: retry.retry_on is not a list"))?
        .iter()
        .map(|code| {
            code.as_u64()
                .and_then(|code| u16::try_from(code).ok())
                .ok_or(format!("{id}: retry_on holds a non-status"))
        })
        .collect::<Result<_, _>>()?;
    Ok(Retry {
        max,
        base_delay_ms,
        backoff,
        retry_on,
    })
}

fn write_semantics(
    id: &str,
    operation: &Value,
    components: &serde_json::Map<String, Value>,
) -> Result<Option<WriteSemantics>, String> {
    let Some(extension) = operation.get("x-basecamp-write-semantics") else {
        return Ok(None);
    };
    let preserved_on_omission = string_list(&extension["preservedOnOmission"]);
    let clears = &extension["explicitClears"];
    let defaults = &extension["explicitClearDefaults"];
    if !(clears.is_null() || clears.is_array()) {
        return Err(format!("{id}: explicitClears is not a list"));
    }
    if !(defaults.is_null() || defaults.is_object()) {
        return Err(format!("{id}: explicitClearDefaults is not a map"));
    }
    let mut explicit_clears = Vec::new();
    let mut explicit_clear_defaults = Vec::new();
    if clears.as_array().is_some_and(|list| !list.is_empty())
        || defaults.as_object().is_some_and(|map| !map.is_empty())
    {
        let reference = operation["requestBody"]["content"]["application/json"]["schema"]["$ref"]
            .as_str()
            .ok_or(format!(
                "{id}: explicitClears needs a JSON request body named by $ref"
            ))?;
        let schema = components
            .get(&reference_name(reference))
            .ok_or(format!("{id}: request body {reference} is not a component"))?;
        let properties = schema["properties"].as_object();
        let required = string_list(&schema["required"]);
        let member = |field: &str| {
            properties
                .and_then(|properties| properties.get(field))
                .ok_or(format!(
                    "{id}: explicit clear field {field:?} is not a member of the request body"
                ))
        };
        for field in clears.as_array().into_iter().flatten() {
            let field = field
                .as_str()
                .ok_or(format!("{id}: explicitClears holds a non-string {field}"))?;
            let property = member(field)?;
            if required.iter().any(|name| name == field) {
                return Err(format!(
                    "{id}: explicit clear field {field:?} is required, and a required member is never filled"
                ));
            }
            if preserved_on_omission.iter().any(|name| name == field) {
                return Err(format!(
                    "{id}: explicit clear field {field:?} is preserved on omission, and a carve-out is never filled"
                ));
            }
            let kind = match property["type"].as_str() {
                Some("string") => ClearKind::EmptyString,
                Some("array") => ClearKind::EmptyArray,
                Some("boolean") => ClearKind::False,
                other => {
                    return Err(format!(
                        "{id}: explicit clear field {field:?} has type {other:?}, which has no clear to spell (string, array or boolean)"
                    ));
                }
            };
            if explicit_clears.iter().any(|(name, _)| name == field) {
                return Err(format!(
                    "{id}: explicit clear field {field:?} is listed twice"
                ));
            }
            explicit_clears.push((field.to_string(), kind));
        }
        for (field, source) in defaults.as_object().into_iter().flatten() {
            let source = source.as_str().ok_or(format!(
                "{id}: explicitClearDefaults maps {field:?} to a non-string {source}"
            ))?;
            if !explicit_clears.iter().any(|(name, _)| name == field) {
                return Err(format!(
                    "{id}: explicitClearDefaults names {field:?}, which is not in explicitClears"
                ));
            }
            if source == field {
                return Err(format!(
                    "{id}: explicitClearDefaults maps {field:?} to itself"
                ));
            }
            let source_type = member(source)?["type"].as_str();
            if source_type != member(field)?["type"].as_str() {
                return Err(format!(
                    "{id}: explicitClearDefaults maps {field:?} to {source:?}, a member of another type"
                ));
            }
            explicit_clear_defaults.push((field.clone(), source.to_string()));
        }
    }
    Ok(Some(WriteSemantics {
        clears_omitted: extension["clearsOmitted"].as_bool().unwrap_or(false),
        preserved_on_omission,
        explicit_clears,
        explicit_clear_defaults,
    }))
}

fn string_list(value: &Value) -> Vec<String> {
    value
        .as_array()
        .map(|list| {
            list.iter()
                .filter_map(Value::as_str)
                .map(str::to_string)
                .collect()
        })
        .unwrap_or_default()
}

/// A link kind is a `LinkKind` name: `PascalCase` ASCII, which becomes a type
/// (`BookmarkLink`) and an accessor (`bookmark_link`).
fn check_link_kind(kind: &str, owner: &str) -> Result<(), String> {
    let mut chars = kind.chars();
    if chars.next().is_some_and(|c| c.is_ascii_uppercase())
        && chars.all(|c| c.is_ascii_alphanumeric())
    {
        Ok(())
    } else {
        Err(format!(
            "{owner}: link kind {kind:?} is not a PascalCase LinkKind name"
        ))
    }
}

/// A member's `x-basecamp-link` kind. Only a plain string member can be a link: the accessor
/// hands its text to the link value as received.
fn link_of(
    schema: &str,
    wire_name: &str,
    property: &Value,
    kind: &FieldType,
) -> Result<Option<String>, String> {
    let Some(extension) = property.get("x-basecamp-link") else {
        return Ok(None);
    };
    let owner = format!("{schema}.{wire_name}");
    let link = extension["kind"]
        .as_str()
        .ok_or(format!("{owner}: x-basecamp-link has no string kind"))?;
    check_link_kind(link, &owner)?;
    if *kind != FieldType::String {
        return Err(format!(
            "{owner}: x-basecamp-link on a member that is not a plain string"
        ));
    }
    Ok(Some(link.to_string()))
}

fn link_action_of(id: &str, operation: &Value) -> Result<Option<LinkAction>, String> {
    let Some(extension) = operation.get("x-basecamp-link-action") else {
        return Ok(None);
    };
    let kind = extension["kind"]
        .as_str()
        .ok_or(format!("{id}: x-basecamp-link-action has no string kind"))?;
    check_link_kind(kind, id)?;
    let path_suffix = extension["pathSuffix"]
        .as_str()
        .filter(|suffix| !suffix.is_empty() && suffix.split('/').all(|segment| !segment.is_empty()))
        .ok_or(format!(
            "{id}: x-basecamp-link-action has no pathSuffix of non-empty segments"
        ))?;
    Ok(Some(LinkAction {
        kind: kind.to_string(),
        path_suffix: path_suffix.to_string(),
    }))
}

/// A link sibling sends the link verbatim, query included, so an operation that would add a
/// query parameter or walk pages has no sibling to give (SPEC §24's `check-links` holds the
/// same line on the spec side).
fn check_link_action(operation: &Operation) -> Result<(), String> {
    if operation.link_action.is_none() {
        return Ok(());
    }
    if !operation.query_params.is_empty() {
        return Err(format!(
            "{} is a link action but takes query parameters; the link owns its query",
            operation.id
        ));
    }
    if !matches!(operation.pagination, PaginationMode::None) {
        return Err(format!(
            "{} is a link action but paginates; a link sibling sends exactly one request",
            operation.id
        ));
    }
    Ok(())
}

/// SPEC §24: every link-action operation gets a sibling named after its method with
/// `_by_link` appended. A sibling that would take a name another method of the same service
/// already has, or another sibling's, is refused, never emitted beside it.
fn check_link_siblings(service: &str, operations: &[Operation]) -> Result<(), String> {
    for operation in operations
        .iter()
        .filter(|operation| operation.link_action.is_some())
    {
        let sibling = link_sibling_name(&operation.method_name);
        if let Some(other) = operations.iter().find(|other| {
            other.method_name.trim_start_matches("r#") == sibling
                || (other.id != operation.id
                    && other.link_action.is_some()
                    && link_sibling_name(&other.method_name) == sibling)
        }) {
            return Err(format!(
                "{}'s link sibling {service}::{sibling} collides with {}; add an [operation_methods] override to names.toml",
                operation.id, other.id
            ));
        }
        if matches!(sibling.as_str(), "new" | "client") {
            return Err(format!(
                "{}'s link sibling {service}::{sibling} collides with the service's own {sibling}()",
                operation.id
            ));
        }
    }
    Ok(())
}

/// The kinds, each with its one path suffix. Every operation of a kind must declare the same
/// suffix, and every kind a member carries needs an operation: the suffix comes from there.
fn link_kinds(
    schemas: &[Schema],
    services: &[Service],
) -> Result<BTreeMap<String, String>, String> {
    let mut kinds: BTreeMap<String, (String, String)> = BTreeMap::new();
    for operation in services.iter().flat_map(|service| &service.operations) {
        let Some(action) = &operation.link_action else {
            continue;
        };
        match kinds.get(&action.kind) {
            Some((suffix, other)) if *suffix != action.path_suffix => {
                return Err(format!(
                    "{} declares pathSuffix {:?} for {} links, but {other} declares {suffix:?}",
                    operation.id, action.path_suffix, action.kind
                ));
            }
            Some(_) => {}
            None => {
                kinds.insert(
                    action.kind.clone(),
                    (action.path_suffix.clone(), operation.id.clone()),
                );
            }
        }
    }
    for schema in schemas {
        let Shape::Struct(fields) = &schema.shape else {
            continue;
        };
        for field in fields {
            if let Some(kind) = &field.link
                && !kinds.contains_key(kind)
            {
                return Err(format!(
                    "{}.{} is a {kind} link, but no operation has x-basecamp-link-action for {kind}",
                    schema.name, field.wire_name
                ));
            }
        }
    }
    Ok(kinds
        .into_iter()
        .map(|(kind, (suffix, _))| (kind, suffix))
        .collect())
}

fn description_of(value: &Value) -> Option<String> {
    value["description"]
        .as_str()
        .or_else(|| value["summary"].as_str())
        .map(str::to_string)
}

fn reference_name(reference: &str) -> String {
    reference
        .trim_start_matches("#/components/schemas/")
        .to_string()
}

impl FieldType {
    fn mentions(&self, schema: &str) -> bool {
        match self {
            FieldType::Named(name) => name == schema,
            FieldType::List(inner) | FieldType::Map(inner) => inner.mentions(schema),
            _ => false,
        }
    }
}
