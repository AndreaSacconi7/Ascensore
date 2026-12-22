import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../state/settings.dart';

/// The noises of the lift and of the cards, one file each in `assets/sounds`.
enum Sound { bell, card, tap, ride, trick, miss, special }

/// Plays nothing: tests and previews use it as it is.
class Sounds {
  const Sounds();

  void play(Sound sound) {}
}

/// Plays the files, unless the player turned the sound off. A sound that cannot be played is no reason to stop a game,
/// so errors (a browser that waits for the first tap, no audio device) are only logged.
class AssetSounds extends Sounds {
  AssetSounds(this._settings);

  final Settings _settings;
  final Map<Sound, Future<AudioPlayer>> _players = {};

  @override
  void play(Sound sound) {
    if (_settings.sound) _play(sound).ignore();
  }

  Future<void> _play(Sound sound) async {
    try {
      final player = await (_players[sound] ??= _load(sound));
      await player.stop();
      await player.resume();
    } catch (e) {
      _players.remove(sound)?.ignore();
      debugPrint('Sound ${sound.name} not played: $e');
    }
  }

  static Future<AudioPlayer> _load(Sound sound) async {
    final player = AudioPlayer();
    // Short effects over whatever the player is listening to, silent when an iPhone is
    if (!kIsWeb) {
      await player.setAudioContext(AudioContext(
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.game,
          audioFocus: AndroidAudioFocus.none,
        ),
      ));
    }
    await player.setReleaseMode(ReleaseMode.stop);
    await player.setSource(AssetSource('sounds/${sound.name}.wav'));
    return player;
  }
}
