import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../models/gallery_item.dart';
import 'location_service.dart';

class MediaImportService {
  Future<GalleryItem> importMedia(
    XFile file, {
    PhotoLocation? photoLocation,
  }) async {
    final mediaType = isVideoPath(file.path)
        ? GalleryMediaType.video
        : GalleryMediaType.image;
    final targetDirectory = await _resolveTargetDirectory(mediaType);

    final extension = path.extension(file.path).toLowerCase();
    final baseName = path.basenameWithoutExtension(file.path);
    final safeBaseName = baseName.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final fileName =
        '${DateTime.now().microsecondsSinceEpoch}_${safeBaseName.isEmpty ? 'media' : safeBaseName}$extension';
    final copiedPath = path.join(targetDirectory.path, fileName);

    await File(file.path).copy(copiedPath);

    return GalleryItem(
      type: mediaType,
      path: copiedPath,
      title: baseName.isEmpty ? fileName : baseName,
      createdAt: DateTime.now(),
      latitude: mediaType == GalleryMediaType.image
          ? photoLocation?.latitude
          : null,
      longitude: mediaType == GalleryMediaType.image
          ? photoLocation?.longitude
          : null,
    );
  }

  bool isVideoPath(String filePath) {
    final extension = path.extension(filePath).toLowerCase();
    return _videoExtensions.contains(extension);
  }

  Future<Directory> _resolveTargetDirectory(GalleryMediaType mediaType) async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final folderName =
        mediaType == GalleryMediaType.video ? 'videos' : 'images';
    final directory = Directory(
      path.join(documentsDirectory.path, 'gallery_media', folderName),
    );
    await directory.create(recursive: true);
    return directory;
  }

  static const Set<String> _videoExtensions = {
    '.3gp',
    '.avi',
    '.m4v',
    '.mkv',
    '.mov',
    '.mp4',
    '.mpeg',
    '.webm',
  };
}
