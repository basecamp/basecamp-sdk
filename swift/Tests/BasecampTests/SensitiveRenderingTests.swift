import Foundation
import XCTest

@testable import Basecamp
@testable import BasecampGenerator
@testable import BasecampSDKCore

/// SPEC.md §9 "Bearer Members Render Redacted": a member whose
/// x-basecamp-sensitive says bearer renders as [REDACTED] in print,
/// interpolation, String(reflecting:) and dump, however the value is reached,
/// and keeps its value everywhere else.
final class SensitiveRenderingTests: XCTestCase {
    private let token = "apns-7f3a-push-token"
    private let instant = Date(timeIntervalSince1970: 1_797_000_000)

    private var device: Device {
        Device(createdAt: instant, id: 1, name: "Annie iPhone", token: token, updatedAt: instant, userId: 2, platform: .ios, uuid: "install-1")
    }

    /// Every rendering a caller reaches for, of the value and nested in an
    /// array, an optional, a dictionary and a tuple.
    private func renderings<T>(_ value: T) -> [String: String] {
        var dumped = ""
        dump(value, to: &dumped)
        var dumpedNested = ""
        dump([value], to: &dumpedNested)
        let optional: T? = value
        return [
            "interpolation": "\(value)",
            "String(describing:)": String(describing: value),
            "String(reflecting:)": String(reflecting: value),
            "array": "\([value])",
            "optional": String(describing: optional),
            "dictionary": "\(["k": value])",
            "tuple": "\((value, 1))",
            "dump": dumped,
            "dump of an array": dumpedNested,
        ]
    }

    private func assertRedacts<T>(_ value: T, _ secrets: [String], file: StaticString = #filePath, line: UInt = #line) {
        for (how, text) in renderings(value) {
            for secret in secrets {
                XCTAssertFalse(text.contains(secret), "\(how) renders \(secret): \(text)", file: file, line: line)
            }
            XCTAssertTrue(text.contains("[REDACTED]"), "\(how) shows no [REDACTED]: \(text)", file: file, line: line)
        }
    }

    func testADeviceRendersItsTokenRedactedAndTheRestAsSwiftWould() {
        assertRedacts(device, [token])
        let text = String(describing: device)
        XCTAssertTrue(text.hasPrefix("Device(createdAt: "), text)
        XCTAssertTrue(text.contains(#"name: "Annie iPhone", token: [REDACTED], "#), text)
        XCTAssertTrue(text.contains(#"uuid: Optional("install-1")"#), text)
    }

    func testTheTokenKeepsItsValueOnTheWire() throws {
        XCTAssertEqual(device.token, token)
        let wire = try XCTUnwrap(String(data: JSONEncoder().encode(device), encoding: .utf8))
        XCTAssertTrue(wire.contains(token), wire)
    }

    func testRequestBodiesRenderTheTokenRedacted() {
        assertRedacts(CreateDeviceRequest(name: "phone", platform: .ios, token: token, uuid: "u"), [token])
        assertRedacts(UpdateDeviceRequest(token: token), [token])
        XCTAssertTrue(String(describing: UpdateDeviceRequest(name: "phone")).contains("token: nil"))
    }

    /// Only bearer members redact; a person's name and email are not
    /// (SPEC.md §9), so a Person keeps Swift's own rendering.
    func testPersonDataIsNotBearerAndRendersAsSwiftWould() {
        let person = Person(id: 9, name: "Annie Example", emailAddress: "annie@example.com")
        let text = String(describing: person)
        XCTAssertTrue(text.contains("Annie Example"), text)
        XCTAssertTrue(text.contains("annie@example.com"), text)
        XCTAssertFalse(text.contains("[REDACTED]"), text)
    }

    func testAStreamTicketRendersTicketAndUrlRedacted() {
        let ticket = CreateStreamTicketResponseContent(expiresIn: 120, ticket: "tkt-secret", url: "wss://example.com/cable?ticket=tkt-secret")
        assertRedacts(ticket, ["tkt-secret"])
        XCTAssertEqual(String(describing: ticket), "CreateStreamTicketResponseContent(expiresIn: 120, ticket: [REDACTED], url: [REDACTED])")
    }

    func testAnEmptyOrNilRedactedMemberRendersAsItself() {
        XCTAssertTrue(String(describing: UpdateDeviceRequest(token: "")).contains(#"token: Optional("")"#))
        XCTAssertTrue(String(describing: CreateDeviceRequest(name: "p", platform: .ios, token: "", uuid: "u")).contains(#"token: """#))
    }

    /// Every model and request body in openapi.json with a bearer member
    /// renders it through SensitiveRendering. Read from the real spec, so a
    /// member marked tomorrow is held to it too.
    func testEveryModelWithARedactedMemberRendersItRedacted() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: root.appendingPathComponent("openapi.json"))
        let spec = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let schemas = try XCTUnwrap((spec["components"] as? [String: Any])?["schemas"] as? [String: Any])
        var checked = 0
        for (name, schema) in schemas {
            let properties = (schema as? [String: Any])?["properties"] as? [String: Any] ?? [:]
            // Read the flag here, not through the generator's isRedactedMember, so
            // a regression in that reader cannot remove its own expectation.
            let redacted = properties.filter {
                (($0.value as? [String: Any])?["x-basecamp-sensitive"] as? [String: Any])?["bearer"] as? Bool == true
            }.keys
            guard !redacted.isEmpty else { continue }
            let source = name.hasSuffix("RequestContent")
                ? emitRequestModel(schemaName: name, schemas: schemas)
                : emitEntityModel(schemaName: name, schemas: schemas)
            XCTAssertTrue(source.contains("CustomReflectable"), "\(name): no redacting rendering")
            for member in redacted {
                let camel = toCamelCase(member)
                XCTAssertTrue(source.contains("\"\(camel)\": SensitiveRendering.child(\(camel)),"), "\(name).\(member) does not render redacted:\n\(source)")
            }
            checked += 1
        }
        XCTAssertGreaterThanOrEqual(checked, 4)
        // Person's name and email are sensitive pii with redact, not bearer.
        XCTAssertFalse(emitEntityModel(schemaName: "Person", schemas: schemas).contains("CustomReflectable"))
    }



    /// Everything the SDK hands a hook, as a hook that logs it would render it.
    private final class Recording: BasecampHooks, @unchecked Sendable {
        private let lock = NSLock()
        private var _lines: [String] = []
        var lines: [String] { lock.withLock { _lines } }
        private func add(_ line: String) { lock.withLock { _lines.append(line) } }
        func onOperationStart(_ info: OperationInfo) { add(String(reflecting: info)) }
        func onOperationEnd(_ info: OperationInfo, result: OperationResult) { add("\(String(reflecting: info)) \(String(reflecting: result))") }
        func onRequestStart(_ info: RequestInfo) { add(String(reflecting: info)) }
        func onRequestEnd(_ info: RequestInfo, result: RequestResult) { add("\(String(reflecting: info)) \(String(reflecting: result))") }
        func onRetry(_ info: RequestInfo, attempt: Int, error: any Error, delaySeconds: TimeInterval) { add("\(String(reflecting: info)) \(String(reflecting: error))") }
    }

    func testHooksNeverCarryABearerValueOnSuccessOrFailure() async throws {
        let deviceJSON = #"{"id":1,"user_id":2,"name":"phone","platform":"ios","token":"\#(token)","uuid":"u","created_at":"2026-12-11T00:00:00Z","updated_at":"2026-12-11T00:00:00Z"}"#
        // Success: the token goes out in the request body and comes back in the response.
        let ok = Recording()
        _ = try await makeTestAccountClient(transport: MockTransport(statusCode: 200, data: Data(deviceJSON.utf8)), hooks: ok)
            .internal.createDevice(req: CreateDeviceRequest(name: "phone", platform: .ios, token: token, uuid: "u"))
        // Failure: a 422 whose body carries the token.
        let failed = Recording()
        let rejection = #"{"error":"Validation failed","device":{"token":"\#(token)"}}"#
        do {
            try await makeTestAccountClient(transport: MockTransport(statusCode: 422, data: Data(rejection.utf8)), hooks: failed)
                .internal.updateDevice(deviceId: 1, req: UpdateDeviceRequest(token: token))
            XCTFail("expected a 422")
        } catch let error as BasecampError {
            XCTAssertEqual(error.httpStatusCode, 422)
        }
        // A stream ticket mint: the ticket and its URL come back in the response.
        let minted = Recording()
        let mint = #"{"ticket":"tkt-7f3a-secret","expires_in":120,"url":"wss://example.com/cable?ticket=tkt-7f3a-secret"}"#
        _ = try await makeTestAccountClient(transport: MockTransport(statusCode: 200, data: Data(mint.utf8)), hooks: minted)
            .eventFeed.createStreamTicket()

        for (name, hooks) in [("success", ok), ("failure", failed), ("mint", minted)] {
            XCTAssertFalse(hooks.lines.isEmpty, "\(name): no hook fired")
            for line in hooks.lines {
                XCTAssertFalse(line.contains(token), "\(name): a hook carries the token: \(line)")
                XCTAssertFalse(line.contains("tkt-7f3a-secret"), "\(name): a hook carries the ticket: \(line)")
            }
        }
    }
}
