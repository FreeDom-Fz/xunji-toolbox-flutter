package com.example.studyapp

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import org.json.JSONArray
import org.json.JSONObject

/**
 * 倒计时提醒的原生实现：AlarmManager 精确闹钟 + 通知渠道。
 *
 * 不引 flutter_local_notifications 的原因：本项目 AGP 9 / 未开 core library desugaring，
 * 多引一个通知插件会连带改 gradle 配置；这里只用系统 API，一个 Receiver + 一个渠道就够。
 *
 * 数据落在 SharedPreferences（与小组件共用一份 prefs）：
 * - `alarms`：Dart 侧推来的完整闹钟清单，开机后照着重挂
 * - `widget_snapshot`：小组件要显示的条目快照
 */
object CountdownAlarms {
    const val PREFS = "countdown_prefs"
    const val KEY_ALARMS = "alarms"
    const val KEY_WIDGET_SNAPSHOT = "widget_snapshot"
    const val CHANNEL_ID = "countdown_reminders"
    const val ACTION_REFRESH_WIDGETS = "com.example.studyapp.COUNTDOWN_WIDGET_REFRESH"
    /** 自检探针用固定 id，不会和事件哈希撞（哈希上限 0x7fffffff，这里取一个足够大的固定值） */
    const val PROBE_ID = 900000001

    fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** 通知渠道：一次建好，用户之后在系统设置里调的优先级会被保留 */
    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) == null) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "倒计时提醒",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "倒计时与纪念日的到点提醒"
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

    /** 电池优化是否已对本应用豁免：没豁免时，国产 ROM 把 App 从最近任务划掉后会冻结进程，闹钟到点没人接 */
    fun batteryUnrestricted(context: Context): Boolean {
        val power = context.getSystemService(PowerManager::class.java) ?: return true
        return power.isIgnoringBatteryOptimizations(context.packageName)
    }

    /** 这类 ROM（小米 / 红米 / POCO、OPPO、vivo、华为 / 荣耀）会拦掉「从广播拉起进程」，需要用户手动开自启动 */
    fun isAggressiveRom(): Boolean {
        val maker = (Build.MANUFACTURER ?: "").lowercase()
        val brand = (Build.BRAND ?: "").lowercase()
        return listOf("xiaomi", "redmi", "poco", "oppo", "realme", "vivo", "iqoo", "huawei", "honor", "meizu", "oneplus")
            .any { maker.contains(it) || brand.contains(it) }
    }

    fun romName(): String {
        val maker = Build.MANUFACTURER ?: ""
        val brand = Build.BRAND ?: ""
        return if (brand.isNotEmpty() && !maker.equals(brand, true)) "$maker / $brand" else maker
    }

    /**
     * 跳到该机型「自启动 / 后台运行」设置页。
     *
     * 各家组件名不一致，逐个试；全部失败就退到应用详情页，至少让用户能摸到「电池」入口。
     * 返回 true 表示成功打开了某一个页面。
     */
    fun openAutoStartSettings(context: Context): Boolean {
        val candidates = listOf(
            ComponentName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            ComponentName("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity"),
            ComponentName("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
            ComponentName("com.coloros.oppoguardelf", "com.coloros.powermanager.fuelgaue.PowerUsageModelActivity"),
            ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
            ComponentName("com.meizu.safe", "com.meizu.safe.permission.SmartBGActivity"),
            ComponentName("com.oneplus.security", "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"),
        )
        for (name in candidates) {
            val ok = runCatching {
                context.startActivity(
                    Intent().apply {
                        component = name
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    }
                )
            }.isSuccess
            if (ok) return true
        }
        return runCatching {
            context.startActivity(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:${context.packageName}")
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
            )
        }.isSuccess
    }

    /** 请求把本应用从电池优化里排除（系统会弹一个确认框）；失败则退到电池优化总列表 */
    fun openBatterySettings(context: Context) {
        if (runCatching {
                context.startActivity(
                    Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                        data = Uri.parse("package:${context.packageName}")
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    }
                )
            }.isSuccess
        ) return
        runCatching {
            context.startActivity(
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                }
            )
        }
    }

    private fun pendingIntent(context: Context, id: Int, title: String, body: String): PendingIntent {
        val intent = Intent(context, CountdownAlarmReceiver::class.java).apply {
            action = "com.example.studyapp.COUNTDOWN_ALARM"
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

    /** 单个闹钟（同步方法，调用方在后台线程或主线程都很快） */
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
            // 精确闹钟权限被用户关掉：退化成非精确闹钟，仍然会响，只是可能晚几分钟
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
            Intent(context, CountdownAlarmReceiver::class.java).apply {
                action = "com.example.studyapp.COUNTDOWN_ALARM"
            },
            flags
        )
        if (operation != null) {
            manager.cancel(operation)
            operation.cancel()
        }
    }

    /** 用一份完整清单覆盖：先撤掉老的，再按新的挂 */
    fun replaceAll(context: Context, alarms: List<JSONObject>) {
        val old = readAlarms(context)
        for (alarm in old) cancel(context, alarm.optInt("id", 0))
        val array = JSONArray()
        for (alarm in alarms) {
            if (alarm.optLong("at", 0L) <= System.currentTimeMillis()) continue
            array.put(alarm)
        }
        prefs(context).edit().putString(KEY_ALARMS, array.toString()).apply()
        for (alarm in alarms) {
            val at = alarm.optLong("at", 0L)
            if (at <= System.currentTimeMillis()) continue
            scheduleOne(
                context,
                alarm.optInt("id", 0),
                alarm.optString("title", "倒计时"),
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

    /** 开机后照着重挂（过点的一次性闹钟直接丢掉） */
    fun restoreAfterBoot(context: Context) {
        val alarms = readAlarms(context)
        val now = System.currentTimeMillis()
        val alive = alarms.filter { it.optLong("at", 0L) > now }
        val array = JSONArray()
        alive.forEach { array.put(it) }
        prefs(context).edit().putString(KEY_ALARMS, array.toString()).apply()
        for (alarm in alive) {
            scheduleOne(
                context,
                alarm.optInt("id", 0),
                alarm.optString("title", "倒计时"),
                alarm.optString("body", ""),
                alarm.optLong("at", 0L)
            )
        }
    }

    /**
     * 提醒自检：把「通知权限 / 通道设置 / 精确闹钟权限 / 已排闹钟」四件事读出来给 Dart 侧
     *
     * 真机上「明明开了通知却没弹」的常见原因是这几项里某一项被 ROM 或用户改掉了，
     * 光靠文案让用户自己去翻设置等于没查，这里直接把真实状态读出来。
     */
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
            put("channelSound", channel?.sound != null)
            put("channelVibration", channel?.shouldVibrate() ?: false)
            put("channelLockscreen", channel?.lockscreenVisibility ?: -1)
            put("canExact", canScheduleExact(context))
            put("batteryUnrestricted", batteryUnrestricted(context))
            put("aggressiveRom", isAggressiveRom())
            put("romName", romName())
            put("alarmCount", alarms.size)
            put("nearestAt", nearest)
            put("now", System.currentTimeMillis())
        }
    }

    /** 直达「闹钟与提醒」权限页（精确闹钟被关时给一条退路） */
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

    /** 自检用：15 秒后挂一条真闹钟，走完整的「AlarmManager → 接收器 → 通知」链路 */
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
        val content = PendingIntent.getActivity(context, 9000, open, openFlags)
        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_countdown_notify)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(content)
        NotificationManagerCompat.from(context).notify(id, builder.build())
    }
}
