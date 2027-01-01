# Habitt Plus

The one paid tier. Prices and rules were decided in
`openspec/changes/add-habitt-sync/design.md` (D4, D13–D17).

**Maintenance rule:** any change to what Plus includes, the paywall, billing or the
server's access check must also update this file.

## What it includes

| Needs Plus | Free |
|---|---|
| Habitt Sync (real-time sync) | Google Drive, iCloud and local backup |
| | All themes, light and dark mode |
| | All notification sounds |
| The full monthly and yearly recaps | The yearly story and page with what happened: completed, days, both streaks, the calendar |
| Insights, with the focus and the reminder after a miss | The goal check-in, calendar, streaks, charts and all stats from before Insights |

Customisation (themes, sounds) stays free (owner, 2026-12-29). Always call it "Plus" or
"Habitt Plus", never "premium".

## Products

| Plan | Price | Trial | RevenueCat package |
|---|---|---|---|
| Yearly | €19.99 | 1 week | `$rc_annual` |
| Monthly | €2.99 | none | `$rc_monthly` |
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
| Manage subscription (profile card button) | `lib/services/manage_subscription.dart`, `SubscriptionsBridge` in `ios/Runner/AppDelegate.swift` |
| Thank-you right after Plus becomes active | `lib/util/plus_welcome.dart` (debug builds can preview it under Preferences) |
| One-time news of 2.8.0: introduces Plus, or thanks those who have it | `lib/util/whats_new_flow.dart`, `lib/widgets/dialogs/whats_new_dialog.dart` |

- To gate something: `if (!await openPaywall(context, PaywallReason.x)) return;`. It
  returns true right away with Plus, and when Plus was bought on the paywall. With `onOffer`
  the caller shows the sign-in offer for other devices later; the yearly story does, so that
  nothing gets between buying and the answer.
- `plusLocked` is for taps. `plusKnownLocked` also needs the store account to have been
  read; Habitt Sync goes by that one, so being offline never pauses a subscriber.
- Who synced before Plus came keeps syncing until `config/sync.freeUntil`, see
  [realtime_sync.md](realtime_sync.md#access-habitt-plus).
- Where there is no store (web, desktop) nothing local is locked. Habitt Sync is still
  decided by the server there.
- `--dart-define=PREVIEW_PLUS=true` unlocks everything local in non-release builds.

**The What's new popup** shows once to people who updated, never after onboarding. Its second
screen says what Plus adds (or thanks who has it, or says until when sync stays free), and its
button opens Insights, never the paywall. It says that everything outside of Plus stays free,
so locking anything else makes that text wrong. It waits until the store account was read.
Turn `kWhatsNewEnabled` off in the first release whose news it no longer describes.

**The paywall** shows once as the last onboarding step, and after that only when it is
asked for. The onboarding step is skipped when no plans could be loaded. It can always be
closed and needs no account. The reason decides which benefit comes first. A trial is only
promised when the store says this person can get it; the plan that has one shows it as a pill.
While restoring, the link fades out and back; "not found" and failure answers give way to the
selected plan's terms again after 4 seconds.

**Accounts:** RevenueCat uses an anonymous ID until the user logs in to an account, then
the Firebase uid (`BillingService.identify`). Logging out of the account (or deleting it)
also logs RevenueCat out (`BillingService.forgetAccount`, from the same auth stream), so
Plus leaves the phone with the account: one purchase can't be carried to other phones by
logging in and out. Who bought with this phone's store account gets it back by logging in
again or with "Restore purchases"; the log-out dialog says so. Turning Habitt Sync or
Drive backup off without logging out keeps Plus.

**Sharing across devices:** Plus follows the account, so it has to be the same one on each
device. `BillingService.followAccount` identifies every signed-in, confirmed user (Habitt
account, also when it came from connecting Drive), not only Habitt Sync users. An account
needs no Plus. After buying without an account, the user is told
by `showPlusDevicesSheet` (from `openPaywall`; never in onboarding, and not
when Habitt Sync opens the login page next anyway).

## On the server

`functions/src/access.ts` keeps `users/{uid}/meta/access` in step with RevenueCat:
`{active, expiresAt (null for lifetime), everPaid, renewsAt, trial, checkedAt}`. Both rules files read it
(see [realtime_sync.md](realtime_sync.md#access-habitt-plus)).

- `revenueCatWebhook`: called by RevenueCat on every event. The event only says who
  changed; the status is read again from RevenueCat, so repeated or late events do no harm.
  Anything but 200 makes RevenueCat send it again.
- `refreshPlusAccess`: called by the app right after buying.
- Both need the secret `REVENUECAT`: `{"apiKey": "sk_...", "webhookAuth": "..."}`.
- Sandbox purchases count, so TestFlight and Play testers can use sync.

## Deleting synced data, and the emails

`dailyRetention` runs every day at 09:00 (Rome). The rules are in `nextStep`
(`functions/src/retention.ts`), the texts in `functions/src/emails.ts` (English only).

| Who | Emails | Synced data deleted |
|---|---|---|
| Syncs without Plus, free period ends soon | up to 14 days before `config/sync.freeUntil` | - |
| Access ended, never paid | day 0, day 23 | day 30 |
| Access ended, ever paid | day 0, day 60, day 83 | day 90 |
| Trial or subscription about to renew | 2 to 3 days before, once per period | - |

- **Nobody's time starts before `freeUntil` has passed.** It starts on the day the job first sees that access ended, so a `freeUntil`
  far in the past still gives everyone the full 30 days.
- Nothing is deleted until the last email went out at least 7 days before. If emails fail,
  the deletion waits. People we don't write to (sync turned off, no confirmed address) are
  deleted without one.
- Before an email or a deletion the job asks RevenueCat again. If that fails, it does
  nothing and tries the next day.
- Getting Plus clears the countdown. The Firebase account and all local data always stay.
- Cancelled, lifetime and billing-problem subscriptions get no renewal email.
- State: `users/{uid}/meta/notices` `{endedAt, deleteAt, sent}`. The app shows `deleteAt`
  in the "sync is paused" dialog.
- Sent through a free Gmail account (`gmailSender`), because Habitt has no domain yet. Secret
  `GMAIL`: `{"user": "...@gmail.com", "appPassword": "..."}`. Replies go to the contact address
  in `privacy.md`.
- Gmail allows a personal account a few hundred emails a day at most. When it refuses, the
  run stops sending and the next day goes on, so a very large first day takes longer.
- With a domain, replace `gmailSender` by a service such as Resend and update the processor
  in `privacy.md`; nothing else depends on Gmail.

## Setting it up

1. **App Store Connect:** a subscription group with the monthly and yearly plan, the yearly
   one with a 1-week free introductory offer for new subscribers, and a non-consumable for lifetime.
2. **Play Console:** the yearly plan with a 7-day free-trial offer for new customers, and a one-time product for lifetime. The monthly donation subscription
   becomes Plus monthly; its subscribers keep their price.
3. **RevenueCat:** entitlement `plus` with all of these products, and the three packages in
   the current offering. Take the old €49.99 support product out of the offering.
4. **Gmail:** an account just for Habitt, with 2-Step Verification and an app password. In the
   Apple Developer portal, register its address under Sign in with Apple for Email
   Communication, otherwise people who hide their email don't get the emails.
5. **Firebase:** `firebase functions:secrets:set REVENUECAT` and
   `firebase functions:secrets:set GMAIL`, then deploy functions and both
   rules files. Storage rules read Firestore, which needs the IAM role
   `roles/firebaserules.firestoreServiceAgent` on Google's Storage service agent. An
   interactive deploy offers to grant it (say yes); `--non-interactive` skips it silently
   and then every upload is refused.
6. **RevenueCat webhook:** URL of `revenueCatWebhook`, Authorization header = `webhookAuth`.
7. Release the app and set `config/sync.freeUntil` to 15 to 20 days later. Whoever syncs
   without Plus gets an email about it the next morning, and is told in the app after
   updating. On that date syncing without Plus ends in every version.

## Testing

`flutter test test/widgets/paywall_page_test.dart test/widgets/theme_picker_test.dart
test/widgets/sound_picker_test.dart test/widgets/onboarding_flow_test.dart
test/providers/habitt_sync_two_devices_test.dart`, and `cd functions && npm test` (needs
the Java version the Firebase emulators ask for). Real purchases need a sandbox account
on a phone.

## Managing a subscription

The button on the profile card opens the subscriptions of this device's store:
Apple's own sheet on iOS (`AppStore.showManageSubscriptions`), Google Play's
subscription screen on Android (Play has no in-app sheet for it). A real
purchase from the other store opens RevenueCat's `managementURL` instead, since
it can only be cancelled there. Test purchases (`isSandbox`) always open this
device's store. Lifetime has no button.

