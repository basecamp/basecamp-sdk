package com.basecamp.sdk

import io.ktor.client.engine.okhttp.OkHttp

/** [UploadTimeoutJvmTest] on the engine an Android app brings. */
class UploadTimeoutOkHttpTest : UploadTimeoutJvmTest() {
    override fun engine() = OkHttp.create()
}
