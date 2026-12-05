# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class InternalService(BaseService):
    """Service for Internal operations. Internal: first-party clients only (Basecamp's own apps
    and CLI); personal access tokens and other OAuth clients are refused (404). Unstable:
    may change or disappear without a major version.
    """

    def get_navigation_assignments(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the navigation menu's assignments: the current user's prioritized
        assignments and up to ten more that are due soon, recently due, or
        undated. Internal: what Basecamp's own apps render in their assignments
        menu. This endpoint is not paginated.

        Entries are the MyAssignment shape GetMyAssignments returns, built from
        the same partial. The difference is the selection: a step is shown as the
        card that holds it, and an item already among the priorities is left out of
        non_priorities.

        Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens
        and other OAuth clients are refused (404). Unstable: may change or disappear without a
        major version.
        """
        return self._request(
            OperationInfo(service="internal", operation="get_navigation_assignments", is_mutation=False),
            "GET",
            "/my/navigation/assignment.json",
            operation="GetNavigationAssignments",
            request_options=request_options,
        )

    def get_navigation_pings(
        self, *, limit: int | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get the navigation menu's Pings: the current user's unread Pings and, when
        they have any, their most recently active Pings. Internal: what Basecamp's
        own apps render in their Pings menu.

        `unreads` is every unread Ping, each with its reading state and the latest
        line's excerpt and author. `recents` holds up to `limit` active Pings that
        have a line, most recently updated first, and is absent (not empty) when
        there are none. Both entry shapes are the Ping projection GetPing returns,
        flattened together with the extra keys.

        Answers `403 Forbidden` when the caller cannot ping.

        Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens
        and other OAuth clients are refused (404). Unstable: may change or disappear without a
        major version.

        Args:
            limit: How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of
                range.
        """
        return self._request(
            OperationInfo(service="internal", operation="get_navigation_pings", is_mutation=False),
            "GET",
            "/my/navigation/pings.json",
            params=self._compact(limit=limit),
            operation="GetNavigationPings",
            request_options=request_options,
        )


class AsyncInternalService(AsyncBaseService):
    """Service for Internal operations. Internal: first-party clients only (Basecamp's own apps
    and CLI); personal access tokens and other OAuth clients are refused (404). Unstable:
    may change or disappear without a major version.
    """

    async def get_navigation_assignments(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the navigation menu's assignments: the current user's prioritized
        assignments and up to ten more that are due soon, recently due, or
        undated. Internal: what Basecamp's own apps render in their assignments
        menu. This endpoint is not paginated.

        Entries are the MyAssignment shape GetMyAssignments returns, built from
        the same partial. The difference is the selection: a step is shown as the
        card that holds it, and an item already among the priorities is left out of
        non_priorities.

        Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens
        and other OAuth clients are refused (404). Unstable: may change or disappear without a
        major version.
        """
        return await self._request(
            OperationInfo(service="internal", operation="get_navigation_assignments", is_mutation=False),
            "GET",
            "/my/navigation/assignment.json",
            operation="GetNavigationAssignments",
            request_options=request_options,
        )

    async def get_navigation_pings(
        self, *, limit: int | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get the navigation menu's Pings: the current user's unread Pings and, when
        they have any, their most recently active Pings. Internal: what Basecamp's
        own apps render in their Pings menu.

        `unreads` is every unread Ping, each with its reading state and the latest
        line's excerpt and author. `recents` holds up to `limit` active Pings that
        have a line, most recently updated first, and is absent (not empty) when
        there are none. Both entry shapes are the Ping projection GetPing returns,
        flattened together with the extra keys.

        Answers `403 Forbidden` when the caller cannot ping.

        Internal: first-party clients only (Basecamp's own apps and CLI); personal access tokens
        and other OAuth clients are refused (404). Unstable: may change or disappear without a
        major version.

        Args:
            limit: How many recent Pings to return, 1 to 100. BC3 uses 10 when absent or out of
                range.
        """
        return await self._request(
            OperationInfo(service="internal", operation="get_navigation_pings", is_mutation=False),
            "GET",
            "/my/navigation/pings.json",
            params=self._compact(limit=limit),
            operation="GetNavigationPings",
            request_options=request_options,
        )
