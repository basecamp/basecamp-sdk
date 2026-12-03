# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class BoostsService(BaseService):
    def get_boost(self, *, boost_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single boost.

        Args:
            boost_id: The boost id.
        """
        return self._request(
            OperationInfo(service="boosts", operation="get_boost", is_mutation=False, resource_id=boost_id),
            "GET",
            f"/boosts/{boost_id}",
            operation="GetBoost",
            request_options=request_options,
        )

    def update_boost(
        self, *, boost_id: int, content: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Replace the content of a boost. Only the boost's creator may update it: an
        admin updating someone else's boost gets 403 Forbidden, as does any caller
        when comments are closed on the boosted recording. A boost on a deleted
        recording, or in another account, answers 404. A missing or invalid
        `content` answers a bodiless 422. There is no bucket-scoped route.

        Args:
            boost_id: The boost id.
            content: The content.
        """
        return self._request(
            OperationInfo(service="boosts", operation="update_boost", is_mutation=True, resource_id=boost_id),
            "PUT",
            f"/boosts/{boost_id}",
            json_body=self._compact(content=content),
            operation="UpdateBoost",
            request_options=request_options,
        )

    def delete_boost(self, *, boost_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a boost.

        Args:
            boost_id: The boost id.
        """
        self._request_void(
            OperationInfo(service="boosts", operation="delete_boost", is_mutation=True, resource_id=boost_id),
            "DELETE",
            f"/boosts/{boost_id}",
            operation="DeleteBoost",
            request_options=request_options,
        )

    def list_recording_boosts(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List boosts on a recording.

        Args:
            recording_id: The recording id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(
                service="boosts", operation="list_recording_boosts", is_mutation=False, resource_id=recording_id
            ),
            f"/recordings/{recording_id}/boosts.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListRecordingBoosts",
            request_options=request_options,
        )

    def create_recording_boost(
        self, *, recording_id: int, content: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a boost on a recording.

        Args:
            recording_id: The recording id.
            content: The content.
        """
        return self._request(
            OperationInfo(
                service="boosts", operation="create_recording_boost", is_mutation=True, resource_id=recording_id
            ),
            "POST",
            f"/recordings/{recording_id}/boosts.json",
            json_body=self._compact(content=content),
            operation="CreateRecordingBoost",
            request_options=request_options,
        )

    def list_event_boosts(
        self,
        *,
        recording_id: int,
        event_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404.

        Args:
            recording_id: The recording id.
            event_id: The event id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="boosts", operation="list_event_boosts", is_mutation=False, resource_id=event_id),
            f"/recordings/{recording_id}/events/{event_id}/boosts.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListEventBoosts",
            request_options=request_options,
        )

    def create_event_boost(
        self, *, recording_id: int, event_id: int, content: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a boost on a specific event within a recording. Only boostable events accept one: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden, as does an event on a recording whose comments are closed; an event on a recording the person cannot see answers 404.

        Args:
            recording_id: The recording id.
            event_id: The event id.
            content: The content.
        """
        return self._request(
            OperationInfo(service="boosts", operation="create_event_boost", is_mutation=True, resource_id=event_id),
            "POST",
            f"/recordings/{recording_id}/events/{event_id}/boosts.json",
            json_body=self._compact(content=content),
            operation="CreateEventBoost",
            request_options=request_options,
        )


class AsyncBoostsService(AsyncBaseService):
    async def get_boost(self, *, boost_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single boost.

        Args:
            boost_id: The boost id.
        """
        return await self._request(
            OperationInfo(service="boosts", operation="get_boost", is_mutation=False, resource_id=boost_id),
            "GET",
            f"/boosts/{boost_id}",
            operation="GetBoost",
            request_options=request_options,
        )

    async def update_boost(
        self, *, boost_id: int, content: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Replace the content of a boost. Only the boost's creator may update it: an
        admin updating someone else's boost gets 403 Forbidden, as does any caller
        when comments are closed on the boosted recording. A boost on a deleted
        recording, or in another account, answers 404. A missing or invalid
        `content` answers a bodiless 422. There is no bucket-scoped route.

        Args:
            boost_id: The boost id.
            content: The content.
        """
        return await self._request(
            OperationInfo(service="boosts", operation="update_boost", is_mutation=True, resource_id=boost_id),
            "PUT",
            f"/boosts/{boost_id}",
            json_body=self._compact(content=content),
            operation="UpdateBoost",
            request_options=request_options,
        )

    async def delete_boost(self, *, boost_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a boost.

        Args:
            boost_id: The boost id.
        """
        await self._request_void(
            OperationInfo(service="boosts", operation="delete_boost", is_mutation=True, resource_id=boost_id),
            "DELETE",
            f"/boosts/{boost_id}",
            operation="DeleteBoost",
            request_options=request_options,
        )

    async def list_recording_boosts(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List boosts on a recording.

        Args:
            recording_id: The recording id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(
                service="boosts", operation="list_recording_boosts", is_mutation=False, resource_id=recording_id
            ),
            f"/recordings/{recording_id}/boosts.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListRecordingBoosts",
            request_options=request_options,
        )

    async def create_recording_boost(
        self, *, recording_id: int, content: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a boost on a recording.

        Args:
            recording_id: The recording id.
            content: The content.
        """
        return await self._request(
            OperationInfo(
                service="boosts", operation="create_recording_boost", is_mutation=True, resource_id=recording_id
            ),
            "POST",
            f"/recordings/{recording_id}/boosts.json",
            json_body=self._compact(content=content),
            operation="CreateRecordingBoost",
            request_options=request_options,
        )

    async def list_event_boosts(
        self,
        *,
        recording_id: int,
        event_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List boosts on a specific event within a recording. Only boostable events carry boosts: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden; an event on a recording the person cannot see answers 404.

        Args:
            recording_id: The recording id.
            event_id: The event id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="boosts", operation="list_event_boosts", is_mutation=False, resource_id=event_id),
            f"/recordings/{recording_id}/events/{event_id}/boosts.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListEventBoosts",
            request_options=request_options,
        )

    async def create_event_boost(
        self, *, recording_id: int, event_id: int, content: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a boost on a specific event within a recording. Only boostable events accept one: those whose action is completed, adopted, column_changed or moved_in (their JSON includes boosts_count and boosts_url). Any other event answers 403 Forbidden, as does an event on a recording whose comments are closed; an event on a recording the person cannot see answers 404.

        Args:
            recording_id: The recording id.
            event_id: The event id.
            content: The content.
        """
        return await self._request(
            OperationInfo(service="boosts", operation="create_event_boost", is_mutation=True, resource_id=event_id),
            "POST",
            f"/recordings/{recording_id}/events/{event_id}/boosts.json",
            json_body=self._compact(content=content),
            operation="CreateEventBoost",
            request_options=request_options,
        )
