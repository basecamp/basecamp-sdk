# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.errors import UsageError
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class TodolistGroupsService(BaseService):
    def update(
        self,
        *,
        bucket_id: int,
        todolist_id: int,
        group_id: int,
        color: str,
        name: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Set a to-do list group's color, and optionally its name, on the group's own route.

        The server sets the color from every request, so one without `color` clears it.
        That makes `color` required here: send the group's current color to keep it, or
        "" to clear it.

        Sending only `color` leaves the name and description alone. Sending `name` too
        erases the group's description, which this route can't carry. To rename a group
        and keep its description, use the merge-safe update of the to-do lists service,
        which takes a group's ID and never touches its color.

        Args:
            bucket_id: The project that holds the group.
            todolist_id: The to-do list that holds the group.
            group_id: The group id.
            color: The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray,
                pink or brown, or "" to clear it. Anything else is a 422.
            name: The group's new name. Omitted, the name and description stay as they are. Sent, it
                erases the group's description.
        """
        if color is None:
            raise UsageError("color is required")
        return self._request(
            OperationInfo(
                service="todolistgroups",
                operation="update",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=group_id,
            ),
            "PUT",
            f"/buckets/{bucket_id}/todolists/{todolist_id}/groups/{group_id}.json",
            json_body=self._compact(color=color, name=name),
            operation="UpdateTodolistGroup",
            request_options=request_options,
        )

    def reposition(
        self,
        *,
        group_id: int,
        position: int,
        parent_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Reposition a to-do list group within its list, or move it to another list in
        the same project with `parent_id`.

        Args:
            group_id: The group id.
            position: 1-based index among the list's groups
            parent_id: A to-do list in the same project to move the group into instead of the list
                that holds it. Omitted, the group stays in its list. 422 when it isn't one. An
                archived list answers 204 too, and the group isn't moved.
        """
        self._request_void(
            OperationInfo(service="todolistgroups", operation="reposition", is_mutation=True, resource_id=group_id),
            "PUT",
            f"/todolists/groups/{group_id}/position.json",
            json_body=self._compact(position=position, parent_id=parent_id),
            operation="RepositionTodolistGroup",
            request_options=request_options,
        )

    def list(
        self,
        *,
        todolist_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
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
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        todolist_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List groups in a todolist.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            todolist_id: The todolist id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="todolistgroups", operation="list", is_mutation=False, resource_id=todolist_id),
            f"/todolists/{todolist_id}/groups.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListTodolistGroups",
            request_options=request_options,
        )

    def create(
        self, *, todolist_id: int, name: str, color: str | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a new group in a todolist.

        Args:
            todolist_id: The todolist id.
            name: The name.
            color: The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray,
                pink or brown. Anything else is a 422.
        """
        return self._request(
            OperationInfo(service="todolistgroups", operation="create", is_mutation=True, resource_id=todolist_id),
            "POST",
            f"/todolists/{todolist_id}/groups.json",
            json_body=self._compact(name=name, color=color),
            operation="CreateTodolistGroup",
            request_options=request_options,
        )

    def ungroup_todolist_group(
        self,
        *,
        todolist_id: int,
        group_id: int,
        parent_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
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
            parent_id: Another to-do list, or a group, in the same project to move the to-dos into
                instead of the list that holds the group. BC3 looks it up among the project's to-do
                lists, groups included, and answers 404 when it isn't one.
        """
        self._request_void(
            OperationInfo(
                service="todolistgroups", operation="ungroup_todolist_group", is_mutation=True, resource_id=group_id
            ),
            "DELETE",
            f"/todolists/{todolist_id}/groups/{group_id}.json",
            params={"ungroup": "true", **self._compact(parent_id=parent_id)},
            operation="UngroupTodolistGroup",
            request_options=request_options,
        )


class AsyncTodolistGroupsService(AsyncBaseService):
    async def update(
        self,
        *,
        bucket_id: int,
        todolist_id: int,
        group_id: int,
        color: str,
        name: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Set a to-do list group's color, and optionally its name, on the group's own route.

        The server sets the color from every request, so one without `color` clears it.
        That makes `color` required here: send the group's current color to keep it, or
        "" to clear it.

        Sending only `color` leaves the name and description alone. Sending `name` too
        erases the group's description, which this route can't carry. To rename a group
        and keep its description, use the merge-safe update of the to-do lists service,
        which takes a group's ID and never touches its color.

        Args:
            bucket_id: The project that holds the group.
            todolist_id: The to-do list that holds the group.
            group_id: The group id.
            color: The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray,
                pink or brown, or "" to clear it. Anything else is a 422.
            name: The group's new name. Omitted, the name and description stay as they are. Sent, it
                erases the group's description.
        """
        if color is None:
            raise UsageError("color is required")
        return await self._request(
            OperationInfo(
                service="todolistgroups",
                operation="update",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=group_id,
            ),
            "PUT",
            f"/buckets/{bucket_id}/todolists/{todolist_id}/groups/{group_id}.json",
            json_body=self._compact(color=color, name=name),
            operation="UpdateTodolistGroup",
            request_options=request_options,
        )

    async def reposition(
        self,
        *,
        group_id: int,
        position: int,
        parent_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Reposition a to-do list group within its list, or move it to another list in
        the same project with `parent_id`.

        Args:
            group_id: The group id.
            position: 1-based index among the list's groups
            parent_id: A to-do list in the same project to move the group into instead of the list
                that holds it. Omitted, the group stays in its list. 422 when it isn't one. An
                archived list answers 204 too, and the group isn't moved.
        """
        await self._request_void(
            OperationInfo(service="todolistgroups", operation="reposition", is_mutation=True, resource_id=group_id),
            "PUT",
            f"/todolists/groups/{group_id}/position.json",
            json_body=self._compact(position=position, parent_id=parent_id),
            operation="RepositionTodolistGroup",
            request_options=request_options,
        )

    async def list(
        self,
        *,
        todolist_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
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
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        todolist_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List groups in a todolist.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            todolist_id: The todolist id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters and ``page`` given here are ignored. None
                or an empty string reads the first page. One that is not an absolute URL on the
                configured base URL's origin, or whose path is not the one this call's path
                parameters build, raises UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="todolistgroups", operation="list", is_mutation=False, resource_id=todolist_id),
            f"/todolists/{todolist_id}/groups.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListTodolistGroups",
            request_options=request_options,
        )

    async def create(
        self, *, todolist_id: int, name: str, color: str | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a new group in a todolist.

        Args:
            todolist_id: The todolist id.
            name: The name.
            color: The group's color: white, red, orange, yellow, green, blue, aqua, purple, gray,
                pink or brown. Anything else is a 422.
        """
        return await self._request(
            OperationInfo(service="todolistgroups", operation="create", is_mutation=True, resource_id=todolist_id),
            "POST",
            f"/todolists/{todolist_id}/groups.json",
            json_body=self._compact(name=name, color=color),
            operation="CreateTodolistGroup",
            request_options=request_options,
        )

    async def ungroup_todolist_group(
        self,
        *,
        todolist_id: int,
        group_id: int,
        parent_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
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
            parent_id: Another to-do list, or a group, in the same project to move the to-dos into
                instead of the list that holds the group. BC3 looks it up among the project's to-do
                lists, groups included, and answers 404 when it isn't one.
        """
        await self._request_void(
            OperationInfo(
                service="todolistgroups", operation="ungroup_todolist_group", is_mutation=True, resource_id=group_id
            ),
            "DELETE",
            f"/todolists/{todolist_id}/groups/{group_id}.json",
            params={"ungroup": "true", **self._compact(parent_id=parent_id)},
            operation="UngroupTodolistGroup",
            request_options=request_options,
        )
