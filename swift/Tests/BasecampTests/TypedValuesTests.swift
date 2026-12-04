import XCTest
@testable import Basecamp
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
        /// re-encoded raw string and whether it decoded as a known case. "Known"
        /// is read off the case the decoder produced (`if case .unknown`), not
        /// off `isUnknown`, which re-normalizes and would excuse a known value
        /// that decoded into `.unknown`.
        let roundTrip: @Sendable (String) throws -> (encoded: String, known: Bool)
    }

    private static func probe<E: Codable & RawRepresentable>(_: E.Type, allKnown: [E], isUnknown: @escaping @Sendable (E) -> Bool) -> EnumProbe
        where E.RawValue == String {
        EnumProbe(allKnown: allKnown.map(\.rawValue)) { raw in
            let json = try JSONEncoder().encode([raw])
            let decoded = try JSONDecoder().decode([E].self, from: json)[0]
            let reencoded = try JSONDecoder().decode([String].self, from: JSONEncoder().encode([decoded]))[0]
            return (reencoded, !isUnknown(decoded))
        }
    }

    private static let probes: [String: EnumProbe] = [
        "AdmissionsPolicy": probe(AdmissionsPolicy.self, allKnown: AdmissionsPolicy.allKnown) { if case .unknown = $0 { true } else { false } },
        "EmbedStatus": probe(EmbedStatus.self, allKnown: EmbedStatus.allKnown) { if case .unknown = $0 { true } else { false } },
        "FilingStatus": probe(FilingStatus.self, allKnown: FilingStatus.allKnown) { if case .unknown = $0 { true } else { false } },
        "FirstWeekDay": probe(FirstWeekDay.self, allKnown: FirstWeekDay.allKnown) { if case .unknown = $0 { true } else { false } },
        "GoogleDocumentType": probe(GoogleDocumentType.self, allKnown: GoogleDocumentType.allKnown) { if case .unknown = $0 { true } else { false } },
        "ProjectConstructionStatus": probe(ProjectConstructionStatus.self, allKnown: ProjectConstructionStatus.allKnown) { if case .unknown = $0 { true } else { false } },
        "ProjectPurpose": probe(ProjectPurpose.self, allKnown: ProjectPurpose.allKnown) { if case .unknown = $0 { true } else { false } },
        "ProjectStatus": probe(ProjectStatus.self, allKnown: ProjectStatus.allKnown) { if case .unknown = $0 { true } else { false } },
        "RecordingStatus": probe(RecordingStatus.self, allKnown: RecordingStatus.allKnown) { if case .unknown = $0 { true } else { false } },
        "RecordingType": probe(RecordingType.self, allKnown: RecordingType.allKnown) { if case .unknown = $0 { true } else { false } },
    ]

    private func openAPISchemas() throws -> [String: Any] {
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: repoRoot.appendingPathComponent("openapi.json"))
        let spec = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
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

    /// Every known value of every enum — all 65 recording types included —
    /// decodes as a known case (not `.unknown`) and re-encodes byte-identically.
    func testEveryKnownValueDecodesKnownAndRoundTrips() throws {
        var checked = 0
        for (name, probe) in Self.probes {
            for raw in probe.allKnown {
                let (encoded, known) = try probe.roundTrip(raw)
                XCTAssertTrue(known, "\(name).\(raw) decoded as unknown")
                XCTAssertEqual(encoded, raw, "\(name).\(raw)")
                checked += 1
            }
        }
        XCTAssertEqual(checked, 3 + 3 + 4 + 7 + 4 + 4 + 4 + 7 + 6 + 65)
    }

    func testUnknownValueDecodesAndReencodesUnchanged() throws {
        for (name, probe) in Self.probes {
            let (encoded, known) = try probe.roundTrip("incinerated::Value_9")
            XCTAssertFalse(known, name)
            XCTAssertEqual(encoded, "incinerated::Value_9", name)
        }
        let status = try JSONDecoder().decode(ProjectStatus.self, from: Data(#""incinerated""#.utf8))
        XCTAssertEqual(status, .unknown("incinerated"))
        XCTAssertTrue(status.isUnknown)
        XCTAssertEqual(String(decoding: try JSONEncoder().encode(status), as: UTF8.self), #""incinerated""#)
    }

    /// A known value matches only itself: case-sensitive, no trimming.
    func testNearMissesOfKnownValuesStayUnknown() {
        XCTAssertTrue(ProjectStatus(rawValue: "Active").isUnknown)
        XCTAssertTrue(ProjectStatus(rawValue: " active").isUnknown)
        XCTAssertTrue(RecordingType(rawValue: "kanban::card").isUnknown)
        XCTAssertTrue(RecordingType(rawValue: "KanbanCard").isUnknown)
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
        if case .chatLinesText = RecordingType(rawValue: "Chat::Lines::Text") {} else {
            XCTFail("Chat::Lines::Text must be the chatLinesText case, not unknown")
        }
    }

    /// A caller-built `.unknown` spelling a known value is that value.
    func testUnknownSpellingAKnownValueEqualsAndHashesAsIt() {
        XCTAssertEqual(RecordingStatus.unknown("active"), .active)
        XCTAssertFalse(RecordingStatus.unknown("active").isUnknown)
        XCTAssertEqual(Set([RecordingStatus.unknown("active"), .active]).count, 1)
        XCTAssertNotEqual(RecordingStatus.unknown("x"), RecordingStatus.unknown("y"))
    }

    /// Request bodies send the raw string, including a value the SDK lacks.
    func testRequestSendsRawStringIncludingUnknown() throws {
        let known = try JSONSerialization.jsonObject(with: BaseService.encoder.encode(
            CreateProjectRequest(admissions: .employee, name: "P", purpose: .companyHq))) as? [String: Any]
        XCTAssertEqual(known?["purpose"] as? String, "company_hq")
        XCTAssertEqual(known?["admissions"] as? String, "employee")
        let unknown = try JSONSerialization.jsonObject(with: BaseService.encoder.encode(
            CreateProjectRequest(name: "P", purpose: .unknown("handbook")))) as? [String: Any]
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

    // MARK: - Timestamp

    /// 2022-10-28T08:23:58.169Z as seconds since 1970.
    private let leto: Double = 1_666_945_438.169

    func testTimestampDecodesWithAndWithoutFractionAndWithZOrOffset() throws {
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
            let ts = try XCTUnwrap(Timestamp(wire), wire)
            XCTAssertEqual(ts.date.timeIntervalSince1970, seconds, accuracy: 0.0005, wire)
            XCTAssertEqual(ts.description, wire)
            let decoded = try JSONDecoder().decode([Timestamp].self, from: Data("[\"\(wire)\"]".utf8))[0]
            XCTAssertEqual(decoded, ts)
            XCTAssertEqual(String(decoding: try JSONEncoder().encode([decoded]), as: UTF8.self), "[\"\(wire)\"]")
        }
        XCTAssertEqual(Timestamp("2022-10-28T13:53:58.169+05:30"), Timestamp("2022-10-28T08:23:58.169Z"))
        XCTAssertLessThan(Timestamp("2022-10-28T08:23:58Z")!, Timestamp("2022-10-28T08:23:58.169Z")!)
    }

    func testTimestampRejectsWhatIsNotRFC3339() {
        for bad in ["", "2022-10-28", "2022-10-28T08:23:58", "2022-10-28T08:23:58.Z", "2022-10-28 08:23:58Z",
                    "2022-10-28T24:00:00Z", "2022-02-30T08:23:58Z", "2022-10-28T08:23:58+0530",
                    "2022-10-28T08:23:58Zjunk", "1666945438"] {
            XCTAssertNil(Timestamp(bad), bad)
        }
        XCTAssertThrowsError(try JSONDecoder().decode([Timestamp].self, from: Data(#"["2022-10-28"]"#.utf8)))
    }

    func testTimestampFromDateSpellsUTCMilliseconds() {
        let ts = Timestamp(Date(timeIntervalSince1970: leto))
        XCTAssertEqual(ts.description, "2022-10-28T08:23:58.169Z")
        XCTAssertEqual(Timestamp(ts.description), ts)
        XCTAssertEqual(Timestamp(Date(timeIntervalSince1970: -0.5)).description, "1969-12-31T23:59:59.500Z")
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
        let instant = try XCTUnwrap(Timestamp("2024-02-29T23:30:00Z")).date
        XCTAssertEqual(CalendarDate(instant, in: TimeZone(identifier: "UTC")!).description, "2024-02-29")
        XCTAssertEqual(CalendarDate(instant, in: TimeZone(identifier: "Asia/Tokyo")!).description, "2024-03-01")
        XCTAssertEqual(CalendarDate(instant, in: TimeZone(identifier: "America/Los_Angeles")!).description, "2024-02-29")
        let day = try XCTUnwrap(CalendarDate("2024-02-29"))
        for zone in ["UTC", "Asia/Tokyo", "America/Los_Angeles", "Pacific/Kiritimati", "Pacific/Pago_Pago"] {
            let tz = TimeZone(identifier: zone)!
            XCTAssertEqual(CalendarDate(day.startOfDay(in: tz), in: tz), day, zone)
        }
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

        XCTAssertEqual(mine.status, .unknown("incinerated"))
        XCTAssertEqual(mine.purpose, .companyHq)
        XCTAssertEqual(mine.createdAt.date.timeIntervalSince1970, leto, accuracy: 0.0005)
        XCTAssertEqual(mine.startDate, CalendarDate(year: 2024, month: 2, day: 29))
        XCTAssertEqual(mine.createdAt, sdks.createdAt)
        XCTAssertEqual(mine.endDate, sdks.endDate)

        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .secondsSince1970
        let out = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(mine)) as? [String: Any])
        XCTAssertEqual(out["status"] as? String, "incinerated")
        XCTAssertEqual(out["purpose"] as? String, "company_hq")
        XCTAssertEqual(out["created_at"] as? String, "2022-10-28T13:53:58.169+05:30")
        XCTAssertEqual(out["updated_at"] as? String, "2022-11-22T17:56:27Z")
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
