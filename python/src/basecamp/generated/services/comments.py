# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class CommentsService(BaseService):
    def get(self, *, comment_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single comment by id.

        Args:
            comment_id: The comment id.
        """
        return self._request(
            OperationInfo(service="comments", operation="get", is_mutation=False, resource_id=comment_id),
            "GET",
            f"/comments/{comment_id}.json",
            operation="GetComment",
            request_options=request_options,
        )

    def update(
        self,
        *,
        comment_id: int,
        content: str,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing comment.

        Args:
            comment_id: The comment id.
            content: The content.
            content_version: The `content_version` of the read this update is based on. When the
                comment has been edited since, Basecamp answers 409 (ContentVersionConflictError)
                and saves nothing. Send the version you read, never one fetched just to send: a
                fresh version always matches, and the update then erases the edit it should have
                stopped at. Omitted, the update goes through unchecked.
        """
        return self._request(
            OperationInfo(service="comments", operation="update", is_mutation=True, resource_id=comment_id),
            "PUT",
            f"/comments/{comment_id}.json",
            json_body=self._compact(content=content, content_version=content_version),
            operation="UpdateComment",
            request_options=request_options,
        )

    def list(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List comments on a recording.

        Args:
            recording_id: The recording id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="comments", operation="list", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/comments.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListComments",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List comments on a recording.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            recording_id: The recording id.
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
            OperationInfo(service="comments", operation="list", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/comments.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListComments",
            request_options=request_options,
        )

    def create(
        self,
        *,
        recording_id: int,
        content: str,
        original_id: int | None = None,
        excerpt: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new comment on a recording, optionally as a reply to another one.

        Args:
            recording_id: The recording id.
            content: The content.
            original_id: The ID of the comment this one replies to. It must be another comment on
                the same recording that is not trashed or deleted, or the create answers 404 and
                posts nothing (BC3 #14768).
            excerpt: The part of the original comment being replied to, as plain text, kept with the
                reply and shown instead of the whole original. Basecamp stores it as sent, without
                checking that the original contains it. Only used with `original_id`.
        """
        return self._request(
            OperationInfo(service="comments", operation="create", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/comments.json",
            json_body=self._compact(content=content, original_id=original_id, excerpt=excerpt),
            operation="CreateComment",
            request_options=request_options,
        )


class AsyncCommentsService(AsyncBaseService):
    async def get(self, *, comment_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single comment by id.

        Args:
            comment_id: The comment id.
        """
        return await self._request(
            OperationInfo(service="comments", operation="get", is_mutation=False, resource_id=comment_id),
            "GET",
            f"/comments/{comment_id}.json",
            operation="GetComment",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        comment_id: int,
        content: str,
        content_version: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing comment.

        Args:
            comment_id: The comment id.
            content: The content.
            content_version: The `content_version` of the read this update is based on. When the
                comment has been edited since, Basecamp answers 409 (ContentVersionConflictError)
                and saves nothing. Send the version you read, never one fetched just to send: a
                fresh version always matches, and the update then erases the edit it should have
                stopped at. Omitted, the update goes through unchecked.
        """
        return await self._request(
            OperationInfo(service="comments", operation="update", is_mutation=True, resource_id=comment_id),
            "PUT",
            f"/comments/{comment_id}.json",
            json_body=self._compact(content=content, content_version=content_version),
            operation="UpdateComment",
            request_options=request_options,
        )

    async def list(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List comments on a recording.

        Args:
            recording_id: The recording id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="comments", operation="list", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/comments.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListComments",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List comments on a recording.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            recording_id: The recording id.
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
            OperationInfo(service="comments", operation="list", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/comments.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListComments",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        recording_id: int,
        content: str,
        original_id: int | None = None,
        excerpt: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new comment on a recording, optionally as a reply to another one.

        Args:
            recording_id: The recording id.
            content: The content.
            original_id: The ID of the comment this one replies to. It must be another comment on
                the same recording that is not trashed or deleted, or the create answers 404 and
                posts nothing (BC3 #14768).
            excerpt: The part of the original comment being replied to, as plain text, kept with the
                reply and shown instead of the whole original. Basecamp stores it as sent, without
                checking that the original contains it. Only used with `original_id`.
        """
        return await self._request(
            OperationInfo(service="comments", operation="create", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/comments.json",
            json_body=self._compact(content=content, original_id=original_id, excerpt=excerpt),
            operation="CreateComment",
            request_options=request_options,
        )
