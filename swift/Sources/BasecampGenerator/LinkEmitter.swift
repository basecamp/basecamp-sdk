import Foundation

// MARK: - Server-Provided Links (SPEC §24)
//
// Everything the generator does for links lives here, behind three hooks: the
// parser reads x-basecamp-link-action into ParsedOperation.linkAction, the
// service emitter appends a sibling after each such operation's id-addressed
// method, and the model emitter appends typed accessors for x-basecamp-link
// members. main.swift asks linkProblems(...) before anything is written, so a
// spec the emitters cannot render correctly stops the run by name.

/// An operation's x-basecamp-link-action: it can be executed against a link of
/// this kind, whose path ends in pathSuffix.
struct LinkAction: Equatable {
    let kind: String
    let pathSuffix: String
}

/// Reads an operation's x-basecamp-link-action. Absent (or JSON null) is nil;
/// present but malformed stops the run, because reading it as absent would
/// silently drop the sibling the spec declares.
func parseLinkAction(_ operation: [String: Any], operationId: String) -> LinkAction? {
    let value = operation["x-basecamp-link-action"]
    if value == nil || value is NSNull { return nil }
    guard let ext = value as? [String: Any],
          let kind = ext["kind"] as? String, !kind.isEmpty,
          let suffix = ext["pathSuffix"] as? String, !suffix.isEmpty
    else {
        fatalError("\(operationId): malformed x-basecamp-link-action (expected {kind, pathSuffix} strings)")
    }
    return LinkAction(kind: kind, pathSuffix: suffix)
}

/// The Swift type of a link kind: Bookmark -> BookmarkLink.
func linkTypeName(_ kind: String) -> String { "\(kind)Link" }

/// The typed accessor a model gets for a member of this kind: Bookmark ->
/// bookmarkLink, TodoCompletion -> todoCompletionLink. Named after the KIND,
/// not the member, so Subscription.url and Todo.completion_url read as
/// subscriptionLink and todoCompletionLink.
func linkAccessorName(_ kind: String) -> String {
    kind.prefix(1).lowercased() + kind.dropFirst() + "Link"
}

/// The link sibling's method name: the id-addressed method's name + ByLink.
func linkSiblingName(_ op: ParsedOperation) -> String { "\(op.methodName)ByLink" }

/// The x-basecamp-link members of one schema, in property order:
/// (wire name, kind).
func linkMembers(_ schemaName: String, schemas: [String: Any]) -> [(property: String, kind: String)] {
    guard let schema = schemas[schemaName] as? [String: Any],
          let properties = schema["properties"] as? [String: Any] else { return [] }
    return properties.keys.sorted().compactMap { name in
        guard let prop = properties[name] as? [String: Any],
              let ext = prop["x-basecamp-link"] as? [String: Any],
              let kind = ext["kind"] as? String else { return nil }
        return (name, kind)
    }
}

/// Every link kind the spec names, on a member or an action, sorted.
func linkKinds(operations: [ParsedOperation], schemas: [String: Any]) -> [String] {
    var kinds = Set(operations.compactMap { $0.linkAction?.kind })
    for name in schemas.keys {
        for member in linkMembers(name, schemas: schemas) { kinds.insert(member.kind) }
    }
    return kinds.sorted()
}

/// Everything the link emitters cannot render correctly, by name. Empty means
/// generation may proceed.
func linkProblems(operations: [ParsedOperation], services: [ServiceDefinition], schemas: [String: Any]) -> [String] {
    var problems: [String] = []

    // Raw x-basecamp-link values that are not {kind: String} are dropped by
    // linkMembers, so look for them here.
    for name in schemas.keys.sorted() {
        guard let schema = schemas[name] as? [String: Any],
              let properties = schema["properties"] as? [String: Any] else { continue }
        for prop in properties.keys.sorted() {
            guard let ps = properties[prop] as? [String: Any], let raw = ps["x-basecamp-link"] else { continue }
            guard let ext = raw as? [String: Any], let kind = ext["kind"] as? String, !kind.isEmpty else {
                problems.append("\(name).\(prop): malformed x-basecamp-link (expected {kind: String})")
                continue
            }
            // A link value wraps a String: the member must be a plain string,
            // or the accessor would not type-check.
            if (ps["type"] as? String) != "string" || ps["$ref"] != nil {
                problems.append("\(name).\(prop): x-basecamp-link \(kind) on a member that is not a plain string")
            }
        }
    }

    let kinds = linkKinds(operations: operations, schemas: schemas)
    for kind in kinds where kind.range(of: "^[A-Z][A-Za-z0-9]*$", options: .regularExpression) == nil {
        problems.append("link kind \"\(kind)\" is not a type-name-shaped identifier")
    }

    // One path suffix per kind: it is a static of the kind's type.
    var suffixes: [String: Set<String>] = [:]
    for op in operations {
        if let action = op.linkAction { suffixes[action.kind, default: []].insert(action.pathSuffix) }
    }
    for kind in kinds {
        let set = suffixes[kind] ?? []
        if set.isEmpty {
            problems.append("link kind \(kind) is carried by a member but no operation acts on it, so it has no path suffix")
        } else if set.count > 1 {
            problems.append("link kind \(kind) declares more than one pathSuffix: \(set.sorted().joined(separator: ", "))")
        }
    }

    // What a sibling can send: the link owns the query, and the only body shape
    // the sibling emitter renders is the JSON request struct.
    for op in operations.sorted(by: { $0.operationId < $1.operationId }) {
        guard op.linkAction != nil else { continue }
        if op.queryParams.contains(where: \.required) {
            problems.append("\(op.operationId): a link action takes no required query parameter (the link owns its query)")
        }
        if op.hasPagination {
            problems.append("\(op.operationId): a link action cannot be a paginated operation")
        }
        if let body = op.bodyContentType, body != .json {
            problems.append("\(op.operationId): link siblings render JSON bodies only")
        }
    }

    // Sibling names: Swift overloading would let a same-named method with
    // different labels compile, hiding the collision, so names are compared
    // bare. Against every method of the service and every other sibling.
    for service in services.sorted(by: { $0.name < $1.name }) {
        var taken: [String: String] = [:]
        for op in service.operations { taken[op.methodName] = op.operationId }
        for op in service.operations.sorted(by: { $0.operationId < $1.operationId }) where op.linkAction != nil {
            let name = linkSiblingName(op)
            if let owner = taken[name] {
                problems.append("\(op.operationId): link sibling \(service.className).\(name) collides with \(owner)")
            } else {
                taken[name] = "\(op.operationId)'s link sibling"
            }
        }
    }

    // Accessors: one per kind per model, never shadowing a stored member.
    for name in schemas.keys.sorted() {
        let members = linkMembers(name, schemas: schemas)
        guard !members.isEmpty,
              let schema = schemas[name] as? [String: Any],
              let properties = schema["properties"] as? [String: Any] else { continue }
        // systemLabel is the member the model emitter adds beside a FlexibleInt id.
        var taken = Set(properties.keys.map(toCamelCase)).union(["systemLabel"])
        for member in members {
            let accessor = linkAccessorName(member.kind)
            if taken.contains(accessor) {
                problems.append("\(name).\(member.property): link accessor \(accessor) collides with another member of \(name)")
            }
            taken.insert(accessor)
        }
    }

    return problems
}

// MARK: - Links.swift

/// Emits Generated/Links.swift: one value type per kind.
func emitLinksFile(operations: [ParsedOperation], schemas: [String: Any]) -> String {
    var lines: [String] = []
    lines.append("// @generated from OpenAPI spec \u{2014} do not edit directly")
    lines.append("import Foundation")
    for kind in linkKinds(operations: operations, schemas: schemas) {
        let actions = operations.filter { $0.linkAction?.kind == kind }.sorted { $0.operationId < $1.operationId }
        let suffix = actions.first?.linkAction?.pathSuffix ?? ""
        let type = linkTypeName(kind)
        lines.append("")
        lines.append("/// A server-provided `\(kind)` link (SPEC §24): the URL exactly as received.")
        lines.append("///")
        lines.append("/// Acted on by \(actions.map { "`\($0.operationId)`" }.joined(separator: ", ")) through their")
        lines.append("/// `ByLink` siblings. Encodes as the bare URL string, so it persists as one.")
        lines.append("public struct \(type): BasecampLink {")
        lines.append("    public static let kind = \"\(kind)\"")
        lines.append("    public static let pathSuffix = \"\(suffix)\"")
        lines.append("")
        lines.append("    /// The link exactly as the server wrote it.")
        lines.append("    public let url: String")
        lines.append("")
        lines.append("    /// Wraps a link string, typically one a model returned and the caller")
        lines.append("    /// persisted. Nothing is checked here: SPEC §24 validation runs when the")
        lines.append("    /// link is acted on.")
        lines.append("    public init(_ url: String) {")
        lines.append("        self.url = url")
        lines.append("    }")
        lines.append("")
        lines.append("    public init(from decoder: any Decoder) throws {")
        lines.append("        url = try decoder.singleValueContainer().decode(String.self)")
        lines.append("    }")
        lines.append("")
        lines.append("    public func encode(to encoder: any Encoder) throws {")
        lines.append("        var container = encoder.singleValueContainer()")
        lines.append("        try container.encode(url)")
        lines.append("    }")
        lines.append("}")
    }
    lines.append("")
    return lines.joined(separator: "\n")
}

// MARK: - Model accessors

/// The typed accessors for a model's x-basecamp-link members, as an extension
/// appended to its file. The String member stays; the accessor wraps it.
func linkAccessorLines(schemaName: String, typeName: String, schemas: [String: Any]) -> [String] {
    let members = linkMembers(schemaName, schemas: schemas)
    guard !members.isEmpty, let schema = schemas[schemaName] as? [String: Any],
          let properties = schema["properties"] as? [String: Any] else { return [] }
    let required = Set(schema["required"] as? [String] ?? [])
    var lines = ["", "extension \(typeName) {"]
    for (i, member) in members.enumerated() {
        guard let ps = properties[member.property] as? [String: Any] else { continue }
        let optional = schemaIsNullable(ps) || !required.contains(member.property)
        let type = linkTypeName(member.kind)
        let stored = toCamelCase(member.property)
        if i > 0 { lines.append("") }
        lines.append("    /// `\(member.property)` as a typed `\(type)` (SPEC §24).")
        if optional {
            lines.append("    public var \(linkAccessorName(member.kind)): \(type)? { \(stored).map(\(type).init) }")
        } else {
            lines.append("    public var \(linkAccessorName(member.kind)): \(type) { \(type)(\(stored)) }")
        }
    }
    lines.append("}")
    return lines
}

// MARK: - Service siblings

/// Whether the link sibling takes the id-addressed method's JSON body as `req`.
private func linkSiblingHasRequest(_ op: ParsedOperation) -> Bool {
    op.bodySchemaRef != nil && !op.bodyProperties.isEmpty && op.bodyContentType == .json
}

/// The link sibling's parameters as (argument name, declaration): the link,
/// unlabelled; the id-addressed method's JSON body, if it has one; then the
/// per-call request options (SPEC §13), last and defaulted exactly as on the
/// id-addressed method, so the call reaches the executor the same way. The
/// class method and its service-protocol requirement (SPEC §18 "Service Test
/// Doubles") are both built from this, so the two cannot drift apart.
func linkSiblingParams(_ op: ParsedOperation) -> [(label: String, decl: String)] {
    guard let action = op.linkAction else { return [] }
    var params: [(label: String, decl: String)] = [("link", "_ link: \(linkTypeName(action.kind))")]
    if linkSiblingHasRequest(op) { params.append(("req", "req: \(requestTypeNameForSchema(op.bodySchemaRef))")) }
    params.append(("requestOptions", "requestOptions: RequestOptions = .init()"))
    return params
}

/// The link sibling of a link-action operation: the id-addressed method's
/// call, with the kind's link value in place of every path parameter (the
/// account id included) and the validated link as the path. request() and
/// requestVoid() pass an absolute same-origin URL through verbatim, so the
/// sibling shares the id method's whole request path: hooks with the same
/// OperationInfo, the per-call request options, the request executor (SPEC
/// §13) and everything it applies (authentication, cache and retry policy
/// keyed by the operation id), error mapping and decoding. Validation runs
/// first, before any hook fires or the executor is reached.
func emitLinkSibling(_ op: ParsedOperation, serviceName: String, schemas: [String: Any]) -> [String] {
    guard let action = op.linkAction else { return [] }
    let returnType = buildReturnType(op, serviceName: serviceName, schemas: schemas)
    let params = linkSiblingParams(op).map(\.decl)
    let info = "OperationInfo(service: \"\(serviceName)\", operation: \"\(op.operationId)\", "
        + "resourceType: \"\(op.resourceType)\", isMutation: \(op.isMutation))"

    var lines: [String] = []
    lines.append("    /// `\(op.operationId)` sent to a server-provided `\(linkTypeName(action.kind))` (SPEC §24).")
    lines.append("    /// The link is validated before any hook fires or the request executor is reached,")
    lines.append("    /// then sent as given, with the call's request options (SPEC §13).")
    lines += explicitClearDocLines(op)
    let signature = "    public func \(linkSiblingName(op))(\(params.joined(separator: ", "))) async throws"
    lines.append(returnType == "Void" ? signature + " {" : signature + " -> \(returnType) {")
    lines.append("        let url = try linkTarget(link)")
    let fill = linkSiblingHasRequest(op) ? explicitClearFill(op) : (lines: [String](), bodyExpr: "req")
    lines += fill.lines
    lines.append(returnType == "Void" ? "        try await requestVoid(" : "        return try await request(")
    lines.append("            \(info),")
    lines.append("            method: \"\(op.httpMethod)\",")
    lines.append("            path: url,")
    if linkSiblingHasRequest(op) { lines.append("            body: \(fill.bodyExpr),") }
    lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\"),")
    lines.append("            requestOptions: requestOptions")
    lines.append("        )")
    lines.append("    }")
    return lines
}
