# Habitt v2 — Advanced Stats (Insights)

Part of Habitt Plus: what goes well and what slips, the habit that goes with better days, one
focus for two weeks, habit connections, monthly and yearly recaps and a forecast. Every
finding comes with one thing the app can do about it. The stats that existed before stay free.
Specs: [`add-advanced-stats`](../openspec/changes/add-advanced-stats),
[`insights-weekly-focus`](../openspec/changes/insights-weekly-focus).

Everything is **calculated on the device from the stored days, every time**, so editing an
old day simply gives new numbers. Only the user's own choices (focus, its results, switches,
"Not now") are saved, on this device.

## Trying it

| Build option | What it does |
|---|---|
| `--dart-define=ADVANCED_STATS=false` | Turns the feature off (`kAdvancedStatsEnabled`). On by default |
| `--dart-define=WEEKLY_FOCUS=false` | Turns off the focus and the reminder after a miss (`kWeeklyFocusEnabled`). On by default |
| `--dart-define=PREVIEW_PLUS=true` | Shows the Plus version without a subscription. Ignored in release builds |

With the flag off nothing is registered, calculated or shown.

## Where things are

| File | Purpose |
|---|---|
| `lib/services/insights/insight_history.dart` | The past days in one form that everything below reads |
| `lib/services/insights/insight_connections.dart` | Which habits go together |
| `lib/services/insights/insight_recap.dart` | Month and year recaps, the past recaps list |
| `lib/services/insights/insight_forecast.dart` | Month range and next streak milestone |
| `lib/services/insights/insight_driver.dart` | The habit that goes with better days |
| `lib/services/insights/insight_trends.dart` | Going well, slipping, the weak weekday |
| `lib/services/insights/insight_focus.dart` | Focus: suggestion, numbers, result |
| `lib/services/insights/insight_bounce_back.dart` | How often a miss becomes a long break |
| `lib/services/miss_nudge.dart`, `miss_nudges.dart` | When the reminder after a miss comes; its notifications |
| `lib/services/goal_suggestions.dart` | Goal suggestions, shared with the goal check-in |
| `lib/services/insights/insights_store.dart` | Seen flags, focus, results, switches (SharedPreferences) |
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
  before, at least 50 %, not always optional (optional on some weekdays is fine). Ties: more completions, then habit order.
- **What changed:** 10 points or more, up to three. Under 5 points overall is "about the
  same".
- **Any-day habits:** completions up to the target, out of the target. A week belongs to
  the month it ends in, and only whole weeks the habit was active count.
- **Months without a logged day** are left out of a year's planned days and shown empty.
- **Longest streak** is the longest one that was running in the period, counted from its real
  start with the app's rule (two misses in a row are forgiven). One that hasn't ended says
  "still going". Later days never change an old recap.
- **What it adds up to:** amounts and times per habit in the app's habit order, next to the
  period before when the unit is the same. Sleep and time-of-day habits are left out.
- **What you did most** (year only): the five habits with the most completions.
- **Best weekday** (year only): at least 8 of each weekday, and 5 points above the average
  of all days, else it isn't shown.
- In January the yearly recap comes first; December's is in the list.

### The story of a year

The first time a yearly recap is opened (`openRecap`), it plays as a short film
(`YearStoryPage`) before its page. After that it opens the page, where **Play** shows it
again. It opens with the login page's glow (`BloomRoute`) and fades into the page.

What happened is free, what it says about the user is part of Plus:

| Scene | Shows | With Plus | Without |
|---|---|---|---|
| Opening | the year, one digit up and one down, and the habits | yes | yes |
| Completed | how many habits were completed, and about how many a day. "+6" in the last circle when more than 15 habits | yes | yes |
| Days | logged days, perfect days, every day as a square in its month | yes | yes |
| Most | the three habits done most, with two or more | yes | – |
| Streak | the longest streak, from 7 days | yes | yes |
| Perfect days | the longest perfect day streak, from 3 days | yes | yes |
| Habit of the year | emojis run through and stop at it, and its share next to the year before when that was lower | yes | – |
| The question | the same, but it stops at "?": **Get Plus to find out** | – | if there is a habit of the year |
| What waits | what else there is, only what this user really gets: **Unlock with Plus** | – | if there is something |
| End | the year again, and **See recap** | yes | yes |

- The two scenes that offer Plus never move on by themselves and always have **Next**. They
  never name a habit as the answer, show a number that is hidden or take its colours. Closing
  the paywall leaves the story where it was.
- **After buying there** the glow opens again and only what was missing plays
  (`YearStoryPage(reveal: true)`): the habit, what was done most, the end. The sign-in offer
  for other devices waits until the story is over (`onOffer` of `openPaywall`).
- **Getting Plus elsewhere:** if the story was watched without Plus, the year's card says
  "Your full 2026 is ready" (`InsightsProvider.revealReady`), on Home too while it is the
  latest recap. Opening it plays the same part once. Unlocking on the yearly page plays it
  right away.
- **Longest perfect day streak** (`PerfectRun`): the rule of the app's streak, two misses in a
  row are forgiven but not counted, with the same idea of a perfect day as "Perfect days".
  Like the longest streak it is one that was running in the year, counted from its real
  start, with the years in its dates when that was earlier. Drawn
  like the streak calendar (`orange300` on `orange100`); the days shrink until they fit and
  lose their tick below 23 px.
- **Sound** (`StorySounds`, `assets/sound/story/`) is off until the speaker is tapped, and off
  again the next time. Each effect belongs to a vibration (`StoryCue`). It mixes with other
  audio and follows the silent switch. `music.m4a` loops under it
  (`StorySounds.music`): it fades out while the story is held, the app is away or the paywall
  is open, and with the page. All of it was generated for Habitt, so there is no licence to
  credit.
- It plays by itself. **Next** or a tap goes on, a tap on the left third goes back, holding
  pauses and the cross skips to the page. It waits while the app is in the background.
- With reduced motion every scene stands still, nothing vibrates, there is no speaker, and it waits for
  **Next**. With a screen reader it waits for **Next** too.
- Each scene lists its vibrations next to its timing (`StoryCue`): a few that grow with the
  glow, one for each digit, ticks while something counts up, a strong one for the habit of
  the year.
- Scenes are drawn on a fixed 390 x 584 canvas and scaled to the screen. The code is in
  `lib/widgets/insights/year_recap/`.

## Forecast

Fixed-day habits with 28 planned days in the last 56. The range is what is done plus the
middle 80 % of a beta-binomial for the days left, so it gets wider with less data. It is
hidden when it spans more than half of the month. For the last habit of the month, else
the most completed one. The streak milestone (7, 14, 30, 60, 100, 200, 365, then yearly)
is the soonest within 31 days.

The section shows one number, `likely` (the expected value, kept inside the range), and one
dot for each planned day: done, likely, the rest. "If you keep going like the last 8 weeks"
appears once there are 56 days of history.

## Driver ("What drives your days")

One habit that goes with clearly better days. For each fixed-day habit: the average share
of the **other** planned habits completed on logged days with it, minus days without it,
over the 180 days before the 1st of the month.

| Check | Value |
|---|---|
| Other habits planned that day | ≥ 3 (so at least 4 fixed-day habits; below that the note about waiting is hidden) |
| Days with / without | ≥ 15 each |
| Difference | ≥ 20 points, same direction in both halves, ≥ 3 standard errors |
| Stands out | ≥ 12 points above what the other habits' average link would give |
| Carries | ≥ 3 habits, and at least half of those that can be compared with it |

The average link is scaled by how often each habit is done; otherwise a real driver hides
among steady habits.

**Carried** is a habit done at least 20 points more often on days with the driver: ≥ 28
shared days, ≥ 8 on each side, more often in both halves, Fisher p ≤ 0.01. Unlike a
connection it doesn't have to stand out from the driver's other links, because a driver
lifts all of them. If several habits pass, the one that carries the most is named, then the
one with the larger difference. A newer or rarer habit that is mostly done on the real
driver's days borrows its difference, but not its habits.

Simulated: 42 of 1,000 users with good and bad days ever see a false one, none with
unrelated habits, and 300 of 300 real ones (35 points) are found. The reasons and tables are in
[`design.md`](../openspec/changes/insights-weekly-focus/design.md) D1.

The card on Insights shows the emojis and number of the carried habits. The page lists only those, largest difference first. Connections with them
aren't listed again under Connections; any other connection of the driver is. The text says "goes with", never that it
is the cause, in every language. The order or time in which habits were marked is never
used: people log several at once.

## Going well, slipping, weekdays

Checked weekly, up to the last Sunday: the last 4 weeks against the 4 before.

- **Slipping:** 30 points lower. With 20 points a third of all weeks had a false one, with
  30 it is 5 %. At most what is clear; milder falls stay out.
- **Going well:** 30 points higher, or done on at least 85 % of the planned days. Up to 3 each.
- **Time away:** 3 or more days in a row without anything logged are left out. A single
  empty day counts as missed.
- Needs 56 days since the start, 10 logged days in each half and 8 planned days per habit.
- **Goals to adjust** (`GoalsSection`): every goal suggestion, on the same card as in the weekly
  check-in. One the user kept as it is ("Keep 20m") stays, with only the button that takes it
  ([goal_check_in.md](goal_check_in.md)).

**Weekday:** for each habit the weekday on which it is done at least 25 points less often, over 180
days, ≥ 8 planned on it, lower in both halves, Fisher p ≤ 0.01 / (habits × 7), checked
monthly. Daily and weekly habits get two buttons, each with a confirmation and an undo while
the page is open: **Make optional** (`makeDayOptional`: still planned, but a day can be perfect
without it) first, **Take off** (`takeDayOff`: out of the schedule) second. A habit that is
always optional only gets "Take off". Past days keep their result.

- A day already made optional is never the pattern, like one taken off.

- **Any weekday**, compared with all the habit's other days together. When all days, or most of
  them, are equally weak, none stands out and nothing shows: that is for a goal or a focus.
- **Of several, the weakest.** When that is a Saturday or Sunday and the other one passes the
  same rules, both are one pattern, "Your weekends", compared with the days from Monday to
  Friday (`WeekdayPattern.isWeekend`) and taken off together.
- **Insights** shows the clearest of all habits (`TrendAnalyzer.strongest`), the **habit's
  details** its own (`HabitWeekdaySection`, only with Plus). The chance limit already counts
  all habits, so showing each one names no more false ones: 4 % of simulated users ever see one.
- A day taken off or made optional on one page keeps its undo while another page with the offer opens on top.

## Focus (`kWeeklyFocusEnabled`)

One habit for 14 days. **On by default** (`--dart-define=WEEKLY_FOCUS=false` turns it off,
together with the reminder after a miss). Its state syncs, so an answer given on one phone
is not asked for again on another.

- **Suggested**, first match: the driver, if done on under 85 % of its last 28 days; then a
  slipping habit, then one that fell by 20 to 30 points (`TrendReport.easing`), then one done
  on 10 to 60 % of its days, the rarest first (`TrendReport.low`). None with an open goal
  suggestion or one just applied, and, but for the driver, none with a weekday to take off.
  "Not now" and a finished focus hide that habit and reason for 4 weeks; the last two kinds
  also stay away after any other "Not now" for the habit. The page only says that nothing
  needs work when there is no idea at all, turned down ones included.
- **Other ideas** (`FocusIdeasPage`): all of these, up to 5, to pick from, also those with a
  goal suggestion or a weekday to take off. Only a habit whose goal was just changed stays out.
  Grouped by why, so the titles are enough to find one: what drives your days, falling the
  most (30 points or more, `FocusSuggestion.fellFar`), falling a little, often missed. A row
  has numbers instead of a sentence, "79% → 14%" with a bar whose pale part is what was lost;
  screen readers get the sentence.
- **Changing over:** `AdviceBlock` holds the focus and the driver and fades from one state to
  the next. Picked on another page, the focus starts once that page is gone (`leaveAndFocus`),
  so it is seen. **Stop** asks first, since the two weeks then have no result.
- **The driver comes first.** As the week's idea it is one card, "What drives your days", with
  the habits it carries and the button that starts it, without numbers: those are on its
  page. Otherwise `DriverSection` follows the
  focus section, or opens the page while there is nothing to start, run or finish. From 85 % a
  focus would change little, so then a slipping habit comes first.
- **Driver page:** "Make it my focus" is disabled while another habit is the focus, with that
  habit and its last day below; for the focus itself the page says which day it is.
- **Home** only suggests the driver or a habit that is clearly slipping.
- **The goal rests** while a habit is the focus (`GoalCheckInStore.blocked`), so the two weeks
  stay comparable. See [goal_check_in.md](goal_check_in.md).
- **Running:** the card has the day and the done, partly done and missed days. It opens
  `FocusPage` with the share of planned days done so far next to the 28 days before
  (`rateNow`, `rateBefore`), for the habit and for everything else. Can be stopped, without a
  result.
- **Result:** "moved up" or "fell" from half a day a week, or 5 points for the rest; below
  that it is about the same. No comparison under 10 logged days before, no change named
  under 8 in the two weeks. Saved as numbers, so later edits don't change it. A habit that
  was deleted or paused ends the focus without a result.
- No headline says why something changed.

## Reminder after a miss (`MissNudge`, `MissNudges`)

Offered in Insights for a habit whose misses often become long breaks: at least 5 breaks in
180 days, 40 % of them 3 planned days or longer (`HabitBreaks`). A pause or an unused month
ends a miss without counting it.

- **The habit's own schedule decides.** It comes on the next **planned** day after a single
  missed one, never on a day off, and not again after a second miss. The text says "You
  missed it yesterday" only when the missed planned day was the day before, otherwise "You
  missed it last time". Any-day habits have no missed day and get none. A custom-interval
  habit that shows until it is done is planned on those days too.
- The first reminder of that day says it; time and number of reminders stay the same, alarms
  keep their text. Without a reminder that day it is one notification at 12:00 (morning),
  16:00 (afternoon) or 18:00, at most one a day, and none for the habits that the evening goal
  check-in is about.
- Planned up to 7 days ahead, assuming that nothing gets done, so it also comes when the app
  isn't opened. `HabitProvider.refreshNudges` runs after every completion, edit, daily
  schedule, on resume and when Plus is known to have ended or started. A completion from a
  notification while the app is closed removes the pending ones
  (`MissNudges.completedInBackground`).
- Switches: per habit in Insights, all of them in the notification settings
  (`notifications_miss_nudge_enabled`).

## Where it shows

| Place | Widget | What it does |
|---|---|---|
| Home, above the date row, today only, list and plan view | `InsightsHomeCard` | One new thing: the recap first, then a focus result, a focus suggestion, a connection. Suggestions end with their week and stop after two ignored ones, until a focus is picked on the page. A flat card with a chevron; pressing it opens it. The support banner waits meanwhile |
| Calendar, under the title | `InsightsCalendarCard` | One flat **Insights** row with a chevron, which opens Insights. "New" while the latest recap is unopened or a shown connection unseen (Plus only). No recap card here |
| Habit details, before the connections | `HabitWeekdaySection` | The weekday or weekend on which this habit clearly fails. Only with Plus, no room without one |
| Habit details, before Strength over time | `ConnectionsSection` | The habit's connections, or why there are none. **See all** opens Insights, also without Plus; the unlock button goes to the paywall |
| Insights | `InsightsPage` | Latest recap ("New" until opened), focus, driver (see Focus for the order; its waiting note after the weekday), going well, slipping, goals to adjust, reminder after a miss (habits that aren't slipping), weekday, connections (3), forecast, recaps (12, the rest on a tap), past focus results |
| What's new popup of 2.8.0, once | `WhatsNewDialog` | **See Insights** opens Insights, also without Plus. Its picture shows made-up habits, never the user's |
| Driver | `DriverPage` | Both numbers, the habits it carries as ten dots each (pale: done without it too, bright: on top with it), "Make it my focus" (disabled during another focus) |
| Other ideas | `FocusIdeasPage` | From the button next to this week's suggestion. Grouped by why |
| Your focus | `FocusPage` | The running focus: how far it is, its days, and the habit and everything else in percent, each with the 4 weeks before |
| Two weeks | `FocusResultPage` | The result of a focus |

`InsightsProvider` is only registered with the flag on. The entry points read it as
`InsightsProvider?` and take no room without it, so they need no flag check.

**First weeks.** The date of the first recap, and the shared planned days so far out of 28,
counted up to yesterday (`sharedDays`). Connections themselves wait for the 1st of the
month, so once there are 28 the note gives that date instead.

**What is new.** The latest recap until it was opened itself (visiting Insights is not enough),
and each shown connection until it or Insights was opened. The Home card has no dismiss button: it also ends 14 calendar days
after it first showed. Recap and connections are worked out after Home's first frame
(`warmUp`), never before it.

**Changes.** After a past day or a habit changes, results are dropped once it has been quiet
for 400 ms (`settleTime`), so a big sync doesn't calculate them again for every day.

## Access

Insights are part of [Habitt Plus](habitt_plus.md). `InsightsProvider` listens to
`BillingService.plus`, so an open page unlocks when the paywall closes. The "I already
donated" switch does not unlock it.

Without Plus, Insights and the recap page look like the unlocked ones, with a `LockedSheet`
pinned to the bottom (`PinnedSheetLayout`): what Plus adds and "Unlock with Plus" (the paywall).
The page scrolls behind it; the back button leaves.

- **Real:** the recap card on Insights and, on the recap page, how much was completed and the
  completion rate. A year also shows what its story does: logged and perfect days, both
  streaks and every day in its calendar.
- **Placeholders:** everything else (`PlaceholderBar`, announced as locked through
  `LockedValue`). Dots, bars, chart heights and calendar colours are fixed in code and the
  same for everyone, never taken from the user's data. Locked calendars use shades of grey,
  so they read as data without the accent.
- Insights shows two placeholder connections. They open nothing, so they have no chevron,
  unlike a real `ConnectionCard`.
- Every section stands there, also before it has a result for this user: it will have one.
  Past recaps and the recap arrows stay for Plus.

Where several shuffle side by side (the sheet's three habits, the placeholder
connections) they draw from `lockedPool` (eight different emojis) so no two show the same
one at once. Elsewhere shuffling emojis (`lockedIcons`) are always three: the user's own habits, filled up with
`fallbackIcons`. The habit a section hides never comes first, which is all that shows with
reduced motion. The Home card and habit details keep their own `recapTeaser` and
`partnerTeaser`, which follow the same rule. The glow and the shuffle stop when animations
are off.

The Home card then only announces recaps and follows the
support-ask rules. Where Plus can't be bought (not iOS or Android) and the user doesn't have
it, nothing shows.

## Local state

What the user decides is synced and in every backup: the running and stopped focuses, the last 12 results and whether they were seen, "Not now", "Remind me after a miss", weeks in which Home's idea was ignored, and closed Home cards about a focus. `InsightsStore` reads and writes it through `DecisionStore` (`lib/services/decision_store.dart`), which keeps one `UserDecisions` (`lib/models/user_decisions.dart`). How two devices are merged is in [`backup_system.md`](backup_system.md) § "Decisions".

SharedPreferences:

| Key | Holds | Synced |
|---|---|---|
| `user_decisions` | all of the above and the goal check-in's answers, as JSON | yes |
| `user_decisions_upload_marked_at` | when there last was something to send | no |
| `insights_recap_seen` | latest recap opened | no |
| `insights_year_stories_seen` | years whose story has played | no |
| `insights_year_stories_revealed` | years whose story has played with Plus | no |
| `insights_connections_seen` | connections seen | no |
| `insights_cards_closed` | Home cards opened, except those about a focus | no |
| `insights_card_first_shown` | when each of these cards first showed | no |

- A focus from another device can arrive before its habit. Until then it is hidden, not stopped. Only a deleted or paused habit stops it.
- "It is over" isn't stored: every device works that out from the same history, and a focus with a result is over.
- `insights_focus`, `insights_focus_results`, `insights_focus_not_now`, `insights_focus_offers` and `insights_nudges` were used before. `DecisionStore` reads them once and leaves them in place.
