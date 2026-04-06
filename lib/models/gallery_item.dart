class GalleryItem {
  const GalleryItem({
    this.id,
    required this.type,
    required this.path,
    required this.title,
    required this.createdAt,
    this.latitude,
    this.longitude,
  });

  factory GalleryItem.fromMap(Map<String, Object?> map) {
    return GalleryItem(
      id: map['id'] as int?,
      type: GalleryMediaType.values.firstWhere(
        (value) => value.name == map['type'],
        orElse: () => GalleryMediaType.image,
      ),
      path: map['path'] as String,
      title: map['title'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
    );
  }

  final int? id;
  final GalleryMediaType type;
  final String path;
  final String title;
  final DateTime createdAt;
  final double? latitude;
  final double? longitude;

  bool get isVideo => type == GalleryMediaType.video;

  bool get hasLocation => latitude != null && longitude != null;

  Map<String, Object?> toMap() {
    return {
      'type': type.name,
      'path': path,
      'title': title,
      'created_at': createdAt.millisecondsSinceEpoch,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  GalleryItem copyWith({
    int? id,
  }) {
    return GalleryItem(
      id: id ?? this.id,
      type: type,
      path: path,
      title: title,
      createdAt: createdAt,
      latitude: latitude,
      longitude: longitude,
    );
  }
}

enum GalleryMediaType {
  image,
  video,
}
