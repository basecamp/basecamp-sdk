// @generated from OpenAPI spec — do not edit directly
import Foundation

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


/// The `EverythingService` surface as a protocol, for injecting a test double.
///
/// Depend on `any EverythingServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.everything` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol EverythingServiceProtocol: Sendable {
    func everythingCheckins(options: EverythingCheckinsEverythingOptions?) async throws -> ListResult<Recording>
    func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions?, continuation: String?) async throws -> Page<Recording>
    func everythingComments(options: EverythingCommentsEverythingOptions?) async throws -> ListResult<Recording>
    func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions?, continuation: String?) async throws -> Page<Recording>
    func everythingCompletedCards(options: EverythingCompletedCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup>
    func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup>
    func everythingCompletedTodos(options: EverythingCompletedTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup>
    func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup>
    func everythingFiles(options: EverythingFilesEverythingOptions?) async throws -> ListResult<EverythingFile>
    func everythingFilesPage(options: EverythingFilesPageEverythingOptions?, continuation: String?) async throws -> Page<EverythingFile>
    func everythingForwards(options: EverythingForwardsEverythingOptions?) async throws -> ListResult<Recording>
    func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions?, continuation: String?) async throws -> Page<Recording>
    func everythingMessages(options: EverythingMessagesEverythingOptions?) async throws -> ListResult<Recording>
    func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions?, continuation: String?) async throws -> Page<Recording>
    func everythingNoDueDateCards(options: EverythingNoDueDateCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup>
    func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup>
    func everythingNoDueDateTodos(options: EverythingNoDueDateTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup>
    func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup>
    func everythingNotNowCards(options: EverythingNotNowCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup>
    func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup>
    func everythingOpenCards(options: EverythingOpenCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup>
    func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup>
    func everythingOpenTodos(options: EverythingOpenTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup>
    func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup>
    func everythingOverdueCards(options: EverythingOverdueCardsEverythingOptions?) async throws -> [Card]
    func everythingOverdueTodos(options: EverythingOverdueTodosEverythingOptions?) async throws -> [Todo]
    func everythingUnassignedCards(options: EverythingUnassignedCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup>
    func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup>
    func everythingUnassignedTodos(options: EverythingUnassignedTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup>
    func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup>
}

extension EverythingServiceProtocol {
    public func everythingCheckins() async throws -> ListResult<Recording> {
        return try await everythingCheckins(options: nil)
    }
    public func everythingCheckinsPage() async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: nil, continuation: nil)
    }
    public func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions?) async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: options, continuation: nil)
    }
    public func everythingCheckinsPage(continuation: String?) async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: nil, continuation: continuation)
    }
    public func everythingComments() async throws -> ListResult<Recording> {
        return try await everythingComments(options: nil)
    }
    public func everythingCommentsPage() async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: nil, continuation: nil)
    }
    public func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions?) async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: options, continuation: nil)
    }
    public func everythingCommentsPage(continuation: String?) async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: nil, continuation: continuation)
    }
    public func everythingCompletedCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingCompletedCards(options: nil)
    }
    public func everythingCompletedCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: nil, continuation: nil)
    }
    public func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: options, continuation: nil)
    }
    public func everythingCompletedCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: nil, continuation: continuation)
    }
    public func everythingCompletedTodos() async throws -> ListResult<BucketTodosGroup> {
        return try await everythingCompletedTodos(options: nil)
    }
    public func everythingCompletedTodosPage() async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: nil, continuation: nil)
    }
    public func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions?) async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: options, continuation: nil)
    }
    public func everythingCompletedTodosPage(continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: nil, continuation: continuation)
    }
    public func everythingFiles() async throws -> ListResult<EverythingFile> {
        return try await everythingFiles(options: nil)
    }
    public func everythingFilesPage() async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: nil, continuation: nil)
    }
    public func everythingFilesPage(options: EverythingFilesPageEverythingOptions?) async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: options, continuation: nil)
    }
    public func everythingFilesPage(continuation: String?) async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: nil, continuation: continuation)
    }
    public func everythingForwards() async throws -> ListResult<Recording> {
        return try await everythingForwards(options: nil)
    }
    public func everythingForwardsPage() async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: nil, continuation: nil)
    }
    public func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions?) async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: options, continuation: nil)
    }
    public func everythingForwardsPage(continuation: String?) async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: nil, continuation: continuation)
    }
    public func everythingMessages() async throws -> ListResult<Recording> {
        return try await everythingMessages(options: nil)
    }
    public func everythingMessagesPage() async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: nil, continuation: nil)
    }
    public func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions?) async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: options, continuation: nil)
    }
    public func everythingMessagesPage(continuation: String?) async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: nil, continuation: continuation)
    }
    public func everythingNoDueDateCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingNoDueDateCards(options: nil)
    }
    public func everythingNoDueDateCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: nil, continuation: nil)
    }
    public func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: options, continuation: nil)
    }
    public func everythingNoDueDateCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: nil, continuation: continuation)
    }
    public func everythingNoDueDateTodos() async throws -> ListResult<BucketTodosGroup> {
        return try await everythingNoDueDateTodos(options: nil)
    }
    public func everythingNoDueDateTodosPage() async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: nil, continuation: nil)
    }
    public func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions?) async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: options, continuation: nil)
    }
    public func everythingNoDueDateTodosPage(continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: nil, continuation: continuation)
    }
    public func everythingNotNowCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingNotNowCards(options: nil)
    }
    public func everythingNotNowCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: nil, continuation: nil)
    }
    public func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: options, continuation: nil)
    }
    public func everythingNotNowCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: nil, continuation: continuation)
    }
    public func everythingOpenCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingOpenCards(options: nil)
    }
    public func everythingOpenCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: nil, continuation: nil)
    }
    public func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: options, continuation: nil)
    }
    public func everythingOpenCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: nil, continuation: continuation)
    }
    public func everythingOpenTodos() async throws -> ListResult<BucketTodosGroup> {
        return try await everythingOpenTodos(options: nil)
    }
    public func everythingOpenTodosPage() async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: nil, continuation: nil)
    }
    public func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions?) async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: options, continuation: nil)
    }
    public func everythingOpenTodosPage(continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: nil, continuation: continuation)
    }
    public func everythingOverdueCards() async throws -> [Card] {
        return try await everythingOverdueCards(options: nil)
    }
    public func everythingOverdueTodos() async throws -> [Todo] {
        return try await everythingOverdueTodos(options: nil)
    }
    public func everythingUnassignedCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingUnassignedCards(options: nil)
    }
    public func everythingUnassignedCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: nil, continuation: nil)
    }
    public func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: options, continuation: nil)
    }
    public func everythingUnassignedCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: nil, continuation: continuation)
    }
    public func everythingUnassignedTodos() async throws -> ListResult<BucketTodosGroup> {
        return try await everythingUnassignedTodos(options: nil)
    }
    public func everythingUnassignedTodosPage() async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: nil, continuation: nil)
    }
    public func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions?) async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: options, continuation: nil)
    }
    public func everythingUnassignedTodosPage(continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: nil, continuation: continuation)
    }
}

extension EverythingServiceProtocol where Self: BasecampFake {
    public func everythingCheckins(options: EverythingCheckinsEverythingOptions?) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingCheckins")
    }
    public func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions?, continuation: String?) async throws -> Page<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingCheckinsPage")
    }
    public func everythingComments(options: EverythingCommentsEverythingOptions?) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingComments")
    }
    public func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions?, continuation: String?) async throws -> Page<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingCommentsPage")
    }
    public func everythingCompletedCards(options: EverythingCompletedCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingCompletedCards")
    }
    public func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingCompletedCardsPage")
    }
    public func everythingCompletedTodos(options: EverythingCompletedTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingCompletedTodos")
    }
    public func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingCompletedTodosPage")
    }
    public func everythingFiles(options: EverythingFilesEverythingOptions?) async throws -> ListResult<EverythingFile> {
        throw NotFakedError(service: "EverythingService", method: "everythingFiles")
    }
    public func everythingFilesPage(options: EverythingFilesPageEverythingOptions?, continuation: String?) async throws -> Page<EverythingFile> {
        throw NotFakedError(service: "EverythingService", method: "everythingFilesPage")
    }
    public func everythingForwards(options: EverythingForwardsEverythingOptions?) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingForwards")
    }
    public func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions?, continuation: String?) async throws -> Page<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingForwardsPage")
    }
    public func everythingMessages(options: EverythingMessagesEverythingOptions?) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingMessages")
    }
    public func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions?, continuation: String?) async throws -> Page<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingMessagesPage")
    }
    public func everythingNoDueDateCards(options: EverythingNoDueDateCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNoDueDateCards")
    }
    public func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNoDueDateCardsPage")
    }
    public func everythingNoDueDateTodos(options: EverythingNoDueDateTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNoDueDateTodos")
    }
    public func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNoDueDateTodosPage")
    }
    public func everythingNotNowCards(options: EverythingNotNowCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNotNowCards")
    }
    public func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNotNowCardsPage")
    }
    public func everythingOpenCards(options: EverythingOpenCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingOpenCards")
    }
    public func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingOpenCardsPage")
    }
    public func everythingOpenTodos(options: EverythingOpenTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingOpenTodos")
    }
    public func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingOpenTodosPage")
    }
    public func everythingOverdueCards(options: EverythingOverdueCardsEverythingOptions?) async throws -> [Card] {
        throw NotFakedError(service: "EverythingService", method: "everythingOverdueCards")
    }
    public func everythingOverdueTodos(options: EverythingOverdueTodosEverythingOptions?) async throws -> [Todo] {
        throw NotFakedError(service: "EverythingService", method: "everythingOverdueTodos")
    }
    public func everythingUnassignedCards(options: EverythingUnassignedCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingUnassignedCards")
    }
    public func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingUnassignedCardsPage")
    }
    public func everythingUnassignedTodos(options: EverythingUnassignedTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingUnassignedTodos")
    }
    public func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingUnassignedTodosPage")
    }
}

public final class EverythingService: BaseService, @unchecked Sendable {
    public func everythingCheckins(options: EverythingCheckinsEverythingOptions? = nil) async throws -> ListResult<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingCheckins", resourceType: "everything_checkin", isMutation: false),
            path: "/checkins.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingCheckins")
        )
    }

    /// Reads one page of `everythingCheckins` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingCheckins", resourceType: "everything_checkin", isMutation: false),
            path: "/checkins.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingCheckins")
        )
    }

    public func everythingComments(options: EverythingCommentsEverythingOptions? = nil) async throws -> ListResult<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingComments", resourceType: "everything_comment", isMutation: false),
            path: "/comments.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingComments")
        )
    }

    /// Reads one page of `everythingComments` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingComments", resourceType: "everything_comment", isMutation: false),
            path: "/comments.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingComments")
        )
    }

    public func everythingCompletedCards(options: EverythingCompletedCardsEverythingOptions? = nil) async throws -> ListResult<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingCompletedCards")
        )
    }

    /// Reads one page of `everythingCompletedCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingCompletedCards")
        )
    }

    public func everythingCompletedTodos(options: EverythingCompletedTodosEverythingOptions? = nil) async throws -> ListResult<BucketTodosGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingCompletedTodos")
        )
    }

    /// Reads one page of `everythingCompletedTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<BucketTodosGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingCompletedTodos")
        )
    }

    public func everythingFiles(options: EverythingFilesEverythingOptions? = nil) async throws -> ListResult<EverythingFile> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingFiles")
        )
    }

    /// Reads one page of `everythingFiles` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingFilesPage(options: EverythingFilesPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<EverythingFile> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingFiles")
        )
    }

    public func everythingForwards(options: EverythingForwardsEverythingOptions? = nil) async throws -> ListResult<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingForwards", resourceType: "everything_forward", isMutation: false),
            path: "/forwards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingForwards")
        )
    }

    /// Reads one page of `everythingForwards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingForwards", resourceType: "everything_forward", isMutation: false),
            path: "/forwards.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingForwards")
        )
    }

    public func everythingMessages(options: EverythingMessagesEverythingOptions? = nil) async throws -> ListResult<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Everything", operation: "GetEverythingMessages", resourceType: "everything_message", isMutation: false),
            path: "/messages.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetEverythingMessages")
        )
    }

    /// Reads one page of `everythingMessages` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<Recording> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Everything", operation: "GetEverythingMessages", resourceType: "everything_message", isMutation: false),
            path: "/messages.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetEverythingMessages")
        )
    }

    public func everythingNoDueDateCards(options: EverythingNoDueDateCardsEverythingOptions? = nil) async throws -> ListResult<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingNoDueDateCards")
        )
    }

    /// Reads one page of `everythingNoDueDateCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingNoDueDateCards")
        )
    }

    public func everythingNoDueDateTodos(options: EverythingNoDueDateTodosEverythingOptions? = nil) async throws -> ListResult<BucketTodosGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingNoDueDateTodos")
        )
    }

    /// Reads one page of `everythingNoDueDateTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<BucketTodosGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingNoDueDateTodos")
        )
    }

    public func everythingNotNowCards(options: EverythingNotNowCardsEverythingOptions? = nil) async throws -> ListResult<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingNotNowCards")
        )
    }

    /// Reads one page of `everythingNotNowCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingNotNowCards")
        )
    }

    public func everythingOpenCards(options: EverythingOpenCardsEverythingOptions? = nil) async throws -> ListResult<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingOpenCards")
        )
    }

    /// Reads one page of `everythingOpenCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingOpenCards")
        )
    }

    public func everythingOpenTodos(options: EverythingOpenTodosEverythingOptions? = nil) async throws -> ListResult<BucketTodosGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingOpenTodos")
        )
    }

    /// Reads one page of `everythingOpenTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<BucketTodosGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingOpenTodos")
        )
    }

    public func everythingOverdueCards(options: EverythingOverdueCardsEverythingOptions? = nil) async throws -> [Card] {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingOverdueCards")
        )
    }

    public func everythingOverdueTodos(options: EverythingOverdueTodosEverythingOptions? = nil) async throws -> [Todo] {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingOverdueTodos")
        )
    }

    public func everythingUnassignedCards(options: EverythingUnassignedCardsEverythingOptions? = nil) async throws -> ListResult<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingUnassignedCards")
        )
    }

    /// Reads one page of `everythingUnassignedCards` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<BucketCardsGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingUnassignedCards")
        )
    }

    public func everythingUnassignedTodos(options: EverythingUnassignedTodosEverythingOptions? = nil) async throws -> ListResult<BucketTodosGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingUnassignedTodos")
        )
    }

    /// Reads one page of `everythingUnassignedTodos` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions? = nil, continuation: String? = nil) async throws -> Page<BucketTodosGroup> {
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
            retryConfig: Metadata.retryConfig(for: "GetEverythingUnassignedTodos")
        )
    }
}

extension EverythingService: EverythingServiceProtocol {}
