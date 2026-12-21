# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class DocumentsService(BaseService):
    def get(self, *, document_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single document by id.

        Args:
            document_id: The document id.
        """
        return self._request(
            OperationInfo(service="documents", operation="get", is_mutation=False, resource_id=document_id),
            "GET",
            f"/documents/{document_id}.json",
            operation="GetDocument",
            request_options=request_options,
        )

    def replace(
        self,
        *,
        document_id: int,
        title: str | None = None,
        content: str | None = None,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace a document with a new complete representation.
        Basecamp keeps every field a document update leaves out (bc3#15113): an
        omitted field is unchanged, and "" clears it (a blank title reads back as
        "Untitled", since Document#title falls back when blank). The SDK's replace
        sends an unset title or content as "" (explicitClears), so it still replaces
        the document's writable state. Neither field is required; a request that
        sets neither is sent as it is.
        The SDK's update sends only the fields its caller set, in this one PUT.
        Publishing a draft (status: "active") is not modeled.
        A drafted document keeps its current subscribers when the request addresses
        neither subscriptions nor notify.

        Args:
            document_id: The document id.
            title: The title.
            content: The content.
            content_version: The `content_version` of the read this update is based on. When the
                document's title or content has been edited since, Basecamp answers 409
                (ContentVersionConflictError) and saves nothing. Send the version you read, never
                one fetched just to send: a fresh version always matches, and the update then erases
                the edit it should have stopped at. Omitted, the update goes through unchecked.
        """
        any_member_set = any(v is not None for v in (title, content))
        if any_member_set and title is None:
            title = ""
        if any_member_set and content is None:
            content = ""
        return self._replace_partial(
            document_id=document_id,
            title=title,
            content=content,
            content_version=content_version,
            request_options=request_options,
        )

    def _replace_partial(
        self,
        *,
        document_id: int,
        title: str | None = None,
        content: str | None = None,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Send exactly the members given, as replace does after its clears.

        Not public API. No member is filled with a clear and none is required, so
        an unset member stays off the wire and Basecamp keeps it (bc3#15113). The
        SDK's update and edit composites send their one PUT through this. Reports
        the same hook identity and operation as replace.
        """
        return self._request(
            OperationInfo(service="documents", operation="replace", is_mutation=True, resource_id=document_id),
            "PUT",
            f"/documents/{document_id}.json",
            json_body=self._compact(title=title, content=content, content_version=content_version),
            operation="ReplaceDocument",
            request_options=request_options,
        )

    def list(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List documents in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="documents", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/documents.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListDocuments",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List documents in a vault.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            vault_id: The vault id.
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
            OperationInfo(service="documents", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/documents.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListDocuments",
            request_options=request_options,
        )

    def create(
        self,
        *,
        vault_id: int,
        title: str,
        content: str | None = None,
        status: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new document in a vault.

        Args:
            vault_id: The vault id.
            title: The title.
            content: The content.
            status: active|drafted
            subscriptions: The subscriptions.
            visible_to_clients: The visible to clients.
        """
        return self._request(
            OperationInfo(service="documents", operation="create", is_mutation=True, resource_id=vault_id),
            "POST",
            f"/vaults/{vault_id}/documents.json",
            json_body=self._compact(
                title=title,
                content=content,
                status=status,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
            ),
            operation="CreateDocument",
            request_options=request_options,
        )


class AsyncDocumentsService(AsyncBaseService):
    async def get(self, *, document_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single document by id.

        Args:
            document_id: The document id.
        """
        return await self._request(
            OperationInfo(service="documents", operation="get", is_mutation=False, resource_id=document_id),
            "GET",
            f"/documents/{document_id}.json",
            operation="GetDocument",
            request_options=request_options,
        )

    async def replace(
        self,
        *,
        document_id: int,
        title: str | None = None,
        content: str | None = None,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace a document with a new complete representation.
        Basecamp keeps every field a document update leaves out (bc3#15113): an
        omitted field is unchanged, and "" clears it (a blank title reads back as
        "Untitled", since Document#title falls back when blank). The SDK's replace
        sends an unset title or content as "" (explicitClears), so it still replaces
        the document's writable state. Neither field is required; a request that
        sets neither is sent as it is.
        The SDK's update sends only the fields its caller set, in this one PUT.
        Publishing a draft (status: "active") is not modeled.
        A drafted document keeps its current subscribers when the request addresses
        neither subscriptions nor notify.

        Args:
            document_id: The document id.
            title: The title.
            content: The content.
            content_version: The `content_version` of the read this update is based on. When the
                document's title or content has been edited since, Basecamp answers 409
                (ContentVersionConflictError) and saves nothing. Send the version you read, never
                one fetched just to send: a fresh version always matches, and the update then erases
                the edit it should have stopped at. Omitted, the update goes through unchecked.
        """
        any_member_set = any(v is not None for v in (title, content))
        if any_member_set and title is None:
            title = ""
        if any_member_set and content is None:
            content = ""
        return await self._replace_partial(
            document_id=document_id,
            title=title,
            content=content,
            content_version=content_version,
            request_options=request_options,
        )

    async def _replace_partial(
        self,
        *,
        document_id: int,
        title: str | None = None,
        content: str | None = None,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Send exactly the members given, as replace does after its clears.

        Not public API. No member is filled with a clear and none is required, so
        an unset member stays off the wire and Basecamp keeps it (bc3#15113). The
        SDK's update and edit composites send their one PUT through this. Reports
        the same hook identity and operation as replace.
        """
        return await self._request(
            OperationInfo(service="documents", operation="replace", is_mutation=True, resource_id=document_id),
            "PUT",
            f"/documents/{document_id}.json",
            json_body=self._compact(title=title, content=content, content_version=content_version),
            operation="ReplaceDocument",
            request_options=request_options,
        )

    async def list(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List documents in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="documents", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/documents.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListDocuments",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List documents in a vault.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            vault_id: The vault id.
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
            OperationInfo(service="documents", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/documents.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListDocuments",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        vault_id: int,
        title: str,
        content: str | None = None,
        status: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new document in a vault.

        Args:
            vault_id: The vault id.
            title: The title.
            content: The content.
            status: active|drafted
            subscriptions: The subscriptions.
            visible_to_clients: The visible to clients.
        """
        return await self._request(
            OperationInfo(service="documents", operation="create", is_mutation=True, resource_id=vault_id),
            "POST",
            f"/vaults/{vault_id}/documents.json",
            json_body=self._compact(
                title=title,
                content=content,
                status=status,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
            ),
            operation="CreateDocument",
            request_options=request_options,
        )
