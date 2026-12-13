## 1. Dependency

- [x] 1.1 Add `emoji_picker_flutter: ^4.4.0` to `pubspec.yaml` and run `flutter pub get`

## 2. New Emoji Picker Dialog

- [x] 2.1 Create `lib/util/show_emoji_picker_dialog.dart` exporting `showEmojiPickerDialog(BuildContext, ColorProvider) → Future<String?>` using `showGeneralDialog` with the app's standard barrier color
- [x] 2.2 Inside the dialog, render `EmojiPicker` in an `Align(alignment: Alignment.bottomCenter)` container at 280 px height
- [x] 2.3 Wire `onEmojiSelected` to call `Navigator.of(context).pop(emoji.emoji)` so the first tap auto-dismisses with the chosen emoji

## 3. Update Call Site

- [x] 3.1 In `lib/widgets/sheets/habit_sheet.dart`, replace the `showEmojiKeyboardDialog` import and call with `showEmojiPickerDialog` from the new file

## 4. Remove Old Dialog

- [x] 4.1 Delete `lib/util/show_emoji_dialog.dart`

## 5. Localization Cleanup

- [x] 5.1 Remove `enterEmojiTitle` and `enterEmojiDesc` entries from `lib/l10n/app_en.arb`
- [x] 5.2 Remove `enterEmojiTitle` and `enterEmojiDesc` entries from `lib/l10n/app_es.arb`
- [x] 5.3 Remove `enterEmojiTitle` and `enterEmojiDesc` entries from `lib/l10n/app_de.arb`
- [x] 5.4 Remove `enterEmojiTitle` and `enterEmojiDesc` entries from `lib/l10n/app_it.arb`
- [x] 5.5 Remove `enterEmojiTitle` and `enterEmojiDesc` entries from `lib/l10n/app_bs.arb`
- [x] 5.6 Run `flutter gen-l10n` to regenerate `lib/l10n/app_localizations*.dart` files
