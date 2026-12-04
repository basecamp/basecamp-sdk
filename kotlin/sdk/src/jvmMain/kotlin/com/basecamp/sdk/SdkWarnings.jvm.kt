package com.basecamp.sdk

internal actual fun platformWarn(message: String) {
    System.err.println("[Basecamp] warning: $message")
}
