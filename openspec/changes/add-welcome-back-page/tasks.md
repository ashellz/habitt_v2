## 1. Paused habit visibility (independent, ship-first)

- [ ] 1.1 Add a paused branch to `HabitCard` ([lib/widgets/habit_widget/habit_card.dart:76](../../../lib/widgets/habit_widget/habit_card.dart:76)) mirroring the existing `deleted` branch: two-line "Paused" label over a relative time in the top-right slot
- [ ] 1.2 Source the relative time from `habit.timestamps['isPaused']`, with a graceful fallback when the timestamp is absent (habits paused before this change shipped)
- [ ] 1.3 Dim the habit icon and title on paused cards, leaving the card border and background at full opacity
- [ ] 1.4 Verify the existing "Optional" marker in `MainHabitInfo` still renders on a habit that is both optional and paused
- [ ] 1.5 Verify a paused card is still draggable within its category in `ReorderableWrap`

## 2. Absence detection and suppression

- [ ] 2.1 Add an absence-threshold const (default 7 days) and a helper computing whole days between `lastOpenedDate` and today
- [ ] 2.2 Split `updateLastOpenedDate` ([lib/util/update_last_date.dart](../../../lib/util/update_last_date.dart)) into detect / present / apply phases, leaving behaviour for sub-threshold gaps identical
- [ ] 2.3 Capture the pre-reset stats snapshot (longest perfect-days streak, per-habit longest streaks, habit strength) before the rollover mutates anything
- [ ] 2.4 Add the two-stage `SharedPreferences` markers — absence *surfaced* (written on entry) and absence *dismissed* — keyed to the gap's end date
- [ ] 2.5 Add a restore-suppression signal, set by `BackupProvider`'s restore path, so the page never fires for a gap a restore manufactured
- [ ] 2.6 Skip presentation entirely when there are no habits with `isDeleted != true && isPaused != true`, marking the absence as surfaced so it does not fire later
- [ ] 2.7 Confirm [`fix-historical-day-fidelity`](../fix-historical-day-fidelity/proposal.md) has landed, so the narrowing flow cannot revive the streaks this page reports as broken

## 3. Welcome-back page shell and animation

- [ ] 3.1 Add the tiled noise PNG asset and register it
- [ ] 3.2 Build the welcome-back page scaffold and push it via a non-opaque `PageRouteBuilder` with no route transition
- [ ] 3.3 Implement the intro: grain opacity plus `#94BCEB` → `#7CE4BB` gradient dissolving to `cp.bg`, with the "Welcome Back" title moving to its resting position via `AnimatedAlign`
- [ ] 3.4 Implement the exit as the intro reversed — overlay re-covers, then `pop()` reveals the home page already built underneath
- [ ] 3.5 Ensure the intro is not skippable by tap
- [ ] 3.6 Honour `MediaQuery.disableAnimations`: present and dismiss without the grain/gradient animation, fully functional
- [ ] 3.7 Skip the intro (present in resting state) when the absence was already surfaced but not dismissed, while still animating out
- [ ] 3.8 Verify on a low-end device that the home page does not visibly flash before the overlay covers it; if it does, add the deferred-first-paint fallback from the design

## 4. Welcome-back page content

- [ ] 4.1 Implement the duration formatter: days under a month, months up to a year, then years-and-months
- [ ] 4.2 Render the absence duration as the page's single "cost" figure
- [ ] 4.3 Verify `assignStreaks` stamps `timestamps['longestStreak']` on the local path, not only on the update-from-instance path ([lib/models/habit.dart:316](../../../lib/models/habit.dart:316)); add the stamp if it is missing, since the featured-habit ranking depends on it
- [ ] 4.4 Rank featured habits by how recently their longest streak was set, and render the preserved record — longest perfect-days streak plus the longest streaks of the featured habits
- [ ] 4.5 Omit the preserved-record section entirely when no habit has a recorded longest streak, rather than rendering zeroes
- [ ] 4.6 Confirm no control on the page can alter reset streak values, that habits are not enumerated with their individual resets, and that no copy claims habit strength was preserved
- [ ] 4.7 Wire the "Start again" primary action: alter no paused state, play the exit animation, mark the absence dismissed

## 5. Habit narrowing

- [ ] 5.1 Show the "Pick a few to focus on" secondary action only when the user has more than 4 habits with `isDeleted != true`, counting paused habits toward the total
- [ ] 5.2 Build the focus-selection sheet with the title and description advising the user to pick a few easy habits they are sure they can complete daily
- [ ] 5.3 Group selectable habits by category, matching [lib/pages/main_pages/habits_page.dart](../../../lib/pages/main_pages/habits_page.dart)
- [ ] 5.4 Start with nothing selected; keep "Let's go" disabled until at least one habit is selected, and re-disable it if the last selection is removed
- [ ] 5.5 Add the sheet back control following the `topSection` + `PopScope` pattern in [lib/widgets/profile/edit_profile_sheet.dart](../../../lib/widgets/profile/edit_profile_sheet.dart); backing out or dismissing by gesture must leave every habit untouched
- [ ] 5.6 Add `HabitProvider.pauseHabits(List<Habit>)` — per-habit mutation and notification cancellation, then persist and notify listeners once — leaving the existing `pauseHabit` untouched
- [ ] 5.7 Wire "Let's go": pause unselected non-deleted habits, unpause any selected habit that was already paused, then play the exit animation and mark the absence dismissed
- [ ] 5.8 Inform the user that the unselected habits were paused and can be unpaused from the Habits page

## 6. Localization

- [ ] 6.1 Append all new keys to the bottom of `app_en.arb` — never inserted mid-file
- [ ] 6.2 Append the matching keys to the bottom of `app_bs.arb`, `app_de.arb`, `app_es.arb`, `app_it.arb`
- [ ] 6.3 Confirm the years-and-months duration phrasing reads correctly per locale rather than assuming a shared template
- [ ] 6.4 Run `flutter gen-l10n` and verify the generated localizations build

## 7. Verification

- [ ] 7.1 Add tests for the duration formatter across day, month, and year-plus-month boundaries
- [ ] 7.2 Add tests for absence detection: below threshold, at threshold, first launch, no active habits
- [ ] 7.3 Add tests for the two-stage marker: dismissed absence never re-presents; surfaced-but-undismissed re-presents without the intro; a later new absence presents with the intro
- [ ] 7.4 Add a test that restore-suppression prevents presentation, and that a genuine absence on a previously-restored device still presents
- [ ] 7.5 Add tests for narrowing: gating at more than 4 habits with paused counted, confirm-disabled until selection, back-out leaves habits untouched, confirm pauses exactly the unselected set
- [ ] 7.6 Add a test that `pauseHabits` notifies listeners once for a multi-habit batch
- [ ] 7.7 Run `flutter analyze` and the full test suite
- [ ] 7.8 Ask the user to run the app and check the intro, exit, narrowing sheet, and paused card treatment on a real device
