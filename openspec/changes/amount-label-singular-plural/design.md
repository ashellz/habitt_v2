## Context

Custom amount labels are stored as a flat `List<String>` in SharedPreferences (key: `amount_labels`). Each entry is the canonical (plural) form of the label. When displayed, `AmountLabelPreset.resolveForValueLocalized` returns the raw string unchanged for any label it doesn't recognize as a premade preset.

Premade presets already have `singular` and `plural` fields and fully support quantity-aware display. The goal is to extend the same capability to custom labels without changing the `Habit` model.

## Goals / Non-Goals

**Goals:**
- Users entering a custom label provide both a singular and a plural form.
- Custom labels display the correct grammatical form at runtime based on the habit's current/target amount (just like premade labels do).
- Existing custom labels stored in SharedPreferences continue to work after the update (migration: treat old single-string entries as having identical singular and plural).

**Non-Goals:**
- No changes to the `Habit` model or Hive schema. `habit.amountLabel` continues to store the canonical plural form.
- No support for languages with more than two grammatical number forms.
- No retroactive editing of already-saved custom labels.

## Decisions

### 1. Storage format: `"singular|plural"` pipe-delimited string

Store each custom label as `"singular|plural"` in the existing SharedPreferences list. The `|` character is chosen because it cannot appear in normalized (trimmed, lowercased) label text.

**Why not a separate prefs key or JSON?** The existing `List<String>` key already works for ordering and duplicate detection. A pipe delimiter is the smallest change that adds a second field without introducing a new dependency or migration of the key itself.

Migration: On load, any entry that lacks `|` is treated as `"value|value"` (same string for both forms).

### 2. New `CustomAmountLabel` value class

Introduce `lib/util/custom_amount_label.dart` holding `{ String singular, String plural }` with:
- `canonical` getter → `plural` (the form stored on the Habit)
- `toStorageString()` → `"singular|plural"`
- `fromStorageString(String s)` static factory

This keeps parsing logic in one place and avoids raw string manipulation at call sites.

### 3. `StateProvider` changes

- `_customAmountLabels` changes from `List<String>` to `List<CustomAmountLabel>`.
- `customAmountLabels` getter returns `List<CustomAmountLabel>`.
- `allAmountLabels` (returns `List<String>` of plural/canonical forms) is unchanged in signature — still used for display lists.
- New `customSingulars` getter returns `Map<String, String>` from plural → singular (for resolvers).
- `addCustomAmountLabel(String singular, String plural)` replaces the old single-arg version.
- `removeCustomAmountLabel` is keyed by the canonical (plural) form — unchanged in signature.

### 4. Resolver update: optional `customSingulars` param

`resolveAmountLabelForValue` gains an optional fourth argument:
```dart
String resolveAmountLabelForValue(
  String label,
  int value,
  AppLocalizations loc, {
  Map<String, String>? customSingulars,
})
```

When a preset match fails and `customSingulars` is provided and contains `label`, the resolver returns `customSingulars[label]!` when `value == 1`, or `label` otherwise.

All existing call sites are unaffected (optional param, defaults to null = previous behavior).

Call sites that should pass the map (ones that have access to `StateProvider`):
- `main_habit_info.dart`
- `habit_detail_stats_sections.dart`
- `amount_label_rule.dart`
- Any other display location that reads `habit.amountLabel` and calls the resolver.

### 5. Dialog: two text fields, both required for Create to enable

`CreateAmountLabelDialog` gets a second `TextEditingController` for the plural form. The primary button is enabled only when both fields are non-empty. The existing single-field `onConfirm(String label, bool wasAdded)` callback is unchanged in shape but `label` now returns the canonical (plural) form as before.

## Risks / Trade-offs

- **Migration edge case**: Old custom labels where singular == plural are fine for display (amount 1 shows the same string). No data loss.
- **Duplicate detection**: `addCustomAmountLabel` must check both singular and plural forms against existing entries and against predefined presets to prevent shadowing.
- **Call site coverage**: `resolveAmountLabelForValue` callers that don't pass `customSingulars` will silently fall back to old behavior. These callers should be audited and updated; missing one means singular custom labels show the plural form in that one spot.
