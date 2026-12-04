# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions
from basecamp.executor import RequestBody


class AttachmentsService(BaseService):
    def create(
        self,
        *,
        content: bytes | None = None,
        content_type: str | None = None,
        body: RequestBody | None = None,
        name: str,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create an attachment (upload a file for embedding).

        Args:
            content: Raw bytes of the file to upload (or pass body=).
            content_type: MIME content type of the upload (e.g. "image/png"); required with
                content=, optional with a body that carries its own.
            body: The upload as a RequestBody (a file, or a stream factory, with optional progress),
                sent without holding it in memory. Pass exactly one of content= or body=.
            name: The name.
        """
        return self._request_raw(
            OperationInfo(service="attachments", operation="create", is_mutation=True),
            "/attachments.json",
            content=content,
            content_type=content_type,
            body=body,
            params=self._compact(name=name),
            operation="CreateAttachment",
            request_options=request_options,
        )


class AsyncAttachmentsService(AsyncBaseService):
    async def create(
        self,
        *,
        content: bytes | None = None,
        content_type: str | None = None,
        body: RequestBody | None = None,
        name: str,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create an attachment (upload a file for embedding).

        Args:
            content: Raw bytes of the file to upload (or pass body=).
            content_type: MIME content type of the upload (e.g. "image/png"); required with
                content=, optional with a body that carries its own.
            body: The upload as a RequestBody (a file, or a stream factory, with optional progress),
                sent without holding it in memory. Pass exactly one of content= or body=.
            name: The name.
        """
        return await self._request_raw(
            OperationInfo(service="attachments", operation="create", is_mutation=True),
            "/attachments.json",
            content=content,
            content_type=content_type,
            body=body,
            params=self._compact(name=name),
            operation="CreateAttachment",
            request_options=request_options,
        )
