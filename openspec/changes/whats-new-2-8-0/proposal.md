# Proposal

## Why

2.8.0 brings optional days, new Insights and the paid tier Habitt Plus. Existing users only find out if they read the store notes. Earlier supporters already have Plus and should hear that, not a sales pitch.

## What Changes

- The "What's new" popup comes back with **two screens** (it was five for 2.5.0, and is off now):
  1. **Optional on the days you choose**, for everyone, with the weekday picker as its picture.
  2. **Habitt Plus**, with Insights as its picture. The text depends on the user: without Plus, syncing without Plus, or with Plus.
- The main button on screen 2 opens **Insights**, not the paywall. Without Plus that page shows the user's own recap and an unlock button.
- New users never see it: finishing onboarding marks it as seen. This replaces the fixed join-date cutoff.
- It waits while the Plus status is unknown, and never shares a day with the review request for people without Plus.
- **Open, needs the owner's answer:** screen 2 for people with Plus replaces the separate thank-you popup (`plus_thanks_flow.dart`). See D5 and `mockup.png`.

**Not included:** a third screen, prices or a buy button in the popup, a "What's new" entry in Settings, server or store changes.

## Capabilities

### New Capabilities
- `whats-new-popup`: who sees the popup, when, and what it says.

## Impact

- Code: `lib/util/whats_new*.dart`, `lib/widgets/dialogs/whats_new_dialog.dart`, `lib/widgets/whats_new/`, `lib/services/ask_budget.dart`, `lib/pages/onboarding/onboarding_pages.dart`, `lib/pages/home_page.dart`, and with D5 `lib/util/plus_thanks_flow.dart` and `paywall_page.dart`.
- Text: new ARB keys in all languages, the old `whatsNew*` keys go.
- Docs: `docs/habitt_plus.md`, `docs/support_asks.md`, `docs/advanced_stats.md`.
