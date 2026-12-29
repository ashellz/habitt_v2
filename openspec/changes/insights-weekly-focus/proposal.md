# Proposal

## Why

Insights says what happened, but not what to do about it. Connections and recaps also change only once a month, so there is little reason to open the page in between. Someone who pays for Habitt Plus should learn where they do well, where they slip, and what one thing to work on, and later see whether it helped.

## What Changes

**1. Recap fixes**
- **Longest streak** shows the real streak, including the days before the period ("71 days, still going"). It no longer stops at the length of the month.
- **Totals:** what was logged in amounts and time ("1,032 push-ups", "14 h of reading"), compared with the period before, with numbers that count up. There is no "most" among them, because steps would always beat push-ups.

**2. Insights that give answers**
- **What drives your days:** the one habit that goes with clearly better days for all other habits ("With push-ups you finish 84 % of the rest, without 41 %"). Pairs that include this habit move to its page, the others stay as connections.
- **Going well / Slipping:** which habits hold or rise, and which fall.
- **Weekday patterns:** "Reading: 85 % on other days, 30 % on Saturdays", with the option to take that day off.
- **New order:** focus, going well, slipping, weekday, what drives your days, connections, the month so far, recaps. "After a miss" becomes a switch under a slipping habit.

**3. Weekly focus**
- Each Monday Insights suggests **one thing to work on**, with a button, but only where there is no direct fix. A goal that is too high gets a goal suggestion, a weak weekday a day off. A chosen focus runs for two weeks.
- Then it shows the **result**: "Push-ups went from 4 to 6 days a week. Everything else went from 58 % to 71 %."
- **Nudge after the first miss**, per habit and only when turned on, for habits that rarely come back after a second miss. It follows the habit's schedule: after a missed Friday, a Monday to Friday habit gets it on Monday, worded "last time", not "yesterday".

**4. Goal suggestions and their sheet**
- Existing goal suggestions also show in Insights, on the same card as in the weekly sheet. Same rules, same cooldowns: answering in one place answers it in both. No second system for changing goals.
- The **goal check-in sheet gets a new design** that matches Insights. This is the one sheet that lists, from the last two weeks, which habits' usual goals should go up or down for good. What it does and when it shows stays the same, and it stays free.

**Not included**
- Anything based on the time a habit was marked. People often log several habits later, so the time says little about when they did them.
- Suggestions to move a habit or its reminder to another time. A habit can depend on its moment of the day.
- Any change to the evening lighter-day sheet, which lowers a goal for one day only.
- Syncing the focus between devices. It gets **its own proposal after this one, and the focus and the nudge are not released before it is done** (see Impact).
- Claims that one habit causes another. Insights says what goes together and lets the result speak.

## Capabilities

### New Capabilities
- `habit-drivers`: finding the habit that goes with better days overall, and how it is worded.
- `habit-trends`: habits going well or slipping, and weekdays that stand out.
- `weekly-focus`: the suggestion, the running focus and its result.
- `missed-habit-nudge`: the optional reminder after a first miss.

### Modified Capabilities
These come from `add-advanced-stats` and `goal-check-in`, which have to be archived before this change is.
- `habit-recaps`: the longest streak includes earlier days; totals are added.
- `insights-surfaces`: new order of the Insights page; the Home card can announce a focus or its result.
- `habit-bounce-back`: shown per slipping habit instead of in its own section.
- `goal-check-in`: suggestions also show in Insights; new design of the goal check-in sheet.

## Impact

- **Code:** new analyzers in `lib/services/insights/`, `InsightsProvider`, `InsightsStore`, `lib/pages/insights/`, `lib/widgets/insights/`, `lib/widgets/goal_check_in/`, `GoalCheckInFlow`, `NotificationService`, the reminder text rules, all 8 ARB files.
- **Data:** calculated on the device, nothing sent. New: the chosen focus, its past results and the nudge switches are saved on this device. This change doesn't sync them.
- **Release:** parts 1, 2 and 4 can be released on their own. Part 3 stays switched off until the sync proposal is built, so that nobody is asked the same question again on a second phone.
- **Access:** everything new in Insights and the nudge need Plus. The goal check-in sheet stays free.
- **Docs:** `advanced_stats.md`, `goal_check_in.md`, `design.md`, `habitt_plus.md`, `support_asks.md`; website, README and store texts with the release.
- **Dependencies:** none.
