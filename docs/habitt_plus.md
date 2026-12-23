# Habitt Plus

The one paid tier. Prices and rules were decided in
`openspec/changes/add-habitt-sync/design.md` (D4, D13, D14, D15).

**Maintenance rule:** any change to what Plus includes, the paywall, billing or the
server's access check must also update this file.

## What it includes

| Needs Plus | Free |
|---|---|
| Habitt Sync (real-time sync) | Google Drive, iCloud and local backup |
| All themes but Habitt green | Habitt green, light and dark mode |
| The numbered notification sounds | App default and system sound |
| Insights | Calendar, streaks, charts and all stats from before Insights |

A theme or sound that is already in use is never taken away. Always call it "Plus" or
"Habitt Plus", never "premium".

## Products

| Plan | Price | Trial | RevenueCat package |
|---|---|---|---|
| Yearly | €19.99 | 1 week | `$rc_annual` |
| Monthly | €2.99 | 1 week | `$rc_monthly` |
| Lifetime | €39.99, non-consumable | none | `$rc_lifetime` |

All unlock the entitlement `plus` and are packages of the **current** offering. The app
finds plans by package type, not by product ID, and takes price and trial from the store,
so both can change without an update. Any other active entitlement counts as Plus too:
that keeps supporters from before Plus in (`BillingService.entitlementOf`, `accessOf`).

## In the app

| What | Where |
|---|---|
| Status, plans, buying, restoring | `lib/services/billing_service.dart` |
| Test seam for the UI | `lib/services/plus_store.dart` |
| Opening the paywall | `openPaywall(context, reason)` in `lib/util/paywall_navigator.dart` |
| Paywall | `lib/pages/other_pages/paywall_page.dart`, `lib/widgets/paywall/` |
| Profile card | `lib/widgets/profile/habitt_plus_card.dart` |
| One-time thank-you for earlier supporters | `lib/util/plus_thanks_flow.dart` |

- To gate something: `if (!await openPaywall(context, PaywallReason.x)) return;`. It
  returns true right away with Plus, and when Plus was bought on the paywall.
- `plusLocked` is for taps. `plusKnownLocked` also needs the store account to have been
  read; Habitt Sync stops on that one, so being offline never pauses a subscriber.
- Where there is no store (web, desktop) nothing local is locked. Habitt Sync is still
  decided by the server there.
- `--dart-define=PREVIEW_PLUS=true` unlocks everything local in non-release builds.

**The paywall** shows once as the last onboarding step, and after that only when it is
asked for. The onboarding step is skipped when no plans could be loaded. It can always be
closed and needs no account. The reason decides which benefit comes first. A trial is only
promised when the store says this person can get it.

**Accounts:** RevenueCat uses an anonymous ID until the user signs in to Habitt Sync, then
the Firebase uid (`BillingService.identify`). There is no log-out on purpose.

## On the server

`functions/src/access.ts` keeps `users/{uid}/meta/access` in step with RevenueCat:
`{active, expiresAt (null for lifetime), everPaid, checkedAt}`. Both rules files read it
(see [realtime_sync.md](realtime_sync.md#access-habitt-plus)).

- `revenueCatWebhook`: called by RevenueCat on every event. The event only says who
  changed; the status is read again from RevenueCat, so repeated or late events do no harm.
  Anything but 200 makes RevenueCat send it again.
- `refreshPlusAccess`: called by the app right after buying.
- Both need the secret `REVENUECAT`: `{"apiKey": "sk_...", "webhookAuth": "..."}`.
- Sandbox purchases count, so TestFlight and Play testers can use sync.

## Setting it up

1. **App Store Connect:** a subscription group with the monthly and yearly plan, each with
   a 1-week free introductory offer for new subscribers, and a non-consumable for lifetime.
2. **Play Console:** the yearly plan and a 7-day free-trial offer for new customers on both
   base plans, and a one-time product for lifetime. The monthly donation subscription
   becomes Plus monthly; its subscribers keep their price.
3. **RevenueCat:** entitlement `plus` with all of these products, and the three packages in
   the current offering. Take the old €49.99 support product out of the offering.
4. **Firebase:** `firebase functions:secrets:set REVENUECAT`, then deploy functions and both
   rules files. Storage rules read Firestore, so the first deploy asks to allow that: say yes.
5. **RevenueCat webhook:** URL of `revenueCatWebhook`, Authorization header = `webhookAuth`.
6. Release the app. Once most people have updated, set `config/sync.freeUntil` to a past
   date: until then the server still accepts versions from before Plus.

## Testing

`flutter test test/widgets/paywall_page_test.dart test/widgets/theme_picker_test.dart
test/widgets/sound_picker_plus_test.dart test/widgets/onboarding_flow_test.dart
test/providers/habitt_sync_two_devices_test.dart`, and `cd functions && npm test` (needs
the Java version the Firebase emulators ask for). Real purchases need a sandbox account
on a phone.
