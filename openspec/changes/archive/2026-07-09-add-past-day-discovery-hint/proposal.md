## Why

Many users don't realize that tapping a previous day's pill on the main-page day strip lets them view and edit that day's habit progress — it's a genuinely useful capability with zero discoverability. A one-time visual hint on yesterday's pill can teach this without adding a permanent UI element or an intrusive tutorial.

## What Changes

- Add a small circular indicator dot (using `cp.error`) overlaid on yesterday's day-pill in `LastWeekProgress`, styled/positioned like the existing streak-badge pattern (top-right corner overlay).
- Add a new persisted boolean preference (`PreferencesProvider`) tracking whether the user has ever selected a non-today date, following the file's existing key/getter/setter pattern.
- Gate the "mark discovered" write in `HabitProvider.setSelectedDate` (the single chokepoint used by both the day strip and the expanded month calendar) so any path to selecting a past day dismisses the hint permanently.
- The dot only shows when: the hint hasn't been dismissed yet, and yesterday's date is on or after `dateJoined` (a valid previous day actually exists).
- Applies to all users, existing and new — the preference defaults to "not discovered" with no exemption based on account age.
- **Modify initial strip positioning**: when the hint's conditions are met and yesterday's pill would not be visible in the default at-rest viewport (this happens specifically on Mondays, where `futureFillDays` pads the strip with 6 future days and consumes all 7 visible slots), scroll the strip left by exactly one day-increment on initial load so yesterday is visible. On every other weekday yesterday is already visible at rest and no adjustment is needed.

## Capabilities

### New Capabilities
- `past-day-discovery-hint`: One-time visual hint (dot indicator) that teaches users they can tap a previous day's pill to view/edit that day, including its dismissal rule and the persisted flag backing it.

### Modified Capabilities
- `progress-strip-backfill`: The "Collapsed strip behavior preserved" requirement's "Initial position at right edge" scenario currently guarantees the strip always opens with today at the rightmost position. This gains a narrow, conditional exception: when the discovery hint is active and yesterday would otherwise be off-screen at rest, the strip opens scrolled one day-increment further left so yesterday is visible.

## Impact

- `lib/widgets/main_page/last_week_progress.dart` — render the dot on yesterday's pill; adjust `_ensureInitialScrollPosition` to account for the Monday edge case.
- `lib/providers/preferences_provider.dart` — new key/field/getter/setter for the dismissal flag.
- `lib/providers/habit_provider.dart` — `setSelectedDate` gains a side effect that marks the hint as discovered when a non-today date is selected.
- No new dependencies, no data migration (new preference simply defaults to "not discovered" for all installs, existing and new).
