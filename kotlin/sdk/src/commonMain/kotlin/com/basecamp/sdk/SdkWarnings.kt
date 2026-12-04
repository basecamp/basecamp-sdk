package com.basecamp.sdk

/**
 * Where the SDK reports a misuse it does not refuse, such as a setting that
 * has no effect. The SDK has no logging dependency: on the JVM a warning goes
 * to standard error. Tests swap [sink] to observe it.
 */
internal object SdkWarnings {
    var sink: (String) -> Unit = ::platformWarn

    fun warn(message: String) = sink(message)
}

/** Writes one warning line where the platform puts diagnostics. */
internal expect fun platformWarn(message: String)
