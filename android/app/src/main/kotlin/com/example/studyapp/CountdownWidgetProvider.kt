package com.example.studyapp

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.abs

/** 小组件的数据入口：Dart 侧推 JSON 进来，这里存好并触发三种尺寸刷新 */
object CountdownWidgets {
    fun writeSnapshot(context: Context, json: String) {
        CountdownAlarms.prefs(context).edit()
            .putString(CountdownAlarms.KEY_WIDGET_SNAPSHOT, json)
            .apply()
    }

    fun readSnapshot(context: Context): JSONObject? {
        val raw = CountdownAlarms.prefs(context).getString(CountdownAlarms.KEY_WIDGET_SNAPSHOT, null)
            ?: return null
        return runCatching { JSONObject(raw) }.getOrNull()
    }

    fun items(context: Context): List<JSONObject> {
        val snapshot = readSnapshot(context) ?: return emptyList()
        val array: JSONArray = snapshot.optJSONArray("items") ?: return emptyList()
        return (0 until array.length()).mapNotNull { array.optJSONObject(it) }
    }

    fun total(context: Context): Int = readSnapshot(context)?.optInt("total", 0) ?: 0

    /** 通知三个 provider 各自重画（同 App 内显式广播，receiver 不需要 exported） */
    fun refreshAll(context: Context) {
        val targets = listOf(
            CountdownWidgetSmall::class.java,
            CountdownWidgetMedium::class.java,
            CountdownWidgetLarge::class.java
        )
        for (target in targets) {
            val intent = Intent(context, target).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            }
            context.sendBroadcast(intent)
        }
    }
}

/**
 * 三种尺寸共用一个渲染逻辑，只有布局与可见行数不同：
 * - 1×1：1 行
 * - 2×2：3 行
 * - 4×2：5 行
 *
 * 点击整块直接打开 App（Flutter 侧暂不做「点卡片直达详情」的路由，
 * 那需要改 main.dart，超出本次只动 home_page.dart 的范围）。
 */
abstract class CountdownWidgetProvider(
    private val layoutId: Int,
    private val rows: Int,
) : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            renderOne(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == AppWidgetManager.ACTION_APPWIDGET_UPDATE) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, this::class.java))
            for (id in ids) renderOne(context, manager, id)
        }
    }

    private fun openAppIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getActivity(context, 9100 + layoutId, intent, flags)
    }

    private fun renderOne(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        val views = RemoteViews(context.packageName, layoutId)
        views.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context))
        val items = CountdownWidgets.items(context)
        for (row in 1..rows) {
            val index = row - 1
            val titleId = context.resources.getIdentifier("r${row}_title", "id", context.packageName)
            val daysId = context.resources.getIdentifier("r${row}_days", "id", context.packageName)
            val metaId = context.resources.getIdentifier("r${row}_meta", "id", context.packageName)
            if (index < items.size) {
                val item = items[index]
                val days = abs(item.optInt("days", 0))
                val color = item.optLong("color", 0xFF4A7DFF)
                views.setTextViewText(titleId, item.optString("title", "未命名"))
                views.setTextViewText(daysId, days.toString())
                views.setTextColor(daysId, color.toInt())
                val meta = buildString {
                    append(item.optString("headline", ""))
                    val date = item.optString("date", "")
                    if (date.isNotEmpty()) {
                        append(" · ")
                        append(date)
                    }
                }
                views.setTextViewText(metaId, meta)
                views.setViewVisibility(titleId, View.VISIBLE)
                views.setViewVisibility(daysId, View.VISIBLE)
                views.setViewVisibility(metaId, View.VISIBLE)
            } else {
                views.setViewVisibility(titleId, View.GONE)
                views.setViewVisibility(daysId, View.GONE)
                views.setViewVisibility(metaId, View.GONE)
            }
        }
        val footerId = context.resources.getIdentifier("widget_footer", "id", context.packageName)
        if (footerId != 0) {
            val total = CountdownWidgets.total(context)
            views.setTextViewText(
                footerId,
                if (total > 0) "共 $total 条 · 点开管理" else "还没有倒计时"
            )
            views.setTextColor(footerId, Color.parseColor("#8A8F9C"))
        }
        manager.updateAppWidget(appWidgetId, views)
    }
}

class CountdownWidgetSmall : CountdownWidgetProvider(R.layout.widget_countdown_1, 1)

class CountdownWidgetMedium : CountdownWidgetProvider(R.layout.widget_countdown_2, 3)

class CountdownWidgetLarge : CountdownWidgetProvider(R.layout.widget_countdown_4, 5)
