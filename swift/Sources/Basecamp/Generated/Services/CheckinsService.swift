// @generated from OpenAPI spec — do not edit directly
import Foundation

public struct ByPersonCheckinOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct RemindersCheckinOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ListAnswersCheckinOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct AnswerersCheckinOptions: Sendable {
    public var maxItems: Int?

    public init(maxItems: Int? = nil) {
        self.maxItems = maxItems
    }
}

public struct ListQuestionsCheckinOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}


/// The `CheckinsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CheckinsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.checkins` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CheckinsServiceProtocol: Sendable {
    func createAnswer(questionId: Int, req: QuestionAnswerPayload) async throws -> Answer
    func createQuestion(questionnaireId: Int, req: CreateQuestionRequest) async throws -> Question
    func getAnswer(answerId: Int) async throws -> Answer
    func byPerson(questionId: Int, personId: Int, options: ByPersonCheckinOptions?) async throws -> ListResult<Answer>
    func getQuestion(questionId: Int) async throws -> Question
    func reminders(options: RemindersCheckinOptions?) async throws -> ListResult<QuestionReminder>
    func getQuestionnaire(questionnaireId: Int) async throws -> Questionnaire
    func listAnswers(questionId: Int, options: ListAnswersCheckinOptions?) async throws -> ListResult<Answer>
    func answerers(questionId: Int, options: AnswerersCheckinOptions?) async throws -> ListResult<Person>
    func listQuestions(questionnaireId: Int, options: ListQuestionsCheckinOptions?) async throws -> ListResult<Question>
    func pause(questionId: Int) async throws -> PauseQuestionResponseContent
    func resume(questionId: Int) async throws -> ResumeQuestionResponseContent
    func updateAnswer(answerId: Int, req: QuestionAnswerUpdatePayload) async throws
    func updateQuestion(questionId: Int, req: UpdateQuestionRequest) async throws -> Question
    func updateNotificationSettings(questionId: Int, req: UpdateQuestionNotificationSettingsRequest) async throws -> UpdateQuestionNotificationSettingsResponseContent
}

extension CheckinsServiceProtocol {
    public func byPerson(questionId: Int, personId: Int) async throws -> ListResult<Answer> {
        return try await byPerson(questionId: questionId, personId: personId, options: nil)
    }
    public func reminders() async throws -> ListResult<QuestionReminder> {
        return try await reminders(options: nil)
    }
    public func listAnswers(questionId: Int) async throws -> ListResult<Answer> {
        return try await listAnswers(questionId: questionId, options: nil)
    }
    public func answerers(questionId: Int) async throws -> ListResult<Person> {
        return try await answerers(questionId: questionId, options: nil)
    }
    public func listQuestions(questionnaireId: Int) async throws -> ListResult<Question> {
        return try await listQuestions(questionnaireId: questionnaireId, options: nil)
    }
}

extension CheckinsServiceProtocol where Self: BasecampFake {
    public func createAnswer(questionId: Int, req: QuestionAnswerPayload) async throws -> Answer {
        throw NotFakedError(service: "CheckinsService", method: "createAnswer")
    }
    public func createQuestion(questionnaireId: Int, req: CreateQuestionRequest) async throws -> Question {
        throw NotFakedError(service: "CheckinsService", method: "createQuestion")
    }
    public func getAnswer(answerId: Int) async throws -> Answer {
        throw NotFakedError(service: "CheckinsService", method: "getAnswer")
    }
    public func byPerson(questionId: Int, personId: Int, options: ByPersonCheckinOptions?) async throws -> ListResult<Answer> {
        throw NotFakedError(service: "CheckinsService", method: "byPerson")
    }
    public func getQuestion(questionId: Int) async throws -> Question {
        throw NotFakedError(service: "CheckinsService", method: "getQuestion")
    }
    public func reminders(options: RemindersCheckinOptions?) async throws -> ListResult<QuestionReminder> {
        throw NotFakedError(service: "CheckinsService", method: "reminders")
    }
    public func getQuestionnaire(questionnaireId: Int) async throws -> Questionnaire {
        throw NotFakedError(service: "CheckinsService", method: "getQuestionnaire")
    }
    public func listAnswers(questionId: Int, options: ListAnswersCheckinOptions?) async throws -> ListResult<Answer> {
        throw NotFakedError(service: "CheckinsService", method: "listAnswers")
    }
    public func answerers(questionId: Int, options: AnswerersCheckinOptions?) async throws -> ListResult<Person> {
        throw NotFakedError(service: "CheckinsService", method: "answerers")
    }
    public func listQuestions(questionnaireId: Int, options: ListQuestionsCheckinOptions?) async throws -> ListResult<Question> {
        throw NotFakedError(service: "CheckinsService", method: "listQuestions")
    }
    public func pause(questionId: Int) async throws -> PauseQuestionResponseContent {
        throw NotFakedError(service: "CheckinsService", method: "pause")
    }
    public func resume(questionId: Int) async throws -> ResumeQuestionResponseContent {
        throw NotFakedError(service: "CheckinsService", method: "resume")
    }
    public func updateAnswer(answerId: Int, req: QuestionAnswerUpdatePayload) async throws {
        throw NotFakedError(service: "CheckinsService", method: "updateAnswer")
    }
    public func updateQuestion(questionId: Int, req: UpdateQuestionRequest) async throws -> Question {
        throw NotFakedError(service: "CheckinsService", method: "updateQuestion")
    }
    public func updateNotificationSettings(questionId: Int, req: UpdateQuestionNotificationSettingsRequest) async throws -> UpdateQuestionNotificationSettingsResponseContent {
        throw NotFakedError(service: "CheckinsService", method: "updateNotificationSettings")
    }
}

public final class CheckinsService: BaseService, @unchecked Sendable {
    public func createAnswer(questionId: Int, req: QuestionAnswerPayload) async throws -> Answer {
        return try await request(
            OperationInfo(service: "Checkins", operation: "CreateAnswer", resourceType: "answer", isMutation: true, resourceId: questionId),
            method: "POST",
            path: "/questions/\(questionId)/answers.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateAnswer")
        )
    }

    public func createQuestion(questionnaireId: Int, req: CreateQuestionRequest) async throws -> Question {
        return try await request(
            OperationInfo(service: "Checkins", operation: "CreateQuestion", resourceType: "question", isMutation: true, resourceId: questionnaireId),
            method: "POST",
            path: "/questionnaires/\(questionnaireId)/questions.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateQuestion")
        )
    }

    public func getAnswer(answerId: Int) async throws -> Answer {
        return try await request(
            OperationInfo(service: "Checkins", operation: "GetAnswer", resourceType: "answer", isMutation: false, resourceId: answerId),
            method: "GET",
            path: "/question_answers/\(answerId)",
            retryConfig: Metadata.retryConfig(for: "GetAnswer")
        )
    }

    public func byPerson(questionId: Int, personId: Int, options: ByPersonCheckinOptions? = nil) async throws -> ListResult<Answer> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "GetAnswersByPerson", resourceType: "answers_by_person", isMutation: false, resourceId: personId),
            path: "/questions/\(questionId)/answers/by/\(personId)",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetAnswersByPerson")
        )
    }

    public func getQuestion(questionId: Int) async throws -> Question {
        return try await request(
            OperationInfo(service: "Checkins", operation: "GetQuestion", resourceType: "question", isMutation: false, resourceId: questionId),
            method: "GET",
            path: "/questions/\(questionId)",
            retryConfig: Metadata.retryConfig(for: "GetQuestion")
        )
    }

    public func reminders(options: RemindersCheckinOptions? = nil) async throws -> ListResult<QuestionReminder> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "GetQuestionReminders", resourceType: "question_reminder", isMutation: false),
            path: "/my/question_reminders.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetQuestionReminders")
        )
    }

    public func getQuestionnaire(questionnaireId: Int) async throws -> Questionnaire {
        return try await request(
            OperationInfo(service: "Checkins", operation: "GetQuestionnaire", resourceType: "questionnaire", isMutation: false, resourceId: questionnaireId),
            method: "GET",
            path: "/questionnaires/\(questionnaireId)",
            retryConfig: Metadata.retryConfig(for: "GetQuestionnaire")
        )
    }

    public func listAnswers(questionId: Int, options: ListAnswersCheckinOptions? = nil) async throws -> ListResult<Answer> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "ListAnswers", resourceType: "answer", isMutation: false, resourceId: questionId),
            path: "/questions/\(questionId)/answers.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListAnswers")
        )
    }

    public func answerers(questionId: Int, options: AnswerersCheckinOptions? = nil) async throws -> ListResult<Person> {
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "ListQuestionAnswerers", resourceType: "question_answerer", isMutation: false, resourceId: questionId),
            path: "/questions/\(questionId)/answers/by.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListQuestionAnswerers")
        )
    }

    public func listQuestions(questionnaireId: Int, options: ListQuestionsCheckinOptions? = nil) async throws -> ListResult<Question> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "ListQuestions", resourceType: "question", isMutation: false, resourceId: questionnaireId),
            path: "/questionnaires/\(questionnaireId)/questions.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListQuestions")
        )
    }

    public func pause(questionId: Int) async throws -> PauseQuestionResponseContent {
        return try await request(
            OperationInfo(service: "Checkins", operation: "PauseQuestion", resourceType: "question", isMutation: true, resourceId: questionId),
            method: "POST",
            path: "/questions/\(questionId)/pause.json",
            retryConfig: Metadata.retryConfig(for: "PauseQuestion")
        )
    }

    public func resume(questionId: Int) async throws -> ResumeQuestionResponseContent {
        return try await request(
            OperationInfo(service: "Checkins", operation: "ResumeQuestion", resourceType: "question", isMutation: true, resourceId: questionId),
            method: "DELETE",
            path: "/questions/\(questionId)/pause.json",
            retryConfig: Metadata.retryConfig(for: "ResumeQuestion")
        )
    }

    public func updateAnswer(answerId: Int, req: QuestionAnswerUpdatePayload) async throws {
        try await requestVoid(
            OperationInfo(service: "Checkins", operation: "UpdateAnswer", resourceType: "answer", isMutation: true, resourceId: answerId),
            method: "PUT",
            path: "/question_answers/\(answerId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateAnswer")
        )
    }

    public func updateQuestion(questionId: Int, req: UpdateQuestionRequest) async throws -> Question {
        return try await request(
            OperationInfo(service: "Checkins", operation: "UpdateQuestion", resourceType: "question", isMutation: true, resourceId: questionId),
            method: "PUT",
            path: "/questions/\(questionId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateQuestion")
        )
    }

    public func updateNotificationSettings(questionId: Int, req: UpdateQuestionNotificationSettingsRequest) async throws -> UpdateQuestionNotificationSettingsResponseContent {
        return try await request(
            OperationInfo(service: "Checkins", operation: "UpdateQuestionNotificationSettings", resourceType: "question_notification_setting", isMutation: true, resourceId: questionId),
            method: "PUT",
            path: "/questions/\(questionId)/notification_settings.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateQuestionNotificationSettings")
        )
    }
}

extension CheckinsService: CheckinsServiceProtocol {}
