# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class CloudFilesService(BaseService):
    def create_cloud_file(
        self,
        *,
        bucket_id: int,
        vault_id: int,
        url: str,
        service: str,
        title: str | None = None,
        description: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new cloud file in a vault.
        `url` is validated against the selected service's patterns, so it must be a
        real link for that service; use service "other" for anything that matches no
        recognized service. Omitting `title` is allowed and reads back as
        "Untitled".

        Args:
            bucket_id: The bucket id.
            vault_id: The vault id.
            url: The url.
            service: Short identifier for the external service — "dropbox", "google_doc", "figma",
                "other", … Derived from the CloudFile::Service subclass name, so it is always
                present. `other` accepts any well-formed HTTPS URL.
            title: The title.
            description: The description.
            subscriptions: The subscriptions.
            visible_to_clients: Whether the cloud file is visible to the project's clients. Applies
                only when creating directly in the tool's vault — an item created inside a folder
                inherits the folder's visibility and ignores this. A client caller always creates
                client-visible records regardless of what is sent.
        """
        return self._request(
            OperationInfo(
                service="cloudfiles",
                operation="create_cloud_file",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=vault_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/vaults/{vault_id}/cloud_files.json",
            json_body=self._compact(
                url=url,
                service=service,
                title=title,
                description=description,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
            ),
            operation="CreateCloudFile",
            request_options=request_options,
        )

    def get_cloud_file(self, *, cloud_file_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single cloud file by id.

        Args:
            cloud_file_id: The cloud file id.
        """
        return self._request(
            OperationInfo(
                service="cloudfiles", operation="get_cloud_file", is_mutation=False, resource_id=cloud_file_id
            ),
            "GET",
            f"/cloud_files/{cloud_file_id}.json",
            operation="GetCloudFile",
            request_options=request_options,
        )

    def update_cloud_file(
        self,
        *,
        cloud_file_id: int,
        url: str,
        service: str,
        title: str | None = None,
        description: str | None = None,
        subscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update a cloud file.
        Basecamp keeps every field the request leaves out (bc3#15113): an omitted
        `title` or `description` is unchanged, and "" clears it (a cloud file with
        a blank title reads back as "Untitled"). A body naming none of the file's
        own fields is refused with a 400, since an update also publishes,
        untrashes and unarchives the file.
        `url` and `service` are required by this operation.
        Updating a drafted cloud file also publishes it.
        A drafted cloud file keeps its current subscribers when the request
        addresses neither `subscriptions` nor `notify`. The creator is always on
        the list.
        The legacy bucket-scoped path PUT /buckets/{bucketId}/cloud_files/{id}.json
        is also accepted by BC3; this flat spelling is the documented one.

        Args:
            cloud_file_id: The cloud file id.
            url: The url.
            service: Short identifier for the external service — "dropbox", "google_doc", "figma",
                "other", … Derived from the CloudFile::Service subclass name, so it is always
                present. `other` accepts any well-formed HTTPS URL.
            title: The title.
            description: The description.
            subscriptions: The subscriptions.
        """
        return self._request(
            OperationInfo(
                service="cloudfiles", operation="update_cloud_file", is_mutation=True, resource_id=cloud_file_id
            ),
            "PUT",
            f"/cloud_files/{cloud_file_id}.json",
            json_body=self._compact(
                url=url, service=service, title=title, description=description, subscriptions=subscriptions
            ),
            operation="UpdateCloudFile",
            request_options=request_options,
        )

    def list_cloud_files(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List cloud files in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="cloudfiles", operation="list_cloud_files", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/cloud_files.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListCloudFiles",
            request_options=request_options,
        )

    def list_cloud_files_page(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List cloud files in a vault.

        Single-page read of ``list_cloud_files``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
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
            OperationInfo(service="cloudfiles", operation="list_cloud_files", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/cloud_files.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListCloudFiles",
            request_options=request_options,
        )


class AsyncCloudFilesService(AsyncBaseService):
    async def create_cloud_file(
        self,
        *,
        bucket_id: int,
        vault_id: int,
        url: str,
        service: str,
        title: str | None = None,
        description: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new cloud file in a vault.
        `url` is validated against the selected service's patterns, so it must be a
        real link for that service; use service "other" for anything that matches no
        recognized service. Omitting `title` is allowed and reads back as
        "Untitled".

        Args:
            bucket_id: The bucket id.
            vault_id: The vault id.
            url: The url.
            service: Short identifier for the external service — "dropbox", "google_doc", "figma",
                "other", … Derived from the CloudFile::Service subclass name, so it is always
                present. `other` accepts any well-formed HTTPS URL.
            title: The title.
            description: The description.
            subscriptions: The subscriptions.
            visible_to_clients: Whether the cloud file is visible to the project's clients. Applies
                only when creating directly in the tool's vault — an item created inside a folder
                inherits the folder's visibility and ignores this. A client caller always creates
                client-visible records regardless of what is sent.
        """
        return await self._request(
            OperationInfo(
                service="cloudfiles",
                operation="create_cloud_file",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=vault_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/vaults/{vault_id}/cloud_files.json",
            json_body=self._compact(
                url=url,
                service=service,
                title=title,
                description=description,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
            ),
            operation="CreateCloudFile",
            request_options=request_options,
        )

    async def get_cloud_file(
        self, *, cloud_file_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a single cloud file by id.

        Args:
            cloud_file_id: The cloud file id.
        """
        return await self._request(
            OperationInfo(
                service="cloudfiles", operation="get_cloud_file", is_mutation=False, resource_id=cloud_file_id
            ),
            "GET",
            f"/cloud_files/{cloud_file_id}.json",
            operation="GetCloudFile",
            request_options=request_options,
        )

    async def update_cloud_file(
        self,
        *,
        cloud_file_id: int,
        url: str,
        service: str,
        title: str | None = None,
        description: str | None = None,
        subscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update a cloud file.
        Basecamp keeps every field the request leaves out (bc3#15113): an omitted
        `title` or `description` is unchanged, and "" clears it (a cloud file with
        a blank title reads back as "Untitled"). A body naming none of the file's
        own fields is refused with a 400, since an update also publishes,
        untrashes and unarchives the file.
        `url` and `service` are required by this operation.
        Updating a drafted cloud file also publishes it.
        A drafted cloud file keeps its current subscribers when the request
        addresses neither `subscriptions` nor `notify`. The creator is always on
        the list.
        The legacy bucket-scoped path PUT /buckets/{bucketId}/cloud_files/{id}.json
        is also accepted by BC3; this flat spelling is the documented one.

        Args:
            cloud_file_id: The cloud file id.
            url: The url.
            service: Short identifier for the external service — "dropbox", "google_doc", "figma",
                "other", … Derived from the CloudFile::Service subclass name, so it is always
                present. `other` accepts any well-formed HTTPS URL.
            title: The title.
            description: The description.
            subscriptions: The subscriptions.
        """
        return await self._request(
            OperationInfo(
                service="cloudfiles", operation="update_cloud_file", is_mutation=True, resource_id=cloud_file_id
            ),
            "PUT",
            f"/cloud_files/{cloud_file_id}.json",
            json_body=self._compact(
                url=url, service=service, title=title, description=description, subscriptions=subscriptions
            ),
            operation="UpdateCloudFile",
            request_options=request_options,
        )

    async def list_cloud_files(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List cloud files in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="cloudfiles", operation="list_cloud_files", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/cloud_files.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListCloudFiles",
            request_options=request_options,
        )

    async def list_cloud_files_page(
        self,
        *,
        vault_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List cloud files in a vault.

        Single-page read of ``list_cloud_files``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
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
            OperationInfo(service="cloudfiles", operation="list_cloud_files", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/cloud_files.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListCloudFiles",
            request_options=request_options,
        )
