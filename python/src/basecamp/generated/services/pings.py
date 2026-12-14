# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class PingsService(BaseService):
    def list_ping_autocompletables(
        self,
        *,
        people_only: bool | None = None,
        include_circle_entries: bool | None = None,
        include_unnamed_circles: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List the people, groups and Pings the current user can start a Ping with:
        the Pings people-picker. One unpaginated array, people first.

        Entries are polymorphic on `type`:

        - `person`: `value` is the person's id as a JSON **integer**.
        - `group`: a user group, or a Ping rendered as a group of its people; `value` is a **string** of comma-joined person ids (`"1,2,3"`).
        - `circle`: an existing group Ping, offered only with `include_circle_entries`; `value` is the **string** `"circle:<id>"`.

        Because `value` changes JSON type with `type`, it is modeled as a document
        (raw JSON); switch on `type` before reading it. The entry is one shape
        with the person-only keys optional, not a union: the array is internally
        tagged on `type`, and none of the SDK generators decodes a tagged union. `rank` (1 for people, 2
        for groups and Pings) is present only with `include_circle_entries`.
        `out_of_office` dates are display strings localized for the viewer
        (`Jan 5`), not ISO dates. A circle entry's `url` is a path, not a URL.

        A public operation: any client may call it, third-party OAuth clients and
        personal access tokens included. The gate is the caller's person: BC3
        answers `403 Forbidden` when that person cannot ping.

        Args:
            people_only: Leave out existing Pings; groups of the offered people stay. False or
                omitted includes them.
            include_circle_entries: Offer existing group Pings as `circle` entries and add `rank` to
                every entry.
            include_unnamed_circles: With include_circle_entries, also offer group Pings nobody has
                named.
        """
        return self._request_list(
            OperationInfo(service="pings", operation="list_ping_autocompletables", is_mutation=False),
            "/autocompletables/circles/people.json",
            params=self._compact(
                people_only=people_only,
                include_circle_entries=include_circle_entries,
                include_unnamed_circles=include_unnamed_circles,
            ),
            operation="ListPingAutocompletables",
            request_options=request_options,
        )

    def list(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """Get Pings: the caller's active Pings that have a line in them, most
        recently updated first, in one unpaginated response. Archived Pings, and
        Pings no one has posted in yet, are not listed; GetPing reads either by id.

        Answers `403 Forbidden` (`{"error": "Pings have been disabled"}`) when the
        caller cannot ping.
        """
        return self._request_list(
            OperationInfo(service="pings", operation="list", is_mutation=False),
            "/circles.json",
            operation="ListPings",
            request_options=request_options,
        )

    def create(
        self, *, user_ids: list[int], new_group: bool | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a Ping with people, or return the one that already holds exactly
        them.

        The caller is always included. Without `new_group`, an existing active
        Ping with exactly these people (the oldest, if several) is returned rather
        than a second one created; with `new_group: true` and more than one other
        person, a new group is created every time. Either way the answer is
        `201 Created` with the Ping.

        Answers `403 Forbidden` (`{"error": "Pings have been disabled"}`) when the
        caller cannot ping, and a bodiless `422` when nobody in the Ping would be a
        person who can ping.

        Args:
            user_ids: Person ids of the people to ping. People the caller cannot reach are dropped.
            new_group: Create a new group even when a Ping with exactly these people exists.
        """
        return self._request(
            OperationInfo(service="pings", operation="create", is_mutation=True),
            "POST",
            "/circles.json",
            json_body=self._compact(user_ids=user_ids, new_group=new_group),
            operation="CreatePing",
            request_options=request_options,
        )

    def get(self, *, ping_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a Ping by its id, which is its bucket's id.

        Answers `403 Forbidden` (`{"error": "Pings have been disabled"}`) when the
        caller cannot ping, and `404 Not Found` for a bucket that is not a Ping the
        caller is in.

        Args:
            ping_id: A Ping's id is the id of the bucket that holds it (the bucket type is "Circle",
                which is also the wire path), so the `bucket.id` a Ping's recordings carry is the id
                GetPing takes.
        """
        return self._request(
            OperationInfo(service="pings", operation="get", is_mutation=False, resource_id=ping_id),
            "GET",
            f"/circles/{ping_id}.json",
            operation="GetPing",
            request_options=request_options,
        )

    def get_matching_ping_groups(
        self, *, person_ids: list[int], request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Find the group Pings that already hold everyone someone is about to ping,
        so they can pick one up instead of starting another.

        `matches` are the caller's active group Pings with all of `person_ids` in
        them, whoever else they hold, most recently updated first, at most ten. The
        Ping CreatePing would return for exactly these people is left out of it;
        `forkable` is true when there is one, and is what makes CreatePing's
        `new_group` worth offering.

        `matches` is empty and `forkable` false when the people and the caller
        don't make a group (more than one other person), when there are none, when
        there are more than 20, and when the caller cannot reach any one of them.

        Answers `403 Forbidden` when the caller cannot ping.

        Args:
            person_ids: Person ids of the people to ping, at most 20. The caller is counted in
                whether or not their own id is among them.
        """
        return self._request(
            OperationInfo(service="pings", operation="get_matching_ping_groups", is_mutation=False),
            "GET",
            "/my/sidebar/circles/group_matches.json",
            params={k: v for k, v in {"person_ids[]": person_ids}.items() if v is not None},
            operation="GetMatchingPingGroups",
            request_options=request_options,
        )


class AsyncPingsService(AsyncBaseService):
    async def list_ping_autocompletables(
        self,
        *,
        people_only: bool | None = None,
        include_circle_entries: bool | None = None,
        include_unnamed_circles: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List the people, groups and Pings the current user can start a Ping with:
        the Pings people-picker. One unpaginated array, people first.

        Entries are polymorphic on `type`:

        - `person`: `value` is the person's id as a JSON **integer**.
        - `group`: a user group, or a Ping rendered as a group of its people; `value` is a **string** of comma-joined person ids (`"1,2,3"`).
        - `circle`: an existing group Ping, offered only with `include_circle_entries`; `value` is the **string** `"circle:<id>"`.

        Because `value` changes JSON type with `type`, it is modeled as a document
        (raw JSON); switch on `type` before reading it. The entry is one shape
        with the person-only keys optional, not a union: the array is internally
        tagged on `type`, and none of the SDK generators decodes a tagged union. `rank` (1 for people, 2
        for groups and Pings) is present only with `include_circle_entries`.
        `out_of_office` dates are display strings localized for the viewer
        (`Jan 5`), not ISO dates. A circle entry's `url` is a path, not a URL.

        A public operation: any client may call it, third-party OAuth clients and
        personal access tokens included. The gate is the caller's person: BC3
        answers `403 Forbidden` when that person cannot ping.

        Args:
            people_only: Leave out existing Pings; groups of the offered people stay. False or
                omitted includes them.
            include_circle_entries: Offer existing group Pings as `circle` entries and add `rank` to
                every entry.
            include_unnamed_circles: With include_circle_entries, also offer group Pings nobody has
                named.
        """
        return await self._request_list(
            OperationInfo(service="pings", operation="list_ping_autocompletables", is_mutation=False),
            "/autocompletables/circles/people.json",
            params=self._compact(
                people_only=people_only,
                include_circle_entries=include_circle_entries,
                include_unnamed_circles=include_unnamed_circles,
            ),
            operation="ListPingAutocompletables",
            request_options=request_options,
        )

    async def list(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """Get Pings: the caller's active Pings that have a line in them, most
        recently updated first, in one unpaginated response. Archived Pings, and
        Pings no one has posted in yet, are not listed; GetPing reads either by id.

        Answers `403 Forbidden` (`{"error": "Pings have been disabled"}`) when the
        caller cannot ping.
        """
        return await self._request_list(
            OperationInfo(service="pings", operation="list", is_mutation=False),
            "/circles.json",
            operation="ListPings",
            request_options=request_options,
        )

    async def create(
        self, *, user_ids: list[int], new_group: bool | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a Ping with people, or return the one that already holds exactly
        them.

        The caller is always included. Without `new_group`, an existing active
        Ping with exactly these people (the oldest, if several) is returned rather
        than a second one created; with `new_group: true` and more than one other
        person, a new group is created every time. Either way the answer is
        `201 Created` with the Ping.

        Answers `403 Forbidden` (`{"error": "Pings have been disabled"}`) when the
        caller cannot ping, and a bodiless `422` when nobody in the Ping would be a
        person who can ping.

        Args:
            user_ids: Person ids of the people to ping. People the caller cannot reach are dropped.
            new_group: Create a new group even when a Ping with exactly these people exists.
        """
        return await self._request(
            OperationInfo(service="pings", operation="create", is_mutation=True),
            "POST",
            "/circles.json",
            json_body=self._compact(user_ids=user_ids, new_group=new_group),
            operation="CreatePing",
            request_options=request_options,
        )

    async def get(self, *, ping_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a Ping by its id, which is its bucket's id.

        Answers `403 Forbidden` (`{"error": "Pings have been disabled"}`) when the
        caller cannot ping, and `404 Not Found` for a bucket that is not a Ping the
        caller is in.

        Args:
            ping_id: A Ping's id is the id of the bucket that holds it (the bucket type is "Circle",
                which is also the wire path), so the `bucket.id` a Ping's recordings carry is the id
                GetPing takes.
        """
        return await self._request(
            OperationInfo(service="pings", operation="get", is_mutation=False, resource_id=ping_id),
            "GET",
            f"/circles/{ping_id}.json",
            operation="GetPing",
            request_options=request_options,
        )

    async def get_matching_ping_groups(
        self, *, person_ids: list[int], request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Find the group Pings that already hold everyone someone is about to ping,
        so they can pick one up instead of starting another.

        `matches` are the caller's active group Pings with all of `person_ids` in
        them, whoever else they hold, most recently updated first, at most ten. The
        Ping CreatePing would return for exactly these people is left out of it;
        `forkable` is true when there is one, and is what makes CreatePing's
        `new_group` worth offering.

        `matches` is empty and `forkable` false when the people and the caller
        don't make a group (more than one other person), when there are none, when
        there are more than 20, and when the caller cannot reach any one of them.

        Answers `403 Forbidden` when the caller cannot ping.

        Args:
            person_ids: Person ids of the people to ping, at most 20. The caller is counted in
                whether or not their own id is among them.
        """
        return await self._request(
            OperationInfo(service="pings", operation="get_matching_ping_groups", is_mutation=False),
            "GET",
            "/my/sidebar/circles/group_matches.json",
            params={k: v for k, v in {"person_ids[]": person_ids}.items() if v is not None},
            operation="GetMatchingPingGroups",
            request_options=request_options,
        )
