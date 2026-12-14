## 1. Derivation — perfect-days

- [x] 1.1 Change `computeCurrentStreak` in `lib/providers/stats_provider.dart` to return `({int streak, int tailMisses})`, capturing `tailMisses` at the moment the first `perfect` day is encountered walking newest → oldest and freezing it for the rest of the walk
- [x] 1.2 Update the existing callers of `computeCurrentStreak` (`refreshPerfectStreak`) to destructure the record, leaving the streak number's behaviour unchanged
- [x] 1.3 Add a `_perfectDaysTailMisses` field with a public getter, refreshed everywhere `_perfectDaysStreak` is refreshed and invalidated by the same `_dataVersion` path
- [x] 1.4 Unit-test `computeCurrentStreak` directly for: ends perfect (0); ends `perfect, miss` (1); ends `perfect, miss, partial, miss` (2); ends `perfect, perfect, miss, miss` (2, not leftover tolerance); three trailing misses (streak 0, tailMisses 3)

## 2. Derivation — per-habit

- [x] 2.1 Add a private `Map<int, int>` on `HabitProvider` with a public accessor returning `0` for unknown habit ids
- [x] 2.2 Track a frozen tail-miss count alongside `consecutiveMisses` in `assignStreaks` and write *that* into the map — the raw `consecutiveMisses` at loop end describes the oldest stretch of history, since it resets on every completion
- [x] 2.3 Confirm the single-habit form replaces only that habit's entry and leaves others intact
- [x] 2.4 Verify no new field appears on the `Habit` model, in the Hive adapters, or in backup payloads
- [x] 2.5 Unit-test the per-habit tail walk: `miss, miss, completed, completed` → 0; `completed, miss, miss` → 2; three trailing misses → 3

## 3. Health state

- [x] 3.1 Add a `StreakHealth` enum (`healthy`, `fading`, `critical`, `dormant`)
- [x] 3.2 Write a pure function mapping `(tailMisses, todayStatus, streak)` to `StreakHealth` per the table in the spec, returning `dormant` whenever `streak == 0`
- [x] 3.3 Expose the perfect-days health state, sourcing today's status from `StatsProvider.getDayCompletionStatuses`
- [x] 3.4 Expose a per-habit health state that evaluates only on days the habit is scheduled to appear, and treats the habit as safe once completed today
- [x] 3.5 Unit-test the mapping, including: 2 misses + today perfect → `healthy`; 2 misses + today partial → `critical`; any misses + streak 0 → `dormant`

## 4. Copy and localization

- [x] 4.1 Add per-state pools to `lib/util/streak_praise.dart` mirroring `streakPraiseOptions`: fading/no-progress, fading/partial, critical/no-progress, critical/partial
- [x] 4.2 Write the critical/partial strings to prompt finishing to *increase* the streak — they must not claim the streak is about to be lost, since partial has already averted the break for today
- [x] 4.3 Add the new keys at the end of `lib/l10n/app_en.arb`, then to the bs, de, es, it ARB files in the same order
- [x] 4.4 Remove the orphaned `showStreakBadge` key from all ARB files
- [x] 4.5 Regenerate localizations and confirm the build is clean

## 5. Perfect-days widget

- [x] 5.1 Re-key the static session copy cache in `new_perfect_days_streak.dart` on `(state, locale)` instead of locale alone, so a mid-session state change re-rolls the line
- [x] 5.2 Select the supporting line by health state and, within fading and critical, by whether today has no progress or partial progress
- [x] 5.3 Render the `fading` state with `streak-fade.svg`
- [x] 5.4 Render the `critical` state as `ice-over.svg` composited over `streak.svg`, with `ice-left.svg` positioned below and to the left
- [x] 5.5 Keep the existing empty-box return for `dormant`, now driven by the health state rather than a direct streak check
- [x] 5.6 Apply the optimistic `+1` to the displayed number when today is perfect **and** the stored streak is greater than zero
- [x] 5.7 Confirm a first perfect day from a zero streak leaves the widget hidden and does not trigger the streak celebration until the day rolls over

## 6. Streak badge

- [x] 6.1 Pass the per-habit health state into `StreakBadge` and vary only the icon by state
- [x] 6.2 Leave the number, the existing optimistic `+1`, container colours, dimensions, and the entry animation untouched
- [x] 6.3 Confirm a habit not scheduled today is never shown in a fading or frozen state

## 7. Verification

- [x] 7.1 Run `flutter analyze` and `flutter test`
- [x] 7.2 Walk the state table end to end against seeded day data: healthy → fading → critical → completing today returns to healthy within the same session
- [x] 7.3 Confirm the widget and badge agree for a single-habit user, whose perfect-days state and per-habit state should coincide
- [x] 7.4 Ask the user to check the visual states in the running app, including the critical composite's layering and positioning
