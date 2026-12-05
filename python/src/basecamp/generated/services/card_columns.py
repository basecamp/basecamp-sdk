# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class CardColumnsService(BaseService):
    def set_color(
        self, *, bucket_id: int, column_id: int, color: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Set the color of a column.

        Args:
            bucket_id: The bucket id.
            column_id: The column id.
            color: Valid colors: white, red, orange, yellow, green, blue, aqua, purple, gray, pink,
                brown
        """
        return self._request(
            OperationInfo(
                service="cardcolumns",
                operation="set_color",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=column_id,
            ),
            "PUT",
            f"/buckets/{bucket_id}/card_tables/columns/{column_id}/color.json",
            json_body=self._compact(color=color),
            operation="SetCardColumnColor",
            request_options=request_options,
        )

    def enable_on_hold(
        self, *, bucket_id: int, column_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Enable on-hold section in a column.

        Args:
            bucket_id: The bucket id.
            column_id: The column id.
        """
        return self._request(
            OperationInfo(
                service="cardcolumns",
                operation="enable_on_hold",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=column_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/card_tables/columns/{column_id}/on_hold.json",
            operation="EnableCardColumnOnHold",
            request_options=request_options,
        )

    def disable_on_hold(
        self, *, bucket_id: int, column_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Disable on-hold section in a column.

        Args:
            bucket_id: The bucket id.
            column_id: The column id.
        """
        return self._request(
            OperationInfo(
                service="cardcolumns",
                operation="disable_on_hold",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=column_id,
            ),
            "DELETE",
            f"/buckets/{bucket_id}/card_tables/columns/{column_id}/on_hold.json",
            operation="DisableCardColumnOnHold",
            request_options=request_options,
        )

    def get(self, *, column_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a card column by ID.

        Args:
            column_id: The column id.
        """
        return self._request(
            OperationInfo(service="cardcolumns", operation="get", is_mutation=False, resource_id=column_id),
            "GET",
            f"/card_tables/columns/{column_id}.json",
            operation="GetCardColumn",
            request_options=request_options,
        )

    def update(
        self,
        *,
        column_id: int,
        title: str | None = None,
        description: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing column.

        Args:
            column_id: The column id.
            title: The title.
            description: The description.
        """
        return self._request(
            OperationInfo(service="cardcolumns", operation="update", is_mutation=True, resource_id=column_id),
            "PUT",
            f"/card_tables/columns/{column_id}.json",
            json_body=self._compact(title=title, description=description),
            operation="UpdateCardColumn",
            request_options=request_options,
        )

    def subscribe_to_column(self, *, column_id: int, request_options: RequestOptions | None = None) -> None:
        """Subscribe to a card column (watch for changes).

        Args:
            column_id: The column id.
        """
        self._request_void(
            OperationInfo(
                service="cardcolumns", operation="subscribe_to_column", is_mutation=True, resource_id=column_id
            ),
            "POST",
            f"/card_tables/lists/{column_id}/subscription.json",
            operation="SubscribeToCardColumn",
            request_options=request_options,
        )

    def unsubscribe_from_column(self, *, column_id: int, request_options: RequestOptions | None = None) -> None:
        """Unsubscribe from a card column (stop watching for changes).

        Args:
            column_id: The column id.
        """
        self._request_void(
            OperationInfo(
                service="cardcolumns", operation="unsubscribe_from_column", is_mutation=True, resource_id=column_id
            ),
            "DELETE",
            f"/card_tables/lists/{column_id}/subscription.json",
            operation="UnsubscribeFromCardColumn",
            request_options=request_options,
        )

    def create(
        self,
        *,
        card_table_id: int,
        title: str,
        description: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a column in a card table.

        Args:
            card_table_id: The card table id.
            title: The title.
            description: The description.
        """
        return self._request(
            OperationInfo(service="cardcolumns", operation="create", is_mutation=True, resource_id=card_table_id),
            "POST",
            f"/card_tables/{card_table_id}/columns.json",
            json_body=self._compact(title=title, description=description),
            operation="CreateCardColumn",
            request_options=request_options,
        )

    def move(
        self,
        *,
        card_table_id: int,
        source_id: int,
        target_id: int,
        position: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Move a column to a slot within its card table. target_id is the card table's own id (the same as cardTableId), not a column; position is the 1-based slot among the columns, not counting Triage, Not Now or Done.

        Args:
            card_table_id: The card table id.
            source_id: The column to move.
            target_id: The card table the column moves within: the same id as `cardTableId`.
                Basecamp refuses any other destination, a column included, with 422.
            position: 1-based slot among the card table's columns, not counting Triage, Not Now or
                Done. 1 puts the column first; a slot past the last puts it last. Default: 1.
        """
        self._request_void(
            OperationInfo(service="cardcolumns", operation="move", is_mutation=True, resource_id=card_table_id),
            "POST",
            f"/card_tables/{card_table_id}/moves.json",
            json_body=self._compact(source_id=source_id, target_id=target_id, position=position),
            operation="MoveCardColumn",
            request_options=request_options,
        )


class AsyncCardColumnsService(AsyncBaseService):
    async def set_color(
        self, *, bucket_id: int, column_id: int, color: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Set the color of a column.

        Args:
            bucket_id: The bucket id.
            column_id: The column id.
            color: Valid colors: white, red, orange, yellow, green, blue, aqua, purple, gray, pink,
                brown
        """
        return await self._request(
            OperationInfo(
                service="cardcolumns",
                operation="set_color",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=column_id,
            ),
            "PUT",
            f"/buckets/{bucket_id}/card_tables/columns/{column_id}/color.json",
            json_body=self._compact(color=color),
            operation="SetCardColumnColor",
            request_options=request_options,
        )

    async def enable_on_hold(
        self, *, bucket_id: int, column_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Enable on-hold section in a column.

        Args:
            bucket_id: The bucket id.
            column_id: The column id.
        """
        return await self._request(
            OperationInfo(
                service="cardcolumns",
                operation="enable_on_hold",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=column_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/card_tables/columns/{column_id}/on_hold.json",
            operation="EnableCardColumnOnHold",
            request_options=request_options,
        )

    async def disable_on_hold(
        self, *, bucket_id: int, column_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Disable on-hold section in a column.

        Args:
            bucket_id: The bucket id.
            column_id: The column id.
        """
        return await self._request(
            OperationInfo(
                service="cardcolumns",
                operation="disable_on_hold",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=column_id,
            ),
            "DELETE",
            f"/buckets/{bucket_id}/card_tables/columns/{column_id}/on_hold.json",
            operation="DisableCardColumnOnHold",
            request_options=request_options,
        )

    async def get(self, *, column_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a card column by ID.

        Args:
            column_id: The column id.
        """
        return await self._request(
            OperationInfo(service="cardcolumns", operation="get", is_mutation=False, resource_id=column_id),
            "GET",
            f"/card_tables/columns/{column_id}.json",
            operation="GetCardColumn",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        column_id: int,
        title: str | None = None,
        description: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing column.

        Args:
            column_id: The column id.
            title: The title.
            description: The description.
        """
        return await self._request(
            OperationInfo(service="cardcolumns", operation="update", is_mutation=True, resource_id=column_id),
            "PUT",
            f"/card_tables/columns/{column_id}.json",
            json_body=self._compact(title=title, description=description),
            operation="UpdateCardColumn",
            request_options=request_options,
        )

    async def subscribe_to_column(self, *, column_id: int, request_options: RequestOptions | None = None) -> None:
        """Subscribe to a card column (watch for changes).

        Args:
            column_id: The column id.
        """
        await self._request_void(
            OperationInfo(
                service="cardcolumns", operation="subscribe_to_column", is_mutation=True, resource_id=column_id
            ),
            "POST",
            f"/card_tables/lists/{column_id}/subscription.json",
            operation="SubscribeToCardColumn",
            request_options=request_options,
        )

    async def unsubscribe_from_column(self, *, column_id: int, request_options: RequestOptions | None = None) -> None:
        """Unsubscribe from a card column (stop watching for changes).

        Args:
            column_id: The column id.
        """
        await self._request_void(
            OperationInfo(
                service="cardcolumns", operation="unsubscribe_from_column", is_mutation=True, resource_id=column_id
            ),
            "DELETE",
            f"/card_tables/lists/{column_id}/subscription.json",
            operation="UnsubscribeFromCardColumn",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        card_table_id: int,
        title: str,
        description: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a column in a card table.

        Args:
            card_table_id: The card table id.
            title: The title.
            description: The description.
        """
        return await self._request(
            OperationInfo(service="cardcolumns", operation="create", is_mutation=True, resource_id=card_table_id),
            "POST",
            f"/card_tables/{card_table_id}/columns.json",
            json_body=self._compact(title=title, description=description),
            operation="CreateCardColumn",
            request_options=request_options,
        )

    async def move(
        self,
        *,
        card_table_id: int,
        source_id: int,
        target_id: int,
        position: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Move a column to a slot within its card table. target_id is the card table's own id (the same as cardTableId), not a column; position is the 1-based slot among the columns, not counting Triage, Not Now or Done.

        Args:
            card_table_id: The card table id.
            source_id: The column to move.
            target_id: The card table the column moves within: the same id as `cardTableId`.
                Basecamp refuses any other destination, a column included, with 422.
            position: 1-based slot among the card table's columns, not counting Triage, Not Now or
                Done. 1 puts the column first; a slot past the last puts it last. Default: 1.
        """
        await self._request_void(
            OperationInfo(service="cardcolumns", operation="move", is_mutation=True, resource_id=card_table_id),
            "POST",
            f"/card_tables/{card_table_id}/moves.json",
            json_body=self._compact(source_id=source_id, target_id=target_id, position=position),
            operation="MoveCardColumn",
            request_options=request_options,
        )
