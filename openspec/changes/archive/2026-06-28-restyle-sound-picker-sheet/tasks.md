## 1. Option row widget

- [x] 1.1 Create `lib/widgets/notification/sound_option_widget.dart` mirroring `LanguageOptionWidget`: `SizedBox(height: 46)` → pill `AnimatedContainer` (radius 100; selected → border `cp.main@0.2`, fill `cp.main@0.1`) → transparent no-splash `ElevatedButton`
- [x] 1.2 Row content = label (size 15, w500) on the left and the animated check (`check-on-dark/light.svg`, same opacity/scale/rotation transition as the language row) on the right — **no leading icon**
- [x] 1.3 Inputs only: `label`, `isSelected`, `onTap` (no internal selection/preview state)

## 2. Restyle the sheet

- [x] 2.1 Change `showSoundPickerSheet` signature to `{ required BuildContext context, required String selectedKey, required ValueChanged<String> onSelected, bool allowInherit = false }` returning `Future<void>`
- [x] 2.2 Present via `showModalBottomSheet` using the language-sheet wrapper (`backgroundColor: cp.isDark ? cp.habitBg : cp.bg`, `barrierColor: cp.greyText.darken().withOpacity(0.3)`, `isScrollControlled: true`); compute `maxSheetHeight = MediaQuery.of(context).size.height - 59 - 16` internally
- [x] 2.3 Body: `ConstrainedBox(maxHeight)` → `SingleChildScrollView` → `Container(padding fromLTRB(16,20,16,28))` → `Column(spacing 20)`
- [x] 2.4 Top bar like the habit sheet: a `Stack` of `Row(spaceBetween)` [left `back.svg` button, right `NewDefaultButton.primarySmall(label: loc.done)`] over `Center(Text)` title (`loc.notificationSoundSettingTitle`, size 22, w500); both back and Done call `Navigator.pop(context)` only
- [x] 2.5 Options: `Column(spacing 10)` over `NotificationSounds.pickerOrder` (+ inherit first when `allowInherit`), each a `SoundOptionWidget` with `label: notificationSoundDisplayName(...)` / inherit label
- [x] 2.6 On tap: `setState(_selected = key)`, call `widget.onSelected(key)`, preview if `isPreviewable` else `SoundPreviewPlayer.instance.stop()`; keep stopping preview in `dispose`
- [x] 2.7 Remove the old floating-card container, per-option `_iconFor`, and the bottom OK button

## 3. Update callers

- [x] 3.1 `notification_settings_page.dart` `_soundSection`: call the callback form — `onSelected: (k) { if (k != NotificationSounds.inheritKey) setState(() => _draftSoundKey = k); }`; remove the old `await`/return handling
- [x] 3.2 `habit_sheet.dart` `_habitSoundRow`: `onSelected: (k) => sp.habitSoundKey = (k == NotificationSounds.inheritKey ? null : k)`; remove the old `await`/return handling

## 4. Verify

- [x] 4.1 `flutter analyze` clean for the changed files
- [ ] 4.2 Manual: global picker matches the language-sheet look (no leading icon, no bottom OK button) with a top-right Done button that only closes; App Default / System Default / numbered order intact; preview plays on tap; System Default/inherit stop preview
- [ ] 4.3 Manual: per-habit picker shows "Use global default" and inherit clears the override; deferred-save still applies only on Save / habit save
