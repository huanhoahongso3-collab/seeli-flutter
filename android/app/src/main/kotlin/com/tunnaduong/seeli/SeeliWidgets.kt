package com.tunnaduong.seeli

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import org.json.JSONObject
import java.time.Instant

class TodayWidgetReceiver : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = HomeWidgetPlugin.getData(context)
        val raw = prefs.getString("seeli.widget.snapshot", null)
        var title = "SEELI"
        var subtitle = "See more. Live more."
        var deepLink = "seeli://camera"

        if (raw != null) {
            try {
                val json = JSONObject(raw)
                val loggedIn = json.optBoolean("loggedIn", false)
                var due = json.optInt("dueCount", 0)
                var sleeping = json.optInt("sleepingCount", 0)
                val reveals = json.optJSONArray("pendingReveals")
                if (reveals != null) {
                    val now = Instant.now()
                    due = 0
                    sleeping = 0
                    for (i in 0 until reveals.length()) {
                        val ts = reveals.optString(i, "")
                        if (ts.isNotEmpty()) {
                            try {
                                val revealAt = Instant.parse(ts)
                                if (!revealAt.isAfter(now)) due++ else sleeping++
                            } catch (_: Exception) {}
                        }
                    }
                }
                if (loggedIn) {
                    if (due > 0) {
                        title = "Reunion ($due)"
                        subtitle = "A moment has returned."
                        deepLink = "seeli://reunion"
                    } else if (sleeping > 0) {
                        subtitle = "$sleeping sleeping"
                    }
                }
            } catch (_: Exception) {}
        }

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_today_layout)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_subtitle, subtitle)
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(deepLink))
            val pending = PendingIntent.getActivity(
                context,
                id,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

class WordsWidgetReceiver : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        val prefs = HomeWidgetPlugin.getData(context)
        val raw = prefs.getString("seeli.widget.snapshot", null)
        var quote = "See more. Live more."

        if (raw != null) {
            try {
                val json = JSONObject(raw)
                val words = json.optJSONArray("words")
                if (words != null && words.length() > 0) {
                    val slot = ((System.currentTimeMillis() / 10_800_000L) % words.length()).toInt()
                    quote = words.getJSONObject(slot).optString("note", quote)
                }
            } catch (_: Exception) {}
        }

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_words_layout)
            views.setTextViewText(R.id.widget_quote, quote)
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse("seeli://memories"))
            val pending = PendingIntent.getActivity(
                context,
                id + 1000,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
