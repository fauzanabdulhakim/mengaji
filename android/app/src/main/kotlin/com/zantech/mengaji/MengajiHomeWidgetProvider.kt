package com.zantech.mengaji

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject

class MengajiHomeWidgetProvider : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)

        val action = intent.action
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            val appWidgetManager = AppWidgetManager.getInstance(context)
            val componentName = ComponentName(context, MengajiHomeWidgetProvider::class.java)
            val appWidgetIds = appWidgetManager.getAppWidgetIds(componentName)

            Log.d(
                "MengajiHomeWidget",
                "onReceive $action for " + appWidgetIds.size + " widget(s)",
            )

            if (appWidgetIds.isNotEmpty()) {
                val widgetData = HomeWidgetPlugin.getData(context)
                onUpdate(context, appWidgetManager, appWidgetIds, widgetData)
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        Log.d(
            "MengajiHomeWidget",
            "onUpdate(3) called for " + appWidgetIds.size + " widget(s)",
        )
        val widgetData = HomeWidgetPlugin.getData(context)
        onUpdate(context, appWidgetManager, appWidgetIds, widgetData)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        Log.d("MengajiHomeWidget", "onUpdate called for " + appWidgetIds.size + " widget(s)")
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_mengaji_home)

            val jsonString = widgetData.getString("home_progress_summary", null)
            if (jsonString != null) {
                try {
                    Log.d("MengajiHomeWidget", "Raw JSON from widgetData: $jsonString")
                    val json = JSONObject(jsonString)
                    val name = json.optString("userName", "Pengguna")
                    val ayahDone = json.optInt("ayahDone", 0)
                    val surahDone = json.optInt("surahDone", 0)
                    val streak = json.optInt("dailyStreak", 0)
                    val avatarPath = json.optString("avatarPath", "")
                    val lastTitle = json.optString("lastTitle", "")
                    val lastSubtitle = json.optString("lastSubtitle", "")
                    val themePref = json.optInt("themePreference", -1)

                    Log.d(
                        "MengajiHomeWidget",
                        "Parsed values -> ayah=$ayahDone, surah=$surahDone, streak=$streak, lastTitle=$lastTitle, themePref=$themePref",
                    )

                    val uiMode =
                        context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
                    val isSystemDark = uiMode == Configuration.UI_MODE_NIGHT_YES
                    val isDark = when (themePref) {
                        1 -> false // light
                        2 -> true // dark
                        else -> isSystemDark // system: ikut konfigurasi device
                    }

                    val primaryTextColor: Int
                    val secondaryTextColor: Int
                    val accentTextColor: Int
                    val backgroundRes: Int

                    if (isDark) {
                        primaryTextColor = 0xFFFFFFFF.toInt()
                        secondaryTextColor = 0xB3FFFFFF.toInt()
                        accentTextColor = 0xFFE5E7EB.toInt()
                        backgroundRes = R.drawable.widget_mengaji_background
                    } else {
                        primaryTextColor = 0xFF0F172A.toInt()
                        secondaryTextColor = 0xFF6B7280.toInt()
                        accentTextColor = 0xFF047857.toInt()
                        backgroundRes = R.drawable.widget_mengaji_background_light
                    }

                    views.setInt(R.id.widget_root, "setBackgroundResource", backgroundRes)

                    views.setTextColor(R.id.text_name, primaryTextColor)
                    views.setTextColor(R.id.text_ayat_done, primaryTextColor)
                    views.setTextColor(R.id.text_streak_value, primaryTextColor)
                    views.setTextColor(R.id.text_surah_done, primaryTextColor)
                    views.setTextColor(R.id.text_ayat_label, secondaryTextColor)
                    views.setTextColor(R.id.text_streak_label, secondaryTextColor)
                    views.setTextColor(R.id.text_surah_label, secondaryTextColor)
                    views.setTextColor(R.id.text_last_label, secondaryTextColor)
                    views.setTextColor(R.id.text_last_value, accentTextColor)

                    views.setTextViewText(R.id.text_name, name)
                    views.setTextViewText(R.id.text_ayat_done, ayahDone.toString())
                    views.setTextViewText(R.id.text_surah_done, surahDone.toString())
                    views.setTextViewText(R.id.text_streak_value, streak.toString())

                    val trimmedName = name.trim()
                    val avatarInitial =
                        if (trimmedName.isNotEmpty()) trimmedName.substring(0, 1).uppercase()
                        else "?"

                    val lastText = if (lastTitle.isNotEmpty()) {
                        if (lastSubtitle.isNotEmpty()) {
                            "$lastTitle • $lastSubtitle"
                        } else {
                            lastTitle
                        }
                    } else {
                        ""
                    }

                    val launchIntent =
                        context.packageManager.getLaunchIntentForPackage(context.packageName)
                    if (launchIntent != null) {
                        launchIntent.flags =
                            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
                        val pendingIntent = PendingIntent.getActivity(
                            context,
                            0,
                            launchIntent,
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                        )
                        views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)
                    }

                    if (lastText.isNotEmpty()) {
                        views.setTextViewText(R.id.text_last_value, lastText)
                    } else {
                        views.setTextViewText(
                            R.id.text_last_value,
                            "Belum ada bacaan terakhir",
                        )
                    }

                    if (avatarPath.isNotEmpty()) {
                        val bitmap = BitmapFactory.decodeFile(avatarPath)
                        if (bitmap != null) {
                            val circle = toCircularBitmap(bitmap)
                            views.setImageViewBitmap(R.id.image_avatar, circle)
                            views.setViewVisibility(R.id.image_avatar, View.VISIBLE)
                            views.setViewVisibility(R.id.text_avatar_initial, View.GONE)
                        } else {
                            views.setViewVisibility(R.id.image_avatar, View.GONE)
                            views.setViewVisibility(R.id.text_avatar_initial, View.VISIBLE)
                            views.setTextViewText(R.id.text_avatar_initial, avatarInitial)
                        }
                    } else {
                        views.setViewVisibility(R.id.image_avatar, View.GONE)
                        views.setViewVisibility(R.id.text_avatar_initial, View.VISIBLE)
                        views.setTextViewText(R.id.text_avatar_initial, avatarInitial)
                    }
                } catch (_: Exception) {
                    views.setTextViewText(R.id.text_name, "Pengguna")
                }
            } else {
                views.setTextViewText(R.id.text_name, "Pengguna")
                views.setTextViewText(
                    R.id.text_last_value,
                    "Belum ada bacaan terakhir",
                )
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}

private fun toCircularBitmap(source: Bitmap): Bitmap {
    val size = minOf(source.width, source.height)
    val output = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(output)

    val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    val rect = Rect(0, 0, size, size)
    val radius = size / 2f

    canvas.drawCircle(radius, radius, radius, paint)
    paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
    canvas.drawBitmap(source, null, rect, paint)

    return output
}
