# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class ForwardsService(BaseService):
    def get(self, *, forward_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a forward by ID.

        Args:
            forward_id: The forward id.
        """
        return self._request(
            OperationInfo(service="forwards", operation="get", is_mutation=False, resource_id=forward_id),
            "GET",
            f"/inbox_forwards/{forward_id}.json",
            operation="GetForward",
            request_options=request_options,
        )

    def list_replies(
        self,
        *,
        forward_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all replies to a forward.

        Args:
            forward_id: The forward id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="forwards", operation="list_replies", is_mutation=False, resource_id=forward_id),
            f"/inbox_forwards/{forward_id}/replies.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListForwardReplies",
            request_options=request_options,
        )

    def list_replies_page(
        self,
        *,
        forward_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all replies to a forward.

        Single-page read of ``list_replies``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            forward_id: The forward id.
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
            OperationInfo(service="forwards", operation="list_replies", is_mutation=False, resource_id=forward_id),
            f"/inbox_forwards/{forward_id}/replies.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListForwardReplies",
            request_options=request_options,
        )

    def get_reply(
        self, *, forward_id: int, reply_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a forward reply by ID.

        Args:
            forward_id: The forward id.
            reply_id: The reply id.
        """
        return self._request(
            OperationInfo(service="forwards", operation="get_reply", is_mutation=False, resource_id=reply_id),
            "GET",
            f"/inbox_forwards/{forward_id}/replies/{reply_id}.json",
            operation="GetForwardReply",
            request_options=request_options,
        )

    def get_inbox(self, *, inbox_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get an inbox by ID.

        Args:
            inbox_id: The inbox id.
        """
        return self._request(
            OperationInfo(service="forwards", operation="get_inbox", is_mutation=False, resource_id=inbox_id),
            "GET",
            f"/inboxes/{inbox_id}.json",
            operation="GetInbox",
            request_options=request_options,
        )

    def list(
        self,
        *,
        inbox_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all forwards in an inbox.

        Args:
            inbox_id: The inbox id.
            sort: created_at|updated_at
            direction: asc|desc
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="forwards", operation="list", is_mutation=False, resource_id=inbox_id),
            f"/inboxes/{inbox_id}/inbox_forwards.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            max_items=max_items,
            operation="ListForwards",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        inbox_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all forwards in an inbox.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            inbox_id: The inbox id.
            sort: created_at|updated_at
            direction: asc|desc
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
            OperationInfo(service="forwards", operation="list", is_mutation=False, resource_id=inbox_id),
            f"/inboxes/{inbox_id}/inbox_forwards.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            continuation=continuation,
            operation="ListForwards",
            request_options=request_options,
        )


class AsyncForwardsService(AsyncBaseService):
    async def get(self, *, forward_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a forward by ID.

        Args:
            forward_id: The forward id.
        """
        return await self._request(
            OperationInfo(service="forwards", operation="get", is_mutation=False, resource_id=forward_id),
            "GET",
            f"/inbox_forwards/{forward_id}.json",
            operation="GetForward",
            request_options=request_options,
        )

    async def list_replies(
        self,
        *,
        forward_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all replies to a forward.

        Args:
            forward_id: The forward id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="forwards", operation="list_replies", is_mutation=False, resource_id=forward_id),
            f"/inbox_forwards/{forward_id}/replies.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListForwardReplies",
            request_options=request_options,
        )

    async def list_replies_page(
        self,
        *,
        forward_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all replies to a forward.

        Single-page read of ``list_replies``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            forward_id: The forward id.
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
            OperationInfo(service="forwards", operation="list_replies", is_mutation=False, resource_id=forward_id),
            f"/inbox_forwards/{forward_id}/replies.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListForwardReplies",
            request_options=request_options,
        )

    async def get_reply(
        self, *, forward_id: int, reply_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a forward reply by ID.

        Args:
            forward_id: The forward id.
            reply_id: The reply id.
        """
        return await self._request(
            OperationInfo(service="forwards", operation="get_reply", is_mutation=False, resource_id=reply_id),
            "GET",
            f"/inbox_forwards/{forward_id}/replies/{reply_id}.json",
            operation="GetForwardReply",
            request_options=request_options,
        )

    async def get_inbox(self, *, inbox_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get an inbox by ID.

        Args:
            inbox_id: The inbox id.
        """
        return await self._request(
            OperationInfo(service="forwards", operation="get_inbox", is_mutation=False, resource_id=inbox_id),
            "GET",
            f"/inboxes/{inbox_id}.json",
            operation="GetInbox",
            request_options=request_options,
        )

    async def list(
        self,
        *,
        inbox_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all forwards in an inbox.

        Args:
            inbox_id: The inbox id.
            sort: created_at|updated_at
            direction: asc|desc
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="forwards", operation="list", is_mutation=False, resource_id=inbox_id),
            f"/inboxes/{inbox_id}/inbox_forwards.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            max_items=max_items,
            operation="ListForwards",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        inbox_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all forwards in an inbox.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            inbox_id: The inbox id.
            sort: created_at|updated_at
            direction: asc|desc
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
            OperationInfo(service="forwards", operation="list", is_mutation=False, resource_id=inbox_id),
            f"/inboxes/{inbox_id}/inbox_forwards.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            continuation=continuation,
            operation="ListForwards",
            request_options=request_options,
        )
