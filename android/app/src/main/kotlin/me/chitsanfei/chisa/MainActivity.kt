package me.chitsanfei.chisa

import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WIDGET_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateSnapshot" -> {
                    val snapshot = call.argument<String>("snapshot")
                    if (snapshot.isNullOrBlank()) {
                        result.error("invalid_snapshot", "snapshot is empty", null)
                    } else {
                        try {
                            ChisaWidgetProvider.saveSnapshot(applicationContext, snapshot)
                            result.success(null)
                        } catch (error: Exception) {
                            result.error("widget_update_failed", error.message, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DYNAMIC_COLOR_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "readPalette" -> {
                    try {
                        result.success(readDynamicPalette())
                    } catch (error: Exception) {
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun readDynamicPalette(): Map<String, Int>? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return null
        val currentTheme = theme
        fun color(resId: Int): Int = resources.getColor(resId, currentTheme)
        return mapOf(
            "primary" to color(android.R.color.system_accent1_500),
            "primarySoft" to color(android.R.color.system_accent1_200),
            "warm" to color(android.R.color.system_accent2_500),
            "cool" to color(android.R.color.system_accent3_500),
        )
    }

    companion object {
        private const val WIDGET_CHANNEL = "me.chitsanfei.chisa/widget"
        private const val DYNAMIC_COLOR_CHANNEL = "me.chitsanfei.chisa/dynamic_colors"
    }
}
