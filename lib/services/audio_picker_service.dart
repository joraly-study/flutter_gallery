import 'package:flutter/services.dart';

class PickedAudioFile {
  const PickedAudioFile({
    required this.path,
    required this.title,
  });

  final String path;
  final String title;
}

class AudioPickerService {
  static const MethodChannel _channel = MethodChannel(
    'flutter_gallery/audio_picker',
  );

  Future<PickedAudioFile?> pickAudio() async {
    final raw = await _channel.invokeMapMethod<Object?, Object?>('pickAudio');
    if (raw == null) {
      return null;
    }

    final filePath = raw['path'] as String?;
    final title = raw['title'] as String?;
    if (filePath == null || title == null) {
      return null;
    }

    return PickedAudioFile(path: filePath, title: title);
  }
}
