# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class TemplatesService(BaseService):
    def create_templatification(
        self,
        *,
        bucket_id: int,
        recording_id: int,
        template_name: str | None = None,
        copy_comments: bool | None = None,
        copy_assignments: bool | None = None,
        move_cards_to_triage: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Templatify a to-do list or card table.

        Args:
            bucket_id: The bucket id.
            recording_id: The to-do list or card table to templatify. Anything else is a 403.
            template_name: What to call the template. Defaults to the source recording's own title.
            copy_comments: Carry the comments across.
            copy_assignments: Carry assignees and the people involved across, adding them to the
                library if they are not already there.
            move_cards_to_triage: Gather the cards into Triage. Card tables only, and ignored
                otherwise.
        """
        return self._request(
            OperationInfo(
                service="templates",
                operation="create_templatification",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=recording_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/recordings/{recording_id}/templatifications.json",
            json_body=self._compact(
                template_name=template_name,
                copy_comments=copy_comments,
                copy_assignments=copy_assignments,
                move_cards_to_triage=move_cards_to_triage,
            ),
            operation="CreateTemplatification",
            request_options=request_options,
        )

    def get_templatification(
        self,
        *,
        bucket_id: int,
        recording_id: int,
        templatification_id: int,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get a templatification.

        Args:
            bucket_id: The bucket id.
            recording_id: The recording id.
            templatification_id: The templatification id.
        """
        return self._request(
            OperationInfo(
                service="templates",
                operation="get_templatification",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=templatification_id,
            ),
            "GET",
            f"/buckets/{bucket_id}/recordings/{recording_id}/templatifications/{templatification_id}.json",
            operation="GetTemplatification",
            request_options=request_options,
        )

    def get_library_card_tables(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the account's card table templates."""
        return self._request(
            OperationInfo(service="templates", operation="get_library_card_tables", is_mutation=False),
            "GET",
            "/template_library/card_tables.json",
            operation="GetTemplateLibraryCardTables",
            request_options=request_options,
        )

    def create_library_card_table(self, *, name: str, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Create a card table template with the default columns.

        Args:
            name: The template's name. Write-only: the response carries it as `title`.
        """
        return self._request(
            OperationInfo(service="templates", operation="create_library_card_table", is_mutation=True),
            "POST",
            "/template_library/card_tables.json",
            json_body=self._compact(name=name),
            operation="CreateTemplateLibraryCardTable",
            request_options=request_options,
        )

    def create_library_copy(
        self,
        *,
        template_recording_id: int,
        destination_project_id: int | None = None,
        destination_parent_id: int | None = None,
        adding_people_confirmed: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Start copying a to-do list or card table template into a project.

        Args:
            template_recording_id: The to-do list or card table in the library to copy.
            destination_project_id: The destination project. Basecamp resolves the container from
                the template's kind, so a caller naming a project needs to know nothing about docks
                or to-do sets. Supply this or destination_parent_id; if both are sent,
                destination_parent_id wins.
            destination_parent_id: The container to copy into, for a caller that already holds one:
                the project's to-do set for a to-do list template, or its dock for a card table. A
                caller who may not edit it gets 404, not 403.
            adding_people_confirmed: Confirm granting destination-project access to people
                referenced by the template.
        """
        return self._request(
            OperationInfo(service="templates", operation="create_library_copy", is_mutation=True),
            "POST",
            "/template_library/copies.json",
            json_body=self._compact(
                template_recording_id=template_recording_id,
                destination_project_id=destination_project_id,
                destination_parent_id=destination_parent_id,
                adding_people_confirmed=adding_people_confirmed,
            ),
            operation="CreateTemplateLibraryCopy",
            request_options=request_options,
        )

    def get_library_copy(self, *, copy_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current status of a to-do list template copy.

        Args:
            copy_id: The copy id.
        """
        return self._request(
            OperationInfo(service="templates", operation="get_library_copy", is_mutation=False, resource_id=copy_id),
            "GET",
            f"/template_library/copies/{copy_id}.json",
            operation="GetTemplateLibraryCopy",
            request_options=request_options,
        )

    def get_library_todolists(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the account's to-do list templates."""
        return self._request(
            OperationInfo(service="templates", operation="get_library_todolists", is_mutation=False),
            "GET",
            "/template_library/todolists.json",
            operation="GetTemplateLibraryTodolists",
            request_options=request_options,
        )

    def create_library_todolist(
        self, *, name: str, description: str | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create an empty to-do list template.

        Args:
            name: What to call the template.
            description: Rich text describing the template.
        """
        return self._request(
            OperationInfo(service="templates", operation="create_library_todolist", is_mutation=True),
            "POST",
            "/template_library/todolists.json",
            json_body=self._compact(name=name, description=description),
            operation="CreateTemplateLibraryTodolist",
            request_options=request_options,
        )

    def list(
        self,
        *,
        status: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all templates visible to the current user.

        Args:
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="templates", operation="list", is_mutation=False),
            "/templates.json",
            params=self._compact(status=status, page=page),
            max_items=max_items,
            operation="ListTemplates",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        status: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all templates visible to the current user.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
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
            OperationInfo(service="templates", operation="list", is_mutation=False),
            "/templates.json",
            params=self._compact(status=status, page=page),
            continuation=continuation,
            operation="ListTemplates",
            request_options=request_options,
        )

    def create(
        self,
        *,
        name: str,
        description: str | None = None,
        anchor_kind: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new template.

        Args:
            name: The name.
            description: The description.
            anchor_kind: What the template's dates count from: start (the default) counts weeks from
                the template's first week, deadline counts them from the week of the deadline.
                Basecamp refuses any other value with a 422.
        """
        return self._request(
            OperationInfo(service="templates", operation="create", is_mutation=True),
            "POST",
            "/templates.json",
            json_body=self._compact(name=name, description=description, anchor_kind=anchor_kind),
            operation="CreateTemplate",
            request_options=request_options,
        )

    def get(self, *, template_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single template by id.

        Args:
            template_id: The template id.
        """
        return self._request(
            OperationInfo(service="templates", operation="get", is_mutation=False, resource_id=template_id),
            "GET",
            f"/templates/{template_id}.json",
            operation="GetTemplate",
            request_options=request_options,
        )

    def update(
        self,
        *,
        template_id: int,
        name: str | None = None,
        description: str | None = None,
        anchor_kind: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing template.

        Args:
            template_id: The template id.
            name: The name.
            description: The description.
            anchor_kind: What the template's dates count from: start or deadline. Changing it moves
                the template's dates by whole weeks: to deadline, so that its latest date falls in
                the deadline week; to start, so that its earliest date falls in the first week. The
                kind and the dates change together shortly after the response; until then the
                template reads moving and refuses another change of kind, a project construction and
                a copy with a 422. Basecamp refuses any other value with a 422.
        """
        return self._request(
            OperationInfo(service="templates", operation="update", is_mutation=True, resource_id=template_id),
            "PUT",
            f"/templates/{template_id}.json",
            json_body=self._compact(name=name, description=description, anchor_kind=anchor_kind),
            operation="UpdateTemplate",
            request_options=request_options,
        )

    def delete(self, *, template_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a template (trash it).

        Args:
            template_id: The template id.
        """
        self._request_void(
            OperationInfo(service="templates", operation="delete", is_mutation=True, resource_id=template_id),
            "DELETE",
            f"/templates/{template_id}.json",
            operation="DeleteTemplate",
            request_options=request_options,
        )

    def create_project(
        self, *, template_id: int, project: dict, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a project from a template (asynchronous).

        Args:
            template_id: The template id.
            project: The project.
        """
        return self._request(
            OperationInfo(service="templates", operation="create_project", is_mutation=True, resource_id=template_id),
            "POST",
            f"/templates/{template_id}/project_constructions.json",
            json_body=self._compact(project=project),
            operation="CreateProjectFromTemplate",
            request_options=request_options,
        )

    def get_construction(
        self, *, template_id: int, construction_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get the status of a project construction.

        Args:
            template_id: The template id.
            construction_id: The construction id.
        """
        return self._request(
            OperationInfo(
                service="templates", operation="get_construction", is_mutation=False, resource_id=construction_id
            ),
            "GET",
            f"/templates/{template_id}/project_constructions/{construction_id}.json",
            operation="GetProjectConstruction",
            request_options=request_options,
        )


class AsyncTemplatesService(AsyncBaseService):
    async def create_templatification(
        self,
        *,
        bucket_id: int,
        recording_id: int,
        template_name: str | None = None,
        copy_comments: bool | None = None,
        copy_assignments: bool | None = None,
        move_cards_to_triage: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Templatify a to-do list or card table.

        Args:
            bucket_id: The bucket id.
            recording_id: The to-do list or card table to templatify. Anything else is a 403.
            template_name: What to call the template. Defaults to the source recording's own title.
            copy_comments: Carry the comments across.
            copy_assignments: Carry assignees and the people involved across, adding them to the
                library if they are not already there.
            move_cards_to_triage: Gather the cards into Triage. Card tables only, and ignored
                otherwise.
        """
        return await self._request(
            OperationInfo(
                service="templates",
                operation="create_templatification",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=recording_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/recordings/{recording_id}/templatifications.json",
            json_body=self._compact(
                template_name=template_name,
                copy_comments=copy_comments,
                copy_assignments=copy_assignments,
                move_cards_to_triage=move_cards_to_triage,
            ),
            operation="CreateTemplatification",
            request_options=request_options,
        )

    async def get_templatification(
        self,
        *,
        bucket_id: int,
        recording_id: int,
        templatification_id: int,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Get a templatification.

        Args:
            bucket_id: The bucket id.
            recording_id: The recording id.
            templatification_id: The templatification id.
        """
        return await self._request(
            OperationInfo(
                service="templates",
                operation="get_templatification",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=templatification_id,
            ),
            "GET",
            f"/buckets/{bucket_id}/recordings/{recording_id}/templatifications/{templatification_id}.json",
            operation="GetTemplatification",
            request_options=request_options,
        )

    async def get_library_card_tables(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the account's card table templates."""
        return await self._request(
            OperationInfo(service="templates", operation="get_library_card_tables", is_mutation=False),
            "GET",
            "/template_library/card_tables.json",
            operation="GetTemplateLibraryCardTables",
            request_options=request_options,
        )

    async def create_library_card_table(
        self, *, name: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a card table template with the default columns.

        Args:
            name: The template's name. Write-only: the response carries it as `title`.
        """
        return await self._request(
            OperationInfo(service="templates", operation="create_library_card_table", is_mutation=True),
            "POST",
            "/template_library/card_tables.json",
            json_body=self._compact(name=name),
            operation="CreateTemplateLibraryCardTable",
            request_options=request_options,
        )

    async def create_library_copy(
        self,
        *,
        template_recording_id: int,
        destination_project_id: int | None = None,
        destination_parent_id: int | None = None,
        adding_people_confirmed: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Start copying a to-do list or card table template into a project.

        Args:
            template_recording_id: The to-do list or card table in the library to copy.
            destination_project_id: The destination project. Basecamp resolves the container from
                the template's kind, so a caller naming a project needs to know nothing about docks
                or to-do sets. Supply this or destination_parent_id; if both are sent,
                destination_parent_id wins.
            destination_parent_id: The container to copy into, for a caller that already holds one:
                the project's to-do set for a to-do list template, or its dock for a card table. A
                caller who may not edit it gets 404, not 403.
            adding_people_confirmed: Confirm granting destination-project access to people
                referenced by the template.
        """
        return await self._request(
            OperationInfo(service="templates", operation="create_library_copy", is_mutation=True),
            "POST",
            "/template_library/copies.json",
            json_body=self._compact(
                template_recording_id=template_recording_id,
                destination_project_id=destination_project_id,
                destination_parent_id=destination_parent_id,
                adding_people_confirmed=adding_people_confirmed,
            ),
            operation="CreateTemplateLibraryCopy",
            request_options=request_options,
        )

    async def get_library_copy(self, *, copy_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current status of a to-do list template copy.

        Args:
            copy_id: The copy id.
        """
        return await self._request(
            OperationInfo(service="templates", operation="get_library_copy", is_mutation=False, resource_id=copy_id),
            "GET",
            f"/template_library/copies/{copy_id}.json",
            operation="GetTemplateLibraryCopy",
            request_options=request_options,
        )

    async def get_library_todolists(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the account's to-do list templates."""
        return await self._request(
            OperationInfo(service="templates", operation="get_library_todolists", is_mutation=False),
            "GET",
            "/template_library/todolists.json",
            operation="GetTemplateLibraryTodolists",
            request_options=request_options,
        )

    async def create_library_todolist(
        self, *, name: str, description: str | None = None, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create an empty to-do list template.

        Args:
            name: What to call the template.
            description: Rich text describing the template.
        """
        return await self._request(
            OperationInfo(service="templates", operation="create_library_todolist", is_mutation=True),
            "POST",
            "/template_library/todolists.json",
            json_body=self._compact(name=name, description=description),
            operation="CreateTemplateLibraryTodolist",
            request_options=request_options,
        )

    async def list(
        self,
        *,
        status: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all templates visible to the current user.

        Args:
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="templates", operation="list", is_mutation=False),
            "/templates.json",
            params=self._compact(status=status, page=page),
            max_items=max_items,
            operation="ListTemplates",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        status: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all templates visible to the current user.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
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
            OperationInfo(service="templates", operation="list", is_mutation=False),
            "/templates.json",
            params=self._compact(status=status, page=page),
            continuation=continuation,
            operation="ListTemplates",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        name: str,
        description: str | None = None,
        anchor_kind: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new template.

        Args:
            name: The name.
            description: The description.
            anchor_kind: What the template's dates count from: start (the default) counts weeks from
                the template's first week, deadline counts them from the week of the deadline.
                Basecamp refuses any other value with a 422.
        """
        return await self._request(
            OperationInfo(service="templates", operation="create", is_mutation=True),
            "POST",
            "/templates.json",
            json_body=self._compact(name=name, description=description, anchor_kind=anchor_kind),
            operation="CreateTemplate",
            request_options=request_options,
        )

    async def get(self, *, template_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single template by id.

        Args:
            template_id: The template id.
        """
        return await self._request(
            OperationInfo(service="templates", operation="get", is_mutation=False, resource_id=template_id),
            "GET",
            f"/templates/{template_id}.json",
            operation="GetTemplate",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        template_id: int,
        name: str | None = None,
        description: str | None = None,
        anchor_kind: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing template.

        Args:
            template_id: The template id.
            name: The name.
            description: The description.
            anchor_kind: What the template's dates count from: start or deadline. Changing it moves
                the template's dates by whole weeks: to deadline, so that its latest date falls in
                the deadline week; to start, so that its earliest date falls in the first week. The
                kind and the dates change together shortly after the response; until then the
                template reads moving and refuses another change of kind, a project construction and
                a copy with a 422. Basecamp refuses any other value with a 422.
        """
        return await self._request(
            OperationInfo(service="templates", operation="update", is_mutation=True, resource_id=template_id),
            "PUT",
            f"/templates/{template_id}.json",
            json_body=self._compact(name=name, description=description, anchor_kind=anchor_kind),
            operation="UpdateTemplate",
            request_options=request_options,
        )

    async def delete(self, *, template_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a template (trash it).

        Args:
            template_id: The template id.
        """
        await self._request_void(
            OperationInfo(service="templates", operation="delete", is_mutation=True, resource_id=template_id),
            "DELETE",
            f"/templates/{template_id}.json",
            operation="DeleteTemplate",
            request_options=request_options,
        )

    async def create_project(
        self, *, template_id: int, project: dict, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Create a project from a template (asynchronous).

        Args:
            template_id: The template id.
            project: The project.
        """
        return await self._request(
            OperationInfo(service="templates", operation="create_project", is_mutation=True, resource_id=template_id),
            "POST",
            f"/templates/{template_id}/project_constructions.json",
            json_body=self._compact(project=project),
            operation="CreateProjectFromTemplate",
            request_options=request_options,
        )

    async def get_construction(
        self, *, template_id: int, construction_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get the status of a project construction.

        Args:
            template_id: The template id.
            construction_id: The construction id.
        """
        return await self._request(
            OperationInfo(
                service="templates", operation="get_construction", is_mutation=False, resource_id=construction_id
            ),
            "GET",
            f"/templates/{template_id}/project_constructions/{construction_id}.json",
            operation="GetProjectConstruction",
            request_options=request_options,
        )
