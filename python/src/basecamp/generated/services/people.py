# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class PeopleService(BaseService):
    def list_project_autocompletables(
        self,
        *,
        project_id: int,
        people_scope: str | None = None,
        include_groups: bool | None = None,
        exclude_agents: bool | None = None,
        mentionable: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List the people, and optionally the groups, who can be mentioned or assigned
        work on a project: the list behind Basecamp's mention and assignee pickers.
        One unpaginated array, people first.

        On a project open to everyone, or to all employees, it includes the people
        who could join and haven't yet, which ListProjectPeople leaves out. Agents
        are listed only once they're on the project. The list is for the project
        as a whole, not one item in it: for an item clients can't see, ask for
        `people_scope=team_users`.

        Entries are PingAutocompletable, as ListPingAutocompletables renders them,
        with `type` `person` or `group` only: no `circle` entries and no `rank`. A
        group's `value` is the comma-joined ids of its people in this list, and its
        `name` ends in their count.

        Answers `404 Not Found` when the current user can't see the project, and
        `403 Forbidden` for an account owner not yet on an invite-only project.
        Reading the list joins the current user to a project open to them that they
        haven't joined, as reading the project does.

        Args:
            project_id: The project id.
            people_scope: `users` for everyone, clients included, or `team_users` to leave out
                clients. Omitted or unrecognized, `users`.
            include_groups: Follow the people with the account's groups that have someone among
                them.
            exclude_agents: Leave out agents.
            mentionable: Picking people to mention: a project template, where mentions aren't
                allowed, answers an empty list.
        """
        return self._request_list(
            OperationInfo(
                service="people", operation="list_project_autocompletables", is_mutation=False, project_id=project_id
            ),
            f"/autocompletables/buckets/{project_id}/people.json",
            params=self._compact(
                people_scope=people_scope,
                include_groups=include_groups,
                exclude_agents=exclude_agents,
                mentionable=mentionable,
            ),
            operation="ListProjectAutocompletables",
            request_options=request_options,
        )

    def list_pingable(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all account users who can be pinged.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(service="people", operation="list_pingable", is_mutation=False),
            "/circles/people.json",
            max_items=max_items,
            operation="ListPingablePeople",
            request_options=request_options,
        )

    def list_pingable_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all account users who can be pinged.

        Single-page read of ``list_pingable``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return self._request_page(
            OperationInfo(service="people", operation="list_pingable", is_mutation=False),
            "/circles/people.json",
            continuation=continuation,
            operation="ListPingablePeople",
            request_options=request_options,
        )

    def update_my_avatar(
        self, *, content: bytes, filename: str, content_type: str, request_options: RequestOptions | None = None
    ) -> None:
        """Upload or replace the caller's own avatar (returns 204 No Content).
        Works for a person or an agent.
        Accepted formats: PNG, JPEG, GIF, WebP, AVIF, HEIF, HEIC.

        Args:
            content: Raw bytes of the file to upload.
            filename: Filename for the uploaded file.
            content_type: MIME content type of the upload (e.g. "image/png").
        """
        self._request_multipart_void(
            OperationInfo(service="people", operation="update_my_avatar", is_mutation=True),
            "PUT",
            "/my/avatar.json",
            field="avatar",
            content=content,
            filename=filename,
            content_type=content_type,
            operation="UpdateMyAvatar",
            request_options=request_options,
        )

    def delete_my_avatar(self, *, request_options: RequestOptions | None = None) -> None:
        """Remove the caller's own avatar, leaving their initials (returns 204 No Content).
        Works for a person or an agent.
        """
        self._request_void(
            OperationInfo(service="people", operation="delete_my_avatar", is_mutation=True),
            "DELETE",
            "/my/avatar.json",
            operation="DeleteMyAvatar",
            request_options=request_options,
        )

    def get_my_preferences(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current user's preferences."""
        return self._request(
            OperationInfo(service="people", operation="get_my_preferences", is_mutation=False),
            "GET",
            "/my/preferences.json",
            operation="GetMyPreferences",
            request_options=request_options,
        )

    def update_my_preferences(self, *, person: dict, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Update the current user's preferences.
        Rejections arrive as a field-keyed 422
        ({"errors": {"time_zone_name": ["is not included in the list"]}}), not the
        flat {error} body.

        Args:
            person: The person.
        """
        return self._request(
            OperationInfo(service="people", operation="update_my_preferences", is_mutation=True),
            "PUT",
            "/my/preferences.json",
            json_body=self._compact(person=person),
            operation="UpdateMyPreferences",
            request_options=request_options,
        )

    def my_profile(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current authenticated user's profile."""
        return self._request(
            OperationInfo(service="people", operation="my_profile", is_mutation=False),
            "GET",
            "/my/profile.json",
            operation="GetMyProfile",
            request_options=request_options,
        )

    def update_my_profile(
        self,
        *,
        name: str | None = None,
        email_address: str | None = None,
        title: str | None = None,
        bio: str | None = None,
        location: str | None = None,
        time_zone_name: str | None = None,
        first_week_day: str | None = None,
        time_format: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Update the current authenticated user's profile (returns 204 No Content).

        Args:
            name: The name.
            email_address: The person's login address. A Basecamp API token (`bc_at_…`) can't change
                it: a different address is refused with 403 and nothing is saved. Change it in
                Basecamp on the web.
            title: The title.
            bio: The bio.
            location: The location.
            time_zone_name: The time zone name.
            first_week_day: The first week day.
            time_format: The time format.
        """
        self._request_void(
            OperationInfo(service="people", operation="update_my_profile", is_mutation=True),
            "PUT",
            "/my/profile.json",
            json_body=self._compact(
                name=name,
                email_address=email_address,
                title=title,
                bio=bio,
                location=location,
                time_zone_name=time_zone_name,
                first_week_day=first_week_day,
                time_format=time_format,
            ),
            operation="UpdateMyProfile",
            request_options=request_options,
        )

    def list(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all people visible to the current user.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="people", operation="list", is_mutation=False),
            "/people.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListPeople",
            request_options=request_options,
        )

    def list_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all people visible to the current user.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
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
            OperationInfo(service="people", operation="list", is_mutation=False),
            "/people.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListPeople",
            request_options=request_options,
        )

    def get(self, *, person_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a person by ID.

        Args:
            person_id: The person id.
        """
        return self._request(
            OperationInfo(service="people", operation="get", is_mutation=False, resource_id=person_id),
            "GET",
            f"/people/{person_id}.json",
            operation="GetPerson",
            request_options=request_options,
        )

    def get_out_of_office(self, *, person_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the out of office status for a person.

        Args:
            person_id: The person id.
        """
        return self._request(
            OperationInfo(service="people", operation="get_out_of_office", is_mutation=False, resource_id=person_id),
            "GET",
            f"/people/{person_id}/out_of_office.json",
            operation="GetOutOfOffice",
            request_options=request_options,
        )

    def enable_out_of_office(
        self, *, person_id: int, out_of_office: dict, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Enable or replace out of office for a person.
        Admins on Pro Pack accounts can manage others; otherwise self only.

        Args:
            person_id: The person id.
            out_of_office: The out of office.
        """
        return self._request(
            OperationInfo(service="people", operation="enable_out_of_office", is_mutation=True, resource_id=person_id),
            "POST",
            f"/people/{person_id}/out_of_office.json",
            json_body=self._compact(out_of_office=out_of_office),
            operation="EnableOutOfOffice",
            request_options=request_options,
        )

    def disable_out_of_office(self, *, person_id: int, request_options: RequestOptions | None = None) -> None:
        """Disable out of office for a person.
        Admins on Pro Pack accounts can manage others; otherwise self only.

        Args:
            person_id: The person id.
        """
        self._request_void(
            OperationInfo(service="people", operation="disable_out_of_office", is_mutation=True, resource_id=person_id),
            "DELETE",
            f"/people/{person_id}/out_of_office.json",
            operation="DisableOutOfOffice",
            request_options=request_options,
        )

    def enable_project_clients(
        self, *, project_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Enable clients on a project so client users can be added to it.

        A deliberate step separate from adding clients: it turns on the project's
        client-facing surface and applies the default client visibility (the
        timeline and most docked tools become client-visible; the card table,
        Campfire, and Doors stay private). UpdateProjectClientAccess never enables
        clients implicitly — enable first, then add. 403 unless the project can have
        clients (the account supports clients and the project is a standard
        project). Naturally idempotent: enabling an enabled project re-answers
        `{"clients_enabled": true}`.

        Args:
            project_id: The project id.
        """
        return self._request(
            OperationInfo(
                service="people", operation="enable_project_clients", is_mutation=True, project_id=project_id
            ),
            "POST",
            f"/projects/{project_id}/client_enablement.json",
            operation="EnableProjectClients",
            request_options=request_options,
        )

    def disable_project_clients(
        self, *, project_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Disable clients on a project.

        403 while the project still has any client users — revoke them first with
        UpdateProjectClientAccess. Naturally idempotent: disabling a project with
        clients already off re-answers `{"clients_enabled": false}`.

        Args:
            project_id: The project id.
        """
        return self._request(
            OperationInfo(
                service="people", operation="disable_project_clients", is_mutation=True, project_id=project_id
            ),
            "DELETE",
            f"/projects/{project_id}/client_enablement.json",
            operation="DisableProjectClients",
            request_options=request_options,
        )

    def list_for_project(
        self,
        *,
        project_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all active people on a project.

        Args:
            project_id: The project id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="people", operation="list_for_project", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/people.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListProjectPeople",
            request_options=request_options,
        )

    def list_for_project_page(
        self,
        *,
        project_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all active people on a project.

        Single-page read of ``list_for_project``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            project_id: The project id.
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
            OperationInfo(service="people", operation="list_for_project", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/people.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListProjectPeople",
            request_options=request_options,
        )

    def update_project_client_access(
        self,
        *,
        project_id: int,
        grant: list[int] | None = None,
        revoke: list[int] | None = None,
        create: list[dict] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update project client access (grant/revoke/create client users).

        The client-side counterpart to UpdateProjectAccess: `grant` adds existing
        client users by id, `revoke` removes client users, and `create` invites
        brand-new clients by email (`name` optional, defaulting to the address).
        Only client users are eligible — a `grant` id belonging to a team member is
        rejected (omitted from `granted`) rather than cross-graded, and `revoke` never removes a team
        member. The response mirrors UpdateProjectAccess: `granted` and `revoked`
        people, each with `client: true`.

        Requires clients to be enabled on the project (EnableProjectClients);
        otherwise 403. Invitations are all-or-nothing: an invalid `create` row
        (including one with no email address) answers 422 with the rejected
        addresses and nobody is invited; new addresses that would exceed the
        account's user limit answer 429 and nobody is invited. Addresses already on
        the account take no seat and a repeated address counts once.

        The seat-limit 429 is a verdict, not throttling: it carries no Retry-After
        and re-asking cannot change the answer, so this operation declares
        `retryOn: [503]` and a 429 surfaces on the first attempt (status-mapped to
        `rate_limit`, since the wire status is the only signal). Every other
        operation but CreateEmbed retries on 429.

        Args:
            project_id: The project id.
            grant: Existing client people IDs to add to the project.
            revoke: Client people IDs to remove from the project.
            create: New clients to invite by email.
        """
        return self._request(
            OperationInfo(
                service="people", operation="update_project_client_access", is_mutation=True, project_id=project_id
            ),
            "PUT",
            f"/projects/{project_id}/people/client_users.json",
            json_body=self._compact(grant=grant, revoke=revoke, create=create),
            operation="UpdateProjectClientAccess",
            request_options=request_options,
        )

    def update_project_access(
        self,
        *,
        project_id: int,
        grant: list[int] | None = None,
        revoke: list[int] | None = None,
        create: list[dict] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update project access (grant/revoke/create people).

        Grants team members and agents only. A client, in `grant` or by address in
        `create`, is skipped without an error and appears in neither `granted` nor
        `revoked`. Add clients with UpdateProjectClientAccess.

        Args:
            project_id: The project id.
            grant: The grant.
            revoke: The revoke.
            create: The create.
        """
        return self._request(
            OperationInfo(service="people", operation="update_project_access", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/people/users.json",
            json_body=self._compact(grant=grant, revoke=revoke, create=create),
            operation="UpdateProjectAccess",
            request_options=request_options,
        )

    def list_assignable(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """List people who can be assigned todos."""
        return self._request_list(
            OperationInfo(service="people", operation="list_assignable", is_mutation=False),
            "/reports/todos/assigned.json",
            operation="ListAssignablePeople",
            request_options=request_options,
        )


class AsyncPeopleService(AsyncBaseService):
    async def list_project_autocompletables(
        self,
        *,
        project_id: int,
        people_scope: str | None = None,
        include_groups: bool | None = None,
        exclude_agents: bool | None = None,
        mentionable: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List the people, and optionally the groups, who can be mentioned or assigned
        work on a project: the list behind Basecamp's mention and assignee pickers.
        One unpaginated array, people first.

        On a project open to everyone, or to all employees, it includes the people
        who could join and haven't yet, which ListProjectPeople leaves out. Agents
        are listed only once they're on the project. The list is for the project
        as a whole, not one item in it: for an item clients can't see, ask for
        `people_scope=team_users`.

        Entries are PingAutocompletable, as ListPingAutocompletables renders them,
        with `type` `person` or `group` only: no `circle` entries and no `rank`. A
        group's `value` is the comma-joined ids of its people in this list, and its
        `name` ends in their count.

        Answers `404 Not Found` when the current user can't see the project, and
        `403 Forbidden` for an account owner not yet on an invite-only project.
        Reading the list joins the current user to a project open to them that they
        haven't joined, as reading the project does.

        Args:
            project_id: The project id.
            people_scope: `users` for everyone, clients included, or `team_users` to leave out
                clients. Omitted or unrecognized, `users`.
            include_groups: Follow the people with the account's groups that have someone among
                them.
            exclude_agents: Leave out agents.
            mentionable: Picking people to mention: a project template, where mentions aren't
                allowed, answers an empty list.
        """
        return await self._request_list(
            OperationInfo(
                service="people", operation="list_project_autocompletables", is_mutation=False, project_id=project_id
            ),
            f"/autocompletables/buckets/{project_id}/people.json",
            params=self._compact(
                people_scope=people_scope,
                include_groups=include_groups,
                exclude_agents=exclude_agents,
                mentionable=mentionable,
            ),
            operation="ListProjectAutocompletables",
            request_options=request_options,
        )

    async def list_pingable(
        self, *, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all account users who can be pinged.

        Args:
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(service="people", operation="list_pingable", is_mutation=False),
            "/circles/people.json",
            max_items=max_items,
            operation="ListPingablePeople",
            request_options=request_options,
        )

    async def list_pingable_page(
        self, *, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all account users who can be pinged.

        Single-page read of ``list_pingable``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(service="people", operation="list_pingable", is_mutation=False),
            "/circles/people.json",
            continuation=continuation,
            operation="ListPingablePeople",
            request_options=request_options,
        )

    async def update_my_avatar(
        self, *, content: bytes, filename: str, content_type: str, request_options: RequestOptions | None = None
    ) -> None:
        """Upload or replace the caller's own avatar (returns 204 No Content).
        Works for a person or an agent.
        Accepted formats: PNG, JPEG, GIF, WebP, AVIF, HEIF, HEIC.

        Args:
            content: Raw bytes of the file to upload.
            filename: Filename for the uploaded file.
            content_type: MIME content type of the upload (e.g. "image/png").
        """
        await self._request_multipart_void(
            OperationInfo(service="people", operation="update_my_avatar", is_mutation=True),
            "PUT",
            "/my/avatar.json",
            field="avatar",
            content=content,
            filename=filename,
            content_type=content_type,
            operation="UpdateMyAvatar",
            request_options=request_options,
        )

    async def delete_my_avatar(self, *, request_options: RequestOptions | None = None) -> None:
        """Remove the caller's own avatar, leaving their initials (returns 204 No Content).
        Works for a person or an agent.
        """
        await self._request_void(
            OperationInfo(service="people", operation="delete_my_avatar", is_mutation=True),
            "DELETE",
            "/my/avatar.json",
            operation="DeleteMyAvatar",
            request_options=request_options,
        )

    async def get_my_preferences(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current user's preferences."""
        return await self._request(
            OperationInfo(service="people", operation="get_my_preferences", is_mutation=False),
            "GET",
            "/my/preferences.json",
            operation="GetMyPreferences",
            request_options=request_options,
        )

    async def update_my_preferences(
        self, *, person: dict, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update the current user's preferences.
        Rejections arrive as a field-keyed 422
        ({"errors": {"time_zone_name": ["is not included in the list"]}}), not the
        flat {error} body.

        Args:
            person: The person.
        """
        return await self._request(
            OperationInfo(service="people", operation="update_my_preferences", is_mutation=True),
            "PUT",
            "/my/preferences.json",
            json_body=self._compact(person=person),
            operation="UpdateMyPreferences",
            request_options=request_options,
        )

    async def my_profile(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current authenticated user's profile."""
        return await self._request(
            OperationInfo(service="people", operation="my_profile", is_mutation=False),
            "GET",
            "/my/profile.json",
            operation="GetMyProfile",
            request_options=request_options,
        )

    async def update_my_profile(
        self,
        *,
        name: str | None = None,
        email_address: str | None = None,
        title: str | None = None,
        bio: str | None = None,
        location: str | None = None,
        time_zone_name: str | None = None,
        first_week_day: str | None = None,
        time_format: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Update the current authenticated user's profile (returns 204 No Content).

        Args:
            name: The name.
            email_address: The person's login address. A Basecamp API token (`bc_at_…`) can't change
                it: a different address is refused with 403 and nothing is saved. Change it in
                Basecamp on the web.
            title: The title.
            bio: The bio.
            location: The location.
            time_zone_name: The time zone name.
            first_week_day: The first week day.
            time_format: The time format.
        """
        await self._request_void(
            OperationInfo(service="people", operation="update_my_profile", is_mutation=True),
            "PUT",
            "/my/profile.json",
            json_body=self._compact(
                name=name,
                email_address=email_address,
                title=title,
                bio=bio,
                location=location,
                time_zone_name=time_zone_name,
                first_week_day=first_week_day,
                time_format=time_format,
            ),
            operation="UpdateMyProfile",
            request_options=request_options,
        )

    async def list(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all people visible to the current user.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="people", operation="list", is_mutation=False),
            "/people.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListPeople",
            request_options=request_options,
        )

    async def list_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all people visible to the current user.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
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
            OperationInfo(service="people", operation="list", is_mutation=False),
            "/people.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListPeople",
            request_options=request_options,
        )

    async def get(self, *, person_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a person by ID.

        Args:
            person_id: The person id.
        """
        return await self._request(
            OperationInfo(service="people", operation="get", is_mutation=False, resource_id=person_id),
            "GET",
            f"/people/{person_id}.json",
            operation="GetPerson",
            request_options=request_options,
        )

    async def get_out_of_office(
        self, *, person_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get the out of office status for a person.

        Args:
            person_id: The person id.
        """
        return await self._request(
            OperationInfo(service="people", operation="get_out_of_office", is_mutation=False, resource_id=person_id),
            "GET",
            f"/people/{person_id}/out_of_office.json",
            operation="GetOutOfOffice",
            request_options=request_options,
        )

    async def enable_out_of_office(
        self, *, person_id: int, out_of_office: dict, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Enable or replace out of office for a person.
        Admins on Pro Pack accounts can manage others; otherwise self only.

        Args:
            person_id: The person id.
            out_of_office: The out of office.
        """
        return await self._request(
            OperationInfo(service="people", operation="enable_out_of_office", is_mutation=True, resource_id=person_id),
            "POST",
            f"/people/{person_id}/out_of_office.json",
            json_body=self._compact(out_of_office=out_of_office),
            operation="EnableOutOfOffice",
            request_options=request_options,
        )

    async def disable_out_of_office(self, *, person_id: int, request_options: RequestOptions | None = None) -> None:
        """Disable out of office for a person.
        Admins on Pro Pack accounts can manage others; otherwise self only.

        Args:
            person_id: The person id.
        """
        await self._request_void(
            OperationInfo(service="people", operation="disable_out_of_office", is_mutation=True, resource_id=person_id),
            "DELETE",
            f"/people/{person_id}/out_of_office.json",
            operation="DisableOutOfOffice",
            request_options=request_options,
        )

    async def enable_project_clients(
        self, *, project_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Enable clients on a project so client users can be added to it.

        A deliberate step separate from adding clients: it turns on the project's
        client-facing surface and applies the default client visibility (the
        timeline and most docked tools become client-visible; the card table,
        Campfire, and Doors stay private). UpdateProjectClientAccess never enables
        clients implicitly — enable first, then add. 403 unless the project can have
        clients (the account supports clients and the project is a standard
        project). Naturally idempotent: enabling an enabled project re-answers
        `{"clients_enabled": true}`.

        Args:
            project_id: The project id.
        """
        return await self._request(
            OperationInfo(
                service="people", operation="enable_project_clients", is_mutation=True, project_id=project_id
            ),
            "POST",
            f"/projects/{project_id}/client_enablement.json",
            operation="EnableProjectClients",
            request_options=request_options,
        )

    async def disable_project_clients(
        self, *, project_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Disable clients on a project.

        403 while the project still has any client users — revoke them first with
        UpdateProjectClientAccess. Naturally idempotent: disabling a project with
        clients already off re-answers `{"clients_enabled": false}`.

        Args:
            project_id: The project id.
        """
        return await self._request(
            OperationInfo(
                service="people", operation="disable_project_clients", is_mutation=True, project_id=project_id
            ),
            "DELETE",
            f"/projects/{project_id}/client_enablement.json",
            operation="DisableProjectClients",
            request_options=request_options,
        )

    async def list_for_project(
        self,
        *,
        project_id: int,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all active people on a project.

        Args:
            project_id: The project id.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="people", operation="list_for_project", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/people.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListProjectPeople",
            request_options=request_options,
        )

    async def list_for_project_page(
        self,
        *,
        project_id: int,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all active people on a project.

        Single-page read of ``list_for_project``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given
        here are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            project_id: The project id.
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
            OperationInfo(service="people", operation="list_for_project", is_mutation=False, project_id=project_id),
            f"/projects/{project_id}/people.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListProjectPeople",
            request_options=request_options,
        )

    async def update_project_client_access(
        self,
        *,
        project_id: int,
        grant: list[int] | None = None,
        revoke: list[int] | None = None,
        create: list[dict] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update project client access (grant/revoke/create client users).

        The client-side counterpart to UpdateProjectAccess: `grant` adds existing
        client users by id, `revoke` removes client users, and `create` invites
        brand-new clients by email (`name` optional, defaulting to the address).
        Only client users are eligible — a `grant` id belonging to a team member is
        rejected (omitted from `granted`) rather than cross-graded, and `revoke` never removes a team
        member. The response mirrors UpdateProjectAccess: `granted` and `revoked`
        people, each with `client: true`.

        Requires clients to be enabled on the project (EnableProjectClients);
        otherwise 403. Invitations are all-or-nothing: an invalid `create` row
        (including one with no email address) answers 422 with the rejected
        addresses and nobody is invited; new addresses that would exceed the
        account's user limit answer 429 and nobody is invited. Addresses already on
        the account take no seat and a repeated address counts once.

        The seat-limit 429 is a verdict, not throttling: it carries no Retry-After
        and re-asking cannot change the answer, so this operation declares
        `retryOn: [503]` and a 429 surfaces on the first attempt (status-mapped to
        `rate_limit`, since the wire status is the only signal). Every other
        operation but CreateEmbed retries on 429.

        Args:
            project_id: The project id.
            grant: Existing client people IDs to add to the project.
            revoke: Client people IDs to remove from the project.
            create: New clients to invite by email.
        """
        return await self._request(
            OperationInfo(
                service="people", operation="update_project_client_access", is_mutation=True, project_id=project_id
            ),
            "PUT",
            f"/projects/{project_id}/people/client_users.json",
            json_body=self._compact(grant=grant, revoke=revoke, create=create),
            operation="UpdateProjectClientAccess",
            request_options=request_options,
        )

    async def update_project_access(
        self,
        *,
        project_id: int,
        grant: list[int] | None = None,
        revoke: list[int] | None = None,
        create: list[dict] | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update project access (grant/revoke/create people).

        Grants team members and agents only. A client, in `grant` or by address in
        `create`, is skipped without an error and appears in neither `granted` nor
        `revoked`. Add clients with UpdateProjectClientAccess.

        Args:
            project_id: The project id.
            grant: The grant.
            revoke: The revoke.
            create: The create.
        """
        return await self._request(
            OperationInfo(service="people", operation="update_project_access", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/people/users.json",
            json_body=self._compact(grant=grant, revoke=revoke, create=create),
            operation="UpdateProjectAccess",
            request_options=request_options,
        )

    async def list_assignable(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """List people who can be assigned todos."""
        return await self._request_list(
            OperationInfo(service="people", operation="list_assignable", is_mutation=False),
            "/reports/todos/assigned.json",
            operation="ListAssignablePeople",
            request_options=request_options,
        )
