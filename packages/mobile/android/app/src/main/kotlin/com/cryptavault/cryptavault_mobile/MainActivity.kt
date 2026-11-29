package com.cryptavault.cryptavault_mobile

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val DEEPLINK_CHANNEL = "com.cryptavault/deeplink"
    }

    private var channel: MethodChannel? = null
    private var cachedInitialLink: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DEEPLINK_CHANNEL,
        ).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "initialLink" -> result.success(cachedInitialLink)
                    "clearInitialLink" -> {
                        cachedInitialLink = null
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        // The launch intent can already carry a share link when the app is
        // opened from a browser, so cache it as soon as the channel is ready.
        intent?.let { captureLink(it) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        val link = captureLink(intent)
        if (link != null) {
            channel?.invokeMethod("link", link, null)
        }
    }

    /** Returns the http(s) URL in this intent and caches the first one seen. */
    private fun captureLink(intent: Intent): String? {
        val data: Uri = intent.data ?: return null
        val scheme = data.scheme?.lowercase()
        if (scheme != "http" && scheme != "https") return null
        val link = data.toString()
        if (cachedInitialLink == null) cachedInitialLink = link
        return link
    }

    override fun onDestroy() {
        channel?.setMethodCallHandler(null)
        channel = null
        super.onDestroy()
    }
}
