import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import '../models/audio_item.dart';

class MusicPlayerPanel extends StatelessWidget {
  const MusicPlayerPanel({
    super.key,
    required this.player,
    required this.activeItem,
    required this.onTogglePlayback,
    required this.onSeekTo,
    required this.onSeekBackward,
    required this.onSeekForward,
  });

  final AudioPlayer player;
  final AudioItem? activeItem;
  final Future<void> Function()? onTogglePlayback;
  final Future<void> Function(double milliseconds) onSeekTo;
  final Future<void> Function() onSeekBackward;
  final Future<void> Function() onSeekForward;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(28),
      ),
      child: activeItem == null
          ? _buildInactiveState(context)
          : StreamBuilder<PlayerState>(
              stream: player.playerStateStream,
              builder: (context, stateSnapshot) {
                return StreamBuilder<Duration?>(
                  stream: player.durationStream,
                  builder: (context, durationSnapshot) {
                    final duration = durationSnapshot.data ?? Duration.zero;

                    return StreamBuilder<Duration>(
                      stream: player.positionStream,
                      builder: (context, positionSnapshot) {
                        final position = positionSnapshot.data ?? Duration.zero;
                        final sliderMax = duration.inMilliseconds <= 0
                            ? 1.0
                            : duration.inMilliseconds.toDouble();
                        final sliderValue = position.inMilliseconds
                            .clamp(0, duration.inMilliseconds)
                            .toDouble();
                        final isPlaying = stateSnapshot.data?.playing ?? false;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Сейчас играет',
                              style:
                                  Theme.of(context).textTheme.titleLarge?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              activeItem!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  Theme.of(context).textTheme.headlineSmall?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              activeItem!.isRemote
                                  ? 'Источник: URL'
                                  : 'Источник: локальный файл',
                              style:
                                  Theme.of(context).textTheme.bodyLarge?.copyWith(
                                        color: Colors.white70,
                                      ),
                            ),
                            const SizedBox(height: 18),
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3,
                                thumbShape: const RoundSliderThumbShape(
                                  enabledThumbRadius: 6,
                                ),
                              ),
                              child: Slider(
                                value: sliderValue,
                                max: sliderMax,
                                onChanged: (value) {
                                  onSeekTo(value);
                                },
                              ),
                            ),
                            Row(
                              children: [
                                Text(
                                  _formatDuration(position),
                                  style:
                                      const TextStyle(color: Colors.white70),
                                ),
                                const Spacer(),
                                Text(
                                  _formatDuration(duration),
                                  style:
                                      const TextStyle(color: Colors.white70),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  onPressed: () {
                                    onSeekBackward();
                                  },
                                  style: IconButton.styleFrom(
                                    backgroundColor:
                                        Colors.white.withOpacity(0.08),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.replay_10_rounded),
                                ),
                                const SizedBox(width: 12),
                                IconButton.filled(
                                  onPressed: onTogglePlayback == null
                                      ? null
                                      : () {
                                          onTogglePlayback!();
                                        },
                                  style: IconButton.styleFrom(
                                    backgroundColor: const Color(0xFF14B8A6),
                                    foregroundColor: const Color(0xFF042F2E),
                                    padding: const EdgeInsets.all(18),
                                  ),
                                  iconSize: 34,
                                  icon: Icon(
                                    isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                IconButton(
                                  onPressed: () {
                                    onSeekForward();
                                  },
                                  style: IconButton.styleFrom(
                                    backgroundColor:
                                        Colors.white.withOpacity(0.08),
                                    foregroundColor: Colors.white,
                                  ),
                                  icon: const Icon(Icons.forward_10_rounded),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildInactiveState(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Плеер',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 12),
        Text(
          'Выберите трек из списка, чтобы начать воспроизведение.',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Colors.white70,
              ),
        ),
      ],
    );
  }

  String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}
