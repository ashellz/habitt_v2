## Why

Habitt has no ads, no tracking and no account, and the only way to support it today is the support card buried in Profile (`GetPremiumWidget` → `PaywallPage`). ClickUp tasks 36–40 add a respectful, budgeted way to ask for support, and a set of new theme palettes that are free for everyone and double as a gentle nudge. They only make sense as one system: they share one ask budget, one "already donated" flag, one hide rule for subscribers, and the theme work feeds the one-time support sheet.

Source tasks: 36 (ask budget), 37 (main-page banner), 38 (milestone banner), 39 (theme palettes), 40 (one-time support sheet).

## What Changes

- **Ask budget (#36):** one shared, local-only budget so the user gets at most one *unprompted* ask per calendar day (main-page banner, milestone banner, review prompt). The in-app review prompt moves from "any completion, 10 completions + streak 3" to a milestone (first 7-day perfect-days streak), keeping the 90-day guard.
- **Main-page support banner (#37):** slim, dismissible banner after the habit list; dismiss schedule 30 → 45 → 90 days; "I already donated" hides it forever; hidden for subscribers; Profile supporter card gets a thank-you state and better visuals.
- **Milestone support card (#38):** a differently styled support card inside the existing perfect-streak celebration dialog at the 7- and 30-day milestones. No new popup, no new animation.
- **Theme palettes (#39):** a theme catalog layered on `ColorProvider`. Themes change only the accent role; neutrals, semantic colors, streak orange and the Habitt-green default stay fixed so every theme is still Habitt. Everyone starts on Habitt green (the colour they see now); there is no legacy accent migration.
- **One-time support sheet (#40):** shown once, the first time a user picks a new theme or opens cloud backup setup; afterwards only a small permanent "Support Habitt" row on the theme picker and backup sheet. Exempt from the ask budget.
- New `SupportProvider` (local state + hide rules) and a pure-Dart `AskBudget` (decision logic, unit-tested). One orchestrator replaces the three call sites of `maybeShowStreakCelebration`.

## Capabilities

### New Capabilities
- `support-asks`: ask budget, support banner, milestone card, one-time sheet, "already donated" flag, hide rules, review-prompt milestone.
- `app-themes`: theme catalog, accent-only theming, brand guardrails, persistence, theme picker.

### Modified Capabilities
- `perfect-streak-celebration` (change `add-perfect-streak-dialog`, not yet archived): the dialog gains an optional support card slot and the evaluator becomes one step of a streak-moment orchestrator. No change to its trigger rules.

## Impact

- **New code:** `lib/providers/support_provider.dart`, `lib/services/ask_budget.dart`, `lib/util/streak_moment.dart`, `lib/widgets/support/*`, `lib/models/app_theme.dart`, `lib/services/theme_catalog.dart`, `lib/widgets/settings/theme_picker.dart`, docs `docs/support_asks.md` and `docs/themes.md`.
- **Touched code:** `main.dart` (provider wiring), `ColorProvider` (theme-aware `_colsForDark`, `setTheme`, tint getters), `perfect_streak_celebration.dart`, `StreakCelebrationDialog`, `HabitProvider` (drop review call, keep completion counter), `FeedbackService`, `HomeHabitsView`, `GetPremiumWidget`, `AppearanceSetting`/settings page, `BackupSheet`, `consistency_calendar.dart`, `PaywallPage` (brand constants), 6 SVG usages, all 5 ARB files (bottom only).
- **Storage:** new local `SharedPreferences` keys only (see design). Nothing synced or backed up; `docs/backup_system.md` is not affected because no backup logic changes.
- **Release:** do not publish before the "release blocker" Health sync tasks are done.
