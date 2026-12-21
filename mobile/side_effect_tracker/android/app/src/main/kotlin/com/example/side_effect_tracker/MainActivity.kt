package com.example.side_effect_tracker

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity (not FlutterActivity): the fingerprint dialog (local_auth) needs it.
class MainActivity : FlutterFragmentActivity() {
    /** The "listen" call that waits for an answer; at most one at a time. */
    private var pendingSpeech: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Voice note: lib/data/speech_input.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "side_effect_tracker/speech")
            .setMethodCallHandler { call, result ->
                if (call.method == "listen") listen(result) else result.notImplemented()
            }
    }

    private fun listen(result: MethodChannel.Result) {
        if (pendingSpeech != null) {
            result.error("busy", "Already listening", null)
            return
        }
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US")
            .putExtra(RecognizerIntent.EXTRA_PROMPT, "How do you feel today?")
        pendingSpeech = result
        try {
            @Suppress("DEPRECATION") // The activity does not support the newer Activity Result API.
            startActivityForResult(intent, SPEECH_REQUEST)
        } catch (e: ActivityNotFoundException) {
            pendingSpeech = null
            result.error("unavailable", "No speech recognition on this phone", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SPEECH_REQUEST) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val words = data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
        pendingSpeech?.success(if (resultCode == Activity.RESULT_OK) words?.firstOrNull() else null)
        pendingSpeech = null
    }

    private companion object {
        const val SPEECH_REQUEST = 4201
    }
}
