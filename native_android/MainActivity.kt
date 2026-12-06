package com.example.studyprep

import android.accessibilityservice.AccessibilityService
import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityWindowInfo
import android.view.inputmethod.InputMethodManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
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
    const val NOTIF_CHANNEL_ID = "studyprep_focus_channel"
    const val FGS_CHANNEL_ID = "studyprep_focus_ongoing"

    @Volatile
    var isStudyPrepInForeground: Boolean = false

    @Volatile
    private var allowedSwitchUntilMillis: Long = 0L

    @Volatile
    var activeAllowedPkgHint: String? = null

    fun markAllowedAppSwitch(targetPkg: String) {
        activeAllowedPkgHint = targetPkg
        allowedSwitchUntilMillis = System.currentTimeMillis() + 3500L
    }

    fun clearAllowedAppHint() {
        activeAllowedPkgHint = null
        allowedSwitchUntilMillis = 0L
    }

    fun isInAllowedSwitchWindow(): Boolean =
        System.currentTimeMillis() <= allowedSwitchUntilMillis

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

        clearAllowedAppHint()
        scheduleEndAlarm(context, endTimeMillis)
        startForegroundGuardService(context)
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

        clearAllowedAppHint()
        cancelEndAlarm(context)
        stopForegroundGuardService(context)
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

    private fun startForegroundGuardService(context: Context) {
        try {
            val intent = Intent(context, StudyGuardForegroundService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        } catch (_: Exception) {
        }
    }

    private fun stopForegroundGuardService(context: Context) {
        try {
            context.stopService(Intent(context, StudyGuardForegroundService::class.java))
        } catch (_: Exception) {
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

class StudyGuardForegroundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val notifId = 4211

    private val ticker = object : Runnable {
        override fun run() {
            if (!FocusGuardManager.isActive(this@StudyGuardForegroundService)) {
                stopSelf()
                return
            }
            FocusAccessibilityService.instance?.ensureWatchdogRunning()
            updateOngoingNotification()
            handler.postDelayed(this, 1000L)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (!FocusGuardManager.isActive(this)) {
            stopSelf()
            return START_NOT_STICKY
        }

        val notification = buildOngoingNotification()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(
                    notifId,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                )
            } else {
                startForeground(notifId, notification)
            }
        } catch (_: Exception) {
            try {
                startForeground(notifId, notification)
            } catch (_: Exception) {
            }
        }

        handler.removeCallbacks(ticker)
        handler.post(ticker)
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(ticker)
        super.onDestroy()
    }

    private fun buildOngoingNotification(): Notification {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                FocusGuardManager.FGS_CHANNEL_ID,
                "Active Study Mode",
                NotificationManager.IMPORTANCE_LOW
            )
            nm.createNotificationChannel(channel)
        }

        val endMs = FocusGuardManager.getEndTime(this)
        val remainingSec = ((endMs - System.currentTimeMillis()) / 1000L).coerceAtLeast(0L)
        val mins = (remainingSec / 60L)
        val secs = (remainingSec % 60L)
        val timeText = String.format("%02d:%02d left", mins, secs)

        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val contentIntent = if (launchIntent != null) {
            PendingIntent.getActivity(this, 4212, launchIntent, piFlags)
        } else null

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, FocusGuardManager.FGS_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        builder.setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle("StudyPrep Focus Guard Active ($timeText)")
            .setContentText("Auto-DND & Strict App Blocker are ON until study time ends.")
            .setOngoing(true)

        if (contentIntent != null) {
            builder.setContentIntent(contentIntent)
        }

        return builder.build()
    }

    private fun updateOngoingNotification() {
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(notifId, buildOngoingNotification())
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
    private var watchdogRunning: Boolean = false
    private var lastRedirectTime: Long = 0L
    private var lastRecordedPkg: String = ""
    private var lastRecordedTime: Long = 0L
    private var lastObservedNonSystemPkg: String = ""

    // Full-screen un-bypassable Lock Shield (all state mutated ONLY on Main Looper)
    private var shieldView: View? = null
    private var shieldReasonText: TextView? = null
    private var shieldTimerText: TextView? = null
    private var isShieldShowing: Boolean = false

    private val watchdogRunnable = object : Runnable {
        override fun run() {
            if (!FocusGuardManager.isActive(this@FocusAccessibilityService) ||
                !FocusGuardManager.isBlockerEnabled(this@FocusAccessibilityService)
            ) {
                watchdogRunning = false
                hideShieldOnMain()
                return
            }

            if (isScreenOffOrLocked()) {
                hideShieldOnMain()
            } else {
                updateShieldCountdownOnMain()
                evaluateCurrentState()
            }
            handler.postDelayed(this, 250L)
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
        watchdogRunning = false
        handler.removeCallbacks(watchdogRunnable)
        hideShieldOnMain()
        if (instance == this) instance = null
        super.onDestroy()
    }

    fun onGuardStarted() {
        handler.post {
            lastObservedNonSystemPkg = packageName
            ensureWatchdogRunning()
        }
    }

    fun ensureWatchdogRunning() {
        handler.post {
            if (!FocusGuardManager.isActive(this) || !FocusGuardManager.isBlockerEnabled(this)) {
                return@post
            }
            if (!watchdogRunning) {
                watchdogRunning = true
                handler.removeCallbacks(watchdogRunnable)
                handler.post(watchdogRunnable)
            }
        }
    }

    fun onGuardStopped() {
        handler.post {
            watchdogRunning = false
            handler.removeCallbacks(watchdogRunnable)
            hideShieldOnMain()
        }
    }

    fun onStudyPrepResumed() {
        handler.post {
            lastObservedNonSystemPkg = packageName
            FocusGuardManager.clearAllowedAppHint()
            hideShieldOnMain()
        }
    }

    fun onUserTriedToMinimize() {
        handler.post {
            if (!FocusGuardManager.isActive(this) || !FocusGuardManager.isBlockerEnabled(this)) return@post
            if (FocusGuardManager.isInAllowedSwitchWindow()) return@post
            if (isScreenOffOrLocked()) return@post

            lastObservedNonSystemPkg = "com.miui.home"
            enforceBlockOnMain("com.miui.home", isLauncher = true)
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (!FocusGuardManager.isActive(this) || !FocusGuardManager.isBlockerEnabled(this)) {
            if (isShieldShowing) {
                handler.post { hideShieldOnMain() }
            }
            return
        }

        // Self-heal: always ensure watchdog is ticking whenever an event arrives during Study Mode
        if (!watchdogRunning) {
            ensureWatchdogRunning()
        }

        if (isScreenOffOrLocked()) return

        val eventPkg = event.packageName?.toString().orEmpty()
        val eventCls = event.className?.toString().orEmpty()

        // 1. Detect Recents / Overview / Task Switcher immediately
        if (eventCls.contains("Recents", ignoreCase = true) ||
            eventCls.contains("Overview", ignoreCase = true) ||
            eventCls.contains("TaskStack", ignoreCase = true)
        ) {
            if (!FocusGuardManager.isInAllowedSwitchWindow()) {
                handler.post {
                    lastObservedNonSystemPkg = "recents"
                    enforceBlockOnMain("recents", isLauncher = true)
                }
            }
            return
        }

        if (eventPkg.isBlank() || isSystemSurface(eventPkg) || isEnabledKeyboard(eventPkg)) {
            return
        }

        handler.post {
            lastObservedNonSystemPkg = eventPkg

            if (eventPkg == packageName) {
                if (FocusGuardManager.isStudyPrepInForeground) {
                    hideShieldOnMain()
                }
                return@post
            }

            if (isHomeLauncher(eventPkg)) {
                FocusGuardManager.clearAllowedAppHint()
                if (!FocusGuardManager.isInAllowedSwitchWindow()) {
                    enforceBlockOnMain(eventPkg, isLauncher = true)
                }
                return@post
            }

            if (isExplicitlyAllowedApp(eventPkg)) {
                FocusGuardManager.activeAllowedPkgHint = eventPkg
                hideShieldOnMain()
                return@post
            }

            // Any other non-selected app -> IMMEDIATELY BLOCK!
            FocusGuardManager.clearAllowedAppHint()
            enforceBlockOnMain(eventPkg, isLauncher = false)
        }
    }

    private fun evaluateCurrentState() {
        if (!FocusGuardManager.isActive(this) || !FocusGuardManager.isBlockerEnabled(this)) {
            hideShieldOnMain()
            return
        }

        // Case A: StudyPrep itself is genuinely resumed in the foreground
        if (FocusGuardManager.isStudyPrepInForeground) {
            // Still check for split-screen / floating blocked apps on tablets!
            val blockedFloating = findBlockedWindowInStack()
            if (blockedFloating != null) {
                enforceBlockOnMain(blockedFloating, isLauncher = false)
            } else {
                hideShieldOnMain()
            }
            return
        }

        // Case B: User just tapped an Allowed App from Quick Dock / Lock Shield (grace period)
        if (FocusGuardManager.isInAllowedSwitchWindow()) {
            return
        }

        // Case C: StudyPrep is NOT in the foreground -> check what IS on screen!
        val visibleAppWindows = collectVisibleAppWindows()

        // C1. If ANY visible window (full-screen, split-screen, or floating) is a blocked app -> BLOCK!
        for ((_, pkg) in visibleAppWindows) {
            if (pkg != packageName && !isHomeLauncher(pkg) && !isExplicitlyAllowedApp(pkg)) {
                FocusGuardManager.clearAllowedAppHint()
                lastObservedNonSystemPkg = pkg
                enforceBlockOnMain(pkg, isLauncher = false)
                return
            }
        }

        // C2. Check if an explicitly Allowed App is currently visible on screen
        val visibleAllowed = visibleAppWindows.firstOrNull { (_, pkg) ->
            isExplicitlyAllowedApp(pkg)
        }
        if (visibleAllowed != null) {
            lastObservedNonSystemPkg = visibleAllowed.second
            hideShieldOnMain()
            return
        }

        // C3. Check rootInActiveWindow as secondary verification
        val rootPkg = try {
            rootInActiveWindow?.packageName?.toString().orEmpty()
        } catch (_: Exception) {
            ""
        }
        if (rootPkg.isNotBlank() && isExplicitlyAllowedApp(rootPkg)) {
            lastObservedNonSystemPkg = rootPkg
            hideShieldOnMain()
            return
        }

        // C4. If last observed event was an explicitly Allowed App and no launcher was seen, keep unlocked
        if (lastObservedNonSystemPkg.isNotBlank() &&
            isExplicitlyAllowedApp(lastObservedNonSystemPkg) &&
            !isHomeLauncher(rootPkg)
        ) {
            hideShieldOnMain()
            return
        }

        // C5. Otherwise StudyPrep was minimized (Home screen / Recents / unknown screen) -> LOCK IT!
        val offender = when {
            rootPkg.isNotBlank() && rootPkg != packageName && !isSystemSurface(rootPkg) -> rootPkg
            lastObservedNonSystemPkg.isNotBlank() && lastObservedNonSystemPkg != packageName -> lastObservedNonSystemPkg
            else -> "com.miui.home"
        }
        val isLauncher = isHomeLauncher(offender) || offender == "recents"
        enforceBlockOnMain(offender, isLauncher = isLauncher)
    }

    private fun collectVisibleAppWindows(): List<Pair<AccessibilityWindowInfo, String>> {
        val result = mutableListOf<Pair<AccessibilityWindowInfo, String>>()
        try {
            val windowList = windows ?: return result
            for (w in windowList) {
                if (w.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
                val rect = Rect()
                w.getBoundsInScreen(rect)
                if (rect.width() < 150 || rect.height() < 150) continue
                val pkg = w.root?.packageName?.toString().orEmpty()
                if (pkg.isNotBlank() && !isSystemSurface(pkg) && !isEnabledKeyboard(pkg)) {
                    result.add(Pair(w, pkg))
                }
            }
        } catch (_: Exception) {
        }
        return result
    }

    private fun findBlockedWindowInStack(): String? {
        for ((_, pkg) in collectVisibleAppWindows()) {
            if (pkg != packageName && !isHomeLauncher(pkg) && !isExplicitlyAllowedApp(pkg)) {
                return pkg
            }
        }
        return null
    }

    private fun enforceBlockOnMain(pkg: String, isLauncher: Boolean) {
        val now = System.currentTimeMillis()
        val appLabel = if (isLauncher) "Home Screen / Minimize" else resolveAppName(pkg)

        if (!isLauncher && (pkg != lastRecordedPkg || now - lastRecordedTime > 3000L)) {
            lastRecordedPkg = pkg
            lastRecordedTime = now
            FocusGuardManager.recordBlockedAttempt(this, pkg, appLabel)
        }

        val reason = if (isLauncher) {
            "StudyPrep cannot be minimized during Study Mode.\nTap Return to StudyPrep or open one of your Allowed Apps below."
        } else {
            "\"$appLabel\" is blocked during Study Mode.\nOnly your selected Allowed Apps can open until study time ends."
        }

        showOrUpdateShieldOnMain(reason)

        if (now - lastRedirectTime >= 600L) {
            lastRedirectTime = now
            try {
                performGlobalAction(GLOBAL_ACTION_DISMISS_NOTIFICATION_SHADE)
            } catch (_: Exception) {
            }
            bringStudyPrepToFront()
        }
    }

    private fun showOrUpdateShieldOnMain(reason: String) {
        if (!FocusGuardManager.isActive(this) || !FocusGuardManager.isBlockerEnabled(this)) {
            hideShieldOnMain()
            return
        }

        if (isShieldShowing && shieldView != null) {
            shieldReasonText?.text = reason
            updateShieldCountdownOnMain()
            return
        }

        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val root = buildShieldView(reason)

        val typesToTry = mutableListOf<Int>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
            typesToTry.add(WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && Settings.canDrawOverlays(this)) {
            typesToTry.add(WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY)
        }

        for (winType in typesToTry) {
            try {
                val params = WindowManager.LayoutParams(
                    WindowManager.LayoutParams.MATCH_PARENT,
                    WindowManager.LayoutParams.MATCH_PARENT,
                    winType,
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                        WindowManager.LayoutParams.FLAG_FULLSCREEN or
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                    PixelFormat.TRANSLUCENT
                ).apply {
                    gravity = Gravity.CENTER
                }

                wm.addView(root, params)
                shieldView = root
                isShieldShowing = true
                updateShieldCountdownOnMain()
                return
            } catch (_: Exception) {
            }
        }
    }

    private fun hideShieldOnMain() {
        val v = shieldView ?: run {
            isShieldShowing = false
            return
        }
        try {
            val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
            wm.removeViewImmediate(v)
        } catch (_: Exception) {
            try {
                val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
                wm.removeView(v)
            } catch (_: Exception) {
            }
        }
        shieldView = null
        shieldReasonText = null
        shieldTimerText = null
        isShieldShowing = false
    }

    private fun updateShieldCountdownOnMain() {
        if (!isShieldShowing) return
        val tv = shieldTimerText ?: return
        val endMs = FocusGuardManager.getEndTime(this)
        val remainingSec = ((endMs - System.currentTimeMillis()) / 1000L).coerceAtLeast(0L)
        val hrs = remainingSec / 3600L
        val mins = (remainingSec % 3600L) / 60L
        val secs = remainingSec % 60L
        tv.text = if (hrs > 0) {
            String.format("%02d:%02d:%02d remaining", hrs, mins, secs)
        } else {
            String.format("%02d:%02d remaining", mins, secs)
        }
    }

    private fun buildShieldView(reason: String): View {
        val outer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#F70B1120"))
            setPadding(dp(28), dp(42), dp(28), dp(42))
            isClickable = true
            isFocusable = true
        }

        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(26), dp(28), dp(26), dp(28))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#162032"))
                cornerRadius = dp(24).toFloat()
                setStroke(dp(1), Color.parseColor("#334155"))
            }
        }

        val badge = TextView(this).apply {
            text = "STUDY MODE LOCKED"
            setTextColor(Color.parseColor("#F59E0B"))
            textSize = 12f
            typeface = Typeface.DEFAULT_BOLD
            letterSpacing = 0.14f
            setPadding(dp(14), dp(6), dp(14), dp(6))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#29F59E0B"))
                cornerRadius = dp(99).toFloat()
            }
        }
        card.addView(badge)

        val title = TextView(this).apply {
            text = "Stay Focused!"
            setTextColor(Color.WHITE)
            textSize = 26f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, dp(16), 0, dp(6))
        }
        card.addView(title)

        val timerTv = TextView(this).apply {
            text = "Focus Guard Active"
            setTextColor(Color.parseColor("#38BDF8"))
            textSize = 18f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(14))
        }
        shieldTimerText = timerTv
        card.addView(timerTv)

        val reasonTv = TextView(this).apply {
            text = reason
            setTextColor(Color.parseColor("#CBD5E1"))
            textSize = 14.5f
            gravity = Gravity.CENTER
            setLineSpacing(dp(3).toFloat(), 1f)
            setPadding(0, 0, 0, dp(22))
        }
        shieldReasonText = reasonTv
        card.addView(reasonTv)

        val returnBtn = Button(this).apply {
            text = "Return to StudyPrep"
            isAllCaps = false
            setTextColor(Color.WHITE)
            textSize = 15f
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(24), dp(14), dp(24), dp(14))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#4F46E5"))
                cornerRadius = dp(14).toFloat()
            }
            setOnClickListener {
                bringStudyPrepToFront()
            }
        }
        card.addView(
            returnBtn,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
        )

        val allowed = FocusGuardManager.getAllowedPackages(this).toList().sorted()
        if (allowed.isNotEmpty()) {
            val allowedHeader = TextView(this).apply {
                text = "ALLOWED APPS (TAP TO OPEN)"
                setTextColor(Color.parseColor("#94A3B8"))
                textSize = 11.5f
                typeface = Typeface.DEFAULT_BOLD
                letterSpacing = 0.08f
                setPadding(0, dp(22), 0, dp(10))
            }
            card.addView(allowedHeader)

            val scroll = ScrollView(this).apply {
                isVerticalScrollBarEnabled = true
            }
            val listLayout = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
            }
            for (pkg in allowed) {
                val appName = resolveAppName(pkg)
                val appBtn = Button(this).apply {
                    text = "Open $appName"
                    isAllCaps = false
                    setTextColor(Color.parseColor("#E2E8F0"))
                    textSize = 14f
                    setPadding(dp(18), dp(10), dp(18), dp(10))
                    background = GradientDrawable().apply {
                        setColor(Color.parseColor("#1E293B"))
                        cornerRadius = dp(12).toFloat()
                        setStroke(dp(1), Color.parseColor("#334155"))
                    }
                    setOnClickListener {
                        launchAllowedApp(pkg)
                    }
                }
                val lp = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    bottomMargin = dp(8)
                }
                listLayout.addView(appBtn, lp)
            }
            scroll.addView(listLayout)
            card.addView(
                scroll,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    dp(170).coerceAtMost(allowed.size * dp(56) + dp(12))
                )
            )
        }

        val cardParams = LinearLayout.LayoutParams(
            dp(460).coerceAtMost((resources.displayMetrics.widthPixels * 0.9f).toInt()),
            LinearLayout.LayoutParams.WRAP_CONTENT
        )
        outer.addView(card, cardParams)
        return outer
    }

    private fun bringStudyPrepToFront() {
        try {
            val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
                )
            } ?: return

            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            try {
                PendingIntent.getActivity(this, 4215, launchIntent, piFlags).send()
            } catch (_: Exception) {
                startActivity(launchIntent)
            }
        } catch (_: Exception) {
        }
    }

    private fun launchAllowedApp(pkg: String) {
        try {
            FocusGuardManager.markAllowedAppSwitch(pkg)
            lastObservedNonSystemPkg = pkg
            val launchIntent = packageManager.getLaunchIntentForPackage(pkg)?.apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
                )
            } ?: return
            hideShieldOnMain()
            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            try {
                PendingIntent.getActivity(this, pkg.hashCode(), launchIntent, piFlags).send()
            } catch (_: Exception) {
                startActivity(launchIntent)
            }
        } catch (_: Exception) {
        }
    }

    override fun onInterrupt() {
        watchdogRunning = false
        handler.removeCallbacks(watchdogRunnable)
        hideShieldOnMain()
    }

    private fun isScreenOffOrLocked(): Boolean {
        return try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (!pm.isInteractive) return true
            val km = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            km.isKeyguardLocked
        } catch (_: Exception) {
            false
        }
    }

    private fun isSystemSurface(pkg: String): Boolean {
        return pkg == "com.android.systemui" ||
            pkg == "android" ||
            pkg == "com.google.android.permissioncontroller" ||
            pkg == "com.android.permissioncontroller" ||
            pkg == "com.android.packageinstaller" ||
            pkg == "com.google.android.packageinstaller"
    }

    private fun isEnabledKeyboard(pkg: String): Boolean {
        return try {
            val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
            imm.enabledInputMethodList.any { it.packageName == pkg }
        } catch (_: Exception) {
            false
        }
    }

    private fun isHomeLauncher(pkg: String): Boolean {
        if (pkg == "com.miui.home" ||
            pkg == "com.android.launcher" ||
            pkg == "com.android.launcher3" ||
            pkg == "com.google.android.apps.nexuslauncher" ||
            pkg == "com.sec.android.app.launcher" ||
            pkg == "com.oppo.launcher" ||
            pkg == "com.bbk.launcher2" ||
            pkg == "com.mi.android.globallauncher"
        ) {
            return true
        }
        val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val homePkg = packageManager.resolveActivity(homeIntent, PackageManager.MATCH_DEFAULT_ONLY)
            ?.activityInfo?.packageName
        return homePkg != null && pkg == homePkg
    }

    private fun isExplicitlyAllowedApp(pkg: String): Boolean {
        if (pkg.isBlank() || pkg == packageName || isHomeLauncher(pkg)) return false
        return FocusGuardManager.getAllowedPackages(this).contains(pkg)
    }

    private fun resolveAppName(pkg: String): String {
        return try {
            val appInfo = packageManager.getApplicationInfo(pkg, 0)
            packageManager.getApplicationLabel(appInfo).toString()
        } catch (_: Exception) {
            pkg
        }
    }

    private fun dp(value: Int): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            resources.displayMetrics
        ).toInt()
}

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.studyprep/focus_guard"

    override fun onResume() {
        super.onResume()
        FocusGuardManager.isStudyPrepInForeground = true
        FocusAccessibilityService.instance?.onStudyPrepResumed()
        if (FocusGuardManager.isActive(this)) {
            FocusAccessibilityService.instance?.ensureWatchdogRunning()
        }
    }

    override fun onPause() {
        FocusGuardManager.isStudyPrepInForeground = false
        super.onPause()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (FocusGuardManager.isActive(this) &&
            FocusGuardManager.isBlockerEnabled(this) &&
            !FocusGuardManager.isInAllowedSwitchWindow()
        ) {
            FocusGuardManager.isStudyPrepInForeground = false
            FocusAccessibilityService.instance?.onUserTriedToMinimize()
        }
    }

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
                                FocusGuardManager.markAllowedAppSwitch(pkg)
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
