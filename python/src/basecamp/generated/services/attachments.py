# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class AttachmentsService(BaseService):
    def create(
        self, *, content: bytes, content_type: str, name: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create an attachment (upload a file for embedding).

        Args:
            content: Raw bytes of the file to upload.
            content_type: MIME content type of the upload (e.g. "image/png").
            name: The name.
        """
        return self._request_raw(
            OperationInfo(service="attachments", operation="create", is_mutation=True),
            "/attachments.json",
            content=content,
            content_type=content_type,
            params=self._compact(name=name),
            operation="CreateAttachment",
            request_options=request_options,
        )


class AsyncAttachmentsService(AsyncBaseService):
    async def create(
        self, *, content: bytes, content_type: str, name: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create an attachment (upload a file for embedding).

        Args:
            content: Raw bytes of the file to upload.
            content_type: MIME content type of the upload (e.g. "image/png").
            name: The name.
        """
        return await self._request_raw(
            OperationInfo(service="attachments", operation="create", is_mutation=True),
            "/attachments.json",
            content=content,
            content_type=content_type,
            params=self._compact(name=name),
            operation="CreateAttachment",
            request_options=request_options,
        )
