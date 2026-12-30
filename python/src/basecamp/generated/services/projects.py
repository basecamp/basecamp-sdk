# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions
from basecamp.generated.types import StarLink


class ProjectsService(BaseService):
    def star_bucket(self, *, bucket_id: int, request_options: RequestOptions | None = None) -> None:
        """Star a bucket (a project or a folder) on the current user's home page.
        Returns 204 No Content. 403 when the account cannot pin projects.

        This is the route a `star_url` names; prefer the link method on the
        model's typed star link.

        Args:
            bucket_id: The bucket id.
        """
        self._request_void(
            OperationInfo(service="projects", operation="star_bucket", is_mutation=True, project_id=bucket_id),
            "POST",
            f"/buckets/{bucket_id}/stars.json",
            operation="StarBucket",
            request_options=request_options,
        )

    def star_bucket_by_link(self, link: StarLink, *, request_options: RequestOptions | None = None) -> None:
        """Star a bucket (a project or a folder) on the current user's home page.
        Returns 204 No Content. 403 when the account cannot pin projects.

        Sent to a server-provided Star link rather than built from ids: the same request
        ``star_bucket`` makes, to the link's URL verbatim (SPEC section 24). The link
        must be an absolute URL on the configured origin (a link Basecamp wrote on its
        app host is moved onto it), in this client's account, ending in ``stars``;
        anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The Star link, as received or rebuilt with ``StarLink(url)``.
        """
        url = self._link_url(link, kind="Star", path_suffix="stars")
        self._request_void(
            OperationInfo(service="projects", operation="star_bucket", is_mutation=True),
            "POST",
            url,
            operation="StarBucket",
            request_options=request_options,
        )

    def unstar_bucket(self, *, bucket_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's star from a bucket (a project or a folder).
        Returns 204 No Content. 403 when the account cannot pin projects.

        This is the route a `star_url` names; prefer the link method on the
        model's typed star link.

        Args:
            bucket_id: The bucket id.
        """
        self._request_void(
            OperationInfo(service="projects", operation="unstar_bucket", is_mutation=True, project_id=bucket_id),
            "DELETE",
            f"/buckets/{bucket_id}/stars.json",
            operation="UnstarBucket",
            request_options=request_options,
        )

    def unstar_bucket_by_link(self, link: StarLink, *, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's star from a bucket (a project or a folder).
        Returns 204 No Content. 403 when the account cannot pin projects.

        Sent to a server-provided Star link rather than built from ids: the same request
        ``unstar_bucket`` makes, to the link's URL verbatim (SPEC section 24). The link
        must be an absolute URL on the configured origin (a link Basecamp wrote on its
        app host is moved onto it), in this client's account, ending in ``stars``;
        anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The Star link, as received or rebuilt with ``StarLink(url)``.
        """
        url = self._link_url(link, kind="Star", path_suffix="stars")
        self._request_void(
            OperationInfo(service="projects", operation="unstar_bucket", is_mutation=True),
            "DELETE",
            url,
            operation="UnstarBucket",
            request_options=request_options,
        )

    def join_project(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Join the current person to an all-access project. A 302 error means they're already on it.

        Returns 201 Created with no body. The API counterpart of opening an
        all-access project in the web app and joining it; UpdateProjectAccess, by
        contrast, grants or revokes access for the people it names.

        The project's `admissions` policy decides who may join: `team` admits the
        account's team (not clients) and its agents, `employee` the team members and
        agents who belong to the account's own company, and `invite` only account
        owners. An agent's own token joins as a person does, and a personal agent
        joins only a project its boss is already on; a token a person delegated to
        an agent acts as that person.

        A project that doesn't exist, or whose policy doesn't admit the current
        person, answers 404. The policy is checked first, so that includes people
        who already have access but aren't admitted by it, such as a client. When
        the policy admits the person and they already have access, nothing changes
        and Basecamp answers `302 Found` to the project instead of 201. No SDK
        follows a write's redirect, so every SDK raises an API error carrying 302
        (in a browser, TypeScript's carries no status: the browser hides it). Read
        that 302 as already joined: the person is on the project.

        ListProjects lists only projects the person already has access to. Find one
        to join with ListProjectsDirectory, whose `can_join` marks them. An owner
        who isn't yet on an `invite` project gets 403 from GetProject, with
        `admission_url` and `admission_method` in the body naming this operation.
        Reading a project, or most resources in one, that the person could join
        joins them as this operation does, without subscribing them.

        Not retried on 429 or 503: after a join whose 201 was lost, a replay
        answers the 302, so it would report a join that worked as an error.

        Args:
            project_id: The project id.
        """
        self._request_void(
            OperationInfo(service="projects", operation="join_project", is_mutation=True, project_id=project_id),
            "POST",
            f"/buckets/{project_id}/admissions.json",
            operation="JoinProject",
            request_options=request_options,
        )

    def get_home(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current user's home screen: the projects on it (pinned first, then
        recently visited), their folders, and the order of everything at the root.
        This endpoint is not paginated.

        `projects` is one array built from two lists, pinned projects then recent
        ones; each entry is the shared project projection plus `bookmarked`.
        `stacks` are the user's folders (the Folder shape ListFolders returns,
        plus `bookmarked`). `ordered_root_bucket_ids` is the home screen's order
        of the top-level items, projects and folders together, by bucket id.
        ListRecentProjects reads the raw visit log behind the recent half;
        ListFolders and GetFolder manage the folders.
        """
        return self._request(
            OperationInfo(service="projects", operation="get_home", is_mutation=False),
            "GET",
            "/home.json",
            operation="GetHome",
            request_options=request_options,
        )

    def list_recent_projects(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """List the projects the current user has most recently visited, most recent visit first.
        Reads the per-user visit log — capped at the 50 most recent visits, keeping
        only active projects the user can still access — not the home grid's
        pinned-exclusion and padding. This endpoint is not paginated. Each entry is
        the standard project projection plus the current user's bookmarked flag. A
        visit is recorded when the user opens a project in Basecamp, when they
        create one, and by RecordProjectVisit.
        """
        return self._request_list(
            OperationInfo(service="projects", operation="list_recent_projects", is_mutation=False),
            "/my/recent_projects.json",
            operation="ListRecentProjects",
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
        """List projects (active by default; optionally archived/trashed).

        Args:
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="projects", operation="list", is_mutation=False),
            "/projects.json",
            params=self._compact(status=status, page=page),
            max_items=max_items,
            operation="ListProjects",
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
        """List projects (active by default; optionally archived/trashed).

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
            OperationInfo(service="projects", operation="list", is_mutation=False),
            "/projects.json",
            params=self._compact(status=status, page=page),
            continuation=continuation,
            operation="ListProjects",
            request_options=request_options,
        )

    def create(
        self,
        *,
        name: str,
        description: str | None = None,
        color: str | None = None,
        purpose: str | None = None,
        admissions: str | None = None,
        timesheet_enabled: bool | None = None,
        wallpaper_mode: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new project.

        Args:
            name: The name.
            description: The description.
            color: The project's color, used for it on calendars: white, red, orange, yellow, green,
                blue, aqua, purple, gray, pink or brown. Omitted, Basecamp derives one from the
                project's name. Basecamp answers a value outside the enum with a server error, not a
                validation error.
            purpose: What kind of project it is: `topic` (a regular project, the default), `team`,
                or `company_hq` (the account's Company HQ, at most one per account; a second answers
                422). BC3's enum also has `guide`, which marks a project as a sample nobody can edit
                afterwards, so it isn't offered.
            admissions: Who may join a project without an invitation. Values from bc3
                app/models/project/admissible.rb (`enum :admissions`). Open: Basecamp can add a
                value. A value this SDK does not list still decodes, keeps its exact string, and is
                sent back unchanged.
            timesheet_enabled: Turn on the project's timesheet. Basecamp ignores this when the
                caller can't use timesheets (the account lacks them, or the caller is a client).
            wallpaper_mode: How a wallpaper uploaded later is laid out. UpdateProjectWallpaper
                uploads one.
        """
        return self._request(
            OperationInfo(service="projects", operation="create", is_mutation=True),
            "POST",
            "/projects.json",
            json_body=self._compact(
                name=name,
                description=description,
                color=color,
                purpose=purpose,
                admissions=admissions,
                timesheet_enabled=timesheet_enabled,
                wallpaper_mode=wallpaper_mode,
            ),
            operation="CreateProject",
            request_options=request_options,
        )

    def list_projects_directory(
        self,
        *,
        name_filter: str | None = None,
        show_archived_and_trashed: bool | None = None,
        view: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List the project directory: every project the current user can see in the
        account, including all-access projects they have not joined, alphabetical
        by name, 100 per page. Each entry says whether the user can join it
        (`can_join`) and whether they have starred it, which pins it to their
        home screen (`bookmarked`).
        Active and playground projects by default; `show_archived_and_trashed`
        adds archived and trashed ones, and `view: inactive` lists only archived
        and trashed ones (the apps' Archived & Trashed tab).

        Args:
            name_filter: Only projects whose name contains this fragment.
            show_archived_and_trashed: Include archived and trashed projects alongside active ones.
                Ignored when `view` is `inactive`.
            view: `inactive` lists only archived and trashed projects, whatever
                `show_archived_and_trashed` says. Omit it for the default listing.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="projects", operation="list_projects_directory", is_mutation=False),
            "/projects/directory.json",
            params=self._compact(
                name_filter=name_filter, show_archived_and_trashed=show_archived_and_trashed, view=view, page=page
            ),
            max_items=max_items,
            operation="ListProjectsDirectory",
            request_options=request_options,
        )

    def list_projects_directory_page(
        self,
        *,
        name_filter: str | None = None,
        show_archived_and_trashed: bool | None = None,
        view: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List the project directory: every project the current user can see in the
        account, including all-access projects they have not joined, alphabetical
        by name, 100 per page. Each entry says whether the user can join it
        (`can_join`) and whether they have starred it, which pins it to their
        home screen (`bookmarked`).
        Active and playground projects by default; `show_archived_and_trashed`
        adds archived and trashed ones, and `view: inactive` lists only archived
        and trashed ones (the apps' Archived & Trashed tab).

        Single-page read of ``list_projects_directory``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            name_filter: Only projects whose name contains this fragment.
            show_archived_and_trashed: Include archived and trashed projects alongside active ones.
                Ignored when `view` is `inactive`.
            view: `inactive` lists only archived and trashed projects, whatever
                `show_archived_and_trashed` says. Omit it for the default listing.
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
            OperationInfo(service="projects", operation="list_projects_directory", is_mutation=False),
            "/projects/directory.json",
            params=self._compact(
                name_filter=name_filter, show_archived_and_trashed=show_archived_and_trashed, view=view, page=page
            ),
            continuation=continuation,
            operation="ListProjectsDirectory",
            request_options=request_options,
        )

    def get(self, *, project_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single project by id.

        Args:
            project_id: The project id.
        """
        return self._request(
            OperationInfo(service="projects", operation="get", is_mutation=False, project_id=project_id),
            "GET",
            f"/projects/{project_id}.json",
            operation="GetProject",
            request_options=request_options,
        )

    def update(
        self,
        *,
        project_id: int,
        name: str,
        description: str | None = None,
        admissions: str | None = None,
        schedule_attributes: dict | None = None,
        wallpaper_mode: str | None = None,
        color: str | None = None,
        purpose: str | None = None,
        timesheet_enabled: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing project.

        Args:
            project_id: The project id.
            name: The name.
            description: The description.
            admissions: Who may join a project without an invitation. Values from bc3
                app/models/project/admissible.rb (`enum :admissions`). Open: Basecamp can add a
                value. A value this SDK does not list still decodes, keeps its exact string, and is
                sent back unchanged.
            schedule_attributes: The schedule attributes.
            wallpaper_mode: How the project's wallpaper is laid out. Changes only the layout of a
                wallpaper already attached; UpdateProjectWallpaper uploads one.
            color: The project's color, used for it on calendars: white, red, orange, yellow, green,
                blue, aqua, purple, gray, pink or brown. An empty string clears it, and Basecamp
                derives one from the project's name again. A value outside the enum answers a server
                error, not a validation error. The `color` a project read returns is something else:
                the caller's own color for the project on their home screen, null unless they set
                one.
            purpose: What kind of project it is: `topic` (a regular project), `team`, or
                `company_hq` (the account's Company HQ). Changing a `topic` to anything else deletes
                the project's start and end dates. An account has at most one `company_hq`; asking
                for a second answers 422. BC3's enum also has `guide`, which marks a project as a
                sample nobody can edit afterwards, so it isn't offered.
            timesheet_enabled: Turn the project's timesheet on or off. Basecamp ignores this when
                the caller can't use timesheets (the account lacks them, or the caller is a client).
        """
        return self._request(
            OperationInfo(service="projects", operation="update", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}.json",
            json_body=self._compact(
                name=name,
                description=description,
                admissions=admissions,
                schedule_attributes=schedule_attributes,
                wallpaper_mode=wallpaper_mode,
                color=color,
                purpose=purpose,
                timesheet_enabled=timesheet_enabled,
            ),
            operation="UpdateProject",
            request_options=request_options,
        )

    def trash(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Trash a project (returns 204 No Content).

        On a plan without archiving and trashing, this deletes the project
        permanently instead: it can't be restored from the trash. Check
        `limits.can_archive_and_trash_projects` with GetAccount first.

        Args:
            project_id: The project id.
        """
        self._request_void(
            OperationInfo(service="projects", operation="trash", is_mutation=True, project_id=project_id),
            "DELETE",
            f"/projects/{project_id}.json",
            operation="TrashProject",
            request_options=request_options,
        )

    def update_project_logo(
        self,
        *,
        project_id: int,
        content: bytes,
        filename: str,
        content_type: str,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Upload or replace the project's logo (returns 204 No Content).
        Uses the existing project image formats; maximum 5 MiB. Wallpaper is unchanged.
        People and agents who can edit the project may use this operation; others get 403, and projects outside the caller's visibility get 404.

        Args:
            project_id: The project id.
            content: Raw bytes of the file to upload.
            filename: Filename for the uploaded file.
            content_type: MIME content type of the upload (e.g. "image/png").
        """
        self._request_multipart_void(
            OperationInfo(service="projects", operation="update_project_logo", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/logo.json",
            field="logo",
            content=content,
            filename=filename,
            content_type=content_type,
            operation="UpdateProjectLogo",
            request_options=request_options,
        )

    def remove_project_logo(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the project's logo (returns 204 even when absent). Wallpaper is unchanged.
        People and agents who can edit the project may use this operation; others get 403, and projects outside the caller's visibility get 404.

        Args:
            project_id: The project id.
        """
        self._request_void(
            OperationInfo(service="projects", operation="remove_project_logo", is_mutation=True, project_id=project_id),
            "DELETE",
            f"/projects/{project_id}/logo.json",
            operation="RemoveProjectLogo",
            request_options=request_options,
        )

    def record_project_visit(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Record that the current user visited a project, moving it to the front of ListRecentProjects (returns 204 No Content).
        Idempotent: re-recording a visit refreshes the same entry. Visits to
        archived or trashed projects are accepted but not recorded, and an
        inaccessible project answers 404.

        Args:
            project_id: The project id.
        """
        self._request_void(
            OperationInfo(
                service="projects", operation="record_project_visit", is_mutation=True, project_id=project_id
            ),
            "POST",
            f"/projects/{project_id}/recent_visit.json",
            operation="RecordProjectVisit",
            request_options=request_options,
        )

    def unarchive(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Restore a project to active status from trash as well as from the archive (returns 204 No Content).
        This is the inverse of both ArchiveProject and TrashProject. Restoring counts against
        the account's project limit, so it answers 507 when that limit is already reached.

        Args:
            project_id: The project id.
        """
        self._request_void(
            OperationInfo(service="projects", operation="unarchive", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/status/active.json",
            operation="UnarchiveProject",
            request_options=request_options,
        )

    def archive(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Archive a project, removing it from the active project list (returns 204 No Content).
        Accounts on the admin pro pack may restrict archiving to admins and the project's
        creator, which answers 403. So does a plan without archiving: see
        `limits.can_archive_and_trash_projects` in GetAccount.

        Args:
            project_id: The project id.
        """
        self._request_void(
            OperationInfo(service="projects", operation="archive", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/status/archived.json",
            operation="ArchiveProject",
            request_options=request_options,
        )

    def update_project_wallpaper(
        self,
        *,
        project_id: int,
        content: bytes,
        filename: str,
        content_type: str,
        mode: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Upload or replace the project's wallpaper (returns 204 No Content).
        Uses the project's existing image validations, including GIF, HEIC and HEIF. Maximum 10 MB.
        People and personal assistants follow project-edit permissions; shared agents are refused.

        Args:
            project_id: The project id.
            content: Raw bytes of the file to upload.
            filename: Filename for the uploaded file.
            content_type: MIME content type of the upload (e.g. "image/png").
            mode: How the wallpaper is laid out. Omitted, the project's current mode is kept.
        """
        self._request_multipart_void(
            OperationInfo(
                service="projects", operation="update_project_wallpaper", is_mutation=True, project_id=project_id
            ),
            "PUT",
            f"/projects/{project_id}/wallpaper.json",
            field="wallpaper",
            content=content,
            filename=filename,
            content_type=content_type,
            params=self._compact(mode=mode),
            operation="UpdateProjectWallpaper",
            request_options=request_options,
        )

    def remove_project_wallpaper(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the project's wallpaper (returns 204 No Content).
        People and personal assistants follow project-edit permissions; shared agents are refused.

        Args:
            project_id: The project id.
        """
        self._request_void(
            OperationInfo(
                service="projects", operation="remove_project_wallpaper", is_mutation=True, project_id=project_id
            ),
            "DELETE",
            f"/projects/{project_id}/wallpaper.json",
            operation="RemoveProjectWallpaper",
            request_options=request_options,
        )


class AsyncProjectsService(AsyncBaseService):
    async def star_bucket(self, *, bucket_id: int, request_options: RequestOptions | None = None) -> None:
        """Star a bucket (a project or a folder) on the current user's home page.
        Returns 204 No Content. 403 when the account cannot pin projects.

        This is the route a `star_url` names; prefer the link method on the
        model's typed star link.

        Args:
            bucket_id: The bucket id.
        """
        await self._request_void(
            OperationInfo(service="projects", operation="star_bucket", is_mutation=True, project_id=bucket_id),
            "POST",
            f"/buckets/{bucket_id}/stars.json",
            operation="StarBucket",
            request_options=request_options,
        )

    async def star_bucket_by_link(self, link: StarLink, *, request_options: RequestOptions | None = None) -> None:
        """Star a bucket (a project or a folder) on the current user's home page.
        Returns 204 No Content. 403 when the account cannot pin projects.

        Sent to a server-provided Star link rather than built from ids: the same request
        ``star_bucket`` makes, to the link's URL verbatim (SPEC section 24). The link
        must be an absolute URL on the configured origin (a link Basecamp wrote on its
        app host is moved onto it), in this client's account, ending in ``stars``;
        anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The Star link, as received or rebuilt with ``StarLink(url)``.
        """
        url = self._link_url(link, kind="Star", path_suffix="stars")
        await self._request_void(
            OperationInfo(service="projects", operation="star_bucket", is_mutation=True),
            "POST",
            url,
            operation="StarBucket",
            request_options=request_options,
        )

    async def unstar_bucket(self, *, bucket_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's star from a bucket (a project or a folder).
        Returns 204 No Content. 403 when the account cannot pin projects.

        This is the route a `star_url` names; prefer the link method on the
        model's typed star link.

        Args:
            bucket_id: The bucket id.
        """
        await self._request_void(
            OperationInfo(service="projects", operation="unstar_bucket", is_mutation=True, project_id=bucket_id),
            "DELETE",
            f"/buckets/{bucket_id}/stars.json",
            operation="UnstarBucket",
            request_options=request_options,
        )

    async def unstar_bucket_by_link(self, link: StarLink, *, request_options: RequestOptions | None = None) -> None:
        """Remove the current user's star from a bucket (a project or a folder).
        Returns 204 No Content. 403 when the account cannot pin projects.

        Sent to a server-provided Star link rather than built from ids: the same request
        ``unstar_bucket`` makes, to the link's URL verbatim (SPEC section 24). The link
        must be an absolute URL on the configured origin (a link Basecamp wrote on its
        app host is moved onto it), in this client's account, ending in ``stars``;
        anything else raises ``UsageError`` before any request or hook.

        Args:
            link: The Star link, as received or rebuilt with ``StarLink(url)``.
        """
        url = self._link_url(link, kind="Star", path_suffix="stars")
        await self._request_void(
            OperationInfo(service="projects", operation="unstar_bucket", is_mutation=True),
            "DELETE",
            url,
            operation="UnstarBucket",
            request_options=request_options,
        )

    async def join_project(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Join the current person to an all-access project. A 302 error means they're already on it.

        Returns 201 Created with no body. The API counterpart of opening an
        all-access project in the web app and joining it; UpdateProjectAccess, by
        contrast, grants or revokes access for the people it names.

        The project's `admissions` policy decides who may join: `team` admits the
        account's team (not clients) and its agents, `employee` the team members and
        agents who belong to the account's own company, and `invite` only account
        owners. An agent's own token joins as a person does, and a personal agent
        joins only a project its boss is already on; a token a person delegated to
        an agent acts as that person.

        A project that doesn't exist, or whose policy doesn't admit the current
        person, answers 404. The policy is checked first, so that includes people
        who already have access but aren't admitted by it, such as a client. When
        the policy admits the person and they already have access, nothing changes
        and Basecamp answers `302 Found` to the project instead of 201. No SDK
        follows a write's redirect, so every SDK raises an API error carrying 302
        (in a browser, TypeScript's carries no status: the browser hides it). Read
        that 302 as already joined: the person is on the project.

        ListProjects lists only projects the person already has access to. Find one
        to join with ListProjectsDirectory, whose `can_join` marks them. An owner
        who isn't yet on an `invite` project gets 403 from GetProject, with
        `admission_url` and `admission_method` in the body naming this operation.
        Reading a project, or most resources in one, that the person could join
        joins them as this operation does, without subscribing them.

        Not retried on 429 or 503: after a join whose 201 was lost, a replay
        answers the 302, so it would report a join that worked as an error.

        Args:
            project_id: The project id.
        """
        await self._request_void(
            OperationInfo(service="projects", operation="join_project", is_mutation=True, project_id=project_id),
            "POST",
            f"/buckets/{project_id}/admissions.json",
            operation="JoinProject",
            request_options=request_options,
        )

    async def get_home(self, *, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get the current user's home screen: the projects on it (pinned first, then
        recently visited), their folders, and the order of everything at the root.
        This endpoint is not paginated.

        `projects` is one array built from two lists, pinned projects then recent
        ones; each entry is the shared project projection plus `bookmarked`.
        `stacks` are the user's folders (the Folder shape ListFolders returns,
        plus `bookmarked`). `ordered_root_bucket_ids` is the home screen's order
        of the top-level items, projects and folders together, by bucket id.
        ListRecentProjects reads the raw visit log behind the recent half;
        ListFolders and GetFolder manage the folders.
        """
        return await self._request(
            OperationInfo(service="projects", operation="get_home", is_mutation=False),
            "GET",
            "/home.json",
            operation="GetHome",
            request_options=request_options,
        )

    async def list_recent_projects(self, *, request_options: RequestOptions | None = None) -> ListResult:
        """List the projects the current user has most recently visited, most recent visit first.
        Reads the per-user visit log — capped at the 50 most recent visits, keeping
        only active projects the user can still access — not the home grid's
        pinned-exclusion and padding. This endpoint is not paginated. Each entry is
        the standard project projection plus the current user's bookmarked flag. A
        visit is recorded when the user opens a project in Basecamp, when they
        create one, and by RecordProjectVisit.
        """
        return await self._request_list(
            OperationInfo(service="projects", operation="list_recent_projects", is_mutation=False),
            "/my/recent_projects.json",
            operation="ListRecentProjects",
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
        """List projects (active by default; optionally archived/trashed).

        Args:
            status: active|archived|trashed
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="projects", operation="list", is_mutation=False),
            "/projects.json",
            params=self._compact(status=status, page=page),
            max_items=max_items,
            operation="ListProjects",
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
        """List projects (active by default; optionally archived/trashed).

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
            OperationInfo(service="projects", operation="list", is_mutation=False),
            "/projects.json",
            params=self._compact(status=status, page=page),
            continuation=continuation,
            operation="ListProjects",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        name: str,
        description: str | None = None,
        color: str | None = None,
        purpose: str | None = None,
        admissions: str | None = None,
        timesheet_enabled: bool | None = None,
        wallpaper_mode: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new project.

        Args:
            name: The name.
            description: The description.
            color: The project's color, used for it on calendars: white, red, orange, yellow, green,
                blue, aqua, purple, gray, pink or brown. Omitted, Basecamp derives one from the
                project's name. Basecamp answers a value outside the enum with a server error, not a
                validation error.
            purpose: What kind of project it is: `topic` (a regular project, the default), `team`,
                or `company_hq` (the account's Company HQ, at most one per account; a second answers
                422). BC3's enum also has `guide`, which marks a project as a sample nobody can edit
                afterwards, so it isn't offered.
            admissions: Who may join a project without an invitation. Values from bc3
                app/models/project/admissible.rb (`enum :admissions`). Open: Basecamp can add a
                value. A value this SDK does not list still decodes, keeps its exact string, and is
                sent back unchanged.
            timesheet_enabled: Turn on the project's timesheet. Basecamp ignores this when the
                caller can't use timesheets (the account lacks them, or the caller is a client).
            wallpaper_mode: How a wallpaper uploaded later is laid out. UpdateProjectWallpaper
                uploads one.
        """
        return await self._request(
            OperationInfo(service="projects", operation="create", is_mutation=True),
            "POST",
            "/projects.json",
            json_body=self._compact(
                name=name,
                description=description,
                color=color,
                purpose=purpose,
                admissions=admissions,
                timesheet_enabled=timesheet_enabled,
                wallpaper_mode=wallpaper_mode,
            ),
            operation="CreateProject",
            request_options=request_options,
        )

    async def list_projects_directory(
        self,
        *,
        name_filter: str | None = None,
        show_archived_and_trashed: bool | None = None,
        view: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List the project directory: every project the current user can see in the
        account, including all-access projects they have not joined, alphabetical
        by name, 100 per page. Each entry says whether the user can join it
        (`can_join`) and whether they have starred it, which pins it to their
        home screen (`bookmarked`).
        Active and playground projects by default; `show_archived_and_trashed`
        adds archived and trashed ones, and `view: inactive` lists only archived
        and trashed ones (the apps' Archived & Trashed tab).

        Args:
            name_filter: Only projects whose name contains this fragment.
            show_archived_and_trashed: Include archived and trashed projects alongside active ones.
                Ignored when `view` is `inactive`.
            view: `inactive` lists only archived and trashed projects, whatever
                `show_archived_and_trashed` says. Omit it for the default listing.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="projects", operation="list_projects_directory", is_mutation=False),
            "/projects/directory.json",
            params=self._compact(
                name_filter=name_filter, show_archived_and_trashed=show_archived_and_trashed, view=view, page=page
            ),
            max_items=max_items,
            operation="ListProjectsDirectory",
            request_options=request_options,
        )

    async def list_projects_directory_page(
        self,
        *,
        name_filter: str | None = None,
        show_archived_and_trashed: bool | None = None,
        view: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List the project directory: every project the current user can see in the
        account, including all-access projects they have not joined, alphabetical
        by name, 100 per page. Each entry says whether the user can join it
        (`can_join`) and whether they have starred it, which pins it to their
        home screen (`bookmarked`).
        Active and playground projects by default; `show_archived_and_trashed`
        adds archived and trashed ones, and `view: inactive` lists only archived
        and trashed ones (the apps' Archived & Trashed tab).

        Single-page read of ``list_projects_directory``: sends exactly one request and does not
        follow the Link header. The result's ``next`` is the continuation for the following page
        (SPEC section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and
        ``page`` given here are ignored and the continuation's own query is used. None or an empty
        string reads the first page, where a positive ``page`` starts the reads.

        Args:
            name_filter: Only projects whose name contains this fragment.
            show_archived_and_trashed: Include archived and trashed projects alongside active ones.
                Ignored when `view` is `inactive`.
            view: `inactive` lists only archived and trashed projects, whatever
                `show_archived_and_trashed` says. Omit it for the default listing.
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
            OperationInfo(service="projects", operation="list_projects_directory", is_mutation=False),
            "/projects/directory.json",
            params=self._compact(
                name_filter=name_filter, show_archived_and_trashed=show_archived_and_trashed, view=view, page=page
            ),
            continuation=continuation,
            operation="ListProjectsDirectory",
            request_options=request_options,
        )

    async def get(self, *, project_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single project by id.

        Args:
            project_id: The project id.
        """
        return await self._request(
            OperationInfo(service="projects", operation="get", is_mutation=False, project_id=project_id),
            "GET",
            f"/projects/{project_id}.json",
            operation="GetProject",
            request_options=request_options,
        )

    async def update(
        self,
        *,
        project_id: int,
        name: str,
        description: str | None = None,
        admissions: str | None = None,
        schedule_attributes: dict | None = None,
        wallpaper_mode: str | None = None,
        color: str | None = None,
        purpose: str | None = None,
        timesheet_enabled: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing project.

        Args:
            project_id: The project id.
            name: The name.
            description: The description.
            admissions: Who may join a project without an invitation. Values from bc3
                app/models/project/admissible.rb (`enum :admissions`). Open: Basecamp can add a
                value. A value this SDK does not list still decodes, keeps its exact string, and is
                sent back unchanged.
            schedule_attributes: The schedule attributes.
            wallpaper_mode: How the project's wallpaper is laid out. Changes only the layout of a
                wallpaper already attached; UpdateProjectWallpaper uploads one.
            color: The project's color, used for it on calendars: white, red, orange, yellow, green,
                blue, aqua, purple, gray, pink or brown. An empty string clears it, and Basecamp
                derives one from the project's name again. A value outside the enum answers a server
                error, not a validation error. The `color` a project read returns is something else:
                the caller's own color for the project on their home screen, null unless they set
                one.
            purpose: What kind of project it is: `topic` (a regular project), `team`, or
                `company_hq` (the account's Company HQ). Changing a `topic` to anything else deletes
                the project's start and end dates. An account has at most one `company_hq`; asking
                for a second answers 422. BC3's enum also has `guide`, which marks a project as a
                sample nobody can edit afterwards, so it isn't offered.
            timesheet_enabled: Turn the project's timesheet on or off. Basecamp ignores this when
                the caller can't use timesheets (the account lacks them, or the caller is a client).
        """
        return await self._request(
            OperationInfo(service="projects", operation="update", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}.json",
            json_body=self._compact(
                name=name,
                description=description,
                admissions=admissions,
                schedule_attributes=schedule_attributes,
                wallpaper_mode=wallpaper_mode,
                color=color,
                purpose=purpose,
                timesheet_enabled=timesheet_enabled,
            ),
            operation="UpdateProject",
            request_options=request_options,
        )

    async def trash(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Trash a project (returns 204 No Content).

        On a plan without archiving and trashing, this deletes the project
        permanently instead: it can't be restored from the trash. Check
        `limits.can_archive_and_trash_projects` with GetAccount first.

        Args:
            project_id: The project id.
        """
        await self._request_void(
            OperationInfo(service="projects", operation="trash", is_mutation=True, project_id=project_id),
            "DELETE",
            f"/projects/{project_id}.json",
            operation="TrashProject",
            request_options=request_options,
        )

    async def update_project_logo(
        self,
        *,
        project_id: int,
        content: bytes,
        filename: str,
        content_type: str,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Upload or replace the project's logo (returns 204 No Content).
        Uses the existing project image formats; maximum 5 MiB. Wallpaper is unchanged.
        People and agents who can edit the project may use this operation; others get 403, and projects outside the caller's visibility get 404.

        Args:
            project_id: The project id.
            content: Raw bytes of the file to upload.
            filename: Filename for the uploaded file.
            content_type: MIME content type of the upload (e.g. "image/png").
        """
        await self._request_multipart_void(
            OperationInfo(service="projects", operation="update_project_logo", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/logo.json",
            field="logo",
            content=content,
            filename=filename,
            content_type=content_type,
            operation="UpdateProjectLogo",
            request_options=request_options,
        )

    async def remove_project_logo(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the project's logo (returns 204 even when absent). Wallpaper is unchanged.
        People and agents who can edit the project may use this operation; others get 403, and projects outside the caller's visibility get 404.

        Args:
            project_id: The project id.
        """
        await self._request_void(
            OperationInfo(service="projects", operation="remove_project_logo", is_mutation=True, project_id=project_id),
            "DELETE",
            f"/projects/{project_id}/logo.json",
            operation="RemoveProjectLogo",
            request_options=request_options,
        )

    async def record_project_visit(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Record that the current user visited a project, moving it to the front of ListRecentProjects (returns 204 No Content).
        Idempotent: re-recording a visit refreshes the same entry. Visits to
        archived or trashed projects are accepted but not recorded, and an
        inaccessible project answers 404.

        Args:
            project_id: The project id.
        """
        await self._request_void(
            OperationInfo(
                service="projects", operation="record_project_visit", is_mutation=True, project_id=project_id
            ),
            "POST",
            f"/projects/{project_id}/recent_visit.json",
            operation="RecordProjectVisit",
            request_options=request_options,
        )

    async def unarchive(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Restore a project to active status from trash as well as from the archive (returns 204 No Content).
        This is the inverse of both ArchiveProject and TrashProject. Restoring counts against
        the account's project limit, so it answers 507 when that limit is already reached.

        Args:
            project_id: The project id.
        """
        await self._request_void(
            OperationInfo(service="projects", operation="unarchive", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/status/active.json",
            operation="UnarchiveProject",
            request_options=request_options,
        )

    async def archive(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Archive a project, removing it from the active project list (returns 204 No Content).
        Accounts on the admin pro pack may restrict archiving to admins and the project's
        creator, which answers 403. So does a plan without archiving: see
        `limits.can_archive_and_trash_projects` in GetAccount.

        Args:
            project_id: The project id.
        """
        await self._request_void(
            OperationInfo(service="projects", operation="archive", is_mutation=True, project_id=project_id),
            "PUT",
            f"/projects/{project_id}/status/archived.json",
            operation="ArchiveProject",
            request_options=request_options,
        )

    async def update_project_wallpaper(
        self,
        *,
        project_id: int,
        content: bytes,
        filename: str,
        content_type: str,
        mode: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Upload or replace the project's wallpaper (returns 204 No Content).
        Uses the project's existing image validations, including GIF, HEIC and HEIF. Maximum 10 MB.
        People and personal assistants follow project-edit permissions; shared agents are refused.

        Args:
            project_id: The project id.
            content: Raw bytes of the file to upload.
            filename: Filename for the uploaded file.
            content_type: MIME content type of the upload (e.g. "image/png").
            mode: How the wallpaper is laid out. Omitted, the project's current mode is kept.
        """
        await self._request_multipart_void(
            OperationInfo(
                service="projects", operation="update_project_wallpaper", is_mutation=True, project_id=project_id
            ),
            "PUT",
            f"/projects/{project_id}/wallpaper.json",
            field="wallpaper",
            content=content,
            filename=filename,
            content_type=content_type,
            params=self._compact(mode=mode),
            operation="UpdateProjectWallpaper",
            request_options=request_options,
        )

    async def remove_project_wallpaper(self, *, project_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove the project's wallpaper (returns 204 No Content).
        People and personal assistants follow project-edit permissions; shared agents are refused.

        Args:
            project_id: The project id.
        """
        await self._request_void(
            OperationInfo(
                service="projects", operation="remove_project_wallpaper", is_mutation=True, project_id=project_id
            ),
            "DELETE",
            f"/projects/{project_id}/wallpaper.json",
            operation="RemoveProjectWallpaper",
            request_options=request_options,
        )
