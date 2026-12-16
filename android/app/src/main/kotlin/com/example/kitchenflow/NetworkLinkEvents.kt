package com.example.kitchenflow

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

internal class NetworkLinkEvents(context: Context) : EventChannel.StreamHandler {
    private val connectivity = context.getSystemService(ConnectivityManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private var callback: ConnectivityManager.NetworkCallback? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        onCancel(null)
        val manager = connectivity
        if (manager == null) {
            events.success(null)
            return
        }
        val observer = object : ConnectivityManager.NetworkCallback() {
            fun publish() {
                main.post {
                    if (callback !== this) return@post
                    val capabilities = manager.getNetworkCapabilities(manager.activeNetwork)
                    events.success(capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true)
                }
            }

            override fun onAvailable(network: Network) = publish()
            override fun onLost(network: Network) = publish()
            override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) = publish()
        }
        try {
            callback = observer
            manager.registerDefaultNetworkCallback(observer)
            observer.publish()
        } catch (_: SecurityException) {
            callback = null
            events.success(null)
        }
    }

    override fun onCancel(arguments: Any?) {
        val observer = callback ?: return
        callback = null
        connectivity?.unregisterNetworkCallback(observer)
    }
}
