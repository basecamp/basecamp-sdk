// Runs the compiler, so on the Mac only: an iOS simulator can't start one.
#if os(macOS)
import Foundation
import XCTest

/// Compiles every `swift` sample in the root README and swift/README.md
/// against the modules this test was built with, so one that stops compiling
/// fails here and not in an app. What a sample does when run is not checked.
///
/// Each sample compiles inside an async function, with the app's own names
/// from Fixtures/readme/App.swift. One that starts with its own imports gets
/// only those; any other gets Foundation and the SDK. A sample that can't
/// compile alone says why in a comment on the line above it:
/// `<!-- not compiled: … -->`.
final class ReadmeSamplesTests: XCTestCase {

    private struct Sample {
        let name: String
        let source: String
    }

    func testReadmeSamplesCompile() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let samples = try ["README.md", "swift/README.md"].flatMap { path in
            let found = try Self.samples(path, String(contentsOf: root.appendingPathComponent(path), encoding: .utf8))
            XCTAssertFalse(found.isEmpty, "no Swift samples in \(path)")
            return found
        }
        let app = root.appendingPathComponent("swift/Tests/BasecampTests/Fixtures/readme/App.swift")
        let (status, output) = try compile(samples, app: app)
        XCTAssertEqual(status, 0, output)
    }

    func testABrokenSampleIsReportedAtItsLine() throws {
        let readme = """
        <!-- not compiled: a fragment -->
        ```swift
        nonsense(
        ```
        ```swift
        let fine = 1
        let broken: String = fine
        ```
        ```swift
        #if DEBUG
        let debug: String = 1
        #endif
        ```
        """
        let noReturn = """
        ```swift
        func title() -> String { /* ... */ }
        ```
        """
        let (status, output) = try compile(Self.samples("X.md", readme), app: nil)
        XCTAssertNotEqual(status, 0)
        XCTAssertTrue(output.contains("X.md:7:"), output)
        XCTAssertTrue(output.contains("X.md:11:"), output)
        XCTAssertFalse(output.contains("nonsense"), output)

        let (noReturnStatus, noReturnOutput) = try compile(Self.samples("Y.md", noReturn), app: nil)
        XCTAssertNotEqual(noReturnStatus, 0)
        XCTAssertTrue(noReturnOutput.contains("Y.md:2:"), noReturnOutput)
    }

    private static func samples(_ path: String, _ text: String) -> [Sample] {
        let lines = text.components(separatedBy: "\n")
        func trimmed(_ index: Int) -> String { lines[index].trimmingCharacters(in: .whitespaces) }
        return lines.indices.filter { index in
            trimmed(index) == "```swift" && !(index > 0 && trimmed(index - 1).hasPrefix("<!-- not compiled:"))
        }.map { fence in
            let body = lines[(fence + 1)...].prefix { $0.trimmingCharacters(in: .whitespaces) != "```" }
            let imports = body.filter { $0.hasPrefix("import ") }
            // An import's own line stays, blank, so the lines after it keep their numbers.
            let code = body.map { $0.hasPrefix("import ") ? "" : $0 }
            let source = (imports.isEmpty ? ["import Foundation", "import Basecamp"] : imports) + [
                "func \(path.replacingOccurrences(of: "\\W", with: "_", options: .regularExpression))_\(fence + 1)() async throws {",
                "#sourceLocation(file: \"\(path)\", line: \(fence + 2))",
            ] + code + ["}"]
            return Sample(
                name: "\(path.replacingOccurrences(of: "/", with: "_")).\(fence + 1).swift",
                source: source.joined(separator: "\n") + "\n")
        }
    }

    private func compile(_ samples: [Sample], app: URL?) throws -> (status: Int32, output: String) {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("readme-samples-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let files = try samples.map { sample in
            let file = directory.appendingPathComponent(sample.name)
            try sample.source.write(to: file, atomically: true, encoding: .utf8)
            return file.path
        }
        let log = directory.appendingPathComponent("log")
        FileManager.default.createFile(atPath: log.path, contents: nil)
        let products = Bundle(for: Self.self).bundleURL.deletingLastPathComponent()

        let swiftc = Process()
        swiftc.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        swiftc.arguments = [
            // Not -typecheck, which lets a missing return through: that is found on the way to SIL.
            "swiftc", "-emit-sil", "-wmo", "-o", "/dev/null", "-D", "DEBUG", "-swift-version", "6", "-module-name", "ReadmeSamples",
            // SwiftPM keeps the built modules in Modules/, or beside the products.
            "-I", products.appendingPathComponent("Modules").path, "-I", products.path,
        ] + files + (app.map { [$0.path] } ?? [])
        swiftc.standardOutput = try FileHandle(forWritingTo: log)
        swiftc.standardError = swiftc.standardOutput
        try swiftc.run()
        swiftc.waitUntilExit()
        return (swiftc.terminationStatus, try String(contentsOf: log, encoding: .utf8))
    }
}
#endif
