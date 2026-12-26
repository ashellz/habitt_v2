import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/user_profile.dart';
import 'package:habitt/providers/profile_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _past = DateTime.utc(2020);
final _future = DateTime.utc(2100);

Uint8List _bytes(int n) => Uint8List.fromList([0xFF, 0xD8, n]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory folder;
  late SharedPreferences prefs;
  var edits = 0;

  File file() => File('${folder.path}/profile_picture.jpg');

  /// Converting only marks the photo; 0 can't be read.
  Future<Uint8List?> convert(Uint8List source) async =>
      source.last == 0 ? null : _bytes(source.last);

  Future<ProfileProvider> start() async {
    final profile = ProfileProvider(
      prefs,
      folder: () async => folder,
      convert: convert,
      isReadable: (bytes) async => bytes.last != 0,
    )..onEdited = () => edits++;
    await profile.load();
    await profile.idle;
    return profile;
  }

  Future<void> given(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    prefs = await SharedPreferences.getInstance();
  }

  setUp(() async {
    edits = 0;
    folder = await Directory.systemTemp.createTemp('profile_test');
    await given({});
  });
  tearDown(() => folder.delete(recursive: true));

  group('the photo from an older version', () {
    test('is found when the app folder moved', () async {
      await given({'profile_image_path': '/old/folder/profile_picture.jpg'});
      await file().writeAsBytes([9, 9, 7]);
      expect((await start()).hasPhoto, isTrue);
    });

    test('is found when its path was already forgotten', () async {
      await file().writeAsBytes([9, 9, 7]);
      final profile = await start();
      expect(profile.hasPhoto, isTrue);
      expect(await file().readAsBytes(), _bytes(7)); // converted
      expect(profile.forUpload!.photo.changedAt, kProfileOldest);
    });

    test('stays but is not sent when it cannot be converted', () async {
      await file().writeAsBytes([9, 9, 0]);
      final profile = await start();
      expect(profile.hasPhoto, isTrue);
      expect(profile.forUpload, isNull);
      expect(await file().readAsBytes(), [9, 9, 0]);

      await profile.save(name: 'Ana');
      expect(profile.hasPhoto, isTrue);
      await profile.mergeIncoming(
        UserProfile(photo: ProfileField(_bytes(5), _past)),
        full: true,
      );
      expect(await file().readAsBytes(), _bytes(5));
    });
  });

  test('an empty name counts as none', () async {
    await given({'name': '  '});
    final profile = await start();
    expect(profile.name, isNull);
    await profile.save(name: ' ');
    expect(profile.name, isNull);
    expect(edits, 0);
  });

  test('saving changes only what is given', () async {
    final profile = await start();
    await profile.save(name: 'Ana', photo: _bytes(1));
    await profile.save(name: 'Bea');
    expect(profile.name, 'Bea');
    expect(await file().readAsBytes(), _bytes(1));

    await profile.save(removePhoto: true);
    expect(profile.hasPhoto, isFalse);
    expect(profile.name, 'Bea');
    expect(await file().exists(), isFalse);

    final restarted = await start();
    expect(restarted.name, 'Bea');
    expect(restarted.hasPhoto, isFalse);
    // still known as removed, for the other devices
    expect(restarted.forUpload!.photo.changedAt, isNotNull);
  });

  test('a photo that cannot be read saves nothing', () async {
    final profile = await start();
    await profile.save(name: 'Ana', photo: _bytes(1));
    await expectLater(
      profile.save(name: 'Bea', photo: _bytes(0)),
      throwsA(isA<ProfilePhotoException>()),
    );
    expect(profile.name, 'Ana');
    expect(await file().readAsBytes(), _bytes(1));
  });

  group('sending', () {
    test('an existing name goes up once after the update', () async {
      await given({'name': 'Ana'});
      final before = DateTime.now().subtract(const Duration(seconds: 1));
      final profile = await start();
      expect(profile.changedSince(before), isTrue);
      final after = DateTime.now().add(const Duration(seconds: 1));
      expect((await start()).changedSince(after), isFalse);
    });

    test('nothing to send on a new install', () async {
      final profile = await start();
      expect(profile.forUpload, isNull);
      expect(profile.changedSince(_past), isFalse);
    });

    test('a full backup without it makes this device send its own', () async {
      final profile = await start();
      await profile.save(name: 'Ana');
      await prefs.setInt('profile_upload_marked_at', 1);
      await profile.mergeIncoming(null, full: false);
      expect(profile.changedSince(_past), isFalse);
      await profile.mergeIncoming(null, full: true);
      expect(profile.changedSince(_past), isTrue);
      expect(profile.name, 'Ana');
    });
  });

  group('receiving', () {
    test('newer changes win and are kept', () async {
      final profile = await start();
      await profile.save(name: 'Ana', photo: _bytes(1));
      var notified = 0;
      profile.addListener(() => notified++);
      await profile.mergeIncoming(
        UserProfile(
          name: ProfileField('Bea', _future),
          photo: ProfileField(_bytes(2), _past),
        ),
        full: false,
      );
      expect(notified, 1);
      expect(edits, 1); // only the user's own
      final restarted = await start();
      expect(restarted.name, 'Bea');
      expect(await file().readAsBytes(), _bytes(1));
    });

    test('a broken photo is ignored, the name is not', () async {
      final profile = await start();
      await profile.save(photo: _bytes(1));
      await profile.mergeIncoming(
        UserProfile(
          name: ProfileField('Bea', _future),
          photo: ProfileField(_bytes(0), _future),
        ),
        full: false,
      );
      expect(profile.name, 'Bea');
      expect(await file().readAsBytes(), _bytes(1));
    });
  });

  group('joining', () {
    test('takes over the synced name, also after a restart', () async {
      final profile = await start();
      await profile.save(name: 'New phone', photo: _bytes(1));
      await profile.startJoining();
      final restarted = await start();
      await restarted.mergeIncoming(
        UserProfile(name: ProfileField('Synced', _past)),
        full: true,
      );
      expect(restarted.name, 'Synced');
      expect(restarted.hasPhoto, isTrue);

      // what only this device had is current now and goes up
      final before = DateTime.now().subtract(const Duration(seconds: 1));
      await restarted.finishJoining();
      expect(restarted.forUpload!.name.changedAt, _past);
      expect(restarted.forUpload!.photo.changedAt!.isAfter(before), isTrue);
    });
  });
}
