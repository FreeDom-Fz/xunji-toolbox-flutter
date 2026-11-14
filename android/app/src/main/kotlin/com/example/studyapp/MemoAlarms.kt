package com.example.studyapp

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.json.JSONArray
import org.json.JSONObject

/**
 * 便签待办的到期提醒：AlarmManager 精确闹钟 + 独立通知渠道。
 *
 * 与倒计时的 CountdownAlarms 分开一套 prefs / 渠道 / action，互不影响：
 * 便签这边改截止时间不会去动倒计时的闹钟表，倒计时那边重建也不会碰便签。
 *
 * prefs `memo_prefs` 里只放一份 `alarms`（Dart 侧推来的完整清单），开机后照着
 * 重挂；过点的一次性闹钟直接丢掉。
 */
object MemoAlarms {
    const val PREFS = "memo_prefs"
    const val KEY_ALARMS = "alarms"
    const val CHANNEL_ID = "memo_todo_reminders"
    const val ACTION_ALARM = "com.example.studyapp.MEMO_ALARM"
    /** 自检探针用固定 id，避开待办哈希（上限 0x7fffffff） */
    const val PROBE_ID = 910000001

    fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) == null) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "待办提醒",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "便签里待办到截止时间的提醒"
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }
    }

    fun hasNotificationPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = context.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) ==
                android.content.pm.PackageManager.PERMISSION_GRANTED
            if (!granted) return false
        }
        return NotificationManagerCompat.from(context).areNotificationsEnabled()
    }

    fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val manager = context.getSystemService(AlarmManager::class.java) ?: return false
        return manager.canScheduleExactAlarms()
    }

    fun openExactAlarmSettings(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        runCatching {
            context.startActivity(
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                    data = Uri.parse("package:${context.packageName}")
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
            )
        }
    }

    private fun pendingIntent(context: Context, id: Int, title: String, body: String): PendingIntent {
        val intent = Intent(context, MemoAlarmReceiver::class.java).apply {
            action = ACTION_ALARM
            putExtra("id", id)
            putExtra("title", title)
            putExtra("body", body)
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(context, id, intent, flags)
    }

    fun scheduleOne(context: Context, id: Int, title: String, body: String, atMillis: Long) {
        val at = if (atMillis > System.currentTimeMillis()) atMillis else System.currentTimeMillis() + 60_000L
        val manager = context.getSystemService(AlarmManager::class.java) ?: return
        val operation = pendingIntent(context, id, title, body)
        val exact = canScheduleExact(context)
        try {
            when {
                exact && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M ->
                    manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, operation)
                exact ->
                    manager.setExact(AlarmManager.RTC_WAKEUP, at, operation)
                else ->
                    manager.set(AlarmManager.RTC_WAKEUP, at, operation)
            }
        } catch (error: SecurityException) {
            // 精确闹钟被关：退化成非精确，仍然会响，只是可能晚几分钟
            manager.set(AlarmManager.RTC_WAKEUP, at, operation)
        }
    }

    fun cancel(context: Context, id: Int) {
        val manager = context.getSystemService(AlarmManager::class.java) ?: return
        var flags = PendingIntent.FLAG_NO_CREATE
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        val operation = PendingIntent.getBroadcast(
            context,
            id,
            Intent(context, MemoAlarmReceiver::class.java).apply { action = ACTION_ALARM },
            flags
        )
        if (operation != null) {
            manager.cancel(operation)
            operation.cancel()
        }
    }

    /** 整表覆盖：先撤旧，再挂新 */
    fun replaceAll(context: Context, alarms: List<JSONObject>) {
        val old = readAlarms(context)
        for (alarm in old) cancel(context, alarm.optInt("id", 0))
        val now = System.currentTimeMillis()
        val array = JSONArray()
        for (alarm in alarms) {
            if (alarm.optLong("at", 0L) <= now) continue
            array.put(alarm)
        }
        prefs(context).edit().putString(KEY_ALARMS, array.toString()).apply()
        for (alarm in alarms) {
            val at = alarm.optLong("at", 0L)
            if (at <= now) continue
            scheduleOne(
                context,
                alarm.optInt("id", 0),
                alarm.optString("title", "待办提醒"),
                alarm.optString("body", ""),
                at
            )
        }
    }

    fun readAlarms(context: Context): List<JSONObject> {
        val raw = prefs(context).getString(KEY_ALARMS, null) ?: return emptyList()
        return runCatching {
            val array = JSONArray(raw)
            (0 until array.length()).mapNotNull { array.optJSONObject(it) }
        }.getOrDefault(emptyList())
    }

    /** 开机 / 应用更新后照着重挂 */
    fun restoreAfterBoot(context: Context) {
        val now = System.currentTimeMillis()
        val alive = readAlarms(context).filter { it.optLong("at", 0L) > now }
        val array = JSONArray()
        alive.forEach { array.put(it) }
        prefs(context).edit().putString(KEY_ALARMS, array.toString()).apply()
        for (alarm in alive) {
            scheduleOne(
                context,
                alarm.optInt("id", 0),
                alarm.optString("title", "待办提醒"),
                alarm.optString("body", ""),
                alarm.optLong("at", 0L)
            )
        }
    }

    /** 自检：15 秒后挂一条真闹钟，走完整的 AlarmManager → 接收器 → 通知链路 */
    fun scheduleProbe(context: Context, title: String, body: String) {
        ensureChannel(context)
        scheduleOne(context, PROBE_ID, title, body, System.currentTimeMillis() + 15_000L)
    }

    fun notifyNow(context: Context, title: String, body: String, id: Int) {
        ensureChannel(context)
        if (!hasNotificationPermission(context)) return
        val open = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        var openFlags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            openFlags = openFlags or PendingIntent.FLAG_IMMUTABLE
        }
        val content = PendingIntent.getActivity(context, 9100, open, openFlags)
        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_memo_notify)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(content)
        runCatching {
            NotificationManagerCompat.from(context).notify(id, builder.build())
        }
    }

    /** 自检口径：把权限、渠道、精确闹钟、已排条数与最近一次到点时间读出来 */
    fun diagnose(context: Context): JSONObject {
        val manager = context.getSystemService(NotificationManager::class.java)
        val channel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager?.getNotificationChannel(CHANNEL_ID)
        } else {
            null
        }
        val alarms = readAlarms(context)
        var nearest = 0L
        for (alarm in alarms) {
            val at = alarm.optLong("at", 0L)
            if (at > 0 && (nearest == 0L || at < nearest)) nearest = at
        }
        return JSONObject().apply {
            put("notificationsEnabled", hasNotificationPermission(context))
            put("channelExists", channel != null)
            put("channelImportance", channel?.importance ?: -1)
            put("canExact", canScheduleExact(context))
            put("alarmCount", alarms.size)
            put("nearestAt", nearest)
            put("now", System.currentTimeMillis())
        }
    }
}

/** 到点广播：直接弹通知（不依赖 Flutter 进程活着） */
class MemoAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != MemoAlarms.ACTION_ALARM) return
        val id = intent.getIntExtra("id", 0)
        val title = intent.getStringExtra("title") ?: "待办提醒"
        val body = intent.getStringExtra("body") ?: ""
        MemoAlarms.notifyNow(context, title, body, id)
    }
}

/** 开机 / 应用更新后重挂便签闹钟 */
class MemoBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED &&
            action != "android.intent.action.QUICKBOOT_POWERON"
        ) {
            return
        }
        runCatching { MemoAlarms.restoreAfterBoot(context) }
    }
}
