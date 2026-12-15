# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions
from basecamp.generated.types import BubbleUpLink


class BubbleUpsService(BaseService):
    def get_bubble_up(self, *, recording_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Report whether the recording is bubbled up for the current user, and when a
        scheduled bubble-up will resurface it.

        `bubbled` is true while the recording is bubbled up now, and false when the
        current user has no reading of it. `bubble_up_at` is when a scheduled
        bubble-up resurfaces it, and `null` when none is scheduled: a recording
        bubbled up "now" answers `bubbled: true` with a null `bubble_up_at`, one
        scheduled for later `bubbled: false` with its time.

        Answers `404 Not Found` for a recording the current user can't see. Every
        person reads their own bubble-up, never anyone else's.

        By link: a recording's `bubble_up_url` (`Recording`, `Todolist`,
        `SearchResult`) answers this read. A notification's `bubble_up_url` names a
        reading, whose bubble-up takes POST and DELETE only and answers this read
        `404 Not Found`.

        Args:
            recording_id: The recording id.
        """
        return self._request(
            OperationInfo(service="bubbleups", operation="get_bubble_up", is_mutation=False, resource_id=recording_id),
            "GET",
            f"/recordings/{recording_id}/bubble_up.json",
            operation="GetBubbleUp",
            request_options=request_options,
        )

    def get_bubble_up_by_link(
        self, link: BubbleUpLink, *, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Report whether the recording is bubbled up for the current user, and when a
        scheduled bubble-up will resurface it.

        Sent to a server-provided BubbleUp link rather than built from ids: the same
        request ``get_bubble_up`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``bubble_up``; anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The BubbleUp link, as received or rebuilt with ``BubbleUpLink(url)``.
        """
        url = self._link_url(link, kind="BubbleUp", path_suffix="bubble_up")
        return self._request(
            OperationInfo(service="bubbleups", operation="get_bubble_up", is_mutation=False),
            "GET",
            url,
            operation="GetBubbleUp",
            request_options=request_options,
        )

    def create_bubble_up(
        self, *, recording_id: int, at: str | None = None, request_options: RequestOptions | None = None
    ) -> None:
        """Bubble up a recording for the current user, resurfacing it in the current
        user's readings (the BC5 successor to "save"). Returns 204 No Content with
        no body.

        The `at` field controls timing. Send `"now"` to bubble up immediately, or a
        scheduling keyword (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or
        an ISO8601 date (e.g. `"2026-09-10"`) to schedule it to resurface later.
        NOTE: bc3 currently requires `at` — omitting it raises on the server
        (`Date.iso8601(nil)`), so send `"now"` for the immediate case. The field is
        modeled optional (not `@required`) so a future bc3 default (`params[:at] ||=
        "now"`) makes omission mean "now" without an SDK change.

        Idempotent: bubbling up an already-bubbled recording is set-membership and
        still returns 204.

        Args:
            recording_id: The recording id.
            at: Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling keyword
                (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601 date (e.g.
                `"2026-09-10"`) schedules it to resurface later. bc3 requires a value — omitting
                `at` errors server-side (`Date.iso8601(nil)`) — so send `"now"` for the immediate
                case.
        """
        self._request_void(
            OperationInfo(
                service="bubbleups", operation="create_bubble_up", is_mutation=True, resource_id=recording_id
            ),
            "POST",
            f"/recordings/{recording_id}/bubble_up.json",
            json_body=self._compact(at=at),
            operation="CreateBubbleUp",
            request_options=request_options,
        )

    def create_bubble_up_by_link(
        self, link: BubbleUpLink, *, at: str | None = None, request_options: RequestOptions | None = None
    ) -> None:
        """Bubble up a recording for the current user, resurfacing it in the current
        user's readings (the BC5 successor to "save"). Returns 204 No Content with
        no body.

        Sent to a server-provided BubbleUp link rather than built from ids: the same
        request ``create_bubble_up`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``bubble_up``; anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The BubbleUp link, as received or rebuilt with ``BubbleUpLink(url)``.
            at: Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling keyword
                (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601 date (e.g.
                `"2026-09-10"`) schedules it to resurface later. bc3 requires a value — omitting
                `at` errors server-side (`Date.iso8601(nil)`) — so send `"now"` for the immediate
                case.
        """
        url = self._link_url(link, kind="BubbleUp", path_suffix="bubble_up")
        self._request_void(
            OperationInfo(service="bubbleups", operation="create_bubble_up", is_mutation=True),
            "POST",
            url,
            json_body=self._compact(at=at),
            operation="CreateBubbleUp",
            request_options=request_options,
        )

    def delete_bubble_up(self, *, recording_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's bubble-up from a recording (returns 204 No Content).
        Idempotent: popping an absent bubble-up also returns 204.

        Args:
            recording_id: The recording id.
        """
        self._request_void(
            OperationInfo(
                service="bubbleups", operation="delete_bubble_up", is_mutation=True, resource_id=recording_id
            ),
            "DELETE",
            f"/recordings/{recording_id}/bubble_up.json",
            operation="DeleteBubbleUp",
            request_options=request_options,
        )

    def delete_bubble_up_by_link(self, link: BubbleUpLink, *, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's bubble-up from a recording (returns 204 No Content).
        Idempotent: popping an absent bubble-up also returns 204.

        Sent to a server-provided BubbleUp link rather than built from ids: the same
        request ``delete_bubble_up`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``bubble_up``; anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The BubbleUp link, as received or rebuilt with ``BubbleUpLink(url)``.
        """
        url = self._link_url(link, kind="BubbleUp", path_suffix="bubble_up")
        self._request_void(
            OperationInfo(service="bubbleups", operation="delete_bubble_up", is_mutation=True),
            "DELETE",
            url,
            operation="DeleteBubbleUp",
            request_options=request_options,
        )


class AsyncBubbleUpsService(AsyncBaseService):
    async def get_bubble_up(
        self, *, recording_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Report whether the recording is bubbled up for the current user, and when a
        scheduled bubble-up will resurface it.

        `bubbled` is true while the recording is bubbled up now, and false when the
        current user has no reading of it. `bubble_up_at` is when a scheduled
        bubble-up resurfaces it, and `null` when none is scheduled: a recording
        bubbled up "now" answers `bubbled: true` with a null `bubble_up_at`, one
        scheduled for later `bubbled: false` with its time.

        Answers `404 Not Found` for a recording the current user can't see. Every
        person reads their own bubble-up, never anyone else's.

        By link: a recording's `bubble_up_url` (`Recording`, `Todolist`,
        `SearchResult`) answers this read. A notification's `bubble_up_url` names a
        reading, whose bubble-up takes POST and DELETE only and answers this read
        `404 Not Found`.

        Args:
            recording_id: The recording id.
        """
        return await self._request(
            OperationInfo(service="bubbleups", operation="get_bubble_up", is_mutation=False, resource_id=recording_id),
            "GET",
            f"/recordings/{recording_id}/bubble_up.json",
            operation="GetBubbleUp",
            request_options=request_options,
        )

    async def get_bubble_up_by_link(
        self, link: BubbleUpLink, *, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Report whether the recording is bubbled up for the current user, and when a
        scheduled bubble-up will resurface it.

        Sent to a server-provided BubbleUp link rather than built from ids: the same
        request ``get_bubble_up`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``bubble_up``; anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The BubbleUp link, as received or rebuilt with ``BubbleUpLink(url)``.
        """
        url = self._link_url(link, kind="BubbleUp", path_suffix="bubble_up")
        return await self._request(
            OperationInfo(service="bubbleups", operation="get_bubble_up", is_mutation=False),
            "GET",
            url,
            operation="GetBubbleUp",
            request_options=request_options,
        )

    async def create_bubble_up(
        self, *, recording_id: int, at: str | None = None, request_options: RequestOptions | None = None
    ) -> None:
        """Bubble up a recording for the current user, resurfacing it in the current
        user's readings (the BC5 successor to "save"). Returns 204 No Content with
        no body.

        The `at` field controls timing. Send `"now"` to bubble up immediately, or a
        scheduling keyword (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or
        an ISO8601 date (e.g. `"2026-09-10"`) to schedule it to resurface later.
        NOTE: bc3 currently requires `at` — omitting it raises on the server
        (`Date.iso8601(nil)`), so send `"now"` for the immediate case. The field is
        modeled optional (not `@required`) so a future bc3 default (`params[:at] ||=
        "now"`) makes omission mean "now" without an SDK change.

        Idempotent: bubbling up an already-bubbled recording is set-membership and
        still returns 204.

        Args:
            recording_id: The recording id.
            at: Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling keyword
                (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601 date (e.g.
                `"2026-09-10"`) schedules it to resurface later. bc3 requires a value — omitting
                `at` errors server-side (`Date.iso8601(nil)`) — so send `"now"` for the immediate
                case.
        """
        await self._request_void(
            OperationInfo(
                service="bubbleups", operation="create_bubble_up", is_mutation=True, resource_id=recording_id
            ),
            "POST",
            f"/recordings/{recording_id}/bubble_up.json",
            json_body=self._compact(at=at),
            operation="CreateBubbleUp",
            request_options=request_options,
        )

    async def create_bubble_up_by_link(
        self, link: BubbleUpLink, *, at: str | None = None, request_options: RequestOptions | None = None
    ) -> None:
        """Bubble up a recording for the current user, resurfacing it in the current
        user's readings (the BC5 successor to "save"). Returns 204 No Content with
        no body.

        Sent to a server-provided BubbleUp link rather than built from ids: the same
        request ``create_bubble_up`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``bubble_up``; anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The BubbleUp link, as received or rebuilt with ``BubbleUpLink(url)``.
            at: Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling keyword
                (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601 date (e.g.
                `"2026-09-10"`) schedules it to resurface later. bc3 requires a value — omitting
                `at` errors server-side (`Date.iso8601(nil)`) — so send `"now"` for the immediate
                case.
        """
        url = self._link_url(link, kind="BubbleUp", path_suffix="bubble_up")
        await self._request_void(
            OperationInfo(service="bubbleups", operation="create_bubble_up", is_mutation=True),
            "POST",
            url,
            json_body=self._compact(at=at),
            operation="CreateBubbleUp",
            request_options=request_options,
        )

    async def delete_bubble_up(self, *, recording_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's bubble-up from a recording (returns 204 No Content).
        Idempotent: popping an absent bubble-up also returns 204.

        Args:
            recording_id: The recording id.
        """
        await self._request_void(
            OperationInfo(
                service="bubbleups", operation="delete_bubble_up", is_mutation=True, resource_id=recording_id
            ),
            "DELETE",
            f"/recordings/{recording_id}/bubble_up.json",
            operation="DeleteBubbleUp",
            request_options=request_options,
        )

    async def delete_bubble_up_by_link(
        self, link: BubbleUpLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Remove the current user's bubble-up from a recording (returns 204 No Content).
        Idempotent: popping an absent bubble-up also returns 204.

        Sent to a server-provided BubbleUp link rather than built from ids: the same
        request ``delete_bubble_up`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``bubble_up``; anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The BubbleUp link, as received or rebuilt with ``BubbleUpLink(url)``.
        """
        url = self._link_url(link, kind="BubbleUp", path_suffix="bubble_up")
        await self._request_void(
            OperationInfo(service="bubbleups", operation="delete_bubble_up", is_mutation=True),
            "DELETE",
            url,
            operation="DeleteBubbleUp",
            request_options=request_options,
        )
