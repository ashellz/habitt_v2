# Habitt Sync UI: what exists and what gets redesigned

The Phase 1 screens work but are placeholders. They get redesigned (tasks 2.11–2.13) before anyone outside the team sees them (beta, 3.4). Nothing here is visible in a build with `--dart-define=HABITT_SYNC=false`.

## Rules for the redesign

- Use the app's own pieces: `NewDefaultButton`, `NewDefaultTextField` (has a `title` label above the field and the eye icon for passwords), `NewDefaultDialog`, `AnimatedCheckbox`, `ProfileOption`, `StatusOverlayPopup`. No Material defaults.
- Font Satoshi (the app theme's font) and the sizes used in the app and in Figma. No new sizes without a design.
- Colours from `ColorProvider`, so dark mode and accent themes work.
- All texts in the 8 ARB files.

## Figma: account screens

File `O6558bnOyzKvYd5JQBvKtk` (Habit-Tracker_v2). These are full pages, they replace the sign-in part of the Habitt Sync sheet.

| Figma page | Light | Dark | Replaces |
|---|---|---|---|
| Login | `150:11447` | `151:16836` | "Sign in with Google / Apple / email" list and the email form |
| Sign up | `151:13077` | `151:17219` | "New here? Create an account" switch in the same form |
| Forgot password | `151:13580` | `151:17963` | "Forgot password?" link, which today mails right away with no page of its own |
| Reset password | `151:13995` | `151:17598` | Nothing yet: the link in the email opens a Firebase page in the browser. **Not used in v1**; only needed if the reset moves into the app |

Shared look: gradient background, one rounded card (white, near-black in dark mode), title 32 medium, field labels 13, fields 16, main button 18 medium, provider buttons 16 medium, small links 13 medium.

To change in the designs when building them:

- **Facebook button → "Continue with Apple".** We have no Facebook sign-in, and Apple requires its own button next to Google's.
- **"Name" stays** in sign-up (owner). It is the app's existing name, shown in the greeting on the home page and on the profile: same pref `name`, filled in already if the user has one, and never overwritten with an empty value.
- **No "Remember me"**: the app always stays signed in.
- Built as one page (`HabittAccountPage`), opened from the Backup & Sync screen when nobody is signed in; the Habitt Sync sheet follows once the account can be used. Differences to Figma: a back arrow on Login and Sign up too (iPhones have no back button), "Forgot password?" on the right since "Remember me" is gone. After signing up, the login page opens with the new email and password filled in and a "Confirm your email" dialog over it, with one button ("Got it"). Logging in before opening the link sends a new link and shows the dialog again. Nobody is signed in until the address is confirmed. Errors are red text under the fields.
- Still to design: the "Continue as <email>" state (Drive backup already signed in), which is a button in the Habitt Sync sheet for now.

## Choosing a sync option (D11, task 2.16)

The Backup & Sync screen while nothing is connected:

| Option | Look | Says (idea, not final) | Needs | Tap |
|---|---|---|---|---|
| **Habitt Sync** | Big, eye-catching card on top, in the style of `lib/widgets/profile/get_premium_widget.dart` (picture background, white text, small animation, card grows into the next page) | "Real-time sync on all your devices" | "Account needed" | Login page. If Drive is already connected: one tap "Continue as …" |
| **Google Drive** | Plain card, Google Drive logo | "Saves to your own Drive" | "No Habitt account, just connect Google" | Connects as today |
| **iCloud** (only where the app offers it today, iPhone/iPad) | Plain card, iCloud logo | "Saves to your own iCloud" | "No Habitt account, just connect iCloud" | Connects as today |

- As few words as possible: logo, name, one short line, one small label for what it needs.
- Only one option is on at a time. Once one is on, the screen shows that one's status and a way to switch.
- Local backups and Import from other apps stay below, clearly separate from the sync options.
- No "Free during launch" and no "Live" label: the owner removed both in the mockup (2026-12-13).
- **Habitt Sync card (owner picked style B, 2026-12-13):** no illustration. The card background is the Habitt logo gradient (below), `linear-gradient(135deg, #1473E1 -11%, #0184C0 36%, #00D683 112%)`, darker blue towards the bottom (`rgba(3,50,130)` from 0 at 30% to .46 at 100%), with a large white sync logo at 24% opacity cut off at the right edge. The connected card uses the same look. Same card in light and dark mode.
- **Habitt Sync logo:** two round arrows with a check, on a white circle, in the Habitt logo gradient: top left to bottom right, `#1473E1` at 0%, `#0184C0` at 38%, `#00D683` at 100% (colours from the owner, direction and middle point measured from `assets/images/icon-dark-ios.png`). In front of the name "Habitt Sync" on every screen. Not the Firebase logo: users don't know it and it is another company's brand.
- Built (2.16), what the mockup doesn't show:
  - On Android there is no iCloud, so Google Drive is one wide card.
  - Signed in but not finished: the big card's button says "Set up", "Unlock Habitt Sync" or "Try again", with the email below.
  - Drive or iCloud connected: the small Habitt Sync card on top (opens Habitt Sync), the usual Drive/iCloud controls below. This becomes the way to switch (2.6).
  - The Habitt Sync sheet closes once the device is linked, because this screen shows the linked state.
  - Account opens a small sheet with the email, Disconnect and Delete account.
- Mockup, light and dark: not connected, connected, and "Which data do you want to keep?" (D12): https://claude.ai/artifact/5BQfrZFJmwp6idHebLMnuW. Small grey text in it is slightly darker than `greyText` so it stays readable.

## Logos (task 2.15)

Every sign-in option has its logo in front. `assets/images/new-svg/google.svg` exists (the backup screen draws it in grey; sign-in buttons show Google's colours, as in Figma). `apple.svg` and `mail.svg` are there too (from the owner); `apple.svg` is near-black, so colour it with `cp.text` for dark mode. On the Figma login page email is a form and not a button, so the mail icon is only needed where email is a button.

## Everything new in Phase 1

Files are in `lib/widgets/habitt_sync/`.

### Screens (bottom sheets)

| # | What | Shows | File |
|---|---|---|---|
| 1 | Login and sign up (page, 2.11) | Email form, Google, Apple | `habitt_account_page.dart` |
| 2 | Continue with existing account | Button "Continue as …", link "Use another account" | `habitt_sync_sheet.dart` |
| 3 | Forgot password (page, 2.11) | Email field, button; then "link sent" | `habitt_account_page.dart` |
| 4 | Confirm your email (dialog over the login page, 2.11) | Text, button "Got it" | `habitt_account_page.dart` |
| 5 | ~~First set-up~~ removed (owner, 2026-12-14): logging in with a new account goes straight to 6. Another account, or deleting this one, is possible once it's set up (Account) | | |
| 6 | Save your Recovery Code | Code card with Copy, checkbox, button. Also used for a new code and for starting over | `recovery_code_sheet.dart` |
| 7 | Unlock Habitt Sync (new device) | QR code, or 8-character code, link to switch; list: Recovery Code, "I don't have either"; account card | `habitt_sync_sheet.dart`, `pairing_sheets.dart` (`LinkThisDevice`) |
| 8 | ~~Link with another device (new device)~~ now part of 7 (2.13) | | |
| 9 | Link another device (linked device) | Camera with QR scanner, or code field and button; link to switch; "camera can't be used" state | `pairing_sheets.dart` |
| 10 | Compare the number (both devices, code only) | 6 digits, No / Yes, then "confirm it on the other device" | `pairing_sheets.dart` |
| 11 | Linking failed | Error, button "Try again" | `pairing_sheets.dart` |
| 12 | Habitt Sync is on (on the Backup & Sync screen, 2.16) | Status card, linked devices with "Link another device", list: Recovery Code, Account, Switch sync option; Account sheet: disconnect, delete account | `habitt_sync_hero.dart`, `linked_devices_card.dart`, `habitt_sync_linked.dart` |
| 13 | View Recovery Code | Code card, button "Make a new code"; "changed on another device" state | `recovery_code_sheet.dart` |
| 14 | Loading and "couldn't connect" states of the main sheet | Spinner; error and "Try again" | `habitt_sync_sheet.dart` |

### Dialogs

| # | What | File |
|---|---|---|
| 15 | Enter Recovery Code | `recovery_code_sheet.dart` |
| 16 | Start over (red button) | `habitt_sync_confirm_dialog.dart` |
| 17 | ~~Add a password~~ removed | |
| 18 | Disconnect Habitt Sync | `habitt_sync_confirm_dialog.dart` |
| 19 | Delete account (red button; password field for email accounts) | `habitt_sync_confirm_dialog.dart` |

### Small pieces

| # | What | File |
|---|---|---|
| 20 | Sheet frame: back arrow, centred title, grey description | `habitt_sync_frame.dart` (`HabittSyncFrame`) |
| 21 | Rounded card with rows and dividers | `HabittSyncCard` |
| 22 | Grey text link | `HabittSyncLink` |
| 23 | Red error text | `HabittSyncError` |
| 24 | Recovery Code card | `RecoveryCodeCard` |
| 25 | QR code (always black on white), camera view, big code/number text | `pairing_sheets.dart` |
| 26 | Popups (existing component, new texts): Device linked, Email sent, Not confirmed yet, account deleted | `habitt_sync_sheet.dart` |

### Changes outside Habitt Sync

| # | What | Where |
|---|---|---|
| 27 | Backup & Sync with the three options (2.16) | `lib/widgets/sheets/backup_sheet.dart`, `lib/widgets/backup/sync_options_section.dart` |
| 28 | Long labels in profile rows now wrap instead of overflowing. The only change visible with the flag off | `lib/widgets/profile/profile_options.dart` |
| 29 | System camera question and its text; system Google and Apple sign-in windows | Native, only the camera text is ours |
| 30 | Emails: confirm address, reset password, and the web pages their links open | Firebase console → Authentication → Templates |

## Fewer steps (redesign)

- New device: the QR code is right on "Unlock Habitt Sync" (2.13, done), with "Use a code instead" and "Use Recovery Code" below it.
- On a second iPhone or iPad with the same iCloud account nothing is asked at all (D3, already built).

## New in Phase 2 (built 2026-12-14)

| # | What | Shows | File |
|---|---|---|---|
| 31 | Which data do you want to keep? (dialog, from the mockup) | Keep both (preselected), Habitt Sync and This phone with number of habits and last change; Continue. Tapping a card only selects it | `keep_data_dialog.dart` |
| 32 | Status on the card | "Everything is up to date", "Syncing", "Last synced: 5 min ago", "Not synced yet", "Choose which data to keep". Tapping asks the question or tries again | `habitt_sync_hero.dart` |
| 33 | Linked devices | Name and last seen, "This phone" for this one; tapping another one asks to remove it | `linked_devices_card.dart` |
| 34 | Switch sync option (sheet) | One sentence and the Drive / iCloud cards | `switch_sync_option.dart`, `lib/widgets/backup/cloud_options.dart` |
| 35 | Switch to Habitt Sync? (dialog, when Drive or iCloud is on) | One sentence, Cancel / Continue | `switch_sync_option.dart` |
| 36 | Automatic backups in Local Backups | List, tap to restore. Only with the flag on | `local_backup_sheet.dart` |
| 37 | Sync settings and profile | No sync speed setting any more (Drive and iCloud always use the fast timing); the section only shows when there is a Health device to choose; the profile shows its email | `sync_settings.dart`, `profile_top_part.dart` |

## Coming later, needs design too

- **Phase 2:** "Unlock Habitt Sync" hint on the home page.
- **Phase 4:** "free until" note.
- **Phase 5:** paywall, 30/7/1-day notices, "access ended" message.
