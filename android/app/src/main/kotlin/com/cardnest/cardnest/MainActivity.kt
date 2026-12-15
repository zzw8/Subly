package com.cardnest.cardnest

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import android.view.animation.DecelerateInterpolator
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private val channelName = "com.cardnest.cardnest/notifications"
    private val widgetChannelName = "com.cardnest.cardnest/widgets"
    private val backupChannelName = "com.cardnest.cardnest/backup"
    private val updaterChannelName = "com.cardnest.cardnest/updater"
    private val mediaChannelName = "com.cardnest.cardnest/media"
    private val permissionRequestCode = 1001
    private val createBackupRequestCode = 2001
    private val openBackupRequestCode = 2002
    private val prefsName = "subly_alarms"
    private val prefsKeyIds = "alarm_ids"
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingBackupResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null
    private var updaterChannel: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { splashScreenView ->
                splashScreenView.animate()
                    .alpha(0f)
                    .scaleX(1.06f)
                    .scaleY(1.06f)
                    .setDuration(220L)
                    .setInterpolator(DecelerateInterpolator())
                    .withEndAction {
                        splashScreenView.remove()
                    }
                    .start()
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> handleRequestPermission(result)
                    "showNow" -> {
                        val id = (call.argument<Number>("id") ?: 9999).toInt()
                        val title = call.argument<String>("title") ?: "订记 Subly"
                        val body = call.argument<String>("body") ?: ""
                        RenewalAlarmReceiver.showNotification(this, id, title, body)
                        result.success(true)
                    }
                    "rescheduleAll" -> {
                        val items = call.argument<List<Map<String, Any>>>("items") ?: emptyList()
                        rescheduleAll(items)
                        result.success(true)
                    }
                    "cacheBrandIcons" -> {
                        @Suppress("UNCHECKED_CAST")
                        val icons = call.arguments as? Map<String, ByteArray> ?: emptyMap()
                        icons.forEach { (key, bytes) ->
                            LiveIslandNotificationHelper.saveIconPng(this, key, bytes)
                        }
                        result.success(true)
                    }
                    "showLiveIsland" -> {
                        val appsJson = call.argument<String>("appsJson") ?: "[]"
                        val title = call.argument<String>("title") ?: "今日待续费"
                        val body = call.argument<String>("body") ?: ""
                        val shortChip = call.argument<String>("shortChip") ?: "今日续费"
                        val totalText = call.argument<String>("totalText") ?: ""
                        LiveIslandNotificationHelper.showLiveIsland(
                            context = this,
                            appsJson = appsJson,
                            title = title,
                            body = body,
                            shortChipText = shortChip,
                            totalText = totalText
                        )
                        result.success(true)
                    }
                    "cancelLiveIsland" -> {
                        LiveIslandNotificationHelper.cancelLiveIsland(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateWidgets" -> {
                        @Suppress("UNCHECKED_CAST")
                        val payload = call.arguments as? Map<String, Any> ?: emptyMap()
                        SublyWidgetUpdater.saveAndRefreshAll(this, payload)
                        result.success(true)
                    }
                    "isPinSupported" -> {
                        result.success(SublyWidgetUpdater.isPinSupported(this))
                    }
                    "requestPinWidget" -> {
                        val type = call.argument<String>("type") ?: "compact"
                        result.success(SublyWidgetUpdater.requestPinWidget(this, type))
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, backupChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveBackupFile" -> {
                        val filename = call.argument<String>("filename") ?: "subly-backup.json"
                        val content = call.argument<String>("content") ?: ""
                        pendingBackupResult?.success(false)
                        pendingBackupResult = result
                        pendingSaveContent = content
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, filename)
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, createBackupRequestCode)
                    }
                    "pickBackupFile" -> {
                        pendingBackupResult?.success(null)
                        pendingBackupResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("application/json", "text/plain", "application/octet-stream")
                            )
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, openBackupRequestCode)
                    }
                    "saveAutoBackup" -> {
                        val content = call.argument<String>("content") ?: ""
                        val tag = call.argument<String>("tag") ?: "auto"
                        result.success(saveAutoSafetyBackupFile(content, tag))
                    }
                    "readAutoBackup" -> {
                        result.success(readAutoSafetyBackupFile())
                    }
                    else -> result.notImplemented()
                }
            }

        updaterChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannelName)
        updaterChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppVersion" -> {
                    try {
                        val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(
                                packageName,
                                PackageManager.PackageInfoFlags.of(0)
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            pkgInfo.longVersionCode.toInt()
                        } else {
                            @Suppress("DEPRECATION")
                            pkgInfo.versionCode
                        }
                        result.success(
                            mapOf(
                                "versionName" to (pkgInfo.versionName ?: "1.3.0"),
                                "versionCode" to code
                            )
                        )
                    } catch (e: Exception) {
                        result.success(mapOf("versionName" to "1.3.0", "versionCode" to 6))
                    }
                }
                "openUrl" -> {
                    val url = call.argument<String>("url")
                    if (url.isNullOrBlank()) {
                        result.success(false)
                    } else {
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                }
                "downloadAndInstallApk" -> {
                    val url = call.argument<String>("url")
                    val sha256 = call.argument<String>("sha256")
                    val fileName = call.argument<String>("fileName") ?: "Subly-update.apk"
                    if (url.isNullOrBlank()) {
                        result.error("INVALID_URL", "Missing APK URL", null)
                    } else {
                        downloadAndInstallApk(url, sha256, fileName, result)
                    }
                }
                "installLocalApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath.isNullOrBlank()) {
                        result.success(mapOf("status" to "MISSING_FILE"))
                    } else {
                        val file = File(filePath)
                        if (!file.exists()) {
                            result.success(mapOf("status" to "MISSING_FILE"))
                        } else {
                            result.success(installApkFile(file))
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, mediaChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveImageToGallery" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "Subly-bill.png"
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                        } else {
                            Thread {
                                val ok = saveImageToGallery(bytes, fileName)
                                runOnUiThread { result.success(ok) }
                            }.start()
                        }
                    }
                    "shareImage" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "Subly-bill.png"
                        val text = call.argument<String>("text")
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                        } else {
                            val ok = shareImageBytes(bytes, fileName, text)
                            result.success(ok)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == createBackupRequestCode) {
            val cb = pendingBackupResult
            val content = pendingSaveContent
            pendingBackupResult = null
            pendingSaveContent = null
            if (cb == null) return
            val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (uri == null || content == null) {
                cb.success(false)
                return
            }
            try {
                contentResolver.openOutputStream(uri)?.use { out ->
                    out.write(content.toByteArray(Charsets.UTF_8))
                    out.flush()
                }
                cb.success(true)
            } catch (e: Exception) {
                cb.error("SAVE_FAILED", e.message, null)
            }
            return
        }
        if (requestCode == openBackupRequestCode) {
            val cb = pendingBackupResult
            pendingBackupResult = null
            if (cb == null) return
            val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (uri == null) {
                cb.success(null)
                return
            }
            try {
                val text = contentResolver.openInputStream(uri)
                    ?.bufferedReader(Charsets.UTF_8)
                    ?.use { it.readText() }
                cb.success(text)
            } catch (e: Exception) {
                cb.error("READ_FAILED", e.message, null)
            }
        }
    }

    private fun handleRequestPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (granted) {
                result.success(true)
            } else {
                pendingPermissionResult?.success(false)
                pendingPermissionResult = result
                requestPermissions(
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    permissionRequestCode
                )
            }
        } else {
            result.success(true)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == permissionRequestCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    private fun rescheduleAll(items: List<Map<String, Any>>) {
        RenewalAlarmReceiver.ensureChannel(this)
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val prefs = getSharedPreferences(prefsName, Context.MODE_PRIVATE)

        val previousIds = prefs.getStringSet(prefsKeyIds, emptySet()) ?: emptySet()
        for (rawId in previousIds) {
            val id = rawId.toIntOrNull() ?: continue
            val cancelIntent = Intent(this, RenewalAlarmReceiver::class.java)
            val pi = PendingIntent.getBroadcast(
                this,
                id,
                cancelIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarmManager.cancel(pi)
            pi.cancel()
        }

        val newIds = mutableSetOf<String>()
        for (item in items) {
            val id = (item["id"] as? Number)?.toInt() ?: continue
            val title = item["title"] as? String ?: continue
            val body = item["body"] as? String ?: ""
            val triggerAtMillis = (item["triggerAtMillis"] as? Number)?.toLong() ?: continue
            val isLiveIsland = item["isLiveIsland"] as? Boolean ?: false

            val intent = Intent(this, RenewalAlarmReceiver::class.java).apply {
                putExtra(RenewalAlarmReceiver.EXTRA_ID, id)
                putExtra(RenewalAlarmReceiver.EXTRA_TITLE, title)
                putExtra(RenewalAlarmReceiver.EXTRA_BODY, body)
                putExtra(RenewalAlarmReceiver.EXTRA_IS_LIVE_ISLAND, isLiveIsland)
                if (isLiveIsland) {
                    putExtra(RenewalAlarmReceiver.EXTRA_APPS_JSON, item["appsJson"] as? String ?: "[]")
                    putExtra(RenewalAlarmReceiver.EXTRA_SHORT_CHIP, item["shortChip"] as? String ?: "今日续费")
                    putExtra(RenewalAlarmReceiver.EXTRA_TOTAL_TEXT, item["totalText"] as? String ?: "")
                }
            }
            val pi = PendingIntent.getBroadcast(
                this,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            newIds.add(id.toString())
        }

        prefs.edit().putStringSet(prefsKeyIds, newIds).apply()
    }

    private fun autoBackupDir(): File {
        val dir = getExternalFilesDir("backups") ?: File(filesDir, "backups")
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun saveAutoSafetyBackupFile(content: String, tag: String): Boolean {
        if (content.isBlank()) return false
        return try {
            val dir = autoBackupDir()
            val latest = File(dir, "subly-auto-backup-latest.json")
            latest.writeText(content, Charsets.UTF_8)
            if (tag == "pre_update") {
                val preUpdate = File(dir, "subly-pre-update-backup.json")
                preUpdate.writeText(content, Charsets.UTF_8)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun readAutoSafetyBackupFile(): String? {
        return try {
            val dir = autoBackupDir()
            val preUpdate = File(dir, "subly-pre-update-backup.json")
            if (preUpdate.exists()) {
                val txt = preUpdate.readText(Charsets.UTF_8)
                if (txt.isNotBlank()) return txt
            }
            val latest = File(dir, "subly-auto-backup-latest.json")
            if (latest.exists()) {
                val txt = latest.readText(Charsets.UTF_8)
                if (txt.isNotBlank()) return txt
            }
            null
        } catch (_: Exception) {
            null
        }
    }

    private fun openRedirectAwareConnection(rawUrl: String): HttpURLConnection {
        var current = rawUrl
        for (hop in 0 until 6) {
            val conn = (URL(current).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = false
                connectTimeout = 15000
                readTimeout = 30000
                setRequestProperty("User-Agent", "Subly-Android/1.2")
            }
            val code = conn.responseCode
            if (code in 300..399) {
                val loc = conn.getHeaderField("Location")
                conn.disconnect()
                if (loc.isNullOrBlank()) throw Exception("Redirect missing Location ($code)")
                current = URL(URL(current), loc).toString()
                continue
            }
            return conn
        }
        throw Exception("Too many redirects")
    }

    private fun downloadAndInstallApk(
        url: String,
        expectedSha256: String?,
        fileName: String,
        result: MethodChannel.Result
    ) {
        Thread {
            try {
                val updateDir = File(cacheDir, "updates").apply { mkdirs() }
                updateDir.listFiles()?.forEach { old ->
                    if (old.name != fileName) old.delete()
                }
                val targetFile = File(updateDir, fileName)
                val tempFile = File(updateDir, "$fileName.part")
                if (tempFile.exists()) tempFile.delete()

                val conn = openRedirectAwareConnection(url)
                val code = conn.responseCode
                if (code !in 200..299) {
                    conn.disconnect()
                    runOnUiThread {
                        result.error("HTTP_$code", "HTTP status $code", null)
                    }
                    return@Thread
                }

                val total = conn.contentLengthLong.coerceAtLeast(-1L)
                val digest = MessageDigest.getInstance("SHA-256")
                var downloaded = 0L
                var lastEmit = 0L

                conn.inputStream.use { input ->
                    FileOutputStream(tempFile).use { output ->
                        val buffer = ByteArray(16 * 1024)
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            output.write(buffer, 0, read)
                            digest.update(buffer, 0, read)
                            downloaded += read
                            val now = System.currentTimeMillis()
                            if (now - lastEmit >= 120L || (total > 0 && downloaded >= total)) {
                                lastEmit = now
                                val pct = if (total > 0) ((downloaded * 100L) / total).toInt().coerceIn(0, 100) else 0
                                val rx = downloaded
                                val tot = total
                                runOnUiThread {
                                    updaterChannel?.invokeMethod(
                                        "onDownloadProgress",
                                        mapOf("received" to rx, "total" to tot, "percent" to pct)
                                    )
                                }
                            }
                        }
                        output.flush()
                    }
                }
                conn.disconnect()

                val actualHex = digest.digest().joinToString("") { "%02x".format(it) }
                val expected = expectedSha256?.trim()?.lowercase()
                if (!expected.isNullOrEmpty() && actualHex != expected) {
                    tempFile.delete()
                    runOnUiThread {
                        result.success(
                            mapOf(
                                "status" to "CHECKSUM_MISMATCH",
                                "actual" to actualHex
                            )
                        )
                    }
                    return@Thread
                }

                if (targetFile.exists()) targetFile.delete()
                if (!tempFile.renameTo(targetFile)) {
                    tempFile.copyTo(targetFile, overwrite = true)
                    tempFile.delete()
                }

                runOnUiThread {
                    result.success(installApkFile(targetFile))
                }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("DOWNLOAD_FAILED", e.message ?: "Download failed", null)
                }
            }
        }.start()
    }

    private fun installApkFile(apkFile: File): Map<String, Any> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            val settingsIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(settingsIntent)
            return mapOf(
                "status" to "PERMISSION_REQUIRED",
                "filePath" to apkFile.absolutePath
            )
        }
        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", apkFile)
        val installIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(installIntent)
        return mapOf(
            "status" to "INSTALLING",
            "filePath" to apkFile.absolutePath
        )
    }

    private fun saveImageToGallery(bytes: ByteArray, fileName: String): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                    put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/Subly")
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                    ?: return false
                contentResolver.openOutputStream(uri)?.use { out ->
                    out.write(bytes)
                    out.flush()
                } ?: return false
                val doneValues = ContentValues().apply {
                    put(MediaStore.Images.Media.IS_PENDING, 0)
                }
                contentResolver.update(uri, doneValues, null, null)
                true
            } else {
                val dir = getExternalFilesDir(Environment.DIRECTORY_PICTURES) ?: return false
                if (!dir.exists()) dir.mkdirs()
                val file = File(dir, fileName)
                FileOutputStream(file).use { it.write(bytes) }
                MediaScannerConnection.scanFile(this, arrayOf(file.absolutePath), arrayOf("image/png"), null)
                true
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun shareImageBytes(bytes: ByteArray, fileName: String, text: String?): Boolean {
        return try {
            val shareDir = File(cacheDir, "shares").apply { mkdirs() }
            val file = File(shareDir, fileName)
            FileOutputStream(file).use { it.write(bytes) }
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (!text.isNullOrBlank()) {
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val chooser = Intent.createChooser(sendIntent, "分享订阅账单卡片").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(chooser)
            true
        } catch (_: Exception) {
            false
        }
    }
}
