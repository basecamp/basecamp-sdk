import Foundation
import XCTest

@testable import BasecampGenerator

/// The generator's open-enum collapse meets the shared contract (SPEC.md §10, Open Enums).
final class OpenEnumCollapseTests: XCTestCase {
    private func contract() throws -> [String: Any] {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: repoRoot.appendingPathComponent("openapi-consumers/open-enum-collapse.json"))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func canonical(_ value: Any) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]), as: UTF8.self)
    }

    func testReadsTheAnyOfWrapperBackAsOneEnum() throws {
        let c = try contract()
        let out = try collapseOpenEnums(try XCTUnwrap(c["wrapped"] as? [String: Any]))
        XCTAssertEqual(try canonical(out), try canonical(try XCTUnwrap(c["collapsed"])))
    }

    func testLeavesTheCollapsedFormAsItIs() throws {
        let collapsed = try XCTUnwrap(try contract()["collapsed"] as? [String: Any])
        XCTAssertEqual(try canonical(try collapseOpenEnums(collapsed)), try canonical(collapsed))
    }

    func testRefusesAMalformedWrapper() throws {
        let refused = try XCTUnwrap(try contract()["refused"] as? [[String: Any]])
        XCTAssertFalse(refused.isEmpty)
        for entry in refused {
            XCTAssertThrowsError(try collapseOpenEnum(name: "Bad", entry["schema"]!), "\(entry["why"] ?? "")") { error in
                XCTAssertTrue("\(error)".contains("Bad"))
            }
        }
    }
}
