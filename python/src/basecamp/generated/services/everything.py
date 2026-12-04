# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class EverythingService(BaseService):
    def get_everything_completed_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Completed cards across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_completed_cards", is_mutation=False),
            "/cards/completed.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingCompletedCards",
            request_options=request_options,
        )

    def get_everything_completed_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Completed cards across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_completed_cards``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_completed_cards", is_mutation=False),
            "/cards/completed.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingCompletedCards",
            request_options=request_options,
        )

    def get_everything_no_due_date_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Open cards with no due date across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_no_due_date_cards", is_mutation=False),
            "/cards/no_due_date.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingNoDueDateCards",
            request_options=request_options,
        )

    def get_everything_no_due_date_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Open cards with no due date across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_no_due_date_cards``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_no_due_date_cards", is_mutation=False),
            "/cards/no_due_date.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingNoDueDateCards",
            request_options=request_options,
        )

    def get_everything_not_now_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_not_now_cards", is_mutation=False),
            "/cards/not_now.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingNotNowCards",
            request_options=request_options,
        )

    def get_everything_not_now_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_not_now_cards``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_not_now_cards", is_mutation=False),
            "/cards/not_now.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingNotNowCards",
            request_options=request_options,
        )

    def get_everything_open_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Incomplete cards in active columns across all accessible projects, grouped by project (paginated).
        Each bucket entry carries the matching cards and their steps.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_open_cards", is_mutation=False),
            "/cards/open.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingOpenCards",
            request_options=request_options,
        )

    def get_everything_open_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Incomplete cards in active columns across all accessible projects, grouped by project (paginated).
        Each bucket entry carries the matching cards and their steps.

        Single-page read of ``get_everything_open_cards``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_open_cards", is_mutation=False),
            "/cards/open.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingOpenCards",
            request_options=request_options,
        )

    def get_everything_overdue_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get every overdue card across all accessible projects, oldest-due-date-first.
        A complete, unpaginated array; each item embeds its `bucket`.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
        """
        return self._request_list(
            OperationInfo(service="everything", operation="get_everything_overdue_cards", is_mutation=False),
            "/cards/overdue.json",
            params={k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due}.items() if v is not None},
            operation="GetEverythingOverdueCards",
            request_options=request_options,
        )

    def get_everything_unassigned_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Open, unassigned cards across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_unassigned_cards", is_mutation=False),
            "/cards/unassigned.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingUnassignedCards",
            request_options=request_options,
        )

    def get_everything_unassigned_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Open, unassigned cards across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_unassigned_cards``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_unassigned_cards", is_mutation=False),
            "/cards/unassigned.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingUnassignedCards",
            request_options=request_options,
        )

    def get_everything_checkins(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get every automatic check-in answer across all accessible projects, newest-first.
        Paginated; each item embeds its `bucket`.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_checkins", is_mutation=False),
            "/checkins.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetEverythingCheckins",
            request_options=request_options,
        )

    def get_everything_checkins_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get every automatic check-in answer across all accessible projects, newest-first.
        Paginated; each item embeds its `bucket`.

        Single-page read of ``get_everything_checkins``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(service="everything", operation="get_everything_checkins", is_mutation=False),
            "/checkins.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetEverythingCheckins",
            request_options=request_options,
        )

    def get_everything_comments(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get every comment across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket`.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_comments", is_mutation=False),
            "/comments.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetEverythingComments",
            request_options=request_options,
        )

    def get_everything_comments_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get every comment across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket`.

        Single-page read of ``get_everything_comments``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(service="everything", operation="get_everything_comments", is_mutation=False),
            "/comments.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetEverythingComments",
            request_options=request_options,
        )

    def get_everything_files(
        self,
        *,
        kind: str | None = None,
        people_ids: list[int] | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get every file recording across all accessible projects, newest-first (paginated).
        Heterogeneous: uploads and Basecamp documents carry their
        standard recording shapes, while rich-text attachments are wrapped in a
        recording envelope plus an `attachable_sgid` and blob metadata. Modeled as
        an optional-field superset (EverythingFile) so one element type decodes any
        variant.

        Args:
            kind: Filter by file kind: all (default), images, pdfs, documents, or videos.
            people_ids: Restrict to files created by the given people (repeatable).
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_files", is_mutation=False),
            "/files.json",
            params={k: v for k, v in {"kind": kind, "people_ids[]": people_ids, "page": page}.items() if v is not None},
            max_items=max_items,
            operation="GetEverythingFiles",
            request_options=request_options,
        )

    def get_everything_files_page(
        self,
        *,
        kind: str | None = None,
        people_ids: list[int] | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get every file recording across all accessible projects, newest-first (paginated).
        Heterogeneous: uploads and Basecamp documents carry their
        standard recording shapes, while rich-text attachments are wrapped in a
        recording envelope plus an `attachable_sgid` and blob metadata. Modeled as
        an optional-field superset (EverythingFile) so one element type decodes any
        variant.

        Single-page read of ``get_everything_files``: sends exactly one request and does not follow
        the Link header. The result's ``next`` is the continuation for the following page (SPEC
        section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page``
        given here are ignored and the continuation's own query is used. None or an empty string
        reads the first page, where a positive ``page`` starts the reads.

        Args:
            kind: Filter by file kind: all (default), images, pdfs, documents, or videos.
            people_ids: Restrict to files created by the given people (repeatable).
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
            OperationInfo(service="everything", operation="get_everything_files", is_mutation=False),
            "/files.json",
            params={k: v for k, v in {"kind": kind, "people_ids[]": people_ids, "page": page}.items() if v is not None},
            continuation=continuation,
            operation="GetEverythingFiles",
            request_options=request_options,
        )

    def get_everything_forwards(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get every inbox forward across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket`.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_forwards", is_mutation=False),
            "/forwards.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetEverythingForwards",
            request_options=request_options,
        )

    def get_everything_forwards_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get every inbox forward across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket`.

        Single-page read of ``get_everything_forwards``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(service="everything", operation="get_everything_forwards", is_mutation=False),
            "/forwards.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetEverythingForwards",
            request_options=request_options,
        )

    def get_everything_messages(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get every message across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket` for project context.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_messages", is_mutation=False),
            "/messages.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetEverythingMessages",
            request_options=request_options,
        )

    def get_everything_messages_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get every message across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket` for project context.

        Single-page read of ``get_everything_messages``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(service="everything", operation="get_everything_messages", is_mutation=False),
            "/messages.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetEverythingMessages",
            request_options=request_options,
        )

    def get_everything_completed_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Completed to-dos across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_completed_todos", is_mutation=False),
            "/todos/completed.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingCompletedTodos",
            request_options=request_options,
        )

    def get_everything_completed_todos_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Completed to-dos across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_completed_todos``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_completed_todos", is_mutation=False),
            "/todos/completed.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingCompletedTodos",
            request_options=request_options,
        )

    def get_everything_no_due_date_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Open to-dos with no due date across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_no_due_date_todos", is_mutation=False),
            "/todos/no_due_date.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingNoDueDateTodos",
            request_options=request_options,
        )

    def get_everything_no_due_date_todos_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Open to-dos with no due date across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_no_due_date_todos``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_no_due_date_todos", is_mutation=False),
            "/todos/no_due_date.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingNoDueDateTodos",
            request_options=request_options,
        )

    def get_everything_open_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Active, incomplete to-dos across all accessible projects, grouped by project (paginated).
        Each bucket entry carries the matching to-dos and their steps.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_open_todos", is_mutation=False),
            "/todos/open.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingOpenTodos",
            request_options=request_options,
        )

    def get_everything_open_todos_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Active, incomplete to-dos across all accessible projects, grouped by project (paginated).
        Each bucket entry carries the matching to-dos and their steps.

        Single-page read of ``get_everything_open_todos``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_open_todos", is_mutation=False),
            "/todos/open.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingOpenTodos",
            request_options=request_options,
        )

    def get_everything_overdue_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get every overdue to-do across all accessible projects, oldest-due-date-first.
        A complete, unpaginated array; each item embeds its `bucket`.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
        """
        return self._request_list(
            OperationInfo(service="everything", operation="get_everything_overdue_todos", is_mutation=False),
            "/todos/overdue.json",
            params={k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due}.items() if v is not None},
            operation="GetEverythingOverdueTodos",
            request_options=request_options,
        )

    def get_everything_unassigned_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Open, unassigned to-dos across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_unassigned_todos", is_mutation=False),
            "/todos/unassigned.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingUnassignedTodos",
            request_options=request_options,
        )

    def get_everything_unassigned_todos_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Open, unassigned to-dos across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_unassigned_todos``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_unassigned_todos", is_mutation=False),
            "/todos/unassigned.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingUnassignedTodos",
            request_options=request_options,
        )


class AsyncEverythingService(AsyncBaseService):
    async def get_everything_completed_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Completed cards across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_completed_cards", is_mutation=False),
            "/cards/completed.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingCompletedCards",
            request_options=request_options,
        )

    async def get_everything_completed_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Completed cards across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_completed_cards``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_completed_cards", is_mutation=False),
            "/cards/completed.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingCompletedCards",
            request_options=request_options,
        )

    async def get_everything_no_due_date_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Open cards with no due date across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_no_due_date_cards", is_mutation=False),
            "/cards/no_due_date.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingNoDueDateCards",
            request_options=request_options,
        )

    async def get_everything_no_due_date_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Open cards with no due date across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_no_due_date_cards``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_no_due_date_cards", is_mutation=False),
            "/cards/no_due_date.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingNoDueDateCards",
            request_options=request_options,
        )

    async def get_everything_not_now_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_not_now_cards", is_mutation=False),
            "/cards/not_now.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingNotNowCards",
            request_options=request_options,
        )

    async def get_everything_not_now_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Cards parked in a project's "Not now" column across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_not_now_cards``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_not_now_cards", is_mutation=False),
            "/cards/not_now.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingNotNowCards",
            request_options=request_options,
        )

    async def get_everything_open_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Incomplete cards in active columns across all accessible projects, grouped by project (paginated).
        Each bucket entry carries the matching cards and their steps.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_open_cards", is_mutation=False),
            "/cards/open.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingOpenCards",
            request_options=request_options,
        )

    async def get_everything_open_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Incomplete cards in active columns across all accessible projects, grouped by project (paginated).
        Each bucket entry carries the matching cards and their steps.

        Single-page read of ``get_everything_open_cards``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_open_cards", is_mutation=False),
            "/cards/open.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingOpenCards",
            request_options=request_options,
        )

    async def get_everything_overdue_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get every overdue card across all accessible projects, oldest-due-date-first.
        A complete, unpaginated array; each item embeds its `bucket`.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
        """
        return await self._request_list(
            OperationInfo(service="everything", operation="get_everything_overdue_cards", is_mutation=False),
            "/cards/overdue.json",
            params={k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due}.items() if v is not None},
            operation="GetEverythingOverdueCards",
            request_options=request_options,
        )

    async def get_everything_unassigned_cards(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Open, unassigned cards across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_unassigned_cards", is_mutation=False),
            "/cards/unassigned.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingUnassignedCards",
            request_options=request_options,
        )

    async def get_everything_unassigned_cards_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Open, unassigned cards across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_unassigned_cards``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_unassigned_cards", is_mutation=False),
            "/cards/unassigned.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingUnassignedCards",
            request_options=request_options,
        )

    async def get_everything_checkins(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get every automatic check-in answer across all accessible projects, newest-first.
        Paginated; each item embeds its `bucket`.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_checkins", is_mutation=False),
            "/checkins.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetEverythingCheckins",
            request_options=request_options,
        )

    async def get_everything_checkins_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get every automatic check-in answer across all accessible projects, newest-first.
        Paginated; each item embeds its `bucket`.

        Single-page read of ``get_everything_checkins``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(service="everything", operation="get_everything_checkins", is_mutation=False),
            "/checkins.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetEverythingCheckins",
            request_options=request_options,
        )

    async def get_everything_comments(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get every comment across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket`.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_comments", is_mutation=False),
            "/comments.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetEverythingComments",
            request_options=request_options,
        )

    async def get_everything_comments_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get every comment across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket`.

        Single-page read of ``get_everything_comments``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(service="everything", operation="get_everything_comments", is_mutation=False),
            "/comments.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetEverythingComments",
            request_options=request_options,
        )

    async def get_everything_files(
        self,
        *,
        kind: str | None = None,
        people_ids: list[int] | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get every file recording across all accessible projects, newest-first (paginated).
        Heterogeneous: uploads and Basecamp documents carry their
        standard recording shapes, while rich-text attachments are wrapped in a
        recording envelope plus an `attachable_sgid` and blob metadata. Modeled as
        an optional-field superset (EverythingFile) so one element type decodes any
        variant.

        Args:
            kind: Filter by file kind: all (default), images, pdfs, documents, or videos.
            people_ids: Restrict to files created by the given people (repeatable).
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_files", is_mutation=False),
            "/files.json",
            params={k: v for k, v in {"kind": kind, "people_ids[]": people_ids, "page": page}.items() if v is not None},
            max_items=max_items,
            operation="GetEverythingFiles",
            request_options=request_options,
        )

    async def get_everything_files_page(
        self,
        *,
        kind: str | None = None,
        people_ids: list[int] | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get every file recording across all accessible projects, newest-first (paginated).
        Heterogeneous: uploads and Basecamp documents carry their
        standard recording shapes, while rich-text attachments are wrapped in a
        recording envelope plus an `attachable_sgid` and blob metadata. Modeled as
        an optional-field superset (EverythingFile) so one element type decodes any
        variant.

        Single-page read of ``get_everything_files``: sends exactly one request and does not follow
        the Link header. The result's ``next`` is the continuation for the following page (SPEC
        section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page``
        given here are ignored and the continuation's own query is used. None or an empty string
        reads the first page, where a positive ``page`` starts the reads.

        Args:
            kind: Filter by file kind: all (default), images, pdfs, documents, or videos.
            people_ids: Restrict to files created by the given people (repeatable).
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
            OperationInfo(service="everything", operation="get_everything_files", is_mutation=False),
            "/files.json",
            params={k: v for k, v in {"kind": kind, "people_ids[]": people_ids, "page": page}.items() if v is not None},
            continuation=continuation,
            operation="GetEverythingFiles",
            request_options=request_options,
        )

    async def get_everything_forwards(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get every inbox forward across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket`.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_forwards", is_mutation=False),
            "/forwards.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetEverythingForwards",
            request_options=request_options,
        )

    async def get_everything_forwards_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get every inbox forward across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket`.

        Single-page read of ``get_everything_forwards``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(service="everything", operation="get_everything_forwards", is_mutation=False),
            "/forwards.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetEverythingForwards",
            request_options=request_options,
        )

    async def get_everything_messages(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get every message across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket` for project context.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_messages", is_mutation=False),
            "/messages.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetEverythingMessages",
            request_options=request_options,
        )

    async def get_everything_messages_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get every message across all accessible projects, newest-first (paginated).
        Each item embeds its `bucket` for project context.

        Single-page read of ``get_everything_messages``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(service="everything", operation="get_everything_messages", is_mutation=False),
            "/messages.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetEverythingMessages",
            request_options=request_options,
        )

    async def get_everything_completed_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Completed to-dos across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_completed_todos", is_mutation=False),
            "/todos/completed.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingCompletedTodos",
            request_options=request_options,
        )

    async def get_everything_completed_todos_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Completed to-dos across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_completed_todos``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_completed_todos", is_mutation=False),
            "/todos/completed.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingCompletedTodos",
            request_options=request_options,
        )

    async def get_everything_no_due_date_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Open to-dos with no due date across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_no_due_date_todos", is_mutation=False),
            "/todos/no_due_date.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingNoDueDateTodos",
            request_options=request_options,
        )

    async def get_everything_no_due_date_todos_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Open to-dos with no due date across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_no_due_date_todos``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_no_due_date_todos", is_mutation=False),
            "/todos/no_due_date.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingNoDueDateTodos",
            request_options=request_options,
        )

    async def get_everything_open_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Active, incomplete to-dos across all accessible projects, grouped by project (paginated).
        Each bucket entry carries the matching to-dos and their steps.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_open_todos", is_mutation=False),
            "/todos/open.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingOpenTodos",
            request_options=request_options,
        )

    async def get_everything_open_todos_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Active, incomplete to-dos across all accessible projects, grouped by project (paginated).
        Each bucket entry carries the matching to-dos and their steps.

        Single-page read of ``get_everything_open_todos``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_open_todos", is_mutation=False),
            "/todos/open.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingOpenTodos",
            request_options=request_options,
        )

    async def get_everything_overdue_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get every overdue to-do across all accessible projects, oldest-due-date-first.
        A complete, unpaginated array; each item embeds its `bucket`.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
        """
        return await self._request_list(
            OperationInfo(service="everything", operation="get_everything_overdue_todos", is_mutation=False),
            "/todos/overdue.json",
            params={k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due}.items() if v is not None},
            operation="GetEverythingOverdueTodos",
            request_options=request_options,
        )

    async def get_everything_unassigned_todos(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Open, unassigned to-dos across all accessible projects, grouped by project (paginated).

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="everything", operation="get_everything_unassigned_todos", is_mutation=False),
            "/todos/unassigned.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            max_items=max_items,
            operation="GetEverythingUnassignedTodos",
            request_options=request_options,
        )

    async def get_everything_unassigned_todos_page(
        self,
        *,
        assignee_ids: list[int] | None = None,
        due: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Open, unassigned to-dos across all accessible projects, grouped by project (paginated).

        Single-page read of ``get_everything_unassigned_todos``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            assignee_ids: Restrict to tasks assigned to at least one of the given people
                (repeatable). Assignees on nested steps are not considered.
            due: Filter by due date: with, without, or overdue. Unrecognized values are ignored.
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
            OperationInfo(service="everything", operation="get_everything_unassigned_todos", is_mutation=False),
            "/todos/unassigned.json",
            params={
                k: v for k, v in {"assignee_ids[]": assignee_ids, "due": due, "page": page}.items() if v is not None
            },
            continuation=continuation,
            operation="GetEverythingUnassignedTodos",
            request_options=request_options,
        )
