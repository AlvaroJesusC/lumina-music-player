import 'package:flutter/material.dart';

/// Tokens de forma (geometría compacta Spotify Mobile): radios por rol.
@immutable
class LuminaShapes extends ThemeExtension<LuminaShapes> {
  /// Crea los tokens; usar [standardSet].
  const LuminaShapes({
    required this.artworkLarge,
    required this.artworkMedium,
    required this.artworkSmall,
    required this.card,
    required this.miniPlayer,
    required this.sheet,
    required this.field,
    required this.pill,
    required this.badge,
  });

  /// Carátula del reproductor completo y cabecera de playlist (`8`).
  final double artworkLarge;

  /// Portadas de listas/playlists en cuadrícula o carruseles (`6`).
  final double artworkMedium;

  /// Miniaturas en filas de canciones y Mini-Player (`4`).
  final double artworkSmall;

  /// Tarjetas compactas y quick-access tiles (`6`).
  final double card;

  /// Cápsula flotante del Mini-Player (`8`).
  final double miniPlayer;

  /// Esquinas superiores de hojas modales y del reproductor completo (`16`).
  final double sheet;

  /// Campos de búsqueda y entradas de texto (`8`).
  final double field;

  /// Chips de filtro, botones CTA y pill buttons (`9999`).
  final double pill;

  /// Etiquetas compactas (`MP3`, `FLAC`, `E`) (`2`).
  final double badge;

  /// Valores de forma alineados con Spotify Mobile (`DESIGN.md`).
  static const LuminaShapes standardSet = LuminaShapes(
    artworkLarge: 8,
    artworkMedium: 6,
    artworkSmall: 4,
    card: 6,
    miniPlayer: 8,
    sheet: 16,
    field: 8,
    pill: 9999,
    badge: 2,
  );

  /// Devuelve los tokens del tema activo (falla en debug si faltan).
  static LuminaShapes of(BuildContext context) {
    final ext = Theme.of(context).extension<LuminaShapes>();
    assert(ext != null, 'LuminaShapes ausente. Usa buildLuminaTheme().');
    return ext!;
  }

  @override
  LuminaShapes copyWith({
    double? artworkLarge,
    double? artworkMedium,
    double? artworkSmall,
    double? card,
    double? miniPlayer,
    double? sheet,
    double? field,
    double? pill,
    double? badge,
  }) {
    return LuminaShapes(
      artworkLarge: artworkLarge ?? this.artworkLarge,
      artworkMedium: artworkMedium ?? this.artworkMedium,
      artworkSmall: artworkSmall ?? this.artworkSmall,
      card: card ?? this.card,
      miniPlayer: miniPlayer ?? this.miniPlayer,
      sheet: sheet ?? this.sheet,
      field: field ?? this.field,
      pill: pill ?? this.pill,
      badge: badge ?? this.badge,
    );
  }

  @override
  LuminaShapes lerp(LuminaShapes? other, double t) {
    if (other == null) return this;
    double d(double a, double b) => a + (b - a) * t;
    return LuminaShapes(
      artworkLarge: d(artworkLarge, other.artworkLarge),
      artworkMedium: d(artworkMedium, other.artworkMedium),
      artworkSmall: d(artworkSmall, other.artworkSmall),
      card: d(card, other.card),
      miniPlayer: d(miniPlayer, other.miniPlayer),
      sheet: d(sheet, other.sheet),
      field: d(field, other.field),
      pill: d(pill, other.pill),
      badge: d(badge, other.badge),
    );
  }
}
