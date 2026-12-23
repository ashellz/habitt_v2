# Design

## Context

See `proposal.md` for the motivation. What shapes the approach:

- History is the Hive box `days`: one `Day` per date with copies of the habits as they were. A schedule is read from that day's copy, a pause from the live habit (`pausedRanges`).
- **Days the app wasn't opened are filled in with every habit not done.** An unused month is stored as a month of misses. `Day.isAutoCreated` can't tell them apart: it is local, never synced, and lost on backup.
- **"Any day" habits** (N times a week or month, no fixed days) count as planned on a past day only if they were done or were in the last days still needed. Their planned days are therefore biased.
- `HabitProvider._appearedOnPastDay` returns false for every past day while a habit is paused **now**. Used as is, pausing a habit in December would rewrite November's recap.
- Paid access is the RevenueCat entitlement `plus` (`add-habitt-sync` 5.1). The paywall never shows by itself after onboarding (D13).
- The support banner sits below the habit list and obeys the ask budget (`docs/support_asks.md`).

## Goals / Non-Goals

**Goals:** the same result on every device from the same data; numbers that don't change by themselves; no claim the data doesn't support; pure, tested calculations; no stutter on Home.

**Non-Goals:** explaining why habits go together, advice, using the time of a completion, storing results, syncing seen flags.

## Decisions

### D1. One history layer that everything reads
`InsightHistory` (pure Dart, `lib/services/insights/`) turns days and live habits into plain records, per habit and day: planned, completed, has progress, fixed or any-day schedule, optional; and per day: anything logged. Recaps, connections, forecasts and bounce-back read only this.

- **Logged day** = at least one habit has progress. "Unused" always means no logged days, never missing `Day` entries.
- **Planned** = scheduled by that day's copy, on or after creation, and not paused **on that day**. A habit paused today keeps its earlier history. This differs on purpose from `_appearedOnPastDay`.
- Off-schedule completions count as completed, never as planned.
- Deleted habits are left out, like in all other stats. Old `skipped` days are neither planned nor completed.
- A lighter day that reached its goal is completed. Partial progress is not.
- Today is never included.

*Alternative:* reuse `habitsCountingForDay`. Rejected because of the pause problem above and because it mixes planned with off-schedule.

### D2. Connections: rule
For habits A and B over the 180 days that end on the last day of the last finished month, counting only logged days on which both were planned:

| Check | Value |
|---|---|
| Shared planned days | ≥ 28 |
| Days with A and days without A | ≥ 8 each |
| Gap in B's completion rate | ≥ 20 points |
| Both halves of the period | gap in the same direction |
| Chance | two-sided Fisher exact p ≤ 0.01 / number of compared pairs |
| Stands out | gap at least 20 points beyond the average gap of A and B with all other habits, same direction |

- Only fixed schedules are compared. Any-day habits get their own message.
- Both directions are tested. A pair appears once, in the direction with the larger gap; the detail page shows the other.
- Ranked by size of gap, ties by more shared days. Top 3 on Insights, up to 3 for a habit on its details page.
- Negative connections are included and worded the same way.

**Why not the first idea** (28 days in 90, 8/8, 20 points in both halves). Simulated with 8 unrelated habits, 63 % of users would see a false connection.

**Why monthly and p ≤ 0.01.** Every repeated check is another chance to be wrong. Simulated over 18 months, 300 users, 8 habits:

| Checked | p | Ever a false one | Typical real one (40 points) first shown | Strong one (50 points) |
|---|---|---|---|---|
| weekly | 0.05 | 43 % | day 79 | day 58 |
| monthly | 0.05 | 33 % | day 90 | day 60 |
| weekly | 0.01 | 15 % | day 100 | day 72 |
| **monthly** | **0.01** | **6 %** | **day 120** | **day 90** |

The app's own test repeats the chosen row with 1,000 users and gets 8 %.

Monthly also needs no stored state, gives the same answer on every device, and means the recap and Insights always agree. Cost: connections take months to appear, so the copy must not promise one after four weeks.

**Known limit:** if someone has pronounced good and bad days overall, habits really do move together without one helping the other. The "stands out" check removes only part of this. The wording therefore never claims a cause.

### D3. Recaps are calculated, never stored
A recap is a pure function of the history and a month or year. Editing a past day updates it. Nothing new to back up, sync or migrate.

| Rule | Month | Year |
|---|---|---|
| Available | from the 1st of the next month | from 1 January of the next year |
| No recap | 0 logged days | under 30 logged days |
| Quiet: no ranking, no comparison | under 10 logged days | not used |
| Compared with the one before | both have ≥ 10 logged days | both have ≥ 60 logged days |
| Planned times to be habit of the month / year | ≥ 8 | ≥ 30 |

- In January the yearly recap comes first, December's is in the list.
- **Months without any logged day are left out of a year's planned days** and shown as empty.
- **Habit of the month** score = completion rate + half of the improvement on the previous period (0 when it fell or can't be compared). It needs a completion rate of at least 50 %. Ties: more completions, then habit order. On rate alone it would nearly always be the same as "most done". Optional habits can't win.
- Eight planned times instead of the first idea of 14: a Monday, Wednesday, Friday habit has only 12 to 14 a month.
- Any-day habits use their target: completions capped at the target, over the target. Weekly targets count the weeks that end in the period.
- **Longest streak** is the best single-habit streak inside the period, with the app's own rule (two misses in a row are forgiven), so it matches the streaks shown elsewhere.
- **What changed:** habits whose rate moved by 10 points or more, at least 8 planned times in both months (30 in both years), three largest. An overall change under 5 points is "about the same".
- Overall completion uses required habits only, like the free chart.

### D4. State and provider
`InsightsProvider` (proxy on `HabitProvider`) calculates lazily and caches in memory, dropped when habits or past days change. Home needs only cheap answers (is there a recap, was it seen). Connections are worked out after the first frame.

`InsightsStore` (SharedPreferences) holds: last recap seen or dismissed, connection pairs seen, hidden pairs, first day a card was shown. Local only, like the support flags; a second device may show a card again.

### D5. Entry points
- **Home card** above the "Today" row, in both list and plan view, for today only. Order: recap, then new connection, one at a time. It goes away when opened, dismissed, or 14 days after it first showed.
- It pushes the habits down by about 90 px, so it exists only for something new. While it shows, the support banner stays hidden.
- **Calendar card** under the page title, always there, with a "New" tag while something is unseen.
- **Details section** between completion ratio and strength over time.
- Opening Insights marks everything as seen.

### D6. Access
One getter, `hasPlus`, backed by the `plus` entitlement. Calculation always runs; only the display differs, so locked screens show real headlines. The locked Home card is an ambient ask: it never claims the daily budget, yields to it, respects "I already donated", and shows for a recap only, at most once a month. Where Plus can't be bought, all locked surfaces are hidden.

*Alternative:* blurred previews. Rejected: they show invented numbers or leak the real ones.

### D7. Flag
`kAdvancedStatsEnabled` in `feature_flags.dart`, off by default until Plus ships. With it off nothing is calculated or shown.

### D8. Forecast
For fixed schedules, from the last 56 days: needs 28 planned days. Range = completions so far this month + the middle 80 % of a beta-binomial over the remaining planned days, which is wider when there is less data. Shown for the last habit of the month, otherwise the most completed eligible habit. Hidden when the range spans more than half of the month's planned days.

Milestone: 7, 14, 30, 60, 100, 200, 365, then every 365. Shown for the habit that can reach its next one soonest, within 31 days, if it is completed on every planned day. Worded "could reach".

### D9. Bounce-back
Over the last 180 days, months without logged days left out. A **miss** starts with a planned day not completed after a completed one and ends at the next completion. Counted in planned days, not calendar days, so a Monday, Wednesday, Friday habit isn't slow by definition. The mockup's "next day" becomes "next time". Needs 10 finished misses; the slowest habit is named only with 5 of its own and an average at least one planned day above the overall one. A pause ends a miss without counting it. A miss still running counts as "3 or more" once it has three planned days.

### D10. Mockup numbers are examples
Where a mockup and a spec differ, the spec wins. Known differences: "next time" (D9), the streak rule (D3), and the first-weeks text, which must not promise a connection.

## Risks / Trade-offs

- [Most users see no connection for months] → honest progress and "nothing stands out yet" states; the recap carries the first release.
- [A discouraging negative connection] → neutral wording, no red, and Hide on the detail page.
- [A recap differs slightly from the free chart after a pause] → intended (D1), covered by a test and documented.
- [Long histories slow Home] → lazy, cached, a time budget checked in a test with 5 years of data.
- [Editing an old day changes a recap or connection] → accepted; the numbers stay true.
- [Sentences built around users' habit names read oddly in some languages] → names stay unchanged and separate, no verbs made from them; checked in all 8 languages.

## Migration Plan

1. Build groups 1 to 7 behind `kAdvancedStatsEnabled`, one at a time.
2. Turn it on in the version that ships Habitt Plus, after `add-habitt-sync` 5.1 and 5.4.
3. Release groups 8 and 9 (forecast, bounce-back) in a later version.

Rollback: turn the flag off. No data to clean up; the local flags are harmless.
