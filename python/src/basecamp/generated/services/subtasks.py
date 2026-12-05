# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions
from basecamp.generated.types import SubtaskCompletionLink


class SubtasksService(BaseService):
    def list(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List a recording's subtasks, in position order.

        Only to-dos and cards hold subtasks; check for `subtasks_count` and
        `subtasks_url` on the parent's JSON.

        Args:
            recording_id: The recording id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="subtasks", operation="list", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/subtasks.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListSubtasks",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List a recording's subtasks, in position order.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Only to-dos and cards hold subtasks; check for `subtasks_count` and
        `subtasks_url` on the parent's JSON.

        Args:
            recording_id: The recording id.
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
            OperationInfo(service="subtasks", operation="list", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/subtasks.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListSubtasks",
            request_options=request_options,
        )

    def create(
        self,
        *,
        recording_id: int,
        title: str,
        due_on: str | None = None,
        assignee_ids: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a subtask under a to-do or a card.

        Any other recording answers `403 Forbidden`.

        Args:
            recording_id: The recording id.
            title: The title.
            due_on: The due on.
            assignee_ids: The assignee ids.
        """
        return self._request(
            OperationInfo(service="subtasks", operation="create", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/subtasks.json",
            json_body=self._compact(title=title, due_on=due_on, assignee_ids=assignee_ids),
            operation="CreateSubtask",
            request_options=request_options,
        )

    def get(self, *, subtask_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a subtask by ID.

        Args:
            subtask_id: The subtask id.
        """
        return self._request(
            OperationInfo(service="subtasks", operation="get", is_mutation=False, resource_id=subtask_id),
            "GET",
            f"/subtasks/{subtask_id}.json",
            operation="GetSubtask",
            request_options=request_options,
        )

    def update(
        self,
        *,
        subtask_id: int,
        title: str | None = None,
        due_on: str | None = None,
        assignee_ids: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update a subtask.

        A partial update: every omitted parameter is left unchanged. Clearing a
        value takes an explicit send — `"due_on": null` clears the due date (an
        empty string is accepted too, and is what the Ruby, Python and TypeScript
        SDKs send, since they drop nil, None and undefined from the body);
        `"assignee_ids": []` removes every assignee. Send at least one parameter:
        an empty body is refused with `400 Bad Request`.

        Args:
            subtask_id: The subtask id.
            title: The title.
            due_on: The due on.
            assignee_ids: The assignee ids.
        """
        return self._request(
            OperationInfo(service="subtasks", operation="update", is_mutation=True, resource_id=subtask_id),
            "PUT",
            f"/subtasks/{subtask_id}.json",
            json_body=self._compact(title=title, due_on=due_on, assignee_ids=assignee_ids),
            operation="UpdateSubtask",
            request_options=request_options,
        )

    def delete(self, *, subtask_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a subtask.

        On accounts where deleting is limited to admins and the creator, everyone
        else gets `403 Forbidden`.

        Args:
            subtask_id: The subtask id.
        """
        self._request_void(
            OperationInfo(service="subtasks", operation="delete", is_mutation=True, resource_id=subtask_id),
            "DELETE",
            f"/subtasks/{subtask_id}.json",
            operation="DeleteSubtask",
            request_options=request_options,
        )

    def complete(self, *, subtask_id: int, request_options: RequestOptions | None = None) -> None:
        """Mark a subtask as completed.

        Args:
            subtask_id: The subtask id.
        """
        self._request_void(
            OperationInfo(service="subtasks", operation="complete", is_mutation=True, resource_id=subtask_id),
            "POST",
            f"/subtasks/{subtask_id}/completion.json",
            operation="CompleteSubtask",
            request_options=request_options,
        )

    def complete_by_link(self, link: SubtaskCompletionLink, *, request_options: RequestOptions | None = None) -> None:
        """Mark a subtask as completed.

        Sent to a server-provided SubtaskCompletion link rather than built from ids: the
        same request ``complete`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``subtasks/*/completion``; anything else raises ``UsageError`` before any
        request or hook.

        Args:
            link: The SubtaskCompletion link, as received or rebuilt with
                ``SubtaskCompletionLink(url)``.
        """
        url = self._link_url(link, kind="SubtaskCompletion", path_suffix="subtasks/*/completion")
        self._request_void(
            OperationInfo(service="subtasks", operation="complete", is_mutation=True),
            "POST",
            url,
            operation="CompleteSubtask",
            request_options=request_options,
        )

    def uncomplete(self, *, subtask_id: int, request_options: RequestOptions | None = None) -> None:
        """Mark a subtask as not completed.

        Args:
            subtask_id: The subtask id.
        """
        self._request_void(
            OperationInfo(service="subtasks", operation="uncomplete", is_mutation=True, resource_id=subtask_id),
            "DELETE",
            f"/subtasks/{subtask_id}/completion.json",
            operation="UncompleteSubtask",
            request_options=request_options,
        )

    def uncomplete_by_link(self, link: SubtaskCompletionLink, *, request_options: RequestOptions | None = None) -> None:
        """Mark a subtask as not completed.

        Sent to a server-provided SubtaskCompletion link rather than built from ids: the
        same request ``uncomplete`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``subtasks/*/completion``; anything else raises ``UsageError`` before any
        request or hook.

        Args:
            link: The SubtaskCompletion link, as received or rebuilt with
                ``SubtaskCompletionLink(url)``.
        """
        url = self._link_url(link, kind="SubtaskCompletion", path_suffix="subtasks/*/completion")
        self._request_void(
            OperationInfo(service="subtasks", operation="uncomplete", is_mutation=True),
            "DELETE",
            url,
            operation="UncompleteSubtask",
            request_options=request_options,
        )

    def reposition(self, *, subtask_id: int, position: int, request_options: RequestOptions | None = None) -> None:
        """Move a subtask to a new position among its siblings.

        Args:
            subtask_id: The subtask id.
            position: The 1-based position to move it to
        """
        self._request_void(
            OperationInfo(service="subtasks", operation="reposition", is_mutation=True, resource_id=subtask_id),
            "PUT",
            f"/subtasks/{subtask_id}/position.json",
            json_body=self._compact(position=position),
            operation="RepositionSubtask",
            request_options=request_options,
        )


class AsyncSubtasksService(AsyncBaseService):
    async def list(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List a recording's subtasks, in position order.

        Only to-dos and cards hold subtasks; check for `subtasks_count` and
        `subtasks_url` on the parent's JSON.

        Args:
            recording_id: The recording id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="subtasks", operation="list", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/subtasks.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListSubtasks",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        recording_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List a recording's subtasks, in position order.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Only to-dos and cards hold subtasks; check for `subtasks_count` and
        `subtasks_url` on the parent's JSON.

        Args:
            recording_id: The recording id.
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
            OperationInfo(service="subtasks", operation="list", is_mutation=False, resource_id=recording_id),
            f"/recordings/{recording_id}/subtasks.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListSubtasks",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        recording_id: int,
        title: str,
        due_on: str | None = None,
        assignee_ids: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a subtask under a to-do or a card.

        Any other recording answers `403 Forbidden`.

        Args:
            recording_id: The recording id.
            title: The title.
            due_on: The due on.
            assignee_ids: The assignee ids.
        """
        return await self._request(
            OperationInfo(service="subtasks", operation="create", is_mutation=True, resource_id=recording_id),
            "POST",
            f"/recordings/{recording_id}/subtasks.json",
            json_body=self._compact(title=title, due_on=due_on, assignee_ids=assignee_ids),
            operation="CreateSubtask",
            request_options=request_options,
        )

    async def get(self, *, subtask_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a subtask by ID.

        Args:
            subtask_id: The subtask id.
        """
        return await self._request(
            OperationInfo(service="subtasks", operation="get", is_mutation=False, resource_id=subtask_id),
            "GET",
            f"/subtasks/{subtask_id}.json",
            operation="GetSubtask",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        subtask_id: int,
        title: str | None = None,
        due_on: str | None = None,
        assignee_ids: list[int] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update a subtask.

        A partial update: every omitted parameter is left unchanged. Clearing a
        value takes an explicit send — `"due_on": null` clears the due date (an
        empty string is accepted too, and is what the Ruby, Python and TypeScript
        SDKs send, since they drop nil, None and undefined from the body);
        `"assignee_ids": []` removes every assignee. Send at least one parameter:
        an empty body is refused with `400 Bad Request`.

        Args:
            subtask_id: The subtask id.
            title: The title.
            due_on: The due on.
            assignee_ids: The assignee ids.
        """
        return await self._request(
            OperationInfo(service="subtasks", operation="update", is_mutation=True, resource_id=subtask_id),
            "PUT",
            f"/subtasks/{subtask_id}.json",
            json_body=self._compact(title=title, due_on=due_on, assignee_ids=assignee_ids),
            operation="UpdateSubtask",
            request_options=request_options,
        )

    async def delete(self, *, subtask_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a subtask.

        On accounts where deleting is limited to admins and the creator, everyone
        else gets `403 Forbidden`.

        Args:
            subtask_id: The subtask id.
        """
        await self._request_void(
            OperationInfo(service="subtasks", operation="delete", is_mutation=True, resource_id=subtask_id),
            "DELETE",
            f"/subtasks/{subtask_id}.json",
            operation="DeleteSubtask",
            request_options=request_options,
        )

    async def complete(self, *, subtask_id: int, request_options: RequestOptions | None = None) -> None:
        """Mark a subtask as completed.

        Args:
            subtask_id: The subtask id.
        """
        await self._request_void(
            OperationInfo(service="subtasks", operation="complete", is_mutation=True, resource_id=subtask_id),
            "POST",
            f"/subtasks/{subtask_id}/completion.json",
            operation="CompleteSubtask",
            request_options=request_options,
        )

    async def complete_by_link(
        self, link: SubtaskCompletionLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Mark a subtask as completed.

        Sent to a server-provided SubtaskCompletion link rather than built from ids: the
        same request ``complete`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``subtasks/*/completion``; anything else raises ``UsageError`` before any
        request or hook.

        Args:
            link: The SubtaskCompletion link, as received or rebuilt with
                ``SubtaskCompletionLink(url)``.
        """
        url = self._link_url(link, kind="SubtaskCompletion", path_suffix="subtasks/*/completion")
        await self._request_void(
            OperationInfo(service="subtasks", operation="complete", is_mutation=True),
            "POST",
            url,
            operation="CompleteSubtask",
            request_options=request_options,
        )

    async def uncomplete(self, *, subtask_id: int, request_options: RequestOptions | None = None) -> None:
        """Mark a subtask as not completed.

        Args:
            subtask_id: The subtask id.
        """
        await self._request_void(
            OperationInfo(service="subtasks", operation="uncomplete", is_mutation=True, resource_id=subtask_id),
            "DELETE",
            f"/subtasks/{subtask_id}/completion.json",
            operation="UncompleteSubtask",
            request_options=request_options,
        )

    async def uncomplete_by_link(
        self, link: SubtaskCompletionLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Mark a subtask as not completed.

        Sent to a server-provided SubtaskCompletion link rather than built from ids: the
        same request ``uncomplete`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``subtasks/*/completion``; anything else raises ``UsageError`` before any
        request or hook.

        Args:
            link: The SubtaskCompletion link, as received or rebuilt with
                ``SubtaskCompletionLink(url)``.
        """
        url = self._link_url(link, kind="SubtaskCompletion", path_suffix="subtasks/*/completion")
        await self._request_void(
            OperationInfo(service="subtasks", operation="uncomplete", is_mutation=True),
            "DELETE",
            url,
            operation="UncompleteSubtask",
            request_options=request_options,
        )

    async def reposition(
        self, *, subtask_id: int, position: int, request_options: RequestOptions | None = None
    ) -> None:
        """Move a subtask to a new position among its siblings.

        Args:
            subtask_id: The subtask id.
            position: The 1-based position to move it to
        """
        await self._request_void(
            OperationInfo(service="subtasks", operation="reposition", is_mutation=True, resource_id=subtask_id),
            "PUT",
            f"/subtasks/{subtask_id}/position.json",
            json_body=self._compact(position=position),
            operation="RepositionSubtask",
            request_options=request_options,
        )
