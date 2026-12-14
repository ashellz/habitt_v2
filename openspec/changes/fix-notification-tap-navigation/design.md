## Context

The app has exactly one `Navigator` (tabs are an `IndexedStack`, not nested navigators), so there is a single linear route stack to reason about. `NotificationActionHandler._navigateToHabit` currently does an unconditional `nav.push(MaterialPageRoute(builder: (_) => HabitDetailsPage(habitId: habitId)))` with no awareness of what is already on screen — this is the root cause of the stacking bug described in the proposal.

Three screens already guard against losing in-progress edits via `PopScope`: `HabitSheet` (`lib/widgets/sheets/habit_sheet.dart`), `EditProfileSheet` (`lib/widgets/profile/edit_profile_sheet.dart`), and `NotificationSettingsPage` (`lib/pages/other_pages/notification_settings_page.dart`). Each independently computes its own `hasUnsavedChanges` and feeds it to `PopScope.canPop`. Critically, `PopScope.canPop` only intercepts pops that go through `Navigator.maybePop()` (system back button/gesture) — a programmatic `Navigator.pop()`/`popUntil()` bypasses it entirely and would silently discard unsaved state. Any navigation-resolution logic driven by a notification tap must not rely on force-popping through these screens.

`HabitDetailsPage` is only reachable from `HabitsPage` and `MainPage`'s habit list (`new_habit_category.dart`), so "pop back to root" always lands on a valid, well-defined screen (`MainPage`).

## Goals / Non-Goals

**Goals:**
- Every notification tap for habit `N` resolves to the same target stack: `MainPage -> HabitDetails(N)`.
- Never silently discard unsaved user input in `HabitSheet`, `EditProfileSheet`, or `NotificationSettingsPage`.
- Keep the detection mechanisms small, decoupled from each other, and consistent with existing patterns already used in this codebase (static coordination singletons like `NotificationActionHandler.navigatorKey`/`drainPending`; `NavigatorObserver` like `CNTabBarRouteObserver`).

**Non-Goals:**
- Not building a general-purpose route-stack introspection framework — only enough to answer "is the top route a habit details page, and for which habit id."
- Not deferring/queuing the notification's intent when blocked — a blocked tap is dropped entirely, not stashed for later (see Decisions).
- Not changing the "Complete" action button path (`PendingCompletionQueue`) — unaffected, out of scope per proposal.
- Not adding a shared base class/mixin that `HabitSheet`, `EditProfileSheet`, and `NotificationSettingsPage` must extend — they keep their existing independent `hasUnsavedChanges` implementations and only add a thin registration call.

## Decisions

### 1. Ignore (not defer) navigation when a guarded screen has unsaved changes

**Decision:** If `UnsavedChangesGuard.isBlocking` is true when a notification is tapped, the tap is dropped entirely — no navigation happens now, and nothing is stashed to apply later.

**Why:** The alternative (stash the pending habit id, apply it once the blocking screen closes) reuses the app's existing cold-start stash pattern (`NotificationActionHandler._pendingHabitRoute` / `consumePendingRoute`) but was rejected: a page appearing unprompted *after* the user finishes editing and has mentally moved on feels like a bug, not a feature. A dropped tap is invisible and low-cost (the notification is still in the tray); a delayed surprise navigation actively damages trust. This mirrors how most notification-driven deep links behave in practice — they don't fire through an active compose/edit flow.

### 2. Detection is two independent mechanisms, not one combined system

**Decision:** "Is anything blocking?" (`UnsavedChangesGuard`) and "what's on top of the stack?" (`HabitRouteTracker`) are separate, uncoupled pieces. The blocking check is evaluated first and short-circuits everything else.

**Why:** They answer genuinely different questions with different lifetimes and different sources of truth. Blocking state comes from three specific widgets' internal form state; stack-top identity comes from the Navigator's push/pop history. Coupling them into one system would force `HabitRouteTracker` to know about form validity, or force the guarded widgets to know about route identities — neither belongs together. Keeping them separate also means `UnsavedChangesGuard` has no Flutter navigation dependency at all, making it trivially testable in isolation.

### 3. `UnsavedChangesGuard` is a static registry of a closure, not a bool

**Decision:**
```dart
class UnsavedChangesGuard {
  static bool Function()? _check;
  static void register(bool Function() hasUnsavedChanges) => _check = hasUnsavedChanges;
  static void unregister(bool Function() f) { if (_check == f) _check = null; }
  static bool get isBlocking => _check?.call() ?? false;
}
```
Each guarded widget registers a closure (evaluated live) in `initState`, not a snapshot value at registration time.

**Why:** `hasUnsavedChanges` changes on every keystroke in these forms. A stored bool would go stale the moment the user typed another character unless every widget re-registered on every change — expensive and error-prone. A closure means `isBlocking` always reflects current state with zero extra plumbing from the guarded widgets beyond one `register` call.

**Alternatives considered:**
- *Query `PopScope`/`Route.popDisposition` directly from the notification handler.* Rejected — Flutter does not expose a public API to ask an arbitrary route "can you currently be popped without user confirmation" from outside its own widget tree; `PopScope`'s `canPop` is only consulted by `Navigator.maybePop()`, not queryable externally.
- *A shared mixin/interface all three widgets implement.* Rejected as unnecessary — the three widgets have no other reason to share a type, and a plain registration function achieves the same coordination with less ceremony (consistent with Non-Goals).
- *Identity-checked `unregister`.* Kept as cheap insurance even though the three guarded widgets are confirmed (by grep of their call sites — `habit_details_page.dart:184`, `profile_top_part.dart:172`, `preferences_settings.dart:45`) to never nest in current app flows. If that ever changes, "last registered wins, and only the matching closure can clear it" prevents an outer widget's `dispose` from clobbering an inner one's active guard.

### 4. `HabitRouteTracker` is a `NavigatorObserver` tracking only the current top route

**Decision:** A new `NavigatorObserver` (registered in `main.dart` alongside the existing `CNTabBarRouteObserver`) maintains a single static `int? currentTopHabitId`, updated on `didPush`/`didPop`/`didReplace`. It does not mirror the full route stack — only "what's on top right now."

**Why:** The only question ever asked is "what's currently showing," never "what's underneath." Tracking the full stack would be more code for no behavioral benefit. Because `showModalBottomSheet` pushes onto the same root Navigator's history, opening `HabitSheet`/`EditProfileSheet` automatically flips `currentTopHabitId` to `null` with no special-casing — they simply don't carry the tagged argument.

**Alternative considered:** Deriving top-route identity from `ModalRoute.of(navigatorKey.currentContext!)`. Rejected — `navigatorKey.currentContext` resolves to the `Navigator` widget's own element, which for the app's root navigator has no ancestor `ModalRoute`; this returns `null` regardless of what's actually pushed, so it cannot answer the question.

### 5. Habit details routes are tagged via `RouteSettings(arguments: habitId)`

**Decision:** All three `HabitDetailsPage` push sites pass `RouteSettings(arguments: habitId)` on the `MaterialPageRoute`. `HabitRouteTracker` reads `route.settings.arguments as int?` to populate `currentTopHabitId`.

**Why:** Simplest possible tag — no route name string to keep in sync, no risk of typoing a name constant across three call sites. `arguments` already exists on every `Route` for exactly this kind of payload.

**Risk:** If some other, unrelated route push ever sets an `int` as its `arguments` for a different purpose, `HabitRouteTracker` would misidentify it as a habit details route. Mitigated by scope: today only `HabitDetailsPage` pushes carry an `int` argument anywhere in the app (verified by grep); this should be re-checked if a future route also adopts a raw `int` argument.

### 6a. Popping to root must also reset `HomePage`'s tab selection

**Decision:** `HomePage` (`lib/pages/home_page.dart`) keeps which bottom tab is selected (`_currentPageIndex`, driving an `IndexedStack`) as local `State`, entirely independent of the Navigator. `popUntil((route) => route.isFirst)` only reveals `HomePage` itself — it does nothing to which tab `HomePage` is showing. Discovered during manual verification: tapping a notification while, say, the Profile tab was selected popped back to `HomePage` but left Profile showing underneath the pushed habit details page, not MainPage.

Fixed with the same static-hook pattern as `UnsavedChangesGuard`/`drainPending`: a new `MainTabController` registry that `HomePage` registers a `resetToMainTab` closure with in `initState`/unregisters in `dispose`. `_navigateToHabit`'s pop-to-root branch calls `MainTabController.resetToMainTab()` before `popUntil`.

**Why not fold this into `HabitRouteTracker`:** `HabitRouteTracker` only knows about routes; tab selection isn't a route at all (it's a sibling widget swap inside a single route), so it needs its own hook rather than overloading route-tracking with unrelated state.

### 6. `HabitDetailsPage` never registers with `UnsavedChangesGuard`

**Decision:** Confirmed with the user — `HabitDetailsPage`'s only mutable local state is the notes field, which autosaves on a debounce and persists on `dispose` regardless of pop source (see `_persistNotesIfNeeded(allowWhenUnmounted: true)`). It has no `PopScope` today and needs none for this change. All other habit edits happen exclusively in `HabitSheet`.

## Risks / Trade-offs

- **[Risk]** A future screen could add a `PopScope`-guarded unsaved-changes flow without registering with `UnsavedChangesGuard`, silently reintroducing the "force through and discard" problem for that screen. → **Mitigation:** none automatic; call this out in code comments at the `UnsavedChangesGuard` definition so it's discoverable when adding new guarded flows.
- **[Risk]** `currentTopHabitId` could drift from reality if a route is removed via `Navigator.removeRoute`/`replaceRouteBelow` without going through `didPush`/`didPop`/`didReplace`. → **Mitigation:** none of the current `HabitDetailsPage` push/pop paths use those APIs; scoped to `didPush`/`didPop`/`didReplace` is sufficient for the app's actual navigation patterns today.
- **[Trade-off]** Dropping the tap when blocked means the user gets no feedback that "something happened but was ignored." → **Accepted:** this matches the decision in #1 — the goal is for the tap to be indistinguishable from not having happened at all.

## Migration Plan

No data migration. This is a pure navigation-logic change with two new small stateless-registry classes. Rollout is a single release; rollback is a straight revert since no persisted state or schema is touched.
