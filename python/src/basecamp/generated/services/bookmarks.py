# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions
from basecamp.generated.types import BookmarkLink


class BookmarksService(BaseService):
    def list_my_bookmarks(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the current user's bookmarks, most recently bookmarked first (paginated).
        A bookmark is a personal link between the current user and a single recording,
        visible only to its creator; each entry wraps the shared recording projection.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="bookmarks", operation="list_my_bookmarks", is_mutation=False),
            "/my/bookmarks.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListMyBookmarks",
            request_options=request_options,
        )

    def list_my_bookmarks_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the current user's bookmarks, most recently bookmarked first (paginated).
        A bookmark is a personal link between the current user and a single recording,
        visible only to its creator; each entry wraps the shared recording projection.

        Single-page read of ``list_my_bookmarks``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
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
            OperationInfo(service="bookmarks", operation="list_my_bookmarks", is_mutation=False),
            "/my/bookmarks.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListMyBookmarks",
            request_options=request_options,
        )

    def bookmark_readable(self, *, readable_sgid: str, request_options: RequestOptions | None = None) -> None:
        """Bookmark a readable (a recording or a project) for the current user, by
        its `readable_sgid`. Returns 204 No Content. Idempotent: bookmarking an
        already-bookmarked readable is set-membership and still returns 204.

        This is the route a `bookmark_url` names; prefer the link method on the
        model's typed bookmark link. Unlike CreateBookmark it answers no body and
        accepts any readable visible to the current user, not only a bookmarkable
        recording.

        Args:
            readable_sgid: The readable's signed global id (`readable_sgid`).
        """
        self._request_void(
            OperationInfo(service="bookmarks", operation="bookmark_readable", is_mutation=True),
            "PUT",
            f"/my/bookmarks/{self._path_segment(readable_sgid)}.json",
            operation="BookmarkReadable",
            request_options=request_options,
        )

    def bookmark_readable_by_link(self, link: BookmarkLink, *, request_options: RequestOptions | None = None) -> None:
        """Bookmark a readable (a recording or a project) for the current user, by
        its `readable_sgid`. Returns 204 No Content. Idempotent: bookmarking an
        already-bookmarked readable is set-membership and still returns 204.

        Sent to a server-provided Bookmark link rather than built from ids: the same
        request ``bookmark_readable`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``my/bookmarks/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Bookmark link, as received or rebuilt with ``BookmarkLink(url)``.
        """
        url = self._link_url(link, kind="Bookmark", path_suffix="my/bookmarks/*")
        self._request_void(
            OperationInfo(service="bookmarks", operation="bookmark_readable", is_mutation=True),
            "PUT",
            url,
            operation="BookmarkReadable",
            request_options=request_options,
        )

    def get_bookmark(self, *, recording_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Report whether the current user has bookmarked the recording.

        Args:
            recording_id: The recording id.
        """
        return self._request(
            OperationInfo(service="bookmarks", operation="get_bookmark", is_mutation=False, resource_id=recording_id),
            "GET",
            f"/recordings/{recording_id}/bookmark.json",
            operation="GetBookmark",
            request_options=request_options,
        )

    def get_bookmark_by_link(
        self, link: BookmarkLink, *, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Report whether the current user has bookmarked the recording.

        Sent to a server-provided Bookmark link rather than built from ids: the same
        request ``get_bookmark`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``my/bookmarks/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Bookmark link, as received or rebuilt with ``BookmarkLink(url)``.
        """
        url = self._link_url(link, kind="Bookmark", path_suffix="my/bookmarks/*")
        return self._request(
            OperationInfo(service="bookmarks", operation="get_bookmark", is_mutation=False),
            "GET",
            url,
            operation="GetBookmark",
            request_options=request_options,
        )

    def create_bookmark(self, *, recording_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Bookmark a recording for the current user.
        Idempotent: re-bookmarking returns the existing bookmark, never a duplicate.

        Args:
            recording_id: The recording id.
        """
        return self._request(
            OperationInfo(service="bookmarks", operation="create_bookmark", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/bookmark.json",
            operation="CreateBookmark",
            request_options=request_options,
        )

    def delete_bookmark(self, *, recording_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's bookmark from a recording (returns 204 No Content).
        Idempotent: deleting an absent bookmark also returns 204.

        Args:
            recording_id: The recording id.
        """
        self._request_void(
            OperationInfo(service="bookmarks", operation="delete_bookmark", is_mutation=True, resource_id=recording_id),
            "DELETE",
            f"/recordings/{recording_id}/bookmark.json",
            operation="DeleteBookmark",
            request_options=request_options,
        )

    def delete_bookmark_by_link(self, link: BookmarkLink, *, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's bookmark from a recording (returns 204 No Content).
        Idempotent: deleting an absent bookmark also returns 204.

        Sent to a server-provided Bookmark link rather than built from ids: the same
        request ``delete_bookmark`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``my/bookmarks/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Bookmark link, as received or rebuilt with ``BookmarkLink(url)``.
        """
        url = self._link_url(link, kind="Bookmark", path_suffix="my/bookmarks/*")
        self._request_void(
            OperationInfo(service="bookmarks", operation="delete_bookmark", is_mutation=True),
            "DELETE",
            url,
            operation="DeleteBookmark",
            request_options=request_options,
        )


class AsyncBookmarksService(AsyncBaseService):
    async def list_my_bookmarks(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List the current user's bookmarks, most recently bookmarked first (paginated).
        A bookmark is a personal link between the current user and a single recording,
        visible only to its creator; each entry wraps the shared recording projection.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="bookmarks", operation="list_my_bookmarks", is_mutation=False),
            "/my/bookmarks.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListMyBookmarks",
            request_options=request_options,
        )

    async def list_my_bookmarks_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List the current user's bookmarks, most recently bookmarked first (paginated).
        A bookmark is a personal link between the current user and a single recording,
        visible only to its creator; each entry wraps the shared recording projection.

        Single-page read of ``list_my_bookmarks``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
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
            OperationInfo(service="bookmarks", operation="list_my_bookmarks", is_mutation=False),
            "/my/bookmarks.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListMyBookmarks",
            request_options=request_options,
        )

    async def bookmark_readable(self, *, readable_sgid: str, request_options: RequestOptions | None = None) -> None:
        """Bookmark a readable (a recording or a project) for the current user, by
        its `readable_sgid`. Returns 204 No Content. Idempotent: bookmarking an
        already-bookmarked readable is set-membership and still returns 204.

        This is the route a `bookmark_url` names; prefer the link method on the
        model's typed bookmark link. Unlike CreateBookmark it answers no body and
        accepts any readable visible to the current user, not only a bookmarkable
        recording.

        Args:
            readable_sgid: The readable's signed global id (`readable_sgid`).
        """
        await self._request_void(
            OperationInfo(service="bookmarks", operation="bookmark_readable", is_mutation=True),
            "PUT",
            f"/my/bookmarks/{self._path_segment(readable_sgid)}.json",
            operation="BookmarkReadable",
            request_options=request_options,
        )

    async def bookmark_readable_by_link(
        self, link: BookmarkLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Bookmark a readable (a recording or a project) for the current user, by
        its `readable_sgid`. Returns 204 No Content. Idempotent: bookmarking an
        already-bookmarked readable is set-membership and still returns 204.

        Sent to a server-provided Bookmark link rather than built from ids: the same
        request ``bookmark_readable`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``my/bookmarks/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Bookmark link, as received or rebuilt with ``BookmarkLink(url)``.
        """
        url = self._link_url(link, kind="Bookmark", path_suffix="my/bookmarks/*")
        await self._request_void(
            OperationInfo(service="bookmarks", operation="bookmark_readable", is_mutation=True),
            "PUT",
            url,
            operation="BookmarkReadable",
            request_options=request_options,
        )

    async def get_bookmark(self, *, recording_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Report whether the current user has bookmarked the recording.

        Args:
            recording_id: The recording id.
        """
        return await self._request(
            OperationInfo(service="bookmarks", operation="get_bookmark", is_mutation=False, resource_id=recording_id),
            "GET",
            f"/recordings/{recording_id}/bookmark.json",
            operation="GetBookmark",
            request_options=request_options,
        )

    async def get_bookmark_by_link(
        self, link: BookmarkLink, *, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Report whether the current user has bookmarked the recording.

        Sent to a server-provided Bookmark link rather than built from ids: the same
        request ``get_bookmark`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``my/bookmarks/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Bookmark link, as received or rebuilt with ``BookmarkLink(url)``.
        """
        url = self._link_url(link, kind="Bookmark", path_suffix="my/bookmarks/*")
        return await self._request(
            OperationInfo(service="bookmarks", operation="get_bookmark", is_mutation=False),
            "GET",
            url,
            operation="GetBookmark",
            request_options=request_options,
        )

    async def create_bookmark(
        self, *, recording_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Bookmark a recording for the current user.
        Idempotent: re-bookmarking returns the existing bookmark, never a duplicate.

        Args:
            recording_id: The recording id.
        """
        return await self._request(
            OperationInfo(service="bookmarks", operation="create_bookmark", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/bookmark.json",
            operation="CreateBookmark",
            request_options=request_options,
        )

    async def delete_bookmark(self, *, recording_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's bookmark from a recording (returns 204 No Content).
        Idempotent: deleting an absent bookmark also returns 204.

        Args:
            recording_id: The recording id.
        """
        await self._request_void(
            OperationInfo(service="bookmarks", operation="delete_bookmark", is_mutation=True, resource_id=recording_id),
            "DELETE",
            f"/recordings/{recording_id}/bookmark.json",
            operation="DeleteBookmark",
            request_options=request_options,
        )

    async def delete_bookmark_by_link(
        self, link: BookmarkLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Remove the current user's bookmark from a recording (returns 204 No Content).
        Idempotent: deleting an absent bookmark also returns 204.

        Sent to a server-provided Bookmark link rather than built from ids: the same
        request ``delete_bookmark`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``my/bookmarks/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Bookmark link, as received or rebuilt with ``BookmarkLink(url)``.
        """
        url = self._link_url(link, kind="Bookmark", path_suffix="my/bookmarks/*")
        await self._request_void(
            OperationInfo(service="bookmarks", operation="delete_bookmark", is_mutation=True),
            "DELETE",
            url,
            operation="DeleteBookmark",
            request_options=request_options,
        )
