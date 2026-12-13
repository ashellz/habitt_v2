## ADDED Requirements

### Requirement: Animated enter and exit for the timer status widget

The main-page timer status widget SHALL animate into view when a timer session
becomes active and animate out of view when the session is stopped, with the
surrounding layout adjusting smoothly rather than jumping. During the exit
animation the widget SHALL continue to render its last active content (elapsed,
target, and habit) rather than collapsing to an empty frame, even though the
underlying active-timer state has already cleared.

#### Scenario: Widget animates in on timer start

- **WHEN** a timer session becomes active
- **THEN** the timer status widget transitions into view and the habit list below shifts down smoothly

#### Scenario: Widget animates out on timer stop

- **WHEN** the active timer is stopped
- **THEN** the timer status widget transitions out of view, showing its last active content during the transition, and the habit list below shifts up smoothly

#### Scenario: No empty-frame flash on exit

- **WHEN** the active-timer state clears at the moment of stopping
- **THEN** the widget does not render an empty or content-less frame during its exit transition
