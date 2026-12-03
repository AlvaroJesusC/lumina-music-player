import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import '../services/audio_handler.dart';
import '../services/sleep_timer_service.dart';
import '../theme/lumina_colors.dart';
import '../theme/lumina_haptics.dart';
import '../theme/lumina_shapes.dart';
import 'cached_artwork.dart';

/// Modal estilo Spotify Mobile para visualizar y gestionar la "Fila de reproducción" (Cola).
class QueueBottomSheet extends StatefulWidget {
  final AudioHandler audioHandler;

  const QueueBottomSheet({super.key, required this.audioHandler});

  static void show(BuildContext context, AudioHandler audioHandler) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => QueueBottomSheet(audioHandler: audioHandler),
    );
  }

  @override
  State<QueueBottomSheet> createState() => _QueueBottomSheetState();
}

class _QueueBottomSheetState extends State<QueueBottomSheet> {
  MyAudioHandler get _handler => widget.audioHandler as MyAudioHandler;

  void _handlePlayPause(bool isPlaying) {
    LuminaHaptics.fire(context, HapticEvent.commit);
    final future = isPlaying
        ? widget.audioHandler.pause()
        : widget.audioHandler.play();
    unawaited(
      future.catchError((Object e, StackTrace s) {
        debugPrint('Error toggling play/pause in queue sheet: $e\n$s');
      }),
    );
  }

  void _handleToggleShuffle(bool isShuffle) {
    LuminaHaptics.fire(context, HapticEvent.select);
    final nextMode = isShuffle
        ? AudioServiceShuffleMode.none
        : AudioServiceShuffleMode.all;
    unawaited(
      widget.audioHandler.setShuffleMode(nextMode).catchError((
        Object e,
        StackTrace s,
      ) {
        debugPrint('Error toggling shuffle in queue sheet: $e\n$s');
      }),
    );
  }

  void _handleReorder(
    List<int> upcomingIndices,
    int oldIdx,
    int newIdx,
  ) {
    var targetIdx = newIdx;
    if (targetIdx > oldIdx) targetIdx -= 1;
    if (oldIdx == targetIdx) return;
    if (oldIdx < 0 || oldIdx >= upcomingIndices.length) return;
    if (targetIdx < 0 || targetIdx >= upcomingIndices.length) return;

    final fromEffective = upcomingIndices[oldIdx];
    final toEffective = upcomingIndices[targetIdx];

    LuminaHaptics.fire(context, HapticEvent.select);
    unawaited(
      _handler
          .reorderEffectiveQueueItem(fromEffective, toEffective)
          .catchError((Object e, StackTrace s) {
            debugPrint('Error reordering queue item: $e\n$s');
          }),
    );
  }

  void _handleRemove(int effectiveIdx) {
    LuminaHaptics.fire(context, HapticEvent.select);
    unawaited(
      _handler.removeEffectiveQueueItemAt(effectiveIdx).catchError((
        Object e,
        StackTrace s,
      ) {
        debugPrint('Error removing queue item: $e\n$s');
      }),
    );
  }

  void _handleSkipToItem(int actualIdx) {
    LuminaHaptics.fire(context, HapticEvent.commit);
    unawaited(
      widget.audioHandler.skipToQueueItem(actualIdx).catchError((
        Object e,
        StackTrace s,
      ) {
        debugPrint('Error skipping to queue item: $e\n$s');
      }),
    );
  }

  void _showSleepTimerModal(BuildContext context) {
    final timerService = SleepTimerService.instance;
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: colors.surfaceElevated,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(shapes.sheet),
            ),
          ),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.borderMuted,
                    borderRadius: BorderRadius.circular(shapes.pill),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Temporizador de apagado',
                  style: textTheme.titleMedium?.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _timerOption(ctx, '15 minutos', const Duration(minutes: 15)),
                _timerOption(ctx, '30 minutos', const Duration(minutes: 30)),
                _timerOption(ctx, '45 minutos', const Duration(minutes: 45)),
                _timerOption(ctx, '1 hora', const Duration(hours: 1)),
                ListTile(
                  leading: Icon(
                    Icons.music_off_rounded,
                    color: colors.textSecondary,
                  ),
                  title: Text(
                    'Al final de esta canción',
                    style: textTheme.bodyLarge?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  onTap: () {
                    timerService.startEndOfSongTimer(widget.audioHandler);
                    Navigator.pop(ctx);
                    if (mounted) setState(() {});
                  },
                ),
                if (timerService.isActive)
                  ListTile(
                    leading: Icon(
                      Icons.close_rounded,
                      color: colors.error,
                    ),
                    title: Text(
                      'Desactivar temporizador',
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      timerService.cancelTimer();
                      Navigator.pop(ctx);
                      if (mounted) setState(() {});
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _timerOption(BuildContext ctx, String title, Duration duration) {
    final colors = LuminaColors.of(ctx);
    final textTheme = Theme.of(ctx).textTheme;
    return ListTile(
      leading: Icon(Icons.bedtime_outlined, color: colors.textSecondary),
      title: Text(
        title,
        style: textTheme.bodyLarge?.copyWith(color: colors.textPrimary),
      ),
      onTap: () {
        SleepTimerService.instance.startTimer(duration, widget.audioHandler);
        Navigator.pop(ctx);
        if (mounted) setState(() {});
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final bg = colors.surfaceElevated;
    final cardBg = colors.surface;

    return ValueListenableBuilder<int>(
      valueListenable: _handler.queueRevision,
      builder: (context, _, _) {
        return StreamBuilder<MediaItem?>(
          stream: widget.audioHandler.mediaItem,
          builder: (context, mediaSnapshot) {
            final currentMediaItem = mediaSnapshot.data;

            final effectiveItems = _handler.effectiveQueueItems;
            final currentEffectiveIdx = _handler.currentEffectiveQueueIndex;

            final upcomingIndices = <int>[];
            if (currentEffectiveIdx != -1 &&
                currentEffectiveIdx < effectiveItems.length - 1) {
              for (
                var i = currentEffectiveIdx + 1;
                i < effectiveItems.length;
                i++
              ) {
                upcomingIndices.add(i);
              }
            }

            return Container(
              height: MediaQuery.sizeOf(context).height * 0.78,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(shapes.sheet),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(top: 12, bottom: 14),
                        decoration: BoxDecoration(
                          color: colors.borderMuted,
                          borderRadius: BorderRadius.circular(shapes.pill),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Fila de reproducción',
                            style: textTheme.titleLarge?.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          RichText(
                            text: TextSpan(
                              style: textTheme.bodyMedium?.copyWith(
                                color: colors.textSecondary,
                              ),
                              children: [
                                const TextSpan(text: 'Reproduciendo '),
                                TextSpan(
                                  text:
                                      currentMediaItem?.title ?? 'Lumina Music',
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (currentMediaItem != null)
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(shapes.card),
                        ),
                        child: Row(
                          children: [
                            CachedArtwork(
                              songId: int.tryParse(currentMediaItem.id) ?? 0,
                              width: 48,
                              height: 48,
                              borderRadius: shapes.artworkSmall,
                              size: 150,
                              nullArtworkWidget: Container(
                                width: 48,
                                height: 48,
                                color: colors.surfaceHighest,
                                child: Icon(
                                  Icons.music_note_rounded,
                                  color: colors.accent,
                                  size: 24,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.graphic_eq_rounded,
                                        size: 15,
                                        color: colors.accentInk,
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          currentMediaItem.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodyLarge?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: colors.accentInk,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    currentMediaItem.artist ?? 'Desconocido',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            StreamBuilder<PlaybackState>(
                              stream: widget.audioHandler.playbackState,
                              builder: (context, playbackSnapshot) {
                                final isPlaying =
                                    playbackSnapshot.data?.playing ?? false;
                                return Semantics(
                                  button: true,
                                  label: isPlaying ? 'Pausar' : 'Reproducir',
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: () => _handlePlayPause(isPlaying),
                                    child: Container(
                                      width: 40,
                                      height: 40,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: colors.playerPlayBg,
                                      ),
                                      child: Icon(
                                        isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        color: colors.playerPlayFg,
                                        size: 22,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 4,
                      ),
                      child: StreamBuilder<PlaybackState>(
                        stream: widget.audioHandler.playbackState,
                        builder: (context, playbackSnapshot) {
                          final isShuffle =
                              (playbackSnapshot.data?.shuffleMode ??
                                  AudioServiceShuffleMode.none) !=
                              AudioServiceShuffleMode.none;
                          return Row(
                            children: [
                              Icon(
                                isShuffle
                                    ? Icons.shuffle_rounded
                                    : Icons.format_list_bulleted_rounded,
                                size: 16,
                                color: isShuffle
                                    ? colors.accentInk
                                    : colors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isShuffle
                                    ? 'Reproduciendo en modo aleatorio'
                                    : 'A continuación en la fila',
                                style: textTheme.labelMedium?.copyWith(
                                  color: isShuffle
                                      ? colors.accentInk
                                      : colors.textSecondary,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${upcomingIndices.length} restantes',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.textTertiary,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    Divider(height: 14, color: colors.hairline),
                    Expanded(
                      child: upcomingIndices.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.queue_music_rounded,
                                    size: 48,
                                    color: colors.textTertiary,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'No hay más canciones en la fila',
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: colors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Theme(
                              data: Theme.of(context).copyWith(
                                canvasColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                              ),
                              child: ReorderableListView.builder(
                                buildDefaultDragHandles: false,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                itemCount: upcomingIndices.length,
                                onReorder: (oldIdx, newIdx) => _handleReorder(
                                  upcomingIndices,
                                  oldIdx,
                                  newIdx,
                                ),
                                itemBuilder: (context, index) {
                                  final effectiveIdx = upcomingIndices[index];
                                  final item = effectiveItems[effectiveIdx];
                                  final actualIdx = _handler.getActualIndex(
                                    effectiveIdx,
                                  );
                                  final isQueued = _handler.isUserQueued(item);

                                  return Container(
                                    key: ValueKey<String>(
                                      _handler.queueEntryKey(
                                        item,
                                        effectiveIdx,
                                      ),
                                    ),
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 2,
                                    ),
                                    child: ListTile(
                                      dense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                      leading: CachedArtwork(
                                        songId: int.tryParse(item.id) ?? 0,
                                        width: 44,
                                        height: 44,
                                        borderRadius: shapes.artworkSmall,
                                        size: 120,
                                        nullArtworkWidget: Container(
                                          width: 44,
                                          height: 44,
                                          color: colors.surfaceHighest,
                                          child: Icon(
                                            Icons.music_note_rounded,
                                            size: 20,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ),
                                      title: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              item.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.bodyLarge
                                                  ?.copyWith(
                                                    color: colors.textPrimary,
                                                  ),
                                            ),
                                          ),
                                          if (isQueued) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: colors.accentSoft,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      shapes.badge,
                                                    ),
                                              ),
                                              child: Text(
                                                'En cola',
                                                style: textTheme.labelSmall
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: colors.accentInk,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      subtitle: Text(
                                        item.artist ?? 'Desconocido',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                              color: colors.textTertiary,
                                            ),
                                            tooltip: 'Quitar de la fila',
                                            onPressed: () =>
                                                _handleRemove(effectiveIdx),
                                          ),
                                          ReorderableDragStartListener(
                                            index: index,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 4,
                                                  ),
                                              child: Icon(
                                                Icons.drag_handle_rounded,
                                                color: colors.textTertiary,
                                                size: 22,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      onTap: () => _handleSkipToItem(actualIdx),
                                    ),
                                  );
                                },
                              ),
                            ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: bg,
                        border: Border(
                          top: BorderSide(color: colors.hairline, width: 1),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: StreamBuilder<PlaybackState>(
                              stream: widget.audioHandler.playbackState,
                              builder: (context, playbackSnapshot) {
                                final isShuffle =
                                    (playbackSnapshot.data?.shuffleMode ??
                                        AudioServiceShuffleMode.none) !=
                                    AudioServiceShuffleMode.none;
                                return InkWell(
                                  onTap: () => _handleToggleShuffle(isShuffle),
                                  borderRadius: BorderRadius.circular(
                                    shapes.pill,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isShuffle
                                          ? colors.accent
                                          : cardBg,
                                      borderRadius: BorderRadius.circular(
                                        shapes.pill,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.shuffle_rounded,
                                          color: isShuffle
                                              ? colors.onAccent
                                              : colors.textPrimary,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Aleatorio',
                                          style: textTheme.labelMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                color: isShuffle
                                                    ? colors.onAccent
                                                    : colors.textPrimary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          ValueListenableBuilder<int?>(
                            valueListenable: SleepTimerService
                                .instance
                                .remainingMinutesNotifier,
                            builder: (context, remainingMinutes, _) {
                              final isTimerActive =
                                  SleepTimerService.instance.isActive;
                              final timerLabel =
                                  SleepTimerService.instance.label;

                              return Expanded(
                                child: InkWell(
                                  onTap: () => _showSleepTimerModal(context),
                                  borderRadius: BorderRadius.circular(
                                    shapes.pill,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isTimerActive
                                          ? colors.accent
                                          : cardBg,
                                      borderRadius: BorderRadius.circular(
                                        shapes.pill,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.bedtime_outlined,
                                          color: isTimerActive
                                              ? colors.onAccent
                                              : colors.textPrimary,
                                          size: 18,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            timerLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.labelMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                  color: isTimerActive
                                                      ? colors.onAccent
                                                      : colors.textPrimary,
                                                ),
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
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
