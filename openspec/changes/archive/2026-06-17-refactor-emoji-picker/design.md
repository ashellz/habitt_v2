## Context

The existing emoji selection flow in `habit_sheet.dart` calls `showEmojiKeyboardDialog`, which opens a custom dialog (`lib/util/show_emoji_dialog.dart`). That dialog shows a text field where the user must type an emoji character; an emoji grapheme is detected on text change and returned immediately. While functional, it is unfamiliar to most users and depends on the OS keyboard having an emoji panel.

The replacement is `emoji_picker_flutter 4.4.0`, a well-maintained Flutter package that renders a full emoji grid with category tabs and a search bar. The visual presentation matches the requested behavior: a dismissible overlay (barrier only, no visible dialog card) with the picker panel appearing from the bottom of the screen.

## Goals / Non-Goals

**Goals:**
- Replace the text-input emoji dialog with `EmojiPicker` rendered inside `showGeneralDialog`.
- Tapping an emoji calls `Navigator.pop` with the selected emoji string immediately — zero extra button presses.
- Maintain the same barrier color/dismissal behavior as the current dialog.
- Remove the now-unused `show_emoji_dialog.dart` file and its localization keys.

**Non-Goals:**
- Adding emoji search (the package provides it optionally; we keep it simple).
- Persisting recent emojis across sessions (package handles recents in-memory by default; no persistence wiring needed).
- Changing where or how the emoji is stored on the `Habit` model.
- Theming / deep customization of the picker beyond matching app colors.

## Decisions

### 1. Delivery: `showGeneralDialog` wrapper, not a bottom sheet

**Decision:** Keep using `showGeneralDialog` (same as current) so the barrier color and tap-to-dismiss behavior are unchanged. The `EmojiPicker` widget is placed in an `Align(alignment: Alignment.bottomCenter)` container so it slides up from the bottom like a keyboard.

**Alternative considered:** `showModalBottomSheet` — rejected because it adds a drag handle and slightly different barrier styling that would diverge from the rest of the sheet's dialog usage.

### 2. New file: `lib/util/show_emoji_picker_dialog.dart`

**Decision:** Replace `show_emoji_dialog.dart` entirely with a new file `show_emoji_picker_dialog.dart` exporting a single function `showEmojiPickerDialog(BuildContext, ColorProvider) → Future<String?>`. The call site in `habit_sheet.dart` is updated from `showEmojiKeyboardDialog` → `showEmojiPickerDialog`.

**Alternative considered:** Editing `show_emoji_dialog.dart` in place — rejected because the implementation is fundamentally different and the old helper class/regex utilities become dead code.

### 3. Auto-dismiss on tap

**Decision:** Inside `EmojiPicker`'s `onEmojiSelected` callback, call `Navigator.of(context).pop(emoji.emoji)` directly. No intermediate state, no "apply" button.

### 4. Picker height

**Decision:** Fix the picker to 280 px height, which comfortably shows two emoji rows plus the category bar. This keeps the overlay small and avoids fighting `MediaQuery` insets.

## Risks / Trade-offs

- [Package API changes] `emoji_picker_flutter` 4.x changed config API from 3.x. Pin to `^4.4.0` and read the 4.x changelog before integration. → The `Config` constructor in 4.x uses named params directly; verify no sub-objects were renamed.
- [Package size] Bundling a full emoji dataset increases app binary size slightly (~1-2 MB). → Acceptable for the UX gain; no mitigation needed.
- [Localization cleanup] Removing `enterEmojiTitle`/`enterEmojiDesc` keys requires updating every ARB file. → Low risk; grep confirms those keys exist only in the emoji dialog.
