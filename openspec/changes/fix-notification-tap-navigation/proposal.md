## Why

Tapping a habit notification currently pushes a brand-new `HabitDetailsPage` onto the navigator unconditionally, regardless of what's already on screen. Tapping the same habit's notification twice stacks a duplicate page; tapping a different habit's notification while already viewing one stacks details pages on top of each other; and tapping while any other screen (Settings, another habit, an in-progress edit sheet) is open just piles the details page on top of it. This produces a confusing, ever-growing back stack instead of the single predictable destination a notification tap should produce.

## What Changes

- `NotificationActionHandler._navigateToHabit` no longer does an unconditional `nav.push`. It now resolves every tap to a fixed target stack (`MainPage -> HabitDetails(habitId)`) by reconciling against whatever is currently on screen:
  - Already on `HabitDetails(habitId)` -> no-op.
  - On `HabitDetails(otherHabitId)` -> pop it, then push the tapped habit's details ("replace", not stack).
  - On any other inert screen (Settings, etc.) -> pop back to `MainPage` (root), then push the tapped habit's details.
  - On a screen with unsaved changes (`HabitSheet`, `EditProfileSheet`, `NotificationSettingsPage`) -> ignore the tap entirely; no navigation, no state stashed for later.
- New `UnsavedChangesGuard` static registry: exposes `register`/`unregister`/`isBlocking`, backed by a `bool Function()` closure supplied by whichever guarded screen is currently mounted.
- `HabitSheet`, `EditProfileSheet`, and `NotificationSettingsPage` each register their existing `hasUnsavedChanges` check (the same logic already driving their `PopScope.canPop`) with `UnsavedChangesGuard` in `initState`/`dispose`.
- New `HabitRouteTracker` (a `NavigatorObserver`, registered alongside the existing `CNTabBarRouteObserver`) that tracks the current top-of-stack route and exposes `currentTopHabitId` (the habit id if the top route is a habit details page, else `null`).
- The three `HabitDetailsPage` push sites (`habits_page.dart`, `new_habit_category.dart`, `notification_action_handler.dart`) now tag their `MaterialPageRoute` with `RouteSettings(arguments: habitId)` so `HabitRouteTracker` can identify them.

## Capabilities

### New Capabilities
(none)

### Modified Capabilities
- `notification-interactions`: the "Tapping a habit notification opens that habit's details" requirement changes from an unconditional push to a stack-aware resolution (no-op / replace / pop-to-root+push / ignore-when-blocked).

## Impact

- `lib/services/notification_action_handler.dart` — `_navigateToHabit` logic rewritten.
- `lib/main.dart` — register `HabitRouteTracker` as an additional `navigatorObservers` entry.
- `lib/pages/main_pages/habits_page.dart`, `lib/widgets/main_page/habits/new_habit_category.dart` — tag `HabitDetailsPage` route pushes with `RouteSettings(arguments: habitId)`.
- `lib/widgets/sheets/habit_sheet.dart`, `lib/widgets/profile/edit_profile_sheet.dart`, `lib/pages/other_pages/notification_settings_page.dart` — register/unregister with `UnsavedChangesGuard`.
- New files: `UnsavedChangesGuard`, `HabitRouteTracker`, and `MainTabController` (see design.md decision 6a — `HomePage`'s bottom-tab selection is separate local state that also needs resetting when popping back to root).
- `lib/pages/home_page.dart` — registers/unregisters with `MainTabController`.
- Out of scope: the "Complete" notification action button path (`PendingCompletionQueue` / `applyDeferredCompletion`) is untouched — it's a separate background code path that never touches the Navigator.
