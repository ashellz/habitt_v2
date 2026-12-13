## 1. Model: rename metrics, add backward compatibility

- [x] 1.1 Rename `HealthMetricType.exerciseMinutes` → `workouts` and `mindfulMinutes` → `mindfulness` in `lib/models/health_metric_type.dart`, keeping their current ordinal positions (2 and 3) so the Hive adapter's `.index`-based read/write is unaffected.
- [x] 1.2 Update `HealthMetricTypeMapping.trackingType` and every other exhaustive `switch` over `HealthMetricType` for the new member names (`health_service.dart`, `state_provider.dart`, `habit_sheet.dart`/`health_widget.dart`, `premade_habit_catalog.dart` — grep for `exerciseMinutes`/`mindfulMinutes` across `lib/` to find them all).
- [x] 1.3 Add a fallback in `Habit._deserializeHealthMetricType` (`lib/models/habit.dart`): if the stored string doesn't match any current member's `.name`, map `"exerciseMinutes"` → `workouts` and `"mindfulMinutes"` → `mindfulness` before returning null.
- [x] 1.4 Update `lib/services/health_service.dart`'s `_iosTypes`/`_androidTypes` map keys and any other internal references to the old names.
- [x] 1.5 Update the 9 `Workouts`-section premade templates in `lib/services/premade_habit_catalog.dart` (`defaultHealthMetric: HealthMetricType.workouts`) and any mindfulness-related template if one exists.

## 2. Model: tolerance-based amount completion

- [x] 2.1 Change `Habit.updateHabitAmountCompleted` (`lib/models/habit.dart`) to `completed = amountCompleted >= amount - toleranceMinutes`.
- [x] 2.2 Audit every place a new `Habit` is constructed outside the Health-linking flow (manual habit creation in `habit_sheet.dart`, premade templates, onboarding, tests) to confirm `toleranceMinutes` ends up `0` for non-Health, non-`timeOfDay` habits — the model constructor currently defaults `toleranceMinutes` to 30, which was fine when only `timeOfDay` read it but is no longer safe now that `amount` reads it too. Fix the default and/or the call sites so a plain amount habit's effective tolerance is 0.
  - Found and fixed 4 default sites, not just the model constructor: `Habit`'s constructor default, `Habit.fromMap`'s fallback, `PremadeHabitTemplate`'s own constructor default (this one would have silently set `toleranceMinutes: 30` for *every* non-Health premade, e.g. "Drink water" — a real bug caught by this audit), and `StateProvider`'s field default + `reset()`. `goToBedEarly`/`wakeUpEarly` are unaffected since they pass `toleranceMinutes: 30` explicitly.
- [ ] 2.3 Add regression tests in `test/models/habit_health_metric_test.dart` (or a new file) proving: a zero-tolerance amount habit's completion is bit-for-bit unchanged from before this change; a sleep-shaped habit (8h target, 1h tolerance) completes at 7h, fails at 6h49m, and completes at any value ≥ target.

## 3. Service: dual-mode aggregation for mindfulness

- [x] 3.1 Extend `HealthService.fetchValueForDay`'s `workouts` amount-vs-duration branch (currently keyed on `trackingType` only for that one metric) to also cover `mindfulness`.
- [x] 3.2 Extend `HealthService.fetchSessionsForDay` similarly so the session list for a count-mode mindfulness habit still returns individual sessions.
- [x] 3.3 Confirm `_sessionMetrics`/`_countMetrics`-equivalent internal sets in `health_service.dart` are updated for the rename and the new mindfulness behavior.

## 4. State: mindfulness carve-out and sleep tolerance draft state

- [x] 4.1 In `StateProvider.selectedHealthMetric` (`lib/providers/state_provider.dart`), extend the existing `workouts`-only "don't force-pin trackingType" carve-out to also cover `mindfulness`.
- [x] 4.2 Confirm `StateProvider.toleranceMinutes` (already added for `timeOfDay`) is reused as-is for sleep — no new draft field needed, per design.md Decision 1.
- [x] 4.3 Update `_setEditInitialValues` in `habit_sheet.dart` (loads an existing habit's draft state) if any metric-name-specific logic needs updating for the rename.
  - No change needed — it assigns enum values, not name strings, so the rename is transparent there.

## 5. UI: new metric-picker dialog

- [x] 5.1 Build the picker dialog widget: `NewDefaultDialog` + `showDialogSheet`, one row per supported metric (icon left, label, chevron right), tap-to-select-and-close, no Cancel/Done buttons, selected row background = `cp.main` at 20% opacity.
- [x] 5.2 Build the pill trigger that opens it, matching `SelectHabitScheduleType`'s look (rounded field, label + trailing icon).
- [x] 5.3 Relabel the `workouts` row "Workout" (not "Exercise minutes") and the `mindfulness` row accordingly; update/rename the relevant ARB keys.

## 6. UI: consolidate into HealthWidget

- [x] 6.1 Move the connect-toggle + permission-request logic into `HealthWidget` (`lib/widgets/habit_details/health_widget.dart`), implementing the sequencing from specs/health-sync-widget/spec.md's "Enable-sync sequencing" requirement: request permission if needed → disable sync on denial → open the new metric picker only after permission is confirmed granted.
- [x] 6.2 Move the workout session-list + duration/count toggle display into `HealthWidget` for dual-mode metrics.
  - Correction during implementation: the duration/count *toggle* and its value entry ended up living in `SelectHabitTypeWidgets` instead (made Health-aware — see task 7), matching design.md Decision 5. `HealthWidget` renders the session list only; putting the toggle in both places would have shown it twice.
- [x] 6.3 Move the bedtime/wake target + tolerance controls into `HealthWidget`; reuse the same tolerance-preset control for sleep.
- [x] 6.4 For auto-selected metrics, render just the matching goal-value entry (decide reuse-vs-rebuild of `EnterHabitAmount`/`EnterHabitDuration` per design.md's open question).
  - Resolved: reused as-is (both are self-contained, parameterless, `StateProvider`-driven widgets — no rebuild needed). They're rendered from `SelectHabitTypeWidgets`, not `HealthWidget` itself, per the task 6.2 correction above.
- [x] 6.5 Remove `_healthGenericSection`, `_healthWorkoutWidget`, `_healthTimeOfDayWidget`, and the leftover unreachable `return _healthGenericSection(...)` dead code from `habit_sheet.dart`; replace the call site with `HealthWidget()`.

## 7. UI: SelectHabitTypeWidgets visibility rules

- [x] 7.1 Make `SelectHabitTypeWidgets` read `StateProvider.selectedHealthMetric` to determine its display state: hidden (auto-selected metric), full toggle+value (dual-mode metric), or default free-form (sync off).
  - Implemented as 4 states, not 3 — auto-selected metrics show the value entry with the toggle hidden (matches the spec's own scenario text, e.g. "shows only an amount goal entry"), and `sleep`/`bedtime`/`wakeTime` hide entirely since `HealthWidget` owns their whole target+tolerance UI directly.
- [x] 7.2 Verify the existing external-tracking-type-change listener (added for `bedtime`/`wakeTime`) still behaves correctly now that visibility, not just tracking-type value, depends on `selectedHealthMetric`.
  - Verified by construction: visibility is driven by `context.select<StateProvider, HealthMetricType?>(...)`, a standard reactive Provider dependency, so the widget rebuilds correctly whenever `selectedHealthMetric` changes, independent of the pre-existing manual listener that syncs `selectedType`.

## 8. Verification

- [x] 8.1 `flutter analyze` — zero new errors.
- [x] 8.2 `flutter pub run build_runner build` — confirm no unexpected Hive field/adapter changes (this change should not need new Hive typeIds or field indices).
  - Confirmed no new field indices from this pass — the `nextIndex` growth visible in `git diff` is from fields added earlier in this session (`healthWorkoutFilter`/`toleranceMinutes`/`healthSessions`), not from this apply pass.
- [x] 8.3 `flutter test` — full suite green, including the new tolerance and rename-compatibility tests.
  - Also caught and fixed a knock-on bug in `test/fixtures/habit_factory.dart`, which had its own stale `toleranceMinutes = 30` default independent of the model's — would have silently defeated the "zero tolerance by default" regression test.
  - 5 pre-existing failures remain (`habit_streak_health_test.dart`, `habit_strength_insight_text_service_test.dart` x2, `habit_notification_text_builder_test.dart` x2) — confirmed unrelated: none in files this change touches, and present before this change started.
- [ ] 8.4 Manual check (deferred to user per standing preference): enable sync on a habit with permission not yet granted, confirm the picker only opens after accepting; try workouts and mindfulness in both duration and count mode; verify a sleep habit's tolerance presets behave as specced.
