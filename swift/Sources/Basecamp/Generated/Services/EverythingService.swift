// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCard
import BasecampSharedDoorService
import BasecampSharedPerson
import BasecampSharedRecording
import BasecampSharedRecordingBucket
import BasecampSharedRecordingCategory
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRecurrenceSchedule
import BasecampSharedRichTextAttachment
import BasecampSharedSubtask
import BasecampSharedTodo
import BasecampSharedTodoBucket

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
    func everythingCheckins(options: EverythingCheckinsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording>
    func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording>
    func everythingComments(options: EverythingCommentsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording>
    func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording>
    func everythingCompletedCards(options: EverythingCompletedCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup>
    func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup>
    func everythingCompletedTodos(options: EverythingCompletedTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup>
    func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup>
    func everythingFiles(options: EverythingFilesEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<EverythingFile>
    func everythingFilesPage(options: EverythingFilesPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<EverythingFile>
    func everythingForwards(options: EverythingForwardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording>
    func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording>
    func everythingMessages(options: EverythingMessagesEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording>
    func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording>
    func everythingNoDueDateCards(options: EverythingNoDueDateCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup>
    func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup>
    func everythingNoDueDateTodos(options: EverythingNoDueDateTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup>
    func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup>
    func everythingNotNowCards(options: EverythingNotNowCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup>
    func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup>
    func everythingOpenCards(options: EverythingOpenCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup>
    func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup>
    func everythingOpenTodos(options: EverythingOpenTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup>
    func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup>
    func everythingOverdueCards(options: EverythingOverdueCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> [Card]
    func everythingOverdueTodos(options: EverythingOverdueTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> [Todo]
    func everythingUnassignedCards(options: EverythingUnassignedCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup>
    func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup>
    func everythingUnassignedTodos(options: EverythingUnassignedTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup>
    func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup>
}

extension EverythingServiceProtocol {
    @_alwaysEmitIntoClient public func everythingCheckins() async throws -> ListResult<Recording> {
        return try await everythingCheckins(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCheckins(options: EverythingCheckinsEverythingOptions?) async throws -> ListResult<Recording> {
        return try await everythingCheckins(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCheckins(requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        return try await everythingCheckins(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCheckinsPage() async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions?) async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCheckinsPage(continuation: String?) async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions?, continuation: String?) async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCheckinsPage(requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCheckinsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingCheckinsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingComments() async throws -> ListResult<Recording> {
        return try await everythingComments(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingComments(options: EverythingCommentsEverythingOptions?) async throws -> ListResult<Recording> {
        return try await everythingComments(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingComments(requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        return try await everythingComments(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCommentsPage() async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions?) async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCommentsPage(continuation: String?) async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions?, continuation: String?) async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCommentsPage(requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCommentsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingCommentsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCompletedCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingCompletedCards(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedCards(options: EverythingCompletedCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingCompletedCards(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedCards(requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingCompletedCards(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCompletedCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedCardsPage(requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCompletedCardsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingCompletedCardsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodos() async throws -> ListResult<BucketTodosGroup> {
        return try await everythingCompletedTodos(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodos(options: EverythingCompletedTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup> {
        return try await everythingCompletedTodos(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodos(requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup> {
        return try await everythingCompletedTodos(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodosPage() async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions?) async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodosPage(continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodosPage(requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodosPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingCompletedTodosPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingFiles() async throws -> ListResult<EverythingFile> {
        return try await everythingFiles(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingFiles(options: EverythingFilesEverythingOptions?) async throws -> ListResult<EverythingFile> {
        return try await everythingFiles(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingFiles(requestOptions: RequestOptions) async throws -> ListResult<EverythingFile> {
        return try await everythingFiles(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingFilesPage() async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingFilesPage(options: EverythingFilesPageEverythingOptions?) async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingFilesPage(continuation: String?) async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingFilesPage(options: EverythingFilesPageEverythingOptions?, continuation: String?) async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingFilesPage(requestOptions: RequestOptions) async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingFilesPage(options: EverythingFilesPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingFilesPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<EverythingFile> {
        return try await everythingFilesPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingForwards() async throws -> ListResult<Recording> {
        return try await everythingForwards(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingForwards(options: EverythingForwardsEverythingOptions?) async throws -> ListResult<Recording> {
        return try await everythingForwards(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingForwards(requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        return try await everythingForwards(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingForwardsPage() async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions?) async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingForwardsPage(continuation: String?) async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions?, continuation: String?) async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingForwardsPage(requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingForwardsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingForwardsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingMessages() async throws -> ListResult<Recording> {
        return try await everythingMessages(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingMessages(options: EverythingMessagesEverythingOptions?) async throws -> ListResult<Recording> {
        return try await everythingMessages(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingMessages(requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        return try await everythingMessages(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingMessagesPage() async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions?) async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingMessagesPage(continuation: String?) async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions?, continuation: String?) async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingMessagesPage(requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingMessagesPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        return try await everythingMessagesPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingNoDueDateCards(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCards(options: EverythingNoDueDateCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingNoDueDateCards(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCards(requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingNoDueDateCards(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCardsPage(requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCardsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingNoDueDateCardsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodos() async throws -> ListResult<BucketTodosGroup> {
        return try await everythingNoDueDateTodos(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodos(options: EverythingNoDueDateTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup> {
        return try await everythingNoDueDateTodos(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodos(requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup> {
        return try await everythingNoDueDateTodos(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodosPage() async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions?) async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodosPage(continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodosPage(requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodosPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingNoDueDateTodosPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNotNowCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingNotNowCards(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNotNowCards(options: EverythingNotNowCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingNotNowCards(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNotNowCards(requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingNotNowCards(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNotNowCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNotNowCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingNotNowCardsPage(requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingNotNowCardsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingNotNowCardsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOpenCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingOpenCards(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenCards(options: EverythingOpenCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingOpenCards(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenCards(requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingOpenCards(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOpenCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenCardsPage(requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOpenCardsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingOpenCardsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOpenTodos() async throws -> ListResult<BucketTodosGroup> {
        return try await everythingOpenTodos(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenTodos(options: EverythingOpenTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup> {
        return try await everythingOpenTodos(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenTodos(requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup> {
        return try await everythingOpenTodos(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOpenTodosPage() async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions?) async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenTodosPage(continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOpenTodosPage(requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOpenTodosPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingOpenTodosPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOverdueCards() async throws -> [Card] {
        return try await everythingOverdueCards(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOverdueCards(options: EverythingOverdueCardsEverythingOptions?) async throws -> [Card] {
        return try await everythingOverdueCards(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOverdueCards(requestOptions: RequestOptions) async throws -> [Card] {
        return try await everythingOverdueCards(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingOverdueTodos() async throws -> [Todo] {
        return try await everythingOverdueTodos(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOverdueTodos(options: EverythingOverdueTodosEverythingOptions?) async throws -> [Todo] {
        return try await everythingOverdueTodos(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingOverdueTodos(requestOptions: RequestOptions) async throws -> [Todo] {
        return try await everythingOverdueTodos(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCards() async throws -> ListResult<BucketCardsGroup> {
        return try await everythingUnassignedCards(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCards(options: EverythingUnassignedCardsEverythingOptions?) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingUnassignedCards(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCards(requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        return try await everythingUnassignedCards(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCardsPage() async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions?) async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCardsPage(continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions?, continuation: String?) async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCardsPage(requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCardsPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        return try await everythingUnassignedCardsPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodos() async throws -> ListResult<BucketTodosGroup> {
        return try await everythingUnassignedTodos(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodos(options: EverythingUnassignedTodosEverythingOptions?) async throws -> ListResult<BucketTodosGroup> {
        return try await everythingUnassignedTodos(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodos(requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup> {
        return try await everythingUnassignedTodos(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodosPage() async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions?) async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodosPage(continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions?, continuation: String?) async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodosPage(requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodosPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        return try await everythingUnassignedTodosPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
}

extension EverythingServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func everythingCheckins(options: EverythingCheckinsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingCheckins", requirement: "everythingCheckins(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingCheckinsPage(options: EverythingCheckinsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingCheckinsPage", requirement: "everythingCheckinsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingComments(options: EverythingCommentsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingComments", requirement: "everythingComments(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingCommentsPage(options: EverythingCommentsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingCommentsPage", requirement: "everythingCommentsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingCompletedCards(options: EverythingCompletedCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingCompletedCards", requirement: "everythingCompletedCards(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingCompletedCardsPage(options: EverythingCompletedCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingCompletedCardsPage", requirement: "everythingCompletedCardsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodos(options: EverythingCompletedTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingCompletedTodos", requirement: "everythingCompletedTodos(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingCompletedTodosPage(options: EverythingCompletedTodosPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingCompletedTodosPage", requirement: "everythingCompletedTodosPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingFiles(options: EverythingFilesEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<EverythingFile> {
        throw NotFakedError(service: "EverythingService", method: "everythingFiles", requirement: "everythingFiles(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingFilesPage(options: EverythingFilesPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<EverythingFile> {
        throw NotFakedError(service: "EverythingService", method: "everythingFilesPage", requirement: "everythingFilesPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingForwards(options: EverythingForwardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingForwards", requirement: "everythingForwards(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingForwardsPage(options: EverythingForwardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingForwardsPage", requirement: "everythingForwardsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingMessages(options: EverythingMessagesEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingMessages", requirement: "everythingMessages(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingMessagesPage(options: EverythingMessagesPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Recording> {
        throw NotFakedError(service: "EverythingService", method: "everythingMessagesPage", requirement: "everythingMessagesPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCards(options: EverythingNoDueDateCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNoDueDateCards", requirement: "everythingNoDueDateCards(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateCardsPage(options: EverythingNoDueDateCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNoDueDateCardsPage", requirement: "everythingNoDueDateCardsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodos(options: EverythingNoDueDateTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNoDueDateTodos", requirement: "everythingNoDueDateTodos(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingNoDueDateTodosPage(options: EverythingNoDueDateTodosPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNoDueDateTodosPage", requirement: "everythingNoDueDateTodosPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingNotNowCards(options: EverythingNotNowCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNotNowCards", requirement: "everythingNotNowCards(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingNotNowCardsPage(options: EverythingNotNowCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingNotNowCardsPage", requirement: "everythingNotNowCardsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingOpenCards(options: EverythingOpenCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingOpenCards", requirement: "everythingOpenCards(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingOpenCardsPage(options: EverythingOpenCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingOpenCardsPage", requirement: "everythingOpenCardsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingOpenTodos(options: EverythingOpenTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingOpenTodos", requirement: "everythingOpenTodos(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingOpenTodosPage(options: EverythingOpenTodosPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingOpenTodosPage", requirement: "everythingOpenTodosPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingOverdueCards(options: EverythingOverdueCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> [Card] {
        throw NotFakedError(service: "EverythingService", method: "everythingOverdueCards", requirement: "everythingOverdueCards(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingOverdueTodos(options: EverythingOverdueTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> [Todo] {
        throw NotFakedError(service: "EverythingService", method: "everythingOverdueTodos", requirement: "everythingOverdueTodos(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCards(options: EverythingUnassignedCardsEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingUnassignedCards", requirement: "everythingUnassignedCards(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingUnassignedCardsPage(options: EverythingUnassignedCardsPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketCardsGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingUnassignedCardsPage", requirement: "everythingUnassignedCardsPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodos(options: EverythingUnassignedTodosEverythingOptions?, requestOptions: RequestOptions) async throws -> ListResult<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingUnassignedTodos", requirement: "everythingUnassignedTodos(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func everythingUnassignedTodosPage(options: EverythingUnassignedTodosPageEverythingOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<BucketTodosGroup> {
        throw NotFakedError(service: "EverythingService", method: "everythingUnassignedTodosPage", requirement: "everythingUnassignedTodosPage(options:continuation:requestOptions:)")
    }
}

public final class EverythingService: BaseService, @unchecked Sendable {
    /// Get every automatic check-in answer across all accessible projects, newest-first.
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

    /// Get every comment across all accessible projects, newest-first (paginated).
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

    /// Completed cards across all accessible projects, grouped by project (paginated).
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

    /// Completed to-dos across all accessible projects, grouped by project (paginated).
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

    /// Get every file recording across all accessible projects, newest-first (paginated).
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

    /// Get every inbox forward across all accessible projects, newest-first (paginated).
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

    /// Get every message across all accessible projects, newest-first (paginated).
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

    /// Open cards with no due date across all accessible projects, grouped by project (paginated).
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

    /// Open to-dos with no due date across all accessible projects, grouped by project (paginated).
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

    /// Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated).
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

    /// Incomplete cards in active columns across all accessible projects, grouped by project (paginated).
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

    /// Active, incomplete to-dos across all accessible projects, grouped by project (paginated).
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

    /// Get every overdue card across all accessible projects, oldest-due-date-first.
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

    /// Get every overdue to-do across all accessible projects, oldest-due-date-first.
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

    /// Open, unassigned cards across all accessible projects, grouped by project (paginated).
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

    /// Open, unassigned to-dos across all accessible projects, grouped by project (paginated).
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

extension EverythingService: EverythingServiceProtocol {}
