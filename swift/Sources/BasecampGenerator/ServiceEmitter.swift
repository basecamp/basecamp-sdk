import Foundation

// MARK: - Service Emitter

/// Emits a complete service class file for a ServiceDefinition.
func emitService(_ service: ServiceDefinition, schemas: [String: Any]) -> String {
    var lines: [String] = []

    lines.append("// @generated from OpenAPI spec \u{2014} do not edit directly")
    lines.append("import Foundation")
    lines.append("")

    // Options structs for operations with optional query params or pagination
    let optionsStructs = emitOptionsStructs(service)
    if !optionsStructs.isEmpty {
        lines.append(contentsOf: optionsStructs)
        lines.append("")
    }

    // The internal bodies the partial siblings take (SPEC §18, Explicit Clears)
    for op in service.operations.sorted(by: { $0.operationId < $1.operationId }) {
        let partial = partialRequestStructLines(op)
        if !partial.isEmpty {
            lines.append(contentsOf: partial)
            lines.append("")
        }
    }

    // Result structs for wrapped pagination operations
    let resultStructs = emitWrappedResultStructs(service, schemas: schemas)
    if !resultStructs.isEmpty {
        lines.append(contentsOf: resultStructs)
        lines.append("")
    }

    let sortedOps = service.operations.sorted { $0.operationId < $1.operationId }

    // The protocol a caller depends on to swap in a test double, and its two
    // protocol extensions. See emitServiceProtocol.
    lines.append(contentsOf: emitServiceProtocol(service, sortedOps: sortedOps, schemas: schemas))
    lines.append("")

    // Service class
    if service.name == internalService {
        lines.append("/// Service for \(internalService) operations.")
        lines.append("///")
        lines.append("/// \(internalNotice)")
    }
    lines.append("public final class \(service.className): BaseService, @unchecked Sendable {")

    for (i, op) in sortedOps.enumerated() {
        if i > 0 { lines.append("") }
        let method = emitMethod(op, serviceName: service.name, schemas: schemas)
        lines.append(contentsOf: method)
        if op.bodyContentType == .octetStream {
            let overload = requestBodyOverload(method)
            lines.append("")
            lines.append(contentsOf: overload)
            lines.append("")
            lines.append(contentsOf: preparedSibling(overload))
        }
        if hasPageSibling(op) {
            lines.append("")
            lines.append(contentsOf: emitMethod(op, serviceName: service.name, schemas: schemas, pageSibling: true))
        }
        if op.linkAction != nil {
            lines.append("")
            lines.append(contentsOf: emitLinkSibling(op, serviceName: service.name, schemas: schemas))
        }
        if hasPartialSibling(op) {
            lines.append("")
            lines.append(contentsOf: emitMethod(op, serviceName: service.name, schemas: schemas, partialSibling: true))
        }
    }

    lines.append("}")
    lines.append("")

    // The conformance is its own declaration, not part of the class header, so
    // it is one line to find and measure: a conformance record is a live root
    // for the linker, and its witness table references every method below.
    lines.append("extension \(service.className): \(service.protocolName) {}")
    lines.append("")
    return lines.joined(separator: "\n")
}

/// The additive overload of a raw octet-stream upload (SPEC §13 "Bodies"):
/// the same operation taking a `RequestBody` — a file or a stream the SDK
/// never reads into memory, with upload progress — in place of
/// `data: Data, contentType: String` (the body carries its content type).
/// Derived from the emitted `Data` method, so the two cannot drift apart in
/// path, query or metadata.
func requestBodyOverload(_ method: [String]) -> [String] {
    var out: [String] = []
    var index = 0
    while index < method.count {
        let line = method[index]
        if line.hasPrefix("    public func ") {
            precondition(line.contains("data: Data, contentType: String"), "octet-stream signature changed: \(line)")
            out.append("    /// Streams the upload from `body` (a file or a stream, opened once per attempt) and reports its progress.")
            out.append(line.replacingOccurrences(of: "data: Data, contentType: String", with: "body: RequestBody"))
        } else if line == "            body: data,", index + 1 < method.count,
                  method[index + 1] == "            contentType: contentType," {
            out.append("            requestBody: body,")
            index += 1
        } else {
            out.append(line)
        }
        index += 1
    }
    precondition(out.contains("            requestBody: body,"), "octet-stream call shape changed")
    return out
}

// MARK: - Service Protocol

/// Emits `<Name>ServiceProtocol`: one requirement per generated wire method,
/// page siblings, upload overloads and link siblings included, the same signature minus default arguments, which
/// a protocol requirement cannot carry.
///
/// Two protocol extensions follow it:
///
///   * Defaulted-argument conveniences (`list(todolistId:)` for
///     `list(todolistId:options:requestOptions:)`, `listPage(todolistId:continuation:)`
///     for `listPage(todolistId:options:continuation:requestOptions:)`), so a caller
///     holding the protocol type writes the same call it writes against the class.
///   * A body for every requirement that throws `NotFakedError`, constrained to
///     `Self: BasecampFake`. A fake opts in by conforming to the marker and
///     implements only the methods its test reaches; a method added to the spec
///     later lands with a body too, so it never breaks an existing fake. The
///     constraint is what keeps the defaults away from the generated class: it
///     does not conform to `BasecampFake`, so it must witness every requirement
///     itself, and a signature that drifts between the two is a compile error
///     rather than a production call that throws.
private func emitServiceProtocol(
    _ service: ServiceDefinition, sortedOps: [ParsedOperation], schemas: [String: Any]
) -> [String] {
    let resourceName = singularize(service.name)
    var requirements: [String] = []
    var conveniences: [String] = []
    var fakes: [String] = []

    for op in sortedOps {
        appendProtocolMembers(
            op, pageSibling: false, service: service, resourceName: resourceName, schemas: schemas,
            requirements: &requirements, conveniences: &conveniences, fakes: &fakes)
        // A raw upload's RequestBody overload (SPEC §13 "Bodies") is a member
        // too, so a fake can answer the streamed upload as the class does.
        if op.bodyContentType == .octetStream {
            appendProtocolMembers(
                op, pageSibling: false, requestBody: true, service: service, resourceName: resourceName,
                schemas: schemas, requirements: &requirements, conveniences: &conveniences, fakes: &fakes)
        }
        if hasPageSibling(op) {
            appendProtocolMembers(
                op, pageSibling: true, service: service, resourceName: resourceName, schemas: schemas,
                requirements: &requirements, conveniences: &conveniences, fakes: &fakes)
        }
        // A link sibling (SPEC §24) too, so a fake can answer a call by link.
        if op.linkAction != nil {
            appendProtocolMembers(
                op, pageSibling: false, linkSibling: true, service: service, resourceName: resourceName,
                schemas: schemas, requirements: &requirements, conveniences: &conveniences, fakes: &fakes)
        }
    }

    var lines: [String] = []
    lines.append("/// The `\(service.className)` surface as a protocol, for injecting a test double.")
    lines.append("///")
    lines.append("/// Depend on `any \(service.protocolName)` where code should be testable without")
    lines.append("/// HTTP; `AccountClient.\(lowercaseFirst(service.name))` satisfies it. A fake conforms to")
    lines.append("/// `BasecampFake` as well and implements only what its test calls; every other")
    lines.append("/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md")
    lines.append("/// section 18) are not requirements.")
    lines.append("public protocol \(service.protocolName): Sendable {")
    lines.append(contentsOf: requirements)
    lines.append("}")
    if !conveniences.isEmpty {
        lines.append("")
        lines.append("extension \(service.protocolName) {")
        lines.append(contentsOf: conveniences)
        lines.append("}")
    }
    lines.append("")
    lines.append("extension \(service.protocolName) where Self: BasecampFake {")
    lines.append(contentsOf: fakes)
    lines.append("}")
    return lines
}

/// One method's requirement, its `BasecampFake` body, and its conveniences: a
/// walking method, or with `pageSibling` its page sibling (SPEC section 8,
/// "Single-Page Reads"), so a fake can answer a page read too; with
/// `requestBody`, a raw upload's `RequestBody` overload; with `linkSibling`,
/// its link sibling (SPEC §24), whose link parameter is unlabelled.
///
/// Every requirement carries `requestOptions: RequestOptions` last, as the
/// class's method does, so per-call options (SPEC §13) reach a fake too.
///
/// A convenience omits defaulted parameters and passes their defaults (`nil`,
/// or `.init()` for `requestOptions`), one per proper subset of the defaulted
/// ones, so every call the class accepts by leaving defaults out is also a call
/// on the protocol type: `get(todoId:)` for `get(todoId:requestOptions:)`,
/// and `listPage(continuation:)` on `any …Protocol` as on the class.
///
/// Conveniences and fake bodies are `@_alwaysEmitIntoClient`: the compiler
/// copies one into the module that calls it and keeps none in the SDK's. A
/// plain public one stays in every app that links the service, called or not
/// (see `coreTargetName`), and few apps call any: the class has its own
/// defaults, and only a test has a fake.
private func appendProtocolMembers(
    _ op: ParsedOperation, pageSibling: Bool, requestBody: Bool = false, linkSibling: Bool = false,
    service: ServiceDefinition, resourceName: String, schemas: [String: Any],
    requirements: inout [String], conveniences: inout [String], fakes: inout [String]
) {
    var params = linkSibling
        ? linkSiblingParams(op)
        : buildSignatureParts(op, resourceName: resourceName, serviceName: service.name, pageSibling: pageSibling).params
    if requestBody {
        // The overload takes `body: RequestBody` in place of `data:contentType:`.
        guard let data = params.firstIndex(where: { $0.label == "data" }),
              data + 1 < params.count, params[data + 1].label == "contentType" else {
            preconditionFailure("octet-stream signature changed: \(op.operationId)")
        }
        params.replaceSubrange(data...(data + 1), with: [("body", "body: RequestBody")])
    }
    let methodName = linkSibling ? linkSiblingName(op) : pageSibling ? pageSiblingName(op) : op.methodName
    let returnType = pageSibling
        ? buildPageReturnType(op, serviceName: service.name, schemas: schemas)
        : buildReturnType(op, serviceName: service.name, schemas: schemas)
    let returnClause = returnType == "Void" ? "" : " -> \(returnType)"
    // A defaulted parameter is `= nil` (options, continuation) or `= .init()`
    // (requestOptions); the requirement drops the default, and a convenience
    // that omits the parameter passes it.
    let defaults = [" = nil": "nil", " = .init()": ".init()"]
    func defaultSuffix(_ decl: String) -> String? { defaults.keys.first { decl.hasSuffix($0) } }
    let required = params.map { param -> String in
        defaultSuffix(param.decl).map { String(param.decl.dropLast($0.count)) } ?? param.decl
    }
    let signature = "func \(methodName)(\(required.joined(separator: ", "))) async throws\(returnClause)"

    requirements.append("    \(signature)")

    // The error names the exact requirement, so a fake written against the
    // convenience's shape (which compiles, and shadows nothing a caller of the
    // protocol type reaches) learns which signature to implement.
    // An unlabelled parameter (a link sibling's `_ link:`) is `_:` in the
    // selector and passed positionally.
    func unlabelled(_ param: (label: String, decl: String)) -> Bool { param.decl.hasPrefix("_ ") }
    let selector = "\(methodName)(\(params.map { unlabelled($0) ? "_:" : "\($0.label):" }.joined()))"
    fakes.append("    @_alwaysEmitIntoClient public \(signature) {")
    fakes.append("        throw NotFakedError(service: \"\(service.className)\", method: \"\(methodName)\", requirement: \"\(selector)\")")
    fakes.append("    }")

    let defaulted = params.indices.filter { defaultSuffix(params[$0].decl) != nil }
    guard !defaulted.isEmpty else { return }
    // Bit i of `kept` keeps defaulted[i]; all bits set is the requirement itself.
    // Counting up from 0, which omits them all, puts the fewest-argument form first.
    for kept in 0..<((1 << defaulted.count) - 1) {
        let omitted = Set(defaulted.indices.filter { kept & (1 << $0) == 0 }.map { defaulted[$0] })
        let decl = params.indices.filter { !omitted.contains($0) }.map { required[$0] }.joined(separator: ", ")
        let args = params.indices.map { i in
            let value = omitted.contains(i) ? defaults[defaultSuffix(params[i].decl)!]! : params[i].label
            return unlabelled(params[i]) ? value : "\(params[i].label): \(value)"
        }.joined(separator: ", ")
        conveniences.append("    @_alwaysEmitIntoClient public func \(methodName)(\(decl)) async throws\(returnClause) {")
        conveniences.append("        \(returnType == "Void" ? "" : "return ")try await \(methodName)(\(args))")
        conveniences.append("    }")
    }
}

/// The prepared sibling of a raw upload's `RequestBody` overload (SPEC §13
/// "Prepared Requests"): `prepare<Method>`, which builds the same request,
/// authorized, without sending it, for a transfer service such as a
/// background `URLSession`. Derived from the overload, so path, query and
/// metadata cannot drift; retry belongs to whoever sends it, so the retry
/// config line is dropped.
func preparedSibling(_ overload: [String]) -> [String] {
    var out: [String] = []
    for line in overload {
        if line.hasPrefix("    /// ") {
            out.append("    /// Builds this request without sending it, for a transfer service to send (SPEC §13 \"Prepared Requests\").")
        } else if line.hasPrefix("    public func ") {
            let name = line.dropFirst("    public func ".count).prefix { $0 != "(" }
            var signature = line.replacingOccurrences(
                of: "public func \(name)(", with: "public func prepare\(name.prefix(1).uppercased())\(name.dropFirst())(")
            if signature.hasSuffix(" async throws {") {
                signature = String(signature.dropLast(" async throws {".count)) + " async throws -> PreparedRequest<Void> {"
            } else if let arrow = signature.range(of: " async throws -> ", options: .backwards), signature.hasSuffix(" {") {
                let output = signature[arrow.upperBound..<signature.index(signature.endIndex, offsetBy: -2)]
                signature = String(signature[..<arrow.upperBound]) + "PreparedRequest<\(output)> {"
            } else {
                preconditionFailure("octet-stream signature changed: \(line)")
            }
            out.append(signature)
        } else if line == "        try await requestVoid(" {
            out.append("        return try await prepareVoid(")
        } else if line == "        return try await request(" {
            out.append("        return try await prepare(")
        } else if line.hasPrefix("            retryConfig: ") {
            continue
        } else {
            out.append(line)
        }
    }
    precondition(out.contains { $0.contains("try await prepare") }, "octet-stream call shape changed")
    return out
}

// MARK: - Options Structs

private func emitOptionsStructs(_ service: ServiceDefinition) -> [String] {
    var lines: [String] = []
    var generated = Set<String>()

    let sortedOps = service.operations.sorted { $0.operationId < $1.operationId }
    for op in sortedOps {
        let optionalQueryParams = op.queryParams.filter { !$0.required }
        let isWrappedPaginated = op.hasPagination && op.paginationKey != nil && !op.returnsArray
        let needsOptions = !optionalQueryParams.isEmpty || (op.hasPagination && op.returnsArray) || isWrappedPaginated
        guard needsOptions else { continue }

        let structName = optionsStructName(op.methodName, serviceName: service.name)
        guard !generated.contains(structName) else { continue }
        generated.insert(structName)

        let includeMaxItems = (op.hasPagination && op.returnsArray) || isWrappedPaginated
        lines += emitOptionsStruct(structName, optionalQueryParams: optionalQueryParams, includeMaxItems: includeMaxItems)

        // The page sibling takes the same filters minus the item cap (SPEC
        // section 8: a page read takes no cap), so it gets its own struct, and
        // none at all when the cap was the walk's only option.
        if hasPageSibling(op), !optionalQueryParams.isEmpty {
            let pageStructName = optionsStructName(pageSiblingName(op), serviceName: service.name)
            if !generated.contains(pageStructName) {
                generated.insert(pageStructName)
                lines += emitOptionsStruct(pageStructName, optionalQueryParams: optionalQueryParams, includeMaxItems: false)
            }
        }
    }

    return lines
}

/// The options struct name for a method of a service: `ListProjectOptions`,
/// `ListPageProjectOptions`.
func optionsStructName(_ methodName: String, serviceName: String) -> String {
    "\(capitalize(methodName))\(capitalize(singularize(serviceName)))Options"
}

private func emitOptionsStruct(
    _ structName: String, optionalQueryParams: [QueryParam], includeMaxItems: Bool
) -> [String] {
    var lines: [String] = []
    lines.append("public struct \(structName): Sendable {")

    for param in optionalQueryParams {
        let camelName = toCamelCase(param.name)
        // Documentation-only deprecation: `@available(*, deprecated)` would
        // warn on the generator's own init/service reads and Swift has no
        // per-line suppression, so this is a `///` doc comment (surfaced in
        // Xcode QuickHelp), not an availability attribute. See #406.
        // Surface the OpenAPI parameter description as a doc comment so
        // Xcode QuickHelp shows it — the options struct is the only place a
        // caller meets these parameters.
        // A deprecated parameter's description IS its deprecation notice
        // upstream, so emitting both would duplicate the marker (and trip
        // scripts/check-deprecation-parity). Let deprecationDocLines own it.
        if let description = param.description, !description.isEmpty, !param.deprecated {
            // Descriptions wrap across lines in the spec; a raw newline
            // would end the doc comment mid-sentence and leave the rest as
            // code, so collapse to a single line.
            let oneLine = description
                .split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .joined(separator: " ")
            lines.append("    /// \(oneLine)")
        }
        if param.deprecated {
            lines += deprecationDocLines(reason: param.deprecationReason ?? "deprecated", indent: "    ")
        }
        lines.append("    public var \(camelName): \(param.swiftType)?")
    }

    // Add maxItems for paginated operations
    if includeMaxItems {
        lines.append("    public var maxItems: Int?")
    }

    // Memberwise init
    var initParams: [String] = []
    for param in optionalQueryParams {
        let camelName = toCamelCase(param.name)
        initParams.append("\(camelName): \(param.swiftType)? = nil")
    }
    if includeMaxItems {
        initParams.append("maxItems: Int? = nil")
    }

    lines.append("")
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

    for param in optionalQueryParams {
        let camelName = toCamelCase(param.name)
        lines.append("        self.\(camelName) = \(camelName)")
    }
    if includeMaxItems {
        lines.append("        self.maxItems = maxItems")
    }
    lines.append("    }")
    lines.append("}")
    lines.append("")

    return lines
}

// MARK: - Method Emission

private func emitMethod(
    _ op: ParsedOperation, serviceName: String, schemas: [String: Any], pageSibling: Bool = false,
    partialSibling: Bool = false
) -> [String] {
    var lines: [String] = []
    let resourceName = singularize(serviceName)

    // Build method signature
    let (paramString, hasOptions, hasRequest, _) = buildSignature(
        op, resourceName: resourceName, serviceName: serviceName, pageSibling: pageSibling,
        requestType: partialSibling ? partialRequestTypeName(op) : nil)
    let returnType = pageSibling
        ? buildPageReturnType(op, serviceName: serviceName, schemas: schemas)
        : buildReturnType(op, serviceName: serviceName, schemas: schemas)
    let methodName = pageSibling ? pageSiblingName(op) : partialSibling ? partialSiblingName(op) : op.methodName

    if pageSibling {
        lines.append("    /// Reads one page of `\(op.methodName)` in exactly one request (SPEC section 8,")
        lines.append("    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the")
        lines.append("    /// page after it. A non-empty `continuation` wins: this call's filters and")
        lines.append("    /// `page` are ignored and the continuation's own query is sent. A nil or")
        lines.append("    /// empty `continuation` reads the first page. One not on the configured base")
        lines.append("    /// URL's origin, or whose path is not the one this call's path parameters")
        lines.append("    /// build, throws a usage error before any request.")
        let required = op.queryParams.filter { $0.required }.map { "`\(toCamelCase($0.name))`" }
        if !required.isEmpty {
            lines.append("    /// \(required.joined(separator: ", ")) may be nil when a continuation is given: it carries the")
            lines.append("    /// query. Nil with no continuation throws a usage error before any request.")
        }
    }

    if !pageSibling && !partialSibling, !op.description.isEmpty {
        lines.append("    /// \(summaryLine(op.description))")
    }

    // Required query params are emitted directly in the signature (optional ones
    // live on the options struct and carry their own /// marker). A deprecated
    // *required* param therefore needs a method-level `- Parameter` doc note to
    // preserve the all-query-parameter propagation guarantee (documentation
    // only — no @available). See #406.
    for q in op.queryParams where q.required && q.deprecated {
        lines += deprecationDocLines(
            reason: q.deprecationReason ?? "deprecated",
            indent: "    ",
            leader: "- Parameter \(toCamelCase(q.name)): Deprecated: ",
        )
    }

    if op.isInternal {
        lines.append("    ///")
        lines.append("    /// \(internalNotice)")
    }

    if partialSibling {
        lines.append("    /// `\(op.methodName)` sending exactly the members `req` sets: no explicit")
        lines.append("    /// clears and no required member (SPEC §18, Explicit Clears). Basecamp keeps")
        lines.append("    /// what the body leaves out. Internal: the service's composites send through it.")
    } else if !pageSibling, !op.explicitClears.isEmpty {
        lines.append("    ///")
        lines += explicitClearDocLines(op)
    }

    // Method signature
    let access = partialSibling ? "" : "public "
    if returnType == "Void" {
        lines.append("    \(access)func \(methodName)(\(paramString)) async throws {")
    } else {
        lines.append("    \(access)func \(methodName)(\(paramString)) async throws -> \(returnType) {")
    }

    let isPaginated = op.hasPagination && op.returnsArray
    let isWrappedPaginated = op.hasPagination && op.paginationKey != nil && !op.returnsArray

    // A `page` query param rides into PaginationOptions as well as the query
    // string: BaseService needs it to know the caller pinned a single page and
    // must not follow Link headers (SPEC section 8).
    let paginationOptsArg = op.queryParams.contains { !$0.required && $0.name == "page" }
        ? "options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) }"
        : "options.flatMap { PaginationOptions(maxItems: $0.maxItems) }"

    // Build query items for ops with query params
    let optionalQueryParams = op.queryParams.filter { !$0.required }
    let requiredQueryParams = op.queryParams.filter { $0.required }
    let hasQueryItems = !op.queryParams.isEmpty

    // Every flavor of operation reads `queryItems` the same way — plain,
    // array-paginated, and wrapped-paginated call sites all pass it along — so
    // build it whenever the operation has query params at all.
    if hasQueryItems {
        lines.append("        var queryItems: [URLQueryItem] = []")
        for q in requiredQueryParams {
            let camelName = toCamelCase(q.name)
            if pageSibling {
                lines.append("        if let \(camelName) {")
                lines += queryItemAppendLines(q, accessor: camelName, indent: "            ")
                lines.append("        } else if continuation?.isEmpty ?? true {")
                lines.append("            throw BasecampError.usage(message: \"\(camelName) is required unless a continuation is given\", hint: nil)")
                lines.append("        }")
            } else {
                lines += queryItemAppendLines(q, accessor: camelName, indent: "        ")
            }
        }
        for q in optionalQueryParams {
            let camelName = toCamelCase(q.name)
            // A paginated read (walk or page sibling) sends `page` only when it
            // pins one: 0 and negative mean no pin and are not sent (SPEC
            // section 8), so the walk's first request matches the sibling's.
            let pinsPage = (pageSibling || op.hasPagination) && q.name == "page"
            lines.append(pinsPage
                ? "        if let \(camelName) = options?.\(camelName), \(camelName) > 0 {"
                : "        if let \(camelName) = options?.\(camelName) {")
            lines += queryItemAppendLines(q, accessor: camelName, indent: "            ")
            lines.append("        }")
        }
    }

    // Build OperationInfo
    let swiftPath = pathToSwiftInterpolation(
        op.path,
        stringParams: Set(op.pathParams.filter { $0.swiftType == "String" }.map(\.name))
    )
    let projectParam = op.pathParams.first { $0.name == "projectId" || $0.name == "bucketId" }
    let resourceParam = op.pathParams.last { $0.name != "projectId" && $0.name != "bucketId" && ($0.name.hasSuffix("Id") || $0.name == "id") }

    var opInfoParts: [String] = []
    opInfoParts.append("service: \"\(serviceName)\"")
    opInfoParts.append("operation: \"\(op.operationId)\"")
    opInfoParts.append("resourceType: \"\(op.resourceType)\"")
    opInfoParts.append("isMutation: \(op.isMutation)")
    if let pp = projectParam {
        opInfoParts.append("projectId: \(pp.name)")
    }
    if let rp = resourceParam {
        opInfoParts.append("resourceId: \(rp.name)")
    }

    let opInfoStr = opInfoParts.joined(separator: ", ")

    if pageSibling && isWrappedPaginated {
        // requestPageWrapped call: the walk's wrapped shape below, one page.
        let resultClassName = buildWrappedPageResultClassName(op, serviceName: serviceName)
        let entityName = getEntityTypeName(op.responseSchemaRef ?? "", schemas: schemas, paginationKey: op.paginationKey) ?? "Any"
        lines += wrapperStructLines(op, schemas: schemas)
        lines.append("        return try await requestPageWrapped(")
        lines.append("            OperationInfo(\(opInfoStr)),")
        lines.append("            path: \"\(swiftPath)\",")
        lines.append("            itemsKey: \"\(op.paginationKey!)\",")
        if hasQueryItems {
            lines.append("            queryItems: queryItems.isEmpty ? nil : queryItems,")
        }
        lines.append("            continuation: continuation,")
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\"),")
        lines.append("            requestOptions: requestOptions")
        lines.append("        ) { (wrapperData: Data, items: Page<\(entityName)>) -> \(resultClassName) in")
        lines.append("            let wrapper = try Self.decoder.decode(Wrapper.self, from: wrapperData)")
        lines.append("            return \(resultClassName)(\(wrapperConstructorArgs(op, schemas: schemas).joined(separator: ", ")))")
        lines.append("        }")
    } else if pageSibling {
        // requestPage call: the walk's first request, one page, no cap.
        lines.append("        return try await requestPage(")
        lines.append("            OperationInfo(\(opInfoStr)),")
        lines.append("            path: \"\(swiftPath)\",")
        if hasQueryItems {
            lines.append("            queryItems: queryItems.isEmpty ? nil : queryItems,")
        }
        lines.append("            continuation: continuation,")
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\"),")
        lines.append("            requestOptions: requestOptions")
        lines.append("        )")
    } else if isWrappedPaginated {
        // requestPaginatedWrapped call — the items array is decoded per page by
        // the primitive, and the wrapper's remaining members by the trailing
        // closure, which the primitive runs inside its own decode isolation. A
        // malformed wrapper therefore lands on SPEC §6's statusless api_error
        // like every other decode, rather than throwing a raw DecodingError out
        // of this method after the primitive returned (#728). `Wrapper` is
        // declared in the method body rather than inside the closure: local
        // types are a function-body construct in Swift.
        let resultClassName = buildWrappedResultClassName(op, serviceName: serviceName)
        let entityName = getEntityTypeName(op.responseSchemaRef ?? "", schemas: schemas, paginationKey: op.paginationKey) ?? "Any"

        lines += wrapperStructLines(op, schemas: schemas)

        lines.append("        return try await requestPaginatedWrapped(")
        lines.append("            OperationInfo(\(opInfoStr)),")
        lines.append("            path: \"\(swiftPath)\",")
        lines.append("            itemsKey: \"\(op.paginationKey!)\",")
        if hasQueryItems {
            lines.append("            queryItems: queryItems.isEmpty ? nil : queryItems,")
        }
        if hasOptions {
            lines.append("            paginationOpts: \(paginationOptsArg),")
        }
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\"),")
        lines.append("            requestOptions: requestOptions")
        lines.append("        ) { (wrapperData: Data, items: ListResult<\(entityName)>) -> \(resultClassName) in")
        lines.append("            let wrapper = try Self.decoder.decode(Wrapper.self, from: wrapperData)")

        lines.append("            return \(resultClassName)(\(wrapperConstructorArgs(op, schemas: schemas).joined(separator: ", ")))")
        lines.append("        }")
    } else if isPaginated {
        // requestPaginated call
        lines.append("        return try await requestPaginated(")
        lines.append("            OperationInfo(\(opInfoStr)),")
        lines.append("            path: \"\(swiftPath)\",")
        if hasQueryItems {
            lines.append("            queryItems: queryItems.isEmpty ? nil : queryItems,")
        }
        if hasOptions {
            lines.append("            paginationOpts: \(paginationOptsArg),")
        }
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\"),")
        lines.append("            requestOptions: requestOptions")
        lines.append("        )")
    } else if op.returnsVoid {
        // Build multipart body inline if needed
        if case .multipartFormData(let fieldName) = op.bodyContentType {
            lines.append(contentsOf: multipartBodyLines(fieldName: fieldName))
        }
        let fill = hasRequest && !partialSibling ? explicitClearFill(op) : (lines: [String](), bodyExpr: "req")
        lines += fill.lines
        // requestVoid call
        lines.append("        try await requestVoid(")
        lines.append("            OperationInfo(\(opInfoStr)),")
        lines.append("            method: \"\(op.httpMethod)\",")
        if hasQueryItems {
            lines.append("            path: \"\(swiftPath)\" + \(queryStringCall(swiftPath)),")
        } else {
            lines.append("            path: \"\(swiftPath)\",")
        }
        if hasRequest {
            lines.append("            body: \(fill.bodyExpr),")
        }
        if op.bodyContentType == .octetStream {
            lines.append("            body: data,")
            lines.append("            contentType: contentType,")
        }
        if case .multipartFormData = op.bodyContentType {
            lines.append("            body: multipartBody,")
            lines.append("            contentType: multipartContentType,")
        }
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\"),")
        lines.append("            requestOptions: requestOptions")
        lines.append("        )")
    } else {
        // Build multipart body inline if needed
        if case .multipartFormData(let fieldName) = op.bodyContentType {
            lines.append(contentsOf: multipartBodyLines(fieldName: fieldName))
        }
        let fill = hasRequest && !partialSibling ? explicitClearFill(op) : (lines: [String](), bodyExpr: "req")
        lines += fill.lines
        // request<T> call
        lines.append("        return try await \(op.mayBeEmpty ? "requestIfAny" : "request")(")
        lines.append("            OperationInfo(\(opInfoStr)),")
        lines.append("            method: \"\(op.httpMethod)\",")
        if hasQueryItems {
            lines.append("            path: \"\(swiftPath)\" + \(queryStringCall(swiftPath)),")
        } else {
            lines.append("            path: \"\(swiftPath)\",")
        }
        if hasRequest {
            lines.append("            body: \(fill.bodyExpr),")
        }
        if op.bodyContentType == .octetStream {
            lines.append("            body: data,")
            lines.append("            contentType: contentType,")
        }
        if case .multipartFormData = op.bodyContentType {
            lines.append("            body: multipartBody,")
            lines.append("            contentType: multipartContentType,")
        }
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\"),")
        lines.append("            requestOptions: requestOptions")
        lines.append("        )")
    }

    lines.append("    }")
    return lines
}

/// The local `Wrapper` a wrapped list method decodes the non-paginated members
/// of its response into. Declared in the method body rather than inside the
/// closure: local types are a function-body construct in Swift.
private func wrapperStructLines(_ op: ParsedOperation, schemas: [String: Any]) -> [String] {
    var lines = ["        struct Wrapper: Decodable {"]
    if let responseRef = op.responseSchemaRef,
       let schema = schemas[responseRef] as? [String: Any],
       let properties = schema["properties"] as? [String: Any] {
        for propName in properties.keys.sorted() {
            if propName == op.paginationKey { continue }
            let propType = resolveWrapperPropertyType(propName, schema: schema, schemas: schemas)
            lines.append("            let \(toCamelCase(propName)): \(propType)")
        }
    }
    lines.append("        }")
    return lines
}

/// The result struct's memberwise arguments: the paginated member from
/// `items`, every other member from the decoded `wrapper`.
private func wrapperConstructorArgs(_ op: ParsedOperation, schemas: [String: Any]) -> [String] {
    var constructorArgs: [String] = []
    if let responseRef = op.responseSchemaRef,
       let schema = schemas[responseRef] as? [String: Any],
       let properties = schema["properties"] as? [String: Any] {
        for propName in properties.keys.sorted() {
            let camelName = toCamelCase(propName)
            if propName == op.paginationKey {
                constructorArgs.append("\(camelName): items")
            } else {
                constructorArgs.append("\(camelName): wrapper.\(camelName)")
            }
        }
    }
    return constructorArgs
}

/// Generates inline multipart/form-data body construction code.
/// Sanitizes filename and contentType to prevent CRLF header injection.
private func multipartBodyLines(fieldName: String) -> [String] {
    return [
        "        let boundary = UUID().uuidString",
        "        let multipartContentType = \"multipart/form-data; boundary=\\(boundary)\"",
        "        // Sanitize user-provided values to prevent CRLF injection / quote breakout",
        "        let safeFilename = filename.replacingOccurrences(of: \"\\r\", with: \"\").replacingOccurrences(of: \"\\n\", with: \"\").replacingOccurrences(of: \"\\\\\", with: \"\\\\\\\\\").replacingOccurrences(of: \"\\\"\", with: \"\\\\\\\"\")",
        "        let safeContentType = contentType.replacingOccurrences(of: \"\\r\", with: \"\").replacingOccurrences(of: \"\\n\", with: \"\")",
        "        var body = Data()",
        "        body.append(contentsOf: \"--\\(boundary)\\r\\n\".utf8)",
        "        body.append(contentsOf: \"Content-Disposition: form-data; name=\\\"\(fieldName)\\\"; filename=\\\"\\(safeFilename)\\\"\\r\\n\".utf8)",
        "        body.append(contentsOf: \"Content-Type: \\(safeContentType)\\r\\n\\r\\n\".utf8)",
        "        body.append(data)",
        "        body.append(contentsOf: \"\\r\\n--\\(boundary)--\\r\\n\".utf8)",
        "        let multipartBody = body",
    ]
}

// MARK: - Signature Building

private func buildSignature(
    _ op: ParsedOperation, resourceName: String, serviceName: String, pageSibling: Bool = false,
    requestType: String? = nil
) -> (paramString: String, hasOptions: Bool, hasRequest: Bool, optionsName: String) {
    let parts = buildSignatureParts(
        op, resourceName: resourceName, serviceName: serviceName, pageSibling: pageSibling, requestType: requestType)
    return (parts.params.map(\.decl).joined(separator: ", "), parts.hasOptions, parts.hasRequest, parts.optionsName)
}

/// The signature's parameters one by one, each as its label and its declaration
/// (with `= nil` on each defaulted one: `options`, and in a page sibling also
/// `continuation` and the walk-required query parameters), so a caller never
/// re-parses the joined string.
private func buildSignatureParts(
    _ op: ParsedOperation, resourceName: String, serviceName: String, pageSibling: Bool = false,
    requestType: String? = nil
) -> (params: [(label: String, decl: String)], hasOptions: Bool, hasRequest: Bool, optionsName: String) {
    var params: [(label: String, decl: String)] = []
    var hasOptions = false
    var hasRequest = false

    let optionsName = optionsStructName(
        pageSibling ? pageSiblingName(op) : op.methodName, serviceName: serviceName)
    let requestTypeName = requestType ?? requestTypeNameForSchema(op.bodySchemaRef)

    // Path params
    for p in op.pathParams {
        params.append((p.name, "\(p.name): \(p.swiftType)"))
    }

    // Body params (JSON)
    if op.bodySchemaRef != nil && !op.bodyProperties.isEmpty && op.bodyContentType == .json {
        params.append(("req", "req: \(requestTypeName)"))
        hasRequest = true
    }

    // Binary upload
    if op.bodyContentType == .octetStream {
        params.append(("data", "data: Data"))
        params.append(("contentType", "contentType: String"))
    }

    // Multipart form-data upload
    if case .multipartFormData = op.bodyContentType {
        params.append(("data", "data: Data"))
        params.append(("filename", "filename: String"))
        params.append(("contentType", "contentType: String"))
    }

    // Required query params
    let requiredQueryParams = op.queryParams.filter { $0.required }
    for q in requiredQueryParams {
        let camelName = toCamelCase(q.name)
        // In a page sibling a walk-required query parameter is optional: a
        // continuation carries the query (SPEC section 8, steps 1 and 2d).
        params.append(pageSibling
            ? (camelName, "\(camelName): \(q.swiftType)? = nil")
            : (camelName, "\(camelName): \(q.swiftType)"))
    }

    // Optional query params / pagination → options struct
    let optionalQueryParams = op.queryParams.filter { !$0.required }
    let isWrappedPaginated = op.hasPagination && op.paginationKey != nil && !op.returnsArray
    if pageSibling {
        // The walk's filters without its item cap, then the continuation.
        if !optionalQueryParams.isEmpty {
            params.append(("options", "options: \(optionsName)? = nil"))
            hasOptions = true
        }
        params.append(("continuation", "continuation: String? = nil"))
    } else if !optionalQueryParams.isEmpty || (op.hasPagination && op.returnsArray) || isWrappedPaginated {
        params.append(("options", "options: \(optionsName)? = nil"))
        hasOptions = true
    }

    // Per-call request options (SPEC §13), always last and always defaulted,
    // threaded unread to the BaseService primitive: a page sibling's too, so
    // a page read carries them exactly as its walk does.
    params.append(("requestOptions", "requestOptions: RequestOptions = .init()"))

    return (params, hasOptions, hasRequest, optionsName)
}

/// Derives a clean request type name from a schema ref.
func requestTypeNameForSchema(_ schemaRef: String?) -> String {
    guard let ref = schemaRef else { return "Void" }
    var name = ref
    if name.hasSuffix("Content") {
        name = String(name.dropLast("Content".count))
    }
    if !name.hasSuffix("Request") && !name.hasSuffix("Payload") {
        name += "Request"
    }
    return name
}

func buildReturnType(_ op: ParsedOperation, serviceName: String, schemas: [String: Any]) -> String {
    if op.returnsVoid { return "Void" }
    if op.mayBeEmpty {
        var answered = op
        answered.mayBeEmpty = false
        return buildReturnType(answered, serviceName: serviceName, schemas: schemas) + "?"
    }

    // Wrapped pagination returns a result struct
    if op.hasPagination && op.paginationKey != nil && !op.returnsArray {
        return buildWrappedResultClassName(op, serviceName: serviceName)
    }

    if let responseRef = op.responseSchemaRef {
        let entityName = getEntityTypeName(responseRef, schemas: schemas, paginationKey: op.paginationKey)
        if let name = entityName {
            if op.returnsArray && op.hasPagination { return "ListResult<\(name)>" }
            return op.returnsArray ? "[\(name)]" : name
        }

        // Fallback: resolve through the response content schema
        if let schema = schemas[responseRef] as? [String: Any] {
            if let ref = schema["$ref"] as? String {
                let refName = swiftTypeName(resolveRef(ref))
                if op.returnsArray && op.hasPagination { return "ListResult<\(refName)>" }
                return op.returnsArray ? "[\(refName)]" : refName
            }
            if (schema["type"] as? String) == "array",
               let items = schema["items"] as? [String: Any],
               let ref = items["$ref"] as? String {
                let refName = swiftTypeName(resolveRef(ref))
                if op.hasPagination { return "ListResult<\(refName)>" }
                return "[\(refName)]"
            }
        }

        // Last fallback: use schema name directly
        return swiftTypeName(responseRef)
    }

    return "Void"
}

private func resolveReturnEntityType(_ op: ParsedOperation, serviceName: String, schemas: [String: Any]) -> String {
    if let responseRef = op.responseSchemaRef,
       let entityName = getEntityTypeName(responseRef, schemas: schemas) {
        return entityName
    }
    return "Any"
}

// MARK: - Wrapped Pagination Helpers

/// Builds a result class name for wrapped pagination.
/// E.g., "GetPersonProgress" → "PersonProgressResult"
private func buildWrappedResultClassName(_ op: ParsedOperation, serviceName: String) -> String {
    var base = op.operationId
    if base.hasPrefix("Get") { base = String(base.dropFirst(3)) }
    else if base.hasPrefix("List") { base = String(base.dropFirst(4)) }
    return "\(base)Result"
}

/// Generates result structs for wrapped pagination operations.
private func emitWrappedResultStructs(_ service: ServiceDefinition, schemas: [String: Any]) -> [String] {
    var lines: [String] = []
    let sortedOps = service.operations.sorted { $0.operationId < $1.operationId }

    for op in sortedOps {
        let isWrappedPaginated = op.hasPagination && op.paginationKey != nil && !op.returnsArray
        guard isWrappedPaginated else { continue }
        guard let responseRef = op.responseSchemaRef,
              let schema = schemas[responseRef] as? [String: Any],
              let properties = schema["properties"] as? [String: Any] else { continue }

        let className = buildWrappedResultClassName(op, serviceName: service.name)
        let entityName = getEntityTypeName(responseRef, schemas: schemas, paginationKey: op.paginationKey) ?? "Any"

        lines += wrappedResultStruct(
            className, op: op, schema: schema, properties: properties, schemas: schemas,
            itemsType: "ListResult<\(entityName)>")

        // The page sibling's result: the same wrapper, its paginated member one
        // Page of this response's items instead of the walk's ListResult.
        lines.append("/// One page of `\(className)`'s paginated member, with the wrapper")
        lines.append("/// fields from the same response (SPEC section 8, Single-Page Reads).")
        lines += wrappedResultStruct(
            buildWrappedPageResultClassName(op, serviceName: service.name),
            op: op, schema: schema, properties: properties, schemas: schemas,
            itemsType: "Page<\(entityName)>")
    }

    return lines
}

private func wrappedResultStruct(
    _ className: String, op: ParsedOperation, schema: [String: Any], properties: [String: Any],
    schemas: [String: Any], itemsType: String
) -> [String] {
    var lines = ["public struct \(className): Sendable {"]
    for propName in properties.keys.sorted() {
        let camelName = toCamelCase(propName)
        if propName == op.paginationKey {
            lines.append("    public let \(camelName): \(itemsType)")
        } else {
            let propType = resolveWrapperPropertyType(propName, schema: schema, schemas: schemas)
            lines.append("    public let \(camelName): \(propType)")
        }
    }
    // Public, so a test double outside the module can return one.
    let initParams = properties.keys.sorted().map { propName -> String in
        let type = propName == op.paginationKey
            ? itemsType
            : resolveWrapperPropertyType(propName, schema: schema, schemas: schemas)
        return "\(toCamelCase(propName)): \(type)"
    }
    lines.append("")
    lines.append("    public init(\(initParams.joined(separator: ", "))) {")
    for propName in properties.keys.sorted() {
        let camelName = toCamelCase(propName)
        lines.append("        self.\(camelName) = \(camelName)")
    }
    lines.append("    }")
    lines.append("}")
    lines.append("")
    return lines
}

/// Resolves a wrapper property's Swift type from the response schema.
private func resolveWrapperPropertyType(_ propName: String, schema: [String: Any], schemas: [String: Any]) -> String {
    guard let properties = schema["properties"] as? [String: Any],
          let propSchema = properties[propName] as? [String: Any] else { return "Any" }

    // Direct $ref to a known entity
    if let ref = propSchema["$ref"] as? String {
        return swiftTypeName(resolveRef(ref))
    }

    return schemaToSwiftType(propSchema)
}

// MARK: - Page Siblings

/// Whether an operation gets a single-page sibling (SPEC section 8,
/// "Single-Page Reads"): every link-paginated operation whose walk this
/// generator emits, bare-array or wrapped. Cursor-style operations never have
/// `hasPagination` set, so they get none.
func hasPageSibling(_ op: ParsedOperation) -> Bool {
    op.hasPagination && (op.returnsArray || op.paginationKey != nil)
}

/// The page sibling's name: the walking method's name with `Page` appended
/// (`list` -> `listPage`, `personProgress` -> `personProgressPage`).
func pageSiblingName(_ op: ParsedOperation) -> String {
    op.methodName + "Page"
}

/// "GetPersonProgress" -> "PersonProgressPageResult".
private func buildWrappedPageResultClassName(_ op: ParsedOperation, serviceName: String) -> String {
    let walk = buildWrappedResultClassName(op, serviceName: serviceName)
    return String(walk.dropLast("Result".count)) + "PageResult"
}

private func buildPageReturnType(_ op: ParsedOperation, serviceName: String, schemas: [String: Any]) -> String {
    if op.paginationKey != nil && !op.returnsArray {
        return buildWrappedPageResultClassName(op, serviceName: serviceName)
    }
    let walk = buildReturnType(op, serviceName: serviceName, schemas: schemas)
    let prefix = "ListResult<"
    guard walk.hasPrefix(prefix) else {
        // pageSiblingProblems refuses this before anything is rendered; this
        // is the backstop for a caller that skipped it.
        fatalError("\(op.operationId): page sibling of a walk returning \(walk), not a ListResult")
    }
    return "Page<" + walk.dropFirst(prefix.count)
}

/// Every reason the page siblings of these services cannot be emitted, as
/// messages naming the operation. Empty means every sibling has a name and
/// types of its own.
///
/// A sibling is named after its walking method, so a service that already has
/// a method called `listPage` (or a module that already has the sibling's
/// options or result type) would otherwise get an overload or a redeclaration:
/// the first silently changes what `listPage(...)` calls, the second fails
/// far from the cause. The generator refuses both by name before rendering
/// anything, so a refusal leaves the committed tree untouched.
func pageSiblingProblems(_ services: [ServiceDefinition], schemas: [String: Any]) -> [String] {
    var problems: [String] = []
    let sortedServices = services.sorted { $0.name < $1.name }

    // Module-level type names the walking methods already claim.
    var typeOwners: [String: String] = [:]
    for service in sortedServices {
        for op in service.operations {
            let optionalQueryParams = op.queryParams.filter { !$0.required }
            let isWrapped = op.hasPagination && op.paginationKey != nil && !op.returnsArray
            if !optionalQueryParams.isEmpty || (op.hasPagination && op.returnsArray) || isWrapped {
                typeOwners[optionsStructName(op.methodName, serviceName: service.name)] = op.operationId
            }
            if isWrapped {
                typeOwners[buildWrappedResultClassName(op, serviceName: service.name)] = op.operationId
            }
        }
    }

    for service in sortedServices {
        let methodNames = Set(service.operations.map(\.methodName))
        var siblingNames: [String: String] = [:]
        for op in service.operations.sorted(by: { $0.operationId < $1.operationId }) where op.hasPagination {
            guard hasPageSibling(op) else {
                problems.append(
                    "\(op.operationId): link-paginated but neither a bare array nor a keyed wrapper, so there is no walk to give a page sibling")
                continue
            }
            let name = pageSiblingName(op)
            if methodNames.contains(name) {
                problems.append(
                    "\(op.operationId): page sibling \(service.className).\(name) collides with an existing method of the same name")
            }
            if let other = siblingNames[name] {
                problems.append(
                    "\(op.operationId): page sibling \(service.className).\(name) collides with the page sibling of \(other)")
            }
            siblingNames[name] = op.operationId

            var siblingTypes: [String] = []
            if op.queryParams.contains(where: { !$0.required }) {
                siblingTypes.append(optionsStructName(name, serviceName: service.name))
            }
            if op.paginationKey != nil && !op.returnsArray {
                siblingTypes.append(buildWrappedPageResultClassName(op, serviceName: service.name))
            } else {
                let walk = buildReturnType(op, serviceName: service.name, schemas: schemas)
                if !walk.hasPrefix("ListResult<") {
                    problems.append(
                        "\(op.operationId): page sibling needs a walk returning ListResult, got \(walk)")
                }
            }
            for typeName in siblingTypes {
                if let owner = typeOwners[typeName] {
                    problems.append(
                        "\(op.operationId): page sibling type \(typeName) collides with the one \(owner) already declares")
                } else {
                    typeOwners[typeName] = op.operationId
                }
            }
        }
    }
    return problems
}

/// The call that appends an operation's query items to its path. A path whose
/// URI already carries a literal query (UngroupTodolistGroup's `?ungroup=true`)
/// joins them with `&`: a second `?` would make them part of the literal's value.
func queryStringCall(_ swiftPath: String) -> String {
    swiftPath.contains("?") ? "queryString(queryItems, separator: \"&\")" : "queryString(queryItems)"
}
