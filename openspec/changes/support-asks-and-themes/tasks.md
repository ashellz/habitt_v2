Order matters: #36 first (everything uses it), then #37 and #38, #39 before the themes half of #40. The backup half of #40 can ship with #37. Each phase leaves the app working and `flutter analyze` / `flutter test` green.

## 0. Prerequisites
- [x] 0.1 Confirm #34 (streak celebration) is fixed on `main` (commit 9055b88) and mark the dependency satisfied on #38
- [x] 0.2 Open questions resolved (see "Confirmed decisions" in `design.md`)

## 1. Ask budget and support state (#36)
- [x] 1.1 `lib/services/ask_budget.dart`: pure `AskBudget` with `AskKind {review, milestoneBanner}` (the ambient banner is not a kind, it checks `mainBannerAllowed`), injected clock + persistence callback; `tryClaim(kind)` (idempotent per kind per day), `claimedToday`; `planMomentAsk` + `kMomentAskPriority`
- [x] 1.2 `lib/providers/support_provider.dart`: `SupportProvider(prefs, readSupporter, checkSupporter)` (billing injected, so it never imports RevenueCat) with first-seen stamp, `donated`/`markDonated()`, `asksHidden`, `refreshSupporter()`, budget claim, `reviewMilestoneReached`/`noteStreak`. Banner schedule and sheet-seen keys are added in phases 2 and 5
- [x] 1.3 Wire `SupportProvider` in `main.dart` (independent, non-lazy); `refreshSupporter()` on resume in `home_page`
- [x] 1.4 Remove the completion-triggered review: `HabitProvider._maybeRequestReview` is now `_countCompletion` and only keeps the `total_habit_completions` counter
- [x] 1.5 `FeedbackService`: `canRequestReview()` (90-day guard + `isAvailable()`, no side effects) and `requestReview()` (requests and stamps `review_last_requested_ms`); `maybeRequestReview` removed
- [x] 1.6 `lib/util/streak_moment.dart`: `runStreakMoment(context)` per design D3 (reentrancy guard, `crossedMilestone`, review after dialog dismissal, no claim before availability is known). The milestone card is behind `_kMilestoneCardEnabled = false` until task 3
- [x] 1.7 `perfect_streak_celebration.dart` split into `evaluateStreakCelebration` + `showStreakCelebration` (same rules, same dedup); the three call sites now use `runStreakMoment` (the past-day hook passes `celebrationOnly: true`); `dateKey` moved to `lib/util/date_key.dart`
- [x] 1.8 Unit tests: `ask_budget_test`, `streak_milestones_test`, `support_provider_test`. `runStreakMoment` itself needs a `BuildContext` and is not unit-tested; its decisions live in the tested pure functions

## 2. Main-page support banner (#37)
- [x] 2.1 `lib/widgets/support/support_banner.dart`: slim card with X, the draft copy, a full-width "See ways to support" button and an underlined "I already donated" link (stacked rather than side by side, long translations ellipsize in half-width buttons); 44 pt dismiss target and a "Dismiss" semantics label
- [x] 2.2 `SupportProvider.bannerVisible`: 7 calendar days since first seen, ≥10 completions (`kTotalCompletionsKey`, now shared with `HabitProvider`), not hidden, dismiss schedule, budget not claimed today. Billing-capable platforms only (via `asksHidden`)
- [x] 2.3 `dismissBanner()`: 30 → 45 → 90 → 90 days by calendar day, with the clock-skew clamp
- [x] 2.4 `lib/util/support_navigator.dart` `openSupportPage(context)`: pushes `PaywallPage`, then `refreshSupporter()`
- [x] 2.5 Banner added to `HomeHabitsView` list branch after `NewHabits()` (list view only)
- [x] 2.6 `GetPremiumWidget` subscriber card: thank-you header (love-bubble art, title, description) above the plan row. "I already donated" shows a thank-you toast (`StatusOverlayPopupController`) with confetti fanning down from it (`lib/util/support_thanks.dart`), then the banner collapses
- [x] 2.7 Copy audit: every visible "Premium"/"Upgrade" string was already reworded to "Support…" in all 5 locales; only key names (`getPremium`, `paywallUpgradeTo`…) still say premium, left alone to avoid a rename across ARB files. `manageYourSubscriptionsAndViewPremiumBenefits` is unused. The non-subscriber card already reads "Support the project", so no reword was needed
- [x] 2.8 Tests: schedule, eligibility matrix, donated hides forever (`support_provider_test`), plus `test/widgets/support_banner_test.dart` (shows, subscriber, X, donated)

## 3. Milestone support card (#38)
- [x] 3.1 `lib/widgets/support/milestone_support_card.dart`: warm streak-orange card with the heart art (unlike the neutral banner), same two actions, collapses when asks become hidden
- [x] 3.2 `StreakCelebrationDialog(showSupportCard)`: card in the `child` slot below the day strip; no new animation, content or popup; "Keep going" untouched. Mixin is now `TickerProviderStateMixin` (the thank-you toast needs a second ticker)
- [x] 3.3 "See ways to support" pops the dialog first (`openSupportPage(popFirst: true)`); "I already donated" marks the flag, shows the same toast and confetti, and the card collapses in place
- [x] 3.4 `runStreakMoment` now offers the card (no more disabled flag): only when a milestone was crossed, the celebration shows, asks are not hidden and the budget is free; review still wins at 7
- [x] 3.5 Tests: `milestone_support_card_test` (shows, subscriber, donated); the budget and milestone rules are covered in phase 1

## 4. Theme palettes (#39)
- [x] 4.1 Design pass: brand measured in OKLCH (light L .763 / C .181, dark L .848 / C .195; fail h 23°, amber/orange h 50–71°); each accent takes its hue's chroma-peak lightness within a band; six themes with light + dark pairs
- [x] 4.2 `lib/models/app_theme.dart` + `lib/services/theme_catalog.dart`: `AccentSet`, `AppTheme`, catalog; Habitt = exact current constants
- [x] 4.3 `ColorProvider`: `theme`, `setTheme` (persists `app_theme_id`, animates via `_startTransition()`), accent merged in `_colsForDark`, `mainTint`/`mainBorder`
- [x] 4.4 Hard-coded brand hexes replaced: `get_premium_widget` tints, `consistency_calendar` ramps (past-day bars of the weekly completion chart are a soft opaque step of the accent, 100% keeps the light accent in both modes, light ramp base is now the accent instead of the near-identical `0CD280`), paywall constants moved to `BrandColors` (stays Habitt green on purpose)
- [x] 4.5 `lib/widgets/default/accent_svg.dart` (`ColorMapper`) and the check-mark/arrow usages switched (hold tip, sync overlay, status toast success icon, language and sound options, two dialogs, and the shared `Checkmark` behind the habit check and the "Mark as complete" button). The paywall keeps the plain SVG
- [x] 4.6 `lib/widgets/settings/theme_picker.dart`: wrapped swatch chips in the current mode, mounted under "Mode" in the Appearance card; theme names localised (7 new keys in 5 ARB files)
- [x] 4.7 Tests: `theme_catalog_test` (unique ids, Habitt exact, hue gap ≥ 35° from fail/amber, contrast floors), `color_provider_theme_test` (default, legacy `accent_name` ignored, unknown id, persistence, only the accent changes), `theme_picker_test` (chips, selection, `AccentSvg` mapping)
- [x] 4.8 No legacy migration (decided): everyone starts on Habitt
- [ ] 4.9 On-device visual check by the user: Habitt must look identical to before; check each theme in light and dark on home, calendar, stats, dialogs and Profile

## 5. Support sheet and rows (#40)
- [x] 5.1 `lib/widgets/support/support_sheet.dart`: "Free for everyone" via `showDialogSheet` + `NewDefaultDialog`, actions stacked vertically: "See ways to support" (pops the sheet, opens the support page), "Not now", then "I already donated" below both (thank-you toast + confetti + `completion_all.mp3`, flag, closes); wording checked by a test (no "premium", "cost", "server")
- [x] 5.2 `maybeShowSupportSheet(context)` in `lib/util/support_sheet_flow.dart`: due when `!asksHidden` and it was never shown or last shown 30+ calendar days ago (`sheetRepeatDays`), stamped BEFORE it is presented (so any dismissal waits out the period), waits while the streak celebration is up (stays due), never touches the ask budget. `SupportProvider.sheetDue/markSheetShown`
- [x] 5.3 Theme picker: the first change to a different theme applies it, waits 600 ms, then offers the sheet; tapping the current theme does nothing (removed 2026-12-23: themes need Habitt Plus, `add-habitt-sync` D15)
- [x] 5.4 `BackupSheet`: on open while signed out (cloud backup setup), after a 500 ms wait for the slide-in; not for signed-in users. Not covered by a widget test (`BackupSheet` needs the full `BackupProvider`)
- [x] 5.5 `SupportRow` ("Support Habitt", heart + chevron, opens the support page) at the bottom of the theme picker card and of `BackupSheet`; hidden when `asksHidden`
- [x] 5.6 Tests: `support_sheet_test` (sheet content/actions, shown once however dismissed, donor, celebration gate, no budget use, row, picker triggers) and `support_provider_test` sheet group
- [x] 5.8 "I already donated" (banner, milestone card, sheet) also plays `completion_all.mp3` via `CompletionSoundPlayer`, only when the completion-sound preference is on; `donationSound` is replaceable for tests
- [x] 5.7 `showDonationThanks(context)` no longer needs a caller-owned controller: it uses detached tickers, so the toast survives the banner, card or sheet closing (the banner is stateless again, the dialog mixin back to single ticker)

## 6. Localisation, docs, wrap-up
- [x] 6.1 New strings only at the bottom of all 5 ARB files (en, bs, de, es, it), added phase by phase (translations written by Claude, need a native check); l10n regenerated
- [x] 6.2 `docs/support_asks.md` and `docs/themes.md` written (state keys, rules, how to change/add); pointers and maintenance rules added to `CLAUDE.md`, provider count corrected to 16 and `SupportProvider` listed
- [x] 6.3 `flutter analyze` (146 issues project-wide, down from 150 before this branch; none new in touched files, the rest are pre-existing) and `flutter test` (436 passing)
- [ ] 6.4 Hand over to the user for on-device checks: banner schedule, milestone card at 7 and 30, review prompt, theme switching light/dark, sheet once-only
