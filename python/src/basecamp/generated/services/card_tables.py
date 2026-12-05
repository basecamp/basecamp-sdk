# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class CardTablesService(BaseService):
    def get(self, *, card_table_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a card table by ID.

        Args:
            card_table_id: The card table id.
        """
        return self._request(
            OperationInfo(service="cardtables", operation="get", is_mutation=False, resource_id=card_table_id),
            "GET",
            f"/card_tables/{card_table_id}.json",
            operation="GetCardTable",
            request_options=request_options,
        )


class AsyncCardTablesService(AsyncBaseService):
    async def get(self, *, card_table_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a card table by ID.

        Args:
            card_table_id: The card table id.
        """
        return await self._request(
            OperationInfo(service="cardtables", operation="get", is_mutation=False, resource_id=card_table_id),
            "GET",
            f"/card_tables/{card_table_id}.json",
            operation="GetCardTable",
            request_options=request_options,
        )
