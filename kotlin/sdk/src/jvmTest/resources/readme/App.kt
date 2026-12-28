// The app around the README samples: names they use and don't declare, which
// ReadmeSamplesOkHttpTest compiles beside them. Only `tokens` and `await` ever run,
// under the OkHttp executor sample.
@file:Suppress("UNUSED_PARAMETER", "UnusedReceiverParameter")

package readme

import com.basecamp.sdk.*
import com.basecamp.sdk.generated.models.Project
import com.basecamp.sdk.generated.services.CreateTodoBody
import com.basecamp.sdk.oauth.OAuthConfig
import io.ktor.client.HttpClient
import io.ktor.client.statement.HttpResponse
import io.ktor.http.HeadersBuilder
import io.ktor.http.HttpStatusCode
import java.io.File
import java.io.IOException
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.suspendCancellableCoroutine
import okhttp3.Call
import okhttp3.Callback
import okhttp3.Response

val client: BasecampClient get() = TODO()
val account: AccountClient get() = TODO()

// Sign-in
const val CLIENT_ID = ""
const val CLIENT_SECRET = ""
const val REDIRECT_URI = ""
val token: String get() = TODO()
val callbackCode: String get() = TODO()
val config: OAuthConfig get() = TODO()
val myCustomAuthStrategy: AuthStrategy get() = TODO()
suspend fun fetchFreshToken(): String = TODO()
fun useConfig(config: OAuthConfig) {}

interface TokenStore {
    fun current(): String
    fun load(): io.ktor.client.plugins.auth.providers.BearerTokens
    fun refresh(): io.ktor.client.plugins.auth.providers.BearerTokens
}
val tokens: TokenStore = object : TokenStore {
    override fun current() = "token"
    override fun load() = TODO()
    override fun refresh() = TODO()
}

// Networking
object BuildConfig { const val DEBUG = true }
enum class AppCachePolicy { CacheThenNetwork, NetworkOnly }
interface Stack { suspend fun send(request: ExecutorRequest): ExecutorResponse }
val myStack: Stack get() = TODO()
val myKtorClient: HttpClient get() = TODO()
val ok: okhttp3.OkHttpClient get() = TODO()
fun OkHttpExecutor(ok: okhttp3.OkHttpClient, tokens: TokenStore): RequestExecutor = TODO()
object RevalidationMarker { const val HEADER = "" }
val cacheDir: File get() = TODO()
val file: File get() = TODO()
suspend fun Call.await(): Response = suspendCancellableCoroutine { continuation ->
    continuation.invokeOnCancellation { cancel() }
    enqueue(object : Callback {
        override fun onResponse(call: Call, response: Response) = continuation.resume(response) { _, late, _ -> late.close() }
        override fun onFailure(call: Call, e: IOException) = continuation.resumeWithException(e)
    })
}

// What the executor's body has in hand
val request: ExecutorRequest get() = TODO()
val headers: HeadersBuilder get() = TODO()
val response: HttpResponse get() = TODO()

// Webhooks
val requestBody: ByteArray get() = TODO()
val webhookSecret: String get() = TODO()
suspend fun respond(status: HttpStatusCode) {}

// Saved values
interface Store { fun save(key: String, value: String?); fun load(key: String): String? }
val store: Store get() = TODO()
val savedCompletionUrl: String get() = TODO()
val savedKey: String get() = TODO()
val projectId: Long get() = TODO()
val todolistId: Long get() = TODO()
val calendarId: Long get() = TODO()
val body: CreateTodoBody get() = TODO()
val project: Project get() = TODO()

// Screens
val url: String get() = TODO()
fun openInWebView(url: String) {}
fun openExternally(url: String) {}
fun clientFor(accountId: String) {}
fun render(projects: List<Project>, stale: Boolean) {}

// Observability
interface Metrics { fun record(name: String, duration: kotlin.time.Duration); fun incrementError(name: String) }
val metrics: Metrics get() = TODO()
interface Logger { fun warn(message: String) }
val logger: Logger get() = TODO()
val metricsHooks: BasecampHooks get() = TODO()
val tracingHooks: BasecampHooks get() = TODO()
