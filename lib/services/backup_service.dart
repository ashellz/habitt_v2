import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart' as file_picker;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:habitt/models/backup_data.dart';
import 'package:habitt/models/backup_metadata.dart';
import 'package:habitt/models/day.dart';
import 'package:habitt/models/habit.dart';
import 'package:habitt/models/sync_device.dart';
import 'package:habitt/models/user_decisions.dart';
import 'package:habitt/models/user_profile.dart';
import 'package:habitt/providers/backup_provider.dart';
import 'package:habitt/providers/habit_provider.dart';
import 'package:habitt/util/duration_seconds_migration.dart';
import 'package:hive_ce/hive.dart';
import 'package:provider/provider.dart';

enum BackupOperationResult {
  success,
  cancelled,
  failed,
  wrongPassphrase;

  void operator [](String other) {}
}

class BackupService {
  BackupService._();

  static final _rng = Random.secure();
  static final _aes = AesGcm.with256bits();

  static const _kBackupKeyStorageKey = 'habitt_backup_key';
  static const _kPinDataStorageKey = 'habitt_backup_pin_data';
  static const _kPinValueStorageKey = 'habitt_backup_pin_value';
  static const _kLocalBackupPinKey = 'local_backup_pin';

  // --- Keychain key management -------------------------------------------

  /// Returns the 256-bit device key for Drive encryption.
  /// Creates one on first call and persists it in the platform keychain.
  /// On iOS, synchronizable=true syncs the key via iCloud Keychain so a new
  /// device with the same Apple ID can decrypt existing Drive backups.
  /// For cross-platform restore (iOS→Android), the key is synced via Drive
  /// using [storeKeyBytes] before this is called.
  static Future<SecretKey> getOrCreateKey(FlutterSecureStorage storage) async {
    const iOSOpts = IOSOptions(synchronizable: true);
    const androidOpts = AndroidOptions();

    // getting stored key if exists and returning it
    final stored = await storage.read(
      key: _kBackupKeyStorageKey,
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );

    if (stored != null) {
      return SecretKey(base64Decode(stored));
    }

    // generating new key, storing and returning it
    final bytes = List<int>.generate(32, (_) => _rng.nextInt(256));
    await storage.write(
      key: _kBackupKeyStorageKey,
      value: base64Encode(bytes),
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );
    return SecretKey(bytes);
  }

  /// Returns true if  backup key is already stored in the keychain.
  /// Used to gate Drive download — local always wins over Drive on existing devices.
  static Future<bool> hasStoredKey(FlutterSecureStorage storage) async {
    const iOSOpts = IOSOptions(synchronizable: true);
    const androidOpts = AndroidOptions();
    final stored = await storage.read(
      key: _kBackupKeyStorageKey,
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );
    return stored != null;
  }

  /// Overwrites the stored device backup key with [keyBytes].
  /// Used when downloading the shared key from Google Drive so all platforms
  /// (iOS, Android) use the same encryption key.
  static Future<void> storeKeyBytes(
    FlutterSecureStorage storage,
    List<int> keyBytes,
  ) async {
    const iOSOpts = IOSOptions(synchronizable: true);
    const androidOpts = AndroidOptions();
    await storage.write(
      key: _kBackupKeyStorageKey,
      value: base64Encode(keyBytes),
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );
  }

  // --- PIN key wrapping --------------------------------------------------

  /// Wraps [key] with a PBKDF2-derived key from [pin]. Returns a JSON-ready map.
  static Future<Map<String, String>> wrapKeyWithPin(
    SecretKey key, // The key to wrap
    String pin, // The user PIN to derive the wrapping key from
  ) async {
    final keyBytes = await key.extractBytes();
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final pinKey = await _deriveKey(pin, salt);
    final box = await _aes.encrypt(keyBytes, secretKey: pinKey, nonce: nonce);

    // Key gets wrapped with pin and a JSON is made
    // with salt, nonce, ciphertext and tag as instructions to unwrap it
    // for the other side
    return {
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(box.cipherText),
      'tag': base64Encode(box.mac.bytes),
    };
  }

  /// Reads the stored PIN-wrapped key and decrypts it using [pin].
  /// Returns null if PIN is wrong or no data is stored.
  static Future<SecretKey?> unwrapKeyWithPin(
    FlutterSecureStorage storage,
    String pin,
  ) async {
    const iOSOpts = IOSOptions(synchronizable: true);
    const androidOpts = AndroidOptions();

    final storedJson = await storage.read(
      key: _kPinDataStorageKey,
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );
    if (storedJson == null) return null;

    try {
      final w = jsonDecode(storedJson) as Map<String, dynamic>;
      final pinKey = await _deriveKey(pin, base64Decode(w['salt'] as String));
      final decrypted = await _aes.decrypt(
        SecretBox(
          base64Decode(w['ciphertext'] as String),
          nonce: base64Decode(w['nonce'] as String),
          mac: Mac(base64Decode(w['tag'] as String)),
        ),
        secretKey: pinKey,
      );
      return SecretKey(decrypted);
    } on SecretBoxAuthenticationError {
      return null;
    } catch (e) {
      debugPrint('PIN unwrap error: $e');
      return null;
    }
  }

  static Future<void> storePinData(
    FlutterSecureStorage storage,
    Map<String, String> wrapped,
  ) async {
    const iOSOpts = IOSOptions(synchronizable: true);
    const androidOpts = AndroidOptions();
    await storage.write(
      key: _kPinDataStorageKey,
      value: jsonEncode(wrapped),
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );
  }

  static Future<void> clearPinData(FlutterSecureStorage storage) async {
    const iOSOpts = IOSOptions(synchronizable: true);
    const androidOpts = AndroidOptions();
    await storage.delete(
      key: _kPinDataStorageKey,
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );
  }

  /// Persists the raw PIN string so it can be used automatically on next launch.
  static Future<void> storePin(FlutterSecureStorage storage, String pin) async {
    const iOSOpts = IOSOptions(synchronizable: true);
    const androidOpts = AndroidOptions();
    await storage.write(
      key: _kPinValueStorageKey,
      value: pin,
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );
  }

  static Future<String?> readStoredPin(FlutterSecureStorage storage) async {
    const iOSOpts = IOSOptions(synchronizable: true);
    const androidOpts = AndroidOptions();
    return storage.read(
      key: _kPinValueStorageKey,
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );
  }

  static Future<void> clearStoredPin(FlutterSecureStorage storage) async {
    const iOSOpts = IOSOptions(synchronizable: true);
    const androidOpts = AndroidOptions();
    await storage.delete(
      key: _kPinValueStorageKey,
      iOptions: iOSOpts,
      aOptions: androidOpts,
    );
  }

  // --- Local backup PIN helpers ------------------------------------------

  static Future<String?> readLocalBackupPin(
    FlutterSecureStorage storage,
  ) async {
    const androidOpts = AndroidOptions();
    return storage.read(key: _kLocalBackupPinKey, aOptions: androidOpts);
  }

  static Future<void> saveLocalBackupPin(
    FlutterSecureStorage storage,
    String pin,
  ) async {
    const androidOpts = AndroidOptions();
    await storage.write(
      key: _kLocalBackupPinKey,
      value: pin,
      aOptions: androidOpts,
    );
  }

  static Future<void> deleteLocalBackupPin(FlutterSecureStorage storage) async {
    const androidOpts = AndroidOptions();
    await storage.delete(key: _kLocalBackupPinKey, aOptions: androidOpts);
  }

  // --- Key-based encryption ---

  /// [compress] (Habitt Sync only) gzips before encrypting and says so in the
  /// envelope; Drive and iCloud files stay as older app versions expect them.
  static Future<Map<String, dynamic>> _encryptWithKey(
    Map<String, dynamic> payload,
    SecretKey secretKey, {
    bool compress = false,
  }) async {
    final json = utf8.encode(jsonEncode(payload));
    final plainBytes = compress ? gzip.encode(json) : json;
    final nonce = _randomBytes(12);

    final secretBox = await _aes.encrypt(
      plainBytes,
      secretKey: secretKey,
      nonce: nonce,
    );

    return {
      'version': 2,
      if (compress) 'compressed': true,
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(secretBox.cipherText),
      'tag': base64Encode(secretBox.mac.bytes),
    };
  }

  static Future<BackupData> _decryptWithKey(
    Map<String, dynamic> wrapper,
    SecretKey secretKey,
  ) async => BackupData.fromMap(await _openEnvelope(wrapper, secretKey));

  static Future<Map<String, dynamic>> _openEnvelope(
    Map<String, dynamic> wrapper,
    SecretKey secretKey,
  ) async {
    final version = wrapper['version'] as int? ?? 1;
    if (version == 1) {
      throw const FormatException('legacy_v1');
    }

    final nonce = base64Decode(wrapper['nonce'] as String);
    final cipher = base64Decode(wrapper['ciphertext'] as String);
    final tag = base64Decode(wrapper['tag'] as String);

    final clear = await _aes.decrypt(
      SecretBox(cipher, nonce: nonce, mac: Mac(tag)),
      secretKey: secretKey,
    );

    return jsonDecode(
          utf8.decode(
            wrapper['compressed'] == true ? gzip.decode(clear) : clear,
          ),
        )
        as Map<String, dynamic>;
  }

  static Future<BackupMetadata?> _decryptMetadataWithKey(
    Map<String, dynamic> wrapper,
    SecretKey secretKey,
  ) async {
    final map = await _openEnvelope(wrapper, secretKey);
    return BackupMetadata.fromMap(map['metadata']);
  }

  // --- Habitt Sync -------------------------------------------------------

  /// [payload] compressed and encrypted, ready to send.
  static Future<Uint8List> sealPayload(
    Map<String, dynamic> payload,
    SecretKey secretKey,
  ) async => utf8.encode(
    jsonEncode(await _encryptWithKey(payload, secretKey, compress: true)),
  );

  /// The reverse of [sealPayload]. Throws when the key is wrong or the bytes
  /// were damaged or changed.
  static Future<Map<String, dynamic>> openPayload(
    Uint8List bytes,
    SecretKey secretKey,
  ) async => _openEnvelope(
    jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
    secretKey,
  );

  /// A description of this device for tests, where the plugins are missing.
  @visibleForTesting
  static Future<BackupMetadata> Function()? debugMetadata;

  /// Export all Hive data (habits + days) as a local backup file.
  /// When [passphrase] is non-null the file is AES-GCM encrypted; when null
  /// the file is written as plain JSON with `"encrypted": false`.
  static Future<BackupOperationResult> exportDataLocally({
    required BuildContext context,
    String? passphrase,
  }) async {
    try {
      final habitsBox = Hive.box<Habit>('habits');
      final daysBox = Hive.box<Day>('days');
      final dateJoined = context.read<HabitProvider>().dateJoined;
      final decisions = context.read<BackupProvider>().decisionsForUpload;
      final metadata = await buildMetadata();

      final payload = <String, dynamic>{
        'version': 1,
        'durationSchemaVersion': kDurationSecondsDataVersion,
        'metadata': metadata.toMap(),
        'habits': habitsBox.values.map((h) => h.toMap()).toList(),
        'days': daysBox.values.map((d) => d.toMap()).toList(),
        'dateJoined': dateJoined.toIso8601String(),
        if (decisions != null) 'decisions': decisions.toMap(),
      };

      final Map<String, dynamic> backupWrapper;
      if (passphrase != null) {
        backupWrapper = await _encryptPayload(payload, passphrase);
      } else {
        backupWrapper = {'version': 1, 'encrypted': false, ...payload};
      }

      final exportBytes = Uint8List.fromList(
        utf8.encode(jsonEncode(backupWrapper)),
      );

      // _pickSavePath passes bytes: to FilePicker.saveFile, which writes the
      // file directly to the user-chosen location (including iCloud Drive /
      // Files app cloud providers). The returned path is outside the app
      // sandbox on iOS, so we must NOT attempt a second File.writeAsBytes.
      final savePath = await _pickSavePath(exportBytes);
      if (savePath == null) {
        return BackupOperationResult.cancelled;
      }

      return BackupOperationResult.success;
    } catch (e, st) {
      debugPrint('Export failed: $e\n$st');
      return BackupOperationResult.failed;
    }
  }

  static Future<BackupOperationResult> importLocalData({
    required BuildContext context,
    String? passphrase,
    String? filePath,
  }) async {
    final backup = context.read<BackupProvider>();
    try {
      final path = filePath ?? await _pickImportPath();
      if (path == null) return BackupOperationResult.cancelled;

      debugPrint('Importing from $path');

      final file = File(path);
      if (!await file.exists()) return BackupOperationResult.failed;

      try {
        final wrapper =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        final isEncrypted = wrapper['encrypted'] != false;

        final BackupData payload;
        if (!isEncrypted) {
          payload = BackupData.fromMap(wrapper);
        } else if (passphrase == null) {
          return BackupOperationResult.wrongPassphrase;
        } else {
          payload = await _decryptPayload(wrapper, passphrase);
        }
        if ((payload.version) != 1) {
          throw Exception('Unsupported backup version');
        }

        final metadata = _parseInlineMetadata(payload.metadata);
        _logMetadata(metadata);

        return await backup.importingData(
          // ignore: use_build_context_synchronously
          () => _replaceWithImport(context, backup, payload),
          replaced: true,
        );
      } on SecretBoxAuthenticationError {
        debugPrint('Decryption failed: invalid passphrase or corrupted file');
        return BackupOperationResult.wrongPassphrase;
      }
    } catch (e, st) {
      debugPrint('Import failed: $e\n$st');
      return BackupOperationResult.failed;
    }
  }

  static Future<BackupOperationResult> _replaceWithImport(
    BuildContext context,
    BackupProvider backup,
    BackupData payload,
  ) async {
    final habitsBox = Hive.box<Habit>('habits');
    final daysBox = Hive.box<Day>('days');

    // full replacing by deleting everything
    await habitsBox.clear();
    await daysBox.clear();

    for (final habit in payload.habits) {
      // fills habitbox with all the needed habits from the backup file
      // clears their completion and stuff, it will be rehydrated later from daysBox
      // of the backup
      habit.clearDayState();
      await habitsBox.add(habit);
    }

    for (final day in payload.days) {
      final dayKey =
          DateTime(
            day.date.year,
            day.date.month,
            day.date.day,
          ).toIso8601String().split('T').first;
      // a file from an older version holds full habit copies
      for (final h in day.habits) {
        h.clearHabitOnlyFields();
      }
      await daysBox.put(dayKey, day);
    }

    await rehydrateTodayFromSnapshot();

    backup.importDecisions(payload.decisions);

    if (context.mounted) {
      await context.read<HabitProvider>().importDateJoined(payload.dateJoined);
    }

    if (!context.mounted) {
      debugPrint('Mount check failed');
      return BackupOperationResult.success;
    }

    final habitProvider = context.read<HabitProvider>();
    await habitProvider.init();

    await habitProvider.assignStreaks();
    await habitProvider.recalculateLongestStreaks();
    habitProvider.statsProvider?.refreshStats(force: true);

    // the home page compares the restored Health habits with this phone
    if (context.mounted) context.read<BackupProvider>().markRestored();

    return BackupOperationResult.success;
  }

  // updates todays habits with the real day habits from backup
  //
  // keepNewerLocal (sync merges): a habit whose live day state is newer than
  // its entry in today's snapshot keeps it. That's a tap made while the merge
  // ran: the habit is changed before today's snapshot is written (with a save
  // awaited in between), and this loop awaits a save per habit too, so it can
  // read the snapshot before the tap reached it. Copying it over would undo
  // the tap, and the tap's own snapshot write would then store the undone
  // state. The merge itself keeps the newest state the same way.
  // adoptAlways: habits taken as they are (the ones the merge just added, whose
  // live state is the other device's dateless value, not a local change).
  static Future<void> rehydrateTodayFromSnapshot({
    bool keepNewerLocal = false,
    Set<int> adoptAlways = const {},
  }) async {
    final habitsBox = Hive.box<Habit>('habits');
    final daysBox = Hive.box<Day>('days');

    final now = DateTime.now();
    final todayKey =
        DateTime(
          now.year,
          now.month,
          now.day,
        ).toIso8601String().split('T').first;

    final today = daysBox.get(todayKey);
    if (today == null) return;

    final snapshotById = {for (final h in today.habits) h.id: h};
    for (final habit in habitsBox.values) {
      final snapshot = snapshotById[habit.id];
      if (snapshot == null) continue;
      if (keepNewerLocal &&
          !adoptAlways.contains(habit.id) &&
          habit.hasNewerDayStateThan(snapshot)) {
        debugPrint(
          '[SYNC]   rehydrate: habit id=${habit.id} "${habit.name}" kept its '
          'newer local day state (completed=${habit.completed})',
        );
        continue;
      }
      habit.adoptDayState(snapshot);
      if (habit.isInBox) {
        await habit.save();
      }
    }
  }

  static List<int> _randomBytes(int length) {
    return List<int>.generate(length, (_) => _rng.nextInt(256));
  }

  static Future<Map<String, dynamic>> _encryptPayload(
    Map<String, dynamic> payload,
    String passphrase,
  ) async {
    final plainBytes = utf8.encode(jsonEncode(payload));
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final secretKey = await _deriveKey(passphrase, salt);

    final secretBox = await _aes.encrypt(
      plainBytes,
      secretKey: secretKey,
      nonce: nonce,
    );

    return {
      'version': 1,
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'ciphertext': base64Encode(secretBox.cipherText),
      'tag': base64Encode(secretBox.mac.bytes),
    };
  }

  static Future<BackupData> _decryptPayload(
    Map<String, dynamic> wrapper,
    String passphrase,
  ) async {
    final salt = base64Decode(wrapper['salt'] as String);
    final nonce = base64Decode(wrapper['nonce'] as String);
    final cipher = base64Decode(wrapper['ciphertext'] as String);
    final tag = base64Decode(wrapper['tag'] as String);

    final secretKey = await _deriveKey(passphrase, salt);
    final clear = await _aes.decrypt(
      SecretBox(cipher, nonce: nonce, mac: Mac(tag)),
      secretKey: secretKey,
    );

    return BackupData.fromMap(jsonDecode(utf8.decode(clear)));
  }

  static Future<SecretKey> _deriveKey(String pass, List<int> salt) async {
    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: 200000,
      bits: 256,
    );
    return pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(pass)),
      nonce: salt,
    );
  }

  static Future<Uri?> _pickSavePath(Uint8List bytes) async {
    final now = DateTime.now();
    final day = now.day.toString().padLeft(2, '0');
    final month = now.month.toString().padLeft(2, '0');
    final year = now.year.toString().substring(2);
    final suggestedName = '$day-$month-$year-habitt-backup.habitt';

    return file_picker.FilePicker.saveFile(
      bytes: bytes,
      dialogTitle: 'Export backup',
      fileName: suggestedName,
    );
  }

  static Future<String?> pickImportPath([bool otherApps = false]) async {
    if (!otherApps) {
      final file = await file_picker.FilePicker.pickFile(
        dialogTitle: 'Import backup',
        type: file_picker.FileType.custom,
        allowedExtensions: ['habitt'],
      );
      return file?.path;
    }

    final file = await file_picker.FilePicker.pickFile(
      dialogTitle: 'Import backup',
    );
    return file?.path;
  }

  static Future<String?> _pickImportPath() => pickImportPath();

  static BackupMetadata? _parseInlineMetadata(dynamic rawMeta) {
    if (rawMeta is Map<String, dynamic>) {
      return BackupMetadata.fromMap(rawMeta);
    }
    if (rawMeta is Map) {
      return BackupMetadata.fromMap(Map<String, dynamic>.from(rawMeta));
    }
    return null;
  }

  static void _logMetadata(BackupMetadata? metadata) {
    if (metadata == null) return;
    debugPrint(
      'Importing backup from device ${metadata.model} (${metadata.os}) created at ${metadata.createdAt.toIso8601String()}',
    );
  }

  static Future<BackupMetadata> buildMetadata() async {
    final debug = debugMetadata;
    if (debug != null) return debug();
    final deviceId = await DeviceIdentity.getOrCreateId();
    final info = await DeviceIdentity.deviceInfo();
    return BackupMetadata(
      deviceId: deviceId,
      model: info['model'] ?? 'unknown',
      os: info['os'] ?? 'unknown',
      createdAt: DateTime.now().toUtc(),
    );
  }

  /// Everything on this device, not encrypted yet. [profile] is the user's
  /// name and photo, left out of files the user keeps.
  static Future<Map<String, dynamic>> buildFullPayload({
    required DateTime dateJoined,
    SyncDeviceList? devices,
    UserProfile? profile,
    UserDecisions? decisions,
  }) async => <String, dynamic>{
    'version': 2,
    'durationSchemaVersion': kDurationSecondsDataVersion,
    'metadata': (await buildMetadata()).toMap(),
    'habits': Hive.box<Habit>('habits').values.map((h) => h.toMap()).toList(),
    'days': Hive.box<Day>('days').values.map((d) => d.toMap()).toList(),
    'dateJoined': dateJoined.toIso8601String(),
    if (devices != null) 'devices': devices.toMap(),
    if (profile != null) 'profile': profile.toMap(),
    if (decisions != null) 'decisions': decisions.toMap(),
  };

  /// What changed on this device since [fromTime], null when nothing did.
  /// [profile] only when that changed too: a photo is large for a delta.
  /// [decisions] the same way, all of them.
  static Future<Map<String, dynamic>?> buildDeltaPayload({
    required DateTime fromTime,
    required DateTime dateJoined,
    SyncDeviceList? devices,
    bool devicesChanged = false,
    UserProfile? profile,
    UserDecisions? decisions,
  }) async {
    final habits = Hive.box<Habit>('habits').values.toList();
    final days = Hive.box<Day>('days').values.toList();

    // A habit is changed if it was created after fromTime, or if any
    // per-field timestamp is newer than fromTime (covers edits, completes,
    // deletes, reorders, etc.).
    final changedHabits =
        habits.where((h) {
          if (h.createdAt.isAfter(fromTime)) return true;
          return h.timestamps.values.any((t) => t.isAfter(fromTime));
        }).toList();

    // A day is changed if its single modification timestamp is after fromTime.
    final changedDays =
        days
            .where((d) => d.timestamp != null && d.timestamp!.isAfter(fromTime))
            .toList();

    debugPrint(
      '[SYNC] exportDelta: fromTime=$fromTime → ${changedHabits.length} changed habit(s), ${changedDays.length} changed day(s)',
    );
    for (final h in changedHabits) {
      debugPrint(
        '[SYNC]   habit id=${h.id} "${h.name}" completed=${h.completed} amountC=${h.amountCompleted} durationC=${h.durationCompleted} completedTs=${h.timestamps["completed"]}',
      );
    }
    for (final d in changedDays) {
      debugPrint(
        '[SYNC]   day ${d.date.toIso8601String().split("T").first} ts=${d.timestamp} habits=${d.habits.length}',
      );
    }

    if (changedHabits.isEmpty &&
        changedDays.isEmpty &&
        !devicesChanged &&
        profile == null &&
        decisions == null) {
      return null;
    }

    final metadata = await buildMetadata();
    return <String, dynamic>{
      'version': 3,
      'type': 'delta',
      'durationSchemaVersion': kDurationSecondsDataVersion,
      'fromTime': fromTime.toIso8601String(),
      'metadata': metadata.toMap(),
      'habits': changedHabits.map((h) => h.toMap()).toList(),
      'days': changedDays.map((d) => d.toMap()).toList(),
      'dateJoined': dateJoined.toIso8601String(),
      if (devices != null) 'devices': devices.toMap(),
      if (profile != null) 'profile': profile.toMap(),
      if (decisions != null) 'decisions': decisions.toMap(),
    };
  }

  // --- Google Drive Backup Functions -----------------------------------

  /// Export all Hive data as encrypted bytes for uploading to Google Drive.
  /// Uses the device keychain key (v2 format — no passphrase required).
  /// [devices] is the Drive device list (see `SyncDevicesProvider`), null
  /// on iCloud.
  static Future<Uint8List?> exportDataForGoogleDrive({
    required SecretKey secretKey,
    required HabitProvider habitProvider,
    SyncDeviceList? devices,
    UserProfile? profile,
    UserDecisions? decisions,
  }) async {
    try {
      final payload = await buildFullPayload(
        dateJoined: habitProvider.dateJoined,
        devices: devices,
        profile: profile,
        decisions: decisions,
      );

      final backupWrapper = await _encryptWithKey(payload, secretKey);
      return Uint8List.fromList(utf8.encode(jsonEncode(backupWrapper)));
    } catch (e, st) {
      debugPrint('Google Drive export failed: $e\n$st');
      return null;
    }
  }

  /// Export only the habits and days that have changed since [fromTime].

  /// Returns null when there are no changes — skips the
  /// upload step, not writing an empty delta file to Drive.
  /// [devices] rides along in every delta (Drive only); [devicesChanged]
  /// uploads one for it alone when this device changed the list.
  static Future<Uint8List?> exportDeltaForGoogleDrive({
    required SecretKey secretKey,
    required HabitProvider habitProvider,
    required DateTime fromTime,
    SyncDeviceList? devices,
    bool devicesChanged = false,
    UserProfile? profile,
    UserDecisions? decisions,
  }) async {
    try {
      final payload = await buildDeltaPayload(
        fromTime: fromTime,
        dateJoined: habitProvider.dateJoined,
        devices: devices,
        devicesChanged: devicesChanged,
        profile: profile,
        decisions: decisions,
      );
      if (payload == null) return null;

      final backupWrapper = await _encryptWithKey(payload, secretKey);
      return Uint8List.fromList(utf8.encode(jsonEncode(backupWrapper)));
    } catch (e, st) {
      debugPrint('Google Drive delta export failed: $e\n$st');
      return null;
    }
  }

  /// Decrypt Drive backup bytes using the device keychain key.
  /// Throws [FormatException] with message 'legacy_v1' if the file was
  /// encrypted with the old passphrase system — caller should handle migration.
  static Future<BackupData?> importDataFromGoogleDrive({
    required Uint8List encryptedBytes,
    required SecretKey secretKey,
  }) async {
    try {
      final content = utf8.decode(encryptedBytes);
      final wrapper = jsonDecode(content) as Map<String, dynamic>;
      final BackupData payload = await _decryptWithKey(wrapper, secretKey);
      return payload;
    } on FormatException {
      rethrow; // 'legacy_v1' — let provider handle migration
    } on SecretBoxAuthenticationError {
      debugPrint('Decryption failed: wrong key or corrupted file');
      return null;
    } catch (e, st) {
      debugPrint('Google Drive import failed: $e\n$st');
      return null;
    }
  }

  // --- Google Drive Metadata Functions ---------------------------------

  /// Export metadata as encrypted bytes using the device keychain key.
  static Future<Uint8List?> exportEncryptedMetadata({
    required SecretKey secretKey,
    BackupMetadata? metadata,
  }) async {
    try {
      metadata ??= await buildMetadata();

      final payload = <String, dynamic>{
        'version': 2,
        'metadata': metadata.toMap(),
      };

      final metadataWrapper = await _encryptWithKey(payload, secretKey);
      return Uint8List.fromList(utf8.encode(jsonEncode(metadataWrapper)));
    } catch (e, st) {
      debugPrint('Google Drive metadata export failed: $e\n$st');
      return null;
    }
  }

  /// Decrypt Drive metadata bytes using the device keychain key.
  /// Throws [FormatException] with message 'legacy_v1' if old passphrase format.
  static Future<BackupMetadata?> importMetadata({
    required Uint8List encryptedBytes,
    required SecretKey secretKey,
  }) async {
    try {
      final content = utf8.decode(encryptedBytes);
      final wrapper = jsonDecode(content) as Map<String, dynamic>;
      final metadata = await _decryptMetadataWithKey(wrapper, secretKey);
      _logMetadata(metadata);
      return metadata;
    } on FormatException {
      rethrow; // 'legacy_v1' — let provider handle migration
    } on SecretBoxAuthenticationError {
      debugPrint('Metadata decryption failed: wrong key or corrupted file');
      return null;
    } catch (e, st) {
      debugPrint('Google Drive metadata import failed: $e\n$st');
      return null;
    }
  }

  // --- Legacy passphrase helpers (kept for migration only) --------------

  static Future<BackupData?> importDataFromGoogleDriveLegacy({
    required Uint8List encryptedBytes,
    required String passphrase,
  }) async {
    try {
      final content = utf8.decode(encryptedBytes);
      final wrapper = jsonDecode(content) as Map<String, dynamic>;
      // v2/v3 backups are device-key encrypted — no salt field, can't use passphrase.
      final version = wrapper['version'] as int? ?? 1;
      if (version != 1) return null;
      final BackupData payload = await _decryptPayload(wrapper, passphrase);
      return payload;
    } on SecretBoxAuthenticationError {
      return null;
    } catch (e) {
      debugPrint('Legacy import failed: $e');
      return null;
    }
  }

  static Future<BackupMetadata?> importMetadataLegacy({
    required Uint8List encryptedBytes,
    required String passphrase,
  }) async {
    try {
      final content = utf8.decode(encryptedBytes);
      final wrapper = jsonDecode(content) as Map<String, dynamic>;

      final salt = base64Decode(wrapper['salt'] as String);
      final nonce = base64Decode(wrapper['nonce'] as String);
      final cipher = base64Decode(wrapper['ciphertext'] as String);
      final tag = base64Decode(wrapper['tag'] as String);

      final secretKey = await _deriveKey(passphrase, salt);
      final clear = await _aes.decrypt(
        SecretBox(cipher, nonce: nonce, mac: Mac(tag)),
        secretKey: secretKey,
      );

      final map = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
      return BackupMetadata.fromMap(map['metadata']);
    } on SecretBoxAuthenticationError {
      return null;
    } catch (e) {
      debugPrint('Legacy metadata import failed: $e');
      return null;
    }
  }
}
