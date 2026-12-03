import 'package:flutter/material.dart';

import 'lumina_primitives.dart';

/// TIER 2 — Slots semánticos de color de Lumina (estética Spotify Mobile).
///
/// Los widgets leen SIEMPRE estos slots vía [LuminaColors.of]; nunca una
/// primitiva ni un literal. Existe una instancia para cada brillo
/// ([LuminaColors.dark] y [LuminaColors.light]), ambas adjuntas a su
/// `ThemeData` correspondiente.
@immutable
class LuminaColors extends ThemeExtension<LuminaColors> {
  /// Crea un conjunto completo de slots; usar [dark] o [light].
  const LuminaColors({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceElevated,
    required this.surfaceHighest,
    required this.surfacePressed,
    required this.hairline,
    required this.borderMuted,
    required this.accent,
    required this.accentPressed,
    required this.accentInk,
    required this.onAccent,
    required this.accentSoft,
    required this.accentGlow,
    required this.playerPlayBg,
    required this.playerPlayFg,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.trackBase,
    required this.shadow,
    required this.scrim,
    required this.backdropTop,
    required this.favoritesGradientTop,
    required this.error,
    required this.onError,
    required this.warning,
    required this.info,
    required this.driftSaturation,
    required this.driftLightness,
  });

  /// Fondo base de pantallas (full-bleed, `#121212` en modo oscuro).
  final Color background;

  /// Superficie de tarjetas y contenedores (`#181818` en oscuro).
  final Color surface;

  /// Superficie alternativa para campos de búsqueda y controles (`#1F1F1F`).
  final Color surfaceAlt;

  /// Superficie elevada (Mini-Player, hojas modales, `#282828` en oscuro).
  final Color surfaceElevated;

  /// Superficie de mayor énfasis (chips inactivos, badges, `#282828`).
  final Color surfaceHighest;

  /// Resaltado táctil al presionar una fila o superficie (`#333333`).
  final Color surfacePressed;

  /// Bordes y divisores sutiles de 1 px.
  final Color hairline;

  /// Borde discreto para botones outlined y drag handles (`#7C7C7C`).
  final Color borderMuted;

  /// Acento verde Spotify de relleno (`#1ED760`: Play de listas, chips activos).
  final Color accent;

  /// Variante presionada o borde de [accent] (`#1DB954`).
  final Color accentPressed;

  /// Acento apto para texto e iconos sobre [surface] (contraste WCAG AA).
  final Color accentInk;

  /// Contenido (iconos/texto) colocado SOBRE un relleno [accent].
  final Color onAccent;

  /// Fondo tenue para destacar sutilmente elementos activos.
  final Color accentSoft;

  /// Resplandor discreto del acento.
  final Color accentGlow;

  /// Fondo del botón Play/Pause central en FullPlayer (`#FFFFFF` en oscuro).
  final Color playerPlayBg;

  /// Icono del botón Play/Pause central en FullPlayer (`#000000` en oscuro).
  final Color playerPlayFg;

  /// Texto principal (títulos, `#FFFFFF` en oscuro).
  final Color textPrimary;

  /// Texto secundario (artista, subtítulos, `#B3B3B3` en oscuro).
  final Color textSecondary;

  /// Texto terciario (contadores, etiquetas menores con contraste AA).
  final Color textTertiary;

  /// Pista base inactiva de barras de progreso.
  final Color trackBase;

  /// Color de sombras (carátulas, Mini-Player, modales).
  final Color shadow;

  /// Velo de legibilidad sobre fondos dinámicos del reproductor.
  final Color scrim;

  /// Color superior del degradado fijo del reproductor.
  final Color backdropTop;

  /// Tono superior del degradado de cabecera en "Tus me gusta".
  final Color favoritesGradientTop;

  /// Color de estado de error con contraste AA.
  final Color error;

  /// Contenido sobre un fondo [error].
  final Color onError;

  /// Color semántico de advertencia.
  final Color warning;

  /// Color semántico informativo.
  final Color info;

  /// Saturación HSL (0–1) de los colores del fondo dinámico aleatorio.
  final double driftSaturation;

  /// Luminosidad HSL (0–1) de los colores del fondo dinámico aleatorio.
  final double driftLightness;

  /// Tema oscuro principal (auténtico Spotify Mobile `#121212`).
  static final LuminaColors dark = LuminaColors(
    background: LuminaPrimitives.neutral07,
    surface: LuminaPrimitives.neutral09,
    surfaceAlt: LuminaPrimitives.neutral12,
    surfaceElevated: LuminaPrimitives.neutral17,
    surfaceHighest: LuminaPrimitives.neutral17,
    surfacePressed: LuminaPrimitives.neutral21,
    hairline: LuminaPrimitives.ink100.withValues(alpha: 0.08),
    borderMuted: LuminaPrimitives.neutral49,
    accent: LuminaPrimitives.emerald64,
    accentPressed: LuminaPrimitives.emerald52,
    accentInk: LuminaPrimitives.emerald64,
    onAccent: LuminaPrimitives.black,
    accentSoft: LuminaPrimitives.emerald64.withValues(alpha: 0.12),
    accentGlow: LuminaPrimitives.emerald64.withValues(alpha: 0.28),
    playerPlayBg: LuminaPrimitives.ink100,
    playerPlayFg: LuminaPrimitives.black,
    textPrimary: LuminaPrimitives.ink100,
    textSecondary: LuminaPrimitives.ink70,
    textTertiary: LuminaPrimitives.neutral56,
    trackBase: LuminaPrimitives.ink100.withValues(alpha: 0.24),
    shadow: LuminaPrimitives.black.withValues(alpha: 0.50),
    scrim: LuminaPrimitives.neutral07.withValues(alpha: 0.88),
    backdropTop: LuminaPrimitives.emeraldShadow14,
    favoritesGradientTop: LuminaPrimitives.indigoShadow28,
    error: LuminaPrimitives.red64,
    onError: LuminaPrimitives.black,
    warning: LuminaPrimitives.orange68,
    info: LuminaPrimitives.blue63,
    driftSaturation: 0.50,
    driftLightness: 0.24,
  );

  /// Tema claro, autorado a mano cumpliendo contraste WCAG AA (`>= 4.5:1`).
  static final LuminaColors light = LuminaColors(
    background: LuminaPrimitives.neutral97,
    surface: LuminaPrimitives.neutral100,
    surfaceAlt: LuminaPrimitives.neutral93,
    surfaceElevated: LuminaPrimitives.neutral100,
    surfaceHighest: LuminaPrimitives.neutral93,
    surfacePressed: LuminaPrimitives.neutral88,
    hairline: LuminaPrimitives.neutral07.withValues(alpha: 0.08),
    borderMuted: LuminaPrimitives.neutral49,
    accent: LuminaPrimitives.emerald64,
    accentPressed: LuminaPrimitives.emerald52,
    accentInk: LuminaPrimitives.emerald38,
    onAccent: LuminaPrimitives.black,
    accentSoft: LuminaPrimitives.emerald64.withValues(alpha: 0.14),
    accentGlow: LuminaPrimitives.emerald64.withValues(alpha: 0.24),
    playerPlayBg: LuminaPrimitives.neutral07,
    playerPlayFg: LuminaPrimitives.neutral100,
    textPrimary: LuminaPrimitives.neutral07,
    textSecondary: LuminaPrimitives.ink33,
    textTertiary: LuminaPrimitives.ink43,
    trackBase: LuminaPrimitives.neutral07.withValues(alpha: 0.16),
    shadow: LuminaPrimitives.black.withValues(alpha: 0.14),
    scrim: LuminaPrimitives.neutral97.withValues(alpha: 0.86),
    backdropTop: LuminaPrimitives.emeraldMist92,
    favoritesGradientTop: LuminaPrimitives.indigoMist88,
    error: LuminaPrimitives.red42,
    onError: LuminaPrimitives.neutral100,
    warning: LuminaPrimitives.orange40,
    info: LuminaPrimitives.blue42,
    driftSaturation: 0.55,
    driftLightness: 0.80,
  );

  /// Devuelve los slots del tema activo. Falla en debug si el tema no se
  /// construyó con `buildLuminaTheme` — nunca devuelve un fallback.
  static LuminaColors of(BuildContext context) {
    final ext = Theme.of(context).extension<LuminaColors>();
    assert(ext != null, 'LuminaColors ausente. Usa buildLuminaTheme().');
    return ext!;
  }

  /// Color del fondo dinámico para un [hue] (0–360) con la saturación y
  /// luminosidad del tema, de modo que el texto siga siendo legible.
  Color driftColor(double hue) =>
      HSLColor.fromAHSL(1, hue % 360, driftSaturation, driftLightness)
          .toColor();

  @override
  LuminaColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceElevated,
    Color? surfaceHighest,
    Color? surfacePressed,
    Color? hairline,
    Color? borderMuted,
    Color? accent,
    Color? accentPressed,
    Color? accentInk,
    Color? onAccent,
    Color? accentSoft,
    Color? accentGlow,
    Color? playerPlayBg,
    Color? playerPlayFg,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? trackBase,
    Color? shadow,
    Color? scrim,
    Color? backdropTop,
    Color? favoritesGradientTop,
    Color? error,
    Color? onError,
    Color? warning,
    Color? info,
    double? driftSaturation,
    double? driftLightness,
  }) {
    return LuminaColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceHighest: surfaceHighest ?? this.surfaceHighest,
      surfacePressed: surfacePressed ?? this.surfacePressed,
      hairline: hairline ?? this.hairline,
      borderMuted: borderMuted ?? this.borderMuted,
      accent: accent ?? this.accent,
      accentPressed: accentPressed ?? this.accentPressed,
      accentInk: accentInk ?? this.accentInk,
      onAccent: onAccent ?? this.onAccent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentGlow: accentGlow ?? this.accentGlow,
      playerPlayBg: playerPlayBg ?? this.playerPlayBg,
      playerPlayFg: playerPlayFg ?? this.playerPlayFg,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      trackBase: trackBase ?? this.trackBase,
      shadow: shadow ?? this.shadow,
      scrim: scrim ?? this.scrim,
      backdropTop: backdropTop ?? this.backdropTop,
      favoritesGradientTop: favoritesGradientTop ?? this.favoritesGradientTop,
      error: error ?? this.error,
      onError: onError ?? this.onError,
      warning: warning ?? this.warning,
      info: info ?? this.info,
      driftSaturation: driftSaturation ?? this.driftSaturation,
      driftLightness: driftLightness ?? this.driftLightness,
    );
  }

  @override
  LuminaColors lerp(LuminaColors? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    double d(double a, double b) => a + (b - a) * t;
    return LuminaColors(
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceAlt: c(surfaceAlt, other.surfaceAlt),
      surfaceElevated: c(surfaceElevated, other.surfaceElevated),
      surfaceHighest: c(surfaceHighest, other.surfaceHighest),
      surfacePressed: c(surfacePressed, other.surfacePressed),
      hairline: c(hairline, other.hairline),
      borderMuted: c(borderMuted, other.borderMuted),
      accent: c(accent, other.accent),
      accentPressed: c(accentPressed, other.accentPressed),
      accentInk: c(accentInk, other.accentInk),
      onAccent: c(onAccent, other.onAccent),
      accentSoft: c(accentSoft, other.accentSoft),
      accentGlow: c(accentGlow, other.accentGlow),
      playerPlayBg: c(playerPlayBg, other.playerPlayBg),
      playerPlayFg: c(playerPlayFg, other.playerPlayFg),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textTertiary: c(textTertiary, other.textTertiary),
      trackBase: c(trackBase, other.trackBase),
      shadow: c(shadow, other.shadow),
      scrim: c(scrim, other.scrim),
      backdropTop: c(backdropTop, other.backdropTop),
      favoritesGradientTop: c(favoritesGradientTop, other.favoritesGradientTop),
      error: c(error, other.error),
      onError: c(onError, other.onError),
      warning: c(warning, other.warning),
      info: c(info, other.info),
      driftSaturation: d(driftSaturation, other.driftSaturation),
      driftLightness: d(driftLightness, other.driftLightness),
    );
  }
}
