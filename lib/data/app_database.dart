import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/audio_item.dart';
import '../models/gallery_item.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }
    _database = await _openDatabase();
    return _database!;
  }

  Future<List<GalleryItem>> fetchGalleryItems() async {
    final db = await database;
    final items = await db.query(
      'gallery_items',
      orderBy: 'created_at DESC, id DESC',
    );
    return items.map(GalleryItem.fromMap).toList();
  }

  Future<List<AudioItem>> fetchAudioItems() async {
    final db = await database;
    final items = await db.query(
      'audio_items',
      orderBy: 'created_at DESC, id DESC',
    );
    return items.map(AudioItem.fromMap).toList();
  }

  Future<GalleryItem> insertGalleryItem(GalleryItem item) async {
    final db = await database;
    final id = await db.insert('gallery_items', item.toMap());
    return item.copyWith(id: id);
  }

  Future<AudioItem> insertAudioItem(AudioItem item) async {
    final db = await database;
    final id = await db.insert('audio_items', item.toMap());
    return item.copyWith(id: id);
  }

  Future<Database> _openDatabase() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final dbPath = path.join(documentsDirectory.path, 'gallery_music.db');

    return openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE gallery_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            path TEXT NOT NULL,
            title TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            latitude REAL,
            longitude REAL
          )
        ''');

        await db.execute('''
          CREATE TABLE audio_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            source TEXT NOT NULL,
            source_type TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
      },
    );
  }
}
