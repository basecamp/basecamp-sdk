# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class TimesheetsService(BaseService):
    def for_project(
        self,
        *,
        project_id: int,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get timesheet for a specific project.

        Args:
            project_id: The project id.
            from_: The from.
            to: The to.
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="timesheets", operation="for_project", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/timesheet.json",
            params={
                k: v
                for k, v in {"from": from_, "to": to, "person_id": person_id, "page": page}.items()
                if v is not None
            },
            max_items=max_items,
            operation="GetProjectTimesheet",
            request_options=request_options,
        )

    def for_project_page(
        self,
        *,
        project_id: int,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get timesheet for a specific project.

        Single-page read of ``for_project``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            project_id: The project id.
            from_: The from.
            to: The to.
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
            OperationInfo(service="timesheets", operation="for_project", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/timesheet.json",
            params={
                k: v
                for k, v in {"from": from_, "to": to, "person_id": person_id, "page": page}.items()
                if v is not None
            },
            continuation=continuation,
            operation="GetProjectTimesheet",
            request_options=request_options,
        )

    def for_recording(
        self,
        *,
        recording_id: int,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get timesheet for a specific recording.

        Args:
            recording_id: The recording id.
            from_: The from.
            to: The to.
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="timesheets", operation="for_recording", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/timesheet.json",
            params={
                k: v
                for k, v in {"from": from_, "to": to, "person_id": person_id, "page": page}.items()
                if v is not None
            },
            max_items=max_items,
            operation="GetRecordingTimesheet",
            request_options=request_options,
        )

    def for_recording_page(
        self,
        *,
        recording_id: int,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get timesheet for a specific recording.

        Single-page read of ``for_recording``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            recording_id: The recording id.
            from_: The from.
            to: The to.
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
            OperationInfo(service="timesheets", operation="for_recording", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/timesheet.json",
            params={
                k: v
                for k, v in {"from": from_, "to": to, "person_id": person_id, "page": page}.items()
                if v is not None
            },
            continuation=continuation,
            operation="GetRecordingTimesheet",
            request_options=request_options,
        )

    def create(
        self,
        *,
        recording_id: int,
        date: str,
        hours: str,
        description: str | None = None,
        person_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a timesheet entry on a recording.

        Args:
            recording_id: The recording id.
            date: The date.
            hours: The hours.
            description: The description.
            person_id: The person id.
        """
        return self._request(
            OperationInfo(service="timesheets", operation="create", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/timesheet/entries.json",
            json_body=self._compact(date=date, hours=hours, description=description, person_id=person_id),
            operation="CreateTimesheetEntry",
            request_options=request_options,
        )

    def report(
        self,
        *,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get account-wide timesheet report.

        Args:
            from_: The from.
            to: The to.
            person_id: The person id.
        """
        return self._request_list(
            OperationInfo(service="timesheets", operation="report", is_mutation=False),
            "/reports/timesheet.json",
            params={k: v for k, v in {"from": from_, "to": to, "person_id": person_id}.items() if v is not None},
            operation="GetTimesheetReport",
            request_options=request_options,
        )

    def get(self, *, entry_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single timesheet entry.

        Args:
            entry_id: The entry id.
        """
        return self._request(
            OperationInfo(service="timesheets", operation="get", is_mutation=False, resource_id=entry_id),
            "GET",
            f"/timesheet_entries/{entry_id}.json",
            operation="GetTimesheetEntry",
            request_options=request_options,
        )

    def update(
        self,
        *,
        entry_id: int,
        date: str | None = None,
        hours: str | None = None,
        description: str | None = None,
        person_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update a timesheet entry.

        Args:
            entry_id: The entry id.
            date: The date.
            hours: The hours.
            description: The description.
            person_id: The person id.
        """
        return self._request(
            OperationInfo(service="timesheets", operation="update", is_mutation=True, resource_id=entry_id),
            "PUT",
            f"/timesheet_entries/{entry_id}.json",
            json_body=self._compact(date=date, hours=hours, description=description, person_id=person_id),
            operation="UpdateTimesheetEntry",
            request_options=request_options,
        )

    def destroy(self, *, entry_id: int, request_options: RequestOptions | None = None) -> None:
        """Permanently delete a timesheet entry, which never appears in the trash and cannot be restored; this is the only way to remove one, since bc3 answers 403 to TrashRecording and ArchiveRecording for every timesheet entry, and it answers 403 when the caller may not remove the entry.

        Args:
            entry_id: The entry id.
        """
        self._request_void(
            OperationInfo(service="timesheets", operation="destroy", is_mutation=True, resource_id=entry_id),
            "DELETE",
            f"/timesheet_entries/{entry_id}.json",
            operation="DestroyTimesheetEntry",
            request_options=request_options,
        )


class AsyncTimesheetsService(AsyncBaseService):
    async def for_project(
        self,
        *,
        project_id: int,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get timesheet for a specific project.

        Args:
            project_id: The project id.
            from_: The from.
            to: The to.
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="timesheets", operation="for_project", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/timesheet.json",
            params={
                k: v
                for k, v in {"from": from_, "to": to, "person_id": person_id, "page": page}.items()
                if v is not None
            },
            max_items=max_items,
            operation="GetProjectTimesheet",
            request_options=request_options,
        )

    async def for_project_page(
        self,
        *,
        project_id: int,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get timesheet for a specific project.

        Single-page read of ``for_project``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            project_id: The project id.
            from_: The from.
            to: The to.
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
            OperationInfo(service="timesheets", operation="for_project", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/timesheet.json",
            params={
                k: v
                for k, v in {"from": from_, "to": to, "person_id": person_id, "page": page}.items()
                if v is not None
            },
            continuation=continuation,
            operation="GetProjectTimesheet",
            request_options=request_options,
        )

    async def for_recording(
        self,
        *,
        recording_id: int,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get timesheet for a specific recording.

        Args:
            recording_id: The recording id.
            from_: The from.
            to: The to.
            person_id: The person id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="timesheets", operation="for_recording", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/timesheet.json",
            params={
                k: v
                for k, v in {"from": from_, "to": to, "person_id": person_id, "page": page}.items()
                if v is not None
            },
            max_items=max_items,
            operation="GetRecordingTimesheet",
            request_options=request_options,
        )

    async def for_recording_page(
        self,
        *,
        recording_id: int,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Get timesheet for a specific recording.

        Single-page read of ``for_recording``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            recording_id: The recording id.
            from_: The from.
            to: The to.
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
            OperationInfo(service="timesheets", operation="for_recording", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/timesheet.json",
            params={
                k: v
                for k, v in {"from": from_, "to": to, "person_id": person_id, "page": page}.items()
                if v is not None
            },
            continuation=continuation,
            operation="GetRecordingTimesheet",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        recording_id: int,
        date: str,
        hours: str,
        description: str | None = None,
        person_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a timesheet entry on a recording.

        Args:
            recording_id: The recording id.
            date: The date.
            hours: The hours.
            description: The description.
            person_id: The person id.
        """
        return await self._request(
            OperationInfo(service="timesheets", operation="create", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/timesheet/entries.json",
            json_body=self._compact(date=date, hours=hours, description=description, person_id=person_id),
            operation="CreateTimesheetEntry",
            request_options=request_options,
        )

    async def report(
        self,
        *,
        from_: str | None = None,
        to: str | None = None,
        person_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Get account-wide timesheet report.

        Args:
            from_: The from.
            to: The to.
            person_id: The person id.
        """
        return await self._request_list(
            OperationInfo(service="timesheets", operation="report", is_mutation=False),
            "/reports/timesheet.json",
            params={k: v for k, v in {"from": from_, "to": to, "person_id": person_id}.items() if v is not None},
            operation="GetTimesheetReport",
            request_options=request_options,
        )

    async def get(self, *, entry_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single timesheet entry.

        Args:
            entry_id: The entry id.
        """
        return await self._request(
            OperationInfo(service="timesheets", operation="get", is_mutation=False, resource_id=entry_id),
            "GET",
            f"/timesheet_entries/{entry_id}.json",
            operation="GetTimesheetEntry",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        entry_id: int,
        date: str | None = None,
        hours: str | None = None,
        description: str | None = None,
        person_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update a timesheet entry.

        Args:
            entry_id: The entry id.
            date: The date.
            hours: The hours.
            description: The description.
            person_id: The person id.
        """
        return await self._request(
            OperationInfo(service="timesheets", operation="update", is_mutation=True, resource_id=entry_id),
            "PUT",
            f"/timesheet_entries/{entry_id}.json",
            json_body=self._compact(date=date, hours=hours, description=description, person_id=person_id),
            operation="UpdateTimesheetEntry",
            request_options=request_options,
        )

    async def destroy(self, *, entry_id: int, request_options: RequestOptions | None = None) -> None:
        """Permanently delete a timesheet entry, which never appears in the trash and cannot be restored; this is the only way to remove one, since bc3 answers 403 to TrashRecording and ArchiveRecording for every timesheet entry, and it answers 403 when the caller may not remove the entry.

        Args:
            entry_id: The entry id.
        """
        await self._request_void(
            OperationInfo(service="timesheets", operation="destroy", is_mutation=True, resource_id=entry_id),
            "DELETE",
            f"/timesheet_entries/{entry_id}.json",
            operation="DestroyTimesheetEntry",
            request_options=request_options,
        )
