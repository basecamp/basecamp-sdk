import Foundation

// MARK: - Swift-only type names

/// Schemas whose name, as a Swift type, collides with a Foundation type an app
/// is bound to import beside the SDK. `Calendar` and `Notification` both did:
/// with `import Foundation` and `import Basecamp` in one file, every bare
/// `Calendar` was "ambiguous for type lookup". Only the Swift name changes; the
/// spec and every other SDK keep the schema name. The umbrella module carries
/// the old spellings as unavailable aliases with a rename fix-it (Umbrella.swift).
let swiftRenames: [String: String] = [
    "Calendar": "BasecampCalendar",
    "Notification": "BasecampNotification",
]

/// The Swift type name for a schema: its `typeAliases` entry, else its
/// Swift-only rename, else the schema name itself.
func swiftTypeName(_ schemaName: String) -> String {
    typeAliases[schemaName]?.name ?? swiftRenames[schemaName] ?? schemaName
}

// MARK: - Targets

/// The library is split into SwiftPM targets so that an app links only what it
/// uses. Swift keeps every public symbol of a linked module (they are emitted
/// `no_dead_strip`) and the type and conformance records hold every model's
/// Codable witnesses, so dead stripping recovers almost nothing inside a
/// module: a target costs its whole contents, and the target split is the size.
///
/// - `BasecampSDKCore`: the client, transport, errors, pagination, BaseService,
///   every hand-written source not claimed below, the models a core source
///   names (and what they name), and the models no service reaches that name
///   nothing outside core.
/// - `BasecampShared<Root>`: one per set of services that reach the same
///   models, holding the models two or more services reach. Core holds none
///   of them, so an app links a shared model only when it links a service that
///   returns it.
/// - `Basecamp<Service>`: one per service: the service, its options, its
///   `AccountClient` accessor, re-exporting core and every shared target its
///   models live in, and the models only that service reaches.
/// - The composites in `compositeTargets`, which call more than one service.
/// - `Basecamp`: the umbrella, re-exporting all of them.
///
/// Every target's sources stay under `Sources/Basecamp`; the manifests name
/// each target's files, and this generator writes that table into both.
let coreTargetName = "BasecampSDKCore"
let umbrellaTargetName = "Basecamp"

func serviceTargetName(_ serviceName: String) -> String { "Basecamp\(serviceName)" }

/// A shared-models target: the models two or more services reach, named for
/// the model the rest of the target hangs off.
let sharedModelsTargetPrefix = "BasecampShared"
func sharedModelsTargetName(_ rootModel: String) -> String { sharedModelsTargetPrefix + rootModel }

/// Hand-written sources that belong to one service's target. A composite that
/// calls only its own service goes here; one that calls another service goes
/// in `compositeTargets`, or linking the one service would link the other.
let serviceHandWrittenSources: [String: [String]] = [
    "Attachments": ["AttachmentsServiceExtensions.swift"],
    "Cards": ["CardsServiceExtensions.swift"],
    "Documents": ["DocumentsServiceExtensions.swift"],
    "Recordings": ["FilingWait.swift"],
    "Reports": ["ReportsServiceExtensions.swift"],
    "Schedules": ["SchedulesServiceExtensions.swift"],
    "Todolists": ["TodolistsServiceExtensions.swift"],
    "Todos": ["TodosServiceExtensions.swift"],
    "Uploads": ["UploadsServiceExtensions.swift"],
]

/// Service targets that build on another service's target, so a model both
/// reach lives with its owner instead of in BasecampSDKCore, which every app links.
/// The dependent target imports (and its accessor re-exports) the owner, so
/// linking the dependent links the owner too: Projects' home read names the
/// Folders it lists, and Internal's navigation reads name MyAssignments' and
/// Pings' models. Keyed by dependent; the graph must have no cycle.
let serviceDependencies: [String: [String]] = [
    "Internal": ["MyAssignments", "Pings"],
    "Projects": ["Folders"],
]

/// Hand-written targets over more than one service. `dependencies` names the
/// targets a source needs beyond what the scan finds: the scan adds every
/// service whose class or accessor the sources name.
let compositeTargets: [(name: String, sources: [String], dependencies: [String])] = [
    // Mention markup and the comment composites that look people up first.
    ("BasecampMentions", ["CommentsServiceExtensions.swift", "Mentions.swift", "RubyMarshal.swift"], []),
    // RecordingsService.summarize routes to each recording type's typed read.
    ("BasecampRecordingSummaries", ["CampfireIndex.swift", "RecordingsServiceExtensions.swift"], ["BasecampMentions"]),
    // The URL resolver (SPEC §25) and its generated route table: core alone, so
    // a deep-link router links no service it does not read.
    (urlResolutionTargetName, ["Generated/" + resourceRoutesFileName, "URLResolution.swift"], []),
]

/// Composites held to BasecampSDKCore alone, as core is: the URL resolver, so
/// a deep-link router links no service it does not read (SPEC §25). Their scan
/// reads no member access, since the route table's `.gauges` or
/// `.myAssignments` is a ResourceKind case and not that service's accessor,
/// and naming a service's class or a model outside core is refused rather
/// than turned into a dependency.
let coreOnlyComposites: Set<String> = [urlResolutionTargetName]

/// Hand-written sources of the umbrella module.
let umbrellaHandWrittenSources = ["Umbrella.swift"]

struct PlannedTarget: Equatable {
    let name: String
    var sources: [String]
    var dependencies: [String]
    /// Published as a library product. A shared-models target is not: its
    /// name and contents follow which services return its models, so a
    /// product naming it would break whenever a model moves. Each service
    /// product re-exports the shared targets it needs.
    var isProduct = true
}

struct TargetPlanError: Error, CustomStringConvertible {
    let description: String
}

/// Swift source with comments and string-literal text blanked, keeping the code
/// inside interpolations, so a scan sees only code.
///
/// One left-to-right pass, because the order matters: `"https://x"` is a
/// string, not a comment, and `"\(Model.self)"` names Model. Handles nested
/// block comments, multi-line and raw (`#"…"#`) strings and nested
/// interpolations. A miss here under-counts references, which the build then
/// catches as a missing import; an over-count only costs size.
func codeOnly(_ source: String) -> String {
    var scanner = CodeScanner(Array(source.unicodeScalars))
    scanner.code(inInterpolation: false)
    return String(scanner.out)
}

private struct CodeScanner {
    let chars: [Unicode.Scalar]
    var i = 0
    var out = String.UnicodeScalarView()

    init(_ chars: [Unicode.Scalar]) { self.chars = chars }

    func at(_ s: String, _ j: Int) -> Bool {
        var k = j
        for u in s.unicodeScalars {
            guard k < chars.count, chars[k] == u else { return false }
            k += 1
        }
        return true
    }

    /// Code up to the end, or inside an interpolation up to its closing paren.
    mutating func code(inInterpolation: Bool) {
        var depth = 0
        while i < chars.count {
            let c = chars[i]
            if at("//", i) {
                while i < chars.count, chars[i] != "\n" { i += 1 }
                out.append(" ")
            } else if at("/*", i) {
                var nesting = 0
                repeat {
                    if at("/*", i) { nesting += 1; i += 2 } else if at("*/", i) { nesting -= 1; i += 2 } else { i += 1 }
                } while nesting > 0 && i < chars.count
                out.append(" ")
            } else if c == "#" || c == "\"" {
                var j = i
                while j < chars.count, chars[j] == "#" { j += 1 }
                if j < chars.count, chars[j] == "\"" {
                    let hashes = j - i
                    i = j
                    string(hashes: hashes)
                    out.append(" ")
                } else {
                    out.append(c)
                    i += 1
                }
            } else {
                if inInterpolation {
                    if c == "(" {
                        depth += 1
                    } else if c == ")" {
                        if depth == 0 { i += 1; return }
                        depth -= 1
                    }
                }
                out.append(c)
                i += 1
            }
        }
    }

    /// A string literal from its opening quote; only interpolations are kept.
    mutating func string(hashes: Int) {
        // """ opens a multi-line string only when nothing but whitespace follows
        // it on its line; `#"""#` is a one-line raw string holding a quote.
        var multiLine = at("\"\"\"", i)
        if multiLine {
            var j = i + 3
            while j < chars.count, chars[j] == " " || chars[j] == "\t" { j += 1 }
            multiLine = j == chars.count || chars[j] == "\n" || chars[j] == "\r"
        }
        i += multiLine ? 3 : 1
        let close = (multiLine ? "\"\"\"" : "\"") + String(repeating: "#", count: hashes)
        let escape = "\\" + String(repeating: "#", count: hashes)
        while i < chars.count {
            if at(close, i) {
                i += close.unicodeScalars.count
                return
            }
            if at(escape, i) {
                i += escape.unicodeScalars.count
                if i < chars.count, chars[i] == "(" {
                    i += 1
                    out.append(" ")
                    code(inInterpolation: true)
                    out.append(" ")
                } else if i < chars.count {
                    i += 1
                }
            } else if !multiLine, chars[i] == "\n" {
                return
            } else {
                i += 1
            }
        }
    }
}

/// The library source root the targets are planned over: `--sources`, or
/// Sources/Basecamp beside `--output`'s own default. Never derived from
/// `--output`: a scratch output's parent (`/tmp`, say) is not a source tree.
func sourceRoot(sources: String?, resolve: (String) -> String) -> String {
    resolve(sources ?? "Sources/Basecamp")
}

/// Hand-written sources under `root`, by path relative to it: every `.swift`
/// file outside Generated/ and outside `output` when that sits inside the root
/// (generated files are planned from what this run renders, not from disk).
func handWrittenSources(root: String, output: String) throws -> [String: String] {
    // Symlinks resolved on both sides: on macOS /tmp is /private/tmp, and an
    // output named one way inside a root named the other must still be seen.
    let rootURL = URL(fileURLWithPath: root).resolvingSymlinksInPath().standardizedFileURL
    let outputPath = URL(fileURLWithPath: output).resolvingSymlinksInPath().standardizedFileURL.path
    let outputPrefix: String? = outputPath.hasPrefix(rootURL.path + "/")
        ? String(outputPath.dropFirst(rootURL.path.count + 1)) + "/" : nil
    var found: [String: String] = [:]
    if let walker = FileManager.default.enumerator(atPath: rootURL.path) {
        for case let path as String in walker where path.hasSuffix(".swift") {
            if path.hasPrefix("Generated/") || outputPrefix.map(path.hasPrefix) == true { continue }
            found[path] = try String(contentsOfFile: rootURL.path + "/" + path, encoding: .utf8)
        }
    }
    return found
}

/// Generated models by Swift type name. Two schemas that emit one Swift name
/// (a `BasecampCalendar` schema beside `Calendar`, which the rename maps
/// there) are refused: keyed by name, the later would silently replace the
/// earlier, and every operation returning either would decode as the survivor.
/// Paths are compared case-insensitively, since on macOS `Answer.swift` and
/// `answer.swift` are one file.
struct ModelRegistry {
    private(set) var models: [String: (path: String, code: String)] = [:]
    private var owners: [String: (typeName: String, schema: String)] = [:]   // lowercased path -> first claim

    mutating func add(_ typeName: String, schema: String, path: String, code: String) throws {
        if let first = owners[path.lowercased()] ?? owners.values.first(where: { $0.typeName == typeName }) {
            throw TargetPlanError(description: "schema \(first.schema) and schema \(schema) both emit the Swift model \(typeName) (\((path as NSString).lastPathComponent)); one would overwrite the other. Rename one in swiftRenames or typeAliases")
        }
        owners[path.lowercased()] = (typeName, schema)
        models[typeName] = (path, code)
    }
}

/// Identifier tokens of a source's code (see `codeOnly`).
func codeTokens(_ source: String) -> Set<String> {
    let text = codeOnly(source)
    var tokens = Set<String>()
    var current = ""
    for ch in text.unicodeScalars {
        if CharacterSet.alphanumerics.contains(ch) || ch == "_" {
            current.unicodeScalars.append(ch)
        } else if !current.isEmpty {
            tokens.insert(current)
            current = ""
        }
    }
    if !current.isEmpty { tokens.insert(current) }
    return tokens
}

/// Accessor names a source reaches as `.name` (`account.todos`).
func memberTokens(_ source: String) -> Set<String> {
    let stripped = codeOnly(source)
    let regex = try! NSRegularExpression(pattern: #"\.([a-z][A-Za-z0-9_]*)"#)
    let range = NSRange(stripped.startIndex..., in: stripped)
    return Set(regex.matches(in: stripped, range: range).compactMap {
        Range($0.range(at: 1), in: stripped).map { String(stripped[$0]) }
    })
}

/// Places every generated and hand-written source in a target.
///
/// - Parameters:
///   - models: generated model type name -> its source (path relative to the
///     Sources/Basecamp root, and code).
///   - services: service name ("Todos") -> its generated service source and
///     accessor source.
///   - handWritten: every hand-written source under Sources/Basecamp outside
///     Generated/ (relative path -> code).
///   - generatedCore: generated sources that are always core (Metadata, ...).
///   - exports: the umbrella's generated source.
func planTargets(
    models: [String: (path: String, code: String)],
    services: [String: (service: (path: String, code: String), accessor: (path: String, code: String))],
    handWritten: [String: String],
    generatedCore: [String],
    exports: String,
    serviceHandWrittenSources: [String: [String]] = serviceHandWrittenSources,
    compositeTargets: [(name: String, sources: [String], dependencies: [String])] = compositeTargets,
    umbrellaHandWrittenSources: [String] = umbrellaHandWrittenSources,
    serviceDependencies: [String: [String]] = serviceDependencies,
    coreOnlyComposites: Set<String> = coreOnlyComposites
) throws -> [PlannedTarget] {
    let modelNames = Set(models.keys)
    let serviceNames = services.keys.sorted()
    let classToService = Dictionary(uniqueKeysWithValues: serviceNames.map { ("\($0)Service", $0) })
    let accessorToService = Dictionary(uniqueKeysWithValues: serviceNames.map { (lowercaseFirst($0), $0) })

    func modelRefs(_ code: String) -> Set<String> { codeTokens(code).intersection(modelNames) }
    var modelEdges: [String: Set<String>] = [:]
    for (name, model) in models { modelEdges[name] = modelRefs(model.code).subtracting([name]) }
    func closure(_ start: Set<String>) -> Set<String> {
        var seen = Set<String>()
        var stack = Array(start)
        while let next = stack.popLast() {
            guard seen.insert(next).inserted else { continue }
            stack.append(contentsOf: modelEdges[next] ?? [])
        }
        return seen
    }

    // Which service targets reach each model: the generated service, its
    // accessor, and the hand-written sources placed with it.
    var claimedByService: [String: String] = [:]
    for (service, files) in serviceHandWrittenSources.sorted(by: { $0.key < $1.key }) {
        for file in files {
            if let other = claimedByService.updateValue(service, forKey: file) {
                throw TargetPlanError(description: "TargetPlan.swift places \(file) with both \(other) and \(service); a source lives in one target")
            }
        }
    }
    let compositeFiles = Set(compositeTargets.flatMap(\.sources))
    let umbrellaFiles = Set(umbrellaHandWrittenSources)
    for file in claimedByService.keys.sorted() + compositeFiles.sorted() + umbrellaFiles.sorted()
    where handWritten[file] == nil {
        throw TargetPlanError(description: "TargetPlan.swift places \(file), which is not a hand-written source in the library source root. Run from swift/, or pass --sources with the library source root (Sources/Basecamp)")
    }
    for service in serviceHandWrittenSources.keys.sorted() where services[service] == nil {
        throw TargetPlanError(description: "TargetPlan.swift names service \(service), which the spec does not generate")
    }

    for (service, deps) in serviceDependencies.sorted(by: { $0.key < $1.key }) {
        for name in [service] + deps where services[name] == nil {
            throw TargetPlanError(description: "TargetPlan.swift's serviceDependencies names service \(name), which the spec does not generate")
        }
    }
    // Each service's dependency closure, refusing a cycle.
    var reaches: [String: Set<String>] = [:]
    func reach(_ service: String, _ path: [String]) throws -> Set<String> {
        if let done = reaches[service] { return done }
        if path.contains(service) {
            throw TargetPlanError(description: "serviceDependencies has a cycle: \((path + [service]).joined(separator: " -> "))")
        }
        var all = Set<String>()
        for dep in serviceDependencies[service] ?? [] {
            all.insert(dep)
            all.formUnion(try reach(dep, path + [service]))
        }
        reaches[service] = all
        return all
    }
    for name in serviceNames { _ = try reach(name, []) }
    // Service targets in dependency order (owners first, else by name), so the
    // declaration-order check below holds.
    var orderedServices: [String] = []
    func place(_ service: String) {
        if orderedServices.contains(service) { return }
        for dep in (serviceDependencies[service] ?? []).sorted() { place(dep) }
        orderedServices.append(service)
    }
    for name in serviceNames { place(name) }

    var users: [String: Set<String>] = [:]
    for name in serviceNames {
        var code = services[name]!.service.code
        for file in serviceHandWrittenSources[name] ?? [] { code += "\n" + handWritten[file]! }
        for model in closure(modelRefs(code)) { users[model, default: []].insert(name) }
    }

    // Core sources and anything they name are pinned to core.
    let coreHandWritten = handWritten.keys.filter {
        claimedByService[$0] == nil && !compositeFiles.contains($0) && !umbrellaFiles.contains($0)
    }.sorted()
    var pinned = Set<String>()
    for file in coreHandWritten {
        let tokens = codeTokens(handWritten[file]!)
        pinned.formUnion(tokens.intersection(modelNames))
        if let service = tokens.compactMap({ classToService[$0] }).first {
            throw TargetPlanError(description: "\(file) is a BasecampSDKCore source but names \(service)Service; core cannot depend on a service target. Place it in serviceHandWrittenSources or compositeTargets in TargetPlan.swift")
        }
    }

    // Core: what a core source names, and its whole closure.
    func coreClosure(_ seeds: Set<String>) -> Set<String> {
        var core = seeds
        var changed = true
        while changed {
            changed = false
            for model in core {
                for ref in modelEdges[model] ?? [] where !core.contains(ref) {
                    core.insert(ref)
                    changed = true
                }
            }
        }
        return core
    }
    let pinnedCore = coreClosure(pinned)
    // A model no service reaches (a deprecated alias, a wrapper the service
    // unwraps) goes with what it names: it counts as reached by every service
    // that reaches all of the non-core models it names. One naming nothing
    // outside core, or another unreached model, stays in core. Placing it by
    // the intersection keeps the rule below: what a model names is reached by
    // at least the services that reach the model.
    var adopted = Set<String>()
    for model in modelNames.sorted() where (users[model] ?? []).isEmpty && !pinnedCore.contains(model) {
        let refs = (modelEdges[model] ?? []).subtracting(pinnedCore)
        guard !refs.isEmpty, refs.allSatisfy({ !(users[$0] ?? []).isEmpty }) else { continue }
        let reach = refs.dropFirst().reduce(users[refs.first!]!) { $0.intersection(users[$1]!) }
        if !reach.isEmpty {
            users[model] = reach
            adopted.insert(model)
        }
    }
    let inCore = coreClosure(pinnedCore.union(modelNames.filter { (users[$0] ?? []).isEmpty }))

    // A model one service reaches lives with it. A model two or more reach
    // lives in a shared-models target with every model reached by exactly the
    // same services, so an app links it only when it links one of them.
    // Anything a model names is reached by at least the services that reach
    // the model, so a shared target depends only on core and on shared targets
    // reached by more services: the dependencies cannot cycle.
    var home: [String: String] = [:]   // model -> target name, absent = core
    var groups: [Set<String>: [String]] = [:]   // reaching services -> models
    // A service that depends on another reaching the model (serviceDependencies)
    // reaches it through that one, so only the services no other reaching
    // service builds on place it.
    func owners(_ model: String) -> Set<String> {
        let all = users[model]!
        return all.filter { user in !all.contains { $0 != user && reaches[user]!.contains($0) } }
    }
    for model in modelNames.sorted() where !inCore.contains(model) {
        let reach = owners(model)
        if reach.count == 1 {
            home[model] = serviceTargetName(reach.first!)
        } else {
            groups[reach, default: []].append(model)
        }
    }
    var sharedTargets: [(reach: Set<String>, target: PlannedTarget)] = []
    for (reach, members) in groups {
        // Named for the first model nothing else in it names, the one the
        // others hang off, passing over models placed by what they name.
        let candidates = members.filter { !adopted.contains($0) }
        let named = Set(candidates.flatMap { modelEdges[$0] ?? [] })
        let root = candidates.first { !named.contains($0) } ?? candidates.first ?? members[0]
        let name = sharedModelsTargetName(root)
        for model in members { home[model] = name }
        sharedTargets.append((reach, PlannedTarget(
            name: name, sources: members.map { models[$0]!.path }.sorted(), dependencies: [], isProduct: false)))
    }
    // Shared by more services first; declare() below puts dependencies first.
    sharedTargets.sort { ($0.reach.count, $1.target.name) > ($1.reach.count, $0.target.name) }
    func dependencies(ofModels names: [String], excluding own: String) -> [String] {
        let refs = Set(names.flatMap { modelEdges[$0] ?? [] }).union(names)
        let homes = Set(refs.compactMap { home[$0] }).filter { $0 != own }
        return [coreTargetName] + homes.sorted()
    }
    for index in sharedTargets.indices {
        let target = sharedTargets[index].target
        let members = modelNames.filter { home[$0] == target.name }
        sharedTargets[index].target.dependencies = dependencies(ofModels: Array(members), excluding: target.name)
    }

    var coreSources = coreHandWritten + generatedCore
    var serviceSources: [String: [String]] = [:]
    for model in modelNames.sorted() {
        if let target = home[model] {
            if !target.hasPrefix(sharedModelsTargetPrefix) {
                serviceSources[String(target.dropFirst("Basecamp".count)), default: []].append(models[model]!.path)
            }
        } else {
            coreSources.append(models[model]!.path)
        }
    }

    var targets = [PlannedTarget(name: coreTargetName, sources: coreSources.sorted(), dependencies: [])]
    var planned = sharedTargets.map(\.target)
    for name in orderedServices {
        let generated = services[name]!
        let reached = modelNames.filter { users[$0]?.contains(name) == true }
        let own = serviceTargetName(name)
        let owners: [String] = (serviceDependencies[name] ?? []).map(serviceTargetName)
        let beyondCore = Set(dependencies(ofModels: Array(reached), excluding: own).dropFirst()).union(owners)
        let sources: [String] = [generated.service.path, generated.accessor.path] + (serviceSources[name] ?? [])
            + (serviceHandWrittenSources[name] ?? [])
        planned.append(PlannedTarget(name: own, sources: sources.sorted(), dependencies: [coreTargetName] + beyondCore.sorted()))
    }
    // Shared and service targets in dependency order: what a target depends
    // on is declared before it, else (shared by more services first, then
    // owners first, else by name) as planned. A cycle is left for the
    // declaration-order check below to refuse.
    let byName = Dictionary(uniqueKeysWithValues: planned.map { ($0.name, $0) })
    var visiting = Set<String>()
    func declare(_ target: PlannedTarget) {
        if targets.contains(where: { $0.name == target.name }) || !visiting.insert(target.name).inserted { return }
        for dep in target.dependencies { if let next = byName[dep] { declare(next) } }
        targets.append(target)
    }
    for target in planned { declare(target) }

    for composite in compositeTargets {
        let coreOnly = coreOnlyComposites.contains(composite.name)
        var deps = Set(composite.dependencies)
        for file in composite.sources {
            let code = handWritten[file]!
            let tokens = codeTokens(code)
            for service in tokens.compactMap({ classToService[$0] }) { deps.insert(serviceTargetName(service)) }
            if !coreOnly {
                for service in memberTokens(code).compactMap({ accessorToService[$0] }) { deps.insert(serviceTargetName(service)) }
            }
            for model in tokens.intersection(modelNames) {
                if let target = home[model] { deps.insert(target) }
            }
        }
        deps.remove(composite.name)
        deps.remove(coreTargetName)
        if coreOnly, let dep = deps.sorted().first {
            throw TargetPlanError(description: "\(composite.name) depends on \(coreTargetName) alone, but its sources name what \(dep) holds. Keep it out of them, or take \(composite.name) out of coreOnlyComposites in TargetPlan.swift")
        }
        targets.append(PlannedTarget(
            name: composite.name, sources: composite.sources.sorted(),
            dependencies: [coreTargetName] + deps.sorted()))
    }

    targets.append(PlannedTarget(
        name: umbrellaTargetName,
        sources: ([exports] + umbrellaHandWrittenSources).sorted(),
        dependencies: targets.map(\.name)))

    // Composites may depend on each other only in declaration order.
    let declared = Set(targets.map(\.name))
    var seen = Set<String>()
    for target in targets {
        for dep in target.dependencies where !seen.contains(dep) {
            throw TargetPlanError(description: declared.contains(dep)
                ? "\(target.name) depends on \(dep), which is declared after it; reorder compositeTargets"
                : "\(target.name) depends on \(dep), which is not a target")
        }
        seen.insert(target.name)
    }

    // Every source in exactly one target: SwiftPM would compile a doubled one
    // into two modules, and one in none silently drops out of the SDK.
    let placed = targets.flatMap(\.sources)
    let doubled = Dictionary(grouping: placed, by: { $0 }).filter { $0.value.count > 1 }.keys.sorted()
    let expected = Set(handWritten.keys).union(models.values.map(\.path))
        .union(services.values.flatMap { [$0.service.path, $0.accessor.path] })
        .union(generatedCore).union([exports])
    let unplaced = expected.subtracting(placed).sorted()
    if !doubled.isEmpty || !unplaced.isEmpty {
        throw TargetPlanError(description: "sources placed twice: \(doubled); placed nowhere: \(unplaced)")
    }
    return targets
}

/// The target each model lands in, for tests and the run summary.
func modelHomes(_ targets: [PlannedTarget]) -> [String: String] {
    var homes: [String: String] = [:]
    for target in targets {
        for source in target.sources where source.hasPrefix("Generated/Models/") {
            homes[String(source.dropFirst("Generated/Models/".count).dropLast(".swift".count))] = target.name
        }
    }
    return homes
}

// MARK: - Rendering

/// Inserts `import BasecampSDKCore` after a generated file's Foundation import,
/// for every file outside core. `exported` re-exports it, so an app that
/// imports one service module gets the client too.
func importingCore(_ code: String, exported: Bool = false, modules: [String] = [coreTargetName]) -> String {
    let lines = modules.map { (exported ? "@_exported import " : "import ") + $0 }.joined(separator: "\n")
    guard let range = code.range(of: "import Foundation\n") else { return lines + "\n" + code }
    return code.replacingCharacters(in: range, with: "import Foundation\n" + lines + "\n")
}

/// Emits one service's `AccountClient` accessor, in its own target.
func emitAccountClientAccessor(serviceName: String, className: String, reexports: [String] = [coreTargetName]) -> String {
    let propName = lowercaseFirst(serviceName)
    // A service named for a Swift keyword (Internal -> `internal`) is
    // declared in backticks; callers still write `account.internal`,
    // since a keyword after a dot needs no escape.
    let declared = swiftReservedWords.contains(propName) ? "`\(propName)`" : propName
    // Re-exports core, the services it builds on and the shared models it
    // reaches, so an app that imports the service module alone can name
    // every type its API returns.
    let imports = reexports.map { "@_exported import \($0)" }.joined(separator: "\n")
    return """
    // @generated from OpenAPI spec \u{2014} do not edit directly
    import Foundation
    \(imports)

    extension AccountClient {
        public var \(declared): \(className) { service("\(propName)") { \(className)(accountClient: self) } }
    }

    """
}

/// Swift keywords that cannot name a declaration without backticks: those used
/// in declarations, statements and expressions (The Swift Programming
/// Language, "Lexical Structure").
let swiftReservedWords: Set<String> = [
    "associatedtype", "class", "deinit", "enum", "extension",
    "fileprivate", "func", "import", "init", "inout", "internal", "let",
    "operator", "private", "precedencegroup", "protocol", "public", "rethrows",
    "static", "struct", "subscript", "typealias", "var",
    "break", "case", "catch", "continue", "default", "defer", "do", "else", "fallthrough",
    "for", "guard", "if", "in", "repeat", "return", "throw", "switch", "where", "while",
    "Any", "as", "await", "false", "is", "nil", "self", "Self", "super", "throws", "true", "try",
]

/// Emits the umbrella's re-exports.
func emitUmbrellaExports(_ targets: [PlannedTarget]) -> String {
    var lines = [
        "// @generated from OpenAPI spec \u{2014} do not edit directly",
        "//",
        "// The `Basecamp` product: every target of the SDK, re-exported, so",
        "// `import Basecamp` sees what it always did. An app that links this links",
        "// all of it; import the per-service products to link only what you use.",
    ]
    for target in targets where target.name != umbrellaTargetName {
        lines.append("@_exported import \(target.name)")
    }
    lines.append("")
    return lines.joined(separator: "\n")
}

let manifestBlockBegin = "// @generated basecamp-targets begin"
let manifestBlockEnd = "// @generated basecamp-targets end"

/// The table both manifests build their library targets from.
func renderManifestBlock(_ targets: [PlannedTarget]) -> String {
    func list(_ items: [String], indent: String) -> String {
        if items.isEmpty { return "[]" }
        var lines: [String] = []
        var line = ""
        for item in items.map({ "\"\($0)\"" }) {
            if !line.isEmpty, line.count + item.count + 2 > 96 {
                lines.append(line + ",")
                line = ""
            }
            line += line.isEmpty ? item : ", " + item
        }
        lines.append(line + ",")
        return "[\n" + lines.map { indent + "    " + $0 }.joined(separator: "\n") + "\n" + indent + "]"
    }
    var out = [
        manifestBlockBegin + " \u{2014} written by `make swift-generate`; do not edit",
        "// Each library target: its sources under swift/Sources/Basecamp, and the targets it",
        "// depends on; then the targets published as products. See",
        "// swift/Sources/BasecampGenerator/TargetPlan.swift.",
        "let basecampTargets: [(name: String, sources: [String], dependencies: [String])] = [",
    ]
    for target in targets {
        out.append("    (")
        out.append("        \"\(target.name)\",")
        out.append("        " + list(target.sources, indent: "        ") + ",")
        out.append("        " + list(target.dependencies, indent: "        "))
        out.append("    ),")
    }
    out.append("]")
    out.append("// Every target but the shared-model ones, which each service product re-exports.")
    out.append("let basecampProducts: [String] = " + list(targets.filter(\.isProduct).map(\.name), indent: ""))
    out.append(manifestBlockEnd)
    return out.joined(separator: "\n")
}

/// Replaces the marked block in a manifest, refusing one without exactly one.
func replacingManifestBlock(in manifest: String, with block: String) throws -> String {
    let begins = manifest.components(separatedBy: manifestBlockBegin).count - 1
    let ends = manifest.components(separatedBy: manifestBlockEnd).count - 1
    guard begins == 1, ends == 1,
          let start = manifest.range(of: manifestBlockBegin),
          let end = manifest.range(of: manifestBlockEnd), start.lowerBound < end.lowerBound else {
        throw TargetPlanError(description: "manifest must hold exactly one \(manifestBlockBegin) ... \(manifestBlockEnd) block")
    }
    let lineStart = manifest[..<start.lowerBound].lastIndex(of: "\n").map { manifest.index(after: $0) } ?? manifest.startIndex
    return manifest.replacingCharacters(in: lineStart..<end.upperBound, with: block)
}
