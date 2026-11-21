package com.example.studyapp

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.exifinterface.media.ExifInterface
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.util.zip.ZipEntry
import java.util.zip.ZipInputStream
import java.util.zip.ZipOutputStream

class MainActivity : FlutterFragmentActivity() {
    private val shareChannel = "com.example.studyapp/share"
    private val linkChannel = "com.example.studyapp/link"
    private val imageChannel = "com.example.studyapp/image"
    private val transferChannel = "com.example.studyapp/transfer"
    private val ledgerChannel = "com.example.studyapp/ledger"
    private val countdownChannel = "com.example.studyapp/countdown"
    private val memoChannel = "com.example.studyapp/memo"
    private val focusChannel = "com.example.studyapp/focus"
    private val mistakeChannel = "com.example.studyapp/mistake"
    private val permissionChannel = "com.example.studyapp/permissions"

    private val pickRequest = 2001
    private val captureRequest = 2002
    private val pickFileRequest = 2003
    private val notifPermissionRequest = 2004
    private val pickDocRequest = 2005
    private val pickZipRequest = 2006

    private var pendingNotifResult: MethodChannel.Result? = null

    private var pendingImageResult: MethodChannel.Result? = null
    private var pendingCaptureFile: File? = null
    private var pendingFileResult: MethodChannel.Result? = null

    /** 账单导入：选一个 xlsx / csv，复制到 cache 再把路径交回 Dart */
    private var pendingDocResult: MethodChannel.Result? = null

    /** 账本通道：落在这里，便于启动时取出快捷方式、以及弹指纹验证 */
    private var ledgerMethodChannel: MethodChannel? = null
    private var pendingLedgerResult: MethodChannel.Result? = null
    private var pendingShortcut: String? = null

    /** 专注通道：点「到点提醒」进应用时要能直接切到专注页 */
    private var focusMethodChannel: MethodChannel? = null
    private var pendingFocusOpen = false

    /** 错题通道：点复习提醒进应用时要直接落到「今天要重做」 */
    private var mistakeMethodChannel: MethodChannel? = null
    private var pendingMistakeOpen = false

    /** 错题备份导入：选一个 zip，解出 mistake.json 与图片 */
    private var pendingZipResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // 冷启动：桌面快捷方式会把 shortcut 放进 intent
        pendingShortcut = intent?.getStringExtra("shortcut")
        // 点番茄提醒进来：通知的 PendingIntent 带 route_focus
        pendingFocusOpen = intent?.getBooleanExtra("route_focus", false) == true
            || intent?.getStringExtra("route") == "focus"
        pendingMistakeOpen = intent?.getBooleanExtra("route_mistake", false) == true
            || intent?.getStringExtra("route") == "mistake"
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val focus = intent.getBooleanExtra("route_focus", false) ||
            intent.getStringExtra("route") == "focus"
        if (focus) {
            val channel = focusMethodChannel
            if (channel != null) {
                channel.invokeMethod("openFocus", null)
            } else {
                pendingFocusOpen = true
            }
        }
        val mistake = intent.getBooleanExtra("route_mistake", false) ||
            intent.getStringExtra("route") == "mistake"
        if (mistake) {
            val channel = mistakeMethodChannel
            if (channel != null) {
                channel.invokeMethod("openMistake", null)
            } else {
                pendingMistakeOpen = true
            }
        }
        val shortcut = intent.getStringExtra("shortcut") ?: return
        val channel = ledgerMethodChannel
        if (channel != null) {
            channel.invokeMethod("shortcut", shortcut)
        } else {
            pendingShortcut = shortcut
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        CountdownAlarms.ensureChannel(this)
        // 倒计时：通知权限 + 闹钟排期 + 桌面小组件
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, countdownChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasNotificationPermission" ->
                        result.success(CountdownAlarms.hasNotificationPermission(this))
                    "requestNotificationPermission" ->
                        requestNotifPermission(result)
                    "schedule" -> {
                        val id = call.argument<Int>("id") ?: 0
                        val title = call.argument<String>("title") ?: "倒计时"
                        val body = call.argument<String>("body") ?: ""
                        val at = call.argument<Long>("at") ?: 0L
                        if (at <= 0L) {
                            result.error("bad_time", "提醒时间不对", null)
                            return@setMethodCallHandler
                        }
                        CountdownAlarms.ensureChannel(this)
                        CountdownAlarms.scheduleOne(this, id, title, body, at)
                        result.success(true)
                    }
                    "cancel" -> {
                        CountdownAlarms.cancel(this, call.argument<Int>("id") ?: 0)
                        result.success(true)
                    }
                    "syncAlarms" -> {
                        val raw = call.argument<List<*>>("alarms") ?: emptyList<Any?>()
                        val alarms = raw.mapNotNull { item ->
                            (item as? Map<*, *>)?.let { map ->
                                JSONObject().apply {
                                    put("id", (map["id"] as? Number)?.toInt() ?: 0)
                                    put("eventId", map["eventId"] as? String ?: "")
                                    put("title", map["title"] as? String ?: "倒计时")
                                    put("body", map["body"] as? String ?: "")
                                    put("at", (map["at"] as? Number)?.toLong() ?: 0L)
                                }
                            }
                        }
                        CountdownAlarms.ensureChannel(this)
                        CountdownAlarms.replaceAll(this, alarms)
                        result.success(true)
                    }
                    "updateWidgets" -> {
                        val json = call.argument<String>("json") ?: ""
                        if (json.isNotEmpty()) CountdownWidgets.writeSnapshot(this, json)
                        CountdownWidgets.refreshAll(this)
                        result.success(true)
                    }
                    "diagnose" ->
                        result.success(CountdownAlarms.diagnose(this).toString())
                    "testAlarm" -> {
                        CountdownAlarms.scheduleProbe(
                            this,
                            call.argument<String>("title") ?: "寻烬工具箱 · 测试提醒",
                            call.argument<String>("body") ?: "这条是自检通知，15 秒后自动弹出"
                        )
                        result.success(true)
                    }
                    "openExactAlarmSettings" -> {
                        CountdownAlarms.openExactAlarmSettings(this)
                        result.success(true)
                    }
                    "openAutoStartSettings" ->
                        result.success(CountdownAlarms.openAutoStartSettings(this))
                    "openBatterySettings" -> {
                        CountdownAlarms.openBatterySettings(this)
                        result.success(true)
                    }
                    "openNotificationSettings" -> {
                        runCatching {
                            startActivity(
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                            )
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // 便签：待办到期提醒（通知权限复用上面那套申请流程，排期走自己的 MemoAlarms）
        MemoAlarms.ensureChannel(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, memoChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasNotificationPermission" ->
                        result.success(MemoAlarms.hasNotificationPermission(this))
                    "requestNotificationPermission" ->
                        requestNotifPermission(result)
                    "syncAlarms" -> {
                        val raw = call.argument<List<*>>("alarms") ?: emptyList<Any?>()
                        val alarms = raw.mapNotNull { item ->
                            (item as? Map<*, *>)?.let { map ->
                                JSONObject().apply {
                                    put("id", (map["id"] as? Number)?.toInt() ?: 0)
                                    put("memoId", map["memoId"] as? String ?: "")
                                    put("title", map["title"] as? String ?: "待办提醒")
                                    put("body", map["body"] as? String ?: "")
                                    put("at", (map["at"] as? Number)?.toLong() ?: 0L)
                                }
                            }
                        }
                        MemoAlarms.ensureChannel(this)
                        MemoAlarms.replaceAll(this, alarms)
                        result.success(true)
                    }
                    "cancel" -> {
                        MemoAlarms.cancel(this, call.argument<Int>("id") ?: 0)
                        result.success(true)
                    }
                    "diagnose" -> result.success(MemoAlarms.diagnose(this).toString())
                    "testAlarm" -> {
                        MemoAlarms.scheduleProbe(
                            this,
                            call.argument<String>("title") ?: "寻烬工具箱 · 待办测试提醒",
                            call.argument<String>("body") ?: "这条是便签自检通知，15 秒后自动弹出"
                        )
                        result.success(true)
                    }
                    "openExactAlarmSettings" -> {
                        MemoAlarms.openExactAlarmSettings(this)
                        result.success(true)
                    }
                    "openNotificationSettings" -> {
                        runCatching {
                            startActivity(
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                            )
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // 学习专注：一轮到点的原生闹钟（通知权限仍复用上面那套申请流程）
        FocusAlarms.ensureChannel(this)
        focusMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, focusChannel)
        focusMethodChannel?.setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasNotificationPermission" ->
                        result.success(FocusAlarms.hasNotificationPermission(this))
                    "requestNotificationPermission" ->
                        requestNotifPermission(result)
                    "schedule" -> {
                        val endAt = (call.argument<Number>("endAt") ?: 0).toLong()
                        if (endAt <= 0L) {
                            result.error("bad_time", "结束时间不对", null)
                            return@setMethodCallHandler
                        }
                        FocusAlarms.schedule(
                            this,
                            endAt,
                            call.argument<String>("title") ?: "这一轮专注到点了",
                            call.argument<String>("body") ?: "",
                            call.argument<Boolean>("vibrateOnly") ?: false
                        )
                        result.success(true)
                    }
                    "cancel" -> {
                        FocusAlarms.cancel(this)
                        result.success(true)
                    }
                    "testReminder" -> {
                        FocusAlarms.notifyNow(
                            this,
                            call.argument<String>("title") ?: "这一轮专注到点了",
                            call.argument<String>("body") ?: "",
                            FocusAlarms.ALARM_ID,
                            call.argument<Boolean>("vibrateOnly") ?: false
                        )
                        result.success(true)
                    }
                    "takePendingOpen" -> {
                        val pending = pendingFocusOpen
                        pendingFocusOpen = false
                        result.success(pending)
                    }
                    "diagnose" -> result.success(FocusAlarms.diagnose(this).toString())
                    "openNotificationSettings" -> {
                        FocusAlarms.openNotificationSettings(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // 错题本：图片裁剪压缩 / 剪贴板取图 / zip 备份 / 复习提醒
        MistakeAlarms.ensureChannel(this)
        mistakeMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, mistakeChannel)
        mistakeMethodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "imagesDir" -> result.success(mistakeImagesDir().absolutePath)
                "processImage" -> {
                    runCatching {
                        processMistakeImage(
                            sourcePath = call.argument<String>("sourcePath") ?: "",
                            outName = call.argument<String>("outName") ?: "",
                            left = call.argument<Double>("left") ?: 0.0,
                            top = call.argument<Double>("top") ?: 0.0,
                            right = call.argument<Double>("right") ?: 1.0,
                            bottom = call.argument<Double>("bottom") ?: 1.0,
                            maxSide = call.argument<Int>("maxSide") ?: 1600,
                            quality = call.argument<Int>("quality") ?: 80,
                            deleteSource = call.argument<Boolean>("deleteSource") ?: true
                        )
                    }.onSuccess { name ->
                        result.success(name)
                    }.onFailure { error ->
                        result.error("process_failed", error.message ?: "图片处理失败", null)
                    }
                }
                "readClipboardImage" -> result.success(copyClipboardImage())
                "hasNotificationPermission" ->
                    result.success(MistakeAlarms.hasNotificationPermission(this))
                "requestNotificationPermission" ->
                    requestNotifPermission(result)
                "syncAlarms" -> {
                    val raw = call.argument<List<*>>("alarms") ?: emptyList<Any?>()
                    val alarms = raw.mapNotNull { item ->
                        (item as? Map<*, *>)?.let { map ->
                            JSONObject().apply {
                                put("id", (map["id"] as? Number)?.toInt() ?: 0)
                                put("mistakeId", map["mistakeId"] as? String ?: "")
                                put("title", map["title"] as? String ?: "错题该重做了")
                                put("body", map["body"] as? String ?: "")
                                put("at", (map["at"] as? Number)?.toLong() ?: 0L)
                            }
                        }
                    }
                    MistakeAlarms.ensureChannel(this)
                    MistakeAlarms.replaceAll(this, alarms)
                    result.success(alarms.size)
                }
                "alarmCount" -> result.success(MistakeAlarms.readAlarms(this).size)
                "testAlarm" -> {
                    MistakeAlarms.scheduleProbe(
                        this,
                        call.argument<String>("title") ?: "寻烬工具箱 · 错题复习测试",
                        call.argument<String>("body") ?: "这条是错题本自检通知，15 秒后自动弹出"
                    )
                    result.success(true)
                }
                "openNotificationSettings" -> {
                    runCatching {
                        startActivity(
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                            }
                        )
                    }
                    result.success(true)
                }
                "takePendingOpen" -> {
                    val pending = pendingMistakeOpen
                    pendingMistakeOpen = false
                    result.success(pending)
                }
                "exportZip" -> {
                    runCatching {
                        exportMistakeZip(
                            json = call.argument<String>("json") ?: "",
                            images = call.argument<List<*>>("images") ?: emptyList<Any?>(),
                            fileName = call.argument<String>("fileName") ?: "寻烬-错题本备份.zip"
                        )
                    }.onSuccess { path ->
                        result.success(path)
                    }.onFailure { error ->
                        result.error("zip_failed", error.message ?: "打包失败", null)
                    }
                }
                "importZip" -> {
                    if (pendingZipResult != null) {
                        result.error("busy", "上一次还没结束", null)
                        return@setMethodCallHandler
                    }
                    pendingZipResult = result
                    runCatching {
                        val open = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf(
                                    "application/zip",
                                    "application/x-zip-compressed",
                                    "application/octet-stream"
                                )
                            )
                        }
                        startActivityForResult(open, pickZipRequest)
                    }.onFailure { error ->
                        pendingZipResult = null
                        result.error("pick_failed", error.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        // 记账：指纹/面容解锁 + 桌面快捷方式入口 + 固定支出月度提醒
        LedgerAlarms.ensureChannel(this)
        ledgerMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ledgerChannel)
        ledgerMethodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "isBiometricAvailable" -> result.success(canUseBiometric())
                "authenticate" -> authenticateLedger(
                    result,
                    call.argument<String>("title") ?: "解锁记账",
                    call.argument<String>("subtitle") ?: "",
                    call.argument<String>("cancel") ?: "取消"
                )
                "pendingShortcut" -> {
                    val shortcut = pendingShortcut
                    pendingShortcut = null
                    result.success(shortcut)
                }
                "hasNotificationPermission" -> result.success(LedgerAlarms.hasNotificationPermission(this))
                "requestNotificationPermission" -> requestNotifPermission(result)
                "syncAlarms" -> {
                    val raw = call.argument<List<*>>("alarms") ?: emptyList<Any?>()
                    val alarms = raw.mapNotNull { item ->
                        (item as? Map<*, *>)?.let { map ->
                            JSONObject().apply {
                                put("id", (map["id"] as? Number)?.toInt() ?: 0)
                                put("title", map["title"] as? String ?: "固定支出提醒")
                                put("body", map["body"] as? String ?: "")
                                put("at", (map["at"] as? Number)?.toLong() ?: 0L)
                            }
                        }
                    }
                    LedgerAlarms.ensureChannel(this)
                    LedgerAlarms.replaceAll(this, alarms)
                    result.success(alarms.size)
                }
                "diagnoseAlarms" -> result.success(LedgerAlarms.diagnose(this).toString())
                "testAlarm" -> {
                    LedgerAlarms.scheduleProbe(
                        this,
                        call.argument<String>("title") ?: "寻烬工具箱 · 固定支出测试提醒",
                        call.argument<String>("body") ?: "这条是记账自检通知，15 秒后自动弹出"
                    )
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        // 应用权限：「我的」页那张权限表只查四个真会变的授权，缺一个就跳系统页去补
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, permissionChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "snapshot" -> result.success(permissionSnapshot())
                    "open" -> result.success(
                        openPermissionTarget(call.argument<String>("target") ?: "")
                    )
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareText" -> {
                        val title = call.argument<String>("title") ?: ""
                        val text = call.argument<String>("text") ?: ""
                        if (text.isEmpty()) {
                            result.error("empty", "没有可分享的内容", null)
                            return@setMethodCallHandler
                        }
                        runCatching {
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_SUBJECT, title)
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            startActivity(Intent.createChooser(send, "分享到"))
                        }.onSuccess {
                            result.success(true)
                        }.onFailure { error ->
                            result.error("share_failed", error.message, null)
                        }
                    }
                    "shareImage" -> {
                        val title = call.argument<String>("title") ?: ""
                        val bytes = call.argument<ByteArray>("bytes")
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("empty", "图片是空的", null)
                            return@setMethodCallHandler
                        }
                        runCatching {
                            val dir = File(cacheDir, "images")
                            if (!dir.exists()) {
                                dir.mkdirs()
                            }
                            val file = File(dir, "note_${System.currentTimeMillis()}.png")
                            file.writeBytes(bytes)
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = "image/png"
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_SUBJECT, title)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivity(Intent.createChooser(send, "分享到"))
                        }.onSuccess {
                            result.success(true)
                        }.onFailure { error ->
                            result.error("share_failed", error.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, linkChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "openUrl") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val url = call.argument<String>("url") ?: ""
                if (url.isEmpty()) {
                    result.error("empty", "链接是空的", null)
                    return@setMethodCallHandler
                }
                runCatching {
                    val view = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(view)
                }.onSuccess {
                    result.success(true)
                }.onFailure { error ->
                    result.error("open_failed", error.message, null)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, imageChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickImage" -> {
                        if (pendingImageResult != null) {
                            result.error("busy", "上一次还没结束", null)
                            return@setMethodCallHandler
                        }
                        pendingImageResult = result
                        runCatching {
                            val pick = Intent(Intent.ACTION_GET_CONTENT).apply {
                                type = "image/*"
                                addCategory(Intent.CATEGORY_OPENABLE)
                            }
                            startActivityForResult(Intent.createChooser(pick, "选择图片"), pickRequest)
                        }.onFailure { error ->
                            pendingImageResult = null
                            result.error("pick_failed", error.message, null)
                        }
                    }
                    "takePhoto" -> {
                        if (pendingImageResult != null) {
                            result.error("busy", "上一次还没结束", null)
                            return@setMethodCallHandler
                        }
                        pendingImageResult = result
                        runCatching {
                            val target = File(imagesDir(), "photo_${System.currentTimeMillis()}.jpg")
                            pendingCaptureFile = target
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                target
                            )
                            val capture = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                                putExtra(MediaStore.EXTRA_OUTPUT, uri)
                                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivityForResult(capture, captureRequest)
                        }.onFailure { error ->
                            pendingImageResult = null
                            result.error("camera_failed", "打不开系统相机：${error.message}", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, transferChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "cacheDir" -> result.success(cacheDir.absolutePath)
                    "backupsDir" -> result.success(backupsDir().absolutePath)
                    "noteImagesDir" -> result.success(imagesDir().absolutePath)
                    "saveToDownloads" -> {
                        val path = call.argument<String>("path") ?: ""
                        val name = call.argument<String>("name") ?: File(path).name
                        val mime = call.argument<String>("mime") ?: "application/octet-stream"
                        val source = File(path)
                        if (path.isEmpty() || !source.exists() || source.length() <= 0L) {
                            result.error("missing_source", "要保存的文件不存在或是空的", null)
                            return@setMethodCallHandler
                        }
                        Thread {
                            val outcome = runCatching { saveToDownloads(source, name, mime) }
                            runOnUiThread {
                                outcome.onSuccess { result.success(it) }
                                    .onFailure { result.error("save_failed", "保存到下载目录失败：${it.message}", null) }
                            }
                        }.start()
                    }
                    "saveImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val rawExt = call.argument<String>("ext") ?: "jpg"
                        val ext = rawExt.lowercase().filter { it.isLetterOrDigit() }.ifEmpty { "jpg" }
                        if (bytes == null || bytes.isEmpty()) {
                            result.error("empty", "图片是空的", null)
                            return@setMethodCallHandler
                        }
                        runCatching {
                            // 与插入图片同一个目录，路径风格一致，备份/清理都在一起
                            val target = File(
                                imagesDir(),
                                "import_${System.currentTimeMillis()}_${bytes.size}.$ext"
                            )
                            target.writeBytes(bytes)
                            target.absolutePath
                        }.onSuccess {
                            result.success(it)
                        }.onFailure { error ->
                            result.error("save_failed", error.message, null)
                        }
                    }
                    "shareFile" -> {
                        val path = call.argument<String>("path") ?: ""
                        val mime = call.argument<String>("mime") ?: "application/octet-stream"
                        val title = call.argument<String>("title") ?: "导出文件"
                        if (path.isEmpty()) {
                            result.error("empty", "文件路径是空的", null)
                            return@setMethodCallHandler
                        }
                        runCatching {
                            val file = File(path)
                            if (!file.exists() || file.length() <= 0L) {
                                throw IllegalStateException("文件没写成功")
                            }
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val send = Intent(Intent.ACTION_SEND).apply {
                                type = mime
                                putExtra(Intent.EXTRA_STREAM, uri)
                                putExtra(Intent.EXTRA_SUBJECT, title)
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                clipData = ClipData.newRawUri(title, uri)
                            }
                            startActivity(Intent.createChooser(send, "分享到"))
                        }.onSuccess {
                            result.success(true)
                        }.onFailure { error ->
                            result.error("share_failed", error.message, null)
                        }
                    }
                    "pickFile" -> {
                        if (pendingFileResult != null) {
                            result.error("busy", "上一次还没结束", null)
                            return@setMethodCallHandler
                        }
                        pendingFileResult = result
                        runCatching {
                            val open = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                                putExtra(
                                    Intent.EXTRA_MIME_TYPES,
                                    arrayOf(
                                        "application/json",
                                        "text/plain",
                                        "application/octet-stream"
                                    )
                                )
                            }
                            startActivityForResult(open, pickFileRequest)
                        }.onFailure { error ->
                            pendingFileResult = null
                            result.error("pick_failed", error.message, null)
                        }
                    }
                    "pickDocument" -> {
                        if (pendingDocResult != null) {
                            result.error("busy", "上一次还没结束", null)
                            return@setMethodCallHandler
                        }
                        pendingDocResult = result
                        runCatching {
                            val anyFile = call.argument<Boolean>("anyFile") == true
                            val open = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                                if (!anyFile) {
                                    putExtra(
                                        Intent.EXTRA_MIME_TYPES,
                                        arrayOf(
                                            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                                            "application/vnd.ms-excel",
                                            "text/csv",
                                            "text/comma-separated-values",
                                            "application/octet-stream"
                                        )
                                    )
                                }
                            }
                            startActivityForResult(open, pickDocRequest)
                        }.onFailure { error ->
                            pendingDocResult = null
                            result.error("pick_failed", error.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun displayNameOf(uri: Uri): String {
        val fallback = uri.lastPathSegment ?: "tree.json"
        return runCatching {
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0 && cursor.moveToFirst()) {
                    cursor.getString(index) ?: fallback
                } else {
                    fallback
                }
            } ?: fallback
        }.getOrDefault(fallback)
    }

    /** 全量备份的本机留档目录（`filesDir/backups`）。卸载 App 会一起清掉。 */
    private fun backupsDir(): File {
        val dir = File(filesDir, "backups")
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun imagesDir(): File {
        val dir = File(filesDir, "note_images")
        if (!dir.exists()) {
            dir.mkdirs()
        }
        return dir
    }

    private fun copyToImages(uri: Uri): String? {
        return runCatching {
            val ext = when (contentResolver.getType(uri)) {
                "image/png" -> "png"
                "image/webp" -> "webp"
                "image/gif" -> "gif"
                else -> "jpg"
            }
            val target = File(imagesDir(), "pick_${System.currentTimeMillis()}.$ext")
            contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { output ->
                    input.copyTo(output)
                }
            } ?: return null
            if (target.length() <= 0L) {
                target.delete()
                return null
            }
            target.absolutePath
        }.getOrNull()
    }

    // ---------- 错题本：图片 / 剪贴板 / zip ----------

    private fun mistakeImagesDir(): File {
        val dir = File(filesDir, "mistake_images")
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun safeOutName(raw: String): String {
        val cleaned = raw.lowercase().replace(Regex("[^a-z0-9_-]"), "")
        return if (cleaned.isEmpty()) "m_${System.currentTimeMillis()}" else cleaned.take(64)
    }

    /**
     * 错题图：EXIF 方向归一 → 按比例裁 → 长边压到 maxSide → JPEG 质量压到 quality。
     * 返回落盘后的文件名（不含目录），Dart 侧用 imagesDir + 文件名拼路径。
     */
    private fun processMistakeImage(
        sourcePath: String,
        outName: String,
        left: Double,
        top: Double,
        right: Double,
        bottom: Double,
        maxSide: Int,
        quality: Int,
        deleteSource: Boolean,
    ): String {
        val source = File(sourcePath)
        require(source.exists() && source.length() > 0L) { "原图不存在" }

        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(source.absolutePath, bounds)
        var width = bounds.outWidth
        var height = bounds.outHeight
        require(width > 0 && height > 0) { "原图读不出来" }

        var sample = 1
        val cap = maxSide.coerceAtLeast(600) * 2
        while (width / sample > cap || height / sample > cap) {
            sample *= 2
        }
        val decodeOptions = BitmapFactory.Options().apply {
            inSampleSize = sample
        }
        val decoded = BitmapFactory.decodeFile(source.absolutePath, decodeOptions)
            ?: throw IllegalStateException("原图解码失败")
        var bitmap = decoded

        val orientation = runCatching {
            ExifInterface(source).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL
            )
        }.getOrDefault(ExifInterface.ORIENTATION_NORMAL)
        bitmap = orientMistakeBitmap(bitmap, orientation)

        width = bitmap.width
        height = bitmap.height
        val l = (width * left.coerceIn(0.0, 1.0)).toInt().coerceIn(0, width - 1)
        val t = (height * top.coerceIn(0.0, 1.0)).toInt().coerceIn(0, height - 1)
        val r = (width * right.coerceIn(0.0, 1.0)).toInt().coerceIn(l + 1, width)
        val b = (height * bottom.coerceIn(0.0, 1.0)).toInt().coerceIn(t + 1, height)
        val cropped = if (l == 0 && t == 0 && r == width && b == height) {
            bitmap
        } else {
            Bitmap.createBitmap(bitmap, l, t, r - l, b - t)
        }

        val maxDim = maxOf(cropped.width, cropped.height)
        val scaled = if (maxDim > maxSide) {
            val ratio = maxSide.toFloat() / maxDim
            Bitmap.createScaledBitmap(
                cropped,
                (cropped.width * ratio).toInt().coerceAtLeast(1),
                (cropped.height * ratio).toInt().coerceAtLeast(1),
                true
            )
        } else {
            cropped
        }

        // JPEG 不支持透明：先铺白底，避免截图里的透明区域变黑
        val flattened = if (scaled.hasAlpha()) {
            Bitmap.createBitmap(scaled.width, scaled.height, Bitmap.Config.ARGB_8888).also { out ->
                Canvas(out).apply {
                    drawColor(Color.WHITE)
                    drawBitmap(scaled, 0f, 0f, null)
                }
            }
        } else {
            scaled
        }

        val name = safeOutName(outName)
        val target = File(mistakeImagesDir(), "$name.jpg")
        FileOutputStream(target).use { out ->
            flattened.compress(Bitmap.CompressFormat.JPEG, quality.coerceIn(30, 95), out)
        }
        if (target.length() <= 0L) {
            target.delete()
            throw IllegalStateException("压缩后的图片是空的")
        }

        if (flattened !== scaled) flattened.recycle()
        if (scaled !== cropped) scaled.recycle()
        if (cropped !== bitmap) cropped.recycle()
        bitmap.recycle()
        if (decoded !== bitmap) decoded.recycle()

        if (deleteSource && source.absolutePath != target.absolutePath) {
            val inside = source.absolutePath.startsWith(filesDir.absolutePath) ||
                source.absolutePath.startsWith(cacheDir.absolutePath)
            if (inside) source.delete()
        }
        return "$name.jpg"
    }

    private fun orientMistakeBitmap(source: Bitmap, orientation: Int): Bitmap {
        val degrees = when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> 0f
        }
        val mirror = orientation == ExifInterface.ORIENTATION_FLIP_HORIZONTAL ||
            orientation == ExifInterface.ORIENTATION_FLIP_VERTICAL ||
            orientation == ExifInterface.ORIENTATION_TRANSPOSE ||
            orientation == ExifInterface.ORIENTATION_TRANSVERSE
        if (degrees == 0f && !mirror) return source
        val matrix = Matrix()
        if (degrees != 0f) {
            matrix.postRotate(degrees, source.width / 2f, source.height / 2f)
        }
        if (mirror) {
            val flipX = orientation != ExifInterface.ORIENTATION_FLIP_VERTICAL
            val flipY = orientation != ExifInterface.ORIENTATION_FLIP_HORIZONTAL
            matrix.postScale(
                if (flipX) -1f else 1f,
                if (flipY) -1f else 1f,
                source.width / 2f,
                source.height / 2f
            )
        }
        return Bitmap.createBitmap(source, 0, 0, source.width, source.height, matrix, true)
            .also { if (it !== source) source.recycle() }
    }

    /** 剪贴板里是一张图（截图后复制）时，落成临时文件交给裁剪页 */
    private fun copyClipboardImage(): String? {
        return runCatching {
            val clipboard = getSystemService(ClipboardManager::class.java) ?: return null
            val clip = clipboard.primaryClip ?: return null
            if (clip.itemCount == 0) return null
            val uri = clip.getItemAt(0).uri ?: return null
            val ext = when (contentResolver.getType(uri)) {
                "image/png" -> "png"
                "image/webp" -> "webp"
                "image/gif" -> "gif"
                else -> "jpg"
            }
            val target = File(mistakeImagesDir(), "raw_clip_${System.currentTimeMillis()}.$ext")
            contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { output -> input.copyTo(output) }
            } ?: return null
            if (target.length() <= 0L) {
                target.delete()
                return null
            }
            target.absolutePath
        }.getOrNull()
    }

    private fun saveToDownloads(source: File, rawName: String, mime: String): String {
        val safeName = rawName.replace(Regex("[\\\\/:*?\"<>|]"), "_").ifBlank { "xunji_backup.xbk" }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, safeName)
                put(MediaStore.Downloads.MIME_TYPE, mime)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("系统没有给下载目录写入口")
            try {
                contentResolver.openOutputStream(uri)?.use { output ->
                    source.inputStream().use { input -> input.copyTo(output) }
                } ?: throw IllegalStateException("打不开下载目录的输出流")
                val done = ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }
                contentResolver.update(uri, done, null, null)
            } catch (error: Throwable) {
                runCatching { contentResolver.delete(uri, null, null) }
                throw error
            }
            return "下载/$safeName"
        }
        @Suppress("DEPRECATION")
        val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
        if (!dir.exists() && !dir.mkdirs()) throw IllegalStateException("建不出下载目录")
        val target = File(dir, safeName)
        source.inputStream().use { input -> target.outputStream().use { output -> input.copyTo(output) } }
        if (target.length() <= 0L) throw IllegalStateException("写出来的文件是空的")
        @Suppress("DEPRECATION")
        return target.absolutePath
    }

    private fun exportMistakeZip(json: String, images: List<*>, fileName: String): String {
        if (json.isEmpty()) throw IllegalArgumentException("备份内容是空的")
        val dir = File(cacheDir, "exports").apply { if (!exists()) mkdirs() }
        val safeName = fileName.replace(Regex("[\\\\/:*?\"<>|]"), "_")
        val target = File(dir, safeName)
        ZipOutputStream(FileOutputStream(target)).use { zip ->
            zip.putNextEntry(ZipEntry("mistake.json"))
            zip.write(json.toByteArray(Charsets.UTF_8))
            zip.closeEntry()
            for (raw in images) {
                val name = File(raw?.toString() ?: "").name
                if (name.isEmpty()) continue
                val file = File(mistakeImagesDir(), name)
                if (!file.exists() || file.length() <= 0L) continue
                zip.putNextEntry(ZipEntry("images/$name"))
                file.inputStream().use { input -> input.copyTo(zip) }
                zip.closeEntry()
            }
        }
        if (target.length() <= 0L) throw IllegalStateException("zip 是空的")
        return target.absolutePath
    }

    private fun extractMistakeZip(uri: Uri): Map<String, String> {
        val imports = File(cacheDir, "imports").apply { if (!exists()) mkdirs() }
        val temp = File(imports, "mistake_${System.currentTimeMillis()}.zip")
        contentResolver.openInputStream(uri)?.use { input ->
            temp.outputStream().use { output -> input.copyTo(output) }
        } ?: throw IllegalStateException("读不出 zip")

        var json = ""
        var totalImages = 0L
        ZipInputStream(temp.inputStream()).use { zip ->
            var entry = zip.nextEntry
            while (entry != null) {
                val name = entry.name ?: ""
                if (entry.isDirectory) {
                    zip.closeEntry()
                    entry = zip.nextEntry
                    continue
                }
                if (name == "mistake.json" || name.endsWith("/mistake.json")) {
                    json = String(zip.readBytes(), Charsets.UTF_8)
                } else if (name.startsWith("images/")) {
                    val base = File(name).name
                    if (base.isNotEmpty() && !base.contains('/') && !base.contains('\\')) {
                        val target = File(mistakeImagesDir(), base)
                        FileOutputStream(target).use { out -> zip.copyTo(out) }
                        totalImages += target.length()
                        if (totalImages > 150L * 1024L * 1024L) {
                            throw IllegalStateException("图片总量超过 150MB，先清理再恢复")
                        }
                    }
                }
                zip.closeEntry()
                entry = zip.nextEntry
            }
        }
        temp.delete()
        if (json.isEmpty()) throw IllegalStateException("这个 zip 里没有 mistake.json")
        return mapOf("name" to displayNameOf(uri), "json" to json)
    }

    @Deprecated("FlutterActivity 里仍然走 onActivityResult 取结果")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == pickRequest) {
            val result = pendingImageResult
            pendingImageResult = null
            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                val path = copyToImages(data.data!!)
                if (path == null) {
                    result?.error("copy_failed", "读取这张图片失败了", null)
                } else {
                    result?.success(path)
                }
            } else {
                result?.success(null)
            }
            return
        }
        if (requestCode == captureRequest) {
            val result = pendingImageResult
            pendingImageResult = null
            val file = pendingCaptureFile
            pendingCaptureFile = null
            if (resultCode == Activity.RESULT_OK && file != null && file.exists() && file.length() > 0L) {
                result?.success(file.absolutePath)
            } else {
                runCatching { file?.delete() }
                result?.success(null)
            }
            return
        }
        if (requestCode == pickFileRequest) {
            val result = pendingFileResult
            pendingFileResult = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                result?.success(null)
                return
            }
            runCatching {
                val name = displayNameOf(uri)
                val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                    ?: throw IllegalStateException("读不出文件内容")
                if (bytes.size > 32 * 1024 * 1024) {
                    throw IllegalArgumentException("文件超过 32MB，不支持这么大盘的树")
                }
                val text = String(bytes, Charsets.UTF_8)
                if (text.isEmpty()) {
                    throw IllegalStateException("文件是空的")
                }
                mapOf("name" to name, "content" to text)
            }.onSuccess { map ->
                result?.success(map)
            }.onFailure { error ->
                result?.error("read_failed", error.message, null)
            }
            return
        }
        if (requestCode == pickDocRequest) {
            val result = pendingDocResult
            pendingDocResult = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                result?.success(null)
                return
            }
            runCatching {
                val name = displayNameOf(uri)
                val ext = name.substringAfterLast('.', "xlsx").lowercase()
                    .filter { it.isLetterOrDigit() }.ifEmpty { "xlsx" }
                val dir = File(cacheDir, "imports").apply { if (!exists()) mkdirs() }
                val target = File(dir, "bill_${System.currentTimeMillis()}.$ext")
                contentResolver.openInputStream(uri)?.use { input ->
                    target.outputStream().use { output -> input.copyTo(output) }
                } ?: throw IllegalStateException("读不出文件内容")
                if (target.length() <= 0L) {
                    target.delete()
                    throw IllegalStateException("文件是空的")
                }
                mapOf("name" to name, "path" to target.absolutePath)
            }.onSuccess { map ->
                result?.success(map)
            }.onFailure { error ->
                result?.error("read_failed", error.message, null)
            }
            return
        }
        if (requestCode == pickZipRequest) {
            val result = pendingZipResult
            pendingZipResult = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                result?.success(null)
                return
            }
            runCatching { extractMistakeZip(uri) }.onSuccess { map ->
                result?.success(map)
            }.onFailure { error ->
                result?.error("read_failed", error.message, null)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    // ---------- 倒计时：通知权限 ----------

    private fun requestNotifPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            // 13 之前没有运行时权限，只要通知没被整体关掉就算有
            result.success(CountdownAlarms.hasNotificationPermission(this))
            return
        }
        if (CountdownAlarms.hasNotificationPermission(this)) {
            result.success(true)
            return
        }
        if (pendingNotifResult != null) {
            result.error("busy", "上一次授权还没结束", null)
            return
        }
        pendingNotifResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
            notifPermissionRequest
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == notifPermissionRequest) {
            val result = pendingNotifResult
            pendingNotifResult = null
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            result?.success(granted && CountdownAlarms.hasNotificationPermission(this))
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    // ---------- 记账：生物识别 ----------

    private fun canUseBiometric(): Boolean {
        val manager = BiometricManager.from(this)
        return manager.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_WEAK) ==
            BiometricManager.BIOMETRIC_SUCCESS
    }

    // ---------- 应用权限：四项状态 + 跳系统设置 ----------

    /**
     * 权限页要的四项：通知、精确闹钟、省电白名单、生物识别。
     * 其余声明过的权限（震动、开机自启）系统不给查询入口，页面上归到「其他权限」。
     */
    private fun permissionSnapshot(): Map<String, Any> {
        val power = getSystemService(PowerManager::class.java)
        val batteryUnrestricted =
            power?.isIgnoringBatteryOptimizations(packageName) ?: false
        return mapOf(
            "notifications" to CountdownAlarms.hasNotificationPermission(this),
            "exactAlarm" to CountdownAlarms.canScheduleExact(this),
            "batteryUnrestricted" to batteryUnrestricted,
            "biometric" to canUseBiometric(),
        )
    }

    /** 某一项点「去设置」：先试对应页，打不开就退到应用详情，别让点击变成死键 */
    private fun openPermissionTarget(target: String): Boolean {
        val direct: Intent? = when (target) {
            "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            "exactAlarm" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                Intent(
                    Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                    Uri.parse("package:$packageName")
                )
            } else {
                null
            }
            "battery" -> Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:$packageName")
            )
            "biometric" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                Intent(Settings.ACTION_BIOMETRIC_ENROLL)
            } else {
                Intent(Settings.ACTION_SECURITY_SETTINGS)
            }
            else -> null
        }
        if (direct != null) {
            direct.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (runCatching { startActivity(direct) }.isSuccess) return true
        }
        val fallback = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.parse("package:$packageName")
        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return runCatching { startActivity(fallback) }.isSuccess
    }

    private fun authenticateLedger(
        result: MethodChannel.Result,
        title: String,
        subtitle: String,
        cancel: String
    ) {
        if (pendingLedgerResult != null) {
            result.error("busy", "上一次验证还没结束", null)
            return
        }
        if (!canUseBiometric()) {
            // 没录入指纹/面容：交给 Dart 侧走「关闭锁并进入」的兜底，不在这里硬弹
            result.success(false)
            return
        }
        pendingLedgerResult = result
        val prompt = BiometricPrompt(
            this,
            ContextCompat.getMainExecutor(this),
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(authResult: BiometricPrompt.AuthenticationResult) {
                    pendingLedgerResult?.success(true)
                    pendingLedgerResult = null
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    pendingLedgerResult?.success(false)
                    pendingLedgerResult = null
                }

                override fun onAuthenticationFailed() {
                    // 单次指纹不匹配不结束整个流程，系统会让用户继续重试
                }
            }
        )
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setSubtitle(subtitle)
            .setNegativeButtonText(cancel)
            .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_WEAK)
            .build()
        prompt.authenticate(info)
    }
}
