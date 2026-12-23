# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any, Literal

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class MessagesService(BaseService):
    def list(
        self,
        *,
        board_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List messages on a message board.

        Args:
            board_id: The board id.
            sort: created_at|updated_at
            direction: asc|desc
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="messages", operation="list", is_mutation=False, resource_id=board_id),
            f"/message_boards/{board_id}/messages.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            max_items=max_items,
            operation="ListMessages",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        board_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List messages on a message board.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            board_id: The board id.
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
            OperationInfo(service="messages", operation="list", is_mutation=False, resource_id=board_id),
            f"/message_boards/{board_id}/messages.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            continuation=continuation,
            operation="ListMessages",
            request_options=request_options,
        )

    def create(
        self,
        *,
        board_id: int,
        subject: str,
        content: str | None = None,
        status: str | None = None,
        category_id: int | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new message on a message board.

        Args:
            board_id: The board id.
            subject: The subject.
            content: The content.
            status: active|drafted
            category_id: The category id.
            subscriptions: The subscriptions.
            visible_to_clients: The visible to clients.
        """
        return self._request(
            OperationInfo(service="messages", operation="create", is_mutation=True, resource_id=board_id),
            "POST",
            f"/message_boards/{board_id}/messages.json",
            json_body=self._compact(
                subject=subject,
                content=content,
                status=status,
                category_id=category_id,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
            ),
            operation="CreateMessage",
            request_options=request_options,
        )

    def get(self, *, message_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single message by id.

        Args:
            message_id: The message id.
        """
        return self._request(
            OperationInfo(service="messages", operation="get", is_mutation=False, resource_id=message_id),
            "GET",
            f"/messages/{message_id}.json",
            operation="GetMessage",
            request_options=request_options,
        )

    def update(
        self,
        *,
        message_id: int,
        subject: str | None = None,
        content: str | None = None,
        status: str | None = None,
        category_id: int | Literal[""] | None = None,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing message.

        Args:
            message_id: The message id.
            subject: The subject.
            content: The content.
            status: active|drafted
            category_id: The category id. Unset leaves it unchanged, an id sets it, and "" removes
                it.
            content_version: The `content_version` of the read this update is based on. When the
                message's subject or content has been edited since, Basecamp answers 409
                (ContentVersionConflictError) and saves nothing. Send the version you read, never
                one fetched just to send: a fresh version always matches, and the update then erases
                the edit it should have stopped at. Omitted, the update goes through unchecked.
        """
        return self._request(
            OperationInfo(service="messages", operation="update", is_mutation=True, resource_id=message_id),
            "PUT",
            f"/messages/{message_id}.json",
            json_body=self._compact(
                subject=subject,
                content=content,
                status=status,
                category_id=category_id,
                content_version=content_version,
            ),
            operation="UpdateMessage",
            request_options=request_options,
        )

    def pin(self, *, message_id: int, request_options: RequestOptions | None = None) -> None:
        """Pin a message to the top of the message board.

        Args:
            message_id: The message id.
        """
        self._request_void(
            OperationInfo(service="messages", operation="pin", is_mutation=True, resource_id=message_id),
            "POST",
            f"/recordings/{message_id}/pin.json",
            operation="PinMessage",
            request_options=request_options,
        )

    def unpin(self, *, message_id: int, request_options: RequestOptions | None = None) -> None:
        """Unpin a message from the message board.

        Args:
            message_id: The message id.
        """
        self._request_void(
            OperationInfo(service="messages", operation="unpin", is_mutation=True, resource_id=message_id),
            "DELETE",
            f"/recordings/{message_id}/pin.json",
            operation="UnpinMessage",
            request_options=request_options,
        )


class AsyncMessagesService(AsyncBaseService):
    async def list(
        self,
        *,
        board_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List messages on a message board.

        Args:
            board_id: The board id.
            sort: created_at|updated_at
            direction: asc|desc
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="messages", operation="list", is_mutation=False, resource_id=board_id),
            f"/message_boards/{board_id}/messages.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            max_items=max_items,
            operation="ListMessages",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        board_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List messages on a message board.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            board_id: The board id.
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
            OperationInfo(service="messages", operation="list", is_mutation=False, resource_id=board_id),
            f"/message_boards/{board_id}/messages.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            continuation=continuation,
            operation="ListMessages",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        board_id: int,
        subject: str,
        content: str | None = None,
        status: str | None = None,
        category_id: int | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new message on a message board.

        Args:
            board_id: The board id.
            subject: The subject.
            content: The content.
            status: active|drafted
            category_id: The category id.
            subscriptions: The subscriptions.
            visible_to_clients: The visible to clients.
        """
        return await self._request(
            OperationInfo(service="messages", operation="create", is_mutation=True, resource_id=board_id),
            "POST",
            f"/message_boards/{board_id}/messages.json",
            json_body=self._compact(
                subject=subject,
                content=content,
                status=status,
                category_id=category_id,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
            ),
            operation="CreateMessage",
            request_options=request_options,
        )

    async def get(self, *, message_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single message by id.

        Args:
            message_id: The message id.
        """
        return await self._request(
            OperationInfo(service="messages", operation="get", is_mutation=False, resource_id=message_id),
            "GET",
            f"/messages/{message_id}.json",
            operation="GetMessage",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        message_id: int,
        subject: str | None = None,
        content: str | None = None,
        status: str | None = None,
        category_id: int | Literal[""] | None = None,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing message.

        Args:
            message_id: The message id.
            subject: The subject.
            content: The content.
            status: active|drafted
            category_id: The category id. Unset leaves it unchanged, an id sets it, and "" removes
                it.
            content_version: The `content_version` of the read this update is based on. When the
                message's subject or content has been edited since, Basecamp answers 409
                (ContentVersionConflictError) and saves nothing. Send the version you read, never
                one fetched just to send: a fresh version always matches, and the update then erases
                the edit it should have stopped at. Omitted, the update goes through unchecked.
        """
        return await self._request(
            OperationInfo(service="messages", operation="update", is_mutation=True, resource_id=message_id),
            "PUT",
            f"/messages/{message_id}.json",
            json_body=self._compact(
                subject=subject,
                content=content,
                status=status,
                category_id=category_id,
                content_version=content_version,
            ),
            operation="UpdateMessage",
            request_options=request_options,
        )

    async def pin(self, *, message_id: int, request_options: RequestOptions | None = None) -> None:
        """Pin a message to the top of the message board.

        Args:
            message_id: The message id.
        """
        await self._request_void(
            OperationInfo(service="messages", operation="pin", is_mutation=True, resource_id=message_id),
            "POST",
            f"/recordings/{message_id}/pin.json",
            operation="PinMessage",
            request_options=request_options,
        )

    async def unpin(self, *, message_id: int, request_options: RequestOptions | None = None) -> None:
        """Unpin a message from the message board.

        Args:
            message_id: The message id.
        """
        await self._request_void(
            OperationInfo(service="messages", operation="unpin", is_mutation=True, resource_id=message_id),
            "DELETE",
            f"/recordings/{message_id}/pin.json",
            operation="UnpinMessage",
            request_options=request_options,
        )
