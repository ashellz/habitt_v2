# Proposal

## Why

Habitt Plus (`add-habitt-sync` D13, task 5.9) promises new advanced stats, while today's stats stay free. The current stats say how much was done. They don't sum up a month, show which habits go together, say where a habit is heading, or show how someone recovers after a miss.

Mockups, light and dark, approved by the owner on 2026-12-23: [Habitt advanced stats](https://claude.ai/artifact/Lvq5JDxfni6r4c5k4kRuyG). Look and wording rules: [`docs/design.md`](../../../docs/design.md).

## What Changes

First Plus release:

- **Insights page**, one place behind three entry points: a Home card (only when something is new), a card on the Calendar page (always there) and a Connections section on the habit details page.
- **Connections:** pairs of habits that are completed together more, or less, often than apart. Strict rules, checked once a month, top 3 on Insights.
- **Monthly and yearly recap:** habit of the month, most done, longest streak, completed, perfect days, completion trend, what changed, connection and the days. Both use the same structure.
- **Not-enough-data states** for new users, months away, barely used months and habits that can't be compared.
- **Locked states:** without Plus, users see their real headline numbers. The rest opens the paywall on a tap.
- The locked Home card takes part in the support-ask rules, at most once a month.

Second release, last groups of this change:

- **Forecast:** a likely range for this month and the next streak milestone.
- **Bounce-back:** how quickly the user returns after a miss.

Not included: anything based on the time of day a habit was marked (people log later), notifications, sharing recaps as an image, and changes to the free stats.

## Capabilities

### New Capabilities
- `insights-surfaces`: the Insights page and its entry points, what counts as new, when cards show and hide.
- `insights-access`: what is free, what needs Plus, and how locked states behave.
- `habit-connections`: which habit pairs are compared, when a connection is shown and how it is worded.
- `habit-recaps`: monthly and yearly recaps, their numbers and their edge cases.
- `habit-forecasts`: the month forecast and streak milestone.
- `habit-bounce-back`: recovery after a miss.

### Modified Capabilities
<!-- None: openspec/specs has no main specs yet. The support-ask rules live in docs/support_asks.md, which is updated. -->

## Impact

- **Depends on** `add-habitt-sync` tasks 5.1 (the `plus` entitlement) and 5.4 (the paywall) for release. Everything can be built before that behind a flag.
- **New code:** `lib/services/insights/` (pure Dart), `lib/providers/insights_provider.dart`, `lib/pages/insights/`, `lib/widgets/insights/`.
- **Changed code:** `home_habits_view.dart`, `calendar_page.dart`, `habit_details_page.dart`, `SupportProvider` (banner yields to the card), `main.dart`, `feature_flags.dart`, all 8 ARB files.
- **Data:** nothing new in Hive, backups or Habitt Sync. Results are calculated on the device from the stored days. Only "seen", "dismissed" and "hidden" flags are saved, in local preferences.
- **Dependencies:** none.
- **Docs:** new `docs/advanced_stats.md`; update `CLAUDE.md`, `docs/support_asks.md` and the Plus feature list on the paywall.
