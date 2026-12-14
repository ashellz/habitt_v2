## 1. HabitProvider — Trigger Signal

- [x] 1.1 Add `int streakEntryEpoch = 0` field to `HabitProvider`
- [x] 1.2 In `setSelectedDate(DateTime date)`, increment `streakEntryEpoch` when the date equals today (compare year/month/day), before `notifyListeners()`
- [x] 1.3 In `init()`, increment `streakEntryEpoch` after `refreshTodaysHabits` and before the final `notifyListeners()` at the end of the method

## 2. NewHabitWidget — Second Animation Controller

- [x] 2.1 Change `SingleTickerProviderStateMixin` to `TickerProviderStateMixin` on `_NewHabitWidgetState`
- [x] 2.2 Declare `late AnimationController _streakEntryController` and `late Animation<double> _streakFadeAnimation` and `late Animation<Offset> _streakSlideAnimation`
- [x] 2.3 In `initState`, initialize `_streakEntryController` with `duration: const Duration(milliseconds: 300)` and build `_streakFadeAnimation` (0.0→1.0, `Curves.easeOut`) and `_streakSlideAnimation` (`Offset(0, 0.3)→Offset(0, 0)`, `Curves.easeOut`)
- [x] 2.4 Initialize `_streakEntryController.value = 0` in `initState` (badge starts invisible)
- [x] 2.5 Dispose `_streakEntryController` in `dispose()`

## 3. NewHabitWidget — Epoch Detection & Stagger

- [x] 3.1 Add `int _lastEpoch = 0` field to `_NewHabitWidgetState`
- [x] 3.2 In `build`, after reading `habitProvider`, compute `final globalIndex = habitProvider.todaysHabits.indexWhere((h) => h.id == widget.habit.id).clamp(0, 99)`
- [x] 3.3 In `build`, detect epoch change: `if (habitProvider.streakEntryEpoch != _lastEpoch && isToday)` — update `_lastEpoch`, reset controller to 0, and schedule `Future.delayed(Duration(milliseconds: globalIndex * 100), () { if (mounted) _streakEntryController.forward(); })` via `WidgetsBinding.instance.addPostFrameCallback`
- [x] 3.4 Wrap the `StreakBadge` render site in `FadeTransition(opacity: _streakFadeAnimation, child: SlideTransition(position: _streakSlideAnimation, child: StreakBadge(...)))`

## 5. HabitProvider — Exit Signal

- [x] 5.1 Add `int streakExitEpoch = 0` field to `HabitProvider`
- [x] 5.2 In `setSelectedDate(DateTime date)`, derive `previousDate = selectedDate ?? DateTime.now()`. After setting `selectedDate = date`, if the new date is NOT today and `previousDate` WAS today, increment `streakExitEpoch` before `notifyListeners()`

## 6. NewHabitWidget — Exit Controller

- [x] 6.1 Declare `late AnimationController _streakExitController` and `late Animation<double> _streakExitFadeAnimation`
- [x] 6.2 In `initState`, initialize `_streakExitController` with `duration: const Duration(milliseconds: 300)`, set `_streakExitController.value = 1.0` (no exit in progress), and build `_streakExitFadeAnimation` as `CurvedAnimation(parent: _streakExitController, curve: Curves.easeOut)`
- [x] 6.3 In `initState`, add a status listener on `_streakExitController`: when `status == AnimationStatus.dismissed` and `_animatingOut == true`, call `setState(() { _animatingOut = false; _streakExitController.value = 1.0; })`
- [x] 6.4 Add `bool _animatingOut = false` and `int _lastExitEpoch = -1` fields to `_NewHabitWidgetState`
- [x] 6.5 Dispose `_streakExitController` in `dispose()`
- [x] 6.6 Wrap the existing `FadeTransition`+`SlideTransition`+`StreakBadge` subtree in an outer `FadeTransition(opacity: _streakExitFadeAnimation, child: ...)` so effective opacity = entryFade × exitFade
- [x] 6.7 Change the render guard from `if (isToday)` to `if (isToday || _animatingOut)`

## 7. NewHabitWidget — Exit Epoch Detection

- [x] 7.1 In `build`, after reading `streakExitEpoch` from `habitProvider`, detect change: `if (currentExitEpoch != _lastExitEpoch)` → update `_lastExitEpoch`, set `_animatingOut = true`, and schedule `_streakExitController.reverse()` via `WidgetsBinding.instance.addPostFrameCallback`
- [x] 7.2 In the existing entry epoch block (`currentEpoch != _lastEpoch`), add `_animatingOut = false` and `_streakExitController.value = 1.0` to cancel any in-progress exit before starting the entry animation

## 4. Verification (Entry)

- [ ] 4.1 Cold start: launch app, confirm streak badges fade+float in one by one in habit list order
- [ ] 4.2 Day switch: tap a past date, tap today — confirm badges animate back in
- [ ] 4.3 Habit completion: complete a habit while on today — confirm no streak entry animation re-plays
- [ ] 4.4 Habits with streak 0 or `showStreakBadge` off: confirm no animation artifact (badge renders as SizedBox.shrink, FadeTransition wraps it harmlessly)

## 8. Verification (Exit)

- [ ] 8.1 Tap a past date from today — confirm all badges fade out simultaneously over ~300ms
- [ ] 8.2 Confirm no slide/movement during exit — pure opacity fade only
- [ ] 8.3 Non-today → non-today navigation — confirm no fade-out plays
- [ ] 8.4 Rapid today → non-today → today (within 300ms) — confirm exit stops and entry plays cleanly, no visual glitch
