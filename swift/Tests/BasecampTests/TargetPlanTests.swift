import Foundation
import XCTest

@testable import BasecampGenerator

/// Pins how the generator splits the library into targets (TargetPlan.swift):
/// where a model lands, what pulls one into core, what a composite depends on,
/// and the refusals. The committed table itself is held by
/// scripts/check-swift-service-drift.sh, which regenerates it.
final class TargetPlanTests: XCTestCase {
    private func model(_ name: String, refs: [String] = []) -> (String, (path: String, code: String)) {
        let body = refs.map { "    public let x\($0): \($0)" }.joined(separator: "\n")
        return (name, ("Generated/Models/\(name).swift", "import Foundation\npublic struct \(name): Codable {\n\(body)\n}\n"))
    }

    private func service(_ name: String, uses: [String]) -> (String, (service: (path: String, code: String), accessor: (path: String, code: String))) {
        let body = uses.map { "    public func get\($0)() async throws -> \($0) { fatalError() }" }.joined(separator: "\n")
        return (name, (
            ("Generated/Services/\(name)Service.swift", "public final class \(name)Service: BaseService {\n\(body)\n}\n"),
            ("Generated/Accessors/AccountClient+\(name).swift", emitAccountClientAccessor(serviceName: name, className: "\(name)Service"))))
    }

    private func plan(
        models: [(String, (path: String, code: String))],
        services: [(String, (service: (path: String, code: String), accessor: (path: String, code: String)))],
        handWritten: [String: String] = ["BasecampClient.swift": "public final class BasecampClient {}"],
        serviceHandWritten: [String: [String]] = [:],
        composites: [(name: String, sources: [String], dependencies: [String])] = [],
        serviceDeps: [String: [String]] = [:],
        coreOnly: Set<String> = []
    ) throws -> [PlannedTarget] {
        try planTargets(
            models: Dictionary(uniqueKeysWithValues: models),
            services: Dictionary(uniqueKeysWithValues: services),
            handWritten: handWritten,
            generatedCore: ["Generated/Metadata.swift"],
            exports: "Generated/Exports.swift",
            serviceHandWrittenSources: serviceHandWritten,
            compositeTargets: composites,
            umbrellaHandWrittenSources: [],
            serviceDependencies: serviceDeps,
            coreOnlyComposites: coreOnly)
    }

    func testAModelOneServiceReachesLivesWithThatService() throws {
        let targets = try plan(
            models: [model("Bookmark", refs: ["BookmarkStatus"]), model("BookmarkStatus"), model("Person"), model("Orphan")],
            services: [service("Bookmarks", uses: ["Bookmark", "Person"]), service("People", uses: ["Person"])])
        let homes = modelHomes(targets)
        XCTAssertEqual(homes["Bookmark"], "BasecampBookmarks")
        XCTAssertEqual(homes["BookmarkStatus"], "BasecampBookmarks", "reached through Bookmark")
        XCTAssertEqual(homes["Person"], "BasecampSharedPerson", "two services reach it")
        XCTAssertEqual(homes["Orphan"], "BasecampSDKCore", "no service reaches it")
        let bookmarks = try XCTUnwrap(targets.first { $0.name == "BasecampBookmarks" })
        XCTAssertEqual(bookmarks.dependencies, ["BasecampSDKCore", "BasecampSharedPerson"])
        XCTAssertTrue(bookmarks.sources.contains("Generated/Accessors/AccountClient+Bookmarks.swift"))
    }

    func testAModelSharedWithAServiceItBuildsOnLivesWithTheOwner() throws {
        // Projects builds on Folders, so Folder, which both reach, stays with
        // Folders rather than going to a shared target; Person, which People
        // reaches too, is shared.
        let targets = try plan(
            models: [model("Folder"), model("Home", refs: ["Folder"]), model("Person")],
            services: [service("Folders", uses: ["Folder"]), service("Projects", uses: ["Home", "Person"]),
                       service("People", uses: ["Person"])],
            serviceDeps: ["Projects": ["Folders"]])
        let homes = modelHomes(targets)
        XCTAssertEqual(homes["Folder"], "BasecampFolders")
        XCTAssertEqual(homes["Home"], "BasecampProjects")
        XCTAssertEqual(homes["Person"], "BasecampSharedPerson")
        let projects = try XCTUnwrap(targets.first { $0.name == "BasecampProjects" })
        XCTAssertEqual(projects.dependencies, ["BasecampSDKCore", "BasecampFolders", "BasecampSharedPerson"])
        let folders = try XCTUnwrap(targets.first { $0.name == "BasecampFolders" })
        XCTAssertEqual(folders.dependencies, ["BasecampSDKCore"])
    }

    func testAnOwnerSortingAfterItsDependentIsDeclaredFirst() throws {
        // Internal sorts before MyAssignments but depends on it.
        let targets = try plan(
            models: [model("MyAssignment")],
            services: [service("Internal", uses: ["MyAssignment"]), service("MyAssignments", uses: ["MyAssignment"])],
            serviceDeps: ["Internal": ["MyAssignments"]])
        let names = targets.map(\.name)
        XCTAssertLessThan(try XCTUnwrap(names.firstIndex(of: "BasecampMyAssignments")),
                          try XCTUnwrap(names.firstIndex(of: "BasecampInternal")))
        XCTAssertEqual(modelHomes(targets)["MyAssignment"], "BasecampMyAssignments")
    }

    func testAServiceDependencyCycleOrUnknownServiceIsRefused() {
        let services = [service("A", uses: []), service("B", uses: [])]
        XCTAssertThrowsError(try plan(models: [], services: services, serviceDeps: ["A": ["B"], "B": ["A"]]))
        XCTAssertThrowsError(try plan(models: [], services: services, serviceDeps: ["A": ["Missing"]]))
    }

    func testModelsTheSameServicesReachShareATargetOfTheirOwn() throws {
        // Card and its Step are reached by Cards and Everything; Bucket by those
        // and Todos too. Each set of reaching services is one target, named for
        // the model the rest hang off, so linking Todos links Bucket and not Card.
        let targets = try plan(
            models: [model("Card", refs: ["Step", "Bucket"]), model("Step"), model("Bucket"), model("Todo", refs: ["Bucket"])],
            services: [service("Cards", uses: ["Card"]), service("Everything", uses: ["Card"]), service("Todos", uses: ["Todo"])])
        let homes = modelHomes(targets)
        XCTAssertEqual(homes["Card"], "BasecampSharedCard")
        XCTAssertEqual(homes["Step"], "BasecampSharedCard", "reached by exactly the services that reach Card")
        XCTAssertEqual(homes["Bucket"], "BasecampSharedBucket")
        XCTAssertEqual(homes["Todo"], "BasecampTodos")
        func target(_ name: String) throws -> PlannedTarget { try XCTUnwrap(targets.first { $0.name == name }) }
        XCTAssertEqual(try target("BasecampSharedCard").dependencies, ["BasecampSDKCore", "BasecampSharedBucket"])
        XCTAssertEqual(try target("BasecampSharedBucket").dependencies, ["BasecampSDKCore"])
        XCTAssertEqual(try target("BasecampCards").dependencies, ["BasecampSDKCore", "BasecampSharedBucket", "BasecampSharedCard"])
        XCTAssertEqual(try target("BasecampTodos").dependencies, ["BasecampSDKCore", "BasecampSharedBucket"])
        // Declared after core and before anything that depends on them; planTargets
        // refuses an order that breaks this, so planning at all is the check.
        XCTAssertEqual(Array(targets.map(\.name).prefix(3)), ["BasecampSDKCore", "BasecampSharedBucket", "BasecampSharedCard"])
        XCTAssertFalse(targets.contains { $0.name.hasPrefix("BasecampShared") && $0.sources.contains { !$0.hasPrefix("Generated/Models/") } })
    }

    func testAModelNoServiceReachesGoesWithWhatItNames() throws {
        // A deprecated alias and a wrapper the service unwraps are reached by no
        // service. Placed in core, each would drag what it names into core with
        // it; they go with what they name instead.
        let targets = try plan(
            models: [
                model("Subtask"), model("CardStep", refs: ["Subtask"]),
                model("Person"), model("Event"), model("ProgressWrapper", refs: ["Person", "Event"]),
                model("Lonely", refs: ["Person"]),
            ],
            services: [
                service("Subtasks", uses: ["Subtask"]), service("CardSteps", uses: ["Subtask"]),
                service("Reports", uses: ["Event"]), service("Timeline", uses: ["Event"]),
            ],
            handWritten: ["BasecampClient.swift": "public final class BasecampClient { var p: Person? }"])
        let homes = modelHomes(targets)
        XCTAssertEqual(homes["CardStep"], "BasecampSharedSubtask", "named for Subtask, not for the alias")
        XCTAssertEqual(homes["Subtask"], "BasecampSharedSubtask")
        XCTAssertEqual(homes["Person"], "BasecampSDKCore", "a core source names it")
        XCTAssertEqual(homes["ProgressWrapper"], "BasecampSharedEvent", "with the one non-core model it names")
        XCTAssertEqual(homes["Event"], "BasecampSharedEvent")
        XCTAssertEqual(homes["Lonely"], "BasecampSDKCore", "it names only core")
    }

    func testAServiceAccessorReexportsWhatItsTypesLiveIn() {
        let accessor = emitAccountClientAccessor(
            serviceName: "Cards", className: "CardsService", reexports: ["BasecampSDKCore", "BasecampSharedCard"])
        XCTAssertTrue(accessor.contains("@_exported import BasecampSDKCore\n@_exported import BasecampSharedCard\n"), accessor)
        XCTAssertEqual(
            importingCore("// x\nimport Foundation\n\nstruct A {}\n", modules: ["BasecampSDKCore", "BasecampSharedCard"]),
            "// x\nimport Foundation\nimport BasecampSDKCore\nimport BasecampSharedCard\n\nstruct A {}\n")
    }

    func testACoreModelPullsWhatItNamesIntoCore() throws {
        // Only Todos reaches Shared and Detail, so both would live with Todos.
        // A core source names Shared, which pins it to core; Detail must follow
        // it there, or core would import a service target. Only the closure
        // pass moves Detail: no service reaches it a second time.
        let targets = try plan(
            models: [model("Shared", refs: ["Detail"]), model("Detail")],
            services: [service("Todos", uses: ["Shared"]), service("Cards", uses: [])],
            handWritten: ["BasecampClient.swift": "public final class BasecampClient { var s: Shared? }"])
        XCTAssertEqual(modelHomes(targets)["Shared"], "BasecampSDKCore")
        XCTAssertEqual(modelHomes(targets)["Detail"], "BasecampSDKCore")
    }

    func testTheScanSeesCodeThatAStringOrCommentWouldHide() throws {
        // A model named only inside an interpolation, or after a string holding
        // "//" or "/*", is still a reference from core.
        let cases = [
            #"let s = "\(Bookmark.self)""#,
            #"func f(url: String = "https://x") -> Bookmark { fatalError() }"#,
            #"let a = "/*"; let b: Bookmark? = nil; let c = "*/""#,
            // A raw one-line string whose text starts with a quote is not a
            // multi-line string: nothing follows its """ but more code.
            ##"let q = #"""#; let b: Bookmark? = nil"##,
            ##"let q = #""""#; let b: Bookmark? = nil"##,
        ]
        for code in cases {
            let targets = try plan(
                models: [model("Bookmark")],
                services: [service("Bookmarks", uses: ["Bookmark"])],
                handWritten: ["BasecampClient.swift": "public final class BasecampClient {}", "Helper.swift": code])
            XCTAssertEqual(modelHomes(targets)["Bookmark"], "BasecampSDKCore", code)
        }
    }

    func testACompositeDoesNotDependOnAccessorsNamedInStringsOrComments() throws {
        let targets = try plan(
            models: [],
            services: [service("Todos", uses: []), service("Cards", uses: []), service("People", uses: [])],
            handWritten: [
                "BasecampClient.swift": "public final class BasecampClient {}",
                "Summary.swift": #"let s = "foo.todos"; /* .cards */ let u = "https://x"; func f(a: AccountClient) { _ = a.people }"#,
            ],
            composites: [("BasecampSummaries", ["Summary.swift"], [coreTargetName])])
        let composite = try XCTUnwrap(targets.first { $0.name == "BasecampSummaries" })
        XCTAssertEqual(composite.dependencies, ["BasecampSDKCore", "BasecampPeople"])
    }

    func testTheSourceRootDefaultsToTheLibraryNotTheParentOfOutput() {
        let resolve = { (p: String) in p.hasPrefix("/") ? p : "/repo/swift/" + p }
        XCTAssertEqual(sourceRoot(sources: nil, resolve: resolve), "/repo/swift/Sources/Basecamp",
                       "a scratch --output must not make its parent (say /tmp) the source root")
        XCTAssertEqual(sourceRoot(sources: "/x/Sources/Basecamp", resolve: resolve), "/x/Sources/Basecamp")
    }

    func testTheWalkSkipsGeneratedAndAnOutputInsideTheRoot() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("targetplan-walk-\(UUID().uuidString)").path
        defer { try? FileManager.default.removeItem(atPath: root) }
        for (path, code) in [
            ("BasecampClient.swift", "public final class BasecampClient {}"),
            ("Services/BaseService.swift", "open class BaseService {}"),
            ("Generated/Models/Todo.swift", "struct Todo {}"),
            ("Scratch/Models/Todo.swift", "struct Todo {}"),
            ("README.md", "not swift"),
        ] {
            let url = URL(fileURLWithPath: root + "/" + path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try code.write(to: url, atomically: true, encoding: .utf8)
        }
        let found = try handWrittenSources(root: root, output: root + "/Scratch")
        XCTAssertEqual(found.keys.sorted(), ["BasecampClient.swift", "Services/BaseService.swift"])
    }

    func testTwoSchemasEmittingOneSwiftNameAreRefusedNotOverwritten() {
        var registry = ModelRegistry()
        XCTAssertNoThrow(try registry.add(
            "BasecampCalendar", schema: "Calendar", path: "/out/Models/BasecampCalendar.swift", code: "first"))
        XCTAssertThrowsError(try registry.add(
            "BasecampCalendar", schema: "BasecampCalendar", path: "/out/Models/BasecampCalendar.swift", code: "second")) { error in
            XCTAssertTrue("\(error)".contains("schema Calendar") && "\(error)".contains("schema BasecampCalendar"), "\(error)")
        }
        // On macOS BasecampCalendar.swift and basecampcalendar.swift are one file.
        XCTAssertThrowsError(try registry.add(
            "basecampcalendar", schema: "basecampcalendar", path: "/out/Models/basecampcalendar.swift", code: "third"))
        XCTAssertEqual(registry.models.count, 1)
        XCTAssertEqual(registry.models["BasecampCalendar"]?.code, "first", "nothing was overwritten")
    }

    func testTheWalkComparesRootAndOutputThroughSymlinks() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("targetplan-link-\(UUID().uuidString)").path
        defer { try? fm.removeItem(atPath: base) }
        let real = base + "/real"
        for (path, code) in [("BasecampClient.swift", "public final class BasecampClient {}"),
                             ("Scratch/Models/Todo.swift", "struct Todo {}")] {
            let url = URL(fileURLWithPath: real + "/" + path)
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try code.write(to: url, atomically: true, encoding: .utf8)
        }
        try fm.createSymbolicLink(atPath: base + "/link", withDestinationPath: real)
        // The root through the link, the output by its real path (as /tmp and
        // /private/tmp name one directory on macOS), and the other way round.
        XCTAssertEqual(try handWrittenSources(root: base + "/link", output: real + "/Scratch").keys.sorted(),
                       ["BasecampClient.swift"])
        XCTAssertEqual(try handWrittenSources(root: real, output: base + "/link/Scratch").keys.sorted(),
                       ["BasecampClient.swift"])
    }

    /// SPEC §18 rule 5 is where a composite's placement is declared; the Swift
    /// composites that live outside their service's module must be named there.
    func testSpecDeclaresTheSwiftCompositeTargets() throws {
        let spec = try String(contentsOf: URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("SPEC.md"), encoding: .utf8)
        let rule = try XCTUnwrap(spec.components(separatedBy: "\n").first { $0.hasPrefix("5. **Declared placement.**") })
        XCTAssertFalse(rule.contains("Swift same-module extension,"), "Swift composites are not all same-module now")
        for composite in compositeTargets {
            XCTAssertTrue(rule.contains(composite.name), "SPEC §18 rule 5 does not name \(composite.name)")
        }
    }

    func testTwoServicesClaimingOneSourceIsRefused() {
        XCTAssertThrowsError(try plan(
            models: [], services: [service("Todos", uses: []), service("Cards", uses: [])],
            handWritten: ["BasecampClient.swift": "public final class BasecampClient {}", "Shared.swift": ""],
            serviceHandWritten: ["Todos": ["Shared.swift"], "Cards": ["Shared.swift"]])) { error in
            XCTAssertTrue("\(error)".contains("Shared.swift"), "\(error)")
        }
    }

    func testAModelACoreSourceNamesIsCore() throws {
        let targets = try plan(
            models: [model("ConfirmationPerson")],
            services: [service("Templates", uses: ["ConfirmationPerson"])],
            handWritten: ["BasecampError.swift": "public enum BasecampError { case x([ConfirmationPerson]) }"])
        XCTAssertEqual(modelHomes(targets)["ConfirmationPerson"], "BasecampSDKCore")
    }

    func testACoreSourceNamingAServiceIsRefused() {
        XCTAssertThrowsError(try plan(
            models: [],
            services: [service("Todos", uses: [])],
            handWritten: ["Helper.swift": "func f(_ s: TodosService) {}"])) { error in
            XCTAssertTrue("\(error)".contains("names TodosService"), "\(error)")
        }
    }

    func testAPlacementNamingAMissingSourceIsRefused() {
        XCTAssertThrowsError(try plan(
            models: [], services: [service("Todos", uses: [])],
            serviceHandWritten: ["Todos": ["TodosServiceExtensions.swift"]]))
    }

    /// The URL resolver's route table names kinds such as `.gauges` that
    /// spell a service's accessor; a core-only composite reads no member
    /// access, so it stays over core alone.
    func testACoreOnlyCompositeIgnoresKindsSpelledLikeAccessors() throws {
        let targets = try plan(
            models: [model("Gauge")],
            services: [service("Gauges", uses: ["Gauge"]), service("MyAssignments", uses: [])],
            handWritten: [
                "BasecampClient.swift": "public final class BasecampClient {}",
                "Routes.swift": "enum Kind { case gauges, myAssignments }\nlet all: [Kind] = [.gauges, .myAssignments]",
            ],
            composites: [("BasecampURLResolution", ["Routes.swift"], [])],
            coreOnly: ["BasecampURLResolution"])
        let resolver = try XCTUnwrap(targets.first { $0.name == "BasecampURLResolution" })
        XCTAssertEqual(resolver.dependencies, ["BasecampSDKCore"])
    }

    func testACoreOnlyCompositeNamingAServiceOrItsModelIsRefused() {
        for code in ["func f(_ s: GaugesService) {}", "func f(_ g: Gauge) {}"] {
            XCTAssertThrowsError(try plan(
                models: [model("Gauge")],
                services: [service("Gauges", uses: ["Gauge"])],
                handWritten: ["BasecampClient.swift": "public final class BasecampClient {}", "Routes.swift": code],
                composites: [("BasecampURLResolution", ["Routes.swift"], [])],
                coreOnly: ["BasecampURLResolution"])) { error in
                XCTAssertTrue("\(error)".contains("depends on BasecampSDKCore alone"), "\(error)")
            }
        }
    }

    func testACompositeDependsOnTheServicesItCalls() throws {
        let targets = try plan(
            models: [model("Todo"), model("Card")],
            services: [service("Todos", uses: ["Todo"]), service("Cards", uses: ["Card"]), service("People", uses: [])],
            handWritten: [
                "BasecampClient.swift": "public final class BasecampClient {}",
                "Summary.swift": "extension TodosService { func s(_ c: Card) { _ = accountClient.people } }",
            ],
            composites: [("BasecampSummaries", ["Summary.swift"], [])])
        let composite = try XCTUnwrap(targets.first { $0.name == "BasecampSummaries" })
        XCTAssertEqual(composite.dependencies, ["BasecampSDKCore", "BasecampCards", "BasecampPeople", "BasecampTodos"])
        let umbrella = try XCTUnwrap(targets.last)
        XCTAssertEqual(umbrella.name, "Basecamp")
        XCTAssertEqual(Set(umbrella.dependencies), Set(targets.dropLast().map(\.name)))
    }

    func testEverySourceIsPlacedExactlyOnce() throws {
        let targets = try plan(
            models: [model("A"), model("B", refs: ["A"])],
            services: [service("Xs", uses: ["B"]), service("Ys", uses: ["A"])])
        let placed = targets.flatMap(\.sources)
        XCTAssertEqual(placed.count, Set(placed).count)
        XCTAssertTrue(placed.contains("BasecampClient.swift"))
        XCTAssertTrue(placed.contains("Generated/Metadata.swift"))
    }

    func testFoundationCollidingSchemasGetSwiftOnlyNames() {
        XCTAssertEqual(swiftTypeName("Calendar"), "BasecampCalendar")
        XCTAssertEqual(swiftTypeName("Notification"), "BasecampNotification")
        XCTAssertEqual(swiftTypeName("QuestionAnswer"), "Answer", "typeAliases still win")
        XCTAssertEqual(swiftTypeName("Todo"), "Todo")
        XCTAssertEqual(schemaToSwiftType(["$ref": "#/components/schemas/Calendar"]), "BasecampCalendar")
    }

    func testASharedModelsTargetIsNotAProduct() throws {
        // Person is reached by two services, so it lives in a shared target;
        // that target's name follows the API, so it must never be a product.
        let targets = try plan(
            models: [model("Person"), model("Card"), model("Todo")],
            services: [service("Todos", uses: ["Person", "Todo"]), service("Cards", uses: ["Person", "Card"])],
            handWritten: [
                "BasecampClient.swift": "public final class BasecampClient {}",
                "Summary.swift": "extension TodosService { func s(_ c: CardsService) {} }",
            ],
            composites: [("BasecampSummaries", ["Summary.swift"], [])])
        let shared = try XCTUnwrap(targets.first { $0.name.hasPrefix(sharedModelsTargetPrefix) })
        XCTAssertEqual(modelHomes(targets)["Person"], shared.name)
        XCTAssertFalse(shared.isProduct)
        let products = targets.filter(\.isProduct).map(\.name)
        XCTAssertEqual(Set(products), ["BasecampSDKCore", "BasecampTodos", "BasecampCards", "BasecampSummaries", "Basecamp"])

        let block = renderManifestBlock(targets)
        let productsLine = try XCTUnwrap(block.range(of: "let basecampProducts: [String] = "))
        let productList = String(block[productsLine.upperBound...])
        XCTAssertFalse(productList.contains(sharedModelsTargetPrefix), productList)
        for name in products { XCTAssertTrue(productList.contains("\"\(name)\""), "\(name) missing from \(productList)") }
    }

    func testTheManifestBlockIsReplacedOnlyWhenThereIsExactlyOne() throws {
        let targets = try plan(models: [], services: [service("Todos", uses: [])])
        let block = renderManifestBlock(targets)
        let manifest = "import PackageDescription\n\n\(manifestBlockBegin)\nold\n\(manifestBlockEnd)\nlet package = 1\n"
        let replaced = try replacingManifestBlock(in: manifest, with: block)
        XCTAssertTrue(replaced.hasPrefix("import PackageDescription\n\n\(manifestBlockBegin)"))
        XCTAssertTrue(replaced.hasSuffix("\(manifestBlockEnd)\nlet package = 1\n"))
        XCTAssertFalse(replaced.contains("\nold\n"))
        XCTAssertEqual(try replacingManifestBlock(in: replaced, with: block), replaced, "idempotent")
        XCTAssertThrowsError(try replacingManifestBlock(in: "let package = 1\n", with: block))
        XCTAssertThrowsError(try replacingManifestBlock(in: manifest + manifest, with: block))
    }
}
