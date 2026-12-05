// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct EverythingCheckinsEverythingOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingCheckinsPageEverythingOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct EverythingCommentsEverythingOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingCommentsPageEverythingOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct EverythingCompletedCardsEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        assigneeIds: [Int]? = nil,
        due: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingCompletedCardsPageEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(assigneeIds: [Int]? = nil, due: String? = nil, page: Int? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
    }
}

public struct EverythingCompletedTodosEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        assigneeIds: [Int]? = nil,
        due: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingCompletedTodosPageEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(assigneeIds: [Int]? = nil, due: String? = nil, page: Int? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
    }
}

public struct EverythingFilesEverythingOptions: Sendable {
    /// Filter by file kind: all (default), images, pdfs, documents, or videos.
    public var kind: String?
    /// Restrict to files created by the given people (repeatable).
    public var peopleIds: [Int]?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        kind: String? = nil,
        peopleIds: [Int]? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.kind = kind
        self.peopleIds = peopleIds
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingFilesPageEverythingOptions: Sendable {
    /// Filter by file kind: all (default), images, pdfs, documents, or videos.
    public var kind: String?
    /// Restrict to files created by the given people (repeatable).
    public var peopleIds: [Int]?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(kind: String? = nil, peopleIds: [Int]? = nil, page: Int? = nil) {
        self.kind = kind
        self.peopleIds = peopleIds
        self.page = page
    }
}

public struct EverythingForwardsEverythingOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingForwardsPageEverythingOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct EverythingMessagesEverythingOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingMessagesPageEverythingOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}

public struct EverythingNoDueDateCardsEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        assigneeIds: [Int]? = nil,
        due: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingNoDueDateCardsPageEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(assigneeIds: [Int]? = nil, due: String? = nil, page: Int? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
    }
}

public struct EverythingNoDueDateTodosEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        assigneeIds: [Int]? = nil,
        due: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingNoDueDateTodosPageEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(assigneeIds: [Int]? = nil, due: String? = nil, page: Int? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
    }
}

public struct EverythingNotNowCardsEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        assigneeIds: [Int]? = nil,
        due: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingNotNowCardsPageEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(assigneeIds: [Int]? = nil, due: String? = nil, page: Int? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
    }
}

public struct EverythingOpenCardsEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        assigneeIds: [Int]? = nil,
        due: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingOpenCardsPageEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(assigneeIds: [Int]? = nil, due: String? = nil, page: Int? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
    }
}

public struct EverythingOpenTodosEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        assigneeIds: [Int]? = nil,
        due: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingOpenTodosPageEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(assigneeIds: [Int]? = nil, due: String? = nil, page: Int? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
    }
}

public struct EverythingOverdueCardsEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?

    public init(assigneeIds: [Int]? = nil, due: String? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
    }
}

public struct EverythingOverdueTodosEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?

    public init(assigneeIds: [Int]? = nil, due: String? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
    }
}

public struct EverythingUnassignedCardsEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        assigneeIds: [Int]? = nil,
        due: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingUnassignedCardsPageEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(assigneeIds: [Int]? = nil, due: String? = nil, page: Int? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
    }
}

public struct EverythingUnassignedTodosEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(
        assigneeIds: [Int]? = nil,
        due: String? = nil,
        page: Int? = nil,
        maxItems: Int? = nil
    ) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
        self.maxItems = maxItems
    }
}

public struct EverythingUnassignedTodosPageEverythingOptions: Sendable {
    /// Restrict to tasks assigned to at least one of the given people (repeatable). Assignees on nested steps are not considered.
    public var assigneeIds: [Int]?
    /// Filter by due date: with, without, or overdue. Unrecognized values are ignored.
    public var due: String?
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(assigneeIds: [Int]? = nil, due: String? = nil, page: Int? = nil) {
        self.assigneeIds = assigneeIds
        self.due = due
        self.page = page
    }
}


public final class EverythingService: BaseService, @unchecked Sendable {
    public func everythingCheckins(options: EverythingCheckinsEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingCheckins", resourceType: "everything_checkin", isMutation: false),
            path: "/checkins.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingCheckins"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingCheckins` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingCheckins", resourceType: "everything_checkin", isMutation: false),
            path: "/checkins.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingCheckins"),
            requestOptions: requestOptions
        )
    }

    public func everythingComments(options: EverythingCommentsEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingComments", resourceType: "everything_comment", isMutation: false),
            path: "/comments.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingComments"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingComments` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingComments", resourceType: "everything_comment", isMutation: false),
            path: "/comments.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingComments"),
            requestOptions: requestOptions
        )
    }

    public func everythingCompletedCards(options: EverythingCompletedCardsEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingCompletedCards", resourceType: "everything_completed_card", isMutation: false),
            path: "/cards/completed.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingCompletedCards"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingCompletedCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingCompletedCards", resourceType: "everything_completed_card", isMutation: false),
            path: "/cards/completed.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingCompletedCards"),
            requestOptions: requestOptions
        )
    }

    public func everythingCompletedTodos(options: EverythingCompletedTodosEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BucketTodosGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingCompletedTodos", resourceType: "everything_completed_todo", isMutation: false),
            path: "/todos/completed.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingCompletedTodos"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingCompletedTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BucketTodosGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingCompletedTodos", resourceType: "everything_completed_todo", isMutation: false),
            path: "/todos/completed.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingCompletedTodos"),
            requestOptions: requestOptions
        )
    }

    public func everythingFiles(options: EverythingFilesEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<EverythingFile> {
        var queryItems: [URLQueryItem] = []
        if let kind = options?.kind {
            queryItems.append(URLQueryItem(name: "kind", value: kind))
        }
        if let peopleIds = options?.peopleIds {
            for item in peopleIds {
                queryItems.append(URLQueryItem(name: "people_ids[]", value: String(item)))
            }
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingFiles", resourceType: "everything_file", isMutation: false),
            path: "/files.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingFiles"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingFiles` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingFilesPage(options: EverythingFilesPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<EverythingFile> {
        var queryItems: [URLQueryItem] = []
        if let kind = options?.kind {
            queryItems.append(URLQueryItem(name: "kind", value: kind))
        }
        if let peopleIds = options?.peopleIds {
            for item in peopleIds {
                queryItems.append(URLQueryItem(name: "people_ids[]", value: String(item)))
            }
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingFiles", resourceType: "everything_file", isMutation: false),
            path: "/files.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingFiles"),
            requestOptions: requestOptions
        )
    }

    public func everythingForwards(options: EverythingForwardsEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingForwards", resourceType: "everything_forward", isMutation: false),
            path: "/forwards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingForwards"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingForwards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingForwards", resourceType: "everything_forward", isMutation: false),
            path: "/forwards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingForwards"),
            requestOptions: requestOptions
        )
    }

    public func everythingMessages(options: EverythingMessagesEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingMessages", resourceType: "everything_message", isMutation: false),
            path: "/messages.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingMessages"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingMessages` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingMessages", resourceType: "everything_message", isMutation: false),
            path: "/messages.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingMessages"),
            requestOptions: requestOptions
        )
    }

    public func everythingNoDueDateCards(options: EverythingNoDueDateCardsEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingNoDueDateCards", resourceType: "everything_no_due_date_card", isMutation: false),
            path: "/cards/no_due_date.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingNoDueDateCards"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingNoDueDateCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingNoDueDateCards", resourceType: "everything_no_due_date_card", isMutation: false),
            path: "/cards/no_due_date.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingNoDueDateCards"),
            requestOptions: requestOptions
        )
    }

    public func everythingNoDueDateTodos(options: EverythingNoDueDateTodosEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BucketTodosGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingNoDueDateTodos", resourceType: "everything_no_due_date_todo", isMutation: false),
            path: "/todos/no_due_date.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingNoDueDateTodos"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingNoDueDateTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BucketTodosGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingNoDueDateTodos", resourceType: "everything_no_due_date_todo", isMutation: false),
            path: "/todos/no_due_date.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingNoDueDateTodos"),
            requestOptions: requestOptions
        )
    }

    public func everythingNotNowCards(options: EverythingNotNowCardsEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingNotNowCards", resourceType: "everything_not_now_card", isMutation: false),
            path: "/cards/not_now.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingNotNowCards"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingNotNowCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingNotNowCards", resourceType: "everything_not_now_card", isMutation: false),
            path: "/cards/not_now.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingNotNowCards"),
            requestOptions: requestOptions
        )
    }

    public func everythingOpenCards(options: EverythingOpenCardsEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingOpenCards", resourceType: "everything_open_card", isMutation: false),
            path: "/cards/open.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingOpenCards"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingOpenCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingOpenCards", resourceType: "everything_open_card", isMutation: false),
            path: "/cards/open.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingOpenCards"),
            requestOptions: requestOptions
        )
    }

    public func everythingOpenTodos(options: EverythingOpenTodosEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BucketTodosGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingOpenTodos", resourceType: "everything_open_todo", isMutation: false),
            path: "/todos/open.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingOpenTodos"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingOpenTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BucketTodosGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingOpenTodos", resourceType: "everything_open_todo", isMutation: false),
            path: "/todos/open.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingOpenTodos"),
            requestOptions: requestOptions
        )
    }

    public func everythingOverdueCards(options: EverythingOverdueCardsEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> [Card] {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        return try await request(
            OperationInfo(service: "Everything", operation: "GetEverythingOverdueCards", resourceType: "everything_overdue_card", isMutation: false),
            method: "GET",
            path: "/cards/overdue.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetEverythingOverdueCards"),
            requestOptions: requestOptions
        )
    }

    public func everythingOverdueTodos(options: EverythingOverdueTodosEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> [Todo] {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        return try await request(
            OperationInfo(service: "Everything", operation: "GetEverythingOverdueTodos", resourceType: "everything_overdue_todo", isMutation: false),
            method: "GET",
            path: "/todos/overdue.json" + queryString(queryItems),
            retryConfig: Metadata.retryConfig(for: "GetEverythingOverdueTodos"),
            requestOptions: requestOptions
        )
    }

    public func everythingUnassignedCards(options: EverythingUnassignedCardsEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingUnassignedCards", resourceType: "everything_unassigned_card", isMutation: false),
            path: "/cards/unassigned.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingUnassignedCards"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingUnassignedCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BucketCardsGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingUnassignedCards", resourceType: "everything_unassigned_card", isMutation: false),
            path: "/cards/unassigned.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingUnassignedCards"),
            requestOptions: requestOptions
        )
    }

    public func everythingUnassignedTodos(options: EverythingUnassignedTodosEverythingOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<BucketTodosGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingUnassignedTodos", resourceType: "everything_unassigned_todo", isMutation: false),
            path: "/todos/unassigned.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingUnassignedTodos"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `everythingUnassignedTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<BucketTodosGroup> {
        var queryItems: [URLQueryItem] = []
        if let assigneeIds = options?.assigneeIds {
            for item in assigneeIds {
                queryItems.append(URLQueryItem(name: "assignee_ids[]", value: String(item)))
            }
        }
        if let due = options?.due {
            queryItems.append(URLQueryItem(name: "due", value: due))
        }
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingUnassignedTodos", resourceType: "everything_unassigned_todo", isMutation: false),
            path: "/todos/unassigned.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingUnassignedTodos"),
            requestOptions: requestOptions
        )
    }
}
