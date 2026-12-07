import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/appearance_settings.dart';
import '../theme/lumina_colors.dart';
import '../theme/lumina_motion.dart';
import 'cached_artwork.dart';

/// Fondo adaptativo y de ultra alto rendimiento para el reproductor completo
/// estilo Spotify Mobile.
///
/// Soporta los tres modos elegibles en Ajustes:
/// 1. [PlayerBackgroundStyle.gradient]: Degradado vertical suave desde
///    `backdropTop` hacia `#121212` (`colors.background`).
/// 2. [PlayerBackgroundStyle.ambient]: Tinte ambiental derivado de la carátula
///    actual mediante una miniatura ultraligera (sin `BackdropFilter` costoso)
///    fundido suavemente hacia `#121212`.
/// 3. [PlayerBackgroundStyle.animated]: Degradado dinámico que cambia de color
///    suavemente a lo largo del tiempo sobre `colors.background`.
///
/// Optimizado para 60/120 FPS con [RepaintBoundary], parada automática bajo
/// movimiento reducido y descarte limpio de animación.
class PlayerBackground extends StatefulWidget {
  final int songId;
  final Widget child;

  const PlayerBackground({
    super.key,
    required this.songId,
    required this.child,
  });

  @override
  State<PlayerBackground> createState() => _PlayerBackgroundState();
}

class _PlayerBackgroundState extends State<PlayerBackground>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _driftController;
  late final Animation<double> _driftAnimation;
  bool _isAppForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _driftController = AnimationController(
      vsync: this,
      duration: LuminaMotion.standardSet.driftCycle,
    );

    _driftAnimation = CurvedAnimation(
      parent: _driftController,
      curve: LuminaMotion.standardSet.drift,
    );

    AppearanceSettings.instance.backgroundStyle.addListener(_onStyleChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final isForeground = state == AppLifecycleState.resumed;
    if (_isAppForeground == isForeground) return;
    _isAppForeground = isForeground;
    if (mounted) {
      _syncDriftState();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncDriftState();
  }

  void _onStyleChanged() {
    if (!mounted) return;
    _syncDriftState();
    setState(() {});
  }

  void _syncDriftState() {
    final isAnimated =
        AppearanceSettings.instance.backgroundStyle.value ==
        PlayerBackgroundStyle.animated;
    final isReduced = LuminaMotion.isReduced(context);

    if (isAnimated && !isReduced && _isAppForeground) {
      if (!_driftController.isAnimating) {
        _driftController.repeat(reverse: true);
      }
    } else {
      if (_driftController.isAnimating) {
        _driftController.stop();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppearanceSettings.instance.backgroundStyle.removeListener(_onStyleChanged);
    _driftController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final style = AppearanceSettings.instance.backgroundStyle.value;

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: colors.background),
        RepaintBoundary(
          child: switch (style) {
            PlayerBackgroundStyle.gradient => _buildFixedGradient(colors),
            PlayerBackgroundStyle.ambient => _buildAmbientBackground(colors),
            PlayerBackgroundStyle.animated => _buildAnimatedGradient(colors),
          },
        ),
        widget.child,
      ],
    );
  }

  Widget _buildFixedGradient(LuminaColors colors) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colors.backdropTop,
            colors.background,
            colors.background,
          ],
          stops: const [0.0, 0.58, 1.0],
        ),
      ),
    );
  }

  Widget _buildAmbientBackground(LuminaColors colors) {
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: colors.background),
        CachedArtwork(
          songId: widget.songId,
          width: double.infinity,
          height: double.infinity,
          borderRadius: 0,
          size: 60,
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                colors.background.withValues(alpha: 0.72),
                colors.background.withValues(alpha: 0.93),
                colors.background,
              ],
              stops: const [0.0, 0.56, 0.88],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnimatedGradient(LuminaColors colors) {
    if (LuminaMotion.isReduced(context)) {
      return _buildFixedGradient(colors);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: colors.background),
        AnimatedBuilder(
          animation: _driftAnimation,
          builder: (context, _) {
            final t = _driftAnimation.value;
            final hue1 = (145.0 + math.sin(t * math.pi) * 45.0) % 360.0;
            final hue2 = (210.0 + math.cos(t * math.pi) * 35.0) % 360.0;

            final color1 = colors.driftColor(hue1).withValues(alpha: 0.34);
            final color2 = colors.driftColor(hue2).withValues(alpha: 0.22);

            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color1,
                    color2,
                    colors.background,
                  ],
                  stops: const [0.0, 0.48, 1.0],
                ),
              ),
            );
          },
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                colors.background.withValues(alpha: 0.86),
                colors.background,
              ],
              stops: const [0.50, 0.84, 1.0],
            ),
          ),
        ),
      ],
    );
  }
}
