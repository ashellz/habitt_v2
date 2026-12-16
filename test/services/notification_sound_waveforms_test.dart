import 'package:flutter_test/flutter_test.dart';
import 'package:habitt/services/notification_sound_waveforms.dart';
import 'package:habitt/services/notification_sounds.dart';

void main() {
  test('every stock sound has a waveform', () {
    expect(SoundWaveform.byKey.keys, unorderedEquals(NotificationSounds.keys));
  });
}
