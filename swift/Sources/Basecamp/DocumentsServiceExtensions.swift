// Hand-written update / edit surface for DocumentsService.
import Foundation
import BasecampSDKCore

/// Request parameters for ``DocumentsService/update(documentId:req:)``.
/// Every field is optional: a `nil` field is left off the PUT, and Basecamp
/// keeps what a PUT leaves out. A set `""` clears the field.
public struct UpdateDocumentRequest: Codable, Sendable {
    public var content: String?
    public var title: String?

    public init(
        content: String? = nil,
        title: String? = nil
    ) {
        self.content = content
        self.title = title
    }
}

/// A document's writable state as read, handed to the
/// ``DocumentsService/edit(documentId:_:)`` closure. Only the fields the
/// closure assigns are sent; Basecamp keeps the rest. Clearing a field means
/// assigning it `""`. Assigning the value already read still sends it.
public struct DocumentFields: Sendable {
    /// Plain-text title. Set `""` to clear — the document then reads back as
    /// "Untitled", because `Document#title` falls back when blank.
    public var title: String { didSet { assigned.insert(.title) } }
    /// Rich text body (HTML). Set `""` to clear.
    public var content: String { didSet { assigned.insert(.content) } }

    /// The fields the closure assigned. Property observers don't run during
    /// initialization, so seeding leaves it empty.
    enum Field: Sendable { case title, content }
    private(set) var assigned: Set<Field> = []

    init(from document: Document) {
        title = document.title
        content = document.content ?? ""
    }
}

// `update` and `edit`, composed from the generated `get` and the internal
// `replacePartial` — hooks observe the wire operations (`ReplaceDocument`, and
// `GetDocument` first for `edit`), not a synthetic composite.
//
// Basecamp keeps every field a PUT leaves out (basecamp/bc3#15113), so both
// send only what the caller set. Use `replace` to write the whole writable
// state; it sends each unset field cleared.
extension DocumentsService {
    /// Sets the given fields on a document in one PUT, with no read. A `nil`
    /// field is left off the PUT, so Basecamp keeps it; a set `""` clears it.
    /// A request with nothing set is sent as an empty body.
    public func update(
        documentId: Int, req: UpdateDocumentRequest, requestOptions: RequestOptions = .init()
    ) async throws -> Document {
        try await replacePartial(
            documentId: documentId,
            req: ReplaceDocumentRequest(content: req.content, title: req.title),
            requestOptions: requestOptions)
    }

    /// GETs the document, hands the closure its writable state
    /// (``DocumentFields``), and PUTs only the fields the closure assigned.
    /// Assigning the value it read still sends it; a field it never assigns is
    /// left off, so Basecamp keeps it.
    ///
    /// A closure that assigns nothing sends no PUT, and `edit` returns the
    /// document it read. If the closure throws, nothing is written.
    ///
    /// ```swift
    /// try await account.documents.edit(documentId: 123) {
    ///     $0.title = "🚨 " + $0.title
    ///     $0.content = "" // clears the body
    /// }
    /// ```
    ///
    /// The closure runs on the caller's actor: `isolation` defaults to
    /// `#isolation`, so a `@MainActor` caller's closure runs on the main actor
    /// and may touch its state, in Swift 5 and Swift 6 language modes alike.
    public func edit(
        documentId: Int, requestOptions: RequestOptions = .init(),
        isolation: isolated (any Actor)? = #isolation,
        _ mutate: (inout DocumentFields) throws -> Void
    ) async throws -> Document {
        let document = try await get(documentId: documentId, requestOptions: try requestOptions.forMergeRead())
        var fields = DocumentFields(from: document)
        try mutate(&fields)
        if fields.assigned.isEmpty { return document }
        return try await replacePartial(
            documentId: documentId,
            req: ReplaceDocumentRequest(
                content: fields.assigned.contains(.content) ? fields.content : nil,
                title: fields.assigned.contains(.title) ? fields.title : nil),
            requestOptions: requestOptions)
    }
}
