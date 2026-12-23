import Foundation

// MARK: - Model Emitter

/// Collects all schemas that need to be emitted as Swift structs.
func collectModelSchemas(operations: [ParsedOperation], schemas: [String: Any]) -> (entities: [String], requests: [String]) {
    var entityNames = Set<String>()
    var requestNames = Set<String>()

    for op in operations {
        // Collect response entity schemas
        if let responseRef = op.responseSchemaRef {
            collectEntitySchemas(from: responseRef, schemas: schemas, into: &entityNames)
        }

        // Collect request body schemas
        if let bodyRef = op.bodySchemaRef {
            requestNames.insert(bodyRef)
            // Also walk request schema properties for nested $ref types
            collectEntitySchemas(fromProperties: bodyRef, schemas: schemas, into: &entityNames)
        }
    }

    return (
        entities: entityNames.sorted(),
        requests: requestNames.sorted()
    )
}

/// Recursively collects entity schemas that need to be generated.
private func collectEntitySchemas(from schemaRef: String, schemas: [String: Any], into collected: inout Set<String>) {
    guard let schema = schemas[schemaRef] as? [String: Any] else { return }

    // If it's a $ref wrapper, follow it
    if let ref = schema["$ref"] as? String {
        let refName = resolveRef(ref)
        collectEntitySchemas(from: refName, schemas: schemas, into: &collected)
        return
    }

    // If it's an array, follow items
    if (schema["type"] as? String) == "array",
       let items = schema["items"] as? [String: Any],
       let ref = items["$ref"] as? String {
        let refName = resolveRef(ref)
        collectEntitySchemas(from: refName, schemas: schemas, into: &collected)
        return
    }

    // Handle additionalProperties-only schemas (maps like WebhookHeadersMap)
    if schema["additionalProperties"] != nil && schema["properties"] == nil {
        collected.insert(schemaRef)
        return
    }

    // String enum schema — collect it for enum generation
    if (schema["type"] as? String) == "string", schema["enum"] != nil {
        collected.insert(schemaRef)
        return
    }

    // It's an object schema — add it and walk its properties
    guard (schema["type"] as? String) == "object" || schema["properties"] != nil else { return }

    // Skip error response schemas
    if schemaRef.hasSuffix("ErrorResponseContent") { return }

    collected.insert(schemaRef)

    // Walk properties for nested $ref types
    if let properties = schema["properties"] as? [String: Any] {
        for (_, propValue) in properties {
            guard let propSchema = propValue as? [String: Any] else { continue }
            if let ref = propSchema["$ref"] as? String {
                let refName = resolveRef(ref)
                if !collected.contains(refName) {
                    collectEntitySchemas(from: refName, schemas: schemas, into: &collected)
                }
            } else if (propSchema["type"] as? String) == "array",
                      let items = propSchema["items"] as? [String: Any],
                      let ref = items["$ref"] as? String {
                let refName = resolveRef(ref)
                if !collected.contains(refName) {
                    collectEntitySchemas(from: refName, schemas: schemas, into: &collected)
                }
            } else if let anyOf = propSchema["anyOf"] as? [[String: Any]] {
                // Required-and-nullable references (anyOf: [$ref, {type: "null"}])
                // hide their $ref inside the union — traverse it too.
                for member in anyOf {
                    if let ref = member["$ref"] as? String {
                        let refName = resolveRef(ref)
                        if !collected.contains(refName) {
                            collectEntitySchemas(from: refName, schemas: schemas, into: &collected)
                        }
                    }
                }
            }
        }
    }
}

/// Walks a schema's properties for nested $ref types without adding the schema itself.
/// Used for request schemas whose nested types need to be generated as entity models.
private func collectEntitySchemas(fromProperties schemaRef: String, schemas: [String: Any], into collected: inout Set<String>) {
    guard let schema = schemas[schemaRef] as? [String: Any],
          let properties = schema["properties"] as? [String: Any] else { return }

    for (_, propValue) in properties {
        guard let propSchema = propValue as? [String: Any] else { continue }
        if let ref = propSchema["$ref"] as? String {
            let refName = resolveRef(ref)
            if !collected.contains(refName) {
                collectEntitySchemas(from: refName, schemas: schemas, into: &collected)
            }
        } else if (propSchema["type"] as? String) == "array",
                  let items = propSchema["items"] as? [String: Any],
                  let ref = items["$ref"] as? String {
            let refName = resolveRef(ref)
            if !collected.contains(refName) {
                collectEntitySchemas(from: refName, schemas: schemas, into: &collected)
            }
        }
    }
}

private let deprecatedAliasKeys: Set<String> = ["$ref", "deprecated", "description", "x-deprecated-reason"]

/// The components whose `deprecated` is the JSON boolean `true`.
///
/// Read with `JSONDecoder` rather than from the `JSONSerialization` tree the
/// rest of the generator walks: there a JSON `1` is an `NSNumber` that
/// `as? Bool` bridges to `true`, so `deprecated: 1` would pass. `JSONDecoder`
/// decodes a `Bool` only from a JSON boolean, on Darwin and Linux alike, which
/// is the strict test the other six generators apply.
func strictlyDeprecatedComponents(openapiData: Data) -> Set<String> {
    struct Flag: Decodable {
        let isTrue: Bool
        enum Key: String, CodingKey { case deprecated }
        init(from decoder: Decoder) throws {
            let container = try? decoder.container(keyedBy: Key.self)
            isTrue = (try? container?.decode(Bool.self, forKey: .deprecated)) == true
        }
    }
    struct Components: Decodable { let schemas: [String: Flag]? }
    struct Document: Decodable { let components: Components? }
    guard let document = try? JSONDecoder().decode(Document.self, from: openapiData) else { return [] }
    return Set((document.components?.schemas ?? [:]).filter { $0.value.isTrue }.keys)
}

/// Whether a component is nothing but a deprecated `$ref`: a rename kept for
/// compatibility, e.g. `CardStep` -> `Subtask`. `deprecated` is the set from
/// `strictlyDeprecatedComponents`.
func isDeprecatedAlias(_ name: String, schemas: [String: Any], deprecated: Set<String>) -> Bool {
    guard deprecated.contains(name),
          let schema = schemas[name] as? [String: Any],
          schema["$ref"] is String else { return false }
    return Set(schema.keys).isSubset(of: deprecatedAliasKeys)
}

/// Whether a component is an object model: `type: object` with properties.
func isObjectModel(_ name: String, schemas: [String: Any]) -> Bool {
    guard let schema = schemas[name] as? [String: Any],
          schema["type"] as? String == "object",
          let properties = schema["properties"] as? [String: Any] else { return false }
    return !properties.isEmpty
}

/// The deprecated former names of emitted models, each paired with the
/// component it points at. Sorted by alias.
func deprecatedAliasSchemas(schemas: [String: Any], deprecated: Set<String>) -> [(alias: String, target: String)] {
    return schemas.keys.compactMap { name -> (alias: String, target: String)? in
        guard isDeprecatedAlias(name, schemas: schemas, deprecated: deprecated),
              let schema = schemas[name] as? [String: Any],
              let ref = schema["$ref"] as? String else { return nil }
        return (name, resolveRef(ref))
    }.sorted { $0.alias < $1.alias }
}

/// Emits a deprecated former name as a typealias of the model it was renamed
/// to. Documentation-only deprecation, Swift's signal class (#406): a `///`
/// doc comment, no `@available`, so a caller that spells the old name keeps
/// compiling warning-free — including under warnings-as-errors.
func emitDeprecatedAliasModel(alias: String, target: String, schemas: [String: Any]) -> String {
    guard let schema = schemas[alias] as? [String: Any] else { return "" }
    let targetName = swiftTypeName(target)
    var lines: [String] = []
    lines.append("// @generated from OpenAPI spec \u{2014} do not edit directly")
    lines.append("import Foundation")
    lines.append("")
    lines += deprecationDocLines(reason: (schema["x-deprecated-reason"] as? String) ?? "deprecated", indent: "")
    lines.append("public typealias \(alias) = \(targetName)")
    lines.append("")
    return lines.joined(separator: "\n")
}

/// Emits a Swift Codable struct for an entity or supporting schema.
///
/// `strictOpenEnums` is `strictlyOpenEnumComponents(openapiData:)`, which
/// `main.swift` always passes. Nil reads `x-basecamp-open-enum` from the
/// `JSONSerialization` tree, where a JSON `1` passes too; only unit tests of
/// other shapes leave it out.
func emitEntityModel(schemaName: String, schemas: [String: Any], typedDates: Bool = true, strictOpenEnums: Set<String>? = nil) -> String {
    guard let schema = schemas[schemaName] as? [String: Any] else { return "" }

    let typeName = swiftTypeName(schemaName)

    // String enum schemas are open (SPEC §10, Open Enums).
    if (schema["type"] as? String) == "string",
       let enumValues = schema["enum"] as? [String] {
        if let problem = openEnumRefusal(schemaName: schemaName, schema: schema, strictOpenEnums: strictOpenEnums) {
            fatalError(problem)
        }
        return emitOpenEnum(typeName: typeName, values: enumValues, schema: schema)
    }

    if let problem = nestedInstantRefusals(schemaName: schemaName, schemas: schemas, typedDates: typedDates).first {
        fatalError(problem)
    }

    // Handle additionalProperties-only schemas as typealiases
    if schema["additionalProperties"] != nil && schema["properties"] == nil {
        let valueSchema = schema["additionalProperties"] as? [String: Any] ?? ["type": "String"]
        let valueType = schemaToSwiftType(valueSchema, typedDates: typedDates)
        var lines: [String] = []
        lines.append("// @generated from OpenAPI spec \u{2014} do not edit directly")
        lines.append("import Foundation")
        lines.append("")
        lines.append("public typealias \(typeName) = [String: \(valueType)]")
        lines.append("")
        return lines.joined(separator: "\n")
    }

    guard let properties = schema["properties"] as? [String: Any] else { return "" }

    let requiredFields = Set(schema["required"] as? [String] ?? [])

    // Partition: required properties first (sorted), then optional (sorted)
    let requiredProps = properties.keys.filter { requiredFields.contains($0) }.sorted()
    let optionalProps = properties.keys.filter { !requiredFields.contains($0) }.sorted()
    let orderedProps = requiredProps + optionalProps

    var lines: [String] = []
    lines.append("// @generated from OpenAPI spec \u{2014} do not edit directly")
    lines.append("import Foundation")
    lines.append("")
    // Documentation-only deprecation (see #406): a `///` doc comment on the
    // whole struct, no `@available`, so the generated code does not warn on its
    // own references.
    if schema["deprecated"] as? Bool == true {
        lines += deprecationDocLines(reason: (schema["x-deprecated-reason"] as? String) ?? "deprecated", indent: "")
    }
    lines += specDocLines(schema, indent: "")
    lines.append("public struct \(typeName): Codable, Sendable {")

    // Requiredness and nullability are independent axes:
    //   nullable (type: [..., "null"]) -> the Swift value type is optional (T?)
    //   required (in the schema's required set) -> presence: `let`, no init
    //     default, and — when also nullable — custom Codable that rejects a
    //     missing key and encodes nil as an explicit JSON null.
    // A person (see `isPersonSchema`) reads an absent id as `0` (the explicit
    // coding below).
    let isPerson = isPersonSchema(schemaName, schemas: schemas)

    for propName in orderedProps {
        guard let propSchema = properties[propName] as? [String: Any] else { continue }
        let baseType = schemaToSwiftType(propSchema, typedDates: typedDates)
        let camelName = toCamelCase(propName)
        let required = requiredFields.contains(propName)
        let valueOptional = schemaIsNullable(propSchema) || !required
        let propType = baseType + (valueOptional ? "?" : "")

        lines += specDocLines(propSchema, indent: "    ")
        // Documentation-only deprecation (see #406): `///` doc comment on the
        // property, no `@available`.
        if propSchema["deprecated"] as? Bool == true {
            lines += deprecationDocLines(reason: (propSchema["x-deprecated-reason"] as? String) ?? "deprecated", indent: "    ")
        }
        // Required members are immutable (`let`, set at init); optional members
        // stay `var` so callers can mutate/omit them.
        lines.append("    public \(required ? "let" : "var") \(camelName): \(propType)")
        // Add system_label field after FlexibleInt id fields
        if baseType == "FlexibleInt" {
            lines.append("    /// When the id arrives as a word (`\"basecamp\"`, `\"campfire\"`), `\(camelName)` is 0 and this")
            lines.append("    /// holds the word. Nil when the id is a number.")
            lines.append("    public var systemLabel: String?")
        }
    }

    // Emitted unconditionally, matching `emitRequestModel`. Swift's implicit
    // memberwise initializer is `internal`, so a struct without an explicit
    // `public init` is unconstructible outside the module — an all-optional
    // model would otherwise compile in-repo (every test source that imports
    // the SDK imports it as `@testable import Basecamp`, and none plain-imports
    // it) and be uncallable for a consumer that plain-`import`s the SDK (#735).
    // `Sources/BasecampPublicAPIConsumer` is the target that observes this from
    // outside.
    lines.append("")
    var initParams: [String] = []
    for propName in orderedProps {
        guard let propSchema = properties[propName] as? [String: Any] else { continue }
        let baseType = schemaToSwiftType(propSchema, typedDates: typedDates)
        let camelName = toCamelCase(propName)
        let required = requiredFields.contains(propName)
        let valueOptional = schemaIsNullable(propSchema) || !required
        let propType = baseType + (valueOptional ? "?" : "")
        // Required members take no default (caller must supply presence).
        initParams.append(required ? "\(camelName): \(propType)" : "\(camelName): \(propType) = nil")
    }

    if initParams.count <= 3 {
        lines.append("    public init(\(initParams.joined(separator: ", "))) {")
    } else {
        lines.append("    public init(")
        for (i, param) in initParams.enumerated() {
            let comma = i < initParams.count - 1 ? "," : ""
            lines.append("        \(param)\(comma)")
        }
        lines.append("    ) {")
    }

    // Same guard as the two loops above: a property whose schema is not a
    // dictionary declares no member and takes no parameter, so it must not be
    // assigned either. The three loops have to agree on which properties exist.
    for propName in orderedProps {
        guard properties[propName] is [String: Any] else { continue }
        let camelName = toCamelCase(propName)
        lines.append("        self.\(camelName) = \(camelName)")
    }
    lines.append("    }")

    // Every model but a request body (emitRequestModel, which keeps synthesized
    // Codable) has its Codable written out, keyed by the shared `WireKey`.
    // Synthesized Codable would do for most of them, but it declares a
    // `CodingKeys` enum per model, about 2.5 KB of conformances an app links
    // with every model it links. For a plain model the explicit coding below
    // is what synthesis would write: `decode` for a required member,
    // `decodeIfPresent` and `encodeIfPresent` for an optional one. The rest
    // need it outright: synthesized Codable treats an optional-typed property
    // as decodeIfPresent (missing OK) and omits nil on encode, which is wrong
    // for a required-and-nullable member; it cannot default a person's absent
    // id or read a `null` element of a person list as the zero person; and it
    // hands a `Date` to the coder's date strategy.
    lines.append(contentsOf: emitExplicitCoding(orderedProps: orderedProps, properties: properties, requiredFields: requiredFields, schemas: schemas, isPerson: isPerson, typedDates: typedDates))

    lines.append("}")

    // SPEC.md §9 "Bearer Members Render Redacted": the same stored
    // properties the struct declares, in its order, systemLabel included.
    var renderedMembers: [(name: String, type: String, redacted: Bool)] = []
    for propName in orderedProps {
        guard let propSchema = properties[propName] as? [String: Any] else { continue }
        let baseType = schemaToSwiftType(propSchema, typedDates: typedDates)
        let required = requiredFields.contains(propName)
        let valueOptional = schemaIsNullable(propSchema) || !required
        renderedMembers.append((toCamelCase(propName), baseType + (valueOptional ? "?" : ""), isRedactedMember(propSchema)))
        if baseType == "FlexibleInt" {
            renderedMembers.append(("systemLabel", "String?", false))
        }
    }
    lines.append(contentsOf: emitRedactedRendering(typeName: typeName, members: renderedMembers))

    if isPerson {
        lines.append(contentsOf: emitZeroPerson(typeName: typeName, orderedProps: orderedProps, properties: properties, requiredFields: requiredFields, typedDates: typedDates))
    }

    lines.append(contentsOf: linkAccessorLines(schemaName: schemaName, typeName: typeName, schemas: schemas))

    lines.append("")
    return lines.joined(separator: "\n")
}

/// Whether a schema is a person as the reference decodes one: an object whose
/// id is a required, non-null flexible integer (`generated.Person.Id` is
/// `types.FlexibleInt64`). Keyed on that marker, not on a name, so it reaches
/// exactly what Go's flexible decoder reaches — `UpcomingSchedulePerson`,
/// `OutOfOfficePerson` and the other person shapes whose id is a plain `int64`
/// in Go are not persons here, and keep their strict decode.
func isPersonSchema(_ schemaName: String, schemas: [String: Any]) -> Bool {
    guard let schema = schemas[schemaName] as? [String: Any],
          let properties = schema["properties"] as? [String: Any] else { return false }
    let required = Set(schema["required"] as? [String] ?? [])
    return properties.contains { name, value in
        guard let ps = value as? [String: Any] else { return false }
        return required.contains(name) && !schemaIsNullable(ps) && schemaToSwiftType(ps) == "FlexibleInt"
    }
}

/// Whether a property is a pixel dimension, which Basecamp can send a few ulps
/// off an integer: the members the OpenAPI marks for Go's `types.FlexInt`.
func isPixelDimension(_ propSchema: [String: Any]) -> Bool {
    propSchema["x-go-type"] as? String == "types.FlexInt"
}

/// The person type a property lists, when the property is an array of
/// non-null references to a person schema; `nil` otherwise.
func personListElement(_ propSchema: [String: Any], schemas: [String: Any]) -> String? {
    var base = propSchema
    if let types = propSchema["type"] as? [Any] {
        base["type"] = types.compactMap { $0 as? String }.first { $0 != "null" }
    }
    guard (base["type"] as? String) == "array",
          let items = base["items"] as? [String: Any],
          !schemaIsNullable(items),
          let ref = items["$ref"] as? String else { return nil }
    let name = resolveRef(ref)
    return isPersonSchema(name, schemas: schemas) ? name : nil
}

/// Every place in one schema's emitted type where an instant would sit
/// anywhere but directly in a model member — an array element (`[Date]`), a
/// map value (`[String: Date]`), the value of a map typealias — as one refusal
/// message each; empty when there is none. Those are coded by the container's
/// synthesized `Codable`, which hands a `Date` to the coder's date strategy
/// (SPEC §10: decoding is the type's job). None exists today; one needs a
/// wrapper or helper before it can be emitted. Every property is checked, not
/// just those before the first direct `Date`.
func nestedInstantRefusals(schemaName: String, schemas: [String: Any], typedDates: Bool) -> [String] {
    guard let schema = schemas[schemaName] as? [String: Any] else { return [] }
    func refusal(_ swiftType: String, at location: String) -> String {
        "\(location): \(swiftType) nests a date-time where only a direct model member can code it (SPEC §10, Date/Time Fields)"
    }
    if schema["additionalProperties"] != nil && schema["properties"] == nil {
        let valueSchema = schema["additionalProperties"] as? [String: Any] ?? ["type": "String"]
        let mapType = "[String: \(schemaToSwiftType(valueSchema, typedDates: typedDates))]"
        return swiftTypeNamesDate(mapType) ? [refusal(mapType, at: schemaName)] : []
    }
    let properties = schema["properties"] as? [String: Any] ?? [:]
    return properties.keys.sorted().compactMap { propName in
        guard let ps = properties[propName] as? [String: Any] else { return nil }
        let swiftType = schemaToSwiftType(ps, typedDates: typedDates)
        guard swiftType != "Date", swiftTypeNamesDate(swiftType) else { return nil }
        return refusal(swiftType, at: "\(schemaName).\(propName)")
    }
}

/// Whether a Swift type spelling mentions `Date` as a whole identifier
/// (`CalendarDate` does not).
private func swiftTypeNamesDate(_ swiftType: String) -> Bool {
    swiftType.range(of: #"(?<![A-Za-z0-9_])Date(?![A-Za-z0-9_])"#, options: .regularExpression) != nil
}

/// Why an enum schema cannot be emitted as an open enum, or nil when it can:
/// it must carry `x-basecamp-open-enum` as the JSON boolean `true` (every enum
/// is open, SPEC §10, Open Enums; this generator emits no closed enum) and name
/// at least one value (an empty list would emit an `isKnown` switch with an
/// empty `case`).
func openEnumRefusal(schemaName: String, schema: [String: Any], strictOpenEnums: Set<String>?) -> String? {
    let open = strictOpenEnums.map { $0.contains(schemaName) } ?? (schema["x-basecamp-open-enum"] as? Bool == true)
    guard open else {
        return "\(schemaName): enum schema without x-basecamp-open-enum: true (a JSON boolean) — every enum is open (SPEC §10, Open Enums); this generator emits no closed enum"
    }
    guard let values = schema["enum"] as? [Any], !values.isEmpty else {
        return "\(schemaName): enum schema with no values — an open enum needs at least one known value"
    }
    return nil
}

/// The components whose `x-basecamp-open-enum` is the JSON boolean `true`,
/// read with `JSONDecoder` for the reason `strictlyDeprecatedComponents` gives:
/// in the `JSONSerialization` tree a JSON `1` bridges to `true`.
func strictlyOpenEnumComponents(openapiData: Data) -> Set<String> {
    struct Flag: Decodable {
        let isTrue: Bool
        enum Key: String, CodingKey { case open = "x-basecamp-open-enum" }
        init(from decoder: Decoder) throws {
            let container = try? decoder.container(keyedBy: Key.self)
            isTrue = (try? container?.decode(Bool.self, forKey: .open)) == true
        }
    }
    struct Components: Decodable { let schemas: [String: Flag]? }
    struct Document: Decodable { let components: Components? }
    guard let document = try? JSONDecoder().decode(Document.self, from: openapiData) else { return [] }
    return Set((document.components?.schemas ?? [:]).filter { $0.value.isTrue }.keys)
}

/// Emits the `ZeroPerson` conformance: the value a `null` list element decodes
/// to, which is Go's zero struct — every required member at its zero value.
private func emitZeroPerson(typeName: String, orderedProps: [String], properties: [String: Any], requiredFields: Set<String>, typedDates: Bool) -> [String] {
    var args: [String] = []
    for propName in orderedProps where requiredFields.contains(propName) {
        guard let ps = properties[propName] as? [String: Any] else { continue }
        let zero: String
        if schemaIsNullable(ps) {
            zero = "nil"
        } else {
            switch schemaToSwiftType(ps, typedDates: typedDates) {
            case "FlexibleInt", "Int", "Int32", "Double": zero = "0"
            case "String": zero = "\"\""
            case "Bool": zero = "false"
            case let t where t.hasPrefix("["): zero = "[]"
            case let t:
                fatalError("\(typeName).\(propName): no zero value for \(t) — a person's required member must have one")
            }
        }
        args.append("\(toCamelCase(propName)): \(zero)")
    }
    return [
        "",
        "extension \(typeName): ZeroPerson {",
        "    package static var zero: \(typeName) { \(typeName)(\(args.joined(separator: ", "))) }",
        "}",
    ]
}

/// Emits explicit `init(from:)` + `encode(to:)`, keyed by `WireKey`, for a struct
/// that has a required-and-nullable member, is or lists a person, or has an
/// instant (`Date`) member. Semantics per member:
///   - required & nullable: `decode(T?.self)` (rejects a missing key, decodes
///     JSON null -> nil) and `encode(value)` (nil -> explicit `"key": null`).
///   - required & non-null: `decode(T.self)` / `encode(value)`.
///   - optional: `decodeIfPresent` / `encodeIfPresent` (missing OK, nil omitted).
/// A `Date` member takes the same three shapes through the wire-instant
/// helpers (`decodeWireInstant`, `decodeWireInstantOrNull`,
/// `decodeWireInstantIfPresent`; `encodeWireInstant`,
/// `encodeWireInstantIfPresent`), so it reads and writes an RFC 3339 string
/// whatever date strategy the coder carries. A pixel dimension decodes through
/// `decodeDimensionIfPresent`.
private func emitExplicitCoding(orderedProps: [String], properties: [String: Any], requiredFields: Set<String>, schemas: [String: Any], isPerson: Bool, typedDates: Bool) -> [String] {
    var lines: [String] = []

    // Keys are the camelCase property names as `WireKey` literals, one shared
    // CodingKey type rather than an enum per model: each enum carries its own
    // CodingKey, RawRepresentable, Hashable and description conformances, about
    // 2 KB a model in every app that links it. The coder's
    // `.convertFromSnakeCase`/`.convertToSnakeCase` map the camelCase key
    // to and from the snake_case wire key, so a snake_case key here would fail
    // to match (e.g. `app_url`).


    lines.append("")
    lines.append("    public init(from decoder: any Decoder) throws {")
    lines.append("        let container = try decoder.container(keyedBy: WireKey.self)")
    for propName in orderedProps {
        guard let propSchema = properties[propName] as? [String: Any] else { continue }
        let baseType = schemaToSwiftType(propSchema, typedDates: typedDates)
        let camelName = toCamelCase(propName)
        let required = requiredFields.contains(propName)
        let nullable = schemaIsNullable(propSchema)
        if let person = personListElement(propSchema, schemas: schemas) {
            // A `null` element is the zero person (`decodePeople`, `PersonList.swift`).
            if required && nullable {
                lines.append("        guard container.contains(\"\(camelName)\") else { throw DecodingError.keyNotFound(WireKey(stringValue: \"\(camelName)\"), DecodingError.Context(codingPath: container.codingPath, debugDescription: \"\(propName) is required\")) }")
                lines.append("        self.\(camelName) = try container.decodePeopleIfPresent([\(person)].self, forKey: \"\(camelName)\")")
            } else if required {
                lines.append("        self.\(camelName) = try container.decodePeople([\(person)].self, forKey: \"\(camelName)\")")
            } else {
                lines.append("        self.\(camelName) = try container.decodePeopleIfPresent([\(person)].self, forKey: \"\(camelName)\")")
            }
        } else if isPerson && required && !nullable && baseType == "FlexibleInt" && properties["personable_type"] != nil {
            // One pass over the person for its id and its system actor label
            // (`decodePersonID`, PersonList.swift), which replaced the pre-decode
            // rewrite of every body that mentioned `personable_type`. Absent is
            // still Go's zero value and a present `null` still fails.
            lines.append("        let \(camelName)Reading = try container.decodePersonID(id: \"\(camelName)\", systemLabel: \"systemLabel\", personableType: \"personableType\")")
            lines.append("        self.\(camelName) = \(camelName)Reading.id")
            lines.append("        self.systemLabel = \(camelName)Reading.systemLabel")
            continue
        } else if isPerson && required && !nullable && baseType == "FlexibleInt" {
            // Absent is Go's zero value, `0`: `FlexibleInt64`'s reader only runs
            // for a key that is there. A present `null` still reaches the reader
            // and fails the read, as `ParseInt("")` fails it in the reference.
            lines.append("        self.\(camelName) = try container.contains(\"\(camelName)\") ? container.decode(FlexibleInt.self, forKey: \"\(camelName)\") : FlexibleInt(0)")
        } else if baseType == "Date" {
            let helper = required ? (nullable ? "decodeWireInstantOrNull" : "decodeWireInstant") : "decodeWireInstantIfPresent"
            lines.append("        self.\(camelName) = try container.\(helper)(forKey: \"\(camelName)\")")
        } else if isPixelDimension(propSchema) {
            guard !required else {
                fatalError("\(propName): a required pixel dimension has no decode helper (WireDimensions.swift)")
            }
            lines.append("        self.\(camelName) = try container.decodeDimensionIfPresent(forKey: \"\(camelName)\")")
        } else if required && nullable {
            // `decode(T?.self)` requires the key present but accepts null.
            lines.append("        self.\(camelName) = try container.decode(\(baseType)?.self, forKey: \"\(camelName)\")")
        } else if required {
            lines.append("        self.\(camelName) = try container.decode(\(baseType).self, forKey: \"\(camelName)\")")
        } else {
            lines.append("        self.\(camelName) = try container.decodeIfPresent(\(baseType).self, forKey: \"\(camelName)\")")
        }
        if baseType == "FlexibleInt" {
            lines.append("        self.systemLabel = try container.decodeIfPresent(String.self, forKey: \"systemLabel\")")
        }
    }
    lines.append("    }")

    lines.append("")
    lines.append("    public func encode(to encoder: any Encoder) throws {")
    lines.append("        var container = encoder.container(keyedBy: WireKey.self)")
    for propName in orderedProps {
        guard let propSchema = properties[propName] as? [String: Any] else { continue }
        let baseType = schemaToSwiftType(propSchema, typedDates: typedDates)
        let camelName = toCamelCase(propName)
        let required = requiredFields.contains(propName)
        // Required (incl. required-nullable) always encodes: nil -> explicit null.
        if baseType == "Date" {
            lines.append("        try container.\(required ? "encodeWireInstant" : "encodeWireInstantIfPresent")(self.\(camelName), forKey: \"\(camelName)\")")
        } else {
            lines.append("        try container.\(required ? "encode" : "encodeIfPresent")(self.\(camelName), forKey: \"\(camelName)\")")
        }
        if baseType == "FlexibleInt" {
            lines.append("        try container.encodeIfPresent(self.systemLabel, forKey: \"systemLabel\")")
        }
    }
    lines.append("    }")

    return lines
}

/// The opening of a request body's init: one line up to three parameters, one
/// line each past that.
private func requestInitOpening(_ params: [String]) -> [String] {
    if params.count <= 3 {
        return ["    public init(\(params.joined(separator: ", "))) {"]
    }
    return ["    public init("]
        + params.enumerated().map { "        \($1)\($0 < params.count - 1 ? "," : "")" }
        + ["    ) {"]
}

/// Emits a Swift Codable struct for a request body.
func emitRequestModel(schemaName: String, schemas: [String: Any]) -> String {
    guard let schema = schemas[schemaName] as? [String: Any],
          let properties = schema["properties"] as? [String: Any] else {
        return ""
    }

    let requiredFields = Set(schema["required"] as? [String] ?? [])

    // Derive a clean type name: "CreateTodoRequestContent" → "CreateTodoRequest"
    var typeName = schemaName
    if typeName.hasSuffix("Content") {
        typeName = String(typeName.dropLast("Content".count))
    }
    // For schemas that are already named "...Request" (like CreatePersonRequest), keep as-is
    if !typeName.hasSuffix("Request") && !typeName.hasSuffix("Payload") {
        typeName += "Request"
    }

    var lines: [String] = []
    lines.append("// @generated from OpenAPI spec \u{2014} do not edit directly")
    lines.append("import Foundation")
    lines.append("")
    lines += specDocLines(schema, indent: "")
    lines.append("public struct \(typeName): Codable, Sendable {")

    // Properties: required use `let`, optional use `var`
    let sortedProps = properties.keys.sorted()
    for propName in sortedProps {
        guard let propSchema = properties[propName] as? [String: Any] else { continue }
        let isRequired = requiredFields.contains(propName)
        let swiftType = requestMemberSwiftType(propSchema, at: "\(schemaName).\(propName)", required: isRequired)
        let camelName = toCamelCase(propName)

        lines += specDocLines(propSchema, indent: "    ")
        if swiftType == idChangeTypeName {
            lines.append("    /// Unset leaves it unchanged, ``IdChange/to(_:)`` sets it, and ``IdChange/clear`` removes it.")
        }
        if isRequired {
            lines.append("    public let \(camelName): \(swiftType)")
        } else {
            lines.append("    public var \(camelName): \(swiftType)?")
        }
    }

    // Memberwise init
    lines.append("")
    var initParams: [String] = []
    var plainIdParams: [String] = []
    var clearableIds: [String] = []
    for propName in sortedProps {
        guard let propSchema = properties[propName] as? [String: Any] else { continue }
        let isRequired = requiredFields.contains(propName)
        let swiftType = requestMemberSwiftType(propSchema, at: "\(schemaName).\(propName)", required: isRequired)
        let camelName = toCamelCase(propName)
        if isRequired {
            initParams.append("\(camelName): \(swiftType)")
        } else {
            initParams.append("\(camelName): \(swiftType)? = nil")
        }
        if swiftType == idChangeTypeName {
            clearableIds.append(camelName)
            plainIdParams.append("\(camelName): Int?")
        } else {
            plainIdParams.append(initParams[initParams.count - 1])
        }
    }

    lines.append(contentsOf: requestInitOpening(initParams))
    for propName in sortedProps {
        let camelName = toCamelCase(propName)
        lines.append("        self.\(camelName) = \(camelName)")
    }
    lines.append("    }")

    // A second init taking each clearable id as a plain `Int?`, for the callers
    // written before the member was an IdChange. Disfavored, so a literal `nil`
    // picks the init above instead of being ambiguous; the id has no default,
    // so a call that leaves it out matches only that one.
    if !clearableIds.isEmpty {
        let ids = clearableIds.map { "`\($0)`" }.joined(separator: " and ")
        lines.append("")
        lines.append("    /// Takes \(ids) as a plain id: an id sets it, and nil leaves it unchanged.")
        lines.append("    @_disfavoredOverload")
        lines.append(contentsOf: requestInitOpening(plainIdParams))
        lines.append("        self.init(")
        for (i, propName) in sortedProps.enumerated() {
            let camelName = toCamelCase(propName)
            let value = clearableIds.contains(camelName) ? "\(camelName).map(\(idChangeTypeName).to)" : camelName
            lines.append("            \(camelName): \(value)\(i < sortedProps.count - 1 ? "," : "")")
        }
        lines.append("        )")
        lines.append("    }")
    }

    lines.append("}")

    // SPEC.md §9 "Bearer Members Render Redacted".
    let renderedMembers: [(name: String, type: String, redacted: Bool)] = sortedProps.compactMap { propName in
        guard let propSchema = properties[propName] as? [String: Any] else { return nil }
        let isRequired = requiredFields.contains(propName)
        let swiftType = requestMemberSwiftType(propSchema, at: "\(schemaName).\(propName)", required: isRequired)
        return (toCamelCase(propName), swiftType + (isRequired ? "" : "?"), isRedactedMember(propSchema))
    }
    lines.append(contentsOf: emitRedactedRendering(typeName: typeName, members: renderedMembers))
    lines.append("")
    return lines.joined(separator: "\n")
}


// MARK: - Open enums

/// Member names an open enum declares besides its constants; a constant spelled
/// like one would not compile, or would shadow it. `unknown` is not here: the
/// struct declares no such member, so a wire value `"unknown"` would be the
/// constant `.unknown`, whose `isUnknown` is false.
private let openEnumReservedMembers: Set<String> = [
    "allKnown", "rawValue", "description", "isKnown", "isUnknown", "hashValue", "init", "self", "Type", "Protocol",
]

/// Swift keywords a case name must be escaped with backticks to use.
private let swiftKeywords: Set<String> = [
    "associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func", "import", "init",
    "inout", "internal", "let", "open", "operator", "private", "precedencegroup", "protocol", "public",
    "rethrows", "static", "struct", "subscript", "typealias", "var", "break", "case", "catch", "continue",
    "default", "defer", "do", "else", "fallthrough", "for", "guard", "if", "in", "repeat", "return",
    "throw", "switch", "where", "while", "as", "Any", "false", "is", "nil", "super", "true", "try",
    "await", "async", "some", "any", "none",
]

/// The Swift case identifier for an enum's wire value: the value split on every
/// character that is not an ASCII letter or digit, then lower camel case —
/// `Chat::Lines::Text` -> `chatLinesText`, `company_hq` -> `companyHq`,
/// `not_found` -> `notFound`, `Kanban::Card` -> `kanbanCard`. Existing
/// capitals inside a segment are kept (`AutolinkedImage` -> `autolinkedImage`).
/// A leading digit gets a `_` prefix. Returns the bare identifier; callers that
/// write it into source escape a keyword with `swiftCaseName`.
func enumCaseIdentifier(_ value: String) -> String {
    let parts = value.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.map(String.init)
    guard let first = parts.first else {
        fatalError("enum value \"\(value)\" has no letters or digits to name a Swift case after")
    }
    let id = lowercaseFirst(first) + parts.dropFirst().map(capitalize).joined()
    return id.first!.isNumber ? "_" + id : id
}

/// `enumCaseIdentifier` as it is written in a declaration or a reference:
/// backticked when it is a Swift keyword.
func swiftCaseName(_ identifier: String) -> String {
    swiftKeywords.contains(identifier) ? "`\(identifier)`" : identifier
}

/// The identifier for every value of one enum, in spec order, refusing a set
/// whose identifiers collide with each other or with a member the open enum
/// declares itself. Renaming one to dodge a collision would make the case name
/// depend on what else is in the list, so the run stops instead.
func openEnumCaseIdentifiers(typeName: String, values: [String]) -> [(value: String, identifier: String)] {
    var seen: [String: String] = [:]
    var out: [(value: String, identifier: String)] = []
    for value in values {
        let id = enumCaseIdentifier(value)
        if openEnumReservedMembers.contains(id) {
            fatalError("\(typeName): value \"\(value)\" names the case \(id), which the open enum declares itself")
        }
        if let other = seen[id] {
            fatalError("\(typeName): values \"\(other)\" and \"\(value)\" both name the case \(id)")
        }
        seen[id] = value
        out.append((value, id))
    }
    return out
}

/// Emits an open enum (SPEC §10, Open Enums) as a value type over the raw
/// string, like Kotlin's `@JvmInline value class`: one `static let` per known
/// value, never a Swift `enum`. A value a later release names becomes one more
/// constant, which breaks nobody's `switch` — an `enum` case would, since an
/// exhaustive switch over the cases it was compiled with stops compiling. A
/// `switch` matches the constants (`case .active:`, Equatable pattern
/// matching) and needs a `default`.
///
/// Decoding never fails on a string and encoding writes `rawValue`, so an
/// unknown value round-trips unchanged. Equality and hashing are the raw
/// string's: a caller-built `X(rawValue: "active")` is `.active`.
///
/// Not `ExpressibleByStringLiteral`: a literal would be a second, unchecked way
/// in beside `init(rawValue:)` (`status == "actve"` compiles and is always
/// false), and conforming later is compatible where withdrawing it is not.
func emitOpenEnum(typeName: String, values: [String], schema: [String: Any]) -> String {
    let cases = openEnumCaseIdentifiers(typeName: typeName, values: values)
    func lit(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
    var l: [String] = []
    l.append("// @generated from OpenAPI spec \u{2014} do not edit directly")
    l.append("import Foundation")
    l.append("")
    if let description = schema["description"] as? String, !description.isEmpty {
        l += deprecationDocLines(reason: description, indent: "", leader: "")
        l.append("///")
    }
    l.append("/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not")
    l.append("/// know yet. It decodes with its raw string, never as an error, and encodes back")
    l.append("/// unchanged. A `switch` over it matches the constants and needs a `default`;")
    l.append("/// `allKnown` lists the values this SDK was generated with.")
    l.append("public struct \(typeName): RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {")
    l.append("    /// The wire string.")
    l.append("    public let rawValue: String")
    l.append("")
    l.append("    /// Never fails: any string is a value, known or not.")
    l.append("    public init(rawValue: String) {")
    l.append("        self.rawValue = rawValue")
    l.append("    }")
    l.append("")
    for c in cases {
        l.append("    /// `\(c.value)`")
        l.append("    public static let \(swiftCaseName(c.identifier)) = \(typeName)(rawValue: \(lit(c.value)))")
    }
    l.append("")
    l.append("    /// Every known value, in the order the spec lists them.")
    l.append("    public static let allKnown: [\(typeName)] = [")
    for c in cases { l.append("        .\(swiftCaseName(c.identifier)),") }
    l.append("    ]")
    l.append("")
    l.append("    /// True for a value in `allKnown`.")
    l.append("    public var isKnown: Bool {")
    l.append("        switch rawValue {")
    l.append("        case " + cases.map { lit($0.value) }.joined(separator: ", ") + ": return true")
    l.append("        default: return false")
    l.append("        }")
    l.append("    }")
    l.append("")
    l.append("    /// True for a value outside `allKnown`.")
    l.append("    public var isUnknown: Bool { !isKnown }")
    l.append("")
    l.append("    public var description: String { rawValue }")
    l.append("")
    l.append("    public init(from decoder: any Decoder) throws {")
    l.append("        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))")
    l.append("    }")
    l.append("")
    l.append("    public func encode(to encoder: any Encoder) throws {")
    l.append("        var container = encoder.singleValueContainer()")
    l.append("        try container.encode(rawValue)")
    l.append("    }")
    l.append("}")
    l.append("")
    return l.joined(separator: "\n")
}

// MARK: - Response reachability

/// Every component schema a success response can reach, through `$ref`, array
/// items, properties, `anyOf` members and map values. A schema outside this set
/// is only ever written by a caller, so its date members stay `String` (see
/// `schemaToSwiftType`'s `typedDates`).
func responseReachableSchemas(operations: [ParsedOperation], schemas: [String: Any]) -> Set<String> {
    var seen = Set<String>()
    func visit(schema: [String: Any]) {
        if let ref = schema["$ref"] as? String { visit(name: resolveRef(ref)) }
        if let items = schema["items"] as? [String: Any] { visit(schema: items) }
        if let ap = schema["additionalProperties"] as? [String: Any] { visit(schema: ap) }
        for member in (schema["anyOf"] as? [[String: Any]] ?? []) + (schema["oneOf"] as? [[String: Any]] ?? []) + (schema["allOf"] as? [[String: Any]] ?? []) {
            visit(schema: member)
        }
        for (_, value) in schema["properties"] as? [String: Any] ?? [:] {
            if let ps = value as? [String: Any] { visit(schema: ps) }
        }
    }
    func visit(name: String) {
        guard !seen.contains(name), let schema = schemas[name] as? [String: Any] else { return }
        seen.insert(name)
        visit(schema: schema)
    }
    for op in operations {
        if let ref = op.responseSchemaRef { visit(name: ref) }
    }
    // The entity aliases are response models by definition, and main.swift
    // emits them whether or not an operation's response names them.
    for name in typeAliases.keys.sorted() { visit(name: name) }
    return seen
}

/// Whether a property is a bearer member: its `x-basecamp-sensitive` has
/// `bearer` true. Every SDK renders exactly that set as [REDACTED] (SPEC.md
/// §9 "Bearer Members Render Redacted").
func isRedactedMember(_ propSchema: [String: Any]) -> Bool {
    (propSchema["x-basecamp-sensitive"] as? [String: Any])?["bearer"] as? Bool == true
}

/// The rendering extension for a struct with a redacted member (SPEC.md §9
/// "Bearer Members Render Redacted"), or none. `members` are the stored
/// properties in declaration order: (Swift name, Swift type, redacted).
///
/// `customMirror` is what `dump` and a parent's default rendering walk;
/// `description` and `debugDescription` are what `print`, interpolation and
/// `String(reflecting:)` read. All three show a redacted member as
/// `[REDACTED]`. A redacted member that is not a string is refused: the
/// stand-in is written for strings, and a silent miss is the failure this exists
/// to prevent.
func emitRedactedRendering(typeName: String, members: [(name: String, type: String, redacted: Bool)]) -> [String] {
    guard members.contains(where: { $0.redacted }) else { return [] }
    for member in members where member.redacted && member.type != "String" && member.type != "String?" {
        fatalError("\(typeName).\(member.name): x-basecamp-sensitive bearer on a \(member.type) member; SensitiveRendering renders strings only")
    }
    // A model with a member named `description` (PingAutocompletable) cannot
    // also declare CustomStringConvertible's; print and String(describing:)
    // fall back to debugDescription when a type is not CustomStringConvertible.
    let ownsDescription = members.contains { $0.name == "description" }
    var lines: [String] = []
    lines.append("")
    lines.append("extension \(typeName): \(ownsDescription ? "" : "CustomStringConvertible, ")CustomDebugStringConvertible, CustomReflectable {")
    lines.append("    /// Every redacted member as [REDACTED] (SPEC.md §9).")
    lines.append("    public var customMirror: Mirror {")
    lines.append("        Mirror(self, children: [")
    for member in members {
        let value = member.redacted ? "SensitiveRendering.child(\(member.name))" : "\(member.name) as Any"
        lines.append("            \"\(member.name)\": \(value),")
    }
    lines.append("        ], displayStyle: .struct)")
    lines.append("    }")
    lines.append("")
    if ownsDescription {
        lines.append("    public var debugDescription: String { SensitiveRendering.describe(\"\(typeName)\", customMirror) }")
    } else {
        lines.append("    public var description: String { SensitiveRendering.describe(\"\(typeName)\", customMirror) }")
        lines.append("")
        lines.append("    public var debugDescription: String { description }")
    }
    lines.append("}")
    return lines
}
