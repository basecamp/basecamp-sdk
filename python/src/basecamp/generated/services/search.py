# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class SearchService(BaseService):
    def search(
        self,
        *,
        q: str,
        type_names: list[str] | None = None,
        bucket_ids: list[int] | None = None,
        creator_ids: list[int] | None = None,
        file_type: str | None = None,
        exclude_chat: bool | None = None,
        since: str | None = None,
        from_: str | None = None,
        to: str | None = None,
        sort: str | None = None,
        type: str | None = None,
        bucket_id: int | None = None,
        creator_id: int | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Search for content across the account.

        Deprecated parameters (prefer the replacement):

        - type: prefer type_names[].
        - bucket_id: prefer bucket_ids[].
        - creator_id: prefer creator_ids[].

        Args:
            q: The q.
            type_names: Recording types to include. Use `key` values from the metadata endpoint's
                `recording_search_types`. Available since Basecamp 5.
            bucket_ids: Project IDs to filter by. Available since Basecamp 5.
            creator_ids: Creator person IDs to filter by. Available since Basecamp 5.
            file_type: Filter attachments by type. Use `key` values from the metadata endpoint's
                `file_search_types`.
            exclude_chat: Set to true to exclude chat results.
            since: last_7_days|last_30_days|last_90_days|last_12_months|custom|forever
            from_: With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC, included in
                full). The `since` presets match when a recording was last updated; `custom` matches
                when it was created, between `from` and `to`. If `from` or `to` is missing or
                unreadable, the search covers all time (BC3 #14236).
            to: With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC, included in
                full). Reversed dates are swapped, and dates after today are treated as today.
            sort: best_match|recency
            type: Deprecated: prefer type_names[].
            bucket_id: Deprecated: prefer bucket_ids[].
            creator_id: Deprecated: prefer creator_ids[].
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="search", operation="search", is_mutation=False),
            "/search.json",
            params={
                k: v
                for k, v in {
                    "q": q,
                    "type_names[]": type_names,
                    "bucket_ids[]": bucket_ids,
                    "creator_ids[]": creator_ids,
                    "file_type": file_type,
                    "exclude_chat": exclude_chat,
                    "since": since,
                    "from": from_,
                    "to": to,
                    "sort": sort,
                    "type": type,
                    "bucket_id": bucket_id,
                    "creator_id": creator_id,
                    "page": page,
                }.items()
                if v is not None
            },
            max_items=max_items,
            operation="Search",
            request_options=request_options,
        )

    def search_page(
        self,
        *,
        q: str | None = None,
        type_names: list[str] | None = None,
        bucket_ids: list[int] | None = None,
        creator_ids: list[int] | None = None,
        file_type: str | None = None,
        exclude_chat: bool | None = None,
        since: str | None = None,
        from_: str | None = None,
        to: str | None = None,
        sort: str | None = None,
        type: str | None = None,
        bucket_id: int | None = None,
        creator_id: int | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Search for content across the account.

        Single-page read of ``search``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Deprecated parameters (prefer the replacement):

        - type: prefer type_names[].
        - bucket_id: prefer bucket_ids[].
        - creator_id: prefer creator_ids[].

        Args:
            q: Required unless a continuation is given: it carries the query.
            type_names: Recording types to include. Use `key` values from the metadata endpoint's
                `recording_search_types`. Available since Basecamp 5.
            bucket_ids: Project IDs to filter by. Available since Basecamp 5.
            creator_ids: Creator person IDs to filter by. Available since Basecamp 5.
            file_type: Filter attachments by type. Use `key` values from the metadata endpoint's
                `file_search_types`.
            exclude_chat: Set to true to exclude chat results.
            since: last_7_days|last_30_days|last_90_days|last_12_months|custom|forever
            from_: With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC, included in
                full). The `since` presets match when a recording was last updated; `custom` matches
                when it was created, between `from` and `to`. If `from` or `to` is missing or
                unreadable, the search covers all time (BC3 #14236).
            to: With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC, included in
                full). Reversed dates are swapped, and dates after today are treated as today.
            sort: best_match|recency
            type: Deprecated: prefer type_names[].
            bucket_id: Deprecated: prefer bucket_ids[].
            creator_id: Deprecated: prefer creator_ids[].
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        self._require_unless_continuation(continuation, q=q)
        return self._request_page(
            OperationInfo(service="search", operation="search", is_mutation=False),
            "/search.json",
            params={
                k: v
                for k, v in {
                    "q": q,
                    "type_names[]": type_names,
                    "bucket_ids[]": bucket_ids,
                    "creator_ids[]": creator_ids,
                    "file_type": file_type,
                    "exclude_chat": exclude_chat,
                    "since": since,
                    "from": from_,
                    "to": to,
                    "sort": sort,
                    "type": type,
                    "bucket_id": bucket_id,
                    "creator_id": creator_id,
                    "page": page,
                }.items()
                if v is not None
            },
            continuation=continuation,
            operation="Search",
            request_options=request_options,
        )

    def metadata(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get search metadata (available filter options)."""
        return self._request(
            OperationInfo(service="search", operation="metadata", is_mutation=False),
            "GET",
            "/searches/metadata.json",
            operation="GetSearchMetadata",
            request_options=request_options,
        )


class AsyncSearchService(AsyncBaseService):
    async def search(
        self,
        *,
        q: str,
        type_names: list[str] | None = None,
        bucket_ids: list[int] | None = None,
        creator_ids: list[int] | None = None,
        file_type: str | None = None,
        exclude_chat: bool | None = None,
        since: str | None = None,
        from_: str | None = None,
        to: str | None = None,
        sort: str | None = None,
        type: str | None = None,
        bucket_id: int | None = None,
        creator_id: int | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """Search for content across the account.

        Deprecated parameters (prefer the replacement):

        - type: prefer type_names[].
        - bucket_id: prefer bucket_ids[].
        - creator_id: prefer creator_ids[].

        Args:
            q: The q.
            type_names: Recording types to include. Use `key` values from the metadata endpoint's
                `recording_search_types`. Available since Basecamp 5.
            bucket_ids: Project IDs to filter by. Available since Basecamp 5.
            creator_ids: Creator person IDs to filter by. Available since Basecamp 5.
            file_type: Filter attachments by type. Use `key` values from the metadata endpoint's
                `file_search_types`.
            exclude_chat: Set to true to exclude chat results.
            since: last_7_days|last_30_days|last_90_days|last_12_months|custom|forever
            from_: With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC, included in
                full). The `since` presets match when a recording was last updated; `custom` matches
                when it was created, between `from` and `to`. If `from` or `to` is missing or
                unreadable, the search covers all time (BC3 #14236).
            to: With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC, included in
                full). Reversed dates are swapped, and dates after today are treated as today.
            sort: best_match|recency
            type: Deprecated: prefer type_names[].
            bucket_id: Deprecated: prefer bucket_ids[].
            creator_id: Deprecated: prefer creator_ids[].
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="search", operation="search", is_mutation=False),
            "/search.json",
            params={
                k: v
                for k, v in {
                    "q": q,
                    "type_names[]": type_names,
                    "bucket_ids[]": bucket_ids,
                    "creator_ids[]": creator_ids,
                    "file_type": file_type,
                    "exclude_chat": exclude_chat,
                    "since": since,
                    "from": from_,
                    "to": to,
                    "sort": sort,
                    "type": type,
                    "bucket_id": bucket_id,
                    "creator_id": creator_id,
                    "page": page,
                }.items()
                if v is not None
            },
            max_items=max_items,
            operation="Search",
            request_options=request_options,
        )

    async def search_page(
        self,
        *,
        q: str | None = None,
        type_names: list[str] | None = None,
        bucket_ids: list[int] | None = None,
        creator_ids: list[int] | None = None,
        file_type: str | None = None,
        exclude_chat: bool | None = None,
        since: str | None = None,
        from_: str | None = None,
        to: str | None = None,
        sort: str | None = None,
        type: str | None = None,
        bucket_id: int | None = None,
        creator_id: int | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """Search for content across the account.

        Single-page read of ``search``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Deprecated parameters (prefer the replacement):

        - type: prefer type_names[].
        - bucket_id: prefer bucket_ids[].
        - creator_id: prefer creator_ids[].

        Args:
            q: Required unless a continuation is given: it carries the query.
            type_names: Recording types to include. Use `key` values from the metadata endpoint's
                `recording_search_types`. Available since Basecamp 5.
            bucket_ids: Project IDs to filter by. Available since Basecamp 5.
            creator_ids: Creator person IDs to filter by. Available since Basecamp 5.
            file_type: Filter attachments by type. Use `key` values from the metadata endpoint's
                `file_search_types`.
            exclude_chat: Set to true to exclude chat results.
            since: last_7_days|last_30_days|last_90_days|last_12_months|custom|forever
            from_: With `since=custom`, the first day of the range (`YYYY-MM-DD`, UTC, included in
                full). The `since` presets match when a recording was last updated; `custom` matches
                when it was created, between `from` and `to`. If `from` or `to` is missing or
                unreadable, the search covers all time (BC3 #14236).
            to: With `since=custom`, the last day of the range (`YYYY-MM-DD`, UTC, included in
                full). Reversed dates are swapped, and dates after today are treated as today.
            sort: best_match|recency
            type: Deprecated: prefer type_names[].
            bucket_id: Deprecated: prefer bucket_ids[].
            creator_id: Deprecated: prefer creator_ids[].
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        self._require_unless_continuation(continuation, q=q)
        return await self._request_page(
            OperationInfo(service="search", operation="search", is_mutation=False),
            "/search.json",
            params={
                k: v
                for k, v in {
                    "q": q,
                    "type_names[]": type_names,
                    "bucket_ids[]": bucket_ids,
                    "creator_ids[]": creator_ids,
                    "file_type": file_type,
                    "exclude_chat": exclude_chat,
                    "since": since,
                    "from": from_,
                    "to": to,
                    "sort": sort,
                    "type": type,
                    "bucket_id": bucket_id,
                    "creator_id": creator_id,
                    "page": page,
                }.items()
                if v is not None
            },
            continuation=continuation,
            operation="Search",
            request_options=request_options,
        )

    async def metadata(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get search metadata (available filter options)."""
        return await self._request(
            OperationInfo(service="search", operation="metadata", is_mutation=False),
            "GET",
            "/searches/metadata.json",
            operation="GetSearchMetadata",
            request_options=request_options,
        )
