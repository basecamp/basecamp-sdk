# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions
from basecamp.executor import RequestBody


class CampfiresService(BaseService):
    def list_chatbots(
        self,
        *,
        bucket_id: int,
        campfire_id: int,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all chatbots for a campfire.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return self._request_paginated(
            OperationInfo(
                service="campfires",
                operation="list_chatbots",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=campfire_id,
            ),
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations.json",
            max_items=max_items,
            operation="ListChatbots",
            request_options=request_options,
        )

    def list_chatbots_page(
        self,
        *,
        bucket_id: int,
        campfire_id: int,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all chatbots for a campfire.

        Single-page read of ``list_chatbots``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return self._request_page(
            OperationInfo(
                service="campfires",
                operation="list_chatbots",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=campfire_id,
            ),
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations.json",
            continuation=continuation,
            operation="ListChatbots",
            request_options=request_options,
        )

    def create_chatbot(
        self,
        *,
        bucket_id: int,
        campfire_id: int,
        service_name: str,
        command_url: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new chatbot for a campfire.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            service_name: The service name.
            command_url: The command url.
        """
        return self._request(
            OperationInfo(
                service="campfires",
                operation="create_chatbot",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=campfire_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations.json",
            json_body=self._compact(service_name=service_name, command_url=command_url),
            operation="CreateChatbot",
            request_options=request_options,
        )

    def get_chatbot(
        self, *, bucket_id: int, campfire_id: int, chatbot_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a chatbot by ID.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            chatbot_id: The chatbot id.
        """
        return self._request(
            OperationInfo(
                service="campfires",
                operation="get_chatbot",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=chatbot_id,
            ),
            "GET",
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations/{chatbot_id}.json",
            operation="GetChatbot",
            request_options=request_options,
        )

    def update_chatbot(
        self,
        *,
        bucket_id: int,
        campfire_id: int,
        chatbot_id: int,
        service_name: str,
        command_url: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing chatbot.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            chatbot_id: The chatbot id.
            service_name: The service name.
            command_url: The command url.
        """
        return self._request(
            OperationInfo(
                service="campfires",
                operation="update_chatbot",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=chatbot_id,
            ),
            "PUT",
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations/{chatbot_id}.json",
            json_body=self._compact(service_name=service_name, command_url=command_url),
            operation="UpdateChatbot",
            request_options=request_options,
        )

    def delete_chatbot(
        self, *, bucket_id: int, campfire_id: int, chatbot_id: int, request_options: RequestOptions | None = None
    ) -> None:
        """Delete a chatbot.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            chatbot_id: The chatbot id.
        """
        self._request_void(
            OperationInfo(
                service="campfires",
                operation="delete_chatbot",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=chatbot_id,
            ),
            "DELETE",
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations/{chatbot_id}.json",
            operation="DeleteChatbot",
            request_options=request_options,
        )

    def list(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all campfires across the account.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="campfires", operation="list", is_mutation=False),
            "/chats.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListCampfires",
            request_options=request_options,
        )

    def list_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all campfires across the account.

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
            OperationInfo(service="campfires", operation="list", is_mutation=False),
            "/chats.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListCampfires",
            request_options=request_options,
        )

    def get(self, *, campfire_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a campfire by ID.

        Args:
            campfire_id: The campfire id.
        """
        return self._request(
            OperationInfo(service="campfires", operation="get", is_mutation=False, resource_id=campfire_id),
            "GET",
            f"/chats/{campfire_id}.json",
            operation="GetCampfire",
            request_options=request_options,
        )

    def list_lines(
        self,
        *,
        campfire_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all lines (messages) in a campfire.

        Args:
            campfire_id: The campfire id.
            sort: created_at|updated_at
            direction: asc|desc
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="campfires", operation="list_lines", is_mutation=False, resource_id=campfire_id),
            f"/chats/{campfire_id}/lines.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            max_items=max_items,
            operation="ListCampfireLines",
            request_options=request_options,
        )

    def list_lines_page(
        self,
        *,
        campfire_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all lines (messages) in a campfire.

        Single-page read of ``list_lines``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            campfire_id: The campfire id.
            sort: created_at|updated_at
            direction: asc|desc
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
            OperationInfo(service="campfires", operation="list_lines", is_mutation=False, resource_id=campfire_id),
            f"/chats/{campfire_id}/lines.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            continuation=continuation,
            operation="ListCampfireLines",
            request_options=request_options,
        )

    def create_line(
        self,
        *,
        campfire_id: int,
        content: str | None = None,
        content_type: str | None = None,
        original_id: int | None = None,
        excerpt: str | None = None,
        uuid: str | None = None,
        type: str | None = None,
        name: str | None = None,
        sgid: list[str] | None = None,
        service_name: str | None = None,
        command: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any] | None:
        """Create a new line (message) in a campfire.

        It is a POST with no idempotency flag, so the SDK sends it once: after a
        lost answer or a 5xx the caller doesn't know whether the line was saved.
        With a `uuid`, sending the same request again is safe: since BC3 #14017
        (2d578f2), a repeat with the same `uuid` and `content_type`, from the same
        person in the same Campfire within a day, finds the line the first attempt
        created and creates or announces no other. Only the `uuid` is matched, not
        the content. A plain-text line is still found after an edit made it rich
        text.

        A repeat's `201` carries the one line, whichever attempt saved it, as it
        is now: edited, or even since deleted.

        A repeat's `422` can mean the first attempt is still running: bc3 waits up
        to five seconds for it, then refuses the repeat without saving anything.
        Send it again. A `422` also answers blank content or a reply to a line
        that is gone, which no repeat cures.

        Without a `uuid`, every request creates a line, so a repeat can post it
        twice.

        Answers `201` with the line, or `202` with nothing when the message goes
        to a chatbot: a `type` of `integration_command`, or any text in a Ping with
        a chatbot. The line, and the chatbot's reply, arrive in the chat soon after.

        Args:
            campfire_id: The campfire id.
            content: The message. Required unless `type` is `upload`, which ignores it.
            content_type: The content type.
            original_id: The ID of the line this one replies to. It must be a line in the same
                Campfire (or Ping) that is not trashed or deleted, or the create answers 422 (BC3
                #14461).
            excerpt: The part of the original line being replied to, kept with the reply. Only used
                with `original_id`.
            uuid: A unique string the caller generates for this line, up to 255 characters.
                Repeating a create with the same `uuid` and `content_type` answers 201 with the line
                the first attempt created, instead of creating another; lines are matched per person
                within a Campfire for one day. While the first attempt is still running, a repeat
                can answer 422; send it again. Without a `uuid`, every request creates a line.
            type: What to post, when it isn't text: `upload` for one line of files already uploaded,
                or `integration_command` for a chatbot's command. Leave it out for text.
            name: The label of a line of files, such as "2 images". Required with a `type` of
                `upload`, and only used with it.
            sgid: The `attachable_sgid` of each file, from CreateAttachment. Only used with a `type`
                of `upload`. A file that can't be used is left off; when none can, the create
                answers 422.
            service_name: The chatbot's name. Required with a `type` of `integration_command`, and
                only used with it. `content` is then the message as typed, such as "!deploy beta".
            command: The words after the chatbot's name, such as "beta" in "!deploy beta". Only used
                with a `type` of `integration_command`.
        """
        return self._request(
            OperationInfo(service="campfires", operation="create_line", is_mutation=True, resource_id=campfire_id),
            "POST",
            f"/chats/{campfire_id}/lines.json",
            json_body=self._compact(
                content=content,
                content_type=content_type,
                original_id=original_id,
                excerpt=excerpt,
                uuid=uuid,
                type=type,
                name=name,
                sgid=sgid,
                service_name=service_name,
                command=command,
            ),
            operation="CreateCampfireLine",
            request_options=request_options,
            may_be_empty=True,
        )

    def get_line(
        self, *, campfire_id: int, line_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a campfire line by ID.

        Args:
            campfire_id: The campfire id.
            line_id: The line id.
        """
        return self._request(
            OperationInfo(service="campfires", operation="get_line", is_mutation=False, resource_id=line_id),
            "GET",
            f"/chats/{campfire_id}/lines/{line_id}.json",
            operation="GetCampfireLine",
            request_options=request_options,
        )

    def update_line(
        self, *, campfire_id: int, line_id: int, content: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update an existing campfire line; the content is always treated as rich text (HTML).
        The server coerces every edited line to rich text and ignores any content
        type hint. Only the line's creator may edit it, and only text and
        rich-text lines are editable. Answers `200 OK` with the updated line
        (BC3 #14536).

        Args:
            campfire_id: The campfire id.
            line_id: The line id.
            content: The new line content, interpreted as rich text (HTML)
        """
        return self._request(
            OperationInfo(service="campfires", operation="update_line", is_mutation=True, resource_id=line_id),
            "PUT",
            f"/chats/{campfire_id}/lines/{line_id}.json",
            json_body=self._compact(content=content),
            operation="UpdateCampfireLine",
            request_options=request_options,
        )

    def delete_line(self, *, campfire_id: int, line_id: int, request_options: RequestOptions | None = None) -> None:
        """Delete a campfire line; allowed for the line's creator or an admin.
        The API responds 403 Forbidden otherwise.

        Args:
            campfire_id: The campfire id.
            line_id: The line id.
        """
        self._request_void(
            OperationInfo(service="campfires", operation="delete_line", is_mutation=True, resource_id=line_id),
            "DELETE",
            f"/chats/{campfire_id}/lines/{line_id}.json",
            operation="DeleteCampfireLine",
            request_options=request_options,
        )

    def list_uploads(
        self,
        *,
        campfire_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List uploaded files in a campfire.

        Args:
            campfire_id: The campfire id.
            sort: created_at|updated_at
            direction: asc|desc
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="campfires", operation="list_uploads", is_mutation=False, resource_id=campfire_id),
            f"/chats/{campfire_id}/uploads.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            max_items=max_items,
            operation="ListCampfireUploads",
            request_options=request_options,
        )

    def list_uploads_page(
        self,
        *,
        campfire_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List uploaded files in a campfire.

        Single-page read of ``list_uploads``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            campfire_id: The campfire id.
            sort: created_at|updated_at
            direction: asc|desc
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
            OperationInfo(service="campfires", operation="list_uploads", is_mutation=False, resource_id=campfire_id),
            f"/chats/{campfire_id}/uploads.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            continuation=continuation,
            operation="ListCampfireUploads",
            request_options=request_options,
        )

    def create_upload(
        self,
        *,
        campfire_id: int,
        content: bytes | None = None,
        content_type: str | None = None,
        body: RequestBody | None = None,
        name: str,
        uuid: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Upload a file to a campfire.

        Args:
            campfire_id: The campfire id.
            content: Raw bytes of the file to upload (or pass body=).
            content_type: MIME content type of the upload (e.g. "image/png"); required with
                content=, optional with a body that carries its own.
            body: The upload as a RequestBody (a file, or a stream factory, with optional progress),
                sent without holding it in memory. Pass exactly one of content= or body=.
            name: Filename for the uploaded file (e.g. "report.pdf").
            uuid: A unique string the caller generates for this upload, up to 255 characters, as on
                CreateCampfireLine: the line carries it back, and repeating the upload with it
                within a day answers with the line the first attempt created.
        """
        return self._request_raw(
            OperationInfo(service="campfires", operation="create_upload", is_mutation=True, resource_id=campfire_id),
            f"/chats/{campfire_id}/uploads.json",
            content=content,
            content_type=content_type,
            body=body,
            params=self._compact(name=name, uuid=uuid),
            operation="CreateCampfireUpload",
            request_options=request_options,
        )


class AsyncCampfiresService(AsyncBaseService):
    async def list_chatbots(
        self,
        *,
        bucket_id: int,
        campfire_id: int,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all chatbots for a campfire.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages.
        """
        return await self._request_paginated(
            OperationInfo(
                service="campfires",
                operation="list_chatbots",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=campfire_id,
            ),
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations.json",
            max_items=max_items,
            operation="ListChatbots",
            request_options=request_options,
        )

    async def list_chatbots_page(
        self,
        *,
        bucket_id: int,
        campfire_id: int,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all chatbots for a campfire.

        Single-page read of ``list_chatbots``: sends exactly one request and does not follow the
        Link header. The result's ``next`` is the continuation for the following page (SPEC section
        8, Single-Page Reads). A non-empty ``continuation`` wins: the filters given here are ignored
        and the continuation's own query is used. None or an empty string reads the first page.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            continuation: The continuation a previous page returned as its ``next``, as a string. A
                non-empty continuation wins: the request is a GET to it verbatim, using the
                continuation's own query, and the filters given here are ignored. None or an empty
                string reads the first page. One that is not an absolute URL on the configured base
                URL's origin, or whose path is not the one this call's path parameters build, raises
                UsageError before any request.
        """
        return await self._request_page(
            OperationInfo(
                service="campfires",
                operation="list_chatbots",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=campfire_id,
            ),
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations.json",
            continuation=continuation,
            operation="ListChatbots",
            request_options=request_options,
        )

    async def create_chatbot(
        self,
        *,
        bucket_id: int,
        campfire_id: int,
        service_name: str,
        command_url: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new chatbot for a campfire.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            service_name: The service name.
            command_url: The command url.
        """
        return await self._request(
            OperationInfo(
                service="campfires",
                operation="create_chatbot",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=campfire_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations.json",
            json_body=self._compact(service_name=service_name, command_url=command_url),
            operation="CreateChatbot",
            request_options=request_options,
        )

    async def get_chatbot(
        self, *, bucket_id: int, campfire_id: int, chatbot_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a chatbot by ID.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            chatbot_id: The chatbot id.
        """
        return await self._request(
            OperationInfo(
                service="campfires",
                operation="get_chatbot",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=chatbot_id,
            ),
            "GET",
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations/{chatbot_id}.json",
            operation="GetChatbot",
            request_options=request_options,
        )

    async def update_chatbot(
        self,
        *,
        bucket_id: int,
        campfire_id: int,
        chatbot_id: int,
        service_name: str,
        command_url: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Update an existing chatbot.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            chatbot_id: The chatbot id.
            service_name: The service name.
            command_url: The command url.
        """
        return await self._request(
            OperationInfo(
                service="campfires",
                operation="update_chatbot",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=chatbot_id,
            ),
            "PUT",
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations/{chatbot_id}.json",
            json_body=self._compact(service_name=service_name, command_url=command_url),
            operation="UpdateChatbot",
            request_options=request_options,
        )

    async def delete_chatbot(
        self, *, bucket_id: int, campfire_id: int, chatbot_id: int, request_options: RequestOptions | None = None
    ) -> None:
        """Delete a chatbot.

        Args:
            bucket_id: The bucket id.
            campfire_id: The campfire id.
            chatbot_id: The chatbot id.
        """
        await self._request_void(
            OperationInfo(
                service="campfires",
                operation="delete_chatbot",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=chatbot_id,
            ),
            "DELETE",
            f"/buckets/{bucket_id}/chats/{campfire_id}/integrations/{chatbot_id}.json",
            operation="DeleteChatbot",
            request_options=request_options,
        )

    async def list(
        self, *, page: int | None = None, max_items: int | None = None, request_options: RequestOptions | None = None
    ) -> ListResult:
        """List all campfires across the account.

        Args:
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="campfires", operation="list", is_mutation=False),
            "/chats.json",
            params=self._compact(page=page),
            max_items=max_items,
            operation="ListCampfires",
            request_options=request_options,
        )

    async def list_page(
        self, *, page: int | None = None, continuation: str | None = None, request_options: RequestOptions | None = None
    ) -> Page[Any]:
        """List all campfires across the account.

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
            OperationInfo(service="campfires", operation="list", is_mutation=False),
            "/chats.json",
            params=self._compact(page=page),
            continuation=continuation,
            operation="ListCampfires",
            request_options=request_options,
        )

    async def get(self, *, campfire_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a campfire by ID.

        Args:
            campfire_id: The campfire id.
        """
        return await self._request(
            OperationInfo(service="campfires", operation="get", is_mutation=False, resource_id=campfire_id),
            "GET",
            f"/chats/{campfire_id}.json",
            operation="GetCampfire",
            request_options=request_options,
        )

    async def list_lines(
        self,
        *,
        campfire_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List all lines (messages) in a campfire.

        Args:
            campfire_id: The campfire id.
            sort: created_at|updated_at
            direction: asc|desc
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="campfires", operation="list_lines", is_mutation=False, resource_id=campfire_id),
            f"/chats/{campfire_id}/lines.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            max_items=max_items,
            operation="ListCampfireLines",
            request_options=request_options,
        )

    async def list_lines_page(
        self,
        *,
        campfire_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List all lines (messages) in a campfire.

        Single-page read of ``list_lines``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            campfire_id: The campfire id.
            sort: created_at|updated_at
            direction: asc|desc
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
            OperationInfo(service="campfires", operation="list_lines", is_mutation=False, resource_id=campfire_id),
            f"/chats/{campfire_id}/lines.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            continuation=continuation,
            operation="ListCampfireLines",
            request_options=request_options,
        )

    async def create_line(
        self,
        *,
        campfire_id: int,
        content: str | None = None,
        content_type: str | None = None,
        original_id: int | None = None,
        excerpt: str | None = None,
        uuid: str | None = None,
        type: str | None = None,
        name: str | None = None,
        sgid: list[str] | None = None,
        service_name: str | None = None,
        command: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any] | None:
        """Create a new line (message) in a campfire.

        It is a POST with no idempotency flag, so the SDK sends it once: after a
        lost answer or a 5xx the caller doesn't know whether the line was saved.
        With a `uuid`, sending the same request again is safe: since BC3 #14017
        (2d578f2), a repeat with the same `uuid` and `content_type`, from the same
        person in the same Campfire within a day, finds the line the first attempt
        created and creates or announces no other. Only the `uuid` is matched, not
        the content. A plain-text line is still found after an edit made it rich
        text.

        A repeat's `201` carries the one line, whichever attempt saved it, as it
        is now: edited, or even since deleted.

        A repeat's `422` can mean the first attempt is still running: bc3 waits up
        to five seconds for it, then refuses the repeat without saving anything.
        Send it again. A `422` also answers blank content or a reply to a line
        that is gone, which no repeat cures.

        Without a `uuid`, every request creates a line, so a repeat can post it
        twice.

        Answers `201` with the line, or `202` with nothing when the message goes
        to a chatbot: a `type` of `integration_command`, or any text in a Ping with
        a chatbot. The line, and the chatbot's reply, arrive in the chat soon after.

        Args:
            campfire_id: The campfire id.
            content: The message. Required unless `type` is `upload`, which ignores it.
            content_type: The content type.
            original_id: The ID of the line this one replies to. It must be a line in the same
                Campfire (or Ping) that is not trashed or deleted, or the create answers 422 (BC3
                #14461).
            excerpt: The part of the original line being replied to, kept with the reply. Only used
                with `original_id`.
            uuid: A unique string the caller generates for this line, up to 255 characters.
                Repeating a create with the same `uuid` and `content_type` answers 201 with the line
                the first attempt created, instead of creating another; lines are matched per person
                within a Campfire for one day. While the first attempt is still running, a repeat
                can answer 422; send it again. Without a `uuid`, every request creates a line.
            type: What to post, when it isn't text: `upload` for one line of files already uploaded,
                or `integration_command` for a chatbot's command. Leave it out for text.
            name: The label of a line of files, such as "2 images". Required with a `type` of
                `upload`, and only used with it.
            sgid: The `attachable_sgid` of each file, from CreateAttachment. Only used with a `type`
                of `upload`. A file that can't be used is left off; when none can, the create
                answers 422.
            service_name: The chatbot's name. Required with a `type` of `integration_command`, and
                only used with it. `content` is then the message as typed, such as "!deploy beta".
            command: The words after the chatbot's name, such as "beta" in "!deploy beta". Only used
                with a `type` of `integration_command`.
        """
        return await self._request(
            OperationInfo(service="campfires", operation="create_line", is_mutation=True, resource_id=campfire_id),
            "POST",
            f"/chats/{campfire_id}/lines.json",
            json_body=self._compact(
                content=content,
                content_type=content_type,
                original_id=original_id,
                excerpt=excerpt,
                uuid=uuid,
                type=type,
                name=name,
                sgid=sgid,
                service_name=service_name,
                command=command,
            ),
            operation="CreateCampfireLine",
            request_options=request_options,
            may_be_empty=True,
        )

    async def get_line(
        self, *, campfire_id: int, line_id: int, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Get a campfire line by ID.

        Args:
            campfire_id: The campfire id.
            line_id: The line id.
        """
        return await self._request(
            OperationInfo(service="campfires", operation="get_line", is_mutation=False, resource_id=line_id),
            "GET",
            f"/chats/{campfire_id}/lines/{line_id}.json",
            operation="GetCampfireLine",
            request_options=request_options,
        )

    async def update_line(
        self, *, campfire_id: int, line_id: int, content: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update an existing campfire line; the content is always treated as rich text (HTML).
        The server coerces every edited line to rich text and ignores any content
        type hint. Only the line's creator may edit it, and only text and
        rich-text lines are editable. Answers `200 OK` with the updated line
        (BC3 #14536).

        Args:
            campfire_id: The campfire id.
            line_id: The line id.
            content: The new line content, interpreted as rich text (HTML)
        """
        return await self._request(
            OperationInfo(service="campfires", operation="update_line", is_mutation=True, resource_id=line_id),
            "PUT",
            f"/chats/{campfire_id}/lines/{line_id}.json",
            json_body=self._compact(content=content),
            operation="UpdateCampfireLine",
            request_options=request_options,
        )

    async def delete_line(
        self, *, campfire_id: int, line_id: int, request_options: RequestOptions | None = None
    ) -> None:
        """Delete a campfire line; allowed for the line's creator or an admin.
        The API responds 403 Forbidden otherwise.

        Args:
            campfire_id: The campfire id.
            line_id: The line id.
        """
        await self._request_void(
            OperationInfo(service="campfires", operation="delete_line", is_mutation=True, resource_id=line_id),
            "DELETE",
            f"/chats/{campfire_id}/lines/{line_id}.json",
            operation="DeleteCampfireLine",
            request_options=request_options,
        )

    async def list_uploads(
        self,
        *,
        campfire_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List uploaded files in a campfire.

        Args:
            campfire_id: The campfire id.
            sort: created_at|updated_at
            direction: asc|desc
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="campfires", operation="list_uploads", is_mutation=False, resource_id=campfire_id),
            f"/chats/{campfire_id}/uploads.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            max_items=max_items,
            operation="ListCampfireUploads",
            request_options=request_options,
        )

    async def list_uploads_page(
        self,
        *,
        campfire_id: int,
        sort: str | None = None,
        direction: str | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List uploaded files in a campfire.

        Single-page read of ``list_uploads``: sends exactly one request and does not follow the Link
        header. The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            campfire_id: The campfire id.
            sort: created_at|updated_at
            direction: asc|desc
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
            OperationInfo(service="campfires", operation="list_uploads", is_mutation=False, resource_id=campfire_id),
            f"/chats/{campfire_id}/uploads.json",
            params=self._compact(sort=sort, direction=direction, page=page),
            continuation=continuation,
            operation="ListCampfireUploads",
            request_options=request_options,
        )

    async def create_upload(
        self,
        *,
        campfire_id: int,
        content: bytes | None = None,
        content_type: str | None = None,
        body: RequestBody | None = None,
        name: str,
        uuid: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Upload a file to a campfire.

        Args:
            campfire_id: The campfire id.
            content: Raw bytes of the file to upload (or pass body=).
            content_type: MIME content type of the upload (e.g. "image/png"); required with
                content=, optional with a body that carries its own.
            body: The upload as a RequestBody (a file, or a stream factory, with optional progress),
                sent without holding it in memory. Pass exactly one of content= or body=.
            name: Filename for the uploaded file (e.g. "report.pdf").
            uuid: A unique string the caller generates for this upload, up to 255 characters, as on
                CreateCampfireLine: the line carries it back, and repeating the upload with it
                within a day answers with the line the first attempt created.
        """
        return await self._request_raw(
            OperationInfo(service="campfires", operation="create_upload", is_mutation=True, resource_id=campfire_id),
            f"/chats/{campfire_id}/uploads.json",
            content=content,
            content_type=content_type,
            body=body,
            params=self._compact(name=name, uuid=uuid),
            operation="CreateCampfireUpload",
            request_options=request_options,
        )
