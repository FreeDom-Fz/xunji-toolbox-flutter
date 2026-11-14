package com.example.studyapp

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.json.JSONObject

/**
 * 学习专注的「这一轮到点」提醒：AlarmManager 精确闹钟 + 独立通知渠道。
 *
 * 与倒计时 / 便签 / 记账各用一套 prefs 与渠道：专注这边只排一条（同一时刻只会
 * 有一轮在跑），暂停、提前结束、换预设都撤销它，开机后按绝对结束时刻重挂。
 *
 * prefs `focus_prefs` 里只有一份 `run`（endAt / title / body）。Dart 侧把绝对
 * 结束时间推过来，到点由 [FocusAlarmReceiver] 直接弹通知，不依赖 Flutter 进程。
 */
object FocusAlarms {
    const val PREFS = "focus_prefs"
    const val KEY_RUN = "run"
    const val CHANNEL_ID = "focus_timer"
    const val CHANNEL_SILENT_ID = "focus_timer_silent"
    const val ACTION_ALARM = "com.example.studyapp.FOCUS_ALARM"
    const val ALARM_ID = 920000001

    fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) == null) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "番茄结束提醒",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "学习专注一轮到点时提醒你回来记下"
                enableVibration(true)
            }
            manager.createNotificationChannel(channel)
        }
        // 「只震动不响铃」的另一档：低优先级、没有声音，仍震动
        if (manager.getNotificationChannel(CHANNEL_SILENT_ID) == null) {
            val silent = NotificationChannel(
                CHANNEL_SILENT_ID,
                "番茄结束提醒（仅震动）",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "到点只震动、不响铃"
                setSound(null, null)
                enableVibration(true)
            }
            manager.createNotificationChannel(silent)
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

    private fun pendingIntent(context: Context, title: String, body: String, silent: Boolean): PendingIntent {
        val intent = Intent(context, FocusAlarmReceiver::class.java).apply {
            action = ACTION_ALARM
            putExtra("title", title)
            putExtra("body", body)
            putExtra("silent", silent)
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        return PendingIntent.getBroadcast(context, ALARM_ID, intent, flags)
    }

    /** 排一条到点闹钟，并把这轮的绝对结束时刻记进 prefs（开机后照此重挂） */
    fun schedule(context: Context, endAtMillis: Long, title: String, body: String, silent: Boolean) {
        ensureChannel(context)
        val prefs = prefs(context)
        prefs.edit().putString(
            KEY_RUN,
            JSONObject().apply {
                put("endAt", endAtMillis)
                put("title", title)
                put("body", body)
                put("silent", silent)
            }.toString()
        ).apply()
        val at = if (endAtMillis > System.currentTimeMillis()) endAtMillis else System.currentTimeMillis() + 60_000L
        val manager = context.getSystemService(AlarmManager::class.java) ?: return
        val operation = pendingIntent(context, title, body, silent)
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
            // 精确闹钟被关：退化成非精确，仍会响，只是可能晚几分钟
            manager.set(AlarmManager.RTC_WAKEUP, at, operation)
        }
    }

    fun cancel(context: Context) {
        val manager = context.getSystemService(AlarmManager::class.java)
        var flags = PendingIntent.FLAG_NO_CREATE
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            flags = flags or PendingIntent.FLAG_IMMUTABLE
        }
        val operation = PendingIntent.getBroadcast(
            context,
            ALARM_ID,
            Intent(context, FocusAlarmReceiver::class.java).apply { action = ACTION_ALARM },
            flags
        )
        if (operation != null && manager != null) {
            manager.cancel(operation)
            operation.cancel()
        }
        prefs(context).edit().remove(KEY_RUN).apply()
    }

    fun readRun(context: Context): JSONObject? {
        val raw = prefs(context).getString(KEY_RUN, null) ?: return null
        return runCatching { JSONObject(raw) }.getOrNull()
    }

    /** 开机 / 应用更新：还在跑就重挂；已经过点就补一条「已经到点了」 */
    fun restoreAfterBoot(context: Context) {
        val run = readRun(context) ?: return
        val endAt = run.optLong("endAt", 0L)
        val now = System.currentTimeMillis()
        val title = run.optString("title", "这一轮专注到点了")
        val body = run.optString("body", "")
        val silent = run.optBoolean("silent", false)
        if (endAt > now) {
            schedule(context, endAt, title, body, silent)
            return
        }
        if (endAt > now - 12 * 60 * 60 * 1000L) {
            notifyNow(context, title, body, ALARM_ID, silent)
        }
        prefs(context).edit().remove(KEY_RUN).apply()
    }

    fun notifyNow(context: Context, title: String, body: String, id: Int, silent: Boolean = false) {
        ensureChannel(context)
        if (!hasNotificationPermission(context)) return
        val open = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            // 点通知直接落到专注页，不先回首页
            putExtra("route_focus", true)
        }
        var openFlags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            openFlags = openFlags or PendingIntent.FLAG_IMMUTABLE
        }
        val content = PendingIntent.getActivity(context, 9200, open, openFlags)
        val channel = if (silent) CHANNEL_SILENT_ID else CHANNEL_ID
        val builder = NotificationCompat.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_focus_notify)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(if (silent) NotificationCompat.PRIORITY_DEFAULT else NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(content)
        runCatching {
            NotificationManagerCompat.from(context).notify(id, builder.build())
        }
    }

    fun openNotificationSettings(context: Context) {
        runCatching {
            context.startActivity(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
            )
        }
    }

    fun diagnose(context: Context): JSONObject {
        val manager = context.getSystemService(NotificationManager::class.java)
        val channel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager?.getNotificationChannel(CHANNEL_ID)
        } else {
            null
        }
        val silentChannel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager?.getNotificationChannel(CHANNEL_SILENT_ID)
        } else {
            null
        }
        val run = readRun(context)
        return JSONObject().apply {
            put("notificationsEnabled", hasNotificationPermission(context))
            put("channelExists", channel != null)
            put("channelImportance", channel?.importance ?: -1)
            put("silentChannelExists", silentChannel != null)
            put("canExact", canScheduleExact(context))
            put("hasRun", run != null)
            put("endAt", run?.optLong("endAt", 0L) ?: 0L)
            put("silent", run?.optBoolean("silent", false) ?: false)
            put("now", System.currentTimeMillis())
        }
    }
}

/** 一轮到点：直接弹通知（不依赖 Flutter 进程活着），并清掉这一轮的排期记录 */
class FocusAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != FocusAlarms.ACTION_ALARM) return
        val title = intent.getStringExtra("title") ?: "这一轮专注到点了"
        val body = intent.getStringExtra("body") ?: ""
        val silent = intent.getBooleanExtra("silent", false)
        FocusAlarms.notifyNow(context, title, body, FocusAlarms.ALARM_ID, silent)
        FocusAlarms.prefs(context).edit().remove(FocusAlarms.KEY_RUN).apply()
    }
}

/** 开机 / 应用更新后重挂专注提醒 */
class FocusBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED &&
            action != "android.intent.action.QUICKBOOT_POWERON"
        ) {
            return
        }
        runCatching { FocusAlarms.restoreAfterBoot(context) }
    }
}
