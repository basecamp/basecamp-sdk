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
        since: str | None = None,
        until: str | None = None,
        project_ids: list[int] | None = None,
        people_ids: list[int] | None = None,
        filter: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get account-wide activity feed (progress report).

        Args:
            date: The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today;
                `page` pages within the day. To read several days, send `since` instead. The server
                reads an unparseable date as today.
            since: The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both
                ends are included in full, from midnight to midnight UTC, and `page` pages across
                the whole range, newest events first. The range can span up to three months; to go
                further back, read one range at a time. The server answers 400 when `since` or
                `until` isn't a real date, when `since` is after `until`, when they're more than
                three months apart, or when either is sent with `date`.
            until: The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today;
                the server answers 400 when it's sent without `since`. New events go at the top of
                the feed, so while you page through a range that includes today, an event can move
                to the next page and show up twice: skip IDs you've already seen, or end the range
                yesterday.
            project_ids: Only events in these projects. When omitted, events from every project the
                caller can access. Projects the caller can't access are left out, so if they can't
                access any of these the response is empty. A filter saved on the web's activity page
                has no effect on the API host, and a request there doesn't change it; JSON requests
                to the web's own host still apply it.
            people_ids: Only events created by these people. When omitted, events by everyone.
                People the caller can't see are left out, so if they can't see any of these the
                response is empty. A filter saved on the web's activity page has no effect on the
                API host, and a request there doesn't change it; JSON requests to the web's own host
                still apply it.
            filter: The mode of the web's activity page:
                everything|people|projects|starred_projects. It doesn't change which events come
                back: `starred_projects` doesn't limit the feed to starred projects, so send their
                IDs in `project_ids[]` instead. The server reads an unrecognised value as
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
                    "since": since,
                    "until": until,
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
        since: str | None = None,
        until: str | None = None,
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
            date: The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today;
                `page` pages within the day. To read several days, send `since` instead. The server
                reads an unparseable date as today.
            since: The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both
                ends are included in full, from midnight to midnight UTC, and `page` pages across
                the whole range, newest events first. The range can span up to three months; to go
                further back, read one range at a time. The server answers 400 when `since` or
                `until` isn't a real date, when `since` is after `until`, when they're more than
                three months apart, or when either is sent with `date`.
            until: The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today;
                the server answers 400 when it's sent without `since`. New events go at the top of
                the feed, so while you page through a range that includes today, an event can move
                to the next page and show up twice: skip IDs you've already seen, or end the range
                yesterday.
            project_ids: Only events in these projects. When omitted, events from every project the
                caller can access. Projects the caller can't access are left out, so if they can't
                access any of these the response is empty. A filter saved on the web's activity page
                has no effect on the API host, and a request there doesn't change it; JSON requests
                to the web's own host still apply it.
            people_ids: Only events created by these people. When omitted, events by everyone.
                People the caller can't see are left out, so if they can't see any of these the
                response is empty. A filter saved on the web's activity page has no effect on the
                API host, and a request there doesn't change it; JSON requests to the web's own host
                still apply it.
            filter: The mode of the web's activity page:
                everything|people|projects|starred_projects. It doesn't change which events come
                back: `starred_projects` doesn't limit the feed to starred projects, so send their
                IDs in `project_ids[]` instead. The server reads an unrecognised value as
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
                    "since": since,
                    "until": until,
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
        since: str | None = None,
        until: str | None = None,
        project_ids: list[int] | None = None,
        people_ids: list[int] | None = None,
        filter: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get account-wide activity feed (progress report).

        Args:
            date: The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today;
                `page` pages within the day. To read several days, send `since` instead. The server
                reads an unparseable date as today.
            since: The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both
                ends are included in full, from midnight to midnight UTC, and `page` pages across
                the whole range, newest events first. The range can span up to three months; to go
                further back, read one range at a time. The server answers 400 when `since` or
                `until` isn't a real date, when `since` is after `until`, when they're more than
                three months apart, or when either is sent with `date`.
            until: The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today;
                the server answers 400 when it's sent without `since`. New events go at the top of
                the feed, so while you page through a range that includes today, an event can move
                to the next page and show up twice: skip IDs you've already seen, or end the range
                yesterday.
            project_ids: Only events in these projects. When omitted, events from every project the
                caller can access. Projects the caller can't access are left out, so if they can't
                access any of these the response is empty. A filter saved on the web's activity page
                has no effect on the API host, and a request there doesn't change it; JSON requests
                to the web's own host still apply it.
            people_ids: Only events created by these people. When omitted, events by everyone.
                People the caller can't see are left out, so if they can't see any of these the
                response is empty. A filter saved on the web's activity page has no effect on the
                API host, and a request there doesn't change it; JSON requests to the web's own host
                still apply it.
            filter: The mode of the web's activity page:
                everything|people|projects|starred_projects. It doesn't change which events come
                back: `starred_projects` doesn't limit the feed to starred projects, so send their
                IDs in `project_ids[]` instead. The server reads an unrecognised value as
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
                    "since": since,
                    "until": until,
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
        since: str | None = None,
        until: str | None = None,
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
            date: The day to read (YYYY-MM-DD), from midnight to midnight UTC. Defaults to today;
                `page` pages within the day. To read several days, send `since` instead. The server
                reads an unparseable date as today.
            since: The first day of a range to read instead of a single `date` (YYYY-MM-DD). Both
                ends are included in full, from midnight to midnight UTC, and `page` pages across
                the whole range, newest events first. The range can span up to three months; to go
                further back, read one range at a time. The server answers 400 when `since` or
                `until` isn't a real date, when `since` is after `until`, when they're more than
                three months apart, or when either is sent with `date`.
            until: The last day of the range that `since` starts (YYYY-MM-DD). Defaults to today;
                the server answers 400 when it's sent without `since`. New events go at the top of
                the feed, so while you page through a range that includes today, an event can move
                to the next page and show up twice: skip IDs you've already seen, or end the range
                yesterday.
            project_ids: Only events in these projects. When omitted, events from every project the
                caller can access. Projects the caller can't access are left out, so if they can't
                access any of these the response is empty. A filter saved on the web's activity page
                has no effect on the API host, and a request there doesn't change it; JSON requests
                to the web's own host still apply it.
            people_ids: Only events created by these people. When omitted, events by everyone.
                People the caller can't see are left out, so if they can't see any of these the
                response is empty. A filter saved on the web's activity page has no effect on the
                API host, and a request there doesn't change it; JSON requests to the web's own host
                still apply it.
            filter: The mode of the web's activity page:
                everything|people|projects|starred_projects. It doesn't change which events come
                back: `starred_projects` doesn't limit the feed to starred projects, so send their
                IDs in `project_ids[]` instead. The server reads an unrecognised value as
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
                    "since": since,
                    "until": until,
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
