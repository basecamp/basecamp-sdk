import XCTest
@testable import Basecamp
@testable import BasecampSDKCore
@testable import BasecampGenerator

/// SPEC §10 "Open Enums" and "Date/Time Fields": the typed values decode
/// themselves, whatever decoder a caller hands them to.
final class TypedValuesTests: XCTestCase {
    // MARK: - Open enums

    /// Every open enum in the SDK, by its OpenAPI schema name, with the raw values
    /// its `allKnown` lists and a round-trip through the type itself.
    private struct EnumProbe: Sendable {
        let allKnown: [String]
        /// Decodes a JSON string through the type and re-encodes it; returns the
        /// re-encoded raw string and whether the decoded value is known. "Known"
        /// takes both of the type's own answers — `isKnown`, a literal table, and
        /// membership in `allKnown`, the constants — so a value either one
        /// misses reads as unknown.
        let roundTrip: @Sendable (String) throws -> (encoded: String, known: Bool)
        /// `isKnown` and `isUnknown` for a raw value built with `init(rawValue:)`.
        let introspect: @Sendable (String) -> (isKnown: Bool, isUnknown: Bool)
    }

    private static func probe<E: Codable & RawRepresentable & Hashable & Sendable>(
        _: E.Type, allKnown: [E], isKnown: @escaping @Sendable (E) -> Bool, isUnknown: @escaping @Sendable (E) -> Bool
    ) -> EnumProbe where E.RawValue == String {
        EnumProbe(allKnown: allKnown.map(\.rawValue), roundTrip: { raw in
            let json = try JSONEncoder().encode([raw])
            let decoded = try JSONDecoder().decode([E].self, from: json)[0]
            let reencoded = try JSONDecoder().decode([String].self, from: JSONEncoder().encode([decoded]))[0]
            return (reencoded, isKnown(decoded) && allKnown.contains(decoded))
        }, introspect: { raw in
            let value = E(rawValue: raw)!
            return (isKnown(value), isUnknown(value))
        })
    }

    private static let probes: [String: EnumProbe] = [
        "AdmissionsPolicy": probe(AdmissionsPolicy.self, allKnown: AdmissionsPolicy.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "DevicePlatform": probe(DevicePlatform.self, allKnown: DevicePlatform.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "EmbedStatus": probe(EmbedStatus.self, allKnown: EmbedStatus.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "FilingStatus": probe(FilingStatus.self, allKnown: FilingStatus.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "FirstWeekDay": probe(FirstWeekDay.self, allKnown: FirstWeekDay.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "GoogleDocumentType": probe(GoogleDocumentType.self, allKnown: GoogleDocumentType.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "NotificationSettingsState": probe(NotificationSettingsState.self, allKnown: NotificationSettingsState.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "ProjectConstructionStatus": probe(ProjectConstructionStatus.self, allKnown: ProjectConstructionStatus.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "ProjectPurpose": probe(ProjectPurpose.self, allKnown: ProjectPurpose.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "ProjectStatus": probe(ProjectStatus.self, allKnown: ProjectStatus.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "RecordingStatus": probe(RecordingStatus.self, allKnown: RecordingStatus.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "RecordingType": probe(RecordingType.self, allKnown: RecordingType.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "RecurrenceFrequency": probe(RecurrenceFrequency.self, allKnown: RecurrenceFrequency.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
        "TemplateAnchorKind": probe(TemplateAnchorKind.self, allKnown: TemplateAnchorKind.allKnown, isKnown: \.isKnown, isUnknown: \.isUnknown),
    ]

    private func openAPISchemas() throws -> [String: Any] {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: repoRoot.appendingPathComponent("openapi.json"))
        // Through the generator's collapse: openapi.json writes each open enum as
        // anyOf [known values, string].
        let spec = try collapseOpenEnums(XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any]))
        let components = try XCTUnwrap(spec["components"] as? [String: Any])
        return try XCTUnwrap(components["schemas"] as? [String: Any])
    }

    /// The enum schemas in openapi.json are exactly the ones probed here, and
    /// each type's `allKnown` is its schema's `enum` list in order. A new enum
    /// schema fails this until it is added to `probes`.
    func testEveryOpenAPIEnumIsAnOpenEnumListingEveryValue() throws {
        let schemas = try openAPISchemas()
        var specEnums: [String: [String]] = [:]
        for (name, value) in schemas {
            guard let schema = value as? [String: Any], let values = schema["enum"] as? [String] else { continue }
            XCTAssertEqual(schema["x-basecamp-open-enum"] as? Bool, true, "\(name) is not marked open")
            specEnums[name] = values
        }
        XCTAssertEqual(Set(specEnums.keys), Set(Self.probes.keys))
        for (name, values) in specEnums {
            XCTAssertEqual(Self.probes[name]?.allKnown, values, name)
        }
        XCTAssertEqual(specEnums["RecordingType"]?.count, 65)
    }

    /// Every value of every enum in openapi.json — all 65 recording types
    /// included — decodes as known (`isKnown` and in `allKnown`) and re-encodes
    /// byte-identically. Driven by the spec's lists, not the types' own.
    func testEveryKnownValueDecodesKnownAndRoundTrips() throws {
        var checked = 0
        for (name, value) in try openAPISchemas() {
            guard let values = (value as? [String: Any])?["enum"] as? [String] else { continue }
            let probe = try XCTUnwrap(Self.probes[name], name)
            for raw in values {
                XCTAssertTrue(probe.introspect(raw) == (true, false), "\(name).\(raw) introspects as unknown")
                let (encoded, known) = try probe.roundTrip(raw)
                XCTAssertTrue(known, "\(name).\(raw) decoded as unknown")
                XCTAssertEqual(encoded, raw, "\(name).\(raw)")
                checked += 1
            }
        }
        XCTAssertEqual(checked, 3 + 2 + 3 + 4 + 7 + 4 + 5 + 4 + 4 + 7 + 6 + 65 + 9)
    }

    func testUnknownValueDecodesAndReencodesUnchanged() throws {
        for (name, probe) in Self.probes {
            let (encoded, known) = try probe.roundTrip("incinerated::Value_9")
            XCTAssertFalse(known, name)
            XCTAssertEqual(encoded, "incinerated::Value_9", name)
        }
        let status = try JSONDecoder().decode(ProjectStatus.self, from: Data(#""incinerated""#.utf8))
        XCTAssertEqual(status, ProjectStatus(rawValue: "incinerated"))
        XCTAssertEqual(status.rawValue, "incinerated")
        XCTAssertTrue(status.isUnknown)
        XCTAssertFalse(status.isKnown)
        XCTAssertFalse(ProjectStatus.allKnown.contains(status))
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(status), as: UTF8.self), #""incinerated""#)
    }

    /// A frequency BC3 adds later decodes inside the model and keeps its raw value.
    func testUnknownRecurrenceFrequencyDecodesInTheModel() throws {
        let json = #"{"frequency":"every_fortnight","hour":9,"minute":30,"start_date":"2026-01-05","days":null}"#
        // The services decode with .convertFromSnakeCase; so does this.
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let schedule = try decoder.decode(RecurrenceSchedule.self, from: Data(json.utf8))
        XCTAssertTrue(schedule.frequency.isUnknown)
        XCTAssertEqual(schedule.frequency.rawValue, "every_fortnight")
        XCTAssertFalse(RecurrenceFrequency.allKnown.contains(schedule.frequency))
    }

    /// The line a campfire reply quotes carries the recording's own status and
    /// type, open like theirs: a known value is its constant, and one BC3 adds
    /// later decodes inside the model and re-encodes as sent.
    func testCampfireLineOriginalStatusAndTypeAreOpenEnums() throws {
        let fixtures = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("spec/fixtures/campfires")
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        func original(_ name: String) throws -> CampfireLineOriginal {
            let data = try Data(contentsOf: fixtures.appendingPathComponent(name))
            return try XCTUnwrap(decoder.decode(CampfireLine.self, from: data).original)
        }

        let known = try original("reply_line_get.json")
        XCTAssertEqual(known.status, RecordingStatus.active)
        XCTAssertEqual(known.type, RecordingType.chatLinesText)

        let unknown = try original("reply_line_unknown_original.json")
        XCTAssertTrue(unknown.status.isUnknown)
        XCTAssertEqual(unknown.status.rawValue, "frozen")
        XCTAssertTrue(unknown.type.isUnknown)
        XCTAssertEqual(unknown.type.rawValue, "Chat::Lines::Poll")
        let reencoded = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(unknown)) as? [String: Any]
        )
        XCTAssertEqual(reencoded["status"] as? String, "frozen")
        XCTAssertEqual(reencoded["type"] as? String, "Chat::Lines::Poll")
    }

    /// A known value matches only itself: case-sensitive, no trimming.
    func testNearMissesOfKnownValuesStayUnknown() {
        XCTAssertTrue(ProjectStatus(rawValue: "Active").isUnknown)
        XCTAssertTrue(ProjectStatus(rawValue: " active").isUnknown)
        XCTAssertTrue(RecordingType(rawValue: "kanban::card").isUnknown)
        XCTAssertTrue(RecordingType(rawValue: "KanbanCard").isUnknown)
        XCTAssertTrue(RecordingStatus(rawValue: "").isUnknown)
        for (name, probe) in Self.probes {
            XCTAssertTrue(probe.introspect("incinerated::Value_9") == (false, true), name)
        }
    }

    func testKnownValuesMapToTheirNamedCases() {
        XCTAssertEqual(RecordingType(rawValue: "Chat::Lines::Text"), .chatLinesText)
        XCTAssertEqual(RecordingType(rawValue: "Kanban::Card"), .kanbanCard)
        XCTAssertEqual(RecordingType(rawValue: "Client::Approval::Response"), .clientApprovalResponse)
        XCTAssertEqual(ProjectPurpose(rawValue: "company_hq"), .companyHq)
        XCTAssertEqual(EmbedStatus(rawValue: "not_found"), .notFound)
        XCTAssertEqual(RecordingStatus(rawValue: "copying"), .copying)
        XCTAssertEqual(RecordingType.kanbanCard.rawValue, "Kanban::Card")
        XCTAssertEqual(ProjectPurpose.companyHq.description, "company_hq")
        XCTAssertEqual(ProjectPurpose(rawValue: "company_hq").description, "company_hq")
    }

    /// A `switch` matches the constants by value, and an unknown value falls to
    /// `default` — which every switch over an open enum must have.
    func testSwitchMatchesConstantsAndFallsToDefault() {
        func name(_ type: RecordingType) -> String {
            switch type {
            case .chatLinesText: return "chat"
            case .kanbanCard: return "card"
            default: return "other:" + type.rawValue
            }
        }
        XCTAssertEqual(name(RecordingType(rawValue: "Chat::Lines::Text")), "chat")
        XCTAssertEqual(name(.kanbanCard), "card")
        XCTAssertEqual(name(RecordingType(rawValue: "Kanban::Lane")), "other:Kanban::Lane")
    }

    /// A caller-built value spelling a known value is that value.
    func testRawValueSpellingAKnownValueEqualsAndHashesAsIt() {
        XCTAssertEqual(RecordingStatus(rawValue: "active"), .active)
        XCTAssertFalse(RecordingStatus(rawValue: "active").isUnknown)
        XCTAssertEqual(Set([RecordingStatus(rawValue: "active"), .active]).count, 1)
        XCTAssertNotEqual(RecordingStatus(rawValue: "x"), RecordingStatus(rawValue: "y"))
    }

    /// Request bodies send the raw string, including a value the SDK lacks.
    func testRequestSendsRawStringIncludingUnknown() throws {
        let known = try JSONSerialization.jsonObject(with: BaseService.encoder.encode(
            CreateProjectRequest(admissions: .employee, name: "P", purpose: .companyHq))) as? [String: Any]
        XCTAssertEqual(known?["purpose"] as? String, "company_hq")
        XCTAssertEqual(known?["admissions"] as? String, "employee")
        let unknown = try JSONSerialization.jsonObject(with: BaseService.encoder.encode(
            CreateProjectRequest(name: "P", purpose: ProjectPurpose(rawValue: "handbook")))) as? [String: Any]
        XCTAssertEqual(unknown?["purpose"] as? String, "handbook")
    }

    // MARK: - Enum case identifiers (generator)

    func testCaseIdentifiers() {
        XCTAssertEqual(enumCaseIdentifier("Chat::Lines::Text"), "chatLinesText")
        XCTAssertEqual(enumCaseIdentifier("Kanban::Card"), "kanbanCard")
        XCTAssertEqual(enumCaseIdentifier("company_hq"), "companyHq")
        XCTAssertEqual(enumCaseIdentifier("not_found"), "notFound")
        XCTAssertEqual(enumCaseIdentifier("AutolinkedImage"), "autolinkedImage")
        XCTAssertEqual(enumCaseIdentifier("Client::Approval::Response"), "clientApprovalResponse")
        XCTAssertEqual(enumCaseIdentifier("3d-view"), "_3dView")
        XCTAssertEqual(swiftCaseName(enumCaseIdentifier("default")), "`default`")
        XCTAssertEqual(swiftCaseName(enumCaseIdentifier("Sunday")), "sunday")
    }

    /// Identifiers are unique across every enum's values.
    func testEveryEnumsIdentifiersAreDistinct() throws {
        for (name, probe) in Self.probes {
            let ids = openEnumCaseIdentifiers(typeName: name, values: probe.allKnown).map(\.identifier)
            XCTAssertEqual(Set(ids).count, ids.count, name)
        }
    }

    // MARK: - Instants

    /// 2022-10-28T08:23:58.169Z as seconds since 1970.
    private let leto: Double = 1_666_945_438.169

    private struct Stamped: Codable { let at: Date }

    func testInstantDecodesWithAndWithoutFractionAndWithZOrOffset() throws {
        let cases: [(String, Double)] = [
            ("2022-10-28T08:23:58.169Z", leto),
            ("2022-10-28T13:53:58.169+05:30", leto),
            ("2022-10-28T03:23:58.169-05:00", leto),
            ("2022-10-28T08:23:58Z", 1_666_945_438),
            ("2022-10-28T08:23:58+00:00", 1_666_945_438),
            ("2022-10-28t08:23:58.169z", leto),
            ("2022-10-28T08:23:58.169000Z", leto),
            ("2022-10-28T08:23:58.1Z", 1_666_945_438.1),
            ("1969-12-31T23:59:59Z", -1),
            ("2024-02-29T00:00:00Z", 1_709_164_800),
        ]
        for (wire, seconds) in cases {
            let date = try XCTUnwrap(WireInstant.parse(wire), wire)
            XCTAssertEqual(date.timeIntervalSince1970, seconds, accuracy: 0.0005, wire)
            XCTAssertEqual(WireInstant.format(date), WireInstant.format(Date(timeIntervalSince1970: seconds)), wire)
        }
        XCTAssertEqual(WireInstant.format(WireInstant.parse("2022-10-28T13:53:58.169+05:30")!), "2022-10-28T08:23:58.169Z")
        XCTAssertEqual(WireInstant.format(WireInstant.parse("2022-10-28T08:23:58Z")!), "2022-10-28T08:23:58.000Z")
    }

    func testInstantRejectsWhatIsNotRFC3339() {
        for bad in ["", "2022-10-28", "2022-10-28T08:23:58", "2022-10-28T08:23:58.Z", "2022-10-28 08:23:58Z",
                    "2022-10-28T24:00:00Z", "2022-02-30T08:23:58Z", "2022-10-28T08:23:58+0530",
                    "2022-10-28T08:23:58Zjunk", "1666945438"] {
            XCTAssertNil(WireInstant.parse(bad), bad)
        }
    }

    /// Every millisecond of a second, at epochs from year 0001 to 9999, parses
    /// and formats back to the identical string: a `Date` carries BC3's
    /// millisecond precision without loss.
    func testEveryMillisecondRoundTripsExactlyThroughDate() throws {
        let seconds = ["0001-01-01T00:00:00", "1969-12-31T23:59:59", "1970-01-01T00:00:00", "2001-01-01T00:00:00",
                       "2022-10-28T08:23:58", "2038-01-19T03:14:07", "9999-12-31T23:59:59"]
        var checked = 0
        for second in seconds {
            for ms in 0..<1000 {
                let wire = second + "." + String(format: "%03d", ms) + "Z"
                let date = try XCTUnwrap(WireInstant.parse(wire), wire)
                XCTAssertEqual(WireInstant.format(date), wire)
                // And through a model's coding, under a hostile coder strategy.
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .secondsSince1970
                let model = try decoder.decode(WireInstantProbe.self, from: Data(#"{"at":"\#(wire)"}"#.utf8))
                XCTAssertEqual(model.at, date, wire)
                checked += 1
            }
        }
        XCTAssertEqual(checked, 7000)
        XCTAssertEqual(WireInstant.format(Date(timeIntervalSince1970: leto)), "2022-10-28T08:23:58.169Z")
        XCTAssertEqual(WireInstant.format(Date(timeIntervalSince1970: -0.5)), "1969-12-31T23:59:59.500Z")
        XCTAssertEqual(WireInstant.format(Date(timeIntervalSince1970: -0.001)), "1969-12-31T23:59:59.999Z")
        // Sub-millisecond is rounded to the nearest millisecond, carrying into the second.
        XCTAssertEqual(WireInstant.format(Date(timeIntervalSince1970: 0.9996)), "1970-01-01T00:00:01.000Z")
        XCTAssertEqual(WireInstant.format(WireInstant.parse("2022-10-28T08:23:58.169499Z")!), "2022-10-28T08:23:58.169Z")
    }

    /// An instant with no RFC 3339 spelling fails the encode; it never traps.
    func testUnspellableInstantThrowsOnEncode() {
        XCTAssertNil(WireInstant.format(Date(timeIntervalSince1970: .nan)))
        XCTAssertNil(WireInstant.format(.distantFuture.addingTimeInterval(1e12)))
        XCTAssertNil(WireInstant.format(Date(timeIntervalSince1970: -62_167_219_200.001)))
        XCTAssertEqual(WireInstant.format(Date(timeIntervalSince1970: -62_167_219_200)), "0000-01-01T00:00:00.000Z")
        XCTAssertEqual(WireInstant.format(Date(timeIntervalSince1970: 253_402_300_799.999)), "9999-12-31T23:59:59.999Z")
        XCTAssertNil(WireInstant.format(Date(timeIntervalSince1970: 253_402_300_800)))
        for bad in [Date(timeIntervalSince1970: .infinity), Date(timeIntervalSince1970: 1e15)] {
            XCTAssertThrowsError(try JSONEncoder().encode(WireInstantProbe(at: bad))) { error in
                guard case EncodingError.invalidValue = error else { return XCTFail("\(error)") }
            }
        }
    }

    /// The three member shapes the generator emits: required, required and
    /// nullable (key must be present), optional.
    func testInstantMemberShapes() throws {
        let decoder = JSONDecoder()
        XCTAssertThrowsError(try decoder.decode(WireInstantProbe.self, from: Data(#"{}"#.utf8)))
        XCTAssertThrowsError(try decoder.decode(WireInstantProbe.self, from: Data(#"{"at":null}"#.utf8)))
        XCTAssertThrowsError(try decoder.decode(WireInstantProbe.self, from: Data(#"{"at":"2022-10-28"}"#.utf8)))
        XCTAssertThrowsError(try decoder.decode(WireInstantProbe.self, from: Data(#"{"at":1666945438}"#.utf8)))

        let nullable = try decoder.decode(WireInstantProbe.Nullable.self, from: Data(#"{"at":null}"#.utf8))
        XCTAssertNil(nullable.at)
        XCTAssertThrowsError(try decoder.decode(WireInstantProbe.Nullable.self, from: Data(#"{}"#.utf8)))
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(nullable), as: UTF8.self), #"{"at":null}"#)

        let absent = try decoder.decode(WireInstantProbe.IfPresent.self, from: Data(#"{}"#.utf8))
        XCTAssertNil(absent.at)
        XCTAssertNil(try decoder.decode(WireInstantProbe.IfPresent.self, from: Data(#"{"at":null}"#.utf8)).at)
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(absent), as: UTF8.self), #"{}"#)
        let present = try decoder.decode(WireInstantProbe.IfPresent.self, from: Data(#"{"at":"2022-10-28T13:53:58.169+05:30"}"#.utf8))
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(present), as: UTF8.self), #"{"at":"2022-10-28T08:23:58.169Z"}"#)
    }

    /// Every generated model with a `Date` member codes it itself: it has an
    /// explicit `init(from:)`, and never hands a `Date` to the coder
    /// (`decode(Date`, `encode(self.x` of a `Date`). A model left on
    /// synthesized Codable would read its instants through the consumer's
    /// `dateDecodingStrategy`.
    func testEveryGeneratedModelWithAnInstantCodesItItself() throws {
        let models = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/Basecamp/Generated/Models")
        let files = try FileManager.default.contentsOfDirectory(atPath: models.path).filter { $0.hasSuffix(".swift") }
        var withInstants = 0
        for name in files {
            let source = try String(contentsOf: models.appendingPathComponent(name), encoding: .utf8)
            let dateMembers = source.split(separator: "\n").compactMap { line -> String? in
                let parts = line.trimmingCharacters(in: .whitespaces).split(separator: " ")
                guard parts.count == 4, parts[0] == "public", parts[1] == "let" || parts[1] == "var",
                      parts[3] == "Date" || parts[3] == "Date?" else { return nil }
                return String(parts[2].dropLast())
            }
            XCTAssertFalse(source.contains("[Date") || source.contains(": Date]"), "\(name) nests a Date")
            guard !dateMembers.isEmpty else { continue }
            withInstants += 1
            XCTAssertTrue(source.contains("public init(from decoder: any Decoder)"), name)
            XCTAssertFalse(source.contains("(Date.self") || source.contains("(Date?.self"), name)
            for member in dateMembers {
                XCTAssertTrue(source.contains("self.\(member) = try container.decodeWireInstant"), "\(name).\(member) decode")
                XCTAssertTrue(source.contains("try container.encodeWireInstant(self.\(member),")
                              || source.contains("try container.encodeWireInstantIfPresent(self.\(member),"), "\(name).\(member) encode")
            }
        }
        XCTAssertGreaterThan(withInstants, 50)
    }

    // MARK: - CalendarDate

    func testCalendarDateDecodesAndReencodesIdentically() throws {
        for wire in ["2024-02-29", "2024-12-31", "0001-01-01", "1969-12-31", "2000-02-29"] {
            let date = try JSONDecoder().decode([CalendarDate].self, from: Data("[\"\(wire)\"]".utf8))[0]
            XCTAssertEqual(date.description, wire)
            XCTAssertEqual(String(decoding: try JSONEncoder().encode([date]), as: UTF8.self), "[\"\(wire)\"]")
        }
        let leap = try XCTUnwrap(CalendarDate("2024-02-29"))
        XCTAssertEqual([leap.year, leap.month, leap.day], [2024, 2, 29])
        XCTAssertLessThan(CalendarDate("2024-02-29")!, CalendarDate("2024-03-01")!)
    }

    func testCalendarDateRejectsNonCanonicalAndImpossibleDays() {
        for bad in ["2023-02-29", "1900-02-29", "2024-13-01", "2024-04-31", "2024-00-10", "2024-2-29",
                    "24-02-29", "2024-02-29T00:00:00Z", " 2024-02-29", "2024/02/29", ""] {
            XCTAssertNil(CalendarDate(bad), bad)
        }
        XCTAssertThrowsError(try JSONDecoder().decode([CalendarDate].self, from: Data(#"["2024-02-29T00:00:00Z"]"#.utf8)))
    }

    /// A date-only value has no zone: the day an instant falls on depends on the
    /// zone asked, and the day itself never moves.
    func testCalendarDateDoesNotShiftAcrossTimeZones() throws {
        let instant = try XCTUnwrap(WireInstant.parse("2024-02-29T23:30:00Z"))
        XCTAssertEqual(CalendarDate(instant, in: TimeZone(identifier: "UTC")!)?.description, "2024-02-29")
        XCTAssertEqual(CalendarDate(instant, in: TimeZone(identifier: "Asia/Tokyo")!)?.description, "2024-03-01")
        XCTAssertEqual(CalendarDate(instant, in: TimeZone(identifier: "America/Los_Angeles")!)?.description, "2024-02-29")
        let day = try XCTUnwrap(CalendarDate("2024-02-29"))
        for zone in ["UTC", "Asia/Tokyo", "America/Los_Angeles", "Pacific/Kiritimati", "Pacific/Pago_Pago"] {
            let tz = TimeZone(identifier: zone)!
            XCTAssertEqual(CalendarDate(day.startOfDay(in: tz), in: tz), day, zone)
        }
    }

    /// An instant whose local day has no `YYYY-MM-DD` spelling is no day: nil,
    /// never a trap or a `00-1-12-31` that its own decoder refuses.
    func testCalendarDateFromAnInstantRefusesWhatHasNoDay() throws {
        let utc = TimeZone(identifier: "UTC")!
        let westOfUTC = TimeZone(secondsFromGMT: -3600)!
        let eastOfUTC = TimeZone(secondsFromGMT: 3600)!
        for bad in [Date(timeIntervalSince1970: .nan), Date(timeIntervalSince1970: .infinity),
                    Date(timeIntervalSince1970: -.infinity), Date(timeIntervalSince1970: 1e300),
                    Date(timeIntervalSince1970: -1e300)] {
            XCTAssertNil(CalendarDate(bad, in: utc), "\(bad.timeIntervalSince1970)")
        }
        let yearZero = try XCTUnwrap(WireInstant.parse("0000-01-01T00:00:00Z"))
        XCTAssertNil(CalendarDate(yearZero, in: westOfUTC))
        XCTAssertEqual(CalendarDate(yearZero, in: utc)?.description, "0000-01-01")
        let lastSecond = try XCTUnwrap(WireInstant.parse("9999-12-31T23:59:59Z"))
        XCTAssertEqual(CalendarDate(lastSecond, in: utc)?.description, "9999-12-31")
        XCTAssertNil(CalendarDate(lastSecond, in: eastOfUTC))
    }

    /// `startOfDay` is proleptic Gregorian like the rest of the type, so it
    /// round-trips before the 1582 Julian cutover Foundation's `.gregorian`
    /// calendar applies, and lands on UTC midnight exactly in UTC.
    func testStartOfDayRoundTripsBeforeAndAfterTheJulianCutover() throws {
        let days = ["0000-01-01", "0001-01-01", "1000-06-15", "1500-03-01", "1582-10-04", "1582-10-10", "1582-10-15",
                    "1883-11-18", "1900-01-01", "1969-12-31", "2024-02-29", "9999-12-31"]
        let zones = ["UTC", "Asia/Tokyo", "America/New_York", "Europe/Amsterdam", "Pacific/Kiritimati", "Pacific/Pago_Pago"]
        for wire in days {
            let day = try XCTUnwrap(CalendarDate(wire))
            let utcStart = day.startOfDay(in: TimeZone(identifier: "UTC")!)
            XCTAssertEqual(WireInstant.format(utcStart), wire + "T00:00:00.000Z")
            for zone in zones {
                let tz = TimeZone(identifier: zone)!
                XCTAssertEqual(CalendarDate(day.startOfDay(in: tz), in: tz), day, "\(wire) in \(zone)")
            }
        }
    }

    /// Where a zone skipped midnight (São Paulo's DST began at 00:00 on
    /// 2018-11-04), the day starts at the transition: 01:00 local.
    func testStartOfDayWhereMidnightWasSkippedIsTheTransition() throws {
        let saoPaulo = TimeZone(identifier: "America/Sao_Paulo")!
        let day = try XCTUnwrap(CalendarDate("2018-11-04"))
        let start = day.startOfDay(in: saoPaulo)
        XCTAssertEqual(WireInstant.format(start), "2018-11-04T03:00:00.000Z")
        XCTAssertEqual(CalendarDate(start, in: saoPaulo), day)
        XCTAssertEqual(CalendarDate(start.addingTimeInterval(-1), in: saoPaulo)?.description, "2018-11-03")
    }

    /// Samoa skipped 2011-12-30 entirely. The days either side round-trip; the
    /// skipped day returns the instant the next day begins (documented on
    /// `startOfDay`), which reads as the 31st.
    func testStartOfDayForADayTheZoneSkippedIsWhereTheNextDayBegins() throws {
        let apia = TimeZone(identifier: "Pacific/Apia")!
        for wire in ["2011-12-29", "2011-12-31"] {
            let day = try XCTUnwrap(CalendarDate(wire))
            XCTAssertEqual(CalendarDate(day.startOfDay(in: apia), in: apia), day, wire)
        }
        let skipped = try XCTUnwrap(CalendarDate("2011-12-30")).startOfDay(in: apia)
        XCTAssertEqual(WireInstant.format(skipped), "2011-12-30T10:00:00.000Z")
        XCTAssertEqual(CalendarDate(skipped, in: apia)?.description, "2011-12-31")
        XCTAssertEqual(skipped, try XCTUnwrap(CalendarDate("2011-12-31")).startOfDay(in: apia))
    }

    // MARK: - Models under a consumer's decoder

    private let projectJSON = Data("""
        {"id": 2085958499, "status": "incinerated", "purpose": "company_hq",
         "created_at": "2022-10-28T13:53:58.169+05:30", "updated_at": "2022-11-22T17:56:27Z",
         "name": "The Leto Laptop", "description": "", "start_date": "2024-02-29", "end_date": "2024-12-31",
         "url": "https://3.basecampapi.com/1/projects/2085958499.json",
         "app_url": "https://3.basecamp.com/1/projects/2085958499"}
        """.utf8)

    /// The parsing lives in the types: a consumer's decoder with a hostile date
    /// strategy decodes the same values the SDK's own decoder does, and a
    /// consumer's encoder writes the wire strings back.
    func testModelsDecodeUnderAConsumersOwnDecoder() throws {
        let consumer = JSONDecoder()
        consumer.keyDecodingStrategy = .convertFromSnakeCase
        consumer.dateDecodingStrategy = .secondsSince1970
        let mine = try consumer.decode(Project.self, from: projectJSON)
        let sdks = try BaseService.decoder.decode(Project.self, from: projectJSON)

        XCTAssertEqual(mine.status, ProjectStatus(rawValue: "incinerated"))
        XCTAssertTrue(mine.status.isUnknown)
        XCTAssertEqual(mine.purpose, .companyHq)
        XCTAssertEqual(mine.createdAt.timeIntervalSince1970, leto, accuracy: 0.0005)
        XCTAssertEqual(mine.updatedAt.timeIntervalSince1970, 1_669_139_787)
        XCTAssertEqual(mine.startDate, CalendarDate(year: 2024, month: 2, day: 29))
        XCTAssertEqual(mine.createdAt, sdks.createdAt)
        XCTAssertEqual(mine.endDate, sdks.endDate)

        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .secondsSince1970
        let out = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(mine)) as? [String: Any])
        XCTAssertEqual(out["status"] as? String, "incinerated")
        XCTAssertEqual(out["purpose"] as? String, "company_hq")
        // The instants, in the SDK's one spelling: UTC with milliseconds.
        XCTAssertEqual(out["created_at"] as? String, "2022-10-28T08:23:58.169Z")
        XCTAssertEqual(out["updated_at"] as? String, "2022-11-22T17:56:27.000Z")
        // And a consumer's encoder with the default (.deferredToDate) strategy too.
        let plain = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(mine)) as? [String: Any])
        XCTAssertEqual(plain["createdAt"] as? String, "2022-10-28T08:23:58.169Z")
        XCTAssertEqual(out["start_date"] as? String, "2024-02-29")
        XCTAssertEqual(out["end_date"] as? String, "2024-12-31")
    }

    /// Request bodies keep dates as the strings the caller writes; the
    /// date-or-instant schedule bound stays a string on responses too.
    func testRequestDatesAndScheduleBoundsStayStrings() throws {
        let body = try JSONSerialization.jsonObject(with: BaseService.encoder.encode(
            CreateTodoRequest(content: "x", dueOn: "2024-02-29"))) as? [String: Any]
        XCTAssertEqual(body?["due_on"] as? String, "2024-02-29")
        let bound: String = ReplaceScheduleEntryRequest(endsAt: "2016-06-01", startsAt: "2016-06-01", summary: "s").startsAt
        XCTAssertEqual(bound, "2016-06-01")
    }
}

/// A model shaped the way the generator emits one with an instant member.
private struct WireInstantProbe: Codable {
    let at: Date
    enum CodingKeys: String, CodingKey { case at }
    init(at: Date) { self.at = at }
    init(from decoder: any Decoder) throws {
        at = try decoder.container(keyedBy: CodingKeys.self).decodeWireInstant(forKey: .at)
    }
    func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeWireInstant(at, forKey: .at)
    }

    struct Nullable: Codable {
        let at: Date?
        enum CodingKeys: String, CodingKey { case at }
        init(from decoder: any Decoder) throws {
            at = try decoder.container(keyedBy: CodingKeys.self).decodeWireInstantOrNull(forKey: .at)
        }
        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeWireInstant(at, forKey: .at)
        }
    }

    struct IfPresent: Codable {
        let at: Date?
        enum CodingKeys: String, CodingKey { case at }
        init(from decoder: any Decoder) throws {
            at = try decoder.container(keyedBy: CodingKeys.self).decodeWireInstantIfPresent(forKey: .at)
        }
        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeWireInstantIfPresent(at, forKey: .at)
        }
    }
}
