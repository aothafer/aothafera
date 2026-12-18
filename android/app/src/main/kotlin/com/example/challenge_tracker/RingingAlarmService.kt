package com.example.challenge_tracker

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.graphics.BitmapFactory
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

class RingingAlarmService : Service() {
    private var player: MediaPlayer? = null

    private data class ActiveAlarm(val challengeId: String?, val title: String, val body: String)

    // All alarms that fired since the last stop. Alarms sharing a time share one
    // ringtone, but each keeps its own notification.
    private val activeAlarms = LinkedHashMap<Int, ActiveAlarm>()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            activeAlarms.clear()
            stopRinging()
            return START_NOT_STICKY
        }

        val alarmId = intent?.getIntExtra("id", NOTIFICATION_ID) ?: NOTIFICATION_ID
        val alarm = ActiveAlarm(
            challengeId = intent?.getStringExtra("challengeId"),
            title = intent?.getStringExtra("title") ?: "حان وقت تحديك",
            body = intent?.getStringExtra("body") ?: "افتح التطبيق وسجّل تقدمك",
        )
        activeAlarms[alarmId] = alarm
        startForeground(NOTIFICATION_ID, createRingingNotification())
        if (!alarm.challengeId.isNullOrBlank()) {
            showProgressNotification(alarmId, alarm.challengeId, alarm.title, alarm.body)
        }
        startAlarmTone()
        // Redeliver every alarm that is still ringing if Android restarts us.
        return START_REDELIVER_INTENT
    }

    private fun createRingingNotification(): Notification {
        ensureChannel()
        val stopIntent = Intent(this, RingingAlarmService::class.java)
            .setAction(ACTION_STOP)
        val stopPendingIntent = PendingIntent.getService(
            this,
            STOP_REQUEST_CODE,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val single = activeAlarms.values.singleOrNull()
        val title = single?.title ?: "منبه التحديات (${activeAlarms.size})"
        val body = single?.body ?: activeAlarms.values.joinToString("، ") { it.title }

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_logo)
            .setLargeIcon(BitmapFactory.decodeResource(resources, R.mipmap.ic_launcher))
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setContentIntent(openAppIntent(NOTIFICATION_ID, single?.challengeId))
            .addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                "إيقاف المنبه",
                stopPendingIntent,
            )
        if (single == null) {
            val style = NotificationCompat.InboxStyle()
            activeAlarms.values.forEach { style.addLine(it.title) }
            builder.setStyle(style)
        }
        return builder.build()
    }

    private fun openAppIntent(requestCode: Int, challengeId: String?): PendingIntent {
        val openIntent = Intent(this, MainActivity::class.java)
            // A distinct action keeps the alarm scheduler's intents (same request
            // code, no extras) from overwriting the challenge id stored here.
            .setAction("com.example.challenge_tracker.OPEN_$requestCode")
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            )
        if (!challengeId.isNullOrBlank()) {
            openIntent.putExtra(MainActivity.EXTRA_CHALLENGE_ID, challengeId)
        }
        return PendingIntent.getActivity(
            this,
            requestCode,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun showProgressNotification(
        alarmId: Int,
        challengeId: String,
        title: String,
        body: String,
    ) {
        ensureFollowUpChannel()
        val notification = NotificationCompat.Builder(this, FOLLOW_UP_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_logo)
            .setLargeIcon(BitmapFactory.decodeResource(resources, R.mipmap.ic_launcher))
            .setContentTitle(title)
            .setContentText(body)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(openAppIntent(alarmId, challengeId))
            .build()
        getSystemService(NotificationManager::class.java).notify(alarmId, notification)
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "منبهات التحديات التي ترن",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "منبه مستمر لتذكيرك بموعد التحدي"
            setSound(null, null)
            enableVibration(true)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(channel)
    }

    private fun ensureFollowUpChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(FOLLOW_UP_CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            FOLLOW_UP_CHANNEL_ID,
            "تذكير بتسجيل التقدم",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "إشعار هادئ لفتح تسجيل التقدم في التحدي"
            setSound(null, null)
            enableVibration(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun startAlarmTone() {
        if (player != null) return
        val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            ?: return
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        player = MediaPlayer().apply {
            setAudioAttributes(attributes)
            isLooping = true
            setOnPreparedListener { mediaPlayer -> mediaPlayer.start() }
            setOnErrorListener { mediaPlayer, _, _ ->
                mediaPlayer.release()
                if (player === mediaPlayer) player = null
                true
            }
            try {
                setDataSource(this@RingingAlarmService, alarmUri)
                prepareAsync()
            } catch (_: Exception) {
                release()
                player = null
            }
        }
    }

    private fun stopRinging() {
        player?.let {
            try {
                if (it.isPlaying) it.stop()
            } catch (_: IllegalStateException) {
                // The player may not have finished preparing yet.
            }
            it.release()
        }
        player = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        player?.release()
        player = null
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL_ID = "challenge_ringing_alarm_v1"
        private const val FOLLOW_UP_CHANNEL_ID = "challenge_progress_follow_up_v1"
        private const val NOTIFICATION_ID = 2147483644
        private const val STOP_REQUEST_CODE = 2147483643
        const val ACTION_STOP = "com.example.challenge_tracker.STOP_ALARM"
    }
}
