# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class MessageBoardsService(BaseService):
    def get(self, *, board_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a message board.

        Args:
            board_id: The board id.
        """
        return self._request(
            OperationInfo(service="messageboards", operation="get", is_mutation=False, resource_id=board_id),
            "GET",
            f"/message_boards/{board_id}.json",
            operation="GetMessageBoard",
            request_options=request_options,
        )


class AsyncMessageBoardsService(AsyncBaseService):
    async def get(self, *, board_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a message board.

        Args:
            board_id: The board id.
        """
        return await self._request(
            OperationInfo(service="messageboards", operation="get", is_mutation=False, resource_id=board_id),
            "GET",
            f"/message_boards/{board_id}.json",
            operation="GetMessageBoard",
            request_options=request_options,
        )
