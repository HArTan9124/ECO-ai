package com.example.whizpad_controller_test

import android.content.Context
import android.net.wifi.WifiManager
import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "wifi.signal.strength"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSignalStrength" -> {
                    val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                    val info = wifiManager.connectionInfo
                    if (info != null) {
                        result.success(info.rssi) // RSSI (signal strength in dBm)
                    } else {
                        result.error("NO_WIFI", "Wi-Fi is not connected", null)
                    }
                }
                "getWifiChannel" -> {
                    val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                    val info = wifiManager.connectionInfo
                    val frequency = info.frequency
                    val channel = when (frequency) {
                        in 2400..2500 -> (frequency - 2407) / 5
                        in 5000..6000 -> (frequency - 5000) / 5
                        else -> -1
                    }
                    result.success(channel)
                }
                "getWifiFrequency" -> {
                    val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                    val info = wifiManager.connectionInfo
                    result.success(info.frequency) // Frequency in MHz
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}
