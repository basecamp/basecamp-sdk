import XCTest

@testable import Basecamp

/// What the server reads out of a query the SDK built: every value a caller
/// passes arrives whole, on the plain calls (`queryString`) and on the paged
/// ones (`BaseService.firstPageURL`).
final class QueryEncodingTests: XCTestCase {
    private let values = [
        "R&D #2 a+b.pdf",
        "Etc/GMT+5",
        "100%25",
        "café ☕",
        "two words",
        "",
    ]

    func testAPlainCallSendsEachValueWhole() async throws {
        for value in values {
            let transport = MockTransport(statusCode: 201, data: Data("{}".utf8))
            let account = makeTestAccountClient(transport: transport)

            _ = try await account.attachments.create(
                data: Data("x".utf8), contentType: "application/pdf", name: value)

            XCTAssertEqual(try sentQueries(transport), [["name=\(value)"]], value)
        }
    }

    func testAPagedCallSendsEachValueWhole() async throws {
        for value in values {
            let transport = MockTransport(statusCode: 200, data: Data("[]".utf8))
            let account = makeTestAccountClient(transport: transport)

            _ = try await account.search.search(q: value)
            _ = try await account.search.searchPage(q: value)

            XCTAssertEqual(try sentQueries(transport), [["q=\(value)"], ["q=\(value)"]], value)
        }
    }

    /// The query of a server-provided next link is the server's own spelling.
    /// Both the walk and the page read send it back as it came, never decoded
    /// and encoded again.
    func testANextLinkIsSentByteForByte() async throws {
        let next = "https://3.basecampapi.com/999999999/search.json?q=R%26d+%232%20a%2bb;c:d&page=2"
        let transport = MockTransport { request in
            let isFirst = request.url!.absoluteString != next
            return (Data("[]".utf8), makeHTTPResponse(
                url: request.url!.absoluteString,
                headers: isFirst ? ["Link": "<\(next)>; rel=\"next\""] : [:]))
        }
        let account = makeTestAccountClient(transport: transport)

        _ = try await account.search.search(q: "R&d")
        let page = try await account.search.searchPage(q: "R&d")
        _ = try await account.search.searchPage(continuation: page.next)

        let sent = transport.requests.map { $0.request.url!.absoluteString }
        XCTAssertEqual(sent.count, 4)
        XCTAssertEqual([sent[1], sent[3]], [next, next])
    }

    /// Each request's parameters, `name=value`, read as Rails reads them: `&`
    /// separates, `+` is a space, the rest is percent-decoded.
    private func sentQueries(_ transport: MockTransport) throws -> [[String]] {
        try transport.requests.map { recorded in
            let url = try XCTUnwrap(recorded.request.url)
            let query = try XCTUnwrap(
                URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery)
            return try query.split(separator: "&").map { pair in
                try XCTUnwrap(pair.replacingOccurrences(of: "+", with: " ").removingPercentEncoding)
            }
        }
    }
}
