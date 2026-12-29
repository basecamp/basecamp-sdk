# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class GoogleDocumentsService(BaseService):
    def create_google_document(
        self,
        *,
        bucket_id: int,
        vault_id: int,
        url: str,
        document_type: str,
        title: str | None = None,
        description: str | None = None,
        status: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new Google document in a vault.
        An unrecognized `document_type` is rejected before validation with the
        field-keyed 422 {"errors": {"document_type": ["is not a valid document
        type"]}} — the enum would otherwise raise rather than add an error.
        Omitting `title` is allowed and reads back as "Untitled".

        Args:
            bucket_id: The bucket id.
            vault_id: The vault id.
            url: The url.
            document_type: One of "doc", "sheet", "slide", "other". Values from bc3
                app/models/google_document.rb (`enum :document_type`). On the way in an unrecognized
                value is rejected up front with a field-keyed 422 ({"errors": {"document_type": ["is
                not a valid document type"]}}) rather than reaching validation. Open: Basecamp can
                add a value. A value this SDK does not list still decodes, keeps its exact string,
                and is sent back unchanged.
            title: The title.
            description: The description.
            status: active|drafted — defaults to drafted
            subscriptions: The subscriptions.
            visible_to_clients: Whether the document is visible to the project's clients. Applies
                only when creating directly in the tool's vault — an item created inside a folder
                inherits the folder's visibility and ignores this. A client caller always creates
                client-visible records regardless of what is sent.
        """
        return self._request(
            OperationInfo(
                service="googledocuments",
                operation="create_google_document",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=vault_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/vaults/{vault_id}/google_documents.json",
            json_body=self._compact(
                url=url,
                document_type=document_type,
                title=title,
                description=description,
                status=status,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
            ),
            operation="CreateGoogleDocument",
            request_options=request_options,
        )

    def get_google_document(
        self, *, google_document_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a single Google document by id.

        Args:
            google_document_id: The google document id.
        """
        return self._request(
            OperationInfo(
                service="googledocuments",
                operation="get_google_document",
                is_mutation=False,
                resource_id=google_document_id,
            ),
            "GET",
            f"/google_documents/{google_document_id}.json",
            operation="GetGoogleDocument",
            request_options=request_options,
        )

    def update_google_document(
        self,
        *,
        google_document_id: int,
        url: str,
        document_type: str,
        title: str | None = None,
        description: str | None = None,
        status: str | None = None,
        subscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update a Google document.
        Basecamp keeps every field the request leaves out (bc3#15113): an omitted
        `title` or `description` is unchanged, and "" clears it (a blank title
        reads back as "Untitled"). `url` and `document_type` are required by this
        operation; an unrecognized `document_type` is a 422.
        A drafted document keeps its current subscribers when the request
        addresses neither `subscriptions` nor `notify`. The creator is always on
        the list.
        The legacy bucket-scoped path
        PUT /buckets/{bucketId}/google_documents/{id}.json is also accepted by BC3;
        this flat spelling is the documented one.

        Args:
            google_document_id: The google document id.
            url: The url.
            document_type: One of "doc", "sheet", "slide", "other". Values from bc3
                app/models/google_document.rb (`enum :document_type`). On the way in an unrecognized
                value is rejected up front with a field-keyed 422 ({"errors": {"document_type": ["is
                not a valid document type"]}}) rather than reaching validation. Open: Basecamp can
                add a value. A value this SDK does not list still decodes, keeps its exact string,
                and is sent back unchanged.
            title: The title.
            description: The description.
            status: active|drafted
            subscriptions: The subscriptions.
        """
        return self._request(
            OperationInfo(
                service="googledocuments",
                operation="update_google_document",
                is_mutation=True,
                resource_id=google_document_id,
            ),
            "PUT",
            f"/google_documents/{google_document_id}.json",
            json_body=self._compact(
                url=url,
                document_type=document_type,
                title=title,
                description=description,
                status=status,
                subscriptions=subscriptions,
            ),
            operation="UpdateGoogleDocument",
            request_options=request_options,
        )

    def list_google_documents(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List Google documents in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(
                service="googledocuments", operation="list_google_documents", is_mutation=False, resource_id=vault_id
            ),
            f"/vaults/{vault_id}/google_documents.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListGoogleDocuments",
            request_options=request_options,
        )

    def list_google_documents_page(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List Google documents in a vault.

        Single-page read of ``list_google_documents``: sends exactly one request and does not follow
        the Link header. The result's ``next`` is the continuation for the following page (SPEC
        section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page``
        given here are ignored and the continuation's own query is used. None or an empty string
        reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(
                service="googledocuments", operation="list_google_documents", is_mutation=False, resource_id=vault_id
            ),
            f"/vaults/{vault_id}/google_documents.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListGoogleDocuments",
            request_options=request_options,
        )


class AsyncGoogleDocumentsService(AsyncBaseService):
    async def create_google_document(
        self,
        *,
        bucket_id: int,
        vault_id: int,
        url: str,
        document_type: str,
        title: str | None = None,
        description: str | None = None,
        status: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new Google document in a vault.
        An unrecognized `document_type` is rejected before validation with the
        field-keyed 422 {"errors": {"document_type": ["is not a valid document
        type"]}} — the enum would otherwise raise rather than add an error.
        Omitting `title` is allowed and reads back as "Untitled".

        Args:
            bucket_id: The bucket id.
            vault_id: The vault id.
            url: The url.
            document_type: One of "doc", "sheet", "slide", "other". Values from bc3
                app/models/google_document.rb (`enum :document_type`). On the way in an unrecognized
                value is rejected up front with a field-keyed 422 ({"errors": {"document_type": ["is
                not a valid document type"]}}) rather than reaching validation. Open: Basecamp can
                add a value. A value this SDK does not list still decodes, keeps its exact string,
                and is sent back unchanged.
            title: The title.
            description: The description.
            status: active|drafted — defaults to drafted
            subscriptions: The subscriptions.
            visible_to_clients: Whether the document is visible to the project's clients. Applies
                only when creating directly in the tool's vault — an item created inside a folder
                inherits the folder's visibility and ignores this. A client caller always creates
                client-visible records regardless of what is sent.
        """
        return await self._request(
            OperationInfo(
                service="googledocuments",
                operation="create_google_document",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=vault_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/vaults/{vault_id}/google_documents.json",
            json_body=self._compact(
                url=url,
                document_type=document_type,
                title=title,
                description=description,
                status=status,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
            ),
            operation="CreateGoogleDocument",
            request_options=request_options,
        )

    async def get_google_document(
        self, *, google_document_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a single Google document by id.

        Args:
            google_document_id: The google document id.
        """
        return await self._request(
            OperationInfo(
                service="googledocuments",
                operation="get_google_document",
                is_mutation=False,
                resource_id=google_document_id,
            ),
            "GET",
            f"/google_documents/{google_document_id}.json",
            operation="GetGoogleDocument",
            request_options=request_options,
        )

    async def update_google_document(
        self,
        *,
        google_document_id: int,
        url: str,
        document_type: str,
        title: str | None = None,
        description: str | None = None,
        status: str | None = None,
        subscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update a Google document.
        Basecamp keeps every field the request leaves out (bc3#15113): an omitted
        `title` or `description` is unchanged, and "" clears it (a blank title
        reads back as "Untitled"). `url` and `document_type` are required by this
        operation; an unrecognized `document_type` is a 422.
        A drafted document keeps its current subscribers when the request
        addresses neither `subscriptions` nor `notify`. The creator is always on
        the list.
        The legacy bucket-scoped path
        PUT /buckets/{bucketId}/google_documents/{id}.json is also accepted by BC3;
        this flat spelling is the documented one.

        Args:
            google_document_id: The google document id.
            url: The url.
            document_type: One of "doc", "sheet", "slide", "other". Values from bc3
                app/models/google_document.rb (`enum :document_type`). On the way in an unrecognized
                value is rejected up front with a field-keyed 422 ({"errors": {"document_type": ["is
                not a valid document type"]}}) rather than reaching validation. Open: Basecamp can
                add a value. A value this SDK does not list still decodes, keeps its exact string,
                and is sent back unchanged.
            title: The title.
            description: The description.
            status: active|drafted
            subscriptions: The subscriptions.
        """
        return await self._request(
            OperationInfo(
                service="googledocuments",
                operation="update_google_document",
                is_mutation=True,
                resource_id=google_document_id,
            ),
            "PUT",
            f"/google_documents/{google_document_id}.json",
            json_body=self._compact(
                url=url,
                document_type=document_type,
                title=title,
                description=description,
                status=status,
                subscriptions=subscriptions,
            ),
            operation="UpdateGoogleDocument",
            request_options=request_options,
        )

    async def list_google_documents(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List Google documents in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(
                service="googledocuments", operation="list_google_documents", is_mutation=False, resource_id=vault_id
            ),
            f"/vaults/{vault_id}/google_documents.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListGoogleDocuments",
            request_options=request_options,
        )

    async def list_google_documents_page(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List Google documents in a vault.

        Single-page read of ``list_google_documents``: sends exactly one request and does not follow
        the Link header. The result's ``next`` is the continuation for the following page (SPEC
        section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page``
        given here are ignored and the continuation's own query is used. None or an empty string
        reads the first page, where a positive ``page`` starts the reads.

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
            OperationInfo(
                service="googledocuments", operation="list_google_documents", is_mutation=False, resource_id=vault_id
            ),
            f"/vaults/{vault_id}/google_documents.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListGoogleDocuments",
            request_options=request_options,
        )
