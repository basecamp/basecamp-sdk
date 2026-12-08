import XCTest
@testable import Basecamp
@testable import BasecampSDKCore

final class ErrorTests: XCTestCase {

    // MARK: - Error Codes & Exit Codes

    func testAuthErrorProperties() {
        let error = BasecampError.auth(message: "Unauthorized", hint: "Check token", requestId: "req-1")
        XCTAssertEqual(error.httpStatusCode, 401)
        XCTAssertEqual(error.exitCode, 3)
        XCTAssertFalse(error.isRetryable)
        XCTAssertEqual(error.hint, "Check token")
        XCTAssertEqual(error.message, "Unauthorized")
        XCTAssertEqual(error.requestId, "req-1")
    }

    func testForbiddenErrorProperties() {
        let error = BasecampError.forbidden(message: "Denied", hint: nil, requestId: nil)
        XCTAssertEqual(error.httpStatusCode, 403)
        XCTAssertEqual(error.exitCode, 4)
        XCTAssertFalse(error.isRetryable)
    }

    func testNotFoundErrorProperties() {
        let error = BasecampError.notFound(message: "Not found", hint: nil, requestId: nil)
        XCTAssertEqual(error.httpStatusCode, 404)
        XCTAssertEqual(error.exitCode, 2)
        XCTAssertFalse(error.isRetryable)
    }

    func testRateLimitErrorProperties() {
        let error = BasecampError.rateLimit(
            message: "Rate limited", retryAfterSeconds: 30,
            hint: "Retry after 30 seconds", requestId: nil
        )
        XCTAssertEqual(error.httpStatusCode, 429)
        XCTAssertEqual(error.exitCode, 5)
        XCTAssertTrue(error.isRetryable)
    }

    func testNetworkErrorProperties() {
        let error = BasecampError.network(message: "Connection failed", cause: nil)
        XCTAssertNil(error.httpStatusCode)
        XCTAssertEqual(error.exitCode, 6)
        XCTAssertTrue(error.isRetryable)
        XCTAssertEqual(error.hint, "Check your network connection")
    }

    func testApiErrorProperties() {
        let error = BasecampError.api(message: "Server error", httpStatus: 500, hint: nil, requestId: nil, decodeFailure: nil, retryAfterSeconds: nil)
        XCTAssertEqual(error.httpStatusCode, 500)
        XCTAssertEqual(error.exitCode, 7)
        XCTAssertTrue(error.isRetryable)
    }

    func testApiError4xxNotRetryable() {
        let error = BasecampError.api(message: "Bad", httpStatus: 418, hint: nil, requestId: nil, decodeFailure: nil, retryAfterSeconds: nil)
        XCTAssertFalse(error.isRetryable)
    }

    func testValidationErrorProperties() {
        let error = BasecampError.validation(
            message: "Invalid", httpStatus: 422, hint: nil, requestId: nil, fieldErrors: nil)
        XCTAssertEqual(error.httpStatusCode, 422)
        XCTAssertEqual(error.exitCode, 9)
        XCTAssertFalse(error.isRetryable)
    }

    func testAmbiguousErrorProperties() {
        let error = BasecampError.ambiguous(resource: "project", matches: ["Project A", "Project B"], hint: "Did you mean: Project A, Project B")
        XCTAssertNil(error.httpStatusCode)
        XCTAssertEqual(error.exitCode, 8)
        XCTAssertFalse(error.isRetryable)
        XCTAssertEqual(error.message, "Ambiguous project")
        XCTAssertEqual(error.hint, "Did you mean: Project A, Project B")
    }

    func testUsageErrorProperties() {
        let error = BasecampError.usage(message: "Bad argument", hint: "Use --flag")
        XCTAssertNil(error.httpStatusCode)
        XCTAssertEqual(error.exitCode, 1)
        XCTAssertFalse(error.isRetryable)
    }

    // MARK: - Factory: fromHTTPResponse

    func testFromHTTPResponse401() {
        let error = BasecampError.fromHTTPResponse(status: 401, data: nil, headers: [:], requestId: "r1")
        if case .auth(_, _, let requestId) = error {
            XCTAssertEqual(requestId, "r1")
        } else {
            XCTFail("Expected .auth, got \(error)")
        }
    }

    func testFromHTTPResponse403() {
        let error = BasecampError.fromHTTPResponse(status: 403, data: nil, headers: [:], requestId: nil)
        if case .forbidden = error { } else { XCTFail("Expected .forbidden") }
    }

    func testFromHTTPResponse404() {
        let error = BasecampError.fromHTTPResponse(status: 404, data: nil, headers: [:], requestId: nil)
        if case .notFound = error { } else { XCTFail("Expected .notFound") }
    }

    func testFromHTTPResponse429() {
        let error = BasecampError.fromHTTPResponse(
            status: 429, data: nil, headers: ["Retry-After": "30"], requestId: nil
        )
        if case .rateLimit(_, let retryAfter, _, _) = error {
            XCTAssertEqual(retryAfter, 30)
        } else {
            XCTFail("Expected .rateLimit")
        }
    }

    // SPEC §6 step 5: an empty or unparsable body falls back to the fixed
    // code-bearing phrase — never localizedString(forStatusCode:), which is
    // localized and empty of meaning for an unregistered code like 599.
    func testFromHTTPResponseEmptyBodyRendersFixedPhrase() {
        let error = BasecampError.fromHTTPResponse(status: 599, data: nil, headers: [:], requestId: nil)
        if case .api(let message, let status, _, _, _, _) = error {
            XCTAssertEqual(message, "Request failed (HTTP 599)")
            XCTAssertEqual(status, 599)
        } else {
            XCTFail("Expected .api, got \(error)")
        }
    }

    func testFromHTTPResponseUnparsableBodyRendersFixedPhrase() {
        let error = BasecampError.fromHTTPResponse(
            status: 418, data: Data("not json".utf8), headers: [:], requestId: nil
        )
        if case .api(let message, _, _, _, _, _) = error {
            XCTAssertEqual(message, "Request failed (HTTP 418)")
        } else {
            XCTFail("Expected .api, got \(error)")
        }
    }

    func testFromHTTPResponse422() {
        let body = try! JSONSerialization.data(withJSONObject: ["error": "Name is required"])
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        if case .validation(let message, let status, _, _, _) = error {
            XCTAssertEqual(message, "Name is required")
            XCTAssertEqual(status, 422)
        } else {
            XCTFail("Expected .validation")
        }
    }

    func testFromHTTPResponse422ExposesPeopleRequiringConfirmation() {
        let body = try! JSONSerialization.data(
            withJSONObject: [
                "error": "Adding people requires confirmation",
                "people": [
                    ["id": 4, "name": "Victor", "avatar_url": "https://example.test/avatar.png"]
                ],
            ]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        if case .peopleConfirmationRequired(let message, let status, _, _, _, let people) = error {
            XCTAssertEqual(message, "Adding people requires confirmation")
            XCTAssertEqual(status, 422)
            XCTAssertEqual(people.first?.id, 4)
            XCTAssertEqual(people.first?.name, "Victor")
        } else {
            XCTFail("Expected .peopleConfirmationRequired")
        }
    }

    // MARK: - Field-keyed 422 bodies
    //
    // Native mirrors of the conformance error-mapping "field-errors" cases:
    // Swift has no conformance runner, so these tests replay the same fixture
    // bodies and assert the same flattened messages — and now the same
    // structured fieldErrors slot the other five SDKs carry.

    func testFromHTTPResponse422FieldKeyedFlattensIntoMessage() {
        let body = try! JSONSerialization.data(
            withJSONObject: ["errors": ["color": ["is not a valid color"]]]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        if case .validation(let message, let status, _, _, _) = error {
            XCTAssertEqual(message, "color: is not a valid color")
            XCTAssertEqual(status, 422)
        } else {
            XCTFail("Expected .validation")
        }
    }

    func testFromHTTPResponse422FieldKeyedSortsAndJoins() {
        let body = try! JSONSerialization.data(
            withJSONObject: [
                "errors": [
                    "name": ["can't be blank", "is too short"],
                    "color": ["is not a valid color"],
                ]
            ]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        XCTAssertEqual(error.message, "color: is not a valid color, name: can't be blank; is too short")
    }

    func testFromHTTPResponse422FieldKeyedAppendsToTopLevelError() {
        let body = try! JSONSerialization.data(
            withJSONObject: [
                "error": "Validation failed",
                "errors": ["color": ["is not a valid color"]],
            ]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        XCTAssertEqual(error.message, "Validation failed (color: is not a valid color)")
    }

    func testFromHTTPResponse400FieldKeyedExtractsToo() {
        let body = try! JSONSerialization.data(
            withJSONObject: ["errors": ["color": ["is not a valid color"]]]
        )
        let error = BasecampError.fromHTTPResponse(status: 400, data: body, headers: [:], requestId: nil)
        if case .validation(let message, let status, _, _, _) = error {
            XCTAssertEqual(message, "color: is not a valid color")
            XCTAssertEqual(status, 400)
        } else {
            XCTFail("Expected .validation")
        }
    }

    func testFromHTTPResponse403DoesNotFlattenFieldErrors() {
        let body = try! JSONSerialization.data(
            withJSONObject: ["errors": ["color": ["is not a valid color"]]]
        )
        let error = BasecampError.fromHTTPResponse(status: 403, data: body, headers: [:], requestId: nil)
        XCTAssertFalse(error.message.contains("is not a valid color"))
    }

    func testFromHTTPResponse422FieldKeyedSkipsMalformedEntries() {
        let body = try! JSONSerialization.data(
            withJSONObject: [
                "errors": [
                    "color": "not an array",
                    "name": ["can't be blank"],
                    "empty": [],
                    "mixed": [42, "is invalid"],
                ] as [String: Any]
            ]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        XCTAssertEqual(error.message, "mixed: is invalid, name: can't be blank")
    }

    func testFromHTTPResponse422UnusableErrorsShapeFallsBack() {
        let shapes: [Any] = [["color": "not an array"], [Any](), "nope", [String: Any]()]
        for shape in shapes {
            let body = try! JSONSerialization.data(withJSONObject: ["errors": shape])
            let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
            XCTAssertFalse(error.message.contains(":"), "unexpected flattening for \(shape)")
        }
    }

    func testFromHTTPResponse422SurvivesNonStringErrorSibling() {
        let body = try! JSONSerialization.data(
            withJSONObject: [
                "error": ["base": 1],
                "error_description": 42,
                "errors": ["color": ["is not a valid color"]],
            ] as [String: Any]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        XCTAssertEqual(error.message, "color: is not a valid color")
        XCTAssertNil(error.hint)
    }

    func testFromHTTPResponse422AppendsAfterMessageFallback() {
        let body = try! JSONSerialization.data(
            withJSONObject: [
                "message": "Validation failed",
                "errors": ["color": ["is not a valid color"]],
            ] as [String: Any]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        XCTAssertEqual(error.message, "Validation failed (color: is not a valid color)")
    }

    func testFromHTTPResponseErrorKeyWinsOverMessageKey() {
        let body = try! JSONSerialization.data(
            withJSONObject: ["error": "from error", "message": "from message"] as [String: Any]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        XCTAssertEqual(error.message, "from error")
    }

    func testFromHTTPResponse422ProtoFieldNameIsOrdinary() {
        let body = try! JSONSerialization.data(
            withJSONObject: [
                "errors": ["__proto__": ["is reserved"], "color": ["is not a valid color"]],
            ] as [String: Any]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        XCTAssertEqual(error.message, "__proto__: is reserved, color: is not a valid color")
    }

    func testFromHTTPResponse422FieldKeyedTruncatesAfterFlattening() {
        let longMessage = String(repeating: "x", count: 600)
        let body = try! JSONSerialization.data(
            withJSONObject: ["errors": ["color": [longMessage]]]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)
        XCTAssertEqual(error.message.count, 500)
        XCTAssertTrue(error.message.hasPrefix("color: xxx"))
        XCTAssertTrue(error.message.hasSuffix("..."))
    }

    func testFromHTTPResponse500() {
        let error = BasecampError.fromHTTPResponse(status: 500, data: nil, headers: [:], requestId: nil)
        if case .api(_, let status, _, _, _, _) = error {
            XCTAssertEqual(status, 500)
        } else {
            XCTFail("Expected .api")
        }
    }

    // MARK: - Retry-After Parsing

    func testParseRetryAfterSeconds() {
        XCTAssertEqual(BasecampError.parseRetryAfter("30"), 30)
    }

    func testParseRetryAfterNil() {
        XCTAssertNil(BasecampError.parseRetryAfter(nil))
    }

    func testParseRetryAfterEmpty() {
        XCTAssertNil(BasecampError.parseRetryAfter(""))
    }

    func testParseRetryAfterZero() {
        XCTAssertNil(BasecampError.parseRetryAfter("0"))
    }

    /// SPEC §6's parsing table: `1*DIGIT` has no sign, so `+5` is not a delay
    /// even though `Int(_:)` reads one; and no digit string is malformed for
    /// its width — over the ceiling saturates, where `Int(_:)` used to return
    /// nil and drop the request onto the backoff curve.
    func testParseRetryAfterRejectsSignAndSaturatesOverRange() {
        XCTAssertNil(BasecampError.parseRetryAfter("+5"))
        XCTAssertNil(BasecampError.parseRetryAfter("-5"))
        XCTAssertEqual(BasecampError.parseRetryAfter("0120"), 120)
        XCTAssertEqual(BasecampError.parseRetryAfter("2147483647"), BasecampError.maxRetryAfterSeconds)
        XCTAssertEqual(BasecampError.parseRetryAfter("2147483648"), BasecampError.maxRetryAfterSeconds)
        XCTAssertEqual(BasecampError.parseRetryAfter("9223372036854775808"), BasecampError.maxRetryAfterSeconds)
        XCTAssertEqual(BasecampError.parseRetryAfter("99999999999999999999"), BasecampError.maxRetryAfterSeconds)
        XCTAssertEqual(BasecampError.parseRetryAfter("Fri, 31 Dec 9999 23:59:59 GMT"), BasecampError.maxRetryAfterSeconds)
    }

    /// SPEC §6 "Date forms": IMF-fixdate parses, and a value that is not an
    /// HTTP-date does not — `DateFormatter`'s `zzz` used to read any zone
    /// name it knew, so a far-future date in `PST` saturated the delay.
    func testParseRetryAfterOnlyTheImfFixdateShapeParses() {
        XCTAssertEqual(BasecampError.parseRetryAfter("Thu, 31 Dec 2099 23:59:59 GMT"), BasecampError.maxRetryAfterSeconds)
        XCTAssertNil(BasecampError.parseRetryAfter("Wed, 09 Jun 2021 10:18:14 GMT"))  // past
        for value in [
            "Thu, 31 Dec 2099 23:59:59 PST",
            "Thu, 31 Dec 2099 23:59:59 UTC",
            "Thu, 31 Dec 2099 23:59:59 +0000",
            "Thu, 31 Dec 2099 23:59:59 -0000",
            "Thu, 31 Dec 2099 23:59:59",
            "Thu, 9 Jan 2099 23:59:59 GMT",
            "Thursday, 31-Dec-99 23:59:59 GMT",
            "Thu Dec 31 23:59:59 2099",
            "2099-12-31T23:59:59Z",
            "Dec 31 2099",
        ] {
            XCTAssertNil(BasecampError.parseRetryAfter(value), value)
        }
        // A bare year is `1*DIGIT`, so it is step 1's delay-seconds, not a date.
        XCTAssertEqual(BasecampError.parseRetryAfter("2099"), 2099)
    }

    /// SPEC §6 "HTTP Status Mapping Algorithm": the field rides on the
    /// api_error shape, not only on .rateLimit.
    func testApiErrorCarriesRetryAfter() {
        let error = BasecampError.fromHTTPResponse(status: 503, data: nil, headers: ["Retry-After": "7"], requestId: nil)
        XCTAssertEqual(error.retryAfterSeconds, 7)
        let rateLimited = BasecampError.fromHTTPResponse(status: 429, data: nil, headers: ["Retry-After": "3"], requestId: nil)
        XCTAssertEqual(rateLimited.retryAfterSeconds, 3)
        XCTAssertNil(BasecampError.fromHTTPResponse(status: 503, data: nil, headers: [:], requestId: nil).retryAfterSeconds)
    }

    /// SPEC §7 step 3i: the error onRetry receives carries the retryAfter that
    /// governs the sleep. The loop parses the header once and hands that value
    /// to the mapper; a mapper that parsed again could round an HTTP-date to
    /// one second less (or nil near expiry) across a whole-second boundary.
    func testFromHTTPResponseCarriesTheCallersParsedRetryAfter() {
        let handed = BasecampError.fromHTTPResponse(
            status: 503, data: nil, headers: ["Retry-After": "3"], requestId: nil, retryAfter: 7)
        XCTAssertEqual(handed.retryAfterSeconds, 7)
        let rateLimited = BasecampError.fromHTTPResponse(
            status: 429, data: nil, headers: ["Retry-After": "3"], requestId: nil, retryAfter: 7)
        XCTAssertEqual(rateLimited.retryAfterSeconds, 7)
        XCTAssertEqual(rateLimited.hint, "Retry after 7 seconds")
        // Absent, the header is parsed here, as before.
        XCTAssertEqual(
            BasecampError.fromHTTPResponse(status: 503, data: nil, headers: ["Retry-After": "3"], requestId: nil).retryAfterSeconds,
            3)
    }

    // MARK: - LocalizedError

    func testLocalizedDescriptionWithHint() {
        let error = BasecampError.usage(message: "Bad arg", hint: "Use --flag")
        XCTAssertEqual(error.localizedDescription, "Bad arg: Use --flag")
    }

    func testLocalizedDescriptionWithoutHint() {
        let error = BasecampError.notFound(message: "Not found", hint: nil, requestId: nil)
        XCTAssertEqual(error.localizedDescription, "Not found")
    }

    // MARK: - Truncation

    func testLongErrorMessageTruncated() {
        let longMessage = String(repeating: "x", count: 600)
        let body = try! JSONSerialization.data(withJSONObject: ["error": longMessage])
        let error = BasecampError.fromHTTPResponse(status: 500, data: body, headers: [:], requestId: nil)
        XCTAssertLessThanOrEqual(error.message.count, 500)
        XCTAssertTrue(error.message.hasSuffix("..."))
    }

    // MARK: - The structured fieldErrors slot

    func testFieldErrorsSlotExposedOnValidation() {
        let body = try! JSONSerialization.data(
            withJSONObject: ["errors": ["color": ["is not a valid color", "is too dark"]]]
        )
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)

        XCTAssertEqual(error.fieldErrors, ["color": ["is not a valid color", "is too dark"]])
        if case .validation(_, _, _, _, let fieldErrors) = error {
            XCTAssertEqual(fieldErrors, ["color": ["is not a valid color", "is too dark"]])
        } else {
            XCTFail("Expected .validation")
        }
    }

    func testFieldErrorsSlotKeepsRawMessagesWhenTheMessageIsTruncated() {
        let long = String(repeating: "x", count: 600)
        let body = try! JSONSerialization.data(withJSONObject: ["errors": ["color": [long]]])
        let error = BasecampError.fromHTTPResponse(status: 422, data: body, headers: [:], requestId: nil)

        XCTAssertEqual(error.message.count, 500)
        XCTAssertEqual(error.fieldErrors?["color"], [long])
    }

    func testFieldErrorsSlotIsNilForOtherErrorShapes() {
        let flat = try! JSONSerialization.data(withJSONObject: ["error": "Name is required"])
        XCTAssertNil(
            BasecampError.fromHTTPResponse(status: 422, data: flat, headers: [:], requestId: nil).fieldErrors)

        let fieldKeyed = try! JSONSerialization.data(withJSONObject: ["errors": ["color": ["is invalid"]]])
        XCTAssertNil(
            BasecampError.fromHTTPResponse(status: 403, data: fieldKeyed, headers: [:], requestId: nil)
                .fieldErrors)
    }

    // MARK: - Bare field-map bodies (SPEC §6 step 2)
    //
    // webhooks_controller and chats/integrations_controller render
    // `json: @webhook.errors` at 400, lineup markers at 422 — the field map
    // arrives as the whole body, with no "errors" wrapper.

    func testBareFieldMapFlattensAndFillsTheSlot() {
        let cases: [(Int, [String: Any], String, [String: [String]])] = [
            (
                400, ["payload_url": ["is not a valid URL"]],
                "payload_url: is not a valid URL", ["payload_url": ["is not a valid URL"]]
            ),
            (
                400, ["types": ["is invalid"], "payload_url": ["is not a valid URL", "is too long"]],
                "payload_url: is not a valid URL; is too long, types: is invalid",
                ["payload_url": ["is not a valid URL", "is too long"], "types": ["is invalid"]]
            ),
            (422, ["name": ["can't be blank"]], "name: can't be blank", ["name": ["can't be blank"]]),
        ]

        for (status, object, expectedMessage, expectedFields) in cases {
            let body = try! JSONSerialization.data(withJSONObject: object)
            let error = BasecampError.fromHTTPResponse(
                status: status, data: body, headers: [:], requestId: nil)

            XCTAssertEqual(error.message, expectedMessage)
            XCTAssertEqual(error.fieldErrors, expectedFields)
        }
    }

    // All-or-nothing by design: with no "errors" key to declare intent, shape is
    // the only signal that a body is a field map.
    func testBareFieldMapStrictGate() {
        let bodies: [String] = [
            #"{"id": 1}"#,
            #"{"color": ["is invalid"], "count": 3}"#,
            #"{"color": []}"#,
            #"{"color": ["", "is invalid"]}"#,
            #"{"color": ["is invalid", 42]}"#,
            #"{"color": [null]}"#,
            "{}",
            "[1, 2]",
        ]

        for json in bodies {
            let error = BasecampError.fromHTTPResponse(
                status: 400, data: Data(json.utf8), headers: [:], requestId: nil)

            XCTAssertNil(error.fieldErrors, "expected nil fieldErrors for \(json)")
            XCTAssertFalse(error.message.contains("is invalid"), "expected fallback message for \(json)")
        }
    }

    // Only "errors" is excluded by name; a flat body's "error"/"message" is a
    // string, and the shape gate rejects a string-valued member — so these
    // bodies stay flat on shape, not on the key's name. The test above covers
    // the other half: array-valued keys ARE recognized as fields.
    func testBareFieldMapStaysFlatForFlatBodies() {
        let cases: [(String, String)] = [
            (#"{"error": "Webhook is invalid", "payload_url": ["is bad"]}"#, "Webhook is invalid"),
            (#"{"message": "Webhook is invalid", "payload_url": ["is bad"]}"#, "Webhook is invalid"),
        ]

        for (json, expectedMessage) in cases {
            let error = BasecampError.fromHTTPResponse(
                status: 400, data: Data(json.utf8), headers: [:], requestId: nil)

            XCTAssertEqual(error.message, expectedMessage)
            XCTAssertNil(error.fieldErrors)
        }

        let emptyErrors = BasecampError.fromHTTPResponse(
            status: 400, data: Data(#"{"errors": {}, "payload_url": ["is bad"]}"#.utf8),
            headers: [:], requestId: nil)
        XCTAssertNil(emptyErrors.fieldErrors)
    }

    // Only "errors" is reserved by name. A record whose validated attribute is
    // called "message" or "error" still gets its field map recognized: the flat
    // shape carries those keys as strings, which the gate rejects on shape alone.
    func testBareFieldMapAllowsReservedFieldNames() {
        let named = BasecampError.fromHTTPResponse(
            status: 400, data: Data(#"{"message": ["can't be blank"]}"#.utf8),
            headers: [:], requestId: nil)
        XCTAssertEqual(named.message, "message: can't be blank")
        XCTAssertEqual(named.fieldErrors, ["message": ["can't be blank"]])

        let alongside = BasecampError.fromHTTPResponse(
            status: 400, data: Data(#"{"error": ["is invalid"], "name": ["can't be blank"]}"#.utf8),
            headers: [:], requestId: nil)
        XCTAssertEqual(alongside.message, "error: is invalid, name: can't be blank")
        XCTAssertEqual(alongside.fieldErrors, ["error": ["is invalid"], "name": ["can't be blank"]])
    }

    func testBareFieldMapNotExtractedOutsideValidationStatuses() {
        let error = BasecampError.fromHTTPResponse(
            status: 500, data: Data(#"{"payload_url": ["is not a valid URL"]}"#.utf8),
            headers: [:], requestId: nil)

        XCTAssertNil(error.fieldErrors)
    }

    // MARK: - Row-keyed 422 bodies (SPEC §6 step 1b)

    // The batch-invite rendering names rows, not fields. These are the literal
    // bc3 client_users bodies.
    func testFromHTTPResponse422RowKeyedIsKeyedByAddress() {
        let error = BasecampError.fromHTTPResponse(
            status: 422,
            data: Data(#"{"errors":[{"email_address":"not-an-address","messages":["Email address must be valid"]}]}"#.utf8),
            headers: [:], requestId: nil)

        XCTAssertEqual(error.message, "not-an-address: Email address must be valid")
        XCTAssertEqual(error.fieldErrors, ["not-an-address": ["Email address must be valid"]])
    }

    func testFromHTTPResponse422RowKeyedNullAddressIsKeyedByPosition() {
        let error = BasecampError.fromHTTPResponse(
            status: 422,
            data: Data(#"{"errors":[{"email_address":"not-an-address","messages":["Email address must be valid"]},{"email_address":null,"messages":["Email address can't be blank"]}]}"#.utf8),
            headers: [:], requestId: nil)

        XCTAssertEqual(error.message, "1: Email address can't be blank, not-an-address: Email address must be valid")
        XCTAssertEqual(error.fieldErrors, [
            "not-an-address": ["Email address must be valid"],
            "1": ["Email address can't be blank"],
        ])
    }

    func testFromHTTPResponse422RowKeyedIndexRowsAndRepeatedAddresses() {
        let indexed = BasecampError.fromHTTPResponse(
            status: 422,
            data: Data(#"{"errors":[{"index":1,"messages":["email_address is invalid"]}]}"#.utf8),
            headers: [:], requestId: nil)
        XCTAssertEqual(indexed.fieldErrors, ["1": ["email_address is invalid"]])

        let repeated = BasecampError.fromHTTPResponse(
            status: 422,
            data: Data(#"{"errors":[{"email_address":"annie@example.com","messages":["Name is too long"]},{"email_address":"annie@example.com","messages":["Email address is duplicated"]}]}"#.utf8),
            headers: [:], requestId: nil)
        XCTAssertEqual(repeated.message, "annie@example.com: Name is too long; Email address is duplicated")
    }

    // Selectors decode independently: a wrong-typed one falls through instead
    // of discarding the list.
    func testFromHTTPResponse422RowKeyedWrongTypedSelectorsFallThrough() {
        let wrongAddress = BasecampError.fromHTTPResponse(
            status: 422,
            data: Data(#"{"errors":[{"email_address":42,"messages":["Email address must be valid"]}]}"#.utf8),
            headers: [:], requestId: nil)
        XCTAssertEqual(wrongAddress.fieldErrors, ["0": ["Email address must be valid"]])

        let wrongIndex = BasecampError.fromHTTPResponse(
            status: 422,
            data: Data(#"{"errors":[{"email_address":"annie@example.com","index":"1","messages":["Name is too long"]}]}"#.utf8),
            headers: [:], requestId: nil)
        XCTAssertEqual(wrongIndex.fieldErrors, ["annie@example.com": ["Name is too long"]])

        // JSONSerialization bridges booleans to NSNumber; `true` must not be read as index 1.
        let booleanIndex = BasecampError.fromHTTPResponse(
            status: 422,
            data: Data(#"{"errors":[{"email_address":null,"index":true,"messages":["Email address can't be blank"]}]}"#.utf8),
            headers: [:], requestId: nil)
        XCTAssertEqual(booleanIndex.fieldErrors, ["0": ["Email address can't be blank"]])
    }

    func testFromHTTPResponse422RowKeyedStrictGateLeavesSlotAbsent() {
        for body in [
            #"{"errors": ["nope"]}"#,
            #"{"errors": []}"#,
            #"{"errors": [{"email_address": "x"}]}"#,
            #"{"errors": [{"email_address": "x", "messages": []}]}"#,
            #"{"errors": [{"email_address": "x", "messages": ["bad"]}, 42]}"#,
        ] {
            let error = BasecampError.fromHTTPResponse(status: 422, data: Data(body.utf8), headers: [:], requestId: nil)
            XCTAssertNil(error.fieldErrors, "expected no fieldErrors for \(body)")
        }
    }
}
