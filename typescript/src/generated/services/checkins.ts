/**
 * Checkins service for the Basecamp API.
 *
 * @generated from OpenAPI spec - do not edit directly
 */

import { BaseService } from "../../services/base.js";
import type { components } from "../schema.js";
import type { RequestOptions } from "../../request-options.js";
import { ListResult } from "../../pagination.js";
import type { PaginationOptions } from "../../pagination.js";
import type { Page, PageReadOptions } from "../../pagination.js";
import { Errors } from "../../errors.js";
import { isCalendarDate } from "../../calendar-date.js";

// =============================================================================
// Types
// =============================================================================

/** Answer entity from the Basecamp API. */
export type Answer = components["schemas"]["QuestionAnswer"];
/** Questionnaire entity from the Basecamp API. */
export type Questionnaire = components["schemas"]["Questionnaire"];
/** Question entity from the Basecamp API. */
export type Question = components["schemas"]["Question"];
/** Person entity from the Basecamp API. */
export type Person = components["schemas"]["Person"];

/**
 * Options for reminders.
 */
export interface RemindersCheckinOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for remindersPage: those of reminders without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface RemindersPageCheckinOptions extends Omit<RemindersCheckinOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for updateAnswer.
 */
export interface UpdateAnswerCheckinRequest {
  /** Text content */
  content: string;
  /** Group on (YYYY-MM-DD) */
  groupOn?: string;
}

/**
 * Options for listQuestions.
 */
export interface ListQuestionsCheckinOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listQuestionsPage: those of listQuestions without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListQuestionsPageCheckinOptions extends Omit<ListQuestionsCheckinOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createQuestion.
 */
export interface CreateQuestionCheckinRequest {
  /** Title */
  title: string;
  /** The schedule a question is created or updated with. BC3 reads the time of
day as a string ("5:00pm"); hour and minute appear only in responses. */
  schedule: components["schemas"]["QuestionScheduleInput"];
  /** Visible to clients */
  visibleToClients?: boolean;
}

/**
 * Request parameters for updateQuestion.
 */
export interface UpdateQuestionCheckinRequest {
  /** The question text. An update carries a title, a schedule or both. */
  title?: string;
  /** The schedule a question is created or updated with. BC3 reads the time of
day as a string ("5:00pm"); hour and minute appear only in responses. */
  schedule?: components["schemas"]["QuestionScheduleInput"];
}

/**
 * Options for listAnswers.
 */
export interface ListAnswersCheckinOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for listAnswersPage: those of listAnswers without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ListAnswersPageCheckinOptions extends Omit<ListAnswersCheckinOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for createAnswer.
 */
export interface CreateAnswerCheckinRequest {
  /** Text content */
  content: string;
  /** Group on (YYYY-MM-DD) */
  groupOn?: string;
}

/**
 * Options for answerers.
 */
export interface AnswerersCheckinOptions extends PaginationOptions {
}

/**
 * Options for answerersPage: those of answerers without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface AnswerersPageCheckinOptions extends Omit<AnswerersCheckinOptions, "maxItems">, PageReadOptions {}

/**
 * Options for byPerson.
 */
export interface ByPersonCheckinOptions extends PaginationOptions {
  /** Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8. */
  page?: number;
}

/**
 * Options for byPersonPage: those of byPerson without `maxItems`, plus
 * the continuation from an earlier page.
 */
export interface ByPersonPageCheckinOptions extends Omit<ByPersonCheckinOptions, "maxItems">, PageReadOptions {}

/**
 * Request parameters for updateNotificationSettings.
 */
export interface UpdateNotificationSettingsCheckinRequest {
  /** Whether the authenticated user is asked this question. Omit to leave it unchanged.
Turning it on also subscribes the user unless `subscribed: false` is sent with it. */
  responding?: boolean;
  /** Whether the authenticated user is notified when someone answers. Omit to leave it unchanged. */
  subscribed?: boolean;
}


// =============================================================================
// Service
// =============================================================================

/**
 * Service for Checkins operations.
 */
export class CheckinsService extends BaseService {

  /**
   * Get pending check-in reminders for the current user
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns All results across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.checkins.reminders();
   * ```
   */
  async reminders(options?: RemindersCheckinOptions, requestOptions?: RequestOptions): Promise<ListResult<components["schemas"]["QuestionReminder"]>> {
    return this.requestPaginated<components["schemas"]["QuestionReminder"]>(
      {
        service: "Checkins",
        operation: "GetQuestionReminders",
        resourceType: "question_reminder",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/question_reminders.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get pending check-in reminders for the current user — one page.
   *
   * The single-page read of {@link reminders}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.checkins.remindersPage();
   * if (first.next) {
   *   const second = await client.checkins.remindersPage({ continuation: first.next });
   * }
   * ```
   */
  async remindersPage(options?: RemindersPageCheckinOptions, requestOptions?: RequestOptions): Promise<Page<components["schemas"]["QuestionReminder"]>> {
    return this.requestPage<components["schemas"]["QuestionReminder"]>(
      {
        service: "Checkins",
        operation: "GetQuestionReminders",
        resourceType: "question_reminder",
        isMutation: false,
      },
      (init) =>
        this.client.GET("/my/question_reminders.json", {
          ...init,
          params: {
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/my/question_reminders.json", params: {} }, requestOptions
    );
  }

  /**
   * Get a single answer by id
   * @param answerId - The answer ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Answer
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.checkins.getAnswer(123);
   * ```
   */
  async getAnswer(answerId: number, requestOptions?: RequestOptions): Promise<Answer> {
    const response = await this.request<Answer>(
      {
        service: "Checkins",
        operation: "GetAnswer",
        resourceType: "answer",
        isMutation: false,
        resourceId: answerId,
      },
      (init) =>
        this.client.GET("/question_answers/{answerId}.json", {
          ...init,
          params: {
            path: { answerId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing answer
   * @param answerId - The answer ID
   * @param req - Answer update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns void
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * await client.checkins.updateAnswer(123, { content: "Hello world" });
   * ```
   */
  async updateAnswer(answerId: number, req: UpdateAnswerCheckinRequest, requestOptions?: RequestOptions): Promise<void> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    if (req.groupOn && !isCalendarDate(req.groupOn)) {
      throw Errors.validation("Group on must be in YYYY-MM-DD format");
    }
    await this.request(
      {
        service: "Checkins",
        operation: "UpdateAnswer",
        resourceType: "answer",
        isMutation: true,
        resourceId: answerId,
      },
      (init) =>
        this.client.PUT("/question_answers/{answerId}.json", {
          ...init,
          params: {
            path: { answerId },
          },
          body: {
            content: req.content,
            group_on: req.groupOn,
          },
        })
      , requestOptions
    );
  }

  /**
   * Get a questionnaire (automatic check-ins container) by id
   * @param questionnaireId - The questionnaire ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Questionnaire
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.checkins.getQuestionnaire(123);
   * ```
   */
  async getQuestionnaire(questionnaireId: number, requestOptions?: RequestOptions): Promise<Questionnaire> {
    const response = await this.request<Questionnaire>(
      {
        service: "Checkins",
        operation: "GetQuestionnaire",
        resourceType: "questionnaire",
        isMutation: false,
        resourceId: questionnaireId,
      },
      (init) =>
        this.client.GET("/questionnaires/{questionnaireId}.json", {
          ...init,
          params: {
            path: { questionnaireId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List all questions in a questionnaire
   * @param questionnaireId - The questionnaire ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Question across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.checkins.listQuestions(123);
   *
   * // With options
   * const filtered = await client.checkins.listQuestions(123, { page: 1 });
   * ```
   */
  async listQuestions(questionnaireId: number, options?: ListQuestionsCheckinOptions, requestOptions?: RequestOptions): Promise<ListResult<Question>> {
    return this.requestPaginated<Question>(
      {
        service: "Checkins",
        operation: "ListQuestions",
        resourceType: "question",
        isMutation: false,
        resourceId: questionnaireId,
      },
      (init) =>
        this.client.GET("/questionnaires/{questionnaireId}/questions.json", {
          ...init,
          params: {
            path: { questionnaireId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all questions in a questionnaire — one page.
   *
   * The single-page read of {@link listQuestions}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param questionnaireId - The questionnaire ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.checkins.listQuestionsPage(123);
   * if (first.next) {
   *   const second = await client.checkins.listQuestionsPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listQuestionsPage(questionnaireId: number, options?: ListQuestionsPageCheckinOptions, requestOptions?: RequestOptions): Promise<Page<Question>> {
    return this.requestPage<Question>(
      {
        service: "Checkins",
        operation: "ListQuestions",
        resourceType: "question",
        isMutation: false,
        resourceId: questionnaireId,
      },
      (init) =>
        this.client.GET("/questionnaires/{questionnaireId}/questions.json", {
          ...init,
          params: {
            path: { questionnaireId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/questionnaires/{questionnaireId}/questions.json", params: { questionnaireId } }, requestOptions
    );
  }

  /**
   * Create a new question in a questionnaire
   * @param questionnaireId - The questionnaire ID
   * @param req - Question creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Question
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.checkins.createQuestion(123, { title: "example", schedule: {  } });
   * ```
   */
  async createQuestion(questionnaireId: number, req: CreateQuestionCheckinRequest, requestOptions?: RequestOptions): Promise<Question> {
    if (!req.title) {
      throw Errors.validation("Title is required");
    }
    if (!req.schedule) {
      throw Errors.validation("Schedule is required");
    }
    const response = await this.request<Question>(
      {
        service: "Checkins",
        operation: "CreateQuestion",
        resourceType: "question",
        isMutation: true,
        resourceId: questionnaireId,
      },
      (init) =>
        this.client.POST("/questionnaires/{questionnaireId}/questions.json", {
          ...init,
          params: {
            path: { questionnaireId },
          },
          body: {
            title: req.title,
            schedule: req.schedule,
            visible_to_clients: req.visibleToClients,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Get a single question by id
   * @param questionId - The question ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Question
   * @throws {BasecampError} If the resource is not found
   *
   * @example
   * ```ts
   * const result = await client.checkins.getQuestion(123);
   * ```
   */
  async getQuestion(questionId: number, requestOptions?: RequestOptions): Promise<Question> {
    const response = await this.request<Question>(
      {
        service: "Checkins",
        operation: "GetQuestion",
        resourceType: "question",
        isMutation: false,
        resourceId: questionId,
      },
      (init) =>
        this.client.GET("/questions/{questionId}.json", {
          ...init,
          params: {
            path: { questionId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Update an existing question's title, schedule or both. A schedule replaces the whole schedule, so send every part of it: one without frequency or time_of_day is refused, and one without start_date re-anchors the recurrence on today. Pausing and resuming are PauseQuestion and ResumeQuestion.
   * @param questionId - The question ID
   * @param req - Question update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Question
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.checkins.updateQuestion(123, { title: "example" });
   * ```
   */
  async updateQuestion(questionId: number, req: UpdateQuestionCheckinRequest, requestOptions?: RequestOptions): Promise<Question> {
    const response = await this.request<Question>(
      {
        service: "Checkins",
        operation: "UpdateQuestion",
        resourceType: "question",
        isMutation: true,
        resourceId: questionId,
      },
      (init) =>
        this.client.PUT("/questions/{questionId}.json", {
          ...init,
          params: {
            path: { questionId },
          },
          body: {
            title: req.title,
            schedule: req.schedule,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List all answers for a question
   * @param questionId - The question ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Answer across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.checkins.listAnswers(123);
   *
   * // With options
   * const filtered = await client.checkins.listAnswers(123, { page: 1 });
   * ```
   */
  async listAnswers(questionId: number, options?: ListAnswersCheckinOptions, requestOptions?: RequestOptions): Promise<ListResult<Answer>> {
    return this.requestPaginated<Answer>(
      {
        service: "Checkins",
        operation: "ListAnswers",
        resourceType: "answer",
        isMutation: false,
        resourceId: questionId,
      },
      (init) =>
        this.client.GET("/questions/{questionId}/answers.json", {
          ...init,
          params: {
            path: { questionId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * List all answers for a question — one page.
   *
   * The single-page read of {@link listAnswers}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param questionId - The question ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.checkins.listAnswersPage(123);
   * if (first.next) {
   *   const second = await client.checkins.listAnswersPage(123, { continuation: first.next });
   * }
   * ```
   */
  async listAnswersPage(questionId: number, options?: ListAnswersPageCheckinOptions, requestOptions?: RequestOptions): Promise<Page<Answer>> {
    return this.requestPage<Answer>(
      {
        service: "Checkins",
        operation: "ListAnswers",
        resourceType: "answer",
        isMutation: false,
        resourceId: questionId,
      },
      (init) =>
        this.client.GET("/questions/{questionId}/answers.json", {
          ...init,
          params: {
            path: { questionId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/questions/{questionId}/answers.json", params: { questionId } }, requestOptions
    );
  }

  /**
   * Create a new answer for a question
   * @param questionId - The question ID
   * @param req - Answer creation parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The Answer
   * @throws {BasecampError} If required fields are missing or invalid
   *
   * @example
   * ```ts
   * const result = await client.checkins.createAnswer(123, { content: "Hello world" });
   * ```
   */
  async createAnswer(questionId: number, req: CreateAnswerCheckinRequest, requestOptions?: RequestOptions): Promise<Answer> {
    if (!req.content) {
      throw Errors.validation("Content is required");
    }
    if (req.groupOn && !isCalendarDate(req.groupOn)) {
      throw Errors.validation("Group on must be in YYYY-MM-DD format");
    }
    const response = await this.request<Answer>(
      {
        service: "Checkins",
        operation: "CreateAnswer",
        resourceType: "answer",
        isMutation: true,
        resourceId: questionId,
      },
      (init) =>
        this.client.POST("/questions/{questionId}/answers.json", {
          ...init,
          params: {
            path: { questionId },
          },
          body: {
            content: req.content,
            group_on: req.groupOn,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * List all people who have answered a question (answerers)
   * @param questionId - The question ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Person across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.checkins.answerers(123);
   * ```
   */
  async answerers(questionId: number, options?: AnswerersCheckinOptions, requestOptions?: RequestOptions): Promise<ListResult<Person>> {
    return this.requestPaginated<Person>(
      {
        service: "Checkins",
        operation: "ListQuestionAnswerers",
        resourceType: "question_answerer",
        isMutation: false,
        resourceId: questionId,
      },
      (init) =>
        this.client.GET("/questions/{questionId}/answers/by.json", {
          ...init,
          params: {
            path: { questionId },
          },
        })
      , { maxItems: options?.maxItems }, requestOptions
    );
  }

  /**
   * List all people who have answered a question (answerers) — one page.
   *
   * The single-page read of {@link answerers}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param questionId - The question ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.checkins.answerersPage(123);
   * if (first.next) {
   *   const second = await client.checkins.answerersPage(123, { continuation: first.next });
   * }
   * ```
   */
  async answerersPage(questionId: number, options?: AnswerersPageCheckinOptions, requestOptions?: RequestOptions): Promise<Page<Person>> {
    return this.requestPage<Person>(
      {
        service: "Checkins",
        operation: "ListQuestionAnswerers",
        resourceType: "question_answerer",
        isMutation: false,
        resourceId: questionId,
      },
      (init) =>
        this.client.GET("/questions/{questionId}/answers/by.json", {
          ...init,
          params: {
            path: { questionId },
          },
        })
      , options?.continuation, { path: "/questions/{questionId}/answers/by.json", params: { questionId } }, requestOptions
    );
  }

  /**
   * Get all answers from a specific person for a question
   * @param questionId - The question ID
   * @param personId - The person ID
   * @param options - Optional query parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns Every Answer across all pages, with .meta.totalCount
   *
   * @example
   * ```ts
   * const result = await client.checkins.byPerson(123, 123);
   * ```
   */
  async byPerson(questionId: number, personId: number, options?: ByPersonCheckinOptions, requestOptions?: RequestOptions): Promise<ListResult<Answer>> {
    return this.requestPaginated<Answer>(
      {
        service: "Checkins",
        operation: "GetAnswersByPerson",
        resourceType: "answers_by_person",
        isMutation: false,
        resourceId: personId,
      },
      (init) =>
        this.client.GET("/questions/{questionId}/answers/by/{personId}.json", {
          ...init,
          params: {
            path: { questionId, personId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options, requestOptions
    );
  }

  /**
   * Get all answers from a specific person for a question — one page.
   *
   * The single-page read of {@link byPerson}: exactly one request, no
   * Link following. Pass the returned `next` back as
   * `options.continuation` to read the page after it.
   *
   * A non-empty continuation wins: this call's filters and `page` are
   * ignored, and the continuation's own query is used. An absent or empty
   * continuation reads the first page.
   * @param questionId - The question ID
   * @param personId - The person ID
   * @param options - Optional query parameters, ignored when a continuation is given, and the continuation
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns One page of results, with the continuation for the next
   * @throws {BasecampError} `usage` for a continuation that is not an absolute URL on the configured origin,
   *   or whose path is not the one this call's path parameters build
   *
   * @example
   * ```ts
   * const first = await client.checkins.byPersonPage(123, 123);
   * if (first.next) {
   *   const second = await client.checkins.byPersonPage(123, 123, { continuation: first.next });
   * }
   * ```
   */
  async byPersonPage(questionId: number, personId: number, options?: ByPersonPageCheckinOptions, requestOptions?: RequestOptions): Promise<Page<Answer>> {
    return this.requestPage<Answer>(
      {
        service: "Checkins",
        operation: "GetAnswersByPerson",
        resourceType: "answers_by_person",
        isMutation: false,
        resourceId: personId,
      },
      (init) =>
        this.client.GET("/questions/{questionId}/answers/by/{personId}.json", {
          ...init,
          params: {
            path: { questionId, personId },
            query: { page: (options?.page ?? 0) > 0 ? options?.page : undefined },
          },
        })
      , options?.continuation, { path: "/questions/{questionId}/answers/by/{personId}.json", params: { questionId, personId } }, requestOptions
    );
  }

  /**
   * Update notification settings for a check-in question
   * @param questionId - The question ID
   * @param req - Question_notification_setting update parameters
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The question_notification_setting
   * @throws {BasecampError} If the resource is not found or fields are invalid
   *
   * @example
   * ```ts
   * const result = await client.checkins.updateNotificationSettings(123, { responding: true });
   * ```
   */
  async updateNotificationSettings(questionId: number, req: UpdateNotificationSettingsCheckinRequest, requestOptions?: RequestOptions): Promise<components["schemas"]["UpdateQuestionNotificationSettingsResponseContent"]> {
    const response = await this.request<components["schemas"]["UpdateQuestionNotificationSettingsResponseContent"]>(
      {
        service: "Checkins",
        operation: "UpdateQuestionNotificationSettings",
        resourceType: "question_notification_setting",
        isMutation: true,
        resourceId: questionId,
      },
      (init) =>
        this.client.PUT("/questions/{questionId}/notification_settings.json", {
          ...init,
          params: {
            path: { questionId },
          },
          body: {
            responding: req.responding,
            subscribed: req.subscribed,
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Pause a check-in question (stops sending reminders)
   * @param questionId - The question ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The question
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.checkins.pause(123);
   * ```
   */
  async pause(questionId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["PauseQuestionResponseContent"]> {
    const response = await this.request<components["schemas"]["PauseQuestionResponseContent"]>(
      {
        service: "Checkins",
        operation: "PauseQuestion",
        resourceType: "question",
        isMutation: true,
        resourceId: questionId,
      },
      (init) =>
        this.client.POST("/questions/{questionId}/pause.json", {
          ...init,
          params: {
            path: { questionId },
          },
        })
      , requestOptions
    );
    return response;
  }

  /**
   * Resume a paused check-in question (resumes sending reminders)
   * @param questionId - The question ID
   * @param requestOptions - Per-call request options carried to the transport (SPEC section 13)
   * @returns The question
   * @throws {BasecampError} If the request fails
   *
   * @example
   * ```ts
   * const result = await client.checkins.resume(123);
   * ```
   */
  async resume(questionId: number, requestOptions?: RequestOptions): Promise<components["schemas"]["ResumeQuestionResponseContent"]> {
    const response = await this.request<components["schemas"]["ResumeQuestionResponseContent"]>(
      {
        service: "Checkins",
        operation: "ResumeQuestion",
        resourceType: "question",
        isMutation: true,
        resourceId: questionId,
      },
      (init) =>
        this.client.DELETE("/questions/{questionId}/pause.json", {
          ...init,
          params: {
            path: { questionId },
          },
        })
      , requestOptions
    );
    return response;
  }
}