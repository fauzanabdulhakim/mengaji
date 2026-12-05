package com.zantech.mengaji

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject

class AyahWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_ayah)

            val jsonString = widgetData.getString("widget_ayah_data", null)
            if (jsonString != null) {
                try {
                    val json = JSONObject(jsonString)
                    val arabic = json.optString("arabic", "بِسْمِ اللَّهِ")
                    val translation = json.optString("translation", "Dengan menyebut nama Allah")
                    val surah = json.optString("surah", "QS. Al-Fatihah: 1")

                    views.setTextViewText(R.id.widget_ayah_arabic, arabic)
                    views.setTextViewText(R.id.widget_ayah_translation, translation)
                    views.setTextViewText(R.id.widget_ayah_surah, surah)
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
                views.setOnClickPendingIntent(R.id.widget_ayah_arabic, pendingIntent)
                views.setOnClickPendingIntent(R.id.widget_ayah_translation, pendingIntent)
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
