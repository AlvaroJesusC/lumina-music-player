import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lumina_player/screens/youtube_download_screen.dart';
import 'package:lumina_player/services/appearance_settings.dart';
import 'package:lumina_player/services/youtube_download_service.dart';
import 'package:lumina_player/theme/lumina_theme.dart';
import 'package:lumina_player/widgets/player_background.dart';

final class _FakeYoutubeDownloadService implements YoutubeDownloadService {
  _FakeYoutubeDownloadService({this.fetchInfoResult});

  final StreamController<YoutubeDownloadProgress> progressController =
      StreamController<YoutubeDownloadProgress>.broadcast();

  YoutubeResult<YoutubeTrackInfo>? fetchInfoResult;
  YoutubeResult<DownloadedTrackRecord>? downloadResult;
  YoutubeResult<EngineUpdateOutcome>? updateResult;

  final List<DownloadedTrackRecord> _history = <DownloadedTrackRecord>[];
  int ensureInitializedCalls = 0;
  String? lastCancelledTaskId;
  YoutubeMp3Bitrate? lastRequestedBitrate;
  YoutubeAudioFormat? lastRequestedFormat;

  void dispose() {
    unawaited(progressController.close());
  }

  @override
  Stream<YoutubeDownloadProgress> get progressStream =>
      progressController.stream;

  @override
  Future<YoutubeResult<String>> ensureInitialized() async {
    ensureInitializedCalls++;
    return const YoutubeSuccess<String>('2026.05.01');
  }

  @override
  Future<YoutubeResult<YoutubeTrackInfo>> fetchInfo(String url) async {
    return fetchInfoResult ??
        const YoutubeSuccess<YoutubeTrackInfo>(
          YoutubeTrackInfo(
            id: 'dQw4w9WgXcQ',
            title: 'Midnight City',
            artist: 'M83',
            durationSeconds: 244,
            thumbnailUrl: '',
            webpageUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
          ),
        );
  }

  @override
  Future<YoutubeResult<DownloadedTrackRecord>> downloadMp3({
    required String url,
    required YoutubeMp3Bitrate bitrate,
    required String taskId,
    YoutubeAudioFormat format = YoutubeAudioFormat.mp3,
    YoutubeTrackInfo? previewInfo,
  }) async {
    lastRequestedBitrate = bitrate;
    lastRequestedFormat = format;
    progressController.add(
      YoutubeDownloadProgress(
        taskId: taskId,
        stage: YoutubeDownloadStage.downloading,
        progress: 65,
        etaSeconds: 3,
        message: 'Descargando audio...',
      ),
    );

    final ext = format.extension;
    final result =
        downloadResult ??
        YoutubeSuccess<DownloadedTrackRecord>(
          DownloadedTrackRecord(
            id: taskId,
            title: previewInfo?.title ?? 'Midnight City',
            artist: previewInfo?.artist ?? 'M83',
            fileName: 'Midnight City.$ext',
            savedPath: '/storage/emulated/0/Music/Lumina/Midnight City.$ext',
            mediaStoreUri: 'content://media/external/audio/media/999',
            thumbnailUrl: '',
            bitrateKbps: format == YoutubeAudioFormat.m4a ? 0 : bitrate.kbps,
            audioFormat: ext,
            fileSizeBytes: 5872025,
            downloadedAtEpochMs: 1700000000000,
          ),
        );

    if (result is YoutubeSuccess<DownloadedTrackRecord>) {
      _history.insert(0, result.value);
    }
    return result;
  }

  @override
  Future<void> cancelDownload(String taskId) async {
    lastCancelledTaskId = taskId;
  }

  @override
  Future<YoutubeResult<EngineUpdateOutcome>> updateEngine() async {
    return updateResult ??
        const YoutubeSuccess<EngineUpdateOutcome>(
          EngineUpdateOutcome(
            status: EngineUpdateStatus.updated,
            version: '2026.06.01',
          ),
        );
  }

  @override
  Future<List<DownloadedTrackRecord>> loadHistory() async =>
      List<DownloadedTrackRecord>.unmodifiable(_history);

  @override
  Future<void> removeFromHistory(String id) async {
    _history.removeWhere((item) => item.id == id);
  }
}

Widget _wrapWithTheme(Widget child, {Brightness brightness = Brightness.dark}) {
  return MaterialApp(
    theme: buildLuminaTheme(brightness: brightness),
    home: child,
  );
}

void main() {
  group('normalizeYoutubeUrl', () {
    test('normalizes standard, mobile, music, shorts, and youtu.be URLs', () {
      expect(
        normalizeYoutubeUrl('https://www.youtube.com/watch?v=abc123XYZ&t=42'),
        'https://www.youtube.com/watch?v=abc123XYZ',
      );
      expect(
        normalizeYoutubeUrl('https://youtu.be/abc123XYZ?si=foo'),
        'https://www.youtube.com/watch?v=abc123XYZ',
      );
      expect(
        normalizeYoutubeUrl('https://music.youtube.com/watch?v=abc123XYZ'),
        'https://www.youtube.com/watch?v=abc123XYZ',
      );
      expect(
        normalizeYoutubeUrl('https://m.youtube.com/shorts/short999?feature=share'),
        'https://www.youtube.com/watch?v=short999',
      );
      expect(
        normalizeYoutubeUrl('Mira esta canción https://youtu.be/abc123XYZ!'),
        'https://www.youtube.com/watch?v=abc123XYZ',
      );
    });

    test('rejects non-YouTube or empty links', () {
      expect(normalizeYoutubeUrl(''), isNull);
      expect(normalizeYoutubeUrl('https://example.com/video'), isNull);
      expect(normalizeYoutubeUrl('https://www.youtube.com/'), isNull);
      expect(normalizeYoutubeUrl('texto cualquiera'), isNull);
    });
  });

  group('Value models', () {
    test('formats durations and file sizes accurately', () {
      const info = YoutubeTrackInfo(
        id: '1',
        title: 'Track',
        artist: 'Artist',
        durationSeconds: 3725,
        thumbnailUrl: '',
        webpageUrl: 'https://www.youtube.com/watch?v=1',
      );
      expect(info.formattedDuration, '1:02:05');

      const record = DownloadedTrackRecord(
        id: 't1',
        title: 'Track',
        artist: 'Artist',
        fileName: 'Track.mp3',
        savedPath: '/Music/Lumina/Track.mp3',
        mediaStoreUri: 'content://media/1',
        thumbnailUrl: '',
        bitrateKbps: 320,
        fileSizeBytes: 4194304,
        downloadedAtEpochMs: 123456,
      );
      expect(record.formattedSize, '4.0 MB');
      final roundTripped = DownloadedTrackRecord.fromJson(record.toJson());
      expect(roundTripped.title, record.title);
      expect(roundTripped.bitrateKbps, 320);
      expect(roundTripped.fileName, 'Track.mp3');
    });
  });

  group('YoutubeDownloadScreen', () {
    testWidgets('analyzes URL, downloads MP3, and notifies library refresh', (
      tester,
    ) async {
      final fakeService = _FakeYoutubeDownloadService();
      addTearDown(fakeService.dispose);

      DownloadedTrackRecord? completedRecord;
      DownloadedTrackRecord? playedRecord;

      await tester.pumpWidget(
        _wrapWithTheme(
          YoutubeDownloadScreen(
            service: fakeService,
            onDownloadCompleted: (record) async {
              completedRecord = record;
            },
            onPlayDownloadedTrack: (record) async {
              playedRecord = record;
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Descargar MP3'), findsWidgets);
      expect(find.text('Aún no has descargado canciones'), findsOneWidget);
      // Carga perezosa real: abrir la pantalla NO inicializa el motor nativo.
      expect(fakeService.ensureInitializedCalls, 0);

      await tester.enterText(
        find.byType(TextField),
        'https://youtu.be/dQw4w9WgXcQ',
      );
      await tester.pump();

      await tester.tap(find.text('320 kbps'));
      await tester.pump();

      await tester.tap(find.text('Vista previa'));
      await tester.pumpAndSettle();

      expect(find.text('Midnight City'), findsOneWidget);
      expect(find.textContaining('M83'), findsOneWidget);

      await tester.tap(
        find.ancestor(
          of: find.text('Descargar MP3'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      await tester.pumpAndSettle();

      expect(fakeService.lastRequestedBitrate, YoutubeMp3Bitrate.kbps320);
      expect(completedRecord, isNotNull);
      expect(completedRecord!.fileName, 'Midnight City.mp3');
      expect(find.text('Midnight City'), findsOneWidget);

      await tester.tap(find.byTooltip('Reproducir Midnight City'));
      await tester.pumpAndSettle();

      expect(playedRecord?.id, completedRecord?.id);
    });

    testWidgets('shows failure banner on extraction error in light theme', (
      tester,
    ) async {
      final fakeService = _FakeYoutubeDownloadService(
        fetchInfoResult: const YoutubeError<YoutubeTrackInfo>(
          ExtractionFailure('Video privado o no disponible'),
        ),
      );
      addTearDown(fakeService.dispose);

      await tester.pumpWidget(
        _wrapWithTheme(
          YoutubeDownloadScreen(
            service: fakeService,
            onDownloadCompleted: (_) async {},
            onPlayDownloadedTrack: (_) async => false,
          ),
          brightness: Brightness.light,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'https://youtu.be/private123',
      );
      await tester.pump();

      await tester.tap(find.text('Vista previa'));
      await tester.pumpAndSettle();

      expect(
        find.text('No se pudo obtener el audio de este enlace.'),
        findsOneWidget,
      );
      expect(find.text('Video privado o no disponible'), findsOneWidget);
    });

    testWidgets('updates yt-dlp engine from AppBar action', (tester) async {
      final fakeService = _FakeYoutubeDownloadService();
      addTearDown(fakeService.dispose);

      await tester.pumpWidget(
        _wrapWithTheme(
          YoutubeDownloadScreen(
            service: fakeService,
            onDownloadCompleted: (_) async {},
            onPlayDownloadedTrack: (_) async => false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Actualizar motor yt-dlp'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('yt-dlp 2026.06.01'),
        findsOneWidget,
      );
    });

    testWidgets('supports optional M4A battery-saver format', (tester) async {
      final fakeService = _FakeYoutubeDownloadService();
      addTearDown(fakeService.dispose);

      DownloadedTrackRecord? completedRecord;

      await tester.pumpWidget(
        _wrapWithTheme(
          YoutubeDownloadScreen(
            service: fakeService,
            onDownloadCompleted: (record) async {
              completedRecord = record;
            },
            onPlayDownloadedTrack: (_) async => true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('M4A • Ahorro'));
      await tester.pumpAndSettle();

      expect(find.text('Descargar M4A'), findsOneWidget);
      expect(find.text('Calidad MP3'), findsNothing);

      await tester.enterText(
        find.byType(TextField),
        'https://youtu.be/dQw4w9WgXcQ',
      );
      await tester.pump();

      await tester.tap(
        find.ancestor(
          of: find.text('Descargar M4A'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      );
      await tester.pumpAndSettle();

      expect(fakeService.lastRequestedFormat, YoutubeAudioFormat.m4a);
      expect(completedRecord?.audioFormat, 'm4a');
      expect(completedRecord?.formatBadgeLabel, 'M4A');
      expect(find.text('M4A'), findsOneWidget);
    });
  });

  group('Battery lifecycle optimizations', () {
    testWidgets('PlayerBackground pauses and resumes across app lifecycle', (
      tester,
    ) async {
      final previousStyle = AppearanceSettings.instance.backgroundStyle.value;
      AppearanceSettings.instance.backgroundStyle.value =
          PlayerBackgroundStyle.animated;
      addTearDown(() {
        AppearanceSettings.instance.backgroundStyle.value = previousStyle;
      });

      await tester.pumpWidget(
        _wrapWithTheme(
          const Scaffold(
            body: PlayerBackground(
              songId: 1,
              child: Center(child: Text('Player')),
            ),
          ),
        ),
      );
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      expect(find.text('Player'), findsOneWidget);
    });
  });
}
