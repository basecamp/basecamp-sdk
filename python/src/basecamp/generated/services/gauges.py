# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class GaugesService(BaseService):
    def get_gauge_needle(self, *, needle_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a gauge needle by ID.

        Args:
            needle_id: The needle id.
        """
        return self._request(
            OperationInfo(service="gauges", operation="get_gauge_needle", is_mutation=False, resource_id=needle_id),
            "GET",
            f"/gauge_needles/{needle_id}.json",
            operation="GetGaugeNeedle",
            request_options=request_options,
        )

    def update_gauge_needle(
        self, *, needle_id: int, gauge_needle: dict, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update a gauge needle's description. Position and color are immutable.

        Args:
            needle_id: The needle id.
            gauge_needle: The gauge needle.
        """
        return self._request(
            OperationInfo(service="gauges", operation="update_gauge_needle", is_mutation=True, resource_id=needle_id),
            "PUT",
            f"/gauge_needles/{needle_id}.json",
            json_body=self._compact(gauge_needle=gauge_needle),
            operation="UpdateGaugeNeedle",
            request_options=request_options,
        )

    def destroy_gauge_needle(self, *, needle_id: int, request_options: RequestOptions | None = None) -> None:
        """Destroy a gauge needle.

        Args:
            needle_id: The needle id.
        """
        self._request_void(
            OperationInfo(service="gauges", operation="destroy_gauge_needle", is_mutation=True, resource_id=needle_id),
            "DELETE",
            f"/gauge_needles/{needle_id}.json",
            operation="DestroyGaugeNeedle",
            request_options=request_options,
        )

    def toggle_gauge(self, *, project_id: int, gauge: dict, request_options: RequestOptions | None = None) -> None:
        """Enable or disable the gauge for a project. Only project admins can toggle gauges.

        Args:
            project_id: The project id.
            gauge: The gauge.
        """
        self._request_void(
            OperationInfo(service="gauges", operation="toggle_gauge", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/gauge.json",
            json_body=self._compact(gauge=gauge),
            operation="ToggleGauge",
            request_options=request_options,
        )

    def list_gauge_needles(
        self,
        *,
        project_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List gauge needles for a project, ordered newest first.

        Args:
            project_id: The project id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="gauges", operation="list_gauge_needles", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/gauge/needles.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListGaugeNeedles",
            request_options=request_options,
        )

    def list_gauge_needles_page(
        self,
        *,
        project_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List gauge needles for a project, ordered newest first.

        Single-page read of ``list_gauge_needles``: sends exactly one request and does not follow
        the Link header. The result's ``next`` is the continuation for the following page (SPEC
        section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page``
        given here are ignored and the continuation's own query is used. None or an empty string
        reads the first page, where a positive ``page`` starts the reads.

        Args:
            project_id: The project id.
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
            OperationInfo(service="gauges", operation="list_gauge_needles", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/gauge/needles.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListGaugeNeedles",
            request_options=request_options,
        )

    def create_gauge_needle(
        self,
        *,
        project_id: int,
        gauge_needle: dict,
        notify: str | None = None,
        subscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a gauge needle (progress update) for a project.

        Args:
            project_id: The project id.
            gauge_needle: The gauge needle.
            notify: Who to notify: "everyone", "default" (the project's existing subscribers), or
                "custom" (the people in `subscriptions`). Omit for nobody: bc3 defaults `notify` to
                "custom", which with no `subscriptions` notifies no one, and any unrecognized value
                (`Subscribers#find_subscribers` accepts exactly these three) falls through to nobody
                as well.
            subscriptions: Array of people IDs to notify (only used when notify is "custom")
        """
        return self._request(
            OperationInfo(service="gauges", operation="create_gauge_needle", is_mutation=True, project_id=project_id),
            "POST",
            f"/projects/{project_id}/gauge/needles.json",
            json_body=self._compact(gauge_needle=gauge_needle, notify=notify, subscriptions=subscriptions),
            operation="CreateGaugeNeedle",
            request_options=request_options,
        )

    def list_gauges(
        self,
        *,
        bucket_ids: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List gauges across all projects the authenticated user has access to.
        Gauges are sorted by risk level (red, yellow, green), then alphabetically.

        Args:
            bucket_ids: Comma-separated list of project IDs. When provided, results are returned in
                the order specified instead of by risk level.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="gauges", operation="list_gauges", is_mutation=False),
            "/reports/gauges.json",
            params=self._compact(bucket_ids=bucket_ids, page=page),
            max_items=max_items,
            operation="ListGauges",
            request_options=request_options,
        )

    def list_gauges_page(
        self,
        *,
        bucket_ids: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List gauges across all projects the authenticated user has access to.
        Gauges are sorted by risk level (red, yellow, green), then alphabetically.

        Single-page read of ``list_gauges``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            bucket_ids: Comma-separated list of project IDs. When provided, results are returned in
                the order specified instead of by risk level.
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
            OperationInfo(service="gauges", operation="list_gauges", is_mutation=False),
            "/reports/gauges.json",
            params=self._compact(bucket_ids=bucket_ids, page=page),
            continuation=continuation,
            operation="ListGauges",
            request_options=request_options,
        )


class AsyncGaugesService(AsyncBaseService):
    async def get_gauge_needle(
        self, *, needle_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a gauge needle by ID.

        Args:
            needle_id: The needle id.
        """
        return await self._request(
            OperationInfo(service="gauges", operation="get_gauge_needle", is_mutation=False, resource_id=needle_id),
            "GET",
            f"/gauge_needles/{needle_id}.json",
            operation="GetGaugeNeedle",
            request_options=request_options,
        )

    async def update_gauge_needle(
        self, *, needle_id: int, gauge_needle: dict, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update a gauge needle's description. Position and color are immutable.

        Args:
            needle_id: The needle id.
            gauge_needle: The gauge needle.
        """
        return await self._request(
            OperationInfo(service="gauges", operation="update_gauge_needle", is_mutation=True, resource_id=needle_id),
            "PUT",
            f"/gauge_needles/{needle_id}.json",
            json_body=self._compact(gauge_needle=gauge_needle),
            operation="UpdateGaugeNeedle",
            request_options=request_options,
        )

    async def destroy_gauge_needle(self, *, needle_id: int, request_options: RequestOptions | None = None) -> None:
        """Destroy a gauge needle.

        Args:
            needle_id: The needle id.
        """
        await self._request_void(
            OperationInfo(service="gauges", operation="destroy_gauge_needle", is_mutation=True, resource_id=needle_id),
            "DELETE",
            f"/gauge_needles/{needle_id}.json",
            operation="DestroyGaugeNeedle",
            request_options=request_options,
        )

    async def toggle_gauge(
        self, *, project_id: int, gauge: dict, request_options: RequestOptions | None = None
    ) -> None:
        """Enable or disable the gauge for a project. Only project admins can toggle gauges.

        Args:
            project_id: The project id.
            gauge: The gauge.
        """
        await self._request_void(
            OperationInfo(service="gauges", operation="toggle_gauge", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/gauge.json",
            json_body=self._compact(gauge=gauge),
            operation="ToggleGauge",
            request_options=request_options,
        )

    async def list_gauge_needles(
        self,
        *,
        project_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List gauge needles for a project, ordered newest first.

        Args:
            project_id: The project id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="gauges", operation="list_gauge_needles", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/gauge/needles.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListGaugeNeedles",
            request_options=request_options,
        )

    async def list_gauge_needles_page(
        self,
        *,
        project_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List gauge needles for a project, ordered newest first.

        Single-page read of ``list_gauge_needles``: sends exactly one request and does not follow
        the Link header. The result's ``next`` is the continuation for the following page (SPEC
        section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page``
        given here are ignored and the continuation's own query is used. None or an empty string
        reads the first page, where a positive ``page`` starts the reads.

        Args:
            project_id: The project id.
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
            OperationInfo(service="gauges", operation="list_gauge_needles", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/gauge/needles.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListGaugeNeedles",
            request_options=request_options,
        )

    async def create_gauge_needle(
        self,
        *,
        project_id: int,
        gauge_needle: dict,
        notify: str | None = None,
        subscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a gauge needle (progress update) for a project.

        Args:
            project_id: The project id.
            gauge_needle: The gauge needle.
            notify: Who to notify: "everyone", "default" (the project's existing subscribers), or
                "custom" (the people in `subscriptions`). Omit for nobody: bc3 defaults `notify` to
                "custom", which with no `subscriptions` notifies no one, and any unrecognized value
                (`Subscribers#find_subscribers` accepts exactly these three) falls through to nobody
                as well.
            subscriptions: Array of people IDs to notify (only used when notify is "custom")
        """
        return await self._request(
            OperationInfo(service="gauges", operation="create_gauge_needle", is_mutation=True, project_id=project_id),
            "POST",
            f"/projects/{project_id}/gauge/needles.json",
            json_body=self._compact(gauge_needle=gauge_needle, notify=notify, subscriptions=subscriptions),
            operation="CreateGaugeNeedle",
            request_options=request_options,
        )

    async def list_gauges(
        self,
        *,
        bucket_ids: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List gauges across all projects the authenticated user has access to.
        Gauges are sorted by risk level (red, yellow, green), then alphabetically.

        Args:
            bucket_ids: Comma-separated list of project IDs. When provided, results are returned in
                the order specified instead of by risk level.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="gauges", operation="list_gauges", is_mutation=False),
            "/reports/gauges.json",
            params=self._compact(bucket_ids=bucket_ids, page=page),
            max_items=max_items,
            operation="ListGauges",
            request_options=request_options,
        )

    async def list_gauges_page(
        self,
        *,
        bucket_ids: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List gauges across all projects the authenticated user has access to.
        Gauges are sorted by risk level (red, yellow, green), then alphabetically.

        Single-page read of ``list_gauges``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            bucket_ids: Comma-separated list of project IDs. When provided, results are returned in
                the order specified instead of by risk level.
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
            OperationInfo(service="gauges", operation="list_gauges", is_mutation=False),
            "/reports/gauges.json",
            params=self._compact(bucket_ids=bucket_ids, page=page),
            continuation=continuation,
            operation="ListGauges",
            request_options=request_options,
        )
