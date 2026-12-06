# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class CheckinsService(BaseService):
    def reminders(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get pending check-in reminders for the current user.

        Returns questions that are pending a response from the authenticated user.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="checkins", operation="reminders", is_mutation=False),
            "/my/question_reminders.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetQuestionReminders",
            request_options=request_options,
        )

    def reminders_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get pending check-in reminders for the current user.

        Single-page read of ``reminders``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Returns questions that are pending a response from the authenticated user.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="checkins", operation="reminders", is_mutation=False),
            "/my/question_reminders.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetQuestionReminders",
            request_options=request_options,
        )

    def get_answer(self, *, answer_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single answer by id.

        Args:
            answer_id: The answer id.
        """
        return self._request(
            OperationInfo(service="checkins", operation="get_answer", is_mutation=False, resource_id=answer_id),
            "GET",
            f"/question_answers/{answer_id}.json",
            operation="GetAnswer",
            request_options=request_options,
        )

    def update_answer(
        self,
        *,
        answer_id: int,
        content: str,
        group_on: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Update an existing answer.

        Args:
            answer_id: The answer id.
            content: The content.
            group_on: The group on.
        """
        self._request_void(
            OperationInfo(service="checkins", operation="update_answer", is_mutation=True, resource_id=answer_id),
            "PUT",
            f"/question_answers/{answer_id}.json",
            json_body=self._compact(content=content, group_on=group_on),
            operation="UpdateAnswer",
            request_options=request_options,
        )

    def get_questionnaire(
        self, *, questionnaire_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a questionnaire (automatic check-ins container) by id.

        Args:
            questionnaire_id: The questionnaire id.
        """
        return self._request(
            OperationInfo(
                service="checkins", operation="get_questionnaire", is_mutation=False, resource_id=questionnaire_id
            ),
            "GET",
            f"/questionnaires/{questionnaire_id}.json",
            operation="GetQuestionnaire",
            request_options=request_options,
        )

    def list_questions(
        self,
        *,
        questionnaire_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all questions in a questionnaire.

        Args:
            questionnaire_id: The questionnaire id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(
                service="checkins", operation="list_questions", is_mutation=False, resource_id=questionnaire_id
            ),
            f"/questionnaires/{questionnaire_id}/questions.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListQuestions",
            request_options=request_options,
        )

    def list_questions_page(
        self,
        *,
        questionnaire_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all questions in a questionnaire.

        Single-page read of ``list_questions``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            questionnaire_id: The questionnaire id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return self._request_page(
            OperationInfo(
                service="checkins", operation="list_questions", is_mutation=False, resource_id=questionnaire_id
            ),
            f"/questionnaires/{questionnaire_id}/questions.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListQuestions",
            request_options=request_options,
        )

    def create_question(
        self,
        *,
        questionnaire_id: int,
        title: str,
        schedule: dict,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new question in a questionnaire.

        Args:
            questionnaire_id: The questionnaire id.
            title: The title.
            schedule: The schedule a question is created or updated with. BC3 reads the time of day
                as a string ("5:00pm"); hour and minute appear only in responses.
            visible_to_clients: The visible to clients.
        """
        return self._request(
            OperationInfo(
                service="checkins", operation="create_question", is_mutation=True, resource_id=questionnaire_id
            ),
            "POST",
            f"/questionnaires/{questionnaire_id}/questions.json",
            json_body=self._compact(title=title, schedule=schedule, visible_to_clients=visible_to_clients),
            operation="CreateQuestion",
            request_options=request_options,
        )

    def get_question(self, *, question_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single question by id.

        Args:
            question_id: The question id.
        """
        return self._request(
            OperationInfo(service="checkins", operation="get_question", is_mutation=False, resource_id=question_id),
            "GET",
            f"/questions/{question_id}.json",
            operation="GetQuestion",
            request_options=request_options,
        )

    def update_question(
        self,
        *,
        question_id: int,
        title: str | None = None,
        schedule: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing question's title, schedule or both. A schedule replaces the whole schedule, so send every part of it: one without frequency or time_of_day is refused, and one without start_date re-anchors the recurrence on today. Pausing and resuming are PauseQuestion and ResumeQuestion.

        Args:
            question_id: The question id.
            title: The question text. An update carries a title, a schedule or both.
            schedule: The schedule a question is created or updated with. BC3 reads the time of day
                as a string ("5:00pm"); hour and minute appear only in responses.
        """
        return self._request(
            OperationInfo(service="checkins", operation="update_question", is_mutation=True, resource_id=question_id),
            "PUT",
            f"/questions/{question_id}.json",
            json_body=self._compact(title=title, schedule=schedule),
            operation="UpdateQuestion",
            request_options=request_options,
        )

    def list_answers(
        self,
        *,
        question_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all answers for a question.

        Args:
            question_id: The question id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="checkins", operation="list_answers", is_mutation=False, resource_id=question_id),
            f"/questions/{question_id}/answers.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListAnswers",
            request_options=request_options,
        )

    def list_answers_page(
        self,
        *,
        question_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all answers for a question.

        Single-page read of ``list_answers``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            question_id: The question id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="checkins", operation="list_answers", is_mutation=False, resource_id=question_id),
            f"/questions/{question_id}/answers.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListAnswers",
            request_options=request_options,
        )

    def create_answer(
        self,
        *,
        question_id: int,
        content: str,
        group_on: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new answer for a question.

        Args:
            question_id: The question id.
            content: The content.
            group_on: The group on.
        """
        return self._request(
            OperationInfo(service="checkins", operation="create_answer", is_mutation=True, resource_id=question_id),
            "POST",
            f"/questions/{question_id}/answers.json",
            json_body=self._compact(content=content, group_on=group_on),
            operation="CreateAnswer",
            request_options=request_options,
        )

    def answerers(
        self, *, question_id: int, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all people who have answered a question (answerers).

        Args:
            question_id: The question id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(service="checkins", operation="answerers", is_mutation=False, resource_id=question_id),
            f"/questions/{question_id}/answers/by.json",
            max_items=max_items,
            operation="ListQuestionAnswerers",
            request_options=request_options,
        )

    def answerers_page(
        self, *, question_id: int, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all people who have answered a question (answerers).

        Single-page read of ``answerers``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            question_id: The question id.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="checkins", operation="answerers", is_mutation=False, resource_id=question_id),
            f"/questions/{question_id}/answers/by.json",
            continuation=continuation,
            operation="ListQuestionAnswerers",
            request_options=request_options,
        )

    def by_person(
        self,
        *,
        question_id: int,
        person_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get all answers from a specific person for a question.

        Args:
            question_id: The question id.
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="checkins", operation="by_person", is_mutation=False, resource_id=person_id),
            f"/questions/{question_id}/answers/by/{person_id}.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetAnswersByPerson",
            request_options=request_options,
        )

    def by_person_page(
        self,
        *,
        question_id: int,
        person_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get all answers from a specific person for a question.

        Single-page read of ``by_person``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            question_id: The question id.
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="checkins", operation="by_person", is_mutation=False, resource_id=person_id),
            f"/questions/{question_id}/answers/by/{person_id}.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetAnswersByPerson",
            request_options=request_options,
        )

    def update_notification_settings(
        self,
        *,
        question_id: int,
        responding: bool | None = None,
        subscribed: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update notification settings for a check-in question.

        Args:
            question_id: The question id.
            responding: Whether the authenticated user is asked this question. Omit to leave it
                unchanged. Turning it on also subscribes the user unless `subscribed: false` is sent
                with it.
            subscribed: Whether the authenticated user is notified when someone answers. Omit to
                leave it unchanged.
        """
        return self._request(
            OperationInfo(
                service="checkins", operation="update_notification_settings", is_mutation=True, resource_id=question_id
            ),
            "PUT",
            f"/questions/{question_id}/notification_settings.json",
            json_body=self._compact(responding=responding, subscribed=subscribed),
            operation="UpdateQuestionNotificationSettings",
            request_options=request_options,
        )

    def pause(self, *, question_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Pause a check-in question (stops sending reminders).

        Args:
            question_id: The question id.
        """
        return self._request(
            OperationInfo(service="checkins", operation="pause", is_mutation=True, resource_id=question_id),
            "POST",
            f"/questions/{question_id}/pause.json",
            operation="PauseQuestion",
            request_options=request_options,
        )

    def resume(self, *, question_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Resume a paused check-in question (resumes sending reminders).

        Args:
            question_id: The question id.
        """
        return self._request(
            OperationInfo(service="checkins", operation="resume", is_mutation=True, resource_id=question_id),
            "DELETE",
            f"/questions/{question_id}/pause.json",
            operation="ResumeQuestion",
            request_options=request_options,
        )


class AsyncCheckinsService(AsyncBaseService):
    async def reminders(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get pending check-in reminders for the current user.

        Returns questions that are pending a response from the authenticated user.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="checkins", operation="reminders", is_mutation=False),
            "/my/question_reminders.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetQuestionReminders",
            request_options=request_options,
        )

    async def reminders_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get pending check-in reminders for the current user.

        Single-page read of ``reminders``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Returns questions that are pending a response from the authenticated user.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="checkins", operation="reminders", is_mutation=False),
            "/my/question_reminders.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetQuestionReminders",
            request_options=request_options,
        )

    async def get_answer(self, *, answer_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single answer by id.

        Args:
            answer_id: The answer id.
        """
        return await self._request(
            OperationInfo(service="checkins", operation="get_answer", is_mutation=False, resource_id=answer_id),
            "GET",
            f"/question_answers/{answer_id}.json",
            operation="GetAnswer",
            request_options=request_options,
        )

    async def update_answer(
        self,
        *,
        answer_id: int,
        content: str,
        group_on: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Update an existing answer.

        Args:
            answer_id: The answer id.
            content: The content.
            group_on: The group on.
        """
        await self._request_void(
            OperationInfo(service="checkins", operation="update_answer", is_mutation=True, resource_id=answer_id),
            "PUT",
            f"/question_answers/{answer_id}.json",
            json_body=self._compact(content=content, group_on=group_on),
            operation="UpdateAnswer",
            request_options=request_options,
        )

    async def get_questionnaire(
        self, *, questionnaire_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a questionnaire (automatic check-ins container) by id.

        Args:
            questionnaire_id: The questionnaire id.
        """
        return await self._request(
            OperationInfo(
                service="checkins", operation="get_questionnaire", is_mutation=False, resource_id=questionnaire_id
            ),
            "GET",
            f"/questionnaires/{questionnaire_id}.json",
            operation="GetQuestionnaire",
            request_options=request_options,
        )

    async def list_questions(
        self,
        *,
        questionnaire_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all questions in a questionnaire.

        Args:
            questionnaire_id: The questionnaire id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(
                service="checkins", operation="list_questions", is_mutation=False, resource_id=questionnaire_id
            ),
            f"/questionnaires/{questionnaire_id}/questions.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListQuestions",
            request_options=request_options,
        )

    async def list_questions_page(
        self,
        *,
        questionnaire_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all questions in a questionnaire.

        Single-page read of ``list_questions``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            questionnaire_id: The questionnaire id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(
                service="checkins", operation="list_questions", is_mutation=False, resource_id=questionnaire_id
            ),
            f"/questionnaires/{questionnaire_id}/questions.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListQuestions",
            request_options=request_options,
        )

    async def create_question(
        self,
        *,
        questionnaire_id: int,
        title: str,
        schedule: dict,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new question in a questionnaire.

        Args:
            questionnaire_id: The questionnaire id.
            title: The title.
            schedule: The schedule a question is created or updated with. BC3 reads the time of day
                as a string ("5:00pm"); hour and minute appear only in responses.
            visible_to_clients: The visible to clients.
        """
        return await self._request(
            OperationInfo(
                service="checkins", operation="create_question", is_mutation=True, resource_id=questionnaire_id
            ),
            "POST",
            f"/questionnaires/{questionnaire_id}/questions.json",
            json_body=self._compact(title=title, schedule=schedule, visible_to_clients=visible_to_clients),
            operation="CreateQuestion",
            request_options=request_options,
        )

    async def get_question(self, *, question_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single question by id.

        Args:
            question_id: The question id.
        """
        return await self._request(
            OperationInfo(service="checkins", operation="get_question", is_mutation=False, resource_id=question_id),
            "GET",
            f"/questions/{question_id}.json",
            operation="GetQuestion",
            request_options=request_options,
        )

    async def update_question(
        self,
        *,
        question_id: int,
        title: str | None = None,
        schedule: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing question's title, schedule or both. A schedule replaces the whole schedule, so send every part of it: one without frequency or time_of_day is refused, and one without start_date re-anchors the recurrence on today. Pausing and resuming are PauseQuestion and ResumeQuestion.

        Args:
            question_id: The question id.
            title: The question text. An update carries a title, a schedule or both.
            schedule: The schedule a question is created or updated with. BC3 reads the time of day
                as a string ("5:00pm"); hour and minute appear only in responses.
        """
        return await self._request(
            OperationInfo(service="checkins", operation="update_question", is_mutation=True, resource_id=question_id),
            "PUT",
            f"/questions/{question_id}.json",
            json_body=self._compact(title=title, schedule=schedule),
            operation="UpdateQuestion",
            request_options=request_options,
        )

    async def list_answers(
        self,
        *,
        question_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all answers for a question.

        Args:
            question_id: The question id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="checkins", operation="list_answers", is_mutation=False, resource_id=question_id),
            f"/questions/{question_id}/answers.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListAnswers",
            request_options=request_options,
        )

    async def list_answers_page(
        self,
        *,
        question_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all answers for a question.

        Single-page read of ``list_answers``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            question_id: The question id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="checkins", operation="list_answers", is_mutation=False, resource_id=question_id),
            f"/questions/{question_id}/answers.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListAnswers",
            request_options=request_options,
        )

    async def create_answer(
        self,
        *,
        question_id: int,
        content: str,
        group_on: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new answer for a question.

        Args:
            question_id: The question id.
            content: The content.
            group_on: The group on.
        """
        return await self._request(
            OperationInfo(service="checkins", operation="create_answer", is_mutation=True, resource_id=question_id),
            "POST",
            f"/questions/{question_id}/answers.json",
            json_body=self._compact(content=content, group_on=group_on),
            operation="CreateAnswer",
            request_options=request_options,
        )

    async def answerers(
        self, *, question_id: int, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all people who have answered a question (answerers).

        Args:
            question_id: The question id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(service="checkins", operation="answerers", is_mutation=False, resource_id=question_id),
            f"/questions/{question_id}/answers/by.json",
            max_items=max_items,
            operation="ListQuestionAnswerers",
            request_options=request_options,
        )

    async def answerers_page(
        self, *, question_id: int, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all people who have answered a question (answerers).

        Single-page read of ``answerers``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            question_id: The question id.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="checkins", operation="answerers", is_mutation=False, resource_id=question_id),
            f"/questions/{question_id}/answers/by.json",
            continuation=continuation,
            operation="ListQuestionAnswerers",
            request_options=request_options,
        )

    async def by_person(
        self,
        *,
        question_id: int,
        person_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get all answers from a specific person for a question.

        Args:
            question_id: The question id.
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="checkins", operation="by_person", is_mutation=False, resource_id=person_id),
            f"/questions/{question_id}/answers/by/{person_id}.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetAnswersByPerson",
            request_options=request_options,
        )

    async def by_person_page(
        self,
        *,
        question_id: int,
        person_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get all answers from a specific person for a question.

        Single-page read of ``by_person``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            question_id: The question id.
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="checkins", operation="by_person", is_mutation=False, resource_id=person_id),
            f"/questions/{question_id}/answers/by/{person_id}.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetAnswersByPerson",
            request_options=request_options,
        )

    async def update_notification_settings(
        self,
        *,
        question_id: int,
        responding: bool | None = None,
        subscribed: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update notification settings for a check-in question.

        Args:
            question_id: The question id.
            responding: Whether the authenticated user is asked this question. Omit to leave it
                unchanged. Turning it on also subscribes the user unless `subscribed: false` is sent
                with it.
            subscribed: Whether the authenticated user is notified when someone answers. Omit to
                leave it unchanged.
        """
        return await self._request(
            OperationInfo(
                service="checkins", operation="update_notification_settings", is_mutation=True, resource_id=question_id
            ),
            "PUT",
            f"/questions/{question_id}/notification_settings.json",
            json_body=self._compact(responding=responding, subscribed=subscribed),
            operation="UpdateQuestionNotificationSettings",
            request_options=request_options,
        )

    async def pause(self, *, question_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Pause a check-in question (stops sending reminders).

        Args:
            question_id: The question id.
        """
        return await self._request(
            OperationInfo(service="checkins", operation="pause", is_mutation=True, resource_id=question_id),
            "POST",
            f"/questions/{question_id}/pause.json",
            operation="PauseQuestion",
            request_options=request_options,
        )

    async def resume(self, *, question_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Resume a paused check-in question (resumes sending reminders).

        Args:
            question_id: The question id.
        """
        return await self._request(
            OperationInfo(service="checkins", operation="resume", is_mutation=True, resource_id=question_id),
            "DELETE",
            f"/questions/{question_id}/pause.json",
            operation="ResumeQuestion",
            request_options=request_options,
        )
