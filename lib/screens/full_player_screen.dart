import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_video_progress_bar/audio_video_progress_bar.dart';
import 'package:flutter/material.dart';

import '../services/equalizer_settings.dart';
import '../services/playback_transition_settings.dart';
import '../services/sleep_timer_service.dart';
import '../theme/lumina_colors.dart';
import '../theme/lumina_haptics.dart';
import '../theme/lumina_motion.dart';
import '../theme/lumina_shapes.dart';
import '../widgets/cached_artwork.dart';
import '../widgets/crossfade_settings_sheet.dart';
import '../widgets/equalizer_sheet.dart';
import '../widgets/player_background.dart';
import '../widgets/queue_bottom_sheet.dart';

/// Reproductor a pantalla completa estilo Spotify Mobile a 60/120 FPS.
///
/// Implementa las directivas de `DESIGN.md` y las skills del proyecto:
/// - `design-system-structure`: Consume exclusivamente tokens semánticos.
/// - `motion-and-haptics`: Morphing de Play/Pause, micro-escala al pulsar y
///   swipe de carátula respetando `MediaQuery.disableAnimationsOf(context)`.
/// - `flutter-performance`: Scrubber aislado en `StreamBuilder` +
///   `RepaintBoundary`, cero `setState()` global por posición.
class FullPlayerScreen extends StatefulWidget {
  final AudioHandler audioHandler;
  final Set<int> favoriteIds;
  final void Function(int) onToggleFavorite;

  const FullPlayerScreen({
    super.key,
    required this.audioHandler,
    required this.favoriteIds,
    required this.onToggleFavorite,
  });

  @override
  State<FullPlayerScreen> createState() => _FullPlayerScreenState();
}

class _FullPlayerScreenState extends State<FullPlayerScreen> {
  void _showQueueModal(BuildContext context) {
    LuminaHaptics.fire(context, HapticEvent.select);
    QueueBottomSheet.show(context, widget.audioHandler);
  }

  void _showEqualizerModal(BuildContext context) {
    LuminaHaptics.fire(context, HapticEvent.select);
    EqualizerSheet.show(context);
  }

  void _showCrossfadeModal(BuildContext context) {
    LuminaHaptics.fire(context, HapticEvent.select);
    CrossfadeSettingsSheet.show(context);
  }

  void _showSleepTimerModal(BuildContext context) {
    LuminaHaptics.fire(context, HapticEvent.select);
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final timerService = SleepTimerService.instance;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(shapes.sheet)),
      ),
      builder: (sheetCtx) {
        final options = <(String, VoidCallback)>[
          (
            '5 minutos',
            () => timerService.startTimer(
              const Duration(minutes: 5),
              widget.audioHandler,
            ),
          ),
          (
            '15 minutos',
            () => timerService.startTimer(
              const Duration(minutes: 15),
              widget.audioHandler,
            ),
          ),
          (
            '30 minutos',
            () => timerService.startTimer(
              const Duration(minutes: 30),
              widget.audioHandler,
            ),
          ),
          (
            '45 minutos',
            () => timerService.startTimer(
              const Duration(minutes: 45),
              widget.audioHandler,
            ),
          ),
          (
            '60 minutos',
            () => timerService.startTimer(
              const Duration(minutes: 60),
              widget.audioHandler,
            ),
          ),
          (
            'Al terminar la canción',
            () => timerService.startEndOfSongTimer(widget.audioHandler),
          ),
        ];

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderMuted,
                      borderRadius: BorderRadius.circular(shapes.pill),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Temporizador de apagado',
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final option in options)
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(shapes.card),
                    ),
                    leading: Icon(
                      Icons.bedtime_outlined,
                      color: colors.textSecondary,
                      size: 20,
                    ),
                    title: Text(
                      option.$1,
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    onTap: () {
                      LuminaHaptics.fire(sheetCtx, HapticEvent.select);
                      option.$2();
                      Navigator.pop(sheetCtx);
                    },
                  ),
                if (timerService.isActive) ...[
                  Divider(color: colors.hairline),
                  ListTile(
                    dense: true,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(shapes.card),
                    ),
                    leading: Icon(
                      Icons.timer_off_outlined,
                      color: colors.error,
                      size: 20,
                    ),
                    title: Text(
                      'Desactivar temporizador (${timerService.label})',
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onTap: () {
                      LuminaHaptics.fire(sheetCtx, HapticEvent.select);
                      timerService.cancelTimer();
                      Navigator.pop(sheetCtx);
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _showPlayerMoreMenu(BuildContext context, MediaItem item) {
    LuminaHaptics.fire(context, HapticEvent.select);
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final songId = int.tryParse(item.id) ?? 0;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(shapes.sheet)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                Row(
                  children: [
                    CachedArtwork(
                      songId: songId,
                      width: 48,
                      height: 48,
                      borderRadius: shapes.artworkSmall,
                      size: 160,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.artist ?? 'Desconocido',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(color: colors.hairline),
                _SpotifyMenuRow(
                  icon: Icons.equalizer_rounded,
                  label: 'Ecualizador',
                  isHighlighted: EqualizerSettings.instance.enabled.value,
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showEqualizerModal(context);
                  },
                ),
                _SpotifyMenuRow(
                  icon: Icons.compare_arrows_rounded,
                  label: 'Crossfade y Fundidos',
                  isHighlighted:
                      PlaybackTransitionSettings
                          .instance
                          .crossfadeSeconds
                          .value >
                      0,
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showCrossfadeModal(context);
                  },
                ),
                _SpotifyMenuRow(
                  icon: Icons.bedtime_outlined,
                  label: SleepTimerService.instance.isActive
                      ? 'Temporizador (${SleepTimerService.instance.label})'
                      : 'Temporizador de apagado',
                  isHighlighted: SleepTimerService.instance.isActive,
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showSleepTimerModal(context);
                  },
                ),
                _SpotifyMenuRow(
                  icon: Icons.queue_music_rounded,
                  label: 'Cola de reproducción',
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showQueueModal(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);

    return StreamBuilder<MediaItem?>(
      stream: widget.audioHandler.mediaItem,
      builder: (context, snapshot) {
        final item = snapshot.data;
        if (item == null) return const SizedBox.shrink();

        final songId = int.tryParse(item.id) ?? 0;

        return SizedBox(
          height: MediaQuery.sizeOf(context).height,
          child: ClipRRect(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(shapes.sheet),
            ),
            child: PlayerBackground(
              songId: songId,
              child: SafeArea(
                child: OrientationBuilder(
                  builder: (context, orientation) {
                    final isLandscape = orientation == Orientation.landscape;

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        if (isLandscape) {
                          return _LandscapePlayerLayout(
                            item: item,
                            songId: songId,
                            audioHandler: widget.audioHandler,
                            favoriteIds: widget.favoriteIds,
                            onToggleFavorite: widget.onToggleFavorite,
                            colors: colors,
                            constraints: constraints,
                            onShowQueue: () => _showQueueModal(context),
                            onShowEqualizer: () => _showEqualizerModal(context),
                            onShowCrossfade: () => _showCrossfadeModal(context),
                            onShowSleepTimer: () =>
                                _showSleepTimerModal(context),
                            onShowMore: () =>
                                _showPlayerMoreMenu(context, item),
                          );
                        }

                        return _PortraitPlayerLayout(
                          item: item,
                          songId: songId,
                          audioHandler: widget.audioHandler,
                          favoriteIds: widget.favoriteIds,
                          onToggleFavorite: widget.onToggleFavorite,
                          colors: colors,
                          constraints: constraints,
                          onShowQueue: () => _showQueueModal(context),
                          onShowEqualizer: () => _showEqualizerModal(context),
                          onShowCrossfade: () => _showCrossfadeModal(context),
                          onShowSleepTimer: () =>
                              _showSleepTimerModal(context),
                          onShowMore: () => _showPlayerMoreMenu(context, item),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SpotifyMenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isHighlighted;
  final VoidCallback onTap;

  const _SpotifyMenuRow({
    required this.icon,
    required this.label,
    this.isHighlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      height: 52,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Icon(
                icon,
                color: isHighlighted ? colors.accentInk : colors.textSecondary,
                size: 22,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: textTheme.bodyLarge?.copyWith(
                    color: isHighlighted
                        ? colors.accentInk
                        : colors.textPrimary,
                    fontWeight: isHighlighted
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra superior estilo Spotify Mobile: colapsar, contexto de origen y menú.
class _PlayerHeader extends StatelessWidget {
  final String? album;
  final LuminaColors colors;
  final VoidCallback onClose;
  final VoidCallback onShowMore;

  const _PlayerHeader({
    required this.album,
    required this.colors,
    required this.onClose,
    required this.onShowMore,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final contextLabel = (album != null && album!.trim().isNotEmpty)
        ? album!.trim()
        : 'Tu biblioteca';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 32,
            color: colors.textPrimary,
          ),
          tooltip: 'Minimizar',
          onPressed: onClose,
        ),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'REPRODUCIENDO DESDE',
                style: textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.2,
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                contextLabel,
                style: textTheme.labelMedium?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(
            Icons.more_vert_rounded,
            size: 24,
            color: colors.textPrimary,
          ),
          tooltip: 'Más opciones',
          onPressed: onShowMore,
        ),
      ],
    );
  }
}

/// Carátula cuadrada estilo Spotify (`shapes.artworkLarge = 8`) con sombra
/// pesada, escala sutil en pausa y gesto de swipe horizontal para cambiar pista.
class _PlayerArtwork extends StatefulWidget {
  final int songId;
  final double size;
  final LuminaColors colors;
  final AudioHandler audioHandler;

  const _PlayerArtwork({
    required this.songId,
    required this.size,
    required this.colors,
    required this.audioHandler,
  });

  @override
  State<_PlayerArtwork> createState() => _PlayerArtworkState();
}

class _PlayerArtworkState extends State<_PlayerArtwork>
    with SingleTickerProviderStateMixin {
  double _dragOffset = 0.0;
  int _slideDirection = -1;
  late final AnimationController _snapController;
  Animation<double>? _snapAnimation;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: LuminaMotion.standardSet.medium,
    )..addListener(() {
        final anim = _snapAnimation;
        if (mounted && anim != null) {
          setState(() {
            _dragOffset = anim.value;
          });
        }
      });
  }

  @override
  void dispose() {
    _snapController.dispose();
    super.dispose();
  }

  void _animateDragToZero() {
    if (_dragOffset == 0.0) return;
    final motion = LuminaMotion.of(context);
    final duration = LuminaMotion.resolve(context, motion.medium);
    if (duration == Duration.zero) {
      setState(() => _dragOffset = 0.0);
      return;
    }
    _snapController.duration = duration;
    _snapAnimation = Tween<double>(
      begin: _dragOffset,
      end: 0.0,
    ).animate(
      CurvedAnimation(
        parent: _snapController,
        curve: motion.emphasized,
      ),
    );
    _snapController.forward(from: 0.0);
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _snapController.stop();
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragOffset = (_dragOffset + details.delta.dx * 0.85)
          .clamp(-widget.size * 0.55, widget.size * 0.55);
    });
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0.0;
    final threshold = widget.size * 0.22;
    final swipedNext = _dragOffset < -threshold || velocity < -380.0;
    final swipedPrev = _dragOffset > threshold || velocity > 380.0;

    if (swipedNext) {
      _slideDirection = -1;
      LuminaHaptics.fire(context, HapticEvent.commit);
      _animateDragToZero();
      unawaited(
        widget.audioHandler.skipToNext().catchError((
          Object error,
          StackTrace stack,
        ) {
          debugPrint('Error skipping to next via swipe: $error\n$stack');
        }),
      );
    } else if (swipedPrev) {
      _slideDirection = 1;
      LuminaHaptics.fire(context, HapticEvent.commit);
      _animateDragToZero();
      unawaited(
        widget.audioHandler.skipToPrevious().catchError((
          Object error,
          StackTrace stack,
        ) {
          debugPrint('Error skipping to previous via swipe: $error\n$stack');
        }),
      );
    } else {
      _animateDragToZero();
    }
  }

  void _onHorizontalDragCancel() {
    _animateDragToZero();
  }

  @override
  Widget build(BuildContext context) {
    final shapes = LuminaShapes.of(context);
    final motion = LuminaMotion.of(context);
    final isReduced = LuminaMotion.isReduced(context);

    return RepaintBoundary(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: _onHorizontalDragStart,
        onHorizontalDragUpdate: _onHorizontalDragUpdate,
        onHorizontalDragEnd: _onHorizontalDragEnd,
        onHorizontalDragCancel: _onHorizontalDragCancel,
        child: StreamBuilder<PlaybackState>(
          stream: widget.audioHandler.playbackState,
          builder: (context, snapshot) {
            final isPlaying = snapshot.data?.playing ?? false;
            final scale = isPlaying ? 1.0 : 0.95;

            return AnimatedScale(
              scale: isReduced ? 1.0 : scale,
              duration: LuminaMotion.resolve(context, motion.long),
              curve: motion.standard,
              child: Transform.translate(
                offset: Offset(_dragOffset, 0.0),
                child: AnimatedSwitcher(
                  duration: LuminaMotion.resolve(context, motion.medium),
                  switchInCurve: motion.emphasized,
                  switchOutCurve: motion.press,
                  transitionBuilder: (child, animation) {
                    if (isReduced) {
                      return FadeTransition(opacity: animation, child: child);
                    }
                    final isIncoming =
                        child.key == ValueKey<int>(widget.songId);
                    final double dx = isIncoming
                        ? (-_slideDirection * 0.18)
                        : (_slideDirection * 0.18);
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(dx, 0.0),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: Container(
                    key: ValueKey<int>(widget.songId),
                    width: widget.size,
                    height: widget.size,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(shapes.artworkLarge),
                      boxShadow: [
                        BoxShadow(
                          color: widget.colors.shadow,
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: CachedArtwork(
                      songId: widget.songId,
                      width: widget.size,
                      height: widget.size,
                      borderRadius: shapes.artworkLarge,
                      size: 500,
                    ),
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

/// Fila de información (título y artista alineados a la izquierda) + botón Like.
class _SongInfoRow extends StatelessWidget {
  final int songId;
  final String title;
  final String? artist;
  final bool isFavorite;
  final void Function(int) onToggleFavorite;
  final LuminaColors colors;

  const _SongInfoRow({
    required this.songId,
    required this.title,
    required this.artist,
    required this.isFavorite,
    required this.onToggleFavorite,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.titleLarge?.copyWith(
                  color: colors.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Text(
                artist ?? 'Desconocido',
                style: textTheme.bodyLarge?.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w400,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _FavoriteButton(
          key: ValueKey(songId),
          songId: songId,
          initialIsFavorite: isFavorite,
          onToggleFavorite: onToggleFavorite,
          colors: colors,
        ),
      ],
    );
  }
}

/// Scrubber fino estilo Spotify aislado en `RepaintBoundary` y `StreamBuilder`.
class _IsolatedProgressBar extends StatelessWidget {
  final AudioHandler audioHandler;
  final Duration totalDuration;
  final LuminaColors colors;

  const _IsolatedProgressBar({
    required this.audioHandler,
    required this.totalDuration,
    required this.colors,
  });

  void _handleSeek(Duration position) {
    unawaited(
      audioHandler.seek(position).catchError((Object error, StackTrace stack) {
        debugPrint('Error seeking in audio: $error\n$stack');
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return RepaintBoundary(
      child: StreamBuilder<Duration>(
        stream: AudioService.position,
        builder: (context, snapshot) {
          final position = snapshot.data ?? Duration.zero;
          return ProgressBar(
            progress: position,
            total: totalDuration,
            progressBarColor: colors.textPrimary,
            baseBarColor: colors.trackBase,
            bufferedBarColor: colors.textTertiary.withValues(alpha: 0.28),
            thumbColor: colors.textPrimary,
            thumbGlowColor: colors.textPrimary.withValues(alpha: 0.22),
            barHeight: 3.5,
            thumbRadius: 6,
            timeLabelPadding: 8,
            timeLabelTextStyle: textTheme.labelSmall?.copyWith(
              color: colors.textSecondary,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            onSeek: _handleSeek,
          );
        },
      ),
    );
  }
}

/// Botón de favorito aislado con micro-interacción de escala y respuesta háptica.
class _FavoriteButton extends StatefulWidget {
  final int songId;
  final bool initialIsFavorite;
  final void Function(int) onToggleFavorite;
  final LuminaColors colors;

  const _FavoriteButton({
    super.key,
    required this.songId,
    required this.initialIsFavorite,
    required this.onToggleFavorite,
    required this.colors,
  });

  @override
  State<_FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<_FavoriteButton> {
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.initialIsFavorite;
  }

  @override
  void didUpdateWidget(covariant _FavoriteButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.songId != widget.songId ||
        oldWidget.initialIsFavorite != widget.initialIsFavorite) {
      _isFavorite = widget.initialIsFavorite;
    }
  }

  void _handleToggle() {
    LuminaHaptics.fire(context, HapticEvent.select);
    setState(() {
      _isFavorite = !_isFavorite;
    });
    widget.onToggleFavorite(widget.songId);
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: AnimatedSwitcher(
        duration: LuminaMotion.resolve(
          context,
          LuminaMotion.of(context).short,
        ),
        transitionBuilder: (child, anim) => ScaleTransition(
          scale: anim,
          child: child,
        ),
        child: Icon(
          _isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          key: ValueKey(_isFavorite),
          color: _isFavorite
              ? widget.colors.accent
              : widget.colors.textSecondary,
          size: 26,
        ),
      ),
      tooltip: _isFavorite ? 'Quitar de favoritos' : 'Añadir a favoritos',
      onPressed: _handleToggle,
    );
  }
}

/// Botón Play/Pause circular central estilo Spotify (`64dp`, fondo blanco `#FFFFFF`
/// con ícono negro `#000000` en oscuro) con press-scale y morphing suave.
class _PlayPauseButton extends StatefulWidget {
  final bool isPlaying;
  final VoidCallback onPressed;
  final LuminaColors colors;

  const _PlayPauseButton({
    required this.isPlaying,
    required this.onPressed,
    required this.colors,
  });

  @override
  State<_PlayPauseButton> createState() => _PlayPauseButtonState();
}

class _PlayPauseButtonState extends State<_PlayPauseButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: LuminaMotion.standardSet.medium,
    );
    if (widget.isPlaying) {
      _animController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(covariant _PlayPauseButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      final motion = LuminaMotion.of(context);
      final duration = LuminaMotion.resolve(context, motion.medium);
      if (duration == Duration.zero) {
        _animController.value = widget.isPlaying ? 1.0 : 0.0;
      } else {
        _animController.duration = duration;
        if (widget.isPlaying) {
          _animController.forward();
        } else {
          _animController.reverse();
        }
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final motion = LuminaMotion.of(context);

    return Semantics(
      button: true,
      label: widget.isPlaying ? 'Pausar' : 'Reproducir',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _isPressed = true),
        onTapUp: (_) => setState(() => _isPressed = false),
        onTapCancel: () => setState(() => _isPressed = false),
        onTap: widget.onPressed,
        child: AnimatedScale(
          scale: _isPressed && !LuminaMotion.isReduced(context) ? 0.94 : 1.0,
          duration: LuminaMotion.resolve(context, motion.short),
          curve: motion.press,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.colors.playerPlayBg,
              boxShadow: [
                BoxShadow(
                  color: widget.colors.shadow,
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Center(
              child: AnimatedIcon(
                icon: AnimatedIcons.play_pause,
                progress: _animController,
                size: 32,
                color: widget.colors.playerPlayFg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Indicador de botón toggle con punto verde Spotify (`4dp`) debajo cuando activo.
class _ToggleControlButton extends StatelessWidget {
  final IconData icon;
  final bool isActive;
  final String tooltip;
  final VoidCallback onPressed;
  final LuminaColors colors;

  const _ToggleControlButton({
    required this.icon,
    required this.isActive,
    required this.tooltip,
    required this.onPressed,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isActive ? colors.accentInk : colors.textPrimary,
            size: 22,
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 4,
            height: 4,
            child: isActive
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.accent,
                      shape: BoxShape.circle,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

/// Fila de 5 controles principales estilo Spotify Mobile.
class _PlaybackControls extends StatelessWidget {
  final AudioHandler audioHandler;
  final VoidCallback onShowSleepTimer;
  final LuminaColors colors;

  const _PlaybackControls({
    required this.audioHandler,
    required this.onShowSleepTimer,
    required this.colors,
  });

  void _handleShuffle(BuildContext context, bool isShuffle) {
    LuminaHaptics.fire(context, HapticEvent.select);
    final nextMode = isShuffle
        ? AudioServiceShuffleMode.none
        : AudioServiceShuffleMode.all;
    unawaited(
      audioHandler.setShuffleMode(nextMode).catchError((
        Object error,
        StackTrace stack,
      ) {
        debugPrint('Error toggling shuffle: $error\n$stack');
      }),
    );
  }

  void _handlePrevious(BuildContext context) {
    LuminaHaptics.fire(context, HapticEvent.commit);
    unawaited(
      audioHandler.skipToPrevious().catchError((
        Object error,
        StackTrace stack,
      ) {
        debugPrint('Error skipping to previous: $error\n$stack');
      }),
    );
  }

  void _handlePlayPause(BuildContext context, bool playing) {
    LuminaHaptics.fire(context, HapticEvent.commit);
    final action = playing ? audioHandler.pause() : audioHandler.play();
    unawaited(
      action.catchError((Object error, StackTrace stack) {
        debugPrint('Error toggling play/pause: $error\n$stack');
      }),
    );
  }

  void _handleNext(BuildContext context) {
    LuminaHaptics.fire(context, HapticEvent.commit);
    unawaited(
      audioHandler.skipToNext().catchError((Object error, StackTrace stack) {
        debugPrint('Error skipping to next: $error\n$stack');
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: StreamBuilder<PlaybackState>(
        stream: audioHandler.playbackState,
        builder: (context, snapshot) {
          final playback = snapshot.data;
          final isShuffle =
              (playback?.shuffleMode ?? AudioServiceShuffleMode.none) !=
              AudioServiceShuffleMode.none;
          final playing = playback?.playing ?? false;

          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _ToggleControlButton(
                icon: Icons.shuffle_rounded,
                isActive: isShuffle,
                tooltip: isShuffle ? 'Aleatorio activado' : 'Activar aleatorio',
                onPressed: () => _handleShuffle(context, isShuffle),
                colors: colors,
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  Icons.skip_previous_rounded,
                  size: 34,
                  color: colors.textPrimary,
                ),
                tooltip: 'Anterior',
                onPressed: () => _handlePrevious(context),
              ),
              _PlayPauseButton(
                isPlaying: playing,
                onPressed: () => _handlePlayPause(context, playing),
                colors: colors,
              ),
              IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  Icons.skip_next_rounded,
                  size: 34,
                  color: colors.textPrimary,
                ),
                tooltip: 'Siguiente',
                onPressed: () => _handleNext(context),
              ),
              ValueListenableBuilder<int?>(
                valueListenable:
                    SleepTimerService.instance.remainingMinutesNotifier,
                builder: (context, _, _) {
                  final timerActive = SleepTimerService.instance.isActive;
                  return _ToggleControlButton(
                    icon: timerActive
                        ? Icons.bedtime_rounded
                        : Icons.bedtime_outlined,
                    isActive: timerActive,
                    tooltip: timerActive
                        ? 'Temporizador: ${SleepTimerService.instance.label}'
                        : 'Temporizador de apagado',
                    onPressed: onShowSleepTimer,
                    colors: colors,
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Fila inferior de utilidades estilo Spotify: Ecualizador / Crossfade a la
/// izquierda, Cola de reproducción a la derecha.
class _PlayerBottomActions extends StatelessWidget {
  final LuminaColors colors;
  final VoidCallback onShowEqualizer;
  final VoidCallback onShowCrossfade;
  final VoidCallback onShowQueue;

  const _PlayerBottomActions({
    required this.colors,
    required this.onShowEqualizer,
    required this.onShowCrossfade,
    required this.onShowQueue,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder<bool>(
              valueListenable: EqualizerSettings.instance.enabled,
              builder: (context, isEqEnabled, _) {
                return IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        Icons.equalizer_rounded,
                        size: 22,
                        color: isEqEnabled
                            ? colors.accentInk
                            : colors.textSecondary,
                      ),
                      if (isEqEnabled)
                        Positioned(
                          right: -2,
                          top: -2,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  tooltip: isEqEnabled
                      ? 'Ecualizador (activo)'
                      : 'Ecualizador',
                  onPressed: onShowEqualizer,
                );
              },
            ),
            ValueListenableBuilder<int>(
              valueListenable:
                  PlaybackTransitionSettings.instance.crossfadeSeconds,
              builder: (context, crossfadeSecs, _) {
                final active = crossfadeSecs > 0;
                return IconButton(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        Icons.compare_arrows_rounded,
                        size: 22,
                        color: active ? colors.accentInk : colors.textSecondary,
                      ),
                      if (active)
                        Positioned(
                          right: -2,
                          top: -2,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  tooltip: active
                      ? 'Crossfade ($crossfadeSecs s)'
                      : 'Crossfade y Fundidos',
                  onPressed: onShowCrossfade,
                );
              },
            ),
          ],
        ),
        IconButton(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: Icon(
            Icons.queue_music_rounded,
            size: 22,
            color: colors.textSecondary,
          ),
          tooltip: 'Cola de reproducción',
          onPressed: onShowQueue,
        ),
      ],
    );
  }
}

/// Layout vertical (Portrait) fiel a Spotify Mobile.
class _PortraitPlayerLayout extends StatelessWidget {
  final MediaItem item;
  final int songId;
  final AudioHandler audioHandler;
  final Set<int> favoriteIds;
  final void Function(int) onToggleFavorite;
  final LuminaColors colors;
  final BoxConstraints constraints;
  final VoidCallback onShowQueue;
  final VoidCallback onShowEqualizer;
  final VoidCallback onShowCrossfade;
  final VoidCallback onShowSleepTimer;
  final VoidCallback onShowMore;

  const _PortraitPlayerLayout({
    required this.item,
    required this.songId,
    required this.audioHandler,
    required this.favoriteIds,
    required this.onToggleFavorite,
    required this.colors,
    required this.constraints,
    required this.onShowQueue,
    required this.onShowEqualizer,
    required this.onShowCrossfade,
    required this.onShowSleepTimer,
    required this.onShowMore,
  });

  @override
  Widget build(BuildContext context) {
    final double maxArtworkByWidth = constraints.maxWidth - 48;
    final double maxArtworkByHeight = constraints.maxHeight * 0.42;
    final double artworkSize = maxArtworkByWidth < maxArtworkByHeight
        ? maxArtworkByWidth.clamp(180.0, 380.0)
        : maxArtworkByHeight.clamp(180.0, 380.0);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        children: [
          _PlayerHeader(
            album: item.album,
            colors: colors,
            onClose: () => Navigator.pop(context),
            onShowMore: onShowMore,
          ),
          const Spacer(flex: 2),
          Center(
            child: _PlayerArtwork(
              songId: songId,
              size: artworkSize,
              colors: colors,
              audioHandler: audioHandler,
            ),
          ),
          const Spacer(flex: 2),
          _SongInfoRow(
            songId: songId,
            title: item.title,
            artist: item.artist,
            isFavorite: favoriteIds.contains(songId),
            onToggleFavorite: onToggleFavorite,
            colors: colors,
          ),
          const SizedBox(height: 18),
          _IsolatedProgressBar(
            audioHandler: audioHandler,
            totalDuration: item.duration ?? Duration.zero,
            colors: colors,
          ),
          const SizedBox(height: 8),
          _PlaybackControls(
            audioHandler: audioHandler,
            onShowSleepTimer: onShowSleepTimer,
            colors: colors,
          ),
          const SizedBox(height: 12),
          _PlayerBottomActions(
            colors: colors,
            onShowEqualizer: onShowEqualizer,
            onShowCrossfade: onShowCrossfade,
            onShowQueue: onShowQueue,
          ),
        ],
      ),
    );
  }
}

/// Layout horizontal (Landscape adaptativo en dos columnas).
class _LandscapePlayerLayout extends StatelessWidget {
  final MediaItem item;
  final int songId;
  final AudioHandler audioHandler;
  final Set<int> favoriteIds;
  final void Function(int) onToggleFavorite;
  final LuminaColors colors;
  final BoxConstraints constraints;
  final VoidCallback onShowQueue;
  final VoidCallback onShowEqualizer;
  final VoidCallback onShowCrossfade;
  final VoidCallback onShowSleepTimer;
  final VoidCallback onShowMore;

  const _LandscapePlayerLayout({
    required this.item,
    required this.songId,
    required this.audioHandler,
    required this.favoriteIds,
    required this.onToggleFavorite,
    required this.colors,
    required this.constraints,
    required this.onShowQueue,
    required this.onShowEqualizer,
    required this.onShowCrossfade,
    required this.onShowSleepTimer,
    required this.onShowMore,
  });

  @override
  Widget build(BuildContext context) {
    final double artworkSize = (constraints.maxHeight * 0.72).clamp(
      130.0,
      280.0,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Center(
              child: _PlayerArtwork(
                songId: songId,
                size: artworkSize,
                colors: colors,
                audioHandler: audioHandler,
              ),
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            flex: 6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _PlayerHeader(
                  album: item.album,
                  colors: colors,
                  onClose: () => Navigator.pop(context),
                  onShowMore: onShowMore,
                ),
                _SongInfoRow(
                  songId: songId,
                  title: item.title,
                  artist: item.artist,
                  isFavorite: favoriteIds.contains(songId),
                  onToggleFavorite: onToggleFavorite,
                  colors: colors,
                ),
                _IsolatedProgressBar(
                  audioHandler: audioHandler,
                  totalDuration: item.duration ?? Duration.zero,
                  colors: colors,
                ),
                _PlaybackControls(
                  audioHandler: audioHandler,
                  onShowSleepTimer: onShowSleepTimer,
                  colors: colors,
                ),
                _PlayerBottomActions(
                  colors: colors,
                  onShowEqualizer: onShowEqualizer,
                  onShowCrossfade: onShowCrossfade,
                  onShowQueue: onShowQueue,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
