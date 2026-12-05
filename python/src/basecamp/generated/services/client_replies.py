# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class ClientRepliesService(BaseService):
    def list(
        self,
        *,
        bucket_id: int,
        recording_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all client replies for a recording (correspondence or approval).

        Args:
            bucket_id: The bucket id.
            recording_id: The recording id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(
                service="clientreplies",
                operation="list",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=recording_id,
            ),
            f"/buckets/{bucket_id}/client/recordings/{recording_id}/replies.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListClientReplies",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        bucket_id: int,
        recording_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all client replies for a recording (correspondence or approval).

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            bucket_id: The bucket id.
            recording_id: The recording id.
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
                service="clientreplies",
                operation="list",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=recording_id,
            ),
            f"/buckets/{bucket_id}/client/recordings/{recording_id}/replies.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListClientReplies",
            request_options=request_options,
        )

    def get(
        self, *, bucket_id: int, recording_id: int, reply_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a single client reply by id.

        Args:
            bucket_id: The bucket id.
            recording_id: The recording id.
            reply_id: The reply id.
        """
        return self._request(
            OperationInfo(
                service="clientreplies", operation="get", is_mutation=False, project_id=bucket_id, resource_id=reply_id
            ),
            "GET",
            f"/buckets/{bucket_id}/client/recordings/{recording_id}/replies/{reply_id}.json",
            operation="GetClientReply",
            request_options=request_options,
        )


class AsyncClientRepliesService(AsyncBaseService):
    async def list(
        self,
        *,
        bucket_id: int,
        recording_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all client replies for a recording (correspondence or approval).

        Args:
            bucket_id: The bucket id.
            recording_id: The recording id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(
                service="clientreplies",
                operation="list",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=recording_id,
            ),
            f"/buckets/{bucket_id}/client/recordings/{recording_id}/replies.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListClientReplies",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        bucket_id: int,
        recording_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all client replies for a recording (correspondence or approval).

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            bucket_id: The bucket id.
            recording_id: The recording id.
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
                service="clientreplies",
                operation="list",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=recording_id,
            ),
            f"/buckets/{bucket_id}/client/recordings/{recording_id}/replies.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListClientReplies",
            request_options=request_options,
        )

    async def get(
        self, *, bucket_id: int, recording_id: int, reply_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a single client reply by id.

        Args:
            bucket_id: The bucket id.
            recording_id: The recording id.
            reply_id: The reply id.
        """
        return await self._request(
            OperationInfo(
                service="clientreplies", operation="get", is_mutation=False, project_id=bucket_id, resource_id=reply_id
            ),
            "GET",
            f"/buckets/{bucket_id}/client/recordings/{recording_id}/replies/{reply_id}.json",
            operation="GetClientReply",
            request_options=request_options,
        )
