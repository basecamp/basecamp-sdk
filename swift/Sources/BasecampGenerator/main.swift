import Foundation

// MARK: - CLI

func printError(_ message: String) {
    FileHandle.standardError.write(Data(message.utf8))
}

func usage() -> Never {
    printError("""
        Usage: BasecampGenerator [options]
          --openapi <path>    OpenAPI spec (default: ../openapi.json)
          --behavior <path>   Behavior model (default: ../behavior-model.json)
          --verbs <path>      Generated-verb declaration (default: ../spec/generated-verbs.json)
          --routes <path>     URL resolver route table (default: ../spec/resource-routes.json)
          --output <path>     Output directory (default: Sources/Basecamp/Generated)
          --sources <path>    Library source root the targets are planned over (default:
                              Sources/Basecamp)
          --manifest <path>   Package manifest whose target table to rewrite (repeatable;
                              none by default, so a run into a scratch --output never
                              touches the committed manifests)

        """)
    exit(1)
}

@MainActor
func run() throws {
    let args = CommandLine.arguments
    var openapiPath = "../openapi.json"
    var behaviorPath = "../behavior-model.json"
    var verbsPath = "../spec/generated-verbs.json"
    var routesPath = "../spec/resource-routes.json"
    var outputDir = "Sources/Basecamp/Generated"
    var manifestPaths: [String] = []
    var sourcesDir: String?

    var i = 1
    while i < args.count {
        switch args[i] {
        case "--openapi":
            i += 1
            guard i < args.count else { usage() }
            openapiPath = args[i]
        case "--behavior":
            i += 1
            guard i < args.count else { usage() }
            behaviorPath = args[i]
        case "--verbs":
            i += 1
            guard i < args.count else { usage() }
            verbsPath = args[i]
        case "--routes":
            i += 1
            guard i < args.count else { usage() }
            routesPath = args[i]
        case "--sources":
            i += 1
            guard i < args.count else { usage() }
            sourcesDir = args[i]
        case "--manifest":
            i += 1
            guard i < args.count else { usage() }
            manifestPaths.append(args[i])
        case "--output":
            i += 1
            guard i < args.count else { usage() }
            outputDir = args[i]
        default:
            printError("Unknown argument: \(args[i])\n")
            usage()
        }
        i += 1
    }

    let fm = FileManager.default

    func resolvePath(_ path: String) -> String {
        if path.hasPrefix("/") { return path }
        return fm.currentDirectoryPath + "/" + path
    }

    let resolvedOpenAPI = resolvePath(openapiPath)
    let resolvedBehavior = resolvePath(behaviorPath)
    let resolvedVerbs = resolvePath(verbsPath)
    let resolvedRoutes = resolvePath(routesPath)
    let resolvedOutput = resolvePath(outputDir)

    // MARK: - Load inputs

    guard let openapiData = fm.contents(atPath: resolvedOpenAPI) else {
        printError("Error: OpenAPI file not found: \(resolvedOpenAPI)\n")
        exit(1)
    }

    guard let behaviorData = fm.contents(atPath: resolvedBehavior) else {
        printError("Error: Behavior model not found: \(resolvedBehavior)\n")
        exit(1)
    }

    guard let routesData = fm.contents(atPath: resolvedRoutes) else {
        printError("Error: resource route table not found: \(resolvedRoutes)\n")
        exit(1)
    }
    let resourceRoutesCode: String
    let resourceOriginsCode: String
    do {
        resourceRoutesCode = try emitResourceRoutes(routesData)
        resourceOriginsCode = try emitResourceOrigins(routesData)
    } catch {
        printError("Error: \(error)\n")
        exit(1)
    }

    guard let parsed = try? JSONSerialization.jsonObject(with: openapiData) as? [String: Any] else {
        printError("Error: Failed to parse OpenAPI JSON\n")
        exit(1)
    }
    let spec: [String: Any]
    do {
        spec = try collapseOpenEnums(parsed)
    } catch {
        printError("Error: \(error)\n")
        exit(1)
    }

    // MARK: - Parse

    let (operations, schemas) = parseAllOperations(
        spec: spec, emittableVerbs: loadGeneratedVerbs(path: resolvedVerbs))
    let retryConfigs = try parseBehaviorModel(data: behaviorData)
    let services = groupOperations(operations, schemas: schemas)
    let (discoveredEntitySchemaNames, requestSchemaNames) = collectModelSchemas(
        operations: operations, schemas: schemas)
    let entitySchemaNames = Array(
        Set(discoveredEntitySchemaNames).union(typeAliases.keys.filter { schemas[$0] != nil })
    ).sorted()

    print("Parsed \(operations.count) operations into \(services.count) services")
    print("Found \(entitySchemaNames.count) entity schemas, \(requestSchemaNames.count) request schemas")
    print("Loaded \(retryConfigs.count) retry configurations")

    // MARK: - Render everything, then clean, then write

    // NOTHING IS DELETED UNTIL EVERY FILE'S CONTENT EXISTS.
    //
    // The invariant is not "parse before delete": parsing is only one thing that
    // can refuse, and any code path able to fail after a delete is a data-loss
    // path regardless of what it is called. This generator used to remove
    // Models/ and Services/ and then emit, so a failure anywhere in emission
    // destroyed the committed tree. Rendering into memory first retires the
    // class rather than hoisting one named failure — the same shape
    // rust/generator/src/main.rs uses and the Kotlin generator now uses.

    let modelsDir = resolvedOutput + "/Models"
    let servicesDir = resolvedOutput + "/Services"
    let accessorsDir = resolvedOutput + "/Accessors"
    // The library root every target's sources are relative to (Sources/Basecamp).
    // Generated paths are named relative to it as if --output sat at its
    // Generated/, so a drift check emitting elsewhere plans the same table.
    let sourceRoot = BasecampGenerator.sourceRoot(sources: sourcesDir, resolve: resolvePath)
    let generatedPrefix = "Generated/"
    func relative(_ path: String) -> String { generatedPrefix + String(path.dropFirst(resolvedOutput.count + 1)) }

    // type name -> (absolute path, code), before imports are settled.
    var registry = ModelRegistry()
    func addModel(_ typeName: String, schema: String, _ path: String, _ code: String) {
        do {
            try registry.add(typeName, schema: schema, path: path, code: code)
        } catch {
            // Nothing is deleted or written yet.
            printError("Error: \(error)\n")
            exit(1)
        }
    }

    var entityCount = 0
    var emittedEntities = Set<String>()
    let responseReachable = responseReachableSchemas(operations: operations, schemas: schemas)
    let strictOpenEnums = strictlyOpenEnumComponents(openapiData: openapiData)
    for schemaName in entitySchemaNames {
        let code = emitEntityModel(
            schemaName: schemaName, schemas: schemas,
            typedDates: responseReachable.contains(schemaName), strictOpenEnums: strictOpenEnums)
        if code.isEmpty { continue }
        let typeName = swiftTypeName(schemaName)
        addModel(typeName, schema: schemaName, modelsDir + "/\(typeName).swift", code)
        emittedEntities.insert(schemaName)
        entityCount += 1
    }
    print("Generated \(entityCount) entity models")

    var requestCount = 0
    for schemaName in requestSchemaNames {
        let code = emitRequestModel(schemaName: schemaName, schemas: schemas)
        if code.isEmpty { continue }
        var typeName = schemaName
        if typeName.hasSuffix("Content") {
            typeName = String(typeName.dropLast("Content".count))
        }
        if !typeName.hasSuffix("Request") && !typeName.hasSuffix("Payload") {
            typeName += "Request"
        }
        addModel(typeName, schema: schemaName, modelsDir + "/\(typeName).swift", code)
        requestCount += 1
    }
    print("Generated \(requestCount) request models")

    // Deprecated former names (e.g. CardStep -> Subtask), after every model so
    // a collision with any of them is seen. One this generator cannot place
    // stops the run, as in every other SDK generator, rather than vanishing from
    // the Swift SDK or overwriting another model's file; nothing is deleted yet.
    let deprecated = strictlyDeprecatedComponents(openapiData: openapiData)
    for (alias, target) in deprecatedAliasSchemas(schemas: schemas, deprecated: deprecated) {
        let aliasPath = modelsDir + "/\(alias).swift"
        var problem: String?
        if schemas[target] == nil {
            problem = "target schema does not exist"
        } else if isDeprecatedAlias(target, schemas: schemas, deprecated: deprecated) {
            problem = "target is itself a deprecated alias; point \(alias) at the model directly"
        } else if !isObjectModel(target, schemas: schemas) {
            problem = "target is not an object model"
        } else if !emittedEntities.contains(target) {
            problem = "target model was not emitted (it is not an entity model)"
        } else if registry.models.values.contains(where: { $0.path.lowercased() == aliasPath.lowercased() }) {
            // Case-insensitively: on macOS Answer.swift and answer.swift are one file.
            problem = "\(alias) collides with an existing model"
        }
        if let problem {
            printError("Error: deprecated alias \(alias) -> \(target): \(problem)\n")
            exit(1)
        }
        addModel(alias, schema: alias, aliasPath, emitDeprecatedAliasModel(alias: alias, target: target, schemas: schemas))
        print("Generated deprecated alias \(alias) = \(target)")
    }

    // Page siblings (SPEC section 8, Single-Page Reads) are named after their
    // walking methods; one that would collide is refused here, before any file
    // is rendered or removed.
    let pageProblems = pageSiblingProblems(Array(services.values), schemas: schemas)
    if !pageProblems.isEmpty {
        for problem in pageProblems {
            printError("Error: \(problem)\n")
        }
        exit(1)
    }

    // Server-provided links (SPEC §24): link values, model accessors and
    // service siblings. Anything they cannot render — a sibling name that
    // collides, a kind with two path suffixes, an accessor shadowing a member —
    // is refused here, before any file is removed.
    let linkIssues = linkProblems(operations: operations, services: Array(services.values), schemas: schemas)
    if !linkIssues.isEmpty {
        for problem in linkIssues {
            printError("Error: \(problem)\n")
        }
        exit(1)
    }

    // Explicit clears (SPEC §18): a declared field the request body lacks, or
    // whose type has no clear this generator can spell, is refused by name
    // here, before any file is removed. Rendered as declared, the replace
    // would clear by omission on a server that keeps what a body omits.
    let clearIssues = operations.flatMap(explicitClearProblems)
    if !clearIssues.isEmpty {
        for problem in clearIssues {
            printError("Error: \(problem)\n")
        }
        exit(1)
    }

    var serviceSources: [String: (service: (path: String, code: String), accessor: (path: String, code: String))] = [:]
    for (name, service) in services.sorted(by: { $0.key < $1.key }) {
        serviceSources[name] = (
            (servicesDir + "/\(service.className).swift", emitService(service, schemas: schemas)),
            (accessorsDir + "/AccountClient+\(name).swift",
             emitAccountClientAccessor(serviceName: name, className: service.className)))
        print("Generated \(service.className) (\(service.operations.count) operations)")
    }

    let metadataPath = resolvedOutput + "/Metadata.swift"
    let queryStringPath = resolvedOutput + "/QueryString.swift"
    let exportsPath = resolvedOutput + "/Exports.swift"
    let linksPath = resolvedOutput + "/Links.swift"
    let resourceRoutesPath = resolvedOutput + "/" + resourceRoutesFileName
    let resourceOriginsPath = resolvedOutput + "/" + resourceOriginsFileName
    let queryStringHelper = """
    // @generated from OpenAPI spec \u{2014} do not edit directly
    import Foundation

    /// Builds a URL query string from an array of URLQueryItem, led by `separator`:
    /// `&` after a path whose URI already carries a literal query.
    ///
    /// Percent-encoded, `+` included: URLComponents leaves `+` as it is, and the
    /// server reads that as a space.
    package func queryString(_ items: [URLQueryItem], separator: String = "?") -> String {
        guard !items.isEmpty else { return "" }
        var components = URLComponents()
        components.queryItems = items
        return separator + (components.percentEncodedQuery ?? "").replacingOccurrences(of: "+", with: "%2B")
    }
    """

    // MARK: - Place every source in a target

    // The resolver's route table is generated but placed like a composite's
    // hand-written source: TargetPlan's compositeTargets names it with
    // URLResolution.swift, outside core.
    var handWritten = try handWrittenSources(root: sourceRoot, output: resolvedOutput)
    handWritten[relative(resourceRoutesPath)] = resourceRoutesCode

    let targets: [PlannedTarget]
    do {
        targets = try planTargets(
            models: registry.models.mapValues { (relative($0.path), $0.code) },
            services: serviceSources.mapValues { ((relative($0.service.path), $0.service.code),
                                                  (relative($0.accessor.path), $0.accessor.code)) },
            handWritten: handWritten,
            generatedCore: [relative(metadataPath), relative(queryStringPath), relative(linksPath), relative(resourceOriginsPath)],
            exports: relative(exportsPath))
    } catch {
        printError("Error: \(error)\n")
        exit(1)
    }
    let homes = modelHomes(targets)
    let dependencies = Dictionary(uniqueKeysWithValues: targets.map { ($0.name, $0.dependencies) })

    // path -> content, in emission order. A file outside core imports every
    // target its own target depends on.
    var rendered: [(path: String, code: String)] = []
    for (typeName, model) in registry.models.sorted(by: { $0.key < $1.key }) {
        let home = homes[typeName]!
        rendered.append((model.path, home == coreTargetName ? model.code : importingCore(model.code, modules: dependencies[home]!)))
    }
    for (name, source) in serviceSources.sorted(by: { $0.key < $1.key }) {
        let imports = dependencies[serviceTargetName(name)]!
        rendered.append((source.service.path, importingCore(source.service.code, modules: imports)))
        rendered.append((source.accessor.path, emitAccountClientAccessor(
            serviceName: name, className: services[name]!.className, reexports: imports)))
    }
    // SPEC §13 "Idempotency Keys": the probe sends GetMyProfile as generated,
    // a GET with no path parameter on the account base, or nothing at all.
    guard let probeService = services.values.first(where: { $0.operations.contains { $0.operationId == idempotencyProbeOperationId } }),
          let probeOp = probeService.operations.first(where: { $0.operationId == idempotencyProbeOperationId }),
          probeOp.httpMethod.uppercased() == "GET", probeOp.pathParams.isEmpty
    else {
        printError("Error: \(idempotencyProbeOperationId) must be a generated GET with no path parameter: the idempotency-support probe sends it\n")
        exit(1)
    }
    rendered.append((metadataPath, emitMetadata(configs: retryConfigs, probe: ProbeRequest(serviceName: probeService.name, op: probeOp))))
    rendered.append((linksPath, emitLinksFile(operations: operations, schemas: schemas)))
    rendered.append((queryStringPath, queryStringHelper))
    rendered.append((resourceRoutesPath, resourceRoutesCode))
    rendered.append((resourceOriginsPath, resourceOriginsCode))
    rendered.append((exportsPath, emitUmbrellaExports(targets)))
    let sharedCount = targets.filter { $0.name.hasPrefix(sharedModelsTargetPrefix) }.count
    print("Placed \(registry.models.count) models: \(homes.values.filter { $0 == coreTargetName }.count) in \(coreTargetName), \(homes.values.filter { $0.hasPrefix(sharedModelsTargetPrefix) }.count) in \(sharedCount) shared-models targets, the rest in \(targets.count - 2 - sharedCount) service and composite targets")

    let block = renderManifestBlock(targets)
    var manifests: [(path: String, code: String)] = []
    for manifest in manifestPaths.map(resolvePath) {
        do {
            let current = try String(contentsOfFile: manifest, encoding: .utf8)
            manifests.append((manifest, try replacingManifestBlock(in: current, with: block)))
        } catch {
            printError("Error: \(manifest): \(error)\n")
            exit(1)
        }
    }

    // Everything is rendered. ONLY NOW is anything destroyed.
    for dir in [modelsDir, servicesDir, accessorsDir] where fm.fileExists(atPath: dir) {
        try fm.removeItem(atPath: dir)
    }
    // Retired by the per-target accessors.
    let retiredAccessors = resolvedOutput + "/AccountClient+Services.swift"
    if fm.fileExists(atPath: retiredAccessors) { try fm.removeItem(atPath: retiredAccessors) }
    for dir in [modelsDir, servicesDir, accessorsDir] {
        try fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
    }

    for (path, code) in rendered + manifests {
        try code.write(toFile: path, atomically: true, encoding: .utf8)
    }

    // MARK: - Summary

    let totalOps = services.values.reduce(0) { $0 + $1.operations.count }
    print("\nGenerated \(services.count) services with \(totalOps) operations total")
    print("Output directory: \(resolvedOutput)")
}

try run()
