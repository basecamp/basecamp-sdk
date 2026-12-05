# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions


class ToolsService(BaseService):
    def create(
        self,
        *,
        bucket_id: int,
        tool_type: str,
        title: str | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a tool in a project dock.

        Args:
            bucket_id: The bucket id.
            tool_type: Tool type to add to the project dock. Values:
                Chat::Transcript|Inbox|Kanban::Board|Message::Board|Questionnaire|Schedule|Todoset|Vault.
            title: Title for the new tool. When omitted, Basecamp assigns the next available default
                title for the tool type.
            visible_to_clients: Create the tool already visible to clients. Honored only for tool
                types that manage their own client visibility (Chat::Transcript, Kanban::Board),
                which otherwise start hidden; every other tool type ignores it and inherits the
                project default.
        """
        return self._request(
            OperationInfo(service="tools", operation="create", is_mutation=True, project_id=bucket_id),
            "POST",
            f"/buckets/{bucket_id}/dock/tools.json",
            json_body=self._compact(tool_type=tool_type, title=title, visible_to_clients=visible_to_clients),
            operation="CreateTool",
            request_options=request_options,
        )

    def get(self, *, tool_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a dock tool by id.

        Args:
            tool_id: The tool id.
        """
        return self._request(
            OperationInfo(service="tools", operation="get", is_mutation=False, resource_id=tool_id),
            "GET",
            f"/dock/tools/{tool_id}.json",
            operation="GetTool",
            request_options=request_options,
        )

    def update(self, *, tool_id: int, title: str, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Update (rename) an existing tool.

        Args:
            tool_id: The tool id.
            title: The title.
        """
        return self._request(
            OperationInfo(service="tools", operation="update", is_mutation=True, resource_id=tool_id),
            "PUT",
            f"/dock/tools/{tool_id}.json",
            json_body=self._compact(title=title),
            operation="UpdateTool",
            request_options=request_options,
        )

    def delete(self, *, tool_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove a tool from the dock: deletes an external link or an empty extra tool, and disables any other tool (returns 204 No Content either way).
        Deleted: an external link, or a tool that is empty while the project has another
        tool of the same type, enabled or disabled. Empty means nothing inside it at all,
        not even in the trash; for a Card Table only cards count, not columns. A deleted
        tool does not go to the trash: Basecamp permanently destroys it, with everything
        inside it, about five days later. Until then, a deleted external link can be
        restored in the Basecamp web app.
        Disabled: every other tool, such as the only tool of its type or a tool with
        anything inside it, archived, draft and trashed items included, exactly as
        DisableTool does. It keeps its content, and EnableTool restores it. Items already
        in the trash stay there and can still be restored for the rest of their 25 days.
        To tell which happened, get the tool afterwards: a deleted tool has status "deleted",
        while a disabled one keeps its status and has no position.

        Args:
            tool_id: The tool id.
        """
        self._request_void(
            OperationInfo(service="tools", operation="delete", is_mutation=True, resource_id=tool_id),
            "DELETE",
            f"/dock/tools/{tool_id}.json",
            operation="DeleteTool",
            request_options=request_options,
        )

    def enable(self, *, tool_id: int, request_options: RequestOptions | None = None) -> None:
        """Enable a tool (show it on the project dock).

        Args:
            tool_id: The tool id.
        """
        self._request_void(
            OperationInfo(service="tools", operation="enable", is_mutation=True, resource_id=tool_id),
            "POST",
            f"/recordings/{tool_id}/position.json",
            operation="EnableTool",
            request_options=request_options,
        )

    def reposition(self, *, tool_id: int, position: int, request_options: RequestOptions | None = None) -> None:
        """Reposition a tool on the project dock.

        Args:
            tool_id: The tool id.
            position: The position.
        """
        self._request_void(
            OperationInfo(service="tools", operation="reposition", is_mutation=True, resource_id=tool_id),
            "PUT",
            f"/recordings/{tool_id}/position.json",
            json_body=self._compact(position=position),
            operation="RepositionTool",
            request_options=request_options,
        )

    def disable(self, *, tool_id: int, request_options: RequestOptions | None = None) -> None:
        """Disable a tool (hide it from the project dock).

        Args:
            tool_id: The tool id.
        """
        self._request_void(
            OperationInfo(service="tools", operation="disable", is_mutation=True, resource_id=tool_id),
            "DELETE",
            f"/recordings/{tool_id}/position.json",
            operation="DisableTool",
            request_options=request_options,
        )


class AsyncToolsService(AsyncBaseService):
    async def create(
        self,
        *,
        bucket_id: int,
        tool_type: str,
        title: str | None = None,
        visible_to_clients: bool | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a tool in a project dock.

        Args:
            bucket_id: The bucket id.
            tool_type: Tool type to add to the project dock. Values:
                Chat::Transcript|Inbox|Kanban::Board|Message::Board|Questionnaire|Schedule|Todoset|Vault.
            title: Title for the new tool. When omitted, Basecamp assigns the next available default
                title for the tool type.
            visible_to_clients: Create the tool already visible to clients. Honored only for tool
                types that manage their own client visibility (Chat::Transcript, Kanban::Board),
                which otherwise start hidden; every other tool type ignores it and inherits the
                project default.
        """
        return await self._request(
            OperationInfo(service="tools", operation="create", is_mutation=True, project_id=bucket_id),
            "POST",
            f"/buckets/{bucket_id}/dock/tools.json",
            json_body=self._compact(tool_type=tool_type, title=title, visible_to_clients=visible_to_clients),
            operation="CreateTool",
            request_options=request_options,
        )

    async def get(self, *, tool_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a dock tool by id.

        Args:
            tool_id: The tool id.
        """
        return await self._request(
            OperationInfo(service="tools", operation="get", is_mutation=False, resource_id=tool_id),
            "GET",
            f"/dock/tools/{tool_id}.json",
            operation="GetTool",
            request_options=request_options,
        )

    async def update(
        self, *, tool_id: int, title: str, request_options: RequestOptions | None = None
    ) -> dict[str, Any]:
        """Update (rename) an existing tool.

        Args:
            tool_id: The tool id.
            title: The title.
        """
        return await self._request(
            OperationInfo(service="tools", operation="update", is_mutation=True, resource_id=tool_id),
            "PUT",
            f"/dock/tools/{tool_id}.json",
            json_body=self._compact(title=title),
            operation="UpdateTool",
            request_options=request_options,
        )

    async def delete(self, *, tool_id: int, request_options: RequestOptions | None = None) -> None:
        """Remove a tool from the dock: deletes an external link or an empty extra tool, and disables any other tool (returns 204 No Content either way).
        Deleted: an external link, or a tool that is empty while the project has another
        tool of the same type, enabled or disabled. Empty means nothing inside it at all,
        not even in the trash; for a Card Table only cards count, not columns. A deleted
        tool does not go to the trash: Basecamp permanently destroys it, with everything
        inside it, about five days later. Until then, a deleted external link can be
        restored in the Basecamp web app.
        Disabled: every other tool, such as the only tool of its type or a tool with
        anything inside it, archived, draft and trashed items included, exactly as
        DisableTool does. It keeps its content, and EnableTool restores it. Items already
        in the trash stay there and can still be restored for the rest of their 25 days.
        To tell which happened, get the tool afterwards: a deleted tool has status "deleted",
        while a disabled one keeps its status and has no position.

        Args:
            tool_id: The tool id.
        """
        await self._request_void(
            OperationInfo(service="tools", operation="delete", is_mutation=True, resource_id=tool_id),
            "DELETE",
            f"/dock/tools/{tool_id}.json",
            operation="DeleteTool",
            request_options=request_options,
        )

    async def enable(self, *, tool_id: int, request_options: RequestOptions | None = None) -> None:
        """Enable a tool (show it on the project dock).

        Args:
            tool_id: The tool id.
        """
        await self._request_void(
            OperationInfo(service="tools", operation="enable", is_mutation=True, resource_id=tool_id),
            "POST",
            f"/recordings/{tool_id}/position.json",
            operation="EnableTool",
            request_options=request_options,
        )

    async def reposition(self, *, tool_id: int, position: int, request_options: RequestOptions | None = None) -> None:
        """Reposition a tool on the project dock.

        Args:
            tool_id: The tool id.
            position: The position.
        """
        await self._request_void(
            OperationInfo(service="tools", operation="reposition", is_mutation=True, resource_id=tool_id),
            "PUT",
            f"/recordings/{tool_id}/position.json",
            json_body=self._compact(position=position),
            operation="RepositionTool",
            request_options=request_options,
        )

    async def disable(self, *, tool_id: int, request_options: RequestOptions | None = None) -> None:
        """Disable a tool (hide it from the project dock).

        Args:
            tool_id: The tool id.
        """
        await self._request_void(
            OperationInfo(service="tools", operation="disable", is_mutation=True, resource_id=tool_id),
            "DELETE",
            f"/recordings/{tool_id}/position.json",
            operation="DisableTool",
            request_options=request_options,
        )
