# Spec Delta

## MODIFIED Requirements

### Requirement: Past results
Insights SHALL keep the last 12 results, the same ones on all of the user's synced devices, and let the user look at them.

#### Scenario: Third focus
- **WHEN** two focuses have ended
- **THEN** both results can be opened

#### Scenario: Second phone
- **WHEN** a focus ended and its result was opened on one phone, and the other phone has synced
- **THEN** the other phone lists the result and doesn't show it as new

## REMOVED Requirements

### Requirement: Not released without sync
**Reason**: The user's decisions about the focus and the reminder after a miss are now shared between their devices (`decision-sync`).
**Migration**: The focus and the reminder are on by default. They can still be switched off for a build.
