package com.basecamp.sdk.generated.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.*
import com.basecamp.sdk.services.BaseService
import kotlinx.serialization.json.JsonElement

/**
 * The Checkins surface as an interface, for injecting a test double.
 *
 * Depend on [CheckinsApi] where code should be testable without HTTP; the
 * service on [AccountClient] implements it. Every member throws
 * [NotImplementedError] until a fake overrides it, so a fake overrides only
 * what its test calls. Hand-written composites on a service subclass
 * (SPEC.md section 18) are not members.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
interface CheckinsApi {
    /**
     * Get pending check-in reminders for the current user
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun reminders(options: GetQuestionRemindersOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<JsonElement> =
        throw NotImplementedError("CheckinsApi.reminders is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetQuestionRemindersOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [reminders] needs an expected type to disambiguate.
     */
    suspend fun reminders(options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<JsonElement> =
        reminders(GetQuestionRemindersOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * Get pending check-in reminders for the current user — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [reminders] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun remindersPage(options: GetQuestionRemindersPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<JsonElement> =
        throw NotImplementedError("CheckinsApi.remindersPage is not faked: override it in your fake")

    /**
     * Get a single answer by id
     * @param answerId The answer ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getAnswer(answerId: Long, requestOptions: RequestOptions = RequestOptions.Default): Answer =
        throw NotImplementedError("CheckinsApi.getAnswer is not faked: override it in your fake")

    /**
     * Update an existing answer
     * @param answerId The answer ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateAnswer(answerId: Long, body: UpdateAnswerBody, requestOptions: RequestOptions = RequestOptions.Default): Unit =
        throw NotImplementedError("CheckinsApi.updateAnswer is not faked: override it in your fake")

    /**
     * Get a questionnaire (automatic check-ins container) by id
     * @param questionnaireId The questionnaire ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getQuestionnaire(questionnaireId: Long, requestOptions: RequestOptions = RequestOptions.Default): Questionnaire =
        throw NotImplementedError("CheckinsApi.getQuestionnaire is not faked: override it in your fake")

    /**
     * List all questions in a questionnaire
     * @param questionnaireId The questionnaire ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listQuestions(questionnaireId: Long, options: ListQuestionsOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Question> =
        throw NotImplementedError("CheckinsApi.listQuestions is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListQuestionsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listQuestions] needs an expected type to disambiguate.
     */
    suspend fun listQuestions(questionnaireId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Question> =
        listQuestions(questionnaireId, ListQuestionsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List all questions in a questionnaire — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listQuestions] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param questionnaireId The questionnaire ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listQuestionsPage(questionnaireId: Long, options: ListQuestionsPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Question> =
        throw NotImplementedError("CheckinsApi.listQuestionsPage is not faked: override it in your fake")

    /**
     * Create a new question in a questionnaire
     * @param questionnaireId The questionnaire ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createQuestion(questionnaireId: Long, body: CreateQuestionBody, requestOptions: RequestOptions = RequestOptions.Default): Question =
        throw NotImplementedError("CheckinsApi.createQuestion is not faked: override it in your fake")

    /**
     * Get a single question by id
     * @param questionId The question ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun getQuestion(questionId: Long, requestOptions: RequestOptions = RequestOptions.Default): Question =
        throw NotImplementedError("CheckinsApi.getQuestion is not faked: override it in your fake")

    /**
     * Update an existing question's title, schedule or both. A schedule replaces the whole schedule, so send every part of it: one without frequency or time_of_day is refused, and one without start_date re-anchors the recurrence on today. Pausing and resuming are PauseQuestion and ResumeQuestion.
     * @param questionId The question ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateQuestion(questionId: Long, body: UpdateQuestionBody, requestOptions: RequestOptions = RequestOptions.Default): Question =
        throw NotImplementedError("CheckinsApi.updateQuestion is not faked: override it in your fake")

    /**
     * List all answers for a question
     * @param questionId The question ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun listAnswers(questionId: Long, options: ListAnswersOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Answer> =
        throw NotImplementedError("CheckinsApi.listAnswers is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListAnswersOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listAnswers] needs an expected type to disambiguate.
     */
    suspend fun listAnswers(questionId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Answer> =
        listAnswers(questionId, ListAnswersOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List all answers for a question — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listAnswers] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param questionId The question ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun listAnswersPage(questionId: Long, options: ListAnswersPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Answer> =
        throw NotImplementedError("CheckinsApi.listAnswersPage is not faked: override it in your fake")

    /**
     * Create a new answer for a question
     * @param questionId The question ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun createAnswer(questionId: Long, body: CreateAnswerBody, requestOptions: RequestOptions = RequestOptions.Default): Answer =
        throw NotImplementedError("CheckinsApi.createAnswer is not faked: override it in your fake")

    /**
     * List all people who have answered a question (answerers)
     * @param questionId The question ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun answerers(questionId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Person> =
        throw NotImplementedError("CheckinsApi.answerers is not faked: override it in your fake")

    /**
     * List all people who have answered a question (answerers) — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [answerers] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param questionId The question ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun answerersPage(questionId: Long, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Person> =
        throw NotImplementedError("CheckinsApi.answerersPage is not faked: override it in your fake")

    /**
     * Get all answers from a specific person for a question
     * @param questionId The question ID
     * @param personId The person ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun byPerson(questionId: Long, personId: Long, options: GetAnswersByPersonOptions, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Answer> =
        throw NotImplementedError("CheckinsApi.byPerson is not faked: override it in your fake")

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetAnswersByPersonOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [byPerson] needs an expected type to disambiguate.
     */
    suspend fun byPerson(questionId: Long, personId: Long, options: PaginationOptions? = null, requestOptions: RequestOptions = RequestOptions.Default): ListResult<Answer> =
        byPerson(questionId, personId, GetAnswersByPersonOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * Get all answers from a specific person for a question — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [byPerson] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param questionId The question ID
     * @param personId The person ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    suspend fun byPersonPage(questionId: Long, personId: Long, options: GetAnswersByPersonPageOptions? = null, continuation: String? = null, requestOptions: RequestOptions = RequestOptions.Default): Page<Answer> =
        throw NotImplementedError("CheckinsApi.byPersonPage is not faked: override it in your fake")

    /**
     * Update notification settings for a check-in question
     * @param questionId The question ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun updateNotificationSettings(questionId: Long, body: UpdateQuestionNotificationSettingsBody, requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("CheckinsApi.updateNotificationSettings is not faked: override it in your fake")

    /**
     * Pause a check-in question (stops sending reminders)
     * @param questionId The question ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun pause(questionId: Long, requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("CheckinsApi.pause is not faked: override it in your fake")

    /**
     * Resume a paused check-in question (resumes sending reminders)
     * @param questionId The question ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    suspend fun resume(questionId: Long, requestOptions: RequestOptions = RequestOptions.Default): JsonElement =
        throw NotImplementedError("CheckinsApi.resume is not faked: override it in your fake")
}

/**
 * Service for Checkins operations.
 *
 * @generated from OpenAPI spec — do not edit directly
 */
class CheckinsService(client: AccountClient) : BaseService(client), CheckinsApi {

    /**
     * Get pending check-in reminders for the current user
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun reminders(options: GetQuestionRemindersOptions, requestOptions: RequestOptions): ListResult<JsonElement> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "GetQuestionReminders",
            resourceType = "question_reminder",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/my/question_reminders.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromJsonElement(kotlinx.serialization.builtins.ListSerializer(JsonElement.serializer()), com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body)))
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetQuestionRemindersOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [reminders] needs an expected type to disambiguate.
     */
    override suspend fun reminders(options: PaginationOptions?, requestOptions: RequestOptions): ListResult<JsonElement> =
        reminders(GetQuestionRemindersOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * Get pending check-in reminders for the current user — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [reminders] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun remindersPage(options: GetQuestionRemindersPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<JsonElement> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "GetQuestionReminders",
            resourceType = "question_reminder",
            isMutation = false,
            projectId = null,
            resourceId = null,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/my/question_reminders.json", requestOptions, {
            httpGet("/my/question_reminders.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromJsonElement(kotlinx.serialization.builtins.ListSerializer(JsonElement.serializer()), com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body)))
        }
    }

    /**
     * Get a single answer by id
     * @param answerId The answer ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getAnswer(answerId: Long, requestOptions: RequestOptions): Answer {
        val info = OperationInfo(
            service = "Checkins",
            operation = "GetAnswer",
            resourceType = "answer",
            isMutation = false,
            projectId = null,
            resourceId = answerId,
        )
        return request(info, requestOptions, {
            httpGet("/question_answers/${answerId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Answer>(body)
        }
    }

    /**
     * Update an existing answer
     * @param answerId The answer ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateAnswer(answerId: Long, body: UpdateAnswerBody, requestOptions: RequestOptions): Unit {
        val info = OperationInfo(
            service = "Checkins",
            operation = "UpdateAnswer",
            resourceType = "answer",
            isMutation = true,
            projectId = null,
            resourceId = answerId,
        )
        request(info, requestOptions, {
            httpPut("/question_answers/${answerId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                body.groupOn?.let { put("group_on", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { Unit }
    }

    /**
     * Get a questionnaire (automatic check-ins container) by id
     * @param questionnaireId The questionnaire ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getQuestionnaire(questionnaireId: Long, requestOptions: RequestOptions): Questionnaire {
        val info = OperationInfo(
            service = "Checkins",
            operation = "GetQuestionnaire",
            resourceType = "questionnaire",
            isMutation = false,
            projectId = null,
            resourceId = questionnaireId,
        )
        return request(info, requestOptions, {
            httpGet("/questionnaires/${questionnaireId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Questionnaire>(body)
        }
    }

    /**
     * List all questions in a questionnaire
     * @param questionnaireId The questionnaire ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listQuestions(questionnaireId: Long, options: ListQuestionsOptions, requestOptions: RequestOptions): ListResult<Question> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "ListQuestions",
            resourceType = "question",
            isMutation = false,
            projectId = null,
            resourceId = questionnaireId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/questionnaires/${questionnaireId}/questions.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Question>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListQuestionsOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listQuestions] needs an expected type to disambiguate.
     */
    override suspend fun listQuestions(questionnaireId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Question> =
        listQuestions(questionnaireId, ListQuestionsOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List all questions in a questionnaire — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listQuestions] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param questionnaireId The questionnaire ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listQuestionsPage(questionnaireId: Long, options: ListQuestionsPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Question> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "ListQuestions",
            resourceType = "question",
            isMutation = false,
            projectId = null,
            resourceId = questionnaireId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/questionnaires/${questionnaireId}/questions.json", requestOptions, {
            httpGet("/questionnaires/${questionnaireId}/questions.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Question>>(body)
        }
    }

    /**
     * Create a new question in a questionnaire
     * @param questionnaireId The questionnaire ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createQuestion(questionnaireId: Long, body: CreateQuestionBody, requestOptions: RequestOptions): Question {
        val info = OperationInfo(
            service = "Checkins",
            operation = "CreateQuestion",
            resourceType = "question",
            isMutation = true,
            projectId = null,
            resourceId = questionnaireId,
        )
        return request(info, requestOptions, {
            httpPost("/questionnaires/${questionnaireId}/questions.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("title", kotlinx.serialization.json.JsonPrimitive(body.title))
                put("schedule", body.schedule)
                body.visibleToClients?.let { put("visible_to_clients", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Question>(body)
        }
    }

    /**
     * Get a single question by id
     * @param questionId The question ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun getQuestion(questionId: Long, requestOptions: RequestOptions): Question {
        val info = OperationInfo(
            service = "Checkins",
            operation = "GetQuestion",
            resourceType = "question",
            isMutation = false,
            projectId = null,
            resourceId = questionId,
        )
        return request(info, requestOptions, {
            httpGet("/questions/${questionId}.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<Question>(body)
        }
    }

    /**
     * Update an existing question's title, schedule or both. A schedule replaces the whole schedule, so send every part of it: one without frequency or time_of_day is refused, and one without start_date re-anchors the recurrence on today. Pausing and resuming are PauseQuestion and ResumeQuestion.
     * @param questionId The question ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateQuestion(questionId: Long, body: UpdateQuestionBody, requestOptions: RequestOptions): Question {
        val info = OperationInfo(
            service = "Checkins",
            operation = "UpdateQuestion",
            resourceType = "question",
            isMutation = true,
            projectId = null,
            resourceId = questionId,
        )
        return request(info, requestOptions, {
            httpPut("/questions/${questionId}.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.title?.let { put("title", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.schedule?.let { put("schedule", it) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Question>(body)
        }
    }

    /**
     * List all answers for a question
     * @param questionId The question ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun listAnswers(questionId: Long, options: ListAnswersOptions, requestOptions: RequestOptions): ListResult<Answer> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "ListAnswers",
            resourceType = "answer",
            isMutation = false,
            projectId = null,
            resourceId = questionId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/questions/${questionId}/answers.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Answer>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [ListAnswersOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [listAnswers] needs an expected type to disambiguate.
     */
    override suspend fun listAnswers(questionId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Answer> =
        listAnswers(questionId, ListAnswersOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * List all answers for a question — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [listAnswers] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param questionId The question ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun listAnswersPage(questionId: Long, options: ListAnswersPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Answer> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "ListAnswers",
            resourceType = "answer",
            isMutation = false,
            projectId = null,
            resourceId = questionId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/questions/${questionId}/answers.json", requestOptions, {
            httpGet("/questions/${questionId}/answers.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Answer>>(body)
        }
    }

    /**
     * Create a new answer for a question
     * @param questionId The question ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun createAnswer(questionId: Long, body: CreateAnswerBody, requestOptions: RequestOptions): Answer {
        val info = OperationInfo(
            service = "Checkins",
            operation = "CreateAnswer",
            resourceType = "answer",
            isMutation = true,
            projectId = null,
            resourceId = questionId,
        )
        return request(info, requestOptions, {
            httpPost("/questions/${questionId}/answers.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                put("content", kotlinx.serialization.json.JsonPrimitive(body.content))
                body.groupOn?.let { put("group_on", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            json.decodeFromString<Answer>(body)
        }
    }

    /**
     * List all people who have answered a question (answerers)
     * @param questionId The question ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun answerers(questionId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Person> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "ListQuestionAnswerers",
            resourceType = "question_answerer",
            isMutation = false,
            projectId = null,
            resourceId = questionId,
        )
        return requestPaginated(info, options, requestOptions, {
            httpGet("/questions/${questionId}/answers/by.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * List all people who have answered a question (answerers) — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [answerers] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param questionId The question ID
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun answerersPage(questionId: Long, continuation: String?, requestOptions: RequestOptions): Page<Person> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "ListQuestionAnswerers",
            resourceType = "question_answerer",
            isMutation = false,
            projectId = null,
            resourceId = questionId,
        )
        return requestPage(info, continuation, "/questions/${questionId}/answers/by.json", requestOptions, {
            httpGet("/questions/${questionId}/answers/by.json", operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Person>>(body)
        }
    }

    /**
     * Get all answers from a specific person for a question
     * @param questionId The question ID
     * @param personId The person ID
     * @param options Optional query parameters and pagination control
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun byPerson(questionId: Long, personId: Long, options: GetAnswersByPersonOptions, requestOptions: RequestOptions): ListResult<Answer> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "GetAnswersByPerson",
            resourceType = "answers_by_person",
            isMutation = false,
            projectId = null,
            resourceId = personId,
        )
        val qs = buildQueryString(
            "page" to options.page?.takeIf { it > 0 },
        )
        return requestPaginated(info, options.toPaginationOptions(), requestOptions, {
            httpGet("/questions/${questionId}/answers/by/${personId}.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Answer>>(body)
        }
    }

    /**
     * Source-compatibility overload: the signature this operation had before
     * it gained query parameters of its own.
     *
     * Prefer [GetAnswersByPersonOptions], which also carries this operation's query
     * parameters. This overload forwards maxItems and leaves them unset.
     *
     * Because two candidates now apply, an *untyped* callable reference to
     * [byPerson] needs an expected type to disambiguate.
     */
    override suspend fun byPerson(questionId: Long, personId: Long, options: PaginationOptions?, requestOptions: RequestOptions): ListResult<Answer> =
        byPerson(questionId, personId, GetAnswersByPersonOptions(maxItems = options?.maxItems, page = options?.page), requestOptions)

    /**
     * Get all answers from a specific person for a question — one page.
     *
     * Sends exactly one request and returns that page's items with the
     * continuation for the next page; [byPerson] walks every page instead.
     *
     * A non-empty [continuation] wins: this call's filters and `page` are ignored
     * and the request is the continuation as given, carrying its own query. An
     * empty or null continuation reads the first page from this call's arguments.
     * @param questionId The question ID
     * @param personId The person ID
     * @param options Optional query parameters for the first page; ignored when [continuation] is non-empty.
     *   A positive `page` starts the page reads at that page; zero or negative pins none.
     * @param continuation The [Page.next] of a previous page of this operation, or null
     *   (or empty) for the first page. Refused with [BasecampException.Usage] before any
     *   request unless it is an absolute URL on the configured base URL's origin whose
     *   path is the one this call's path parameters build.
     * @param requestOptions Per-call options carried to the transport on the request this call makes
     */
    override suspend fun byPersonPage(questionId: Long, personId: Long, options: GetAnswersByPersonPageOptions?, continuation: String?, requestOptions: RequestOptions): Page<Answer> {
        val info = OperationInfo(
            service = "Checkins",
            operation = "GetAnswersByPerson",
            resourceType = "answers_by_person",
            isMutation = false,
            projectId = null,
            resourceId = personId,
        )
        val qs = buildQueryString(
            "page" to options?.page?.takeIf { it > 0 },
        )
        return requestPage(info, continuation, "/questions/${questionId}/answers/by/${personId}.json", requestOptions, {
            httpGet("/questions/${questionId}/answers/by/${personId}.json" + qs, operationName = info.operation)
        }) { body ->
            json.decodeFromString<List<Answer>>(body)
        }
    }

    /**
     * Update notification settings for a check-in question
     * @param questionId The question ID
     * @param body Request body
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun updateNotificationSettings(questionId: Long, body: UpdateQuestionNotificationSettingsBody, requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "Checkins",
            operation = "UpdateQuestionNotificationSettings",
            resourceType = "question_notification_setting",
            isMutation = true,
            projectId = null,
            resourceId = questionId,
        )
        return request(info, requestOptions, {
            httpPut("/questions/${questionId}/notification_settings.json", json.encodeToString(kotlinx.serialization.json.buildJsonObject {
                body.responding?.let { put("responding", kotlinx.serialization.json.JsonPrimitive(it)) }
                body.subscribed?.let { put("subscribed", kotlinx.serialization.json.JsonPrimitive(it)) }
            }), operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }

    /**
     * Pause a check-in question (stops sending reminders)
     * @param questionId The question ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun pause(questionId: Long, requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "Checkins",
            operation = "PauseQuestion",
            resourceType = "question",
            isMutation = true,
            projectId = null,
            resourceId = questionId,
        )
        return request(info, requestOptions, {
            httpPost("/questions/${questionId}/pause.json", operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }

    /**
     * Resume a paused check-in question (resumes sending reminders)
     * @param questionId The question ID
     * @param requestOptions Per-call options carried to the transport on every request this call makes
     */
    override suspend fun resume(questionId: Long, requestOptions: RequestOptions): JsonElement {
        val info = OperationInfo(
            service = "Checkins",
            operation = "ResumeQuestion",
            resourceType = "question",
            isMutation = true,
            projectId = null,
            resourceId = questionId,
        )
        return request(info, requestOptions, {
            httpDelete("/questions/${questionId}/pause.json", operationName = info.operation)
        }) { body ->
            com.basecamp.sdk.serialization.normalizePersonIds(json.decodeFromString<JsonElement>(body))
        }
    }
}
