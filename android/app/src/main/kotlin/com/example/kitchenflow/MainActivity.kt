package com.example.kitchenflow

import android.app.NotificationManager
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private data class PhotoRequest(val code: Int, val result: MethodChannel.Result)

    private var photoRequest: PhotoRequest? = null
    private var nextPhotoRequestCode = 2847
    private var orderSound: MediaPlayer? = null
    private var orderSoundResult: MethodChannel.Result? = null
    private val audioHandler = Handler(Looper.getMainLooper())
    private var audioTimeout: Runnable? = null
    private var inForeground = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "kitchenflow/order_audio").setMethodCallHandler { call, result ->
            when (call.method) {
                "play" -> {
                    val asset = when (call.arguments as? String) {
                        "newOrder" -> "assets/sounds/new order incoming.mp3"
                        "ready" -> "assets/sounds/order ready to serve.mp3"
                        "cancelled" -> "assets/sounds/order canceled.mp3"
                        "placed" -> "assets/sounds/order placed.mp3"
                        "rejected" -> "assets/sounds/order rejected.mp3"
                        else -> null
                    }
                    if (asset == null) result.success("unavailable")
                    else playOrderSound(asset, result)
                }
                "stop" -> {
                    releaseOrderSound()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(messenger, "kitchenflow/menu_photos").setMethodCallHandler { call, result ->
            when (call.method) {
                "cancelPick" -> {
                    photoRequest?.let { request ->
                        photoRequest = null
                        finishActivity(request.code)
                        request.result.success(null)
                    }
                    result.success(null)
                }
                "pick" -> {
                    if (photoRequest != null) {
                        result.error("picker_busy", null, null)
                    } else {
                        launchPhotoPicker(call.arguments == true, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
        EventChannel(messenger, "kitchenflow/network_link")
            .setStreamHandler(NetworkLinkEvents(this))
        MethodChannel(messenger, "kitchenflow/menu_preferences")
            .setMethodCallHandler { call, result ->
                val preferences = getPreferences(MODE_PRIVATE)
                when (call.method) {
                    "getLayout" -> result.success(preferences.getString("menu_layout", null))
                    "setLayout" -> {
                        val layout = call.arguments as? String
                        if (layout == "grid" || layout == "list") {
                            preferences.edit().putString("menu_layout", layout).apply()
                            result.success(null)
                        } else {
                            result.error("invalid_layout", null, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kitchenflow/app_metadata")
            .setMethodCallHandler { call, result ->
                if (call.method == "getVersion") {
                    @Suppress("DEPRECATION")
                    val packageInfo = packageManager.getPackageInfo(packageName, 0)
                    result.success(packageInfo.versionName)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun launchPhotoPicker(multiple: Boolean, result: MethodChannel.Result) {
        val picker = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "image/*"
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/jpeg", "image/png"))
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, multiple)
        }
        val request = PhotoRequest(nextPhotoRequestCode++, result)
        if (nextPhotoRequestCode >= 60000) nextPhotoRequestCode = 2847
        photoRequest = request
        try {
            startActivityForResult(picker, request.code)
        } catch (_: android.content.ActivityNotFoundException) {
            photoRequest = null
            result.error("picker_unavailable", null, null)
        } catch (_: SecurityException) {
            photoRequest = null
            result.error("picker_unavailable", null, null)
        }
    }

    @Deprecated("Activity result dispatch for the Android document picker")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val request = photoRequest ?: return
        if (requestCode != request.code) return
        val result = request.result
        if (resultCode != RESULT_OK || data == null) {
            photoRequest = null
            result.success(emptyList<Any>())
            return
        }
        val uris = data.clipData?.let { clip ->
            (0 until clip.itemCount).map { clip.getItemAt(it).uri }
        } ?: listOfNotNull(data.data)
        if (uris.size > 10) {
            photoRequest = null
            result.error("too_many_photos", null, null)
            return
        }
        Thread {
            try {
                val photos = uris.map { uri ->
                    val mime = contentResolver.getType(uri)
                    if (mime !in setOf("image/jpeg", "image/png")) {
                        throw IllegalArgumentException("unsupported_photo")
                    }
                    val name = contentResolver.query(
                        uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null
                    )?.use { if (it.moveToFirst()) it.getString(0) else null }
                        ?: if (mime == "image/png") "photo.png" else "photo.jpg"
                    val bytes = contentResolver.openInputStream(uri)?.use { input ->
                        val output = java.io.ByteArrayOutputStream()
                        val chunk = ByteArray(8192)
                        while (true) {
                            val count = input.read(chunk)
                            if (count < 0) break
                            if (output.size() + count > 5000000) {
                                throw IllegalArgumentException("photo_too_large")
                            }
                            output.write(chunk, 0, count)
                        }
                        output.toByteArray()
                    } ?: throw IllegalArgumentException("photo_unavailable")
                    mapOf("name" to name, "mime" to mime, "bytes" to bytes)
                }
                runOnUiThread {
                    if (photoRequest === request) {
                        photoRequest = null
                        result.success(photos)
                    }
                }
            } catch (error: Exception) {
                val code = when (error.message) {
                    "photo_too_large" -> "photo_too_large"
                    "unsupported_photo" -> "unsupported_photo"
                    else -> "photo_unavailable"
                }
                runOnUiThread {
                    if (photoRequest === request) {
                        photoRequest = null
                        result.error(code, null, null)
                    }
                }
            }
        }.start()
    }

    override fun onDestroy() {
        releaseOrderSound()
        photoRequest?.result?.success(null)
        photoRequest = null
        super.onDestroy()
    }

    override fun onResume() {
        super.onResume()
        inForeground = true
    }

    override fun onPause() {
        inForeground = false
        releaseOrderSound()
        super.onPause()
    }

    private fun playOrderSound(asset: String, result: MethodChannel.Result) {
        if (!inForeground || orderSound != null) {
            result.success(if (orderSound != null) "busy" else "stopped")
            return
        }
        val audio = getSystemService(AudioManager::class.java)
        val notifications = getSystemService(NotificationManager::class.java)
        if (audio == null || notifications == null) {
            result.success("unavailable")
            return
        }
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL ||
            audio.getStreamVolume(AudioManager.STREAM_NOTIFICATION) == 0 ||
            notifications.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL
        ) {
            result.success("muted")
            return
        }

        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
        try {
            val player = MediaPlayer()
            orderSound = player
            orderSoundResult = result
            player.setAudioAttributes(attributes)
            // Flutter's bundle uses URI-encoded keys for filenames with spaces.
            val key = FlutterInjector.instance().flutterLoader()
                .getLookupKeyForAsset(Uri.encode(asset, "/"))
            assets.openFd(key).use { file ->
                player.setDataSource(file.fileDescriptor, file.startOffset, file.length)
            }
            player.setOnCompletionListener {
                if (orderSound === player) releaseOrderSound("completed")
            }
            player.setOnErrorListener { _, _, _ ->
                if (orderSound === player) releaseOrderSound("unavailable")
                true
            }
            player.setOnPreparedListener {
                if (orderSound === player && inForeground) {
                    try {
                        player.start()
                    } catch (_: RuntimeException) {
                        releaseOrderSound("unavailable")
                    }
                }
                else if (orderSound === player) releaseOrderSound()
            }
            // Local playback must not leave the shared UI in a locked state.
            audioTimeout = Runnable {
                if (orderSound === player) releaseOrderSound("unavailable")
            }.also { audioHandler.postDelayed(it, 30000) }
            player.prepareAsync()
        } catch (_: Exception) {
            releaseOrderSound("unavailable")
        }
    }

    private fun releaseOrderSound(outcome: String = "stopped") {
        audioTimeout?.let { audioHandler.removeCallbacks(it) }
        audioTimeout = null
        orderSound?.release()
        orderSound = null
        val result = orderSoundResult
        orderSoundResult = null
        result?.success(outcome)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Flutter's first frame has the same mark and background.
            splashScreen.setOnExitAnimationListener { it.remove() }
        }
    }
}
