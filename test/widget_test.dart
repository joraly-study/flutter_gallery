import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_gallery/models/audio_item.dart';
import 'package:flutter_gallery/models/gallery_item.dart';

void main() {
  test('gallery item keeps media type and location in map', () {
    final item = GalleryItem(
      id: 1,
      type: GalleryMediaType.video,
      path: '/tmp/video.mp4',
      title: 'video',
      createdAt: DateTime.fromMillisecondsSinceEpoch(1000),
      latitude: 53.9,
      longitude: 27.56,
    );

    final restored = GalleryItem.fromMap({
      'id': item.id,
      ...item.toMap(),
    });

    expect(restored.isVideo, isTrue);
    expect(restored.latitude, 53.9);
    expect(restored.longitude, 27.56);
  });

  test('audio item restores remote source type from map', () {
    final item = AudioItem(
      id: 7,
      title: 'track',
      source: 'https://example.com/audio.mp3',
      sourceType: AudioSourceType.url,
      createdAt: DateTime.fromMillisecondsSinceEpoch(2000),
    );

    final restored = AudioItem.fromMap({
      'id': item.id,
      ...item.toMap(),
    });

    expect(restored.isRemote, isTrue);
    expect(restored.source, contains('example.com'));
  });
}
