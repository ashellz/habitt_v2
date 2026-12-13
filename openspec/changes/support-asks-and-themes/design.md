## Context

What the code looks like today (verified):

- **Support entry:** only `GetPremiumWidget` (Profile) opens `PaywallPage`. `BillingService.hasPro` is a plain static `bool`, set once in `BillingService.init()` (awaited in `main.dart` before `runApp`) and updated by the paywall/profile widgets. It is not observable.
- **Review prompt:** `HabitProvider._maybeRequestReview` increments `total_habit_completions` on every first-time completion, then `FeedbackService.maybeRequestReview` fires at `total >= 10 && maxHabitStreak >= 3`, once per 90 days (`review_last_requested_ms`).
- **Streak celebration:** `maybeShowStreakCelebration(context)` (`lib/util/perfect_streak_celebration.dart`) is called from `home_page` launch, resume, and `HabitProvider._maybeCelebratePastDayStreak`. It already recomputes the streak, dedups with `celebratedPerfectStreak` + `streakDialogShownDate`, and holds `StateProvider.streakCelebrationPendingOrActive`. Task 34 (it stopped working) is fixed on `main` (commit 9055b88), so #38's dependency is met.
- **Home page:** `HomeHabitsView` already contains the list/plan toggle (merged), so #37 can build on it. The remote branch `feature/24-show-missed-habit-next-day` edits `habit_sheet`/schedule dialogs/`state_provider`, not `HomeHabitsView`.
- **Theming:** the live theme is `ColorProvider` (watched by 146 files). The brand accent is three fields: `main`, `mainButtonLeftGradient`, `mainButtonRightGradient` (light `0xFF02D382`, dark `0xFF11F29B`). `cp.main` appears 94 times in 54 files. `_ColSet` + `_startTransition` already animate every colour change. No code outside `ColorProvider` reads `Light.main`/`Dark.main` directly.
- **Brand colour baked in outside `ColorProvider`:** hex literals in `paywall_page.dart` (4), `get_premium_widget.dart` (2), `consistency_calendar.dart` (two alpha ramps), and 6 SVGs (`check-on-light/dark`, `check-on-inverted-light/dark`, `arrow`, `plan-view`). Paywall/premium-widget/coffee/love-bubble PNGs, app icon and splash are green artwork.
- **Legacy theme code:** `ThemeProvider`/`OldColorService` is marked deprecated but is still watched by many older widgets (habit colours, calendar day, habit sheet). Its accent picker (`select_color_sheet`) is unreachable and no user currently sees any colour other than Habitt green, so its `accent_name` is simply ignored by the new system.

## Goals / Non-Goals

**Goals**
- At most one unprompted ask per calendar day; user-opened surfaces are exempt.
- One source of truth for "should we ask / show anything support-related?".
- Themes change colour, not identity: default rendering is pixel-identical to today.
- Everything local; nothing synced or backed up.

**Non-Goals**
- Locking anything behind support, calling free features "premium", or claiming running costs.
- Detecting Ko-fi donations (impossible; the flag is honour-based and unlocks nothing).
- Theming brand surfaces (paywall art, app icon, splash) or alternate app icons.
- Reworking `PaywallPage` purchase logic, or deleting `ThemeProvider`.
- Cross-device sync of any ask state (a repeated ask on a second device is acceptable).

## Architecture overview

```
                     ┌───────────────────────────┐
                     │ SupportProvider (new)     │  ChangeNotifier, independent, takes prefs
                     │  donated / first-seen     │
                     │  banner dismiss schedule  │  ── hide rule: asksHidden = donated || supporter
                     │  sheet-seen / streak7     │
                     │  ┌─────────────────────┐  │
                     │  │ AskBudget (pure)    │  │  claim state: (day, kind); injected clock + store
                     │  └─────────────────────┘  │
                     └──────┬──────────┬─────────┘
        reads supporter     │          │ reads/writes
   BillingService.hasPro ───┘          │
                                       ▼
   ┌───────────────────────────────────────────────────────────────────────┐
   │ Surfaces                                                              │
   │  #37 SupportBanner        (HomeHabitsView)     ambient, yields        │
   │  #38 MilestoneSupportCard (celebration dialog) interruptive, claims   │
   │  --   Review prompt       (streak moment)      interruptive, claims   │
   │  #40 SupportSheet + SupportRow (theme picker, backup sheet)  exempt   │
   └───────────────────────────────────────────────────────────────────────┘
        ▲ one orchestrator: runStreakMoment(context)  (launch / resume / past-day)

   ColorProvider ── _colsForDark(dark) ◄── AppTheme (catalog) ◄── app_theme_id (prefs)
        │                                         ▲
        └─ lerp animation (existing)
```

## Decisions

### D1. `SupportProvider` owns all support state; `AskBudget` owns the decision logic
`SupportProvider(prefs)` is a new independent provider (no dependencies, wired like `PreferencesProvider`). It wraps all local state and exposes read-only getters for the UI. `AskBudget` is a pure Dart class (no Flutter) with an injected clock and key-value store so the rules are unit-testable in the repo's plain-test style.

Keys (all `SharedPreferences`, local only, none in the backup payload):

| Key | Purpose |
|---|---|
| `support_first_seen_ms` | set on first `SupportProvider` init; "7 days of use" (existing users get 7 days of grace after updating) |
| `support_donated` | "I already donated" flag (#37/#38/#40 share it) |
| `support_banner_dismissals` / `support_banner_next_day` | dismiss schedule for #37 |
| `support_ask_day` / `support_ask_kind` | the ask budget claim |
| `support_sheet_seen` | one-time sheet (#40) |
| `support_streak7_reached` | the "first 7-day streak" milestone for the review prompt |
| existing: `review_last_requested_ms`, `total_habit_completions` | kept as is (the counter stays in `HabitProvider`; `SupportProvider` reads it from prefs) |

Alternatives rejected: putting this into `PreferencesProvider` (those are user-facing toggles, this is system state) and a static service like `FeedbackService` (not observable, so the banner could not react to a claim made elsewhere).

### D2. Two kinds of ask: interruptive asks claim the budget, the ambient banner yields
The main-page banner is persistent: until dismissed it is visible every day. If it held the daily claim it would starve the review prompt and the milestone card forever (they become eligible at about the same time as the banner: 7 days of use). So:

- `AskKind.review` and `AskKind.milestoneBanner` are **interruptive**: `claim(kind)` succeeds only if nothing else claimed today; the claim is written (day + kind). Re-claiming the same kind the same day is idempotent.
- `mainBanner` is **ambient**: it never writes a claim. It is shown iff nothing was claimed today (`!budget.claimedToday`), and it hides itself reactively when an interruptive ask claims later that day.
- Net effect: at most one *kind* of ask per day, review never shares a day with another ask, and the banner can still appear on all other days.

In practice the interruptive asks fire at launch/resume before the user scrolls to the end of the list where the banner sits, so the "hides after being visible" case is rare.

### D3. One orchestrator: `runStreakMoment(context)`
Replace the three `maybeShowStreakCelebration` call sites with one entry point. It owns ordering, so surfaces cannot collide:

1. Respect the existing `streakCelebrationPendingOrActive` gate (hold through the whole moment).
2. Refresh the streak once (as today).
3. Decide the **moment's ask**: the highest milestone crossed (`celebrated < m <= streak`, m in {7, 30}); first 7-day streak sets `support_streak7_reached`.
   - Review eligible (reached 7, 90-day guard OK, `InAppReview.isAvailable()`, budget free) and crossed == 7 → `review` claims.
   - Else a milestone crossed, asks not hidden, budget free → `milestoneBanner` claims.
4. Show the celebration (unchanged rules; the dialog gets the card only if `milestoneBanner` claimed). If the celebration toggle is OFF there is no dialog and no card; the review can still fire.
5. After the dialog is dismissed (never on top of it), if `review` claimed, request the native review.
6. Never claim before availability is known: a review that cannot be shown must not burn the day's budget.

Default priority at the 7-day moment: **review first, support card at 30**. Existing users who were already prompted (90-day guard active) get the card at 7. If the priority is flipped, the review is not lost: `support_streak7_reached` persists, so it fires on a later day when the budget is free. The priority is one constant.

### D4. Hide rule lives in one getter
`SupportProvider.asksHidden = donated || isSupporter`. It hides #37, #38, #40's sheet and the permanent rows. It does **not** suppress the review prompt (that is not a support ask), though it still participates in the budget.

`isSupporter` reads `BillingService.hasPro`, refreshed at launch (already awaited before `runApp`, so "unknown" at first frame does not occur), on resume, and after returning from `PaywallPage` (`SupportNavigator.openSupportPage`). Platforms where billing is not configured (web) never show asks.

### D5. Shared widgets and actions
- `SupportNavigator.openSupportPage(context)`: pushes `PaywallPage` on the root navigator (closing a dialog/sheet first if the caller is one), then refreshes supporter status.
- `SupportProvider.markDonated()`: sets the flag and shows a short thank-you via the existing status overlay.
- Shared copy keys for "See ways to support", "I already donated", "Not now" so #37/#38/#40 cannot drift.
- Copy rules (from #40) apply everywhere: never "premium", never running-cost claims. The existing `getPremium`, `paywallUpgradeTo` and `paywallUpgradeNow` strings contradict this; they are audited and reworded in this change (see Open questions).

### D6. Banner dismiss schedule
Dismissal n sets next-eligible to today + {30, 45, 90, 90, ...} calendar days (date-key arithmetic, not 24 h multiples, to avoid DST drift). Eligibility: `now - first_seen >= 7 days && completions >= 10 && !asksHidden && today >= next_day && !budget.claimedToday`. A defensive clamp resets `next_day` if it is implausibly far ahead (device clock moved forward then back).

### D7. Theme system: swap the accent role only
`ColorProvider` stays the single runtime theme. A catalog supplies the accent; everything else is untouched.

```dart
class AccentSet { Color main, buttonLeft, buttonRight; }
class AppTheme  { String id; String nameKey; AccentSet light, dark; }
```

- `ColorProvider._colsForDark(dark)` merges the selected theme's accent into the existing `_ColSet` (`main`, `mainButtonLeftGradient`, `mainButtonRightGradient`). `setTheme(id)` persists `app_theme_id` and calls the existing `_startTransition()`, so changes animate for free and `main.dart`'s `ThemeData`/Cupertino theme (already derived from `cp.main`) follow automatically.
- The **Habitt** theme's values are exactly today's constants, so default rendering is unchanged for every existing user. That is the acceptance bar for "keeps the brand".
- New derived getters `mainTint` (≈10 % alpha) and `mainBorder` (≈20 % alpha) replace the hard-coded `0x1911F29B`, `0x330CD280`, `0x1A0CD280`. `consistency_calendar.dart`'s alpha ramps become functions of `cp.main`.

### D8. What "keeping the brand" means, concretely
Fixed in every theme:
1. **Neutrals**: `bg`, `habitBg`, `text`, greys, `border`, `field`, `pill`. The skeleton is what makes it Habitt.
2. **Semantic colours**: `fail`/`error` (red), `mid` (amber), and the streak/fire orange family (`orange*`, fading-orange gradients). Streak is orange in every theme.
3. **Brand surfaces**: paywall artwork, premium/coffee/love-bubble art, app icon, splash, onboarding. They get a named `BrandColors` constant instead of scattered literals.
4. **Default**: "Habitt" (green), first in the picker, pre-selected, selecting it restores the exact original look.

Guardrails for new accents (enforced by a unit test over the catalog):
- **Reserved hues.** `main` marks completion. An accent near red or amber would make completed items read as failed or as streak. Keep each accent ≥ ~35° of hue away from `fail` (~0°) and the amber/orange band (~25–55°). That leaves roughly blue → cyan/teal → violet → magenta; red, orange and yellow are not offered.
- **Vivid like the brand, not the same lightness.** Matching the brand's lightness exactly (OKLCH L≈0.76 light / 0.85 dark) washes blues and violets out to pastel, because the mint green is vivid at a lightness where those hues cannot be. Each accent instead takes the lightness nearest its own chroma peak, clamped to a band (light 0.60–0.763, dark 0.72–0.85) at the brand's chroma (≈0.18 / 0.195). Light/dark pairs follow today's rule (light deeper, dark brighter), and the button gradient keeps the brand's offsets (right darker, dark-mode left lighter).
- **Contrast floors.** White-on-accent in light mode is ~2:1 for Habitt itself, so a light accent may not be lighter than that (≥ 1.9:1 against white); dark accents keep ≥ 4.5:1 against the dark background (Habitt is ~13:1). The button text keeps its current rule (`cp.bg`), so no per-theme on-colour is needed. A stricter AA pass is a separate accessibility follow-up.
- Indicative set (final hex from the design pass): Habitt (green, default), Lagoon (teal), Ocean (blue), Indigo, Violet, Orchid (magenta). ~6 themes; more is not better.

Baked-in SVGs: `check-on-*`, `arrow`, `plan-view` recolour at load via `flutter_svg`'s `ColorMapper` (available, `^2.0.17`) through one `AccentSvg` helper that maps the brand hex to `cp.main`. No asset duplication.

Brand-surface screens (`PaywallPage`, the Profile support card artwork) stay Habitt green by design. Accepted visual trade-off: a green support card inside, say, an Indigo app. Revisit only if it looks wrong in the design pass.

### D9. No migration of the legacy `accent_name`
Decided: no migration. Today every user sees the Habitt green (the new `ColorProvider` ignores `accent_name`; the old picker is unreachable), so everyone simply starts on the **Habitt** theme, which is exactly the colour they see now. `accent_name` and `ThemeProvider`'s accent code are left untouched and unused by the new system.

### D10. Support sheet (#40) and rows
- Triggers: any explicit selection of a theme different from the current one (apply the theme first, show the sheet after, so the user sees their choice), and opening `BackupSheet` while signed out (cloud backup setup).
- **Repeats every 30 days** (changed after review; originally once ever). One shared `support_sheet_last_shown` date: it is stamped before the sheet is presented, so any dismissal waits out the full period, and a clock moved back does not hide it for months. Donors and subscribers never see it. The period is `SupportProvider.sheetRepeatDays`.
- It does not claim the ask budget and is not blocked by it (user-initiated).
- Layout: one column, "See ways to support", "Not now", then the "I already donated" link below both. Presented with `showDialogSheet`/`NewDefaultDialog` (default footer overridden, the actions live in the body).
- "I already donated" shows the toast and confetti and plays `completion_all.mp3` (respecting the completion-sound preference); the toast runs on detached tickers so it outlives the closing sheet.
- `SupportRow` ("Support Habitt") sits at the bottom of the theme picker card and in the backup sheet, hidden when `asksHidden`.

### D11. Where the surfaces go
- **Banner:** appended in `HomeHabitsView`'s list branch after `NewHabits()` (not inside `NewHabits`, to avoid conflicts with `feature/24`). List view only; the plan view is time-based and has no "end of list" in the same sense.
- **Milestone card:** an optional slot below the day strip in `StreakCelebrationDialog` (`supportCard: bool`), styled with the dialog's orange/streak palette and a heart, deliberately unlike the neutral/brand banner. The primary "Keep going" button is untouched.
- **Supporter thank-you:** `GetPremiumWidget._buildSubscribedWidget` gets a heart/thank-you header and refreshed layout; the non-subscriber card is reworded to "Support Habitt".

## Risks / Trade-offs

- **Persistent banner vs interruptive asks** (D2). The yield rule trades a strict "one ask visible per day" for not starving review/milestone. Documented and unit-tested.
- **Review at the 7-day moment means new users see the support card first at 30 days.** Intended; flip via one constant.
- **Hue guardrails remove red/orange/yellow themes**, which some users may want. The alternative (allow them, accept confusion with fail/streak) was rejected.
- **`ThemeProvider` coexists with the new theme system.** Two "theme" concepts is a known smell; deleting `ThemeProvider` is out of scope.
- **`main` conflicts:** `feature/24` is in flight; none of the planned edits touch its files except possibly `state_provider.dart` (we avoid adding to it).

## Confirmed decisions

1. **First 7-day moment:** the review prompt wins; the milestone banner first appears at 30 days (existing users already prompted within 90 days get it at 7). One constant flips this.
2. **"First 7-day streak" for the review** is the **perfect-days** streak.
3. **Support sheet:** one shared timestamp across themes and backup; shown at most every 30 days (was once ever).
4. **Permanent "Support Habitt" rows** are hidden for donors and subscribers.
5. **No legacy accent migration** (D9): everyone starts on Habitt green.
6. **Brand surfaces** (paywall, Profile card artwork) stay Habitt green regardless of theme.
7. **Copy audit** of "Premium"/"Upgrade" strings (`getPremium`, `paywallUpgradeTo`, `paywallUpgradeNow`, `becomeASupporter`) is in scope for #37.
