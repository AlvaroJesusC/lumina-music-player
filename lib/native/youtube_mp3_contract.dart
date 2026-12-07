/// Contrato compartido (versión 1) entre Dart y Kotlin para la descarga y
/// conversión a MP3 mediante `youtubedl-android` + FFmpeg.
///
/// Espejo nativo: `android/app/src/main/kotlin/com/example/lumina_player/YoutubeMp3Channel.kt`.
/// Cualquier cambio de clave o método debe editarse en ambos lados juntos.
const int kYoutubeMp3ContractVersion = 1;

/// Nombre del `MethodChannel` para comandos de análisis, descarga y actualización.
const String kYoutubeMp3MethodChannel =
    'com.example.lumina_player/youtube_mp3';

/// Nombre del `EventChannel` para progreso en tiempo real de descarga/conversión.
const String kYoutubeMp3ProgressChannel =
    'com.example.lumina_player/youtube_mp3_progress';

/// Nombres de métodos soportados por el canal nativo.
abstract final class YoutubeMp3Methods {
  static const String ensureInitialized = 'ensureInitialized';
  static const String fetchInfo = 'fetchInfo';
  static const String downloadMp3 = 'downloadMp3';
  static const String cancelDownload = 'cancelDownload';
  static const String updateEngine = 'updateEngine';
}

/// Códigos de error emitidos por el canal nativo Android.
abstract final class YoutubeMp3ErrorCodes {
  static const String invalidUrl = 'INVALID_URL';
  static const String invalidArgs = 'INVALID_ARGS';
  static const String engineInitFailed = 'ENGINE_INIT_FAILED';
  static const String extractionFailed = 'EXTRACTION_FAILED';
  static const String cancelled = 'CANCELLED';
  static const String storageWriteFailed = 'STORAGE_WRITE_FAILED';
  static const String updateFailed = 'UPDATE_FAILED';
  static const String unknown = 'UNKNOWN';
}
