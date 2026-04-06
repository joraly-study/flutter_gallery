import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';

import 'data/app_database.dart';
import 'models/audio_item.dart';
import 'models/gallery_item.dart';
import 'services/audio_picker_service.dart';
import 'services/location_service.dart';
import 'services/media_import_service.dart';
import 'widgets/gallery_feed_card.dart';
import 'widgets/music_player_panel.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AppDatabase _database = AppDatabase.instance;
  final ImagePicker _imagePicker = ImagePicker();
  final MediaImportService _mediaImportService = MediaImportService();
  final LocationService _locationService = LocationService();
  final AudioPickerService _audioPickerService = AudioPickerService();
  final AudioPlayer _audioPlayer = AudioPlayer();
  final TextEditingController _audioUrlController = TextEditingController();

  bool _isLoading = true;
  bool _isSavingGallery = false;
  bool _isSavingAudio = false;
  int _tabIndex = 0;
  int _activeFeedIndex = 0;

  List<GalleryItem> _galleryItems = const [];
  List<AudioItem> _audioItems = const [];
  AudioItem? _activeAudioItem;

  @override
  void initState() {
    super.initState();
    _loadSavedData();
    _audioPlayer.playerStateStream.listen((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _audioUrlController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final galleryItems = await _database.fetchGalleryItems();
      final audioItems = await _database.fetchAudioItems();
      if (!mounted) {
        return;
      }

      setState(() {
        _galleryItems = galleryItems;
        _audioItems = audioItems;
        if (_activeFeedIndex >= _galleryItems.length) {
          _activeFeedIndex = 0;
        }
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
      });
      _showSnackBar('Не удалось загрузить данные: $error');
    }
  }

  Future<void> _pickGalleryMedia() async {
    if (_isSavingGallery) {
      return;
    }

    setState(() {
      _isSavingGallery = true;
    });

    try {
      final files = await _imagePicker.pickMultipleMedia(
        requestFullMetadata: false,
      );

      if (files.isEmpty) {
        return;
      }

      final hasPhotos = files.any(
        (file) => !_mediaImportService.isVideoPath(file.path),
      );
      final photoLocation =
          hasPhotos ? await _locationService.tryGetPhotoLocation() : null;

      for (final file in files) {
        final item = await _mediaImportService.importMedia(
          file,
          photoLocation: photoLocation,
        );
        await _database.insertGalleryItem(item);
      }

      await _loadSavedData();
      if (!mounted) {
        return;
      }

      final locationTail = hasPhotos && photoLocation == null
          ? '. Фото сохранены без геопозиции'
          : '';
      _showSnackBar('Добавлено ${files.length} файлов$locationTail');
    } catch (error) {
      _showSnackBar('Не удалось добавить медиа: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSavingGallery = false;
        });
      }
    }
  }

  Future<void> _pickAudioFile() async {
    if (_isSavingAudio) {
      return;
    }

    setState(() {
      _isSavingAudio = true;
    });

    try {
      final pickedAudio = await _audioPickerService.pickAudio();
      if (pickedAudio == null) {
        return;
      }

      final savedItem = AudioItem(
        title: pickedAudio.title,
        source: pickedAudio.path,
        sourceType: AudioSourceType.file,
        createdAt: DateTime.now(),
      );

      await _database.insertAudioItem(savedItem);
      await _loadSavedData();
      if (_audioItems.isNotEmpty) {
        await _loadAudio(_audioItems.first, autoplay: true);
      }
      _showSnackBar('Аудиофайл добавлен');
    } catch (error) {
      _showSnackBar('Не удалось загрузить аудио: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSavingAudio = false;
        });
      }
    }
  }

  Future<void> _addAudioUrl() async {
    final rawUrl = _audioUrlController.text.trim();
    if (rawUrl.isEmpty) {
      _showSnackBar('Введите ссылку на аудио');
      return;
    }

    final uri = Uri.tryParse(rawUrl);
    final isHttpUrl = uri != null &&
        uri.hasScheme &&
        (uri.scheme == 'http' || uri.scheme == 'https');
    if (!isHttpUrl) {
      _showSnackBar('Ссылка должна начинаться с http:// или https://');
      return;
    }

    setState(() {
      _isSavingAudio = true;
    });

    try {
      final lastSegment = uri!.pathSegments.isNotEmpty
          ? Uri.decodeComponent(uri.pathSegments.last)
          : uri.host;
      final title = lastSegment.isEmpty ? uri.host : lastSegment;

      await _database.insertAudioItem(
        AudioItem(
          title: title,
          source: rawUrl,
          sourceType: AudioSourceType.url,
          createdAt: DateTime.now(),
        ),
      );

      _audioUrlController.clear();
      await _loadSavedData();
      if (_audioItems.isNotEmpty) {
        await _loadAudio(_audioItems.first, autoplay: true);
      }
      _showSnackBar('URL-аудио сохранено');
    } catch (error) {
      _showSnackBar('Не удалось сохранить ссылку: $error');
    } finally {
      if (mounted) {
        setState(() {
          _isSavingAudio = false;
        });
      }
    }
  }

  Future<void> _loadAudio(
    AudioItem item, {
    bool autoplay = false,
  }) async {
    try {
      if (_activeAudioItem?.id != item.id) {
        if (item.isRemote) {
          await _audioPlayer.setUrl(item.source);
        } else {
          await _audioPlayer.setFilePath(item.source);
        }
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _activeAudioItem = item;
      });

      if (autoplay) {
        await _audioPlayer.play();
      }
    } catch (error) {
      _showSnackBar('Не удалось открыть аудио: $error');
    }
  }

  Future<void> _toggleAudioPlayback(AudioItem item) async {
    if (_activeAudioItem?.id != item.id) {
      await _loadAudio(item, autoplay: true);
      return;
    }

    final playerState = _audioPlayer.playerState;
    if (playerState.processingState == ProcessingState.completed) {
      await _audioPlayer.seek(Duration.zero);
    }

    if (_audioPlayer.playing) {
      await _audioPlayer.pause();
    } else {
      await _audioPlayer.play();
    }
  }

  Future<void> _toggleCurrentAudioPlayback() async {
    final item = _activeAudioItem;
    if (item == null) {
      return;
    }
    await _toggleAudioPlayback(item);
  }

  Future<void> _seekAudioTo(double milliseconds) async {
    await _audioPlayer.seek(
      Duration(milliseconds: milliseconds.round()),
    );
  }

  Future<void> _seekAudioRelative(int seconds) async {
    final duration = _audioPlayer.duration;
    if (duration == null) {
      return;
    }

    final currentPosition = _audioPlayer.position;
    final target = currentPosition + Duration(seconds: seconds);
    final clamped = Duration(
      milliseconds: target.inMilliseconds.clamp(
        0,
        duration.inMilliseconds,
      ),
    );
    await _audioPlayer.seek(clamped);
  }

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final content = _isLoading
        ? const Center(child: CircularProgressIndicator())
        : AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _tabIndex == 0 ? _buildGalleryTab() : _buildMusicTab(),
          );

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFFF7ED),
              Color(0xFFE0F2FE),
              Color(0xFFECFDF5),
            ],
          ),
        ),
        child: SafeArea(child: content),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) {
          setState(() {
            _tabIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.photo_library_outlined),
            selectedIcon: Icon(Icons.photo_library),
            label: 'Галерея',
          ),
          NavigationDestination(
            icon: Icon(Icons.library_music_outlined),
            selectedIcon: Icon(Icons.library_music),
            label: 'Музыка',
          ),
        ],
      ),
    );
  }

  Widget _buildGalleryTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Галерея',
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Лента фото и видео с сохранением в SQLite и поддержкой перемотки.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: const Color(0xFF334155),
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed: _isSavingGallery ? null : _pickGalleryMedia,
                icon: _isSavingGallery
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_photo_alternate_outlined),
                label: const Text('Добавить'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              _buildInfoChip('${_galleryItems.length} элементов'),
              if (_galleryItems.isNotEmpty) ...[
                const SizedBox(width: 8),
                _buildInfoChip(
                  '${_activeFeedIndex + 1}/${_galleryItems.length}',
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _galleryItems.isEmpty
              ? _buildEmptyState(
                  icon: Icons.perm_media_outlined,
                  title: 'Лента пока пустая',
                  subtitle: 'Добавьте фото или видео, и они появятся в вертикальной ленте.',
                )
              : PageView.builder(
                  scrollDirection: Axis.vertical,
                  itemCount: _galleryItems.length,
                  onPageChanged: (index) {
                    setState(() {
                      _activeFeedIndex = index;
                    });
                  },
                  itemBuilder: (context, index) {
                    final item = _galleryItems[index];
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                      child: GalleryFeedCard(
                        key: ValueKey(item.id ?? item.path),
                        item: item,
                        isActive: index == _activeFeedIndex,
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildMusicTab() {
    return SingleChildScrollView(
      key: const ValueKey('music-tab'),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Музыка',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Добавляйте локальные аудиофайлы и URL, затем слушайте их с паузой и перемоткой.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: const Color(0xFF334155),
                ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.78),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
	                Row(
	                  children: [
	                    FilledButton.icon(
	                      onPressed: _isSavingAudio ? null : _pickAudioFile,
	                      icon: _isSavingAudio
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.upload_file_outlined),
	                      label: const Text('Загрузить файл'),
	                    ),
	                    const SizedBox(width: 12),
	                    Expanded(
	                      child: Text(
	                        'или добавьте ссылку вручную',
	                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
	                              color: const Color(0xFF475569),
	                            ),
	                      ),
	                    ),
	                  ],
	                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _audioUrlController,
                  decoration: InputDecoration(
                    labelText: 'URL аудио',
                    hintText: 'https://example.com/audio.mp3',
                    filled: true,
                    fillColor: Colors.white,
                    suffixIcon: IconButton(
                      onPressed: _isSavingAudio ? null : _addAudioUrl,
                      icon: const Icon(Icons.add_link),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  keyboardType: TextInputType.url,
                  onSubmitted: (_) {
                    if (!_isSavingAudio) {
                      _addAudioUrl();
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          MusicPlayerPanel(
            player: _audioPlayer,
            activeItem: _activeAudioItem,
            onTogglePlayback: _activeAudioItem == null
                ? null
                : _toggleCurrentAudioPlayback,
            onSeekTo: _seekAudioTo,
            onSeekBackward: () => _seekAudioRelative(-10),
            onSeekForward: () => _seekAudioRelative(10),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text(
                'Сохранённые треки',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(width: 8),
              _buildInfoChip('${_audioItems.length} элементов'),
            ],
          ),
          const SizedBox(height: 12),
          if (_audioItems.isEmpty)
            _buildEmptyState(
              icon: Icons.music_note_outlined,
              title: 'Музыкальный раздел пуст',
              subtitle:
                  'Загрузите файл с устройства или добавьте ссылку на аудио.',
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _audioItems.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = _audioItems[index];
                final isActive = _activeAudioItem?.id == item.id;
                final isPlaying = isActive && _audioPlayer.playing;

                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => _toggleAudioPlayback(item),
                    child: Ink(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.86),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isActive
                              ? const Color(0xFF0F766E)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? const Color(0xFF0F766E)
                                  : const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Icon(
                              isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: isActive
                                  ? Colors.white
                                  : const Color(0xFF0F172A),
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  item.isRemote
                                      ? item.source
                                      : 'Локальный файл',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: const Color(0xFF475569),
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item.isRemote ? 'URL' : 'FILE',
                            style:
                                Theme.of(context).textTheme.labelLarge?.copyWith(
                                      color: const Color(0xFF0F766E),
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.82),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFD1FAE5)),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: const Color(0xFF065F46),
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(20),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.82),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: const Color(0xFF0F766E)),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: const Color(0xFF475569),
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
