package com.shellz.habitt.widgets

import android.content.Context
import android.util.Log
import androidx.glance.GlanceId
import androidx.glance.action.ActionParameters
import androidx.glance.appwidget.action.ActionCallback
import androidx.glance.appwidget.updateAll
import com.shellz.habitt.watch.WatchAction
import com.shellz.habitt.watch.WatchOverlay
import com.shellz.habitt.watch.WearBridge
import org.json.JSONArray
import java.time.LocalDateTime

// Up next's interactive check (docs/home_widgets.md): completes or
// un-completes a habit without opening the app. The action goes into the
// phone's durable queue (WearBridge, the Wear OS pipeline: WatchSyncService
// applies it when Flutter runs) and into the widget outbox, which every
// widget draws on top of the snapshot until the app acknowledges it in
// `watchAcks`.

/** The widgets' unconfirmed taps (private SharedPreferences, committed under one lock). */
object WidgetOutboxStore {
    private const val TAG = "WIDGETS"
    private const val PREFS = "habitt_widget_outbox"
    private const val KEY = "outbox"
    private val lock = Any()

    fun read(context: Context): List<WatchAction> = synchronized(lock) { parse(prefs(context).getString(KEY, null)) }

    /** What the widgets draw on top of [snapshot] for [shownDay] (acked and stale taps left out). */
    fun shown(context: Context, snapshot: WidgetSnapshot, shownDay: String): List<WatchAction> =
        WatchOverlay.prune(read(context), snapshot, shownDay)

    /**
     * Decides the toggle of [habitId] on what the widgets show right now and,
     * unless the tap is stale (another day) or the habit read-only, queues it
     * for the app and records it in the outbox. One tap at a time, so two quick
     * taps can't both decide on the same state.
     */
    fun toggle(context: Context, habitId: Long, day: String, now: LocalDateTime = LocalDateTime.now()): WatchAction? =
        synchronized(lock) {
            val snapshot = WidgetStore.load(context) ?: return null
            val shownDay = snapshot.shownDayKey(now)
            val outbox = WatchOverlay.prune(parse(prefs(context).getString(KEY, null)), snapshot, shownDay)
            val action = WatchOverlay.toggleAction(snapshot, outbox, habitId, day, now) ?: return null
            // durable for the app first, then drawn
            WearBridge.receive(context, action.message())
            val next = (outbox + action).takeLast(WatchOverlay.MAX_OUTBOX)
            prefs(context).edit().putString(KEY, JSONArray().apply { next.forEach { put(it.toJson()) } }.toString()).commit()
            action
        }

    private fun parse(raw: String?): List<WatchAction> {
        if (raw.isNullOrBlank()) return emptyList()
        return try {
            val a = JSONArray(raw)
            (0 until a.length()).mapNotNull { WatchAction.fromJson(a.optJSONObject(it)) }
        } catch (e: Exception) {
            Log.d(TAG, "unreadable widget outbox: $e")
            emptyList()
        }
    }

    private fun prefs(context: Context) = context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}

/** Up next's indicator tap. Kept by R8 (proguard-rules.pro): Glance creates it by class name. */
class ToggleHabitAction : ActionCallback {
    override suspend fun onAction(context: Context, glanceId: GlanceId, parameters: ActionParameters) {
        val habitId = parameters[HABIT_ID]
        val day = parameters[DAY]
        if (habitId != null && day != null) {
            val action = WidgetOutboxStore.toggle(context, habitId, day)
            Log.d("WIDGETS", "toggle $habitId day=$day -> ${action?.type?.key ?: "ignored"}")
        }
        updateAllWidgets(context)
    }

    companion object {
        val HABIT_ID = ActionParameters.Key<Long>("habitId")
        /** The `yyyy-MM-dd` day the row was drawn for. */
        val DAY = ActionParameters.Key<String>("day")

        /** Redraws all four widgets; one kind failing (or not placed) doesn't stop the others. */
        suspend fun updateAllWidgets(context: Context) {
            for (widget in listOf(UpNextWidget(), TodayRingWidget(), StreakWidget(), StreakWeekWidget())) {
                try {
                    widget.updateAll(context)
                } catch (e: Exception) {
                    Log.d("WIDGETS", "updating ${widget.javaClass.simpleName} failed: $e")
                }
            }
        }
    }
}
