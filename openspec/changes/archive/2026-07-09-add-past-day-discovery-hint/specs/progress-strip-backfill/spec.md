## MODIFIED Requirements

### Requirement: Collapsed strip behavior preserved
With backfill in place, the strip SHALL preserve its existing collapsed behaviors: it opens positioned at the right edge (today at the right), the right-edge arrow hint appears only when scrolled away from the right edge and returns to today when tapped, day pills keep their existing visuals and selection rules (no selection before `dateJoined` or after today), and progress arcs animate as they do today. The one exception is the past-day discovery hint: when its conditions are met and yesterday's pill would otherwise be outside the default at-rest viewport, the strip opens scrolled one day-increment left of the right edge instead (see the `past-day-discovery-hint` capability). This exception no longer applies once the discovery hint has been dismissed.

#### Scenario: Initial position at right edge
- **WHEN** the main page opens with today selected and the past-day discovery hint is not active (already dismissed, or yesterday's pill is already visible at rest)
- **THEN** the strip is positioned at its right edge showing today as the rightmost selectable day

#### Scenario: Initial position adjusted for the discovery hint
- **WHEN** the main page opens with today selected, the past-day discovery hint is active, and yesterday's pill would otherwise fall outside the default at-rest viewport
- **THEN** the strip opens scrolled one day-increment left of the right edge so yesterday's pill is visible

#### Scenario: Right-edge hint after backfill
- **WHEN** the user has scrolled left into backfilled days
- **THEN** the right-edge arrow hint is visible and tapping it returns the strip to today
