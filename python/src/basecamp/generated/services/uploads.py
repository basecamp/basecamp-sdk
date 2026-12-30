# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class UploadsService(BaseService):
    def get(self, *, upload_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single upload by id.

        Args:
            upload_id: The upload id.
        """
        return self._request(
            OperationInfo(service="uploads", operation="get", is_mutation=False, resource_id=upload_id),
            "GET",
            f"/uploads/{upload_id}.json",
            operation="GetUpload",
            request_options=request_options,
        )

    def update(
        self,
        *,
        upload_id: int,
        description: str | None = None,
        base_name: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing upload.

        Args:
            upload_id: The upload id.
            description: The description.
            base_name: The base name.
        """
        return self._request(
            OperationInfo(service="uploads", operation="update", is_mutation=True, resource_id=upload_id),
            "PUT",
            f"/uploads/{upload_id}.json",
            json_body=self._compact(description=description, base_name=base_name),
            operation="UpdateUpload",
            request_options=request_options,
        )

    def list_versions(
        self, *, upload_id: int, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List versions of an upload.

        Args:
            upload_id: The upload id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(service="uploads", operation="list_versions", is_mutation=False, resource_id=upload_id),
            f"/uploads/{upload_id}/versions.json",
            max_items=max_items,
            operation="ListUploadVersions",
            request_options=request_options,
        )

    def list_versions_page(
        self, *, upload_id: int, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List versions of an upload.

        Single-page read of ``list_versions``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            upload_id: The upload id.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="uploads", operation="list_versions", is_mutation=False, resource_id=upload_id),
            f"/uploads/{upload_id}/versions.json",
            continuation=continuation,
            operation="ListUploadVersions",
            request_options=request_options,
        )

    def create_version(
        self,
        *,
        upload_id: int,
        attachable_sgid: str,
        base_name: str | None = None,
        description: str | None = None,
        notify: str | None = None,
        subscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace an upload's file with a new version.

        The recording keeps its id, its URL and its comments; the previous file becomes a
        past version. Use this instead of CreateUpload when publishing a new release of the
        same file, so its published link keeps working.

        Args:
            upload_id: The upload id.
            attachable_sgid: The attachable sgid.
            base_name: Omit to keep the uploaded file's own name. Sending "" also keeps it.
            description: Presence-aware: omit to carry the previous version's description forward,
                send "" to clear it, send a value to set it.
            notify: Who to notify: "default", "everyone", or "custom" (the people in subscriptions).
                Omit both this and subscriptions to notify nobody. A subscriptions array sent
                without notify is read as "custom".
            subscriptions: People to notify about the replacement and subscribe to the upload.
        """
        return self._request(
            OperationInfo(service="uploads", operation="create_version", is_mutation=True, resource_id=upload_id),
            "POST",
            f"/uploads/{upload_id}/versions.json",
            json_body=self._compact(
                attachable_sgid=attachable_sgid,
                base_name=base_name,
                description=description,
                notify=notify,
                subscriptions=subscriptions,
            ),
            operation="CreateUploadVersion",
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
        """List uploads in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="uploads", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/uploads.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListUploads",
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
        """List uploads in a vault.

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
            OperationInfo(service="uploads", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/uploads.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListUploads",
            request_options=request_options,
        )

    def create(
        self,
        *,
        vault_id: int,
        attachable_sgid: str,
        description: str | None = None,
        base_name: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        notify: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new upload in a vault.

        Publishes a staged attachment, named by `attachable_sgid`, as an upload. The
        SDK doesn't resend it after a lost answer or a 5xx, so after either the
        upload may or may not have been saved, and what to do next is the caller's
        decision.

        Sending it again with the same `attachable_sgid` is safe: since BC3 #14934
        (6699d5c), publishing the same staged attachment again never creates a
        second upload, even while the first request is still running. That covers
        one staged attachment, not one file staged twice. A server from before it
        can save both when the two requests overlap.

        A retry's `201` means the first request saved nothing and this one did.

        A retry's `404` leaves it unknown: the first request probably saved its
        upload, which uses up the attachment, but a bad `attachable_sgid` answers
        the same.

        A retry's `507` leaves it unknown too: the storage limit is checked first,
        so this says nothing about the first request, whose upload may be what
        reached the limit.

        A retry that lands just as the first request finishes can also get a 5xx;
        send it again. After a `404` or `507`, look for the upload with
        `ListUploads`, but its absence is no proof that nothing was saved: the list
        can lag a new upload by a few seconds, and the first request may still be
        finishing. Don't stage the file again to retry: that makes a new
        `attachable_sgid`, and publishing it can create a second upload.

        Args:
            vault_id: The vault id.
            attachable_sgid: The attachable sgid.
            description: The description.
            base_name: The base name.
            subscriptions: People to notify about the new upload and subscribe to it.
            visible_to_clients: The visible to clients.
            notify: Who to notify: "default" (the project's subscribers, without clients),
                "everyone" (everyone on the project who can see it), or "custom" (the people in
                subscriptions). "default" and "everyone" leave out the caller. Omit both this and
                subscriptions to notify nobody. A subscriptions array sent without notify is read as
                "custom".
        """
        return self._request(
            OperationInfo(service="uploads", operation="create", is_mutation=True, resource_id=vault_id),
            "POST",
            f"/vaults/{vault_id}/uploads.json",
            json_body=self._compact(
                attachable_sgid=attachable_sgid,
                description=description,
                base_name=base_name,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
                notify=notify,
            ),
            operation="CreateUpload",
            request_options=request_options,
        )


class AsyncUploadsService(AsyncBaseService):
    async def get(self, *, upload_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single upload by id.

        Args:
            upload_id: The upload id.
        """
        return await self._request(
            OperationInfo(service="uploads", operation="get", is_mutation=False, resource_id=upload_id),
            "GET",
            f"/uploads/{upload_id}.json",
            operation="GetUpload",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        upload_id: int,
        description: str | None = None,
        base_name: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing upload.

        Args:
            upload_id: The upload id.
            description: The description.
            base_name: The base name.
        """
        return await self._request(
            OperationInfo(service="uploads", operation="update", is_mutation=True, resource_id=upload_id),
            "PUT",
            f"/uploads/{upload_id}.json",
            json_body=self._compact(description=description, base_name=base_name),
            operation="UpdateUpload",
            request_options=request_options,
        )

    async def list_versions(
        self, *, upload_id: int, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List versions of an upload.

        Args:
            upload_id: The upload id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(service="uploads", operation="list_versions", is_mutation=False, resource_id=upload_id),
            f"/uploads/{upload_id}/versions.json",
            max_items=max_items,
            operation="ListUploadVersions",
            request_options=request_options,
        )

    async def list_versions_page(
        self, *, upload_id: int, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List versions of an upload.

        Single-page read of ``list_versions``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            upload_id: The upload id.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="uploads", operation="list_versions", is_mutation=False, resource_id=upload_id),
            f"/uploads/{upload_id}/versions.json",
            continuation=continuation,
            operation="ListUploadVersions",
            request_options=request_options,
        )

    async def create_version(
        self,
        *,
        upload_id: int,
        attachable_sgid: str,
        base_name: str | None = None,
        description: str | None = None,
        notify: str | None = None,
        subscriptions: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace an upload's file with a new version.

        The recording keeps its id, its URL and its comments; the previous file becomes a
        past version. Use this instead of CreateUpload when publishing a new release of the
        same file, so its published link keeps working.

        Args:
            upload_id: The upload id.
            attachable_sgid: The attachable sgid.
            base_name: Omit to keep the uploaded file's own name. Sending "" also keeps it.
            description: Presence-aware: omit to carry the previous version's description forward,
                send "" to clear it, send a value to set it.
            notify: Who to notify: "default", "everyone", or "custom" (the people in subscriptions).
                Omit both this and subscriptions to notify nobody. A subscriptions array sent
                without notify is read as "custom".
            subscriptions: People to notify about the replacement and subscribe to the upload.
        """
        return await self._request(
            OperationInfo(service="uploads", operation="create_version", is_mutation=True, resource_id=upload_id),
            "POST",
            f"/uploads/{upload_id}/versions.json",
            json_body=self._compact(
                attachable_sgid=attachable_sgid,
                base_name=base_name,
                description=description,
                notify=notify,
                subscriptions=subscriptions,
            ),
            operation="CreateUploadVersion",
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
        """List uploads in a vault.

        Args:
            vault_id: The vault id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="uploads", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/uploads.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListUploads",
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
        """List uploads in a vault.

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
            OperationInfo(service="uploads", operation="list", is_mutation=False, resource_id=vault_id),
            f"/vaults/{vault_id}/uploads.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListUploads",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        vault_id: int,
        attachable_sgid: str,
        description: str | None = None,
        base_name: str | None = None,
        subscriptions: list[int] | None = None,
        visible_to_clients: bool | None = None,
        notify: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new upload in a vault.

        Publishes a staged attachment, named by `attachable_sgid`, as an upload. The
        SDK doesn't resend it after a lost answer or a 5xx, so after either the
        upload may or may not have been saved, and what to do next is the caller's
        decision.

        Sending it again with the same `attachable_sgid` is safe: since BC3 #14934
        (6699d5c), publishing the same staged attachment again never creates a
        second upload, even while the first request is still running. That covers
        one staged attachment, not one file staged twice. A server from before it
        can save both when the two requests overlap.

        A retry's `201` means the first request saved nothing and this one did.

        A retry's `404` leaves it unknown: the first request probably saved its
        upload, which uses up the attachment, but a bad `attachable_sgid` answers
        the same.

        A retry's `507` leaves it unknown too: the storage limit is checked first,
        so this says nothing about the first request, whose upload may be what
        reached the limit.

        A retry that lands just as the first request finishes can also get a 5xx;
        send it again. After a `404` or `507`, look for the upload with
        `ListUploads`, but its absence is no proof that nothing was saved: the list
        can lag a new upload by a few seconds, and the first request may still be
        finishing. Don't stage the file again to retry: that makes a new
        `attachable_sgid`, and publishing it can create a second upload.

        Args:
            vault_id: The vault id.
            attachable_sgid: The attachable sgid.
            description: The description.
            base_name: The base name.
            subscriptions: People to notify about the new upload and subscribe to it.
            visible_to_clients: The visible to clients.
            notify: Who to notify: "default" (the project's subscribers, without clients),
                "everyone" (everyone on the project who can see it), or "custom" (the people in
                subscriptions). "default" and "everyone" leave out the caller. Omit both this and
                subscriptions to notify nobody. A subscriptions array sent without notify is read as
                "custom".
        """
        return await self._request(
            OperationInfo(service="uploads", operation="create", is_mutation=True, resource_id=vault_id),
            "POST",
            f"/vaults/{vault_id}/uploads.json",
            json_body=self._compact(
                attachable_sgid=attachable_sgid,
                description=description,
                base_name=base_name,
                subscriptions=subscriptions,
                visible_to_clients=visible_to_clients,
                notify=notify,
            ),
            operation="CreateUpload",
            request_options=request_options,
        )
