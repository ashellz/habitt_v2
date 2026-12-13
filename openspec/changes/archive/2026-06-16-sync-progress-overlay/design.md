## Context

`BackupProvider` orchestrates multi-phase sync cycles: key sync → check for newer full backup → download pending deltas → upload own delta. This can take 15–20 seconds when multiple deltas are pending. The only user-visible indicator is a `LinearProgressIndicator` at the top of `home_page.dart` that is indeterminate, near-zero contrast, and carries no text. Users watch habits complete one by one from incoming deltas with no explanation.

The existing `hold_complete_tip.dart` and `status_overlay_popup.dart` establish a pill-shaped overlay pattern (slide+fade+scale animation, `OverlayEntry` inserted at root) that is already understood by users. This design reuses that pattern.

## Goals / Non-Goals

**Goals:**
- Surface sync phase, progress, and delta count to the user in a non-blocking pill overlay
- Single persistent overlay that stays up through the full cycle (no separate overlay per phase)
- Progress bar weighted by operation cost: backup = 10 units, each delta = 1 unit, overhead + upload = fixed slices
- Body text counts down pending deltas in real time
- Upload phase uses indeterminate pulse animation (no byte-level Drive progress available)
- Overlay only shown when there is real incoming work (deltas or full backup); upload-only silent syncs gated by preference
- Brief "Up to date" success flash on same pill before dismissal

**Non-Goals:**
- Blocking the UI during sync (users can still interact freely)
- Per-byte upload progress (Drive API does not expose this)
- Surfacing sync errors in this overlay (existing error notification system handles that)

## Decisions

### D1: Single persistent overlay vs. per-phase overlays

**Decision:** One overlay, content updates in place.

**Rationale:** Phase transitions within a sync feel like one continuous operation to the user. Dismissing and re-showing between phases would feel choppy and draw more attention than necessary. The progress bar filling continuously across phases communicates a single job completing.

**Alternative considered:** Separate overlay per phase (download, then upload). Rejected — seams between overlays feel disconnected and require coordination logic to avoid flicker.

---

### D2: Weight-based progress allocation

**Decision:** Assign weights to phases, compute each segment's bar proportion as `weight / totalWeight`.

```
Overhead:     weight 1   (key sync, file listing)
Full backup:  weight 10  (download + merge)
Each delta:   weight 1   (download + apply)
Upload:       weight 2   (encrypt + upload)
```

`totalWeight` is computed during a preflight step at the start of `performSync` by listing files and counting pending deltas before any work begins. This lets the overlay draw the bar with correct proportions from the first frame.

**Rationale:** Reflects user-perceived cost. A full backup restore feels ~10× heavier than one delta, and this shows in the bar. The ratio naturally emerges from the weights without needing an explicit constant.

**Alternative considered:** Phase-based fixed percentages (overhead=10%, backup=60%, etc.). Rejected — fixed percentages break down when there are many deltas (e.g., 15 deltas with fixed 30% total = 2% each, barely visible).

---

### D3: Preflight listing before sync state changes

**Decision:** At the start of `performSync`, list backup files and pending delta count *before* setting `syncState = SyncState.syncing`. Store results as `_syncTotalDeltas` and `_syncHasBackup` on the provider.

**Rationale:** Overlay needs the composition upfront to draw the correct bar proportions. Listing after entering syncing state would mean the first few frames show a bar with unknown total, causing a jarring resize when the total is discovered.

**Alternative considered:** Start with indeterminate bar and switch to determinate once counts are known. Rejected — adds animation complexity and the listing is fast (usually <1s on a live connection).

---

### D4: Upload toggle scope

**Decision:** The preference `showUploadActivity` (default: on) gates the overlay only for **upload-only** `SyncMode.uploadOnly` syncs (the debounced auto-syncs after habit changes). When a full sync cycle completes its download phase and transitions to upload, the overlay remains visible regardless of the toggle — it was already showing for the download and hiding it mid-cycle would be jarring.

**Rationale:** Upload-only syncs are frequent and silent by design. The toggle lets users opt out of upload noise without losing the download visibility that solves the core problem.

---

### D5: Overlay placement and architecture

**Decision:** `SyncProgressOverlay` is a static utility class (same pattern as `HoldCompleteTip`) with a single `OverlayEntry`. It reads `BackupProvider` state via a `Consumer`/`ListenableBuilder` inside the overlay widget to update continuously without requiring the overlay to be replaced.

`home_page.dart` calls `SyncProgressOverlay.showIfNeeded(context)` when `syncState` transitions to `SyncState.syncing` and there is incoming work (`syncTotalDeltas > 0 || syncHasBackup`). The overlay manages its own lifecycle and dismisses itself on success/error.

**Rationale:** Keeps home_page.dart thin. The overlay is self-contained and doesn't require the page to orchestrate phase transitions.

## Risks / Trade-offs

- **Preflight adds ~200–500ms to sync start** (one extra Drive file listing). Mitigation: the listing is already done internally in `_downloadAndApplyPendingDeltas`; we pull it earlier. For the full backup path, we already list files in `_checkAndApplyNewerBackup`. No new network calls needed — just reorder and surface the results.

- **Progress jumps if a delta fails and is skipped.** The bar will advance the failed delta's weight even though nothing was applied. Mitigation: mark failed deltas as applied (existing behavior) and still advance the counter — the user sees progress regardless.

- **Overlay shown during compaction** (20 deltas → full backup). This is a heavyweight operation and the overlay correctly reflects it. No special handling needed.

## Migration Plan

No data migration. The new `showUploadActivity` preference defaults to `true` so existing users see no behavior change. The `LinearProgressIndicator` is removed from `home_page.dart` and replaced with the overlay call.

## Open Questions

- Should the success flash say "Up to date" or just show a checkmark icon with no text? (Minor — decide at implementation time based on pill width constraints.)
