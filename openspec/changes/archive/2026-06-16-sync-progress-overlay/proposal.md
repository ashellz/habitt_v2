## Why

When a sync arrives with deltas from another device, habits visibly complete one by one over 15–20 seconds while the user has no indication anything is happening — the only existing indicator is a thin, near-invisible progress bar with zero contrast and no text. Users are confused and the experience feels broken.

## What Changes

- Replace the invisible `LinearProgressIndicator` on `home_page.dart` with a pill-shaped overlay widget that slides in from the top during active sync
- The overlay shows a live, weighted progress bar that fills continuously through all sync phases (overhead → backup if any → deltas → upload)
- Body text updates per phase: counts down delta updates remaining ("3 updates remaining..." → "2..." → "1..."), shows phase descriptions for backup/upload
- Title switches from "Syncing" to "Uploading" when entering the upload phase
- Upload phase uses an indeterminate pulsing animation (no byte-level progress available from Drive API)
- Overlay transitions into a brief success state ("Up to date" + checkmark) then slides out on completion
- Overlay is only shown when there is real work: pending deltas or a full backup to download; upload-only silent syncs are gated by a new user preference
- New preference toggle "Show upload activity" (default on) added under existing Preferences section
- `BackupProvider` gains new observable fields: `syncProgress`, `syncTotalDeltas`, `syncCurrentDelta`, `syncPhase`, and a preflight step that determines the phase composition before starting

## Capabilities

### New Capabilities

- `sync-progress-overlay`: Persistent pill overlay widget that communicates sync state, phase, and weighted progress to the user throughout a full sync cycle

### Modified Capabilities

- (none — BackupProvider changes are additive; no existing spec-level behavior changes)

## Impact

- `lib/pages/home_page.dart` — replaces thin LinearProgressIndicator with SyncProgressOverlay
- `lib/providers/backup_provider.dart` — additive fields and preflight logic; no sync behavior changes
- `lib/util/sync_progress_overlay.dart` — new file
- `lib/providers/preferences_provider.dart` — new `showUploadActivity` preference key
- `lib/l10n/` — new localization strings for all progress phase messages and overlay text
- No new dependencies
