# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class VaultsService(BaseService):
    def get(self, *, vault_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single vault by id.

        Args:
            vault_id: The vault id.
        """
        return self._request(
            OperationInfo(service="vaults", operation="get", is_mutation=False, resource_id=vault_id),
            "GET",
            f"/vaults/{vault_id}.json",
            operation="GetVault",
            request_options=request_options,
        )

    def update(
        self, *, vault_id: int, title: str | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update an existing vault.

        Args:
            vault_id: The vault id.
            title: The title.
        """
        return self._request(
            OperationInfo(service="vaults", operation="update", is_mutation=True, resource_id=vault_id),
            "PUT",
            f"/vaults/{vault_id}.json",
            json_body=self._compact(title=title),
            operation="UpdateVault",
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
        """List vaults (subfolders) in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="vaults", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/vaults.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListVaults",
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
        """List vaults (subfolders) in a vault.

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
            OperationInfo(service="vaults", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/vaults.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListVaults",
            request_options=request_options,
        )

    def create(self, *, vault_id: int, title: str, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Create a new vault (subfolder) in a vault.

        Args:
            vault_id: The vault id.
            title: The title.
        """
        return self._request(
            OperationInfo(service="vaults", operation="create", is_mutation=True, resource_id=vault_id),
            "POST",
            f"/vaults/{vault_id}/vaults.json",
            json_body=self._compact(title=title),
            operation="CreateVault",
            request_options=request_options,
        )


class AsyncVaultsService(AsyncBaseService):
    async def get(self, *, vault_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single vault by id.

        Args:
            vault_id: The vault id.
        """
        return await self._request(
            OperationInfo(service="vaults", operation="get", is_mutation=False, resource_id=vault_id),
            "GET",
            f"/vaults/{vault_id}.json",
            operation="GetVault",
            request_options=request_options,
        )

    async def update(
        self, *, vault_id: int, title: str | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update an existing vault.

        Args:
            vault_id: The vault id.
            title: The title.
        """
        return await self._request(
            OperationInfo(service="vaults", operation="update", is_mutation=True, resource_id=vault_id),
            "PUT",
            f"/vaults/{vault_id}.json",
            json_body=self._compact(title=title),
            operation="UpdateVault",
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
        """List vaults (subfolders) in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="vaults", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/vaults.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListVaults",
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
        """List vaults (subfolders) in a vault.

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
            OperationInfo(service="vaults", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/vaults.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListVaults",
            request_options=request_options,
        )

    async def create(
        self, *, vault_id: int, title: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a new vault (subfolder) in a vault.

        Args:
            vault_id: The vault id.
            title: The title.
        """
        return await self._request(
            OperationInfo(service="vaults", operation="create", is_mutation=True, resource_id=vault_id),
            "POST",
            f"/vaults/{vault_id}/vaults.json",
            json_body=self._compact(title=title),
            operation="CreateVault",
            request_options=request_options,
        )
