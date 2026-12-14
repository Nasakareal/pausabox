import 'package:audioplayers/audioplayers.dart';

class GameAudioContext {
  static final AudioContext effects = AudioContext(
    android: AudioContextAndroid(
      audioFocus: AndroidAudioFocus.none,
      usageType: AndroidUsageType.game,
      contentType: AndroidContentType.sonification,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  static final AudioContext music = AudioContext(
    android: AudioContextAndroid(
      audioFocus: AndroidAudioFocus.gain,
      usageType: AndroidUsageType.media,
      contentType: AndroidContentType.music,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );
}
