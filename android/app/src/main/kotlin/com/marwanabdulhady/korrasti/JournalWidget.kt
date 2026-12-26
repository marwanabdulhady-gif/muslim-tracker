package com.marwanabdulhady.korrasti

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar

/**
 * "Today" widget. The app saves the day's numbers and the prayer times;
 * the next prayer is worked out here, so it stays right while the app is closed.
 */
class JournalWidget : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_journal)
            val ar = widgetData.getString("w_lang", "ar") == "ar"

            views.setTextViewText(R.id.w_date, widgetData.getString("w_date", "☾ كُرّاستي"))
            views.setTextViewText(R.id.w_hijri, widgetData.getString("w_hijri", ""))

            val percent = widgetData.getInt("w_percent", 0).coerceIn(0, 100)
            views.setTextViewText(R.id.w_percent, "$percent%")
            views.setProgressBar(R.id.w_progress, 100, percent, false)
            views.setTextViewText(R.id.w_fard, "🕌 ${widgetData.getInt("w_fard", 0)}/5")
            views.setTextViewText(R.id.w_water, "💧 ${widgetData.getInt("w_water", 0)}/8")

            val task = widgetData.getString("w_task", "") ?: ""
            val taskDone = widgetData.getBoolean("w_task_done", false)
            views.setTextViewText(R.id.w_task, if (task.isBlank()) "" else (if (taskDone) "✓ " else "★ ") + task)

            // next prayer from the saved times (today's five + tomorrow's Fajr)
            val names = (widgetData.getString("w_prayer_names", "") ?: "").split("|")
            val times = (widgetData.getString("w_prayer_times", "") ?: "").split("|").mapNotNull { it.toLongOrNull() }
            val now = System.currentTimeMillis()
            val idx = times.indexOfFirst { it > now }
            views.setTextViewText(R.id.w_next_label, widgetData.getString("w_next_label", "🕌"))
            if (idx >= 0 && idx < names.size) {
                views.setTextViewText(R.id.w_next_name, names[idx])
                views.setTextViewText(R.id.w_next_time, clock(times[idx], ar))
            } else {
                views.setTextViewText(R.id.w_next_name, "☾")
                views.setTextViewText(R.id.w_next_time, "")
            }

            // tap anywhere → open the app; tap + → open and add a glass of water
            views.setOnClickPendingIntent(
                R.id.widget_root,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("muslimleader://open")),
            )
            views.setOnClickPendingIntent(
                R.id.w_add_expense,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("muslimleader://expense")),
            )
            views.setOnClickPendingIntent(
                R.id.w_task,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("muslimleader://task")),
            )
            views.setOnClickPendingIntent(
                R.id.w_add_water,
                HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("muslimleader://water")),
            )

            appWidgetManager.updateAppWidget(id, views)
        }
    }

    private fun clock(millis: Long, ar: Boolean): String {
        val c = Calendar.getInstance().apply { timeInMillis = millis }
        var h = c.get(Calendar.HOUR_OF_DAY)
        val m = c.get(Calendar.MINUTE)
        val pm = h >= 12
        h %= 12
        if (h == 0) h = 12
        val suffix = if (ar) (if (pm) "م" else "ص") else (if (pm) "PM" else "AM")
        return String.format("%d:%02d %s", h, m, suffix)
    }
}
