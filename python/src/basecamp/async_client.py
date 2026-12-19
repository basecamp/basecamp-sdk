from __future__ import annotations

import json
import threading
from collections.abc import Iterable
from importlib import resources
from typing import TYPE_CHECKING, Any, Self

from basecamp import _consistency
from basecamp._async_http import AsyncHttpClient
from basecamp._consistency import Consistency, FreshAfterJar
from basecamp._executor_http import AsyncExecutorHttpClient, check_async_executor
from basecamp.async_auth import AsyncAuthStrategy, AsyncBearerAuth, AsyncStaticTokenProvider, AsyncTokenProvider
from basecamp.config import Config
from basecamp.download import DownloadResult, download_async
from basecamp.errors import UsageError
from basecamp.executor import AsyncRequestExecutor, supports_upload_progress
from basecamp.hooks import BasecampHooks, OperationInfo, OperationResult, safe_hook
from basecamp.request_options import RequestOptions
from basecamp.resolve import ResolvedUrl, resolve_url
from basecamp.services._campfire_index import AsyncCampfireIndex
from basecamp.services.authorization import AsyncAuthorizationService

if TYPE_CHECKING:
    import httpx


def _load_metadata() -> dict:
    try:
        ref = resources.files("basecamp.generated") / "metadata.json"
        return json.loads(ref.read_text())
    except Exception:
        return {}


class AsyncClient:
    """Main client for the Basecamp API (async)."""

    def __init__(
        self,
        *,
        config: Config | None = None,
        access_token: str | None = None,
        token_provider: AsyncTokenProvider | None = None,
        auth: AsyncAuthStrategy | None = None,
        hooks: BasecampHooks | None = None,
        user_agent: str | None = None,
        transport: httpx.AsyncBaseTransport | None = None,
        executor: AsyncRequestExecutor | None = None,
    ):
        given = sum(1 for x in (access_token, token_provider, auth) if x is not None)
        if executor is not None:
            # SPEC section 13 "Request Executor": the executor authenticates, so
            # no credential is needed; one given is never called. A transport
            # belongs to the default executor, and ignoring it silently would
            # leave the caller believing it applied.
            if transport is not None:
                raise UsageError(
                    "AsyncClient(executor=...) cannot also take transport=: the transport belongs to "
                    "the default executor (wrap AsyncDefaultExecutor(transport=...) instead)"
                )
            check_async_executor(executor)
            if given > 1:
                raise ValueError("Provide at most one of: access_token, token_provider, auth")
        elif given != 1:
            raise ValueError("Provide exactly one of: access_token, token_provider, auth")

        self.config = config or Config()
        self._hooks = hooks or BasecampHooks()
        self._metadata = _load_metadata()
        self._executor = executor
        # SPEC section 13: the read-your-writes jar and what the API origin
        # said about Idempotency-Key, shared by every account client.
        self._consistency = Consistency()

        if access_token is not None:
            token_provider = AsyncStaticTokenProvider(access_token)
        if token_provider and not auth:
            auth = AsyncBearerAuth(token_provider)

        self._http: AsyncHttpClient | AsyncExecutorHttpClient
        if executor is not None:
            self._http = AsyncExecutorHttpClient(
                self.config,
                executor,
                self._hooks,
                user_agent=user_agent,
                metadata=self._metadata,
                consistency=self._consistency,
            )
        else:
            self._http = AsyncHttpClient(
                self.config,
                auth,
                self._hooks,
                user_agent=user_agent,
                metadata=self._metadata,
                transport=transport,
                consistency=self._consistency,
            )
            self._http.prober = self._probe_key_support
        self._lock = threading.Lock()
        self._authorization: AsyncAuthorizationService | None = None
        self._campfire_index: AsyncCampfireIndex | None = None

    @property
    def authorization(self) -> AsyncAuthorizationService:
        with self._lock:
            if self._authorization is None:
                self._authorization = AsyncAuthorizationService(self)
            return self._authorization

    @property
    def http(self) -> AsyncHttpClient | AsyncExecutorHttpClient:
        return self._http

    @property
    def supports_upload_progress(self) -> bool:
        """Whether a RequestBody's on_progress will be called on this client's uploads.

        True on the SDK's own stack; under an executor, what the executor declares
        (``supports_upload_progress``, False when absent). When False, show an
        indeterminate state rather than wait for progress.
        """
        return self._executor is None or supports_upload_progress(self._executor)

    @property
    def hooks(self) -> BasecampHooks:
        return self._hooks

    @property
    def fresh_after(self) -> FreshAfterJar:
        """The read-your-writes jar (SPEC section 13): ``tokens()``, ``absorb(token)``, ``clear()``.

        The ``Fresh-After`` tokens this client's writes earned, attached to its
        reads for 15 s so a lagging replica cannot answer them with data from
        before the write. For traffic the SDK does not send: hand a token to an
        app's own request, or carry one across processes with ``absorb``.
        """
        return self._consistency.jar

    async def _probe_key_support(self, account_id: str) -> None:
        """SPEC section 13 "Probe on ambiguity": one GetMyProfile on the account, for its headers alone.

        Sent through the generated operation and the client's own stack, with
        no Fresh-After (``freshness="omit"``), none of the create's request
        options and no key; it is sent once and captures no token
        (``PROBING``). Only what its response says about key support counts:
        its body, its status and any failure are discarded. Never under an app
        executor, whose retries are its own.
        """
        marker = _consistency.PROBING.set(True)
        try:
            await self.for_account(account_id).people.my_profile(request_options=RequestOptions(freshness="omit"))
        except Exception:  # noqa: BLE001, S110 - the probe's own failure is discarded
            pass
        finally:
            _consistency.PROBING.reset(marker)

    def for_account(self, account_id: str | int) -> AsyncAccountClient:
        account_id = str(account_id)
        if not account_id:
            raise ValueError("account_id cannot be empty")
        if not account_id.isdigit():
            raise ValueError(f"account_id must be numeric, got: {account_id}")
        return AsyncAccountClient(parent=self, account_id=account_id)

    @property
    def campfire_index(self) -> AsyncCampfireIndex:
        """The per-``Client`` Campfire discovery cache ``recordings.summarize`` uses.

        It lives here, not on the account client, so a burst of chat-line
        pointers across several accounts costs one project read per bucket and
        one Campfire listing per account rather than one per call. A ``Client``
        is bound to one credential, and every key carries the account id besides.
        Under an app executor, which authenticates each request itself and may pick
        the identity from state the SDK never sees, every call discovers through an
        index of its own; so does a call whose request options carry a value, a
        ``configure`` or a caller ``Cache-Control``. Nothing cached here crosses
        authorization contexts.
        """
        with self._lock:
            if self._campfire_index is None:
                self._campfire_index = AsyncCampfireIndex()
            return self._campfire_index

    async def close(self) -> None:
        await self._http.close()

    async def __aenter__(self) -> Self:
        return self

    async def __aexit__(self, *exc: Any) -> None:
        await self.close()


class AsyncAccountClient:
    """Client bound to a specific Basecamp account (async)."""

    def __init__(self, *, parent: AsyncClient, account_id: str) -> None:
        self._parent = parent
        # Whether the owning client sends its requests through an app executor:
        # if so, recordings.summarize never shares the Campfire index.
        self._on_app_executor = parent._executor is not None
        self._account_id = account_id
        self._services: dict[str, Any] = {}
        self._lock = threading.Lock()

    @property
    def account_id(self) -> str:
        return self._account_id

    @property
    def config(self) -> Config:
        return self._parent.config

    @property
    def http(self) -> AsyncHttpClient | AsyncExecutorHttpClient:
        return self._parent._http

    @property
    def hooks(self) -> BasecampHooks:
        return self._parent._hooks

    @property
    def fresh_after(self) -> FreshAfterJar:
        """The owning client's read-your-writes jar, which every account client shares."""
        return self._parent._consistency.jar

    def account_path(self, path: str) -> str:
        if path.startswith("http://") or path.startswith("https://"):
            return path
        if not path.startswith("/"):
            path = f"/{path}"
        prefix = f"/{self._account_id}"
        if path.startswith(prefix):
            rest = path[len(prefix) :]
            if not rest or rest.startswith("/") or rest.startswith("?"):
                return path
        return f"/{self._account_id}{path}"

    async def download_url(self, raw_url: str) -> DownloadResult:
        op = OperationInfo(service="Account", operation="DownloadURL", resource_type="download", is_mutation=False)
        import time

        start = time.monotonic()
        safe_hook(self.hooks.on_operation_start, op)
        try:
            result = await download_async(raw_url, http_client=self.http, config=self.config)
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self.hooks.on_operation_end, op, OperationResult(duration_ms=duration_ms))
            return result
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self.hooks.on_operation_end, op, OperationResult(duration_ms=duration_ms, error=e))
            raise

    @property
    def campfire_index(self) -> AsyncCampfireIndex:
        """The owning client's Campfire discovery cache. See ``AsyncClient.campfire_index``."""
        return self._parent.campfire_index

    def resolve_url(self, url: str, *, origins: Iterable[str] | None = None) -> ResolvedUrl:
        """Resolve a Basecamp URL to the modeled read it addresses (SPEC.md section 25).

        Pure and synchronous on the async client too: it sends nothing. Every outcome is a
        value (``ResolvedResource``, ``ResolvedOtherAccount``, ``ResolvedUnrecognized``,
        ``ResolvedForeign``, ``ResolvedInvalid``). ``origins`` adds origins whose URLs
        count as this client's Basecamp for this call, beyond the base URL's
        origin family and the config's ``web_origins``; a malformed one raises
        :class:`~basecamp.errors.UsageError`.
        """
        return resolve_url(
            url,
            base_url=self.config.base_url,
            account_id=self._account_id,
            origins=origins,
            development_hosts=self.config.development_http_hosts,
            web_origins=self.config.web_origins,
        )

    def _service(self, name: str, factory):
        with self._lock:
            if name not in self._services:
                self._services[name] = factory()
            return self._services[name]

    # --- Async service properties (lazy-initialized) ---

    @property
    def account(self):
        from basecamp.generated.services.account import AsyncAccountService

        return self._service("account", lambda: AsyncAccountService(self))

    @property
    def projects(self):
        from basecamp.generated.services.projects import AsyncProjectsService

        return self._service("projects", lambda: AsyncProjectsService(self))

    @property
    def todos(self):
        from basecamp.services.todos import AsyncTodosService

        return self._service("todos", lambda: AsyncTodosService(self))

    @property
    def todosets(self):
        from basecamp.generated.services.todosets import AsyncTodosetsService

        return self._service("todosets", lambda: AsyncTodosetsService(self))

    @property
    def todolists(self):
        from basecamp.services.todolists import AsyncTodolistsService

        return self._service("todolists", lambda: AsyncTodolistsService(self))

    @property
    def todolist_groups(self):
        from basecamp.generated.services.todolist_groups import AsyncTodolistGroupsService

        return self._service("todolist_groups", lambda: AsyncTodolistGroupsService(self))

    @property
    def hill_charts(self):
        from basecamp.generated.services.hill_charts import AsyncHillChartsService

        return self._service("hill_charts", lambda: AsyncHillChartsService(self))

    @property
    def people(self):
        from basecamp.generated.services.people import AsyncPeopleService

        return self._service("people", lambda: AsyncPeopleService(self))

    @property
    def comments(self):
        from basecamp.services.comments import AsyncCommentsService

        return self._service("comments", lambda: AsyncCommentsService(self))

    @property
    def messages(self):
        from basecamp.generated.services.messages import AsyncMessagesService

        return self._service("messages", lambda: AsyncMessagesService(self))

    @property
    def message_boards(self):
        from basecamp.generated.services.message_boards import AsyncMessageBoardsService

        return self._service("message_boards", lambda: AsyncMessageBoardsService(self))

    @property
    def message_types(self):
        from basecamp.generated.services.message_types import AsyncMessageTypesService

        return self._service("message_types", lambda: AsyncMessageTypesService(self))

    @property
    def webhooks(self):
        from basecamp.generated.services.webhooks_service import AsyncWebhooksService

        return self._service("webhooks", lambda: AsyncWebhooksService(self))

    @property
    def campfires(self):
        from basecamp.generated.services.campfires import AsyncCampfiresService

        return self._service("campfires", lambda: AsyncCampfiresService(self))

    @property
    def schedules(self):
        from basecamp.services.schedules import AsyncSchedulesService

        return self._service("schedules", lambda: AsyncSchedulesService(self))

    @property
    def timesheets(self):
        from basecamp.generated.services.timesheets import AsyncTimesheetsService

        return self._service("timesheets", lambda: AsyncTimesheetsService(self))

    @property
    def vaults(self):
        from basecamp.generated.services.vaults import AsyncVaultsService

        return self._service("vaults", lambda: AsyncVaultsService(self))

    @property
    def documents(self):
        from basecamp.services.documents import AsyncDocumentsService

        return self._service("documents", lambda: AsyncDocumentsService(self))

    @property
    def cloud_files(self):
        from basecamp.generated.services.cloud_files import AsyncCloudFilesService

        return self._service("cloud_files", lambda: AsyncCloudFilesService(self))

    @property
    def google_documents(self):
        from basecamp.generated.services.google_documents import AsyncGoogleDocumentsService

        return self._service("google_documents", lambda: AsyncGoogleDocumentsService(self))

    @property
    def uploads(self):
        from basecamp.services.uploads import AsyncUploadsService

        return self._service("uploads", lambda: AsyncUploadsService(self))

    @property
    def attachments(self):
        from basecamp.services.attachments import AsyncAttachmentsService

        return self._service("attachments", lambda: AsyncAttachmentsService(self))

    @property
    def recordings(self):
        from basecamp.services.recordings import AsyncRecordingsService

        return self._service("recordings", lambda: AsyncRecordingsService(self))

    @property
    def events(self):
        from basecamp.generated.services.events import AsyncEventsService

        return self._service("events", lambda: AsyncEventsService(self))

    @property
    def card_tables(self):
        from basecamp.generated.services.card_tables import AsyncCardTablesService

        return self._service("card_tables", lambda: AsyncCardTablesService(self))

    @property
    def cards(self):
        from basecamp.services.cards import AsyncCardsService

        return self._service("cards", lambda: AsyncCardsService(self))

    @property
    def card_columns(self):
        from basecamp.generated.services.card_columns import AsyncCardColumnsService

        return self._service("card_columns", lambda: AsyncCardColumnsService(self))

    @property
    def card_steps(self):
        from basecamp.generated.services.card_steps import AsyncCardStepsService

        return self._service("card_steps", lambda: AsyncCardStepsService(self))

    @property
    def wormholes(self):
        from basecamp.generated.services.wormholes import AsyncWormholesService

        return self._service("wormholes", lambda: AsyncWormholesService(self))

    @property
    def checkins(self):
        from basecamp.generated.services.checkins import AsyncCheckinsService

        return self._service("checkins", lambda: AsyncCheckinsService(self))

    @property
    def forwards(self):
        from basecamp.generated.services.forwards import AsyncForwardsService

        return self._service("forwards", lambda: AsyncForwardsService(self))

    @property
    def templates(self):
        from basecamp.generated.services.templates import AsyncTemplatesService

        return self._service("templates", lambda: AsyncTemplatesService(self))

    @property
    def search(self):
        from basecamp.generated.services.search import AsyncSearchService

        return self._service("search", lambda: AsyncSearchService(self))

    @property
    def reports(self):
        from basecamp.services.reports import AsyncReportsService

        return self._service("reports", lambda: AsyncReportsService(self))

    @property
    def gauges(self):
        from basecamp.generated.services.gauges import AsyncGaugesService

        return self._service("gauges", lambda: AsyncGaugesService(self))

    @property
    def timeline(self):
        from basecamp.generated.services.timeline import AsyncTimelineService

        return self._service("timeline", lambda: AsyncTimelineService(self))

    @property
    def everything(self):
        from basecamp.generated.services.everything import AsyncEverythingService

        return self._service("everything", lambda: AsyncEverythingService(self))

    @property
    def tools(self):
        from basecamp.generated.services.tools import AsyncToolsService

        return self._service("tools", lambda: AsyncToolsService(self))

    @property
    def doors(self):
        from basecamp.generated.services.doors import AsyncDoorsService

        return self._service("doors", lambda: AsyncDoorsService(self))

    @property
    def lineup(self):
        from basecamp.generated.services.lineup import AsyncLineupService

        return self._service("lineup", lambda: AsyncLineupService(self))

    @property
    def bookmarks(self):
        from basecamp.generated.services.bookmarks import AsyncBookmarksService

        return self._service("bookmarks", lambda: AsyncBookmarksService(self))

    @property
    def event_feed(self):
        from basecamp.generated.services.event_feed import AsyncEventFeedService

        return self._service("event_feed", lambda: AsyncEventFeedService(self))

    @property
    def bubble_ups(self):
        from basecamp.generated.services.bubble_ups import AsyncBubbleUpsService

        return self._service("bubble_ups", lambda: AsyncBubbleUpsService(self))

    @property
    def folders(self):
        from basecamp.generated.services.folders import AsyncFoldersService

        return self._service("folders", lambda: AsyncFoldersService(self))

    @property
    def drafts(self):
        from basecamp.generated.services.drafts import AsyncDraftsService

        return self._service("drafts", lambda: AsyncDraftsService(self))

    @property
    def internal(self):
        """Operations only first-party clients (Basecamp's own apps and CLI) may call.

        Other OAuth clients are refused (404 or 401), and
        these may change or disappear without a major version.
        """
        from basecamp.generated.services.internal import AsyncInternalService

        return self._service("internal", lambda: AsyncInternalService(self))

    @property
    def my_notes(self):
        from basecamp.generated.services.my_notes import AsyncMyNotesService

        return self._service("my_notes", lambda: AsyncMyNotesService(self))

    @property
    def my_assignments(self):
        from basecamp.generated.services.my_assignments import AsyncMyAssignmentsService

        return self._service("my_assignments", lambda: AsyncMyAssignmentsService(self))

    @property
    def my_notifications(self):
        from basecamp.generated.services.my_notifications import AsyncMyNotificationsService

        return self._service("my_notifications", lambda: AsyncMyNotificationsService(self))

    @property
    def calendars(self):
        from basecamp.generated.services.calendars import AsyncCalendarsService

        return self._service("calendars", lambda: AsyncCalendarsService(self))

    @property
    def subscriptions(self):
        from basecamp.generated.services.subscriptions import AsyncSubscriptionsService

        return self._service("subscriptions", lambda: AsyncSubscriptionsService(self))

    @property
    def boosts(self):
        from basecamp.generated.services.boosts import AsyncBoostsService

        return self._service("boosts", lambda: AsyncBoostsService(self))

    @property
    def subtasks(self):
        from basecamp.generated.services.subtasks import AsyncSubtasksService

        return self._service("subtasks", lambda: AsyncSubtasksService(self))

    @property
    def pings(self):
        from basecamp.generated.services.pings import AsyncPingsService

        return self._service("pings", lambda: AsyncPingsService(self))

    @property
    def embeds(self):
        from basecamp.generated.services.embeds import AsyncEmbedsService

        return self._service("embeds", lambda: AsyncEmbedsService(self))

    @property
    def client_approvals(self):
        from basecamp.generated.services.client_approvals import AsyncClientApprovalsService

        return self._service("client_approvals", lambda: AsyncClientApprovalsService(self))

    @property
    def client_correspondences(self):
        from basecamp.generated.services.client_correspondences import AsyncClientCorrespondencesService

        return self._service("client_correspondences", lambda: AsyncClientCorrespondencesService(self))

    @property
    def client_replies(self):
        from basecamp.generated.services.client_replies import AsyncClientRepliesService

        return self._service("client_replies", lambda: AsyncClientRepliesService(self))

    @property
    def client_visibility(self):
        from basecamp.generated.services.client_visibility import AsyncClientVisibilityService

        return self._service("client_visibility", lambda: AsyncClientVisibilityService(self))
