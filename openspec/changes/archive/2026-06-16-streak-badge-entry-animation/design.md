## Context

`StreakBadge` is a stateless widget rendered inside `NewHabitWidget` behind an `if (isToday)` guard. It already appears/disappears correctly when the user switches days. `NewHabitWidget` is stateful and already has one `AnimationController` (for the completion gradient animation). `HabitProvider` is the source of truth for `selectedDate` and `todaysHabits` (sorted by category + order). The week progress bar calls `setSelectedDate(date)` to change the active day; returning to today goes through that same method.

## Goals / Non-Goals

**Goals:**
- Animate `StreakBadge` in with a staggered fade + upward float on cold start and on returning to today.
- Stagger delay = `globalIndex × 100ms`, where `globalIndex` is the habit's position in the sorted `todaysHabits` list.
- No animation on routine rebuilds, background/foreground cycles, or hot reload.

**Non-Goals:**
- Animating the disappearance of the badge (instant removal is fine).
- Animating on every day switch — only when the destination is today.
- Changes to `StreakBadge`, `NewHabitCategory`, or `NewHabits`.

## Decisions

### Trigger ownership → `HabitProvider`

`NewHabitWidget` already watches `HabitProvider`. Adding an `int streakEntryEpoch` there means each widget gets the signal through its existing provider subscription — no new prop threading required.

Alternatives considered:
- **Pass epoch + index down the widget tree** (`NewHabits` → `NewHabitCategory` → `NewHabitWidget`): Avoids touching the provider but adds 2 params to each intermediate widget and requires `NewHabits` to detect the day-change trigger, which is harder (it doesn't directly watch `HabitProvider`).
- **Dedicated animation provider / `InheritedWidget`**: Clean API but overkill for a single integer.

### Global index → derived in `NewHabitWidget` from `todaysHabits`

`habitProvider.todaysHabits` is already sorted by category + order. Each widget finds its own index with `todaysHabits.indexWhere((h) => h.id == widget.habit.id)`. If the habit isn't in `todaysHabits` (e.g. past-day view), `indexWhere` returns `-1`; `clamp(0, 99)` prevents negative delays.

### Delay mechanism → `Future.delayed` with epoch guard

```dart
final capturedEpoch = habitProvider.streakEntryEpoch;
_streakEntryController.value = 0;
Future.delayed(Duration(milliseconds: globalIndex.clamp(0, 99) * 100), () {
  if (mounted && habitProvider.streakEntryEpoch == capturedEpoch) {
    _streakEntryController.forward();
  }
});
```

The epoch guard prevents stale callbacks from firing if the user rapidly switches days. This is the same pattern used elsewhere in this file (lines 92–103) for the completion animation.

### Trigger points in `HabitProvider`

| Event | Location | Rationale |
|---|---|---|
| Cold start | End of `init()`, before `notifyListeners()` | Habits are loaded; `todaysHabits` is populated. |
| Return to today | Inside `setSelectedDate(date)` when `date == today` | Only called from the week bar; this is the exact transition we care about. |

`clearSelectedDate()` is dead code — not used anywhere — so it requires no changes.

### Second `AnimationController` → `TickerProviderStateMixin`

`NewHabitWidget` currently uses `SingleTickerProviderStateMixin`. Adding a second controller requires upgrading to `TickerProviderStateMixin` (the multi-ticker variant).

### Animation spec

- **Fade**: `0.0 → 1.0`, `CurvedAnimation(curve: Curves.easeOut)`
- **Slide**: `Offset(0, 0.3) → Offset(0, 0)` (float up), `CurvedAnimation(curve: Curves.easeOut)`
- **Duration**: `300ms`
- Controller starts at `0` on trigger; on the first build (cold start), it is initialized at `0` so the badge starts invisible then animates in.

### Epoch detection in `build` — consistent with existing pattern

`_lastEpoch` is tracked in state. When `epoch != _lastEpoch` and `isToday`, the animation is scheduled via `WidgetsBinding.instance.addPostFrameCallback` to avoid side effects mid-build, then `_lastEpoch` is updated.

## Exit Animation

### Trigger ownership → `streakExitEpoch` in `HabitProvider`

Symmetric with `streakEntryEpoch`. `setSelectedDate` already has the before/after date context:

```
if (newDate == today)       → streakEntryEpoch++
else if (previousDate == today) → streakExitEpoch++
```

`selectedDate == null` means today (existing convention), so `previousDate` is derived as `selectedDate ?? DateTime.now()`.

If the previous date was not today and the new date is also not today, neither epoch changes — nothing to animate.

### Exit animation spec

- **Fade only**: `1.0 → 0.0`, `CurvedAnimation(curve: Curves.easeOut)`
- **No slide**: exit is a pure opacity fade, no vertical offset
- **Simultaneous**: all badges fade at the same time — no `globalIndex` stagger
- **Duration**: `300ms` (same as entry)
- Implemented via a dedicated `_streakExitController` (third controller), separate from `_streakEntryController`. Composing two `FadeTransition` wrappers gives `effectiveOpacity = entryValue × exitValue`.

### Why a separate exit controller (not `_streakEntryController.reverse()`)?

`reverse()` would replay the slide-down (reverse of the entry float-up). The desired exit is a plain fade with no positional movement. A separate controller keeps the two animations fully independent.

### Keeping the badge in the tree during exit — `_animatingOut` flag

`if (isToday)` removes the widget immediately. The exit controller can't animate what isn't in the tree. Solution: `_animatingOut` bool in widget state.

- Set `_animatingOut = true` synchronously in `build()` when exit epoch is detected (same pattern as `_lastEpoch` mutation). This means the current build renders with the badge present.
- Start `_streakExitController.reverse()` in a `WidgetsBinding.instance.addPostFrameCallback`.
- A `StatusListener` clears `_animatingOut` and resets the exit controller to `1.0` when `AnimationStatus.dismissed` fires, then calls `setState`. That rebuild removes the badge from the tree.

Render guard: `if (isToday || _animatingOut)`.

### Entry-cancels-exit

If the user switches `today → non-today → today` before the 300ms exit completes:

1. Exit epoch fired: `_animatingOut = true`, exit controller reversing
2. Entry epoch fires: `_animatingOut = false` (set synchronously), `_streakExitController.value = 1.0` (reset), entry controller reset to `0`, forward starts
3. Status listener: `AnimationStatus.dismissed` never fires (controller is now at `1.0`, status is `completed`) → no spurious setState

The `_streakExitController.value = 1.0` assignment must happen in the entry epoch block to prevent the badge from being invisible during the re-entry animation.

### Exit needs a static `_displayedExitEpoch` guard (widgets are recreated per day)

`NewHabitWidget`'s key embeds the selected day (`'habit-row-$dayKey-…'` in `NewHabitCategory`), so **every day switch destroys and recreates all habit widgets**. A fresh instance starts with `_lastExitEpoch = -1`, so it always sees `currentExitEpoch != _lastExitEpoch` on its first build. Relying on the per-instance field alone causes:

- **past → past**: the new past-day widget sees the (unchanged) exit epoch as "new", shows the badge, and fades it out — even though no badge should appear.
- **past → today**: the new today-day widget fires both the entry forward *and* the exit reverse in the same build; the competing controllers produce a flicker.

Fix: a static `int _displayedExitEpoch = 0`, mirroring the entry's `_displayedEpoch`. The exit only animates when `currentExitEpoch != _displayedExitEpoch`. After the fade is scheduled (post-frame), `_displayedExitEpoch` is set to the current epoch so siblings in the same frame all fade together but no later-recreated instance re-fires. The non-animating branch keeps `_displayedExitEpoch` in sync to prevent retroactive firing.

### Entry triggers only on an actual transition into today

`setSelectedDate` increments `streakEntryEpoch` only when `nextIsToday && !previousWasToday`. Re-selecting today while already on today does not replay the entrance animation. (Cold start still bumps the entry epoch directly in `init()`.)

### Exit curve — `reverseCurve: Curves.easeIn`, 200ms

The exit is driven by `_streakExitController.reverse()`, so `CurvedAnimation.reverseCurve` governs it. Reversing an `easeOut` curve keeps opacity high then drops sharply at the end — perceived as slow/lingering. `reverseCurve: Curves.easeIn` drops opacity promptly, and the duration is 200ms (down from 300ms), so the fade feels snappy.

## Risks / Trade-offs

- **`Future.delayed` during rapid day switching**: Multiple delayed callbacks could be queued. The epoch guard (`capturedEpoch == habitProvider.streakEntryEpoch`) ensures only the latest one fires. Low risk.
- **`indexWhere` on every build**: O(n) scan over `todaysHabits` on each rebuild of each `NewHabitWidget`. With typical habit counts (< 50), this is negligible.
- **Cold start epoch increments before habits are shown**: The `streakEntryEpoch++` fires at the end of `init()`, after `refreshTodaysHabits`. By the time widgets build and read the epoch, it's already at `1`. `_lastEpoch` initializes to `0`, so the first build correctly detects the change and schedules the animation.
