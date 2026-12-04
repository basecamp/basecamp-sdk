# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult
from basecamp.hooks import OperationInfo


class TodolistGroupsService(BaseService):
    def reposition(self, *, group_id: int, position: int) -> None:
        """Reposition a todolist group.

        Args:
            group_id: The group id.
            position: The position.
        """
        self._request_void(
            OperationInfo(service="todolistgroups", operation="reposition", is_mutation=True, resource_id=group_id),
            "PUT",
            f"/todolists/groups/{group_id}/position.json",
            json_body=self._compact(position=position),
            operation="RepositionTodolistGroup",
        )

    def list(self, *, todolist_id: int, page: int | None = None, max_items: int | None = None) -> ListResult:
        """List groups in a todolist.

        Args:
            todolist_id: The todolist id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="todolistgroups", operation="list", is_mutation=False, resource_id=todolist_id),
            f"/todolists/{todolist_id}/groups.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListTodolistGroups",
        )

    def create(self, *, todolist_id: int, name: str) -> dict[str, Any]:
        """Create a new group in a todolist.

        Args:
            todolist_id: The todolist id.
            name: The name.
        """
        return self._request(
            OperationInfo(service="todolistgroups", operation="create", is_mutation=True, resource_id=todolist_id),
            "POST",
            f"/todolists/{todolist_id}/groups.json",
            json_body=self._compact(name=name),
            operation="CreateTodolistGroup",
        )

    def ungroup_todolist_group(self, *, todolist_id: int, group_id: int) -> None:
        """Ungroup a to-do list group: move its to-dos into the list that holds it and
        trash the now-empty group (returns 204 No Content).

        The `ungroup=true` query parameter is part of the operation's URI rather
        than an input, so a caller cannot leave it off: the same route without it
        archives the group instead, and with `status=trashed` trashes it with its
        to-dos (TrashRecording covers that). A group that still carries comments is
        left in place, emptied, rather than trashed.

        Args:
            todolist_id: The to-do list that holds the group.
            group_id: The group id.
        """
        self._request_void(
            OperationInfo(
                service="todolistgroups", operation="ungroup_todolist_group", is_mutation=True, resource_id=group_id
            ),
            "DELETE",
            f"/todolists/{todolist_id}/groups/{group_id}?ungroup=true",
            operation="UngroupTodolistGroup",
        )


class AsyncTodolistGroupsService(AsyncBaseService):
    async def reposition(self, *, group_id: int, position: int) -> None:
        """Reposition a todolist group.

        Args:
            group_id: The group id.
            position: The position.
        """
        await self._request_void(
            OperationInfo(service="todolistgroups", operation="reposition", is_mutation=True, resource_id=group_id),
            "PUT",
            f"/todolists/groups/{group_id}/position.json",
            json_body=self._compact(position=position),
            operation="RepositionTodolistGroup",
        )

    async def list(self, *, todolist_id: int, page: int | None = None, max_items: int | None = None) -> ListResult:
        """List groups in a todolist.

        Args:
            todolist_id: The todolist id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="todolistgroups", operation="list", is_mutation=False, resource_id=todolist_id),
            f"/todolists/{todolist_id}/groups.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListTodolistGroups",
        )

    async def create(self, *, todolist_id: int, name: str) -> dict[str, Any]:
        """Create a new group in a todolist.

        Args:
            todolist_id: The todolist id.
            name: The name.
        """
        return await self._request(
            OperationInfo(service="todolistgroups", operation="create", is_mutation=True, resource_id=todolist_id),
            "POST",
            f"/todolists/{todolist_id}/groups.json",
            json_body=self._compact(name=name),
            operation="CreateTodolistGroup",
        )

    async def ungroup_todolist_group(self, *, todolist_id: int, group_id: int) -> None:
        """Ungroup a to-do list group: move its to-dos into the list that holds it and
        trash the now-empty group (returns 204 No Content).

        The `ungroup=true` query parameter is part of the operation's URI rather
        than an input, so a caller cannot leave it off: the same route without it
        archives the group instead, and with `status=trashed` trashes it with its
        to-dos (TrashRecording covers that). A group that still carries comments is
        left in place, emptied, rather than trashed.

        Args:
            todolist_id: The to-do list that holds the group.
            group_id: The group id.
        """
        await self._request_void(
            OperationInfo(
                service="todolistgroups", operation="ungroup_todolist_group", is_mutation=True, resource_id=group_id
            ),
            "DELETE",
            f"/todolists/{todolist_id}/groups/{group_id}?ungroup=true",
            operation="UngroupTodolistGroup",
        )
