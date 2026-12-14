## Why

The current emoji selection flow requires users to manually type an emoji into a text field, which is unintuitive and device-keyboard-dependent. Replacing it with a dedicated emoji picker (`emoji_picker_flutter`) gives users a familiar, visual browsing experience where tapping an emoji immediately applies it — no typing or confirmation step needed.

## What Changes

- Add `emoji_picker_flutter: ^4.4.0` to `pubspec.yaml` dependencies.
- Remove `lib/util/show_emoji_dialog.dart` (the text-input based emoji dialog).
- Replace the `showEmojiKeyboardDialog` call in `habit_sheet.dart` with a new `showEmojiPickerDialog` function that renders the `EmojiPicker` widget inside a `showGeneralDialog` overlay (same barrier color/style as before).
- Tapping any emoji in the picker immediately returns the selected emoji and closes the dialog — no additional button press required.
- Remove localization keys `enterEmojiTitle`, `enterEmojiDesc` if they are no longer used anywhere else.

## Capabilities

### New Capabilities

- `emoji-picker-dialog`: Visual emoji picker dialog that presents `EmojiPicker` inside a transparent overlay, auto-dismisses on emoji tap, and returns the selected emoji string.

### Modified Capabilities

<!-- No existing spec-level requirements are changing. -->

## Impact

- **Files changed**: `pubspec.yaml`, `lib/util/show_emoji_dialog.dart` (replaced), `lib/widgets/sheets/habit_sheet.dart` (call-site updated).
- **Dependencies added**: `emoji_picker_flutter: ^4.4.0`.
- **Localization**: Keys `enterEmojiTitle` / `enterEmojiDesc` may be removed from all ARB files if unused elsewhere.
- **No breaking changes** to any other feature — the emoji icon path stored on `Habit` remains a plain string.
