import 'package:flutter/material.dart';

import '../theme/lumina_colors.dart';

class AppHelpers {
  /// Portada predeterminada única estilo Spotify: superficie neutra elevada con
  /// nota musical centrada usando los tokens del tema activo.
  static Widget getDefaultCover({
    required BuildContext context,
    int? id,
    double? width,
    double? height,
  }) {
    final colors = LuminaColors.of(context);
    final double iconSize = (width != null && height != null)
        ? (width < height ? width : height) * 0.48
        : (width != null ? width * 0.48 : (height != null ? height * 0.48 : 28));

    return Container(
      width: width,
      height: height,
      color: colors.surfaceHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.music_note_rounded,
        size: iconSize.clamp(16.0, 96.0),
        color: colors.textSecondary,
      ),
    );
  }

  /// Mantenido por retrocompatibilidad: retorna la portada predeterminada única.
  static Widget getRandomDefaultCover({
    required BuildContext context,
    required int id,
    double? width,
    double? height,
  }) {
    return getDefaultCover(
      context: context,
      id: id,
      width: width,
      height: height,
    );
  }
}
