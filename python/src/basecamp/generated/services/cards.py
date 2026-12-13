# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class CardsService(BaseService):
    def get(self, *, card_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a card by ID.

        Args:
            card_id: The card id.
        """
        return self._request(
            OperationInfo(service="cards", operation="get", is_mutation=False, resource_id=card_id),
            "GET",
            f"/card_tables/cards/{card_id}.json",
            operation="GetCard",
            request_options=request_options,
        )

    def update_verbatim(
        self,
        *,
        card_id: int,
        title: str | None = None,
        content: str | None = None,
        due_on: str | None = None,
        assignee_ids: list[int] | None = None,
        notify: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing card.

        Args:
            card_id: The card id.
            title: The title.
            content: The content.
            due_on: The due on.
            assignee_ids: The assignee ids.
            notify: Notify people newly assigned through assignee_ids in this same request. Off
                unless true, and has no effect without assignee_ids: people already assigned are not
                notified again.
        """
        return self._request(
            OperationInfo(service="cards", operation="update_verbatim", is_mutation=True, resource_id=card_id),
            "PUT",
            f"/card_tables/cards/{card_id}.json",
            json_body=self._compact(
                title=title, content=content, due_on=due_on, assignee_ids=assignee_ids, notify=notify
            ),
            operation="UpdateCard",
            request_options=request_options,
        )

    def assign(
        self, *, card_id: int, assignee_id: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Assign a card to one person, replacing its assignees and notifying the new one.

        Returns the updated card. The person replaces all current assignees; to keep
        the others, or to leave the card with nobody, send the whole list as
        UpdateCard's `assignee_ids`. Someone newly assigned is notified, with no way
        to turn that off here (UpdateCard notifies only when `notify` is true), except
        when they assign themselves. Assigning the person who is already the only
        assignee changes nothing and notifies nobody, so a repeat is harmless.

        A person who isn't on the card's project and couldn't join it answers 404,
        as does a card the current person can't see.

        Args:
            card_id: The card id.
            assignee_id: The id of the person to assign, as a string, or `me` for the current
                person. Replaces everyone assigned to the card now.
        """
        return self._request(
            OperationInfo(service="cards", operation="assign", is_mutation=True, resource_id=card_id),
            "POST",
            f"/card_tables/cards/{card_id}/assignments.json",
            json_body=self._compact(assignee_id=assignee_id),
            operation="AssignCard",
            request_options=request_options,
        )

    def move(
        self,
        *,
        card_id: int,
        column_id: int,
        position: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Move a card to any column in its project, including on another card table there, or through a linked wormhole to another project (queued: the card gets a new id, and position, if sent, must still be positive but doesn't set placement).

        `column_id` may be any column in the card's project, including a column on
        another card table in the same project; the card moves there directly, with
        no wormhole needed. To send the card to another project, pass the id of a
        linked wormhole (`linked: true`) the card table already has, listed in
        GetCardTable's `wormholes`; an unlinked or unreachable one returns not found.
        A move through a wormhole is queued: the card arrives under a new id and its
        old id then returns not found. `position` does not control where it lands,
        but if supplied it must still be a positive integer.

        No wormhole is needed to move a card to another project's card table either:
        MoveRecording with that card table as `filing_destination_id` moves it, and
        the card lands in Triage, or in Done if it is completed. Create a wormhole
        only when the card table should keep that shortcut.

        Args:
            card_id: The card id.
            column_id: Any column in the card's project, on this or another card table, or a
                wormhole id to send the card to another project.
            position: 1-indexed position within the destination column. Defaults to 1 (top).
        """
        self._request_void(
            OperationInfo(service="cards", operation="move", is_mutation=True, resource_id=card_id),
            "POST",
            f"/card_tables/cards/{card_id}/moves.json",
            json_body=self._compact(column_id=column_id, position=position),
            operation="MoveCard",
            request_options=request_options,
        )

    def list(
        self,
        *,
        column_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List cards in a column.

        Args:
            column_id: The column id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="cards", operation="list", is_mutation=False, resource_id=column_id),
            f"/card_tables/lists/{column_id}/cards.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListCards",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        column_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List cards in a column.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            column_id: The column id.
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
            OperationInfo(service="cards", operation="list", is_mutation=False, resource_id=column_id),
            f"/card_tables/lists/{column_id}/cards.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListCards",
            request_options=request_options,
        )

    def create(
        self,
        *,
        column_id: int,
        title: str,
        content: str | None = None,
        due_on: str | None = None,
        assignee_ids: list[int] | None = None,
        notify: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a card in a column.

        Args:
            column_id: The column id.
            title: The title.
            content: The content.
            due_on: The due on.
            assignee_ids: People to assign to the new card. BC3 keeps only the ids it finds among
                the card table's reachable people and silently drops the rest.
            notify: Notify the people assigned through assignee_ids. Off unless true.
        """
        return self._request(
            OperationInfo(service="cards", operation="create", is_mutation=True, resource_id=column_id),
            "POST",
            f"/card_tables/lists/{column_id}/cards.json",
            json_body=self._compact(
                title=title, content=content, due_on=due_on, assignee_ids=assignee_ids, notify=notify
            ),
            operation="CreateCard",
            request_options=request_options,
        )


class AsyncCardsService(AsyncBaseService):
    async def get(self, *, card_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a card by ID.

        Args:
            card_id: The card id.
        """
        return await self._request(
            OperationInfo(service="cards", operation="get", is_mutation=False, resource_id=card_id),
            "GET",
            f"/card_tables/cards/{card_id}.json",
            operation="GetCard",
            request_options=request_options,
        )

    async def update_verbatim(
        self,
        *,
        card_id: int,
        title: str | None = None,
        content: str | None = None,
        due_on: str | None = None,
        assignee_ids: list[int] | None = None,
        notify: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing card.

        Args:
            card_id: The card id.
            title: The title.
            content: The content.
            due_on: The due on.
            assignee_ids: The assignee ids.
            notify: Notify people newly assigned through assignee_ids in this same request. Off
                unless true, and has no effect without assignee_ids: people already assigned are not
                notified again.
        """
        return await self._request(
            OperationInfo(service="cards", operation="update_verbatim", is_mutation=True, resource_id=card_id),
            "PUT",
            f"/card_tables/cards/{card_id}.json",
            json_body=self._compact(
                title=title, content=content, due_on=due_on, assignee_ids=assignee_ids, notify=notify
            ),
            operation="UpdateCard",
            request_options=request_options,
        )

    async def assign(
        self, *, card_id: int, assignee_id: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Assign a card to one person, replacing its assignees and notifying the new one.

        Returns the updated card. The person replaces all current assignees; to keep
        the others, or to leave the card with nobody, send the whole list as
        UpdateCard's `assignee_ids`. Someone newly assigned is notified, with no way
        to turn that off here (UpdateCard notifies only when `notify` is true), except
        when they assign themselves. Assigning the person who is already the only
        assignee changes nothing and notifies nobody, so a repeat is harmless.

        A person who isn't on the card's project and couldn't join it answers 404,
        as does a card the current person can't see.

        Args:
            card_id: The card id.
            assignee_id: The id of the person to assign, as a string, or `me` for the current
                person. Replaces everyone assigned to the card now.
        """
        return await self._request(
            OperationInfo(service="cards", operation="assign", is_mutation=True, resource_id=card_id),
            "POST",
            f"/card_tables/cards/{card_id}/assignments.json",
            json_body=self._compact(assignee_id=assignee_id),
            operation="AssignCard",
            request_options=request_options,
        )

    async def move(
        self,
        *,
        card_id: int,
        column_id: int,
        position: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Move a card to any column in its project, including on another card table there, or through a linked wormhole to another project (queued: the card gets a new id, and position, if sent, must still be positive but doesn't set placement).

        `column_id` may be any column in the card's project, including a column on
        another card table in the same project; the card moves there directly, with
        no wormhole needed. To send the card to another project, pass the id of a
        linked wormhole (`linked: true`) the card table already has, listed in
        GetCardTable's `wormholes`; an unlinked or unreachable one returns not found.
        A move through a wormhole is queued: the card arrives under a new id and its
        old id then returns not found. `position` does not control where it lands,
        but if supplied it must still be a positive integer.

        No wormhole is needed to move a card to another project's card table either:
        MoveRecording with that card table as `filing_destination_id` moves it, and
        the card lands in Triage, or in Done if it is completed. Create a wormhole
        only when the card table should keep that shortcut.

        Args:
            card_id: The card id.
            column_id: Any column in the card's project, on this or another card table, or a
                wormhole id to send the card to another project.
            position: 1-indexed position within the destination column. Defaults to 1 (top).
        """
        await self._request_void(
            OperationInfo(service="cards", operation="move", is_mutation=True, resource_id=card_id),
            "POST",
            f"/card_tables/cards/{card_id}/moves.json",
            json_body=self._compact(column_id=column_id, position=position),
            operation="MoveCard",
            request_options=request_options,
        )

    async def list(
        self,
        *,
        column_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List cards in a column.

        Args:
            column_id: The column id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="cards", operation="list", is_mutation=False, resource_id=column_id),
            f"/card_tables/lists/{column_id}/cards.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListCards",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        column_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List cards in a column.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            column_id: The column id.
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
            OperationInfo(service="cards", operation="list", is_mutation=False, resource_id=column_id),
            f"/card_tables/lists/{column_id}/cards.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListCards",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        column_id: int,
        title: str,
        content: str | None = None,
        due_on: str | None = None,
        assignee_ids: list[int] | None = None,
        notify: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a card in a column.

        Args:
            column_id: The column id.
            title: The title.
            content: The content.
            due_on: The due on.
            assignee_ids: People to assign to the new card. BC3 keeps only the ids it finds among
                the card table's reachable people and silently drops the rest.
            notify: Notify the people assigned through assignee_ids. Off unless true.
        """
        return await self._request(
            OperationInfo(service="cards", operation="create", is_mutation=True, resource_id=column_id),
            "POST",
            f"/card_tables/lists/{column_id}/cards.json",
            json_body=self._compact(
                title=title, content=content, due_on=due_on, assignee_ids=assignee_ids, notify=notify
            ),
            operation="CreateCard",
            request_options=request_options,
        )
