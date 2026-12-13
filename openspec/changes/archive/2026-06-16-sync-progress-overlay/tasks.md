## 1. BackupProvider — Preflight & Progress Fields

- [x] 1.1 Add fields to `BackupProvider`: `int _syncTotalDeltas`, `int _syncCurrentDelta`, `bool _syncHasBackup`, `bool _syncIsUploading`, `double _syncProgress` — all with public getters
- [x] 1.2 Add `_computeSyncComposition()` private method: lists pending deltas and checks for newer backup, sets `_syncTotalDeltas`, `_syncHasBackup`, and returns the computed `totalWeight` (overhead=1, backup=10, each delta=1, upload=2)
- [x] 1.3 Call `_computeSyncComposition()` at the start of `performSync` (before setting `syncState = SyncState.syncing`), store `totalWeight` locally for progress calculations in that sync cycle
- [x] 1.4 Add `_advanceProgress(double phaseWeight, double totalWeight)` helper that sets `_syncProgress` and calls `notifyListeners()`
- [x] 1.5 In `_fullSyncPath`: call `_advanceProgress` after metadata fetch (overhead done), after backup download (backup done), and after upload
- [x] 1.6 In `_downloadAndApplyPendingDeltas`: decrement `_syncCurrentDelta` and call `_advanceProgress` after each delta is applied; set `_syncIsUploading = false` during this phase
- [x] 1.7 In `_uploadDeltaToCloud`: set `_syncIsUploading = true` and `notifyListeners()` at entry; reset to false on return
- [x] 1.8 Reset all progress fields to zero/false in `_onSyncSuccess` after setting `syncState = SyncState.success`

## 2. Preferences — Upload Activity Toggle

- [x] 2.1 Add `static const String _kShowUploadActivityKey = 'show_upload_activity'` to `PreferencesProvider`
- [x] 2.2 Add `bool _showUploadActivity = true` field with public getter `showUploadActivity`
- [x] 2.3 Load preference in `PreferencesProvider.init()` from SharedPreferences (default true)
- [x] 2.4 Add `setShowUploadActivity(bool value)` method that persists and calls `notifyListeners()`
- [x] 2.5 Add "Show upload activity" toggle row in the Preferences section of settings UI (same pattern as existing preference toggles)

## 3. Localization Strings

- [x] 3.1 Add to all ARB files (at bottom): `syncOverlayTitleSyncing`, `syncOverlayTitleUploading`, `syncOverlayTitleUpToDate`
- [x] 3.2 Add: `syncOverlayUpdatesRemaining` with placeholder `{count}` → "{{count}} updates remaining..."
- [x] 3.3 Add: `syncOverlayDownloadingBackup`, `syncOverlayUploadingChanges`
- [x] 3.4 Run `flutter gen-l10n` to regenerate the localization files

## 4. SyncProgressOverlay Widget

- [x] 4.1 Create `lib/util/sync_progress_overlay.dart` — static class with `OverlayEntry? _entry`, `show(BuildContext)`, `_dismiss()` methods (same pattern as `hold_complete_tip.dart`)
- [x] 4.2 Implement `_SyncProgressOverlayWidget` stateful widget: reads `BackupProvider` via `ListenableBuilder`, no close button, `IgnorePointer(ignoring: false)` so taps pass through
- [x] 4.3 Pill shape: `ShapeDecoration` with `StadiumBorder`, same padding/shadow as `HoldCompleteTip`
- [x] 4.4 Left icon: small rotating sync icon (or existing SVG) in a circle — switches to checkmark on success
- [x] 4.5 Title text: shows `syncOverlayTitleSyncing` or `syncOverlayTitleUploading` based on `bp.syncIsUploading`; switches to `syncOverlayTitleUpToDate` on success
- [x] 4.6 Body text: shows `syncOverlayUpdatesRemaining(count: bp.syncCurrentDelta)` during delta phase; `syncOverlayDownloadingBackup` during backup phase; `syncOverlayUploadingChanges` during upload phase
- [x] 4.7 Progress bar: determinate `LinearProgressIndicator` with `value: bp.syncProgress` during download phases; switches to `value: null` (indeterminate) during upload phase (`bp.syncIsUploading == true`)
- [x] 4.8 Success state: when `bp.syncState == SyncState.success`, animate content to success view, start 1.2s timer, then call `_dismiss()` which calls `_entry?.remove()`
- [x] 4.9 Error state: when `bp.syncState == SyncState.error`, call `_dismiss()` immediately (no success flash)
- [x] 4.10 Animate in/out: same `FadeTransition` + `SlideTransition` (begin `Offset(0, -0.35)`) + `ScaleTransition` (begin 0.94) as `HoldCompleteTip`

## 5. Wire Up in home_page.dart

- [x] 5.1 Remove the existing `TweenAnimationBuilder` + `LinearProgressIndicator` block from `home_page.dart`
- [x] 5.2 In `home_page.dart` `build()`, watch `BackupProvider`; when `syncState` transitions to `SyncState.syncing` AND (`syncTotalDeltas > 0 || syncHasBackup || (syncIsUploading && showUploadActivity)`), call `SyncProgressOverlay.show(context)`
- [x] 5.3 Use a `ref`/listener pattern (e.g., `didChangeDependencies` or `addPostFrameCallback`) to trigger `show()` reactively without calling it on every rebuild — guard with `_entry == null` check (same as `HoldCompleteTip`)
