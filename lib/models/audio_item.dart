class AudioItem {
  const AudioItem({
    this.id,
    required this.title,
    required this.source,
    required this.sourceType,
    required this.createdAt,
  });

  factory AudioItem.fromMap(Map<String, Object?> map) {
    return AudioItem(
      id: map['id'] as int?,
      title: map['title'] as String,
      source: map['source'] as String,
      sourceType: AudioSourceType.values.firstWhere(
        (value) => value.name == map['source_type'],
        orElse: () => AudioSourceType.file,
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  final int? id;
  final String title;
  final String source;
  final AudioSourceType sourceType;
  final DateTime createdAt;

  bool get isRemote => sourceType == AudioSourceType.url;

  Map<String, Object?> toMap() {
    return {
      'title': title,
      'source': source,
      'source_type': sourceType.name,
      'created_at': createdAt.millisecondsSinceEpoch,
    };
  }

  AudioItem copyWith({
    int? id,
  }) {
    return AudioItem(
      id: id ?? this.id,
      title: title,
      source: source,
      sourceType: sourceType,
      createdAt: createdAt,
    );
  }
}

enum AudioSourceType {
  file,
  url,
}
