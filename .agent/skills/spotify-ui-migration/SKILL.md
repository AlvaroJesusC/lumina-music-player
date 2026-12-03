---
name: spotify-ui-migration
description: Guía de migración visual de lumina_player al estilo de Spotify Mobile siguiendo DESIGN.md sin romper la arquitectura de tokens (design-system-structure), el rendimiento 60/120 FPS (flutter-performance) ni los servicios de audio. Úsala cuando el usuario pida migrar, rediseñar o actualizar la UI, temas, pantallas o widgets de lumina_player según DESIGN.md.
---

# Spotify Mobile UI Migration (`lumina_player`)

Esta skill coordina la migración estética de **`lumina_player`** usando **`DESIGN.md`** como fuente de verdad visual y **`design-system-structure`** como fuente de verdad arquitectónica.

## Reglas Inquebrantables

1. **Visual Source of Truth:** Lee `DESIGN.md` en la raíz del proyecto antes de modificar cualquier pantalla, tema o componente.
2. **Cero valores estéticos crudos fuera de `lib/theme/`:**
   - Nunca escribas `Color(0xFF...)`, `Colors.*` (salvo `Colors.transparent`), `BorderRadius.circular(n)`, `Duration(milliseconds: n)`, `Curves.*` o `fontSize` ad-hoc en `lib/screens/` o `lib/widgets/`.
   - Si falta un color, radio o estilo tipográfico requerido por `DESIGN.md`, agrégalo primero en `LuminaPrimitives` (`lib/theme/lumina_primitives.dart`) y exponlo en `LuminaColors`, `LuminaShapes`, `LuminaMotion` o `TextTheme` en `lib/theme/lumina_theme.dart`.
3. **Dual Theme Obligatorio (Dark + Light):**
   - Mantén tanto `LuminaColors.dark` (estética oficial Spotify `#121212`) como `LuminaColors.light` (autorado a mano, contraste WCAG AA `>= 4.5:1`).
   - Desactiva `surfaceTintColor: Colors.transparent` en `ThemeData`, `AppBarTheme`, `CardThemeData`, `BottomSheetThemeData` y `DialogThemeData`.
4. **Intacto el motor de audio y lógica de negocio:**
   - No alteres la lógica de `just_audio`, `audio_service`, `on_audio_query`, `CrossfadeEngine`, `EqualizerEngine`, `SleepTimerService` ni `ServicioActualizador`.
   - Mantén localizado el `StreamBuilder` del scrubber y `RepaintBoundary` en `LuminaMiniPlayer` y `FullPlayerScreen` (`flutter-performance`).
5. **No depender solo del color (Accesibilidad):**
   - Cuando una canción activa en lista cambie su título a `#1ED760`, conserva o añade un segundo indicador no cromático (ícono de ecualizador/reproducción o peso tipográfico) para cumplir `accessibility-as-code`.

## Orden de Ejecución Recomendado

1. **Tema y Tokens (`lib/theme/` + `test/theme_test.dart`):**
   - Actualizar `LuminaPrimitives`, `LuminaColors`, `LuminaShapes`, `LuminaTheme` y `lib/core/app_colors.dart`.
   - Actualizar la aserción de color acento en `test/theme_test.dart` (`#2FD27A` → `#1ED760`).
2. **Shell y `LuminaMiniPlayer`:**
   - Bottom Navigation Bar con degradado inferior y pestaña activa en `#FFFFFF`.
   - Mini-Player flotante compacto (`shapes.miniPlayer = 8`, barra `2dp` abajo, swipe).
3. **`FullPlayerScreen` y `PlayerBackground`:**
   - Gradiente dinámico hacia `#121212`, carátula cuadrada (`shapes.artworkLarge = 8`), botón Play circular blanco (`#FFFFFF` + ícono `#000000`), indicadores verdes en Shuffle/Repeat.
4. **Pantallas principales (`music_library_page.dart`, `create_playlist_screen.dart`, `add_songs_screen.dart`):**
   - *Librería* (chips cápsula, filas compactas sin tarjetas envolventes, pista activa verde).
   - *Favoritos* y *Listas* (cabecera con gradiente y botón Play circular `#1ED760`).
   - *Ajustes* (secciones limpias `#121212`, switches `#1ED760`).
5. **Sheets y Modales:**
   - `QueueBottomSheet`, `EqualizerSheet`, `CrossfadeSettingsSheet`, `LibraryFilterSheets`, `DialogoActualizacion`, `SplashScreen`.

## Verificación Obligatoria al Terminar Cada Fase

- `flutter analyze` sin errores ni warnings nuevos.
- `flutter test` pasando al 100%.
- Revisar que no haya valores crudos fuera de `lib/theme/` (siguiendo `.agent/skills/design-system-structure/scripts/check_raw_values.sh`).
