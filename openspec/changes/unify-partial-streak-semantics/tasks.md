## 1. Tolerance constant

- [ ] 1.1 Import `kStreakMissTolerance` into `habit_provider.dart` (it lives in `stats_provider.dart`, already imported there)
- [ ] 1.2 Replace the hardcoded `consecutiveMisses >= 3` in `assignStreaks` with a check against the constant
- [ ] 1.3 Replace the hardcoded `consecutiveMisses >= 3` in `recalculateLongestStreaks` with the same check
- [ ] 1.4 Confirm no hardcoded tolerance threshold remains: `grep -n "MissTolerance\|>= 3" lib/providers/*.dart`

## 2. Partial progress becomes neutral

- [ ] 2.1 In `assignStreaks`, drop `consecutiveMisses = 0` from both partial-progress branches (amount and duration), leaving the bare `continue` so the day is skipped without touching tolerance
- [ ] 2.2 In the same branches, drop `tailSettled = true` — partial no longer resets tolerance, so it must no longer freeze the tail either (see design Decision 4)
- [ ] 2.3 In `recalculateLongestStreaks`, drop `consecutiveMisses = 0` from both partial-progress branches
- [ ] 2.4 Re-read both loops side by side and confirm they now differ only in walk direction and in what they accumulate — not in any rule

## 3. Tests

- [ ] 3.1 Update the existing `partial progress resets the tail under current per-habit semantics` test in `test/providers/habit_streak_health_test.dart` — it asserts the behaviour this change removes. `completed, miss, partial` should now retain `1`, not `0`
- [ ] 3.2 Add a test for `completed, miss, partial, miss` retaining a tail of `2`, the case where the freeze and the reset must move together
- [ ] 3.3 Add a test that `miss, partial, miss, partial, miss` breaks the streak, and that the same history survived under the old rule (assert `streak == 0`)
- [ ] 3.4 Add a test that `completed, partial` retains a tail of `0` and keeps the streak intact — partial still does not break a run
- [ ] 3.5 Add a test that a habit with no tracking type is unaffected, since it can never produce a partial day
- [ ] 3.6 Add a test that an unscheduled day between two misses does not restore tolerance
- [ ] 3.7 Add a test asserting the perfect-days walk and the per-habit walk break at the same point for the same sequence, so the two engines cannot drift apart again

## 4. Verification

- [ ] 4.1 Run `flutter analyze` and `flutter test`
- [ ] 4.2 Confirm the four pre-existing failures in `habit_strength_insight_text_service_test` and `habit_notification_text_builder_test` are the only failures, and that the count has not grown
- [ ] 4.3 Confirm `streak-health-state`'s integration tests still pass unchanged — the perfect-days engine must be untouched by this change
- [ ] 4.4 Ask the user to check a real habit with partial history in the running app, and confirm the badge state matches what the engine now computes
