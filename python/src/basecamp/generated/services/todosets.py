# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class TodosetsService(BaseService):
    def get(self, *, todoset_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a todoset (container for todolists in a project).

        Args:
            todoset_id: The todoset id.
        """
        return self._request(
            OperationInfo(service="todosets", operation="get", is_mutation=False, resource_id=todoset_id),
            "GET",
            f"/todosets/{todoset_id}.json",
            operation="GetTodoset",
            request_options=request_options,
        )


class AsyncTodosetsService(AsyncBaseService):
    async def get(self, *, todoset_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a todoset (container for todolists in a project).

        Args:
            todoset_id: The todoset id.
        """
        return await self._request(
            OperationInfo(service="todosets", operation="get", is_mutation=False, resource_id=todoset_id),
            "GET",
            f"/todosets/{todoset_id}.json",
            operation="GetTodoset",
            request_options=request_options,
        )
