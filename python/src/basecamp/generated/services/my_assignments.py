# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class MyAssignmentsService(BaseService):
    def list_my_assignings_by_project(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the to-dos and cards the current user assigned to other people that
        aren't completed or overdue, grouped by project and list in the same shape
        and order as ListMyAssignmentsByProject.

        An assignment's `children` are the steps on it that the current user
        assigned to other people. A to-do or card listed only for those steps can
        have other assignees, or none, and can be overdue or completed itself.

        **A project can repeat.** Basecamp cuts pages by assignments, not by
        projects, so a page can end inside a project, or inside one of its lists.
        The next page then starts with the same project `id` (and the same list
        `id`), holding the rest. Reading every page returns those entries as they
        came: merge projects by `id`, then each project's lists by `id`. A limit on
        the number of items counts project entries, not assignments.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_assignings_by_project", is_mutation=False),
            "/my/assignings/buckets.json",
            max_items=max_items,
            operation="ListMyAssigningsByProject",
            request_options=request_options,
        )

    def list_my_assignings_by_project_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the to-dos and cards the current user assigned to other people that
        aren't completed or overdue, grouped by project and list in the same shape
        and order as ListMyAssignmentsByProject.

        Single-page read of ``list_my_assignings_by_project``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page.

        An assignment's `children` are the steps on it that the current user
        assigned to other people. A to-do or card listed only for those steps can
        have other assignees, or none, and can be overdue or completed itself.

        **A project can repeat.** Basecamp cuts pages by assignments, not by
        projects, so a page can end inside a project, or inside one of its lists.
        The next page then starts with the same project `id` (and the same list
        `id`), holding the rest. Reading every page returns those entries as they
        came: merge projects by `id`, then each project's lists by `id`. A limit on
        the number of items counts project entries, not assignments.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="myassignments", operation="list_my_assignings_by_project", is_mutation=False),
            "/my/assignings/buckets.json",
            continuation=continuation,
            operation="ListMyAssigningsByProject",
            request_options=request_options,
        )

    def list_my_completed_assignings(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the completed to-dos, cards and steps the current user assigned to
        other people, most recently completed first (paginated). Archived and
        trashed recordings are excluded. `children` is always empty.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_completed_assignings", is_mutation=False),
            "/my/assignings/completed.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListMyCompletedAssignings",
            request_options=request_options,
        )

    def list_my_completed_assignings_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the completed to-dos, cards and steps the current user assigned to
        other people, most recently completed first (paginated). Archived and
        trashed recordings are excluded. `children` is always empty.

        Single-page read of ``list_my_completed_assignings``: sends exactly one request and does not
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
            OperationInfo(service="myassignments", operation="list_my_completed_assignings", is_mutation=False),
            "/my/assignings/completed.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListMyCompletedAssignings",
            request_options=request_options,
        )

    def list_my_overdue_assignings(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the overdue to-dos, cards and steps the current user assigned to other
        people that aren't completed: oldest due date first, then by project name,
        with the assignments of one list together.

        `children` is always empty: a step is listed on its own, not under its
        to-do or card.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_overdue_assignings", is_mutation=False),
            "/my/assignings/overdue.json",
            max_items=max_items,
            operation="ListMyOverdueAssignings",
            request_options=request_options,
        )

    def list_my_overdue_assignings_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the overdue to-dos, cards and steps the current user assigned to other
        people that aren't completed: oldest due date first, then by project name,
        with the assignments of one list together.

        Single-page read of ``list_my_overdue_assignings``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page.

        `children` is always empty: a step is listed on its own, not under its
        to-do or card.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="myassignments", operation="list_my_overdue_assignings", is_mutation=False),
            "/my/assignings/overdue.json",
            continuation=continuation,
            operation="ListMyOverdueAssignings",
            request_options=request_options,
        )

    def get_my_assignments(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current user's active assignments grouped into priorities and non_priorities.
        Card table steps are normalized to their parent card with steps as children.
        This endpoint is not paginated.
        """
        return self._request(
            OperationInfo(service="myassignments", operation="get_my_assignments", is_mutation=False),
            "GET",
            "/my/assignments.json",
            operation="GetMyAssignments",
            request_options=request_options,
        )

    def list_my_assignments_by_project(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the current user's active assignments that aren't in Up Next, grouped
        as the My Tasks page groups them: by project, then by list. Projects come
        starred first, then by name; lists and the assignments in them come in their
        position order.

        An assignment's `children` are the current user's own steps on it, for
        to-dos and cards, in their position order. A to-do or card listed only for
        those steps can be assigned to someone else.

        **A project can repeat.** Basecamp cuts pages by assignments, not by
        projects, so a page can end inside a project, or inside one of its lists.
        The next page then starts with the same project `id` (and the same list
        `id`), holding the rest. Reading every page returns those entries as they
        came: merge projects by `id`, then each project's lists by `id`. A limit on
        the number of items counts project entries, not assignments.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_assignments_by_project", is_mutation=False),
            "/my/assignments/buckets.json",
            max_items=max_items,
            operation="ListMyAssignmentsByProject",
            request_options=request_options,
        )

    def list_my_assignments_by_project_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the current user's active assignments that aren't in Up Next, grouped
        as the My Tasks page groups them: by project, then by list. Projects come
        starred first, then by name; lists and the assignments in them come in their
        position order.

        Single-page read of ``list_my_assignments_by_project``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page.

        An assignment's `children` are the current user's own steps on it, for
        to-dos and cards, in their position order. A to-do or card listed only for
        those steps can be assigned to someone else.

        **A project can repeat.** Basecamp cuts pages by assignments, not by
        projects, so a page can end inside a project, or inside one of its lists.
        The next page then starts with the same project `id` (and the same list
        `id`), holding the rest. Reading every page returns those entries as they
        came: merge projects by `id`, then each project's lists by `id`. A limit on
        the number of items counts project entries, not assignments.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="myassignments", operation="list_my_assignments_by_project", is_mutation=False),
            "/my/assignments/buckets.json",
            continuation=continuation,
            operation="ListMyAssignmentsByProject",
            request_options=request_options,
        )

    def get_my_completed_assignments(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """Get the current user's completed assignments.
        Archived and trashed recordings are excluded. This operation is not paginated:
        it returns every completed assignment in one array. To read them a page at a
        time, use `ListMyCompletedAssignments`.
        """
        return self._request_list(
            OperationInfo(service="myassignments", operation="get_my_completed_assignments", is_mutation=False),
            "/my/assignments/completed.json",
            operation="GetMyCompletedAssignments",
            request_options=request_options,
        )

    def list_my_completed_assignments(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the current user's completed assignments, most recently completed
        first, a page at a time (paginated). `GetMyCompletedAssignments` reads the
        same route and returns everything in one array: without a `page`, Basecamp
        sends the whole list. This operation fixes `page=1` in its request, so
        Basecamp answers with the first page and a `next` link to the one after it.
        Archived and trashed recordings are excluded. An assignment's `children`
        are the steps on it, as in `GetMyCompletedAssignments`.

        A Basecamp that doesn't page this route yet ignores `page` and returns the
        whole list with no `next` link and no total count.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_completed_assignments", is_mutation=False),
            "/my/assignments/completed.json?page=1",
            max_items=max_items,
            operation="ListMyCompletedAssignments",
            request_options=request_options,
        )

    def list_my_completed_assignments_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the current user's completed assignments, most recently completed
        first, a page at a time (paginated). `GetMyCompletedAssignments` reads the
        same route and returns everything in one array: without a `page`, Basecamp
        sends the whole list. This operation fixes `page=1` in its request, so
        Basecamp answers with the first page and a `next` link to the one after it.
        Archived and trashed recordings are excluded. An assignment's `children`
        are the steps on it, as in `GetMyCompletedAssignments`.

        Single-page read of ``list_my_completed_assignments``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page.

        A Basecamp that doesn't page this route yet ignores `page` and returns the
        whole list with no `next` link and no total count.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="myassignments", operation="list_my_completed_assignments", is_mutation=False),
            "/my/assignments/completed.json?page=1",
            continuation=continuation,
            operation="ListMyCompletedAssignments",
            request_options=request_options,
        )

    def get_my_due_assignments(
        self, *, scope: str | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get the current user's assignments filtered by due date scope.
        Defaults to overdue when no scope is provided. This endpoint is not paginated.

        Args:
            scope: Filter by due date range: overdue, due_today, due_tomorrow, due_later_this_week,
                due_next_week, due_later
        """
        return self._request_list(
            OperationInfo(service="myassignments", operation="get_my_due_assignments", is_mutation=False),
            "/my/assignments/due.json",
            params=self._compact(scope=scope),
            operation="GetMyDueAssignments",
            request_options=request_options,
        )

    def prioritize_assignment(self, *, id: int, request_options: RequestOptions | None = None) -> None:
        """Add a recording to Up Next — the current user's ordered list of prioritized
        assignments (the priorities returned by GetMyAssignments). Identify the item
        by the recording id that carries the priority; for a card table step
        surfaced under its parent card, that is the entry's priority_recording_id.
        Idempotent: re-prioritizing an already-prioritized recording is a no-op.

        Args:
            id: The recording id to prioritize.
        """
        self._request_void(
            OperationInfo(service="myassignments", operation="prioritize_assignment", is_mutation=True),
            "POST",
            "/my/priorities.json",
            json_body=self._compact(id=id),
            operation="PrioritizeAssignment",
            request_options=request_options,
        )

    def deprioritize_assignment(self, *, recording_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove a recording from Up Next (returns 204 No Content). Exact-target:
        only the priority carried by the identified recording is cleared, and
        deleting an absent priority is a no-op 204 — so the DELETE is idempotent
        and safe to retry (BC3 #12483). Address a surfaced card table step by its
        priority_recording_id, not its parent card's id.

        Args:
            recording_id: The recording id.
        """
        self._request_void(
            OperationInfo(
                service="myassignments", operation="deprioritize_assignment", is_mutation=True, resource_id=recording_id
            ),
            "DELETE",
            f"/my/priorities/{recording_id}.json",
            operation="DeprioritizeAssignment",
            request_options=request_options,
        )

    def reorder_up_next(self, *, source_id: int, position: int, request_options: RequestOptions | None = None) -> None:
        """Move an already-prioritized recording to a new 1-based position in Up Next
        (returns 204 No Content). NOT idempotent: a positional move's meaning
        shifts as the list changes, so a retry can land the item somewhere else —
        no retry gating is declared. Errors: 400 for a missing or non-integer
        position, 422 (flat {error} body) for an out-of-range position or an
        unprioritized recording, and a bare bodyless 404 for an inaccessible
        recording.

        Args:
            source_id: The recording id to move, chosen the same way as when prioritizing.
            position: The 1-based position to move it to.
        """
        self._request_void(
            OperationInfo(service="myassignments", operation="reorder_up_next", is_mutation=True),
            "POST",
            "/my/priority_moves.json",
            json_body=self._compact(source_id=source_id, position=position),
            operation="ReorderUpNext",
            request_options=request_options,
        )


class AsyncMyAssignmentsService(AsyncBaseService):
    async def list_my_assignings_by_project(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the to-dos and cards the current user assigned to other people that
        aren't completed or overdue, grouped by project and list in the same shape
        and order as ListMyAssignmentsByProject.

        An assignment's `children` are the steps on it that the current user
        assigned to other people. A to-do or card listed only for those steps can
        have other assignees, or none, and can be overdue or completed itself.

        **A project can repeat.** Basecamp cuts pages by assignments, not by
        projects, so a page can end inside a project, or inside one of its lists.
        The next page then starts with the same project `id` (and the same list
        `id`), holding the rest. Reading every page returns those entries as they
        came: merge projects by `id`, then each project's lists by `id`. A limit on
        the number of items counts project entries, not assignments.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_assignings_by_project", is_mutation=False),
            "/my/assignings/buckets.json",
            max_items=max_items,
            operation="ListMyAssigningsByProject",
            request_options=request_options,
        )

    async def list_my_assignings_by_project_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the to-dos and cards the current user assigned to other people that
        aren't completed or overdue, grouped by project and list in the same shape
        and order as ListMyAssignmentsByProject.

        Single-page read of ``list_my_assignings_by_project``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page.

        An assignment's `children` are the steps on it that the current user
        assigned to other people. A to-do or card listed only for those steps can
        have other assignees, or none, and can be overdue or completed itself.

        **A project can repeat.** Basecamp cuts pages by assignments, not by
        projects, so a page can end inside a project, or inside one of its lists.
        The next page then starts with the same project `id` (and the same list
        `id`), holding the rest. Reading every page returns those entries as they
        came: merge projects by `id`, then each project's lists by `id`. A limit on
        the number of items counts project entries, not assignments.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="myassignments", operation="list_my_assignings_by_project", is_mutation=False),
            "/my/assignings/buckets.json",
            continuation=continuation,
            operation="ListMyAssigningsByProject",
            request_options=request_options,
        )

    async def list_my_completed_assignings(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the completed to-dos, cards and steps the current user assigned to
        other people, most recently completed first (paginated). Archived and
        trashed recordings are excluded. `children` is always empty.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_completed_assignings", is_mutation=False),
            "/my/assignings/completed.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListMyCompletedAssignings",
            request_options=request_options,
        )

    async def list_my_completed_assignings_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the completed to-dos, cards and steps the current user assigned to
        other people, most recently completed first (paginated). Archived and
        trashed recordings are excluded. `children` is always empty.

        Single-page read of ``list_my_completed_assignings``: sends exactly one request and does not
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
            OperationInfo(service="myassignments", operation="list_my_completed_assignings", is_mutation=False),
            "/my/assignings/completed.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListMyCompletedAssignings",
            request_options=request_options,
        )

    async def list_my_overdue_assignings(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the overdue to-dos, cards and steps the current user assigned to other
        people that aren't completed: oldest due date first, then by project name,
        with the assignments of one list together.

        `children` is always empty: a step is listed on its own, not under its
        to-do or card.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_overdue_assignings", is_mutation=False),
            "/my/assignings/overdue.json",
            max_items=max_items,
            operation="ListMyOverdueAssignings",
            request_options=request_options,
        )

    async def list_my_overdue_assignings_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the overdue to-dos, cards and steps the current user assigned to other
        people that aren't completed: oldest due date first, then by project name,
        with the assignments of one list together.

        Single-page read of ``list_my_overdue_assignings``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page.

        `children` is always empty: a step is listed on its own, not under its
        to-do or card.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="myassignments", operation="list_my_overdue_assignings", is_mutation=False),
            "/my/assignings/overdue.json",
            continuation=continuation,
            operation="ListMyOverdueAssignings",
            request_options=request_options,
        )

    async def get_my_assignments(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current user's active assignments grouped into priorities and non_priorities.
        Card table steps are normalized to their parent card with steps as children.
        This endpoint is not paginated.
        """
        return await self._request(
            OperationInfo(service="myassignments", operation="get_my_assignments", is_mutation=False),
            "GET",
            "/my/assignments.json",
            operation="GetMyAssignments",
            request_options=request_options,
        )

    async def list_my_assignments_by_project(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the current user's active assignments that aren't in Up Next, grouped
        as the My Tasks page groups them: by project, then by list. Projects come
        starred first, then by name; lists and the assignments in them come in their
        position order.

        An assignment's `children` are the current user's own steps on it, for
        to-dos and cards, in their position order. A to-do or card listed only for
        those steps can be assigned to someone else.

        **A project can repeat.** Basecamp cuts pages by assignments, not by
        projects, so a page can end inside a project, or inside one of its lists.
        The next page then starts with the same project `id` (and the same list
        `id`), holding the rest. Reading every page returns those entries as they
        came: merge projects by `id`, then each project's lists by `id`. A limit on
        the number of items counts project entries, not assignments.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_assignments_by_project", is_mutation=False),
            "/my/assignments/buckets.json",
            max_items=max_items,
            operation="ListMyAssignmentsByProject",
            request_options=request_options,
        )

    async def list_my_assignments_by_project_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the current user's active assignments that aren't in Up Next, grouped
        as the My Tasks page groups them: by project, then by list. Projects come
        starred first, then by name; lists and the assignments in them come in their
        position order.

        Single-page read of ``list_my_assignments_by_project``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page.

        An assignment's `children` are the current user's own steps on it, for
        to-dos and cards, in their position order. A to-do or card listed only for
        those steps can be assigned to someone else.

        **A project can repeat.** Basecamp cuts pages by assignments, not by
        projects, so a page can end inside a project, or inside one of its lists.
        The next page then starts with the same project `id` (and the same list
        `id`), holding the rest. Reading every page returns those entries as they
        came: merge projects by `id`, then each project's lists by `id`. A limit on
        the number of items counts project entries, not assignments.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="myassignments", operation="list_my_assignments_by_project", is_mutation=False),
            "/my/assignments/buckets.json",
            continuation=continuation,
            operation="ListMyAssignmentsByProject",
            request_options=request_options,
        )

    async def get_my_completed_assignments(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """Get the current user's completed assignments.
        Archived and trashed recordings are excluded. This operation is not paginated:
        it returns every completed assignment in one array. To read them a page at a
        time, use `ListMyCompletedAssignments`.
        """
        return await self._request_list(
            OperationInfo(service="myassignments", operation="get_my_completed_assignments", is_mutation=False),
            "/my/assignments/completed.json",
            operation="GetMyCompletedAssignments",
            request_options=request_options,
        )

    async def list_my_completed_assignments(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the current user's completed assignments, most recently completed
        first, a page at a time (paginated). `GetMyCompletedAssignments` reads the
        same route and returns everything in one array: without a `page`, Basecamp
        sends the whole list. This operation fixes `page=1` in its request, so
        Basecamp answers with the first page and a `next` link to the one after it.
        Archived and trashed recordings are excluded. An assignment's `children`
        are the steps on it, as in `GetMyCompletedAssignments`.

        A Basecamp that doesn't page this route yet ignores `page` and returns the
        whole list with no `next` link and no total count.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(service="myassignments", operation="list_my_completed_assignments", is_mutation=False),
            "/my/assignments/completed.json?page=1",
            max_items=max_items,
            operation="ListMyCompletedAssignments",
            request_options=request_options,
        )

    async def list_my_completed_assignments_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the current user's completed assignments, most recently completed
        first, a page at a time (paginated). `GetMyCompletedAssignments` reads the
        same route and returns everything in one array: without a `page`, Basecamp
        sends the whole list. This operation fixes `page=1` in its request, so
        Basecamp answers with the first page and a `next` link to the one after it.
        Archived and trashed recordings are excluded. An assignment's `children`
        are the steps on it, as in `GetMyCompletedAssignments`.

        Single-page read of ``list_my_completed_assignments``: sends exactly one request and does
        not follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page.

        A Basecamp that doesn't page this route yet ignores `page` and returns the
        whole list with no `next` link and no total count.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="myassignments", operation="list_my_completed_assignments", is_mutation=False),
            "/my/assignments/completed.json?page=1",
            continuation=continuation,
            operation="ListMyCompletedAssignments",
            request_options=request_options,
        )

    async def get_my_due_assignments(
        self, *, scope: str | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get the current user's assignments filtered by due date scope.
        Defaults to overdue when no scope is provided. This endpoint is not paginated.

        Args:
            scope: Filter by due date range: overdue, due_today, due_tomorrow, due_later_this_week,
                due_next_week, due_later
        """
        return await self._request_list(
            OperationInfo(service="myassignments", operation="get_my_due_assignments", is_mutation=False),
            "/my/assignments/due.json",
            params=self._compact(scope=scope),
            operation="GetMyDueAssignments",
            request_options=request_options,
        )

    async def prioritize_assignment(self, *, id: int, request_options: RequestOptions | None = None) -> None:
        """Add a recording to Up Next — the current user's ordered list of prioritized
        assignments (the priorities returned by GetMyAssignments). Identify the item
        by the recording id that carries the priority; for a card table step
        surfaced under its parent card, that is the entry's priority_recording_id.
        Idempotent: re-prioritizing an already-prioritized recording is a no-op.

        Args:
            id: The recording id to prioritize.
        """
        await self._request_void(
            OperationInfo(service="myassignments", operation="prioritize_assignment", is_mutation=True),
            "POST",
            "/my/priorities.json",
            json_body=self._compact(id=id),
            operation="PrioritizeAssignment",
            request_options=request_options,
        )

    async def deprioritize_assignment(
        self, *, recording_id: int, request_options: RequestOptions | None = None
    ) -> None:
        """Remove a recording from Up Next (returns 204 No Content). Exact-target:
        only the priority carried by the identified recording is cleared, and
        deleting an absent priority is a no-op 204 — so the DELETE is idempotent
        and safe to retry (BC3 #12483). Address a surfaced card table step by its
        priority_recording_id, not its parent card's id.

        Args:
            recording_id: The recording id.
        """
        await self._request_void(
            OperationInfo(
                service="myassignments", operation="deprioritize_assignment", is_mutation=True, resource_id=recording_id
            ),
            "DELETE",
            f"/my/priorities/{recording_id}.json",
            operation="DeprioritizeAssignment",
            request_options=request_options,
        )

    async def reorder_up_next(
        self, *, source_id: int, position: int, request_options: RequestOptions | None = None
    ) -> None:
        """Move an already-prioritized recording to a new 1-based position in Up Next
        (returns 204 No Content). NOT idempotent: a positional move's meaning
        shifts as the list changes, so a retry can land the item somewhere else —
        no retry gating is declared. Errors: 400 for a missing or non-integer
        position, 422 (flat {error} body) for an out-of-range position or an
        unprioritized recording, and a bare bodyless 404 for an inaccessible
        recording.

        Args:
            source_id: The recording id to move, chosen the same way as when prioritizing.
            position: The 1-based position to move it to.
        """
        await self._request_void(
            OperationInfo(service="myassignments", operation="reorder_up_next", is_mutation=True),
            "POST",
            "/my/priority_moves.json",
            json_body=self._compact(source_id=source_id, position=position),
            operation="ReorderUpNext",
            request_options=request_options,
        )
