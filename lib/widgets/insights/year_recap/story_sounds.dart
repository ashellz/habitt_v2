import 'package:audioplayers/audioplayers.dart';

/// The effects of the yearly story, in `assets/sound/story/`.
enum StorySound { tick, pop, thud, chime, whoosh }

/// Plays them next to whatever the user is listening to, and not at all while
/// the phone is on silent, like the sound of a completed habit.
class StorySounds {
  StorySounds();

  /// Replaced in tests, which have no audio.
  static StorySounds Function() create = StorySounds.new;

  final Map<StorySound, Future<AudioPlayer?>> _players = {};
  bool _gone = false;

  /// Loads them all, so that the first ones aren't late.
  void prepare() {
    for (final s in StorySound.values) {
      _player(s);
    }
  }

  Future<void> play(StorySound sound) async {
    try {
      final player = await _player(sound);
      if (player == null || _gone) return;
      await player.stop();
      await player.resume();
    } catch (_) {
      // the story goes on without it
    }
  }

  Future<void> dispose() async {
    _gone = true;
    for (final loading in _players.values) {
      try {
        await (await loading)?.dispose();
      } catch (_) {
        // it never loaded
      }
    }
  }

  Future<AudioPlayer?> _player(StorySound sound) =>
      _players[sound] ??= _load(sound);

  Future<AudioPlayer?> _load(StorySound sound) async {
    try {
      final player = AudioPlayer();
      await player.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.assistanceSonification,
            audioFocus: AndroidAudioFocus.none,
          ),
          iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        ),
      );
      await player.setPlayerMode(PlayerMode.lowLatency);
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setSource(AssetSource('sound/story/${sound.name}.wav'));
      return player;
    } catch (_) {
      return null;
    }
  }
}
