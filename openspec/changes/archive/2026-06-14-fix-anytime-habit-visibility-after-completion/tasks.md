## 1. Fix restore / cancel order in schedule dialogs

- [x] 1.1 In `lib/widgets/dialogs/schedules/schedule_dialog_snapshot.dart`, reorder `restore()` to call `sp.selectedDaysAWeek = ...` and `sp.selectedDaysAMonth = ...` **before** `sp.weeklyTarget = ...` and `sp.monthlyTarget = ...`, so explicit target assignment wins.
- [x] 1.2 In `lib/widgets/dialogs/schedules/weekly_schedule_dialog.dart`, reorder `_handleExitAttempt()` to set `sp.selectedDaysAWeek = initialWeeklyDays` **before** `sp.weeklyTarget = initialWeeklyTarget`.
- [x] 1.3 Check `lib/widgets/dialogs/schedules/monthly_schedule_dialog.dart` for the same exit pattern; if present, apply the same reorder.

## 2. Verification

- [ ] 2.1 Manually test: open the schedule dialog for an existing anytime habit (target 3), change nothing, press cancel → confirm `weeklyTarget` is still 3.
- [ ] 2.2 Manually test: open the schedule dialog, change target to 5, cancel → confirm target reverts to original value.
- [x] 2.3 Run `flutter analyze` to confirm no type errors or warnings.
