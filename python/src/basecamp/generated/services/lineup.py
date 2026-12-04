# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo


class LineupService(BaseService):
    def list_lineup_markers(self) -> ListResult:
        """List all lineup markers for the account."""
        return self._request_list(
            OperationInfo(service="lineup", operation="list_lineup_markers", is_mutation=False),
            "/lineup/markers.json",
            operation="ListLineupMarkers",
        )

    def create(self, *, name: str, date: str) -> dict[str, Any]:
        """Create a new lineup marker. Returns the created marker.

        Args:
            name: The name.
            date: The date.
        """
        return self._request(
            OperationInfo(service="lineup", operation="create", is_mutation=True),
            "POST",
            "/lineup/markers.json",
            json_body=self._compact(name=name, date=date),
            operation="CreateLineupMarker",
        )

    def update(self, *, marker_id: int, name: str | None = None, date: str | None = None) -> dict[str, Any]:
        """Update an existing lineup marker. Returns the updated marker.

        Args:
            marker_id: The marker id.
            name: The name.
            date: The date.
        """
        return self._request(
            OperationInfo(service="lineup", operation="update", is_mutation=True, resource_id=marker_id),
            "PUT",
            f"/lineup/markers/{marker_id}",
            json_body=self._compact(name=name, date=date),
            operation="UpdateLineupMarker",
        )

    def delete(self, *, marker_id: int) -> None:
        """Delete a lineup marker.

        Args:
            marker_id: The marker id.
        """
        self._request_void(
            OperationInfo(service="lineup", operation="delete", is_mutation=True, resource_id=marker_id),
            "DELETE",
            f"/lineup/markers/{marker_id}",
            operation="DeleteLineupMarker",
        )


class AsyncLineupService(AsyncBaseService):
    async def list_lineup_markers(self) -> ListResult:
        """List all lineup markers for the account."""
        return await self._request_list(
            OperationInfo(service="lineup", operation="list_lineup_markers", is_mutation=False),
            "/lineup/markers.json",
            operation="ListLineupMarkers",
        )

    async def create(self, *, name: str, date: str) -> dict[str, Any]:
        """Create a new lineup marker. Returns the created marker.

        Args:
            name: The name.
            date: The date.
        """
        return await self._request(
            OperationInfo(service="lineup", operation="create", is_mutation=True),
            "POST",
            "/lineup/markers.json",
            json_body=self._compact(name=name, date=date),
            operation="CreateLineupMarker",
        )

    async def update(self, *, marker_id: int, name: str | None = None, date: str | None = None) -> dict[str, Any]:
        """Update an existing lineup marker. Returns the updated marker.

        Args:
            marker_id: The marker id.
            name: The name.
            date: The date.
        """
        return await self._request(
            OperationInfo(service="lineup", operation="update", is_mutation=True, resource_id=marker_id),
            "PUT",
            f"/lineup/markers/{marker_id}",
            json_body=self._compact(name=name, date=date),
            operation="UpdateLineupMarker",
        )

    async def delete(self, *, marker_id: int) -> None:
        """Delete a lineup marker.

        Args:
            marker_id: The marker id.
        """
        await self._request_void(
            OperationInfo(service="lineup", operation="delete", is_mutation=True, resource_id=marker_id),
            "DELETE",
            f"/lineup/markers/{marker_id}",
            operation="DeleteLineupMarker",
        )
