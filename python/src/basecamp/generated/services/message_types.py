# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class MessageTypesService(BaseService):
    def list(
        self, *, bucket_id: int, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List message types in a project.

        Args:
            bucket_id: The bucket id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(service="messagetypes", operation="list", is_mutation=False, project_id=bucket_id),
            f"/buckets/{bucket_id}/categories.json",
            max_items=max_items,
            operation="ListMessageTypes",
            request_options=request_options,
        )

    def list_page(
        self, *, bucket_id: int, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List message types in a project.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            bucket_id: The bucket id.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="messagetypes", operation="list", is_mutation=False, project_id=bucket_id),
            f"/buckets/{bucket_id}/categories.json",
            continuation=continuation,
            operation="ListMessageTypes",
            request_options=request_options,
        )

    def create(
        self, *, bucket_id: int, name: str, icon: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a new message type in a project.

        Args:
            bucket_id: The bucket id.
            name: The name.
            icon: The icon.
        """
        return self._request(
            OperationInfo(service="messagetypes", operation="create", is_mutation=True, project_id=bucket_id),
            "POST",
            f"/buckets/{bucket_id}/categories.json",
            json_body=self._compact(name=name, icon=icon),
            operation="CreateMessageType",
            request_options=request_options,
        )

    def get(self, *, bucket_id: int, type_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single message type by id.

        Args:
            bucket_id: The bucket id.
            type_id: The type id.
        """
        return self._request(
            OperationInfo(
                service="messagetypes", operation="get", is_mutation=False, project_id=bucket_id, resource_id=type_id
            ),
            "GET",
            f"/buckets/{bucket_id}/categories/{type_id}.json",
            operation="GetMessageType",
            request_options=request_options,
        )

    def update(
        self,
        *,
        bucket_id: int,
        type_id: int,
        name: str | None = None,
        icon: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing message type.

        Args:
            bucket_id: The bucket id.
            type_id: The type id.
            name: The name.
            icon: The icon.
        """
        return self._request(
            OperationInfo(
                service="messagetypes", operation="update", is_mutation=True, project_id=bucket_id, resource_id=type_id
            ),
            "PUT",
            f"/buckets/{bucket_id}/categories/{type_id}.json",
            json_body=self._compact(name=name, icon=icon),
            operation="UpdateMessageType",
            request_options=request_options,
        )

    def delete(self, *, bucket_id: int, type_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a message type.

        Args:
            bucket_id: The bucket id.
            type_id: The type id.
        """
        self._request_void(
            OperationInfo(
                service="messagetypes", operation="delete", is_mutation=True, project_id=bucket_id, resource_id=type_id
            ),
            "DELETE",
            f"/buckets/{bucket_id}/categories/{type_id}.json",
            operation="DeleteMessageType",
            request_options=request_options,
        )


class AsyncMessageTypesService(AsyncBaseService):
    async def list(
        self, *, bucket_id: int, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List message types in a project.

        Args:
            bucket_id: The bucket id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(service="messagetypes", operation="list", is_mutation=False, project_id=bucket_id),
            f"/buckets/{bucket_id}/categories.json",
            max_items=max_items,
            operation="ListMessageTypes",
            request_options=request_options,
        )

    async def list_page(
        self, *, bucket_id: int, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List message types in a project.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            bucket_id: The bucket id.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="messagetypes", operation="list", is_mutation=False, project_id=bucket_id),
            f"/buckets/{bucket_id}/categories.json",
            continuation=continuation,
            operation="ListMessageTypes",
            request_options=request_options,
        )

    async def create(
        self, *, bucket_id: int, name: str, icon: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a new message type in a project.

        Args:
            bucket_id: The bucket id.
            name: The name.
            icon: The icon.
        """
        return await self._request(
            OperationInfo(service="messagetypes", operation="create", is_mutation=True, project_id=bucket_id),
            "POST",
            f"/buckets/{bucket_id}/categories.json",
            json_body=self._compact(name=name, icon=icon),
            operation="CreateMessageType",
            request_options=request_options,
        )

    async def get(
        self, *, bucket_id: int, type_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a single message type by id.

        Args:
            bucket_id: The bucket id.
            type_id: The type id.
        """
        return await self._request(
            OperationInfo(
                service="messagetypes", operation="get", is_mutation=False, project_id=bucket_id, resource_id=type_id
            ),
            "GET",
            f"/buckets/{bucket_id}/categories/{type_id}.json",
            operation="GetMessageType",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        bucket_id: int,
        type_id: int,
        name: str | None = None,
        icon: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing message type.

        Args:
            bucket_id: The bucket id.
            type_id: The type id.
            name: The name.
            icon: The icon.
        """
        return await self._request(
            OperationInfo(
                service="messagetypes", operation="update", is_mutation=True, project_id=bucket_id, resource_id=type_id
            ),
            "PUT",
            f"/buckets/{bucket_id}/categories/{type_id}.json",
            json_body=self._compact(name=name, icon=icon),
            operation="UpdateMessageType",
            request_options=request_options,
        )

    async def delete(self, *, bucket_id: int, type_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a message type.

        Args:
            bucket_id: The bucket id.
            type_id: The type id.
        """
        await self._request_void(
            OperationInfo(
                service="messagetypes", operation="delete", is_mutation=True, project_id=bucket_id, resource_id=type_id
            ),
            "DELETE",
            f"/buckets/{bucket_id}/categories/{type_id}.json",
            operation="DeleteMessageType",
            request_options=request_options,
        )
