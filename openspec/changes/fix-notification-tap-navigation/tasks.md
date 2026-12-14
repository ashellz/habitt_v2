## 1. UnsavedChangesGuard

- [x] 1.1 Create `lib/services/unsaved_changes_guard.dart` with the static registry (`register`, `unregister`, `isBlocking`) as specified in design.md decision 3.
- [x] 1.2 In `HabitSheet` (`lib/widgets/sheets/habit_sheet.dart`), register a closure wrapping its existing unsaved-changes check in `initState`, and unregister the same closure in `dispose`.
- [x] 1.3 In `EditProfileSheet` (`lib/widgets/profile/edit_profile_sheet.dart`), register/unregister its existing `hasUnsavedChanges` check the same way.
- [x] 1.4 In `NotificationSettingsPage` (`lib/pages/other_pages/notification_settings_page.dart`), register/unregister its existing `_hasUnsavedChanges` check the same way.

## 2. HabitRouteTracker

- [x] 2.1 Create `lib/services/habit_route_tracker.dart`: a `NavigatorObserver` subclass maintaining static `int? currentTopHabitId`, updated on `didPush`/`didPop`/`didReplace` per design.md decision 4.
- [x] 2.2 Register `HabitRouteTracker` in `lib/main.dart`'s `navigatorObservers` list, alongside the existing `CNTabBarRouteObserver`, for both the `CupertinoApp` and `MaterialApp` branches.
- [x] 2.3 Tag the `HabitDetailsPage` push in `lib/pages/main_pages/habits_page.dart:249` with `RouteSettings(arguments: habit.id)`.
- [x] 2.4 Tag the `HabitDetailsPage` push in `lib/widgets/main_page/habits/new_habit_category.dart:300` with `RouteSettings(arguments: habit.id)`.

## 3. Navigation resolution logic

- [x] 3.1 Rewrite `NotificationActionHandler._navigateToHabit` (`lib/services/notification_action_handler.dart`) to implement the resolution order from specs/notification-interactions/spec.md:
  - Return early if `UnsavedChangesGuard.isBlocking`.
  - Return early (no-op) if `HabitRouteTracker.currentTopHabitId == habitId`.
  - If `HabitRouteTracker.currentTopHabitId` is a different non-null habit id, pop it then push the tapped habit's details, tagged with `RouteSettings(arguments: habitId)`.
  - Otherwise, `popUntil((route) => route.isFirst)` then push the tapped habit's details, tagged the same way.
- [x] 3.2 Verify `_pendingHabitRoute` / `consumePendingRoute` (cold-start path) still tags its push with `RouteSettings(arguments: habitId)` and goes through the same resolution logic (or confirm cold start has no prior route to reconcile against, since the app just launched, and document why it can push directly).

## 3a. HomePage tab reset (found during manual verification)

- [x] 3a.1 Create `lib/services/main_tab_controller.dart` — static `register`/`unregister`/`resetToMainTab` hook, same pattern as `UnsavedChangesGuard`, per design.md decision 6a.
- [x] 3a.2 `HomePage` (`lib/pages/home_page.dart`) registers a closure resetting `_currentPageIndex` to 0 in `initState`, unregisters in `dispose`.
- [x] 3a.3 `NotificationActionHandler._navigateToHabit`'s pop-to-root branch calls `MainTabController.resetToMainTab()` before `popUntil`.

## 4. Verification

- [ ] 4.1 Manually verify each scenario in `specs/notification-interactions/spec.md`: same-habit tap (no-op), different-habit tap (replace), unrelated-screen tap (pop-to-root + push), and blocked tap while `HabitSheet`/`EditProfileSheet`/`NotificationSettingsPage` has unsaved changes (ignored, changes preserved).
- [x] 4.2 Confirm the "Complete" notification action button path is unaffected (still completes via `PendingCompletionQueue` without invoking any of the new navigation logic).
- [x] 4.3 Run `flutter analyze` and existing test suite to confirm no regressions.
