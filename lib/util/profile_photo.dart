import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:habitt/models/user_profile.dart';
import 'package:image/image.dart' as img;

/// Side of the stored photo. Shown at 140 points at most, so sharp at 3x.
const int kProfilePhotoSide = 384;

/// [source] as the small square JPEG that is stored and synced: upright, cut
/// to the middle and without metadata such as the location. Null when it
/// can't be read as an image.
Future<Uint8List?> toProfilePhoto(Uint8List source) async {
  try {
    // decoded by the platform, which reads what the phone's camera writes and
    // applies its rotation
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(source),
      getTargetSize: (width, height) {
        final scale = kProfilePhotoSide / math.min(width, height);
        if (scale >= 1) return const ui.TargetImageSize();
        return ui.TargetImageSize(
          width: math.max(kProfilePhotoSide, (width * scale).round()),
          height: math.max(kProfilePhotoSide, (height * scale).round()),
        );
      },
    );
    final decoded = (await codec.getNextFrame()).image;
    codec.dispose();

    final side = math.min(decoded.width, decoded.height);
    final target = ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble());
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      // JPEG has no transparency
      ..drawRect(target, ui.Paint()..color = const ui.Color(0xFFFFFFFF))
      ..drawImageRect(
        decoded,
        target.translate(
          ((decoded.width - side) ~/ 2).toDouble(),
          ((decoded.height - side) ~/ 2).toDouble(),
        ),
        target,
        ui.Paint(),
      );
    final picture = recorder.endRecording();
    final square = await picture.toImage(side, side);
    picture.dispose();
    decoded.dispose();
    final pixels = await square.toByteData();
    square.dispose();
    if (pixels == null) return null;
    return await compute(_encode, (side, pixels.buffer.asUint8List()));
  } catch (e) {
    debugPrint('Profile photo could not be converted: ${e.runtimeType}');
    return null;
  }
}

/// Whether [bytes] can be shown.
Future<bool> isReadableImage(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    (await codec.getNextFrame()).image.dispose();
    codec.dispose();
    return true;
  } catch (_) {
    return false;
  }
}

Uint8List? _encode((int, Uint8List) input) {
  final (side, pixels) = input;
  final image = img.Image.fromBytes(
    width: side,
    height: side,
    bytes: pixels.buffer,
    bytesOffset: pixels.offsetInBytes,
    numChannels: 4,
  );
  for (final quality in const [80, 65, 50, 35, 20]) {
    final jpeg = img.encodeJpg(image, quality: quality);
    if (jpeg.length <= kProfilePhotoMaxBytes) return jpeg;
  }
  return null;
}
