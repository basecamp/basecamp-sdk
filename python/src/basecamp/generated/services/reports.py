# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class ReportsService(BaseService):
    def get_my_upcoming_schedule(
        self,
        *,
        window_starts_on: str,
        window_ends_on: str,
        time_zone: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get the current user's own upcoming schedule: the same report as
        GetUpcomingSchedule, scoped to what is on the current person's calendar
        (BC3's `Recording::Scheduled.for_person`) rather than to every active
        project they are on. Both window bounds are required; an omitted or
        malformed one answers `400 Bad Request`. The response has the same three
        arrays, in the same shapes, as GetUpcomingSchedule.

        Args:
            window_starts_on: Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3
                answers 400 without it.
            window_ends_on: Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers
                400 without it.
            time_zone: IANA zone name (`America/Los_Angeles`) whose midnights bound the window for
                timed entries and occurrences; UTC when absent or empty, 400 when unknown.
        """
        return self._request(
            OperationInfo(service="reports", operation="get_my_upcoming_schedule", is_mutation=False),
            "GET",
            "/my/schedules/upcoming.json",
            params=self._compact(window_starts_on=window_starts_on, window_ends_on=window_ends_on, time_zone=time_zone),
            operation="GetMyUpcomingSchedule",
            request_options=request_options,
        )

    def progress(
        self,
        *,
        date: str | None = None,
        project_ids: list[int] | None = None,
        people_ids: list[int] | None = None,
        filter: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get account-wide activity feed (progress report).

        Args:
            date: The day to read (YYYY-MM-DD). The feed serves one day per request and defaults to
                today, so step this back a day at a time to read history; `page` pages within the
                day. The server reads an unparseable date as today.
            project_ids: Only events in these projects. When omitted, the server applies the project
                filter the caller last saved in the web's activity view, not "all projects". If none
                of the IDs is a project the caller can access, the response is empty and the server
                clears that saved filter, so send only IDs the API just returned. A saved "Starred
                projects" view makes the server ignore this list unless `filter=everything` is sent.
            people_ids: Only events created by these people. When omitted, the server applies the
                people filter the caller last saved in the web's activity view, not "everyone". If
                none of the IDs is a person the caller can see, the response is empty and the server
                clears that saved filter, so send only IDs the API just returned.
            filter: The feed's mode: everything|people|projects|starred_projects. Overrides the mode
                of the caller's saved web activity view for this request only; nothing is saved.
                When omitted the saved mode applies, and a saved `starred_projects` mode limits the
                feed to the caller's starred projects and makes the server ignore `project_ids[]`.
                Send `everything` to read every project the caller can access, still narrowed by any
                ID list sent, and by the saved list for one omitted. Only `starred_projects` changes
                the result; the other three read alike. The server reads an unrecognised value as
                `everything`.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="reports", operation="progress", is_mutation=False),
            "/reports/progress.json",
            params={
                k: v
                for k, v in {
                    "date": date,
                    "project_ids[]": project_ids,
                    "people_ids[]": people_ids,
                    "filter": filter,
                    "page": page,
                }.items()
                if v is not None
            },
            max_items=max_items,
            operation="GetProgressReport",
            request_options=request_options,
        )

    def progress_page(
        self,
        *,
        date: str | None = None,
        project_ids: list[int] | None = None,
        people_ids: list[int] | None = None,
        filter: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get account-wide activity feed (progress report).

        Single-page read of ``progress``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            date: The day to read (YYYY-MM-DD). The feed serves one day per request and defaults to
                today, so step this back a day at a time to read history; `page` pages within the
                day. The server reads an unparseable date as today.
            project_ids: Only events in these projects. When omitted, the server applies the project
                filter the caller last saved in the web's activity view, not "all projects". If none
                of the IDs is a project the caller can access, the response is empty and the server
                clears that saved filter, so send only IDs the API just returned. A saved "Starred
                projects" view makes the server ignore this list unless `filter=everything` is sent.
            people_ids: Only events created by these people. When omitted, the server applies the
                people filter the caller last saved in the web's activity view, not "everyone". If
                none of the IDs is a person the caller can see, the response is empty and the server
                clears that saved filter, so send only IDs the API just returned.
            filter: The feed's mode: everything|people|projects|starred_projects. Overrides the mode
                of the caller's saved web activity view for this request only; nothing is saved.
                When omitted the saved mode applies, and a saved `starred_projects` mode limits the
                feed to the caller's starred projects and makes the server ignore `project_ids[]`.
                Send `everything` to read every project the caller can access, still narrowed by any
                ID list sent, and by the saved list for one omitted. Only `starred_projects` changes
                the result; the other three read alike. The server reads an unrecognised value as
                `everything`.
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
            OperationInfo(service="reports", operation="progress", is_mutation=False),
            "/reports/progress.json",
            params={
                k: v
                for k, v in {
                    "date": date,
                    "project_ids[]": project_ids,
                    "people_ids[]": people_ids,
                    "filter": filter,
                    "page": page,
                }.items()
                if v is not None
            },
            continuation=continuation,
            operation="GetProgressReport",
            request_options=request_options,
        )

    def upcoming(
        self,
        *,
        window_starts_on: str,
        window_ends_on: str,
        time_zone: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get upcoming schedule entries and assignable items within a date window.
        This endpoint is preserved as the canonical API path on BC5;
        the BC5 `/calendar` web view is HTML-only.

        The three arrays carry the report's own reduced projections —
        UpcomingScheduleEntry and UpcomingAssignable — not the shared ScheduleEntry
        and Todo/Card shapes. BC3 renders this report through
        `app/views/api/schedules/calendar/_entry.json.jbuilder` and
        `_assignable.json.jbuilder`, which emit a narrower key set than the
        per-resource partials, plus keys those partials never emit. See
        UpcomingScheduleEntry for the full accounting.

        Args:
            window_starts_on: Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3
                answers 400 without it.
            window_ends_on: Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers
                400 without it.
            time_zone: IANA zone name (`America/Los_Angeles`) whose midnights bound the window for
                timed entries and occurrences; UTC when absent or empty, 400 when unknown.
        """
        return self._request(
            OperationInfo(service="reports", operation="upcoming", is_mutation=False),
            "GET",
            "/reports/schedules/upcoming.json",
            params=self._compact(window_starts_on=window_starts_on, window_ends_on=window_ends_on, time_zone=time_zone),
            operation="GetUpcomingSchedule",
            request_options=request_options,
        )

    def assigned(
        self, *, person_id: int, group_by: str | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get todos assigned to a specific person.

        Args:
            person_id: The person id.
            group_by: Group by "bucket" or "date"
        """
        return self._request(
            OperationInfo(service="reports", operation="assigned", is_mutation=False, resource_id=person_id),
            "GET",
            f"/reports/todos/assigned/{person_id}.json",
            params=self._compact(group_by=group_by),
            operation="GetAssignedTodos",
            request_options=request_options,
        )

    def overdue(self, *, page: int | None = None, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get one page of overdue todos grouped by lateness, latest first.

        Pages hold 15, 30, 50, then 100 to-dos, and each page fills the same four
        groups with only its own to-dos, so a group can continue onto the next
        page. A `Link: rel="next"` header names the next page and `X-Total-Count`
        the total. This operation is not auto-paginated in any SDK: the response
        is an object of four arrays, which no pagination key can name.

        Args:
            page: Page number for paginating through results. Defaults to 1. This operation is not
                auto-paginated in any SDK, so a page is returned as asked for and later pages are
                not followed.
        """
        return self._request(
            OperationInfo(service="reports", operation="overdue", is_mutation=False),
            "GET",
            "/reports/todos/overdue.json",
            params=self._compact(page=page),
            operation="GetOverdueTodos",
            request_options=request_options,
        )

    def person_progress(
        self,
        *,
        person_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get a person's activity timeline.

        Args:
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated_wrapped(
            OperationInfo(service="reports", operation="person_progress", is_mutation=False, resource_id=person_id),
            f"/reports/users/progress/{person_id}.json",
            "events",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetPersonProgress",
            request_options=request_options,
        )

    def person_progress_page(
        self,
        *,
        person_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get a person's activity timeline.

        Single-page read of ``person_progress``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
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
        return self._request_page_wrapped(
            OperationInfo(service="reports", operation="person_progress", is_mutation=False, resource_id=person_id),
            f"/reports/users/progress/{person_id}.json",
            "events",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetPersonProgress",
            request_options=request_options,
        )


class AsyncReportsService(AsyncBaseService):
    async def get_my_upcoming_schedule(
        self,
        *,
        window_starts_on: str,
        window_ends_on: str,
        time_zone: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get the current user's own upcoming schedule: the same report as
        GetUpcomingSchedule, scoped to what is on the current person's calendar
        (BC3's `Recording::Scheduled.for_person`) rather than to every active
        project they are on. Both window bounds are required; an omitted or
        malformed one answers `400 Bad Request`. The response has the same three
        arrays, in the same shapes, as GetUpcomingSchedule.

        Args:
            window_starts_on: Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3
                answers 400 without it.
            window_ends_on: Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers
                400 without it.
            time_zone: IANA zone name (`America/Los_Angeles`) whose midnights bound the window for
                timed entries and occurrences; UTC when absent or empty, 400 when unknown.
        """
        return await self._request(
            OperationInfo(service="reports", operation="get_my_upcoming_schedule", is_mutation=False),
            "GET",
            "/my/schedules/upcoming.json",
            params=self._compact(window_starts_on=window_starts_on, window_ends_on=window_ends_on, time_zone=time_zone),
            operation="GetMyUpcomingSchedule",
            request_options=request_options,
        )

    async def progress(
        self,
        *,
        date: str | None = None,
        project_ids: list[int] | None = None,
        people_ids: list[int] | None = None,
        filter: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get account-wide activity feed (progress report).

        Args:
            date: The day to read (YYYY-MM-DD). The feed serves one day per request and defaults to
                today, so step this back a day at a time to read history; `page` pages within the
                day. The server reads an unparseable date as today.
            project_ids: Only events in these projects. When omitted, the server applies the project
                filter the caller last saved in the web's activity view, not "all projects". If none
                of the IDs is a project the caller can access, the response is empty and the server
                clears that saved filter, so send only IDs the API just returned. A saved "Starred
                projects" view makes the server ignore this list unless `filter=everything` is sent.
            people_ids: Only events created by these people. When omitted, the server applies the
                people filter the caller last saved in the web's activity view, not "everyone". If
                none of the IDs is a person the caller can see, the response is empty and the server
                clears that saved filter, so send only IDs the API just returned.
            filter: The feed's mode: everything|people|projects|starred_projects. Overrides the mode
                of the caller's saved web activity view for this request only; nothing is saved.
                When omitted the saved mode applies, and a saved `starred_projects` mode limits the
                feed to the caller's starred projects and makes the server ignore `project_ids[]`.
                Send `everything` to read every project the caller can access, still narrowed by any
                ID list sent, and by the saved list for one omitted. Only `starred_projects` changes
                the result; the other three read alike. The server reads an unrecognised value as
                `everything`.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="reports", operation="progress", is_mutation=False),
            "/reports/progress.json",
            params={
                k: v
                for k, v in {
                    "date": date,
                    "project_ids[]": project_ids,
                    "people_ids[]": people_ids,
                    "filter": filter,
                    "page": page,
                }.items()
                if v is not None
            },
            max_items=max_items,
            operation="GetProgressReport",
            request_options=request_options,
        )

    async def progress_page(
        self,
        *,
        date: str | None = None,
        project_ids: list[int] | None = None,
        people_ids: list[int] | None = None,
        filter: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get account-wide activity feed (progress report).

        Single-page read of ``progress``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            date: The day to read (YYYY-MM-DD). The feed serves one day per request and defaults to
                today, so step this back a day at a time to read history; `page` pages within the
                day. The server reads an unparseable date as today.
            project_ids: Only events in these projects. When omitted, the server applies the project
                filter the caller last saved in the web's activity view, not "all projects". If none
                of the IDs is a project the caller can access, the response is empty and the server
                clears that saved filter, so send only IDs the API just returned. A saved "Starred
                projects" view makes the server ignore this list unless `filter=everything` is sent.
            people_ids: Only events created by these people. When omitted, the server applies the
                people filter the caller last saved in the web's activity view, not "everyone". If
                none of the IDs is a person the caller can see, the response is empty and the server
                clears that saved filter, so send only IDs the API just returned.
            filter: The feed's mode: everything|people|projects|starred_projects. Overrides the mode
                of the caller's saved web activity view for this request only; nothing is saved.
                When omitted the saved mode applies, and a saved `starred_projects` mode limits the
                feed to the caller's starred projects and makes the server ignore `project_ids[]`.
                Send `everything` to read every project the caller can access, still narrowed by any
                ID list sent, and by the saved list for one omitted. Only `starred_projects` changes
                the result; the other three read alike. The server reads an unrecognised value as
                `everything`.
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
            OperationInfo(service="reports", operation="progress", is_mutation=False),
            "/reports/progress.json",
            params={
                k: v
                for k, v in {
                    "date": date,
                    "project_ids[]": project_ids,
                    "people_ids[]": people_ids,
                    "filter": filter,
                    "page": page,
                }.items()
                if v is not None
            },
            continuation=continuation,
            operation="GetProgressReport",
            request_options=request_options,
        )

    async def upcoming(
        self,
        *,
        window_starts_on: str,
        window_ends_on: str,
        time_zone: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get upcoming schedule entries and assignable items within a date window.
        This endpoint is preserved as the canonical API path on BC5;
        the BC5 `/calendar` web view is HTML-only.

        The three arrays carry the report's own reduced projections —
        UpcomingScheduleEntry and UpcomingAssignable — not the shared ScheduleEntry
        and Todo/Card shapes. BC3 renders this report through
        `app/views/api/schedules/calendar/_entry.json.jbuilder` and
        `_assignable.json.jbuilder`, which emit a narrower key set than the
        per-resource partials, plus keys those partials never emit. See
        UpcomingScheduleEntry for the full accounting.

        Args:
            window_starts_on: Inclusive first day of the window, `YYYY-MM-DD`. Required — BC3
                answers 400 without it.
            window_ends_on: Inclusive last day of the window, `YYYY-MM-DD`. Required — BC3 answers
                400 without it.
            time_zone: IANA zone name (`America/Los_Angeles`) whose midnights bound the window for
                timed entries and occurrences; UTC when absent or empty, 400 when unknown.
        """
        return await self._request(
            OperationInfo(service="reports", operation="upcoming", is_mutation=False),
            "GET",
            "/reports/schedules/upcoming.json",
            params=self._compact(window_starts_on=window_starts_on, window_ends_on=window_ends_on, time_zone=time_zone),
            operation="GetUpcomingSchedule",
            request_options=request_options,
        )

    async def assigned(
        self, *, person_id: int, group_by: str | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get todos assigned to a specific person.

        Args:
            person_id: The person id.
            group_by: Group by "bucket" or "date"
        """
        return await self._request(
            OperationInfo(service="reports", operation="assigned", is_mutation=False, resource_id=person_id),
            "GET",
            f"/reports/todos/assigned/{person_id}.json",
            params=self._compact(group_by=group_by),
            operation="GetAssignedTodos",
            request_options=request_options,
        )

    async def overdue(
        self, *, page: int | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get one page of overdue todos grouped by lateness, latest first.

        Pages hold 15, 30, 50, then 100 to-dos, and each page fills the same four
        groups with only its own to-dos, so a group can continue onto the next
        page. A `Link: rel="next"` header names the next page and `X-Total-Count`
        the total. This operation is not auto-paginated in any SDK: the response
        is an object of four arrays, which no pagination key can name.

        Args:
            page: Page number for paginating through results. Defaults to 1. This operation is not
                auto-paginated in any SDK, so a page is returned as asked for and later pages are
                not followed.
        """
        return await self._request(
            OperationInfo(service="reports", operation="overdue", is_mutation=False),
            "GET",
            "/reports/todos/overdue.json",
            params=self._compact(page=page),
            operation="GetOverdueTodos",
            request_options=request_options,
        )

    async def person_progress(
        self,
        *,
        person_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get a person's activity timeline.

        Args:
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated_wrapped(
            OperationInfo(service="reports", operation="person_progress", is_mutation=False, resource_id=person_id),
            f"/reports/users/progress/{person_id}.json",
            "events",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetPersonProgress",
            request_options=request_options,
        )

    async def person_progress_page(
        self,
        *,
        person_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get a person's activity timeline.

        Single-page read of ``person_progress``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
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
        return await self._request_page_wrapped(
            OperationInfo(service="reports", operation="person_progress", is_mutation=False, resource_id=person_id),
            f"/reports/users/progress/{person_id}.json",
            "events",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetPersonProgress",
            request_options=request_options,
        )
