## ADDED Requirements

### Requirement: Custom label creation requires both singular and plural forms
When a user creates a new custom amount label, the system SHALL collect both a singular form (used when quantity = 1) and a plural form (used when quantity ≠ 1).

#### Scenario: Both fields filled enables Create button
- **WHEN** the user has entered text in both the singular and plural fields
- **THEN** the Create button becomes enabled

#### Scenario: One empty field keeps Create disabled
- **WHEN** either the singular or plural field is empty
- **THEN** the Create button remains disabled

#### Scenario: Confirmed custom label stores both forms
- **WHEN** the user taps Create with both fields filled
- **THEN** the label is stored as a `singular|plural` entry in SharedPreferences

### Requirement: Custom labels display quantity-aware forms at runtime
The system SHALL resolve a custom label to its singular form when the relevant quantity equals 1, and to its plural form otherwise — matching the behavior of premade labels.

#### Scenario: Quantity of 1 shows singular
- **WHEN** a habit's display quantity is 1 and the habit's `amountLabel` is a custom label
- **THEN** the singular form of that custom label is shown

#### Scenario: Quantity other than 1 shows plural
- **WHEN** a habit's display quantity is 2 or more and the habit's `amountLabel` is a custom label
- **THEN** the plural form of that custom label is shown

### Requirement: Existing single-string custom labels are migrated on load
The system SHALL read old single-string custom label entries from SharedPreferences and treat them as having identical singular and plural forms.

#### Scenario: Legacy entry loads without error
- **WHEN** a stored entry has no `|` separator
- **THEN** the system treats both singular and plural as equal to the stored string and does not throw or discard the entry

### Requirement: Duplicate detection covers both forms
The system SHALL prevent adding a new custom label whose singular or plural form conflicts with any existing predefined or custom label.

#### Scenario: Duplicate plural rejected
- **WHEN** the plural form entered matches an existing custom or predefined label (case-insensitive)
- **THEN** `addCustomAmountLabel` returns false and no new entry is added

#### Scenario: Duplicate singular rejected
- **WHEN** the singular form entered matches an existing custom or predefined label's singular or plural form (case-insensitive)
- **THEN** `addCustomAmountLabel` returns false and no new entry is added

### Requirement: New dialog copy is localized
The system SHALL display translated strings for the singular and plural field labels and hints in the Create Amount Label dialog.

#### Scenario: Dialog shows localized field labels
- **WHEN** the Create Amount Label dialog is open in any supported locale
- **THEN** the singular field label, plural field label, and hints are shown in the device's active language
