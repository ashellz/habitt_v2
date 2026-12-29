# Tasks

Build one group at a time, each on its own branch, and stop for review after each. Every group leaves the app working with `flutter analyze` and `flutter test` green, and nothing is visible to users until 7.7. Follow `docs/design.md` and the [mockups](https://claude.ai/artifact/Lvq5JDxfni6r4c5k4kRuyG); where they differ from the specs, the specs win (design D10). New strings go through the `arb-translate` skill, with "button label" in the description of button texts.

## 1. Foundation

- [x] 1.1 Add `kAdvancedStatsEnabled` (off by default, `--dart-define=ADVANCED_STATS=true`) to `lib/config/feature_flags.dart`; verify the app builds and looks unchanged with it off
- [x] 1.2 Build `InsightHistory` in `lib/services/insights/` (pure Dart, design D1): planned, completed, progress and schedule kind per habit and day, logged days; verify with unit tests for all four schedule types, any-day habits, off-schedule completions, lighter days, optional, skipped and deleted habits, and today left out
- [x] 1.3 Cover the traps with unit tests: auto-filled days are not logged days, a habit paused today keeps its earlier days, past pauses, days before creation, a changed schedule, a DST change
- [x] 1.4 Add test fixtures that build months of history (steady, away for a month, barely used, new user) in `test/fixtures/`; verify they are used by 1.2 and 1.3
- [x] 1.5 Add `InsightsStore` (design D4) with an injected clock; verify with unit tests for seen, dismissed, hidden, the 14-day limit and a clock moved ahead and back
- [x] 1.6 Add `InsightsProvider` with lazy calculation and a cache dropped when habits or past days change, wired in `main.dart` behind the flag; verify with a test that editing a past day gives new results and that nothing is calculated with the flag off
- [x] 1.7 Start `docs/advanced_stats.md` (history rules, provider, store, flag) and link it from `CLAUDE.md` with a maintenance rule

## 2. Connections: calculation

- [x] 2.1 Build the connection analyzer (pure Dart, design D2); verify with a unit test for each rule in the spec, just inside and just outside its limit, and Fisher p-values checked against known values
- [x] 2.2 Return the closest partner's shared days, the reason when there is no connection, both directions and the rates per month; verify with unit tests for each details-page state
- [x] 2.3 Add a simulation test with a fixed seed: at most 10 % of simulated users with 8 unrelated habits ever see a connection in 18 monthly checks, and a real 40-point link is found for at least 90 %; verify it finishes in under a minute
- [x] 2.4 Add a time-budget test with 5 years of data and 20 habits; verify it stays under 300 ms on the development machine, and move the work to an isolate if it doesn't
- [x] 2.5 Document the rules, the simulation numbers and the known limit in `docs/advanced_stats.md`

## 3. Recaps: calculation

- [x] 3.1 Build the month recap (design D3): availability, quiet month, habit of the month, most done, completed, perfect days, rates; verify with unit tests for every threshold and tie
- [x] 3.2 Add the longest streak inside a period with the app's own tolerance; verify it equals the streak shown elsewhere when a streak lies fully inside the period
- [x] 3.3 Add comparisons and "what changed"; verify with unit tests that first, quiet and unused months give none
- [x] 3.4 Add the year recap: unused months left out of planned days, best month, comparison with the previous year; verify with a test year with August unused
- [x] 3.5 Add the list of past recaps and previous/next with unused months skipped; verify with unit tests
- [x] 3.6 Verify in a test that pausing a habit in December leaves November's recap unchanged and that editing a November day changes it
- [x] 3.7 Document the recap rules and why numbers can differ slightly from the free charts in `docs/advanced_stats.md`

## 4. Recap screens

- [x] 4.1 Build the month recap page as in the mockup, each part hidden without data; verify with widget tests for a full month, a month without a connection and one without a habit of the month
- [x] 4.2 Build the quiet month version; verify with a widget test that no rate, change or habit of the month shows
- [x] 4.3 Build the year recap with the same widgets; verify with a widget test for a year with an unused month
- [x] 4.4 Add previous/next and the back behaviour; verify with a widget test
- [x] 4.5 Add the strings in all 8 languages; verify the longest ones fit at 320 px width and with large text
- [x] 4.6 Compare with the mockups in light and dark and with one other accent theme; verify with screenshots for the owner's review

## 5. Insights page, connection page and details section

- [x] 5.1 Build the Insights page: latest recap, connections, past recaps; verify with widget tests for order and for unused months not opening
- [x] 5.2 Add the states for the first weeks, a month away, too few days and nothing found; verify with a widget test each, and that no text promises a connection
- [x] 5.3 Build the connection page with both rates, months, the other direction and the note; verify with widget tests for a negative connection and an unused month
- [x] 5.4 Add Hide on the connection page and "Show hidden" on Insights; verify with a test that the pair leaves Insights, details and recaps, and comes back (removed again later)
- [x] 5.5 Add the Connections section to `habit_details_page.dart` between completion ratio and strength over time; verify a widget test for each of its states
- [x] 5.6 Add the strings in all 8 languages; verify the sentences read naturally with long and with English habit names
- [x] 5.7 Compare with the mockups in light and dark; verify with screenshots for the owner's review

## 6. Entry points

- [x] 6.1 Add the Calendar card with the "New" tag; verify with widget tests for new and nothing new
- [x] 6.2 Add the Home card to `HomeHabitsView` above the "Today" row, for today only, in list and plan view; verify with widget tests for order, dismiss, open and 14 days
- [x] 6.3 Hide the support banner while the Home card shows; verify with a `SupportProvider` test that its schedule is unchanged
- [ ] 6.4 Calculate connections after the first frame; verify in profile mode on a mid-range Android phone that opening Home isn't noticeably slower (built; the profile-mode check on a phone is open)
- [x] 6.5 Update `docs/support_asks.md` (banner yields to the card) and `docs/advanced_stats.md` (entry points, what counts as new)

## 7. Plus and release

Needs `add-habitt-sync` 5.1 (`plus` entitlement) and 5.4 (paywall).

- [x] 7.1 Add `hasPlus` and the locked versions of Insights, recap, details section, Calendar card and Home card; verify with widget tests that they show real headlines, never name the other habit and never hint at a connection that doesn't exist
- [ ] 7.2 Open the paywall only from a tap and unlock the page when it closes with Plus; verify with a widget test, and with a sandbox purchase on iOS and Android (built and tested with a changing entitlement; the real paywall is in since 2026-12-23; the sandbox purchases need the `plus` products)
- [x] 7.3 Limit the locked Home card (recap only, once a month, yields to the ask budget, hidden with `asksHidden`); verify with unit tests like those of the support banner
- [x] 7.4 Hide all entry points where Plus can't be bought and the user doesn't have it; verify in the web build (verified with a widget test; Home itself does not start on web, also before this change)
- [x] 7.5 Check that all current stats look and work the same without Plus; verify by comparing the Calendar and details pages before and after
- [ ] 7.6 Update `docs/support_asks.md`, `docs/advanced_stats.md`, the Plus feature list on the paywall, "What's new" and the store texts; verify the feature list names only what this release has (docs and paywall list done; "What's new" and store texts come with the Plus release)
- [ ] 7.7 Full check on an iPhone and an Android phone with real history, with and without Plus, light and dark; then turn the flag on in the version that ships Habitt Plus and tick `add-habitt-sync` 5.9

## 8. Forecast (second release)

- [x] 8.1 Build the month range and the milestone (pure Dart, design D8); verify with unit tests and a fixed-seed simulation in which at least 75 % of results fall inside the range
- [x] 8.2 Add the forecast part to Insights with its strings; verify with widget tests for shown, no eligible habit and range too wide
- [ ] 8.3 Update `docs/advanced_stats.md` and the Plus feature list (docs done; the Plus feature list comes with the paywall)

## 9. Bounce-back (second release)

- [x] 9.1 Build the calculation (pure Dart, design D9); verify with unit tests for fixed days, pauses, running misses, unused months and shares that add up to 100 %
- [x] 9.2 Add the "After a miss" part to Insights with its strings; verify with widget tests for shown, fewer than 10 misses and no slowest habit
- [ ] 9.3 Update `docs/advanced_stats.md` and the Plus feature list (docs done; the Plus feature list comes with the paywall)

## Workflow follow-up

- Archive this change after groups 8 and 9 are released.
