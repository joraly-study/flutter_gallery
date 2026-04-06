import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/gallery_item.dart';

class GalleryFeedCard extends StatefulWidget {
  const GalleryFeedCard({
    super.key,
    required this.item,
    required this.isActive,
  });

  final GalleryItem item;
  final bool isActive;

  @override
  State<GalleryFeedCard> createState() => _GalleryFeedCardState();
}

class _GalleryFeedCardState extends State<GalleryFeedCard> {
  VideoPlayerController? _controller;
  bool _hasVideoError = false;

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  @override
  void didUpdateWidget(covariant GalleryFeedCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.item.path != widget.item.path ||
        oldWidget.item.type != widget.item.type) {
      _disposeController();
      _initializeVideo();
    }

    if (!widget.isActive && _controller?.value.isPlaying == true) {
      _controller?.pause();
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _initializeVideo() {
    if (!widget.item.isVideo) {
      return;
    }

    _hasVideoError = false;
    final controller = VideoPlayerController.file(File(widget.item.path));
    _controller = controller;
    controller
      ..addListener(_onControllerChanged)
      ..initialize().then((_) {
        controller.setLooping(true);
        if (mounted) {
          setState(() {});
        }
      }).catchError((_) {
        if (mounted) {
          setState(() {
            _hasVideoError = true;
          });
        }
      });
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _disposeController() {
    _controller?.removeListener(_onControllerChanged);
    _controller?.dispose();
    _controller = null;
  }

  Future<void> _toggleVideoPlayback() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
  }

  Future<void> _seekTo(double milliseconds) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    await controller.seekTo(Duration(milliseconds: milliseconds.round()));
  }

  Future<void> _seekRelative(int seconds) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final duration = controller.value.duration;
    final target = controller.value.position + Duration(seconds: seconds);
    final clamped = Duration(
      milliseconds: target.inMilliseconds.clamp(
        0,
        duration.inMilliseconds,
      ),
    );
    await controller.seekTo(clamped);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F0F172A),
            blurRadius: 26,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildTag(
                            widget.item.isVideo ? 'Видео' : 'Фото',
                            const Color(0xFF38BDF8),
                          ),
                          if (widget.item.hasLocation)
                            _buildTag(
                              '${widget.item.latitude!.toStringAsFixed(4)}, ${widget.item.longitude!.toStringAsFixed(4)}',
                              const Color(0xFF34D399),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: widget.item.isVideo
                    ? _buildVideoContent()
                    : _buildImageContent(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageContent() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          File(widget.item.path),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            return _buildErrorPlaceholder('Не удалось открыть изображение');
          },
        ),
        _buildGradientOverlay(),
        Positioned(
          left: 18,
          right: 18,
          bottom: 18,
          child: Text(
            _formatDate(widget.item.createdAt),
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ],
    );
  }

  Widget _buildVideoContent() {
    final controller = _controller;
    if (_hasVideoError || controller == null) {
      return _buildErrorPlaceholder('Не удалось открыть видео');
    }

    if (!controller.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    final position = controller.value.position;
    final duration = controller.value.duration;
    final sliderMax =
        duration.inMilliseconds <= 0 ? 1.0 : duration.inMilliseconds.toDouble();
    final sliderValue = position.inMilliseconds
        .clamp(0, duration.inMilliseconds)
        .toDouble();

    return Stack(
      fit: StackFit.expand,
      children: [
        FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: controller.value.size.width,
            height: controller.value.size.height,
            child: VideoPlayer(controller),
          ),
        ),
        _buildGradientOverlay(),
        Positioned.fill(
          child: Center(
            child: IconButton.filledTonal(
              onPressed: () {
                _toggleVideoPlayback();
              },
              style: IconButton.styleFrom(
                backgroundColor: Colors.black.withOpacity(0.45),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.all(22),
              ),
              iconSize: 34,
              icon: Icon(
                controller.value.isPlaying
                    ? Icons.pause_rounded
                    : Icons.play_arrow_rounded,
              ),
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 12,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                  ),
                  child: Slider(
                    value: sliderValue,
                    max: sliderMax,
                    onChanged: (value) {
                      _seekTo(value);
                    },
                  ),
                ),
                Row(
                  children: [
                    Text(
                      _formatDuration(position),
                      style: const TextStyle(color: Colors.white70),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => _seekRelative(-10),
                      color: Colors.white,
                      icon: const Icon(Icons.replay_10_rounded),
                    ),
                    IconButton(
                      onPressed: () {
                        _toggleVideoPlayback();
                      },
                      color: Colors.white,
                      icon: Icon(
                        controller.value.isPlaying
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_fill_rounded,
                      ),
                    ),
                    IconButton(
                      onPressed: () => _seekRelative(10),
                      color: Colors.white,
                      icon: const Icon(Icons.forward_10_rounded),
                    ),
                    const Spacer(),
                    Text(
                      _formatDuration(duration),
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGradientOverlay() {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0x22000000),
            Color(0xAA000000),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.75)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildErrorPlaceholder(String message) {
    return Container(
      color: const Color(0xFF111827),
      child: Center(
        child: Text(
          message,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Colors.white,
              ),
        ),
      ),
    );
  }

  String _formatDate(DateTime dateTime) {
    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final hour = dateTime.hour.toString().padLeft(2, '0');
    final minute = dateTime.minute.toString().padLeft(2, '0');
    return '$day.$month.${dateTime.year}  $hour:$minute';
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
