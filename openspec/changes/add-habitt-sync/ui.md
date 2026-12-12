# Habitt Sync UI: what exists and what gets redesigned

The Phase 1 screens work but are placeholders. They get redesigned (tasks 2.11–2.13) before anyone outside the team sees them (beta, 3.4). Nothing here is visible without `--dart-define=HABITT_SYNC=true`.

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
- Still to design: "confirm your email" page, the "Continue as <email>" state (Drive backup already signed in), error texts.

## Everything new in Phase 1

Files are in `lib/widgets/habitt_sync/`.

### Screens (bottom sheets)

| # | What | Shows | File |
|---|---|---|---|
| 1 | Sign-in options | Text, list: Google, Apple, email | `habitt_sync_sign_in.dart` |
| 2 | Continue with existing account | Button "Continue as …", link "Use another account" | `habitt_sync_sign_in.dart` |
| 3 | Email sign in / create account / password reset sent | 2 fields, button, 3 links | `habitt_sync_sign_in.dart` |
| 4 | Confirm your email | Text, button "I opened the link", links "Send again", "Use another account" | `habitt_sync_sheet.dart` |
| 5 | First set-up | Text, button "Set up", account card | `habitt_sync_sheet.dart` |
| 6 | Save your Recovery Code | Code card with Copy, checkbox, button. Also used for a new code and for starting over | `recovery_code_sheet.dart` |
| 7 | Unlock Habitt Sync (new device) | List: link with another device, Recovery Code, "I don't have either"; account card | `habitt_sync_sheet.dart` |
| 8 | Link with another device (new device) | QR code, or 8-character code; link to switch | `pairing_sheets.dart` |
| 9 | Link another device (linked device) | Camera with QR scanner, or code field and button; link to switch; "camera can't be used" state | `pairing_sheets.dart` |
| 10 | Compare the number (both devices, code only) | 6 digits, No / Yes, then "confirm it on the other device" | `pairing_sheets.dart` |
| 11 | Linking failed | Error, button "Try again" | `pairing_sheets.dart` |
| 12 | Habitt Sync is on (main page once linked) | Status and email, list: link another device, Recovery Code; list: add Google / Apple / password; list: disconnect, delete account | `habitt_sync_sheet.dart` |
| 13 | View Recovery Code | Code card, button "Make a new code"; "changed on another device" state | `recovery_code_sheet.dart` |
| 14 | Loading and "couldn't connect" states of the main sheet | Spinner; error and "Try again" | `habitt_sync_sheet.dart` |

### Dialogs

| # | What | File |
|---|---|---|
| 15 | Enter Recovery Code | `recovery_code_sheet.dart` |
| 16 | Start over (red button) | `habitt_sync_confirm_dialog.dart` |
| 17 | Add a password (password field) | `habitt_sync_confirm_dialog.dart` |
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
| 26 | Popups (existing component, new texts): Device linked, Email sent, Not confirmed yet, Sign-in added, account deleted | `habitt_sync_sheet.dart` |

### Changes outside Habitt Sync

| # | What | Where |
|---|---|---|
| 27 | "Habitt Sync" row at the top of Backup & Sync | `lib/widgets/sheets/backup_sheet.dart` |
| 28 | Long labels in profile rows now wrap instead of overflowing. The only change visible with the flag off | `lib/widgets/profile/profile_options.dart` |
| 29 | System camera question and its text; system Google and Apple sign-in windows | Native, only the camera text is ours |
| 30 | Emails: confirm address, reset password, and the web pages their links open | Firebase console → Authentication → Templates |

## Fewer steps (redesign)

- New device: show the QR code right on "Unlock Habitt Sync" (7 and 8 become one screen), with "Use a code instead" and "Use Recovery Code" below it.
- On a second iPhone or iPad with the same iCloud account nothing is asked at all (D3, already built).

## Coming later, needs design too

- **Phase 2:** sync status and "last synced", list of linked devices with remove, switching between Drive / iCloud / Habitt Sync, "which data do you want to keep" dialog, "Unlock Habitt Sync" hint on the home page, warning in Drive's Delete account that it also deletes Habitt Sync data.
- **Phase 4:** "free until" note.
- **Phase 5:** paywall, 30/7/1-day notices, "access ended" message.
