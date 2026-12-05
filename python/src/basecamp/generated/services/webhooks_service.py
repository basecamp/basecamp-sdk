# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class WebhooksService(BaseService):
    def list(
        self, *, bucket_id: int, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all webhooks for a project.

        Args:
            bucket_id: The bucket id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(service="webhooks", operation="list", is_mutation=False, project_id=bucket_id),
            f"/buckets/{bucket_id}/webhooks.json",
            max_items=max_items,
            operation="ListWebhooks",
            request_options=request_options,
        )

    def list_page(
        self, *, bucket_id: int, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all webhooks for a project.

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
            OperationInfo(service="webhooks", operation="list", is_mutation=False, project_id=bucket_id),
            f"/buckets/{bucket_id}/webhooks.json",
            continuation=continuation,
            operation="ListWebhooks",
            request_options=request_options,
        )

    def create(
        self,
        *,
        bucket_id: int,
        payload_url: str,
        types: list[str],
        active: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new webhook for a project.

        Args:
            bucket_id: The bucket id.
            payload_url: The payload url.
            types: The types.
            active: The active.
        """
        return self._request(
            OperationInfo(service="webhooks", operation="create", is_mutation=True, project_id=bucket_id),
            "POST",
            f"/buckets/{bucket_id}/webhooks.json",
            json_body=self._compact(payload_url=payload_url, types=types, active=active),
            operation="CreateWebhook",
            request_options=request_options,
        )

    def get(self, *, webhook_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single webhook by id.

        Args:
            webhook_id: The webhook id.
        """
        return self._request(
            OperationInfo(service="webhooks", operation="get", is_mutation=False, resource_id=webhook_id),
            "GET",
            f"/webhooks/{webhook_id}.json",
            operation="GetWebhook",
            request_options=request_options,
        )

    def update(
        self,
        *,
        webhook_id: int,
        payload_url: str | None = None,
        types: list[str] | None = None,
        active: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing webhook.

        Args:
            webhook_id: The webhook id.
            payload_url: The payload url.
            types: The types.
            active: The active.
        """
        return self._request(
            OperationInfo(service="webhooks", operation="update", is_mutation=True, resource_id=webhook_id),
            "PUT",
            f"/webhooks/{webhook_id}.json",
            json_body=self._compact(payload_url=payload_url, types=types, active=active),
            operation="UpdateWebhook",
            request_options=request_options,
        )

    def delete(self, *, webhook_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a webhook.

        Args:
            webhook_id: The webhook id.
        """
        self._request_void(
            OperationInfo(service="webhooks", operation="delete", is_mutation=True, resource_id=webhook_id),
            "DELETE",
            f"/webhooks/{webhook_id}.json",
            operation="DeleteWebhook",
            request_options=request_options,
        )


class AsyncWebhooksService(AsyncBaseService):
    async def list(
        self, *, bucket_id: int, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all webhooks for a project.

        Args:
            bucket_id: The bucket id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(service="webhooks", operation="list", is_mutation=False, project_id=bucket_id),
            f"/buckets/{bucket_id}/webhooks.json",
            max_items=max_items,
            operation="ListWebhooks",
            request_options=request_options,
        )

    async def list_page(
        self, *, bucket_id: int, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all webhooks for a project.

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
            OperationInfo(service="webhooks", operation="list", is_mutation=False, project_id=bucket_id),
            f"/buckets/{bucket_id}/webhooks.json",
            continuation=continuation,
            operation="ListWebhooks",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        bucket_id: int,
        payload_url: str,
        types: list[str],
        active: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new webhook for a project.

        Args:
            bucket_id: The bucket id.
            payload_url: The payload url.
            types: The types.
            active: The active.
        """
        return await self._request(
            OperationInfo(service="webhooks", operation="create", is_mutation=True, project_id=bucket_id),
            "POST",
            f"/buckets/{bucket_id}/webhooks.json",
            json_body=self._compact(payload_url=payload_url, types=types, active=active),
            operation="CreateWebhook",
            request_options=request_options,
        )

    async def get(self, *, webhook_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single webhook by id.

        Args:
            webhook_id: The webhook id.
        """
        return await self._request(
            OperationInfo(service="webhooks", operation="get", is_mutation=False, resource_id=webhook_id),
            "GET",
            f"/webhooks/{webhook_id}.json",
            operation="GetWebhook",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        webhook_id: int,
        payload_url: str | None = None,
        types: list[str] | None = None,
        active: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing webhook.

        Args:
            webhook_id: The webhook id.
            payload_url: The payload url.
            types: The types.
            active: The active.
        """
        return await self._request(
            OperationInfo(service="webhooks", operation="update", is_mutation=True, resource_id=webhook_id),
            "PUT",
            f"/webhooks/{webhook_id}.json",
            json_body=self._compact(payload_url=payload_url, types=types, active=active),
            operation="UpdateWebhook",
            request_options=request_options,
        )

    async def delete(self, *, webhook_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a webhook.

        Args:
            webhook_id: The webhook id.
        """
        await self._request_void(
            OperationInfo(service="webhooks", operation="delete", is_mutation=True, resource_id=webhook_id),
            "DELETE",
            f"/webhooks/{webhook_id}.json",
            operation="DeleteWebhook",
            request_options=request_options,
        )
