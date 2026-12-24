package com.aquaverse.aquaverse_farmer_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONObject

/**
 * Draws what lib/core/widget/pond_widget.dart saved. Android calls this about
 * every half hour without the app, so a "good" status ends on time even when no
 * new reading could be fetched.
 */
class PondWidgetProvider : HomeWidgetProvider() {
    private class Look(val background: Int, val icon: Int, val color: Int)

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val content = widgetData.getString("pond", null)?.let(::JSONObject)
        for (id in appWidgetIds) {
            val size = appWidgetManager.getAppWidgetOptions(id)
            appWidgetManager.updateAppWidget(id, draw(context, content, size))
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        onUpdate(context, appWidgetManager, intArrayOf(appWidgetId), HomeWidgetPlugin.getData(context))
    }

    private fun draw(
        context: Context,
        content: JSONObject?,
        size: Bundle,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.pond_widget)
        views.setOnClickPendingIntent(
            android.R.id.background,
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
        )
        val name = content?.optString("name").orEmpty()
        if (content == null || name.isEmpty()) {
            // The launcher draws onto the old views, so whatever they showed of
            // the farm has to be removed here.
            views.setInt(android.R.id.background, "setBackgroundResource", R.drawable.widget_unknown)
            // The phone's language only until the app has written in its own.
            fun words(
                key: String,
                fallback: Int,
            ) = content?.optString(key).orEmpty().ifEmpty { context.getString(fallback) }
            views.setTextViewText(R.id.name, words("title", R.string.widget_name))
            views.setViewVisibility(R.id.chip, View.GONE)
            views.setTextViewText(R.id.status, "")
            text(views, R.id.value, "")
            text(views, R.id.detail, "")
            views.removeAllViews(R.id.readings)
            text(views, R.id.line, words("message", R.string.widget_empty))
            return views
        }

        val now = System.currentTimeMillis()
        val isLater = content.has("later") && now > content.getLong("freshUntil")
        val view = content.getJSONObject(if (isLater) "later" else "now")
        val look = lookOf(view.getString("status"))
        val value = content.optString("value")
        // In portrait a widget is as wide as its minimum and as tall as its maximum.
        val width = size.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, WIDE)
        val height = size.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, TALL)

        views.setInt(android.R.id.background, "setBackgroundResource", look.background)
        views.setTextViewText(R.id.name, name)
        views.setTextViewText(R.id.status, view.getString("label"))
        views.setImageViewResource(R.id.status_icon, look.icon)
        views.setViewVisibility(R.id.chip, View.VISIBLE)
        color(context, views, R.id.status, look.color)
        color(context, views, R.id.value, look.color)
        text(views, R.id.value, value)
        text(views, R.id.detail, content.optString("detail"))
        // Without a reading the line is all there is to say.
        val hasRoom = value.isEmpty() || (width >= WIDE && height >= MEDIUM)
        text(views, R.id.line, if (hasRoom) view.getString("line") else "")

        val readings = content.optJSONArray("readings")
        val showsReadings =
            readings != null && now <= content.getLong("readingsUntil") && width >= WIDE && height >= TALL
        views.setViewVisibility(R.id.readings, if (showsReadings) View.VISIBLE else View.GONE)
        if (showsReadings) {
            views.removeAllViews(R.id.readings)
            for (i in 0 until readings.length()) {
                val reading = readings.getJSONObject(i)
                val cell = RemoteViews(context.packageName, R.layout.pond_widget_reading)
                cell.setTextViewText(R.id.reading_value, reading.getString("value"))
                cell.setTextViewText(R.id.reading_label, reading.getString("label"))
                views.addView(R.id.readings, cell)
            }
        }
        return views
    }

    private fun text(
        views: RemoteViews,
        id: Int,
        value: String,
    ) {
        views.setTextViewText(id, value)
        views.setViewVisibility(id, if (value.isEmpty()) View.GONE else View.VISIBLE)
    }

    /** From Android 12 the colour follows the dark theme without a redraw. */
    private fun color(
        context: Context,
        views: RemoteViews,
        id: Int,
        color: Int,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColor(id, "setTextColor", color)
        } else {
            views.setTextColor(id, context.getColor(color))
        }
    }

    private fun lookOf(status: String) =
        when (status) {
            "good" -> Look(R.drawable.widget_good, R.drawable.widget_icon_good, R.color.status_good)
            "watch" -> Look(R.drawable.widget_watch, R.drawable.widget_icon_watch, R.color.status_watch)
            "critical" -> Look(R.drawable.widget_critical, R.drawable.widget_icon_critical, R.color.status_critical)
            else -> Look(R.drawable.widget_unknown, R.drawable.widget_icon_unknown, R.color.status_unknown)
        }

    /** Sizes in dp from which there is room for more. */
    private companion object {
        const val WIDE = 220
        const val MEDIUM = 130
        const val TALL = 185
    }
}
