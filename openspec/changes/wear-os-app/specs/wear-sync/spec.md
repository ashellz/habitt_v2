## ADDED Requirements

### Requirement: Android phone sends the snapshot to the Wear OS watch
Whenever the widget snapshot is written on Android, the phone SHALL put the same JSON in the Data Layer item `/habitt/snapshot` as an urgent update. Failures (no Google Play services, no watch) SHALL be ignored without affecting the app or the widgets. The watch SHALL read the current item when it starts and SHALL follow changes while it's open.

#### Scenario: Completion on the phone reaches an open watch app
- **WHEN** the user completes a habit in the phone app while the Wear OS app is open
- **THEN** the watch shows it as done within a few seconds

#### Scenario: Watch app opened later
- **WHEN** the phone wrote a snapshot while the Wear OS app was closed or the watch was disconnected
- **THEN** the watch app shows that snapshot the next time it opens after the devices are connected

#### Scenario: No Google Play services
- **WHEN** the phone has no Google Play services
- **THEN** writing the snapshot for the widgets works as before and no error is shown

### Requirement: Snapshot carries Android watch wording
The snapshot's `strings` SHALL include `wearHealthNote`, `wearLogOnPhone` and `wearUpdateNeededBody` in the app's language, in addition to the existing watch strings. These SHALL be additive, and snapshot `v` SHALL stay 1.

#### Scenario: German app
- **WHEN** the app language is German
- **THEN** the snapshot's `wearHealthNote` is the German text for "Updates from Health Connect on your phone"

#### Scenario: Apple Watch and widgets unaffected
- **WHEN** the snapshot gains the new strings
- **THEN** the Apple Watch app and all home screen widgets behave exactly as before

### Requirement: Wear OS actions use the shared protocol with a durable fallback
The Wear OS app SHALL send the same action messages as the Apple Watch (`{v, id, type, habitId, day, value?, at}`, absolute values). It SHALL send each action as a request to the reachable phone node and treat a reply as delivery; without a reachable phone, on an error or without a reply within about 5 seconds it SHALL write the action as the Data Layer item `/habitt/action/<id>` so it is delivered when the devices reconnect. It SHALL delete its action items once the actions leave its outbox.

#### Scenario: Phone nearby
- **WHEN** the user completes a habit and the phone is connected
- **THEN** the phone has the action in its queue before it replies, and no fallback item is written

#### Scenario: Phone out of range
- **WHEN** the user completes a habit while the phone is unreachable
- **THEN** the action is written as a Data Layer item and reaches the phone's queue once the devices reconnect

#### Scenario: Reply lost
- **WHEN** the phone received a request but its reply didn't arrive in time
- **THEN** the fallback item delivers the action again and the phone applies it only once

### Requirement: Durable native action queue on the Android phone
The phone SHALL append each received action (from a request or a Data Layer item) to a native durable queue, deduplicated by id, before replying or notifying Dart, and SHALL delete a received action item after queueing it. Dart SHALL read and remove queued actions only through the `habitt/watch` channel (`peekActions`, `removeActions`). When the Flutter engine is running the phone SHALL notify Dart (`actionsAvailable`), which applies the actions with the same rules as for the Apple Watch (dedupe against acks, newest per habit and day, same apply logic, acks in the snapshot); otherwise the actions SHALL wait for the next app start or resume.

#### Scenario: App running in the background
- **WHEN** the phone app is in the background with its engine alive and the watch sends `complete` for "Shower"
- **THEN** "Shower" is completed on the phone, streak and widgets update, and the next snapshot acks the action, without the user opening the app

#### Scenario: App not running
- **WHEN** the phone app's process isn't running and the watch sends `setAmount` 8 for "Read"
- **THEN** the action is queued by the listener service and applied the next time the app opens

#### Scenario: Concurrent append and removal
- **WHEN** an action arrives while Dart is removing applied actions
- **THEN** the new action stays in the queue

### Requirement: Optimistic Wear OS state with acknowledgement
The Wear OS app SHALL show its own unacknowledged actions on top of the latest snapshot, using the same overlay rules as the Apple Watch (complete sets the value to the target, uncomplete resets it to 0, a value at or over the target completes, done/total recounted). It SHALL forget an action once its id appears in `watchAcks`, or once the action's day is no longer the shown day.

#### Scenario: Confirmed by the phone
- **WHEN** the watch completed "Shower" and the next snapshot lists that action id in `watchAcks`
- **THEN** the watch drops the overlay and its fallback item, and shows the phone's values including the updated streak

#### Scenario: Not yet applied
- **WHEN** the phone app isn't running and a newer snapshot without the ack arrives
- **THEN** the watch keeps showing "Shower" as done

### Requirement: Shared protocol versioning across both watches
The Wear OS app and the Android phone SHALL follow the same versioning rules as the Apple Watch: snapshot `v` and action `v` change only for breaking changes, unknown fields are ignored, the phone keeps actions with an unknown higher `v` queued unapplied, and the watch shows an update message for a snapshot `v` it doesn't support while keeping the last one it understood.

#### Scenario: Newer phone snapshot, older Wear app
- **WHEN** the Wear app receives a snapshot with `v` 2 and supports only 1
- **THEN** it keeps showing its last `v` 1 snapshot with the update note

#### Scenario: Newer Wear app, older phone app
- **WHEN** the phone receives a Wear action with a `v` it doesn't know
- **THEN** the action stays queued until an app update can apply it
