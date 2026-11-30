package com.ktk.dukapp

import android.app.UiModeManager
import android.content.ContentValues
import android.content.Context
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// The activity of just_audio_background (audio-only live streams keep playing with the screen off); the Fragment
// variant because local_auth (biometric unlock) needs a FragmentActivity
class MainActivity: AudioServiceFragmentActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Whether this is a TV (Android TV / Google TV: the app then shows only the live broadcasts, see TvApp) and its
        // name, which the phone shows when the TV asks to be signed in
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dukapp/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "isTv" -> {
                    val uiMode = getSystemService(Context.UI_MODE_SERVICE) as UiModeManager
                    result.success(
                        uiMode.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION ||
                            packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
                    )
                }
                "deviceName" -> result.success(
                    Settings.Global.getString(contentResolver, Settings.Global.DEVICE_NAME)
                        ?: listOf(Build.MANUFACTURER, Build.MODEL).joinToString(" ")
                )
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dukapp/downloads").setMethodCallHandler { call, result ->
            if (call.method != "save") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                result.success(
                    saveToDownloads(
                        call.argument<String>("name")!!,
                        call.argument<String>("mimeType")!!,
                        call.argument<ByteArray>("bytes")!!,
                    )
                )
            } catch (e: Exception) {
                result.error("SaveFailed", e.message, null)
            }
        }
    }

    /**
     * Puts the file into Downloads with the given type, like a browser download (no permission needed from Android 10
     * on). Android's scan on publishing replaces the type with its own guess from the extension, for .csv
     * "text/comma-separated-values", and file pickers asking for text/csv (the MyShare import) then grey the file out;
     * setting the type again after publishing keeps it, as Chrome's downloads do. Returns the name it got (Android adds
     * " (1)" when the name is taken).
     */
    private fun saveToDownloads(name: String, mimeType: String, bytes: ByteArray): String {
        val resolver = contentResolver
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }) ?: throw IllegalStateException("Downloads refused the file")
        try {
            resolver.openOutputStream(uri, "wt")?.use { it.write(bytes) }
                ?: throw IllegalStateException("Unable to open the file")
            resolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
            resolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.MIME_TYPE, mimeType) }, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
        resolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) return it.getString(0)
        }
        return name
    }
}
