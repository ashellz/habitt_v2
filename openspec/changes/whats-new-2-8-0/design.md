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

### D2. The texts (English draft, short on purpose: the pictures explain)

Popup title: **What's new**, without a version. `[Habitt Plus]` is the badge from D3.

| Screen | Title | Text |
|---|---|---|
| 1, everyone | Optional on the days you choose | A habit can now be optional on just some days, like weekends. |
| 2, without Plus | Meet [Habitt Plus] | Insights into your habits, and sync on all your devices. Everything else stays free. |
| 2, syncs without Plus | Meet [Habitt Plus] | Insights into your habits, and sync on all your devices. Your sync stays free until {date}. / Your sync stays free for now. |
| 2, with Plus | [Habitt Plus] is yours | Thank you for supporting Habitt! Insights and sync are included. |

- How a missed optional day counts isn't explained here; the habit sheet says it where the choice is made (`optionalHint`).
- The titles are one string each with a `{plus}` placeholder, so every language can put the badge where it belongs.

### D3. Pictures are drawn from widgets, as in 2.5.0 (owner)
Both are 276 high (`WhatsNewGraphicFrame.height`), nothing in them reacts to taps, and both are hidden from screen readers.

**`WhatsNewOptionalGraphic`:** a small habit card, the Never / Some days / Every day selector on "Some days", and the seven day circles in the look of `SelectableWeekdays`. When the screen opens, Saturday and Sunday fill in one after the other.

**`WhatsNewPlusGraphic`**, the same with and without Plus. One scene on the blue to green Habitt Sync gradient (`habittSyncGradient`). The gradient is the same in light and dark, the cards on it follow the theme:
- **Insights, on top, slightly tilted:** the driver card as it looks in the app: in a fixed lavender (the emoji's own gold is dull on the gradient), "What drives your days", "Better days go with Meditation", the emoji stack and "3 habits are done more often on days with it". Use `EmojiStack` and the existing strings. No percentages.
- **Connections, right above the Habitt Sync pill, filling the room next to the weekday card (owner):** two habits joined by the link badge (`LinkedHabits`), in a pill tilted the other way.
- **A weekday, bottom left, cut off by the lower edge below its letters:** "Your Saturdays" for Running, with the seven bars of `_WeekdayBars`: Saturday short and bright, the rest pale, no percentages. It follows on from screen 1: Insights finds the day worth making optional.
- **Habitt Sync, bottom right:** the sync mark in a circle and the name (`habittSyncTitle`), in a white pill like the connection's. No phones (owner).
- Two thin rings and a few small dots behind it, nothing more.
- **Motion, once when the screen opens:** the cards and pills settle in one after the other, the bars grow, and the sync mark makes one turn. About 1.5 seconds, no loop. With reduced motion the finished scene stands still.
- Long languages: the card's text may wrap to two lines, then scales down. It must not cover the weekday card's title, and the sync pill must not cover the bars.

**`PlusBadge`**, inside the title of screen 2: a pill with the blue to green gradient, the gem on the left with the small white star from the Plus card on the profile, "Habitt Plus" in white bold, a soft glow. White text needs 4.5:1 at the green end too, so that end is darker than the brand green. There is no other Plus pill on the picture.

### D4. Buttons
Screen 1: **Next**. Screen 2: **Got it** (secondary) and **See Insights** (main), which closes the popup and calls `openInsights`. Swiping between screens works, the dots stay, the arrow buttons go because Next replaces them. Swiping down or tapping outside closes it at any time.

Without Insights (`InsightsProvider` not registered) there is only Got it.

"See Insights" stands in half the width: translate it with one short verb where it doesn't fit (German "Ansehen").

### D5. Screen 2 replaces the thank-you popup (owner agreed, if the new design looks better)
Today supporters get a small popup once ("Thank you for supporting Habitt. Your support now includes Habitt Plus..."). With both they would get two popups with the same news. Screen 2 with Plus says the same thank-you, shows what they got and leads there.

Delete `plus_thanks_flow.dart`, its two calls in `home_page.dart`, `skipPlusThanks` in `paywall_page.dart` and the key `plusThanksDesc`. A supporter who reinstalls is no longer thanked, since new installs skip the popup.

### D6. Who sees it
`setLastSeenVersion(kWhatsNewVersion)` together with `_setDidOnboard(true)`, as soon as the habits exist, so new users and reinstalls, who just had the paywall in onboarding, are skipped. `kWhatsNewCutoff` and the join-date check go. *Why:* the cutoff needs the release date in advance and skips people who joined 2.7.1 after it.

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
No Plus, `BackupProvider.isHabittSyncActive` and not `BackupProvider.habittSyncEnded`. The date is `BackupProvider.habittSyncFreeUntil`; null means "for now". When sync has ended the line is left out, because its own dialog explains that.

## Risks

- **"Everything else stays free"** is a promise. It matches the table in `docs/habitt_plus.md` today.
- **`config/sync.freeUntil`** is set after the release, so early updaters see "for now" and get the dialog with the date later. Intended.
- **Testers** who finished onboarding on an earlier 2.8.0 build see the popup once.
