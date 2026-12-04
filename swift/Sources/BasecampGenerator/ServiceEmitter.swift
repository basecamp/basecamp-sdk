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
    lines.append("public final class \(service.className): BaseService, @unchecked Sendable {")

    for (i, op) in sortedOps.enumerated() {
        if i > 0 { lines.append("") }
        lines.append(contentsOf: emitMethod(op, serviceName: service.name, schemas: schemas))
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

// MARK: - Service Protocol

/// Emits `<Name>ServiceProtocol`: one requirement per generated wire method,
/// the same signature minus default arguments, which a protocol requirement
/// cannot carry.
///
/// Two protocol extensions follow it:
///
///   * Defaulted-argument conveniences (`list(todolistId:)` for
///     `list(todolistId:options:)`), so a caller holding the protocol type
///     writes the same call it writes against the class.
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
        let (paramString, hasOptions, _, _) = buildSignature(op, resourceName: resourceName, serviceName: service.name)
        let returnType = buildReturnType(op, serviceName: service.name, schemas: schemas)
        let returnClause = returnType == "Void" ? "" : " -> \(returnType)"
        let required = paramString.replacingOccurrences(of: "? = nil", with: "?")
        let signature = "func \(op.methodName)(\(required)) async throws\(returnClause)"

        requirements.append("    \(signature)")

        fakes.append("    public \(signature) {")
        fakes.append("        throw NotFakedError(service: \"\(service.className)\", method: \"\(op.methodName)\")")
        fakes.append("    }")

        if hasOptions {
            // `options` is always the last parameter and the only defaulted one.
            let params = buildSignatureParts(op, resourceName: resourceName, serviceName: service.name).params
            let leading = Array(params.dropLast())
            let decl = leading.map(\.decl).joined(separator: ", ")
            let args = (leading.map { "\($0.label): \($0.label)" } + ["options: nil"]).joined(separator: ", ")
            conveniences.append("    public func \(op.methodName)(\(decl)) async throws\(returnClause) {")
            conveniences.append("        \(returnType == "Void" ? "" : "return ")try await \(op.methodName)(\(args))")
            conveniences.append("    }")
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

        let structName = "\(capitalize(op.methodName))\(capitalize(singularize(service.name)))Options"
        guard !generated.contains(structName) else { continue }
        generated.insert(structName)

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
        if (op.hasPagination && op.returnsArray) || isWrappedPaginated {
            lines.append("    public var maxItems: Int?")
        }

        // Memberwise init
        var initParams: [String] = []
        for param in optionalQueryParams {
            let camelName = toCamelCase(param.name)
            initParams.append("\(camelName): \(param.swiftType)? = nil")
        }
        if (op.hasPagination && op.returnsArray) || isWrappedPaginated {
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
        if (op.hasPagination && op.returnsArray) || isWrappedPaginated {
            lines.append("        self.maxItems = maxItems")
        }
        lines.append("    }")
        lines.append("}")
        lines.append("")
    }

    return lines
}

// MARK: - Method Emission

private func emitMethod(_ op: ParsedOperation, serviceName: String, schemas: [String: Any]) -> [String] {
    var lines: [String] = []
    let resourceName = singularize(serviceName)

    // Build method signature
    let (paramString, hasOptions, hasRequest, _) = buildSignature(op, resourceName: resourceName, serviceName: serviceName)
    let returnType = buildReturnType(op, serviceName: serviceName, schemas: schemas)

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

    // Method signature
    if returnType == "Void" {
        lines.append("    public func \(op.methodName)(\(paramString)) async throws {")
    } else {
        lines.append("    public func \(op.methodName)(\(paramString)) async throws -> \(returnType) {")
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
            lines += queryItemAppendLines(q, accessor: toCamelCase(q.name), indent: "        ")
        }
        for q in optionalQueryParams {
            let camelName = toCamelCase(q.name)
            lines.append("        if let \(camelName) = options?.\(camelName) {")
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

    if isWrappedPaginated {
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

        lines.append("        struct Wrapper: Decodable {")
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
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\")")
        lines.append("        ) { (wrapperData: Data, items: ListResult<\(entityName)>) -> \(resultClassName) in")
        lines.append("            let wrapper = try Self.decoder.decode(Wrapper.self, from: wrapperData)")

        // Build result struct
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
        lines.append("            return \(resultClassName)(\(constructorArgs.joined(separator: ", ")))")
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
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\")")
        lines.append("        )")
    } else if op.returnsVoid {
        // Build multipart body inline if needed
        if case .multipartFormData(let fieldName) = op.bodyContentType {
            lines.append(contentsOf: multipartBodyLines(fieldName: fieldName))
        }
        // requestVoid call
        lines.append("        try await requestVoid(")
        lines.append("            OperationInfo(\(opInfoStr)),")
        lines.append("            method: \"\(op.httpMethod)\",")
        if hasQueryItems {
            lines.append("            path: \"\(swiftPath)\" + queryString(queryItems),")
        } else {
            lines.append("            path: \"\(swiftPath)\",")
        }
        if hasRequest {
            lines.append("            body: req,")
        }
        if op.bodyContentType == .octetStream {
            lines.append("            body: data,")
            lines.append("            contentType: contentType,")
        }
        if case .multipartFormData = op.bodyContentType {
            lines.append("            body: multipartBody,")
            lines.append("            contentType: multipartContentType,")
        }
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\")")
        lines.append("        )")
    } else {
        // Build multipart body inline if needed
        if case .multipartFormData(let fieldName) = op.bodyContentType {
            lines.append(contentsOf: multipartBodyLines(fieldName: fieldName))
        }
        // request<T> call
        lines.append("        return try await request(")
        lines.append("            OperationInfo(\(opInfoStr)),")
        lines.append("            method: \"\(op.httpMethod)\",")
        if hasQueryItems {
            lines.append("            path: \"\(swiftPath)\" + queryString(queryItems),")
        } else {
            lines.append("            path: \"\(swiftPath)\",")
        }
        if hasRequest {
            lines.append("            body: req,")
        }
        if op.bodyContentType == .octetStream {
            lines.append("            body: data,")
            lines.append("            contentType: contentType,")
        }
        if case .multipartFormData = op.bodyContentType {
            lines.append("            body: multipartBody,")
            lines.append("            contentType: multipartContentType,")
        }
        lines.append("            retryConfig: Metadata.retryConfig(for: \"\(op.operationId)\")")
        lines.append("        )")
    }

    lines.append("    }")
    return lines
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
    _ op: ParsedOperation, resourceName: String, serviceName: String
) -> (paramString: String, hasOptions: Bool, hasRequest: Bool, optionsName: String) {
    let parts = buildSignatureParts(op, resourceName: resourceName, serviceName: serviceName)
    return (parts.params.map(\.decl).joined(separator: ", "), parts.hasOptions, parts.hasRequest, parts.optionsName)
}

/// The signature's parameters one by one, each as its label and its declaration
/// (with `= nil` on the defaulted `options`), so a caller never re-parses the
/// joined string.
private func buildSignatureParts(
    _ op: ParsedOperation, resourceName: String, serviceName: String
) -> (params: [(label: String, decl: String)], hasOptions: Bool, hasRequest: Bool, optionsName: String) {
    var params: [(label: String, decl: String)] = []
    var hasOptions = false
    var hasRequest = false

    let optionsName = "\(capitalize(op.methodName))\(capitalize(singularize(serviceName)))Options"
    let requestTypeName = requestTypeNameForSchema(op.bodySchemaRef)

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
        params.append((camelName, "\(camelName): \(q.swiftType)"))
    }

    // Optional query params / pagination → options struct
    let optionalQueryParams = op.queryParams.filter { !$0.required }
    let isWrappedPaginated = op.hasPagination && op.paginationKey != nil && !op.returnsArray
    if !optionalQueryParams.isEmpty || (op.hasPagination && op.returnsArray) || isWrappedPaginated {
        params.append(("options", "options: \(optionsName)? = nil"))
        hasOptions = true
    }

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

private func buildReturnType(_ op: ParsedOperation, serviceName: String, schemas: [String: Any]) -> String {
    if op.returnsVoid { return "Void" }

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
                let refName = resolveRef(ref)
                if op.returnsArray && op.hasPagination { return "ListResult<\(refName)>" }
                return op.returnsArray ? "[\(refName)]" : refName
            }
            if (schema["type"] as? String) == "array",
               let items = schema["items"] as? [String: Any],
               let ref = items["$ref"] as? String {
                let refName = resolveRef(ref)
                if op.hasPagination { return "ListResult<\(refName)>" }
                return "[\(refName)]"
            }
        }

        // Last fallback: use schema name directly
        return responseRef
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

        lines.append("public struct \(className): Sendable {")
        for propName in properties.keys.sorted() {
            let camelName = toCamelCase(propName)
            if propName == op.paginationKey {
                lines.append("    public let \(camelName): ListResult<\(entityName)>")
            } else {
                let propType = resolveWrapperPropertyType(propName, schema: schema, schemas: schemas)
                lines.append("    public let \(camelName): \(propType)")
            }
        }
        // Public, so a test double outside the module can return one.
        let initParams = properties.keys.sorted().map { propName -> String in
            let type = propName == op.paginationKey
                ? "ListResult<\(entityName)>"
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
    }

    return lines
}

/// Resolves a wrapper property's Swift type from the response schema.
private func resolveWrapperPropertyType(_ propName: String, schema: [String: Any], schemas: [String: Any]) -> String {
    guard let properties = schema["properties"] as? [String: Any],
          let propSchema = properties[propName] as? [String: Any] else { return "Any" }

    // Direct $ref to a known entity
    if let ref = propSchema["$ref"] as? String {
        let refName = resolveRef(ref)
        if let alias = typeAliases[refName] {
            return alias.name
        }
        return refName
    }

    return schemaToSwiftType(propSchema)
}
