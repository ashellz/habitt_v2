import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/models/user_profile.dart';
import 'package:habitt/util/profile_photo.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Red on the left half, blue on the right.
  img.Image twoColours(int width, int height) {
    final image = img.Image(width: width, height: height);
    for (final p in image) {
      p.x < width ~/ 2 ? p.setRgb(255, 0, 0) : p.setRgb(0, 0, 255);
    }
    return image;
  }

  test('a large, turned photo gets small, square, upright and clean', () async {
    final source = twoColours(3000, 2000);
    source.exif.imageIfd.orientation = 6; // turned by 90 degrees
    source.exif.imageIfd['Artist'] = 'Somebody';
    final bytes = img.encodeJpg(source);
    expect(img.decodeJpgExif(bytes)!.imageIfd['Artist'].toString(), 'Somebody');

    final result = (await toProfilePhoto(bytes))!;
    expect(result.length, lessThanOrEqualTo(kProfilePhotoMaxBytes));
    final photo = img.decodeJpg(result)!;
    expect((photo.width, photo.height), (kProfilePhotoSide, kProfilePhotoSide));
    expect(img.decodeJpgExif(result)?.imageIfd['Artist'], isNull);
    // red was left and is on top now
    final top = photo.getPixel(192, 20);
    final bottom = photo.getPixel(192, 364);
    expect(top.r, greaterThan(200));
    expect(bottom.b, greaterThan(200));
  });

  test('noise still fits', () async {
    final noise = img.Image(width: 800, height: 800);
    var seed = 1;
    for (final p in noise) {
      seed = (seed * 1103515245 + 12345) & 0x7fffffff;
      p.setRgb(seed >> 8 & 255, seed >> 12 & 255, seed >> 16 & 255);
    }
    final result = (await toProfilePhoto(img.encodePng(noise)))!;
    expect(result.length, lessThanOrEqualTo(kProfilePhotoMaxBytes));
  });

  test('a small photo is not blown up', () async {
    final result = (await toProfilePhoto(img.encodePng(twoColours(100, 60))))!;
    final photo = img.decodeJpg(result)!;
    expect((photo.width, photo.height), (60, 60));
  });

  test('something else is refused', () async {
    expect(await toProfilePhoto(Uint8List.fromList([1, 2, 3])), isNull);
    expect(await isReadableImage(Uint8List.fromList([0xFF, 0xD8, 1])), isFalse);
  });
}
