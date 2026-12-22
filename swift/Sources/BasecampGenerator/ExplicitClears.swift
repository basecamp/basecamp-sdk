import Foundation

// Explicit clears (SPEC §18): a full-replace operation's
// x-basecamp-write-semantics names the body members the generated method
// sends cleared when the caller leaves them unset. Basecamp keeps what a body
// omits (basecamp/bc3#15113), so the clear is what makes the replace write
// the whole writable state. The parser reads the declaration into
// ParsedOperation; this file validates it against the request body, renders
// the fill into the method's body construction, and shapes the replace's
// non-public partial sibling, which sends exactly the members it is given.
// Nothing here names an operation: the declaration alone decides.

/// The declaration as the parser reads it off one operation.
struct WriteSemantics {
    var explicitClears: [String] = []
    var explicitClearDefaults: [String: String] = [:]
}

/// Reads an operation's x-basecamp-write-semantics. Absent (or JSON null) is
/// empty; a present field of the wrong shape stops the run by name, since
/// read as empty it would ship a replace that leaves those fields as they
/// are instead of clearing them.
func parseWriteSemantics(_ operation: [String: Any], operationId: String) -> WriteSemantics {
    let raw = operation["x-basecamp-write-semantics"]
    guard let raw, !(raw is NSNull) else { return WriteSemantics() }
    guard let ext = raw as? [String: Any] else {
        fatalError("\(operationId): malformed x-basecamp-write-semantics (expected an object)")
    }
    func strings(_ key: String) -> [String] {
        guard let value = ext[key], !(value is NSNull) else { return [] }
        guard let list = value as? [String] else {
            fatalError("\(operationId): x-basecamp-write-semantics.\(key) must be an array of strings")
        }
        return list
    }
    var defaults: [String: String] = [:]
    if let value = ext["explicitClearDefaults"], !(value is NSNull) {
        guard let map = value as? [String: String] else {
            fatalError("\(operationId): x-basecamp-write-semantics.explicitClearDefaults must map strings to strings")
        }
        defaults = map
    }
    return WriteSemantics(
        explicitClears: strings("explicitClears"),
        explicitClearDefaults: defaults)
}

/// The Swift literal that clears a body member, spelled from its schema type
/// (string `""`, array `[]`, boolean `false`). Nil when the member's type has
/// no clear this generator can spell, or its Swift type could not hold the
/// literal (a `$ref`, an enum, an object).
func explicitClearLiteral(_ prop: BodyProperty) -> String? {
    switch prop.schemaType {
    case "string" where prop.swiftType == "String": return "\"\""
    case "array" where prop.swiftType.hasPrefix("["): return "[]"
    case "boolean" where prop.swiftType == "Bool": return "false"
    default: return nil
    }
}

/// Everything about an operation's explicit clears this generator cannot
/// render, one message per problem, each naming the operation and field.
/// Empty for an operation that declares none.
func explicitClearProblems(_ op: ParsedOperation) -> [String] {
    guard !op.explicitClears.isEmpty || !op.explicitClearDefaults.isEmpty else { return [] }
    var problems: [String] = []
    let id = op.operationId
    let sendsJSONBody = op.bodySchemaRef != nil && !op.bodyProperties.isEmpty && op.bodyContentType == .json
    if !sendsJSONBody {
        return ["\(id): explicitClears declared, but the operation sends no JSON request body to fill"]
    }
    if op.hasPagination {
        problems.append("\(id): explicitClears declared on a paginated operation, whose generated call sends no body")
    }
    if op.pathParams.contains(where: { $0.name == explicitClearBodyName }) {
        problems.append("\(id): a path parameter is named `\(explicitClearBodyName)`, the name the filled body takes")
    }
    let props = Dictionary(op.bodyProperties.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
    if Set(op.explicitClears).count != op.explicitClears.count {
        problems.append("\(id): explicitClears lists a field twice")
    }
    for field in op.explicitClears {
        guard let prop = props[field] else {
            problems.append("\(id): explicitClears field `\(field)` is not a member of the request body")
            continue
        }
        if prop.required {
            problems.append("\(id): explicitClears field `\(field)` is a required member; the caller always sets it")
        }
        if explicitClearLiteral(prop) == nil {
            problems.append("\(id): explicitClears field `\(field)` has type \(prop.schemaType ?? "$ref") "
                + "(Swift \(prop.swiftType)), which has no clear this generator can spell")
        }
    }
    for (field, source) in op.explicitClearDefaults.sorted(by: { $0.key < $1.key }) {
        guard op.explicitClears.contains(field) else {
            problems.append("\(id): explicitClearDefaults field `\(field)` is not in explicitClears")
            continue
        }
        guard let sourceProp = props[source] else {
            problems.append("\(id): explicitClearDefaults source `\(source)` for `\(field)` is not a member of the request body")
            continue
        }
        if source == field {
            problems.append("\(id): explicitClearDefaults field `\(field)` names itself as its source")
        }
        if let prop = props[field], prop.swiftType != sourceProp.swiftType {
            problems.append("\(id): explicitClearDefaults source `\(source)` (\(sourceProp.swiftType)) "
                + "cannot fill `\(field)` (\(prop.swiftType))")
        }
    }
    return problems
}

/// The name the filled copy of `req` takes in the generated method body.
let explicitClearBodyName = "body"

/// The statements that fill an operation's explicit clears into a copy of
/// `req`, and the expression the call sends as its body: `req` itself when
/// the operation declares none, so every other method renders as before.
///
/// Each listed member the caller left nil gets its clear, or its
/// explicitClearDefaults source's value when the caller set that source. The
/// source is read from `req`, the caller's own request, so a fill never feeds
/// another fill. When the body has no required member, the fill runs only if
/// the caller set at least one member: a request with nothing set goes out as
/// is (an empty body changes nothing at the server, where all clears would
/// wipe the record).
func explicitClearFill(_ op: ParsedOperation, indent: String = "        ") -> (lines: [String], bodyExpr: String) {
    guard !op.explicitClears.isEmpty else { return ([], "req") }
    let problems = explicitClearProblems(op)
    if !problems.isEmpty { fatalError(problems.joined(separator: "\n")) }

    let props = Dictionary(op.bodyProperties.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
    let body = explicitClearBodyName
    var lines = ["\(indent)// Explicit clears (SPEC §18): an unset \(op.explicitClears.map { "`\($0)`" }.joined(separator: ", "))"]
    lines.append("\(indent)// is sent cleared, never left off the wire.")
    lines.append("\(indent)var \(body) = req")

    var inner = indent
    let anyRequired = op.bodyProperties.contains { $0.required }
    if !anyRequired {
        // content_version is a precondition, not something to write, so alone it fills nothing.
        let anySet = op.bodyProperties.filter { $0.name != "content_version" }
            .map { "req.\(toCamelCase($0.name)) != nil" }.joined(separator: " || ")
        lines.append("\(indent)if \(anySet) {")
        inner += "    "
    }
    for field in op.explicitClears {
        let prop = props[field]!
        let member = toCamelCase(field)
        let clear = explicitClearLiteral(prop)!
        let value: String
        if let source = op.explicitClearDefaults[field], let sourceProp = props[source] {
            value = sourceProp.required ? "req.\(toCamelCase(source))" : "req.\(toCamelCase(source)) ?? \(clear)"
        } else {
            value = clear
        }
        lines.append("\(inner)if \(body).\(member) == nil { \(body).\(member) = \(value) }")
    }
    if !anyRequired { lines.append("\(indent)}") }
    return (lines, body)
}

/// The doc comment telling a caller which members an unset value clears.
/// Empty for an operation that declares none.
func explicitClearDocLines(_ op: ParsedOperation, indent: String = "    ") -> [String] {
    guard !op.explicitClears.isEmpty else { return [] }
    let props = Dictionary(op.bodyProperties.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
    let names = op.explicitClears.map { field in
        "`\(toCamelCase(field))` as `\(props[field].flatMap(explicitClearLiteral) ?? "?")`"
    }
    var lines = ["\(indent)/// A full replace. Each of these left unset is sent cleared, so the write"]
    lines.append("\(indent)/// clears it on any server (SPEC §18, Explicit Clears): \(names.joined(separator: ", ")).")
    for (field, source) in op.explicitClearDefaults.sorted(by: { $0.key < $1.key }) {
        lines.append("\(indent)/// An unset `\(toCamelCase(field))` beside a set `\(toCamelCase(source))` is sent as `\(toCamelCase(source))`.")
    }
    if !op.bodyProperties.contains(where: { $0.required }) {
        lines.append("\(indent)/// A request with no member set is sent as is.")
    }
    return lines
}

// MARK: - Partial sibling

/// Whether the operation gets a partial sibling: exactly the operations that
/// declare explicit clears. The sibling sends exactly the members it is given,
/// with no clears and no required-member check, so a composite can send one
/// PUT of the fields its caller set (SPEC §18). It is internal: the
/// composite in the service's own target reaches it, and the service protocol
/// never gains it.
func hasPartialSibling(_ op: ParsedOperation) -> Bool {
    !op.explicitClears.isEmpty
}

/// The partial sibling's name: the replace's, with `Partial` appended.
func partialSiblingName(_ op: ParsedOperation) -> String {
    op.methodName + "Partial"
}

/// The type the partial sibling takes. The public request type when it has no
/// required member, since that type can already leave every member out;
/// otherwise a generated internal struct that makes every member optional.
func partialRequestTypeName(_ op: ParsedOperation) -> String {
    let publicName = requestTypeNameForSchema(op.bodySchemaRef)
    return op.bodyProperties.contains(where: { $0.required }) ? "Partial" + publicName : publicName
}

/// The internal struct a partial sibling takes when the public request type
/// requires a member: every body member, optional, encoded the way the public
/// type encodes it (synthesized, so the coder's `.convertToSnakeCase` spells
/// each key and an unset member is left off). Empty when no struct is needed.
func partialRequestStructLines(_ op: ParsedOperation) -> [String] {
    guard hasPartialSibling(op), op.bodyProperties.contains(where: { $0.required }) else { return [] }
    let publicName = requestTypeNameForSchema(op.bodySchemaRef)
    var lines = [
        "/// The body `\(partialSiblingName(op))` sends: every member of `\(publicName)`,",
        "/// each optional, so the call sends exactly the members set. Internal: only",
        "/// the service's own composites build one.",
        "struct \(partialRequestTypeName(op)): Encodable, Sendable {",
    ]
    for prop in op.bodyProperties {
        lines.append("    var \(toCamelCase(prop.name)): \(prop.swiftType)? = nil")
    }
    lines.append("}")
    return lines
}
