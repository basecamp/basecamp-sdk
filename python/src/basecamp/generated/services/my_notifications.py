# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions
from basecamp.generated.types import UnreadLink


class MyNotificationsService(BaseService):
    def get_my_notification_settings(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current user's notification settings: whether notifications are on,
        and how they are shown. The notifications themselves are GetMyNotifications.
        """
        return self._request(
            OperationInfo(service="mynotifications", operation="get_my_notification_settings", is_mutation=False),
            "GET",
            "/my/notifications.json",
            operation="GetMyNotificationSettings",
            request_options=request_options,
        )

    def enable_my_notifications(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Turn the current user's notifications on. The answered `state` may still be off.

        Ends a snooze, or an off they chose with DisableMyNotifications, and
        returns the settings. It changes nothing else, so the answered `state` is not always `on`: it is
        `off_by_schedule` outside the person's scheduled hours, and `off_de_facto`
        when their email, push and web notifications are each turned off.
        Naturally idempotent: turning on notifications that are on changes nothing
        and answers the same settings. Answers `403` to a caller that is not a
        user, an agent included.
        """
        return self._request(
            OperationInfo(service="mynotifications", operation="enable_my_notifications", is_mutation=True),
            "POST",
            "/my/notifications.json",
            operation="EnableMyNotifications",
            request_options=request_options,
        )

    def update_my_notification_settings(
        self, *, sort_pings_first: bool, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Choose whether Pings come first among the current user's notifications.
        Returns the settings. `sort_pings_first` is the only setting this changes,
        and it must be sent: without a value for it, the answer is 400.

        Args:
            sort_pings_first: Whether Pings sort above other notifications.
        """
        return self._request(
            OperationInfo(service="mynotifications", operation="update_my_notification_settings", is_mutation=True),
            "PUT",
            "/my/notifications.json",
            json_body=self._compact(sort_pings_first=sort_pings_first),
            operation="UpdateMyNotificationSettings",
            request_options=request_options,
        )

    def disable_my_notifications(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Turn the current user's notifications off until they turn them on again.

        EnableMyNotifications turns them on. Returns the settings, with `state`
        `off_by_choice`; a snooze in progress ends with it.

        Naturally idempotent: turning off notifications that are off changes
        nothing and answers the same settings. Answers `403` to a caller that is
        not a user, an agent included.
        """
        return self._request(
            OperationInfo(service="mynotifications", operation="disable_my_notifications", is_mutation=True),
            "DELETE",
            "/my/notifications.json",
            operation="DisableMyNotifications",
            request_options=request_options,
        )

    def snooze_my_notifications(
        self, *, duration: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Snooze the current user's notifications for `duration` seconds.
        Replaces an earlier snooze or a choice to turn them off. Returns the
        settings: `state` is `snoozed`, and `refresh_at` is when the snooze ends. A
        `duration` of 0 or less ends a snooze or an off by choice instead, as
        EnableMyNotifications does. Repeating it makes no second snooze: the one
        snooze restarts, so it ends that much later. Answers `403` to a caller that is
        not a user, an agent included.

        Args:
            duration: How long to snooze for, in seconds.
        """
        return self._request(
            OperationInfo(service="mynotifications", operation="snooze_my_notifications", is_mutation=True),
            "PUT",
            "/my/notifications/snooze.json",
            json_body=self._compact(duration=duration),
            operation="SnoozeMyNotifications",
            request_options=request_options,
        )

    def get_my_notifications(
        self,
        *,
        page: int | None = None,
        limit_bubble_ups: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get the current user's notifications (the "Hey!" menu in Basecamp 4).
        Notifications are grouped into unreads, reads, bubble-ups, and
        scheduled bubble-ups (`memories` remains as an always-empty
        placeholder on BC5). Reads are paginated (50 per page). Unreads are
        capped at 100. Bubble-ups are capped per `limit_bubble_ups`.

        Args:
            page: Page number for paginating through read items. Defaults to 1. This operation is
                not auto-paginated in any SDK, so a page is returned as asked for and later pages
                are not followed.
            limit_bubble_ups: Set to true to cap `bubble_ups` at 2 current bubble-ups and omit the
                `scheduled_bubble_ups` key entirely. Defaults to false. Use the dedicated bubble-ups
                endpoint (GetBubbleUps) to page through all current and scheduled bubble-ups.
        """
        return self._request(
            OperationInfo(service="mynotifications", operation="get_my_notifications", is_mutation=False),
            "GET",
            "/my/readings.json",
            params=self._compact(page=page, limit_bubble_ups=limit_bubble_ups),
            operation="GetMyNotifications",
            request_options=request_options,
        )

    def get_bubble_ups(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
        Current bubble-ups are returned first, ordered by most recently bubbled up;
        scheduled bubble-ups follow, ordered by scheduled bubble-up time. Each item
        uses the same notification object shape as GetMyNotifications.

        Args:
            page: Page number. Defaults to 1. A positive value selects exactly that page, not a
                starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="mynotifications", operation="get_bubble_ups", is_mutation=False),
            "/my/readings/bubble_ups.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetBubbleUps",
            request_options=request_options,
        )

    def get_bubble_ups_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
        Current bubble-ups are returned first, ordered by most recently bubbled up;
        scheduled bubble-ups follow, ordered by scheduled bubble-up time. Each item
        uses the same notification object shape as GetMyNotifications.

        Single-page read of ``get_bubble_ups``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            page: Page number. Defaults to 1. A positive value selects exactly that page, not a
                starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="mynotifications", operation="get_bubble_ups", is_mutation=False),
            "/my/readings/bubble_ups.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetBubbleUps",
            request_options=request_options,
        )

    def get_my_unreads(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """Get what is unread for the current user, one short entry each: enough to
        badge or clear items an app already shows, where GetMyNotifications carries
        everything a notifications menu shows. All of it is answered at once; this
        endpoint is not paginated.
        """
        return self._request_list(
            OperationInfo(service="mynotifications", operation="get_my_unreads", is_mutation=False),
            "/my/unreads.json",
            operation="GetMyUnreads",
            request_options=request_options,
        )

    def mark_as_read(self, *, readables: list[str], request_options: RequestOptions | None = None) -> None:
        """Mark specified items as read.

        A batch is capped at 500 readables; a larger one is refused with 422
        before any per-item work (bc3 `f3437f5c732`).

        Args:
            readables: Array of readable_sgid values identifying the items to mark as read. At most
                500 per request.
        """
        self._request_void(
            OperationInfo(service="mynotifications", operation="mark_as_read", is_mutation=True),
            "PUT",
            "/my/unreads.json",
            json_body=self._compact(readables=readables),
            operation="MarkAsRead",
            request_options=request_options,
        )

    def mark_readable_unread(self, *, readable_sgid: str, request_options: RequestOptions | None = None) -> None:
        """Mark one readable unread for the current user, by its `readable_sgid`.
        Answers 200 with an empty body. A readable already unread is left as is.

        This is the route an `unread_url` names; prefer the link method on the
        notification's typed unread link.

        Args:
            readable_sgid: The readable's signed global id (`readable_sgid`).
        """
        self._request_void(
            OperationInfo(service="mynotifications", operation="mark_readable_unread", is_mutation=True),
            "POST",
            f"/my/unreads/{self._path_segment(readable_sgid)}.json",
            operation="MarkReadableUnread",
            request_options=request_options,
        )

    def mark_readable_unread_by_link(self, link: UnreadLink, *, request_options: RequestOptions | None = None) -> None:
        """Mark one readable unread for the current user, by its `readable_sgid`.
        Answers 200 with an empty body. A readable already unread is left as is.

        Sent to a server-provided Unread link rather than built from ids: the same
        request ``mark_readable_unread`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``my/unreads/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Unread link, as received or rebuilt with ``UnreadLink(url)``.
        """
        url = self._link_url(link, kind="Unread", path_suffix="my/unreads/*")
        self._request_void(
            OperationInfo(service="mynotifications", operation="mark_readable_unread", is_mutation=True),
            "POST",
            url,
            operation="MarkReadableUnread",
            request_options=request_options,
        )

    def mark_readable_read(self, *, readable_sgid: str, request_options: RequestOptions | None = None) -> None:
        """Mark one readable read for the current user, by its `readable_sgid`.
        Answers 200 with an empty body. A readable already read is left as is.

        This is the route an `unread_url` names; prefer the link method on the
        notification's typed unread link. MarkAsRead marks a batch.

        Args:
            readable_sgid: The readable's signed global id (`readable_sgid`).
        """
        self._request_void(
            OperationInfo(service="mynotifications", operation="mark_readable_read", is_mutation=True),
            "DELETE",
            f"/my/unreads/{self._path_segment(readable_sgid)}.json",
            operation="MarkReadableRead",
            request_options=request_options,
        )

    def mark_readable_read_by_link(self, link: UnreadLink, *, request_options: RequestOptions | None = None) -> None:
        """Mark one readable read for the current user, by its `readable_sgid`.
        Answers 200 with an empty body. A readable already read is left as is.

        Sent to a server-provided Unread link rather than built from ids: the same
        request ``mark_readable_read`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``my/unreads/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Unread link, as received or rebuilt with ``UnreadLink(url)``.
        """
        url = self._link_url(link, kind="Unread", path_suffix="my/unreads/*")
        self._request_void(
            OperationInfo(service="mynotifications", operation="mark_readable_read", is_mutation=True),
            "DELETE",
            url,
            operation="MarkReadableRead",
            request_options=request_options,
        )


class AsyncMyNotificationsService(AsyncBaseService):
    async def get_my_notification_settings(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current user's notification settings: whether notifications are on,
        and how they are shown. The notifications themselves are GetMyNotifications.
        """
        return await self._request(
            OperationInfo(service="mynotifications", operation="get_my_notification_settings", is_mutation=False),
            "GET",
            "/my/notifications.json",
            operation="GetMyNotificationSettings",
            request_options=request_options,
        )

    async def enable_my_notifications(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Turn the current user's notifications on. The answered `state` may still be off.

        Ends a snooze, or an off they chose with DisableMyNotifications, and
        returns the settings. It changes nothing else, so the answered `state` is not always `on`: it is
        `off_by_schedule` outside the person's scheduled hours, and `off_de_facto`
        when their email, push and web notifications are each turned off.
        Naturally idempotent: turning on notifications that are on changes nothing
        and answers the same settings. Answers `403` to a caller that is not a
        user, an agent included.
        """
        return await self._request(
            OperationInfo(service="mynotifications", operation="enable_my_notifications", is_mutation=True),
            "POST",
            "/my/notifications.json",
            operation="EnableMyNotifications",
            request_options=request_options,
        )

    async def update_my_notification_settings(
        self, *, sort_pings_first: bool, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Choose whether Pings come first among the current user's notifications.
        Returns the settings. `sort_pings_first` is the only setting this changes,
        and it must be sent: without a value for it, the answer is 400.

        Args:
            sort_pings_first: Whether Pings sort above other notifications.
        """
        return await self._request(
            OperationInfo(service="mynotifications", operation="update_my_notification_settings", is_mutation=True),
            "PUT",
            "/my/notifications.json",
            json_body=self._compact(sort_pings_first=sort_pings_first),
            operation="UpdateMyNotificationSettings",
            request_options=request_options,
        )

    async def disable_my_notifications(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Turn the current user's notifications off until they turn them on again.

        EnableMyNotifications turns them on. Returns the settings, with `state`
        `off_by_choice`; a snooze in progress ends with it.

        Naturally idempotent: turning off notifications that are off changes
        nothing and answers the same settings. Answers `403` to a caller that is
        not a user, an agent included.
        """
        return await self._request(
            OperationInfo(service="mynotifications", operation="disable_my_notifications", is_mutation=True),
            "DELETE",
            "/my/notifications.json",
            operation="DisableMyNotifications",
            request_options=request_options,
        )

    async def snooze_my_notifications(
        self, *, duration: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Snooze the current user's notifications for `duration` seconds.
        Replaces an earlier snooze or a choice to turn them off. Returns the
        settings: `state` is `snoozed`, and `refresh_at` is when the snooze ends. A
        `duration` of 0 or less ends a snooze or an off by choice instead, as
        EnableMyNotifications does. Repeating it makes no second snooze: the one
        snooze restarts, so it ends that much later. Answers `403` to a caller that is
        not a user, an agent included.

        Args:
            duration: How long to snooze for, in seconds.
        """
        return await self._request(
            OperationInfo(service="mynotifications", operation="snooze_my_notifications", is_mutation=True),
            "PUT",
            "/my/notifications/snooze.json",
            json_body=self._compact(duration=duration),
            operation="SnoozeMyNotifications",
            request_options=request_options,
        )

    async def get_my_notifications(
        self,
        *,
        page: int | None = None,
        limit_bubble_ups: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get the current user's notifications (the "Hey!" menu in Basecamp 4).
        Notifications are grouped into unreads, reads, bubble-ups, and
        scheduled bubble-ups (`memories` remains as an always-empty
        placeholder on BC5). Reads are paginated (50 per page). Unreads are
        capped at 100. Bubble-ups are capped per `limit_bubble_ups`.

        Args:
            page: Page number for paginating through read items. Defaults to 1. This operation is
                not auto-paginated in any SDK, so a page is returned as asked for and later pages
                are not followed.
            limit_bubble_ups: Set to true to cap `bubble_ups` at 2 current bubble-ups and omit the
                `scheduled_bubble_ups` key entirely. Defaults to false. Use the dedicated bubble-ups
                endpoint (GetBubbleUps) to page through all current and scheduled bubble-ups.
        """
        return await self._request(
            OperationInfo(service="mynotifications", operation="get_my_notifications", is_mutation=False),
            "GET",
            "/my/readings.json",
            params=self._compact(page=page, limit_bubble_ups=limit_bubble_ups),
            operation="GetMyNotifications",
            request_options=request_options,
        )

    async def get_bubble_ups(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
        Current bubble-ups are returned first, ordered by most recently bubbled up;
        scheduled bubble-ups follow, ordered by scheduled bubble-up time. Each item
        uses the same notification object shape as GetMyNotifications.

        Args:
            page: Page number. Defaults to 1. A positive value selects exactly that page, not a
                starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="mynotifications", operation="get_bubble_ups", is_mutation=False),
            "/my/readings/bubble_ups.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="GetBubbleUps",
            request_options=request_options,
        )

    async def get_bubble_ups_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """Get the current user's current and scheduled bubble-ups (paginated, 50 per page).
        Current bubble-ups are returned first, ordered by most recently bubbled up;
        scheduled bubble-ups follow, ordered by scheduled bubble-up time. Each item
        uses the same notification object shape as GetMyNotifications.

        Single-page read of ``get_bubble_ups``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            page: Page number. Defaults to 1. A positive value selects exactly that page, not a
                starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="mynotifications", operation="get_bubble_ups", is_mutation=False),
            "/my/readings/bubble_ups.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="GetBubbleUps",
            request_options=request_options,
        )

    async def get_my_unreads(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """Get what is unread for the current user, one short entry each: enough to
        badge or clear items an app already shows, where GetMyNotifications carries
        everything a notifications menu shows. All of it is answered at once; this
        endpoint is not paginated.
        """
        return await self._request_list(
            OperationInfo(service="mynotifications", operation="get_my_unreads", is_mutation=False),
            "/my/unreads.json",
            operation="GetMyUnreads",
            request_options=request_options,
        )

    async def mark_as_read(self, *, readables: list[str], request_options: RequestOptions | None = None) -> None:
        """Mark specified items as read.

        A batch is capped at 500 readables; a larger one is refused with 422
        before any per-item work (bc3 `f3437f5c732`).

        Args:
            readables: Array of readable_sgid values identifying the items to mark as read. At most
                500 per request.
        """
        await self._request_void(
            OperationInfo(service="mynotifications", operation="mark_as_read", is_mutation=True),
            "PUT",
            "/my/unreads.json",
            json_body=self._compact(readables=readables),
            operation="MarkAsRead",
            request_options=request_options,
        )

    async def mark_readable_unread(self, *, readable_sgid: str, request_options: RequestOptions | None = None) -> None:
        """Mark one readable unread for the current user, by its `readable_sgid`.
        Answers 200 with an empty body. A readable already unread is left as is.

        This is the route an `unread_url` names; prefer the link method on the
        notification's typed unread link.

        Args:
            readable_sgid: The readable's signed global id (`readable_sgid`).
        """
        await self._request_void(
            OperationInfo(service="mynotifications", operation="mark_readable_unread", is_mutation=True),
            "POST",
            f"/my/unreads/{self._path_segment(readable_sgid)}.json",
            operation="MarkReadableUnread",
            request_options=request_options,
        )

    async def mark_readable_unread_by_link(
        self, link: UnreadLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Mark one readable unread for the current user, by its `readable_sgid`.
        Answers 200 with an empty body. A readable already unread is left as is.

        Sent to a server-provided Unread link rather than built from ids: the same
        request ``mark_readable_unread`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``my/unreads/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Unread link, as received or rebuilt with ``UnreadLink(url)``.
        """
        url = self._link_url(link, kind="Unread", path_suffix="my/unreads/*")
        await self._request_void(
            OperationInfo(service="mynotifications", operation="mark_readable_unread", is_mutation=True),
            "POST",
            url,
            operation="MarkReadableUnread",
            request_options=request_options,
        )

    async def mark_readable_read(self, *, readable_sgid: str, request_options: RequestOptions | None = None) -> None:
        """Mark one readable read for the current user, by its `readable_sgid`.
        Answers 200 with an empty body. A readable already read is left as is.

        This is the route an `unread_url` names; prefer the link method on the
        notification's typed unread link. MarkAsRead marks a batch.

        Args:
            readable_sgid: The readable's signed global id (`readable_sgid`).
        """
        await self._request_void(
            OperationInfo(service="mynotifications", operation="mark_readable_read", is_mutation=True),
            "DELETE",
            f"/my/unreads/{self._path_segment(readable_sgid)}.json",
            operation="MarkReadableRead",
            request_options=request_options,
        )

    async def mark_readable_read_by_link(
        self, link: UnreadLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Mark one readable read for the current user, by its `readable_sgid`.
        Answers 200 with an empty body. A readable already read is left as is.

        Sent to a server-provided Unread link rather than built from ids: the same
        request ``mark_readable_read`` makes, to the link's URL verbatim (SPEC section
        24). The link must be an absolute URL on the configured origin (a link Basecamp
        wrote on its app host is moved onto it), in this client's account, ending in
        ``my/unreads/*``; anything else raises ``UsageError`` before any request or
        hook.

        Args:
            link: The Unread link, as received or rebuilt with ``UnreadLink(url)``.
        """
        url = self._link_url(link, kind="Unread", path_suffix="my/unreads/*")
        await self._request_void(
            OperationInfo(service="mynotifications", operation="mark_readable_read", is_mutation=True),
            "DELETE",
            url,
            operation="MarkReadableRead",
            request_options=request_options,
        )
