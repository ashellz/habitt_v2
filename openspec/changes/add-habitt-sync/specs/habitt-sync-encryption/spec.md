## ADDED Requirements

### Requirement: Keys are generated on the device and never stored readable on the server
On first Habitt Sync setup for an account, the app SHALL generate a 256-bit data key (DK), an X25519 key pair and an Ed25519 key pair on the device. The server SHALL only ever hold these keys wrapped by the Recovery Code, and SHALL hold the public keys in `users/{uid}/public/keys`. No key SHALL be stored on the server wrapped by the PIN.

#### Scenario: First device sets up Habitt Sync
- **WHEN** a signed-in user with no existing Habitt Sync vault turns on Habitt Sync
- **THEN** the app generates the key bundle locally, shows the Recovery Code, uploads only the public keys and the Recovery-Code-wrapped bundle, and uploads an encrypted full backup

#### Scenario: Server data is dumped
- **WHEN** someone with full read access to Firestore and Storage reads a user's documents
- **THEN** they cannot read any habit content, because every payload is AES-256-GCM encrypted with DK and DK is not obtainable without a paired device or the Recovery Code

### Requirement: Recovery Code must be saved before sync starts
The app SHALL show a 28-character Recovery Code (Crockford Base32, 128 bits, grouped 7×4) on first setup and SHALL NOT start syncing until the user confirms they saved it. The user SHALL be able to view it again on a paired device and generate a new one.

#### Scenario: User skips saving
- **WHEN** the user tries to continue without confirming the Recovery Code is saved
- **THEN** setup does not continue

#### Scenario: All devices lost
- **WHEN** the user signs in on a new device and enters a valid Recovery Code
- **THEN** the app unwraps the key bundle and restores the latest backup and pending changes

#### Scenario: Wrong Recovery Code
- **WHEN** the user enters an invalid Recovery Code
- **THEN** decryption fails, nothing is installed, and the user sees a clear error

#### Scenario: Devices and Recovery Code both lost
- **WHEN** the user has no paired device and no Recovery Code
- **THEN** the app explains the cloud data cannot be recovered and offers to reset the Habitt Sync vault and start over from the device's local data

### Requirement: New devices are paired by QR code or short code
A device signed into an account with an existing vault but no local key bundle SHALL offer: scan a QR code shown on the new device from an existing device, enter an 8-character code with a 6-digit match check, or use the Recovery Code. Pairing sessions SHALL expire after 5 minutes and be single use. The key bundle SHALL travel only encrypted with a key derived from an ephemeral X25519 exchange plus the QR secret (or the confirmed match check).

#### Scenario: QR pairing
- **WHEN** an existing device scans the new device's QR code
- **THEN** the new device receives and installs the key bundle within a few seconds and starts syncing

#### Scenario: Short code pairing
- **WHEN** the user enters the 8-character code on the existing device and both screens show the same 6 digits and the user approves
- **THEN** the key bundle is delivered to the new device

#### Scenario: Tampered pairing
- **WHEN** the pairing data was altered in transit
- **THEN** decryption fails on the new device and no key is installed

### Requirement: PIN is a local lock only
Turning on, changing or turning off the PIN for Habitt Sync SHALL only affect the key copy on that device and SHALL make no server calls.

#### Scenario: Change PIN
- **WHEN** the user changes the PIN on one device
- **THEN** no Firestore or Storage write happens and other devices are unaffected

### Requirement: Apple devices can share the key through iCloud Keychain
If implemented in Phase 1 (see design decision D3), on iOS/macOS the key bundle SHALL be stored synchronizable in iCloud Keychain, keyed by Firebase uid. A device that finds a synced bundle SHALL use it only if its public key matches the account's published `public/keys`; otherwise it SHALL fall back to pairing.

#### Scenario: Second Apple device
- **WHEN** the user signs in on an iPad that shares iCloud Keychain with their paired iPhone
- **THEN** Habitt Sync unlocks without QR pairing

#### Scenario: Stale synced key
- **WHEN** the synced bundle does not match the account's published public key (e.g. vault was reset)
- **THEN** the app ignores it and asks for pairing or the Recovery Code
