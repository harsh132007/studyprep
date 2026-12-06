package com.example.studyprep

import android.accessibilityservice.AccessibilityService
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityWindowInfo
import android.view.inputmethod.InputMethodManager
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

object FocusGuardManager {
    private const val PREFS_NAME = "studyprep_focus_guard"
    private const val KEY_ACTIVE = "is_active"
    private const val KEY_END_TIME = "end_time_millis"
    private const val KEY_ENABLE_DND = "enable_dnd"
    private const val KEY_ENABLE_BLOCKER = "enable_blocker"
    private const val KEY_ALLOWED_PKGS = "allowed_packages"
    private const val KEY_PREV_DND = "prev_dnd_filter"
    private const val KEY_DND_LEVEL = "dnd_level"
    private const val KEY_BLOCKED_COUNT = "session_blocked_count"
    private const val KEY_BLOCKED_LOG = "session_blocked_log"
    private const val ALARM_REQUEST_CODE = 4201
    private const val NOTIF_CHANNEL_ID = "studyprep_focus_channel"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun isDndGranted(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return nm.isNotificationPolicyAccessGranted
    }

    fun isAccessibilityEnabled(context: Context): Boolean {
        val enabledServices = Settings.Secure.getString(
            context.contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        val serviceSimple = FocusAccessibilityService::class.java.simpleName
        val expectedFlat = "${context.packageName}/${FocusAccessibilityService::class.java.name}"
        val expectedShort = "${context.packageName}/.$serviceSimple"
        return enabledServices.split(':').any { entry ->
            entry.equals(expectedFlat, ignoreCase = true) ||
                entry.equals(expectedShort, ignoreCase = true) ||
                (entry.contains(context.packageName, ignoreCase = true) &&
                    entry.contains(serviceSimple, ignoreCase = true))
        }
    }

    fun isActive(context: Context): Boolean {
        val p = prefs(context)
        val active = p.getBoolean(KEY_ACTIVE, false)
        if (!active) return false
        val endTime = p.getLong(KEY_END_TIME, 0L)
        if (endTime > 0L && System.currentTimeMillis() >= endTime) {
            stopFocusGuard(context, showNotification = true)
            return false
        }
        return true
    }

    fun getEndTime(context: Context): Long = prefs(context).getLong(KEY_END_TIME, 0L)

    fun isDndEnabled(context: Context): Boolean = prefs(context).getBoolean(KEY_ENABLE_DND, true)

    fun isBlockerEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_ENABLE_BLOCKER, true)

    fun getDndLevel(context: Context): Int = prefs(context).getInt(KEY_DND_LEVEL, 0)

    fun getAllowedPackages(context: Context): Set<String> =
        prefs(context).getStringSet(KEY_ALLOWED_PKGS, emptySet()) ?: emptySet()

    fun getSessionBlockedCount(context: Context): Int =
        prefs(context).getInt(KEY_BLOCKED_COUNT, 0)

    fun getSessionBlockedLog(context: Context): List<Map<String, Any>> {
        val raw = prefs(context).getString(KEY_BLOCKED_LOG, "") ?: ""
        if (raw.isBlank()) return emptyList()
        val result = mutableListOf<Map<String, Any>>()
        for (line in raw.split('\n')) {
            if (line.isBlank()) continue
            val parts = line.split('|')
            if (parts.size >= 3) {
                result.add(
                    mapOf(
                        "packageName" to parts[0],
                        "appName" to parts[1],
                        "timestamp" to (parts[2].toLongOrNull() ?: 0L)
                    )
                )
            }
        }
        return result
    }

    fun recordBlockedAttempt(context: Context, packageName: String, appName: String) {
        val p = prefs(context)
        val count = p.getInt(KEY_BLOCKED_COUNT, 0) + 1
        val existing = p.getString(KEY_BLOCKED_LOG, "") ?: ""
        val safeName = appName.replace("|", " ").replace("\n", " ")
        val entry = "$packageName|$safeName|${System.currentTimeMillis()}"
        val updated = if (existing.isBlank()) entry else "$existing\n$entry"
        p.edit()
            .putInt(KEY_BLOCKED_COUNT, count)
            .putString(KEY_BLOCKED_LOG, updated)
            .apply()
    }

    fun startFocusGuard(
        context: Context,
        endTimeMillis: Long,
        enableDnd: Boolean,
        dndLevel: Int,
        enableBlocker: Boolean,
        allowedPackages: List<String>
    ) {
        val p = prefs(context)
        val wasAlreadyActive = p.getBoolean(KEY_ACTIVE, false)

        if (enableDnd && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.isNotificationPolicyAccessGranted) {
                if (!wasAlreadyActive) {
                    p.edit().putInt(KEY_PREV_DND, nm.currentInterruptionFilter).apply()
                }
                val targetFilter = when (dndLevel) {
                    1 -> NotificationManager.INTERRUPTION_FILTER_PRIORITY
                    2 -> NotificationManager.INTERRUPTION_FILTER_NONE
                    else -> NotificationManager.INTERRUPTION_FILTER_ALARMS
                }
                try {
                    nm.setInterruptionFilter(targetFilter)
                } catch (_: Exception) {
                }
            }
        }

        val editor = p.edit()
            .putBoolean(KEY_ACTIVE, true)
            .putLong(KEY_END_TIME, endTimeMillis)
            .putBoolean(KEY_ENABLE_DND, enableDnd)
            .putInt(KEY_DND_LEVEL, dndLevel)
            .putBoolean(KEY_ENABLE_BLOCKER, enableBlocker)
            .putStringSet(KEY_ALLOWED_PKGS, allowedPackages.toSet())

        if (!wasAlreadyActive) {
            editor.putInt(KEY_BLOCKED_COUNT, 0)
            editor.putString(KEY_BLOCKED_LOG, "")
        }
        editor.apply()

        scheduleEndAlarm(context, endTimeMillis)
        FocusAccessibilityService.instance?.onGuardStarted()
    }

    fun stopFocusGuard(context: Context, showNotification: Boolean = false) {
        val p = prefs(context)
        val wasActive = p.getBoolean(KEY_ACTIVE, false)
        val wasDndEnabled = p.getBoolean(KEY_ENABLE_DND, false)
        val prevDnd = p.getInt(KEY_PREV_DND, NotificationManager.INTERRUPTION_FILTER_ALL)

        p.edit()
            .putBoolean(KEY_ACTIVE, false)
            .putLong(KEY_END_TIME, 0L)
            .apply()

        cancelEndAlarm(context)
        FocusAccessibilityService.instance?.onGuardStopped()

        if (wasDndEnabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.isNotificationPolicyAccessGranted) {
                val restoreFilter = if (prevDnd == NotificationManager.INTERRUPTION_FILTER_UNKNOWN) {
                    NotificationManager.INTERRUPTION_FILTER_ALL
                } else {
                    prevDnd
                }
                try {
                    nm.setInterruptionFilter(restoreFilter)
                } catch (_: Exception) {
                }
            }
        }

        if (showNotification && wasActive) {
            showCompletionNotification(context)
        }
    }

    private fun buildAlarmIntent(context: Context): PendingIntent {
        val intent = Intent(context, StudyEndReceiver::class.java)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getBroadcast(context, ALARM_REQUEST_CODE, intent, flags)
    }

    private fun scheduleEndAlarm(context: Context, endTimeMillis: Long) {
        if (endTimeMillis <= System.currentTimeMillis()) return
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = buildAlarmIntent(context)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (am.canScheduleExactAlarms()) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endTimeMillis, pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endTimeMillis, pi)
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, endTimeMillis, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, endTimeMillis, pi)
            }
        } catch (_: Exception) {
            try {
                am.set(AlarmManager.RTC_WAKEUP, endTimeMillis, pi)
            } catch (_: Exception) {
            }
        }
    }

    private fun cancelEndAlarm(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        try {
            am.cancel(buildAlarmIntent(context))
        } catch (_: Exception) {
        }
    }

    private fun showCompletionNotification(context: Context) {
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    NOTIF_CHANNEL_ID,
                    "StudyPrep Focus Mode",
                    NotificationManager.IMPORTANCE_DEFAULT
                )
                nm.createNotificationChannel(channel)
            }

            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val contentIntent = if (launchIntent != null) {
                PendingIntent.getActivity(context, 4202, launchIntent, piFlags)
            } else null

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, NOTIF_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }

            builder.setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
                .setContentTitle("Study Session Complete!")
                .setContentText("Do Not Disturb & App Blocker have been turned off automatically.")
                .setAutoCancel(true)

            if (contentIntent != null) {
                builder.setContentIntent(contentIntent)
            }

            nm.notify(4209, builder.build())
        } catch (_: Exception) {
        }
    }
}

class StudyEndReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        FocusGuardManager.stopFocusGuard(context, showNotification = true)
    }
}

class FocusAccessibilityService : AccessibilityService() {
    companion object {
        @Volatile
        var instance: FocusAccessibilityService? = null
    }

    private val handler = Handler(Looper.getMainLooper())
    private var lastRedirectTime: Long = 0L
    private var lastToastTime: Long = 0L

    private val watchdogRunnable = object : Runnable {
        override fun run() {
            if (FocusGuardManager.isActive(this@FocusAccessibilityService) &&
                FocusGuardManager.isBlockerEnabled(this@FocusAccessibilityService)
            ) {
                inspectVisibleWindows()
                handler.postDelayed(this, 450L)
            }
        }
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        if (FocusGuardManager.isActive(this) && FocusGuardManager.isBlockerEnabled(this)) {
            onGuardStarted()
        }
    }

    override fun onDestroy() {
        handler.removeCallbacks(watchdogRunnable)
        if (instance == this) instance = null
        super.onDestroy()
    }

    fun onGuardStarted() {
        handler.removeCallbacks(watchdogRunnable)
        handler.post(watchdogRunnable)
    }

    fun onGuardStopped() {
        handler.removeCallbacks(watchdogRunnable)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (!FocusGuardManager.isActive(this)) return
        if (!FocusGuardManager.isBlockerEnabled(this)) return

        val pkg = event.packageName?.toString()
        if (!pkg.isNullOrBlank()) {
            evaluatePackage(pkg)
        }
        if (event.eventType == AccessibilityEvent.TYPE_WINDOWS_CHANGED ||
            event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
        ) {
            inspectVisibleWindows()
        }
    }

    private fun inspectVisibleWindows() {
        if (!FocusGuardManager.isActive(this) || !FocusGuardManager.isBlockerEnabled(this)) {
            return
        }
        try {
            val activePkg = rootInActiveWindow?.packageName?.toString()
            if (!activePkg.isNullOrBlank() && !isPackageAllowed(activePkg)) {
                enforceBlock(activePkg)
                return
            }

            val windowList = windows ?: return
            for (w in windowList) {
                if (w.type == AccessibilityWindowInfo.TYPE_APPLICATION) {
                    val wPkg = w.root?.packageName?.toString()
                    if (!wPkg.isNullOrBlank() && !isPackageAllowed(wPkg)) {
                        enforceBlock(wPkg)
                        return
                    }
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun evaluatePackage(pkg: String) {
        if (!isPackageAllowed(pkg)) {
            enforceBlock(pkg)
        }
    }

    private fun enforceBlock(pkg: String) {
        val now = System.currentTimeMillis()
        if (now - lastRedirectTime < 350L) return
        lastRedirectTime = now

        val isLauncher = isHomeLauncher(pkg)
        val appLabel = if (isLauncher) "Minimize / Home Screen" else resolveAppName(pkg)

        if (!isLauncher) {
            FocusGuardManager.recordBlockedAttempt(this, pkg, appLabel)
        }

        if (now - lastToastTime > 1600L) {
            lastToastTime = now
            handler.post {
                Toast.makeText(
                    applicationContext,
                    if (isLauncher) {
                        "StudyPrep Locked: Use Allowed Apps dock inside StudyPrep"
                    } else {
                        "StudyPrep Focus Mode: $appLabel is blocked"
                    },
                    Toast.LENGTH_SHORT
                ).show()
            }
        }

        // Dismiss floating windows / recents if open, then snap StudyPrep straight back to front
        try {
            performGlobalAction(GLOBAL_ACTION_DISMISS_NOTIFICATION_SHADE)
        } catch (_: Exception) {
        }

        try {
            val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP
                )
            }
            if (launchIntent != null) {
                startActivity(launchIntent)
            }
        } catch (_: Exception) {
        }
    }

    override fun onInterrupt() {
        handler.removeCallbacks(watchdogRunnable)
    }

    private fun isHomeLauncher(pkg: String): Boolean {
        if (pkg == "com.miui.home" ||
            pkg == "com.android.launcher" ||
            pkg == "com.android.launcher3" ||
            pkg == "com.google.android.apps.nexuslauncher" ||
            pkg == "com.sec.android.app.launcher" ||
            pkg == "com.oppo.launcher" ||
            pkg == "com.bbk.launcher2"
        ) {
            return true
        }
        val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val homePkg = packageManager.resolveActivity(homeIntent, PackageManager.MATCH_DEFAULT_ONLY)
            ?.activityInfo?.packageName
        return homePkg != null && pkg == homePkg
    }

    private fun isPackageAllowed(pkg: String): Boolean {
        if (pkg == packageName) return true

        // Essential Android system UI & permissions so touch/back/volume never lock up
        if (pkg == "com.android.systemui" ||
            pkg == "android" ||
            pkg == "com.google.android.permissioncontroller" ||
            pkg == "com.android.permissioncontroller" ||
            pkg == "com.android.packageinstaller" ||
            pkg == "com.google.android.packageinstaller"
        ) {
            return true
        }

        // Allow enabled keyboards / input methods
        try {
            val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
            if (imm.enabledInputMethodList.any { it.packageName == pkg }) {
                return true
            }
        } catch (_: Exception) {
        }

        // Home Launcher & Recent Apps are STRICTLY BLOCKED (prevents minimizing!)
        if (isHomeLauncher(pkg)) return false

        // Allow ONLY the user's selected apps from Study Mode
        val allowed = FocusGuardManager.getAllowedPackages(this)
        return allowed.contains(pkg)
    }

    private fun resolveAppName(pkg: String): String {
        return try {
            val appInfo = packageManager.getApplicationInfo(pkg, 0)
            packageManager.getApplicationLabel(appInfo).toString()
        } catch (_: Exception) {
            pkg
        }
    }
}

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.studyprep/focus_guard"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> {
                        val active = FocusGuardManager.isActive(this)
                        result.success(
                            mapOf(
                                "dndGranted" to FocusGuardManager.isDndGranted(this),
                                "accessibilityEnabled" to FocusGuardManager.isAccessibilityEnabled(this),
                                "isActive" to active,
                                "endTimeMillis" to FocusGuardManager.getEndTime(this),
                                "enableDnd" to FocusGuardManager.isDndEnabled(this),
                                "enableBlocker" to FocusGuardManager.isBlockerEnabled(this),
                                "dndLevel" to FocusGuardManager.getDndLevel(this),
                                "sessionBlockedCount" to FocusGuardManager.getSessionBlockedCount(this),
                                "sessionBlockedLog" to FocusGuardManager.getSessionBlockedLog(this)
                            )
                        )
                    }

                    "openDndSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS)
                            } else {
                                Intent(Settings.ACTION_SETTINGS)
                            }
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "openAccessibilitySettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "openAppInfoSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "getInstalledApps" -> {
                        Thread {
                            val apps = fetchLaunchableApps()
                            runOnUiThread {
                                result.success(apps)
                            }
                        }.start()
                    }

                    "startFocusGuard" -> {
                        val endTimeMillis = (call.argument<Number>("endTimeMillis"))?.toLong() ?: 0L
                        val enableDnd = call.argument<Boolean>("enableDnd") ?: true
                        val dndLevel = call.argument<Int>("dndLevel") ?: 0
                        val enableBlocker = call.argument<Boolean>("enableBlocker") ?: true
                        val allowedPackages =
                            call.argument<List<String>>("allowedPackages") ?: emptyList()

                        FocusGuardManager.startFocusGuard(
                            context = this,
                            endTimeMillis = endTimeMillis,
                            enableDnd = enableDnd,
                            dndLevel = dndLevel,
                            enableBlocker = enableBlocker,
                            allowedPackages = allowedPackages
                        )
                        result.success(true)
                    }

                    "stopFocusGuard" -> {
                        val blockedCount = FocusGuardManager.getSessionBlockedCount(this)
                        val blockedLog = FocusGuardManager.getSessionBlockedLog(this)
                        FocusGuardManager.stopFocusGuard(this, showNotification = false)
                        result.success(
                            mapOf(
                                "sessionBlockedCount" to blockedCount,
                                "sessionBlockedLog" to blockedLog
                            )
                        )
                    }

                    "launchApp" -> {
                        val pkg = call.argument<String>("packageName")
                        if (pkg.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            try {
                                val launchIntent = packageManager.getLaunchIntentForPackage(pkg)
                                if (launchIntent != null) {
                                    launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                    startActivity(launchIntent)
                                    result.success(true)
                                } else {
                                    result.success(false)
                                }
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun fetchLaunchableApps(): List<Map<String, String>> {
        val intent = Intent(Intent.ACTION_MAIN, null).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val resolveInfos = packageManager.queryIntentActivities(intent, 0)
        val seen = HashSet<String>()
        val list = mutableListOf<Map<String, String>>()

        for (info in resolveInfos) {
            val pkg = info.activityInfo?.packageName ?: continue
            if (pkg == packageName || seen.contains(pkg)) continue
            seen.add(pkg)
            val label = try {
                info.loadLabel(packageManager)?.toString()?.trim().orEmpty()
            } catch (_: Exception) {
                pkg
            }
            list.add(
                mapOf(
                    "name" to if (label.isEmpty()) pkg else label,
                    "packageName" to pkg
                )
            )
        }

        list.sortBy { it["name"]?.lowercase() ?: "" }
        return list
    }
}
