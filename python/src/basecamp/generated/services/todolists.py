# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class TodolistsService(BaseService):
    def get(
        self, *, id: int, expanded: bool | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a single todolist or todolist group by id
        The endpoint is polymorphic, but it answers with one shape: BC3 has no group
        model, so both variants come back as a flat Todolist (see the Todolist shape).

        Args:
            id: The id.
            expanded: When true, the response also carries what the list holds, so one request
                renders a whole list: `remaining_todos`, `plain_text_description` (when the list has
                a description), and, for a to-do list but not a group, its `groups` (each expanded
                the same way) and `recently_completed_todos`. Only this read honors it: BC3's
                `todolists#show` casts `expanded` to a boolean, and no other route that renders a
                Todolist passes it.
        """
        return self._request(
            OperationInfo(service="todolists", operation="get", is_mutation=False, resource_id=id),
            "GET",
            f"/todolists/{id}.json",
            params=self._compact(expanded=expanded),
            operation="GetTodolistOrGroup",
            request_options=request_options,
        )

    def replace(
        self,
        *,
        id: int,
        name: str,
        description: str | None = None,
        track_todolist: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace a todolist (or todolist group) with a new complete representation.
        The endpoint is polymorphic - it addresses a to-do list or a group, and answers
        with the same flat Todolist shape either way.
        Basecamp keeps every field a list update leaves out (bc3#15113): an omitted
        field is unchanged, and "" clears it. The SDK's replace sends an unset
        description as "" (explicitClears), so it still replaces the list's writable
        state. name is required on replace.
        track_todolist is an instruction about the hill chart rather than part of
        the list: omitting it changes nothing. Basecamp needs one of the list's own
        fields beside it, so a body carrying track_todolist alone is a 400.
        The SDK's update sends only the fields its caller set, in this one PUT.

        Args:
            id: The id.
            name: Name - presence-validated server-side, so an empty one is a 422. Required on
                replace; an update that omits it keeps the name
            description: Description (rich text HTML) - writable for a todolist group as well as a
                todolist. "" clears it. Basecamp keeps it when a body omits it, which the SDK's
                update does when it is unset; the SDK's replace sends "" for an unset one, clearing
                it
            track_todolist: true plots the list on the project's hill chart, false takes it off, and
                omitting it leaves the list as it is. Write-only: no response says whether a list is
                tracked. Ignored for a group, and where there is no hill chart or one the caller
                can't change.
        """
        any_member_set = any(v is not None for v in (name, description, track_todolist))
        if any_member_set and description is None:
            description = ""
        return self._replace_partial(
            id=id,
            name=name,
            description=description,
            track_todolist=track_todolist,
            request_options=request_options,
        )

    def _replace_partial(
        self,
        *,
        id: int,
        name: str | None = None,
        description: str | None = None,
        track_todolist: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Send exactly the members given, as replace does after its clears.

        Not public API. No member is filled with a clear and none is required, so
        an unset member stays off the wire and Basecamp keeps it (bc3#15113). The
        SDK's update and edit composites send their one PUT through this. Reports
        the same hook identity and operation as replace.
        """
        return self._request(
            OperationInfo(service="todolists", operation="replace", is_mutation=True, resource_id=id),
            "PUT",
            f"/todolists/{id}.json",
            json_body=self._compact(name=name, description=description, track_todolist=track_todolist),
            operation="UpdateTodolistOrGroup",
            request_options=request_options,
        )

    def reposition(
        self,
        *,
        todolist_id: int,
        position: int,
        show_completed: bool | None = None,
        parent_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Reposition a to-do list within its to-do set, or move it under another parent
        in the same project. Shifts siblings.

        `position` is 1-based, and `show_completed` says which lists it counts.
        Leave `show_completed` out and it counts only the incomplete lists: a caller
        that shows completed lists too, and counts them, has to send `true` or the
        list lands lower than asked.

        `parent_id` names the project's to-do set or one of its to-do lists to move the
        list under, as a group in the second case. Lists nest one level deep, so a list
        that has groups can't go under another list, and nothing can go under a group:
        both answer 422.

        `todolistId` may name a to-do list group too. With the project's to-do set as
        `parent_id` (the `parent` of the list the group is in), the group leaves its
        list and becomes a to-do list of its own, with its to-dos, keeping its id:
        this is how the API turns a group into a list. `position` and
        `show_completed` place it among the to-do set's lists as for any list. An
        archived group answers 204 and stays in its list. A trashed group, in the trash
        on its own or with its list, can still move, and under the active to-do set it
        comes out of the trash, as any trashed recording moved somewhere active does:
        check its `status` before promoting it. 403 when the caller can't move it,
        which its `can_move` reports.

        Args:
            todolist_id: The todolist id.
            position: 1-based index among the lists `show_completed` counts, the moved list left out
            show_completed: Which lists `position` counts: true counts every list, completed ones
                included. Omitted or false, it counts only incomplete lists. (Omitted on a request
                that carries a web session's cookie, it follows that session's "show completed
                lists" setting.)
            parent_id: The to-do set, or a to-do list, in the same project to move the list under
                instead of its current parent. Omitted, the list stays where it is. 422 when it is
                neither. An archived list answers 204 too, and nothing moves. For a to-do list
                group, the project's to-do set turns the group into a to-do list of its own.
        """
        self._request_void(
            OperationInfo(service="todolists", operation="reposition", is_mutation=True, resource_id=todolist_id),
            "PUT",
            f"/todosets/todolists/{todolist_id}/position.json",
            json_body=self._compact(position=position, show_completed=show_completed, parent_id=parent_id),
            operation="RepositionTodolist",
            request_options=request_options,
        )

    def list(
        self,
        *,
        todoset_id: int,
        status: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List todolists in a todoset.

        Args:
            todoset_id: The todoset id.
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="todolists", operation="list", is_mutation=False, resource_id=todoset_id),
            f"/todosets/{todoset_id}/todolists.json",
            params=self._compact(status=status, page=page),
            max_items=max_items,
            operation="ListTodolists",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        todoset_id: int,
        status: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List todolists in a todoset.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            todoset_id: The todoset id.
            status: active|archived|trashed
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
            OperationInfo(service="todolists", operation="list", is_mutation=False, resource_id=todoset_id),
            f"/todosets/{todoset_id}/todolists.json",
            params=self._compact(status=status, page=page),
            continuation=continuation,
            operation="ListTodolists",
            request_options=request_options,
        )

    def create(
        self,
        *,
        todoset_id: int,
        name: str,
        description: str | None = None,
        visible_to_clients: bool | None = None,
        track_todolist: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new todolist in a todoset.

        Args:
            todoset_id: The todoset id.
            name: The name.
            description: The description.
            visible_to_clients: The visible to clients.
            track_todolist: true plots the new list on the project's hill chart. Omitted, the list
                is not tracked. Ignored where there is no hill chart, or one the caller can't
                change. The response doesn't say whether the list is tracked.
        """
        return self._request(
            OperationInfo(service="todolists", operation="create", is_mutation=True, resource_id=todoset_id),
            "POST",
            f"/todosets/{todoset_id}/todolists.json",
            json_body=self._compact(
                name=name, description=description, visible_to_clients=visible_to_clients, track_todolist=track_todolist
            ),
            operation="CreateTodolist",
            request_options=request_options,
        )


class AsyncTodolistsService(AsyncBaseService):
    async def get(
        self, *, id: int, expanded: bool | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a single todolist or todolist group by id
        The endpoint is polymorphic, but it answers with one shape: BC3 has no group
        model, so both variants come back as a flat Todolist (see the Todolist shape).

        Args:
            id: The id.
            expanded: When true, the response also carries what the list holds, so one request
                renders a whole list: `remaining_todos`, `plain_text_description` (when the list has
                a description), and, for a to-do list but not a group, its `groups` (each expanded
                the same way) and `recently_completed_todos`. Only this read honors it: BC3's
                `todolists#show` casts `expanded` to a boolean, and no other route that renders a
                Todolist passes it.
        """
        return await self._request(
            OperationInfo(service="todolists", operation="get", is_mutation=False, resource_id=id),
            "GET",
            f"/todolists/{id}.json",
            params=self._compact(expanded=expanded),
            operation="GetTodolistOrGroup",
            request_options=request_options,
        )

    async def replace(
        self,
        *,
        id: int,
        name: str,
        description: str | None = None,
        track_todolist: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace a todolist (or todolist group) with a new complete representation.
        The endpoint is polymorphic - it addresses a to-do list or a group, and answers
        with the same flat Todolist shape either way.
        Basecamp keeps every field a list update leaves out (bc3#15113): an omitted
        field is unchanged, and "" clears it. The SDK's replace sends an unset
        description as "" (explicitClears), so it still replaces the list's writable
        state. name is required on replace.
        track_todolist is an instruction about the hill chart rather than part of
        the list: omitting it changes nothing. Basecamp needs one of the list's own
        fields beside it, so a body carrying track_todolist alone is a 400.
        The SDK's update sends only the fields its caller set, in this one PUT.

        Args:
            id: The id.
            name: Name - presence-validated server-side, so an empty one is a 422. Required on
                replace; an update that omits it keeps the name
            description: Description (rich text HTML) - writable for a todolist group as well as a
                todolist. "" clears it. Basecamp keeps it when a body omits it, which the SDK's
                update does when it is unset; the SDK's replace sends "" for an unset one, clearing
                it
            track_todolist: true plots the list on the project's hill chart, false takes it off, and
                omitting it leaves the list as it is. Write-only: no response says whether a list is
                tracked. Ignored for a group, and where there is no hill chart or one the caller
                can't change.
        """
        any_member_set = any(v is not None for v in (name, description, track_todolist))
        if any_member_set and description is None:
            description = ""
        return await self._replace_partial(
            id=id,
            name=name,
            description=description,
            track_todolist=track_todolist,
            request_options=request_options,
        )

    async def _replace_partial(
        self,
        *,
        id: int,
        name: str | None = None,
        description: str | None = None,
        track_todolist: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Send exactly the members given, as replace does after its clears.

        Not public API. No member is filled with a clear and none is required, so
        an unset member stays off the wire and Basecamp keeps it (bc3#15113). The
        SDK's update and edit composites send their one PUT through this. Reports
        the same hook identity and operation as replace.
        """
        return await self._request(
            OperationInfo(service="todolists", operation="replace", is_mutation=True, resource_id=id),
            "PUT",
            f"/todolists/{id}.json",
            json_body=self._compact(name=name, description=description, track_todolist=track_todolist),
            operation="UpdateTodolistOrGroup",
            request_options=request_options,
        )

    async def reposition(
        self,
        *,
        todolist_id: int,
        position: int,
        show_completed: bool | None = None,
        parent_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Reposition a to-do list within its to-do set, or move it under another parent
        in the same project. Shifts siblings.

        `position` is 1-based, and `show_completed` says which lists it counts.
        Leave `show_completed` out and it counts only the incomplete lists: a caller
        that shows completed lists too, and counts them, has to send `true` or the
        list lands lower than asked.

        `parent_id` names the project's to-do set or one of its to-do lists to move the
        list under, as a group in the second case. Lists nest one level deep, so a list
        that has groups can't go under another list, and nothing can go under a group:
        both answer 422.

        `todolistId` may name a to-do list group too. With the project's to-do set as
        `parent_id` (the `parent` of the list the group is in), the group leaves its
        list and becomes a to-do list of its own, with its to-dos, keeping its id:
        this is how the API turns a group into a list. `position` and
        `show_completed` place it among the to-do set's lists as for any list. An
        archived group answers 204 and stays in its list. A trashed group, in the trash
        on its own or with its list, can still move, and under the active to-do set it
        comes out of the trash, as any trashed recording moved somewhere active does:
        check its `status` before promoting it. 403 when the caller can't move it,
        which its `can_move` reports.

        Args:
            todolist_id: The todolist id.
            position: 1-based index among the lists `show_completed` counts, the moved list left out
            show_completed: Which lists `position` counts: true counts every list, completed ones
                included. Omitted or false, it counts only incomplete lists. (Omitted on a request
                that carries a web session's cookie, it follows that session's "show completed
                lists" setting.)
            parent_id: The to-do set, or a to-do list, in the same project to move the list under
                instead of its current parent. Omitted, the list stays where it is. 422 when it is
                neither. An archived list answers 204 too, and nothing moves. For a to-do list
                group, the project's to-do set turns the group into a to-do list of its own.
        """
        await self._request_void(
            OperationInfo(service="todolists", operation="reposition", is_mutation=True, resource_id=todolist_id),
            "PUT",
            f"/todosets/todolists/{todolist_id}/position.json",
            json_body=self._compact(position=position, show_completed=show_completed, parent_id=parent_id),
            operation="RepositionTodolist",
            request_options=request_options,
        )

    async def list(
        self,
        *,
        todoset_id: int,
        status: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List todolists in a todoset.

        Args:
            todoset_id: The todoset id.
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="todolists", operation="list", is_mutation=False, resource_id=todoset_id),
            f"/todosets/{todoset_id}/todolists.json",
            params=self._compact(status=status, page=page),
            max_items=max_items,
            operation="ListTodolists",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        todoset_id: int,
        status: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List todolists in a todoset.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            todoset_id: The todoset id.
            status: active|archived|trashed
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
            OperationInfo(service="todolists", operation="list", is_mutation=False, resource_id=todoset_id),
            f"/todosets/{todoset_id}/todolists.json",
            params=self._compact(status=status, page=page),
            continuation=continuation,
            operation="ListTodolists",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        todoset_id: int,
        name: str,
        description: str | None = None,
        visible_to_clients: bool | None = None,
        track_todolist: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new todolist in a todoset.

        Args:
            todoset_id: The todoset id.
            name: The name.
            description: The description.
            visible_to_clients: The visible to clients.
            track_todolist: true plots the new list on the project's hill chart. Omitted, the list
                is not tracked. Ignored where there is no hill chart, or one the caller can't
                change. The response doesn't say whether the list is tracked.
        """
        return await self._request(
            OperationInfo(service="todolists", operation="create", is_mutation=True, resource_id=todoset_id),
            "POST",
            f"/todosets/{todoset_id}/todolists.json",
            json_body=self._compact(
                name=name, description=description, visible_to_clients=visible_to_clients, track_todolist=track_todolist
            ),
            operation="CreateTodolist",
            request_options=request_options,
        )
