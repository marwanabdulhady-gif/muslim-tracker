package com.marwanabdulhady.korrasti

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Receives text shared from another app and opens كُرّاستي with it. */
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (intent?.action == Intent.ACTION_SEND) {
            intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.let { SharedText.arrived(it.toString()) }
        }
        startActivity(
            Intent(this, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        )
        finish()
    }
}

/** The shared text waiting for the Flutter side. In memory only, handed over once. */
object SharedText {
    private const val MAX = 4000 // far longer than any bank message
    private var waiting: String? = null
    private var channel: MethodChannel? = null

    fun attach(messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "muslim_leader/share").also {
            it.setMethodCallHandler { call, result ->
                if (call.method == "take") {
                    result.success(waiting)
                    waiting = null
                } else {
                    result.notImplemented()
                }
            }
        }
    }

    fun arrived(text: String) {
        waiting = text.take(MAX)
        channel?.invokeMethod("arrived", null)
    }
}
