// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ListLinesCampfireOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.sort = sort
        self.direction = direction
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListLinesPageCampfireOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(sort: String? = nil, direction: String? = nil, page: Int? = nil) {
        self.sort = sort
        self.direction = direction
        self.page = page
    }
}

public struct ListUploadsCampfireOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        sort: String? = nil,
        direction: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.sort = sort
        self.direction = direction
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListUploadsPageCampfireOptions: Sendable {
    /// created_at|updated_at
    public var sort: String?
    /// asc|desc
    public var direction: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(sort: String? = nil, direction: String? = nil, page: Int? = nil) {
        self.sort = sort
        self.direction = direction
        self.page = page
    }
}

public struct ListCampfireOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListPageCampfireOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct ListChatbotsCampfireOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}


/// The `CampfiresService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CampfiresServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.campfires` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CampfiresServiceProtocol: Sendable {
    func createLine(campfireId: Int, req: CreateCampfireLineRequest) async throws -> CampfireLine
    func createUpload(campfireId: Int, data: Data, contentType: String, name: String) async throws -> CampfireLine
    func createChatbot(bucketId: Int, campfireId: Int, req: CreateChatbotRequest) async throws -> Chatbot
    func deleteLine(campfireId: Int, lineId: Int) async throws
    func deleteChatbot(bucketId: Int, campfireId: Int, chatbotId: Int) async throws
    func get(campfireId: Int) async throws -> Campfire
    func getLine(campfireId: Int, lineId: Int) async throws -> CampfireLine
    func getChatbot(bucketId: Int, campfireId: Int, chatbotId: Int) async throws -> Chatbot
    func listLines(campfireId: Int, options: ListLinesCampfireOptions?) async throws -> ListResult<CampfireLine>
    func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions?, continuation: String?) async throws -> Page<CampfireLine>
    func listUploads(campfireId: Int, options: ListUploadsCampfireOptions?) async throws -> ListResult<CampfireLine>
    func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions?, continuation: String?) async throws -> Page<CampfireLine>
    func list(options: ListCampfireOptions?) async throws -> ListResult<Campfire>
    func listPage(options: ListPageCampfireOptions?, continuation: String?) async throws -> Page<Campfire>
    func listChatbots(bucketId: Int, campfireId: Int, options: ListChatbotsCampfireOptions?) async throws -> ListResult<Chatbot>
    func listChatbotsPage(bucketId: Int, campfireId: Int, continuation: String?) async throws -> Page<Chatbot>
    func updateLine(campfireId: Int, lineId: Int, req: UpdateCampfireLineRequest) async throws
    func updateChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, req: UpdateChatbotRequest) async throws -> Chatbot
}

extension CampfiresServiceProtocol {
    public func listLines(campfireId: Int) async throws -> ListResult<CampfireLine> {
        return try await listLines(campfireId: campfireId, options: nil)
    }
    public func listLinesPage(campfireId: Int) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: nil, continuation: nil)
    }
    public func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions?) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: options, continuation: nil)
    }
    public func listLinesPage(campfireId: Int, continuation: String?) async throws -> Page<CampfireLine> {
        return try await listLinesPage(campfireId: campfireId, options: nil, continuation: continuation)
    }
    public func listUploads(campfireId: Int) async throws -> ListResult<CampfireLine> {
        return try await listUploads(campfireId: campfireId, options: nil)
    }
    public func listUploadsPage(campfireId: Int) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: nil, continuation: nil)
    }
    public func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions?) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: options, continuation: nil)
    }
    public func listUploadsPage(campfireId: Int, continuation: String?) async throws -> Page<CampfireLine> {
        return try await listUploadsPage(campfireId: campfireId, options: nil, continuation: continuation)
    }
    public func list() async throws -> ListResult<Campfire> {
        return try await list(options: nil)
    }
    public func listPage() async throws -> Page<Campfire> {
        return try await listPage(options: nil, continuation: nil)
    }
    public func listPage(options: ListPageCampfireOptions?) async throws -> Page<Campfire> {
        return try await listPage(options: options, continuation: nil)
    }
    public func listPage(continuation: String?) async throws -> Page<Campfire> {
        return try await listPage(options: nil, continuation: continuation)
    }
    public func listChatbots(bucketId: Int, campfireId: Int) async throws -> ListResult<Chatbot> {
        return try await listChatbots(bucketId: bucketId, campfireId: campfireId, options: nil)
    }
    public func listChatbotsPage(bucketId: Int, campfireId: Int) async throws -> Page<Chatbot> {
        return try await listChatbotsPage(bucketId: bucketId, campfireId: campfireId, continuation: nil)
    }
}

extension CampfiresServiceProtocol where Self: BasecampFake {
    public func createLine(campfireId: Int, req: CreateCampfireLineRequest) async throws -> CampfireLine {
        throw NotFakedError(service: "CampfiresService", method: "createLine")
    }
    public func createUpload(campfireId: Int, data: Data, contentType: String, name: String) async throws -> CampfireLine {
        throw NotFakedError(service: "CampfiresService", method: "createUpload")
    }
    public func createChatbot(bucketId: Int, campfireId: Int, req: CreateChatbotRequest) async throws -> Chatbot {
        throw NotFakedError(service: "CampfiresService", method: "createChatbot")
    }
    public func deleteLine(campfireId: Int, lineId: Int) async throws {
        throw NotFakedError(service: "CampfiresService", method: "deleteLine")
    }
    public func deleteChatbot(bucketId: Int, campfireId: Int, chatbotId: Int) async throws {
        throw NotFakedError(service: "CampfiresService", method: "deleteChatbot")
    }
    public func get(campfireId: Int) async throws -> Campfire {
        throw NotFakedError(service: "CampfiresService", method: "get")
    }
    public func getLine(campfireId: Int, lineId: Int) async throws -> CampfireLine {
        throw NotFakedError(service: "CampfiresService", method: "getLine")
    }
    public func getChatbot(bucketId: Int, campfireId: Int, chatbotId: Int) async throws -> Chatbot {
        throw NotFakedError(service: "CampfiresService", method: "getChatbot")
    }
    public func listLines(campfireId: Int, options: ListLinesCampfireOptions?) async throws -> ListResult<CampfireLine> {
        throw NotFakedError(service: "CampfiresService", method: "listLines")
    }
    public func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions?, continuation: String?) async throws -> Page<CampfireLine> {
        throw NotFakedError(service: "CampfiresService", method: "listLinesPage")
    }
    public func listUploads(campfireId: Int, options: ListUploadsCampfireOptions?) async throws -> ListResult<CampfireLine> {
        throw NotFakedError(service: "CampfiresService", method: "listUploads")
    }
    public func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions?, continuation: String?) async throws -> Page<CampfireLine> {
        throw NotFakedError(service: "CampfiresService", method: "listUploadsPage")
    }
    public func list(options: ListCampfireOptions?) async throws -> ListResult<Campfire> {
        throw NotFakedError(service: "CampfiresService", method: "list")
    }
    public func listPage(options: ListPageCampfireOptions?, continuation: String?) async throws -> Page<Campfire> {
        throw NotFakedError(service: "CampfiresService", method: "listPage")
    }
    public func listChatbots(bucketId: Int, campfireId: Int, options: ListChatbotsCampfireOptions?) async throws -> ListResult<Chatbot> {
        throw NotFakedError(service: "CampfiresService", method: "listChatbots")
    }
    public func listChatbotsPage(bucketId: Int, campfireId: Int, continuation: String?) async throws -> Page<Chatbot> {
        throw NotFakedError(service: "CampfiresService", method: "listChatbotsPage")
    }
    public func updateLine(campfireId: Int, lineId: Int, req: UpdateCampfireLineRequest) async throws {
        throw NotFakedError(service: "CampfiresService", method: "updateLine")
    }
    public func updateChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, req: UpdateChatbotRequest) async throws -> Chatbot {
        throw NotFakedError(service: "CampfiresService", method: "updateChatbot")
    }
}

public final class CampfiresService: BaseService, @unchecked Sendable {
    public func createLine(campfireId: Int, req: CreateCampfireLineRequest) async throws -> CampfireLine {
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateCampfireLine", resourceType: "campfire_line", isMutation: true, resourceId: campfireId),
            method: "POST",
            path: "/chats/\(campfireId)/lines.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCampfireLine")
        )
    }

    public func createUpload(campfireId: Int, data: Data, contentType: String, name: String) async throws -> CampfireLine {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateCampfireUpload", resourceType: "campfire_upload", isMutation: true, resourceId: campfireId),
            method: "POST",
            path: "/chats/\(campfireId)/uploads.json" + queryString(queryItems),
            body: data,
            contentType: contentType,
            retryConfig: Metadata.retryConfig(for: "CreateCampfireUpload")
        )
    }

    public func createChatbot(bucketId: Int, campfireId: Int, req: CreateChatbotRequest) async throws -> Chatbot {
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateChatbot", resourceType: "chatbot", isMutation: true, projectId: bucketId, resourceId: campfireId),
            method: "POST",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateChatbot")
        )
    }

    public func deleteLine(campfireId: Int, lineId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Campfires", operation: "DeleteCampfireLine", resourceType: "campfire_line", isMutation: true, resourceId: lineId),
            method: "DELETE",
            path: "/chats/\(campfireId)/lines/\(lineId)",
            retryConfig: Metadata.retryConfig(for: "DeleteCampfireLine")
        )
    }

    public func deleteChatbot(bucketId: Int, campfireId: Int, chatbotId: Int) async throws {
        try await requestVoid(
            OperationInfo(service: "Campfires", operation: "DeleteChatbot", resourceType: "chatbot", isMutation: true, projectId: bucketId, resourceId: chatbotId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations/\(chatbotId)",
            retryConfig: Metadata.retryConfig(for: "DeleteChatbot")
        )
    }

    public func get(campfireId: Int) async throws -> Campfire {
        return try await request(
            OperationInfo(service: "Campfires", operation: "GetCampfire", resourceType: "campfire", isMutation: false, resourceId: campfireId),
            method: "GET",
            path: "/chats/\(campfireId)",
            retryConfig: Metadata.retryConfig(for: "GetCampfire")
        )
    }

    public func getLine(campfireId: Int, lineId: Int) async throws -> CampfireLine {
        return try await request(
            OperationInfo(service: "Campfires", operation: "GetCampfireLine", resourceType: "campfire_line", isMutation: false, resourceId: lineId),
            method: "GET",
            path: "/chats/\(campfireId)/lines/\(lineId)",
            retryConfig: Metadata.retryConfig(for: "GetCampfireLine")
        )
    }

    public func getChatbot(bucketId: Int, campfireId: Int, chatbotId: Int) async throws -> Chatbot {
        return try await request(
            OperationInfo(service: "Campfires", operation: "GetChatbot", resourceType: "chatbot", isMutation: false, projectId: bucketId, resourceId: chatbotId),
            method: "GET",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations/\(chatbotId)",
            retryConfig: Metadata.retryConfig(for: "GetChatbot")
        )
    }

    public func listLines(campfireId: Int, options: ListLinesCampfireOptions? = nil) async throws -> ListResult<CampfireLine> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListCampfireLines", resourceType: "campfire_line", isMutation: false, resourceId: campfireId),
            path: "/chats/\(campfireId)/lines.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCampfireLines")
        )
    }

    /// Reads one page of `listLines` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions? = nil, continuation: String? = nil) async throws -> Page<CampfireLine> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListCampfireLines", resourceType: "campfire_line", isMutation: false, resourceId: campfireId),
            path: "/chats/\(campfireId)/lines.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCampfireLines")
        )
    }

    public func listUploads(campfireId: Int, options: ListUploadsCampfireOptions? = nil) async throws -> ListResult<CampfireLine> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListCampfireUploads", resourceType: "campfire_upload", isMutation: false, resourceId: campfireId),
            path: "/chats/\(campfireId)/uploads.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCampfireUploads")
        )
    }

    /// Reads one page of `listUploads` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions? = nil, continuation: String? = nil) async throws -> Page<CampfireLine> {
        var queryItems: [URLQueryItem] = []
        if let sort = options?.sort {
            queryItems.append(URLQueryItem(name: "sort", value: sort))
        }
        if let direction = options?.direction {
            queryItems.append(URLQueryItem(name: "direction", value: direction))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListCampfireUploads", resourceType: "campfire_upload", isMutation: false, resourceId: campfireId),
            path: "/chats/\(campfireId)/uploads.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCampfireUploads")
        )
    }

    public func list(options: ListCampfireOptions? = nil) async throws -> ListResult<Campfire> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListCampfires", resourceType: "campfire", isMutation: false),
            path: "/chats.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCampfires")
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(options: ListPageCampfireOptions? = nil, continuation: String? = nil) async throws -> Page<Campfire> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListCampfires", resourceType: "campfire", isMutation: false),
            path: "/chats.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCampfires")
        )
    }

    public func listChatbots(bucketId: Int, campfireId: Int, options: ListChatbotsCampfireOptions? = nil) async throws -> ListResult<Chatbot> {
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListChatbots", resourceType: "chatbot", isMutation: false, projectId: bucketId, resourceId: campfireId),
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListChatbots")
        )
    }

    /// Reads one page of `listChatbots` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listChatbotsPage(bucketId: Int, campfireId: Int, continuation: String? = nil) async throws -> Page<Chatbot> {
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListChatbots", resourceType: "chatbot", isMutation: false, projectId: bucketId, resourceId: campfireId),
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListChatbots")
        )
    }

    public func updateLine(campfireId: Int, lineId: Int, req: UpdateCampfireLineRequest) async throws {
        try await requestVoid(
            OperationInfo(service: "Campfires", operation: "UpdateCampfireLine", resourceType: "campfire_line", isMutation: true, resourceId: lineId),
            method: "PUT",
            path: "/chats/\(campfireId)/lines/\(lineId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCampfireLine")
        )
    }

    public func updateChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, req: UpdateChatbotRequest) async throws -> Chatbot {
        return try await request(
            OperationInfo(service: "Campfires", operation: "UpdateChatbot", resourceType: "chatbot", isMutation: true, projectId: bucketId, resourceId: chatbotId),
            method: "PUT",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations/\(chatbotId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateChatbot")
        )
    }
}

extension CampfiresService: CampfiresServiceProtocol {}
