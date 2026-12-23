package me.chitsanfei.chisa

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.roundToInt

/// 桌面小组件：顯示「繼續觀看」與「最近更新」。
///
/// 数据由 Flutter 侧通过 MethodChannel 写入 SharedPreferences（`chisa_widget`），
/// 小组件只读快照并渲染；点击条目通过 `chisa://` 深链打开对应页面。
class ChisaWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        const val PREFS_NAME = "chisa_widget"
        private const val KEY_SNAPSHOT = "snapshot"
        private const val MAX_CONTINUE = 2
        private const val MAX_RECENT = 3

        fun saveSnapshot(context: Context, json: String) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_SNAPSHOT, json)
                .commit()
            updateAll(context)
        }

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, ChisaWidgetProvider::class.java),
            )
            for (id in ids) {
                updateWidget(context, manager, id)
            }
        }

        private fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.chisa_widget)
            views.setOnClickPendingIntent(
                R.id.widget_root,
                openAppIntent(context, widgetId * 10),
            )

            val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_SNAPSHOT, null)
            val (continueItems, recentItems) = parseSnapshot(raw)

            views.setViewVisibility(
                R.id.widget_continue_empty,
                if (continueItems.isEmpty()) View.VISIBLE else View.GONE,
            )
            for (index in 0 until MAX_CONTINUE) {
                val rowId = if (index == 0) {
                    R.id.widget_continue_1_row
                } else {
                    R.id.widget_continue_2_row
                }
                val titleId = if (index == 0) {
                    R.id.widget_continue_1_title
                } else {
                    R.id.widget_continue_2_title
                }
                val progressId = if (index == 0) {
                    R.id.widget_continue_1_progress
                } else {
                    R.id.widget_continue_2_progress
                }
                val item = continueItems.getOrNull(index)
                if (item == null) {
                    views.setViewVisibility(rowId, View.GONE)
                } else {
                    views.setViewVisibility(rowId, View.VISIBLE)
                    views.setTextViewText(titleId, item.title)
                    val percent = (item.progress * 100.0).roundToInt().coerceIn(0, 100)
                    views.setTextViewText(
                        progressId,
                        context.getString(R.string.widget_progress, percent),
                    )
                    val link = if (item.positionSeconds > 0) {
                        "chisa://watch/${Uri.encode(item.id)}/play?t=${item.positionSeconds}"
                    } else {
                        "chisa://watch/${Uri.encode(item.id)}"
                    }
                    views.setOnClickPendingIntent(
                        rowId,
                        openLinkIntent(context, widgetId, index + 1, link),
                    )
                }
            }

            views.setViewVisibility(
                R.id.widget_recent_empty,
                if (recentItems.isEmpty()) View.VISIBLE else View.GONE,
            )
            val recentRowIds = listOf(
                R.id.widget_recent_1_row,
                R.id.widget_recent_2_row,
                R.id.widget_recent_3_row,
            )
            for (index in 0 until MAX_RECENT) {
                val rowId = recentRowIds[index]
                val item = recentItems.getOrNull(index)
                if (item == null) {
                    views.setViewVisibility(rowId, View.GONE)
                } else {
                    views.setViewVisibility(rowId, View.VISIBLE)
                    views.setTextViewText(rowId, item.title)
                    val link = "chisa://watch/${Uri.encode(item.id)}"
                    views.setOnClickPendingIntent(
                        rowId,
                        openLinkIntent(context, widgetId, index + 3, link),
                    )
                }
            }

            manager.updateAppWidget(widgetId, views)
        }

        private fun parseSnapshot(raw: String?): Pair<List<ContinueItem>, List<RecentItem>> {
            if (raw.isNullOrBlank()) {
                return emptyList<ContinueItem>() to emptyList<RecentItem>()
            }
            return try {
                val root = JSONObject(raw)
                val continueItems = mutableListOf<ContinueItem>()
                val continueArray = root.optJSONArray("continueWatching")
                if (continueArray != null) {
                    for (index in 0 until minOf(continueArray.length(), MAX_CONTINUE)) {
                        val obj = continueArray.optJSONObject(index) ?: continue
                        val id = obj.optString("id", "")
                        val title = obj.optString("title", "")
                        if (id.isEmpty() || title.isEmpty()) continue
                        val rawProgress = obj.optDouble("progress", 0.0)
                        val progress = if (rawProgress.isNaN()) {
                            0.0
                        } else {
                            rawProgress.coerceIn(0.0, 1.0)
                        }
                        val positionSeconds = obj.optInt("positionSeconds", 0).coerceAtLeast(0)
                        continueItems.add(
                            ContinueItem(id, title, progress, positionSeconds),
                        )
                    }
                }
                val recentItems = mutableListOf<RecentItem>()
                val recentArray = root.optJSONArray("recentUpdates")
                if (recentArray != null) {
                    for (index in 0 until minOf(recentArray.length(), MAX_RECENT)) {
                        val obj = recentArray.optJSONObject(index) ?: continue
                        val id = obj.optString("id", "")
                        val title = obj.optString("title", "")
                        if (id.isEmpty() || title.isEmpty()) continue
                        recentItems.add(RecentItem(id, title))
                    }
                }
                continueItems to recentItems
            } catch (_: Exception) {
                emptyList<ContinueItem>() to emptyList<RecentItem>()
            }
        }

        private fun pendingFlags(): Int {
            val immutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_IMMUTABLE
            } else {
                0
            }
            return PendingIntent.FLAG_UPDATE_CURRENT or immutable
        }

        private fun openLinkIntent(
            context: Context,
            widgetId: Int,
            slot: Int,
            link: String,
        ): PendingIntent {
            val intent = Intent(
                Intent.ACTION_VIEW,
                Uri.parse(link),
                context,
                MainActivity::class.java,
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return PendingIntent.getActivity(
                context,
                widgetId * 10 + slot,
                intent,
                pendingFlags(),
            )
        }

        private fun openAppIntent(context: Context, requestCode: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                pendingFlags(),
            )
        }
    }
}

private data class ContinueItem(
    val id: String,
    val title: String,
    val progress: Double,
    val positionSeconds: Int,
)

private data class RecentItem(
    val id: String,
    val title: String,
)
