package com.basecamp.sdk

import com.basecamp.sdk.http.BasecampHttpClient
import com.basecamp.sdk.http.defaultHttpClient
import com.basecamp.sdk.generated.people
import com.basecamp.sdk.services.CampfireIndex
import io.ktor.client.*
import io.ktor.client.engine.*
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.api.Send
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.http.*
import com.basecamp.sdk.http.materializerClient
import com.basecamp.sdk.http.NO_ENGINE_DOWNLOAD_MESSAGE
import com.basecamp.sdk.http.defaultEngineAvailable
import kotlin.jvm.JvmOverloads
import kotlin.time.Duration
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlin.coroutines.cancellation.CancellationException

/**
 * Builder DSL for configuring a [BasecampClient].
 *
 * ```kotlin
 * val client = BasecampClient {
 *     accessToken("your-token")
 *     userAgent = "my-app/1.0"
 *     hooks = consoleHooks()
 * }
 * ```
 */
class BasecampClientBuilder {
    /** Token provider for authentication. Set via [accessToken]. */
    var tokenProvider: TokenProvider? = null

    /** Custom authentication strategy. Mutually exclusive with [tokenProvider]. */
    var authStrategy: AuthStrategy? = null

    /** Base URL for the API. Defaults to the production Basecamp API. */
    var baseUrl: String = BasecampConfig.DEFAULT_BASE_URL

    /** User-Agent header. */
    var userAgent: String = BasecampConfig.DEFAULT_USER_AGENT

    /**
     * Has no effect: the Kotlin SDK has no ETag store yet. It takes effect when
     * the SDK store lands (#1142). Setting it to true logs one warning when the
     * client is built; with an [executor] it is refused, as it configures the
     * SDK's own stack.
     */
    @Deprecated(BasecampConfig.ENABLE_CACHE_NO_EFFECT, level = DeprecationLevel.WARNING)
    var enableCache: Boolean = false

    /** Enable automatic retry on 429/503. */
    var enableRetry: Boolean = true

    /**
     * Maximum retry attempts (total, including the initial request). Acts as a
     * caller-side cap: each operation's declared retry max can lower the
     * effective attempt count below this, never raise it above.
     */
    var maxRetries: Int = BasecampConfig.DEFAULT_MAX_RETRIES

    /** Maximum pages to follow during pagination (safety cap). */
    var maxPages: Int = BasecampConfig.DEFAULT_MAX_PAGES

    /**
     * Request timeout; a file or stream upload and a download's second hop
     * take it as an idle bound, not a whole-request cap
     * ([BasecampConfig.timeout]). Use [Duration.INFINITE] to disable.
     */
    var timeout: Duration = BasecampConfig.DEFAULT_TIMEOUT

    /** Observability hooks. */
    var hooks: BasecampHooks = NoopHooks

    /**
     * Hosts allowed to use plain http (see [BasecampConfig.developmentHttpHosts]).
     * Set it only in debug builds: e.g.
     * `developmentHttpHosts = setOf("3.basecamp.10.0.1.1.nip.io")` with
     * `baseUrl = "http://3.basecamp.10.0.1.1.nip.io:3001"`. Exact host match,
     * any port; an HTTPS exemption only, never a same-origin one. A malformed
     * entry fails [build] with an IllegalArgumentException.
     */
    var developmentHttpHosts: Set<String> = emptySet()

    /**
     * Further web origins whose links are this client's Basecamp's (see
     * [BasecampConfig.webOrigins]): a staging, beta or local Basecamp's web
     * app, each exact, e.g. `webOrigins = setOf("https://app.staging.example.com")`.
     * A malformed entry fails [build] with an IllegalArgumentException.
     */
    var webOrigins: Set<String> = emptySet()

    /** Custom Ktor [HttpClientEngine] (e.g., for testing with MockEngine). */
    var engine: HttpClientEngine? = null

    /** Pre-configured Ktor [HttpClient] to use instead of creating one internally. */
    var httpClient: HttpClient? = null

    /**
     * The app's request executor (SPEC.md §13 "Request Executor"): every API
     * request goes to it, once per call (per page of a walk), and the SDK's
     * auth, retry, cache and redirect policy step aside. No token is needed.
     * Cannot be combined with [httpClient], [engine] or [enableCache], which
     * belong to the SDK's own stack ([DefaultExecutor]).
     */
    var executor: RequestExecutor? = null

    /** Set a static access token. */
    fun accessToken(token: String) {
        tokenProvider = StaticTokenProvider(token)
    }

    /** Set a dynamic access token provider. */
    fun accessToken(provider: suspend () -> String) {
        tokenProvider = TokenProvider { provider() }
    }

    /** Set a custom authentication strategy. */
    fun auth(strategy: AuthStrategy) {
        authStrategy = strategy
    }

    @Suppress("DEPRECATION") // reads enableCache, to refuse or warn
    internal fun build(): BasecampClient {
        require(tokenProvider == null || authStrategy == null) {
            "Cannot set both accessToken and auth. Use one or the other."
        }
        require(httpClient == null || engine == null) {
            "Cannot set both httpClient and engine. Use one or the other."
        }
        require(timeout == Duration.INFINITE || timeout.isPositive()) {
            "timeout must be positive or Duration.INFINITE, got: $timeout"
        }

        if (executor != null) {
            // These configure the SDK's own stack, which an app executor
            // replaces: refused rather than silently ignored (SPEC §13).
            val conflicts = listOfNotNull(
                "httpClient".takeIf { httpClient != null },
                "engine".takeIf { engine != null },
                "enableCache".takeIf { enableCache },
            )
            if (conflicts.isNotEmpty()) {
                throw BasecampException.Usage(
                    "An app request executor cannot be combined with ${conflicts.joinToString(", ")}: " +
                        "those configure the SDK's own stack. Configure them on DefaultExecutor, or in your executor."
                )
            }
        }

        val resolvedAuth = RefusingUnsendableCredentials(
            authStrategy
                ?: tokenProvider?.let { BearerAuth(it) }
                ?: if (executor != null) ExecutorOwnsAuth else throw IllegalArgumentException(
                    "Authentication must be configured. Use accessToken(\"token\") or auth(strategy)."
                )
        )

        require(maxRetries >= 0) {
            "maxRetries must be >= 0, got: $maxRetries"
        }

        if (enableCache) SdkWarnings.warn(BasecampConfig.ENABLE_CACHE_NO_EFFECT)

        val config = BasecampConfig(
            baseUrl = baseUrl,
            userAgent = userAgent,
            enableCache = enableCache,
            enableRetry = enableRetry,
            timeout = timeout,
            maxRetries = maxRetries,
            maxPages = maxPages,
            developmentHttpHosts = developmentHttpHosts,
            webOrigins = webOrigins,
        )

        // Validate HTTPS (allow localhost and the listed development hosts)
        if (!permitsCleartext(baseUrl, config.normalizedDevelopmentHttpHosts)) {
            val parsed = Url(baseUrl)
            require(parsed.protocol == URLProtocol.HTTPS) {
                "Base URL must use HTTPS: $baseUrl"
            }
        }

        return BasecampClient(resolvedAuth, config, hooks, engine, httpClient, executor)
    }
}

/**
 * The auth strategy of a client whose app executor authenticates. The SDK
 * never calls it there (SPEC §13): reaching it is an SDK bug, said loudly.
 */
private object ExecutorOwnsAuth : AuthStrategy {
    override suspend fun authenticate(request: io.ktor.client.request.HttpRequestBuilder) {
        error("The app request executor authenticates; the SDK does not")
    }
}

/**
 * Creates a [BasecampClient] using the builder DSL.
 *
 * ```kotlin
 * val client = BasecampClient {
 *     accessToken("your-token")
 *     userAgent = "my-app/1.0"
 * }
 *
 * val account = client.forAccount("12345")
 * val projects = account.projects.list()
 * ```
 */
fun BasecampClient(block: BasecampClientBuilder.() -> Unit): BasecampClient =
    BasecampClientBuilder().apply(block).build()

/**
 * Root client for the Basecamp API.
 *
 * Holds shared resources (HTTP client, token provider, hooks) and creates
 * [AccountClient] instances for specific Basecamp accounts via [forAccount].
 *
 * Make one client per signed-in user and share it. Its read-your-writes tokens
 * ([freshAfter]) live in the client: its reads show what it just wrote, and a
 * second client's may not, even over the same executor or HTTP client. Its
 * account clients all share them.
 *
 * Thread-safe after construction.
 */
class BasecampClient internal constructor(
    internal val authStrategy: AuthStrategy,
    internal val config: BasecampConfig,
    internal val hooks: BasecampHooks,
    engine: HttpClientEngine?,
    externalHttpClient: HttpClient?,
    /** The app's executor (SPEC §13), or null for the SDK's own stack. */
    internal val executor: RequestExecutor? = null,
) {
    /** Whether the SDK created (and therefore owns) the underlying HttpClient. */
    private val ownsHttpClient = externalHttpClient == null

    // NO `isLenient` here, deliberately (#598). It relaxes RFC-4627 far enough
    // that a JSON number or boolean is read into a declared String:
    // `"description": 42` decoded to "42", and the composites of the time, which
    // wrote a record's read state back, then PUT that fabricated value on a call
    // that never mentioned the field. The coercion happened inside the decoder, so a
    // guard in TodosService/CardsService — the shape that fixed Python, Ruby and
    // TypeScript in #597 — could not see it: by the time the composite ran, the
    // value was an ordinary String.
    //
    // `coerceInputValues` stays. It is a different mechanism (an explicit null
    // becomes the declared default for a non-nullable property) and is not
    // implicated. DecoderStrictnessTest pins what each flag does on its own
    // instances, and `theClientsOwnDecoderRefusesAWrongTypedScalar` decodes
    // through THIS one, so re-adding `isLenient` here goes red rather than
    // leaving the guarantee resting on this comment.
    internal val json: Json = Json {
        ignoreUnknownKeys = true
        coerceInputValues = true
    }

    internal val httpClient: BasecampHttpClient = if (executor != null) {
        BasecampHttpClient(
            httpClient = materializerClient(),
            authStrategy = authStrategy,
            config = config,
            hooks = hooks,
            json = json,
            executor = executor,
        )
    } else BasecampHttpClient(
        httpClient = externalHttpClient ?: if (engine != null) {
            HttpClient(engine) { configureClient() }
        } else {
            defaultHttpClient { configureClient() }
        },
        authStrategy = authStrategy,
        config = config,
        hooks = hooks,
        json = json,
        requestTimeoutMillis = if (externalHttpClient == null) installedTimeoutMillis else null,
        callerClient = externalHttpClient != null,
    )

    init {
        // SPEC §13 "Probe on ambiguity": the generated GetMyProfile, on the
        // create's account, carrying no Fresh-After (FreshnessMode.Omit) and
        // none of the create's options. The transport sends it once and reads
        // only what it says about Idempotency-Key support.
        httpClient.probe = { accountId ->
            forAccount(accountId).people.me(RequestOptions.with(FreshnessMode.Key, FreshnessMode.Omit))
        }
    }

    /**
     * The chat-line Campfire discovery caches (SPEC.md §18 composite; see
     * [com.basecamp.sdk.services.RecordingsService.summarize]).
     *
     * It lives here rather than on an [AccountClient] because [forAccount] hands
     * out a fresh account client per call, so a cache held there would never
     * outlive one `summarize`. This client is bound to one credential, and every
     * key carries the account id. Under an app [executor], which authenticates
     * each request itself and may pick the identity from state the SDK never
     * sees, every call discovers through an index of its own; so does a call
     * whose request options carry a value, a `configure`, a cache policy or a
     * caller `Cache-Control`. Entries never cross authorization contexts.
     */
    internal val campfireIndex: CampfireIndex by lazy { CampfireIndex() }

    /** The HttpTimeout budget [configureClient] installs, if any. */
    private val installedTimeoutMillis: Long?
        get() = config.timeout.takeIf { it.isFinite() }?.inWholeMilliseconds

    private fun HttpClientConfig<*>.configureClient() {
        expectSuccess = false
        // SPEC §13 "Never across an origin" / "Redirect Handling": Ktor's
        // HttpRedirect drops Authorization on a cross-origin hop but copies
        // every other header, so a Cookie or other header the auth strategy
        // set, and a caller's request-option headers, would follow a redirect
        // to another origin. On the client the SDK builds, this runs inside the
        // redirect loop (installed after HttpRedirect, so on every hop) and
        // strips them there. An injected HttpClient's redirect policy is the
        // app's; the SDK installs nothing on it.
        val apiBaseUrl = config.baseUrl
        install(createClientPlugin("BasecampRequestOptionsOrigin") {
            on(Send) { request ->
                BasecampHttpClient.stripCredentialsOffOrigin(request)
                val call = proceed(request)
                BasecampHttpClient.refuseUnfollowedRedirect(request, call.response, apiBaseUrl)
                call
            }
        })
        if (config.timeout.isFinite()) {
            install(HttpTimeout) {
                requestTimeoutMillis = config.timeout.inWholeMilliseconds
                connectTimeoutMillis = config.timeout.inWholeMilliseconds
                socketTimeoutMillis = config.timeout.inWholeMilliseconds
            }
        }
    }

    /**
     * This client's read-your-writes jar (SPEC.md §13 "Read-Your-Writes
     * Tokens"), shared by every [AccountClient] it hands out: the
     * `Fresh-After` tokens its writes earned, which ride on its next reads.
     * For traffic the SDK does not send — an app's own networking, a WebView,
     * a CLI carrying a token across processes: [FreshAfterJar.tokens],
     * [FreshAfterJar.absorb], [FreshAfterJar.clear].
     */
    val freshAfter: FreshAfterJar get() = httpClient.freshAfter

    /**
     * Creates an [AccountClient] bound to the given Basecamp account.
     *
     * The returned client shares this parent's HTTP transport, token provider,
     * and hooks. Creating multiple AccountClients is lightweight.
     *
     * @param accountId Numeric account ID (found in your Basecamp URL).
     */
    fun forAccount(accountId: String): AccountClient {
        require(accountId.isNotBlank()) { "Account ID must not be blank" }
        require(accountId.all { it.isDigit() }) { "Account ID must be numeric, got: $accountId" }
        return AccountClient(this, accountId)
    }

    /**
     * Shuts down the underlying HTTP client, if the SDK created it.
     * If a caller-provided [HttpClient] was passed to the builder, the SDK
     * does not close it — the caller retains ownership.
     */
    fun close() {
        if (ownsHttpClient) {
            httpClient.httpClient.close()
        }
        if (downloadClientDelegate.isInitialized()) {
            val (engineOwner, hop2) = downloadClientDelegate.value
            hop2.close()
            engineOwner.close()
        }
    }

    /**
     * The platform's default engine, held by a client that sends nothing and
     * closes it, and hop 2's client on that engine. Built in that order so hop
     * 2's client sees the engine's capabilities before deciding on HttpTimeout
     * (SPEC §14 "Hop Transports"), as on a caller's engine.
     */
    private val downloadClientDelegate = lazy {
        // A usage error, never the transport failure hop 2's own try would
        // make of it (retryable, naming nothing): no retry finds an engine.
        if (!defaultEngineAvailable()) throw BasecampException.Usage(NO_ENGINE_DOWNLOAD_MESSAGE)
        val engineOwner = HttpClient()
        engineOwner to storageHopClient(engineOwner.engine, installedTimeoutMillis)
    }

    /**
     * The bare transport for a download's hop 2 under an app executor (SPEC
     * §13 "Downloads", §14): the signed URL is fetched by the SDK itself,
     * unauthenticated, never redirected, never through the executor. Built on
     * first use with the platform's default engine, closed by [close]; with
     * none, [BasecampException.Usage] carrying [NO_ENGINE_DOWNLOAD_MESSAGE].
     */
    internal val downloadClient: HttpClient get() = downloadClientDelegate.value.second

    /**
     * Whether a stream body's [RequestBody.onProgress] fires on this client:
     * always on the SDK's own stack, and under an app executor only when the
     * executor declares [RequestExecutor.supportsUploadProgress].
     */
    val supportsUploadProgress: Boolean get() = executor?.supportsUploadProgress ?: true

    /** Whether [downloadClient] has been built: under an app executor, only by a download's hop 2. */
    internal val downloadClientBuilt: Boolean get() = downloadClientDelegate.isInitialized()

    /**
     * Reads with the cached value first, then the fresh one (SPEC.md §13
     * "Reactive Reads"): a cold [Flow] that, when the client has an app
     * executor, runs [read] once under [CachePolicy.CacheOnly] (the executor
     * sees the policy in the options and `Cache-Control: only-if-cached`) and
     * emits what it returns ([ObservedSource.Cache]); then runs it under
     * [CachePolicy.NetworkOnly] (`Cache-Control: no-cache`: to the origin,
     * the answer stored for the next cache pass) and emits that
     * ([ObservedSource.Network]), with [Observed.notModified] true when every
     * GET of that pass came back 2xx with [ExecutorResponse.notModified] set
     * (SPEC §13 "Revalidated responses"). A cache
     * pass that fails (a cache miss, anything else) emits nothing; a network
     * pass that fails ends the flow with its error, after any cache emission.
     *
     * With no app executor there is no cache pass: nothing local can answer,
     * and an `only-if-cached` sent to the origin could come back fresh and be
     * labelled cache. One emission, then.
     *
     * [read] is any read — a generated operation, a page read, a composite —
     * given the options to pass on: [options] with the policy replaced. It must
     * pass them to every call it makes: a read that drops them sends its cache
     * pass over the network, so don't observe one.
     *
     * ```kotlin
     * client.observe { options -> account.projects.list(requestOptions = options) }
     *     .collect { show(it.value) }
     * ```
     *
     * Cancelling the collector cancels the request in flight.
     */
    fun <T> observe(
        options: RequestOptions = RequestOptions.Default,
        read: suspend (RequestOptions) -> T,
    ): Flow<Observed<T>> = flow {
        if (executor != null) {
            val cached: Observed<T>? = try {
                Observed(read(options.with(CachePolicy.Key, CachePolicy.CacheOnly)), ObservedSource.Cache)
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                null
            }
            if (cached != null) emit(cached)
        }
        // networkOnly, not default (SPEC §13 step 2): the pass exists for the
        // origin's answer, stored for the next observe's cache pass.
        val recorder = ObserveRecorder()
        // runCatching inside: a failure crossing withContext can come back as a
        // stack-trace-recovered copy, and the flow ends with the read's own
        // instance (an app executor's error included, SPEC §13).
        val fresh = withContext(recorder) { runCatching { read(options.with(CachePolicy.Key, CachePolicy.NetworkOnly)) } }
            .getOrThrow()
        emit(Observed(fresh, ObservedSource.Network, recorder.notModified))
    }

    /**
     * [observe] for a paginated list read one page at a time (SPEC.md §13
     * "Reactive Reads", observePages): [readPage] is a page sibling (§8) given
     * a continuation (null for the first page) and the options to pass on.
     *
     * When the client has an app executor, a cache pass reads the first page
     * under [CachePolicy.CacheOnly]. It reads on only while the pages prove
     * they came from one read (SPEC §13 "Page walks"): if the first page's
     * [ExecutorResponse.walkTag] is `W/1`, it reads each next page from its
     * continuation and keeps page k only if its tag is `W/k`, stopping before
     * the first page that misses, fails or carries another tag (or none). A
     * first page with no tag is emitted alone. If the first page hit, it
     * emits the kept pages ([ObservedSource.Cache], [ObservedPages.complete]
     * when the last kept page had no next page), so a cache emission never
     * joins two reads' pages, nor calls such a join complete.
     *
     * Then a network pass walks from the first page under
     * [CachePolicy.NetworkOnly] as one page walk: page k's request carries
     * [PageWalk] (a fresh id, page k) under [PageWalk.Key], and an executor
     * that implements [PageWalkStaging] is told when the walk begins and ends
     * (committed before the network emission; abandoned on a failure or
     * cancellation). It emits every page ([ObservedSource.Network],
     * [ObservedPages.complete] when the last page read had no next page, so
     * not when `maxPages` stopped it; [ObservedPages.notModified] when every
     * page's request was a revalidation, by [observe]'s rule, and the cache
     * emission held as many pages). A failure there ends the flow with its
     * error, after any cache emission. With no app executor there is only the
     * network pass, and no walk. Each pass reads at most the client's
     * `maxPages` pages.
     *
     * ```kotlin
     * client.observePages { continuation, options ->
     *     account.projects.listPage(continuation = continuation, requestOptions = options)
     * }.collect { show(it.pages.flatMap { page -> page.items }) }
     * ```
     *
     * Cancelling the collector cancels the read in flight.
     */
    fun <T> observePages(
        options: RequestOptions = RequestOptions.Default,
        readPage: suspend (continuation: String?, options: RequestOptions) -> Page<T>,
    ): Flow<ObservedPages<T>> = flow {
        // The walk is the SDK's alone: no caller's slot rides into either pass.
        val base = options.withWalk(null)
        var cachedPages = 0
        if (executor != null) {
            val cacheOnly = base.with(CachePolicy.Key, CachePolicy.CacheOnly)
            // One cache-only page read and the walk tag its GET came back with.
            suspend fun cachedPage(continuation: String?): Pair<Page<T>, String?>? = try {
                val tags = WalkTagRecorder()
                withContext(tags) { runCatching { readPage(continuation, cacheOnly) } }.getOrThrow() to tags.tag
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                null
            }
            val first = cachedPage(null)
            if (first != null) {
                val kept = mutableListOf(first.first)
                val walkId = PageWalk.firstPageWalkId(first.second)
                // Untagged, nothing proves a second page came from the same read.
                if (walkId != null) {
                    while (kept.size < config.maxPages) {
                        val continuation = kept.last().next ?: break
                        val (page, tag) = cachedPage(continuation) ?: break
                        if (tag != PageWalk(walkId, kept.size + 1).tag) break
                        kept.add(page)
                    }
                }
                cachedPages = kept.size
                emit(ObservedPages(kept.toList(), ObservedSource.Cache, complete = kept.last().next == null))
            }
        }
        val networkOnly = base.with(CachePolicy.Key, CachePolicy.NetworkOnly)
        val recorder = ObserveRecorder()
        // A page walk only where something stores (SPEC §13 "Page walks").
        val walkId = if (executor != null) PageWalk.newId() else null
        // runCatching inside, as in observe: the walk's own failure instance.
        val pages = withContext(recorder) {
            runCatching {
                stagedWalk(executor as? PageWalkStaging, walkId ?: "") {
                    val walked = mutableListOf<Page<T>>()
                    var continuation: String? = null
                    while (walked.size < config.maxPages && (walked.isEmpty() || continuation != null)) {
                        val pageOptions = networkOnly.withWalk(walkId?.let { PageWalk(it, walked.size + 1) })
                        val page = readPage(continuation, pageOptions)
                        walked.add(page)
                        continuation = page.next
                    }
                    walked.toList()
                }
            }
        }.getOrThrow()
        emit(
            ObservedPages(
                pages, ObservedSource.Network,
                complete = pages.last().next == null,
                notModified = recorder.notModified && cachedPages == pages.size,
            ),
        )
    }
}

/**
 * Account-scoped client for the Basecamp API.
 *
 * All service accessors are available as properties. Services are lazily
 * initialized and cached for the lifetime of this client.
 *
 * ```kotlin
 * val account = client.forAccount("12345")
 * val projects = account.projects.list()
 * val todo = account.todos.get(todoId = 456)
 * ```
 *
 * **Extensibility**: External modules can add services via Kotlin extension
 * properties using the [service] function:
 * ```kotlin
 * val AccountClient.customService: CustomService
 *     get() = service("custom") { CustomService(this) }
 * ```
 */
class AccountClient internal constructor(
    val parent: BasecampClient,
    val accountId: String,
) {
    @PublishedApi
    internal val serviceCache: MutableMap<String, Any> = createServiceCache()

    internal val httpClient: BasecampHttpClient get() = parent.httpClient

    /**
     * Gets or creates a cached service instance.
     *
     * This is the extension point for external modules to add services
     * without subclassing AccountClient.
     */
    inline fun <reified T : Any> service(key: String, crossinline factory: () -> T): T =
        @Suppress("UNCHECKED_CAST")
        (serviceCache.getOrPut(key) { factory() } as T)

    /**
     * Resolves a Basecamp URL from outside the program (a deep link, a push
     * notification's target, an `app_url`) to the modeled read it addresses,
     * offline, by SPEC.md §25: a [ResolvedUrl.Resource] naming the
     * [ResourceKind] and the read's ids, or why it addresses none. It sends
     * nothing and never guesses from a path's shape.
     *
     * URLs on the base URL's origin resolve, and on every origin of its family
     * (all four production hosts, `3.basecampapi.com`, `api.basecamp.com`,
     * `3.basecamp.com` and `app.basecamp.com`, for a client on any of them over https on the default port).
     * So do the client's [BasecampConfig.webOrigins], which is where a staging
     * or local bc3's app origin belongs. [origins] adds others for this call,
     * each a scheme and authority with no path, https unless its host may use
     * plain http under this client's configuration.
     *
     * A resolved account id is bc3's path spelling, zero-padded to seven
     * digits; a URL for this account resolves however this client's id was
     * written, but reads go to the path this client was built with, so build
     * it with the padded id (`forAccount("0001234")`, not `"1234"`).
     *
     * @throws BasecampException.Usage for a malformed [origins] entry, before
     *   [url] is read. Every outcome for [url] itself is a value.
     */
    @JvmOverloads
    fun resolveUrl(url: String, origins: List<String> = emptyList()): ResolvedUrl =
        resolveBasecampUrl(
            url, origins, parent.config.baseUrl, accountId, parent.config.normalizedDevelopmentHttpHosts, parent.config.acceptedWebOrigins,
        )
}
