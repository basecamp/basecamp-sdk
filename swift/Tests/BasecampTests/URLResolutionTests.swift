import XCTest
@testable import BasecampURLResolution
@testable import BasecampSDKCore

/// SPEC §25's shared conformance vectors (conformance/vectors/url-resolution.json),
/// run in full against a client configured as the file says, plus the Swift
/// surface: the typed address, the development-host origin, the module's own
/// dependency on core alone.
final class URLResolutionTests: XCTestCase {
    private static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // BasecampTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()  // swift
        .deletingLastPathComponent()  // <repo root>

    private func account(base: String, id: String, hosts: Set<String> = []) -> AccountClient {
        BasecampClient(
            tokenProvider: StaticTokenProvider("test-token"), userAgent: "test-suite",
            config: BasecampConfig(baseURL: base, enableRetry: false, developmentHTTPHosts: hosts)
        ).forAccount(id)
    }

    /// SPEC §25 "Which configuration it reads", one base URL per case.
    func testBaseURLVectors() throws {
        let data = try Data(contentsOf: Self.repoRoot.appendingPathComponent("conformance/vectors/url-resolution-base-urls.json"))
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let cases = try XCTUnwrap(root["cases"] as? [[String: Any]])
        XCTAssertFalse(cases.isEmpty, "no cases")
        for c in cases {
            let name = try XCTUnwrap(c["name"] as? String)
            let base = try XCTUnwrap(c["base_url"] as? String)
            let url = try XCTUnwrap(c["url"] as? String)
            let want = try XCTUnwrap((c["expect"] as? [String: Any])?["outcome"] as? String)
            let got = try account(base: base, id: "1234567").resolveURL(url)
            let outcome: String
            switch got {
            case .resource: outcome = "resource"
            case .otherAccount: outcome = "other_account"
            case .unrecognized: outcome = "unrecognized"
            case .foreign: outcome = "foreign"
            case .invalid: outcome = "invalid"
            }
            XCTAssertEqual(outcome, want, name)
        }
    }

    func testConformanceVectors() throws {
        let data = try Data(contentsOf: Self.repoRoot.appendingPathComponent("conformance/vectors/url-resolution.json"))
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let config = try XCTUnwrap(root["config"] as? [String: Any])
        let cases = try XCTUnwrap(root["cases"] as? [[String: Any]])
        XCTAssertFalse(cases.isEmpty, "no cases")
        let account = account(
            base: try XCTUnwrap(config["base_url"] as? String), id: try XCTUnwrap(config["account_id"] as? String))

        var ran = 0
        for c in cases {
            let name = c["name"] as? String ?? "?"
            let url = try XCTUnwrap(c["url"] as? String, name)
            let origins = c["origins"] as? [String] ?? []
            let expect = try XCTUnwrap(c["expect"] as? [String: Any], name)
            ran += 1

            if expect["error"] != nil {
                XCTAssertThrowsError(try account.resolveURL(url, origins: origins), name) { error in
                    guard case BasecampError.usage = error else { return XCTFail("\(name): want usage, got \(error)") }
                }
                continue
            }
            let got: ResolvedURL
            do { got = try account.resolveURL(url, origins: origins) } catch {
                XCTFail("\(name): unexpected error \(error)")
                continue
            }
            let wantAccount = expect["account_id"] as? String
            let want: ResolvedURL
            switch try XCTUnwrap(expect["outcome"] as? String, name) {
            case "resource":
                let params: [ResourceParam] = try (expect["params"] as? [[String: Any]] ?? []).map { p in
                    let pname = try XCTUnwrap(p["name"] as? String, name)
                    if let date = p["value"] as? String { return ResourceParam(name: pname, value: .date(date)) }
                    return ResourceParam(name: pname, value: .id(try XCTUnwrap((p["value"] as? NSNumber)?.intValue, name)))
                }
                want = .resource(ResourceRef(
                    kind: try XCTUnwrap(ResourceKind(rawValue: try XCTUnwrap(expect["kind"] as? String, name)), name),
                    operation: try XCTUnwrap(expect["operation"] as? String, name),
                    accountId: try XCTUnwrap(wantAccount, name),
                    bucketId: (expect["bucket_id"] as? NSNumber)?.intValue,
                    params: params,
                    anchor: (expect["anchor"] as? NSNumber)?.intValue,
                    hasUnappliedQuery: (expect["has_unapplied_query"] as? Bool) ?? false))
            case "other_account": want = .otherAccount(accountId: try XCTUnwrap(wantAccount, name))
            case "unrecognized": want = .unrecognized(accountId: wantAccount)
            case "foreign": want = .foreign
            case "invalid": want = .invalid
            case let other: XCTFail("\(name): unknown outcome \(other)"); continue
            }
            XCTAssertEqual(got, want, name)
        }
        XCTAssertEqual(ran, cases.count)
        print("URL resolution vectors: \(ran) cases")
    }

    func testTheKindEnumIsTheTable() throws {
        let data = try Data(contentsOf: Self.repoRoot.appendingPathComponent("spec/resource-routes.json"))
        let table = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let kinds = try XCTUnwrap(table["kinds"] as? [[String: Any]]).compactMap { $0["kind"] as? String }
        XCTAssertEqual(ResourceKind.allCases.map(\.rawValue), kinds)
    }

    func testTheAddressCarriesTheReadsLabels() throws {
        let account = account(base: "https://3.basecampapi.com", id: "1234567")
        func address(_ url: String) throws -> ResourceAddress {
            guard case .resource(let ref) = try account.resolveURL(url) else {
                throw XCTSkip("not a resource: \(url)")
            }
            return ref.address
        }
        XCTAssertEqual(try address("https://3.basecamp.com/1234567/buckets/9/todos/42"), .todo(todoId: 42))
        XCTAssertEqual(try address("https://app.basecamp.com/1234567/buckets/9/chats/5@6"),
                       .campfireLine(campfireId: 5, lineId: 6))
        XCTAssertEqual(try address("https://3.basecampapi.com/1234567/schedule_entries/7/occurrences/20240229.json"),
                       .scheduleEntryOccurrence(entryId: 7, date: "2024-02-29"))
        XCTAssertEqual(try address("https://3.basecamp.com/1234567/buckets/9/chats/5/integrations/8"),
                       .chatbot(bucketId: 9, campfireId: 5, chatbotId: 8))

        guard case .resource(let ref) = try account.resolveURL(
            "https://3.basecamp.com/1234567/buckets/9/messages/3#__recording_11") else { return XCTFail() }
        XCTAssertEqual(ref.kind, .message)
        XCTAssertEqual(ref.operation, "GetMessage")
        XCTAssertEqual(ref.bucketId, 9)
        XCTAssertEqual(ref.id("messageId"), 3)
        XCTAssertNil(ref.id("todoId"))
        XCTAssertNil(ref.date("messageId"))
        XCTAssertEqual(ref.anchor, 11)
        XCTAssertEqual(ResolvedURL.resource(ref).accountId, "1234567")
    }

    func testEveryKindHasAnAddress() throws {
        // Every table path, resolved with ids 2, 3, 4…, gives an address whose
        // case is its kind (the generated switch covers every kind; this
        // checks each case reads its own params).
        let data = try Data(contentsOf: Self.repoRoot.appendingPathComponent("spec/resource-routes.json"))
        let table = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let account = account(base: "https://3.basecampapi.com", id: "1234567")
        var checked = 0
        for kind in try XCTUnwrap(table["kinds"] as? [[String: Any]]) {
            for path in try XCTUnwrap(kind["paths"] as? [String]) {
                var n = 1
                let concrete = path.replacingOccurrences(
                    of: #"\{date\}"#, with: "2024-01-31", options: .regularExpression)
                var url = ""
                var rest = Substring(concrete)
                while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
                    n += 1
                    url += rest[..<open] + String(n)
                    rest = rest[rest.index(after: close)...]
                }
                url += rest
                guard case .resource(let ref) = try account.resolveURL("https://3.basecamp.com/1234567/" + url) else {
                    XCTFail("\(path) did not resolve")
                    continue
                }
                XCTAssertEqual(ref.kind.rawValue, kind["kind"] as? String, path)
                // The address is the kind's case, carrying the params by name,
                // in order, with their values.
                let address = Mirror(reflecting: ref.address)
                // A kind with no label (a singleton, GetMyNote) is a case with
                // no payload: its name is the address, and its params are empty.
                guard let payload = address.children.first else {
                    XCTAssertTrue(ref.params.isEmpty, path)
                    XCTAssertEqual(
                        "\(ref.address)", ref.kind.rawValue.prefix(1).lowercased() + ref.kind.rawValue.dropFirst(), path)
                    checked += 1
                    continue
                }
                XCTAssertEqual(payload.label, ref.kind.rawValue.prefix(1).lowercased() + ref.kind.rawValue.dropFirst(), path)
                let values = Mirror(reflecting: payload.value).children.map { child -> ResourceParam in
                    let value: ResourceParam.Value = (child.value as? Int).map { .id($0) } ?? .date(child.value as! String)
                    return ResourceParam(name: child.label ?? "", value: value)
                }
                // A one-label case's payload is the value itself, not a tuple.
                let flattened = values.isEmpty
                    ? [ResourceParam(name: ref.params.first?.name ?? "", value: (payload.value as? Int).map { .id($0) } ?? .date("\(payload.value)"))]
                    : values
                XCTAssertEqual(flattened, ref.params, path)
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, 0)
    }

    func testADevelopmentHostOrigin() throws {
        let account = account(base: "http://bc3.example.test:3001", id: "1234567", hosts: ["bc3.example.test"])
        let got = try account.resolveURL(
            "http://bc3.example.test:3000/1234567/buckets/2000001/todos/2000002", origins: ["http://bc3.example.test:3000"])
        guard case .resource(let ref) = got else { return XCTFail("\(got)") }
        XCTAssertEqual(ref.address, .todo(todoId: 2000002))
        XCTAssertThrowsError(try account.resolveURL("x", origins: ["http://other.example.test"]))
        XCTAssertThrowsError(try account.resolveURL("x", origins: ["https://app.example.test/path"]))
        // The base URL's own origin is accepted without being passed.
        XCTAssertEqual(try account.resolveURL("http://bc3.example.test:3001/1234567/todos/5"), .resource(ResourceRef(
            kind: .todo, operation: "GetTodo", accountId: "1234567", bucketId: nil,
            params: [ResourceParam(name: "todoId", value: .id(5))], anchor: nil, hasUnappliedQuery: false)))
    }

    func testABaseURLIsReadAsAURLParserReadsIt() throws {
        // A configured base URL is the program's own, read leniently as Go's
        // url.Parse reads it: a padded default port still finds its family.
        let account = account(base: "https://3.basecampapi.com:000443", id: "1234567")
        XCTAssertEqual(try account.resolveURL("https://app.basecamp.com/1234567/todos/42"), .resource(ResourceRef(
            kind: .todo, operation: "GetTodo", accountId: "1234567", bucketId: nil,
            params: [ResourceParam(name: "todoId", value: .id(42))], anchor: nil, hasUnappliedQuery: false)))
    }

    func testTheEmittedTableCarriesTheTablesFingerprint() throws {
        let data = try Data(contentsOf: Self.repoRoot.appendingPathComponent("spec/resource-routes.json"))
        let emitted = try String(
            contentsOf: Self.repoRoot.appendingPathComponent("swift/Sources/Basecamp/Generated/ResourceRoutes.swift"),
            encoding: .utf8)
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in data { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        let hex = String(hash, radix: 16)
        XCTAssertTrue(emitted.contains("fingerprint (FNV-1a 64): " + String(repeating: "0", count: 16 - hex.count) + hex))
    }
}
