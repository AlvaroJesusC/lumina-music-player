import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina_player/services/appearance_settings.dart';
import 'package:lumina_player/theme/lumina_colors.dart';
import 'package:lumina_player/theme/lumina_haptics.dart';
import 'package:lumina_player/theme/lumina_motion.dart';
import 'package:lumina_player/theme/lumina_shapes.dart';
import 'package:lumina_player/theme/lumina_theme.dart';
import 'package:lumina_player/widgets/player_background.dart';
import 'package:shared_preferences/shared_preferences.dart';

double _contrastRatio(Color foreground, Color background) {
  final l1 = foreground.computeLuminance();
  final l2 = background.computeLuminance();
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('Lumina Theme Tests (Spotify Mobile Design System)', () {
    test('buildLuminaTheme attaches all required extensions for dark mode', () {
      final theme = buildLuminaTheme(brightness: Brightness.dark);
      expect(theme.brightness, Brightness.dark);
      expect(theme.extension<LuminaColors>(), isNotNull);
      expect(theme.extension<LuminaMotion>(), isNotNull);
      expect(theme.extension<LuminaShapes>(), isNotNull);
      expect(theme.extension<LuminaHaptics>(), isNotNull);
      expect(theme.appBarTheme.surfaceTintColor, Colors.transparent);
      expect(theme.cardTheme.surfaceTintColor, Colors.transparent);
      expect(theme.bottomSheetTheme.surfaceTintColor, Colors.transparent);
      expect(theme.dialogTheme.surfaceTintColor, Colors.transparent);
    });

    test('buildLuminaTheme attaches all required extensions for light mode', () {
      final theme = buildLuminaTheme(brightness: Brightness.light);
      expect(theme.brightness, Brightness.light);
      expect(theme.extension<LuminaColors>(), isNotNull);
      expect(theme.extension<LuminaMotion>(), isNotNull);
      expect(theme.extension<LuminaShapes>(), isNotNull);
      expect(theme.extension<LuminaHaptics>(), isNotNull);
      expect(theme.appBarTheme.surfaceTintColor, Colors.transparent);
      expect(theme.cardTheme.surfaceTintColor, Colors.transparent);
      expect(theme.bottomSheetTheme.surfaceTintColor, Colors.transparent);
      expect(theme.dialogTheme.surfaceTintColor, Colors.transparent);
    });

    test('LuminaColors dark and light use Spotify green #1ED760 and #121212 dark canvas', () {
      expect(LuminaColors.dark.accent, const Color(0xFF1ED760));
      expect(LuminaColors.light.accent, const Color(0xFF1ED760));
      expect(LuminaColors.dark.background, const Color(0xFF121212));
      expect(LuminaColors.dark.surface, const Color(0xFF181818));
      expect(LuminaColors.dark.surfaceElevated, const Color(0xFF282828));
      expect(LuminaColors.dark.error, const Color(0xFFF3727F));
    });

    test('LuminaShapes matches Spotify compact geometry tokens', () {
      const shapes = LuminaShapes.standardSet;
      expect(shapes.artworkLarge, 8);
      expect(shapes.artworkMedium, 6);
      expect(shapes.artworkSmall, 4);
      expect(shapes.card, 6);
      expect(shapes.miniPlayer, 8);
      expect(shapes.sheet, 16);
      expect(shapes.field, 8);
      expect(shapes.pill, 9999);
      expect(shapes.badge, 2);
    });

    test('LuminaColors.dark passes WCAG AA (>= 4.5:1) on primary fg/bg pairs', () {
      final c = LuminaColors.dark;
      expect(_contrastRatio(c.textPrimary, c.background), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textPrimary, c.surface), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textPrimary, c.surfaceElevated), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textSecondary, c.background), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textSecondary, c.surface), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textSecondary, c.surfaceElevated), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textTertiary, c.background), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.accentInk, c.background), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.accentInk, c.surface), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.playerPlayFg, c.playerPlayBg), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.error, c.background), greaterThanOrEqualTo(4.5));
    });

    test('LuminaColors.light passes WCAG AA (>= 4.5:1) on primary fg/bg pairs', () {
      final c = LuminaColors.light;
      expect(_contrastRatio(c.textPrimary, c.background), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textPrimary, c.surface), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textPrimary, c.surfaceElevated), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textSecondary, c.background), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textSecondary, c.surface), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textSecondary, c.surfaceHighest), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.textTertiary, c.background), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.accentInk, c.background), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.accentInk, c.surface), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.onAccent, c.accent), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.playerPlayFg, c.playerPlayBg), greaterThanOrEqualTo(4.5));
      expect(_contrastRatio(c.error, c.background), greaterThanOrEqualTo(4.5));
    });

    test('LuminaColors and LuminaShapes copyWith/lerp interpolate cleanly', () {
      final midColors = LuminaColors.dark.lerp(LuminaColors.light, 0.5);
      expect(midColors.background, isNot(LuminaColors.dark.background));
      expect(midColors.background, isNot(LuminaColors.light.background));

      final modified = LuminaShapes.standardSet.copyWith(pill: 100);
      expect(modified.pill, 100);
      expect(LuminaShapes.standardSet.lerp(modified, 0.5).pill, closeTo(5049.5, 0.01));
    });

    test('PlayerBackgroundStyle parsing defaults safely without throwing', () {
      expect(PlayerBackgroundStyle.parse('ambient'), PlayerBackgroundStyle.ambient);
      expect(PlayerBackgroundStyle.parse('gradient'), PlayerBackgroundStyle.gradient);
      expect(PlayerBackgroundStyle.parse('animated'), PlayerBackgroundStyle.animated);
      expect(PlayerBackgroundStyle.parse('unknown_corrupt_data'), PlayerBackgroundStyle.ambient);
      expect(PlayerBackgroundStyle.parse(null), PlayerBackgroundStyle.ambient);
    });

    test('AppearanceSettings persists light and dark ThemeMode across loads', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final settings = AppearanceSettings.instance;
      await settings.load();
      expect(settings.themeMode.value, ThemeMode.dark);

      await settings.setThemeMode(ThemeMode.light);
      expect(settings.themeMode.value, ThemeMode.light);

      // Re-cargar desde SharedPreferences para confirmar persistencia real
      settings.themeMode.value = ThemeMode.dark;
      await settings.load();
      expect(settings.themeMode.value, ThemeMode.light);

      await settings.setThemeMode(ThemeMode.dark);
    });

    testWidgets('PlayerBackground mounts cleanly with animated style without MediaQuery errors', (tester) async {
      AppearanceSettings.instance.backgroundStyle.value = PlayerBackgroundStyle.animated;

      await tester.pumpWidget(
        MaterialApp(
          theme: buildLuminaTheme(brightness: Brightness.dark),
          home: const Scaffold(
            body: PlayerBackground(
              songId: 1,
              child: Text('Content'),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Content'), findsOneWidget);

      // Advance frames without hanging on indefinite repeat animation
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      // Reset to ambient for subsequent tests/state
      AppearanceSettings.instance.backgroundStyle.value = PlayerBackgroundStyle.ambient;
      await tester.pump(const Duration(milliseconds: 50));
    });
  });
}
