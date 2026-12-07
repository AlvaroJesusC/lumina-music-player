import 'package:flutter/services.dart';

import 'youtube_mp3_contract.dart';

/// Único propietario de los canales nativos (`MethodChannel` / `EventChannel`)
/// para el motor `youtubedl-android` + FFmpeg en Android.
class YoutubeMp3Gateway {
  /// Crea un gateway apuntando al canal de producción de Lumina.
  const YoutubeMp3Gateway();

  static const MethodChannel _methodChannel = MethodChannel(
    kYoutubeMp3MethodChannel,
  );
  static const EventChannel _progressChannel = EventChannel(
    kYoutubeMp3ProgressChannel,
  );

  /// Stream crudo de eventos de progreso emitidos por Android.
  Stream<Map<String, Object?>> progressEvents() {
    return _progressChannel.receiveBroadcastStream().map((dynamic event) {
      if (event is Map) {
        return event.map(
          (dynamic key, dynamic value) => MapEntry(key.toString(), value),
        );
      }
      return const <String, Object?>{};
    });
  }

  /// Inicializa el motor `yt-dlp` y `FFmpeg` en Android.
  Future<Map<String, Object?>> ensureInitialized() async {
    final raw = await _methodChannel.invokeMapMethod<String, Object?>(
      YoutubeMp3Methods.ensureInitialized,
    );
    return raw ?? const <String, Object?>{};
  }

  /// Obtiene metadatos de un enlace de YouTube sin descargarlo todavía.
  Future<Map<String, Object?>> fetchInfo(String url) async {
    final raw = await _methodChannel.invokeMapMethod<String, Object?>(
      YoutubeMp3Methods.fetchInfo,
      <String, Object?>{
        'v': kYoutubeMp3ContractVersion,
        'url': url,
      },
    );
    return raw ?? const <String, Object?>{};
  }

  /// Descarga, convierte a MP3 (o guarda en M4A sin recodificar) con carátula/metadatos
  /// y guarda en `Music/Lumina/`.
  Future<Map<String, Object?>> downloadMp3({
    required String url,
    required int bitrateKbps,
    required String audioFormat,
    required String taskId,
  }) async {
    final raw = await _methodChannel.invokeMapMethod<String, Object?>(
      YoutubeMp3Methods.downloadMp3,
      <String, Object?>{
        'v': kYoutubeMp3ContractVersion,
        'url': url,
        'bitrateKbps': bitrateKbps,
        'audioFormat': audioFormat,
        'taskId': taskId,
      },
    );
    return raw ?? const <String, Object?>{};
  }

  /// Cancela el proceso activo identificado por [taskId].
  Future<void> cancelDownload(String taskId) async {
    await _methodChannel.invokeMethod<void>(
      YoutubeMp3Methods.cancelDownload,
      <String, Object?>{
        'v': kYoutubeMp3ContractVersion,
        'taskId': taskId,
      },
    );
  }

  /// Actualiza el binario `yt-dlp` desde el canal estable oficial.
  Future<Map<String, Object?>> updateEngine() async {
    final raw = await _methodChannel.invokeMapMethod<String, Object?>(
      YoutubeMp3Methods.updateEngine,
      <String, Object?>{'v': kYoutubeMp3ContractVersion},
    );
    return raw ?? const <String, Object?>{};
  }
}
