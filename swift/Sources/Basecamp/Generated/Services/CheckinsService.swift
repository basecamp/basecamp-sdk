// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct ByPersonCheckinOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?
    public var maxItems: Int?

    public init(page: Int? = nil, maxItems: Int? = nil) {
        self.page = page
        self.maxItems = maxItems
    }
}

public struct ByPersonPageCheckinOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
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

public struct RemindersPageCheckinOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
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

public struct ListAnswersPageCheckinOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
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

public struct ListQuestionsPageCheckinOptions: Sendable {
    /// Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
    public var page: Int?

    public init(page: Int? = nil) {
        self.page = page
    }
}


public final class CheckinsService: BaseService, @unchecked Sendable {
    public func createAnswer(questionId: Int, req: QuestionAnswerPayload, requestOptions: RequestOptions = .init()) async throws -> Answer {
        return try await request(
            OperationInfo(service: "Checkins", operation: "CreateAnswer", resourceType: "answer", isMutation: true, resourceId: questionId),
            method: "POST",
            path: "/questions/\(questionId)/answers.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateAnswer"),
            requestOptions: requestOptions
        )
    }

    public func createQuestion(questionnaireId: Int, req: CreateQuestionRequest, requestOptions: RequestOptions = .init()) async throws -> Question {
        return try await request(
            OperationInfo(service: "Checkins", operation: "CreateQuestion", resourceType: "question", isMutation: true, resourceId: questionnaireId),
            method: "POST",
            path: "/questionnaires/\(questionnaireId)/questions.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "CreateQuestion"),
            requestOptions: requestOptions
        )
    }

    public func getAnswer(answerId: Int, requestOptions: RequestOptions = .init()) async throws -> Answer {
        return try await request(
            OperationInfo(service: "Checkins", operation: "GetAnswer", resourceType: "answer", isMutation: false, resourceId: answerId),
            method: "GET",
            path: "/question_answers/\(answerId)",
            retryConfig: Metadata.retryConfig(for: "GetAnswer"),
            requestOptions: requestOptions
        )
    }

    public func byPerson(questionId: Int, personId: Int, options: ByPersonCheckinOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Answer> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "GetAnswersByPerson", resourceType: "answers_by_person", isMutation: false, resourceId: personId),
            path: "/questions/\(questionId)/answers/by/\(personId)",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetAnswersByPerson"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `byPerson` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func byPersonPage(questionId: Int, personId: Int, options: ByPersonPageCheckinOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Answer> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Checkins", operation: "GetAnswersByPerson", resourceType: "answers_by_person", isMutation: false, resourceId: personId),
            path: "/questions/\(questionId)/answers/by/\(personId)",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetAnswersByPerson"),
            requestOptions: requestOptions
        )
    }

    public func getQuestion(questionId: Int, requestOptions: RequestOptions = .init()) async throws -> Question {
        return try await request(
            OperationInfo(service: "Checkins", operation: "GetQuestion", resourceType: "question", isMutation: false, resourceId: questionId),
            method: "GET",
            path: "/questions/\(questionId)",
            retryConfig: Metadata.retryConfig(for: "GetQuestion"),
            requestOptions: requestOptions
        )
    }

    public func reminders(options: RemindersCheckinOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<QuestionReminder> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "GetQuestionReminders", resourceType: "question_reminder", isMutation: false),
            path: "/my/question_reminders.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "GetQuestionReminders"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `reminders` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func remindersPage(options: RemindersPageCheckinOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<QuestionReminder> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Checkins", operation: "GetQuestionReminders", resourceType: "question_reminder", isMutation: false),
            path: "/my/question_reminders.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetQuestionReminders"),
            requestOptions: requestOptions
        )
    }

    public func getQuestionnaire(questionnaireId: Int, requestOptions: RequestOptions = .init()) async throws -> Questionnaire {
        return try await request(
            OperationInfo(service: "Checkins", operation: "GetQuestionnaire", resourceType: "questionnaire", isMutation: false, resourceId: questionnaireId),
            method: "GET",
            path: "/questionnaires/\(questionnaireId)",
            retryConfig: Metadata.retryConfig(for: "GetQuestionnaire"),
            requestOptions: requestOptions
        )
    }

    public func listAnswers(questionId: Int, options: ListAnswersCheckinOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Answer> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "ListAnswers", resourceType: "answer", isMutation: false, resourceId: questionId),
            path: "/questions/\(questionId)/answers.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListAnswers"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listAnswers` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listAnswersPage(questionId: Int, options: ListAnswersPageCheckinOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Answer> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Checkins", operation: "ListAnswers", resourceType: "answer", isMutation: false, resourceId: questionId),
            path: "/questions/\(questionId)/answers.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListAnswers"),
            requestOptions: requestOptions
        )
    }

    public func answerers(questionId: Int, options: AnswerersCheckinOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Person> {
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "ListQuestionAnswerers", resourceType: "question_answerer", isMutation: false, resourceId: questionId),
            path: "/questions/\(questionId)/answers/by.json",
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems) },
            retryConfig: Metadata.retryConfig(for: "ListQuestionAnswerers"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `answerers` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func answerersPage(questionId: Int, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Person> {
        return try await requestPage(
            OperationInfo(service: "Checkins", operation: "ListQuestionAnswerers", resourceType: "question_answerer", isMutation: false, resourceId: questionId),
            path: "/questions/\(questionId)/answers/by.json",
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListQuestionAnswerers"),
            requestOptions: requestOptions
        )
    }

    public func listQuestions(questionnaireId: Int, options: ListQuestionsCheckinOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Question> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "ListQuestions", resourceType: "question", isMutation: false, resourceId: questionnaireId),
            path: "/questionnaires/\(questionnaireId)/questions.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            paginationOpts: options.flatMap { PaginationOptions(maxItems: $0.maxItems, page: $0.page) },
            retryConfig: Metadata.retryConfig(for: "ListQuestions"),
            requestOptions: requestOptions
        )
    }

    /// Reads one page of `listQuestions` in exactly one request (SPEC section 8,
    /// Single-Page Reads). Pass a returned `next` as `continuation` to read the
    /// page after it. A non-empty `continuation` wins: this call's filters and
    /// `page` are ignored and the continuation's own query is sent. A nil or
    /// empty `continuation` reads the first page. One not on the configured base
    /// URL's origin, or whose path is not the one this call's path parameters
    /// build, throws a usage error before any request.
    public func listQuestionsPage(questionnaireId: Int, options: ListQuestionsPageCheckinOptions? = nil, continuation: String? = nil, requestOptions: RequestOptions = .init()) async throws -> Page<Question> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPage(
            OperationInfo(service: "Checkins", operation: "ListQuestions", resourceType: "question", isMutation: false, resourceId: questionnaireId),
            path: "/questionnaires/\(questionnaireId)/questions.json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "ListQuestions"),
            requestOptions: requestOptions
        )
    }

    public func pause(questionId: Int, requestOptions: RequestOptions = .init()) async throws -> PauseQuestionResponseContent {
        return try await request(
            OperationInfo(service: "Checkins", operation: "PauseQuestion", resourceType: "question", isMutation: true, resourceId: questionId),
            method: "POST",
            path: "/questions/\(questionId)/pause.json",
            retryConfig: Metadata.retryConfig(for: "PauseQuestion"),
            requestOptions: requestOptions
        )
    }

    public func resume(questionId: Int, requestOptions: RequestOptions = .init()) async throws -> ResumeQuestionResponseContent {
        return try await request(
            OperationInfo(service: "Checkins", operation: "ResumeQuestion", resourceType: "question", isMutation: true, resourceId: questionId),
            method: "DELETE",
            path: "/questions/\(questionId)/pause.json",
            retryConfig: Metadata.retryConfig(for: "ResumeQuestion"),
            requestOptions: requestOptions
        )
    }

    public func updateAnswer(answerId: Int, req: QuestionAnswerUpdatePayload, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Checkins", operation: "UpdateAnswer", resourceType: "answer", isMutation: true, resourceId: answerId),
            method: "PUT",
            path: "/question_answers/\(answerId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateAnswer"),
            requestOptions: requestOptions
        )
    }

    public func updateQuestion(questionId: Int, req: UpdateQuestionRequest, requestOptions: RequestOptions = .init()) async throws -> Question {
        return try await request(
            OperationInfo(service: "Checkins", operation: "UpdateQuestion", resourceType: "question", isMutation: true, resourceId: questionId),
            method: "PUT",
            path: "/questions/\(questionId)",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateQuestion"),
            requestOptions: requestOptions
        )
    }

    public func updateNotificationSettings(questionId: Int, req: UpdateQuestionNotificationSettingsRequest, requestOptions: RequestOptions = .init()) async throws -> UpdateQuestionNotificationSettingsResponseContent {
        return try await request(
            OperationInfo(service: "Checkins", operation: "UpdateQuestionNotificationSettings", resourceType: "question_notification_setting", isMutation: true, resourceId: questionId),
            method: "PUT",
            path: "/questions/\(questionId)/notification_settings.json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateQuestionNotificationSettings"),
            requestOptions: requestOptions
        )
    }
}
