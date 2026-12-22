import Foundation

// MARK: - Type Aliases

/// Maps OpenAPI schema names to Swift type names.
/// Format: SchemaName → (typeName, kind).
let typeAliases: [String: (name: String, kind: String)] = [
    "Todo": ("Todo", "entity"),
    "Person": ("Person", "entity"),
    "Project": ("Project", "entity"),
    "Message": ("Message", "entity"),
    "Comment": ("Comment", "entity"),
    "Card": ("Card", "entity"),
    "CardTable": ("CardTable", "entity"),
    "CardColumn": ("CardColumn", "entity"),
    // Formerly CardStep; openapi.json keeps CardStep as a deprecated $ref,
    // emitted as a deprecated typealias (see emitDeprecatedAliasModel).
    "Subtask": ("Subtask", "entity"),
    "Campfire": ("Campfire", "entity"),
    "CampfireLine": ("CampfireLine", "entity"),
    "Chatbot": ("Chatbot", "entity"),
    "Webhook": ("Webhook", "entity"),
    "Vault": ("Vault", "entity"),
    "Document": ("Document", "entity"),
    "Upload": ("Upload", "entity"),
    "Schedule": ("Schedule", "entity"),
    "ScheduleEntry": ("ScheduleEntry", "entity"),
    "Recording": ("Recording", "entity"),
    "Template": ("Template", "entity"),
    "TemplateLibrary": ("TemplateLibrary", "entity"),
    "TemplateLibraryCopy": ("TemplateLibraryCopy", "entity"),
    "TemplateLibraryConfirmationPerson": ("TemplateLibraryConfirmationPerson", "entity"),
    "Todolist": ("Todolist", "entity"),
    "Todoset": ("Todoset", "entity"),
    "Questionnaire": ("Questionnaire", "entity"),
    "Question": ("Question", "entity"),
    "QuestionAnswer": ("Answer", "entity"),
    "Subscription": ("Subscription", "entity"),
    "Forward": ("Forward", "entity"),
    "ForwardReply": ("ForwardReply", "entity"),
    "Inbox": ("Inbox", "entity"),
    "MessageBoard": ("MessageBoard", "entity"),
    "MessageType": ("MessageType", "entity"),
    "Event": ("Event", "entity"),
    "Tool": ("Tool", "entity"),
    "Door": ("Door", "entity"),
    "LineupMarker": ("LineupMarker", "entity"),
    "ClientApproval": ("ClientApproval", "entity"),
    "ClientCorrespondence": ("ClientCorrespondence", "entity"),
    "ClientReply": ("ClientReply", "entity"),
    "Boost": ("Boost", "entity"),
    "TimelineEvent": ("TimelineEvent", "entity"),
    "TimesheetEntry": ("TimesheetEntry", "entity"),
]

// MARK: - Property Hints

/// Human-friendly descriptions for common body/query property names.
let propertyHints: [String: String] = [
    "content": "Text content",
    "description": "Rich text description (HTML)",
    "name": "Display name",
    "title": "Title",
    "subject": "Subject line",
    "summary": "Summary text",
    "notify": "Whether to send notifications to relevant people",
    "position": "Position for ordering (1-based)",
    "status": "Status filter",
    "assignee_ids": "Person IDs to assign to",
    "completion_subscriber_ids": "Person IDs to notify on completion",
    "subscriber_ids": "Person IDs to subscribe",
    "due_on": "Due date",
    "starts_on": "Start date",
    "start_date": "Start date",
    "end_date": "End date",
    "color": "Color value",
    "icon": "Icon identifier",
    "enabled": "Whether this is enabled",
    "parent_id": "Parent resource ID to move under",
    "admissions": "Access policy for the project",
    "schedule_attributes": "Schedule date range settings",
]

// MARK: - Schema → Swift Type

/// Maps an OpenAPI schema to a Swift type string.
/// True when an OpenAPI schema permits an explicit JSON null
/// (OpenAPI 3.1 `type: [..., "null"]`). Nullable controls the Swift value type
/// (optional `T?`); it is orthogonal to `required`, which controls presence.
/// A required-and-nullable member is `let T?` with custom Codable (see
/// emitRequiredNullableCoding) so a missing key is rejected while an explicit
/// null round-trips.
func schemaIsNullable(_ schema: [String: Any]) -> Bool {
    if let types = schema["type"] as? [Any] {
        return types.contains { ($0 as? String) == "null" }
    }
    // Required-and-nullable object member: anyOf: [$ref, {type: "null"}] — the
    // OpenAPI 3.1 spelling of a present-but-nullable reference.
    if let anyOf = schema["anyOf"] as? [[String: Any]], anyOf.count == 2 {
        let hasNull = anyOf.contains { ($0["type"] as? String) == "null" }
        let hasRef = anyOf.contains { $0["$ref"] != nil }
        return hasNull && hasRef
    }
    return false
}

/// `typedDates` decides what a `format: date-time` / `format: date` string
/// becomes. On a schema a response can reach it is `true`: an instant is a
/// Foundation `Date` and a calendar date a `CalendarDate` (SPEC §10, Date/Time
/// Fields). `CalendarDate` decodes itself from the wire string; a `Date` member
/// is decoded and encoded by its model's own `init(from:)`/`encode(to:)`
/// (`emitExplicitCoding`), never by a coder's date strategy. On a schema only a request
/// body reaches it is `false` and the member stays `String`: the caller writes
/// the date as the wire spells it, and the `""` some write paths send to clear a
/// date (`CardsService.update(dueOn: .clear)`, `TodoFields`) stays spellable,
/// which a `CalendarDate?` member could not express. The date-or-instant form
/// (`x-basecamp-date-or-date-time`, no `format`) is a `FlexibleTime` on a
/// response, which keeps the wire string it decoded and encodes it back
/// unchanged, and a `String` on a request, the caller's own spelling (§5,
/// Schedule Entries).
func schemaToSwiftType(_ schema: [String: Any], typedDates: Bool = true) -> String {
    if let ref = schema["$ref"] as? String {
        return swiftTypeName(resolveRef(ref))
    }
    // Nullable reference union (anyOf: [$ref, {type: "null"}]): map to the
    // referenced model; nullability is layered on by the emitter via
    // schemaIsNullable.
    if let anyOf = schema["anyOf"] as? [[String: Any]], anyOf.count == 2,
       anyOf.contains(where: { ($0["type"] as? String) == "null" }),
       let refMember = anyOf.first(where: { $0["$ref"] != nil }),
       let ref = refMember["$ref"] as? String {
        return swiftTypeName(resolveRef(ref))
    }
    // OpenAPI 3.1 nullable union (type: [..., "null"]): map the non-null member
    // so `integer | null` -> Int, `string | null` -> String, etc. The optional
    // `?` is added by the model emitter based on nullability, not here.
    if let types = schema["type"] as? [Any] {
        let nonNull = types.compactMap { $0 as? String }.first { $0 != "null" }
        var base = schema
        base["type"] = nonNull ?? "string"
        return schemaToSwiftType(base, typedDates: typedDates)
    }
    // A Smithy document projects as an empty schema (no type, no $ref): carry
    // it verbatim as JSONValue rather than pretending it is a String, which
    // cannot decode an object or array. Numbers ride as Double.
    if schema["type"] == nil, schema["properties"] == nil, schema["enum"] == nil {
        return "JSONValue"
    }
    let type = schema["type"] as? String ?? "String"
    switch type {
    case "integer":
        // Flexible integer fields (string-or-number on the wire)
        if let goType = schema["x-go-type"] as? String, goType.contains("FlexibleInt64") {
            return "FlexibleInt"
        }
        let format = schema["format"] as? String ?? ""
        return format == "int32" ? "Int32" : "Int"
    case "boolean":
        return "Bool"
    case "number":
        return "Double"
    case "array":
        if let items = schema["items"] as? [String: Any] {
            let itemType = schemaToSwiftType(items, typedDates: typedDates) + (schemaIsNullable(items) ? "?" : "")
            return "[\(itemType)]"
        }
        return "[Any]"
    case "string":
        return stringSwiftType(schema, typedDates: typedDates)
    case "object":
        if let additionalProperties = schema["additionalProperties"] as? [String: Any] {
            let valueType = schemaToSwiftType(additionalProperties, typedDates: typedDates) + (schemaIsNullable(additionalProperties) ? "?" : "")
            return "[String: \(valueType)]"
        }
        return "[String: Any]"
    default:
        return "String"
    }
}

/// The SDK type of a clearable id (IdChange.swift): set to an id, or cleared.
let idChangeTypeName = "IdChange"

/// The Swift type of a request body's member. A clearable integer
/// (`x-basecamp-clearable`, SPEC §18) is an `IdChange`, since an `Int?` can
/// leave or set the id but can't spell the `""` that clears it. A clearable
/// string (a date) already can, and keeps its type.
func requestMemberSwiftType(_ schema: [String: Any], at member: String, required: Bool) -> String {
    if let refusal = clearableRefusal(schema, at: member, required: required) { fatalError(refusal) }
    if schema["x-basecamp-clearable"] != nil, schema["type"] as? String == "integer" { return idChangeTypeName }
    return schemaToSwiftType(schema, typedDates: false)
}

/// Why a member marked `x-basecamp-clearable` can't be given a type that says
/// leave, set and clear, or nil when it can (or isn't marked).
func clearableRefusal(_ schema: [String: Any], at member: String, required: Bool) -> String? {
    guard schema["x-basecamp-clearable"] != nil else { return nil }
    if required {
        return "\(member): x-basecamp-clearable on a required member, which can never be left alone"
    }
    guard ["string", "integer"].contains(schema["type"] as? String) else {
        return "\(member): x-basecamp-clearable is supported on a string or an integer only"
    }
    return nil
}

/// The Swift type of a `type: string` schema: read from `format`, never from a
/// member name's suffix (SPEC §10). A date-or-instant member carries no
/// `format`; its `x-basecamp-date-or-date-time` makes it a `FlexibleTime`.
func stringSwiftType(_ schema: [String: Any], typedDates: Bool) -> String {
    guard typedDates else { return "String" }
    if schema["x-basecamp-date-or-date-time"] as? Bool == true { return "FlexibleTime" }
    switch schema["format"] as? String {
    case "date-time": return "Date"
    case "date": return "CalendarDate"
    default: return "String"
    }
}

/// Maps an OpenAPI schema to the Swift type for a Codable struct property.
/// Uses optional wrapper types for nested refs.
func schemaToSwiftPropertyType(_ schema: [String: Any]) -> String {
    schemaToSwiftType(schema)
}

/// Gets the entity type name for a response schema ref.
func getEntityTypeName(_ schemaRef: String, schemas: [String: Any], paginationKey: String? = nil) -> String? {
    // Direct entity reference
    if typeAliases[schemaRef] != nil {
        return typeAliases[schemaRef]!.name
    }

    // ResponseContent types — resolve to underlying entity
    if let entitySchema = findUnderlyingEntitySchema(schemaRef, schemas: schemas, paginationKey: paginationKey) {
        return typeAliases[entitySchema]?.name
    }

    return nil
}

/// Resolves ResponseContent wrapper schemas to their underlying entity schema name.
func findUnderlyingEntitySchema(_ responseSchemaRef: String, schemas: [String: Any], paginationKey: String? = nil) -> String? {
    guard let schema = schemas[responseSchemaRef] as? [String: Any] else { return nil }

    // Direct $ref to known entity
    if let ref = schema["$ref"] as? String {
        let refName = resolveRef(ref)
        if typeAliases[refName] != nil { return refName }
    }

    // Array with items.$ref to known entity
    if (schema["type"] as? String) == "array",
       let items = schema["items"] as? [String: Any],
       let ref = items["$ref"] as? String {
        let refName = resolveRef(ref)
        if typeAliases[refName] != nil { return refName }
    }

    // Wrapped-pagination object: properties[key].items.$ref to known entity
    if let key = paginationKey,
       (schema["type"] as? String) == "object",
       let properties = schema["properties"] as? [String: Any],
       let keyProp = properties[key] as? [String: Any],
       (keyProp["type"] as? String) == "array",
       let items = keyProp["items"] as? [String: Any],
       let ref = items["$ref"] as? String {
        let refName = resolveRef(ref)
        if typeAliases[refName] != nil { return refName }
    }

    return nil
}
