# Design

## Context

- `kWhatsNewEnabled` is false and the popup describes 2.5.0. `maybeShowWhatsNew` runs on launch and on resume, after `runStreakMoment` and before `maybeShowPlusThanks` (`home_page.dart`).
- `BillingService.init` is awaited before `runApp`, so the Plus status is normally known. `BillingService.statusKnown` is false when reading it failed.
- On the first launch of 2.8.0 nearly everyone with Plus is a supporter from before Plus.
- The live store version is 2.7.1. Habitt runs on iPhone and Android only.

Picture of all screens: [`mockup.png`](mockup.png). It shows layout and tone; sizes and colours come from the app's own widgets.

## Decisions

### D1. Two screens (owner)
Insights is the main reason to get Plus, so separate Insights and Plus screens would say the same thing twice. Vendor data on product tours points to shorter ones being finished more often, but it is mixed and not about popups like this.

### D2. The texts (English draft)

Popup title: **What's new**, without a version.

| Screen | Title | Text |
|---|---|---|
| 1, everyone | Optional on the days you choose | A habit can now be optional on just some days, like weekends. Missing it then won't hurt your perfect days streak. |
| 2, without Plus | Meet Habitt Plus | Insights shows which habit your good days go with, what slips, and one habit to focus on. Plus also syncs your devices in real time. Everything else stays free. |
| 2, syncs without Plus | the same | the same, then: Your sync stays free until {date}. / Your sync stays free for now. |
| 2, with Plus | Habitt Plus is yours | Thank you for supporting Habitt! You now have Insights: which habit your good days go with, what slips, and one habit to focus on. Real-time sync is included too. |

- "Go with", never "because of": Insights describes, it doesn't explain (`docs/design.md`, Words).
- "Won't hurt your perfect days streak" is exact: a missed optional day still counts for the habit's own streak, so don't shorten it to "your streak".

### D3. Pictures are drawn from widgets, as in 2.5.0 (owner)
Both use `WhatsNewGraphicFrame`.
- **`WhatsNewOptionalGraphic`:** a small habit card, the Never / Some days / Every day selector on "Some days", and the seven day circles in the look of `SelectableWeekdays`. When the screen opens, Saturday and Sunday fill in one after the other. With reduced motion they are filled from the start. Nothing reacts to taps.
- **`WhatsNewInsightsGraphic`:** a "What drives your days" card with a habit, three habits with a pale and a bright bar, and a Plus pill. An illustration without numbers, so it can't be taken for the user's own data.
- Both are hidden from screen readers; the title and text say it all.

### D4. Buttons
Screen 1: **Next**. Screen 2: **Got it** (secondary) and **See Insights** (main), which closes the popup and calls `openInsights`. Swiping between screens works, the dots stay, the arrow buttons go because Next replaces them. Swiping down or tapping outside closes it at any time.

Without Insights (`InsightsProvider` not registered) there is only Got it.

"See Insights" stands in half the width: translate it with one short verb where it doesn't fit (German "Ansehen").

### D5. Screen 2 replaces the thank-you popup (open, recommended)
Today supporters get a small popup once: "Thank you for supporting Habitt. Your support now includes Habitt Plus: real-time sync and advanced stats." With both, a supporter gets two popups about the same news, one right after the other. Screen 2 for people with Plus says the same thank-you, shows what they got and leads there.

- **If yes:** delete `plus_thanks_flow.dart`, its two calls in `home_page.dart` and `skipPlusThanks` in `paywall_page.dart`, and the key `plusThanksDesc`. A supporter who reinstalls is no longer thanked, since new installs skip the popup.
- **If no:** keep both, drop the thank-you from screen 2, and show the thank-you popup on a later day than What's new.

### D6. Who sees it
`setLastSeenVersion(kWhatsNewVersion)` when onboarding is finished (`_setDidOnboard(true)`), so new users and reinstalls, who just had the paywall in onboarding, are skipped. `kWhatsNewCutoff` and the join-date check go. *Why:* the cutoff needs the release date in advance and skips people who joined 2.7.1 after it.

`kWhatsNewVersion` becomes `2.8.0` and `kWhatsNewEnabled` true. Turn it off again in the first release whose news it no longer describes.

### D7. When it shows
In this order, and it stays due whenever a step says no:
1. Not seen yet, habits loaded (`firstLoadDone`).
2. Plus status known. If not, `BillingService.refresh()` once, at most 5 seconds. Still unknown: next launch or resume. A supporter must never get the sales text. A phone that can never read it (no store account) never sees the popup; accepted.
3. No streak celebration, nothing else open, and no Habitt Sync notice waiting (`pendingNotification`). That notice opens a frame after it is read, so check again after `endOfFrame`.
4. Without Plus: claim the day with a new `AskKind.whatsNew`. If the review request had the day, wait until tomorrow. With Plus nothing is claimed.

The Plus variant is read when it opens, and follows `BillingService.plus` while it is open.

People who switched on "I already donated" get the same screens: it is news, with no price and no buy button.

### D8. Who counts as syncing without Plus
No Plus, `HabittSyncProvider.stage == ready` and not `BackupProvider.habittSyncEnded`. The date is `BackupProvider.habittSyncFreeUntil`; null means "for now". When sync has ended the line is left out, because its own dialog explains that.

## Risks

- **"Everything else stays free"** is a promise. It matches the table in `docs/habitt_plus.md` today.
- **`config/sync.freeUntil`** is set after the release, so early updaters see "for now" and get the dialog with the date later. Intended.
- **Testers** who finished onboarding on an earlier 2.8.0 build see the popup once.
