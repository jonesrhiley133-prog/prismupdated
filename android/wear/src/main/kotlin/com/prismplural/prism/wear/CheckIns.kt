package com.prismplural.prism.wear

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.VibrationEffect
import android.os.Vibrator
import androidx.core.app.NotificationCompat
import java.util.Calendar

/**
 * Gentle check-ins: every few hours between 9am and 9pm the watch gives a
 * soft buzz and asks who's here; tapping opens the switch list.
 */
object CheckIns {
    private const val CHANNEL = "checkins"
    private const val ID = 7320

    private fun intent(c: Context) = PendingIntent.getBroadcast(
        c,
        ID,
        Intent(c, CheckInReceiver::class.java),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    fun schedule(c: Context) {
        val am = c.getSystemService(AlarmManager::class.java) ?: return
        val hours = WearState.checkInHours(c)
        am.cancel(intent(c))
        if (hours <= 0) return
        val period = hours * AlarmManager.INTERVAL_HOUR
        am.setInexactRepeating(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + period, period, intent(c))
    }

    fun fire(c: Context) {
        val h = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        if (h < 9 || h >= 21) return
        val nm = c.getSystemService(NotificationManager::class.java) ?: return
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL, c.getString(R.string.checkin_channel), NotificationManager.IMPORTANCE_DEFAULT).apply {
                enableVibration(false)
                setSound(null, null)
            },
        )
        val open = PendingIntent.getActivity(
            c,
            ID,
            Intent(c, WearMainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val n = NotificationCompat.Builder(c, CHANNEL)
            .setSmallIcon(R.drawable.ic_prism)
            .setContentTitle(c.getString(R.string.checkin_title))
            .setContentText(c.getString(R.string.checkin_text))
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        try {
            nm.notify(ID, n)
        } catch (_: SecurityException) {
        }
        // One soft tap rather than a full alert.
        try {
            c.getSystemService(Vibrator::class.java)?.vibrate(VibrationEffect.createOneShot(90, 60))
        } catch (_: Exception) {
        }
    }
}

class CheckInReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = CheckIns.fire(context)
}

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) CheckIns.schedule(context)
    }
}
