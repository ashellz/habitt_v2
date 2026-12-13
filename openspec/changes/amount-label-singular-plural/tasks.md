## 1. Data Model

- [ ] 1.1 Create `lib/util/custom_amount_label.dart` — a value class with `singular` and `plural` String fields, a `canonical` getter (returns plural), `toStorageString()` returning `"singular|plural"`, and a `fromStorageString(String s)` static factory that handles legacy single-string entries by treating them as identical singular and plural

## 2. StateProvider

- [ ] 2.1 Change `_customAmountLabels` from `List<String>` to `List<CustomAmountLabel>` and update `_loadAmountLabels()` to parse the pipe-delimited format with legacy fallback
- [ ] 2.2 Change `addCustomAmountLabel` signature to `addCustomAmountLabel(String singular, String plural)` — normalize both, check both against predefined presets and existing entries, store as `"singular|plural"`, and save back to SharedPreferences
- [ ] 2.3 Update `removeCustomAmountLabel` to key on the canonical (plural) form — no signature change needed but internal lookup changes to match against `CustomAmountLabel.canonical`
- [ ] 2.4 Update `customAmountLabels` getter to return `List<CustomAmountLabel>` and update `allAmountLabels` to still return `List<String>` of plural/canonical forms (no change in shape)
- [ ] 2.5 Add `customSingulars` getter returning `Map<String, String>` (plural → singular) for use in resolvers

## 3. Resolver

- [ ] 3.1 Add optional named parameter `Map<String, String>? customSingulars` to `resolveAmountLabelForValue` in `lib/util/resolve_amount_label_for_value.dart`; when a preset match fails and `customSingulars` contains the label, return `customSingulars[label]!` when value == 1, else return label as-is

## 4. Update Call Sites

- [ ] 4.1 Pass `customSingulars: sp.customSingulars` (or equivalent) at every call site that has access to `StateProvider` — covers: `enter_habit_amount.dart`, `main_habit_info.dart`, `habit_detail_stats_sections.dart`, `log_progress_dialog.dart`, `habit_details_page.dart`
- [ ] 4.2 Update notification-path callers in `habit_notification_text_builder.dart`, `progress_rule.dart`, and `amount_label_rule.dart` — these run outside widget context; pass the `customSingulars` map from whichever provider/service has access, or load it from SharedPreferences directly at call time

## 5. Dialog

- [ ] 5.1 Update `CreateAmountLabelDialog` to replace the single text field with two fields: **Singular** (field title from `loc.singular`, hint from `loc.singularHint` e.g. "e.g. glass") and **Plural** (field title from `loc.plural`, hint e.g. "e.g. glasses")
- [ ] 5.2 Enable the Create button only when both fields are non-empty; pass both values to `sp.addCustomAmountLabel(singular, plural)` on confirm

## 6. Localization

- [ ] 6.1 Add new keys to `lib/l10n/app_en.arb` (at the bottom): `singular`, `singularHint`, `plural`, `pluralHint` (and any other copy needed for the two dialog fields)
- [ ] 6.2 Translate the new keys in `app_bs.arb`, `app_de.arb`, `app_es.arb`, `app_it.arb` — add entries at the bottom of each file

## 7. Verification

- [ ] 7.1 Run `flutter pub run build_runner build --delete-conflicting-outputs` to regenerate l10n
- [ ] 7.2 Run `flutter analyze` and fix any type errors from the `List<String>` → `List<CustomAmountLabel>` change
- [ ] 7.3 Manual smoke test: create a new custom label with distinct singular ("glass") and plural ("glasses"), set it on a habit with amount 1 and verify "glass" is shown; set amount to 5 and verify "glasses" is shown
- [ ] 7.4 Manual migration test: temporarily write a bare string (no `|`) to the `amount_labels` SharedPreferences key, restart the app, confirm the label loads and displays without crashing
