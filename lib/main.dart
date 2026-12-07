import 'package:flutter/material.dart';
import 'package:audio_service/audio_service.dart';
import 'services/appearance_settings.dart';
import 'services/equalizer_settings.dart';
import 'services/library_filter_settings.dart';
import 'services/playback_transition_settings.dart';
import 'services/audio_handler.dart';
import 'services/audio_service_instance.dart';
import 'app.dart';

Future<void> main() async {
  // 1. Inicialización mínima obligatoria
  WidgetsFlutterBinding.ensureInitialized();

  // Acotar la caché de imágenes en RAM para evitar picos de memoria y GC
  // innecesario al recorrer bibliotecas extensas o miniaturas de descargas.
  PaintingBinding.instance.imageCache.maximumSize = 120;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 45 << 20;

  // Cargar preferencias de apariencia, filtros, transiciones y ecualizador antes del primer paint
  await AppearanceSettings.instance.load();
  await LibraryFilterSettings.instance.load();
  await PlaybackTransitionSettings.instance.load();
  await EqualizerSettings.instance.load();

  // 2. Inicializar AudioService ANTES de runApp
  audioHandler = await AudioService.init(
    builder: () => MyAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.example.lumina_player.channel.audio',
      androidNotificationChannelName: 'Lumina Player',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    ),
  );

  runApp(const LuminaApp());
}
