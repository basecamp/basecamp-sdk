import Foundation
import XCTest

@testable import Basecamp
@testable import BasecampGenerator
@testable import BasecampSDKCore

/// SPEC §10, "Nullable Numeric Dimensions": a width or height a few ulps off an
/// integer is that integer, and a real fraction is refused. The rows are the
/// ones Go's `TestFlexInt_UnmarshalTable` and Rust's
/// `dimensions_round_float_noise_and_refuse_real_fractions` hold.
final class PixelDimensionTests: XCTestCase {
    private func width(_ literal: String) throws -> Int32? {
        try JSONDecoder().decode(TimelineAttachment.self, from: Data("{\"width\": \(literal)}".utf8)).width
    }

    func testReadsAnIntegerHoweverItIsSpelled() throws {
        for (literal, expected) in [
            ("1024", 1024), ("1024.0", 1024), ("0", 0),
            ("752.0000000000001", 752), ("496.00000000000006", 496), ("751.9999999999999", 752),
            ("-752.0000000000001", -752), ("752.0000009", 752),
            ("2147483647.0000002", Int32.max), ("-2147483648.0000002", Int32.min),
        ] as [(String, Int32)] {
            XCTAssertEqual(try width(literal), expected, literal)
        }
    }

    func testNullAndAbsentAreNil() throws {
        XCTAssertNil(try width("null"))
        XCTAssertNil(try JSONDecoder().decode(TimelineAttachment.self, from: Data("{}".utf8)).width)
    }

    func testRefusesAFractionAnOverflowAndAString() {
        for literal in [
            "1024.5", "752.001", "752.0000011", "0.5", "2147483647.5", "2147483647.9999998",
            "2147483648", "9007199254740993", "1e20", "\"752\"", "true",
        ] {
            XCTAssertThrowsError(try width(literal), literal) { error in
                XCTAssertTrue(error is DecodingError, "\(literal): \(error)")
            }
        }
    }

    /// What `Double` can't read is read as `Int32` read it before.
    func testFallsBackToInt32WhereDoubleRefuses() throws {
        struct Plain: Decodable { let width: Int32? }
        for literal in ["1e-400", "\"752\""] {
            let data = Data("{\"width\": \(literal)}".utf8)
            let before = try? JSONDecoder().decode(Plain.self, from: data).width
            let after = try? JSONDecoder().decode(TimelineAttachment.self, from: data).width
            XCTAssertEqual(after, before, literal)
        }
    }

    func testAProjectTimelineReadsANoisyHeightAndANullOne() async throws {
        let body = """
        [
          {"id": 6002, "kind": "upload_created",
           "attachments": [{"id": 4001, "type": "Upload", "filename": "clip.mp4", "width": 1280, "height": 752.0000000000001}]},
          {"id": 6003, "kind": "upload_created",
           "attachments": [{"id": 4002, "type": "Upload", "filename": "scan.pdf", "width": null, "height": null}]}
        ]
        """
        let transport = MockTransport(statusCode: 200, data: Data(body.utf8), headers: ["X-Total-Count": "2"])
        let events = try await makeTestAccountClient(transport: transport).timeline.projectTimeline(projectId: 3001)

        XCTAssertEqual(events.count, 2)
        let clip = try XCTUnwrap(events[0].attachments?.first)
        XCTAssertEqual(clip.width, 1280)
        XCTAssertEqual(clip.height, 752)
        let scan = try XCTUnwrap(events[1].attachments?.first)
        XCTAssertNil(scan.width)
        XCTAssertNil(scan.height)
    }

    /// One dimension used to fail the whole read.
    func testAFeedReadsPastANoisyDimension() async throws {
        let body = """
        [
          {"id": 900, "type": "Upload", "filename": "clip.mp4", "width": 1280, "height": 752.0000000000001},
          {"id": 901, "type": "Attachment", "filename": "notes.txt", "width": null, "height": null}
        ]
        """
        let transport = MockTransport(statusCode: 200, data: Data(body.utf8), headers: ["X-Total-Count": "2"])
        let files = try await makeTestAccountClient(transport: transport).everything.everythingFiles()

        XCTAssertEqual(files.count, 2)
        XCTAssertEqual(files[0].width, 1280)
        XCTAssertEqual(files[0].height, 752)
        XCTAssertNil(files[1].height)
    }

    func testOnlyAMarkedMemberReadsAsADimension() {
        let code = emitEntityModel(schemaName: "Thing", schemas: ["Thing": ["type": "object", "properties": [
            "width": ["type": "integer", "format": "int32", "x-go-type": "types.FlexInt"],
            "position": ["type": "integer", "format": "int32"],
        ]]])
        XCTAssertTrue(code.contains("self.width = try container.decodeDimensionIfPresent(forKey: \"width\")"), code)
        XCTAssertTrue(code.contains("self.position = try container.decodeIfPresent(Int32.self, forKey: \"position\")"), code)
        XCTAssertTrue(code.contains("public var width: Int32?"), code)
    }
}
