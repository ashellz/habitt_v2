# Design

## Context

See `proposal.md` for the motivation. What shapes the approach:

- `InsightHistory` already gives every analyzer the past days in one form. It holds whether a habit was completed, but **not how much** was logged.
- Insights save no results today, only "seen" flags. A focus is the first choice the user makes there.
- Goal suggestions have their own rules and cooldowns (`GoalCheckInAnalyzer`, `GoalCheckInStore`) and are free.
- Reminders are scheduled 7 days ahead with their final text and can't check anything when they fire.
- `add-advanced-stats` and `goal-check-in` aren't archived yet, so the specs changed here still live in those changes.

## Goals / Non-Goals

**Goals:** advice only where the data is clear; every finding leads to one action the app can carry out; no second system next to the goal check-in.

**Non-Goals:** using the time a habit was marked, moving reminders, syncing the focus, changing the lighter-day sheet, choosing any habit as a focus without a reason from the data, marking the focus habit on Home.

## Decisions

### D1. The driver is measured against the whole day, not pair by pair
For each fixed-day habit: the average share of the *other* planned habits completed on days with it, minus the same on days without it.

| Check | Value |
|---|---|
| Window | 180 days before the 1st of the month, logged days only |
| Other habits planned that day | ≥ 3 |
| Days with / without it | ≥ 15 each |
| Difference | ≥ 20 points, same direction in both halves |
| Chance | difference ≥ 3 standard errors |
| Stands out | ≥ 12 points above what the other habits' average link would give a habit done as often as this one |
| Carries | ≥ 3 habits, and at least half of those that can be compared (added 29 December 2026, see below) |

*Why not count connections:* a pair has to stand out by 20 points from the two habits' other links. A habit that lifts everything raises exactly that average and hides itself. Example: a habit done on half of the days, with six others at 90 % with it and 30 % without it. The gap is 60 points, the average of the other links about 49, so every pair is hidden.

*Why scaled to how often it is done:* a habit done on nearly all days shows a large difference from very little, so an average over plain differences hides a real driver among steady habits. The link is therefore averaged as difference × share of days with it × share without it, and scaled back to the candidate's own shares. Found while building, 1,000 users with 8 habits done 45 to 90 % of the time, 300 for the real driver (35 points):

| Average over | Good and bad days: ever a false one | Real driver named |
|---|---|---|
| Plain differences | 4.7 % | 89 % |
| **Scaled links** | **2.5 to 2.8 %** | **100 %** |

First simulation, plain differences, which set the 15 points (400 users with 8 habits, checked monthly for 18 months):

| Stands out by | Unrelated habits: ever a false one | Good and bad days: ever a false one | Real driver (30 or 40 points) named |
|---|---|---|---|
| 10 points | 0 % | 42 % | 98 to 99 % |
| **15 points** | **0 %** | **3 %** | **100 %, typically at the check on day 60** |

The simulated driver lifts all other habits equally. Real ones will be less even, so fewer than 100 % will be found.

*Changed on 29 December 2026, carried habits:* in real data the rule named a habit with 45 days, done only on days of another habit that went with far more habits over 139 days. Taking the largest difference rewards such a habit. It now has to carry habits of its own (at least 20 points, 28 shared days, 8 on each side, both halves, Fisher p ≤ 0.01), and among several the one that carries the most is named. The breadth allowed 14 instead of 15 points. 1,000 users per case, 18 monthly checks, ever named:

| Case | Before (15 points, largest difference) | Now |
|---|---|---|
| Unrelated habits: a false one | 0 % | 0 % |
| Good and bad days, 8 habits: a false one | 2.4 % | 1.4 % |
| Good and bad days, 14 habits: a false one | 2.2 % | 1.1 % |
| Good and bad days, some habits newer and rarer: a false one | 8.6 % | 6.2 % |
| A driver that lifts all: found / a wrong one | 100 / 0.3 % | 100 / 0.1 % |
| A driver that lifts half: found / a wrong one | 83 / 1.7 % | 89 / 0.6 % |
| A driver, and a rarer habit done on its days: found / a wrong one | 100 / 40 % | 100 / 3 % |
| The same, lifting half | 96 / 73 % | 99 / 19 % |

*Changed again the same day, 12 instead of 14 points:* a driver gives people something to focus on, so a few more should be found. The other rules stay. 1,000 users per case, 18 monthly checks, ever named:

| Case | 14 points | **12 points** | 10 points |
|---|---|---|---|
| Unrelated habits: a false one | 0 % | **0 %** | 0 % |
| Good and bad days, 8 habits: a false one | 1.4 % | **3.6 %** | 16.5 % |
| Good and bad days, 14 habits: a false one | 1.1 % | **4.1 %** | 18.2 % |
| Good and bad days, some habits newer and rarer: a false one | 6.2 % | **14.9 %** | 33.2 % |
| A driver that lifts half: found / a wrong one | 89 / 0.6 % | **93 / 2.7 %** | 93 / 6.9 % |

Lower isn't worth it: 10 points finds no more drivers, only more false ones. Carrying a third instead of half of the habits was tried too (400 users) and nearly doubles the false ones.

### D2. The driver never claims a cause
Even a clear driver may only mark good days. The text says "goes with", and the focus is offered as something to try. The order in which habits were marked would not settle it: people log several at once, often later. It isn't used anywhere.

### D3. Weekdays
Fisher exact test per habit and weekday against its other days, 180 days, ≥ 8 planned on that weekday, ≥ 25 points lower, lower in both halves, p ≤ 0.01 / (habits × 7). Simulated with 200 users per row:

| p | No pattern: ever a false one | 85 % / 30 % found | 80 % / 50 % found |
|---|---|---|---|
| 0.05 | 20 % | 99 % | 84 % |
| **0.01** | **3 %** | **98 %, typically day 90** | **76 %** |

### D4. Slipping needs 30 points
Simulated with 1,500 users with 8 steady habits:

| Fall | Weeks with a false slip | 80 % → 45 % found after 4 weeks |
|---|---|---|
| 20 points | 33 % | 88 % |
| 25 points | 20 % | 82 % |
| **30 points** | **5 %** | **64 %** |

A page that calls a steady habit slipping every third week loses trust quickly, so 30. The cost: milder falls appear later or not at all. The recap's "What changed" (10 points) stays as it is: it describes, it doesn't advise.

Driver and weekday are checked monthly like connections, because every check is another chance to be wrong. Going well and slipping are checked weekly.

### D5. Focus
A focus is suggested only where there is no direct fix. Candidates, first match wins, "Not now" for that habit and reason skipped for 4 weeks:

| Reason | Condition |
|---|---|
| Driver | done on < 85 % of its days in the last 28, without an open goal suggestion |
| Slipping | D4, without an open goal suggestion and without a weekday to take off |

Everything else has its own button where it is shown:

| Finding | Button |
|---|---|
| Slipping with a goal suggestion | Not now / Lower |
| Weekday (D3) | Saturdays off |
| Comes back late (`missed-habit-nudge`) | the switch "Remind me after a miss" |

*Changed on 29 December 2026, more ideas:* a focus helps people keep going, so there should nearly always be one to pick. After the driver and what slips come milder falls (20 to 30 points) and habits done on 10 to 60 % of their days. "Other ideas" next to the suggestion lists up to 5 of them, with the numbers as the reason. A fall of 20 points comes up by chance in a third of all weeks (D4), so it is never called slipping, never shown on Home and only offered where the user looks for something to work on. Below 10 % a habit was given up rather than neglected.

*Together with the goal check-in:* "Other ideas" only offers a focus, also for a habit with an open goal suggestion; the week's own suggestion still leaves such a habit out. Goals have their place on the Insights page, all under "Goals to adjust" on the weekly sheet's own card, also after "Not now", so a skipped check-in is never lost. After a goal change the habit isn't offered as a focus for 14 days. While a habit is the focus its goal rests: a new goal halfway would make the two weeks impossible to compare. The evening offer for a lighter day stays.

The suggestion only shows on the Insights page, never on the result page.

- 14 days from the day it is picked. Baseline: the 28 days before. Under 10 logged days in the baseline: the result shows the two weeks without a comparison.
- "Moved up" or "fell" from half a day a week, or 5 points for the others; below that it is about the same.
- Partly done days are shown in orange and don't count as done.
- Two weeks rather than one: a daily habit has only 7 days in a week, too few to tell a change from luck.
- Results are shown as they are, good or bad. Some rise by themselves after a bad stretch, which is why the wording names no cause.
- Results are saved as numbers when the focus ends, so a deleted habit doesn't change them. The running focus is calculated live.

*Alternative:* a new focus every week. Rejected: no time to see a result, and it feels like homework.

### D6. State
`InsightsStore` (SharedPreferences) gets: the running focus (habit, reason, start day), the last 12 results, "Not now" dates, the ignored-suggestions counter and the nudge switches.

Syncing it is a proposal of its own, because it needs a new kind of record in the backup format and in Habitt Sync, with merge rules. **It has to be done before part 3 is released:** an answer given on one phone must not be asked for again on another.

To make that step small, everything the user decides is saved with the time it was decided, in one place, and identified by habit and reason, never by a local counter. The sync proposal covers at least:
- the running focus, its results, "Not now" and the nudge switches;
- which focus suggestions and results were already seen;
- the goal check-in's cooldowns and last-shown date, which are also kept per device today, so "Not now" there can come back on a second phone.

### D7. Nudge through existing reminders
When reminders are scheduled, the next planned day gets the nudge text **if the current day is still open and the planned day before was done**, or if the last planned day was a first miss. Completing the habit reschedules it with the usual text. So it also works when the app isn't opened.

- **The habit's schedule decides, not the calendar.** "Miss" and "next day" are planned days: a Monday to Friday habit missed on Friday gets the nudge on Monday. The text says "yesterday" only when the missed planned day was the day before the nudge, otherwise "last time". Any-day habits (3 times a week) have no missed day, so they get no nudge.
- First reminder of the day only. Alarms keep their title.
- Without a reminder: one notification at 12:00 (morning), 16:00 (afternoon) or 18:00 (evening and any time), by the habit's time of day. Fixed ids, refreshed where the goal check-in's are, for the next 7 days so that it also comes for habits that aren't planned every day.
- Switching off, losing Plus and editing a past day reschedule.

### D8. Goal suggestions: one source
`GoalCheckInFlow.weeklyItems` and its actions move out of the flow into a small service that the sheet and Insights share. Cooldowns stay in `GoalCheckInStore`, which already makes an answer count in both places. `markShown` is only called by the sheet.

### D9. Recap
- **Streak:** the running streak is worked out over the whole history up to the period's end; the maximum is taken over the days inside the period. Later days never change an old recap.
- **Totals:** `InsightRecord` gets the logged amount, seconds and unit. Tapping complete fills in the goal, so such days count with the goal. Health sleep and time-of-day habits are left out: their amount holds minutes, not a count.
- **Order of totals:** amounts and times mixed, in the app's habit order, because units can't be ranked.

### D10. Goal check-in sheet
Same behaviour, new look built from the Insights parts (`InsightBox`, `InsightCircle`, `NamedSentence`), so advice looks the same everywhere. The marks for met, partial and missed become 14 bars as high as what was logged, with a dashed line for the current goal and a solid one for the suggested. Today's animations move to this chart: Apply fades the old line and value out to the left, the new value pops, a small tag says Lowered or Raised, the bars take the colours they have under the new goal, with the same haptics; Undo plays it backwards. The lighter-day sheet stays as it is.

### D11. Settled while building
- Time away is 3 or more empty days in a row and is left out; a single empty day counts as missed.
- With fewer than 4 fixed-day habits there can be no driver, so the page doesn't wait for one.
- A finished focus hides the same habit and reason for 4 weeks, like "Not now". A running one can be stopped.
- The switch "Remind me after a miss" also shows, in a section of its own, for habits that aren't slipping.
- A custom-interval habit that shows until it is done is planned on the carried days for the nudge.
- A completion from a notification with the app closed takes back pending nudges.

The mockups of all screens were approved on 28 December 2026: https://claude.ai/artifact/16DxNLwtCzbMeeTWXTTQzP

## Risks / Trade-offs

- [New users see little for two months] → goal suggestions, going well and the first recap come earlier; the page says what comes next and when.
- [Most weeks nothing needs work] → said as good news, never filled with weak advice.
- [Too many voices: weekly sheet, evening sheet, Home card, nudge] → one Home card at a time, suggestions stop on Home after two ignored ones, the nudge reuses the reminder.
- [A driver sounds like a promise] → D2, checked in all 8 languages.
- [Results may disappoint] → neutral wording, and the next idea follows on the page.
- [Taking a day off could look like giving up] → offered with the numbers, confirmed, undoable.

## Migration Plan

1. Three releases in the order of the tasks: recap, answers, focus with nudge. The goal check-in sheet can ship with any of them after the mockups. The third waits for the sync proposal.
2. Each part is hidden by `kAdvancedStatsEnabled` like the rest; the focus and the nudge get their own `kWeeklyFocusEnabled`, off until sync is in.

Rollback: turn the flag off. Saved focuses are ignored; reminders get their usual text at the next daily schedule.
