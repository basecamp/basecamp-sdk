# frozen_string_literal: true

module Basecamp
  module Services
    # Service for Checkins operations
    #
    # @generated from OpenAPI spec
    class CheckinsService < BaseService

      # Get pending check-in reminders for the current user
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def reminders(page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "checkins", operation: "reminders", is_mutation: false) do
          params = compact_query_params(page: page)
          paginate("/my/question_reminders.json", params: params, operation: "GetQuestionReminders", max_items: max_items, request_options: request_options)
        end
      end

      # Get pending check-in reminders for the current user
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def reminders_page(page: nil, continuation: nil, request_options: nil)
        with_operation(service: "checkins", operation: "reminders", is_mutation: false) do
          params = compact_query_params(page: page)
          read_page("/my/question_reminders.json", params: params, operation: "GetQuestionReminders", continuation: continuation, request_options: request_options)
        end
      end

      # Get a single answer by id
      # @param answer_id [Integer] answer id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_answer(answer_id:, request_options: nil)
        with_operation(service: "checkins", operation: "get_answer", is_mutation: false, resource_id: answer_id) do
          http_get("/question_answers/#{answer_id}.json", operation: "GetAnswer", request_options: request_options).json(operation: "GetAnswer")
        end
      end

      # Update an existing answer
      # @param answer_id [Integer] answer id ID
      # @param content [String] content
      # @param group_on [String, nil] group on (YYYY-MM-DD)
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [void]
      def update_answer(answer_id:, content:, group_on: nil, request_options: nil)
        with_operation(service: "checkins", operation: "update_answer", is_mutation: true, resource_id: answer_id) do
          http_put("/question_answers/#{answer_id}.json", body: compact_params(content: content, group_on: group_on), request_options: request_options, operation: "UpdateAnswer")
          nil
        end
      end

      # Get a questionnaire (automatic check-ins container) by id
      # @param questionnaire_id [Integer] questionnaire id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_questionnaire(questionnaire_id:, request_options: nil)
        with_operation(service: "checkins", operation: "get_questionnaire", is_mutation: false, resource_id: questionnaire_id) do
          http_get("/questionnaires/#{questionnaire_id}.json", operation: "GetQuestionnaire", request_options: request_options).json(operation: "GetQuestionnaire")
        end
      end

      # List all questions in a questionnaire
      # @param questionnaire_id [Integer] questionnaire id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_questions(questionnaire_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "checkins", operation: "list_questions", is_mutation: false, resource_id: questionnaire_id) do
          params = compact_query_params(page: page)
          paginate("/questionnaires/#{questionnaire_id}/questions.json", params: params, operation: "ListQuestions", max_items: max_items, request_options: request_options)
        end
      end

      # List all questions in a questionnaire
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param questionnaire_id [Integer] questionnaire id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_questions_page(questionnaire_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "checkins", operation: "list_questions", is_mutation: false, resource_id: questionnaire_id) do
          params = compact_query_params(page: page)
          read_page("/questionnaires/#{questionnaire_id}/questions.json", params: params, operation: "ListQuestions", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new question in a questionnaire
      # @param questionnaire_id [Integer] questionnaire id ID
      # @param title [String] title
      # @param schedule [Hash] The schedule a question is created or updated with. BC3 reads the time of
      #   day as a string ("5:00pm"); hour and minute appear only in responses.
      # @param visible_to_clients [Boolean, nil] visible to clients
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_question(questionnaire_id:, title:, schedule:, visible_to_clients: nil, request_options: nil)
        with_operation(service: "checkins", operation: "create_question", is_mutation: true, resource_id: questionnaire_id) do
          http_post("/questionnaires/#{questionnaire_id}/questions.json", body: compact_params(title: title, schedule: schedule, visible_to_clients: visible_to_clients), operation: "CreateQuestion", request_options: request_options).json(operation: "CreateQuestion")
        end
      end

      # Get a single question by id
      # @param question_id [Integer] question id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def get_question(question_id:, request_options: nil)
        with_operation(service: "checkins", operation: "get_question", is_mutation: false, resource_id: question_id) do
          http_get("/questions/#{question_id}.json", operation: "GetQuestion", request_options: request_options).json(operation: "GetQuestion")
        end
      end

      # Update an existing question's title, schedule or both. A schedule replaces the whole schedule, so send every part of it: one without frequency or time_of_day is refused, and one without start_date re-anchors the recurrence on today. Pausing and resuming are PauseQuestion and ResumeQuestion.
      # @param question_id [Integer] question id ID
      # @param title [String, nil] The question text. An update carries a title, a schedule or both.
      # @param schedule [Hash, nil] The schedule a question is created or updated with. BC3 reads the time of
      #   day as a string ("5:00pm"); hour and minute appear only in responses.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_question(question_id:, title: nil, schedule: nil, request_options: nil)
        with_operation(service: "checkins", operation: "update_question", is_mutation: true, resource_id: question_id) do
          http_put("/questions/#{question_id}.json", body: compact_params(title: title, schedule: schedule), operation: "UpdateQuestion", request_options: request_options).json(operation: "UpdateQuestion")
        end
      end

      # List all answers for a question
      # @param question_id [Integer] question id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def list_answers(question_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "checkins", operation: "list_answers", is_mutation: false, resource_id: question_id) do
          params = compact_query_params(page: page)
          paginate("/questions/#{question_id}/answers.json", params: params, operation: "ListAnswers", max_items: max_items, request_options: request_options)
        end
      end

      # List all answers for a question
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param question_id [Integer] question id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def list_answers_page(question_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "checkins", operation: "list_answers", is_mutation: false, resource_id: question_id) do
          params = compact_query_params(page: page)
          read_page("/questions/#{question_id}/answers.json", params: params, operation: "ListAnswers", continuation: continuation, request_options: request_options)
        end
      end

      # Create a new answer for a question
      # @param question_id [Integer] question id ID
      # @param content [String] content
      # @param group_on [String, nil] group on (YYYY-MM-DD)
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def create_answer(question_id:, content:, group_on: nil, request_options: nil)
        with_operation(service: "checkins", operation: "create_answer", is_mutation: true, resource_id: question_id) do
          http_post("/questions/#{question_id}/answers.json", body: compact_params(content: content, group_on: group_on), operation: "CreateAnswer", request_options: request_options).json(operation: "CreateAnswer")
        end
      end

      # List all people who have answered a question (answerers)
      # @param question_id [Integer] question id ID
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def answerers(question_id:, max_items: nil, request_options: nil)
        wrap_paginated(service: "checkins", operation: "answerers", is_mutation: false, resource_id: question_id) do
          paginate("/questions/#{question_id}/answers/by.json", operation: "ListQuestionAnswerers", max_items: max_items, request_options: request_options)
        end
      end

      # List all people who have answered a question (answerers)
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param question_id [Integer] question id ID
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def answerers_page(question_id:, continuation: nil, request_options: nil)
        with_operation(service: "checkins", operation: "answerers", is_mutation: false, resource_id: question_id) do
          read_page("/questions/#{question_id}/answers/by.json", operation: "ListQuestionAnswerers", continuation: continuation, request_options: request_options)
        end
      end

      # Get all answers from a specific person for a question
      # @param question_id [Integer] question id ID
      # @param person_id [Integer] person id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param max_items [Integer, nil] cap on items yielded across pages; nil or non-positive means no cap
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [ListEnumerator<Hash>] lazily paginated results (#meta carries pagination metadata)
      def by_person(question_id:, person_id:, page: nil, max_items: nil, request_options: nil)
        wrap_paginated(service: "checkins", operation: "by_person", is_mutation: false, resource_id: person_id) do
          params = compact_query_params(page: page)
          paginate("/questions/#{question_id}/answers/by/#{person_id}.json", params: params, operation: "GetAnswersByPerson", max_items: max_items, request_options: request_options)
        end
      end

      # Get all answers from a specific person for a question
      #
      # Reads ONE page with one request. Pass the returned page's #next back as
      # continuation: to read the page after it (SPEC section 8, "Single-Page Reads").
      # A non-empty continuation wins: this call's filters and page are ignored and
      # the continuation's own query is used. A nil or empty one reads the first page.
      # One not on the configured base URL's origin, or whose path is not the one
      # this call's path parameters build, raises UsageError before any request.
      # @param question_id [Integer] question id ID
      # @param person_id [Integer] person id ID
      # @param page [Integer, nil] Page number for paginating through results. Defaults to 1. A positive value selects exactly that page, not a starting offset; see SPEC section 8.
      # @param continuation [String, nil] a previous page's #next from this method; when non-empty it wins over the filters and page; nil or empty reads the first page
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Basecamp::Page<Hash>] this page's items and the continuation for the next one
      def by_person_page(question_id:, person_id:, page: nil, continuation: nil, request_options: nil)
        with_operation(service: "checkins", operation: "by_person", is_mutation: false, resource_id: person_id) do
          params = compact_query_params(page: page)
          read_page("/questions/#{question_id}/answers/by/#{person_id}.json", params: params, operation: "GetAnswersByPerson", continuation: continuation, request_options: request_options)
        end
      end

      # Update notification settings for a check-in question
      # @param question_id [Integer] question id ID
      # @param responding [Boolean, nil] Whether the authenticated user is asked this question. Omit to leave it unchanged.
      #   Turning it on also subscribes the user unless `subscribed: false` is sent with it.
      # @param subscribed [Boolean, nil] Whether the authenticated user is notified when someone answers. Omit to leave it unchanged.
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def update_notification_settings(question_id:, responding: nil, subscribed: nil, request_options: nil)
        with_operation(service: "checkins", operation: "update_notification_settings", is_mutation: true, resource_id: question_id) do
          http_put("/questions/#{question_id}/notification_settings.json", body: compact_params(responding: responding, subscribed: subscribed), operation: "UpdateQuestionNotificationSettings", request_options: request_options).json(operation: "UpdateQuestionNotificationSettings")
        end
      end

      # Pause a check-in question (stops sending reminders)
      # @param question_id [Integer] question id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def pause(question_id:, request_options: nil)
        with_operation(service: "checkins", operation: "pause", is_mutation: true, resource_id: question_id) do
          http_post("/questions/#{question_id}/pause.json", operation: "PauseQuestion", request_options: request_options).json(operation: "PauseQuestion")
        end
      end

      # Resume a paused check-in question (resumes sending reminders)
      # @param question_id [Integer] question id ID
      # @param request_options [Basecamp::RequestOptions, nil] per-call options carried to the transport
      # @return [Hash] response data
      def resume(question_id:, request_options: nil)
        with_operation(service: "checkins", operation: "resume", is_mutation: true, resource_id: question_id) do
          http_delete("/questions/#{question_id}/pause.json", operation: "ResumeQuestion", request_options: request_options).json(operation: "ResumeQuestion")
        end
      end
    end
  end
end
