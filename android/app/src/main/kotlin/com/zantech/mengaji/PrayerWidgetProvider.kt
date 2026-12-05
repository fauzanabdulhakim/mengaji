package com.zantech.mengaji

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject

class PrayerWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_prayer)

            val jsonString = widgetData.getString("widget_prayer_data", null)
            if (jsonString != null) {
                try {
                    val json = JSONObject(jsonString)
                    val prayerName = json.optString("nextPrayerName", "Subuh")
                    val prayerTime = json.optString("nextPrayerTime", "04:30")
                    val location = json.optString("location", "Jakarta")

                    views.setTextViewText(R.id.widget_prayer_name, prayerName)
                    views.setTextViewText(R.id.widget_prayer_time, prayerTime)
                    views.setTextViewText(R.id.widget_prayer_location, location)
                } catch (_: Exception) {}
            }

            // Open app on click
            val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            if (intent != null) {
                intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
                val pendingIntent = PendingIntent.getActivity(
                    context, 0, intent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                views.setOnClickPendingIntent(R.id.widget_prayer_name, pendingIntent)
                views.setOnClickPendingIntent(R.id.widget_prayer_time, pendingIntent)
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
