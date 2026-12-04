import Foundation
import OpenAPIRuntime
import XCTest
import Types

/// What swift-openapi-generator makes of openapi.json decodes the payloads
/// Basecamp sends, including an open-enum value this spec does not list
/// (SPEC.md §10, Open Enums). The payloads are in Fixtures/ beside this file,
/// so a reader sees the exact bytes.
final class OpenEnumDecodeTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        return try Data(contentsOf: dir.appendingPathComponent("Fixtures/\(name).json"))
    }

    private func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { container in
            try ISO8601DateTranscoder.iso8601WithFractionalSeconds
                .decode(container.singleValueContainer().decode(String.self))
        }
        return decoder
    }

    private func reencoded<T: Encodable>(_ value: T) throws -> [String: Any] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(value)) as? [String: Any])
    }

    /// A status Basecamp adds after this spec decodes, keeps its string, and
    /// is sent back unchanged. Against the closed enum form this threw
    /// "Cannot initialize FilingStatus from invalid String value".
    func testAnUnknownStatusDecodesAndRoundTrips() throws {
        let filing = try decoder().decode(Components.Schemas.Filing.self, from: fixture("filing-unknown-status"))
        XCTAssertNil(filing.status.value1, "an unlisted value is not one of the known cases")
        XCTAssertEqual(filing.status.value2, "rebalancing")
        XCTAssertEqual(try reencoded(filing)["status"] as? String, "rebalancing")
    }

    /// A known status decodes as its typed case.
    func testAKnownStatusDecodesAsItsCase() throws {
        let filing = try decoder().decode(Components.Schemas.Filing.self, from: fixture("filing-known-status"))
        XCTAssertEqual(filing.status.value1, .completed)
        XCTAssertEqual(try reencoded(filing)["status"] as? String, "completed")
    }

    /// The same holds for open enums on a large record: an unknown project
    /// status (required) and purpose (optional).
    func testAProjectWithUnknownStatusAndPurposeDecodes() throws {
        let project = try decoder().decode(Components.Schemas.Project.self, from: fixture("project-unknown-values"))
        XCTAssertNil(project.status.value1)
        XCTAssertEqual(project.status.value2, "hibernating")
        XCTAssertNil(project.purpose?.value1)
        XCTAssertEqual(project.purpose?.value2, "studio")
        let body = try reencoded(project)
        XCTAssertEqual(body["status"] as? String, "hibernating")
        XCTAssertEqual(body["purpose"] as? String, "studio")
    }
}
