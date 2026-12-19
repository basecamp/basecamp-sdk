from __future__ import annotations

import json
import threading
from collections.abc import Iterable
from importlib import resources
from typing import TYPE_CHECKING, Any, Self

from basecamp import _consistency
from basecamp._consistency import Consistency, FreshAfterJar
from basecamp._executor_http import ExecutorHttpClient, check_sync_executor
from basecamp._http import HttpClient
from basecamp.auth import AuthStrategy, BearerAuth, StaticTokenProvider, TokenProvider
from basecamp.config import Config
from basecamp.download import DownloadResult, download_sync
from basecamp.errors import UsageError
from basecamp.executor import RequestExecutor, supports_upload_progress
from basecamp.hooks import BasecampHooks, OperationInfo, OperationResult, safe_hook
from basecamp.request_options import RequestOptions
from basecamp.resolve import ResolvedUrl, resolve_url
from basecamp.services._campfire_index import CampfireIndex
from basecamp.services.authorization import AuthorizationService

if TYPE_CHECKING:
    import httpx


def _load_metadata() -> dict:
    try:
        ref = resources.files("basecamp.generated") / "metadata.json"
        return json.loads(ref.read_text())
    except Exception:
        return {}


class Client:
    """Main client for the Basecamp API (sync)."""

    def __init__(
        self,
        *,
        config: Config | None = None,
        access_token: str | None = None,
        token_provider: TokenProvider | None = None,
        auth: AuthStrategy | None = None,
        hooks: BasecampHooks | None = None,
        user_agent: str | None = None,
        transport: httpx.BaseTransport | None = None,
        executor: RequestExecutor | None = None,
    ):
        given = sum(1 for x in (access_token, token_provider, auth) if x is not None)
        if executor is not None:
            # SPEC section 13 "Request Executor": the executor authenticates, so
            # no credential is needed; one given is never called. A transport
            # belongs to the default executor, and ignoring it silently would
            # leave the caller believing it applied.
            if transport is not None:
                raise UsageError(
                    "Client(executor=...) cannot also take transport=: the transport belongs to "
                    "the default executor (wrap DefaultExecutor(transport=...) instead)"
                )
            check_sync_executor(executor)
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
            token_provider = StaticTokenProvider(access_token)
        if token_provider and not auth:
            auth = BearerAuth(token_provider)

        self._http: HttpClient | ExecutorHttpClient
        if executor is not None:
            self._http = ExecutorHttpClient(
                self.config,
                executor,
                self._hooks,
                user_agent=user_agent,
                metadata=self._metadata,
                consistency=self._consistency,
            )
        else:
            self._http = HttpClient(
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
        self._authorization: AuthorizationService | None = None
        self._campfire_index: CampfireIndex | None = None

    @property
    def authorization(self) -> AuthorizationService:
        with self._lock:
            if self._authorization is None:
                self._authorization = AuthorizationService(self)
            return self._authorization

    @property
    def http(self) -> HttpClient | ExecutorHttpClient:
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

    def _probe_key_support(self, account_id: str) -> None:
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
            self.for_account(account_id).people.my_profile(request_options=RequestOptions(freshness="omit"))
        except Exception:  # noqa: BLE001, S110 - the probe's own failure is discarded
            pass
        finally:
            _consistency.PROBING.reset(marker)

    def for_account(self, account_id: str | int) -> AccountClient:
        account_id = str(account_id)
        if not account_id:
            raise ValueError("account_id cannot be empty")
        if not account_id.isdigit():
            raise ValueError(f"account_id must be numeric, got: {account_id}")
        return AccountClient(parent=self, account_id=account_id)

    @property
    def campfire_index(self) -> CampfireIndex:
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
                self._campfire_index = CampfireIndex()
            return self._campfire_index

    def close(self) -> None:
        self._http.close()

    def __enter__(self) -> Self:
        return self

    def __exit__(self, *exc: Any) -> None:
        self.close()


class AccountClient:
    """Client bound to a specific Basecamp account (sync)."""

    def __init__(self, *, parent: Client, account_id: str) -> None:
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
    def http(self) -> HttpClient | ExecutorHttpClient:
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

    def download_url(self, raw_url: str) -> DownloadResult:
        op = OperationInfo(service="Account", operation="DownloadURL", resource_type="download", is_mutation=False)
        import time

        start = time.monotonic()
        safe_hook(self.hooks.on_operation_start, op)
        try:
            result = download_sync(raw_url, http_client=self.http, config=self.config)
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self.hooks.on_operation_end, op, OperationResult(duration_ms=duration_ms))
            return result
        except BaseException as e:  # cancellation and interrupts end the operation too
            duration_ms = int((time.monotonic() - start) * 1000)
            safe_hook(self.hooks.on_operation_end, op, OperationResult(duration_ms=duration_ms, error=e))
            raise

    @property
    def campfire_index(self) -> CampfireIndex:
        """The owning client's Campfire discovery cache. See ``Client.campfire_index``."""
        return self._parent.campfire_index

    def resolve_url(self, url: str, *, origins: Iterable[str] | None = None) -> ResolvedUrl:
        """Resolve a Basecamp URL to the modeled read it addresses (SPEC.md section 25).

        Pure and synchronous: it sends nothing. Every outcome is a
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

    # --- Service properties (lazy-initialized) ---
    # These will be populated after generated services are available

    @property
    def account(self):
        from basecamp.generated.services.account import AccountService

        return self._service("account", lambda: AccountService(self))

    @property
    def projects(self):
        from basecamp.generated.services.projects import ProjectsService

        return self._service("projects", lambda: ProjectsService(self))

    @property
    def todos(self):
        from basecamp.services.todos import TodosService

        return self._service("todos", lambda: TodosService(self))

    @property
    def todosets(self):
        from basecamp.generated.services.todosets import TodosetsService

        return self._service("todosets", lambda: TodosetsService(self))

    @property
    def todolists(self):
        from basecamp.services.todolists import TodolistsService

        return self._service("todolists", lambda: TodolistsService(self))

    @property
    def todolist_groups(self):
        from basecamp.generated.services.todolist_groups import TodolistGroupsService

        return self._service("todolist_groups", lambda: TodolistGroupsService(self))

    @property
    def hill_charts(self):
        from basecamp.generated.services.hill_charts import HillChartsService

        return self._service("hill_charts", lambda: HillChartsService(self))

    @property
    def people(self):
        from basecamp.generated.services.people import PeopleService

        return self._service("people", lambda: PeopleService(self))

    @property
    def comments(self):
        from basecamp.services.comments import CommentsService

        return self._service("comments", lambda: CommentsService(self))

    @property
    def messages(self):
        from basecamp.generated.services.messages import MessagesService

        return self._service("messages", lambda: MessagesService(self))

    @property
    def message_boards(self):
        from basecamp.generated.services.message_boards import MessageBoardsService

        return self._service("message_boards", lambda: MessageBoardsService(self))

    @property
    def message_types(self):
        from basecamp.generated.services.message_types import MessageTypesService

        return self._service("message_types", lambda: MessageTypesService(self))

    @property
    def webhooks(self):
        from basecamp.generated.services.webhooks_service import WebhooksService

        return self._service("webhooks", lambda: WebhooksService(self))

    @property
    def campfires(self):
        from basecamp.generated.services.campfires import CampfiresService

        return self._service("campfires", lambda: CampfiresService(self))

    @property
    def schedules(self):
        from basecamp.services.schedules import SchedulesService

        return self._service("schedules", lambda: SchedulesService(self))

    @property
    def timesheets(self):
        from basecamp.generated.services.timesheets import TimesheetsService

        return self._service("timesheets", lambda: TimesheetsService(self))

    @property
    def vaults(self):
        from basecamp.generated.services.vaults import VaultsService

        return self._service("vaults", lambda: VaultsService(self))

    @property
    def documents(self):
        from basecamp.services.documents import DocumentsService

        return self._service("documents", lambda: DocumentsService(self))

    @property
    def cloud_files(self):
        from basecamp.generated.services.cloud_files import CloudFilesService

        return self._service("cloud_files", lambda: CloudFilesService(self))

    @property
    def google_documents(self):
        from basecamp.generated.services.google_documents import GoogleDocumentsService

        return self._service("google_documents", lambda: GoogleDocumentsService(self))

    @property
    def uploads(self):
        from basecamp.services.uploads import UploadsService

        return self._service("uploads", lambda: UploadsService(self))

    @property
    def attachments(self):
        from basecamp.services.attachments import AttachmentsService

        return self._service("attachments", lambda: AttachmentsService(self))

    @property
    def recordings(self):
        from basecamp.services.recordings import RecordingsService

        return self._service("recordings", lambda: RecordingsService(self))

    @property
    def events(self):
        from basecamp.generated.services.events import EventsService

        return self._service("events", lambda: EventsService(self))

    @property
    def card_tables(self):
        from basecamp.generated.services.card_tables import CardTablesService

        return self._service("card_tables", lambda: CardTablesService(self))

    @property
    def cards(self):
        from basecamp.services.cards import CardsService

        return self._service("cards", lambda: CardsService(self))

    @property
    def card_columns(self):
        from basecamp.generated.services.card_columns import CardColumnsService

        return self._service("card_columns", lambda: CardColumnsService(self))

    @property
    def card_steps(self):
        from basecamp.generated.services.card_steps import CardStepsService

        return self._service("card_steps", lambda: CardStepsService(self))

    @property
    def wormholes(self):
        from basecamp.generated.services.wormholes import WormholesService

        return self._service("wormholes", lambda: WormholesService(self))

    @property
    def checkins(self):
        from basecamp.generated.services.checkins import CheckinsService

        return self._service("checkins", lambda: CheckinsService(self))

    @property
    def forwards(self):
        from basecamp.generated.services.forwards import ForwardsService

        return self._service("forwards", lambda: ForwardsService(self))

    @property
    def templates(self):
        from basecamp.generated.services.templates import TemplatesService

        return self._service("templates", lambda: TemplatesService(self))

    @property
    def search(self):
        from basecamp.generated.services.search import SearchService

        return self._service("search", lambda: SearchService(self))

    @property
    def reports(self):
        from basecamp.services.reports import ReportsService

        return self._service("reports", lambda: ReportsService(self))

    @property
    def gauges(self):
        from basecamp.generated.services.gauges import GaugesService

        return self._service("gauges", lambda: GaugesService(self))

    @property
    def timeline(self):
        from basecamp.generated.services.timeline import TimelineService

        return self._service("timeline", lambda: TimelineService(self))

    @property
    def everything(self):
        from basecamp.generated.services.everything import EverythingService

        return self._service("everything", lambda: EverythingService(self))

    @property
    def tools(self):
        from basecamp.generated.services.tools import ToolsService

        return self._service("tools", lambda: ToolsService(self))

    @property
    def doors(self):
        from basecamp.generated.services.doors import DoorsService

        return self._service("doors", lambda: DoorsService(self))

    @property
    def lineup(self):
        from basecamp.generated.services.lineup import LineupService

        return self._service("lineup", lambda: LineupService(self))

    @property
    def bookmarks(self):
        from basecamp.generated.services.bookmarks import BookmarksService

        return self._service("bookmarks", lambda: BookmarksService(self))

    @property
    def event_feed(self):
        from basecamp.generated.services.event_feed import EventFeedService

        return self._service("event_feed", lambda: EventFeedService(self))

    @property
    def bubble_ups(self):
        from basecamp.generated.services.bubble_ups import BubbleUpsService

        return self._service("bubble_ups", lambda: BubbleUpsService(self))

    @property
    def folders(self):
        from basecamp.generated.services.folders import FoldersService

        return self._service("folders", lambda: FoldersService(self))

    @property
    def drafts(self):
        from basecamp.generated.services.drafts import DraftsService

        return self._service("drafts", lambda: DraftsService(self))

    @property
    def internal(self):
        """Operations only first-party clients (Basecamp's own apps and CLI) may call.

        Other OAuth clients are refused (404 or 401), and
        these may change or disappear without a major version.
        """
        from basecamp.generated.services.internal import InternalService

        return self._service("internal", lambda: InternalService(self))

    @property
    def my_notes(self):
        from basecamp.generated.services.my_notes import MyNotesService

        return self._service("my_notes", lambda: MyNotesService(self))

    @property
    def my_assignments(self):
        from basecamp.generated.services.my_assignments import MyAssignmentsService

        return self._service("my_assignments", lambda: MyAssignmentsService(self))

    @property
    def my_notifications(self):
        from basecamp.generated.services.my_notifications import MyNotificationsService

        return self._service("my_notifications", lambda: MyNotificationsService(self))

    @property
    def calendars(self):
        from basecamp.generated.services.calendars import CalendarsService

        return self._service("calendars", lambda: CalendarsService(self))

    @property
    def subscriptions(self):
        from basecamp.generated.services.subscriptions import SubscriptionsService

        return self._service("subscriptions", lambda: SubscriptionsService(self))

    @property
    def boosts(self):
        from basecamp.generated.services.boosts import BoostsService

        return self._service("boosts", lambda: BoostsService(self))

    @property
    def subtasks(self):
        from basecamp.generated.services.subtasks import SubtasksService

        return self._service("subtasks", lambda: SubtasksService(self))

    @property
    def pings(self):
        from basecamp.generated.services.pings import PingsService

        return self._service("pings", lambda: PingsService(self))

    @property
    def embeds(self):
        from basecamp.generated.services.embeds import EmbedsService

        return self._service("embeds", lambda: EmbedsService(self))

    @property
    def client_approvals(self):
        from basecamp.generated.services.client_approvals import ClientApprovalsService

        return self._service("client_approvals", lambda: ClientApprovalsService(self))

    @property
    def client_correspondences(self):
        from basecamp.generated.services.client_correspondences import ClientCorrespondencesService

        return self._service("client_correspondences", lambda: ClientCorrespondencesService(self))

    @property
    def client_replies(self):
        from basecamp.generated.services.client_replies import ClientRepliesService

        return self._service("client_replies", lambda: ClientRepliesService(self))

    @property
    def client_visibility(self):
        from basecamp.generated.services.client_visibility import ClientVisibilityService

        return self._service("client_visibility", lambda: ClientVisibilityService(self))
