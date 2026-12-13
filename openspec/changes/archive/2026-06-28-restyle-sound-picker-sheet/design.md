## Context

`sound_picker_sheet.dart` currently renders a bespoke floating card via `showDialogSheet`, with per-option leading icons (star/smartphone/music/layers), a check on the right, and a bottom "OK" button; `showSoundPickerSheet` returns `Future<String?>` which the two callers store in a draft. The app's standard sheet pattern is `AppLanguageSheet` (`lib/widgets/sheets/app_language_sheet.dart`) + `LanguageOptionWidget` + the `showModalBottomSheet` wrapper in `language_setting.dart`:

- Presentation: `showModalBottomSheet(backgroundColor: cp.isDark ? cp.habitBg : cp.bg, barrierColor: cp.greyText.darken().withOpacity(0.3), isScrollControlled: true)`.
- Body: `ConstrainedBox(maxHeight: screenH - 59 - 16)` → `SingleChildScrollView` → `Container(padding: fromLTRB(16,20,16,28))` → `Column(spacing 20)` of [top bar, options column (`spacing 10`)].
- Top bar: back arrow (`back.svg`) left, centered title (size 22, w500), `SizedBox(width: 66)` to balance.
- Option row (`LanguageOptionWidget`): `SizedBox(height: 46)` → pill `AnimatedContainer` (radius 100; selected → border `cp.main@0.2`, fill `cp.main@0.1`) → transparent no-splash `ElevatedButton` → `Row(spaceBetween)` of [leading flag/icon + label (size 15, w500)] and [animated check (`check-on-{dark,light}.svg`) shown when selected].

The language sheet applies the choice live on tap (`setLocale`) and has no confirm button; the back arrow just closes.

## Goals / Non-Goals

**Goals:**
- Make the sound picker visually identical to the language sheet's sheet/rows, minus the leading icon.
- Preserve every existing behavior: option set + order, inherit option, in-app preview (and no-preview for System Default / inherit), deferred-save.
- Match the language sheet's apply-on-tap interaction (no confirm button).

**Non-Goals:**
- No change to the sound catalog, ordering, channels, persistence, scheduling, or ARB strings.
- No change to where/how the selection is ultimately saved (still deferred to Save / habit save).
- Not adding preview for System Default (there is no asset for it).

## Decisions

### 1. Apply-on-tap via an `onSelected` callback (not a return value)
To mirror the language sheet (live apply, no confirm button) while keeping the in-app preview (which requires the sheet to stay open), the picker reports each tap through a callback instead of returning one value on close.

```dart
Future<void> showSoundPickerSheet({
  required BuildContext context,
  required String selectedKey,
  required ValueChanged<String> onSelected,
  bool allowInherit = false,
});
```

The sheet keeps internal `_selected` for the check/highlight and preview, and calls `onSelected(key)` on each tap. Callers update their existing drafts:
- `notification_settings_page.dart`: `onSelected: (k) { if (k != inheritKey) setState(() => _draftSoundKey = k); }`
- `habit_sheet.dart`: `onSelected: (k) => sp.habitSoundKey = (k == inheritKey ? null : k)`

- *Alternative considered:* keep `Future<String?>` and commit `_selected` on the back button. Rejected — scrim/drag dismissal would silently drop the selection, and it doesn't match the language sheet's live-apply model. The callback removes that ambiguity (whatever was last tapped is already applied to the draft; closing just closes).
- *Trade-off:* the picker no longer "cancels." This matches the language sheet exactly (tapping a language is immediate). Drafts are still deferred, so nothing is persisted/rescheduled until the user Saves — a stray tap is undone by leaving the settings page without saving (global) or the habit sheet without saving (per-habit).

### 2. New `SoundOptionWidget` mirroring `LanguageOptionWidget`
Extract a row widget under `lib/widgets/notification/` so the sheet body stays a thin list, consistent with how the language sheet composes `LanguageOptionWidget`. It is a leaf row: label + animated check, pill container, transparent no-splash button. It takes `label`, `isSelected`, and `onTap`; it does NOT own selection/preview state (the sheet does). No leading icon.

- *Why a separate file:* matches the project's widget-structure convention (a reusable row with meaningful styling/animation gets its own file under the page's widget folder) and parallels `LanguageOptionWidget`.

### 3. Presentation moves from `showDialogSheet` to the language-sheet wrapper
`showSoundPickerSheet` calls `showModalBottomSheet` with the same `backgroundColor`/`barrierColor`/`isScrollControlled` as the language sheet, computing `maxSheetHeight = MediaQuery.of(context).size.height - 59 - 16` internally (callers don't pass it). Body matches the `ConstrainedBox → SingleChildScrollView → Container(padding) → Column` structure.

The top bar follows the **habit sheet** layout: a `Stack` of a `Row(spaceBetween)` [left `back.svg` button, right `NewDefaultButton.primarySmall(label: loc.done)`] over a `Center(Text)` title (`notificationSoundSettingTitle`, size 22, w500). Both the back button and the Done button just `Navigator.pop(context)` — no value, no extra action, since selection already applied on tap. (`loc.done` already exists.)

### 4. Keep `notificationSoundDisplayName` and preview logic as-is
Display names (App Default / System Default / position-based "Sound N") and `NotificationSounds.pickerOrder` / `isPreviewable` are reused unchanged. Preview still routes through `SoundPreviewPlayer`; non-previewable taps call `stop()`.

## Risks / Trade-offs

- [Removing "cancel" semantics] → drafts are deferred, so an unwanted tap is discarded by not saving; acceptable and matches the language sheet.
- [Leading icons dropped lose the App/System visual cue] → user explicitly wants no leading icon; the distinct labels ("App Default", "System Default") carry the meaning. Acceptable.
- [Callback API change touches both call sites] → only two callers; both already hold drafts, so the change is mechanical.
- [Sheet height/scroll with ~12 options] → the language sheet's `SingleChildScrollView` + `maxSheetHeight` already handles longer lists; reused as-is.

## Open Questions

- None blocking. If the user later prefers an explicit confirm button over apply-on-tap, the callback can be swapped back to a returned value — but apply-on-tap is the faithful match to the language sheet they referenced.
