package com.zantech.mengaji

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.util.Calendar
import java.util.Date
import org.json.JSONObject

class AdhanDailyAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        try {
            val action = intent?.action
            Log.i(TAG, "onReceive action=$action")

            when (action) {
                Intent.ACTION_BOOT_COMPLETED,
                Intent.ACTION_MY_PACKAGE_REPLACED -> {
                    scheduleNextDailyJob(context)
                }
                ACTION_RUN_DAILY_JOB -> {
                    scheduleNextDailyJob(context)
                    runDailyJob(context)
                }
                ACTION_SHOW_ADHAN_NOTIFICATION -> {
                    if (intent != null) {
                        showAdhanNotification(context, intent)
                    }
                }
                ACTION_STOP_ADHAN -> {
                    val notifId = intent?.getIntExtra("notificationId", -1) ?: -1
                    if (notifId != -1) {
                        val notificationManager =
                            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                        notificationManager.cancel(notifId)
                        Log.i(TAG, "Cancelled adhan notification id=$notifId from stop action")
                    }
                }
                else -> {
                    // Jika dipicu tanpa action spesifik, jadwalkan ulang saja sebagai safety.
                    scheduleNextDailyJob(context)
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Error handling broadcast in AdhanDailyAlarmReceiver", e)
        }
    }

    companion object {
        private const val TAG = "AdhanDailyAlarmReceiver"

        private const val ACTION_RUN_DAILY_JOB =
            "com.zantech.mengaji.ACTION_RUN_ADHAN_DAILY_JOB"
        const val ACTION_SHOW_ADHAN_NOTIFICATION =
            "com.zantech.mengaji.ACTION_SHOW_ADHAN_NOTIFICATION"
        const val ACTION_STOP_ADHAN =
            "com.zantech.mengaji.ACTION_STOP_ADHAN"

        private const val PREFS_NAME = "FlutterSharedPreferences"
        private const val KEY_CITY_ID = "flutter.prayer_saved_city_id"
        private const val KEY_ADHAN_SETTINGS = "flutter.adzan_notification_settings"

        /**
         * Menjadwalkan alarm secara aman pada Android 12+ (API 31+) dan Android 14+ (API 34+).
         * Jika izin SCHEDULE_EXACT_ALARM belum diberikan pengguna, otomatis fallback ke
         * inexact alarm (setAndAllowWhileIdle) agar aplikasi tidak mengalami Force Close (SecurityException).
         */
        @JvmStatic
        fun setSafeExactAlarm(
            alarmManager: AlarmManager,
            triggerAt: Long,
            pendingIntent: PendingIntent,
        ) {
            try {
                val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    alarmManager.canScheduleExactAlarms()
                } else {
                    true
                }

                if (canExact) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        alarmManager.setExactAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            triggerAt,
                            pendingIntent,
                        )
                    } else {
                        alarmManager.setExact(
                            AlarmManager.RTC_WAKEUP,
                            triggerAt,
                            pendingIntent,
                        )
                    }
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pendingIntent,
                    )
                    Log.w(TAG, "Exact alarm permission not granted yet; fallback to setAndAllowWhileIdle")
                } else {
                    alarmManager.set(
                        AlarmManager.RTC_WAKEUP,
                        triggerAt,
                        pendingIntent,
                    )
                }
            } catch (se: SecurityException) {
                Log.w(TAG, "SecurityException scheduling exact alarm; falling back to inexact alarm", se)
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        alarmManager.setAndAllowWhileIdle(
                            AlarmManager.RTC_WAKEUP,
                            triggerAt,
                            pendingIntent,
                        )
                    } else {
                        alarmManager.set(
                            AlarmManager.RTC_WAKEUP,
                            triggerAt,
                            pendingIntent,
                        )
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to schedule fallback alarm", e)
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to schedule alarm", e)
            }
        }

        @JvmStatic
        fun scheduleNextDailyJob(context: Context) {
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
                ?: return

            val intent = Intent(context, AdhanDailyAlarmReceiver::class.java).apply {
                action = ACTION_RUN_DAILY_JOB
            }

            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }

            val pendingIntent = PendingIntent.getBroadcast(
                context,
                0,
                intent,
                flags,
            )

            val calendar = Calendar.getInstance()
            calendar.timeInMillis = System.currentTimeMillis()
            calendar.set(Calendar.SECOND, 0)
            calendar.set(Calendar.MILLISECOND, 0)
            calendar.set(Calendar.HOUR_OF_DAY, 0)
            calendar.set(Calendar.MINUTE, 30)

            if (calendar.timeInMillis <= System.currentTimeMillis()) {
                calendar.add(Calendar.DAY_OF_MONTH, 1)
            }

            val triggerAt = calendar.timeInMillis
            Log.i(TAG, "Schedule next daily job at ${Date(triggerAt)}")

            setSafeExactAlarm(alarmManager, triggerAt, pendingIntent)
        }
    }

    private fun runDailyJob(context: Context) {
        Thread {
            try {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val cityId = prefs.getString(KEY_CITY_ID, "1301") ?: "1301"

                val now = Calendar.getInstance()
                val year = now.get(Calendar.YEAR)
                val month = now.get(Calendar.MONTH) + 1
                val day = now.get(Calendar.DAY_OF_MONTH)

                val url = URL("https://api.myquran.com/v2/sholat/jadwal/$cityId/$year/$month/$day")
                val conn = (url.openConnection() as HttpURLConnection).apply {
                    requestMethod = "GET"
                    connectTimeout = 10000
                    readTimeout = 10000
                }

                val responseCode = conn.responseCode
                if (responseCode != HttpURLConnection.HTTP_OK) {
                    Log.w(TAG, "Failed to fetch prayer times: code=$responseCode")
                    conn.disconnect()
                    return@Thread
                }

                val inputStream = conn.inputStream
                val reader = BufferedReader(InputStreamReader(inputStream))
                val body = reader.use { it.readText() }
                conn.disconnect()

                val root = JSONObject(body)
                val data = root.getJSONObject("data")
                val jadwal = data.getJSONObject("jadwal")
                val cityNameRaw = data.optString("lokasi", cityId)
                val cityName = cityNameRaw

                val enabledSettings = parseAdhanSettings(prefs)

                val ids = arrayOf(
                    "imsak",
                    "subuh",
                    "terbit",
                    "dhuha",
                    "dzuhur",
                    "ashar",
                    "maghrib",
                    "isya",
                )

                for (id in ids) {
                    if (!isEnabled(enabledSettings, id)) {
                        Log.d(TAG, "Skip adhan $id because disabled in settings")
                        continue
                    }
                    val rawTime = jadwal.optString(id, null)
                    val hm = parseHourMinute(rawTime)
                    if (hm == null) {
                        Log.w(TAG, "Cannot parse time for $id: raw='$rawTime'")
                        continue
                    }

                    val cal = Calendar.getInstance()
                    cal.set(Calendar.YEAR, year)
                    cal.set(Calendar.MONTH, month - 1)
                    cal.set(Calendar.DAY_OF_MONTH, day)
                    cal.set(Calendar.HOUR_OF_DAY, hm.first)
                    cal.set(Calendar.MINUTE, hm.second)
                    cal.set(Calendar.SECOND, 0)
                    cal.set(Calendar.MILLISECOND, 0)
                    val triggerAt = cal.timeInMillis

                    if (triggerAt <= System.currentTimeMillis()) {
                        Log.d(
                            TAG,
                            "Skip scheduling adhan $id because time already passed: ${Date(triggerAt)}",
                        )
                        continue
                    }

                    val label = labelForId(id)
                    val isSubuh = id == "subuh"
                    scheduleAdhanAlarm(context, id, label, cityName, isSubuh, triggerAt)
                }
            } catch (e: Exception) {
                Log.e(TAG, "Error in runDailyJob", e)
            }
        }.start()
    }

    private fun parseAdhanSettings(prefs: android.content.SharedPreferences): Map<String, Boolean> {
        val raw = prefs.getString(KEY_ADHAN_SETTINGS, null) ?: return emptyMap()
        return try {
            val result = mutableMapOf<String, Boolean>()
            val json = JSONObject(raw)
            val keys = json.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                result[key] = json.optBoolean(key, true)
            }
            result
        } catch (e: Exception) {
            Log.w(TAG, "Failed to parse adhan settings JSON", e)
            emptyMap()
        }
    }

    private fun isEnabled(settings: Map<String, Boolean>, id: String): Boolean {
        return settings[id] ?: true
    }

    private fun parseHourMinute(raw: String?): Pair<Int, Int>? {
        if (raw.isNullOrEmpty()) return null
        val parts = raw.split(":")
        val hour = parts.getOrNull(0)?.toIntOrNull() ?: return null
        val minute = parts.getOrNull(1)?.toIntOrNull() ?: 0
        return Pair(hour, minute)
    }

    private fun labelForId(id: String): String {
        return when (id) {
            "imsak" -> "Imsak"
            "subuh" -> "Subuh"
            "terbit" -> "Terbit"
            "dhuha" -> "Dhuha"
            "dzuhur" -> "Dzuhur"
            "ashar" -> "Ashar"
            "maghrib" -> "Maghrib"
            "isya" -> "Isya"
            else -> id
        }
    }

    private fun scheduleAdhanAlarm(
        context: Context,
        id: String,
        label: String,
        cityName: String,
        isSubuh: Boolean,
        triggerAt: Long,
    ) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
            ?: return

        val intent = Intent(context, AdhanDailyAlarmReceiver::class.java).apply {
            action = ACTION_SHOW_ADHAN_NOTIFICATION
            putExtra("id", id)
            putExtra("label", label)
            putExtra("cityName", cityName)
            putExtra("isSubuh", isSubuh)
        }

        val requestCode = buildNotificationIdForTime(triggerAt, id)

        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            flags,
        )

        setSafeExactAlarm(alarmManager, triggerAt, pendingIntent)
        Log.i(TAG, "Scheduled adhan $id at ${Date(triggerAt)} with requestCode=$requestCode")
    }

    private fun buildNotificationIdForTime(triggerAt: Long, id: String): Int {
        val cal = Calendar.getInstance()
        cal.timeInMillis = triggerAt
        val y = cal.get(Calendar.YEAR)
        val m = cal.get(Calendar.MONTH) + 1
        val d = cal.get(Calendar.DAY_OF_MONTH)
        val base = y * 10000 + m * 100 + d
        val offset = when (id) {
            "imsak" -> 1
            "subuh" -> 2
            "terbit" -> 3
            "dhuha" -> 4
            "dzuhur" -> 5
            "ashar" -> 6
            "maghrib" -> 7
            "isya" -> 8
            else -> 9
        }
        return base * 10 + offset
    }

    private fun showAdhanNotification(context: Context, intent: Intent) {
        val id = intent.getStringExtra("id") ?: return
        val label = intent.getStringExtra("label") ?: id
        val cityName = intent.getStringExtra("cityName") ?: ""
        val isSubuh = intent.getBooleanExtra("isSubuh", false)

        val channelId = if (isSubuh) "adhan_subuh_channel" else "adhan_biasa_channel"
        val channelName = if (isSubuh) "Adzan Subuh" else "Adzan"
        val channelDescription =
            if (isSubuh) "Notifikasi adzan Subuh (native)" else "Notifikasi adzan (native)"

        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val importance = NotificationManager.IMPORTANCE_HIGH
            val channel = NotificationChannel(channelId, channelName, importance).apply {
                description = channelDescription
                enableVibration(true)
            }
            notificationManager.createNotificationChannel(channel)
        }

        val soundResId = if (isSubuh) R.raw.adzan_subuh else R.raw.adzan_biasa
        val soundUri = Uri.parse("android.resource://${context.packageName}/$soundResId")

        val notificationId = buildNotificationIdForTime(System.currentTimeMillis(), id)

        val stopIntent = Intent(context, AdhanDailyAlarmReceiver::class.java).apply {
            action = ACTION_STOP_ADHAN
            putExtra("notificationId", notificationId)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val stopPendingIntent = PendingIntent.getBroadcast(
            context,
            notificationId,
            stopIntent,
            flags,
        )
        val stopAction = NotificationCompat.Action.Builder(
            R.mipmap.ic_launcher,
            "Stop Adzan",
            stopPendingIntent,
        ).build()

        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("Waktu Adzan $label")
            .setContentText("Sudah masuk waktu $label di $cityName")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setSound(soundUri)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .addAction(stopAction)

        notificationManager.notify(notificationId, builder.build())

        Log.i(TAG, "Showed adhan notification id=$id, label=$label, city=$cityName")
    }
}
