import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:googleapis/drive/v3.dart' as drive_api;
import 'package:http/http.dart' as http;

import 'cloud_stall.dart';
import 'cloud_storage_adapter.dart';

class _GoogleAuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  // every Drive request gets time limits (see StallGuardClient)
  final http.Client _client;
  _GoogleAuthClient(this._headers, http.Client inner)
    : _client = StallGuardClient(inner);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _client.send(request);
  }
}

/// Drive-scope access token for [account], only if it can be had without any
/// UI. Null means the scope isn't granted (revoked / never granted); errors
/// (no network etc.) are thrown.
///
/// Goes through the platform interface rather than
/// `GoogleSignInAccount.authorizationClient` so it also works for an account
/// restored from saved state, without authenticating first. On Android
/// authenticating on cold start means Credential Manager, which shows a
/// "sign in with Google" sheet whenever it can't auto-select; authorization
/// only needs the account email.
///
/// A fetch that hasn't answered within [driveTokenLimit] throws
/// [CloudStallException].
Future<String?> driveAccessToken(GoogleIdentity account) async {
  final tokens = await withStallLimit(
    GoogleSignInPlatform.instance.clientAuthorizationTokensForScopes(
      ClientAuthorizationTokensForScopesParameters(
        request: AuthorizationRequestDetails(
          scopes: const [drive_api.DriveApi.driveFileScope],
          userId: account.id,
          email: account.email,
          promptIfUnauthorized: false,
        ),
      ),
    ),
    driveTokenLimit,
    'Drive token',
  );
  return tokens?.accessToken;
}

const Duration driveTokenLimit = Duration(seconds: 20);

/// Google Drive implementation of [CloudStorageAdapter].
/// All files live inside a single `habitt_backups/` folder in Drive root.
class DriveStorageAdapter implements CloudStorageAdapter {
  /// [openClient] makes the HTTP client for each request; tests pass a fake.
  DriveStorageAdapter({
    required GoogleIdentity account,
    http.Client Function() openClient = http.Client.new,
  }) : _account = account,
       _openClient = openClient;

  final GoogleIdentity _account;
  final http.Client Function() _openClient;

  // Cached after first lookup to avoid repeated Drive API round-trips.
  String? _cachedFolderId;

  static const _folderName = 'habitt_backups';
  static const _folderMime = 'application/vnd.google-apps.folder';

  // Failures are thrown, never answered with "nothing there": a sync that takes
  // a failed lookup for an empty Drive uploads this device's data and key over
  // what is there.

  Future<drive_api.DriveApi> _getDrive() async {
    final token = await driveAccessToken(_account);
    if (token == null) throw StateError('Drive access not granted');
    return drive_api.DriveApi(
      _GoogleAuthClient({
        'Authorization': 'Bearer $token',
        'X-Goog-AuthUser': '0',
      }, _openClient()),
    );
  }

  /// The backup folder's id, or null when there is none.
  Future<String?> _findFolder(drive_api.DriveApi drive) async {
    if (_cachedFolderId != null) return _cachedFolderId;
    final found = await drive.files.list(
      q:
          "mimeType = '$_folderMime' and name = '$_folderName'"
          " and trashed = false and 'root' in parents",
      $fields: 'files(id,name)',
      spaces: 'drive',
    );
    final files = found.files;
    if (files == null) throw StateError('Drive folder lookup gave no list');
    return _cachedFolderId = files.firstOrNull?.id;
  }

  Future<String> _findOrCreateFolder(drive_api.DriveApi drive) async {
    final existing = await _findFolder(drive);
    if (existing != null) return existing;
    final created = await drive.files.create(
      drive_api.File()
        ..name = _folderName
        ..mimeType = _folderMime
        ..parents = ['root'],
      $fields: 'id',
    );
    return _cachedFolderId = created.id!;
  }

  Future<Uint8List?> _downloadFileId(
    drive_api.DriveApi drive,
    String fileId,
  ) async {
    final response =
        await drive.files.get(
              fileId,
              downloadOptions: drive_api.DownloadOptions.fullMedia,
            )
            as drive_api.Media;
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      bytes.addAll(chunk);
    }
    return Uint8List.fromList(bytes);
  }

  @override
  Future<void> upload(String filename, Uint8List bytes) async {
    final drive = await _getDrive();
    final folderId = await _findOrCreateFolder(drive);

    final media = drive_api.Media(Stream.value(bytes.toList()), bytes.length);
    final file =
        drive_api.File()
          ..name = filename
          ..parents = [folderId];
    await drive.files.create(file, uploadMedia: media);
  }

  @override
  Future<Uint8List?> download(String filename) async {
    final drive = await _getDrive();
    final folderId = await _findFolder(drive);
    if (folderId == null) return null;

    final found = await drive.files.list(
      q: "name = '$filename' and '$folderId' in parents and trashed = false",
      $fields: 'files(id)',
    );
    if (found.files == null || found.files!.isEmpty) return null;
    final fileId = found.files!.first.id;
    if (fileId == null) return null;
    return _downloadFileId(drive, fileId);
  }

  @override
  Future<Uint8List?> downloadById(String id) async {
    final drive = await _getDrive();
    return _downloadFileId(drive, id);
  }

  @override
  Future<void> delete(String id) async {
    try {
      final drive = await _getDrive();
      await drive.files.delete(id);
    } on CloudStallException {
      rethrow;
    } catch (e) {
      debugPrint('[Drive] delete($id) error: $e');
    }
  }

  @override
  Future<void> deleteAll() async {
    final drive = await _getDrive();
    final folderId = await _findFolder(drive);
    if (folderId == null) return;
    final found = await drive.files.list(
      q: "'$folderId' in parents and trashed = false",
      pageSize: 1000,
      $fields: 'files(id)',
    );
    for (final f in found.files ?? const <drive_api.File>[]) {
      if (f.id == null) continue;
      try {
        await drive.files.delete(f.id!);
      } on drive_api.DetailedApiRequestError catch (e) {
        if (e.status != 404) rethrow; // 404: gone already
      }
    }
  }

  @override
  Future<List<CloudFileInfo>> listFiles({
    required String nameContains,
    DateTime? modifiedAfter,
    DateTime? createdBefore,
  }) async {
    final drive = await _getDrive();
    final folderId = await _findFolder(drive);
    if (folderId == null) return [];

    var q =
        "name contains '$nameContains' and '$folderId' in parents"
        " and trashed = false";
    if (modifiedAfter != null) {
      q += " and modifiedTime > '${modifiedAfter.toUtc().toIso8601String()}'";
    }
    if (createdBefore != null) {
      q += " and createdTime < '${createdBefore.toUtc().toIso8601String()}'";
    }

    final res = await drive.files.list(
      q: q,
      pageSize: 1000,
      $fields: 'files(id,name,createdTime,modifiedTime)',
    );

    return (res.files ?? [])
        .where((f) => f.id != null)
        .map(
          (f) => CloudFileInfo(
            id: f.id!,
            name: f.name ?? '',
            createdTime: f.createdTime,
            modifiedTime: f.modifiedTime,
          ),
        )
        .toList();
  }

  @override
  Future<Uint8List?> downloadKeyFile() => download('key.key');

  @override
  Future<void> uploadKeyFile(Uint8List bytes) async {
    await deleteKeyFile();
    await upload('key.key', bytes);
  }

  @override
  Future<void> deleteKeyFile() async {
    final drive = await _getDrive();
    final folderId = await _findFolder(drive);
    if (folderId == null) return;
    final found = await drive.files.list(
      q: "name = 'key.key' and '$folderId' in parents and trashed = false",
      $fields: 'files(id)',
    );
    for (final f in (found.files ?? [])) {
      if (f.id != null) await drive.files.delete(f.id!);
    }
  }

  @override
  Future<bool> get isAvailable async {
    try {
      await _getDrive();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> dispose() async {
    _cachedFolderId = null;
  }

  /// Returns true if [e] is a Google Drive storage quota exceeded error
  /// (HTTP 403 storageQuotaExceeded).
  static bool isQuotaExceededError(Object e) {
    if (e is drive_api.DetailedApiRequestError && e.status == 403) {
      final msg = (e.message ?? '').toLowerCase();
      return msg.contains('quota') || msg.contains('storage');
    }
    // Catch via string in case of wrapping by http layer.
    final str = e.toString().toLowerCase();
    return str.contains('storagequotaexceeded') ||
        (str.contains('status: 403') && str.contains('quota'));
  }
}
