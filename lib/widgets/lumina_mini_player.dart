import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';

import '../theme/lumina_colors.dart';
import '../theme/lumina_haptics.dart';
import '../theme/lumina_motion.dart';
import '../theme/lumina_shapes.dart';
import 'cached_artwork.dart';

/// Mini-Player flotante compacto estilo Spotify Mobile (60/120 FPS).
///
/// Características:
/// - Cápsula elevada (`shapes.miniPlayer = 8`, margen horizontal 8dp) sobre
///   superficie `surfaceElevated` (`#282828` en oscuro) con sombra discreta.
/// - Carátula `40x40` (`shapes.artworkSmall = 4`), botón Favorito opcional y
///   Play/Pause con área táctil mínima de `48x48`.
/// - Gesto de swipe horizontal para cambiar a pista siguiente o anterior.
/// - Barra de progreso inferior de `2dp` aislada en [RepaintBoundary] y
///   [StreamBuilder] propio para cero lag.
class LuminaMiniPlayer extends StatefulWidget {
  final MediaItem item;
  final AudioHandler audioHandler;
  final VoidCallback onTap;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  const LuminaMiniPlayer({
    super.key,
    required this.item,
    required this.audioHandler,
    required this.onTap,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  @override
  State<LuminaMiniPlayer> createState() => _LuminaMiniPlayerState();
}

class _LuminaMiniPlayerState extends State<LuminaMiniPlayer> {
  double _dragDeltaX = 0.0;

  void _handlePlayPause(BuildContext context, bool playing) {
    LuminaHaptics.fire(context, HapticEvent.commit);
    final action = playing
        ? widget.audioHandler.pause()
        : widget.audioHandler.play();
    unawaited(
      action.catchError((Object error, StackTrace stack) {
        debugPrint(
          'Error toggling play/pause from mini player: $error\n$stack',
        );
      }),
    );
  }

  void _handleNext(BuildContext context) {
    LuminaHaptics.fire(context, HapticEvent.commit);
    unawaited(
      widget.audioHandler.skipToNext().catchError((
        Object error,
        StackTrace stack,
      ) {
        debugPrint('Error skipping to next from mini player: $error\n$stack');
      }),
    );
  }

  void _handlePrevious(BuildContext context) {
    LuminaHaptics.fire(context, HapticEvent.commit);
    unawaited(
      widget.audioHandler.skipToPrevious().catchError((
        Object error,
        StackTrace stack,
      ) {
        debugPrint(
          'Error skipping to previous from mini player: $error\n$stack',
        );
      }),
    );
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragDeltaX = (_dragDeltaX + details.delta.dx).clamp(-64.0, 64.0);
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    final swipedNext = _dragDeltaX < -36.0 || velocity < -300.0;
    final swipedPrevious = _dragDeltaX > 36.0 || velocity > 300.0;

    setState(() => _dragDeltaX = 0.0);

    if (swipedNext) {
      _handleNext(context);
    } else if (swipedPrevious) {
      _handlePrevious(context);
    }
  }

  void _onHorizontalDragCancel() {
    if (_dragDeltaX != 0.0) {
      setState(() => _dragDeltaX = 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final motion = LuminaMotion.of(context);
    final textTheme = Theme.of(context).textTheme;
    final songId = int.tryParse(widget.item.id) ?? 0;

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 8, 6),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: _onHorizontalDragUpdate,
          onHorizontalDragEnd: _onHorizontalDragEnd,
          onHorizontalDragCancel: _onHorizontalDragCancel,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(shapes.miniPlayer),
              boxShadow: [
                BoxShadow(
                  color: colors.shadow,
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(shapes.miniPlayer),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onTap,
                  borderRadius: BorderRadius.circular(shapes.miniPlayer),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          8,
                          7,
                          4,
                          7,
                        ),
                        child: Row(
                          children: [
                            CachedArtwork(
                              songId: songId,
                              width: 40,
                              height: 40,
                              borderRadius: shapes.artworkSmall,
                              size: 160,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: AnimatedSlide(
                                offset: LuminaMotion.isReduced(context)
                                    ? Offset.zero
                                    : Offset(_dragDeltaX / 360.0, 0),
                                duration: LuminaMotion.resolve(
                                  context,
                                  motion.short,
                                ),
                                curve: motion.press,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.item.title,
                                      style: textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      widget.item.artist ?? 'Desconocido',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (widget.onToggleFavorite != null)
                              IconButton(
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                icon: Icon(
                                  widget.isFavorite
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: widget.isFavorite
                                      ? colors.accent
                                      : colors.textSecondary,
                                  size: 22,
                                ),
                                tooltip: widget.isFavorite
                                    ? 'Quitar de favoritos'
                                    : 'Añadir a favoritos',
                                onPressed: () {
                                  LuminaHaptics.fire(
                                    context,
                                    HapticEvent.select,
                                  );
                                  widget.onToggleFavorite?.call();
                                },
                              )
                            else
                              IconButton(
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                icon: Icon(
                                  Icons.skip_next_rounded,
                                  color: colors.textPrimary,
                                  size: 26,
                                ),
                                tooltip: 'Siguiente',
                                onPressed: () => _handleNext(context),
                              ),
                            StreamBuilder<PlaybackState>(
                              stream: widget.audioHandler.playbackState,
                              builder: (context, snapshot) {
                                final playing = snapshot.data?.playing ?? false;
                                return IconButton(
                                  constraints: const BoxConstraints(
                                    minWidth: 48,
                                    minHeight: 48,
                                  ),
                                  icon: Icon(
                                    playing
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 28,
                                    color: colors.textPrimary,
                                  ),
                                  tooltip: playing ? 'Pausar' : 'Reproducir',
                                  onPressed: () =>
                                      _handlePlayPause(context, playing),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      _MiniPlayerProgressBar(
                        totalDuration: widget.item.duration ?? Duration.zero,
                        colors: colors,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra de progreso fina de 2 px pegada al borde inferior interno del
/// Mini-Player (aislada en RepaintBoundary).
class _MiniPlayerProgressBar extends StatelessWidget {
  final Duration totalDuration;
  final LuminaColors colors;

  const _MiniPlayerProgressBar({
    required this.totalDuration,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    if (totalDuration.inMilliseconds <= 0) {
      return const SizedBox(height: 2);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: RepaintBoundary(
        child: StreamBuilder<Duration>(
          stream: AudioService.position,
          builder: (context, snapshot) {
            final position = snapshot.data ?? Duration.zero;
            final double fraction =
                (position.inMilliseconds / totalDuration.inMilliseconds).clamp(
                  0.0,
                  1.0,
                );

            return SizedBox(
              height: 2,
              width: double.infinity,
              child: DecoratedBox(
                decoration: BoxDecoration(color: colors.trackBase),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FractionallySizedBox(
                    widthFactor: fraction,
                    child: ColoredBox(color: colors.textPrimary),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
