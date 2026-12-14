import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// One file of [AutoBackupService].
class AutoBackup {
  const AutoBackup({required this.path, required this.savedAt});

  final String path;
  final DateTime savedAt;
}

/// Backups the app saves by itself before Habitt Sync replaces habits, so a
/// wrong choice can be undone. Kept in the app's own folder and listed in
/// Local Backups. Same format as an export without a PIN.
class AutoBackupService {
  AutoBackupService._();

  static const _kept = 5;
  static const _suffix = '.habitt';

  @visibleForTesting
  static Directory? debugDirectory;

  static Future<Directory> _directory() async {
    final debug = debugDirectory;
    if (debug != null) return debug;
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/auto_backups');
  }

  /// Saves [payload] (see `BackupService.buildFullPayload`). Throws when that
  /// fails; whoever is about to replace the data must not go on then.
  static Future<void> save(Map<String, dynamic> payload) async {
    final directory = await _directory();
    await directory.create(recursive: true);
    final content = jsonEncode({...payload, 'version': 1, 'encrypted': false});
    final name = '${DateTime.now().millisecondsSinceEpoch}$_suffix';
    // under another name until it's complete
    final file = File('${directory.path}/$name.tmp');
    await file.writeAsString(content, flush: true);
    await file.rename('${directory.path}/$name');

    for (final old in (await list()).skip(_kept)) {
      try {
        await File(old.path).delete();
      } catch (_) {
        // tried again next time
      }
    }
  }

  /// Newest first.
  static Future<List<AutoBackup>> list() async {
    final directory = await _directory();
    if (!await directory.exists()) return [];
    final backups = <AutoBackup>[];
    await for (final file in directory.list()) {
      final name = file.uri.pathSegments.last;
      if (file is! File || !name.endsWith(_suffix)) continue;
      final ms = int.tryParse(name.substring(0, name.length - _suffix.length));
      if (ms == null) continue;
      backups.add(
        AutoBackup(
          path: file.path,
          savedAt: DateTime.fromMillisecondsSinceEpoch(ms),
        ),
      );
    }
    return backups..sort((a, b) => b.savedAt.compareTo(a.savedAt));
  }
}
