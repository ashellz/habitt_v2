## Why

Custom amount labels currently store only a single string, so they always display the same text regardless of quantity (e.g., "glass" whether the user logged 1 or 5). Premade labels already handle this correctly with separate singular/plural forms — this change extends that behavior to user-created labels.

## What Changes

- The "Create Amount Label" dialog gains two text fields: **Singular** (for quantity = 1) and **Plural** (for quantity ≠ 1).
- Custom labels are stored as a `singular:plural` pair instead of a single string in SharedPreferences.
- `StateProvider` stores and retrieves custom labels with both forms.
- `AmountLabelPreset.resolveForValue` / `resolveForValueLocalized` already handle custom labels by falling back to the raw string when no preset matches — this fallback is replaced with singular/plural resolution for custom labels.
- New localization keys are added and translated across all ARB files.

## Capabilities

### New Capabilities
- `custom-amount-label-singular-plural`: Custom amount labels support a distinct singular form (used when amount = 1) and plural form (used otherwise), matching the behavior of premade labels.

### Modified Capabilities

## Impact

- `lib/util/amount_label_preset.dart` — `resolveForValue` / `resolveForValueLocalized` updated to resolve singular/plural for custom labels.
- `lib/providers/state_provider.dart` — custom label storage format changes from `List<String>` to a structured format; migration needed for existing data.
- `lib/widgets/habit_details/new/editable/dialogs/create_amount_label.dart` — dialog updated to two fields (singular + plural).
- `lib/l10n/app_*.arb` — new keys for "Singular", "Plural", "Singular label", "Plural label" dialog copy.
