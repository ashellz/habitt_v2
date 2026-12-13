## Why

The notification sound picker (`lib/widgets/notification/sound_picker_sheet.dart`) was built with a bespoke look — a floating bordered card, a per-option leading icon, and a bottom "OK" confirm button. It doesn't match the app's standard bottom-sheet pattern used everywhere else (e.g. `AppLanguageSheet`), so it feels out of place. The user wants the sound selection to look and behave like the language sheet — same presentation, top bar, and pill-style option rows — but **without a leading icon** (the language sheet shows a country flag there).

## What Changes

- Restyle the sound picker to the app's standard sheet pattern, mirroring `AppLanguageSheet` + `LanguageOptionWidget`:
  - Present via `showModalBottomSheet` using the app background (`cp.habitBg`/`cp.bg`), standard barrier, and `isScrollControlled`, constrained to `maxSheetHeight` (`screenHeight - 59 - 16`) inside a `SingleChildScrollView`.
  - Top bar: left back arrow (`back.svg`) that closes the sheet, centered title, balanced trailing space.
  - Each option becomes a **pill row** (rounded-100 `AnimatedContainer`, tinted border/fill when selected) with the label on the left and an **animated check** (`check-on-dark/light.svg`) on the right. **No leading icon** (the flag slot is dropped, not replaced).
- Change the interaction to **apply-on-tap** (like the language sheet): tapping a row selects it, plays the in-app preview, and reports the choice via a callback — there is no bottom confirm button. **BREAKING** (internal API): `showSoundPickerSheet` switches from returning `Future<String?>` to taking a `required ValueChanged<String> onSelected` callback; the two callers (`notification_settings_page.dart`, `habit_sheet.dart`) update their drafts inside that callback.
- Preserve all existing behavior: App Default / System Default / numbered options and order, the per-habit "Use global default" (inherit) option, in-app preview (and "no preview" for System Default / inherit), and the deferred-save model (selection updates a draft; nothing reschedules until Save / habit save).
- Extract a `SoundOptionWidget` (mirroring `LanguageOptionWidget`) under `lib/widgets/notification/`.

## Capabilities

### New Capabilities
- `sound-picker-ui`: presentation and interaction of the notification sound picker sheet — standard bottom-sheet styling, pill option rows without a leading icon, apply-on-tap with live preview, and the option set/ordering it must show.

### Modified Capabilities
<!-- None. The sound catalog, channels, persistence, and scheduling are unchanged; this is presentation + the picker's selection-callback contract only. -->

## Impact

- **Widgets:** rewrite `lib/widgets/notification/sound_picker_sheet.dart`; new `lib/widgets/notification/sound_option_widget.dart`.
- **Callers:** `lib/pages/other_pages/notification_settings_page.dart` and `lib/widgets/sheets/habit_sheet.dart` adopt the callback-based `showSoundPickerSheet`.
- **Unchanged:** `notification_sounds.dart` (catalog/order/preview helpers), `sound_preview_player.dart`, scheduling, channels, persistence, ARB strings (`notificationSoundDisplayName` and its keys are reused as-is).
- **Assets:** reuses existing `back.svg` and `check-on-dark/light.svg`.
- No data, persistence, or platform changes.
