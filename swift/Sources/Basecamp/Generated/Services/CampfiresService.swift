// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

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


public final class CampfiresService: BaseService, @unchecked Sendable {
    public func createLine(campfireId: Int, req: CreateCampfireLineRequest, requestOptions: RequestOptions = .init()) async throws -> CampfireLine {
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateCampfireLine", resourceType: "campfire_line", isMutation: true, resourceId: campfireId),
            method: "POST",
            path: "/chats/\(campfireId)/lines.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateCampfireLine"),
            requestOptions: requestOptions
        )
    }

    public func createUpload(campfireId: Int, data: Data, contentType: String, name: String, requestOptions: RequestOptions = .init()) async throws -> CampfireLine {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateCampfireUpload", resourceType: "campfire_upload", isMutation: true, resourceId: campfireId),
            method: "POST",
            path: "/chats/\(campfireId)/uploads.json" + queryString(queryItems),
            body: data,
            contentType: contentType,
            retryConfig: Metadata.retryConfig(for: "CreateCampfireUpload"),
            requestOptions: requestOptions
        )
    }

    /// Streams the upload from `body` (a file or a stream, opened once per attempt) and reports its progress.
    public func createUpload(campfireId: Int, body: RequestBody, name: String, requestOptions: RequestOptions = .init()) async throws -> CampfireLine {
        var queryItems: [URLQueryItem] = []
        queryItems.append(URLQueryItem(name: "name", value: name))
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateCampfireUpload", resourceType: "campfire_upload", isMutation: true, resourceId: campfireId),
            method: "POST",
            path: "/chats/\(campfireId)/uploads.json" + queryString(queryItems),
            requestBody: body,
            retryConfig: Metadata.retryConfig(for: "CreateCampfireUpload"),
            requestOptions: requestOptions
        )
    }

    public func createChatbot(bucketId: Int, campfireId: Int, req: CreateChatbotRequest, requestOptions: RequestOptions = .init()) async throws -> Chatbot {
        return try await request(
            OperationInfo(service: "Campfires", operation: "CreateChatbot", resourceType: "chatbot", isMutation: true, projectId: bucketId, resourceId: campfireId),
            method: "POST",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateChatbot"),
            requestOptions: requestOptions
        )
    }

    public func deleteLine(campfireId: Int, lineId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Campfires", operation: "DeleteCampfireLine", resourceType: "campfire_line", isMutation: true, resourceId: lineId),
            method: "DELETE",
            path: "/chats/\(campfireId)/lines/\(lineId)",
            retryConfig: Metadata.retryConfig(for: "DeleteCampfireLine"),
            requestOptions: requestOptions
        )
    }

    public func deleteChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Campfires", operation: "DeleteChatbot", resourceType: "chatbot", isMutation: true, projectId: bucketId, resourceId: chatbotId),
            method: "DELETE",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations/\(chatbotId)",
            retryConfig: Metadata.retryConfig(for: "DeleteChatbot"),
            requestOptions: requestOptions
        )
    }

    public func get(campfireId: Int, requestOptions: RequestOptions = .init()) async throws -> Campfire {
        return try await request(
            OperationInfo(service: "Campfires", operation: "GetCampfire", resourceType: "campfire", isMutation: false, resourceId: campfireId),
            method: "GET",
            path: "/chats/\(campfireId)",
            retryConfig: Metadata.retryConfig(for: "GetCampfire"),
            requestOptions: requestOptions
        )
    }

    public func getLine(campfireId: Int, lineId: Int, requestOptions: RequestOptions = .init()) async throws -> CampfireLine {
        return try await request(
            OperationInfo(service: "Campfires", operation: "GetCampfireLine", resourceType: "campfire_line", isMutation: false, resourceId: lineId),
            method: "GET",
            path: "/chats/\(campfireId)/lines/\(lineId)",
            retryConfig: Metadata.retryConfig(for: "GetCampfireLine"),
            requestOptions: requestOptions
        )
    }

    public func getChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, requestOptions: RequestOptions = .init()) async throws -> Chatbot {
        return try await request(
            OperationInfo(service: "Campfires", operation: "GetChatbot", resourceType: "chatbot", isMutation: false, projectId: bucketId, resourceId: chatbotId),
            method: "GET",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations/\(chatbotId)",
            retryConfig: Metadata.retryConfig(for: "GetChatbot"),
            requestOptions: requestOptions
        )
    }

    public func listLines(campfireId: Int, options: ListLinesCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<CampfireLine> {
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
            retryConfig: Metadata.retryConfig(for: "ListCampfireLines"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listLines` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listLinesPage(campfireId: Int, options: ListLinesPageCampfireOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<CampfireLine> {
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
            retryConfig: Metadata.retryConfig(for: "ListCampfireLines"),
            requestOptions: requestOptions
        )
    }

    public func listUploads(campfireId: Int, options: ListUploadsCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<CampfireLine> {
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
            retryConfig: Metadata.retryConfig(for: "ListCampfireUploads"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listUploads` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listUploadsPage(campfireId: Int, options: ListUploadsPageCampfireOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<CampfireLine> {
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
            retryConfig: Metadata.retryConfig(for: "ListCampfireUploads"),
            requestOptions: requestOptions
        )
    }

    public func list(options: ListCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Campfire> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListCampfires", resourceType: "campfire", isMutation: false),
            path: "/chats.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListCampfires"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `list` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listPage(options: ListPageCampfireOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Campfire> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListCampfires", resourceType: "campfire", isMutation: false),
            path: "/chats.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListCampfires"),
            requestOptions: requestOptions
        )
    }

    public func listChatbots(bucketId: Int, campfireId: Int, options: ListChatbotsCampfireOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Chatbot> {
        return try await requestPaginated(
            OperationInfo(service: "Campfires", operation: "ListChatbots", resourceType: "chatbot", isMutation: false, projectId: bucketId, resourceId: campfireId),
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListChatbots"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listChatbots` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listChatbotsPage(bucketId: Int, campfireId: Int, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Chatbot> {
        return try await requestPage(
            OperationInfo(service: "Campfires", operation: "ListChatbots", resourceType: "chatbot", isMutation: false, projectId: bucketId, resourceId: campfireId),
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListChatbots"),
            requestOptions: requestOptions
        )
    }

    public func updateLine(campfireId: Int, lineId: Int, req: UpdateCampfireLineRequest, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Campfires", operation: "UpdateCampfireLine", resourceType: "campfire_line", isMutation: true, resourceId: lineId),
            method: "PUT",
            path: "/chats/\(campfireId)/lines/\(lineId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateCampfireLine"),
            requestOptions: requestOptions
        )
    }

    public func updateChatbot(bucketId: Int, campfireId: Int, chatbotId: Int, req: UpdateChatbotRequest, requestOptions: RequestOptions = .init()) async throws -> Chatbot {
        return try await request(
            OperationInfo(service: "Campfires", operation: "UpdateChatbot", resourceType: "chatbot", isMutation: true, projectId: bucketId, resourceId: chatbotId),
            method: "PUT",
            path: "/buckets/\(bucketId)/chats/\(campfireId)/integrations/\(chatbotId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateChatbot"),
            requestOptions: requestOptions
        )
    }
}
