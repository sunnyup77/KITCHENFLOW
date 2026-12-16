package com.example.kitchenflow

import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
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

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Flutter's first frame has the same mark and background.
            splashScreen.setOnExitAnimationListener { it.remove() }
        }
    }
}
