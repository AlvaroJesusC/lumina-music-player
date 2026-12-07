import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../native/youtube_mp3_contract.dart';
import '../native/youtube_mp3_gateway.dart';

/// Formato de salida de audio para descargas desde YouTube.
enum YoutubeAudioFormat {
  /// MP3 universal (transcodificado con FFmpeg a 128/192/320 kbps).
  mp3('mp3', 'MP3', 'Compatible con todo'),

  /// M4A (AAC nativo de YouTube sin recodificar): más rápido y ahorra batería.
  m4a('m4a', 'M4A • Ahorro', 'Sin recodificar, menos batería');

  const YoutubeAudioFormat(this.extension, this.label, this.description);

  /// Extensión del archivo resultante (`mp3` o `m4a`).
  final String extension;

  /// Etiqueta corta para los chips de selección.
  final String label;

  /// Explicación breve del formato.
  final String description;
}

/// Calidades MP3 disponibles para la conversión con FFmpeg.
enum YoutubeMp3Bitrate {
  /// 128 kbps — archivos más ligeros.
  kbps128(128, '128 kbps', 'Ligero'),

  /// 192 kbps — equilibrio ideal entre peso y fidelidad.
  kbps192(192, '192 kbps', 'Recomendado'),

  /// 320 kbps — máxima calidad MP3.
  kbps320(320, '320 kbps', 'Máxima');

  const YoutubeMp3Bitrate(this.kbps, this.label, this.description);

  /// Tasa de bits numérica en kbps.
  final int kbps;

  /// Etiqueta corta mostrada en chips.
  final String label;

  /// Descripción breve de la calidad.
  final String description;
}

/// Fases del flujo de descarga y conversión a MP3.
enum YoutubeDownloadStage {
  /// Preparando el motor embebido `yt-dlp` y `FFmpeg`.
  initializing,

  /// Descargando el flujo de audio desde YouTube.
  downloading,

  /// Transcodificando a MP3 e incrustando carátula/metadatos con FFmpeg.
  converting,

  /// Registrando el archivo final en MediaStore (`Music/Lumina/`).
  saving,

  /// Descarga y guardado completados.
  completed,
}

/// Metadatos previos de un video o pista de YouTube.
@immutable
class YoutubeTrackInfo {
  const YoutubeTrackInfo({
    required this.id,
    required this.title,
    required this.artist,
    required this.durationSeconds,
    required this.thumbnailUrl,
    required this.webpageUrl,
  });

  /// Identificador único del video en YouTube.
  final String id;

  /// Título de la pista o video.
  final String title;

  /// Artista o nombre del canal.
  final String artist;

  /// Duración en segundos (0 si no se pudo determinar).
  final int durationSeconds;

  /// URL de la miniatura del video.
  final String thumbnailUrl;

  /// URL canónica del video.
  final String webpageUrl;

  /// Duración formateada en `mm:ss` o `h:mm:ss`.
  String get formattedDuration {
    if (durationSeconds <= 0) return '--:--';
    final hours = durationSeconds ~/ 3600;
    final minutes = (durationSeconds % 3600) ~/ 60;
    final seconds = durationSeconds % 60;
    final mm = minutes.toString().padLeft(hours > 0 ? 2 : 1, '0');
    final ss = seconds.toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$mm:$ss' : '$mm:$ss';
  }

  @override
  bool operator ==(Object other) =>
      other is YoutubeTrackInfo &&
      other.id == id &&
      other.title == title &&
      other.artist == artist &&
      other.durationSeconds == durationSeconds &&
      other.thumbnailUrl == thumbnailUrl &&
      other.webpageUrl == webpageUrl;

  @override
  int get hashCode =>
      Object.hash(id, title, artist, durationSeconds, thumbnailUrl, webpageUrl);
}

/// Progreso emitido en tiempo real durante una descarga MP3.
@immutable
class YoutubeDownloadProgress {
  const YoutubeDownloadProgress({
    required this.taskId,
    required this.stage,
    required this.progress,
    required this.etaSeconds,
    required this.message,
  });

  /// Identificador de la tarea activa.
  final String taskId;

  /// Fase actual del proceso.
  final YoutubeDownloadStage stage;

  /// Porcentaje de progreso (0.0 a 100.0).
  final double progress;

  /// Tiempo restante estimado en segundos (`-1` si es indeterminado).
  final int etaSeconds;

  /// Mensaje descriptivo de estado.
  final String message;

  /// Porcentaje normalizado `0.0..1.0` para indicadores de progreso.
  double get normalizedProgress => (progress / 100.0).clamp(0.0, 1.0);
}

/// Registro persistido de una canción descargada desde la app.
@immutable
class DownloadedTrackRecord {
  const DownloadedTrackRecord({
    required this.id,
    required this.title,
    required this.artist,
    required this.fileName,
    required this.savedPath,
    required this.mediaStoreUri,
    required this.thumbnailUrl,
    required this.bitrateKbps,
    required this.fileSizeBytes,
    required this.downloadedAtEpochMs,
    this.audioFormat = 'mp3',
  });

  /// Identificador único del registro en historial.
  final String id;

  /// Título visible de la canción.
  final String title;

  /// Artista o canal original.
  final String artist;

  /// Nombre del archivo guardado en `Music/Lumina/`.
  final String fileName;

  /// Ruta en almacenamiento si MediaStore la expuso.
  final String savedPath;

  /// URI de MediaStore devuelta al registrar el audio.
  final String mediaStoreUri;

  /// URL de la miniatura de YouTube para mostrar en el historial.
  final String thumbnailUrl;

  /// Bitrate MP3 elegido (128/192/320) o `0` si se guardó en M4A nativo.
  final int bitrateKbps;

  /// Formato de archivo guardado (`mp3` o `m4a`).
  final String audioFormat;

  /// Tamaño del archivo en bytes.
  final int fileSizeBytes;

  /// Marca temporal UTC en milisegundos de cuándo terminó la descarga.
  final int downloadedAtEpochMs;

  /// Etiqueta compacta para badges (`MP3 192k` o `M4A`).
  String get formatBadgeLabel {
    if (audioFormat.toLowerCase() == 'm4a') return 'M4A';
    return bitrateKbps > 0 ? 'MP3 ${bitrateKbps}k' : 'MP3';
  }

  /// Tamaño legible en MB o KB.
  String get formattedSize {
    if (fileSizeBytes <= 0) return '';
    final mb = fileSizeBytes / (1024 * 1024);
    if (mb >= 1.0) {
      return '${mb.toStringAsFixed(1)} MB';
    }
    final kb = (fileSizeBytes / 1024).round();
    return '$kb KB';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'title': title,
    'artist': artist,
    'fileName': fileName,
    'savedPath': savedPath,
    'mediaStoreUri': mediaStoreUri,
    'thumbnailUrl': thumbnailUrl,
    'bitrateKbps': bitrateKbps,
    'audioFormat': audioFormat,
    'fileSizeBytes': fileSizeBytes,
    'downloadedAtEpochMs': downloadedAtEpochMs,
  };

  factory DownloadedTrackRecord.fromJson(Map<String, Object?> json) {
    final fileName = (json['fileName'] as String?) ?? '';
    final inferredFormat = fileName.toLowerCase().endsWith('.m4a')
        ? 'm4a'
        : 'mp3';
    return DownloadedTrackRecord(
      id: (json['id'] as String?) ?? '',
      title: (json['title'] as String?) ?? 'Sin título',
      artist: (json['artist'] as String?) ?? 'YouTube',
      fileName: fileName,
      savedPath: (json['savedPath'] as String?) ?? '',
      mediaStoreUri: (json['mediaStoreUri'] as String?) ?? '',
      thumbnailUrl: (json['thumbnailUrl'] as String?) ?? '',
      bitrateKbps: (json['bitrateKbps'] as num?)?.toInt() ?? 192,
      audioFormat: (json['audioFormat'] as String?) ?? inferredFormat,
      fileSizeBytes: (json['fileSizeBytes'] as num?)?.toInt() ?? 0,
      downloadedAtEpochMs: (json['downloadedAtEpochMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Estado resultante de actualizar el binario embebido `yt-dlp`.
enum EngineUpdateStatus {
  /// Se descargó e instaló una nueva versión de `yt-dlp`.
  updated,

  /// El motor ya estaba en la versión más reciente.
  alreadyUpToDate,
}

/// Resultado de la actualización del motor `yt-dlp`.
@immutable
class EngineUpdateOutcome {
  const EngineUpdateOutcome({required this.status, required this.version});

  final EngineUpdateStatus status;
  final String version;
}

/// Fallos tipados del flujo de descarga de YouTube a MP3.
sealed class YoutubeDownloadFailure {
  const YoutubeDownloadFailure(this.code, [this.detail]);

  /// Código estable independiente del idioma.
  final String code;

  /// Detalle técnico opcional para depuración o diagnóstico.
  final String? detail;
}

final class InvalidYoutubeUrlFailure extends YoutubeDownloadFailure {
  const InvalidYoutubeUrlFailure([String? detail])
    : super('invalid_url', detail);
}

final class EngineInitFailure extends YoutubeDownloadFailure {
  const EngineInitFailure([String? detail])
    : super('engine_init_failed', detail);
}

final class ExtractionFailure extends YoutubeDownloadFailure {
  const ExtractionFailure([String? detail])
    : super('extraction_failed', detail);
}

final class DownloadCancelledFailure extends YoutubeDownloadFailure {
  const DownloadCancelledFailure() : super('cancelled');
}

final class StorageWriteFailure extends YoutubeDownloadFailure {
  const StorageWriteFailure([String? detail])
    : super('storage_write_failed', detail);
}

final class UnsupportedPlatformFailure extends YoutubeDownloadFailure {
  const UnsupportedPlatformFailure() : super('unsupported_platform');
}

final class UnknownDownloadFailure extends YoutubeDownloadFailure {
  const UnknownDownloadFailure([String? detail]) : super('unknown', detail);
}

/// Resultado tipado (éxito o fallo controlado) sin excepciones silenciosas.
sealed class YoutubeResult<T> {
  const YoutubeResult();
}

final class YoutubeSuccess<T> extends YoutubeResult<T> {
  const YoutubeSuccess(this.value);
  final T value;
}

final class YoutubeError<T> extends YoutubeResult<T> {
  const YoutubeError(this.failure);
  final YoutubeDownloadFailure failure;
}

/// Extrae y valida un enlace de YouTube o YouTube Music a partir de texto
/// pegado por el usuario (incluyendo texto compartido desde la app de YouTube).
///
/// Devuelve `null` si el texto no contiene un enlace válido de YouTube.
String? normalizeYoutubeUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;

  final urlPattern = RegExp(r'https?://[^\s]+', caseSensitive: false);
  final match = urlPattern.firstMatch(trimmed);
  final candidate = (match?.group(0) ?? trimmed).replaceAll(
    RegExp(r'[)\],.;!]+$'),
    '',
  );

  final withScheme =
      candidate.startsWith('http://') || candidate.startsWith('https://')
      ? candidate
      : 'https://$candidate';

  final uri = Uri.tryParse(withScheme);
  if (uri == null || !uri.hasAuthority) return null;

  final host = uri.host.toLowerCase();
  const allowedHosts = <String>{
    'youtube.com',
    'www.youtube.com',
    'm.youtube.com',
    'music.youtube.com',
    'youtu.be',
    'www.youtu.be',
  };
  if (!allowedHosts.contains(host)) return null;

  if (host == 'youtu.be' || host == 'www.youtu.be') {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;
    final videoId = segments.first;
    return 'https://www.youtube.com/watch?v=$videoId';
  }

  final watchId = uri.queryParameters['v']?.trim();
  if (watchId != null && watchId.isNotEmpty) {
    return 'https://www.youtube.com/watch?v=$watchId';
  }

  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length >= 2 &&
      (segments.first == 'shorts' ||
          segments.first == 'live' ||
          segments.first == 'embed')) {
    return 'https://www.youtube.com/watch?v=${segments[1]}';
  }

  return null;
}

/// Interfaz inyectable del servicio de descarga YouTube → MP3.
abstract interface class YoutubeDownloadService {
  /// Progreso en tiempo real de las descargas activas.
  Stream<YoutubeDownloadProgress> get progressStream;

  /// Garantiza que el motor nativo (`yt-dlp` + FFmpeg) esté inicializado.
  Future<YoutubeResult<String>> ensureInitialized();

  /// Analiza un enlace de YouTube y devuelve título, artista, duración y portada.
  Future<YoutubeResult<YoutubeTrackInfo>> fetchInfo(String url);

  /// Descarga, convierte a [format] (`mp3` o `m4a`) y guarda en `Music/Lumina/`.
  Future<YoutubeResult<DownloadedTrackRecord>> downloadMp3({
    required String url,
    required YoutubeMp3Bitrate bitrate,
    required String taskId,
    YoutubeAudioFormat format = YoutubeAudioFormat.mp3,
    YoutubeTrackInfo? previewInfo,
  });

  /// Cancela la descarga activa identificada por [taskId].
  Future<void> cancelDownload(String taskId);

  /// Actualiza el motor embebido `yt-dlp`.
  Future<YoutubeResult<EngineUpdateOutcome>> updateEngine();

  /// Carga el historial reciente de descargas realizadas desde Lumina.
  Future<List<DownloadedTrackRecord>> loadHistory();

  /// Elimina una entrada del historial visual (no borra el MP3 del teléfono).
  Future<void> removeFromHistory(String id);
}

/// Implementación Android respaldada por `YoutubeMp3Gateway` (`youtubedl-android`).
class AndroidYoutubeDownloadService implements YoutubeDownloadService {
  AndroidYoutubeDownloadService({
    YoutubeMp3Gateway gateway = const YoutubeMp3Gateway(),
  }) : _gateway = gateway;

  /// Instancia compartida para producción.
  static final AndroidYoutubeDownloadService instance =
      AndroidYoutubeDownloadService();

  static const String _historyPrefsKey = 'lumina_youtube_mp3_history_v1';
  static const int _maxHistoryItems = 30;

  final YoutubeMp3Gateway _gateway;
  Stream<YoutubeDownloadProgress>? _cachedProgressStream;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  Stream<YoutubeDownloadProgress> get progressStream {
    if (!_isAndroid) {
      return const Stream<YoutubeDownloadProgress>.empty();
    }
    return _cachedProgressStream ??= _gateway
        .progressEvents()
        .map(_parseProgressEvent)
        .asBroadcastStream();
  }

  @override
  Future<YoutubeResult<String>> ensureInitialized() async {
    if (!_isAndroid) {
      return const YoutubeError<String>(UnsupportedPlatformFailure());
    }
    try {
      final data = await _gateway.ensureInitialized();
      final version = (data['version'] as String?) ?? '';
      return YoutubeSuccess<String>(version);
    } on PlatformException catch (e, s) {
      debugPrint('Error ensureInitialized: ${e.code} ${e.message}\n$s');
      return YoutubeError<String>(_mapPlatformException(e));
    } catch (e, s) {
      debugPrint('Error inesperado ensureInitialized: $e\n$s');
      return YoutubeError<String>(UnknownDownloadFailure(e.toString()));
    }
  }

  @override
  Future<YoutubeResult<YoutubeTrackInfo>> fetchInfo(String url) async {
    final normalized = normalizeYoutubeUrl(url);
    if (normalized == null) {
      return const YoutubeError<YoutubeTrackInfo>(InvalidYoutubeUrlFailure());
    }
    if (!_isAndroid) {
      return const YoutubeError<YoutubeTrackInfo>(UnsupportedPlatformFailure());
    }
    try {
      final data = await _gateway.fetchInfo(normalized);
      final info = YoutubeTrackInfo(
        id: (data['id'] as String?) ?? '',
        title: (data['title'] as String?) ?? 'Sin título',
        artist: (data['artist'] as String?) ?? 'YouTube',
        durationSeconds: (data['durationSeconds'] as num?)?.toInt() ?? 0,
        thumbnailUrl: (data['thumbnailUrl'] as String?) ?? '',
        webpageUrl: (data['webpageUrl'] as String?) ?? normalized,
      );
      return YoutubeSuccess<YoutubeTrackInfo>(info);
    } on PlatformException catch (e, s) {
      debugPrint('Error fetchInfo: ${e.code} ${e.message}\n$s');
      return YoutubeError<YoutubeTrackInfo>(_mapPlatformException(e));
    } catch (e, s) {
      debugPrint('Error inesperado fetchInfo: $e\n$s');
      return YoutubeError<YoutubeTrackInfo>(
        UnknownDownloadFailure(e.toString()),
      );
    }
  }

  @override
  Future<YoutubeResult<DownloadedTrackRecord>> downloadMp3({
    required String url,
    required YoutubeMp3Bitrate bitrate,
    required String taskId,
    YoutubeAudioFormat format = YoutubeAudioFormat.mp3,
    YoutubeTrackInfo? previewInfo,
  }) async {
    final normalized = normalizeYoutubeUrl(url);
    if (normalized == null) {
      return const YoutubeError<DownloadedTrackRecord>(
        InvalidYoutubeUrlFailure(),
      );
    }
    if (!_isAndroid) {
      return const YoutubeError<DownloadedTrackRecord>(
        UnsupportedPlatformFailure(),
      );
    }
    try {
      final data = await _gateway.downloadMp3(
        url: normalized,
        bitrateKbps: bitrate.kbps,
        audioFormat: format.extension,
        taskId: taskId,
      );
      final savedFormat =
          (data['audioFormat'] as String?) ?? format.extension;
      final fileName = (data['fileName'] as String?) ?? 'audio.$savedFormat';
      final extSuffix = '.$savedFormat';
      final fallbackTitle = fileName.toLowerCase().endsWith(extSuffix)
          ? fileName.substring(0, fileName.length - extSuffix.length)
          : fileName;

      final record = DownloadedTrackRecord(
        id: taskId,
        title: previewInfo?.title.isNotEmpty == true
            ? previewInfo!.title
            : fallbackTitle,
        artist: previewInfo?.artist.isNotEmpty == true
            ? previewInfo!.artist
            : 'YouTube',
        fileName: fileName,
        savedPath: (data['savedPath'] as String?) ?? '',
        mediaStoreUri: (data['mediaStoreUri'] as String?) ?? '',
        thumbnailUrl: previewInfo?.thumbnailUrl ?? '',
        bitrateKbps: (data['bitrateKbps'] as num?)?.toInt() ??
            (savedFormat == 'm4a' ? 0 : bitrate.kbps),
        audioFormat: savedFormat,
        fileSizeBytes: (data['fileSizeBytes'] as num?)?.toInt() ?? 0,
        downloadedAtEpochMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      );

      await _appendToHistory(record);
      return YoutubeSuccess<DownloadedTrackRecord>(record);
    } on PlatformException catch (e, s) {
      debugPrint('Error downloadMp3: ${e.code} ${e.message}\n$s');
      return YoutubeError<DownloadedTrackRecord>(_mapPlatformException(e));
    } catch (e, s) {
      debugPrint('Error inesperado downloadMp3: $e\n$s');
      return YoutubeError<DownloadedTrackRecord>(
        UnknownDownloadFailure(e.toString()),
      );
    }
  }

  @override
  Future<void> cancelDownload(String taskId) async {
    if (!_isAndroid) return;
    try {
      await _gateway.cancelDownload(taskId);
    } catch (e, s) {
      debugPrint('Error cancelDownload: $e\n$s');
    }
  }

  @override
  Future<YoutubeResult<EngineUpdateOutcome>> updateEngine() async {
    if (!_isAndroid) {
      return const YoutubeError<EngineUpdateOutcome>(
        UnsupportedPlatformFailure(),
      );
    }
    try {
      final data = await _gateway.updateEngine();
      final statusRaw = (data['status'] as String?) ?? 'already_up_to_date';
      final version = (data['version'] as String?) ?? '';
      final status = statusRaw == 'updated'
          ? EngineUpdateStatus.updated
          : EngineUpdateStatus.alreadyUpToDate;
      return YoutubeSuccess<EngineUpdateOutcome>(
        EngineUpdateOutcome(status: status, version: version),
      );
    } on PlatformException catch (e, s) {
      debugPrint('Error updateEngine: ${e.code} ${e.message}\n$s');
      return YoutubeError<EngineUpdateOutcome>(_mapPlatformException(e));
    } catch (e, s) {
      debugPrint('Error inesperado updateEngine: $e\n$s');
      return YoutubeError<EngineUpdateOutcome>(
        UnknownDownloadFailure(e.toString()),
      );
    }
  }

  @override
  Future<List<DownloadedTrackRecord>> loadHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_historyPrefsKey);
      if (raw == null || raw.isEmpty) return const <DownloadedTrackRecord>[];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const <DownloadedTrackRecord>[];
      return decoded
          .whereType<Map<Object?, Object?>>()
          .map(
            (item) => DownloadedTrackRecord.fromJson(
              item.map(
                (key, value) => MapEntry(key.toString(), value),
              ),
            ),
          )
          .toList(growable: false);
    } catch (e, s) {
      debugPrint('Error leyendo historial de descargas: $e\n$s');
      return const <DownloadedTrackRecord>[];
    }
  }

  @override
  Future<void> removeFromHistory(String id) async {
    try {
      final current = await loadHistory();
      final updated = current.where((item) => item.id != id).toList();
      await _saveHistory(updated);
    } catch (e, s) {
      debugPrint('Error eliminando del historial: $e\n$s');
    }
  }

  Future<void> _appendToHistory(DownloadedTrackRecord record) async {
    try {
      final current = await loadHistory();
      final updated = <DownloadedTrackRecord>[
        record,
        ...current.where((item) => item.fileName != record.fileName),
      ];
      if (updated.length > _maxHistoryItems) {
        updated.removeRange(_maxHistoryItems, updated.length);
      }
      await _saveHistory(updated);
    } catch (e, s) {
      debugPrint('Error guardando historial de descargas: $e\n$s');
    }
  }

  Future<void> _saveHistory(List<DownloadedTrackRecord> records) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
    await prefs.setString(_historyPrefsKey, encoded);
  }

  YoutubeDownloadProgress _parseProgressEvent(Map<String, Object?> event) {
    final stageStr = (event['stage'] as String?) ?? 'downloading';
    final stage = switch (stageStr) {
      'initializing' => YoutubeDownloadStage.initializing,
      'downloading' => YoutubeDownloadStage.downloading,
      'converting' => YoutubeDownloadStage.converting,
      'saving' => YoutubeDownloadStage.saving,
      'completed' => YoutubeDownloadStage.completed,
      _ => YoutubeDownloadStage.downloading,
    };
    return YoutubeDownloadProgress(
      taskId: (event['taskId'] as String?) ?? '',
      stage: stage,
      progress: (event['progress'] as num?)?.toDouble() ?? 0.0,
      etaSeconds: (event['etaSeconds'] as num?)?.toInt() ?? -1,
      message: (event['message'] as String?) ?? '',
    );
  }

  YoutubeDownloadFailure _mapPlatformException(PlatformException e) {
    return switch (e.code) {
      YoutubeMp3ErrorCodes.invalidUrl ||
      YoutubeMp3ErrorCodes.invalidArgs => InvalidYoutubeUrlFailure(e.message),
      YoutubeMp3ErrorCodes.engineInitFailed => EngineInitFailure(e.message),
      YoutubeMp3ErrorCodes.extractionFailed => ExtractionFailure(e.message),
      YoutubeMp3ErrorCodes.cancelled => const DownloadCancelledFailure(),
      YoutubeMp3ErrorCodes.storageWriteFailed => StorageWriteFailure(e.message),
      _ => UnknownDownloadFailure(e.message),
    };
  }
}
