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
    and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or
    disappear without a major version.
    """

    def create_device(
        self, *, name: str, token: str, platform: str, uuid: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Register this device for push notifications on the current user in this
        account, or refresh its registration. Internal: what Basecamp's own apps
        call on sign-in and whenever the platform hands them a new push token.

        An upsert keyed on the caller and `uuid`: a uuid the caller already
        registered answers that device, with `name`, `token` and `platform` updated
        to what was sent; a new uuid makes a new device. The body is flat, as
        Basecamp's apps send it (bc3 wraps it under `device` itself).

        Answers `401 Unauthorized` with no body, not 404, to a client bc3 does not
        trust, and to a Basecamp-issued token whose grant has ended; a personal
        access token passes. `422` when `platform` is not one bc3 knows or `token`
        is blank.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            name: The device's name as the person would recognize it ("Annie's iPhone").
            token: The push token APNs or FCM issued for this install.
            platform: Which push service `token` belongs to.
            uuid: A stable identifier the app keeps for this install; the upsert key.
        """
        return self._request(
            OperationInfo(service="internal", operation="create_device", is_mutation=True),
            "POST",
            "/internal/devices.json",
            json_body=self._compact(name=name, token=token, platform=platform, uuid=uuid),
            operation="CreateDevice",
            request_options=request_options,
        )

    def get_device(self, *, device_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get one of the current user's registered devices. Internal: Basecamp's own
        apps read their registration back by the id CreateDevice answered.

        Answers `404` for a device that is not the caller's, and `401 Unauthorized`
        with no body, not 404, to a client bc3 does not trust; a personal access
        token passes.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            device_id: The device id.
        """
        return self._request(
            OperationInfo(service="internal", operation="get_device", is_mutation=False, resource_id=device_id),
            "GET",
            f"/internal/devices/{device_id}.json",
            operation="GetDevice",
            request_options=request_options,
        )

    def update_device(
        self,
        *,
        device_id: int,
        name: str | None = None,
        token: str | None = None,
        platform: str | None = None,
        uuid: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Update one of the current user's registered devices: only the members sent
        change. Internal: Basecamp's own apps send a new push token here for a
        device they registered. Answers `204 No Content`; read the device back with
        GetDevice.

        Send at least one member: bc3 answers `400` to a body with none. Answers
        `404` for a device that is not the caller's, `422` for a `platform` bc3 does
        not know or a blank `token`, and `401 Unauthorized` with no body, not 404,
        to a client bc3 does not trust; a personal access token passes.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            device_id: The device id.
            name: The device's name as the person would recognize it.
            token: The push token APNs or FCM issued for this install.
            platform: Which push service `token` belongs to.
            uuid: The install's stable identifier, the key CreateDevice upserts on.
        """
        self._request_void(
            OperationInfo(service="internal", operation="update_device", is_mutation=True, resource_id=device_id),
            "PUT",
            f"/internal/devices/{device_id}.json",
            json_body=self._compact(name=name, token=token, platform=platform, uuid=uuid),
            operation="UpdateDevice",
            request_options=request_options,
        )

    def delete_device(self, *, device_id: int, request_options: RequestOptions | None = None) -> None:
        """Unregister one of the current user's devices, so it gets no more push
        notifications from this account. Internal: what Basecamp's own apps call
        on sign-out. Answers `204 No Content`.

        Answers `404` for a device that is not the caller's, and `401 Unauthorized`
        with no body, not 404, to a client bc3 does not trust; a personal access
        token passes.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            device_id: The device id.
        """
        self._request_void(
            OperationInfo(service="internal", operation="delete_device", is_mutation=True, resource_id=device_id),
            "DELETE",
            f"/internal/devices/{device_id}.json",
            operation="DeleteDevice",
            request_options=request_options,
        )

    def create_reply(self, *, recording_id: int, content: str, request_options: RequestOptions | None = None) -> None:
        """Reply to a recording from its push notification. 204 even when nothing is made.

        Internal: what Basecamp's own apps call when a person answers a
        notification without opening it. The notification carries this path as `reply_url`, without the `.json` the SDK
        sends; bc3 routes both spellings to the same action.

        What it makes depends on the recording: a message gets a new comment; a
        comment gets a new comment on the recording it comments on; a Campfire or
        Ping line gets a new line in the same chat, a plain line rather than a
        reply that quotes it. Any other recording gets nothing, and the answer is
        the same. Answers `204 No Content` either way; nothing made is returned.

        The recording is looked up in this account and must be one the caller can
        see: `404` for one in another account, in a project the caller cannot see,
        or deleted. `403` for a line in an archived Ping. `401 Unauthorized` with
        no body, not 404, to a client bc3 does not trust; a personal access token
        passes. Each call makes something new, so it is not idempotent.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            recording_id: The recording the notification is about.
            content: The reply's text: the new comment's content, or the new chat line's.
        """
        self._request_void(
            OperationInfo(service="internal", operation="create_reply", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/internal/replies/{recording_id}.json",
            json_body=self._compact(content=content),
            operation="CreateReply",
            request_options=request_options,
        )

    def get_navigation_assignments(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the navigation menu's assignments: the current user's prioritized
        assignments and up to ten more that are due soon, recently due, or
        undated. Internal: what Basecamp's own apps render in their assignments
        menu. This endpoint is not paginated.

        Entries are the MyAssignment shape GetMyAssignments returns, built from
        the same partial. The difference is the selection: a step is shown as the
        card that holds it, and an item already among the priorities is left out of
        non_priorities.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.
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

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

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

    def get_time_zone_suggestion(
        self, *, device_time_zone_name: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any] | None:
        """Get the time zone to offer a device in another one, or nothing if none is.

        Internal: Basecamp's own apps ask with their own alert, and change the zone
        with UpdateMyPreferences. There is no zone to offer when the device's clock
        agrees with the current user's for the coming year, or Basecamp doesn't know
        the device's zone.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            device_time_zone_name: The device's IANA time zone, such as `Asia/Tokyo`.
        """
        return self._request(
            OperationInfo(service="internal", operation="get_time_zone_suggestion", is_mutation=False),
            "GET",
            "/my/time_zone_suggestion.json",
            params=self._compact(device_time_zone_name=device_time_zone_name),
            operation="GetTimeZoneSuggestion",
            request_options=request_options,
            may_be_empty=True,
        )


class AsyncInternalService(AsyncBaseService):
    """Service for Internal operations. Internal: first-party clients only (Basecamp's own apps
    and CLI); other OAuth clients are refused (404 or 401). Unstable: may change or
    disappear without a major version.
    """

    async def create_device(
        self, *, name: str, token: str, platform: str, uuid: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Register this device for push notifications on the current user in this
        account, or refresh its registration. Internal: what Basecamp's own apps
        call on sign-in and whenever the platform hands them a new push token.

        An upsert keyed on the caller and `uuid`: a uuid the caller already
        registered answers that device, with `name`, `token` and `platform` updated
        to what was sent; a new uuid makes a new device. The body is flat, as
        Basecamp's apps send it (bc3 wraps it under `device` itself).

        Answers `401 Unauthorized` with no body, not 404, to a client bc3 does not
        trust, and to a Basecamp-issued token whose grant has ended; a personal
        access token passes. `422` when `platform` is not one bc3 knows or `token`
        is blank.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            name: The device's name as the person would recognize it ("Annie's iPhone").
            token: The push token APNs or FCM issued for this install.
            platform: Which push service `token` belongs to.
            uuid: A stable identifier the app keeps for this install; the upsert key.
        """
        return await self._request(
            OperationInfo(service="internal", operation="create_device", is_mutation=True),
            "POST",
            "/internal/devices.json",
            json_body=self._compact(name=name, token=token, platform=platform, uuid=uuid),
            operation="CreateDevice",
            request_options=request_options,
        )

    async def get_device(self, *, device_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get one of the current user's registered devices. Internal: Basecamp's own
        apps read their registration back by the id CreateDevice answered.

        Answers `404` for a device that is not the caller's, and `401 Unauthorized`
        with no body, not 404, to a client bc3 does not trust; a personal access
        token passes.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            device_id: The device id.
        """
        return await self._request(
            OperationInfo(service="internal", operation="get_device", is_mutation=False, resource_id=device_id),
            "GET",
            f"/internal/devices/{device_id}.json",
            operation="GetDevice",
            request_options=request_options,
        )

    async def update_device(
        self,
        *,
        device_id: int,
        name: str | None = None,
        token: str | None = None,
        platform: str | None = None,
        uuid: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Update one of the current user's registered devices: only the members sent
        change. Internal: Basecamp's own apps send a new push token here for a
        device they registered. Answers `204 No Content`; read the device back with
        GetDevice.

        Send at least one member: bc3 answers `400` to a body with none. Answers
        `404` for a device that is not the caller's, `422` for a `platform` bc3 does
        not know or a blank `token`, and `401 Unauthorized` with no body, not 404,
        to a client bc3 does not trust; a personal access token passes.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            device_id: The device id.
            name: The device's name as the person would recognize it.
            token: The push token APNs or FCM issued for this install.
            platform: Which push service `token` belongs to.
            uuid: The install's stable identifier, the key CreateDevice upserts on.
        """
        await self._request_void(
            OperationInfo(service="internal", operation="update_device", is_mutation=True, resource_id=device_id),
            "PUT",
            f"/internal/devices/{device_id}.json",
            json_body=self._compact(name=name, token=token, platform=platform, uuid=uuid),
            operation="UpdateDevice",
            request_options=request_options,
        )

    async def delete_device(self, *, device_id: int, request_options: RequestOptions | None = None) -> None:
        """Unregister one of the current user's devices, so it gets no more push
        notifications from this account. Internal: what Basecamp's own apps call
        on sign-out. Answers `204 No Content`.

        Answers `404` for a device that is not the caller's, and `401 Unauthorized`
        with no body, not 404, to a client bc3 does not trust; a personal access
        token passes.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            device_id: The device id.
        """
        await self._request_void(
            OperationInfo(service="internal", operation="delete_device", is_mutation=True, resource_id=device_id),
            "DELETE",
            f"/internal/devices/{device_id}.json",
            operation="DeleteDevice",
            request_options=request_options,
        )

    async def create_reply(
        self, *, recording_id: int, content: str, request_options: RequestOptions | None = None
    ) -> None:
        """Reply to a recording from its push notification. 204 even when nothing is made.

        Internal: what Basecamp's own apps call when a person answers a
        notification without opening it. The notification carries this path as `reply_url`, without the `.json` the SDK
        sends; bc3 routes both spellings to the same action.

        What it makes depends on the recording: a message gets a new comment; a
        comment gets a new comment on the recording it comments on; a Campfire or
        Ping line gets a new line in the same chat, a plain line rather than a
        reply that quotes it. Any other recording gets nothing, and the answer is
        the same. Answers `204 No Content` either way; nothing made is returned.

        The recording is looked up in this account and must be one the caller can
        see: `404` for one in another account, in a project the caller cannot see,
        or deleted. `403` for a line in an archived Ping. `401 Unauthorized` with
        no body, not 404, to a client bc3 does not trust; a personal access token
        passes. Each call makes something new, so it is not idempotent.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            recording_id: The recording the notification is about.
            content: The reply's text: the new comment's content, or the new chat line's.
        """
        await self._request_void(
            OperationInfo(service="internal", operation="create_reply", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/internal/replies/{recording_id}.json",
            json_body=self._compact(content=content),
            operation="CreateReply",
            request_options=request_options,
        )

    async def get_navigation_assignments(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the navigation menu's assignments: the current user's prioritized
        assignments and up to ten more that are due soon, recently due, or
        undated. Internal: what Basecamp's own apps render in their assignments
        menu. This endpoint is not paginated.

        Entries are the MyAssignment shape GetMyAssignments returns, built from
        the same partial. The difference is the selection: a step is shown as the
        card that holds it, and an item already among the priorities is left out of
        non_priorities.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.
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

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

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

    async def get_time_zone_suggestion(
        self, *, device_time_zone_name: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any] | None:
        """Get the time zone to offer a device in another one, or nothing if none is.

        Internal: Basecamp's own apps ask with their own alert, and change the zone
        with UpdateMyPreferences. There is no zone to offer when the device's clock
        agrees with the current user's for the coming year, or Basecamp doesn't know
        the device's zone.

        Internal: first-party clients only (Basecamp's own apps and CLI); other OAuth clients
        are refused (404 or 401). Unstable: may change or disappear without a major version.

        Args:
            device_time_zone_name: The device's IANA time zone, such as `Asia/Tokyo`.
        """
        return await self._request(
            OperationInfo(service="internal", operation="get_time_zone_suggestion", is_mutation=False),
            "GET",
            "/my/time_zone_suggestion.json",
            params=self._compact(device_time_zone_name=device_time_zone_name),
            operation="GetTimeZoneSuggestion",
            request_options=request_options,
            may_be_empty=True,
        )
