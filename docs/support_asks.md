# Habitt v2 — Support Asks

## Overview

Habitt has no ads and no tracking. The way
it keeps going is people who like it chipping in, so the app asks for support
in a few carefully limited places. The principles:

- **Nudge only.** These asks lock nothing and lead to the support page, never
  straight to a purchase. What is paid is Habitt Plus, with its own paywall that
  opens only when it's asked for: see [habitt_plus.md](habitt_plus.md).
  The words "premium" and running-cost claims are never used.
- **Never nag.** At most one unprompted ask per calendar day, a dismissable
  banner that backs off for longer each time, and nothing at all for people who
  already support the app.
- **Local only.** All state lives in `SharedPreferences`. None of it is synced
  or backed up, so a repeated ask on a second device is acceptable and
  `docs/backup_system.md` is unaffected.
- **Honour based.** Ko-fi donations cannot be detected. "I already donated" is a
  local flag that hides the asks and unlocks nothing.

State and rules live in [`SupportProvider`](../lib/providers/support_provider.dart)
and the pure [`AskBudget`](../lib/services/ask_budget.dart). Surfaces live in
[`lib/widgets/support/`](../lib/widgets/support).

## The surfaces

| Surface | Where | When it shows | Spends the budget? |
|---|---|---|---|
| **Review prompt** (native) | after the celebration, or at launch/resume | first perfect-days streak of 7 **or** 7 days of use and 10 completions, 90-day guard, native review available | yes |
| **Milestone support card** | inside the streak celebration dialog | the celebration shows and the streak crossed 7 or 30 | yes |
| **Main-page banner** | end of the habit list (list view) | 7 days of use, 10 completions, dismiss schedule, budget free | no, it yields |
| **What's new popup without Plus** | over Home, at launch/resume after the streak moment | once after the update to 2.8.0; waits for a day without another ask (with Plus it asks for nothing and doesn't wait) | yes, without Plus |
| **Insights card without Plus** | above the habits on Home | a new recap, budget free, Insights on (see [advanced_stats.md](advanced_stats.md)) | no, it yields |
| **Support sheet** | opening cloud backup setup | at most every 30 days | no, user-initiated |
| **"Support Habitt" row** | bottom of the backup sheet (the theme picker has none) | always, unless hidden | no |

All support surfaces open the support page (`SupportPage`: Habitt Plus first, then Ko-fi; only Ko-fi where Plus can't be bought or is active) through
[`openSupportPage`](../lib/util/support_navigator.dart), which re-reads the
subscription when the page closes.

## Who is never asked (`asksHidden`)

`SupportProvider.asksHidden = donated || isSupporter || !platformSupportsAsks`.
`isSupporter` means Habitt Plus is active; `donated` unlocks nothing. It hides the banner, the milestone card, the sheet and the rows. It does **not**
suppress the review prompt: that is not a support ask, though it still takes
part in the budget. The What's new popup isn't one either: it is news, without a
price.

- `isSupporter` reads `BillingService.hasPlus`, refreshed on resume and after the
  support page closes (`refreshSupporter`). Billing is injected into the provider
  so it never imports RevenueCat.
- `platformSupportsAsks` is true on iOS and Android only, where billing is
  configured. Elsewhere the support page cannot work.

## The ask budget

[`AskBudget`](../lib/services/ask_budget.dart) allows one unprompted ask per
calendar day. There are two kinds of ask:

- **Interruptive** (`AskKind.review`, `AskKind.milestoneBanner`, `AskKind.whatsNew`) claim the day.
  `tryClaim` succeeds if nothing claimed today, or if the same kind claims again
  (re-evaluating one ask is harmless). A second, different ask the same day is
  refused, so the review never shares a day with another ask.
- **Ambient** (the main-page banner) never claims. It shows only while nothing
  has claimed today (`mainBannerAllowed`) and hides itself when an interruptive
  ask claims later that day. It is persistent, so if it claimed the budget it
  would starve the others forever.

A claim from another day, including a future one left by a clock moved ahead and
back, does not count. Days are compared as `yyyy-MM-dd` keys, never as 24 h
spans, so DST cannot move a boundary.

User-opened surfaces (the sheet, the rows, the support page) are exempt.

## The streak moment

[`runStreakMoment`](../lib/util/streak_moment.dart) is the single entry point
for everything that can happen when the perfect-days streak may have grown. It is
called from `home_page` on launch and on resume, and from the past-day completion
path. The celebration is always on; there is no preference for it. Steps:

1. Hold `StateProvider.streakCelebrationPendingOrActive` so the insight sheet
   defers. A second trigger while one is running is ignored.
2. Recompute the streak and record whether it ever reached 7
   (`SupportProvider.noteStreak`).
3. Evaluate the celebration
   ([`evaluateStreakCelebration`](../lib/util/perfect_streak_celebration.dart)).
4. Pick at most one ask with `planMomentAsk`, in the order of
   `kMomentAskPriority`: **review first, then the milestone card**. The review is
   possible when the review milestone is reached (a perfect-days streak of 7, or
   7 days of use and 10 completions), the 90-day guard has passed and the
   native review is available. The card is possible when a milestone was crossed
   (highest wins, a back-filled day can jump over one) and asks are not hidden.
   The budget is claimed only after the ask is known to be possible.
5. Show the celebration (with the card if it won), then request the review
   **after** the dialog is dismissed, never on top of it. When the app was
   opened by tapping a habit (home screen widget or notification), the
   celebration first waits for that tap's Log progress dialog to close
   (`NotificationActionHandler.waitUntilTapHandled`), so it never covers it.
   Requesting the review stamps `StateProvider.reviewAskedAt` (in memory); the
   goal check-in sheets stay away for 10 minutes after it, since the system
   prompt can't be waited for (see `goal_check_in.md`).

Net effect: at the first 7-day streak, or once a user has 7 days of use and 10
completions (whichever comes first; the engagement route can show at launch or
resume with no celebration), most users get the review prompt; the
support card first appears at 30 days. Users already covered by the review's
90-day guard get the card at 7. To flip the priority, reorder
`kMomentAskPriority`. A review blocked by the budget is not lost:
the streak flag persists and the engagement route is recomputed from
`support_first_seen_ms` and `total_habit_completions`, so it fires on a later free day.

## Review prompt

`SupportProvider.reviewMilestoneReached` (`support_streak7_reached` or
`reviewEngagementReached`, thresholds `reviewMinDaysOfUse` and
`reviewMinCompletions`) gates it; the 90-day guard lives in
`FeedbackService.canRequestReview()` (90-day guard on `review_last_requested_ms`
plus the platform's `isAvailable()`, no side effects) and `requestReview()`
(requests and stamps the guard). The old completion-triggered review is gone.
`HabitProvider` only counts first-time completions (`total_habit_completions`),
which the banner needs.

## Main-page banner

**Yields to the Insights card.** While Home shows a card for a new recap, focus result, idea or connection
(`watchHomeNews`), the banner isn't built, so there is only one card at a time. Its
dismiss schedule isn't touched: it comes back as soon as the card is gone. The card
without Plus follows `asksHidden` and `mainBannerAllowed` like the banner and has its
own end (opened or 14 days, it has no dismiss button).

`SupportProvider.bannerVisible` is true when: not `asksHidden`, budget not
claimed today, at least 7 calendar days since `support_first_seen_ms` (existing
users get 7 days of grace after the update), at least 10 completions, and the
dismiss schedule allows it.

Dismiss (the X) hides it for **30 days, then 45, then 90, staying at 90**
(`bannerDismissDays`, calendar-day arithmetic). A stored next day more than 90
days ahead can only come from a clock moved ahead and back, so it is ignored.
"I already donated" hides it forever.

## Milestone support card

[`MilestoneSupportCard`](../lib/widgets/support/milestone_support_card.dart) sits
below the day strip in the celebration dialog (`showSupportCard`). It is centred and
styled in the streak orange with a heart and an outlined button (so "Keep going"
stays the only solid button), deliberately unlike the neutral banner. Both show
the [`SupportHeart`](../lib/widgets/support/support_heart.dart) badge. It
adds no animation or popup. "See ways to support" closes the dialog first, then
opens the support page.

## Support sheet

[`SupportSheet`](../lib/widgets/support/support_sheet.dart) says Google Drive
backup (and iCloud, named on iOS only) is free for everyone and that supporters keep
Habitt going. One column:
"See ways to support", "Not now", then the "I already donated" link below both.

[`maybeShowSupportSheet`](../lib/util/support_sheet_flow.dart) is called when `BackupSheet` opens while signed out (no Drive, no
iCloud, and no linked Habitt Sync). It shows when
`sheetDue`: not hidden, and never shown or last shown `sheetRepeatDays` (30)
calendar days ago. It is stamped **before** it is presented, so any dismissal
waits out the full period. It waits while the streak celebration is up and stays
due.

## "I already donated"

On the banner, the card and the sheet: sets `support_donated`, and
[`showDonationThanks`](../lib/util/support_thanks.dart) shows the thank-you toast
(`StatusOverlayPopupController`), three confetti bursts fanning down from it, and
plays `completion_all.mp3` unless the user turned completion sounds off. It runs
on detached tickers, so it outlives the widget that triggered it.

## State

All keys are `SharedPreferences`, local only.

| Key | Meaning |
|---|---|
| `support_first_seen_ms` | first launch with this feature, "7 days of use" counts from here |
| `support_donated` | "I already donated" |
| `support_ask_day` / `support_ask_kind` | today's budget claim |
| `support_streak7_reached` | the perfect-days streak has reached 7 (review milestone) |
| `support_banner_dismissals` / `support_banner_next_day` | banner dismiss schedule |
| `support_sheet_last_shown` | the support sheet's 30-day timer |
| `review_last_requested_ms` | the review's 90-day guard (pre-existing) |
| `total_habit_completions` | first-time completions, written by `HabitProvider` (pre-existing) |
| `celebratedPerfectStreak` / `streakDialogShownDate` | streak celebration dedup (pre-existing) |

## Copy rules

Never call a free feature "premium" and never claim running costs (Backup uses
only the user's own Drive or iCloud). Never say the app has no paywalls or that
it will stay free: Habitt Plus is paid. Strings follow the app's rules: new keys go
at the bottom of every ARB file. The user-facing wording is "support".

## Testing

Everything is built to be unit-testable: `AskBudget` takes an injected clock and
persistence callback, `SupportProvider` takes the clock, the billing read/check
and the platform flag, and `donationSound` in `support_thanks.dart` is replaceable
so tests never touch the audio plugin. See `test/services/ask_budget_test.dart`,
`test/util/streak_milestones_test.dart`, `test/providers/support_provider_test.dart`
and `test/widgets/support_*_test.dart`. `runStreakMoment` itself needs a
`BuildContext` and is covered through the pure functions it calls.

## Changing it

- **New ask:** add an `AskKind` if it is interruptive (an ambient one checks
  `mainBannerAllowed` instead), add it to `kMomentAskPriority`, and give it a
  `possible` condition in `runStreakMoment`.
- **Different schedule:** `bannerDismissDays`, `bannerMinDaysOfUse`,
  `bannerMinCompletions`, `sheetRepeatDays` in `SupportProvider`;
  `kSupportMilestones` and `kReviewStreakMilestone` in
  [`streak_milestones.dart`](../lib/util/streak_milestones.dart).
- **Maintenance rule:** any change to the asks, their timing or their state keys
  must also update this document.
