import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The part of the Google Drive API that DriveStorageAdapter uses.
class FakeDriveServer {
  final Map<String, ({String name, String? parent, Uint8List bytes})> files =
      {};
  int _nextId = 0;

  /// Requests this returns true for get a server error.
  bool Function(http.Request request) fails = (_) => false;

  Iterable<String> get names => [
    for (final f in files.values)
      if (f.parent != null) f.name,
  ];
  int get folders => files.values.where((f) => f.parent == null).length;
  Uint8List bytesOf(String part) =>
      files.values.lastWhere((f) => f.name.contains(part)).bytes;

  static bool isFolderLookup(http.Request r) =>
      r.method == 'GET' &&
      (r.url.queryParameters['q'] ?? '').startsWith('mimeType');
  static bool isDelete(http.Request r) => r.method == 'DELETE';

  http.Client client() => MockClient((request) async {
    if (fails(request)) {
      return _json({
        'error': {'code': 503, 'message': 'try again'},
      }, status: 503);
    }
    final path = request.url.path;
    switch (request.method) {
      case 'GET' when path.endsWith('/files'):
        return _json({'files': _list(request.url.queryParameters['q']!)});
      case 'GET':
        final file = files[path.split('/').last]!;
        return http.Response.bytes(
          file.bytes,
          200,
          headers: {'content-type': 'application/octet-stream'},
        );
      case 'DELETE':
        files.remove(path.split('/').last);
        return http.Response('', 204);
      case 'POST' when path.contains('/upload/'):
        final boundary =
            RegExp(
              'boundary="?([^";]+)',
            ).firstMatch(request.headers['content-type']!)!.group(1)!;
        final parts = request.body.split('--$boundary');
        String body(String part) =>
            part.substring(part.indexOf('\r\n\r\n') + 4).trim();
        return _create(
          jsonDecode(body(parts[1])) as Map<String, dynamic>,
          base64Decode(body(parts[2])),
        );
      case 'POST':
        return _create(
          jsonDecode(request.body) as Map<String, dynamic>,
          Uint8List(0),
        );
    }
    throw StateError('unexpected ${request.method} $path');
  });

  http.Response _create(Map<String, dynamic> meta, Uint8List bytes) {
    final parent = (meta['parents'] as List).single as String;
    final id = 'id-${_nextId++}';
    files[id] = (
      name: meta['name'] as String,
      parent: parent == 'root' ? null : parent,
      bytes: bytes,
    );
    return _json({'id': id});
  }

  List<Map<String, String>> _list(String q) {
    final exact = RegExp("name = '([^']*)'").firstMatch(q)?.group(1);
    final part = RegExp("name contains '([^']*)'").firstMatch(q)?.group(1);
    final parent = RegExp("'([^']*)' in parents").firstMatch(q)!.group(1);
    final now = DateTime.now().toUtc().toIso8601String();
    return [
      for (final MapEntry(key: id, value: f) in files.entries)
        if ((f.parent ?? 'root') == parent &&
            (exact == null || f.name == exact) &&
            (part == null || f.name.contains(part)))
          {'id': id, 'name': f.name, 'createdTime': now, 'modifiedTime': now},
    ];
  }

  http.Response _json(Object body, {int status = 200}) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );
}
