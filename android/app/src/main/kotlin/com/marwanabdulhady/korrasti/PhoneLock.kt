package com.marwanabdulhady.korrasti

import android.annotation.TargetApi
import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The phone's own lock (finger, face or number) in front of «تحت البلاطة», and that page kept
 * out of screenshots and the list of open apps. Everything here is Android's own; the app only
 * hears yes or no.
 */
class PhoneLock(private val activity: Activity, messenger: BinaryMessenger) {
    private var pending: MethodChannel.Result? = null
    private var stop: CancellationSignal? = null

    init {
        MethodChannel(messenger, "muslim_leader/lock").setMethodCallHandler { call, result ->
            when (call.method) {
                "ask" -> ask(call.argument<String>("title") ?: "", result)
                "secret" -> {
                    if (call.arguments == true) {
                        activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ask(title: String, result: MethodChannel.Result) {
        val keys = activity.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (!keys.isDeviceSecure) {
            result.success("none")
            return
        }
        if (pending != null) {
            result.success("no") // it is already asking
            return
        }
        pending = result
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                prompt(title)
            } else {
                // Before Android 10: the phone's own page for its number, which takes the finger too.
                @Suppress("DEPRECATION")
                val page = keys.createConfirmDeviceCredentialIntent(title, null)
                if (page == null) {
                    answer("none")
                } else {
                    @Suppress("DEPRECATION")
                    activity.startActivityForResult(page, CODE)
                }
            }
        } catch (e: RuntimeException) {
            answer("no") // never open because something went wrong
        }
    }

    @TargetApi(Build.VERSION_CODES.Q)
    private fun prompt(title: String) {
        val builder = BiometricPrompt.Builder(activity).setTitle(title)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            builder.setAllowedAuthenticators(
                BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL
            )
        } else {
            @Suppress("DEPRECATION")
            builder.setDeviceCredentialAllowed(true)
        }
        val signal = CancellationSignal()
        stop = signal
        builder.build().authenticate(signal, activity.mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) = answer("ok")

            // turned back, too many tries, or the finger reader is busy
            override fun onAuthenticationError(errorCode: Int, errString: CharSequence) = answer("no")
        })
    }

    fun onResult(resultCode: Int) = answer(if (resultCode == Activity.RESULT_OK) "ok" else "no")

    private fun answer(said: String) {
        stop = null
        pending?.success(said)
        pending = null
    }

    fun release() {
        stop?.cancel()
        answer("no")
    }

    companion object {
        const val CODE = 4261
    }
}
