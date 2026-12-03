import 'package:flutter/painting.dart';

/// TIER 1 — Primitivas de color de Lumina (paleta Spotify Mobile).
///
/// ÚNICO archivo del proyecto autorizado a declarar literales de color.
/// Los nombres describen el valor medido (luminosidad aproximada ×100 o el
/// tono), nunca el rol: los widgets jamás leen esta clase directamente, sólo
/// los slots semánticos de `LuminaColors`.
abstract final class LuminaPrimitives {
  // Neutros Spotify Dark (oscuro → claro).
  static const Color black = Color(0xFF000000);
  static const Color neutral07 = Color(0xFF121212);
  static const Color neutral09 = Color(0xFF181818);
  static const Color neutral12 = Color(0xFF1F1F1F);
  static const Color neutral15 = Color(0xFF252525);
  static const Color neutral16 = Color(0xFF272727);
  static const Color neutral17 = Color(0xFF282828);
  static const Color neutral21 = Color(0xFF333333);
  static const Color neutral30 = Color(0xFF4D4D4D);
  static const Color neutral42 = Color(0xFF6A6A6A);
  static const Color neutral49 = Color(0xFF7C7C7C);
  static const Color neutral56 = Color(0xFF8F8F8F);

  // Neutros Light.
  static const Color neutral88 = Color(0xFFE0E0E0);
  static const Color neutral93 = Color(0xFFEEEEEE);
  static const Color neutral97 = Color(0xFFF6F7F9);
  static const Color neutral100 = Color(0xFFFFFFFF);

  // Tintas de texto.
  static const Color ink100 = Color(0xFFFFFFFF);
  static const Color ink99 = Color(0xFFFDFDFD);
  static const Color ink80 = Color(0xFFCBCBCB);
  static const Color ink70 = Color(0xFFB3B3B3);
  static const Color ink43 = Color(0xFF6B6B6B);
  static const Color ink33 = Color(0xFF535353);

  // Verde Spotify y variantes con contraste AA.
  static const Color emerald64 = Color(0xFF1ED760);
  static const Color emerald52 = Color(0xFF1DB954);
  static const Color emerald38 = Color(0xFF0E7A34);
  static const Color emerald06 = Color(0xFF04140B);

  // Semánticos (error, advertencia, info).
  static const Color red64 = Color(0xFFF3727F);
  static const Color red42 = Color(0xFFC62839);
  static const Color orange68 = Color(0xFFFFA42B);
  static const Color orange40 = Color(0xFFB85D00);
  static const Color blue63 = Color(0xFF539DF5);
  static const Color blue42 = Color(0xFF1565C0);

  // Tintes ambientales para degradados del reproductor y cabeceras.
  static const Color emeraldShadow14 = Color(0xFF172B20);
  static const Color emeraldMist92 = Color(0xFFDDF5E8);
  static const Color indigoShadow28 = Color(0xFF3E2A8F);
  static const Color indigoMist88 = Color(0xFFDCD6FA);
}
