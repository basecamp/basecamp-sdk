// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment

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


/// The `CheckinsService` surface as a protocol, for injecting a test double.
///
/// Depend on `any CheckinsServiceProtocol` where code should be testable without
/// HTTP; `AccountClient.checkins` satisfies it. A fake conforms to
/// `BasecampFake` as well and implements only what its test calls; every other
/// method throws `NotFakedError`. Hand-written composites on the class (SPEC.md
/// section 18) are not requirements.
public protocol CheckinsServiceProtocol: Sendable {
    func createAnswer(questionId: Int, req: QuestionAnswerPayload, requestOptions: RequestOptions) async throws -> Answer
    func createQuestion(questionnaireId: Int, req: CreateQuestionRequest, requestOptions: RequestOptions) async throws -> Question
    func getAnswer(answerId: Int, requestOptions: RequestOptions) async throws -> Answer
    func byPerson(questionId: Int, personId: Int, options: ByPersonCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<Answer>
    func byPersonPage(questionId: Int, personId: Int, options: ByPersonPageCheckinOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Answer>
    func getQuestion(questionId: Int, requestOptions: RequestOptions) async throws -> Question
    func reminders(options: RemindersCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<QuestionReminder>
    func remindersPage(options: RemindersPageCheckinOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<QuestionReminder>
    func getQuestionnaire(questionnaireId: Int, requestOptions: RequestOptions) async throws -> Questionnaire
    func listAnswers(questionId: Int, options: ListAnswersCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<Answer>
    func listAnswersPage(questionId: Int, options: ListAnswersPageCheckinOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Answer>
    func answerers(questionId: Int, options: AnswerersCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<Person>
    func answerersPage(questionId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person>
    func listQuestions(questionnaireId: Int, options: ListQuestionsCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<Question>
    func listQuestionsPage(questionnaireId: Int, options: ListQuestionsPageCheckinOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Question>
    func pause(questionId: Int, requestOptions: RequestOptions) async throws -> PauseQuestionResponseContent
    func resume(questionId: Int, requestOptions: RequestOptions) async throws -> ResumeQuestionResponseContent
    func updateAnswer(answerId: Int, req: QuestionAnswerUpdatePayload, requestOptions: RequestOptions) async throws
    func updateQuestion(questionId: Int, req: UpdateQuestionRequest, requestOptions: RequestOptions) async throws -> Question
    func updateNotificationSettings(questionId: Int, req: UpdateQuestionNotificationSettingsRequest, requestOptions: RequestOptions) async throws -> UpdateQuestionNotificationSettingsResponseContent
}

extension CheckinsServiceProtocol {
    @_alwaysEmitIntoClient public func createAnswer(questionId: Int, req: QuestionAnswerPayload) async throws -> Answer {
        return try await createAnswer(questionId: questionId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func createQuestion(questionnaireId: Int, req: CreateQuestionRequest) async throws -> Question {
        return try await createQuestion(questionnaireId: questionnaireId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func getAnswer(answerId: Int) async throws -> Answer {
        return try await getAnswer(answerId: answerId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func byPerson(questionId: Int, personId: Int) async throws -> ListResult<Answer> {
        return try await byPerson(questionId: questionId, personId: personId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func byPerson(questionId: Int, personId: Int, options: ByPersonCheckinOptions?) async throws -> ListResult<Answer> {
        return try await byPerson(questionId: questionId, personId: personId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func byPerson(questionId: Int, personId: Int, requestOptions: RequestOptions) async throws -> ListResult<Answer> {
        return try await byPerson(questionId: questionId, personId: personId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func byPersonPage(questionId: Int, personId: Int) async throws -> Page<Answer> {
        return try await byPersonPage(questionId: questionId, personId: personId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func byPersonPage(questionId: Int, personId: Int, options: ByPersonPageCheckinOptions?) async throws -> Page<Answer> {
        return try await byPersonPage(questionId: questionId, personId: personId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func byPersonPage(questionId: Int, personId: Int, continuation: String?) async throws -> Page<Answer> {
        return try await byPersonPage(questionId: questionId, personId: personId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func byPersonPage(questionId: Int, personId: Int, options: ByPersonPageCheckinOptions?, continuation: String?) async throws -> Page<Answer> {
        return try await byPersonPage(questionId: questionId, personId: personId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func byPersonPage(questionId: Int, personId: Int, requestOptions: RequestOptions) async throws -> Page<Answer> {
        return try await byPersonPage(questionId: questionId, personId: personId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func byPersonPage(questionId: Int, personId: Int, options: ByPersonPageCheckinOptions?, requestOptions: RequestOptions) async throws -> Page<Answer> {
        return try await byPersonPage(questionId: questionId, personId: personId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func byPersonPage(questionId: Int, personId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Answer> {
        return try await byPersonPage(questionId: questionId, personId: personId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func getQuestion(questionId: Int) async throws -> Question {
        return try await getQuestion(questionId: questionId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func reminders() async throws -> ListResult<QuestionReminder> {
        return try await reminders(options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func reminders(options: RemindersCheckinOptions?) async throws -> ListResult<QuestionReminder> {
        return try await reminders(options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func reminders(requestOptions: RequestOptions) async throws -> ListResult<QuestionReminder> {
        return try await reminders(options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func remindersPage() async throws -> Page<QuestionReminder> {
        return try await remindersPage(options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func remindersPage(options: RemindersPageCheckinOptions?) async throws -> Page<QuestionReminder> {
        return try await remindersPage(options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func remindersPage(continuation: String?) async throws -> Page<QuestionReminder> {
        return try await remindersPage(options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func remindersPage(options: RemindersPageCheckinOptions?, continuation: String?) async throws -> Page<QuestionReminder> {
        return try await remindersPage(options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func remindersPage(requestOptions: RequestOptions) async throws -> Page<QuestionReminder> {
        return try await remindersPage(options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func remindersPage(options: RemindersPageCheckinOptions?, requestOptions: RequestOptions) async throws -> Page<QuestionReminder> {
        return try await remindersPage(options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func remindersPage(continuation: String?, requestOptions: RequestOptions) async throws -> Page<QuestionReminder> {
        return try await remindersPage(options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func getQuestionnaire(questionnaireId: Int) async throws -> Questionnaire {
        return try await getQuestionnaire(questionnaireId: questionnaireId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listAnswers(questionId: Int) async throws -> ListResult<Answer> {
        return try await listAnswers(questionId: questionId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listAnswers(questionId: Int, options: ListAnswersCheckinOptions?) async throws -> ListResult<Answer> {
        return try await listAnswers(questionId: questionId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listAnswers(questionId: Int, requestOptions: RequestOptions) async throws -> ListResult<Answer> {
        return try await listAnswers(questionId: questionId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listAnswersPage(questionId: Int) async throws -> Page<Answer> {
        return try await listAnswersPage(questionId: questionId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listAnswersPage(questionId: Int, options: ListAnswersPageCheckinOptions?) async throws -> Page<Answer> {
        return try await listAnswersPage(questionId: questionId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listAnswersPage(questionId: Int, continuation: String?) async throws -> Page<Answer> {
        return try await listAnswersPage(questionId: questionId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listAnswersPage(questionId: Int, options: ListAnswersPageCheckinOptions?, continuation: String?) async throws -> Page<Answer> {
        return try await listAnswersPage(questionId: questionId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listAnswersPage(questionId: Int, requestOptions: RequestOptions) async throws -> Page<Answer> {
        return try await listAnswersPage(questionId: questionId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listAnswersPage(questionId: Int, options: ListAnswersPageCheckinOptions?, requestOptions: RequestOptions) async throws -> Page<Answer> {
        return try await listAnswersPage(questionId: questionId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listAnswersPage(questionId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Answer> {
        return try await listAnswersPage(questionId: questionId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func answerers(questionId: Int) async throws -> ListResult<Person> {
        return try await answerers(questionId: questionId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func answerers(questionId: Int, options: AnswerersCheckinOptions?) async throws -> ListResult<Person> {
        return try await answerers(questionId: questionId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func answerers(questionId: Int, requestOptions: RequestOptions) async throws -> ListResult<Person> {
        return try await answerers(questionId: questionId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func answerersPage(questionId: Int) async throws -> Page<Person> {
        return try await answerersPage(questionId: questionId, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func answerersPage(questionId: Int, continuation: String?) async throws -> Page<Person> {
        return try await answerersPage(questionId: questionId, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func answerersPage(questionId: Int, requestOptions: RequestOptions) async throws -> Page<Person> {
        return try await answerersPage(questionId: questionId, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listQuestions(questionnaireId: Int) async throws -> ListResult<Question> {
        return try await listQuestions(questionnaireId: questionnaireId, options: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listQuestions(questionnaireId: Int, options: ListQuestionsCheckinOptions?) async throws -> ListResult<Question> {
        return try await listQuestions(questionnaireId: questionnaireId, options: options, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listQuestions(questionnaireId: Int, requestOptions: RequestOptions) async throws -> ListResult<Question> {
        return try await listQuestions(questionnaireId: questionnaireId, options: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listQuestionsPage(questionnaireId: Int) async throws -> Page<Question> {
        return try await listQuestionsPage(questionnaireId: questionnaireId, options: nil, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listQuestionsPage(questionnaireId: Int, options: ListQuestionsPageCheckinOptions?) async throws -> Page<Question> {
        return try await listQuestionsPage(questionnaireId: questionnaireId, options: options, continuation: nil, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listQuestionsPage(questionnaireId: Int, continuation: String?) async throws -> Page<Question> {
        return try await listQuestionsPage(questionnaireId: questionnaireId, options: nil, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listQuestionsPage(questionnaireId: Int, options: ListQuestionsPageCheckinOptions?, continuation: String?) async throws -> Page<Question> {
        return try await listQuestionsPage(questionnaireId: questionnaireId, options: options, continuation: continuation, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func listQuestionsPage(questionnaireId: Int, requestOptions: RequestOptions) async throws -> Page<Question> {
        return try await listQuestionsPage(questionnaireId: questionnaireId, options: nil, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listQuestionsPage(questionnaireId: Int, options: ListQuestionsPageCheckinOptions?, requestOptions: RequestOptions) async throws -> Page<Question> {
        return try await listQuestionsPage(questionnaireId: questionnaireId, options: options, continuation: nil, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func listQuestionsPage(questionnaireId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Question> {
        return try await listQuestionsPage(questionnaireId: questionnaireId, options: nil, continuation: continuation, requestOptions: requestOptions)
    }
    @_alwaysEmitIntoClient public func pause(questionId: Int) async throws -> PauseQuestionResponseContent {
        return try await pause(questionId: questionId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func resume(questionId: Int) async throws -> ResumeQuestionResponseContent {
        return try await resume(questionId: questionId, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateAnswer(answerId: Int, req: QuestionAnswerUpdatePayload) async throws {
        try await updateAnswer(answerId: answerId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateQuestion(questionId: Int, req: UpdateQuestionRequest) async throws -> Question {
        return try await updateQuestion(questionId: questionId, req: req, requestOptions: .init())
    }
    @_alwaysEmitIntoClient public func updateNotificationSettings(questionId: Int, req: UpdateQuestionNotificationSettingsRequest) async throws -> UpdateQuestionNotificationSettingsResponseContent {
        return try await updateNotificationSettings(questionId: questionId, req: req, requestOptions: .init())
    }
}

extension CheckinsServiceProtocol where Self: BasecampFake {
    @_alwaysEmitIntoClient public func createAnswer(questionId: Int, req: QuestionAnswerPayload, requestOptions: RequestOptions) async throws -> Answer {
        throw NotFakedError(service: "CheckinsService", method: "createAnswer", requirement: "createAnswer(questionId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func createQuestion(questionnaireId: Int, req: CreateQuestionRequest, requestOptions: RequestOptions) async throws -> Question {
        throw NotFakedError(service: "CheckinsService", method: "createQuestion", requirement: "createQuestion(questionnaireId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getAnswer(answerId: Int, requestOptions: RequestOptions) async throws -> Answer {
        throw NotFakedError(service: "CheckinsService", method: "getAnswer", requirement: "getAnswer(answerId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func byPerson(questionId: Int, personId: Int, options: ByPersonCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<Answer> {
        throw NotFakedError(service: "CheckinsService", method: "byPerson", requirement: "byPerson(questionId:personId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func byPersonPage(questionId: Int, personId: Int, options: ByPersonPageCheckinOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Answer> {
        throw NotFakedError(service: "CheckinsService", method: "byPersonPage", requirement: "byPersonPage(questionId:personId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getQuestion(questionId: Int, requestOptions: RequestOptions) async throws -> Question {
        throw NotFakedError(service: "CheckinsService", method: "getQuestion", requirement: "getQuestion(questionId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func reminders(options: RemindersCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<QuestionReminder> {
        throw NotFakedError(service: "CheckinsService", method: "reminders", requirement: "reminders(options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func remindersPage(options: RemindersPageCheckinOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<QuestionReminder> {
        throw NotFakedError(service: "CheckinsService", method: "remindersPage", requirement: "remindersPage(options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func getQuestionnaire(questionnaireId: Int, requestOptions: RequestOptions) async throws -> Questionnaire {
        throw NotFakedError(service: "CheckinsService", method: "getQuestionnaire", requirement: "getQuestionnaire(questionnaireId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listAnswers(questionId: Int, options: ListAnswersCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<Answer> {
        throw NotFakedError(service: "CheckinsService", method: "listAnswers", requirement: "listAnswers(questionId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listAnswersPage(questionId: Int, options: ListAnswersPageCheckinOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Answer> {
        throw NotFakedError(service: "CheckinsService", method: "listAnswersPage", requirement: "listAnswersPage(questionId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func answerers(questionId: Int, options: AnswerersCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<Person> {
        throw NotFakedError(service: "CheckinsService", method: "answerers", requirement: "answerers(questionId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func answerersPage(questionId: Int, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Person> {
        throw NotFakedError(service: "CheckinsService", method: "answerersPage", requirement: "answerersPage(questionId:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listQuestions(questionnaireId: Int, options: ListQuestionsCheckinOptions?, requestOptions: RequestOptions) async throws -> ListResult<Question> {
        throw NotFakedError(service: "CheckinsService", method: "listQuestions", requirement: "listQuestions(questionnaireId:options:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func listQuestionsPage(questionnaireId: Int, options: ListQuestionsPageCheckinOptions?, continuation: String?, requestOptions: RequestOptions) async throws -> Page<Question> {
        throw NotFakedError(service: "CheckinsService", method: "listQuestionsPage", requirement: "listQuestionsPage(questionnaireId:options:continuation:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func pause(questionId: Int, requestOptions: RequestOptions) async throws -> PauseQuestionResponseContent {
        throw NotFakedError(service: "CheckinsService", method: "pause", requirement: "pause(questionId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func resume(questionId: Int, requestOptions: RequestOptions) async throws -> ResumeQuestionResponseContent {
        throw NotFakedError(service: "CheckinsService", method: "resume", requirement: "resume(questionId:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateAnswer(answerId: Int, req: QuestionAnswerUpdatePayload, requestOptions: RequestOptions) async throws {
        throw NotFakedError(service: "CheckinsService", method: "updateAnswer", requirement: "updateAnswer(answerId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateQuestion(questionId: Int, req: UpdateQuestionRequest, requestOptions: RequestOptions) async throws -> Question {
        throw NotFakedError(service: "CheckinsService", method: "updateQuestion", requirement: "updateQuestion(questionId:req:requestOptions:)")
    }
    @_alwaysEmitIntoClient public func updateNotificationSettings(questionId: Int, req: UpdateQuestionNotificationSettingsRequest, requestOptions: RequestOptions) async throws -> UpdateQuestionNotificationSettingsResponseContent {
        throw NotFakedError(service: "CheckinsService", method: "updateNotificationSettings", requirement: "updateNotificationSettings(questionId:req:requestOptions:)")
    }
}

public final class CheckinsService: BaseService, @unchecked Sendable {
    /// Create a new answer for a question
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

    /// Create a new question in a questionnaire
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

    /// Get a single answer by id
    public func getAnswer(answerId: Int, requestOptions: RequestOptions = .init()) async throws -> Answer {
        return try await request(
            OperationInfo(service: "Checkins", operation: "GetAnswer", resourceType: "answer", isMutation: false, resourceId: answerId),
            method: "GET",
            path: "/question_answers/\(answerId).json",
            retryConfig: Metadata.retryConfig(for: "GetAnswer"),
            requestOptions: requestOptions
        )
    }

    /// Get all answers from a specific person for a question
    public func byPerson(questionId: Int, personId: Int, options: ByPersonCheckinOptions? = nil, requestOptions: RequestOptions = .init()) async throws -> ListResult<Answer> {
        var queryItems: [URLQueryItem] = []
        if let page = options?.page, page > 0 {
            queryItems.append(URLQueryItem(name: "page", value: String(page)))
        }
        return try await requestPaginated(
            OperationInfo(service: "Checkins", operation: "GetAnswersByPerson", resourceType: "answers_by_person", isMutation: false, resourceId: personId),
            path: "/questions/\(questionId)/answers/by/\(personId).json",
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
            path: "/questions/\(questionId)/answers/by/\(personId).json",
            queryItems: queryItems.isEmpty ? nil : queryItems,
            continuation: continuation,
            retryConfig: Metadata.retryConfig(for: "GetAnswersByPerson"),
            requestOptions: requestOptions
        )
    }

    /// Get a single question by id
    public func getQuestion(questionId: Int, requestOptions: RequestOptions = .init()) async throws -> Question {
        return try await request(
            OperationInfo(service: "Checkins", operation: "GetQuestion", resourceType: "question", isMutation: false, resourceId: questionId),
            method: "GET",
            path: "/questions/\(questionId).json",
            retryConfig: Metadata.retryConfig(for: "GetQuestion"),
            requestOptions: requestOptions
        )
    }

    /// Get pending check-in reminders for the current user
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

    /// Get a questionnaire (automatic check-ins container) by id
    public func getQuestionnaire(questionnaireId: Int, requestOptions: RequestOptions = .init()) async throws -> Questionnaire {
        return try await request(
            OperationInfo(service: "Checkins", operation: "GetQuestionnaire", resourceType: "questionnaire", isMutation: false, resourceId: questionnaireId),
            method: "GET",
            path: "/questionnaires/\(questionnaireId).json",
            retryConfig: Metadata.retryConfig(for: "GetQuestionnaire"),
            requestOptions: requestOptions
        )
    }

    /// List all answers for a question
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

    /// List all people who have answered a question (answerers)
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

    /// List all questions in a questionnaire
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

    /// Pause a check-in question (stops sending reminders)
    public func pause(questionId: Int, requestOptions: RequestOptions = .init()) async throws -> PauseQuestionResponseContent {
        return try await request(
            OperationInfo(service: "Checkins", operation: "PauseQuestion", resourceType: "question", isMutation: true, resourceId: questionId),
            method: "POST",
            path: "/questions/\(questionId)/pause.json",
            retryConfig: Metadata.retryConfig(for: "PauseQuestion"),
            requestOptions: requestOptions
        )
    }

    /// Resume a paused check-in question (resumes sending reminders)
    public func resume(questionId: Int, requestOptions: RequestOptions = .init()) async throws -> ResumeQuestionResponseContent {
        return try await request(
            OperationInfo(service: "Checkins", operation: "ResumeQuestion", resourceType: "question", isMutation: true, resourceId: questionId),
            method: "DELETE",
            path: "/questions/\(questionId)/pause.json",
            retryConfig: Metadata.retryConfig(for: "ResumeQuestion"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing answer
    public func updateAnswer(answerId: Int, req: QuestionAnswerUpdatePayload, requestOptions: RequestOptions = .init()) async throws {
        try await requestVoid(
            OperationInfo(service: "Checkins", operation: "UpdateAnswer", resourceType: "answer", isMutation: true, resourceId: answerId),
            method: "PUT",
            path: "/question_answers/\(answerId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateAnswer"),
            requestOptions: requestOptions
        )
    }

    /// Update an existing question's title, schedule or both. A schedule replaces the whole schedule, so send every part of it: one without frequency or time_of_day is refused, and one without start_date re-anchors the recurrence on today. Pausing and resuming are PauseQuestion and ResumeQuestion.
    public func updateQuestion(questionId: Int, req: UpdateQuestionRequest, requestOptions: RequestOptions = .init()) async throws -> Question {
        return try await request(
            OperationInfo(service: "Checkins", operation: "UpdateQuestion", resourceType: "question", isMutation: true, resourceId: questionId),
            method: "PUT",
            path: "/questions/\(questionId).json",
            body: req,
            retryConfig: Metadata.retryConfig(for: "UpdateQuestion"),
            requestOptions: requestOptions
        )
    }

    /// Update notification settings for a check-in question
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

extension CheckinsService: CheckinsServiceProtocol {}
