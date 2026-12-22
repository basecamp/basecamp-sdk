package com.basecamp.sdk.services

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.CREDENTIAL_RESPONSE_OPERATIONS
import com.basecamp.sdk.http.BasecampHttpClient
import com.basecamp.sdk.http.currentTimeMillis
import com.basecamp.sdk.http.millisToDuration
import io.ktor.client.statement.*
import io.ktor.http.*
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.withContext
import kotlin.coroutines.AbstractCoroutineContextElement
import kotlin.coroutines.CoroutineContext
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlin.coroutines.cancellation.CancellationException

/**
 * Abstract base class for all Basecamp API services.
 *
 * Provides shared functionality for making API requests, handling errors,
 * and integrating with the hooks system. Generated service classes extend this.
 *
 * The example below shows the shape the GENERATOR emits. Wire methods are never
 * written by hand (see AGENTS.md — paths and verbs come from the generator; the
 * only sanctioned hand-written methods are SPEC §18 composites over generated
 * wire methods):
 *
 * ```kotlin
 * // Generator output (illustrative):
 * class TodosService(client: AccountClient) : BaseService(client) {
 *     suspend fun list(todolistId: Long): ListResult<Todo> =
 *         requestPaginated(
 *             OperationInfo("Todos", "ListTodos", "todo", false, resourceId = todolistId),
 *             null,
 *             { httpGet("/todolists/$todolistId/todos.json") },
 *         ) { body -> json.decodeFromString<List<Todo>>(body) }
 * }
 * ```
 */
abstract class BaseService(
    private val accountClient: AccountClient,
) {
    private val http: BasecampHttpClient get() = accountClient.httpClient
    private val hooks: BasecampHooks get() = accountClient.parent.hooks
    protected val json: Json get() = http.json

    /** Maximum pages to follow as a safety cap against infinite loops. */
    private val maxPages: Int get() = accountClient.parent.config.maxPages

    /**
     * Builds the full API URL for a path relative to the account.
     * E.g., "/projects.json" -> "https://3.basecampapi.com/{accountId}/projects.json"
     */
    protected fun accountUrl(path: String): String {
        if (path.startsWith("http://", ignoreCase = true) || path.startsWith("https://", ignoreCase = true)) {
            // Absolute URL: require same-origin so we never build a request that
            // would attach the bearer token to a foreign host. Development HTTP
            // hosts are deliberately not in this carve-out: a listed host is
            // exempt from HTTPS only, so it passes here only as the base origin.
            if (!isLocalhost(path) && !isSameOrigin(path, accountClient.parent.config.baseUrl)) {
                throw BasecampException.Usage(
                    "Refusing to build a request URL for a different origin than base URL: " +
                        BasecampException.truncateMessage(path)
                )
            }
            return path
        }
        val base = accountClient.parent.config.baseUrl.trimEnd('/')
        val accountId = accountClient.accountId
        val normalizedPath = if (path.startsWith("/")) path else "/$path"
        return "$base/$accountId$normalizedPath"
    }

    protected fun pathSegment(value: String): String = value.encodeURLPathPart()

    /**
     * The URL a generated `…ByLink` method sends to: [link] validated against this
     * client's base URL and account (SPEC.md §24 "Link Validation"), or a
     * [BasecampException.Usage]. Generated siblings call it first, before their
     * OperationInfo exists, so a refused link fires no hook and sends nothing.
     */
    protected fun linkTarget(link: String, kind: String, pathSuffix: String): String {
        val config = accountClient.parent.config
        return validateLink(
            link, kind, pathSuffix, config.baseUrl, accountClient.accountId,
            webOrigins = config.acceptedWebOrigins,
            devHosts = config.normalizedDevelopmentHttpHosts,
        )
    }

    /**
     * Builds a query string from key-value pairs, URL-encoding values.
     * Null values are omitted. Returns "" if no params, or "?k1=v1&k2=v2".
     */
    protected fun buildQueryString(vararg params: Pair<String, Any?>): String {
        val parts = params.flatMap { (key, value) ->
            val encodedKey = key.encodeURLParameter()
            when (value) {
                null -> emptyList()
                // Array wire names arrive as an Iterable keyed by the raw
                // bracketed name (e.g. "bucket_ids[]"); expand into one
                // repeated `key=elem` pair per element rather than stringifying
                // the whole list. The key is encoded (`[]` → `%5B%5D`).
                is Iterable<*> -> value.filterNotNull()
                    .map { "$encodedKey=${it.toString().encodeURLParameter()}" }
                else -> listOf("$encodedKey=${value.toString().encodeURLParameter()}")
            }
        }
        return if (parts.isEmpty()) "" else "?" + parts.joinToString("&")
    }

    /**
     * Executes a GET request for the given account-relative path.
     *
     * Like every `http*` helper, it sends the [RequestOptions] of the operation
     * entry point it runs under (see [callWithRequestOptions]).
     */
    protected suspend fun httpGet(path: String, operationName: String? = null): HttpResponse =
        http.requestWithRetry(HttpMethod.Get, accountUrl(path), operationName = operationName, requestOptions = currentRequestOptions(), operation = currentOperation())

    /**
     * Executes a POST request with a JSON body.
     */
    protected suspend fun httpPost(path: String, body: String? = null, operationName: String? = null): HttpResponse =
        http.requestWithRetry(HttpMethod.Post, accountUrl(path), body, operationName = operationName, requestOptions = currentRequestOptions(), operation = currentOperation())

    /**
     * Executes a PUT request with a JSON body.
     */
    protected suspend fun httpPut(path: String, body: String? = null, operationName: String? = null): HttpResponse =
        http.requestWithRetry(HttpMethod.Put, accountUrl(path), body, operationName = operationName, requestOptions = currentRequestOptions(), operation = currentOperation())

    /**
     * Executes a DELETE request.
     */
    protected suspend fun httpDelete(path: String, operationName: String? = null): HttpResponse =
        http.requestWithRetry(HttpMethod.Delete, accountUrl(path), operationName = operationName, requestOptions = currentRequestOptions(), operation = currentOperation())

    /**
     * Executes a POST request with binary body data.
     */
    protected suspend fun httpPostBinary(path: String, data: ByteArray, contentType: String): HttpResponse =
        httpPostBinary(path, data, contentType, operationName = null)

    /**
     * Executes a POST request with binary body data for [operationName], which
     * names the operation for its retry policy and its `Idempotency-Key`
     * (SPEC §13 "Idempotency Keys").
     */
    protected suspend fun httpPostBinary(path: String, data: ByteArray, contentType: String, operationName: String?): HttpResponse =
        http.requestBinaryWithRetry(HttpMethod.Post, accountUrl(path), data, contentType, operationName = operationName, requestOptions = currentRequestOptions(), operation = currentOperation())

    /**
     * Executes a POST request with a [RequestBody] — a file or stream sent as
     * it is read, never held in memory — and its upload progress.
     */
    protected suspend fun httpPostBody(path: String, body: RequestBody, operationName: String? = null): HttpResponse =
        http.requestBodyWithRetry(HttpMethod.Post, accountUrl(path), body, operationName, currentRequestOptions(), currentOperation())

    /**
     * Executes a PUT request with binary body data.
     */
    protected suspend fun httpPutBinary(path: String, data: ByteArray, contentType: String, operationName: String? = null): HttpResponse =
        http.requestBinaryWithRetry(HttpMethod.Put, accountUrl(path), data, contentType, operationName = operationName, requestOptions = currentRequestOptions(), operation = currentOperation())

    /**
     * Executes a PUT request with a [RequestBody] — a file or stream sent as it
     * is read, reopened for each attempt — and its upload progress.
     */
    protected suspend fun httpPutBody(path: String, body: RequestBody, operationName: String? = null): HttpResponse =
        http.requestBodyWithRetry(HttpMethod.Put, accountUrl(path), body, operationName, currentRequestOptions(), currentOperation())

    /**
     * Builds an operation's request without sending it (SPEC §13 "Prepared
     * Requests"): the URL from the same account route every `http*` helper
     * uses, the request's headers, and the credential the client's auth
     * strategy sets now. The generated `prepare*` methods call it; nothing
     * here is sent, so no hook fires and nothing retries.
     *
     * A `configure` option is refused: it mutates a native request the SDK
     * never builds here.
     */
    protected suspend fun <T> prepare(
        info: OperationInfo,
        requestOptions: RequestOptions,
        method: String,
        path: String,
        body: RequestBody?,
        decode: (String) -> T,
    ): PreparedRequest<T> {
        requestOptions.validate()
        com.basecamp.sdk.refuseConfigureOnPrepared(requestOptions)
        return http.prepare(info, HttpMethod.parse(method), accountUrl(path), body, requestOptions.withWalk(null), decode)
    }

    /**
     * Executes a PUT request with multipart/form-data body.
     * Builds the MIME multipart envelope with proper header sanitization.
     */
    protected suspend fun httpPutMultipart(
        path: String,
        fieldName: String,
        data: ByteArray,
        filename: String,
        contentType: String,
        operationName: String? = null,
    ): HttpResponse {
        val safeFieldName = fieldName.replace("\r", "").replace("\n", "").replace("\"", "\\\"")
        val safeFilename = filename.replace("\r", "").replace("\n", "").replace("\"", "\\\"")
        val safeContentType = contentType.replace("\r", "").replace("\n", "")
        val boundary = "----BasecampSDK${com.basecamp.sdk.http.currentTimeMillis()}"
        val preamble = buildString {
            append("--$boundary\r\n")
            append("Content-Disposition: form-data; name=\"$safeFieldName\"; filename=\"$safeFilename\"\r\n")
            append("Content-Type: $safeContentType\r\n")
            append("\r\n")
        }
        val epilogue = "\r\n--$boundary--\r\n"

        val preambleBytes = preamble.encodeToByteArray()
        val epilogueBytes = epilogue.encodeToByteArray()
        val body = ByteArray(preambleBytes.size + data.size + epilogueBytes.size)
        preambleBytes.copyInto(body, 0)
        data.copyInto(body, preambleBytes.size)
        epilogueBytes.copyInto(body, preambleBytes.size + data.size)

        return http.requestBinaryWithRetry(
            HttpMethod.Put,
            accountUrl(path),
            body,
            "multipart/form-data; boundary=$boundary",
            operationName = operationName,
            requestOptions = currentRequestOptions(),
            operation = currentOperation(),
        )
    }

    /**
     * Carries an entry point's [RequestOptions] to the `http*` helper its
     * `fn` lambda calls. A coroutine-context element rather than a parameter
     * so the generated `fn` lambdas stay as they are: an operation threads its
     * options by passing them to its entry point, once. Set around `fn` only,
     * by [callWithRequestOptions], which sets even the default over an
     * enclosing element, so no call can read another call's options.
     */
    private class RequestOptionsElement(val options: RequestOptions, val operation: OperationInfo?) :
        AbstractCoroutineContextElement(RequestOptionsElement) {
        companion object : CoroutineContext.Key<RequestOptionsElement>
    }

    private suspend fun currentRequestOptions(): RequestOptions =
        currentCoroutineContext()[RequestOptionsElement]?.options ?: RequestOptions.Default

    /** The operation the running entry point describes; an app executor receives it (SPEC §13). */
    private suspend fun currentOperation(): OperationInfo? =
        currentCoroutineContext()[RequestOptionsElement]?.operation

    private val hasAppExecutor: Boolean get() = accountClient.parent.executor != null

    /**
     * Validates [requestOptions] once, up front — a refused header is a usage
     * error before any request is sent (SPEC §13) — then runs the entry
     * point's first request with them. Follow-up pages pass the same options
     * to the transport directly.
     */
    private suspend fun callWithRequestOptions(
        callerOptions: RequestOptions,
        info: OperationInfo?,
        fn: suspend () -> HttpResponse,
        /** Whether this is a page of a walk, whose page-walk slot it keeps (SPEC §13 "Page walks"); every other read drops it. */
        walkPage: Boolean = false,
    ): HttpResponse {
        val requestOptions = if (walkPage) callerOptions else callerOptions.withWalk(null)
        requestOptions.validate()
        // configure mutates the default stack's native request, which an app
        // executor never builds: refused before execute (SPEC §13).
        if (hasAppExecutor && requestOptions.configure != null) {
            throw BasecampException.Usage(
                "Request options configure is not supported with an app request executor; " +
                    "the executor receives the whole request and the call's options instead"
            )
        }
        // The default call runs exactly as it did before request options
        // existed — no extra coroutine scope, so an exception reaches the
        // caller as the same instance — unless an enclosing element would
        // otherwise be read; then the empty options are set over it. Under an
        // app executor the element always carries the operation, which every
        // ExecutorRequest names.
        return if (!hasAppExecutor && requestOptions.isEmpty && currentCoroutineContext()[RequestOptionsElement] == null) {
            fn()
        } else {
            // runCatching inside: an exception crossing withContext's boundary
            // can be replaced by a stack-trace-recovered copy, and an app
            // executor's own error reaches the caller as its instance (SPEC §13).
            withContext(RequestOptionsElement(requestOptions, info)) { runCatching { fn() } }.getOrThrow()
        }
    }

    /**
     * Executes an API request with error handling and hooks integration.
     *
     * @param info Operation metadata for hooks.
     * @param fn The suspend function that performs the actual HTTP call.
     * @param parse Deserializes the response body string into the result type.
     * @return The parsed response.
     */
    protected suspend fun <T> request(
        info: OperationInfo,
        fn: suspend () -> HttpResponse,
        parse: (String) -> T,
    ): T = request(info, RequestOptions.Default, fn, parse)

    /**
     * [request] carrying the caller's [RequestOptions] to every request
     * `fn` makes, each retry attempt included.
     */
    protected suspend fun <T> request(
        info: OperationInfo,
        requestOptions: RequestOptions,
        fn: suspend () -> HttpResponse,
        parse: (String) -> T,
    ): T {
        val startTime = currentTimeMillis()

        hooks.safeOnOperationStart(info)

        try {
            val response = callWithRequestOptions(requestOptions, info, fn)
            val duration = (currentTimeMillis() - startTime).millisToDuration()

            // The catch below reports the operation's end, once.
            if (!response.status.isSuccess()) throw errorFromResponse(response)

            // 204 No Content needs no special case. Every void operation the
            // generator emits parses with `{ Unit }`, which ignores the body and
            // so answers an empty one correctly — all 48 of them. The shortcut
            // this replaces returned `Unit as T` for ANY operation, so a
            // value-returning one that unexpectedly got a 204 reported no
            // failure at all: the unchecked cast hands back Unit wearing the
            // model's type, and the ClassCastException surfaces later, at
            // whatever site first uses the value — or never, if the caller
            // discards it. Letting the empty body reach the decoder makes it
            // what it is, where it happens: a malformed response.
            //
            // A keyed create's 2xx whose body fails is a lost answer (SPEC §13
            // "The key on an ambiguous failure"): the create may have happened,
            // so the error names the key its request carried. The attribute is
            // on a keyed create's request alone, never on the keyless resend.
            val result = try {
                val bodyText = response.bodyAsText()
                decodeOrApiError(info.operation) { parse(bodyText) }
            } catch (e: BasecampException) {
                if (e.idempotencyKey == null) {
                    e.idempotencyKey = response.request.attributes.getOrNull(BasecampHttpClient.SENT_IDEMPOTENCY_KEY)
                }
                throw e
            }
            hooks.safeOnOperationEnd(info, OperationResult(duration))
            return result
        } catch (e: BasecampException) {
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration, e))
            throw e
        } catch (e: Exception) {
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration, e))
            throw e
        }
    }

    /**
     * Executes a paginated API request, automatically following Link headers.
     *
     * Returns a [ListResult] with all items across pages, plus [ListMeta]
     * with `totalCount` and `truncated` information.
     *
     * @param info Operation metadata for hooks.
     * @param options Pagination control (maxItems).
     * @param fn The suspend function that performs the initial HTTP call.
     * @param parseItems Parses a page's response body into a list of items.
     */
    protected suspend fun <T> requestPaginated(
        info: OperationInfo,
        options: PaginationOptions? = null,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
    ): ListResult<T> = requestPaginated(info, options, RequestOptions.Default, fn, parseItems)

    /**
     * [requestPaginated] carrying the caller's [RequestOptions] to every
     * request the walk makes: the first page, each page after it, and each
     * retry attempt of any of them.
     */
    protected suspend fun <T> requestPaginated(
        info: OperationInfo,
        options: PaginationOptions?,
        requestOptions: RequestOptions,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
    ): ListResult<T> = asPageWalk(options, requestOptions) { pageOptions ->
        walkPaginated(info, options, pageOptions, fn, parseItems)
    }

    /**
     * Runs a paginated `list` as a page walk when it reads every page (SPEC.md
     * §13 "Page walks"): no page selected, no item cap, a policy other than
     * [CachePolicy.CacheOnly], under an app executor. Each page's request then
     * carries [PageWalk] (a fresh id, page k), and an executor that
     * implements [PageWalkStaging] is told when the walk begins and ends:
     * committed when the list returns, abandoned when it fails or is
     * cancelled. Any other `list` carries no walk. [walk] gets the options for
     * page k.
     */
    private suspend fun <R> asPageWalk(
        options: PaginationOptions?,
        requestOptions: RequestOptions,
        walk: suspend (pageOptions: (Int) -> RequestOptions) -> R,
    ): R {
        val reads = hasAppExecutor &&
            (options?.page ?: 0L) <= 0L &&
            (options?.maxItems ?: 0) <= 0 &&
            requestOptions[CachePolicy.Key] != CachePolicy.CacheOnly
        if (!reads) return walk { requestOptions.withWalk(null) }
        val walkId = PageWalk.newId()
        return stagedWalk(accountClient.parent.executor as? PageWalkStaging, walkId) {
            walk { page -> requestOptions.withWalk(PageWalk(walkId, page)) }
        }
    }

    private suspend fun <T> walkPaginated(
        info: OperationInfo,
        options: PaginationOptions?,
        pageOptions: (Int) -> RequestOptions,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
    ): ListResult<T> {
        val startTime = currentTimeMillis()
        val maxItems = options?.maxItems

        hooks.safeOnOperationStart(info)

        try {
            val response = callWithRequestOptions(pageOptions(1), info, fn, walkPage = true)

            // The catch below reports the operation's end, once.
            if (!response.status.isSuccess()) throw errorFromResponse(response)

            val bodyText = response.bodyAsText()
            val firstPageItems = decodeOrApiError(info.operation) { parseItems(bodyText) }
            val totalCount = parseTotalCount(response.headers.toMap())

            // A pinned page is the whole answer: return it without following
            // links. `truncated` still reports whether more items existed —
            // dropped by the cap, or reachable through the next link we
            // deliberately did not follow.
            if ((options?.page ?: 0L) > 0L) {
                val cap = maxItems?.takeIf { it > 0 && firstPageItems.size > it }
                val hasMore = cap != null || parseNextLink(response.headers["Link"]) != null
                val items = if (cap != null) firstPageItems.take(cap) else firstPageItems
                val duration = (currentTimeMillis() - startTime).millisToDuration()
                val result = ListResult(items, ListMeta(totalCount, hasMore))
                hooks.safeOnOperationEnd(info, OperationResult(duration))
                return result
            }

            // Check if maxItems is satisfied by the first page
            if (maxItems != null && maxItems > 0 && firstPageItems.size >= maxItems) {
                val hasMore = firstPageItems.size > maxItems
                    || parseNextLink(response.headers["Link"]) != null
                val duration = (currentTimeMillis() - startTime).millisToDuration()
                val result = ListResult(firstPageItems.take(maxItems), ListMeta(totalCount, hasMore))
                hooks.safeOnOperationEnd(info, OperationResult(duration))
                return result
            }

            // Follow pagination
            val allItems = firstPageItems.toMutableList()
            var currentResponse = response

            for (page in 1 until maxPages) {
                // Resolves the next link and refuses one off the origin (SSRF / token leakage).
                val nextUrl = nextPageUrl(currentResponse) ?: break
                currentResponse = fetchNextPage(info, nextUrl, pageOptions(page + 1))
                val pageItems = decodePage(info, currentResponse, parseItems).items
                allItems.addAll(pageItems)

                // Check maxItems cap
                if (maxItems != null && maxItems > 0 && allItems.size >= maxItems) {
                    val hasMore = allItems.size > maxItems
                        || parseNextLink(currentResponse.headers["Link"]) != null
                    val duration = (currentTimeMillis() - startTime).millisToDuration()
                    val result = ListResult(allItems.take(maxItems), ListMeta(totalCount, hasMore))
                    hooks.safeOnOperationEnd(info, OperationResult(duration))
                    return result
                }
            }

            val hasMore = parseNextLink(currentResponse.headers["Link"]) != null
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            val result = ListResult(allItems, ListMeta(totalCount, hasMore))
            hooks.safeOnOperationEnd(info, OperationResult(duration))
            return result
        } catch (e: BasecampException) {
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration, e))
            throw e
        } catch (e: Exception) {
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration, e))
            throw e
        }
    }

    /**
     * Executes a paginated request for wrapped responses, assembling the result
     * from the paginated items plus the first page's remaining wrapper members.
     *
     * [buildResult] runs **inside this primitive's decode isolation**, and that
     * is the whole point of its being a parameter rather than the caller's next
     * statement. A wrapped response is decoded in two halves — the items array
     * on every page, and the wrapper's other members off the first page — and
     * for as long as this function handed back the raw first page body, the
     * second half was decoded by generated code *after* the primitive returned,
     * so a malformed wrapper surfaced as whatever the generated accessors threw
     * rather than as SPEC §6's statusless `api_error` (#728). Threading the
     * lambda makes that isolation structural: there is no way to reach the
     * wrapper body without going through [decodeOrApiError], so a wrapped
     * operation added later inherits the guarantee instead of having to
     * remember it.
     *
     * @param info Operation metadata for hooks.
     * @param options Pagination control (maxItems).
     * @param fn The suspend function that performs the initial HTTP call.
     * @param parseItems Parses a page's response body into a list of items.
     * @param buildResult Decodes the first page's wrapper members and combines
     *   them with the accumulated items. Raise [SerializationException] for a
     *   member that is absent or wrong-typed; it is mapped like any other
     *   decode failure.
     * @return Whatever [buildResult] returns.
     */
    protected suspend fun <T, R> requestPaginatedWrapped(
        info: OperationInfo,
        options: PaginationOptions? = null,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
        buildResult: (String, ListResult<T>) -> R,
    ): R = requestPaginatedWrapped(info, options, RequestOptions.Default, fn, parseItems, buildResult)

    /**
     * [requestPaginatedWrapped] carrying the caller's [RequestOptions] to
     * every request the walk makes, as [requestPaginated] does.
     */
    protected suspend fun <T, R> requestPaginatedWrapped(
        info: OperationInfo,
        options: PaginationOptions?,
        requestOptions: RequestOptions,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
        buildResult: (String, ListResult<T>) -> R,
    ): R = asPageWalk(options, requestOptions) { pageOptions ->
        walkPaginatedWrapped(info, options, pageOptions, fn, parseItems, buildResult)
    }

    private suspend fun <T, R> walkPaginatedWrapped(
        info: OperationInfo,
        options: PaginationOptions?,
        pageOptions: (Int) -> RequestOptions,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
        buildResult: (String, ListResult<T>) -> R,
    ): R {
        val startTime = currentTimeMillis()
        val maxItems = options?.maxItems

        hooks.safeOnOperationStart(info)

        try {
            val response = callWithRequestOptions(pageOptions(1), info, fn, walkPage = true)

            // The catch below reports the operation's end, once.
            if (!response.status.isSuccess()) throw errorFromResponse(response)

            val firstPageBody = response.bodyAsText()
            val firstPageItems = decodeOrApiError(info.operation) { parseItems(firstPageBody) }
            val totalCount = parseTotalCount(response.headers.toMap())

            // A pinned page is the whole answer: return it without following
            // links. `truncated` still reports whether more items existed —
            // dropped by the cap, or reachable through the next link we
            // deliberately did not follow.
            if ((options?.page ?: 0L) > 0L) {
                val cap = maxItems?.takeIf { it > 0 && firstPageItems.size > it }
                val hasMore = cap != null || parseNextLink(response.headers["Link"]) != null
                val items = if (cap != null) firstPageItems.take(cap) else firstPageItems
                return finishWrapped(
                    info, startTime, firstPageBody,
                    ListResult(items, ListMeta(totalCount, hasMore)), buildResult,
                )
            }

            // Check if maxItems is satisfied by the first page
            if (maxItems != null && maxItems > 0 && firstPageItems.size >= maxItems) {
                val hasMore = firstPageItems.size > maxItems
                    || parseNextLink(response.headers["Link"]) != null
                return finishWrapped(
                    info, startTime, firstPageBody,
                    ListResult(firstPageItems.take(maxItems), ListMeta(totalCount, hasMore)), buildResult,
                )
            }

            // Follow pagination
            val allItems = firstPageItems.toMutableList()
            var currentResponse = response

            for (page in 1 until maxPages) {
                val nextUrl = nextPageUrl(currentResponse) ?: break
                currentResponse = fetchNextPage(info, nextUrl, pageOptions(page + 1))
                val pageItems = decodePage(info, currentResponse, parseItems).items
                allItems.addAll(pageItems)

                if (maxItems != null && maxItems > 0 && allItems.size >= maxItems) {
                    val hasMore = allItems.size > maxItems
                        || parseNextLink(currentResponse.headers["Link"]) != null
                    return finishWrapped(
                        info, startTime, firstPageBody,
                        ListResult(allItems.take(maxItems), ListMeta(totalCount, hasMore)), buildResult,
                    )
                }
            }

            val hasMore = parseNextLink(currentResponse.headers["Link"]) != null
            return finishWrapped(
                info, startTime, firstPageBody,
                ListResult(allItems, ListMeta(totalCount, hasMore)), buildResult,
            )
        } catch (e: BasecampException) {
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration, e))
            throw e
        } catch (e: Exception) {
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration, e))
            throw e
        }
    }

    /**
     * The single exit of [requestPaginatedWrapped]: decode the wrapper, then
     * report the operation as ended.
     *
     * Ordering is the reason this is a function rather than four repetitions.
     * The wrapper decode has to happen BEFORE `onOperationEnd` fires, or a
     * malformed wrapper would be reported to hooks as a success and then thrown
     * — which is exactly what happened while generated code did this decode
     * after the primitive had returned. Raising here instead leaves the throw
     * inside the caller's `try`, so the existing `catch` reports the operation
     * as failed, once, with the error.
     */
    private fun <T, R> finishWrapped(
        info: OperationInfo,
        startTime: Long,
        firstPageBody: String,
        items: ListResult<T>,
        buildResult: (String, ListResult<T>) -> R,
    ): R {
        val result = decodeOrApiError(info.operation) { buildResult(firstPageBody, items) }
        val duration = (currentTimeMillis() - startTime).millisToDuration()
        hooks.safeOnOperationEnd(info, OperationResult(duration))
        return result
    }

    /**
     * A page sibling's walk-required query argument (SPEC section 8, steps 1
     * and 2d): a continuation carries the query, so the argument is needed only
     * for the first page. Missing with no continuation, a [BasecampException.Usage]
     * before any request.
     */
    protected fun requireUnlessContinuation(continuation: String?, name: String, value: Any?) {
        if (value == null && continuation.isNullOrEmpty()) {
            throw BasecampException.Usage("$name is required unless a continuation is given")
        }
    }

    /**
     * Reads one page of a link-paginated operation: the primitive behind every
     * generated page sibling (SPEC section 8, "Single-Page Reads").
     *
     * Exactly one request is sent. With no [continuation] (null or empty) it is
     * [fn], the same first request the walking method sends; otherwise it is a
     * GET to the continuation, verbatim, after checking that it is an absolute
     * URL on the configured base URL's origin. Either way it runs through the
     * ordinary transport — the same auth, headers, retry policy and error
     * mapping — and [info] names the walking operation for hooks. The
     * caller's [requestOptions] go on that request as a walk puts them on
     * each of its pages, validated (and `configure` refused under an app
     * executor) before it is sent (SPEC section 13).
     *
     * The page's items are decoded by [parseItems], exactly as the walk decodes
     * each page, and [Page.next] comes from [nextPageUrl], the same resolution
     * and same-origin check the walk uses to follow `Link`, so the two cannot
     * disagree about what the next page is.
     */
    protected suspend fun <T> requestPage(
        info: OperationInfo,
        continuation: String?,
        path: String,
        requestOptions: RequestOptions,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
    ): Page<T> = requestPageWrapped(info, continuation, path, requestOptions, fn, parseItems) { _, page -> page }

    /**
     * [requestPage] for a wrapped operation: [buildResult] decodes this
     * response's wrapper members from its body and combines them with the
     * [Page], inside the same decode isolation [requestPaginatedWrapped] gives
     * its own `buildResult`.
     */
    protected suspend fun <T, R> requestPageWrapped(
        info: OperationInfo,
        continuation: String?,
        path: String,
        requestOptions: RequestOptions,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
        buildResult: (String, Page<T>) -> R,
    ): R {
        val startTime = currentTimeMillis()

        hooks.safeOnOperationStart(info)

        try {
            // The URL this read requests, before any redirect the transport
            // follows: the validated continuation, or the first-page URL, which
            // [fn] builds from the base URL (see [firstRequestOrigin]).
            val requestUrl = if (continuation.isNullOrEmpty()) firstRequestOrigin else checkedContinuation(continuation, path)
            val response = if (continuation.isNullOrEmpty()) {
                callWithRequestOptions(requestOptions, info, fn, walkPage = true)
            } else {
                callWithRequestOptions(requestOptions, info, { fetchNextPage(info, requestUrl, requestOptions) }, walkPage = true)
            }
            val decoded = decodePage(info, response, parseItems)
            val page = Page(
                items = decoded.items,
                next = nextPageUrl(response),
                totalCount = parsePageTotalCount(response.headers["X-Total-Count"]),
            )
            val result = decodeOrApiError(info.operation) { buildResult(decoded.body, page) }
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration))
            return result
        } catch (e: Exception) {
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration, e))
            throw e
        }
    }

    /**
     * A caller-held continuation, refused with a usage error unless it is an
     * absolute URL on the configured base URL's origin. It runs before any
     * request: a persisted continuation is input whoever can write the caller's
     * storage controls, and credentials must never follow it off that origin.
     * No localhost exemption, unlike [accountUrl]: the rule is the base URL's
     * origin, not "somewhere safe". Its path must also be the one [path], the
     * account-relative path of this call's first request, builds under the base
     * URL (SPEC section 8, step 2c), so a continuation saved from another list,
     * operation or account is not read as this one.
     */
    private fun checkedContinuation(continuation: String, path: String): String {
        if (parseAbsoluteUrl(continuation) == null) {
            throw BasecampException.Usage(
                "Page continuation is not an absolute URL: " + BasecampException.truncateMessage(continuation)
            )
        }
        if (!isSameOrigin(continuation, accountClient.parent.config.baseUrl)) {
            throw BasecampException.Usage(
                "Page continuation points to a different origin than base URL: " +
                    BasecampException.truncateMessage(continuation)
            )
        }
        val actual = Url(continuation).encodedPath
        val expected = Url(accountUrl(path)).encodedPath
        if (actual != expected) {
            throw BasecampException.Usage(
                "Page continuation is for another list: its path " +
                    BasecampException.truncateMessage(actual) + " is not this call's " + expected
            )
        }
        return continuation
    }

    /** A page's response body and the items decoded from it. */
    private class DecodedPage<T>(val body: String, val items: List<T>)

    /**
     * Maps a non-2xx page to its error, then decodes the page's items. Shared by
     * the walks' follow-up pages and the page read.
     */
    private suspend fun <T> decodePage(
        info: OperationInfo,
        response: HttpResponse,
        parseItems: (String) -> List<T>,
    ): DecodedPage<T> {
        if (!response.status.isSuccess()) {
            throw errorFromResponse(response)
        }
        val body = response.bodyAsText()
        return DecodedPage(body, decodeOrApiError(info.operation) { parseItems(body) })
    }

    /** GETs a page URL already validated by [nextPageUrl] or [checkedContinuation], under the call's options. */
    private suspend fun fetchNextPage(
        info: OperationInfo,
        url: String,
        requestOptions: RequestOptions = RequestOptions.Default,
    ): HttpResponse =
        http.requestWithRetry(HttpMethod.Get, url, operationName = info.operation, requestOptions = requestOptions, operation = info)

    /**
     * The origin of a walk's or page read's first request. Generated code
     * hands [httpGet] an account-relative path, which [accountUrl] places
     * under the configured base URL, so the first request is on the base URL's
     * origin; the response's own URL is not used, because after a redirect the
     * transport followed it names wherever the redirect went (SPEC section 8,
     * "Single-Page Reads", step 5).
     */
    private val firstRequestOrigin: String get() = accountClient.parent.config.baseUrl

    /**
     * Streaming paginated request that emits items as each page arrives.
     *
     * Unlike [requestPaginated] which eagerly loads all pages, this returns
     * a cold [Flow] that fetches pages lazily as the collector consumes items.
     * Useful for processing large datasets without loading everything into memory.
     *
     * No generated service currently emits a method on this primitive; it is
     * reserved for a future generated streaming surface. If the generator gains
     * one, its output would take this shape (wire methods are never written by
     * hand — see AGENTS.md):
     *
     * ```kotlin
     * // Generator output (illustrative):
     * fun listAsFlow(todolistId: Long): Flow<Todo> =
     *     requestPaginatedAsFlow(
     *         OperationInfo("Todos", "ListTodos", "todo", false, resourceId = todolistId),
     *         { httpGet("/todolists/$todolistId/todos.json") },
     *     ) { body -> json.decodeFromString<List<Todo>>(body) }
     *
     * // Collectors consume pages lazily:
     * service.listAsFlow(todolistId).collect { todo -> println(todo.content) }
     * ```
     *
     * @param info Operation metadata for hooks.
     * @param fn The suspend function that performs the initial HTTP call.
     * @param parseItems Parses a page's response body into a list of items.
     */
    protected fun <T> requestPaginatedAsFlow(
        info: OperationInfo,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
    ): Flow<T> = requestPaginatedAsFlow(info, RequestOptions.Default, fn, parseItems)

    /**
     * [requestPaginatedAsFlow] carrying the caller's [RequestOptions] to every
     * request the walk makes, as [requestPaginated] does: the first page, each
     * page after it, and each retry attempt.
     */
    protected fun <T> requestPaginatedAsFlow(
        info: OperationInfo,
        requestOptions: RequestOptions,
        fn: suspend () -> HttpResponse,
        parseItems: (String) -> List<T>,
    ): Flow<T> = flow {
        // Not a page walk: a collector may stop it anywhere (SPEC §13 "Page walks").
        val requestOptions = requestOptions.withWalk(null)
        val startTime = currentTimeMillis()
        hooks.safeOnOperationStart(info)

        try {
            var currentResponse = callWithRequestOptions(requestOptions, info, fn)

            if (!currentResponse.status.isSuccess()) {
                throw errorFromResponse(currentResponse)
            }

            val bodyText = currentResponse.bodyAsText()
            val firstPageItems = decodeOrApiError(info.operation) { parseItems(bodyText) }
            for (item in firstPageItems) emit(item)

            for (page in 1 until maxPages) {
                val nextUrl = nextPageUrl(currentResponse) ?: break
                currentResponse = fetchNextPage(info, nextUrl, requestOptions)
                val pageItems = decodePage(info, currentResponse, parseItems).items
                for (item in pageItems) emit(item)
            }

            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration))
        } catch (e: Exception) {
            val duration = (currentTimeMillis() - startTime).millisToDuration()
            hooks.safeOnOperationEnd(info, OperationResult(duration, e))
            throw e
        }
    }

    /**
     * Runs the response decoder — and nothing else — mapping a decode failure
     * into the SPEC §6 statusless `api_error` shape.
     *
     * Statusless because the request succeeded, so no HTTP status describes the
     * failure; non-retryable because re-requesting cannot repair a malformed
     * body. The decoder's own exception is kept as `cause`, so a caller that
     * wants its account of what was wrong still has it.
     *
     * **One mapped type, deliberately.** [SerializationException] is the type
     * kotlinx uses to say "this body is not what the model expects", and the
     * `cause` it becomes here is a contract other code reads: the §18
     * composites and the conformance runner both tell a decoder rejection from a
     * real `api_error` through [BasecampException.Api.decodeFailure], and read
     * the exception itself back out of it. [malformedBody] is one of the two
     * things that fill that slot; the §18 composites that re-render a decode
     * failure of their own are the other, as the KDoc on [malformedBody] says.
     * A second mapped type would be a second cause type they would
     * each have to learn, so anything that is a decode failure is made to speak
     * this one *where it is raised* instead — see
     * [com.basecamp.sdk.serialization.FlexibleLongSerializer], which reads an id
     * with a scan that returns a verdict rather than with a numeric conversion
     * that would raise a [NumberFormatException] for this catch to miss.
     *
     * Two classes stay unmapped on purpose: [NullPointerException] and
     * [IllegalArgumentException]. Catching either would swallow every `!!` and
     * every `require()` in reach, turning a programming error into a report
     * about the server's body. The wrapped-pagination generator used to emit
     * `["events"]!!.jsonArray`, whose failures those two names cover exactly,
     * and the repair was to stop emitting them — the emitted accessor now
     * raises [SerializationException] through
     * [com.basecamp.sdk.serialization.requiredMember] and
     * `decodeFromJsonElement`, so the failure arrives speaking the one mapped
     * type rather than asking this catch to learn two more (#728).
     *
     * **Wrap the decode expression, never the block.** Each primitive above runs
     * encode → URL build → auth → transport → status check → decode inside one
     * `try` whose `catch` maps nothing, which is why a malformed 2xx body used
     * to surface as a raw [SerializationException], indistinguishable from the
     * auth strategy throwing or the socket dropping. Only the decode call is
     * wrapped: the generated `fn` lambda serializes the *request* body
     * (`json.encodeToString(...)`) inside the same `try` and throws the very
     * same [SerializationException] type, so wrapping the block instead of the
     * expression would relabel a request-encoding fault as a malformed
     * response — the same conflation in a new shape.
     *
     * **Protected, not private**, because a SPEC §18 composite can have a decode
     * of its own: the two cloud-storage reads are modeled as raw documents, so
     * `RecordingsService.summarize` projects them from decoded JSON by hand. That
     * decode has to fail the way every generated read's does — a statusless
     * `api_error` carrying the decoder's refusal in [BasecampException.Api.decodeFailure]
     * — or the composite leaks a raw `SerializationException` through an error
     * contract that promises only [BasecampException], and the conformance
     * runner reads it as a fixture-body bug rather than an SDK failure.
     */
    protected fun <T> decodeOrApiError(operation: String, decode: () -> T): T =
        try {
            decode()
        } catch (e: SerializationException) {
            throw malformedBody(operation, e)
        }

    /**
     * The one place a decode failure is first rendered — and, through the
     * internal factory it calls, one of the two producers of
     * [BasecampException.Api.decodeFailure]; the §18 composites are the other,
     * restating this exception through the same factory. That slot is how the §18
     * composites and the conformance runner tell this exception from any other
     * `api_error` that happens to carry a [SerializationException] as its
     * `cause`, which an auth strategy's already-classified failure can (#730).
     */
    private fun malformedBody(operation: String, cause: SerializationException): BasecampException.Api {
        val failure = if (operation in CREDENTIAL_RESPONSE_OPERATIONS) {
            SerializationException(CREDENTIAL_BODY_WITHHELD)
        } else {
            withoutInputExcerpt(cause)
        }
        return BasecampException.Api.malformedBody(
            message = BasecampException.truncateMessage(
                "$operation returned a body that does not decode: ${failure.message}"
            ),
            decodeFailure = failure,
        )
    }

    /**
     * kotlinx's JSON decoder ends its messages with an excerpt of the body it
     * refused (`\nJSON input: …`), and this exception reaches the caller, its
     * cause chain and `onOperationEnd`. A body of an operation that carries a
     * credential never gets here: the decoder's own text quotes the values it
     * refuses (an overflowing Int is `Failed to parse int for input '…'`), so
     * [malformedBody] gives those operations ([CREDENTIAL_RESPONSE_OPERATIONS],
     * generated from the spec's credential-sensitive members) a fixed message
     * and no decoder text at all, as [com.basecamp.sdk.oauth] does for its
     * tokens. Every other body still carries what people wrote (names, emails,
     * message content), and an excerpt of it has no business in a log line, so
     * a failure carrying one is restated without it, and without the original
     * as its cause; the path and the reason stay. One without an excerpt, a
     * [kotlinx.serialization.MissingFieldException] among them, is kept as it
     * is, `missingFields` and all.
     */
    private fun withoutInputExcerpt(e: SerializationException): SerializationException {
        val message = e.message ?: return e
        val at = message.indexOf(JSON_INPUT_EXCERPT)
        return if (at < 0) e else SerializationException(message.substring(0, at))
    }

    /**
     * The next page of a walk (SPEC §8, §13 "What still happens"): the Link
     * header's next, resolved by RFC 3986 against the page's final URL (an
     * executor's url when it followed a redirect), and on the configured base
     * URL's origin by §8's same-origin check. A next link off that origin is
     * refused, even when it sits on the origin a redirect took the page to;
     * an absolute link back to the API origin is followed. The default stack
     * and an app executor share this one check and its one error.
     */
    private fun nextPageUrl(page: HttpResponse): String? {
        val raw = parseNextLink(page.headers["Link"]) ?: return null
        val next = resolveReference(page.request.url.toString(), raw)
        if (next == null || !isSameOrigin(next, accountClient.parent.config.baseUrl)) {
            throw BasecampException.Api(
                "Pagination Link header points to a different origin: " +
                    (next?.let { BasecampHttpClient.locationOrigin(page.request.url, it) } ?: "an unparsable URL"),
                httpStatus = 0,
            )
        }
        return next
    }

    /**
     * Converts an HTTP error response to a [BasecampException] via the shared
     * SPEC §6 parser ([exceptionFromErrorBody]) used by every SDK surface.
     */
    private suspend fun errorFromResponse(response: HttpResponse): BasecampException {
        // A 3xx that reached here was not followed (no Location, a scheme
        // change, or an executor that returned it): never success, and its
        // message names the Location's origin only (SPEC §13 "Redirect Handling").
        val status = response.status.value
        if (status in 300..399 && status != 304) {
            return BasecampHttpClient.redirectNotFollowed(
                status,
                BasecampHttpClient.locationOrigin(response.request.url, response.headers[HttpHeaders.Location]),
                headers = response.headers,
            )
        }
        val bodyText = try {
            response.bodyAsText()
        } catch (e: CancellationException) {
            throw e
        } catch (_: Exception) {
            null
        }
        return exceptionFromErrorBody(
            status = response.status.value,
            bodyText = bodyText,
            requestId = response.headers["X-Request-Id"],
            retryAfter = parseRetryAfter(response.headers["Retry-After"]),
            json = json,
            onlyIfCached = carriesOnlyIfCached(response.request.headers),
        ).also {
            // A keyed create's error names the key it sent (SPEC §13 "The key
            // on an ambiguous failure"); the attribute is on no other request.
            it.idempotencyKey = response.request.attributes.getOrNull(BasecampHttpClient.SENT_IDEMPOTENCY_KEY)
        }
    }

    companion object {
        /**
         * Resolves a URI reference against the URL a response answered, as
         * RFC 3986 section 5.2 does: an absolute reference stands as is, `//host`
         * takes the base's scheme, `/path` replaces the path, `?query` replaces
         * the query, and a relative path replaces the base path's last segment
         * (`projects.json?page=2` against `.../999/projects.json` is
         * `.../999/projects.json?page=2`). Dot segments are removed. Every
         * pagination `Link` the SDK follows or hands out as a continuation is
         * resolved here.
         */
        internal fun resolveUrl(base: String, relative: String): String {
            if (ABSOLUTE_REFERENCE.containsMatchIn(relative)) return relative
            val schemeEnd = base.indexOf("://")
            if (schemeEnd < 0) return relative
            if (relative.startsWith("//")) return base.substring(0, schemeEnd + 1) + relative

            val pathStart = base.indexOfAny(charArrayOf('/', '?', '#'), schemeEnd + 3)
                .let { if (it < 0) base.length else it }
            val origin = base.substring(0, pathStart)
            val baseNoFragment = base.substring(pathStart).substringBefore('#')
            val basePath = baseNoFragment.substringBefore('?')

            return when {
                relative.isEmpty() -> origin + baseNoFragment
                relative.startsWith("#") -> origin + baseNoFragment + relative
                relative.startsWith("?") -> origin + basePath + relative
                else -> {
                    val splitAt = relative.indexOfAny(charArrayOf('?', '#')).let { if (it < 0) relative.length else it }
                    val refPath = relative.substring(0, splitAt)
                    val suffix = relative.substring(splitAt)
                    val merged = when {
                        refPath.startsWith("/") -> refPath
                        basePath.isEmpty() -> "/$refPath"
                        else -> basePath.substring(0, basePath.lastIndexOf('/') + 1) + refPath
                    }
                    origin + removeDotSegments(merged) + suffix
                }
            }
        }

        /** A reference that starts with a scheme (RFC 3986 section 3.1). */
        private val ABSOLUTE_REFERENCE = Regex("^[A-Za-z][A-Za-z0-9+.-]*:")

        /** RFC 3986 section 5.2.4, for an absolute path. */
        private fun removeDotSegments(path: String): String {
            val output = ArrayList<String>()
            val segments = path.split('/')
            for ((i, segment) in segments.withIndex()) {
                val last = i == segments.lastIndex
                when (segment) {
                    "." -> if (last) output.add("")
                    ".." -> {
                        if (output.size > 1) output.removeAt(output.lastIndex)
                        if (last) output.add("")
                    }
                    else -> output.add(segment)
                }
            }
            return output.joinToString("/").let { if (it.startsWith("/")) it else "/$it" }
        }
    }
}

/** Safely invoke onOperationStart, catching hook exceptions. */
private fun BasecampHooks.safeOnOperationStart(info: OperationInfo) {
    runCatching { onOperationStart(info) }
}

/** Safely invoke onOperationEnd, catching hook exceptions. */
private fun BasecampHooks.safeOnOperationEnd(info: OperationInfo, result: OperationResult) {
    runCatching { onOperationEnd(info, result) }
}

/** Convert Ktor headers to a simple map for pagination utilities. */
private fun io.ktor.http.Headers.toMap(): Map<String, List<String>> {
    val result = mutableMapOf<String, List<String>>()
    forEach { key, values -> result[key] = values }
    return result
}

/** Where kotlinx's JSON decoder starts the body excerpt it appends to a message. */
private const val JSON_INPUT_EXCERPT = "\nJSON input:"

private const val CREDENTIAL_BODY_WITHHELD =
    "the body carries a credential, so the decoder's message is withheld"
