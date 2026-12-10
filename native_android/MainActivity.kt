package com.example.studyprep

import android.Manifest
import android.accessibilityservice.AccessibilityService
import android.app.Activity
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.ContentValues
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Environment
import android.provider.MediaStore
import android.util.Base64
import android.widget.RemoteViews
import java.io.ByteArrayOutputStream
import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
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
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.ToneGenerator
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.telecom.TelecomManager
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
import java.util.Calendar
import kotlin.math.PI
import kotlin.math.sin
import kotlin.random.Random

object StudyReminderManager {
    private const val PREFS_NAME = "studyprep_reminders_v1"
    private const val KEY_DAILY_ENABLED = "daily_enabled"
    private const val KEY_DAILY_HOUR = "daily_hour"
    private const val KEY_DAILY_MINUTE = "daily_minute"
    private const val KEY_INACTIVITY_ENABLED = "inactivity_enabled"
    private const val KEY_INACTIVITY_HOURS = "inactivity_hours"
    private const val KEY_LAST_APP_OPEN = "last_app_open_ms"
    private const val KEY_STUDENT_NAME = "student_name"
    private const val KEY_EXAM_NAME = "exam_name"
    private const val KEY_AMBITION = "ambition"
    private const val KEY_BUDDY_EMOJI = "buddy_emoji"
    private const val KEY_DAYS_LEFT = "days_left"

    const val ACTION_DAILY_REMINDER = "com.example.studyprep.ACTION_DAILY_REMINDER"
    const val ACTION_INACTIVITY_REMINDER = "com.example.studyprep.ACTION_INACTIVITY_REMINDER"
    private const val REMINDER_CHANNEL_ID = "studyprep_smart_reminders"
    private const val REQ_DAILY = 4311
    private const val REQ_INACTIVITY = 4312

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun isNotificationPermissionGranted(context: Context): Boolean {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && !nm.areNotificationsEnabled()) {
            return false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            return context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
        }
        return true
    }

    fun saveAndSchedule(
        context: Context,
        dailyEnabled: Boolean,
        dailyHour: Int,
        dailyMinute: Int,
        inactivityEnabled: Boolean,
        inactivityHours: Int,
        studentName: String,
        examName: String,
        ambition: String,
        buddyEmoji: String,
        daysLeft: Int
    ) {
        val appCtx = context.applicationContext
        val now = System.currentTimeMillis()
        prefs(appCtx).edit()
            .putBoolean(KEY_DAILY_ENABLED, dailyEnabled)
            .putInt(KEY_DAILY_HOUR, dailyHour.coerceIn(0, 23))
            .putInt(KEY_DAILY_MINUTE, dailyMinute.coerceIn(0, 59))
            .putBoolean(KEY_INACTIVITY_ENABLED, inactivityEnabled)
            .putInt(KEY_INACTIVITY_HOURS, inactivityHours.coerceIn(1, 168))
            .putLong(KEY_LAST_APP_OPEN, now)
            .putString(KEY_STUDENT_NAME, studentName.ifBlank { "Student" })
            .putString(KEY_EXAM_NAME, examName.ifBlank { "Your Exam" })
            .putString(KEY_AMBITION, ambition)
            .putString(KEY_BUDDY_EMOJI, buddyEmoji.ifBlank { "🦉" })
            .putInt(KEY_DAYS_LEFT, daysLeft.coerceAtLeast(0))
            .commit()

        rescheduleAll(appCtx)
    }

    fun touchAppOpen(context: Context) {
        val appCtx = context.applicationContext
        val p = prefs(appCtx)
        val now = System.currentTimeMillis()
        p.edit().putLong(KEY_LAST_APP_OPEN, now).apply()

        if (p.getBoolean(KEY_INACTIVITY_ENABLED, true)) {
            val hours = p.getInt(KEY_INACTIVITY_HOURS, 24).coerceIn(1, 168)
            scheduleInactivityAlarm(appCtx, now + hours * 3_600_000L)
        } else {
            cancelAlarm(appCtx, REQ_INACTIVITY, ACTION_INACTIVITY_REMINDER)
        }
    }

    fun rescheduleAll(context: Context) {
        val appCtx = context.applicationContext
        val p = prefs(appCtx)

        if (p.getBoolean(KEY_DAILY_ENABLED, true)) {
            val hour = p.getInt(KEY_DAILY_HOUR, 19).coerceIn(0, 23)
            val minute = p.getInt(KEY_DAILY_MINUTE, 0).coerceIn(0, 59)
            val nextDaily = computeNextDailyTriggerMillis(hour, minute)
            scheduleDailyAlarm(appCtx, nextDaily)
        } else {
            cancelAlarm(appCtx, REQ_DAILY, ACTION_DAILY_REMINDER)
        }

        if (p.getBoolean(KEY_INACTIVITY_ENABLED, true)) {
            val hours = p.getInt(KEY_INACTIVITY_HOURS, 24).coerceIn(1, 168)
            val lastOpen = p.getLong(KEY_LAST_APP_OPEN, 0L)
            val now = System.currentTimeMillis()
            val base = if (lastOpen > 0L) lastOpen else now
            val target = base + hours * 3_600_000L
            val triggerAt = if (target <= now) now + 15_000L else target
            scheduleInactivityAlarm(appCtx, triggerAt)
        } else {
            cancelAlarm(appCtx, REQ_INACTIVITY, ACTION_INACTIVITY_REMINDER)
        }
    }

    fun getLastAppOpenMillis(context: Context): Long =
        prefs(context).getLong(KEY_LAST_APP_OPEN, 0L)

    fun getInactivityHours(context: Context): Int =
        prefs(context).getInt(KEY_INACTIVITY_HOURS, 24).coerceIn(1, 168)

    fun isInactivityEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_INACTIVITY_ENABLED, true)

    fun isDailyEnabled(context: Context): Boolean =
        prefs(context).getBoolean(KEY_DAILY_ENABLED, true)

    private fun computeNextDailyTriggerMillis(hour: Int, minute: Int): Long {
        val cal = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, hour)
            set(Calendar.MINUTE, minute)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        if (cal.timeInMillis <= System.currentTimeMillis() + 5_000L) {
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }
        return cal.timeInMillis
    }

    private fun buildPendingIntent(context: Context, reqCode: Int, action: String): PendingIntent {
        val intent = Intent(context, StudyReminderReceiver::class.java).apply {
            this.action = action
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        return PendingIntent.getBroadcast(context, reqCode, intent, flags)
    }

    private fun scheduleAlarmAt(context: Context, reqCode: Int, action: String, triggerAtMillis: Long) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = buildPendingIntent(context, reqCode, action)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (am.canScheduleExactAlarms()) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            } else {
                am.setExact(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            }
        } catch (_: Exception) {
            try {
                am.set(AlarmManager.RTC_WAKEUP, triggerAtMillis, pi)
            } catch (_: Exception) {
            }
        }
    }

    fun scheduleDailyAlarm(context: Context, triggerAtMillis: Long) {
        scheduleAlarmAt(context, REQ_DAILY, ACTION_DAILY_REMINDER, triggerAtMillis)
    }

    fun scheduleInactivityAlarm(context: Context, triggerAtMillis: Long) {
        scheduleAlarmAt(context, REQ_INACTIVITY, ACTION_INACTIVITY_REMINDER, triggerAtMillis)
    }

    private fun cancelAlarm(context: Context, reqCode: Int, action: String) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        try {
            am.cancel(buildPendingIntent(context, reqCode, action))
        } catch (_: Exception) {
        }
    }

    fun showDailyReminderNotification(context: Context) {
        val p = prefs(context)
        val name = p.getString(KEY_STUDENT_NAME, "Student") ?: "Student"
        val exam = p.getString(KEY_EXAM_NAME, "your exam") ?: "your exam"
        val ambition = p.getString(KEY_AMBITION, "").orEmpty()
        val buddy = p.getString(KEY_BUDDY_EMOJI, "🦉") ?: "🦉"
        val daysLeft = p.getInt(KEY_DAYS_LEFT, 0)

        val title = "$buddy Time to Focus, $name!"
        val body = buildString {
            if (daysLeft > 0) {
                append("$daysLeft days left for $exam. ")
            } else {
                append("Stay sharp for $exam! ")
            }
            if (ambition.isNotBlank()) {
                append("One focused session today brings you closer to \"$ambition\".")
            } else {
                append("Open StudyPrep for a distraction-free study block and keep your streak alive!")
            }
        }
        postNotification(context, notifId = 4321, title = title, body = body)
    }

    fun showInactivityReminderNotification(context: Context) {
        val p = prefs(context)
        val name = p.getString(KEY_STUDENT_NAME, "Student") ?: "Student"
        val exam = p.getString(KEY_EXAM_NAME, "your exam") ?: "your exam"
        val ambition = p.getString(KEY_AMBITION, "").orEmpty()
        val buddy = p.getString(KEY_BUDDY_EMOJI, "🦉") ?: "🦉"
        val hours = p.getInt(KEY_INACTIVITY_HOURS, 24)

        val title = "$buddy Hey $name, we missed you!"
        val body = if (ambition.isNotBlank()) {
            "It's been ${hours}h since your last visit! Don't lose momentum toward \"$ambition\" ($exam) — jump in for a quick 15-minute session now."
        } else {
            "It's been ${hours}h since you opened StudyPrep! Even a 15-minute focus session for $exam keeps your study streak alive."
        }
        postNotification(context, notifId = 4322, title = title, body = body)
    }

    fun showTestNotification(context: Context): Boolean {
        if (!isNotificationPermissionGranted(context)) return false
        val p = prefs(context)
        val name = p.getString(KEY_STUDENT_NAME, "Student") ?: "Student"
        val buddy = p.getString(KEY_BUDDY_EMOJI, "🦉") ?: "🦉"
        val hours = p.getInt(KEY_INACTIVITY_HOURS, 24)
        postNotification(
            context,
            notifId = 4323,
            title = "$buddy StudyPrep Reminders Active!",
            body = "Awesome, $name! You'll get your daily study nudge and a reminder if you don't open StudyPrep for ${hours}h."
        )
        return true
    }

    private fun postNotification(context: Context, notifId: Int, title: String, body: String) {
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    REMINDER_CHANNEL_ID,
                    "Study Reminders & 24h Nudges",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Daily study schedule reminders and 24-hour inactivity nudges"
                    enableVibration(true)
                }
                nm.createNotificationChannel(channel)
            }

            val launchIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)?.apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val contentIntent = if (launchIntent != null) {
                PendingIntent.getActivity(context, notifId, launchIntent, piFlags)
            } else null

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, REMINDER_CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setDefaults(Notification.DEFAULT_ALL)
            }

            builder.setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setAutoCancel(true)

            if (contentIntent != null) {
                builder.setContentIntent(contentIntent)
            }

            nm.notify(notifId, builder.build())
        } catch (_: Exception) {
        }
    }
}

class StudyReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        when (action) {
            StudyReminderManager.ACTION_DAILY_REMINDER -> {
                if (StudyReminderManager.isDailyEnabled(context)) {
                    StudyReminderManager.showDailyReminderNotification(context)
                    StudyReminderManager.rescheduleAll(context)
                }
            }

            StudyReminderManager.ACTION_INACTIVITY_REMINDER -> {
                if (StudyReminderManager.isInactivityEnabled(context)) {
                    val lastOpen = StudyReminderManager.getLastAppOpenMillis(context)
                    val hours = StudyReminderManager.getInactivityHours(context)
                    val requiredGapMs = hours * 3_600_000L - 60_000L
                    val elapsed = System.currentTimeMillis() - lastOpen

                    if (lastOpen == 0L || elapsed >= requiredGapMs) {
                        StudyReminderManager.showInactivityReminderNotification(context)
                        StudyReminderManager.scheduleInactivityAlarm(
                            context,
                            System.currentTimeMillis() + 24 * 3_600_000L
                        )
                    } else {
                        StudyReminderManager.scheduleInactivityAlarm(
                            context,
                            lastOpen + hours * 3_600_000L
                        )
                    }
                }
            }
        }
    }
}

class BootReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val act = intent?.action ?: return
        if (act == Intent.ACTION_BOOT_COMPLETED || act == Intent.ACTION_MY_PACKAGE_REPLACED) {
            StudyReminderManager.rescheduleAll(context)
            StudyWidgetManager.updateAllWidgets(context)
        }
    }
}

object StudyWidgetManager {
    private const val PREFS_NAME = "studyprep_widget_v1"
    private const val KEY_EXAM_NAME = "exam_name"
    private const val KEY_DAYS_LEFT = "days_left"
    private const val KEY_STREAK = "streak_days"
    private const val KEY_TODAY_DONE = "today_done"
    private const val KEY_TODAY_TOTAL = "today_total"
    private const val KEY_STUDIED_LABEL = "studied_label"
    private const val KEY_BUDDY_EMOJI = "buddy_emoji"
    private const val KEY_DAILY_PCT = "daily_pct"

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun saveAndRefresh(
        context: Context,
        examName: String,
        daysLeft: Int,
        streakDays: Int,
        todayDone: Int,
        todayTotal: Int,
        studiedLabel: String,
        buddyEmoji: String,
        dailyPct: Int
    ) {
        val appCtx = context.applicationContext
        prefs(appCtx).edit()
            .putString(KEY_EXAM_NAME, examName.ifBlank { "Board Exams" })
            .putInt(KEY_DAYS_LEFT, daysLeft.coerceAtLeast(0))
            .putInt(KEY_STREAK, streakDays.coerceAtLeast(0))
            .putInt(KEY_TODAY_DONE, todayDone.coerceAtLeast(0))
            .putInt(KEY_TODAY_TOTAL, todayTotal.coerceAtLeast(0))
            .putString(KEY_STUDIED_LABEL, studiedLabel.ifBlank { "0m" })
            .putString(KEY_BUDDY_EMOJI, buddyEmoji.ifBlank { "🦉" })
            .putInt(KEY_DAILY_PCT, dailyPct.coerceIn(0, 100))
            .apply()
        updateAllWidgets(appCtx)
    }

    fun updateAllWidgets(context: Context) {
        try {
            val appCtx = context.applicationContext
            val awm = AppWidgetManager.getInstance(appCtx)
            val component = ComponentName(appCtx, StudyCountdownWidgetProvider::class.java)
            val ids = awm.getAppWidgetIds(component)
            if (ids.isEmpty()) return
            for (widgetId in ids) {
                updateSingleWidget(appCtx, awm, widgetId)
            }
        } catch (_: Exception) {
        }
    }

    fun updateSingleWidget(context: Context, awm: AppWidgetManager, widgetId: Int) {
        try {
            val appCtx = context.applicationContext
            val p = prefs(appCtx)
            val exam = p.getString(KEY_EXAM_NAME, "Board Exams") ?: "Board Exams"
            val days = p.getInt(KEY_DAYS_LEFT, 0)
            val streak = p.getInt(KEY_STREAK, 0)
            val done = p.getInt(KEY_TODAY_DONE, 0)
            val total = p.getInt(KEY_TODAY_TOTAL, 0)
            val studied = p.getString(KEY_STUDIED_LABEL, "0m") ?: "0m"
            val buddy = p.getString(KEY_BUDDY_EMOJI, "🦉") ?: "🦉"
            val dailyPct = p.getInt(KEY_DAILY_PCT, 0)

            val views = RemoteViews(appCtx.packageName, R.layout.studyprep_widget)
            views.setTextViewText(R.id.widget_buddy_exam, "$buddy $exam")
            views.setTextViewText(R.id.widget_days_left, "$days")
            views.setTextViewText(
                R.id.widget_days_label,
                if (days == 1) "DAY LEFT" else "DAYS LEFT"
            )
            views.setTextViewText(
                R.id.widget_streak,
                "🔥 ${streak}d Streak • Today: $studied"
            )
            val progressText = if (total > 0) {
                "Today: $done/$total tasks ($dailyPct%)"
            } else {
                "Daily Focus Goal: $dailyPct%"
            }
            views.setTextViewText(R.id.widget_today_progress, progressText)
            views.setProgressBar(R.id.widget_progress_bar, 100, dailyPct, false)

            val launchIntent = appCtx.packageManager.getLaunchIntentForPackage(appCtx.packageName)?.apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            if (launchIntent != null) {
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
                val pi = PendingIntent.getActivity(appCtx, 4491, launchIntent, flags)
                views.setOnClickPendingIntent(R.id.widget_root, pi)
            }

            awm.updateAppWidget(widgetId, views)
        } catch (_: Exception) {
        }
    }

    fun requestPinWidget(context: Context): Boolean {
        return try {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
            val appCtx = context.applicationContext
            val awm = AppWidgetManager.getInstance(appCtx)
            if (!awm.isRequestPinAppWidgetSupported) return false
            val provider = ComponentName(appCtx, StudyCountdownWidgetProvider::class.java)
            awm.requestPinAppWidget(provider, null, null)
        } catch (_: Exception) {
            false
        }
    }
}

class StudyCountdownWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (widgetId in appWidgetIds) {
            StudyWidgetManager.updateSingleWidget(context, appWidgetManager, widgetId)
        }
    }
}

object AmbientFocusPlayer {
    @Volatile
    private var isPlaying = false

    @Volatile
    private var currentMode = 0

    private var audioThread: Thread? = null

    fun start(mode: Int) {
        if (mode <= 0) {
            stop()
            return
        }
        if (isPlaying && currentMode == mode) return
        stop()

        currentMode = mode
        isPlaying = true

        audioThread = Thread {
            val sampleRate = 22050
            val minBuf = AudioTrack.getMinBufferSize(
                sampleRate,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            ).coerceAtLeast(2048)

            var track: AudioTrack? = null
            try {
                track = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    AudioTrack.Builder()
                        .setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_MEDIA)
                                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                                .build()
                        )
                        .setAudioFormat(
                            AudioFormat.Builder()
                                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                                .setSampleRate(sampleRate)
                                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                                .build()
                        )
                        .setBufferSizeInBytes(minBuf * 2)
                        .setTransferMode(AudioTrack.MODE_STREAM)
                        .build()
                } else {
                    @Suppress("DEPRECATION")
                    AudioTrack(
                        AudioManager.STREAM_MUSIC,
                        sampleRate,
                        AudioFormat.CHANNEL_OUT_MONO,
                        AudioFormat.ENCODING_PCM_16BIT,
                        minBuf * 2,
                        AudioTrack.MODE_STREAM
                    )
                }

                track.play()
                val buffer = ShortArray(1024)
                var brown = 0.0
                var rainFilter = 0.0
                var phase = 0.0
                val rng = Random(System.currentTimeMillis())

                while (isPlaying && currentMode == mode) {
                    for (i in buffer.indices) {
                        val white = rng.nextDouble(-1.0, 1.0)
                        val sample: Double = when (mode) {
                            1 -> {
                                rainFilter = 0.86 * rainFilter + 0.14 * white
                                val droplet = if (rng.nextInt(420) == 0) white * 0.45 else 0.0
                                (rainFilter * 0.55 + white * 0.08 + droplet) * 0.45
                            }
                            2 -> {
                                brown = (brown + 0.03 * white) / 1.03
                                (brown * 2.4).coerceIn(-0.85, 0.85) * 0.55
                            }
                            else -> {
                                phase += (2.0 * PI * 110.0) / sampleRate
                                if (phase > 2.0 * PI) phase -= 2.0 * PI
                                brown = (brown + 0.025 * white) / 1.025
                                (sin(phase) * 0.06 + brown * 1.3) * 0.45
                            }
                        }
                        buffer[i] = (sample.coerceIn(-1.0, 1.0) * 32767.0).toInt().toShort()
                    }
                    track.write(buffer, 0, buffer.size)
                }
            } catch (_: Exception) {
            } finally {
                try {
                    track?.stop()
                    track?.release()
                } catch (_: Exception) {
                }
            }
        }.apply {
            name = "StudyPrepAmbientAudio"
            isDaemon = true
            start()
        }
    }

    fun stop() {
        isPlaying = false
        currentMode = 0
        try {
            audioThread?.interrupt()
        } catch (_: Exception) {
        }
        audioThread = null
    }
}

object FocusGuardManager {
    private const val PREFS_NAME = "studyprep_focus_guard"
    private const val KEY_ACTIVE = "is_active"
    private const val KEY_PASSCODE_LOCKED = "passcode_locked"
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
    var isStudyPrepWindowFocused: Boolean = false

    @Volatile
    var currentTrackedForegroundPkg: String = ""

    @Volatile
    var lastProcessedUsageEventTs: Long = 0L

    @Volatile
    private var guardStartGraceUntilMillis: Long = 0L

    @Volatile
    private var allowedSwitchUntilMillis: Long = 0L

    @Volatile
    private var lastRecordedPkg: String = ""

    @Volatile
    private var lastRecordedTime: Long = 0L

    fun isInStartGraceWindow(): Boolean =
        System.currentTimeMillis() <= guardStartGraceUntilMillis

    fun markAllowedAppSwitch(targetPkg: String) {
        currentTrackedForegroundPkg = targetPkg
        allowedSwitchUntilMillis = System.currentTimeMillis() + 3500L
    }

    fun clearAllowedAppSwitch() {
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

    fun isOverlayGranted(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(context)
        } else {
            true
        }
    }

    fun isUsageStatsGranted(context: Context): Boolean {
        return try {
            val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    context.packageName
                )
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    context.packageName
                )
            }
            mode == AppOpsManager.MODE_ALLOWED
        } catch (_: Exception) {
            false
        }
    }

    fun isAccessibilitySettingEnabled(context: Context): Boolean {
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

    fun isAccessibilityConnected(): Boolean = FocusAccessibilityService.instance != null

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

    fun isPasscodeLocked(context: Context): Boolean =
        prefs(context).getBoolean(KEY_PASSCODE_LOCKED, false)

    fun shouldEnforceLock(context: Context): Boolean =
        isActive(context) && (isBlockerEnabled(context) || isPasscodeLocked(context))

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

    fun recordBlockedAttemptIfNeeded(context: Context, packageName: String, appName: String) {
        val now = System.currentTimeMillis()
        if (packageName == lastRecordedPkg && now - lastRecordedTime < 3000L) {
            return
        }
        lastRecordedPkg = packageName
        lastRecordedTime = now

        val p = prefs(context)
        val count = p.getInt(KEY_BLOCKED_COUNT, 0) + 1
        val existing = p.getString(KEY_BLOCKED_LOG, "") ?: ""
        val safeName = appName.replace("|", " ").replace("\n", " ")
        val entry = "$packageName|$safeName|$now"
        val updated = if (existing.isBlank()) entry else "$existing\n$entry"
        p.edit()
            .putInt(KEY_BLOCKED_COUNT, count)
            .putString(KEY_BLOCKED_LOG, updated)
            .commit()
    }

    fun startFocusGuard(
        context: Context,
        endTimeMillis: Long,
        enableDnd: Boolean,
        dndLevel: Int,
        enableBlocker: Boolean,
        allowedPackages: List<String>,
        passcodeLocked: Boolean = true
    ) {
        val appCtx = context.applicationContext
        val p = prefs(appCtx)
        val wasAlreadyActive = p.getBoolean(KEY_ACTIVE, false)

        if (enableDnd && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val nm = appCtx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.isNotificationPolicyAccessGranted) {
                if (!wasAlreadyActive) {
                    p.edit().putInt(KEY_PREV_DND, nm.currentInterruptionFilter).commit()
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
            .putBoolean(KEY_PASSCODE_LOCKED, passcodeLocked)
            .putLong(KEY_END_TIME, endTimeMillis)
            .putBoolean(KEY_ENABLE_DND, enableDnd)
            .putInt(KEY_DND_LEVEL, dndLevel)
            .putBoolean(KEY_ENABLE_BLOCKER, enableBlocker || passcodeLocked)
            .putStringSet(KEY_ALLOWED_PKGS, allowedPackages.toSet())

        if (!wasAlreadyActive) {
            editor.putInt(KEY_BLOCKED_COUNT, 0)
            editor.putString(KEY_BLOCKED_LOG, "")
        }
        editor.commit()

        val now = System.currentTimeMillis()
        // 2.5s calm grace window while Study Mode opens and passcode dialog closes (zero start flicker!)
        guardStartGraceUntilMillis = now + 2500L
        clearAllowedAppSwitch()
        isStudyPrepInForeground = true
        currentTrackedForegroundPkg = appCtx.packageName
        lastProcessedUsageEventTs = now
        lastRecordedPkg = ""
        lastRecordedTime = 0L

        FocusShieldOverlay.hideImmediate(appCtx)
        scheduleEndAlarm(appCtx, endTimeMillis)
        startForegroundGuardService(appCtx)
        FocusAccessibilityService.instance?.onGuardStarted()
    }

    fun stopFocusGuard(context: Context, showNotification: Boolean = false) {
        val appCtx = context.applicationContext
        val p = prefs(appCtx)
        val wasActive = p.getBoolean(KEY_ACTIVE, false)
        val wasDndEnabled = p.getBoolean(KEY_ENABLE_DND, false)
        val prevDnd = p.getInt(KEY_PREV_DND, NotificationManager.INTERRUPTION_FILTER_ALL)

        p.edit()
            .putBoolean(KEY_ACTIVE, false)
            .putBoolean(KEY_PASSCODE_LOCKED, false)
            .putLong(KEY_END_TIME, 0L)
            .commit()

        AmbientFocusPlayer.stop()
        guardStartGraceUntilMillis = 0L
        clearAllowedAppSwitch()
        currentTrackedForegroundPkg = ""
        lastRecordedPkg = ""
        lastRecordedTime = 0L

        cancelEndAlarm(appCtx)
        FocusShieldOverlay.hideImmediate(appCtx)
        FocusAccessibilityService.instance?.onGuardStopped()
        stopForegroundGuardService(appCtx)

        if (wasDndEnabled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val nm = appCtx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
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
            showCompletionNotification(appCtx)
        }
    }

    /**
     * Smooth, zero-flicker lock enforcement:
     * Shows the steady Lock Shield once without fighting HyperOS by spamming startActivity() in a loop.
     */
    fun enforceBlock(context: Context, offenderPkg: String, isLauncher: Boolean) {
        val appCtx = context.applicationContext
        if (!shouldEnforceLock(appCtx)) {
            FocusShieldOverlay.hideImmediate(appCtx)
            return
        }
        if (isScreenOffOrLocked(appCtx) ||
            isInPhoneCall(appCtx) ||
            isPhoneCallApp(appCtx, offenderPkg)
        ) {
            FocusShieldOverlay.hideImmediate(appCtx)
            return
        }
        // Never flash the shield while Study Mode is initializing and StudyPrep is on screen
        if (isInStartGraceWindow() && (isStudyPrepInForeground || isLauncher)) {
            return
        }

        val appLabel = if (isLauncher) "Minimize / Home Screen" else resolveAppName(appCtx, offenderPkg)
        recordBlockedAttemptIfNeeded(appCtx, offenderPkg, appLabel)

        val reason = if (isLauncher) {
            if (isPasscodeLocked(appCtx)) {
                "Study Mode is passcode-locked!\nTap Return to StudyPrep and enter your session passcode to unlock (or wait for the timer to finish)."
            } else {
                "StudyPrep cannot be minimized during Study Mode.\nTap Return to StudyPrep or open one of your Allowed Apps below."
            }
        } else {
            "\"$appLabel\" is locked by Study Mode Passcode.\nReturn to StudyPrep and enter your session passcode to unlock."
        }

        // Steady, rock-solid overlay (no rapid startActivity tug-of-war!)
        FocusShieldOverlay.showOrUpdate(appCtx, reason)
    }

    fun bringStudyPrepToFront(context: Context) {
        try {
            val appCtx = context.applicationContext
            val launchIntent = appCtx.packageManager.getLaunchIntentForPackage(appCtx.packageName)?.apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
                )
            } ?: return

            try {
                appCtx.startActivity(launchIntent)
            } catch (_: Exception) {
                val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
                PendingIntent.getActivity(appCtx, 4215, launchIntent, piFlags).send()
            }
        } catch (_: Exception) {
        }
    }

    fun launchAllowedApp(context: Context, pkg: String): Boolean {
        return try {
            val appCtx = context.applicationContext
            markAllowedAppSwitch(pkg)
            val launchIntent = appCtx.packageManager.getLaunchIntentForPackage(pkg)?.apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
                )
            } ?: return false

            FocusShieldOverlay.hideImmediate(appCtx)
            try {
                appCtx.startActivity(launchIntent)
            } catch (_: Exception) {
                val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
                PendingIntent.getActivity(appCtx, pkg.hashCode(), launchIntent, piFlags).send()
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    fun isScreenOffOrLocked(context: Context): Boolean {
        return try {
            val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            if (!pm.isInteractive) return true
            val km = context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            km.isKeyguardLocked
        } catch (_: Exception) {
            false
        }
    }

    fun isSystemSurface(pkg: String): Boolean {
        return pkg == "com.android.systemui" ||
            pkg == "android" ||
            pkg == "com.google.android.permissioncontroller" ||
            pkg == "com.android.permissioncontroller" ||
            pkg == "com.android.packageinstaller" ||
            pkg == "com.android.packageinstaller"
    }

    fun isInPhoneCall(context: Context): Boolean {
        return try {
            val am = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val mode = am.mode
            mode == AudioManager.MODE_RINGTONE || mode == AudioManager.MODE_IN_CALL
        } catch (_: Exception) {
            false
        }
    }

    fun isPhoneCallApp(context: Context, pkg: String): Boolean {
        if (pkg.isBlank()) return false
        if (pkg == "com.android.incallui" ||
            pkg == "com.android.server.telecom" ||
            pkg == "com.android.phone" ||
            pkg == "com.android.dialer" ||
            pkg == "com.google.android.dialer" ||
            pkg == "com.samsung.android.incallui" ||
            pkg == "com.samsung.android.dialer" ||
            pkg == "com.miui.dialer" ||
            pkg == "com.xiaomi.dialer" ||
            pkg == "com.oneplus.dialer" ||
            pkg == "com.oplus.dialer" ||
            pkg == "com.coloros.incallui" ||
            pkg == "com.vivo.dialer" ||
            pkg == "com.android.emergency" ||
            pkg == "com.google.android.apps.safetyhub"
        ) {
            return true
        }
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val tm = context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager
                val defaultDialer = tm?.defaultDialerPackage
                !defaultDialer.isNullOrBlank() && pkg == defaultDialer
            } else {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    fun isEnabledKeyboard(context: Context, pkg: String): Boolean {
        return try {
            val imm = context.getSystemService(Context.INPUT_METHOD_SERVICE) as InputMethodManager
            imm.enabledInputMethodList.any { it.packageName == pkg }
        } catch (_: Exception) {
            false
        }
    }

    fun isHomeLauncher(context: Context, pkg: String): Boolean {
        if (pkg == "com.miui.home" ||
            pkg == "com.android.launcher" ||
            pkg == "com.android.launcher3" ||
            pkg == "com.google.android.apps.nexuslauncher" ||
            pkg == "com.sec.android.app.launcher" ||
            pkg == "com.oppo.launcher" ||
            pkg == "com.bbk.launcher2" ||
            pkg == "com.mi.android.globallauncher" ||
            pkg == "recents"
        ) {
            return true
        }
        val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val homePkg = context.packageManager.resolveActivity(homeIntent, PackageManager.MATCH_DEFAULT_ONLY)
            ?.activityInfo?.packageName
        return homePkg != null && pkg == homePkg
    }

    fun isExplicitlyAllowedApp(context: Context, pkg: String): Boolean {
        if (pkg.isBlank() || pkg == context.packageName || isHomeLauncher(context, pkg)) return false
        return getAllowedPackages(context).contains(pkg)
    }

    fun resolveAppName(context: Context, pkg: String): String {
        return try {
            val appInfo = context.packageManager.getApplicationInfo(pkg, 0)
            context.packageManager.getApplicationLabel(appInfo).toString()
        } catch (_: Exception) {
            pkg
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
                .setContentText("Passcode Lock, Do Not Disturb & App Blocker have been turned off automatically.")
                .setAutoCancel(true)

            if (contentIntent != null) {
                builder.setContentIntent(contentIntent)
            }

            nm.notify(4209, builder.build())
        } catch (_: Exception) {
        }
    }
}

/**
 * Smooth, flicker-free Full-Screen Lock Shield Overlay.
 * Uses debounced hiding & soft fade-in so transient HyperOS gestures never cause flashing.
 */
object FocusShieldOverlay {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var activeWindowManager: WindowManager? = null
    private var shieldView: View? = null
    private var reasonTextView: TextView? = null
    private var timerTextView: TextView? = null
    private var isShowing: Boolean = false
    private var lastReasonText: String = ""
    private var pendingHideRunnable: Runnable? = null

    fun showOrUpdate(context: Context, reason: String) {
        val appCtx = context.applicationContext
        mainHandler.post {
            // Cancel any pending hide so we never flicker!
            cancelPendingHideOnMain()

            if (!FocusGuardManager.shouldEnforceLock(appCtx)) {
                hideOnMain()
                return@post
            }

            if (isShowing && shieldView != null) {
                if (lastReasonText != reason) {
                    lastReasonText = reason
                    reasonTextView?.text = reason
                }
                updateCountdownOnMain(appCtx)
                return@post
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && FocusGuardManager.isOverlayGranted(appCtx)) {
                val wm = appCtx.getSystemService(Context.WINDOW_SERVICE) as WindowManager
                if (tryAttachShield(appCtx, wm, WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY, reason)) {
                    return@post
                }
            }

            val a11yService = FocusAccessibilityService.instance
            if (a11yService != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
                val wm = a11yService.getSystemService(Context.WINDOW_SERVICE) as WindowManager
                tryAttachShield(a11yService, wm, WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY, reason)
            }
        }
    }

    fun updateCountdown(context: Context) {
        val appCtx = context.applicationContext
        mainHandler.post {
            if (isShowing) {
                updateCountdownOnMain(appCtx)
            }
        }
    }

    /**
     * Debounced hide used when StudyPrep resumes, ensuring transient gesture bounces don't flash.
     */
    fun scheduleSmoothHide(context: Context, delayMs: Long = 160L) {
        val appCtx = context.applicationContext
        mainHandler.post {
            if (!isShowing) return@post
            cancelPendingHideOnMain()
            val task = Runnable {
                pendingHideRunnable = null
                if (!FocusGuardManager.shouldEnforceLock(appCtx) ||
                    (FocusGuardManager.isStudyPrepInForeground && FocusGuardManager.isStudyPrepWindowFocused) ||
                    FocusGuardManager.isInAllowedSwitchWindow()
                ) {
                    hideOnMain()
                }
            }
            pendingHideRunnable = task
            mainHandler.postDelayed(task, delayMs)
        }
    }

    fun hideImmediate(context: Context) {
        mainHandler.post {
            cancelPendingHideOnMain()
            hideOnMain()
        }
    }

    private fun cancelPendingHideOnMain() {
        pendingHideRunnable?.let { mainHandler.removeCallbacks(it) }
        pendingHideRunnable = null
    }

    private fun tryAttachShield(
        uiContext: Context,
        wm: WindowManager,
        windowType: Int,
        reason: String
    ): Boolean {
        return try {
            val root = buildShieldView(uiContext, reason).apply {
                alpha = 0f
            }
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                windowType,
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_FULLSCREEN or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.CENTER
            }

            wm.addView(root, params)
            activeWindowManager = wm
            shieldView = root
            lastReasonText = reason
            isShowing = true
            updateCountdownOnMain(uiContext.applicationContext)
            root.animate().alpha(1f).setDuration(140L).start()
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun hideOnMain() {
        val v = shieldView ?: run {
            isShowing = false
            return
        }
        val wm = activeWindowManager
        try {
            v.animate().cancel()
            wm?.removeViewImmediate(v)
        } catch (_: Exception) {
            try {
                wm?.removeView(v)
            } catch (_: Exception) {
            }
        }
        activeWindowManager = null
        shieldView = null
        reasonTextView = null
        timerTextView = null
        lastReasonText = ""
        isShowing = false
    }

    private fun updateCountdownOnMain(appCtx: Context) {
        val tv = timerTextView ?: return
        val endMs = FocusGuardManager.getEndTime(appCtx)
        val remainingSec = ((endMs - System.currentTimeMillis()) / 1000L).coerceAtLeast(0L)
        val hrs = remainingSec / 3600L
        val mins = (remainingSec % 3600L) / 60L
        val secs = remainingSec % 60L
        val formatted = if (hrs > 0) {
            String.format("%02d:%02d:%02d remaining", hrs, mins, secs)
        } else {
            String.format("%02d:%02d remaining", mins, secs)
        }
        if (tv.text != formatted) {
            tv.text = formatted
        }
    }

    private fun buildShieldView(ctx: Context, reason: String): View {
        val appCtx = ctx.applicationContext
        fun dp(value: Int): Int = TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            value.toFloat(),
            ctx.resources.displayMetrics
        ).toInt()

        val outer = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#FA0B1120"))
            setPadding(dp(28), dp(42), dp(28), dp(42))
            isClickable = true
            isFocusable = true
        }

        val card = LinearLayout(ctx).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            setPadding(dp(26), dp(28), dp(26), dp(28))
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#162032"))
                cornerRadius = dp(24).toFloat()
                setStroke(dp(1), Color.parseColor("#334155"))
            }
        }

        val isPassLocked = FocusGuardManager.isPasscodeLocked(appCtx)
        val badge = TextView(ctx).apply {
            text = if (isPassLocked) "PASSCODE LOCKED • STUDY MODE" else "STUDY MODE LOCKED"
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

        val title = TextView(ctx).apply {
            text = "Stay Focused!"
            setTextColor(Color.WHITE)
            textSize = 26f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, dp(16), 0, dp(6))
        }
        card.addView(title)

        val timerTv = TextView(ctx).apply {
            text = "Focus Guard Active"
            setTextColor(Color.parseColor("#38BDF8"))
            textSize = 18f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(14))
        }
        timerTextView = timerTv
        card.addView(timerTv)

        val reasonTv = TextView(ctx).apply {
            text = reason
            setTextColor(Color.parseColor("#CBD5E1"))
            textSize = 14.5f
            gravity = Gravity.CENTER
            setLineSpacing(dp(3).toFloat(), 1f)
            setPadding(0, 0, 0, dp(22))
        }
        reasonTextView = reasonTv
        card.addView(reasonTv)

        val returnBtn = Button(ctx).apply {
            text = if (isPassLocked) "Return to StudyPrep" else "Return to StudyPrep"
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
                hideImmediate(appCtx)
                FocusGuardManager.bringStudyPrepToFront(appCtx)
            }
        }
        card.addView(
            returnBtn,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
        )

        val allowed = FocusGuardManager.getAllowedPackages(appCtx).toList().sorted()
        if (allowed.isNotEmpty()) {
            val allowedHeader = TextView(ctx).apply {
                text = "ALLOWED APPS (TAP TO OPEN)"
                setTextColor(Color.parseColor("#94A3B8"))
                textSize = 11.5f
                typeface = Typeface.DEFAULT_BOLD
                letterSpacing = 0.08f
                setPadding(0, dp(22), 0, dp(10))
            }
            card.addView(allowedHeader)

            val scroll = ScrollView(ctx).apply {
                isVerticalScrollBarEnabled = true
            }
            val listLayout = LinearLayout(ctx).apply {
                orientation = LinearLayout.VERTICAL
            }
            for (pkg in allowed) {
                val appName = FocusGuardManager.resolveAppName(appCtx, pkg)
                val appBtn = Button(ctx).apply {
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
                        FocusGuardManager.launchAllowedApp(appCtx, pkg)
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
            dp(460).coerceAtMost((ctx.resources.displayMetrics.widthPixels * 0.9f).toInt()),
            LinearLayout.LayoutParams.WRAP_CONTENT
        )
        outer.addView(card, cardParams)
        return outer
    }
}

class StudyGuardForegroundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val notifId = 4211
    private var tickCount = 0

    private val ticker = object : Runnable {
        override fun run() {
            if (!FocusGuardManager.isActive(this@StudyGuardForegroundService)) {
                FocusShieldOverlay.hideImmediate(this@StudyGuardForegroundService)
                stopSelf()
                return
            }

            if (FocusGuardManager.shouldEnforceLock(this@StudyGuardForegroundService)) {
                checkForegroundViaUsageStats()
                FocusShieldOverlay.updateCountdown(this@StudyGuardForegroundService)
            } else {
                FocusShieldOverlay.hideImmediate(this@StudyGuardForegroundService)
            }

            tickCount++
            if (tickCount % 3 == 0) {
                updateOngoingNotification()
            }

            handler.postDelayed(this, 380L)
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

        tickCount = 0
        handler.removeCallbacks(ticker)
        handler.post(ticker)
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(ticker)
        super.onDestroy()
    }

    private fun checkForegroundViaUsageStats() {
        val ctx = applicationContext

        if (FocusGuardManager.isScreenOffOrLocked(ctx) ||
            FocusGuardManager.isInPhoneCall(ctx)
        ) {
            FocusShieldOverlay.hideImmediate(ctx)
            return
        }

        if (FocusGuardManager.isUsageStatsGranted(ctx)) {
            try {
                val usm = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
                val now = System.currentTimeMillis()
                val queryStart = (FocusGuardManager.lastProcessedUsageEventTs - 2000L)
                    .coerceAtLeast(now - 60_000L)
                val events = usm.queryEvents(queryStart, now)
                val ev = UsageEvents.Event()
                while (events.hasNextEvent()) {
                    events.getNextEvent(ev)
                    @Suppress("DEPRECATION")
                    val isResumed = (ev.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND) ||
                        (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                            ev.eventType == UsageEvents.Event.ACTIVITY_RESUMED)
                    if (isResumed && ev.timeStamp >= FocusGuardManager.lastProcessedUsageEventTs) {
                        val pkg = ev.packageName ?: continue
                        if (pkg.isNotBlank() &&
                            !FocusGuardManager.isSystemSurface(pkg) &&
                            !FocusGuardManager.isEnabledKeyboard(ctx, pkg)
                        ) {
                            FocusGuardManager.lastProcessedUsageEventTs = ev.timeStamp
                            FocusGuardManager.currentTrackedForegroundPkg = pkg
                        }
                    }
                }
            } catch (_: Exception) {
            }
        }

        if (FocusGuardManager.isStudyPrepInForeground) {
            val splitBlocked = FocusAccessibilityService.instance?.findBlockedWindowInStack()
            if (splitBlocked != null) {
                FocusGuardManager.enforceBlock(ctx, splitBlocked, isLauncher = false)
            } else if (FocusGuardManager.isStudyPrepWindowFocused) {
                FocusShieldOverlay.scheduleSmoothHide(ctx, 120L)
            }
            return
        }

        if (FocusGuardManager.isInAllowedSwitchWindow()) {
            return
        }

        val currentPkg = FocusGuardManager.currentTrackedForegroundPkg

        if (currentPkg.isNotBlank() &&
            (FocusGuardManager.isExplicitlyAllowedApp(ctx, currentPkg) ||
                FocusGuardManager.isPhoneCallApp(ctx, currentPkg))
        ) {
            FocusShieldOverlay.hideImmediate(ctx)
            return
        }

        val offender = if (currentPkg.isNotBlank() && currentPkg != packageName) {
            currentPkg
        } else {
            "com.miui.home"
        }
        val isLauncher = FocusGuardManager.isHomeLauncher(ctx, offender)
        FocusGuardManager.enforceBlock(ctx, offender, isLauncher = isLauncher)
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
        val mins = remainingSec / 60L
        val secs = remainingSec % 60L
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

        val isPassLocked = FocusGuardManager.isPasscodeLocked(this)
        builder.setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle("StudyPrep Passcode Lock Active ($timeText)")
            .setContentText(
                if (isPassLocked) {
                    "Passcode required to unlock or minimize until study time ends."
                } else {
                    "Auto-DND & Strict App Blocker ON until study time ends."
                }
            )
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

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onDestroy() {
        if (instance == this) instance = null
        super.onDestroy()
    }

    fun onGuardStarted() {
    }

    fun onGuardStopped() {
        FocusShieldOverlay.hideImmediate(this)
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (!FocusGuardManager.shouldEnforceLock(this)) {
            return
        }
        if (FocusGuardManager.isScreenOffOrLocked(this) ||
            FocusGuardManager.isInPhoneCall(this)
        ) {
            FocusShieldOverlay.hideImmediate(this)
            return
        }

        val eventPkg = event.packageName?.toString().orEmpty()
        val eventCls = event.className?.toString().orEmpty()

        if (eventCls.contains("Recents", ignoreCase = true) ||
            eventCls.contains("Overview", ignoreCase = true) ||
            eventCls.contains("TaskStack", ignoreCase = true)
        ) {
            if (!FocusGuardManager.isInAllowedSwitchWindow() && !FocusGuardManager.isInStartGraceWindow()) {
                FocusGuardManager.currentTrackedForegroundPkg = "recents"
                FocusGuardManager.enforceBlock(this, "recents", isLauncher = true)
            }
            return
        }

        if (eventPkg.isBlank() ||
            FocusGuardManager.isSystemSurface(eventPkg) ||
            FocusGuardManager.isEnabledKeyboard(this, eventPkg)
        ) {
            return
        }

        FocusGuardManager.currentTrackedForegroundPkg = eventPkg

        if (eventPkg == packageName) {
            if (FocusGuardManager.isStudyPrepInForeground && FocusGuardManager.isStudyPrepWindowFocused) {
                FocusShieldOverlay.scheduleSmoothHide(this, 120L)
            }
            return
        }

        if (FocusGuardManager.isHomeLauncher(this, eventPkg)) {
            if (!FocusGuardManager.isInAllowedSwitchWindow() && !FocusGuardManager.isInStartGraceWindow()) {
                FocusGuardManager.enforceBlock(this, eventPkg, isLauncher = true)
            }
            return
        }

        if (FocusGuardManager.isExplicitlyAllowedApp(this, eventPkg) ||
            FocusGuardManager.isPhoneCallApp(this, eventPkg)
        ) {
            FocusShieldOverlay.hideImmediate(this)
            return
        }

        FocusGuardManager.enforceBlock(this, eventPkg, isLauncher = false)
    }

    fun findBlockedWindowInStack(): String? {
        try {
            val windowList = windows ?: return null
            for (w in windowList) {
                if (w.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
                val rect = Rect()
                w.getBoundsInScreen(rect)
                if (rect.width() < 150 || rect.height() < 150) continue
                val pkg = w.root?.packageName?.toString().orEmpty()
                if (pkg.isBlank() ||
                    pkg == packageName ||
                    FocusGuardManager.isSystemSurface(pkg) ||
                    FocusGuardManager.isEnabledKeyboard(this, pkg) ||
                    FocusGuardManager.isHomeLauncher(this, pkg)
                ) {
                    continue
                }
                if (!FocusGuardManager.isExplicitlyAllowedApp(this, pkg) &&
                    !FocusGuardManager.isPhoneCallApp(this, pkg)
                ) {
                    return pkg
                }
            }
        } catch (_: Exception) {
        }
        return null
    }

    override fun onInterrupt() {
        FocusShieldOverlay.hideImmediate(this)
    }
}

class MainActivity : FlutterActivity() {
    private val channelName = "com.example.studyprep/focus_guard"
    private val notifPermissionRequestCode = 4301
    private val reqPickGallery = 4401
    private val reqCaptureCamera = 4402
    private val reqExportBackup = 4403
    private val reqImportBackup = 4404

    private var pendingNotifPermissionResult: MethodChannel.Result? = null
    private var pendingImageResult: MethodChannel.Result? = null
    private var pendingCameraImageUri: Uri? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingExportJson: String? = null
    private var pendingImportResult: MethodChannel.Result? = null

    override fun onResume() {
        super.onResume()
        FocusGuardManager.isStudyPrepInForeground = true
        FocusGuardManager.currentTrackedForegroundPkg = packageName
        FocusGuardManager.lastProcessedUsageEventTs = System.currentTimeMillis()
        FocusGuardManager.clearAllowedAppSwitch()
        StudyReminderManager.touchAppOpen(this)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        FocusGuardManager.isStudyPrepWindowFocused = hasFocus
        if (hasFocus && FocusGuardManager.isStudyPrepInForeground) {
            FocusGuardManager.currentTrackedForegroundPkg = packageName
            FocusGuardManager.lastProcessedUsageEventTs = System.currentTimeMillis()
            FocusShieldOverlay.scheduleSmoothHide(this, 100L)
        }
    }

    override fun onPause() {
        FocusGuardManager.isStudyPrepInForeground = false
        FocusGuardManager.isStudyPrepWindowFocused = false
        super.onPause()
    }

    override fun onDestroy() {
        AmbientFocusPlayer.stop()
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == notifPermissionRequestCode) {
            val granted = StudyReminderManager.isNotificationPermissionGranted(this)
            pendingNotifPermissionResult?.success(granted)
            pendingNotifPermissionResult = null
            if (granted) {
                StudyReminderManager.rescheduleAll(this)
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            reqPickGallery -> {
                val res = pendingImageResult
                pendingImageResult = null
                if (res == null) return
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    res.success(null)
                    return
                }
                Thread {
                    val encoded = encodeImageUriToBase64(uri)
                    runOnUiThread { res.success(encoded) }
                }.start()
            }

            reqCaptureCamera -> {
                val res = pendingImageResult
                val tempUri = pendingCameraImageUri
                pendingImageResult = null
                pendingCameraImageUri = null
                if (res == null) {
                    cleanupTempCameraUri(tempUri)
                    return
                }
                if (resultCode != Activity.RESULT_OK) {
                    cleanupTempCameraUri(tempUri)
                    res.success(null)
                    return
                }
                Thread {
                    var encoded: Map<String, Any>? = null
                    if (tempUri != null) {
                        encoded = encodeImageUriToBase64(tempUri)
                        cleanupTempCameraUri(tempUri)
                    }
                    if (encoded == null) {
                        val thumb = data?.extras?.get("data") as? Bitmap
                        if (thumb != null) {
                            encoded = encodeBitmapToBase64(thumb)
                        }
                    }
                    runOnUiThread { res.success(encoded) }
                }.start()
            }

            reqExportBackup -> {
                val res = pendingExportResult
                val payload = pendingExportJson
                pendingExportResult = null
                pendingExportJson = null
                if (res == null) return
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null || payload == null) {
                    res.success(false)
                    return
                }
                Thread {
                    val ok = try {
                        contentResolver.openOutputStream(uri)?.use { out ->
                            out.write(payload.toByteArray(Charsets.UTF_8))
                            out.flush()
                        }
                        true
                    } catch (_: Exception) {
                        false
                    }
                    runOnUiThread { res.success(ok) }
                }.start()
            }

            reqImportBackup -> {
                val res = pendingImportResult
                pendingImportResult = null
                if (res == null) return
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                if (uri == null) {
                    res.success(null)
                    return
                }
                Thread {
                    val text = try {
                        contentResolver.openInputStream(uri)?.bufferedReader(Charsets.UTF_8)?.use {
                            it.readText()
                        }
                    } catch (_: Exception) {
                        null
                    }
                    runOnUiThread { res.success(text) }
                }.start()
            }
        }
    }

    private fun cleanupTempCameraUri(uri: Uri?) {
        if (uri == null) return
        try {
            contentResolver.delete(uri, null, null)
        } catch (_: Exception) {
        }
    }

    private fun encodeImageUriToBase64(uri: Uri): Map<String, Any>? {
        return try {
            val boundsOpts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            contentResolver.openInputStream(uri)?.use {
                BitmapFactory.decodeStream(it, null, boundsOpts)
            }
            val origW = boundsOpts.outWidth
            val origH = boundsOpts.outHeight
            if (origW <= 0 || origH <= 0) return null

            var sampleSize = 1
            val maxDim = 1280
            while ((origW / sampleSize) > maxDim * 2 || (origH / sampleSize) > maxDim * 2) {
                sampleSize *= 2
            }

            val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sampleSize }
            val bmp = contentResolver.openInputStream(uri)?.use {
                BitmapFactory.decodeStream(it, null, decodeOpts)
            } ?: return null

            val encoded = encodeBitmapToBase64(bmp)
            if (!bmp.isRecycled) bmp.recycle()
            encoded
        } catch (_: Exception) {
            null
        }
    }

    private fun encodeBitmapToBase64(source: Bitmap): Map<String, Any>? {
        return try {
            val maxSide = 1280
            val w = source.width
            val h = source.height
            val scaled = if (w > maxSide || h > maxSide) {
                val ratio = minOf(maxSide.toFloat() / w.toFloat(), maxSide.toFloat() / h.toFloat())
                val newW = (w * ratio).toInt().coerceAtLeast(1)
                val newH = (h * ratio).toInt().coerceAtLeast(1)
                Bitmap.createScaledBitmap(source, newW, newH, true)
            } else {
                source
            }
            val out = ByteArrayOutputStream()
            scaled.compress(Bitmap.CompressFormat.JPEG, 82, out)
            val bytes = out.toByteArray()
            val finalW = scaled.width
            val finalH = scaled.height
            if (scaled !== source && !scaled.isRecycled) {
                scaled.recycle()
            }
            mapOf(
                "base64" to Base64.encodeToString(bytes, Base64.NO_WRAP),
                "mimeType" to "image/jpeg",
                "width" to finalW,
                "height" to finalH
            )
        } catch (_: Exception) {
            null
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (FocusGuardManager.shouldEnforceLock(this) &&
            !FocusGuardManager.isInAllowedSwitchWindow() &&
            !FocusGuardManager.isInStartGraceWindow() &&
            !FocusGuardManager.isScreenOffOrLocked(this) &&
            !FocusGuardManager.isInPhoneCall(this)
        ) {
            FocusGuardManager.isStudyPrepInForeground = false
            FocusGuardManager.isStudyPrepWindowFocused = false
            FocusGuardManager.currentTrackedForegroundPkg = "com.miui.home"
            FocusGuardManager.enforceBlock(this, "com.miui.home", isLauncher = true)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> {
                        val active = FocusGuardManager.isActive(this)
                        val a11yConnected = FocusGuardManager.isAccessibilityConnected()
                        val a11ySetting = FocusGuardManager.isAccessibilitySettingEnabled(this)
                        val overlayOk = FocusGuardManager.isOverlayGranted(this)
                        val usageOk = FocusGuardManager.isUsageStatsGranted(this)

                        result.success(
                            mapOf(
                                "dndGranted" to FocusGuardManager.isDndGranted(this),
                                "overlayGranted" to overlayOk,
                                "usageStatsGranted" to usageOk,
                                "accessibilityEnabled" to (a11yConnected || a11ySetting),
                                "accessibilityConnected" to a11yConnected,
                                "isActive" to active,
                                "passcodeLocked" to FocusGuardManager.isPasscodeLocked(this),
                                "endTimeMillis" to FocusGuardManager.getEndTime(this),
                                "enableDnd" to FocusGuardManager.isDndEnabled(this),
                                "enableBlocker" to FocusGuardManager.isBlockerEnabled(this),
                                "dndLevel" to FocusGuardManager.getDndLevel(this),
                                "sessionBlockedCount" to FocusGuardManager.getSessionBlockedCount(this),
                                "sessionBlockedLog" to FocusGuardManager.getSessionBlockedLog(this)
                            )
                        )
                    }

                    "getNotificationStatus" -> {
                        result.success(
                            mapOf(
                                "granted" to StudyReminderManager.isNotificationPermissionGranted(this)
                            )
                        )
                    }

                    "requestNotificationPermission" -> {
                        if (StudyReminderManager.isNotificationPermissionGranted(this)) {
                            result.success(true)
                        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            pendingNotifPermissionResult = result
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                notifPermissionRequestCode
                            )
                        } else {
                            result.success(false)
                        }
                    }

                    "openNotificationSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                            } else {
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                            }
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "syncReminders" -> {
                        val dailyEnabled = call.argument<Boolean>("dailyEnabled") ?: true
                        val dailyHour = call.argument<Int>("dailyHour") ?: 19
                        val dailyMinute = call.argument<Int>("dailyMinute") ?: 0
                        val inactivityEnabled = call.argument<Boolean>("inactivityEnabled") ?: true
                        val inactivityHours = call.argument<Int>("inactivityHours") ?: 24
                        val studentName = call.argument<String>("studentName") ?: "Student"
                        val examName = call.argument<String>("examName") ?: "Your Exam"
                        val ambition = call.argument<String>("ambition") ?: ""
                        val buddyEmoji = call.argument<String>("buddyEmoji") ?: "🦉"
                        val daysLeft = call.argument<Int>("daysLeft") ?: 0

                        StudyReminderManager.saveAndSchedule(
                            context = this,
                            dailyEnabled = dailyEnabled,
                            dailyHour = dailyHour,
                            dailyMinute = dailyMinute,
                            inactivityEnabled = inactivityEnabled,
                            inactivityHours = inactivityHours,
                            studentName = studentName,
                            examName = examName,
                            ambition = ambition,
                            buddyEmoji = buddyEmoji,
                            daysLeft = daysLeft
                        )
                        result.success(true)
                    }

                    "sendTestNotification" -> {
                        val ok = StudyReminderManager.showTestNotification(this)
                        result.success(ok)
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

                    "openOverlaySettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                Intent(
                                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                    Uri.parse("package:$packageName")
                                )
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

                    "openUsageAccessSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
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
                        val passcodeLocked = call.argument<Boolean>("passcodeLocked") ?: true
                        val allowedPackages =
                            call.argument<List<String>>("allowedPackages") ?: emptyList()

                        FocusGuardManager.startFocusGuard(
                            context = this,
                            endTimeMillis = endTimeMillis,
                            enableDnd = enableDnd,
                            dndLevel = dndLevel,
                            enableBlocker = enableBlocker,
                            allowedPackages = allowedPackages,
                            passcodeLocked = passcodeLocked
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
                            result.success(FocusGuardManager.launchAllowedApp(this, pkg))
                        }
                    }

                    "setKeepScreenOn" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runOnUiThread {
                            try {
                                if (enabled) {
                                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                } else {
                                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                }
                            } catch (_: Exception) {
                            }
                        }
                        result.success(true)
                    }

                    "playCompletionChime" -> {
                        playChimeAndVibrate()
                        result.success(true)
                    }

                    "startAmbientSound" -> {
                        val mode = call.argument<Int>("mode") ?: 0
                        AmbientFocusPlayer.start(mode)
                        result.success(true)
                    }

                    "stopAmbientSound" -> {
                        AmbientFocusPlayer.stop()
                        result.success(true)
                    }

                    "pickQuestionImage" -> {
                        val source = call.argument<String>("source") ?: "gallery"
                        if (pendingImageResult != null) {
                            result.success(null)
                        } else if (source == "camera") {
                            try {
                                val camIntent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
                                var tempUri: Uri? = null
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                                    val values = ContentValues().apply {
                                        put(
                                            MediaStore.Images.Media.DISPLAY_NAME,
                                            "studyprep_scan_${System.currentTimeMillis()}.jpg"
                                        )
                                        put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
                                        put(
                                            MediaStore.Images.Media.RELATIVE_PATH,
                                            "${Environment.DIRECTORY_PICTURES}/StudyPrep"
                                        )
                                    }
                                    tempUri = contentResolver.insert(
                                        MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                                        values
                                    )
                                    if (tempUri != null) {
                                        camIntent.putExtra(MediaStore.EXTRA_OUTPUT, tempUri)
                                        camIntent.addFlags(
                                            Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                                Intent.FLAG_GRANT_READ_URI_PERMISSION
                                        )
                                    }
                                }
                                pendingCameraImageUri = tempUri
                                pendingImageResult = result
                                @Suppress("DEPRECATION")
                                startActivityForResult(camIntent, reqCaptureCamera)
                            } catch (_: Exception) {
                                cleanupTempCameraUri(pendingCameraImageUri)
                                pendingCameraImageUri = null
                                pendingImageResult = null
                                result.success(null)
                            }
                        } else {
                            try {
                                val galIntent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "image/*"
                                }
                                pendingImageResult = result
                                @Suppress("DEPRECATION")
                                startActivityForResult(galIntent, reqPickGallery)
                            } catch (_: Exception) {
                                pendingImageResult = null
                                result.success(null)
                            }
                        }
                    }

                    "exportBackupFile" -> {
                        val jsonContent = call.argument<String>("json") ?: ""
                        val fileName = call.argument<String>("fileName") ?: "StudyPrep_Backup.json"
                        if (pendingExportResult != null || jsonContent.isBlank()) {
                            result.success(false)
                        } else {
                            try {
                                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "application/json"
                                    putExtra(Intent.EXTRA_TITLE, fileName)
                                }
                                pendingExportJson = jsonContent
                                pendingExportResult = result
                                @Suppress("DEPRECATION")
                                startActivityForResult(intent, reqExportBackup)
                            } catch (_: Exception) {
                                pendingExportJson = null
                                pendingExportResult = null
                                result.success(false)
                            }
                        }
                    }

                    "importBackupFile" -> {
                        if (pendingImportResult != null) {
                            result.success(null)
                        } else {
                            try {
                                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "*/*"
                                    putExtra(
                                        Intent.EXTRA_MIME_TYPES,
                                        arrayOf("application/json", "text/plain", "application/octet-stream")
                                    )
                                }
                                pendingImportResult = result
                                @Suppress("DEPRECATION")
                                startActivityForResult(intent, reqImportBackup)
                            } catch (_: Exception) {
                                pendingImportResult = null
                                result.success(null)
                            }
                        }
                    }

                    "syncHomeWidget" -> {
                        val examName = call.argument<String>("examName") ?: "Board Exams"
                        val daysLeft = call.argument<Int>("daysLeft") ?: 0
                        val streakDays = call.argument<Int>("streakDays") ?: 0
                        val todayDone = call.argument<Int>("todayDone") ?: 0
                        val todayTotal = call.argument<Int>("todayTotal") ?: 0
                        val studiedLabel = call.argument<String>("studiedLabel") ?: "0m"
                        val buddyEmoji = call.argument<String>("buddyEmoji") ?: "🦉"
                        val dailyPct = call.argument<Int>("dailyPct") ?: 0
                        StudyWidgetManager.saveAndRefresh(
                            context = this,
                            examName = examName,
                            daysLeft = daysLeft,
                            streakDays = streakDays,
                            todayDone = todayDone,
                            todayTotal = todayTotal,
                            studiedLabel = studiedLabel,
                            buddyEmoji = buddyEmoji,
                            dailyPct = dailyPct
                        )
                        result.success(true)
                    }

                    "requestPinHomeWidget" -> {
                        val pinned = StudyWidgetManager.requestPinWidget(this)
                        result.success(pinned)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun playChimeAndVibrate() {
        try {
            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                vm.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(
                    VibrationEffect.createOneShot(320L, VibrationEffect.DEFAULT_AMPLITUDE)
                )
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(320L)
            }
        } catch (_: Exception) {
        }

        Thread {
            try {
                val toneGen = ToneGenerator(AudioManager.STREAM_ALARM, 85)
                toneGen.startTone(ToneGenerator.TONE_PROP_BEEP, 150)
                Thread.sleep(190)
                toneGen.startTone(ToneGenerator.TONE_PROP_BEEP2, 180)
                Thread.sleep(230)
                toneGen.startTone(ToneGenerator.TONE_PROP_ACK, 260)
                Thread.sleep(320)
                toneGen.release()
            } catch (_: Exception) {
            }
        }.start()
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
