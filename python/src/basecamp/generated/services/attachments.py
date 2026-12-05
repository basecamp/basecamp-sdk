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

    def create_direct_upload(self, *, blob: dict, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Create a direct upload: an attachment awaiting its file, with where to send it.
        Send the file with UploadDirectUpload. Content that embeds the attachment
        before its file is uploaded is refused (422).

        Args:
            blob: The file a direct upload will receive.
        """
        return self._request(
            OperationInfo(service="attachments", operation="create_direct_upload", is_mutation=True),
            "POST",
            "/attachments/direct_uploads.json",
            json_body=self._compact(blob=blob),
            operation="CreateDirectUpload",
            request_options=request_options,
        )

    def upload_direct_upload(
        self,
        *,
        attachable_sgid: str,
        content: bytes | None = None,
        content_type: str | None = None,
        body: RequestBody | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Upload a direct upload's file. A direct upload takes its file once: the same
        bytes sent again answer 204 and store nothing, so a request whose response was
        lost can be resent; different bytes are refused (403).

        Args:
            attachable_sgid: The attachable_sgid CreateDirectUpload returned.
            content: Raw bytes of the file to upload (or pass body=).
            content_type: MIME content type of the upload (e.g. "image/png"); required with
                content=, optional with a body that carries its own.
            body: The upload as a RequestBody (a file, or a stream factory, with optional progress),
                sent without holding it in memory. Pass exactly one of content= or body=.
        """
        self._request_raw_void(
            OperationInfo(service="attachments", operation="upload_direct_upload", is_mutation=True),
            "PUT",
            f"/attachments/direct_uploads/{self._path_segment(attachable_sgid)}",
            content=content,
            content_type=content_type,
            body=body,
            operation="UploadDirectUpload",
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

    async def create_direct_upload(
        self, *, blob: dict, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a direct upload: an attachment awaiting its file, with where to send it.
        Send the file with UploadDirectUpload. Content that embeds the attachment
        before its file is uploaded is refused (422).

        Args:
            blob: The file a direct upload will receive.
        """
        return await self._request(
            OperationInfo(service="attachments", operation="create_direct_upload", is_mutation=True),
            "POST",
            "/attachments/direct_uploads.json",
            json_body=self._compact(blob=blob),
            operation="CreateDirectUpload",
            request_options=request_options,
        )

    async def upload_direct_upload(
        self,
        *,
        attachable_sgid: str,
        content: bytes | None = None,
        content_type: str | None = None,
        body: RequestBody | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Upload a direct upload's file. A direct upload takes its file once: the same
        bytes sent again answer 204 and store nothing, so a request whose response was
        lost can be resent; different bytes are refused (403).

        Args:
            attachable_sgid: The attachable_sgid CreateDirectUpload returned.
            content: Raw bytes of the file to upload (or pass body=).
            content_type: MIME content type of the upload (e.g. "image/png"); required with
                content=, optional with a body that carries its own.
            body: The upload as a RequestBody (a file, or a stream factory, with optional progress),
                sent without holding it in memory. Pass exactly one of content= or body=.
        """
        await self._request_raw_void(
            OperationInfo(service="attachments", operation="upload_direct_upload", is_mutation=True),
            "PUT",
            f"/attachments/direct_uploads/{self._path_segment(attachable_sgid)}",
            content=content,
            content_type=content_type,
            body=body,
            operation="UploadDirectUpload",
            request_options=request_options,
        )
