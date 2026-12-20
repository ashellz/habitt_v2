package com.shellz.habitt.watch

import com.shellz.habitt.widgets.DayBlock
import com.shellz.habitt.widgets.HabitLog
import com.shellz.habitt.widgets.PartOfDay
import com.shellz.habitt.widgets.StreakInfo
import com.shellz.habitt.widgets.WeekDay
import com.shellz.habitt.widgets.WidgetHabit
import com.shellz.habitt.widgets.WidgetSnapshot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.LocalDateTime

// Mirrors ios/HabittWidgetsCore/Tests/.../WidgetOverlayTests.swift.
class WidgetOverlayTest {

    private val day = "2026-12-20"
    private val strings = WidgetSnapshot.Strings(
        dayStreak = "day streak", daysStreak = "days streak", day = "day", days = "days",
        dayComplete = "Day complete", dayCompleteBody = "", nothingToday = "",
        labels = mapOf("anyTime" to "Any time", "morning" to "Morning", "afternoon" to "Afternoon", "evening" to "Evening"),
    )

    private fun habit(
        id: Long,
        category: Int = 2,
        kind: HabitLog.Kind? = null,
        target: Int = 0,
        value: Int = 0,
        state: WidgetHabit.State = WidgetHabit.State.TODO,
        optional: Boolean = false,
    ) = WidgetHabit(
        id = id, emoji = "📖", name = "H$id", category = category, optional = optional,
        progress = if (state == WidgetHabit.State.DONE) 1.0 else if (target > 0) value.toDouble() / target else 0.0,
        progressText = "", state = state, log = HabitLog(kind = kind, target = target, value = value),
    )

    private fun block(
        habits: List<WidgetHabit>,
        perfectToday: Boolean = false,
        count: Int = 4,
        health: StreakInfo.Health = StreakInfo.Health.FADING,
    ): DayBlock {
        val counted = habits.filter { !it.optional }
        val done = counted.count { it.isDone }
        val b = DayBlock(
            habits = habits, ring = counted.map { it.id }, done = done, total = counted.size,
            perfect = counted.isNotEmpty() && done == counted.size,
            streak = StreakInfo(
                count = count, health = health, perfectToday = perfectToday, line = "Keep going",
                week = listOf(WeekDay("M", WeekDay.Status.PERFECT, 1.0), WeekDay("S", WeekDay.Status.TODAY, 0.0)),
            ),
            upNext = emptyMap(),
        )
        return b.copy(upNext = WatchOverlay.upNextSections(b, emptyMap(), strings))
    }

    private fun action(type: WatchAction.Type, id: Long, day: String = this.day) =
        WatchAction.create(type, id, day, now = LocalDateTime.of(2026, 12, 20, 9, 0))

    private fun overlay(b: DayBlock, vararg actions: WatchAction) =
        WatchOverlay.applyForWidgets(b, day, strings, actions.toList())

    @Test
    fun noActionsKeepsTheBlock() {
        val b = block(listOf(habit(1), habit(2)))
        assertSame(b, overlay(b))
        assertSame(b, overlay(b, action(WatchAction.Type.COMPLETE, 1, day = "2026-12-19")))
    }

    @Test
    fun completeUpdatesRingAndRows() {
        val out = overlay(block(listOf(habit(1), habit(2))), action(WatchAction.Type.COMPLETE, 1))
        assertEquals(1, out.done)
        assertEquals(2, out.total)
        assertFalse(out.perfect)
        assertEquals(listOf(1L, 2L), out.upNext[PartOfDay.MORNING]?.habitIds)
        assertEquals(WidgetHabit.State.DONE, out.habit(1)?.state)
        assertEquals(0.5, out.streak.week.last().progress, 1e-4)
        assertEquals(4, out.streak.count)
    }

    @Test
    fun partialAmountCompletesToTarget() {
        val b = block(listOf(habit(1, kind = HabitLog.Kind.AMOUNT, target = 10, value = 4, state = WidgetHabit.State.PARTIAL), habit(2)))
        val out = overlay(b, action(WatchAction.Type.COMPLETE, 1))
        assertEquals(WidgetHabit.State.DONE, out.habit(1)?.state)
        assertEquals(10, out.habit(1)?.log?.value)
    }

    @Test
    fun uncompleteResetsToTodo() {
        val b = block(listOf(habit(1, kind = HabitLog.Kind.DURATION, target = 600, value = 600, state = WidgetHabit.State.DONE), habit(2)))
        val out = overlay(b, action(WatchAction.Type.UNCOMPLETE, 1))
        assertEquals(WidgetHabit.State.TODO, out.habit(1)?.state)
        assertEquals(0, out.habit(1)?.log?.value)
        assertEquals(0, out.done)
    }

    @Test
    fun rapidToggleUsesTheLatest() {
        val out = overlay(block(listOf(habit(1), habit(2))), action(WatchAction.Type.COMPLETE, 1), action(WatchAction.Type.UNCOMPLETE, 1))
        assertEquals(WidgetHabit.State.TODO, out.habit(1)?.state)
        assertEquals(0, out.done)
    }

    @Test
    fun sectionRollsOverToAnyTimeThenLaterParts() {
        val b = block(listOf(habit(1, category = 2), habit(2, category = 1), habit(3, category = 4)))
        assertEquals("Morning", b.upNext[PartOfDay.MORNING]?.label)
        val out = overlay(b, action(WatchAction.Type.COMPLETE, 1))
        assertEquals("Any time", out.upNext[PartOfDay.MORNING]?.label)
        assertEquals("anyTime", out.upNext[PartOfDay.MORNING]?.icon)
        assertEquals(listOf(2L), out.upNext[PartOfDay.MORNING]?.habitIds)
        val more = overlay(b, action(WatchAction.Type.COMPLETE, 1), action(WatchAction.Type.COMPLETE, 2))
        assertEquals("Evening", more.upNext[PartOfDay.MORNING]?.label)
        assertEquals(listOf(3L), more.upNext[PartOfDay.MORNING]?.habitIds)
    }

    @Test
    fun longSectionDropsDoneRowsFirst() {
        val b = block((1L..5L).map { habit(it) })
        assertEquals(listOf(1L, 2L, 3L), b.upNext[PartOfDay.MORNING]?.habitIds)
        val out = overlay(b, action(WatchAction.Type.COMPLETE, 2))
        assertEquals(listOf(1L, 3L, 4L), out.upNext[PartOfDay.MORNING]?.habitIds)
    }

    @Test
    fun optionalHabitsAreNotInUpNext() {
        val out = overlay(block(listOf(habit(1), habit(2, optional = true))), action(WatchAction.Type.UNCOMPLETE, 1))
        assertEquals(listOf(1L), out.upNext[PartOfDay.MORNING]?.habitIds)
    }

    @Test
    fun perfectDayShowsDayCompleteAndBumpsTheStreak() {
        val b = block(listOf(habit(1, state = WidgetHabit.State.DONE), habit(2), habit(3, optional = true)))
        val out = overlay(b, action(WatchAction.Type.COMPLETE, 2))
        assertTrue(out.perfect)
        PartOfDay.entries.forEach { assertNull(out.upNext[it]) }
        assertEquals(5, out.streak.count)
        assertTrue(out.streak.perfectToday)
        assertEquals(StreakInfo.Health.HEALTHY, out.streak.health)
        assertEquals(WeekDay.Status.PERFECT, out.streak.week.last().status)
        assertEquals(1.0, out.streak.week.last().progress, 0.0)
        assertEquals("Keep going", out.streak.line)
    }

    @Test
    fun alreadyPerfectStreakIsNotCountedTwice() {
        val b = block(
            listOf(habit(1, state = WidgetHabit.State.DONE), habit(2, state = WidgetHabit.State.DONE)),
            perfectToday = true, count = 5, health = StreakInfo.Health.HEALTHY,
        )
        assertEquals(5, overlay(b, action(WatchAction.Type.COMPLETE, 2)).streak.count)
    }

    @Test
    fun olderSnapshotWithoutLabelsKeepsTheAppsLabel() {
        val noLabels = WidgetSnapshot.Strings("", "", "", "", "", "", "")
        val b0 = block(listOf(habit(1), habit(2)))
        val b = b0.copy(upNext = b0.upNext + (PartOfDay.MORNING to b0.upNext[PartOfDay.MORNING]!!.copy(label = "Jutro")))
        val out = WatchOverlay.applyForWidgets(b, day, noLabels, listOf(action(WatchAction.Type.COMPLETE, 1)))
        assertEquals("Jutro", out.upNext[PartOfDay.MORNING]?.label)
    }

    private val toggleJson = """
        {"v":1,"dayKey":"2026-12-20","nextDayStartsAt":"2026-12-21T00:00:00.000",
         "today":{"habits":[
           {"id":1,"category":2,"state":"todo","log":{"type":null}},
           {"id":2,"category":2,"state":"partial","progress":0.4,"log":{"type":"amount","target":10,"value":4}},
           {"id":3,"category":2,"state":"done","completed":true},
           {"id":4,"category":2,"state":"todo","log":{"type":"amount","target":5000,"healthLinked":true}},
           {"id":5,"category":2,"state":"todo","log":{"type":"timeOfDay"}}],
           "ring":[1,2,3,4,5]},
         "tomorrow":{"habits":[{"id":1,"category":2,"state":"todo"}],"ring":[1]},
         "watchAcks":[]}
    """.trimIndent()

    @Test
    fun toggleDirection() {
        val s = WidgetSnapshot.parse(toggleJson)!!
        val now = LocalDateTime.of(2026, 12, 20, 9, 0)
        fun toggle(id: Long, outbox: List<WatchAction> = emptyList(), day: String = "2026-12-20") =
            WatchOverlay.toggleAction(s, outbox, id, day, now)
        assertEquals(WatchAction.Type.COMPLETE, toggle(1)?.type)
        assertEquals("2026-12-20", toggle(1)?.day)
        assertEquals(WatchAction.Type.COMPLETE, toggle(2)?.type)
        assertEquals(WatchAction.Type.UNCOMPLETE, toggle(3)?.type)
        assertEquals(WatchAction.Type.UNCOMPLETE, toggle(1, listOf(action(WatchAction.Type.COMPLETE, 1)))?.type)
        assertNull(toggle(4))
        assertNull(toggle(5))
        assertNull(toggle(99))
        assertNull(toggle(1, day = "2026-12-19"))
    }

    @Test
    fun toggleAfterMidnightUsesTomorrow() {
        val s = WidgetSnapshot.parse(toggleJson)!!
        val now = LocalDateTime.of(2026, 12, 21, 0, 30)
        assertNull(WatchOverlay.toggleAction(s, emptyList(), 1, "2026-12-20", now))
        val a = WatchOverlay.toggleAction(s, emptyList(), 1, "2026-12-21", now)
        assertEquals(WatchAction.Type.COMPLETE, a?.type)
        assertEquals("2026-12-21", a?.day)
    }
}
