package com.basecamp.sdk

import com.basecamp.sdk.http.BasecampHttpClient
import com.basecamp.sdk.services.CampfireIndex
import io.ktor.client.*
import io.ktor.client.engine.*
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.api.Send
import io.ktor.client.plugins.api.createClientPlugin
import io.ktor.http.*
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
 *     enableCache = true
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
     * Turn on the response cache (SPEC.md §17) with an [InMemoryCache].
     * Setting [cache] as well uses that store instead.
     */
    var enableCache: Boolean = false

    /**
     * The response store (SPEC.md §17): [InMemoryCache], [FileCache] on the
     * JVM, or the app's own [ResponseCache]. Null (the default) keeps none,
     * unless [enableCache] is set.
     */
    var cache: ResponseCache? = null

    /**
     * The partition this client's cache entries live in: a user id, an
     * account-and-user pair. Required with a persistent store, so entries
     * survive token refresh and one identity can be cleared by name. Null
     * derives the partition from the credential each request is signed with.
     * Must be non-empty and must not begin with `credential:`.
     */
    var cacheIdentity: String? = null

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

    /** Request timeout. Use [Duration.INFINITE] to disable. */
    var timeout: Duration = BasecampConfig.DEFAULT_TIMEOUT

    /** Observability hooks. */
    var hooks: BasecampHooks = NoopHooks

    /** Custom Ktor [HttpClientEngine] (e.g., for testing with MockEngine). */
    var engine: HttpClientEngine? = null

    /** Pre-configured Ktor [HttpClient] to use instead of creating one internally. */
    var httpClient: HttpClient? = null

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

        val resolvedAuth = authStrategy
            ?: tokenProvider?.let { BearerAuth(it) }
            ?: throw IllegalArgumentException(
                "Authentication must be configured. Use accessToken(\"token\") or auth(strategy)."
            )

        require(maxRetries >= 0) {
            "maxRetries must be >= 0, got: $maxRetries"
        }

        val resolvedCache = cache ?: if (enableCache) InMemoryCache() else null
        cacheIdentity?.let { identity ->
            if (identity.isEmpty() || identity.startsWith(CREDENTIAL_PARTITION_PREFIX)) {
                throw BasecampException.Usage(
                    "cacheIdentity must be non-empty and must not begin with \"$CREDENTIAL_PARTITION_PREFIX\""
                )
            }
        }
        if (resolvedCache?.persistent == true && cacheIdentity == null) {
            throw BasecampException.Usage(
                "A persistent cache needs a cacheIdentity, so its entries survive token refresh " +
                    "and can be cleared for one identity"
            )
        }

        val config = BasecampConfig(
            baseUrl = baseUrl,
            userAgent = userAgent,
            enableCache = enableCache,
            enableRetry = enableRetry,
            timeout = timeout,
            maxRetries = maxRetries,
            maxPages = maxPages,
            cache = resolvedCache,
            cacheIdentity = cacheIdentity,
        )

        // Validate HTTPS (allow localhost for testing)
        if (!isLocalhost(baseUrl)) {
            val parsed = Url(baseUrl)
            require(parsed.protocol == URLProtocol.HTTPS) {
                "Base URL must use HTTPS: $baseUrl"
            }
        }

        return BasecampClient(resolvedAuth, config, hooks, engine, httpClient)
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
 * Thread-safe after construction.
 */
class BasecampClient internal constructor(
    internal val authStrategy: AuthStrategy,
    internal val config: BasecampConfig,
    internal val hooks: BasecampHooks,
    engine: HttpClientEngine?,
    externalHttpClient: HttpClient?,
) {
    /** Whether the SDK created (and therefore owns) the underlying HttpClient. */
    private val ownsHttpClient = externalHttpClient == null

    // NO `isLenient` here, deliberately (#598). It relaxes RFC-4627 far enough
    // that a JSON number or boolean is read into a declared String:
    // `"description": 42` decoded to "42", and the merge-safe composites then
    // PUT that fabricated value back to a full-replace endpoint on a call that
    // never mentioned the field. The coercion happened inside the decoder, so a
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

    internal val httpClient: BasecampHttpClient = BasecampHttpClient(
        httpClient = externalHttpClient ?: if (engine != null) {
            HttpClient(engine) { configureClient() }
        } else {
            HttpClient { configureClient() }
        },
        authStrategy = authStrategy,
        config = config,
        hooks = hooks,
        json = json,
        requestTimeoutMillis = if (externalHttpClient == null) installedTimeoutMillis else null,
    )

    /**
     * The chat-line Campfire discovery caches (SPEC.md §18 composite; see
     * [com.basecamp.sdk.services.RecordingsService.summarize]).
     *
     * It lives here rather than on an [AccountClient] because [forAccount] hands
     * out a fresh account client per call, so a cache held there would never
     * outlive one `summarize`. This client is bound to one credential, and every
     * key carries the account id, so entries are never shared across
     * authorization contexts.
     */
    internal val campfireIndex: CampfireIndex by lazy { CampfireIndex() }

    /** The HttpTimeout budget [configureClient] installs, if any. */
    private val installedTimeoutMillis: Long?
        get() = config.timeout.takeIf { it.isFinite() }?.inWholeMilliseconds

    private fun HttpClientConfig<*>.configureClient() {
        expectSuccess = false
        // SPEC §13 "Never across an origin": Ktor's HttpRedirect drops
        // Authorization on a cross-origin hop but copies every other header,
        // so a caller's request-option headers would follow a redirect to
        // another origin. On the client the SDK builds, this runs inside the
        // redirect loop (installed after HttpRedirect, so on every hop) and
        // strips them there. An injected HttpClient's redirect policy is the
        // app's; the SDK installs nothing on it.
        val apiBaseUrl = config.baseUrl
        install(createClientPlugin("BasecampRequestOptionsOrigin") {
            on(Send) { request ->
                request.attributes.getOrNull(RequestOptions.Key)?.stripHeadersOffOrigin(request, apiBaseUrl)
                proceed(request)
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
        httpClient.closeReplay()
        if (ownsHttpClient) {
            httpClient.httpClient.close()
        }
    }

    /**
     * Reads with the cached value first, then the fresh one (SPEC.md §17
     * "Reactive Reads"): a cold [Flow] that, when the client has a store,
     * runs [read] once under [CachePolicy.CacheOnly] and emits what it
     * returns ([ObservedSource.Cache]); then runs it under
     * [CachePolicy.Default] and emits that ([ObservedSource.Network]), with
     * [Observed.notModified] true when every request it made was answered 304
     * from the store. A cache pass that fails (nothing stored, a corrupt
     * entry) emits nothing; a network pass that fails ends the flow with its
     * error, after any cache emission.
     *
     * [read] is any read — a generated operation, a page read — given the
     * options to pass on: [options] with the policy replaced. It must pass
     * them to every call it makes: a read that drops them (a composite taking
     * no request options, such as `recordings.summarize`) sends its cache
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
        if (httpClient.cache != null) {
            val cached: Observed<T>? = try {
                Observed(read(options.with(CachePolicy.Key, CachePolicy.CacheOnly)), ObservedSource.Cache)
            } catch (e: CancellationException) {
                throw e
            } catch (_: Exception) {
                null
            }
            if (cached != null) emit(cached)
        }
        val recorder = ObserveRecorder()
        val fresh = withContext(recorder) { read(options.with(CachePolicy.Key, CachePolicy.Default)) }
        emit(Observed(fresh, ObservedSource.Network, recorder.notModified))
    }

    /**
     * Forgets this client's cached entries: its [BasecampClientBuilder.cacheIdentity]'s
     * partition, or the one its current credential derives. Other identities'
     * entries in a shared store stay; the store's own [ResponseCache.clear]
     * and [ResponseCache.clearAll] reach them.
     */
    suspend fun clearCache() {
        httpClient.clearCache()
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

}
