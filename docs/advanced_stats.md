# Habitt v2 — Advanced Stats (Insights)

Part of Habitt Plus: habit connections, monthly and yearly recaps, a forecast and
how quickly the user is back after a miss. The stats that existed before stay free.
Specs: [`openspec/changes/add-advanced-stats`](../openspec/changes/add-advanced-stats).

Everything is **calculated on the device from the stored days, every time**. No result
is saved, synced or backed up, so editing an old day simply gives new numbers.

## Trying it

| Build option | What it does |
|---|---|
| `--dart-define=ADVANCED_STATS=false` | Turns the feature off (`kAdvancedStatsEnabled`). On by default |
| `--dart-define=PREVIEW_PLUS=true` | Shows the Plus version without a subscription. Ignored in release builds |

With the flag off nothing is registered, calculated or shown.

## Where things are

| File | Purpose |
|---|---|
| `lib/services/insights/insight_history.dart` | The past days in one form that everything below reads |
| `lib/services/insights/insight_connections.dart` | Which habits go together |
| `lib/services/insights/insight_recap.dart` | Month and year recaps, the past recaps list |
| `lib/services/insights/insight_forecast.dart` | Month range and next streak milestone |
| `lib/services/insights/insight_bounce_back.dart` | Coming back after a miss |
| `lib/services/insights/insights_store.dart` | Seen, dismissed and hidden flags (SharedPreferences) |
| `lib/providers/insights_provider.dart` | Lazy results, cache, what is new, access |
| `lib/pages/insights/`, `lib/widgets/insights/` | Screens |

The analyzers are pure Dart without a clock or storage, tested in
`test/services/insights/`.

## Reading the history

- **Logged day:** at least one habit has progress. Days the app fills in by itself are
  stored with nothing done, so "a stored day" never means "a used day".
  `Day.isAutoCreated` can't be used: it is local and gets lost in a backup.
- **Planned:** scheduled by that day's own copy, on or after the day the habit was
  created, and not paused **on that day**. Pausing a habit today leaves its past alone.
  The streak code treats a habit that is paused now as never planned, so a recap can
  differ slightly from it.
- A completion on a day that wasn't planned counts as completed, never as planned.
- Deleted habits are left out (but a day they were used on is a logged day). Old
  `skipped` days are neither planned nor completed. A reached lighter goal is completed.
- **Today is never included.**
- **Any-day habits** (N times a week or month, no fixed days) have no comparable days.
  Recaps use their target, everything else leaves them out.

`InsightsProvider` builds the history when a screen asks, and drops it when a past day
is written (`daysBox.watch`), when a habit's schedule, pause, name or the like changes,
and at midnight. Writes to today are ignored.

## Connections

For two fixed-day habits, over the 180 days before the 1st of this month, counting only
logged days on which both were planned:

| Check | Value |
|---|---|
| Shared planned days | ≥ 28 |
| Days with and days without the first habit | ≥ 8 each |
| Gap in how often the second is done | ≥ 20 points |
| Both halves of the period | same direction |
| Chance | Fisher exact, two-sided, p ≤ 0.01 / number of compared pairs |
| Stands out | ≥ 20 points beyond the average gap the two have with the other habits |

A pair shows once, in the direction with the larger gap. Insights shows the top 3.

**Why so strict.** Simulated users with 8 unrelated habits, checked monthly for 18
months: about 8 % ever see a connection that isn't there (1,000 users, the test fails
above 10 %). A real 40-point link is found for 99 %, typically after 4 months. The first
idea (28 days in 90, 20 points) would have shown a false one to 63 %.

**Known limit.** If someone has strong good and bad days overall, their habits really do
move together and some of it gets through. The text therefore says what happens on the
same days and never that one habit causes the other. Keep it that way in every language.

## Recaps

Available from the first day after the period.

| Rule | Month | Year |
|---|---|---|
| No recap | 0 logged days | under 30 |
| Quiet: only most done, completed and the days | under 10 | – |
| Compared with the period before | both ≥ 10 | both ≥ 60 |
| Planned times to be habit of the month / year | ≥ 8 | ≥ 30 |

- **Habit of the month:** completion rate plus half of the improvement on the month
  before, at least 50 %, not optional. Ties: more completions, then habit order.
- **What changed:** 10 points or more, up to three. Under 5 points overall is "about the
  same".
- **Any-day habits:** completions up to the target, out of the target. A week belongs to
  the month it ends in, and only whole weeks the habit was active count.
- **Months without a logged day** are left out of a year's planned days and shown empty.
- **Longest streak** is the best of one habit inside the period, with the app's rule (two
  misses in a row are forgiven).
- In January the yearly recap comes first; December's is in the list.

## Forecast

Fixed-day habits with 28 planned days in the last 56. The range is what is done plus the
middle 80 % of a beta-binomial for the days left, so it gets wider with less data. It is
hidden when it spans more than half of the month. For the last habit of the month, else
the most completed one. The streak milestone (7, 14, 30, 60, 100, 200, 365, then yearly)
is the soonest within 31 days.

The section shows one number, `likely` (the expected value, kept inside the range), and one
dot for each planned day: done, likely, the rest. "If you keep going like the last 8 weeks"
appears once there are 56 days of history.

## After a miss

Over 180 days, counted in **planned** days, so three fixed days a week isn't slow by
definition. A pause or an unused month ends a miss without counting it. A miss that is
still running counts from the third planned day. Needs 10 misses; the slowest habit is
named from 5 of its own, if it takes at least one planned day longer than average.

## Where it shows

| Place | Widget | What it does |
|---|---|---|
| Home, above the date row, today only, list and plan view | `InsightsHomeCard` | One new thing: the recap first, then a connection. A flat card with a chevron; pressing it opens it. The support banner waits meanwhile |
| Calendar, under the title | `InsightsCalendarCard` | Two flat cards with a chevron: the latest recap, which opens the recap itself, and an **Insights** row under it, which opens Insights. "New" on the recap while it is unseen, on the row while a connection is. The recap card shows its habit of the month in its emoji's colours (`HabitRecapCard`), or how much was completed without one or without Plus. Without Plus it is blue to green, the user's habit emojis take turns and there is no tag. Without a recap yet, one card says when the first comes and opens Insights |
| Habit details, before Strength over time | `ConnectionsSection` | The habit's connections, or why there are none |
| Insights | `InsightsPage` | Latest recap, connections (3), forecast, after a miss, past recaps (12, the rest on a tap) |

`InsightsProvider` is only registered with the flag on. The entry points read it as
`InsightsProvider?` and take no room without it, so they need no flag check.

**First weeks.** The date of the first recap, and the shared planned days so far out of 28,
counted up to yesterday (`sharedDays`). Connections themselves wait for the 1st of the
month, so once there are 28 the note gives that date instead.

**What is new.** The latest recap until it or Insights was opened, and each shown connection
until it or Insights was opened. The Home card has no dismiss button: it also ends 14 calendar days
after it first showed. Recap and connections are worked out after Home's first frame
(`warmUp`), never before it.

**Changes.** After a past day or a habit changes, results are dropped once it has been quiet
for 400 ms (`settleTime`), so a big sync doesn't calculate them again for every day.

## Access

Habitt Plus is open to **every supporter** for now: `BillingService.plus` is true with any
active RevenueCat entitlement, the ones `hasPro` goes by. The "I already donated" switch
does not unlock it. `InsightsProvider` listens, so an open page unlocks when the paywall
closes, and `BillingService` hears about restores and renewals from RevenueCat. The paywall
is still the support page; the plan is to turn it into a real paywall later, so the locked
screens say "Supporters" and "Support".

Without Plus: the real recap headline (completed and percent), the number of connections if
there are any, and what Plus adds. Never the other habit's name, and never a hint at a
result that isn't there. On the recap page, blurred bars stand where the results would be,
and the list under them names only what this recap has.

Shuffling emojis (`recapTeaser`, `partnerTeaser`, `linkTeaser`) are the user's own habits.
They must never start on the answer, because with reduced motion only the first one shows:
the habit of the month and the habits that are really connected come last. With only two
habits that can't be avoided.

The Home card then only announces recaps and follows the
support-ask rules. Where Plus can't be bought (not iOS or Android) and the user doesn't have
it, nothing shows.

## Hiding a connection

**Hide connection** at the bottom of its page takes the pair out of everything: Insights,
habit details, recaps, the Home card and the counts. Habits and logged days don't change.
**Show hidden** in the Connections section of Insights brings all of them back.

## Local state

SharedPreferences on this device only, not synced and not in backups:

| Key | Holds |
|---|---|
| `insights_recap_seen` | latest recap opened |
| `insights_connections_seen` | connections seen |
| `insights_cards_closed` | Home cards opened (or dismissed, while the card had an X) |
| `insights_card_first_shown` | when each Home card first showed |
| `insights_hidden_pairs` | connections hidden with Hide connection |
