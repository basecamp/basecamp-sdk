# @generated from OpenAPI spec — do not edit manually

from __future__ import annotations

from typing import Any

from basecamp.generated.services._base import BaseService
from basecamp.generated.services._async_base import AsyncBaseService
from basecamp._pagination import ListResult, Page
from basecamp.hooks import OperationInfo
from basecamp.request_options import RequestOptions
from basecamp.generated.types import TodoCompletionLink


class TodosService(BaseService):
    def list_todoset_todos(
        self,
        *,
        bucket_id: int,
        todoset_id: int,
        status: str | None = None,
        completed: bool | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List the to-dos directly under a project's to-do set, outside any to-do list
        (loose to-dos). Like CreateTodosetTodo, this form exists only project-scoped:
        BC3 routes `todosets/:id/todos` inside the bucket scope and has no
        account-scoped variant. Parameters and response match ListTodos, since
        `TodosController#index` serves both.

        Args:
            bucket_id: The bucket id.
            todoset_id: The todoset id.
            status: active|archived|trashed
            completed: The completed.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(
                service="todos",
                operation="list_todoset_todos",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=todoset_id,
            ),
            f"/buckets/{bucket_id}/todosets/{todoset_id}/todos.json",
            params=self._compact(status=status, completed=completed, page=page),
            max_items=max_items,
            operation="ListTodosetTodos",
            request_options=request_options,
        )

    def list_todoset_todos_page(
        self,
        *,
        bucket_id: int,
        todoset_id: int,
        status: str | None = None,
        completed: bool | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List the to-dos directly under a project's to-do set, outside any to-do list
        (loose to-dos). Like CreateTodosetTodo, this form exists only project-scoped:
        BC3 routes `todosets/:id/todos` inside the bucket scope and has no
        account-scoped variant. Parameters and response match ListTodos, since
        `TodosController#index` serves both.

        Single-page read of ``list_todoset_todos``: sends exactly one request and does not follow
        the Link header. The result's ``next`` is the continuation for the following page (SPEC
        section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page``
        given here are ignored and the continuation's own query is used. None or an empty string
        reads the first page, where a positive ``page`` starts the reads.

        Args:
            bucket_id: The bucket id.
            todoset_id: The todoset id.
            status: active|archived|trashed
            completed: The completed.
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
            OperationInfo(
                service="todos",
                operation="list_todoset_todos",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=todoset_id,
            ),
            f"/buckets/{bucket_id}/todosets/{todoset_id}/todos.json",
            params=self._compact(status=status, completed=completed, page=page),
            continuation=continuation,
            operation="ListTodosetTodos",
            request_options=request_options,
        )

    def create_todoset_todo(
        self,
        *,
        bucket_id: int,
        todoset_id: int,
        content: str,
        description: str | None = None,
        assignee_ids: list[int] | None = None,
        completion_subscriber_ids: list[int] | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a to-do directly under a project's to-do set, outside any to-do list.
        This form exists only project-scoped (no account-scoped variant); parameters
        and response match the to-do-list create. Find a project's to-do set id via
        GetTodoset.

        Args:
            bucket_id: The bucket id.
            todoset_id: The todoset id.
            content: The content.
            description: The description.
            assignee_ids: The assignee ids.
            completion_subscriber_ids: The completion subscriber ids.
            notify: The notify.
            due_on: The due on.
            starts_on: The starts on.
            repetition_schedule_attributes: How a to-do repeats, as written on create and replace.
                BC3 permits exactly `schedule` and `repeats_until` (`TodosController#new_todo`).
                Basecamp derives the start date and time of day from the to-do's dates, and the days
                for every frequency but `every_day` and a `custom_month` without a week_instance,
                which take them from `schedule.days`. What it derives reads back in
                repetition_schedule rather than being written here.
        """
        return self._request(
            OperationInfo(
                service="todos",
                operation="create_todoset_todo",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=todoset_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/todosets/{todoset_id}/todos.json",
            json_body=self._compact(
                content=content,
                description=description,
                assignee_ids=assignee_ids,
                completion_subscriber_ids=completion_subscriber_ids,
                notify=notify,
                due_on=due_on,
                starts_on=starts_on,
                repetition_schedule_attributes=repetition_schedule_attributes,
            ),
            operation="CreateTodosetTodo",
            request_options=request_options,
        )

    def list(
        self,
        *,
        todolist_id: int,
        status: str | None = None,
        completed: bool | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List todos in a todolist.

        Args:
            todolist_id: The todolist id.
            status: active|archived|trashed
            completed: The completed.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return self._request_paginated(
            OperationInfo(service="todos", operation="list", is_mutation=False, resource_id=todolist_id),
            f"/todolists/{todolist_id}/todos.json",
            params=self._compact(status=status, completed=completed, page=page),
            max_items=max_items,
            operation="ListTodos",
            request_options=request_options,
        )

    def list_page(
        self,
        *,
        todolist_id: int,
        status: str | None = None,
        completed: bool | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List todos in a todolist.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            todolist_id: The todolist id.
            status: active|archived|trashed
            completed: The completed.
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
            OperationInfo(service="todos", operation="list", is_mutation=False, resource_id=todolist_id),
            f"/todolists/{todolist_id}/todos.json",
            params=self._compact(status=status, completed=completed, page=page),
            continuation=continuation,
            operation="ListTodos",
            request_options=request_options,
        )

    def create(
        self,
        *,
        todolist_id: int,
        content: str,
        description: str | None = None,
        assignee_ids: list[int] | None = None,
        completion_subscriber_ids: list[int] | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new todo in a todolist.

        Args:
            todolist_id: The todolist id.
            content: The content.
            description: The description.
            assignee_ids: The assignee ids.
            completion_subscriber_ids: The completion subscriber ids.
            notify: The notify.
            due_on: The due on.
            starts_on: The starts on.
            repetition_schedule_attributes: How a to-do repeats, as written on create and replace.
                BC3 permits exactly `schedule` and `repeats_until` (`TodosController#new_todo`).
                Basecamp derives the start date and time of day from the to-do's dates, and the days
                for every frequency but `every_day` and a `custom_month` without a week_instance,
                which take them from `schedule.days`. What it derives reads back in
                repetition_schedule rather than being written here.
        """
        return self._request(
            OperationInfo(service="todos", operation="create", is_mutation=True, resource_id=todolist_id),
            "POST",
            f"/todolists/{todolist_id}/todos.json",
            json_body=self._compact(
                content=content,
                description=description,
                assignee_ids=assignee_ids,
                completion_subscriber_ids=completion_subscriber_ids,
                notify=notify,
                due_on=due_on,
                starts_on=starts_on,
                repetition_schedule_attributes=repetition_schedule_attributes,
            ),
            operation="CreateTodo",
            request_options=request_options,
        )

    def get(self, *, todo_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single todo by id. One in the trash still answers, with `status`
        `trashed`: check it before treating the to-do as current.

        Args:
            todo_id: The todo id.
        """
        return self._request(
            OperationInfo(service="todos", operation="get", is_mutation=False, resource_id=todo_id),
            "GET",
            f"/todos/{todo_id}.json",
            operation="GetTodo",
            request_options=request_options,
        )

    def replace(
        self,
        *,
        todo_id: int,
        content: str,
        description: str | None = None,
        assignee_ids: list[int] | None = None,
        completion_subscriber_ids: list[int] | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace a todo with a new complete representation.
        Basecamp keeps every field a to-do update leaves out (bc3#15113): an omitted
        field is unchanged, and "" or [] clears it. The SDK's replace clears what
        its caller leaves unset by sending that clear (explicitClears), so it still
        replaces the whole writable state; repetition_schedule_attributes and
        notify stay off the wire unless set. content is required on replace.
        The SDK's update sends only the fields its caller set, in this one PUT.
        Dates settle server-side: a start date fills an empty due date, and
        clearing the due date clears the start date too.

        Args:
            todo_id: The todo id.
            content: The content.
            description: The description.
            assignee_ids: The assignee ids.
            completion_subscriber_ids: The completion subscriber ids.
            notify: The notify.
            due_on: The due on.
            starts_on: The starts on.
            repetition_schedule_attributes: How a to-do repeats, as written on create and replace.
                BC3 permits exactly `schedule` and `repeats_until` (`TodosController#new_todo`).
                Basecamp derives the start date and time of day from the to-do's dates, and the days
                for every frequency but `every_day` and a `custom_month` without a week_instance,
                which take them from `schedule.days`. What it derives reads back in
                repetition_schedule rather than being written here.
        """
        any_member_set = any(
            v is not None
            for v in (
                content,
                description,
                assignee_ids,
                completion_subscriber_ids,
                notify,
                due_on,
                starts_on,
                repetition_schedule_attributes,
            )
        )
        if any_member_set and due_on is None:
            due_on = starts_on if starts_on is not None else ""
        if any_member_set and description is None:
            description = ""
        if any_member_set and assignee_ids is None:
            assignee_ids = []
        if any_member_set and completion_subscriber_ids is None:
            completion_subscriber_ids = []
        if any_member_set and starts_on is None:
            starts_on = ""
        return self._replace_partial(
            todo_id=todo_id,
            content=content,
            description=description,
            assignee_ids=assignee_ids,
            completion_subscriber_ids=completion_subscriber_ids,
            notify=notify,
            due_on=due_on,
            starts_on=starts_on,
            repetition_schedule_attributes=repetition_schedule_attributes,
            request_options=request_options,
        )

    def _replace_partial(
        self,
        *,
        todo_id: int,
        content: str | None = None,
        description: str | None = None,
        assignee_ids: list[int] | None = None,
        completion_subscriber_ids: list[int] | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Send exactly the members given, as replace does after its clears.

        Not public API. No member is filled with a clear and none is required, so
        an unset member stays off the wire and Basecamp keeps it (bc3#15113). The
        SDK's update and edit composites send their one PUT through this. Reports
        the same hook identity and operation as replace.
        """
        return self._request(
            OperationInfo(service="todos", operation="replace", is_mutation=True, resource_id=todo_id),
            "PUT",
            f"/todos/{todo_id}.json",
            json_body=self._compact(
                content=content,
                description=description,
                assignee_ids=assignee_ids,
                completion_subscriber_ids=completion_subscriber_ids,
                notify=notify,
                due_on=due_on,
                starts_on=starts_on,
                repetition_schedule_attributes=repetition_schedule_attributes,
            ),
            operation="ReplaceTodo",
            request_options=request_options,
        )

    def complete(self, *, todo_id: int, request_options: RequestOptions | None = None) -> None:
        """Mark a todo as complete.

        Args:
            todo_id: The todo id.
        """
        self._request_void(
            OperationInfo(service="todos", operation="complete", is_mutation=True, resource_id=todo_id),
            "POST",
            f"/todos/{todo_id}/completion.json",
            operation="CompleteTodo",
            request_options=request_options,
        )

    def complete_by_link(self, link: TodoCompletionLink, *, request_options: RequestOptions | None = None) -> None:
        """Mark a todo as complete.

        Sent to a server-provided TodoCompletion link rather than built from ids: the
        same request ``complete`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``todos/*/completion``; anything else raises ``UsageError`` before any request
        or hook.

        Args:
            link: The TodoCompletion link, as received or rebuilt with ``TodoCompletionLink(url)``.
        """
        url = self._link_url(link, kind="TodoCompletion", path_suffix="todos/*/completion")
        self._request_void(
            OperationInfo(service="todos", operation="complete", is_mutation=True),
            "POST",
            url,
            operation="CompleteTodo",
            request_options=request_options,
        )

    def uncomplete(self, *, todo_id: int, request_options: RequestOptions | None = None) -> None:
        """Mark a todo as incomplete.

        Args:
            todo_id: The todo id.
        """
        self._request_void(
            OperationInfo(service="todos", operation="uncomplete", is_mutation=True, resource_id=todo_id),
            "DELETE",
            f"/todos/{todo_id}/completion.json",
            operation="UncompleteTodo",
            request_options=request_options,
        )

    def uncomplete_by_link(self, link: TodoCompletionLink, *, request_options: RequestOptions | None = None) -> None:
        """Mark a todo as incomplete.

        Sent to a server-provided TodoCompletion link rather than built from ids: the
        same request ``uncomplete`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``todos/*/completion``; anything else raises ``UsageError`` before any request
        or hook.

        Args:
            link: The TodoCompletion link, as received or rebuilt with ``TodoCompletionLink(url)``.
        """
        url = self._link_url(link, kind="TodoCompletion", path_suffix="todos/*/completion")
        self._request_void(
            OperationInfo(service="todos", operation="uncomplete", is_mutation=True),
            "DELETE",
            url,
            operation="UncompleteTodo",
            request_options=request_options,
        )

    def reposition(
        self,
        *,
        todo_id: int,
        position: int,
        parent_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.

        `parent_id` names a to-do list, or the project's to-do set, to move the todo
        into; the todo keeps its id. It must be in the same project: anything else
        answers 422. To move a todo into a list in another project, use
        MoveRecording.

        Args:
            todo_id: The todo id.
            position: The position.
            parent_id: A to-do list, or the project's to-do set, in the same project, to move the
                todo into instead of its current parent. 422 when it is neither.
        """
        self._request_void(
            OperationInfo(service="todos", operation="reposition", is_mutation=True, resource_id=todo_id),
            "PUT",
            f"/todos/{todo_id}/position.json",
            json_body=self._compact(position=position, parent_id=parent_id),
            operation="RepositionTodo",
            request_options=request_options,
        )


class AsyncTodosService(AsyncBaseService):
    async def list_todoset_todos(
        self,
        *,
        bucket_id: int,
        todoset_id: int,
        status: str | None = None,
        completed: bool | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List the to-dos directly under a project's to-do set, outside any to-do list
        (loose to-dos). Like CreateTodosetTodo, this form exists only project-scoped:
        BC3 routes `todosets/:id/todos` inside the bucket scope and has no
        account-scoped variant. Parameters and response match ListTodos, since
        `TodosController#index` serves both.

        Args:
            bucket_id: The bucket id.
            todoset_id: The todoset id.
            status: active|archived|trashed
            completed: The completed.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(
                service="todos",
                operation="list_todoset_todos",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=todoset_id,
            ),
            f"/buckets/{bucket_id}/todosets/{todoset_id}/todos.json",
            params=self._compact(status=status, completed=completed, page=page),
            max_items=max_items,
            operation="ListTodosetTodos",
            request_options=request_options,
        )

    async def list_todoset_todos_page(
        self,
        *,
        bucket_id: int,
        todoset_id: int,
        status: str | None = None,
        completed: bool | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List the to-dos directly under a project's to-do set, outside any to-do list
        (loose to-dos). Like CreateTodosetTodo, this form exists only project-scoped:
        BC3 routes `todosets/:id/todos` inside the bucket scope and has no
        account-scoped variant. Parameters and response match ListTodos, since
        `TodosController#index` serves both.

        Single-page read of ``list_todoset_todos``: sends exactly one request and does not follow
        the Link header. The result's ``next`` is the continuation for the following page (SPEC
        section 8, Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page``
        given here are ignored and the continuation's own query is used. None or an empty string
        reads the first page, where a positive ``page`` starts the reads.

        Args:
            bucket_id: The bucket id.
            todoset_id: The todoset id.
            status: active|archived|trashed
            completed: The completed.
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
            OperationInfo(
                service="todos",
                operation="list_todoset_todos",
                is_mutation=False,
                project_id=bucket_id,
                resource_id=todoset_id,
            ),
            f"/buckets/{bucket_id}/todosets/{todoset_id}/todos.json",
            params=self._compact(status=status, completed=completed, page=page),
            continuation=continuation,
            operation="ListTodosetTodos",
            request_options=request_options,
        )

    async def create_todoset_todo(
        self,
        *,
        bucket_id: int,
        todoset_id: int,
        content: str,
        description: str | None = None,
        assignee_ids: list[int] | None = None,
        completion_subscriber_ids: list[int] | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a to-do directly under a project's to-do set, outside any to-do list.
        This form exists only project-scoped (no account-scoped variant); parameters
        and response match the to-do-list create. Find a project's to-do set id via
        GetTodoset.

        Args:
            bucket_id: The bucket id.
            todoset_id: The todoset id.
            content: The content.
            description: The description.
            assignee_ids: The assignee ids.
            completion_subscriber_ids: The completion subscriber ids.
            notify: The notify.
            due_on: The due on.
            starts_on: The starts on.
            repetition_schedule_attributes: How a to-do repeats, as written on create and replace.
                BC3 permits exactly `schedule` and `repeats_until` (`TodosController#new_todo`).
                Basecamp derives the start date and time of day from the to-do's dates, and the days
                for every frequency but `every_day` and a `custom_month` without a week_instance,
                which take them from `schedule.days`. What it derives reads back in
                repetition_schedule rather than being written here.
        """
        return await self._request(
            OperationInfo(
                service="todos",
                operation="create_todoset_todo",
                is_mutation=True,
                project_id=bucket_id,
                resource_id=todoset_id,
            ),
            "POST",
            f"/buckets/{bucket_id}/todosets/{todoset_id}/todos.json",
            json_body=self._compact(
                content=content,
                description=description,
                assignee_ids=assignee_ids,
                completion_subscriber_ids=completion_subscriber_ids,
                notify=notify,
                due_on=due_on,
                starts_on=starts_on,
                repetition_schedule_attributes=repetition_schedule_attributes,
            ),
            operation="CreateTodosetTodo",
            request_options=request_options,
        )

    async def list(
        self,
        *,
        todolist_id: int,
        status: str | None = None,
        completed: bool | None = None,
        page: int | None = None,
        max_items: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> ListResult:
        """List todos in a todolist.

        Args:
            todolist_id: The todolist id.
            status: active|archived|trashed
            completed: The completed.
            page: Page number for paginating through results. Defaults to 1. A positive value
                selects exactly that page, not a starting offset; see SPEC section 8.
            max_items: Client-side cap on the number of items collected across pages; None or a
                non-positive value means no item cap. Collection is always bounded by
                config.max_pages. A positive page argument fetches exactly that one page.
        """
        return await self._request_paginated(
            OperationInfo(service="todos", operation="list", is_mutation=False, resource_id=todolist_id),
            f"/todolists/{todolist_id}/todos.json",
            params=self._compact(status=status, completed=completed, page=page),
            max_items=max_items,
            operation="ListTodos",
            request_options=request_options,
        )

    async def list_page(
        self,
        *,
        todolist_id: int,
        status: str | None = None,
        completed: bool | None = None,
        page: int | None = None,
        continuation: str | None = None,
        request_options: RequestOptions | None = None,
    ) -> Page[Any]:
        """List todos in a todolist.

        Single-page read of ``list``: sends exactly one request and does not follow the Link header.
        The result's ``next`` is the continuation for the following page (SPEC section 8,
        Single-Page Reads). A non-empty ``continuation`` wins: the filters and ``page`` given here
        are ignored and the continuation's own query is used. None or an empty string reads the
        first page, where a positive ``page`` starts the reads.

        Args:
            todolist_id: The todolist id.
            status: active|archived|trashed
            completed: The completed.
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
            OperationInfo(service="todos", operation="list", is_mutation=False, resource_id=todolist_id),
            f"/todolists/{todolist_id}/todos.json",
            params=self._compact(status=status, completed=completed, page=page),
            continuation=continuation,
            operation="ListTodos",
            request_options=request_options,
        )

    async def create(
        self,
        *,
        todolist_id: int,
        content: str,
        description: str | None = None,
        assignee_ids: list[int] | None = None,
        completion_subscriber_ids: list[int] | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Create a new todo in a todolist.

        Args:
            todolist_id: The todolist id.
            content: The content.
            description: The description.
            assignee_ids: The assignee ids.
            completion_subscriber_ids: The completion subscriber ids.
            notify: The notify.
            due_on: The due on.
            starts_on: The starts on.
            repetition_schedule_attributes: How a to-do repeats, as written on create and replace.
                BC3 permits exactly `schedule` and `repeats_until` (`TodosController#new_todo`).
                Basecamp derives the start date and time of day from the to-do's dates, and the days
                for every frequency but `every_day` and a `custom_month` without a week_instance,
                which take them from `schedule.days`. What it derives reads back in
                repetition_schedule rather than being written here.
        """
        return await self._request(
            OperationInfo(service="todos", operation="create", is_mutation=True, resource_id=todolist_id),
            "POST",
            f"/todolists/{todolist_id}/todos.json",
            json_body=self._compact(
                content=content,
                description=description,
                assignee_ids=assignee_ids,
                completion_subscriber_ids=completion_subscriber_ids,
                notify=notify,
                due_on=due_on,
                starts_on=starts_on,
                repetition_schedule_attributes=repetition_schedule_attributes,
            ),
            operation="CreateTodo",
            request_options=request_options,
        )

    async def get(self, *, todo_id: int, request_options: RequestOptions | None = None) -> dict[str, Any]:
        """Get a single todo by id. One in the trash still answers, with `status`
        `trashed`: check it before treating the to-do as current.

        Args:
            todo_id: The todo id.
        """
        return await self._request(
            OperationInfo(service="todos", operation="get", is_mutation=False, resource_id=todo_id),
            "GET",
            f"/todos/{todo_id}.json",
            operation="GetTodo",
            request_options=request_options,
        )

    async def replace(
        self,
        *,
        todo_id: int,
        content: str,
        description: str | None = None,
        assignee_ids: list[int] | None = None,
        completion_subscriber_ids: list[int] | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Replace a todo with a new complete representation.
        Basecamp keeps every field a to-do update leaves out (bc3#15113): an omitted
        field is unchanged, and "" or [] clears it. The SDK's replace clears what
        its caller leaves unset by sending that clear (explicitClears), so it still
        replaces the whole writable state; repetition_schedule_attributes and
        notify stay off the wire unless set. content is required on replace.
        The SDK's update sends only the fields its caller set, in this one PUT.
        Dates settle server-side: a start date fills an empty due date, and
        clearing the due date clears the start date too.

        Args:
            todo_id: The todo id.
            content: The content.
            description: The description.
            assignee_ids: The assignee ids.
            completion_subscriber_ids: The completion subscriber ids.
            notify: The notify.
            due_on: The due on.
            starts_on: The starts on.
            repetition_schedule_attributes: How a to-do repeats, as written on create and replace.
                BC3 permits exactly `schedule` and `repeats_until` (`TodosController#new_todo`).
                Basecamp derives the start date and time of day from the to-do's dates, and the days
                for every frequency but `every_day` and a `custom_month` without a week_instance,
                which take them from `schedule.days`. What it derives reads back in
                repetition_schedule rather than being written here.
        """
        any_member_set = any(
            v is not None
            for v in (
                content,
                description,
                assignee_ids,
                completion_subscriber_ids,
                notify,
                due_on,
                starts_on,
                repetition_schedule_attributes,
            )
        )
        if any_member_set and due_on is None:
            due_on = starts_on if starts_on is not None else ""
        if any_member_set and description is None:
            description = ""
        if any_member_set and assignee_ids is None:
            assignee_ids = []
        if any_member_set and completion_subscriber_ids is None:
            completion_subscriber_ids = []
        if any_member_set and starts_on is None:
            starts_on = ""
        return await self._replace_partial(
            todo_id=todo_id,
            content=content,
            description=description,
            assignee_ids=assignee_ids,
            completion_subscriber_ids=completion_subscriber_ids,
            notify=notify,
            due_on=due_on,
            starts_on=starts_on,
            repetition_schedule_attributes=repetition_schedule_attributes,
            request_options=request_options,
        )

    async def _replace_partial(
        self,
        *,
        todo_id: int,
        content: str | None = None,
        description: str | None = None,
        assignee_ids: list[int] | None = None,
        completion_subscriber_ids: list[int] | None = None,
        notify: bool | None = None,
        due_on: str | None = None,
        starts_on: str | None = None,
        repetition_schedule_attributes: dict | None = None,
        request_options: RequestOptions | None = None,
    ) -> dict[str, Any]:
        """Send exactly the members given, as replace does after its clears.

        Not public API. No member is filled with a clear and none is required, so
        an unset member stays off the wire and Basecamp keeps it (bc3#15113). The
        SDK's update and edit composites send their one PUT through this. Reports
        the same hook identity and operation as replace.
        """
        return await self._request(
            OperationInfo(service="todos", operation="replace", is_mutation=True, resource_id=todo_id),
            "PUT",
            f"/todos/{todo_id}.json",
            json_body=self._compact(
                content=content,
                description=description,
                assignee_ids=assignee_ids,
                completion_subscriber_ids=completion_subscriber_ids,
                notify=notify,
                due_on=due_on,
                starts_on=starts_on,
                repetition_schedule_attributes=repetition_schedule_attributes,
            ),
            operation="ReplaceTodo",
            request_options=request_options,
        )

    async def complete(self, *, todo_id: int, request_options: RequestOptions | None = None) -> None:
        """Mark a todo as complete.

        Args:
            todo_id: The todo id.
        """
        await self._request_void(
            OperationInfo(service="todos", operation="complete", is_mutation=True, resource_id=todo_id),
            "POST",
            f"/todos/{todo_id}/completion.json",
            operation="CompleteTodo",
            request_options=request_options,
        )

    async def complete_by_link(
        self, link: TodoCompletionLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Mark a todo as complete.

        Sent to a server-provided TodoCompletion link rather than built from ids: the
        same request ``complete`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``todos/*/completion``; anything else raises ``UsageError`` before any request
        or hook.

        Args:
            link: The TodoCompletion link, as received or rebuilt with ``TodoCompletionLink(url)``.
        """
        url = self._link_url(link, kind="TodoCompletion", path_suffix="todos/*/completion")
        await self._request_void(
            OperationInfo(service="todos", operation="complete", is_mutation=True),
            "POST",
            url,
            operation="CompleteTodo",
            request_options=request_options,
        )

    async def uncomplete(self, *, todo_id: int, request_options: RequestOptions | None = None) -> None:
        """Mark a todo as incomplete.

        Args:
            todo_id: The todo id.
        """
        await self._request_void(
            OperationInfo(service="todos", operation="uncomplete", is_mutation=True, resource_id=todo_id),
            "DELETE",
            f"/todos/{todo_id}/completion.json",
            operation="UncompleteTodo",
            request_options=request_options,
        )

    async def uncomplete_by_link(
        self, link: TodoCompletionLink, *, request_options: RequestOptions | None = None
    ) -> None:
        """Mark a todo as incomplete.

        Sent to a server-provided TodoCompletion link rather than built from ids: the
        same request ``uncomplete`` makes, to the link's URL verbatim (SPEC section 24).
        The link must be an absolute URL on the configured origin (a link Basecamp wrote
        on its app host is moved onto it), in this client's account, ending in
        ``todos/*/completion``; anything else raises ``UsageError`` before any request
        or hook.

        Args:
            link: The TodoCompletion link, as received or rebuilt with ``TodoCompletionLink(url)``.
        """
        url = self._link_url(link, kind="TodoCompletion", path_suffix="todos/*/completion")
        await self._request_void(
            OperationInfo(service="todos", operation="uncomplete", is_mutation=True),
            "DELETE",
            url,
            operation="UncompleteTodo",
            request_options=request_options,
        )

    async def reposition(
        self,
        *,
        todo_id: int,
        position: int,
        parent_id: int | None = None,
        request_options: RequestOptions | None = None,
    ) -> None:
        """Reposition a todo within its todolist, or move it into another list or the to-do set in the same project.

        `parent_id` names a to-do list, or the project's to-do set, to move the todo
        into; the todo keeps its id. It must be in the same project: anything else
        answers 422. To move a todo into a list in another project, use
        MoveRecording.

        Args:
            todo_id: The todo id.
            position: The position.
            parent_id: A to-do list, or the project's to-do set, in the same project, to move the
                todo into instead of its current parent. 422 when it is neither.
        """
        await self._request_void(
            OperationInfo(service="todos", operation="reposition", is_mutation=True, resource_id=todo_id),
            "PUT",
            f"/todos/{todo_id}/position.json",
            json_body=self._compact(position=position, parent_id=parent_id),
            operation="RepositionTodo",
            request_options=request_options,
        )
