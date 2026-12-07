import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/youtube_download_service.dart';
import '../theme/lumina_colors.dart';
import '../theme/lumina_haptics.dart';
import '../theme/lumina_motion.dart';
import '../theme/lumina_shapes.dart';

/// Pantalla integrada para convertir enlaces de YouTube a MP3 y guardarlos
/// automáticamente en la biblioteca de música (`Music/Lumina/`).
class YoutubeDownloadScreen extends StatefulWidget {
  /// Crea la pantalla de descargas MP3.
  const YoutubeDownloadScreen({
    super.key,
    required this.onDownloadCompleted,
    required this.onPlayDownloadedTrack,
    this.service,
  });

  /// Se invoca cuando un `.mp3` termina de guardarse en `MediaStore` para
  /// refrescar la biblioteca (`on_audio_query`).
  final Future<void> Function(DownloadedTrackRecord record) onDownloadCompleted;

  /// Reproduce el `.mp3` recién descargado desde el reproductor de Lumina.
  final Future<bool> Function(DownloadedTrackRecord record)
  onPlayDownloadedTrack;

  /// Servicio inyectable (por defecto usa [AndroidYoutubeDownloadService.instance]).
  final YoutubeDownloadService? service;

  @override
  State<YoutubeDownloadScreen> createState() => _YoutubeDownloadScreenState();
}

class _YoutubeDownloadScreenState extends State<YoutubeDownloadScreen> {
  late final YoutubeDownloadService _service;
  final TextEditingController _urlController = TextEditingController();
  final FocusNode _urlFocusNode = FocusNode();

  StreamSubscription<YoutubeDownloadProgress>? _progressSub;

  YoutubeAudioFormat _selectedFormat = YoutubeAudioFormat.mp3;
  YoutubeMp3Bitrate _selectedBitrate = YoutubeMp3Bitrate.kbps192;
  YoutubeTrackInfo? _previewInfo;
  YoutubeDownloadProgress? _activeProgress;
  YoutubeDownloadFailure? _lastFailure;
  List<DownloadedTrackRecord> _history = const <DownloadedTrackRecord>[];

  String? _activeTaskId;
  bool _isAnalyzing = false;
  bool _isDownloading = false;
  bool _isUpdatingEngine = false;
  String _engineVersion = '';

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? AndroidYoutubeDownloadService.instance;
    _progressSub = _service.progressStream.listen(
      _onProgressEvent,
      onError: (Object error, StackTrace stack) {
        debugPrint('Error en stream de progreso MP3: $error\n$stack');
      },
    );
    unawaited(
      _loadInitialState().catchError((Object e, StackTrace s) {
        debugPrint('Error inicializando pantalla de descargas: $e\n$s');
      }),
    );
  }

  @override
  void dispose() {
    unawaited(_progressSub?.cancel());
    _urlController.dispose();
    _urlFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadInitialState() async {
    // Carga perezosa real: solo leemos el historial ligero de SharedPreferences.
    // El motor nativo yt-dlp/FFmpeg NO se inicializa hasta que el usuario
    // analice o descargue un enlace (0 CPU y 0 batería al solo abrir esta pantalla).
    final history = await _service.loadHistory();
    if (!mounted) return;
    setState(() => _history = history);
  }

  void _onProgressEvent(YoutubeDownloadProgress event) {
    if (!mounted) return;
    if (_activeTaskId != null &&
        event.taskId.isNotEmpty &&
        event.taskId != _activeTaskId) {
      return;
    }
    setState(() {
      _activeProgress = event;
    });
  }

  void _handlePastePressed() {
    LuminaHaptics.fire(context, HapticEvent.select);
    unawaited(
      _pasteFromClipboard().catchError((Object e, StackTrace s) {
        debugPrint('Error leyendo portapapeles: $e\n$s');
      }),
    );
  }

  Future<void> _pasteFromClipboard() async {
    final messenger = ScaffoldMessenger.of(context);
    ClipboardData? data;
    try {
      data = await Clipboard.getData(Clipboard.kTextPlain);
    } on PlatformException catch (e, s) {
      debugPrint('Error leyendo portapapeles: $e\n$s');
      if (!mounted) return;
      _showFeedbackSnackBar(
        messenger,
        icon: Icons.content_paste_off_rounded,
        message: 'No se pudo leer el portapapeles.',
      );
      return;
    }
    if (!mounted) return;
    final raw = data?.text?.trim() ?? '';
    if (raw.isEmpty) {
      _showFeedbackSnackBar(
        messenger,
        icon: Icons.content_paste_off_rounded,
        message: 'El portapapeles está vacío.',
      );
      return;
    }

    final normalized = normalizeYoutubeUrl(raw);
    _urlController.text = normalized ?? raw;
    _urlController.selection = TextSelection.fromPosition(
      TextPosition(offset: _urlController.text.length),
    );
    setState(() {
      _lastFailure = null;
      if (_previewInfo != null && _previewInfo!.webpageUrl != normalized) {
        _previewInfo = null;
      }
    });

    if (normalized != null) {
      _showFeedbackSnackBar(
        messenger,
        icon: Icons.link_rounded,
        isAccent: true,
        message: 'Enlace pegado. Toca Vista previa o Descargar.',
      );
    }
  }

  void _handleClearUrl() {
    LuminaHaptics.fire(context, HapticEvent.select);
    _urlController.clear();
    setState(() {
      _previewInfo = null;
      _lastFailure = null;
    });
  }

  void _handleAnalyzePressed() {
    if (_isAnalyzing || _isDownloading) return;
    FocusScope.of(context).unfocus();
    LuminaHaptics.fire(context, HapticEvent.select);
    unawaited(
      _analyzeCurrentUrl().catchError((Object e, StackTrace s) {
        debugPrint('Error analizando enlace: $e\n$s');
      }),
    );
  }

  Future<void> _analyzeCurrentUrl() async {
    final normalized = normalizeYoutubeUrl(_urlController.text);
    if (normalized == null) {
      LuminaHaptics.fire(context, HapticEvent.reject);
      setState(() {
        _lastFailure = const InvalidYoutubeUrlFailure();
        _previewInfo = null;
      });
      return;
    }

    setState(() {
      _isAnalyzing = true;
      _lastFailure = null;
    });

    final result = await _service.fetchInfo(normalized);
    if (!mounted) return;

    switch (result) {
      case YoutubeSuccess<YoutubeTrackInfo>(:final value):
        LuminaHaptics.fire(context, HapticEvent.select);
        setState(() {
          _isAnalyzing = false;
          _previewInfo = value;
          _lastFailure = null;
        });
      case YoutubeError<YoutubeTrackInfo>(:final failure):
        LuminaHaptics.fire(context, HapticEvent.reject);
        setState(() {
          _isAnalyzing = false;
          _lastFailure = failure;
        });
    }
  }

  void _handleDownloadPressed() {
    if (_isDownloading) return;
    FocusScope.of(context).unfocus();
    LuminaHaptics.fire(context, HapticEvent.commit);
    unawaited(
      _startDownload().catchError((Object e, StackTrace s) {
        debugPrint('Error en descarga MP3: $e\n$s');
      }),
    );
  }

  Future<void> _startDownload() async {
    final messenger = ScaffoldMessenger.of(context);
    final normalized = normalizeYoutubeUrl(_urlController.text);
    if (normalized == null) {
      LuminaHaptics.fire(context, HapticEvent.reject);
      setState(() {
        _lastFailure = const InvalidYoutubeUrlFailure();
      });
      return;
    }

    final taskId = 'yt_${DateTime.now().millisecondsSinceEpoch}';
    final previewForUrl =
        _previewInfo != null &&
            normalizeYoutubeUrl(_previewInfo!.webpageUrl) == normalized
        ? _previewInfo
        : null;

    setState(() {
      _isDownloading = true;
      _activeTaskId = taskId;
      _lastFailure = null;
      _activeProgress = YoutubeDownloadProgress(
        taskId: taskId,
        stage: YoutubeDownloadStage.initializing,
        progress: 0,
        etaSeconds: -1,
        message: _selectedFormat == YoutubeAudioFormat.m4a
            ? 'Preparando descarga M4A (ahorro)...'
            : 'Preparando descarga MP3...',
      );
    });

    final result = await _service.downloadMp3(
      url: normalized,
      bitrate: _selectedBitrate,
      format: _selectedFormat,
      taskId: taskId,
      previewInfo: previewForUrl,
    );
    if (!mounted) return;

    switch (result) {
      case YoutubeSuccess<DownloadedTrackRecord>(:final value):
        LuminaHaptics.fire(context, HapticEvent.success);
        await widget.onDownloadCompleted(value);
        final updatedHistory = await _service.loadHistory();
        if (!mounted) return;
        setState(() {
          _isDownloading = false;
          _activeTaskId = null;
          _activeProgress = null;
          _lastFailure = null;
          _previewInfo = null;
          _history = updatedHistory;
        });
        _urlController.clear();
        _showFeedbackSnackBar(
          messenger,
          icon: Icons.check_circle_rounded,
          isAccent: true,
          message: 'Guardado en tu biblioteca: ${value.title}',
          actionLabel: 'Reproducir',
          onAction: () => _handlePlayRecord(value),
        );
      case YoutubeError<DownloadedTrackRecord>(:final failure):
        if (failure is! DownloadCancelledFailure) {
          LuminaHaptics.fire(context, HapticEvent.reject);
        }
        setState(() {
          _isDownloading = false;
          _activeTaskId = null;
          _activeProgress = null;
          _lastFailure = failure is DownloadCancelledFailure ? null : failure;
        });
        if (failure is DownloadCancelledFailure) {
          _showFeedbackSnackBar(
            messenger,
            icon: Icons.cancel_outlined,
            message: 'Descarga cancelada.',
          );
        }
    }
  }

  void _handleCancelDownload() {
    final taskId = _activeTaskId;
    if (taskId == null) return;
    LuminaHaptics.fire(context, HapticEvent.select);
    unawaited(
      _service.cancelDownload(taskId).catchError((Object e, StackTrace s) {
        debugPrint('Error cancelando descarga: $e\n$s');
      }),
    );
  }

  void _handleUpdateEnginePressed() {
    if (_isUpdatingEngine || _isDownloading) return;
    LuminaHaptics.fire(context, HapticEvent.select);
    unawaited(
      _updateEngine().catchError((Object e, StackTrace s) {
        debugPrint('Error actualizando motor yt-dlp: $e\n$s');
      }),
    );
  }

  Future<void> _updateEngine() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isUpdatingEngine = true);
    _showFeedbackSnackBar(
      messenger,
      icon: Icons.sync_rounded,
      message: 'Comprobando actualización del motor yt-dlp...',
    );

    final result = await _service.updateEngine();
    if (!mounted) return;

    setState(() => _isUpdatingEngine = false);

    switch (result) {
      case YoutubeSuccess<EngineUpdateOutcome>(:final value):
        LuminaHaptics.fire(context, HapticEvent.success);
        setState(() => _engineVersion = value.version);
        final msg = value.status == EngineUpdateStatus.updated
            ? 'Motor actualizado correctamente${value.version.isNotEmpty ? ' (${value.version})' : ''}.'
            : 'El motor ya está en su última versión${value.version.isNotEmpty ? ' (${value.version})' : ''}.';
        _showFeedbackSnackBar(
          messenger,
          icon: Icons.check_circle_rounded,
          isAccent: true,
          message: msg,
        );
      case YoutubeError<EngineUpdateOutcome>(:final failure):
        LuminaHaptics.fire(context, HapticEvent.reject);
        _showFeedbackSnackBar(
          messenger,
          icon: Icons.error_outline_rounded,
          isError: true,
          message: _failureHeadline(failure),
        );
    }
  }

  void _handlePlayRecord(DownloadedTrackRecord record) {
    LuminaHaptics.fire(context, HapticEvent.commit);
    unawaited(
      _playRecord(record).catchError((Object e, StackTrace s) {
        debugPrint('Error reproduciendo descarga: $e\n$s');
      }),
    );
  }

  Future<void> _playRecord(DownloadedTrackRecord record) async {
    final messenger = ScaffoldMessenger.of(context);
    final played = await widget.onPlayDownloadedTrack(record);
    if (!mounted) return;
    if (!played) {
      _showFeedbackSnackBar(
        messenger,
        icon: Icons.info_outline_rounded,
        message: 'Aún indexando el archivo. Desliza para actualizar tu biblioteca.',
      );
    }
  }

  void _handleRemoveHistory(DownloadedTrackRecord record) {
    LuminaHaptics.fire(context, HapticEvent.select);
    unawaited(
      _removeHistory(record).catchError((Object e, StackTrace s) {
        debugPrint('Error quitando del historial: $e\n$s');
      }),
    );
  }

  Future<void> _removeHistory(DownloadedTrackRecord record) async {
    await _service.removeFromHistory(record.id);
    final updated = await _service.loadHistory();
    if (!mounted) return;
    setState(() => _history = updated);
  }

  void _showFeedbackSnackBar(
    ScaffoldMessengerState messenger, {
    required IconData icon,
    required String message,
    bool isAccent = false,
    bool isError = false,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!mounted) return;
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final motion = LuminaMotion.of(context);
    final textTheme = Theme.of(context).textTheme;

    final iconColor = isError
        ? colors.error
        : isAccent
        ? colors.accentInk
        : colors.textSecondary;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: colors.surfaceElevated,
        duration: actionLabel != null
            ? motion.toastShort * 2
            : motion.toastShort,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(shapes.card),
          side: BorderSide(color: colors.hairline),
        ),
        action: actionLabel != null && onAction != null
            ? SnackBarAction(
                label: actionLabel,
                textColor: colors.accentInk,
                onPressed: onAction,
              )
            : null,
      ),
    );
  }

  String _failureHeadline(YoutubeDownloadFailure failure) {
    return switch (failure) {
      InvalidYoutubeUrlFailure() =>
        'Enlace no válido. Pega un link de YouTube o YouTube Music.',
      EngineInitFailure() =>
        'No se pudo iniciar el motor de audio integrado.',
      ExtractionFailure() =>
        'No se pudo obtener el audio de este enlace.',
      DownloadCancelledFailure() => 'Descarga cancelada.',
      StorageWriteFailure() =>
        'No se pudo guardar el archivo MP3 en la carpeta Música.',
      UnsupportedPlatformFailure() =>
        'La descarga integrada solo está disponible en Android.',
      UnknownDownloadFailure() => 'Ocurrió un error al descargar el audio.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Descargar MP3', style: textTheme.headlineSmall),
            if (_engineVersion.isNotEmpty)
              Text(
                'Guardado en Music/Lumina • yt-dlp $_engineVersion',
                style: textTheme.labelSmall?.copyWith(
                  color: colors.textSecondary,
                ),
              )
            else
              Text(
                'Convierte enlaces de YouTube y añádelos a tu biblioteca',
                style: textTheme.labelSmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _isUpdatingEngine || _isDownloading
                ? null
                : _handleUpdateEnginePressed,
            tooltip: 'Actualizar motor yt-dlp',
            icon: _isUpdatingEngine
                ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.accentInk,
                    ),
                  )
                : Icon(
                    Icons.system_update_alt_rounded,
                    color: colors.textSecondary,
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 16, 12),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _UrlInputCard(
                      controller: _urlController,
                      focusNode: _urlFocusNode,
                      isBusy: _isDownloading,
                      isAnalyzing: _isAnalyzing,
                      selectedFormat: _selectedFormat,
                      selectedBitrate: _selectedBitrate,
                      onFormatSelected: (format) {
                        LuminaHaptics.fire(context, HapticEvent.select);
                        setState(() => _selectedFormat = format);
                      },
                      onBitrateSelected: (bitrate) {
                        LuminaHaptics.fire(context, HapticEvent.select);
                        setState(() => _selectedBitrate = bitrate);
                      },
                      onPaste: _handlePastePressed,
                      onClear: _handleClearUrl,
                      onAnalyze: _handleAnalyzePressed,
                      onDownload: _handleDownloadPressed,
                      onChanged: (_) {
                        if (_lastFailure != null) {
                          setState(() => _lastFailure = null);
                        } else {
                          setState(() {});
                        }
                      },
                    ),
                    if (_lastFailure != null) ...[
                      const SizedBox(height: 12),
                      _FailureBannerCard(
                        headline: _failureHeadline(_lastFailure!),
                        detail: _lastFailure!.detail,
                        onRetry: _isDownloading ? null : _handleAnalyzePressed,
                      ),
                    ],
                    if (_isDownloading && _activeProgress != null) ...[
                      const SizedBox(height: 14),
                      _DownloadProgressCard(
                        progress: _activeProgress!,
                        previewInfo: _previewInfo,
                        format: _selectedFormat,
                        bitrate: _selectedBitrate,
                        onCancel: _handleCancelDownload,
                      ),
                    ] else if (_previewInfo != null) ...[
                      const SizedBox(height: 14),
                      _TrackPreviewCard(
                        info: _previewInfo!,
                        format: _selectedFormat,
                        bitrate: _selectedBitrate,
                        onDownload: _handleDownloadPressed,
                      ),
                    ],
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Descargas recientes',
                            style: textTheme.titleMedium,
                          ),
                        ),
                        if (_history.isNotEmpty)
                          Text(
                            '${_history.length}',
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
            if (_history.isEmpty)
              const SliverPadding(
                padding: EdgeInsetsDirectional.fromSTEB(16, 4, 16, 32),
                sliver: SliverToBoxAdapter(child: _EmptyHistoryPlaceholder()),
              )
            else
              SliverPadding(
                padding: const EdgeInsetsDirectional.only(bottom: 32),
                sliver: SliverList.builder(
                  itemCount: _history.length,
                  itemBuilder: (context, index) {
                    final record = _history[index];
                    return _RecentDownloadTile(
                      key: ValueKey<String>(record.id),
                      record: record,
                      onPlay: () => _handlePlayRecord(record),
                      onRemove: () => _handleRemoveHistory(record),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _UrlInputCard extends StatelessWidget {
  const _UrlInputCard({
    required this.controller,
    required this.focusNode,
    required this.isBusy,
    required this.isAnalyzing,
    required this.selectedFormat,
    required this.selectedBitrate,
    required this.onFormatSelected,
    required this.onBitrateSelected,
    required this.onPaste,
    required this.onClear,
    required this.onAnalyze,
    required this.onDownload,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isBusy;
  final bool isAnalyzing;
  final YoutubeAudioFormat selectedFormat;
  final YoutubeMp3Bitrate selectedBitrate;
  final ValueChanged<YoutubeAudioFormat> onFormatSelected;
  final ValueChanged<YoutubeMp3Bitrate> onBitrateSelected;
  final VoidCallback onPaste;
  final VoidCallback onClear;
  final VoidCallback onAnalyze;
  final VoidCallback onDownload;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;
    final hasText = controller.text.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsetsDirectional.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(shapes.card),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.link_rounded, color: colors.accentInk, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Enlace de YouTube',
                  style: textTheme.titleSmall,
                ),
              ),
              TextButton.icon(
                onPressed: isBusy ? null : onPaste,
                style: TextButton.styleFrom(
                  foregroundColor: colors.accentInk,
                  minimumSize: const Size(48, 40),
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(shapes.pill),
                  ),
                ),
                icon: const Icon(Icons.content_paste_rounded, size: 18),
                label: Text(
                  'Pegar',
                  style: textTheme.labelLarge?.copyWith(
                    color: colors.accentInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            focusNode: focusNode,
            enabled: !isBusy,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            style: textTheme.bodyLarge,
            onChanged: onChanged,
            onSubmitted: (_) => onAnalyze(),
            decoration: InputDecoration(
              hintText: 'https://youtu.be/... o music.youtube.com/...',
              hintStyle: textTheme.bodyMedium?.copyWith(
                color: colors.textTertiary,
              ),
              filled: true,
              fillColor: colors.surfaceAlt,
              contentPadding: const EdgeInsetsDirectional.fromSTEB(
                14,
                14,
                8,
                14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(shapes.field),
                borderSide: BorderSide(color: colors.hairline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(shapes.field),
                borderSide: BorderSide(color: colors.hairline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(shapes.field),
                borderSide: BorderSide(color: colors.accent),
              ),
              suffixIcon: hasText
                  ? IconButton(
                      onPressed: isBusy ? null : onClear,
                      tooltip: 'Limpiar enlace',
                      icon: Icon(
                        Icons.close_rounded,
                        color: colors.textSecondary,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Formato',
            style: textTheme.labelMedium?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 8),
          _FormatSelectorRow(
            selected: selectedFormat,
            enabled: !isBusy,
            onSelected: onFormatSelected,
          ),
          const SizedBox(height: 12),
          if (selectedFormat == YoutubeAudioFormat.mp3) ...[
            Text(
              'Calidad MP3',
              style: textTheme.labelMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            _BitrateSelectorRow(
              selected: selectedBitrate,
              enabled: !isBusy,
              onSelected: onBitrateSelected,
            ),
          ] else
            Row(
              children: [
                Icon(Icons.bolt_rounded, size: 16, color: colors.accentInk),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Descarga el audio original de YouTube sin recodificar: más rápido y ahorra batería. Lumina lo reproduce igual.',
                    style: textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: isBusy || isAnalyzing || !hasText
                      ? null
                      : onAnalyze,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.textPrimary,
                    side: BorderSide(color: colors.borderMuted),
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(shapes.pill),
                    ),
                  ),
                  icon: isAnalyzing
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colors.accentInk,
                          ),
                        )
                      : const Icon(Icons.search_rounded, size: 20),
                  label: Text(
                    isAnalyzing ? 'Analizando...' : 'Vista previa',
                    style: textTheme.labelLarge,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: isBusy || !hasText ? null : onDownload,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accent,
                    foregroundColor: colors.onAccent,
                    disabledBackgroundColor: colors.surfaceHighest,
                    disabledForegroundColor: colors.textTertiary,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(shapes.pill),
                    ),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 20),
                  label: Text(
                    selectedFormat == YoutubeAudioFormat.m4a
                        ? 'Descargar M4A'
                        : 'Descargar MP3',
                    style: textTheme.labelLarge?.copyWith(
                      color: isBusy || !hasText
                          ? colors.textTertiary
                          : colors.onAccent,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormatSelectorRow extends StatelessWidget {
  const _FormatSelectorRow({
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final YoutubeAudioFormat selected;
  final bool enabled;
  final ValueChanged<YoutubeAudioFormat> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final motion = LuminaMotion.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: YoutubeAudioFormat.values.map((format) {
        final isSelected = format == selected;
        final leadingIcon = format == YoutubeAudioFormat.m4a
            ? Icons.bolt_rounded
            : Icons.audiotrack_rounded;
        return Semantics(
          button: true,
          selected: isSelected,
          label: '${format.label}, ${format.description}',
          child: InkWell(
            onTap: enabled ? () => onSelected(format) : null,
            borderRadius: BorderRadius.circular(shapes.pill),
            child: AnimatedContainer(
              duration: LuminaMotion.resolve(context, motion.short),
              curve: motion.standard,
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: isSelected ? colors.accent : colors.surfaceHighest,
                borderRadius: BorderRadius.circular(shapes.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSelected ? Icons.check_rounded : leadingIcon,
                    size: 16,
                    color: isSelected
                        ? colors.onAccent
                        : format == YoutubeAudioFormat.m4a
                        ? colors.accentInk
                        : colors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    format.label,
                    style: textTheme.labelMedium?.copyWith(
                      color: isSelected ? colors.onAccent : colors.textPrimary,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(growable: false),
    );
  }
}

class _BitrateSelectorRow extends StatelessWidget {
  const _BitrateSelectorRow({
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final YoutubeMp3Bitrate selected;
  final bool enabled;
  final ValueChanged<YoutubeMp3Bitrate> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final motion = LuminaMotion.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: YoutubeMp3Bitrate.values.map((bitrate) {
        final isSelected = bitrate == selected;
        return Semantics(
          button: true,
          selected: isSelected,
          label: '${bitrate.label}, ${bitrate.description}',
          child: InkWell(
            onTap: enabled ? () => onSelected(bitrate) : null,
            borderRadius: BorderRadius.circular(shapes.pill),
            child: AnimatedContainer(
              duration: LuminaMotion.resolve(context, motion.short),
              curve: motion.standard,
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 14,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: isSelected ? colors.accent : colors.surfaceHighest,
                borderRadius: BorderRadius.circular(shapes.pill),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isSelected) ...[
                    Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: colors.onAccent,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    bitrate.label,
                    style: textTheme.labelMedium?.copyWith(
                      color: isSelected ? colors.onAccent : colors.textPrimary,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(growable: false),
    );
  }
}

class _TrackPreviewCard extends StatelessWidget {
  const _TrackPreviewCard({
    required this.info,
    required this.format,
    required this.bitrate,
    required this.onDownload,
  });

  final YoutubeTrackInfo info;
  final YoutubeAudioFormat format;
  final YoutubeMp3Bitrate bitrate;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(shapes.card),
        border: Border.all(color: colors.hairline),
      ),
      child: Row(
        children: [
          _ThumbnailBox(
            url: info.thumbnailUrl,
            size: 64,
            radius: shapes.artworkMedium,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  info.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  '${info.artist} • ${info.formattedDuration}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _FormatBadge(
                      label: format == YoutubeAudioFormat.m4a
                          ? 'M4A'
                          : 'MP3 ${bitrate.kbps}k',
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Con carátula y metadatos',
                      style: textTheme.labelSmall?.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Semantics(
            button: true,
            label: 'Descargar ${info.title} en MP3',
            child: Material(
              color: colors.accent,
              shape: const CircleBorder(),
              child: InkWell(
                onTap: onDownload,
                customBorder: const CircleBorder(),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(
                    Icons.download_rounded,
                    color: colors.onAccent,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DownloadProgressCard extends StatelessWidget {
  const _DownloadProgressCard({
    required this.progress,
    required this.previewInfo,
    required this.format,
    required this.bitrate,
    required this.onCancel,
  });

  final YoutubeDownloadProgress progress;
  final YoutubeTrackInfo? previewInfo;
  final YoutubeAudioFormat format;
  final YoutubeMp3Bitrate bitrate;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    final isDeterminate =
        progress.stage == YoutubeDownloadStage.downloading &&
        progress.progress > 0;
    final stageInfo = _stageVisual(progress.stage);

    return Container(
      padding: const EdgeInsetsDirectional.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(shapes.card),
        border: Border.all(color: colors.accentGlow),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(stageInfo.icon, color: colors.accentInk, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  stageInfo.label,
                  style: textTheme.titleSmall?.copyWith(
                    color: colors.accentInk,
                  ),
                ),
              ),
              if (isDeterminate)
                Text(
                  '${progress.progress.round()}%',
                  style: textTheme.labelLarge?.copyWith(
                    color: colors.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          if (previewInfo != null) ...[
            const SizedBox(height: 8),
            Text(
              previewInfo!.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyLarge,
            ),
          ],
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(shapes.pill),
            child: LinearProgressIndicator(
              value: isDeterminate ? progress.normalizedProgress : null,
              minHeight: 6,
              backgroundColor: colors.trackBase,
              valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  _subtitleText(),
                  style: textTheme.bodySmall,
                ),
              ),
              TextButton.icon(
                onPressed: onCancel,
                style: TextButton.styleFrom(
                  foregroundColor: colors.error,
                  minimumSize: const Size(48, 40),
                ),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: Text(
                  'Cancelar',
                  style: textTheme.labelMedium?.copyWith(color: colors.error),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _subtitleText() {
    final qualityLabel = format == YoutubeAudioFormat.m4a
        ? 'M4A ahorro'
        : bitrate.label;
    if (progress.stage == YoutubeDownloadStage.downloading &&
        progress.etaSeconds > 0) {
      return '$qualityLabel • Quedan ~${progress.etaSeconds}s';
    }
    if (progress.message.isNotEmpty) {
      return progress.message;
    }
    return 'Procesando audio ($qualityLabel)...';
  }

  ({IconData icon, String label}) _stageVisual(YoutubeDownloadStage stage) {
    return switch (stage) {
      YoutubeDownloadStage.initializing => (
        icon: Icons.memory_rounded,
        label: 'Iniciando motor yt-dlp',
      ),
      YoutubeDownloadStage.downloading => (
        icon: Icons.downloading_rounded,
        label: 'Descargando audio',
      ),
      YoutubeDownloadStage.converting => (
        icon: Icons.audiotrack_rounded,
        label: format == YoutubeAudioFormat.m4a
            ? 'Empaquetando M4A'
            : 'Convirtiendo a MP3',
      ),
      YoutubeDownloadStage.saving => (
        icon: Icons.library_music_rounded,
        label: 'Guardando en tu biblioteca',
      ),
      YoutubeDownloadStage.completed => (
        icon: Icons.check_circle_rounded,
        label: 'Completado',
      ),
    };
  }
}

class _FailureBannerCard extends StatelessWidget {
  const _FailureBannerCard({
    required this.headline,
    required this.detail,
    required this.onRetry,
  });

  final String headline;
  final String? detail;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsetsDirectional.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(shapes.card),
        border: Border.all(color: colors.error),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline_rounded, color: colors.error, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  headline,
                  style: textTheme.bodyLarge?.copyWith(color: colors.error),
                ),
                if (detail != null && detail!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    detail!.trim(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                ],
                if (onRetry != null) ...[
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: onRetry,
                    style: TextButton.styleFrom(
                      foregroundColor: colors.accentInk,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(48, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Reintentar',
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.accentInk,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentDownloadTile extends StatelessWidget {
  const _RecentDownloadTile({
    super.key,
    required this.record,
    required this.onPlay,
    required this.onRemove,
  });

  final DownloadedTrackRecord record;
  final VoidCallback onPlay;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    final sizePart = record.formattedSize.isNotEmpty
        ? ' • ${record.formattedSize}'
        : '';

    return InkWell(
      onTap: onPlay,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        child: Row(
          children: [
            _ThumbnailBox(
              url: record.thumbnailUrl,
              size: 48,
              radius: shapes.artworkSmall,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      _FormatBadge(label: record.formatBadgeLabel),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${record.artist}$sizePart',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: onPlay,
              tooltip: 'Reproducir ${record.title}',
              icon: Icon(
                Icons.play_circle_fill_rounded,
                color: colors.accentInk,
                size: 28,
              ),
            ),
            IconButton(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: onRemove,
              tooltip: 'Quitar del historial',
              icon: Icon(
                Icons.close_rounded,
                color: colors.textTertiary,
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHistoryPlaceholder extends StatelessWidget {
  const _EmptyHistoryPlaceholder();

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 20,
        vertical: 28,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(shapes.card),
        border: Border.all(color: colors.hairline),
      ),
      child: Column(
        children: [
          Icon(
            Icons.music_note_rounded,
            size: 36,
            color: colors.textTertiary,
          ),
          const SizedBox(height: 10),
          Text(
            'Aún no has descargado canciones',
            style: textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'Pega un enlace de YouTube arriba. Cada MP3 se guarda en Music/Lumina con su carátula y aparece al instante en tu biblioteca.',
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ThumbnailBox extends StatelessWidget {
  const _ThumbnailBox({
    required this.url,
    required this.size,
    required this.radius,
  });

  final String url;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final cachePx = (size * MediaQuery.devicePixelRatioOf(context)).round();

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: url.isNotEmpty
            ? Image.network(
                url,
                fit: BoxFit.cover,
                cacheWidth: cachePx,
                cacheHeight: cachePx,
                errorBuilder: (_, _, _) => ColoredBox(
                  color: colors.surfaceHighest,
                  child: Icon(
                    Icons.music_note_rounded,
                    color: colors.textSecondary,
                  ),
                ),
              )
            : ColoredBox(
                color: colors.surfaceHighest,
                child: Icon(
                  Icons.music_note_rounded,
                  color: colors.textSecondary,
                ),
              ),
      ),
    );
  }
}

class _FormatBadge extends StatelessWidget {
  const _FormatBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = LuminaColors.of(context);
    final shapes = LuminaShapes.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 5,
        vertical: 1,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceHighest,
        borderRadius: BorderRadius.circular(shapes.badge),
      ),
      child: Text(
        label,
        style: textTheme.labelSmall?.copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
