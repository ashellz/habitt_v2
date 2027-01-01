import 'package:audioplayers/audioplayers.dart';

/// The effects of the yearly story, in `assets/sound/story/`. The music is
/// `music.m4a` next to them.
enum StorySound { tick, pop, thud, chime, whoosh }

/// Plays them next to whatever the user is listening to, and not at all while
/// the phone is on silent, like the sound of a completed habit.
class StorySounds {
  StorySounds();

  /// Replaced in tests, which have no audio.
  static StorySounds Function() create = StorySounds.new;

  final Map<StorySound, Future<AudioPlayer?>> _players = {};
  Future<AudioPlayer?>? _music;
  Future<void>? _fading;
  bool _musicOn = false;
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

  /// Starts the music or goes on with it, or fades it out.
  Future<void> music(bool on) async {
    if (_gone || on == _musicOn) return;
    _musicOn = on;
    try {
      final player = await (_music ??= _load('music.m4a', loops: true));
      // it may have been switched again while it loaded
      if (player == null || _gone || _musicOn != on) return;
      if (on) {
        await player.setVolume(1);
        await player.resume();
      } else {
        await (_fading = _fadeOut(player));
      }
    } catch (_) {
      // the story goes on without it
    }
  }

  Future<void> _fadeOut(AudioPlayer player) async {
    for (var step = 7; step >= 0; step--) {
      if (_musicOn) return;
      await player.setVolume(step / 8);
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
    if (!_musicOn) await player.pause();
  }

  Future<void> dispose() async {
    // the music goes out with the page
    if (!_gone) await music(false);
    _gone = true;
    try {
      await _fading;
      await (await _music)?.dispose();
    } catch (_) {
      // it never loaded
    }
    for (final loading in _players.values) {
      try {
        await (await loading)?.dispose();
      } catch (_) {
        // it never loaded
      }
    }
  }

  Future<AudioPlayer?> _player(StorySound sound) =>
      _players[sound] ??= _load('${sound.name}.wav');

  Future<AudioPlayer?> _load(String file, {bool loops = false}) async {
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
      await player.setPlayerMode(
        loops ? PlayerMode.mediaPlayer : PlayerMode.lowLatency,
      );
      await player.setReleaseMode(loops ? ReleaseMode.loop : ReleaseMode.stop);
      await player.setSource(AssetSource('sound/story/$file'));
      return player;
    } catch (_) {
      return null;
    }
  }
}
